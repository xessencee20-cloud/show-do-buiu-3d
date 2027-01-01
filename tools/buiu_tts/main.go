package main

import (
	"bytes"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"flag"
	"fmt"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"runtime"
	"strconv"
	"strings"
	"sync"
	"time"
)

const defaultVoice = "pt-BR-ThalitaMultilingualNeural"

var allowedVoices = map[string]string{
	"pt-BR-AntonioNeural":              "Antônio (Apresentador Clássico PT-BR)",
	"pt-BR-ThalitaMultilingualNeural":  "Thalita HD (Multilíngue Natural PT-BR)",
	"en-US-AndrewMultilingualNeural":   "Andrew HD (Apresentador Masculino Multilíngue)",
	"en-US-BrianMultilingualNeural":    "Brian HD (Descontraído Multilíngue)",
	"fr-FR-RemyMultilingualNeural":     "Remy HD (Voz Grave de Auditório Multilíngue)",
	"it-IT-GiuseppeMultilingualNeural": "Giuseppe HD (Apresentador Empolgado Multilíngue)",
	"de-DE-FlorianMultilingualNeural":  "Florian HD (Locutor de Estúdio Multilíngue)",
	"pt-BR-FranciscaNeural":            "Francisca (Apresentadora PT-BR)",
	"en-US-AvaMultilingualNeural":      "Ava HD (Expressiva Multilíngue)",
}

var (
	cacheDir   string
	piperExe   string
	piperModel string
	keyMu      sync.Mutex
	locks      = map[string]*sync.Mutex{}
	reMoney    = regexp.MustCompile(`R\$\s*([0-9][0-9\.]*)`)
	rePercent  = regexp.MustCompile(`(\d+)%`)
	reHashNum  = regexp.MustCompile(`#(\d+)`)
	reParenA   = regexp.MustCompile(`(\p{L}+)\(a\)`)
	reParenS   = regexp.MustCompile(`(\p{L}+)\(s\)`)
)

func lockFor(key string) *sync.Mutex {
	keyMu.Lock()
	defer keyMu.Unlock()
	m, ok := locks[key]
	if !ok {
		m = &sync.Mutex{}
		locks[key] = m
	}
	return m
}

func numberToPTBR(n int) string {
	if n == 0 {
		return "zero"
	}
	if n < 0 {
		return "menos " + numberToPTBR(-n)
	}
	if n >= 1000000 {
		m := n / 1000000
		rem := n % 1000000
		mWord := "um milhão"
		if m > 1 {
			mWord = numberToPTBR(m) + " milhões"
		}
		if rem == 0 {
			return mWord
		}
		if rem < 100 || rem%1000 == 0 {
			return mWord + " e " + numberToPTBR(rem)
		}
		return mWord + ", " + numberToPTBR(rem)
	}
	if n >= 1000 {
		k := n / 1000
		rem := n % 1000
		kWord := "mil"
		if k > 1 {
			kWord = numberToPTBR(k) + " mil"
		}
		if rem == 0 {
			return kWord
		}
		if rem < 100 || rem%100 == 0 {
			return kWord + " e " + numberToPTBR(rem)
		}
		return kWord + ", " + numberToPTBR(rem)
	}
	if n == 100 {
		return "cem"
	}
	hundreds := []string{"", "cento", "duzentos", "trezentos", "quatrocentos", "quinhentos", "seiscentos", "setecentos", "oitocentos", "novecentos"}
	tens := []string{"", "", "vinte", "trinta", "quarenta", "cinquenta", "sessenta", "setenta", "oitenta", "noventa"}
	teens := []string{"dez", "onze", "doze", "treze", "catorze", "quinze", "dezesseis", "dezessete", "dezoito", "dezenove"}
	units := []string{"", "um", "dois", "três", "quatro", "cinco", "seis", "sete", "oito", "nove"}

	var parts []string
	if n >= 100 {
		parts = append(parts, hundreds[n/100])
		n %= 100
	}
	if n >= 20 {
		parts = append(parts, tens[n/10])
		n %= 10
		if n > 0 {
			parts = append(parts, units[n])
		}
	} else if n >= 10 {
		parts = append(parts, teens[n-10])
	} else if n > 0 {
		parts = append(parts, units[n])
	}
	return strings.Join(parts, " e ")
}

