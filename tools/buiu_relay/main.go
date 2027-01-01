package main

// Servidor de salas do Show do Buiu. Liga o jogo (host) aos celulares dos amigos.
//
// Regras de segurança:
//   - a sala pertence a quem tem a chave secreta entregue na criação; o código só serve para entrar
//   - o segredo de cada celular nunca sai do servidor: os outros só veem um apelido derivado dele
//   - do celular só passam mensagens do tipo "action"; nada que pareça vir do servidor
//   - limites de tamanho, ritmo, conexões por endereço, pessoas por sala e salas abertas

import (
	"crypto/hmac"
	"crypto/rand"
	"crypto/sha256"
	"crypto/subtle"
	"embed"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"flag"
	"fmt"
	"io/fs"
	"log"
	"math/big"
	"net"
	"net/http"
	"net/url"
	"os"
	"regexp"
	"strings"
	"sync"
	"time"
)

const versao = "4.4.0"

//go:embed web
var webFS embed.FS

type Envelope struct {
	Type           string          `json:"type"`
	Role           string          `json:"role,omitempty"`
	Room           string          `json:"room,omitempty"`
	Key            string          `json:"key,omitempty"`
	ClientID       string          `json:"client_id,omitempty"`
	TargetClientID string          `json:"target_client_id,omitempty"`
	Action         string          `json:"action,omitempty"`
	Payload        json.RawMessage `json:"payload,omitempty"`
	JoinURL        string          `json:"join_url,omitempty"`
	JoinURLs       []string        `json:"join_urls,omitempty"`
	Error          string          `json:"error,omitempty"`
	Fatal          bool            `json:"fatal,omitempty"`
	Vista          bool            `json:"vista,omitempty"` // PC com o jogo: também recebe as cenas do palco
}

var (
	maxSalas        = 300
	maxPorSala      = 24 // 7 jogadores + gente assistindo
	maxConexoesIP   = 40
	maxTentativasIP = 30 // entradas por minuto
	salaSemDono     = 3 * time.Minute
)

type Room struct {
	mu        sync.Mutex
	Code      string
	chave     string
	sal       []byte
	Host      *WSConn
	Clients   map[string]*WSConn
	expulsos  map[string]bool
	LastState []byte
	privado   map[string][]byte
	UpdatedAt time.Time
}

type Hub struct {
	mu    sync.RWMutex
	rooms map[string]*Room
}

func newHub() *Hub { return &Hub{rooms: make(map[string]*Room)} }

// sem 0/O, 1/I/L para ninguém errar ao digitar
const roomAlphabet = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"

var reCodigo = regexp.MustCompile(`^BUIU-[A-Z2-9]{5}$`)
var reChave = regexp.MustCompile(`^[A-Za-z0-9_-]{22,64}$`)

func randomCode() string {
	b := []byte("BUIU-")
	for i := 0; i < 5; i++ {
		n, err := rand.Int(rand.Reader, big.NewInt(int64(len(roomAlphabet))))
		if err != nil {
			panic(err)
		}
		b = append(b, roomAlphabet[n.Int64()])
	}
	return string(b)
}

func segredo() string {
	b := make([]byte, 24)
	if _, err := rand.Read(b); err != nil {
		panic(err)
	}
	return base64.RawURLEncoding.EncodeToString(b)
}

func normalizeRoomCode(raw string) string {
	s := strings.ToUpper(strings.Join(strings.Fields(raw), ""))
	if len(s) == 5 {
		s = "BUIU-" + s
	} else if len(s) == 9 && strings.HasPrefix(s, "BUIU") {
		s = "BUIU-" + s[4:]
	}
	return s
}

func iguais(a, b string) bool { return subtle.ConstantTimeCompare([]byte(a), []byte(b)) == 1 }

