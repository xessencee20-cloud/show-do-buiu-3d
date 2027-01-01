class_name Gestos
extends RefCounted
## Corpo dos bonecos: todas as animações são calculadas aqui, a cada quadro.
## Cada gesto diz onde as mãos devem chegar e como tronco, cabeça e pernas ficam;
## os braços se dobram sozinhos até o ponto pedido. Assim a mão acerta a boca ou a
## cabeça de qualquer boneco, em pé, sentado ou na cadeira motorizada.
##
## Medidas em "unidades do boneco" (1,5 de altura): x = para fora do corpo, y = para cima, z = para a frente.

const ROSTO := {
	"buiu": {"olhos": Vector3(0, 1.027, 0.261), "boca": Vector3(0, 0.875, 0.247), "lado": 0.311},
	"windust": {"olhos": Vector3(0, 1.055, 0.278), "boca": Vector3(0, 0.884, 0.258), "lado": 0.312},
	"essency": {"olhos": Vector3(0, 1.055, 0.234), "boca": Vector3(0, 0.928, 0.196), "lado": 0.278},
	"juju": {"olhos": Vector3(0, 1.139, 0.278), "boca": Vector3(0, 1.0, 0.271), "lado": 0.330},
	"nynxy": {"olhos": Vector3(0, 1.161, 0.256), "boca": Vector3(0, 1.038, 0.248), "lado": 0.338},
	"remix": {"olhos": Vector3(0, 1.092, 0.245), "boca": Vector3(0, 0.956, 0.230), "lado": 0.278},
	"fainho": {"olhos": Vector3(0, 1.018, 0.256), "boca": Vector3(0, 0.900, 0.247), "lado": 0.354},
}

## Gestos em que quem está sentado levanta da cadeira
const LEVANTA := ["cheering", "victory", "danca"]
## Reações de grupo: cada um reage do seu jeito (sempre o mesmo em todos os computadores da sala)
const GRUPOS := {
	"tensao": ["roer_unha", "rezar", "tapar_olhos", "mao_cabeca", "roer_unha", "pensar", "rezar"],
	"lamento": ["mao_cabeca", "mao_boca", "ombros", "tapar_olhos", "mao_cabeca", "mao_boca", "ombros"],
	"festa": ["cheering", "clapping", "victory", "cheering", "clapping", "cheering", "clapping"],
}
const TODOS := ["breathing_idle", "happy_walk", "sad_walk", "two_hand_wave", "pointing_forward", "clapping", "cheering", "victory", "defeated", "formal_bow", "mao_cabeca", "roer_unha", "rezar", "tapar_olhos", "mao_boca", "pensar", "ombros", "danca", "fala_abre", "fala_duas", "fala_conta", "fala_peito", "fala_publico", "fala_chama", "fala_segredo", "driving"]
## Gestos do apresentador conforme o tom da fala
const FALA := {
	"normal": ["fala_abre", "fala_duas", "fala_conta", "fala_publico", "fala_peito"],
	"hype": ["fala_chama", "fala_duas", "fala_publico", "fala_conta", "fala_chama"],
	"suspense": ["fala_segredo", "fala_conta", "pensar", "fala_segredo"],
	"erro": ["fala_peito", "ombros", "fala_duas"],
}

const OSSOS := ["hips", "spine", "spine1", "spine2", "neck", "head", "leftshoulder", "leftarm", "leftforearm", "lefthand", "rightshoulder", "rightarm", "rightforearm", "righthand", "leftupleg", "leftleg", "leftfoot", "rightupleg", "rightleg", "rightfoot"]
const PAI := {"spine": "hips", "spine1": "spine", "spine2": "spine1", "neck": "spine2", "head": "neck", "leftshoulder": "spine2", "leftarm": "leftshoulder", "leftforearm": "leftarm", "lefthand": "leftforearm", "rightshoulder": "spine2", "rightarm": "rightshoulder", "rightforearm": "rightarm", "righthand": "rightforearm", "leftupleg": "hips", "leftleg": "leftupleg", "leftfoot": "leftleg", "rightupleg": "hips", "rightleg": "rightupleg", "rightfoot": "rightleg"}


