package main

import (
	"bufio"
	"crypto/rand"
	"encoding/base64"
	"encoding/binary"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"net/http/httptest"
	"strings"
	"testing"
	"time"
)

// cliente de websocket mínimo, para poder mandar também o que um navegador não mandaria
type cli struct {
	t  *testing.T
	c  net.Conn
	br *bufio.Reader
}

func subir(t *testing.T) (*servidor, string) {
	s := novoServidor("", false)
	h := httptest.NewServer(s.rotas())
	t.Cleanup(h.Close)
	return s, strings.TrimPrefix(h.URL, "http://")
}

func ligar(t *testing.T, addr, origem string) (*cli, string) {
	c, err := net.Dial("tcp", addr)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { c.Close() })
	k := make([]byte, 16)
	rand.Read(k)
	o := ""
	if origem != "" {
		o = "Origin: " + origem + "\r\n"
	}
	fmt.Fprintf(c, "GET /ws HTTP/1.1\r\nHost: %s\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Version: 13\r\nSec-WebSocket-Key: %s\r\n%s\r\n", addr, base64.StdEncoding.EncodeToString(k), o)
	br := bufio.NewReader(c)
	linha, _ := br.ReadString('\n')
	for {
		l, err := br.ReadString('\n')
		if err != nil || l == "\r\n" {
			break
		}
	}
	return &cli{t, c, br}, linha
}

func (c *cli) quadro(op byte, fin, mascara bool, b []byte) {
	h := []byte{op}
	if fin {
		h[0] |= 0x80
	}
	m := byte(0)
	if mascara {
		m = 0x80
	}
	switch {
	case len(b) < 126:
		h = append(h, m|byte(len(b)))
	case len(b) < 65536:
		h = append(h, m|126, byte(len(b)>>8), byte(len(b)))
	default:
		h = append(h, m|127)
		h = binary.BigEndian.AppendUint64(h, uint64(len(b)))
	}
	if mascara {
		h = append(h, 0, 0, 0, 0)
	}
	c.c.Write(append(h, b...))
}

func (c *cli) manda(s string) { c.quadro(1, true, true, []byte(s)) }

// le devolve a próxima mensagem de texto; "" se nada vier ou a conexão cair
func (c *cli) le(espera time.Duration) (Envelope, bool) {
	c.c.SetReadDeadline(time.Now().Add(espera))
	for {
		h := make([]byte, 2)
		if _, err := io.ReadFull(c.br, h); err != nil {
			return Envelope{}, false
		}
		n := uint64(h[1] & 127)
		if n == 126 {
			b := make([]byte, 2)
			io.ReadFull(c.br, b)
			n = uint64(binary.BigEndian.Uint16(b))
		} else if n == 127 {
			b := make([]byte, 8)
			io.ReadFull(c.br, b)
			n = binary.BigEndian.Uint64(b)
		}
		b := make([]byte, n)
		io.ReadFull(c.br, b)
		if h[0]&15 == 1 {
			var e Envelope
			json.Unmarshal(b, &e)
			return e, true
		}
		if h[0]&15 == 8 {
			return Envelope{}, false
		}
	}
}

func (c *cli) ate(tipo string) Envelope {
	c.t.Helper()
	for {
		e, ok := c.le(2 * time.Second)
		if !ok {
			c.t.Fatalf("não chegou %q", tipo)
		}
		if e.Type == tipo {
			return e
		}
	}
}

func (c *cli) caiu() bool {
	for i := 0; i < 50; i++ {
		c.c.SetReadDeadline(time.Now().Add(2 * time.Second))
		if _, err := c.br.ReadByte(); err != nil {
			ne, ok := err.(net.Error)
			return !(ok && ne.Timeout())
		}
	}
	return false
}

func sala(t *testing.T, addr string) (*cli, Envelope) {
	h, _ := ligar(t, addr, "")
	h.manda(`{"type":"hello","role":"host"}`)
	return h, h.ate("room_created")
}

func entra(t *testing.T, addr, code, chave string) *cli {
	c, _ := ligar(t, addr, "")
	c.manda(fmt.Sprintf(`{"type":"hello","role":"client","room":%q,"key":%q}`, code, chave))
	return c
}

const ana, beto = "ana-ana-ana-ana-ana-ana-ana", "beto-beto-beto-beto-beto-be"

