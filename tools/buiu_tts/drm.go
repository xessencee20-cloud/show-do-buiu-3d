package main

import (
	"encoding/binary"
	"encoding/hex"
	"fmt"
	"math/bits"
	"strings"
	"time"
)

const (
	trustedClientToken = "6A5AA1D4EAFF4E9FB37E23D68491D6F4"
	chromiumFullVer    = "143.0.3650.75"
	chromiumMajorVer   = "143"
	secMsGecVersion    = "2-143.0.3650.75"
	winEpoch           = 11644473600
)

var sha256Initial = [8]uint32{
	0x6A09E667, 0xBB67AE85, 0x3C6EF372, 0xA54FF53A,
	0x510E527F, 0x9B05688C, 0x1F83D9AB, 0x5BE0CD19,
}

var sha256State = [8]uint32{
	0xFD9FBEA2, 0x91243CE7, 0xBE499094, 0xCD2E1E0A,
	0x6C006F49, 0x04BD35AB, 0xFEB0A7E4, 0x03EFFBD2,
}

var sha256Schedule = [14]uint32{
	0xEB24BF9E, 0x1558691F, 0xA0C09EE2, 0x0CFA32BA,
	0xA622EE8C, 0xD1DD9491, 0xC0DD25A0, 0xF9E70AB6,
	0xF0C31573, 0x7058CE4E, 0x7188E606, 0x00E5AB33,
	0xD258B060, 0x72766564,
}

var sha256K = [64]uint32{
	0x428A2F98, 0x71374491, 0xB5C0FBCF, 0xE9B5DBA5,
	0x3956C25B, 0x59F111F1, 0x923F82A4, 0xAB1C5ED5,
	0xD807AA98, 0x12835B01, 0x243185BE, 0x550C7DC3,
	0x72BE5D74, 0x80DEB1FE, 0x9BDC06A7, 0xC19BF174,
	0xE49B69C1, 0xEFBE4786, 0x0FC19DC6, 0x240CA1CC,
	0x2DE92C6F, 0x4A7484AA, 0x5CB0A9DC, 0x76F988DA,
	0x983E5152, 0xA831C66D, 0xB00327C8, 0xBF597FC7,
	0xC6E00BF3, 0xD5A79147, 0x06CA6351, 0x14292967,
	0x27B70A85, 0x2E1B2138, 0x4D2C6DFC, 0x53380D13,
	0x650A7354, 0x766A0ABB, 0x81C2C92E, 0x92722C85,
	0xA2BFE8A1, 0xA81A664B, 0xC24B8B70, 0xC76C51A3,
	0xD192E819, 0xD6990624, 0xF40E3585, 0x106AA070,
	0x19A4C116, 0x1E376C08, 0x2748774C, 0x34B0BCB5,
	0x391C0CB3, 0x4ED8AA4A, 0x5B9CCA4F, 0x682E6FF3,
	0x748F82EE, 0x78A5636F, 0x84C87814, 0x8CC70208,
	0x90BEFFFA, 0xA4506CEB, 0xBEF9A3F7, 0xC67178F2,
}

const (
	sha256Adjustment       uint32 = 0xC9DC06A7
	sha256Sigma0Adjustment uint32 = 0x059C0B80
	sha256Sigma1Adjustment uint32 = 0x000B92C0
	cs64Factor             uint32 = 0x82893933
	cs64Adjustment0        uint32 = 0xF2F90B1A
	cs64Adjustment1        uint32 = 0x0B1A0000
)

var cs64Coeffs = [14][2]uint32{
	{0xE82E91B1, 0xB32700D0}, {0x44DE24C6, 0x88DFF51D},
	{0x3BEB65BC, 0x29514038}, {0xC89C5933, 0xB328CBDF},
	{0x8D1EC211, 0xD405B4D5}, {0x314EF5D5, 0x26E55F3C},
	{0xE92491B1, 0x607801C6}, {0xF0A5B9D5, 0x82B2C1FB},
	{0x06064CF3, 0xFA51A3DA}, {0xDA79FA60, 0x207CC464},
	{0xBED20560, 0x3C3C74F3}, {0x89F9C9F8, 0xD2D14B61},
	{0x35FA38C6, 0xBB04A2C1}, {0xCB49E3C6, 0xC5626167},
}

func sigma0(v uint32) uint32 {
	return bits.RotateLeft32(v, -7) ^ bits.RotateLeft32(v, -18) ^ (v >> 3)
}

func sigma1(v uint32) uint32 {
	return bits.RotateLeft32(v, -17) ^ bits.RotateLeft32(v, -19) ^ (v >> 10)
}

func rol16(v uint32) uint32 {
	return bits.RotateLeft32(v, 16)
}

func expandSchedule(w []uint32, first int) {
	for i := first; i < 64; i++ {
		w[i] = sigma1(w[i-2]) + w[i-7] + sigma0(w[i-15]) + w[i-16]
	}
}

func sha256Rounds(st [8]uint32, w []uint32, first int) [8]uint32 {
	a, b, c, d, e, f, g, h := st[0], st[1], st[2], st[3], st[4], st[5], st[6], st[7]
	for i := first; i < 64; i++ {
		k := sha256K[i]
		if first == 14 && i == 14 {
			k = sha256Adjustment
		}
		s1 := bits.RotateLeft32(e, -6) ^ bits.RotateLeft32(e, -11) ^ bits.RotateLeft32(e, -25)
		ch := (e & f) ^ ((^e) & g)
		t1 := h + s1 + ch + k + w[i]
		s0 := bits.RotateLeft32(a, -2) ^ bits.RotateLeft32(a, -13) ^ bits.RotateLeft32(a, -22)
		maj := (a & b) ^ (a & c) ^ (b & c)
		t2 := s0 + maj
		h, g, f, e, d, c, b, a = g, f, e, d+t1, c, b, a, t1+t2
	}
	return [8]uint32{a, b, c, d, e, f, g, h}
}

