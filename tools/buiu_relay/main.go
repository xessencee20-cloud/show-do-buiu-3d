package main

import (
	"crypto/rand"
	"embed"
	"encoding/json"
	"flag"
	"fmt"
	"io/fs"
	"log"
	"math/big"
	"net"
	"net/http"
	"os"
	"strings"
	"sync"
	"time"
)

//go:embed web/* web/portraits/*
var webFS embed.FS

type Envelope struct {
	Type           string          `json:"type"`
	Room           string          `json:"room,omitempty"`
	ClientID       string          `json:"client_id,omitempty"`
	TargetClientID string          `json:"target_client_id,omitempty"`
	Action         string          `json:"action,omitempty"`
	Payload        json.RawMessage `json:"payload,omitempty"`
	JoinURL        string          `json:"join_url,omitempty"`
	LanIPs         []string        `json:"lan_ips,omitempty"`
	Error          string          `json:"error,omitempty"`
}

type Room struct {
	mu           sync.Mutex
	Code         string
	Host         *WSConn
	Clients      map[string]*WSConn
	LastState    []byte // cached JSON envelope {"type":"state",...}
	PrivateState map[string][]byte
	CreatedAt    time.Time
	UpdatedAt    time.Time
}

type Hub struct {
	mu    sync.RWMutex
	rooms map[string]*Room
}

func newHub() *Hub {
	return &Hub{rooms: make(map[string]*Room)}
}

const roomAlphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

func randomCode() string {
	var b strings.Builder
	b.WriteString("BUIU-")
	for i := 0; i < 4; i++ {
		n, err := rand.Int(rand.Reader, big.NewInt(int64(len(roomAlphabet))))
		if err != nil {
			b.WriteByte('7')
			continue
		}
		b.WriteByte(roomAlphabet[n.Int64()])
	}
	return b.String()
}

func normalizeRoomCode(raw string) string {
	s := strings.ToUpper(strings.TrimSpace(raw))
	s = strings.ReplaceAll(s, " ", "")
	if len(s) == 4 && !strings.HasPrefix(s, "BUIU-") {
		s = "BUIU-" + s
	}
	return s
}

func (h *Hub) createOrAttachHost(reqCode string, conn *WSConn) *Room {
	h.mu.Lock()
	defer h.mu.Unlock()

	rawReq := strings.TrimSpace(reqCode)
	var code string
	if rawReq == "" || strings.EqualFold(rawReq, "AUTO") {
		for {
			c := randomCode()
			if _, exists := h.rooms[c]; !exists {
				code = c
				break
			}
		}
	} else {
		code = normalizeRoomCode(rawReq)
	}

	room, ok := h.rooms[code]
	if !ok {
		room = &Room{
			Code:         code,
			Clients:      make(map[string]*WSConn),
			PrivateState: make(map[string][]byte),
			CreatedAt:    time.Now(),
			UpdatedAt:    time.Now(),
		}
		h.rooms[code] = room
	}

	room.mu.Lock()
	if room.Host != nil && room.Host != conn {
		_ = room.Host.Close()
	}
	room.Host = conn
	room.UpdatedAt = time.Now()
	room.mu.Unlock()
	return room
}

func (h *Hub) getRoom(code string) *Room {
	h.mu.RLock()
	defer h.mu.RUnlock()
	return h.rooms[normalizeRoomCode(code)]
}

func (h *Hub) cleanupLoop() {
	ticker := time.NewTicker(2 * time.Minute)
	defer ticker.Stop()
	for range ticker.C {
		h.mu.Lock()
		now := time.Now()
		for code, r := range h.rooms {
			r.mu.Lock()
			empty := r.Host == nil && len(r.Clients) == 0 && now.Sub(r.UpdatedAt) > 15*time.Minute
			r.mu.Unlock()
			if empty {
				delete(h.rooms, code)
			}
		}
		h.mu.Unlock()
	}
}

func detectLanIPs() []string {
	var ips []string
	ifaces, err := net.Interfaces()
	if err != nil {
		return ips
	}
	for _, iface := range ifaces {
		if (iface.Flags&net.FlagUp) == 0 || (iface.Flags&net.FlagLoopback) != 0 {
			continue
		}
		addrs, err := iface.Addrs()
		if err != nil {
			continue
		}
		for _, a := range addrs {
			ipNet, ok := a.(*net.IPNet)
			if !ok || ipNet.IP == nil {
				continue
			}
			v4 := ipNet.IP.To4()
			if v4 == nil || v4.IsLoopback() || v4.IsLinkLocalUnicast() {
				continue
			}
			ips = append(ips, v4.String())
		}
	}
	return ips
}