// abrir cria uma sala nova ou devolve ao dono a sala dele (código + chave certos).
func (h *Hub) abrir(code, chave string, conn *WSConn) (*Room, string) {
	h.mu.Lock()
	defer h.mu.Unlock()
	code = normalizeRoomCode(code)
	temChave := reChave.MatchString(chave)
	if r, ok := h.rooms[code]; ok && temChave && iguais(r.chave, chave) {
		r.mu.Lock()
		if r.Host != nil && r.Host != conn {
			_ = r.Host.Close()
		}
		r.Host = conn
		r.UpdatedAt = time.Now()
		r.mu.Unlock()
		return r, ""
	}
	if len(h.rooms) >= maxSalas {
		return nil, "O servidor está cheio. Tente de novo em alguns minutos."
	}
	// O servidor pode ter reiniciado: o dono recupera o mesmo código se ele estiver livre
	if _, ocupado := h.rooms[code]; ocupado || !temChave || !reCodigo.MatchString(code) {
		chave = segredo()
		for {
			code = randomCode()
			if _, existe := h.rooms[code]; !existe {
				break
			}
		}
	}
	sal := sha256.Sum256([]byte("sala:" + chave))
	r := &Room{Code: code, chave: chave, sal: sal[:], Host: conn, Clients: map[string]*WSConn{}, expulsos: map[string]bool{}, privado: map[string][]byte{}, UpdatedAt: time.Now()}
	h.rooms[code] = r
	return r, ""
}

func (h *Hub) getRoom(code string) *Room {
	h.mu.RLock()
	defer h.mu.RUnlock()
	return h.rooms[normalizeRoomCode(code)]
}

func (h *Hub) fechar(r *Room, motivo string) {
	h.mu.Lock()
	if h.rooms[r.Code] == r {
		delete(h.rooms, r.Code)
	}
	h.mu.Unlock()
	r.mu.Lock()
	defer r.mu.Unlock()
	msg := pacote(Envelope{Type: "room_closed", Error: motivo, Fatal: true})
	for id, c := range r.Clients {
		go c.EncerrarCom(msg)
		delete(r.Clients, id)
	}
}

func (h *Hub) limpar() {
	h.mu.RLock()
	var velhas []*Room
	for _, r := range h.rooms {
		r.mu.Lock()
		if r.Host == nil && time.Since(r.UpdatedAt) > salaSemDono {
			velhas = append(velhas, r)
		}
		r.mu.Unlock()
	}
	h.mu.RUnlock()
	for _, r := range velhas {
		h.fechar(r, "A sala foi encerrada.")
	}
}

// apelido é o que os outros veem no lugar do segredo do celular.
func (r *Room) apelido(chaveCliente string) string {
	m := hmac.New(sha256.New, r.sal)
	m.Write([]byte(chaveCliente))
	return "j_" + hex.EncodeToString(m.Sum(nil)[:9])
}

// ---- limites por endereço

type porteiro struct {
	mu         sync.Mutex
	conexoes   map[string]int
	tentativas map[string][]time.Time
}

func (p *porteiro) entrar(ip string) bool {
	p.mu.Lock()
	defer p.mu.Unlock()
	if p.conexoes[ip] >= maxConexoesIP {
		return false
	}
	agora := time.Now()
	t := p.tentativas[ip]
	for len(t) > 0 && agora.Sub(t[0]) > time.Minute {
		t = t[1:]
	}
	if len(t) >= maxTentativasIP {
		p.tentativas[ip] = t
		return false
	}
	p.tentativas[ip] = append(t, agora)
	p.conexoes[ip]++
	return true
}

func (p *porteiro) sair(ip string) {
	p.mu.Lock()
	defer p.mu.Unlock()
	if p.conexoes[ip]--; p.conexoes[ip] <= 0 {
		delete(p.conexoes, ip)
	}
}

func (p *porteiro) limpar() {
	p.mu.Lock()
	defer p.mu.Unlock()
	for ip, t := range p.tentativas {
		if len(t) == 0 || time.Since(t[len(t)-1]) > time.Minute {
			delete(p.tentativas, ip)
		}
	}
}

// balde limita o ritmo de mensagens: enche a `porSeg`, guarda no máximo `teto`.
type balde struct {
	fichas, porSeg, teto float64
	ultima               time.Time
}