static func lista_fala(tom: String) -> Array:
	match tom:
		"hype", "abertura", "acerto", "alegre", "grito", "animado":
			return FALA["hype"]
		"suspense", "tenso":
			return FALA["suspense"]
		"erro", "triste":
			return FALA["erro"]
	return FALA["normal"]


static func do_grupo(clip: String, idx: int) -> String:
	if GRUPOS.has(clip):
		return GRUPOS[clip][posmod(idx, GRUPOS[clip].size())]
	return clip


## Guarda o esqueleto em repouso. Devolve vazio se o modelo não tiver os ossos necessários.
static func preparar(skel: Skeleton3D, model: Node3D, scene_path: String, mapa: Dictionary) -> Dictionary:
	if skel == null:
		return {}
	for o in OSSOS:
		if not mapa.has(o):
			return {}
	var b_model: Basis = (model.global_transform.affine_inverse() * skel.global_transform).basis.orthonormalized()
	var g := {"idx": {}, "pos": {}, "base": {}, "local": {}}
	for o in OSSOS:
		var i: int = skel.find_bone(mapa[o])
		var r := skel.get_bone_global_rest(i)
		g["idx"][o] = i
		g["pos"][o] = b_model * r.origin
		g["base"][o] = (b_model * r.basis).orthonormalized()
		g["local"][o] = skel.get_bone_rest(i).origin
	g["rosto"] = ROSTO.get(scene_path.get_file().get_basename(), ROSTO["buiu"])
	g["p"] = {}
	return g


static func _pulso(t: float, ini: float, fim: float) -> float:
	return clampf(sin(clampf((t - ini) / maxf(fim - ini, 0.001), 0.0, 1.0) * PI), 0.0, 1.0)


