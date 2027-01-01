package main

import (
	"bufio"
	"crypto/sha1"
	"encoding/base64"
	"encoding/binary"
	"errors"
	"io"
	"net"
	"net/http"
	"strings"
	"sync"
	"time"
)

const wsGUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"

// WSConn implements a minimal, spec-compliant RFC 6455 server-side WebSocket connection
// using 100% Go standard library (zero external dependencies).
type WSConn struct {
	conn   net.Conn
	br     *bufio.Reader
	wmu    sync.Mutex
	closed bool

	// MaxMsg é o tamanho máximo de uma mensagem recebida, já somados os fragmentos.
	MaxMsg int
	Vista  bool
	fila   chan []byte
	fim    chan struct{}
}

func UpgradeWebSocket(w http.ResponseWriter, r *http.Request) (*WSConn, error) {
	if !strings.EqualFold(r.Header.Get("Upgrade"), "websocket") {
		return nil, errors.New("missing Upgrade: websocket header")
	}
	key := strings.TrimSpace(r.Header.Get("Sec-WebSocket-Key"))
	if key == "" {
		return nil, errors.New("missing Sec-WebSocket-Key")
	}
	hj, ok := w.(http.Hijacker)
	if !ok {
		return nil, errors.New("http.Hijacker not supported")
	}
	conn, rw, err := hj.Hijack()
	if err != nil {
		return nil, err
	}

	h := sha1.New()
	_, _ = h.Write([]byte(key + wsGUID))
	accept := base64.StdEncoding.EncodeToString(h.Sum(nil))

	resp := "HTTP/1.1 101 Switching Protocols\r\n" +
		"Upgrade: websocket\r\n" +
		"Connection: Upgrade\r\n" +
		"Sec-WebSocket-Accept: " + accept + "\r\n\r\n"
	if _, err := rw.WriteString(resp); err != nil {
		_ = conn.Close()
		return nil, err
	}
	if err := rw.Flush(); err != nil {
		_ = conn.Close()
		return nil, err
	}
	c := &WSConn{conn: conn, br: rw.Reader, MaxMsg: 4096, fila: make(chan []byte, 64), fim: make(chan struct{})}
	go c.escrever()
	return c, nil
}

// escrever é a única rotina que envia textos: um celular lento nunca segura a sala.
func (c *WSConn) escrever() {
	for {
		select {
		case b := <-c.fila:
			if c.writeFrame(0x1, b) != nil {
				_ = c.Close()
				return
			}
		case <-c.fim:
			return
		}
	}
}

// Enviar põe a mensagem na fila; se o outro lado parou de ler, a conexão é encerrada.
func (c *WSConn) Enviar(b []byte) {
	select {
	case c.fila <- b:
	case <-c.fim:
	default:
		_ = c.Close()
	}
}

// EncerrarCom envia uma última mensagem e fecha.
func (c *WSConn) EncerrarCom(b []byte) {
	_ = c.writeFrame(0x1, b)
	// O jogo descarta o que não leu quando a conexão fecha: dá um instante para o aviso chegar
	time.Sleep(400 * time.Millisecond)
	_ = c.writeFrame(0x8, []byte{0x03, 0xE8})
	_ = c.Close()
}

// Sem nenhum sinal de vida (o navegador responde aos pings) por este tempo, a conexão cai.
const silencioMax = 70 * time.Second

func (c *WSConn) ReadText() ([]byte, error) {
	var msgBuf []byte
	var msgOp byte
	for {
		_ = c.conn.SetReadDeadline(time.Now().Add(silencioMax))
		hdr := make([]byte, 2)
		if _, err := io.ReadFull(c.br, hdr); err != nil {
			return nil, err
		}
		fin := (hdr[0] & 0x80) != 0
		op := hdr[0] & 0x0F
		masked := (hdr[1] & 0x80) != 0
		plen := uint64(hdr[1] & 0x7F)

		switch plen {
		case 126:
			ext := make([]byte, 2)
			if _, err := io.ReadFull(c.br, ext); err != nil {
				return nil, err
			}
			plen = uint64(binary.BigEndian.Uint16(ext))
		case 127:
			ext := make([]byte, 8)
			if _, err := io.ReadFull(c.br, ext); err != nil {
				return nil, err
			}
			plen = binary.BigEndian.Uint64(ext)
		}
		if hdr[0]&0x70 != 0 {
			return nil, errors.New("bits reservados")
		}
		if !masked {
			return nil, errors.New("quadro de cliente sem máscara")
		}
		if op >= 0x8 && (plen > 125 || !fin) {
			return nil, errors.New("quadro de controle inválido")
		}
		if plen > uint64(c.MaxMsg) || uint64(len(msgBuf))+plen > uint64(c.MaxMsg) {
			return nil, errors.New("mensagem grande demais")
		}

		var maskKey [4]byte
		if masked {
			if _, err := io.ReadFull(c.br, maskKey[:]); err != nil {
				return nil, err
			}
		}

		payload := make([]byte, plen)
		if plen > 0 {
			if _, err := io.ReadFull(c.br, payload); err != nil {
				return nil, err
			}
			if masked {
				for i := range payload {
					payload[i] ^= maskKey[i%4]
				}
			}
		}

		switch op {
		case 0x8: // Close
			_ = c.WriteControl(0x8, nil)
			return nil, io.EOF
		case 0x9: // Ping -> reply Pong
			_ = c.WriteControl(0xA, payload)
			continue
		case 0xA: // Pong
			continue
		case 0x1, 0x2: // Text or Binary
			if msgOp != 0 {
				return nil, errors.New("fragmento fora de ordem")
			}
			msgOp = op
			msgBuf = append(msgBuf[:0], payload...)
			if fin {
				return msgBuf, nil
			}
		case 0x0: // Continuation
			if msgOp == 0 {
				return nil, errors.New("unexpected continuation frame")
			}
			msgBuf = append(msgBuf, payload...)
			if fin {
				return msgBuf, nil
			}
		default:
			return nil, errors.New("tipo de quadro desconhecido")
		}
	}
}

func (c *WSConn) WriteControl(op byte, payload []byte) error {
	return c.writeFrame(op, payload)
}

func (c *WSConn) writeFrame(op byte, data []byte) error {
	c.wmu.Lock()
	defer c.wmu.Unlock()
	if c.closed {
		return errors.New("connection closed")
	}
	_ = c.conn.SetWriteDeadline(time.Now().Add(10 * time.Second))
	var hdr [10]byte
	hdr[0] = 0x80 | (op & 0x0F)
	n := len(data)
	hlen := 2
	switch {
	case n < 126:
		hdr[1] = byte(n)
	case n <= 65535:
		hdr[1] = 126
		binary.BigEndian.PutUint16(hdr[2:4], uint16(n))
		hlen = 4
	default:
		hdr[1] = 127
		binary.BigEndian.PutUint64(hdr[2:10], uint64(n))
		hlen = 10
	}
	if _, err := c.conn.Write(hdr[:hlen]); err != nil {
		return err
	}
	if n > 0 {
		if _, err := c.conn.Write(data); err != nil {
			return err
		}
	}
	return nil
}

func (c *WSConn) Close() error {
	c.wmu.Lock()
	if c.closed {
		c.wmu.Unlock()
		return nil
	}
	c.closed = true
	close(c.fim)
	c.wmu.Unlock()
	return c.conn.Close()
}