func TestNinguemTomaASala(t *testing.T) {
	_, addr := subir(t)
	h, r := sala(t, addr)
	for _, chave := range []string{"", ana, r.Key[:len(r.Key)-1] + "x"} {
		l, _ := ligar(t, addr, "")
		l.manda(fmt.Sprintf(`{"type":"hello","role":"host","room":%q,"key":%q}`, r.Room, chave))
		if g := l.ate("room_created"); g.Room == r.Room {
			t.Fatal("invasor tomou a sala")
		}
	}
	c := entra(t, addr, r.Room, ana)
	c.ate("joined")
	h.ate("client_connected")
	h.c.Close()
	c.ate("host_disconnected")
	h2, _ := ligar(t, addr, "")
	h2.manda(fmt.Sprintf(`{"type":"hello","role":"host","room":%q,"key":%q}`, r.Room, r.Key))
	if g := h2.ate("room_created"); g.Room != r.Room {
		t.Fatal("o dono não recuperou a sala")
	}
	h2.ate("client_connected")
	c.ate("host_back")
}

func TestCelularNaoFalsificaMensagens(t *testing.T) {
	_, addr := subir(t)
	h, r := sala(t, addr)
	a, b := entra(t, addr, r.Room, ana), entra(t, addr, r.Room, beto)
	ja, jb := a.ate("joined"), b.ate("joined")
	if ja.ClientID == jb.ClientID || strings.Contains(ja.ClientID, "ana") {
		t.Fatal("apelido ruim")
	}
	h.ate("client_connected")
	h.ate("client_connected")
	for _, m := range []string{`{"type":"room_created","room":"X"}`, `{"type":"client_disconnected","client_id":"` + jb.ClientID + `"}`, `{"type":"state","payload":{}}`, `{"type":"private_state"}`, `{"type":"kick_client","target_client_id":"` + jb.ClientID + `"}`, `{"type":"close_room"}`, `{"type":"action","action":"NOME RUIM"}`, `{{{`, `[]`, `null`} {
		a.manda(m)
	}
	a.manda(`{"type":"action","action":"ok","client_id":"` + jb.ClientID + `","key":"k","payload":{"v":1}}`)
	e, ok := h.le(2 * time.Second)
	if !ok || e.Type != "action" || e.Action != "ok" || e.ClientID != ja.ClientID || e.Key != "" {
		t.Fatalf("o jogo recebeu %+v", e)
	}
	// usar o apelido público de outro como se fosse a chave dele não dá em nada
	x := entra(t, addr, r.Room, jb.ClientID)
	if e, ok := x.le(2 * time.Second); ok && e.ClientID == jb.ClientID {
		t.Fatal("entrou no lugar do outro")
	}
}

func TestEstadoPrivadoSoChegaNoDono(t *testing.T) {
	_, addr := subir(t)
	h, r := sala(t, addr)
	a, b := entra(t, addr, r.Room, ana), entra(t, addr, r.Room, beto)
	ja := a.ate("joined")
	b.ate("joined")
	h.manda(`{"type":"private_state","target_client_id":"` + ja.ClientID + `","payload":{"gabarito":2}}`)
	h.manda(`{"type":"state","payload":{"fase":"x"}}`)
	a.ate("private_state")
	if e, _ := b.le(2 * time.Second); e.Type != "state" {
		t.Fatalf("vazou: %+v", e)
	}
	a2 := entra(t, addr, r.Room, ana) // recarregou a página
	a2.ate("joined")
	a2.ate("state")
	a2.ate("private_state")
	a.ate("replaced")
}

func TestExpulsoNaoVolta(t *testing.T) {
	_, addr := subir(t)
	h, r := sala(t, addr)
	a := entra(t, addr, r.Room, ana)
	j := a.ate("joined")
	h.manda(`{"type":"kick_client","target_client_id":"` + j.ClientID + `"}`)
	a.ate("kicked")
	if e := entra(t, addr, r.Room, ana).ate("error"); !e.Fatal {
		t.Fatal("voltou")
	}
}

func TestOrigemDeOutroSite(t *testing.T) {
	_, addr := subir(t)
	for o, quer := range map[string]bool{"http://site-mau.com": false, "null": false, "http://" + addr + ".mau.com": false, "http://" + addr: true, "": true} {
		_, l := ligar(t, addr, o)
		if strings.Contains(l, "101") != quer {
			t.Errorf("origem %q: %s", o, l)
		}
	}
}

func TestQuadrosMalFeitosCaem(t *testing.T) {
	_, addr := subir(t)
	_, r := sala(t, addr)
	casos := map[string]func(*cli){
		"gigante": func(c *cli) { c.quadro(1, true, true, make([]byte, 5000)) },
		"fragmentado": func(c *cli) {
			c.quadro(1, false, true, make([]byte, 3000))
			c.quadro(0, true, true, make([]byte, 3000))
		},
		"sem máscara":   func(c *cli) { c.quadro(1, true, false, []byte("{}")) },
		"tipo estranho": func(c *cli) { c.quadro(5, true, true, []byte("{}")) },
		"8 exabytes": func(c *cli) {
			c.c.Write([]byte{0x81, 0xFF, 0x7F, 255, 255, 255, 255, 255, 255, 255, 0, 0, 0, 0})
		},
	}
	for nome, f := range casos {
		c := entra(t, addr, r.Room, ana)
		c.ate("joined")
		f(c)
		if !c.caiu() {
			t.Errorf("%s: a conexão continuou", nome)
		}
	}
}