func (b *balde) gastar() bool {
	agora := time.Now()
	b.fichas = min(b.teto, b.fichas+agora.Sub(b.ultima).Seconds()*b.porSeg)
	b.ultima = agora
	if b.fichas < 1 {
		return false
	}
	b.fichas--
	return true
}

// ---- endereços

func detectLanIPs() []string {
	var ips, virtuais []string
	ifaces, err := net.Interfaces()
	if err != nil {
		return nil
	}
	for _, iface := range ifaces {
		if iface.Flags&net.FlagUp == 0 || iface.Flags&net.FlagLoopback != 0 {
			continue
		}
		nome := strings.ToLower(iface.Name)
		virtual := false
		for _, v := range []string{"virtualbox", "vmware", "vethernet", "wsl", "docker", "hyper-v"} {
			virtual = virtual || strings.Contains(nome, v)
		}
		addrs, err := iface.Addrs()
		if err != nil {
			continue
		}
		for _, a := range addrs {
			n, ok := a.(*net.IPNet)
			if !ok || n.IP.To4() == nil || n.IP.IsLinkLocalUnicast() {
				continue
			}
			if virtual {
				virtuais = append(virtuais, n.IP.String())
			} else if n.IP.IsPrivate() {
				ips = append([]string{n.IP.String()}, ips...)
			} else {
				ips = append(ips, n.IP.String())
			}
		}
	}
	return append(ips, virtuais...)
}

func ehLocal(hostport string) bool {
	h, _, err := net.SplitHostPort(hostport)
	if err != nil {
		h = hostport
	}
	ip := net.ParseIP(h)
	return h == "localhost" || (ip != nil && ip.IsLoopback())
}

// joinURLs monta os links da sala. Só quem abre pelo próprio computador vê os endereços da rede local.
func (s *servidor) joinURLs(r *http.Request, code string) []string {
	if s.publicBase != "" {
		return []string{strings.TrimRight(s.publicBase, "/") + "/sala/" + code}
	}
	proto := "http"
	if r.TLS != nil || (s.confiaProxy && r.Header.Get("X-Forwarded-Proto") == "https") {
		proto = "https"
	}
	if ehLocal(r.Host) {
		_, porta, err := net.SplitHostPort(r.Host)
		if err == nil {
			var out []string
			for _, ip := range detectLanIPs() {
				out = append(out, fmt.Sprintf("%s://%s/sala/%s", proto, net.JoinHostPort(ip, porta), code))
			}
			if len(out) > 0 {
				return out
			}
		}
	}
	return []string{fmt.Sprintf("%s://%s/sala/%s", proto, r.Host, code)}
}

func pacote(e Envelope) []byte {
	b, _ := json.Marshal(e)
	return b
}

// ---- servidor

type servidor struct {
	hub         *Hub
	port        *porteiro
	publicBase  string
	confiaProxy bool // só ligue atrás de um serviço de hospedagem
}

func (s *servidor) ip(r *http.Request) string {
	if s.confiaProxy {
		// No Render quem está na frente é a Cloudflare, que sempre sobrescreve este cabeçalho
		if ip := net.ParseIP(r.Header.Get("CF-Connecting-IP")); ip != nil {
			return ip.String()
		}
		// o último endereço é o que o próprio proxy viu; os anteriores o visitante pode inventar
		x := strings.Split(r.Header.Get("X-Forwarded-For"), ",")
		if ip := net.ParseIP(strings.TrimSpace(x[len(x)-1])); ip != nil {
			return ip.String()
		}
	}
	h, _, _ := net.SplitHostPort(r.RemoteAddr)
	return h
}

// origemOK barra páginas de outros sites tentando falar com o servidor pelo navegador da pessoa.
func (s *servidor) origemOK(r *http.Request) bool {
	o := r.Header.Get("Origin")
	if o == "" {
		return true // o jogo não é um navegador
	}
	u, err := url.Parse(o)
	if err != nil || u.Host == "" {
		return false
	}
	pub, err := url.Parse(s.publicBase)
	return strings.EqualFold(u.Host, r.Host) || (err == nil && strings.EqualFold(u.Host, pub.Host))
}