func buildJoinURL(r *http.Request, code string, publicBase string) string {
	if publicBase != "" {
		return strings.TrimRight(publicBase, "/") + "/sala/" + code
	}
	proto := r.Header.Get("X-Forwarded-Proto")
	if proto == "" {
		if r.TLS != nil {
			proto = "https"
		} else {
			proto = "http"
		}
	}
	host := r.Host
	// If host connected via 127.0.0.1 locally, prefer LAN IPv4 so friends on Wi-Fi/Radmin can open it directly
	if strings.HasPrefix(host, "127.0.0.1:") || strings.HasPrefix(host, "localhost:") {
		_, port, err := net.SplitHostPort(host)
		if err == nil {
			if lans := detectLanIPs(); len(lans) > 0 {
				host = net.JoinHostPort(lans[0], port)
			}
		}
	}
	return fmt.Sprintf("%s://%s/sala/%s", proto, host, code)
}

func sendJSON(conn *WSConn, env Envelope) {
	if conn == nil {
		return
	}
	b, err := json.Marshal(env)
	if err != nil {
		return
	}
	_ = conn.WriteText(b)
}

func main() {
	portFlag := flag.String("port", "", "Port to listen on (defaults to PORT env or 18770)")
	publicBaseFlag := flag.String("public-url", "", "Public base URL for join links")
	flag.Parse()

	port := strings.TrimSpace(*portFlag)
	if port == "" {
		port = strings.TrimSpace(os.Getenv("PORT"))
	}
	if port == "" {
		port = "18770"
	}
	publicBase := strings.TrimSpace(*publicBaseFlag)
	if publicBase == "" {
		publicBase = strings.TrimSpace(os.Getenv("PUBLIC_BASE_URL"))
	}

	hub := newHub()
	go hub.cleanupLoop()

	webSub, err := fs.Sub(webFS, "web")
	if err != nil {
		log.Fatalf("embed web sub fs: %v", err)
	}
	indexHTML, err := fs.ReadFile(webSub, "index.html")
	if err != nil {
		log.Fatalf("embed index.html: %v", err)
	}

	mux := http.NewServeMux()

	mux.HandleFunc("/health", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("Access-Control-Allow-Origin", "*")
		_, _ = w.Write([]byte(`{"ok":true,"service":"show-do-buiu-relay","version":"3.8.0"}`))
	})

	mux.HandleFunc("/api/info", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("Access-Control-Allow-Origin", "*")
		resp := map[string]any{
			"ok":      true,
			"port":    port,
			"lan_ips": detectLanIPs(),
		}
		_ = json.NewEncoder(w).Encode(resp)
	})

	mux.Handle("/portraits/", http.StripPrefix("/", http.FileServer(http.FS(webSub))))

	mux.HandleFunc("/ws", func(w http.ResponseWriter, r *http.Request) {
		role := strings.ToLower(strings.TrimSpace(r.URL.Query().Get("role")))
		roomCode := strings.TrimSpace(r.URL.Query().Get("room"))
		clientID := strings.TrimSpace(r.URL.Query().Get("client_id"))

		conn, err := UpgradeWebSocket(w, r)
		if err != nil {
			http.Error(w, err.Error(), http.StatusBadRequest)
			return
		}
		defer conn.Close()

		// Keepalive ping loop (prevents Cloud Run / mobile proxies from dropping idle sockets)
		stopPing := make(chan struct{})
		defer close(stopPing)
		go func() {
			t := time.NewTicker(25 * time.Second)
			defer t.Stop()
			for {
				select {
				case <-t.C:
					if err := conn.WriteControl(0x9, []byte("hb")); err != nil {
						return
					}
				case <-stopPing:
					return
				}
			}
		}()

		if role == "host" {
			room := hub.createOrAttachHost(roomCode, conn)
			joinURL := buildJoinURL(r, room.Code, publicBase)
			sendJSON(conn, Envelope{
				Type:    "room_created",
				Room:    room.Code,
				JoinURL: joinURL,
				LanIPs:  detectLanIPs(),
			})
			log.Printf("[HOST] Sala %s conectada (%s)", room.Code, joinURL)

			// Notify host of any clients already waiting in the room
			room.mu.Lock()
			for cid := range room.Clients {
				sendJSON(conn, Envelope{Type: "client_connected", Room: room.Code, ClientID: cid})
			}
			room.mu.Unlock()

			for {
				raw, err := conn.ReadText()
				if err != nil {
					break
				}
				var env Envelope
				if err := json.Unmarshal(raw, &env); err != nil {
					continue
				}
				room.mu.Lock()
				room.UpdatedAt = time.Now()
				switch env.Type {
				case "state":
					room.LastState = raw
					for _, cli := range room.Clients {
						_ = cli.WriteText(raw)
					}
				case "private_state":
					if env.TargetClientID != "" {
						room.PrivateState[env.TargetClientID] = raw
						if cli, ok := room.Clients[env.TargetClientID]; ok {
							_ = cli.WriteText(raw)
						}
					}
				case "kick_client":
					if cli, ok := room.Clients[env.TargetClientID]; ok {
						sendJSON(cli, Envelope{Type: "kicked", Error: "Você foi removido pelo Host."})
						_ = cli.Close()
						delete(room.Clients, env.TargetClientID)
					}
				}
				room.mu.Unlock()
			}

			room.mu.Lock()
			if room.Host == conn {
				room.Host = nil
				for _, cli := range room.Clients {
					sendJSON(cli, Envelope{Type: "host_disconnected", Room: room.Code})
				}
			}
			room.UpdatedAt = time.Now()
			room.mu.Unlock()
			log.Printf("[HOST] Sala %s desconectada", room.Code)
			return
		}

		// Client (Browser / Mobile Controller)
		room := hub.getRoom(roomCode)
		if room == nil {
			sendJSON(conn, Envelope{Type: "error", Error: "Sala não encontrada. Confira o código (ex.: BUIU-4829) e se o Host abriu a sala!"})
			return
		}
		if clientID == "" {
			clientID = "cli_" + strings.ToLower(strings.TrimPrefix(randomCode(), "BUIU-")) + fmt.Sprintf("_%d", time.Now().UnixNano()%10000)
		}

		room.mu.Lock()
		if old, exists := room.Clients[clientID]; exists && old != conn {
			_ = old.Close()
		}
		room.Clients[clientID] = conn
		room.UpdatedAt = time.Now()
		lastState := room.LastState
		privState := room.PrivateState[clientID]
		hostConn := room.Host
		room.mu.Unlock()

		sendJSON(conn, Envelope{Type: "joined", Room: room.Code, ClientID: clientID})
		if len(lastState) > 0 {
			_ = conn.WriteText(lastState)
		}
		if len(privState) > 0 {
			_ = conn.WriteText(privState)
		}
		sendJSON(hostConn, Envelope{Type: "client_connected", Room: room.Code, ClientID: clientID})
		log.Printf("[CLIENT %s] entrou na sala %s", clientID, room.Code)

		for {
			raw, err := conn.ReadText()
			if err != nil {
				break
			}
			var env Envelope
			if err := json.Unmarshal(raw, &env); err != nil {
				continue
			}
			env.ClientID = clientID
			env.Room = room.Code
			fwd, err := json.Marshal(env)
			if err != nil {
				continue
			}
			room.mu.Lock()
			room.UpdatedAt = time.Now()
			hConn := room.Host
			room.mu.Unlock()
			if hConn != nil {
				_ = hConn.WriteText(fwd)
			}
		}

		room.mu.Lock()
		if room.Clients[clientID] == conn {
			delete(room.Clients, clientID)
			hConn := room.Host
			room.UpdatedAt = time.Now()
			room.mu.Unlock()
			sendJSON(hConn, Envelope{Type: "client_disconnected", Room: room.Code, ClientID: clientID})
		} else {
			room.mu.Unlock()
		}
		log.Printf("[CLIENT %s] saiu da sala %s", clientID, room.Code)
	})

	serveController := func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "text/html; charset=utf-8")
		w.Header().Set("Cache-Control", "no-store")
		_, _ = w.Write(indexHTML)
	}
	mux.HandleFunc("/sala/", serveController)
	mux.HandleFunc("/", serveController)

	addr := ":" + port
	log.Printf("SHOW DO BUIU 3D — Servidor Jackbox Relay v3.8.0 ouvindo em http://0.0.0.0%s", addr)
	if lans := detectLanIPs(); len(lans) > 0 {
		log.Printf("IPs locais detectados: %s", strings.Join(lans, ", "))
	}
	server := &http.Server{
		Addr:              addr,
		Handler:           mux,
		ReadHeaderTimeout: 10 * time.Second,
	}
	if err := server.ListenAndServe(); err != nil {
		log.Fatalf("server error: %v", err)
	}
}