func sha256Init(prefix []byte) [8]uint32 {
	w := make([]uint32, 64)
	w[14] = uint32(prefix[0])<<16 | uint32(prefix[1])<<8 | uint32(prefix[2])
	w[15] = binary.BigEndian.Uint32(prefix[3:7])
	for i := 16; i < 30; i++ {
		val := sha256Schedule[i-16]
		if i-2 >= 14 {
			s := sigma1(w[i-2])
			if i == 16 {
				s ^= sha256Sigma1Adjustment
			}
			val += s
		}
		if i-7 >= 14 {
			val += w[i-7]
		}
		if i-15 >= 14 {
			s := sigma0(w[i-15])
			if i == 29 {
				s ^= sha256Sigma0Adjustment
			}
			val += s
		}
		w[i] = val
	}
	w[30] = sigma1(w[28]) + w[23] + sigma0(w[15]) + w[14] + sha256Adjustment - sha256K[14]
	expandSchedule(w, 31)
	working := sha256Rounds(sha256State, w, 14)
	var out [8]uint32
	for i := 0; i < 8; i++ {
		out[i] = sha256Initial[i] + working[i]
	}
	return out
}

func customSHA256(data []byte) [32]byte {
	totalLen := uint64(57 + len(data))
	tail := append([]byte{}, data[7:]...)
	tail = append(tail, 0x80)
	padZeros := int((55 - (totalLen % 64) + 64) % 64)
	tail = append(tail, make([]byte, padZeros)...)
	lenBuf := make([]byte, 8)
	binary.BigEndian.PutUint64(lenBuf, totalLen*8)
	tail = append(tail, lenBuf...)

	state := sha256Init(data[:7])
	w := make([]uint32, 64)
	for off := 0; off < len(tail); off += 64 {
		for i := 0; i < 16; i++ {
			w[i] = binary.BigEndian.Uint32(tail[off+i*4 : off+i*4+4])
		}
		expandSchedule(w, 16)
		working := sha256Rounds(state, w, 0)
		for i := 0; i < 8; i++ {
			state[i] += working[i]
		}
	}
	var out [32]byte
	for i := 0; i < 8; i++ {
		binary.BigEndian.PutUint32(out[i*4:i*4+4], state[i])
	}
	return out
}

func cs64Digest(data []byte, digest [32]byte) (uint32, uint32) {
	keyA := binary.LittleEndian.Uint32(digest[0:4]) | 1
	keyB := binary.LittleEndian.Uint32(digest[4:8]) | 1
	factorA := keyA * cs64Factor
	factorB := keyB * cs64Factor

	terms := make([]uint32, 0, 48)
	offsets := make([]uint32, 0, 48)
	for i, c := range cs64Coeffs {
		f := factorA
		if i%2 == 1 {
			f = factorB
		}
		terms = append(terms, c[0]*f)
		offsets = append(offsets, c[1])
	}

	raw := append([]byte{0x00}, data...)
	for len(raw)%4 != 0 {
		raw = append(raw, 0)
	}
	wordCount := len(raw) / 4
	words := make([]uint32, wordCount)
	for i := 0; i < wordCount; i++ {
		words[i] = binary.LittleEndian.Uint32(raw[i*4 : i*4+4])
	}
	if len(words)%2 == 1 {
		words = append(words, 0)
	}

	for i, wd := range words {
		k := keyA
		mul := uint32(0xEF0569FB)
		if i%2 == 1 {
			k = keyB
			mul = 0xC31713DB
		}
		term := wd * k
		off := rol16(wd) * mul
		if i == 0 {
			term += cs64Adjustment0 * factorA
			off += cs64Adjustment1
		}
		terms = append(terms, term)
		offsets = append(offsets, off)
	}

	var swapAcc, swapLast, state, acc uint32
	for i := 0; i < len(terms); i += 2 {
		x, y := terms[i], terms[i+1]
		t := rol16(offsets[i] + x)
		q := t * 0x76F50F34
		swapAcc += rol16(q)*0xC3EFEA97 + q

		t = rol16(offsets[i+1] + y)
		q = t * 0x1881CE3C
		swapLast = rol16(q)*0x35BD1EC9 + q
		swapAcc += swapLast

		state = state*keyA + x
		state = rol16(state) * 0xCF98B111
		state = rol16(state) * 0x87085B9F
		state = rol16(state) * 0x12CEB96D
		state = rol16(state) * 0x257E1D83
		acc += state

		t = state*keyB + y
		t = rol16(t) * 0xA27416F5
		t = rol16(t) * 0xD38396FF
		state = rol16(rol16(t)*0x7C932B89) * 0xBFA49F69
		acc += state
	}
	return swapLast ^ state, swapAcc ^ acc
}

func generateSecMsGec(unixSeconds float64) string {
	ticks := int64(unixSeconds) + winEpoch
	ticks -= ticks % 300
	ticks *= 10_000_000
	data := []byte(fmt.Sprintf("%d%s", ticks, trustedClientToken))
	digest := customSHA256(data)
	w0, w1 := cs64Digest(data, digest)
	var csBuf [8]byte
	binary.LittleEndian.PutUint32(csBuf[0:4], w0)
	binary.LittleEndian.PutUint32(csBuf[4:8], w1)
	return strings.ToUpper(hex.EncodeToString(csBuf[:])) + "-" + strings.ToUpper(hex.EncodeToString(digest[:]))
}

func generateSecMsGecNow(clockSkewSec float64) string {
	now := float64(time.Now().UTC().UnixNano())/1e9 + clockSkewSec
	return generateSecMsGec(now)
}