func (s *servidor) ws(w http.ResponseWriter, r *http.Request) {
	if !s.origemOK(r) {
		http.Error(w, "origem não permitida", http.StatusForbidden)
		return
	}
	ip := s.ip(r)
	if !s.port.entrar(ip) {
		http.Error(w, "muitas tentativas, espere um minuto", http.StatusTooManyRequests)
		return
	}
	defer s.port.sair(ip)
	conn, err := UpgradeWebSocket(w, r)
	if err != nil {
		http.Error(w, "esperava um websocket", http.StatusBadRequest)
		return
	}
	defer conn.Close()

	// A primeira mensagem diz quem é. Segredos vão aqui, nunca no endereço (que fica em registros).
	espera := time.AfterFunc(10*time.Second, func() { _ = conn.Close() })
	raw, err := conn.ReadText()
	if !espera.Stop() || err != nil {
		return
	}
	var ola Envelope
	if json.Unmarshal(raw, &ola) != nil || ola.Type != "hello" {
		conn.EncerrarCom(pacote(Envelope{Type: "error", Error: "Versão antiga do jogo. Atualize e tente de novo.", Fatal: true}))
		return
	}

	parar := make(chan struct{})
	defer close(parar)
	go func() {
		t := time.NewTicker(25 * time.Second)
		defer t.Stop()
		for {
			select {
			case <-t.C:
				if conn.WriteControl(0x9, []byte("oi")) != nil {
					return
				}
			case <-parar:
				return
			}
		}
	}()

	if ola.Role == "host" {
		s.host(conn, ola, r)
	} else {
		s.cliente(conn, ola)
	}
}

func (s *servidor) host(conn *WSConn, ola Envelope, r *http.Request) {
	conn.MaxMsg = 256 * 1024
	room, erro := s.hub.abrir(ola.Room, ola.Key, conn)
	if room == nil {
		conn.EncerrarCom(pacote(Envelope{Type: "error", Error: erro, Fatal: true}))
		return
	}
	links := s.joinURLs(r, room.Code)
	conn.Enviar(pacote(Envelope{Type: "room_created", Room: room.Code, Key: room.chave, JoinURL: links[0], JoinURLs: links}))
	room.mu.Lock()
	for id, c := range room.Clients {
		conn.Enviar(pacote(Envelope{Type: "client_connected", ClientID: id, Vista: c.Vista}))
		c.Enviar(pacote(Envelope{Type: "host_back"}))
	}
	room.mu.Unlock()
	log.Printf("sala %s aberta", room.Code)

	ritmo := balde{fichas: 120, porSeg: 60, teto: 120, ultima: time.Now()}
	for {
		raw, err := conn.ReadText()
		if err != nil {
			break
		}
		if !ritmo.gastar() {
			time.Sleep(20 * time.Millisecond)
		}
		var env Envelope
		if json.Unmarshal(raw, &env) != nil {
			continue
		}
		if env.Type == "close_room" {
			s.hub.fechar(room, "Quem abriu a sala encerrou o jogo.")
			return
		}
		room.mu.Lock()
		if room.Host != conn { // outra conexão do dono assumiu
			room.mu.Unlock()
			return
		}
		room.UpdatedAt = time.Now()
		switch env.Type {
		case "state":
			msg := pacote(Envelope{Type: "state", Payload: env.Payload})
			room.LastState = msg
			for _, c := range room.Clients {
				c.Enviar(msg)
			}
		case "cena":
			msg := pacote(Envelope{Type: "cena", Payload: env.Payload})
			for id, c := range room.Clients {
				if c.Vista && (env.TargetClientID == "" || env.TargetClientID == id) {
					c.Enviar(msg)
				}
			}
		case "private_state":
			if c, ok := room.Clients[env.TargetClientID]; ok {
				msg := pacote(Envelope{Type: "private_state", Payload: env.Payload})
				room.privado[env.TargetClientID] = msg
				c.Enviar(msg)
			}
		case "kick_client":
			if env.TargetClientID != "" && len(room.expulsos) < 200 {
				room.expulsos[env.TargetClientID] = true
			}
			if c, ok := room.Clients[env.TargetClientID]; ok {
				delete(room.Clients, env.TargetClientID)
				delete(room.privado, env.TargetClientID)
				go c.EncerrarCom(pacote(Envelope{Type: "kicked", Error: "Você foi removido da sala.", Fatal: true}))
			}
		}
		room.mu.Unlock()
	}

	room.mu.Lock()
	if room.Host == conn {
		room.Host = nil
		room.UpdatedAt = time.Now()
		for _, c := range room.Clients {
			c.Enviar(pacote(Envelope{Type: "host_disconnected"}))
		}
	}
	room.mu.Unlock()
	log.Printf("sala %s sem o dono", room.Code)
}

