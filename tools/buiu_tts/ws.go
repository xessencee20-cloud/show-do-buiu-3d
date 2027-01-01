package main

import (
	"bufio"
	"bytes"
	"crypto/rand"
	"crypto/tls"
	"encoding/base64"
	"encoding/binary"
	"encoding/hex"
	"errors"
	"fmt"
	"html"
	"io"
	"net/http"
	"strings"
	"time"
)

type wsClient struct {
	conn *tls.Conn
	br   *bufio.Reader
	bw   *bufio.Writer
}

func dialEdgeWSS(clockSkew float64) (*wsClient, float64, error) {
	connID := randHex(16)
	muid := strings.ToUpper(randHex(16))
	gec := generateSecMsGecNow(clockSkew)
	path := fmt.Sprintf(
		"/consumer/speech/synthesize/readaloud/edge/v1?TrustedClientToken=%s&ConnectionId=%s&Sec-MS-GEC=%s&Sec-MS-GEC-Version=%s",
		trustedClientToken, connID, gec, secMsGecVersion,
	)

	conn, err := tls.Dial("tcp", "speech.platform.bing.com:443", &tls.Config{
		ServerName: "speech.platform.bing.com",
		MinVersion: tls.VersionTLS12,
	})
	if err != nil {
		return nil, clockSkew, err
	}
	_ = conn.SetDeadline(time.Now().Add(20 * time.Second))

	keyBytes := make([]byte, 16)
	_, _ = rand.Read(keyBytes)
	wsKey := base64.StdEncoding.EncodeToString(keyBytes)

	var req strings.Builder
	req.WriteString("GET " + path + " HTTP/1.1\r\n")
	req.WriteString("Host: speech.platform.bing.com\r\n")
	req.WriteString("Upgrade: websocket\r\n")
	req.WriteString("Connection: Upgrade\r\n")
	req.WriteString("Sec-WebSocket-Key: " + wsKey + "\r\n")
	req.WriteString("Sec-WebSocket-Version: 13\r\n")
	req.WriteString("Pragma: no-cache\r\n")
	req.WriteString("Cache-Control: no-cache\r\n")
	req.WriteString("Origin: chrome-extension://jdiccldimpdaibmpdkjnbmckianbfold\r\n")
	req.WriteString("User-Agent: Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/" + chromiumMajorVer + ".0.0.0 Safari/537.36 Edg/" + chromiumMajorVer + ".0.0.0\r\n")
	req.WriteString("Accept-Language: pt-BR,pt;q=0.9,en-US;q=0.8\r\n")
	req.WriteString("Cookie: muid=" + muid + ";\r\n\r\n")

	if _, err := conn.Write([]byte(req.String())); err != nil {
		_ = conn.Close()
		return nil, clockSkew, err
	}

	br := bufio.NewReader(conn)
	resp, err := http.ReadResponse(br, nil)
	if err != nil {
		_ = conn.Close()
		return nil, clockSkew, err
	}
	if resp.StatusCode != http.StatusSwitchingProtocols {
		newSkew := clockSkew
		if dateHdr := resp.Header.Get("Date"); dateHdr != "" {
			if srvTime, perr := http.ParseTime(dateHdr); perr == nil {
				newSkew = float64(srvTime.Unix() - time.Now().UTC().Unix())
			}
		}
		_ = conn.Close()
		return nil, newSkew, fmt.Errorf("edge websocket HTTP %d", resp.StatusCode)
	}

	return &wsClient{conn: conn, br: br, bw: bufio.NewWriter(conn)}, clockSkew, nil
}

func (c *wsClient) sendText(msg string) error {
	payload := []byte(msg)
	var hdr []byte
	hdr = append(hdr, 0x81) // FIN + text frame
	n := len(payload)
	switch {
	case n <= 125:
		hdr = append(hdr, byte(0x80|n))
	case n <= 65535:
		hdr = append(hdr, 0x80|126, byte(n>>8), byte(n))
	default:
		hdr = append(hdr, 0x80|127)
		var lbuf [8]byte
		binary.BigEndian.PutUint64(lbuf[:], uint64(n))
		hdr = append(hdr, lbuf[:]...)
	}
	var mask [4]byte
	_, _ = rand.Read(mask[:])
	hdr = append(hdr, mask[:]...)
	masked := make([]byte, n)
	for i := 0; i < n; i++ {
		masked[i] = payload[i] ^ mask[i%4]
	}
	if _, err := c.bw.Write(hdr); err != nil {
		return err
	}
	if _, err := c.bw.Write(masked); err != nil {
		return err
	}
	return c.bw.Flush()
}

