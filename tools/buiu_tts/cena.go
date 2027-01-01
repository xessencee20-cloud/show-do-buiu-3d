package main

// Falas com interpretação: o texto pode trazer marcas entre chaves.
//   {hype} {suspense} {sussurro} ...  muda o tom daqui em diante
//   {600}                             pausa de 600 ms
// Cada trecho é sintetizado com o próprio tom e os MP3 são emendados em um só.

import (
	"bytes"
	"regexp"
	"strconv"
	"strings"
	"sync"
)

type trecho struct {
	texto string
	tom   string
	pausa int // ms de silêncio depois do trecho
}

var reMarca = regexp.MustCompile(`\{([a-z]+|\d{1,4})\}`)

func semMarcas(s string) string {
	return strings.Join(strings.Fields(reMarca.ReplaceAllString(s, " ")), " ")
}

func separarTrechos(s, tomInicial string) []trecho {
	var out []trecho
	tom := tomInicial
	pos := 0
	add := func(t string) {
		t = strings.TrimSpace(t)
		if strings.Trim(t, " .,!?;:") == "" {
			return
		}
		out = append(out, trecho{texto: t, tom: tom})
	}
	for _, m := range reMarca.FindAllStringSubmatchIndex(s, -1) {
		add(s[pos:m[0]])
		v := s[m[2]:m[3]]
		if ms, err := strconv.Atoi(v); err == nil {
			if len(out) > 0 {
				out[len(out)-1].pausa += min(ms, 3000)
			}
		} else {
			tom = v
		}
		pos = m[1]
	}
	add(s[pos:])
	return out
}

// quadroMP3 devolve o tamanho do quadro MPEG-2 Layer III em b, ou 0 se não for um.
func quadroMP3(b []byte) int {
	if len(b) < 4 || b[0] != 0xFF || b[1]&0xFE != 0xF2 { // MPEG-2, Layer III
		return 0
	}
	taxas := [16]int{0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160, 0}
	hz := [4]int{22050, 24000, 16000, 0}
	tx, f := taxas[b[2]>>4], hz[(b[2]>>2)&3]
	if tx == 0 || f == 0 {
		return 0
	}
	return 72*tx*1000/f + int((b[2]>>1)&1)
}

// quadros separa o MP3 em quadros; nil se o formato não for o esperado (aí o áudio é usado sem cortes).
func quadros(mp3 []byte) [][]byte {
	if len(mp3) > 10 && string(mp3[:3]) == "ID3" {
		n := int(mp3[6])<<21 | int(mp3[7])<<14 | int(mp3[8])<<7 | int(mp3[9])
		if 10+n < len(mp3) {
			mp3 = mp3[10+n:]
		}
	}
	var out [][]byte
	for len(mp3) >= 4 {
		n := quadroMP3(mp3)
		if n == 0 {
			return nil
		}
		if n > len(mp3) {
			break
		}
		q := mp3[:n]
		if !(len(out) == 0 && (bytes.Contains(q, []byte("Xing")) || bytes.Contains(q, []byte("Info")))) {
			out = append(out, q)
		}
		mp3 = mp3[n:]
	}
	return out
}

// mudo diz se o quadro não carrega som (nenhum coeficiente codificado).
func mudo(q []byte) bool {
	p := 4
	if q[1]&1 == 0 {
		p = 6 // tem CRC
	}
	if len(q) < p+5 {
		return true
	}
	// mono: main_data_begin(8) private(1) part2_3_length(12) big_values(9)
	v := uint64(q[p])<<32 | uint64(q[p+1])<<24 | uint64(q[p+2])<<16 | uint64(q[p+3])<<8 | uint64(q[p+4])
	part23 := int(v>>19) & 0xFFF
	big := int(v>>10) & 0x1FF
	return part23 < 24 || big == 0
}

// silencio cria um quadro vazio com o mesmo formato do quadro de referência.
func silencio(ref []byte) []byte {
	q := make([]byte, len(ref))
	copy(q, ref[:4])
	q[1] |= 1     // sem CRC
	q[2] &^= 0x02 // sem preenchimento
	return q[:quadroMP3(q)]
}