var reAcao = regexp.MustCompile(`^[a-z0-9_]{1,32}$`)

func (s *servidor) cliente(conn *WSConn, ola Envelope) {
	recusar := func(m string, fatal bool) {
		conn.EncerrarCom(pacote(Envelope{Type: "error", Error: m, Fatal: fatal}))
	}
	if !reChave.MatchString(ola.Key) {
		recusar("Recarregue a página e tente de novo.", true)
		return
	}
	room := s.hub.getRoom(ola.Room)
	if room == nil {
		// Sem "fatal": quem já estava na sala insiste até o jogo reabri-la
		conn.EncerrarCom(pacote(Envelope{Type: "no_room", Error: "Sala não encontrada. Confira o código e se a sala está aberta."}))
		return
	}
	id := room.apelido(ola.Key)
	room.mu.Lock()
	antiga := room.Clients[id]
	if room.expulsos[id] {
		room.mu.Unlock()
		recusar("Você foi removido desta sala.", true)
		return
	}
	if antiga == nil && len(room.Clients) >= maxPorSala {
		room.mu.Unlock()
		recusar("A sala está cheia.", true)
		return
	}
	conn.Vista = ola.Vista
	room.Clients[id] = conn
	conn.Enviar(pacote(Envelope{Type: "joined", Room: room.Code, ClientID: id}))
	if room.LastState != nil {
		conn.Enviar(room.LastState)
	}
	if p := room.privado[id]; p != nil {
		conn.Enviar(p)
	}
	if room.Host != nil {
		room.Host.Enviar(pacote(Envelope{Type: "client_connected", ClientID: id, Vista: conn.Vista}))
	}
	room.mu.Unlock()
	if antiga != nil {
		go antiga.EncerrarCom(pacote(Envelope{Type: "replaced", Error: "Você abriu a sala em outra aba.", Fatal: true}))
	}

	ritmo := balde{fichas: 15, porSeg: 6, teto: 15, ultima: time.Now()}
	abusos := 0
	for {
		raw, err := conn.ReadText()
		if err != nil {
			break
		}
		if !ritmo.gastar() {
			if abusos++; abusos > 60 {
				conn.EncerrarCom(pacote(Envelope{Type: "error", Error: "Muitos toques seguidos. Espere um pouco."}))
				break
			}
			continue
		}
		var env Envelope
		if json.Unmarshal(raw, &env) != nil || env.Type != "action" || !reAcao.MatchString(env.Action) {
			continue
		}
		// Monta a mensagem do zero: só ação e conteúdo vêm do celular
		msg := pacote(Envelope{Type: "action", ClientID: id, Action: env.Action, Payload: env.Payload})
		room.mu.Lock()
		if room.Clients[id] == conn && room.Host != nil {
			room.Host.Enviar(msg)
		}
		room.mu.Unlock()
	}

	room.mu.Lock()
	if room.Clients[id] == conn {
		delete(room.Clients, id)
		if room.Host != nil {
			room.Host.Enviar(pacote(Envelope{Type: "client_disconnected", ClientID: id}))
		}
	}
	room.mu.Unlock()
}