func TestLimites(t *testing.T) {
	s, addr := subir(t)
	h, r := sala(t, addr)
	a := entra(t, addr, r.Room, ana)
	a.ate("joined")
	h.ate("client_connected")
	for i := 0; i < 60; i++ {
		a.manda(`{"type":"action","action":"emote"}`)
	}
	n := 0
	for {
		e, ok := h.le(300 * time.Millisecond)
		if !ok {
			break
		}
		if e.Type == "action" {
			n++
		}
	}
	if n > 20 {
		t.Errorf("passaram %d ações", n)
	}
	for i := 0; i < maxTentativasIP; i++ {
		ligar(t, addr, "")
	}
	if _, l := ligar(t, addr, ""); !strings.Contains(l, "429") {
		t.Errorf("sem limite de tentativas: %s", l)
	}
	s.port.mu.Lock()
	s.port.tentativas = map[string][]time.Time{}
	s.port.conexoes = map[string]int{}
	s.port.mu.Unlock()
	antes := maxPorSala
	maxPorSala = 1
	defer func() { maxPorSala = antes }()
	if e := entra(t, addr, r.Room, beto).ate("error"); !strings.Contains(e.Error, "cheia") {
		t.Error(e.Error)
	}
}

// Um celular que para de ler não pode atrasar os outros.
func TestCelularLentoNaoTrava(t *testing.T) {
	_, addr := subir(t)
	h, r := sala(t, addr)
	entra(t, addr, r.Room, ana).ate("joined")
	b := entra(t, addr, r.Room, beto)
	b.ate("joined")
	corpo := strings.Repeat("x", 100000)
	t0 := time.Now()
	for i := 0; i < 100; i++ {
		h.manda(fmt.Sprintf(`{"type":"state","payload":{"n":%d,"c":%q}}`, i, corpo))
		b.ate("state")
	}
	if d := time.Since(t0); d > 3*time.Second {
		t.Errorf("atrasou %v", d)
	}
}

func TestPaginaECabecalhos(t *testing.T) {
	s := novoServidor("", false)
	ver := func(p string) *httptest.ResponseRecorder {
		w := httptest.NewRecorder()
		s.rotas().ServeHTTP(w, httptest.NewRequest("GET", p, nil))
		return w
	}
	w := ver("/sala/BUIU-ABCDE")
	if w.Code != 200 || !strings.Contains(w.Header().Get("Content-Security-Policy"), "sha256-") {
		t.Error(w.Code, w.Header())
	}
	for _, p := range []string{"/api/info", "/portraits/", "/main.go", "/portraits/../index.html"} {
		if c := ver(p).Code; c == 200 {
			t.Errorf("%s respondeu %d", p, c)
		}
	}
}

// Atrás de uma hospedagem o Host interno pode ser outro: vale o endereço público.
func TestOrigemDoEnderecoPublico(t *testing.T) {
	s := novoServidor("https://show-do-buiu.onrender.com", true)
	for o, quer := range map[string]bool{"https://show-do-buiu.onrender.com": true, "https://outro.onrender.com": false, "https://": false} {
		r := httptest.NewRequest("GET", "/ws", nil)
		r.Host = "10.0.0.5:10000"
		r.Header.Set("Origin", o)
		if s.origemOK(r) != quer {
			t.Error(o)
		}
	}
}

func TestCenaSoParaQuemTemOJogo(t *testing.T) {
	_, addr := subir(t)
	h, r := sala(t, addr)
	pc, _ := ligar(t, addr, "")
	pc.manda(fmt.Sprintf(`{"type":"hello","role":"client","vista":true,"room":%q,"key":%q}`, r.Room, ana))
	j := pc.ate("joined")
	if e := h.ate("client_connected"); !e.Vista {
		t.Fatal("o jogo não soube que é um PC")
	}
	cel := entra(t, addr, r.Room, beto)
	cel.ate("joined")
	cel.manda(`{"type":"cena","payload":[["voz","speak",["oi"]]]}`) // celular não cria cena
	h.manda(`{"type":"cena","payload":[1]}`)
	h.manda(`{"type":"cena","target_client_id":"` + j.ClientID + `","payload":[2]}`)
	h.manda(`{"type":"state","payload":{}}`)
	if e, _ := pc.le(2 * time.Second); string(e.Payload) != "[1]" {
		t.Fatal(string(e.Payload))
	}
	if e, _ := pc.le(2 * time.Second); string(e.Payload) != "[2]" {
		t.Fatal(string(e.Payload))
	}
	if e, _ := cel.le(2 * time.Second); e.Type != "state" {
		t.Fatal("celular recebeu", e.Type)
	}
}