func moneyToPTBR(val int) string {
	if val == 0 {
		return "zero reais"
	}
	if val == 1 {
		return "um real"
	}
	if val >= 1000000 && val%1000000 == 0 {
		return numberToPTBR(val) + " de reais"
	}
	return numberToPTBR(val) + " reais"
}

func naturalizeSpeechPTBR(raw string) string {
	s := strings.TrimSpace(raw)
	if s == "" {
		return s
	}
	// Converte valores monetários R$ 150.000 -> "cento e cinquenta mil reais"
	s = reMoney.ReplaceAllStringFunc(s, func(match string) string {
		sub := reMoney.FindStringSubmatch(match)
		if len(sub) < 2 {
			return match
		}
		digits := strings.ReplaceAll(sub[1], ".", "")
		v, err := strconv.Atoi(digits)
		if err != nil {
			return match
		}
		return moneyToPTBR(v)
	})
	// Converte porcentagens e marcadores #N
	s = rePercent.ReplaceAllString(s, "$1 por cento")
	s = reHashNum.ReplaceAllString(s, "número $1")
	// Limpa flexões truncadas que deixam TTS robótico: "o(a)", "famoso(a)", "do(a)"
	s = reParenA.ReplaceAllString(s, "$1")
	s = reParenS.ReplaceAllString(s, "$1")
	// Substitui separadores visuais por pausas naturais de fala
	repl := strings.NewReplacer(
		"região/continente", "região ou continente",
		" • ", ", ",
		" — ", ", ",
		" | ", ", ",
		"...", "... ",
		"“", "",
		"”", "",
		"'", "",
		"\"", "",
	)
	s = repl.Replace(s)
	// Compacta espaços múltiplos
	s = strings.Join(strings.Fields(s), " ")
	return s
}

func resolvePaths() {
	exePath, _ := os.Executable()
	exeDir := filepath.Dir(exePath)

	if localApp := os.Getenv("LOCALAPPDATA"); localApp != "" {
		cacheDir = filepath.Join(localApp, "ShowDoBuiu", "tts_cache_v6")
	} else {
		home, _ := os.UserHomeDir()
		cacheDir = filepath.Join(home, ".cache", "show_do_buiu", "tts_cache_v6")
	}
	_ = os.MkdirAll(cacheDir, 0o755)

	piperName := "piper"
	if runtime.GOOS == "windows" {
		piperName = "piper.exe"
	}
	for _, c := range []string{
		filepath.Join(exeDir, "piper", piperName),
		filepath.Join(exeDir, piperName),
	} {
		if st, err := os.Stat(c); err == nil && !st.IsDir() {
			piperExe = c
			break
		}
	}
	modelos := []string{
		filepath.Join(exeDir, "piper", "pt_BR-faber-medium.onnx"),
		filepath.Join(exeDir, "pt_BR-faber-medium.onnx"),
	}
	// Instalador novo: qualquer voz que estiver na pasta do Piper serve de reserva
	outros, _ := filepath.Glob(filepath.Join(exeDir, "piper", "*.onnx"))
	for _, m := range append(modelos, outros...) {
		if st, err := os.Stat(m); err == nil && !st.IsDir() {
			piperModel = m
			break
		}
	}
}

func synthesizePiperOffline(text string) ([]byte, error) {
	if piperExe == "" || piperModel == "" {
		return nil, fmt.Errorf("piper offline não encontrado")
	}
	tmpWav := filepath.Join(cacheDir, "tmp_"+randHex(8)+".wav")
	defer os.Remove(tmpWav)

	cmd := exec.Command(piperExe, "--model", piperModel, "--output_file", tmpWav)
	hideConsoleWindow(cmd)
	cmd.Stdin = bytes.NewBufferString(text + "\n")
	if out, err := cmd.CombinedOutput(); err != nil {
		return nil, fmt.Errorf("piper erro: %v (%s)", err, string(out))
	}
	return os.ReadFile(tmpWav)
}