static func _e(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


## Pose de repouso do gesto no instante t. Mãos: "me" (esquerda) e "md" (direita), sempre com x para fora.
## "na_cabeca": a mão acompanha a cabeça (0 = tronco, 1 = cabeça).
static func pose(nome: String, t: float, dur: float, semente: float, sentado: float, motor: bool, g: Dictionary) -> Dictionary:
	var v: float = float(Time.get_ticks_msec()) * 0.001 + semente * 1.7
	var R: Dictionary = g["rosto"]
	var boca: Vector3 = R["boca"]
	var olhos: Vector3 = R["olhos"]
	var lado: float = R["lado"]
	var resp: float = sin(v * 2.1)
	var mao := _e(0.30, 0.475 + resp * 0.006, 0.05).lerp(_e(0.185, 0.50 + resp * 0.005, 0.20), sentado)
	if motor:
		mao = (g["pos"]["lefthand"] as Vector3) + _e(0.0, resp * 0.003, 0.0)
	var p := {
		"y": 0.0, "sq": 1.0 + resp * 0.004, "sx": 0.0,
		"tr": Vector3(0.015 * resp, sin(v * 0.43) * 0.05, sin(v * 0.61) * 0.02),
		"ca": Vector3(0.02 * sin(v * 0.9), sin(v * 0.37) * 0.16 + sin(v * 0.83) * 0.06, sin(v * 0.5) * 0.04),
		"me": mao, "md": mao, "nc": 0.0,
		"pe": 0.0, "pd": 0.0, "je": 0.0, "jd": 0.0, "ab": 0.0, "omb": 0.0, "cot": 0.0,
	}
	match nome:
		"happy_walk", "sad_walk":
			var triste := nome == "sad_walk"
			var f := v * TAU * (1.75 if triste else 2.45)
			var s := sin(f)
			p["pe"] = s * (0.42 if triste else 0.62)
			p["pd"] = -s * (0.42 if triste else 0.62)
			p["je"] = maxf(0.0, cos(f)) * 0.75
			p["jd"] = maxf(0.0, -cos(f)) * 0.75
			p["y"] = absf(cos(f)) * (0.012 if triste else 0.035)
			p["tr"] = Vector3(0.26 if triste else 0.06, -s * 0.10, sin(f) * 0.05)
			p["ca"] = Vector3(0.34 + sin(v * 1.3) * 0.05 if triste else -0.03, s * 0.08, 0.0)
			p["me"] = _e(0.27, 0.48, 0.06 - s * (0.07 if triste else 0.17))
			p["md"] = _e(0.27, 0.48, 0.06 + s * (0.07 if triste else 0.17))
			if not triste:
				p["me"].y += absf(s) * 0.05
				p["md"].y += absf(s) * 0.05
		"cheering":
			var per := 0.60
			var u := fmod(t, per) / per
			var ar := 4.0 * u * (1.0 - u)
			p["y"] = ar * 0.21
			p["sq"] = lerpf(0.88, 1.05, smoothstep(0.0, 0.4, ar))
			var ba := sin(t * 21.0) * 0.03
			p["me"] = _e(maxf(0.43, lado + 0.13) + ba, 1.02 + ar * 0.07, 0.14)
			p["md"] = _e(maxf(0.43, lado + 0.13) - ba, 1.02 + ar * 0.07, 0.14)
			p["je"] = ar * 0.9
			p["jd"] = ar * 0.9
			p["ab"] = ar * 0.24
			p["tr"] = Vector3(-0.06, sin(t * 5.2) * 0.12, sin(t * 5.2) * 0.06)
			p["ca"] = Vector3(-0.14, 0.0, sin(t * 5.2) * 0.10)
		"victory":
			if t < 0.34:
				var k := smoothstep(0.0, 0.3, t)
				p["sq"] = 1.0 - 0.15 * k
				p["md"] = _e(0.27, 0.62, 0.26)
				p["me"] = _e(0.27, 0.62, 0.26)
				p["tr"] = Vector3(0.20 * k, 0.0, 0.0)
			else:
				var q := t - 0.34
				var salto := clampf(q / 0.62, 0.0, 1.0)
				var ar := 4.0 * salto * (1.0 - salto)
				var soco := 0.5 + 0.5 * cos(maxf(0.0, q - 0.62) * TAU * 1.7)
				p["y"] = ar * 0.33 + (absf(sin(q * TAU * 0.85)) * 0.04 if q > 0.62 else 0.0)
				p["sq"] = 1.0 + ar * 0.06
				p["md"] = _e(0.30, 0.78, 0.26).lerp(_e(0.42, 1.10, 0.10), soco)
				p["me"] = _e(0.31, 0.64, 0.16)
				p["pe"] = ar * 0.7
				p["je"] = ar * 1.2
				p["jd"] = ar * 0.5
				p["tr"] = Vector3(-0.05, -0.16, -0.06)
				p["ca"] = Vector3(-0.12, 0.10, 0.05 * sin(q * 10.0))
		"clapping":
			var c := absf(sin(t * PI * 3.3 + semente))
			p["me"] = _e(0.035 + c * 0.13, 0.67 + c * 0.02, 0.31 - c * 0.03)
			p["md"] = p["me"]
			p["tr"] = Vector3(0.05, sin(t * 3.0) * 0.06, sin(t * 3.0) * 0.04)
			p["ca"] = Vector3(0.03 * sin(t * 10.0), sin(t * 1.9) * 0.10, sin(t * 3.0) * 0.06)
			p["y"] = absf(sin(t * PI * 1.65)) * 0.012
		"two_hand_wave":
			var w := sin(t * 10.5) * 0.085
			p["me"] = _e(maxf(0.43, lado + 0.12) + w, 1.00, 0.14)
			p["md"] = _e(maxf(0.43, lado + 0.12) + w, 1.00, 0.14)
			p["tr"] = Vector3(-0.02, 0.0, sin(t * 5.2) * 0.06)
			p["ca"] = Vector3(-0.04, 0.0, sin(t * 5.2) * 0.09)
			p["y"] = absf(sin(t * 5.2)) * 0.02
		"pointing_forward":
			var e := 1.0 + 0.10 * _pulso(t, 0.05, 0.45)
			p["md"] = _e(0.17, 0.76, 0.40 * e)
			p["me"] = _e(0.27, 0.54, 0.02)
			p["tr"] = Vector3(0.10, 0.20, 0.0)
			p["ca"] = Vector3(0.02, -0.18, 0.04 * sin(t * 4.0))
		"formal_bow":
			var k := smoothstep(0.0, 0.45, t) * (1.0 - smoothstep(maxf(dur - 0.75, 0.9), maxf(dur - 0.15, 1.5), t))
			p["tr"] = Vector3(0.62 * k, 0.0, 0.0)
			p["ca"] = Vector3(0.22 * k, 0.0, 0.0)
			p["md"] = _e(0.30, 0.50, 0.05).lerp(_e(0.02, 0.58, 0.27), k)
			p["me"] = _e(0.30, 0.50, 0.05).lerp(_e(0.45, 0.66, -0.04), k)
		"defeated":
			if t < maxf(dur * 0.62, 1.2):
				return pose("mao_cabeca", t, dur, semente, sentado, motor, g)
			p["tr"] = Vector3(0.30, 0.0, sin(t * 1.6) * 0.03)
			p["ca"] = Vector3(0.36, sin(t * 2.6) * 0.14, 0.0)
			p["me"] = _e(0.22, 0.46, 0.14).lerp(_e(0.16, 0.50, 0.24), sentado)
			p["md"] = p["me"]
			p["sq"] = 0.97
		"mao_cabeca":
			var bal := sin(t * 6.4)
			p["nc"] = 1.0
			p["me"] = _e(lado + 0.015, olhos.y + 0.075, 0.11)
			p["md"] = p["me"]
			p["tr"] = Vector3(0.10, 0.0, bal * 0.05)
			p["ca"] = Vector3(0.10, bal * 0.20, bal * 0.04)
			p["omb"] = 0.5
			p["sq"] = 0.975
			p["y"] = _pulso(t, 0.0, 0.28) * 0.05
		"roer_unha":
			var mord := maxf(0.0, sin(t * 17.0)) * (1.0 if fmod(t + semente, 1.5) < 1.05 else 0.0)
			p["nc"] = 1.0
			p["md"] = _e(0.085, boca.y - 0.005 + mord * 0.016, boca.z + 0.040)
			p["cot"] = 1.0
			p["me"] = _e(0.105, boca.y - 0.020 - mord * 0.012, boca.z + 0.035)
			p["tr"] = Vector3(0.02, sin(t * 1.1) * 0.05, sin(t * 23.0) * 0.006)
			p["ca"] = Vector3(0.08 + mord * 0.02, sin(t * 1.5) * 0.16, 0.03)
			p["omb"] = 0.8
			p["je"] = absf(sin(t * 15.0)) * 0.10
		"rezar":
			p["me"] = _e(0.035, 0.75, 0.33)
			p["cot"] = 1.0
			p["md"] = p["me"]
			p["tr"] = Vector3(0.10 + sin(t * 4.2) * 0.05, 0.0, 0.0)
			p["ca"] = Vector3(0.20 + sin(t * 4.2) * 0.04, 0.0, 0.0)
			p["omb"] = 0.3
		"tapar_olhos":
			# Tapa os olhos e dá uma espiada de vez em quando
			var esp := smoothstep(0.55, 0.75, sin(t * 2.4 + semente))
			p["nc"] = 1.0
			p["me"] = _e(0.135 + esp * 0.10, olhos.y - 0.055 - esp * 0.10, olhos.z + 0.045 - esp * 0.05)
			p["cot"] = 0.8
			p["md"] = _e(0.135, olhos.y - 0.055, olhos.z + 0.045)
			p["tr"] = Vector3(0.05, esp * 0.08, 0.0)
			p["ca"] = Vector3(0.10 - esp * 0.10, esp * 0.10, 0.02 * sin(t * 12.0))
			p["omb"] = 0.6
		"mao_boca":
			var s := _pulso(t, 0.0, 0.30)
			p["nc"] = 1.0
			p["y"] = s * 0.07
			p["me"] = _e(0.085, boca.y - 0.050, boca.z + 0.050)
			p["cot"] = 0.9
			p["md"] = _e(0.060, boca.y - 0.035, boca.z + 0.062)
			p["tr"] = Vector3(-0.08, 0.0, 0.0)
			p["ca"] = Vector3(-0.04, sin(t * 2.2) * 0.12, 0.0)
			p["omb"] = 0.5
		"pensar":
			p["nc"] = 1.0
			p["md"] = _e(0.080, boca.y - 0.065 + sin(t * 3.0) * 0.008, boca.z + 0.035)
			p["cot"] = 1.0
			p["me"] = _e(0.02, 0.60, 0.29)
			p["tr"] = Vector3(0.0, 0.06, 0.0)
			p["ca"] = Vector3(0.04, sin(t * 0.9) * 0.14 + 0.06, 0.10)
		"ombros":
			var k := _pulso(t, 0.0, 1.5) if dur < 2.0 else 0.75 + 0.25 * sin(t * 3.4)
			p["me"] = _e(0.36 + 0.06 * k, 0.60 + 0.10 * k, 0.17)
			p["md"] = p["me"]
			p["omb"] = k
			p["ca"] = Vector3(0.03, sin(t * 3.2) * 0.14, 0.13 * k)
		"danca":
			var b := t * TAU * 1.0
			p["sx"] = sin(b) * 0.05
			p["tr"] = Vector3(0.02, sin(b) * 0.28, sin(b) * 0.14)
			p["ca"] = Vector3(0.05 * cos(b * 2.0), -sin(b) * 0.14, -sin(b) * 0.12)
			p["md"] = _e(0.38, 0.72 + sin(b) * 0.24, 0.20)
			p["me"] = _e(0.38, 0.72 - sin(b) * 0.24, 0.20)
			p["y"] = absf(sin(b)) * 0.035
			p["je"] = maxf(0.0, sin(b)) * 0.6
			p["jd"] = maxf(0.0, -sin(b)) * 0.6
			p["pe"] = maxf(0.0, sin(b)) * 0.3
			p["pd"] = maxf(0.0, -sin(b)) * 0.3
		"fala_abre":
			p["md"] = _e(0.40, 0.72 + sin(t * 5.0) * 0.025, 0.24)
			p["me"] = _e(0.10, 0.60, 0.27)
			p["tr"] = Vector3(0.03, -0.12, 0.0)
			p["ca"] = Vector3(0.03 * sin(t * 5.0), 0.08, 0.05)
		"fala_duas":
			var b := sin(t * 5.6)
			p["md"] = _e(0.26, 0.70 + b * 0.045, 0.31)
			p["me"] = _e(0.26, 0.70 + b * 0.045, 0.31)
			p["tr"] = Vector3(0.05 + b * 0.02, sin(t * 1.9) * 0.08, 0.0)
			p["ca"] = Vector3(b * 0.05, sin(t * 1.9) * 0.10, 0.0)
		"fala_conta":
			var b := maxf(0.0, sin(t * 6.2))
			p["md"] = _e(0.36, 0.95 - b * 0.07, 0.25 + b * 0.04)
			p["me"] = _e(0.27, 0.53, 0.05)
			p["tr"] = Vector3(0.07, 0.10, 0.0)
			p["ca"] = Vector3(b * 0.07, 0.0, -0.05)
		"fala_peito":
			p["md"] = _e(0.0, 0.68 + sin(t * 3.0) * 0.008, 0.25)
			p["me"] = _e(0.34, 0.58, 0.16)
			p["tr"] = Vector3(0.04, 0.05, 0.0)
			p["ca"] = Vector3(0.08, sin(t * 2.0) * 0.08, 0.08)
		"fala_publico":
			p["me"] = _e(0.46, 0.80 + sin(t * 4.0) * 0.03, 0.12)
			p["md"] = _e(0.14, 0.62, 0.28)
			p["tr"] = Vector3(0.0, 0.24, 0.0)
			p["ca"] = Vector3(0.0, 0.14 + sin(t * 2.2) * 0.14, -0.05)
		"fala_chama":
			var b := sin(t * 7.0)
			p["me"] = _e(0.45, 0.93 + b * 0.07, 0.15)
			p["md"] = p["me"]
			p["tr"] = Vector3(-0.05, sin(t * 2.3) * 0.10, 0.0)
			p["ca"] = Vector3(-0.07, 0.0, sin(t * 3.5) * 0.06)
			p["y"] = absf(sin(t * 3.5)) * 0.022
		"fala_segredo":
			var esf := sin(t * 7.0) * 0.022
			p["me"] = _e(0.045 + esf, 0.67, 0.32)
			p["md"] = _e(0.045 - esf, 0.68, 0.33)
			p["tr"] = Vector3(0.17, sin(t * 1.2) * 0.10, 0.0)
			p["ca"] = Vector3(-0.02, sin(t * 1.2) * 0.14, 0.05)
			p["omb"] = 0.35
		"driving":
			p["ca"] = Vector3(-0.02, sin(v * 1.2) * 0.14, 0.05 * sin(v * 2.0))
			p["tr"] = Vector3(-0.03, 0.0, sin(v * 3.1) * 0.02)
	return p


## Calcula e aplica a pose do quadro. actor["gesto"] é o gesto pedido; "gesto_t" o tempo dele.
static func aplicar(actor: Dictionary, delta: float) -> void:
	var g: Dictionary = actor.get("g", {})
	var skel: Skeleton3D = actor.get("skeleton", null)
	if g.is_empty() or skel == null or not is_instance_valid(skel):
		return
	var model: Node3D = actor["model"]
	var motor: bool = bool(actor.get("is_motorized", false))
	var sb: float = 0.0 if motor else float(actor.get("sit_blend", 0.0))
	var t: float = float(actor.get("gesto_t", 0.0)) + delta
	actor["gesto_t"] = t
	var alvo := pose(str(actor.get("gesto", "breathing_idle")), t, float(actor.get("gesto_dur", 2.5)), float(actor.get("index", 7)), sb, motor, g)

	# Mãos presas à cabeça acompanham a inclinação dela
	var tr: Vector3 = alvo["tr"]
	var ca: Vector3 = alvo["ca"]
	if bool(actor.get("is_talking", false)):
		ca += Vector3(sin(t * 7.4) * 0.045, sin(t * 3.1) * 0.05, 0.0)
		alvo["ca"] = ca
	var pos: Dictionary = g["pos"]
	var rt := Basis.from_euler(Vector3(tr.x, tr.y, tr.z))
	var rc := rt * Basis.from_euler(ca)
	var h0: Vector3 = pos["head"]
	var q0: Vector3 = pos["spine"]
	var h1: Vector3 = q0 + rt * (h0 - q0)
	for par in [["me", 1.0], ["md", -1.0]]:
		var m: Vector3 = alvo[par[0]]
		m.x *= float(par[1])
		# Bonecos mais altos de tronco: as mãos do peito para cima sobem junto com os ombros
		m.y += ((pos["leftarm"] as Vector3).y - 0.731) * smoothstep(0.50, 0.66, m.y) * (1.0 - float(alvo["nc"]))
		var no_tronco: Vector3 = q0 + Basis.from_euler(tr * 0.75) * (m - q0)
		alvo[par[0]] = no_tronco.lerp(h1 + rc * (m - h0), float(alvo["nc"]))

	# Passo curto do apresentador enquanto fala (as pernas andam, o resto continua gesticulando)
	var anda: float = float(actor.get("anda", 0.0))
	if anda > 0.02 and not motor:
		actor["passo_f"] = float(actor.get("passo_f", 0.0)) + delta * TAU * (0.9 + anda * 0.9)
		var f: float = actor["passo_f"]
		var am: float = clampf(anda, 0.0, 1.0) * 0.42
		alvo["pe"] = sin(f) * am
		alvo["pd"] = -sin(f) * am
		alvo["je"] = maxf(0.0, cos(f)) * am * 1.5
		alvo["jd"] = maxf(0.0, -cos(f)) * am * 1.5
		alvo["y"] = float(alvo["y"]) + absf(cos(f)) * am * 0.05

	# Transição macia: começa devagar e depois acompanha o gesto de perto
	var p: Dictionary = g["p"]
	var k: float = 1.0 if p.is_empty() else 1.0 - exp(-lerpf(8.0, 34.0, smoothstep(0.05, 0.50, t)) * delta)
	for c in alvo:
		p[c] = alvo[c] if not p.has(c) else lerp(p[c], alvo[c], k)

	# --- ossos ---
	var R := {} # rotação de cada osso em relação ao repouso
	var P := {} # posição de cada osso
	tr = p["tr"]
	var passo := Basis.from_euler(tr / 3.0)
	R["hips"] = Basis.IDENTITY
	P["hips"] = pos["hips"]
	_filho("spine", passo, R, P, pos)
	_filho("spine1", R["spine"] * passo, R, P, pos)
	_filho("spine2", R["spine1"] * passo, R, P, pos)
	ca = p["ca"]
	_filho("neck", R["spine2"] * Basis.from_euler(ca * 0.35), R, P, pos)
	_filho("head", R["neck"] * Basis.from_euler(ca * 0.65), R, P, pos)

	var estica := {}
	for par in [["left", 1.0, "me"], ["right", -1.0, "md"]]:
		var n: String = par[0]
		var s: float = par[1]
		var T: Vector3 = p[par[2]]
		var ergue: float = clampf((T.y - (pos[n + "arm"] as Vector3).y) / 0.3, 0.0, 1.0) * 0.38 + float(p["omb"]) * 0.30
		_filho(n + "shoulder", R["spine2"] * Basis(Vector3(0, 0, 1), ergue * s), R, P, pos)
		var bp: Vector3 = P[n + "shoulder"] + (R[n + "shoulder"] as Basis) * (pos[n + "arm"] - pos[n + "shoulder"])
		P[n + "arm"] = bp
		var v1: Vector3 = pos[n + "forearm"] - pos[n + "arm"]
		var v2: Vector3 = pos[n + "hand"] - pos[n + "forearm"]
		var d: Vector3 = T - bp
		var total: float = v1.length() + v2.length()
		var es: float = clampf(d.length() / (total * 0.985), 1.0, 1.5)
		var l1: float = v1.length() * es
		var l2: float = v2.length() * es
		var dist: float = clampf(d.length(), absf(l1 - l2) + 0.02, (l1 + l2) * 0.992)
		var dir := d.normalized()
		# cotovelo para fora e para baixo; com a mão no alto, só para fora
		var polo := Vector3(s * 1.0, -0.75 + clampf((T.y - bp.y) * 2.2, 0.0, 0.75), -0.20)
		polo = polo.lerp(Vector3(s * 0.55, -1.0, 0.15), float(p["cot"]))
		polo = (polo - dir * polo.dot(dir))
		polo = polo.normalized() if polo.length() > 0.001 else Vector3(s, 0, 0)
		var a: float = (l1 * l1 + dist * dist - l2 * l2) / (2.0 * dist)
		var cot: Vector3 = bp + dir * a + polo * sqrt(maxf(0.0, l1 * l1 - a * a))
		var rb: Basis = R["spine2"]
		var ra := Basis(_arco(rb * v1, cot - bp)) * rb
		R[n + "arm"] = ra
		var rf := Basis(_arco(ra * v2, bp + dir * dist - cot)) * ra
		R[n + "forearm"] = rf
		R[n + "hand"] = rf
		estica[n] = es

	# --- pernas ---
	for par in [["left", 1.0, "pe", "je"], ["right", -1.0, "pd", "jd"]]:
		var n: String = par[0]
		var coxa: float = lerpf(float(p[par[2]]), 1.48, sb)
		var joelho: float = lerpf(float(p[par[3]]), 1.46 + float(p[par[3]]) * 0.5, sb)
		if motor:
			coxa = 0.0
			joelho = 0.0
		var rc1 := Basis(Vector3(0, 0, 1), float(p["ab"]) * float(par[1]) * (1.0 - sb)) * Basis(Vector3(1, 0, 0), -coxa)
		R[n + "upleg"] = rc1
		R[n + "leg"] = rc1 * Basis(Vector3(1, 0, 0), joelho)
		R[n + "foot"] = Basis(Vector3(1, 0, 0), (joelho - coxa) * 0.45)

	var idx: Dictionary = g["idx"]
	var base: Dictionary = g["base"]
	for o in OSSOS:
		var gb: Basis = (R[o] as Basis) * (base[o] as Basis)
		if PAI.has(o):
			var pb: Basis = (R[PAI[o]] as Basis) * (base[PAI[o]] as Basis)
			gb = pb.transposed() * gb
		else:
			gb = skel.get_bone_rest(idx[o]).basis
		skel.set_bone_pose_rotation(idx[o], gb.get_rotation_quaternion())
	for n in estica:
		for o in ["forearm", "hand"]:
			skel.set_bone_pose_position(idx[n + o], (g["local"][n + o] as Vector3) * float(estica[n]))

	# --- corpo inteiro: pulo, assento e achatamento ---
	var esc: Vector3 = actor.get("base_scale", model.scale)
	var chao: float = float(actor["ground_offset_y"])
	if motor:
		return # a inclinação da cadeira motorizada fica com o CharacterDirector
	var sq: float = p["sq"]
	model.scale = Vector3(esc.x / sqrt(sq), esc.y * sq, esc.z / sqrt(sq))
	model.position = Vector3(float(p["sx"]) * esc.x, chao + float(actor.get("seat_surface_offset", 0.0)) * sb + float(p["y"]) * esc.y * (1.0 - sb * 0.55), lerpf(0.0, 0.08, sb))
	if bool(actor.get("tem_cadeira", false)):
		# levantou na frente da própria cadeira
		model.position.z = lerpf(0.52, 0.08, sb)
	# Quem levanta da cadeira quente vira para a câmera
	model.rotation.y = 0.75 * (1.0 - sb) if bool(actor.get("tem_cadeira", false)) and str(actor.get("state", "")) == "seated_hotseat" else 0.0


static func _filho(o: String, r: Basis, R: Dictionary, P: Dictionary, pos: Dictionary) -> void:
	var pai: String = PAI[o]
	P[o] = P[pai] + (R[pai] as Basis) * (pos[o] - pos[pai])
	R[o] = r


static func _arco(a: Vector3, b: Vector3) -> Quaternion:
	var x := a.normalized()
	var y := b.normalized()
	if x.is_zero_approx() or y.is_zero_approx() or x.dot(y) > 0.99999:
		return Quaternion.IDENTITY
	if x.dot(y) < -0.9999:
		return Quaternion(Vector3(0, 0, 1), PI)
	return Quaternion(x, y)