func (s *servidor) rotas() http.Handler {
	sub, err := fs.Sub(webFS, "web")
	if err != nil {
		log.Fatal(err)
	}
	pagina, err := fs.ReadFile(sub, "index.html")
	if err != nil {
		log.Fatal(err)
	}
	// A página só pode rodar o próprio script (conferido pelo resumo) e falar com este servidor
	csp := "default-src 'none'; img-src 'self' data:; font-src 'self'; style-src 'unsafe-inline'; connect-src 'self' ws: wss:; base-uri 'none'; form-action 'none'; frame-ancestors 'none'"
	for _, m := range regexp.MustCompile(`(?s)<script>(.*?)</script>`).FindAllSubmatch(pagina, -1) {
		h := sha256.Sum256(m[1])
		csp += "; script-src 'sha256-" + base64.StdEncoding.EncodeToString(h[:]) + "'"
	}
	mux := http.NewServeMux()
	mux.HandleFunc("/health", func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`{"ok":true,"service":"show-do-buiu-relay","version":"` + versao + `"}`))
	})
	estatico := http.FileServer(http.FS(sub))
	for _, p := range []string{"/portraits/", "/fonts/"} {
		mux.HandleFunc(p, func(w http.ResponseWriter, r *http.Request) {
			if strings.HasSuffix(r.URL.Path, "/") {
				http.NotFound(w, r)
				return
			}
			w.Header().Set("Cache-Control", "public, max-age=86400")
			estatico.ServeHTTP(w, r)
		})
	}
	mux.HandleFunc("/ws", s.ws)
	mux.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path != "/" && !strings.HasPrefix(strings.ToLower(r.URL.Path), "/sala/") {
			http.NotFound(w, r)
			return
		}
		w.Header().Set("Content-Type", "text/html; charset=utf-8")
		w.Header().Set("Cache-Control", "no-store")
		w.Header().Set("Content-Security-Policy", csp)
		_, _ = w.Write(pagina)
	})
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("X-Content-Type-Options", "nosniff")
		w.Header().Set("X-Frame-Options", "DENY")
		w.Header().Set("Referrer-Policy", "no-referrer")
		mux.ServeHTTP(w, r)
	})
}

func novoServidor(publicBase string, confiaProxy bool) *servidor {
	s := &servidor{hub: newHub(), port: &porteiro{conexoes: map[string]int{}, tentativas: map[string][]time.Time{}}, publicBase: publicBase, confiaProxy: confiaProxy}
	go func() {
		for range time.Tick(30 * time.Second) {
			s.hub.limpar()
			s.port.limpar()
		}
	}()
	return s
}

func main() {
	portFlag := flag.String("port", "", "porta (padrão: PORT ou 18770)")
	publicFlag := flag.String("public-url", "", "endereço público usado nos links")
	pai := flag.Int("parent-pid", 0, "encerra junto com este processo")
	flag.Parse()
	ou := func(v ...string) string {
		for _, x := range v {
			if x = strings.TrimSpace(x); x != "" {
				return x
			}
		}
		return ""
	}
	port := ou(*portFlag, os.Getenv("PORT"), "18770")
	s := novoServidor(ou(*publicFlag, os.Getenv("PUBLIC_BASE_URL"), os.Getenv("RENDER_EXTERNAL_URL")), os.Getenv("TRUST_PROXY") == "1")
	if *pai > 0 {
		go func() {
			for isParentAlive(*pai) {
				time.Sleep(3 * time.Second)
			}
			os.Exit(0)
		}()
	}
	log.Printf("Show do Buiu: servidor de salas %s na porta %s", versao, port)
	srv := &http.Server{Addr: ":" + port, Handler: s.rotas(), ReadHeaderTimeout: 10 * time.Second, IdleTimeout: 60 * time.Second, MaxHeaderBytes: 16 << 10}
	log.Fatal(srv.ListenAndServe())
}