func handleHealth(w http.ResponseWriter, _ *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	_ = json.NewEncoder(w).Encode(map[string]any{
		"status":       "ok",
		"engine":       "edge-tts-hd+piper",
		"defaultVoice": defaultVoice,
		"piperOffline": piperExe != "" && piperModel != "",
		"cacheDir":     cacheDir,
	})
}

func handleTTS(w http.ResponseWriter, r *http.Request) {
	rawText := strings.TrimSpace(r.URL.Query().Get("text"))
	if rawText == "" {
		http.Error(w, "texto vazio", http.StatusBadRequest)
		return
	}
	if len([]rune(rawText)) > 1100 {
		rawText = string([]rune(rawText)[:1100])
	}
	text := naturalizeSpeechPTBR(semMarcas(rawText))
	if text == "" {
		http.Error(w, "texto vazio", http.StatusBadRequest)
		return
	}
	voice := strings.TrimSpace(r.URL.Query().Get("voice"))
	forceOffline := r.URL.Query().Get("offline") == "1" || voice == "piper-offline"
	if !forceOffline {
		if _, ok := allowedVoices[voice]; !ok {
			voice = defaultVoice
		}
	}

	rate := strings.TrimSpace(r.URL.Query().Get("rate"))
	pitch := strings.TrimSpace(r.URL.Query().Get("pitch"))
	emocao := strings.TrimSpace(r.URL.Query().Get("emocao"))
	if emocao == "" {
		emocao = strings.TrimSpace(r.URL.Query().Get("mood"))
	}
	trechos := separarTrechos(rawText, emocao)
	key := chaveCache(voice, emocao, rate, pitch, rawText)
	mp3Path := filepath.Join(cacheDir, key+".mp3")
	wavPath := filepath.Join(cacheDir, key+".wav")

	if !forceOffline {
		if data, err := os.ReadFile(mp3Path); err == nil && len(data) > 256 {
			w.Header().Set("Content-Type", "audio/mpeg")
			w.Header().Set("X-TTS-Engine", "edge-tts-hd")
			w.Header().Set("X-TTS-Voice", voice)
			w.Header().Set("X-TTS-Cache", "HIT")
			w.Header().Set("X-TTS-Inicio", strconv.Itoa(inicioMudo(data)))
			_, _ = w.Write(data)
			return
		}
	}
	if forceOffline {
		if data, err := os.ReadFile(wavPath); err == nil && len(data) > 256 {
			w.Header().Set("Content-Type", "audio/wav")
			w.Header().Set("X-TTS-Engine", "piper-offline")
			w.Header().Set("X-TTS-Cache", "HIT")
			_, _ = w.Write(data)
			return
		}
	}

	vagas := vagasAoVivo
	if r.URL.Query().Get("antes") == "1" {
		vagas = vagasAntes
	}
	mu := lockFor(key)
	mu.Lock()
	defer mu.Unlock()

	// Outra chamada pode ter acabado de gravar esta mesma fala
	if data, err := os.ReadFile(mp3Path); err == nil && len(data) > 256 && !forceOffline {
		w.Header().Set("Content-Type", "audio/mpeg")
		w.Header().Set("X-TTS-Engine", "edge-tts-hd")
		w.Header().Set("X-TTS-Voice", voice)
		w.Header().Set("X-TTS-Cache", "HIT")
		w.Header().Set("X-TTS-Inicio", strconv.Itoa(inicioMudo(data)))
		_, _ = w.Write(data)
		return
	}

	// 1. Tenta Edge-TTS HD na voz escolhida, com fallback automático online
	if !forceOffline {
		tryVoices := []string{voice}
		if voice != defaultVoice {
			tryVoices = append(tryVoices, defaultVoice)
		}
		if voice != "pt-BR-AntonioNeural" {
			tryVoices = append(tryVoices, "pt-BR-AntonioNeural")
		}
		for _, tv := range tryVoices {
			if audio, err := sintetizarCena(trechos, tv, rate, pitch, vagas); err == nil && len(audio) > 256 {
				_ = os.WriteFile(mp3Path, audio, 0o644)
				w.Header().Set("Content-Type", "audio/mpeg")
				w.Header().Set("X-TTS-Engine", "edge-tts-hd")
				w.Header().Set("X-TTS-Voice", tv)
				w.Header().Set("X-TTS-Cache", "MISS")
				w.Header().Set("X-TTS-Inicio", strconv.Itoa(inicioMudo(audio)))
				_, _ = w.Write(audio)
				return
			}
		}
	}

	// 2. Fallback de emergência 100% offline via Piper TTS (somente se sem internet — sinalizado no header!)
	if wavData, err := os.ReadFile(wavPath); err == nil && len(wavData) > 256 {
		w.Header().Set("Content-Type", "audio/wav")
		w.Header().Set("X-TTS-Engine", "piper-offline")
		w.Header().Set("X-TTS-Cache", "HIT")
		_, _ = w.Write(wavData)
		return
	}
	wavData, err := synthesizePiperOffline(text)
	if err != nil {
		http.Error(w, "falha Edge-TTS e Piper offline: "+err.Error(), http.StatusBadGateway)
		return
	}
	_ = os.WriteFile(wavPath, wavData, 0o644)
	w.Header().Set("Content-Type", "audio/wav")
	w.Header().Set("X-TTS-Engine", "piper-offline")
	w.Header().Set("X-TTS-Cache", "MISS")
	_, _ = w.Write(wavData)
}

