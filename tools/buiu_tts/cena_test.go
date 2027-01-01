package main

import (
	"fmt"
	"net/http/httptest"
	"net/url"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"
	"testing"
)

// voz falsa: um apito de 1 s seguido de 0,8 s de silêncio, no mesmo formato da voz real
func apito(t *testing.T, hz int) []byte {
	t.Helper()
	if _, err := exec.LookPath("ffmpeg"); err != nil {
		t.Skip("sem ffmpeg")
	}
	f := filepath.Join(t.TempDir(), "a.mp3")
	out, err := exec.Command("ffmpeg", "-v", "error", "-f", "lavfi", "-i", fmt.Sprintf("sine=%d:r=24000:d=1,apad=pad_dur=0.8", hz),
		"-ac", "1", "-b:a", "96k", "-write_xing", "0", "-id3v2_version", "0", f).CombinedOutput()
	if err != nil {
		t.Fatalf("%v %s", err, out)
	}
	b, _ := os.ReadFile(f)
	return b
}

func duracao(t *testing.T, mp3 []byte) float64 {
	f := filepath.Join(t.TempDir(), "b.mp3")
	wav := f + ".wav"
	_ = os.WriteFile(f, mp3, 0o644)
	if out, err := exec.Command("ffmpeg", "-v", "error", "-xerror", "-i", f, wav).CombinedOutput(); err != nil {
		t.Fatalf("MP3 emendado não abre: %v %s", err, out)
	}
	out, _ := exec.Command("ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", wav).Output()
	d, _ := strconv.ParseFloat(strings.TrimSpace(string(out)), 64)
	return d
}

func TestSepararTrechos(t *testing.T) {
	ts := separarTrechos("{600}É... {900}{sussurro}a resposta... {1200}{vitoria}CERTA! {300}!", "suspense")
	if len(ts) != 3 || ts[0].tom != "suspense" || ts[0].pausa != 900 || ts[1].tom != "sussurro" || ts[2].texto != "CERTA!" {
		t.Fatalf("%+v", ts)
	}
	if got := semMarcas("{hype}Oi, {300}gente!"); got != "Oi, gente!" {
		t.Fatal(got)
	}
}

func TestEmendaComPausa(t *testing.T) {
	a := apito(t, 440)
	d1 := duracao(t, a)
	d := duracao(t, emendar([][]byte{a, a}, []trecho{{pausa: 1000}, {}}))
	t.Logf("um trecho %.2fs, dois com pausa de 1 s: %.2fs", d1, d)
	if d < 2.9 || d > 3.5 { // 1s + 1s de pausa + 1s, sem os 0,8 s mortos no fim
		t.Fatalf("duração %.2f", d)
	}
}

func TestServidor(t *testing.T) {
	a := apito(t, 330)
	cacheDir = t.TempDir()
	var vistos []string
	ch := make(chan string, 20)
	sintetizar = func(tx, voz, r, p, v string) ([]byte, error) { ch <- tx + "|" + r; return a, nil }
	defer func() { sintetizar = synthesizeEdgeTTS }()
	pede := func() *httptest.ResponseRecorder {
		w := httptest.NewRecorder()
		handleTTS(w, httptest.NewRequest("GET", "/tts?emocao=hype&voice=pt-BR-AntonioNeural&text="+url.QueryEscape("Valendo R$ 50.000! {500}{suspense}Será?"), nil))
		return w
	}
	w := pede()
	close(ch)
	for s := range ch {
		vistos = append(vistos, s)
	}
	if w.Code != 200 || len(vistos) != 2 || !strings.Contains(strings.Join(vistos, " "), "cinquenta mil reais!|+12%") || strings.Contains(strings.Join(vistos, ""), "{") {
		t.Fatalf("%d %v", w.Code, vistos)
	}
	if w = pede(); w.Header().Get("X-TTS-Cache") != "HIT" {
		t.Fatal("não usou o cache")
	}
}