const msPorQuadro = 24 // 576 amostras a 24 kHz

func emendar(partes [][]byte, trechos []trecho) []byte {
	var out bytes.Buffer
	for i, p := range partes {
		qs := quadros(p)
		if qs == nil {
			out.Write(p)
			continue
		}
		fim := len(qs)
		for fim > 1 && mudo(qs[fim-1]) {
			fim--
		}
		fim = min(len(qs), fim+2)
		if i == len(partes)-1 {
			fim = min(len(qs), fim+6)
		}
		for _, q := range qs[:fim] {
			out.Write(q)
		}
		pausa := trechos[i].pausa
		if pausa == 0 && i < len(partes)-1 {
			pausa = 60
		}
		s := silencio(qs[0])
		for ms := 0; ms < pausa; ms += msPorQuadro {
			out.Write(s)
		}
	}
	return out.Bytes()
}

// inicioMudo diz quantos ms de silêncio há antes do primeiro som (o jogo pula esse pedaço).
func inicioMudo(mp3 []byte) int {
	n := 0
	for _, q := range quadros(mp3) {
		if !mudo(q) {
			break
		}
		n++
	}
	return max(0, n-1) * msPorQuadro
}

// Falas ao vivo têm passagem livre; as gravadas com antecedência usam no máximo 2 vagas.
var (
	vagasAoVivo = make(chan struct{}, 6)
	vagasAntes  = make(chan struct{}, 2)
)

var sintetizar = synthesizeEdgeTTS

// sintetizarCena grava todos os trechos ao mesmo tempo e emenda o resultado.
func sintetizarCena(ts []trecho, voz, rate, pitch string, vagas chan struct{}) ([]byte, error) {
	partes := make([][]byte, len(ts))
	erros := make([]error, len(ts))
	var wg sync.WaitGroup
	for i, t := range ts {
		wg.Add(1)
		go func() {
			defer wg.Done()
			vagas <- struct{}{}
			defer func() { <-vagas }()
			r, p, v := tomDeVoz(t.tom, rate, pitch)
			partes[i], erros[i] = sintetizar(naturalizeSpeechPTBR(t.texto), voz, r, p, v)
		}()
	}
	wg.Wait()
	for _, e := range erros {
		if e != nil {
			return nil, e
		}
	}
	return emendar(partes, ts), nil
}

// tomDeVoz traduz a emoção em velocidade, altura e volume.
func tomDeVoz(tom, rate, pitch string) (string, string, string) {
	t := map[string][3]string{
		"abertura": {"+6%", "+14Hz", "+0%"},
		"grito":    {"-4%", "+26Hz", "+0%"},
		"hype":     {"+12%", "+12Hz", "+0%"},
		"vitoria":  {"+10%", "+24Hz", "+0%"},
		"acerto":   {"+9%", "+14Hz", "+0%"},
		"lento":    {"-20%", "-2Hz", "-4%"},
		"suspense": {"-15%", "-8Hz", "-8%"},
		"sussurro": {"-22%", "-14Hz", "-22%"},
		"tension":  {"-5%", "-4Hz", "+0%"},
		"erro":     {"-9%", "-9Hz", "-4%"},
		"ironia":   {"-2%", "+8Hz", "+0%"},
		"pergunta": {"+0%", "+2Hz", "+0%"},
		"normal":   {"+5%", "+3Hz", "+0%"},
	}
	apelidos := map[string]string{"celebrate": "acerto", "correct": "acerto", "wrong": "erro"}
	tom = strings.ToLower(strings.TrimSpace(tom))
	if a, ok := apelidos[tom]; ok {
		tom = a
	}
	v, ok := t[tom]
	if !ok {
		v = t["normal"]
	}
	if rate != "" {
		v[0] = rate
	}
	if pitch != "" {
		v[1] = pitch
	}
	return v[0], v[1], v[2]
}