func chaveCache(voz, tom, rate, pitch, texto string) string {
	sum := sha256.Sum256([]byte(fmt.Sprintf("v6|%s|%s|%s|%s|%s", voz, tom, rate, pitch, texto)))
	return hex.EncodeToString(sum[:14])
}

func main() {
	port := flag.Int("port", 18765, "HTTP port")
	parentPID := flag.Int("parent-pid", 0, "Optional parent game PID to monitor")
	testText := flag.String("test", "", "Synthesize one phrase and exit")
	testVoice := flag.String("voice", defaultVoice, "Voice for --test")
	testRate := flag.String("rate", "", "Rate for --test (e.g. +12%, -8%)")
	testPitch := flag.String("pitch", "", "Pitch for --test (e.g. +4Hz, -2Hz)")
	testTom := flag.String("tom", "normal", "Tom inicial para --test")
	testOut := flag.String("out", "", "Optional MP3 output path for --test")
	flag.Parse()

	resolvePaths()

	if *testText != "" {
		audio, err := sintetizarCena(separarTrechos(*testText, *testTom), *testVoice, *testRate, *testPitch, vagasAoVivo)
		if err != nil {
			fmt.Fprintf(os.Stderr, "EDGE_ERR: %v\n", err)
			os.Exit(1)
		}
		if *testOut != "" {
			if werr := os.WriteFile(*testOut, audio, 0o644); werr != nil {
				fmt.Fprintf(os.Stderr, "WRITE_ERR: %v\n", werr)
				os.Exit(1)
			}
		}
		fmt.Printf("EDGE_OK voice=%s rate=%s pitch=%s bytes=%d\n", *testVoice, *testRate, *testPitch, len(audio))
		return
	}

	if *parentPID > 0 {
		go func(pid int) {
			for {
				time.Sleep(3 * time.Second)
				if !isParentAlive(pid) {
					os.Exit(0)
				}
			}
		}(*parentPID)
	}

	go manterConexoes()
	pedirReposicao()

	mux := http.NewServeMux()
	mux.HandleFunc("/health", handleHealth)
	mux.HandleFunc("/tts", handleTTS)

	srv := &http.Server{
		Addr:              fmt.Sprintf("127.0.0.1:%d", *port),
		Handler:           mux,
		ReadHeaderTimeout: 10 * time.Second,
	}
	_ = srv.ListenAndServe()
}