func (c *wsClient) readFrame() (byte, []byte, error) {
	var h [2]byte
	if _, err := io.ReadFull(c.br, h[:]); err != nil {
		return 0, nil, err
	}
	opcode := h[0] & 0x0F
	masked := (h[1] & 0x80) != 0
	length := uint64(h[1] & 0x7F)
	if length == 126 {
		var ext [2]byte
		if _, err := io.ReadFull(c.br, ext[:]); err != nil {
			return 0, nil, err
		}
		length = uint64(binary.BigEndian.Uint16(ext[:]))
	} else if length == 127 {
		var ext [8]byte
		if _, err := io.ReadFull(c.br, ext[:]); err != nil {
			return 0, nil, err
		}
		length = binary.BigEndian.Uint64(ext[:])
	}
	var mask [4]byte
	if masked {
		if _, err := io.ReadFull(c.br, mask[:]); err != nil {
			return 0, nil, err
		}
	}
	if length > 16*1024*1024 {
		return 0, nil, errors.New("frame too large")
	}
	data := make([]byte, length)
	if _, err := io.ReadFull(c.br, data); err != nil {
		return 0, nil, err
	}
	if masked {
		for i := range data {
			data[i] ^= mask[i%4]
		}
	}
	return opcode, data, nil
}

func (c *wsClient) close() {
	_ = c.conn.Close()
}

func randHex(numBytes int) string {
	b := make([]byte, numBytes)
	_, _ = rand.Read(b)
	return hex.EncodeToString(b)
}

func edgeTimestamp() string {
	return time.Now().UTC().Format("Mon Jan 02 2006 15:04:05 GMT+0000 (Coordinated Universal Time)")
}

func synthesizeEdgeTTS(text, voice, rate, pitch, volume string) ([]byte, error) {
	var skew float64
	var lastErr error
	for attempt := 0; attempt < 3; attempt++ {
		var ws *wsClient
		var err error
		if attempt == 0 {
			ws = conexaoPronta()
		}
		if ws == nil {
			ws, skew, err = dialEdgeWSS(skew)
		}
		if err != nil {
			lastErr = err
			time.Sleep(150 * time.Millisecond)
			continue
		}
		_ = ws.conn.SetDeadline(time.Now().Add(20 * time.Second))
		audio, err := runEdgeSession(ws, text, voice, rate, pitch, volume)
		ws.close()
		if err == nil && len(audio) >= 256 {
			return audio, nil
		}
		lastErr = err
		time.Sleep(220 * time.Millisecond)
	}
	if lastErr == nil {
		lastErr = errors.New("edge-tts returned empty audio")
	}
	return nil, lastErr
}

func runEdgeSession(ws *wsClient, text, voice, rate, pitch, volume string) ([]byte, error) {
	ts := edgeTimestamp()
	cfgMsg := fmt.Sprintf(
		"X-Timestamp:%s\r\nContent-Type:application/json; charset=utf-8\r\nPath:speech.config\r\n\r\n"+
			"{\"context\":{\"synthesis\":{\"audio\":{\"metadataoptions\":{\"sentenceBoundaryEnabled\":\"false\",\"wordBoundaryEnabled\":\"false\"},\"outputFormat\":\"audio-24khz-96kbitrate-mono-mp3\"}}}}\r\n",
		ts,
	)
	if err := ws.sendText(cfgMsg); err != nil {
		return nil, err
	}

	reqID := randHex(16)
	escaped := html.EscapeString(text)
	ssml := fmt.Sprintf(
		"<speak version='1.0' xmlns='http://www.w3.org/2001/10/synthesis' xml:lang='pt-BR'>"+
			"<voice name='%s'><prosody pitch='%s' rate='%s' volume='%s'>%s</prosody></voice></speak>",
		voice, pitch, rate, volume, escaped,
	)
	ssmlMsg := fmt.Sprintf(
		"X-RequestId:%s\r\nContent-Type:application/ssml+xml\r\nX-Timestamp:%sZ\r\nPath:ssml\r\n\r\n%s",
		reqID, ts, ssml,
	)
	if err := ws.sendText(ssmlMsg); err != nil {
		return nil, err
	}

	var out bytes.Buffer
	for {
		op, data, err := ws.readFrame()
		if err != nil {
			if out.Len() >= 256 {
				return out.Bytes(), nil
			}
			return nil, err
		}
		switch op {
		case 1: // text frame
			if bytes.Contains(data, []byte("Path:turn.end")) {
				return out.Bytes(), nil
			}
		case 2: // binary audio frame: 2-byte big-endian header length + header + mp3 payload
			if len(data) > 2 {
				hdrLen := int(binary.BigEndian.Uint16(data[0:2]))
				if 2+hdrLen < len(data) {
					hdr := data[2 : 2+hdrLen]
					if bytes.Contains(hdr, []byte("Path:audio")) {
						out.Write(data[2+hdrLen:])
					}
				}
			}
		case 8: // close
			return out.Bytes(), nil
		}
	}
}
