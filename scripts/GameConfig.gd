class_name GameConfig
extends RefCounted

const HOSTS := [
	{
		"id": "julian-ashworth",
		"name": "Julian Ashworth",
		"subtitle": "Terno de Gala (Padrão)",
		"path": "res://assets/models/hosts/julian-ashworth.glb",
	},
	{
		"id": "rodrigo-espinosa",
		"name": "Rodrigo Espinosa",
		"subtitle": "Apresentador Executivo",
		"path": "res://assets/models/hosts/rodrigo-espinosa.glb",
	},
	{
		"id": "kojo-asante",
		"name": "Kojo Asante",
		"subtitle": "Apresentador Carismático",
		"path": "res://assets/models/hosts/kojo-asante.glb",
	},
]

# Os 7 participantes oficiais do SHOW DO BUIU (estilo Brain Show / Cozy Storybook 3D)
const CONTESTANTS := [
	{
		"id": "rowan-abernathy",
		"name": "Buiu",
		"full_name": "Buiu (Rowan)",
		"path": "res://assets/models/contestants/rowan-abernathy.glb",
		"color": Color("#38bdf8"),
		"bio": "Cria do Rio de Janeiro, do complexo, ele vem pra mostrar que é o ser mais inteligente da história, flamenguista nato!",
	},
	{
		"id": "bo-liang",
		"name": "Windust",
		"full_name": "Windust (Bo Liang)",
		"path": "res://assets/models/contestants/bo-liang.glb",
		"color": Color("#f59e0b"),
		"bio": "Teve sua cara queimada na infância, agora cuida de crianças de ONG, dirige ônibus por toda São Paulo e é eleitor ferrenho do Painho!",
	},
	{
		"id": "freja-madsen",
		"name": "Essency",
		"full_name": "Essency (Freja)",
		"path": "res://assets/models/contestants/freja-madsen.glb",
		"color": Color("#ec4899"),
		"bio": "Um dos melhores do mundo em tudo!",
	},
	{
		"id": "kavya-joshi",
		"name": "Juju",
		"full_name": "Juju (Kavya)",
		"path": "res://assets/models/contestants/kavya-joshi.glb",
		"color": Color("#a78bfa"),
		"bio": "Chegando com tudo no estúdio pronta para dominar o palco e levar o prêmio milionário!",
	},
	{
		"id": "zoraida-juarez",
		"name": "Nynxy",
		"full_name": "Nynxy (Zoraida)",
		"path": "res://assets/models/contestants/zoraida-juarez.glb",
		"color": Color("#06b6d4"),
		"bio": "Uma pessoa com TDAH altíssimo e mono Soraka, agora é padeira e macumbeira!",
	},
	{
		"id": "twiglet-sproutwood",
		"name": "Remix",
		"full_name": "Remix (Twiglet)",
		"path": "res://assets/models/contestants/twiglet-sproutwood.glb",
		"color": Color("#22c55e"),
		"bio": "Sempre na estratégia fina, pronto pra virar qualquer jogo no palco do Show do Buiu!",
	},
	{
		"id": "amara-wanjiku",
		"name": "Fainho",
		"full_name": "Fainho (Amara)",
		"path": "res://assets/models/contestants/amara-wanjiku.glb",
		"color": Color("#fb7185"),
		"bio": "Um ser corcunda, vem pra ganhar o prêmio milionário, porque é recusado em todos os trabalhos por ser PCD!",
	},
]


static func get_bio_for_name(player_name: String) -> String:
	var target := player_name.strip_edges().to_lower()
	for c in CONTESTANTS:
		if str(c["name"]).to_lower() == target:
			return str(c.get("bio", ""))
	return ""

# Catálogo completo de 9 avatares Cozy Storybook 3D disponíveis no editor do lobby
const AVATAR_CATALOG := [
	{"id": "rowan-abernathy", "label": "Rowan", "path": "res://assets/models/contestants/rowan-abernathy.glb"},
	{"id": "bo-liang", "label": "Bo Liang", "path": "res://assets/models/contestants/bo-liang.glb"},
	{"id": "freja-madsen", "label": "Freja", "path": "res://assets/models/contestants/freja-madsen.glb"},
	{"id": "kavya-joshi", "label": "Kavya", "path": "res://assets/models/contestants/kavya-joshi.glb"},
	{"id": "zoraida-juarez", "label": "Zoraida", "path": "res://assets/models/contestants/zoraida-juarez.glb"},
	{"id": "twiglet-sproutwood", "label": "Twiglet", "path": "res://assets/models/contestants/twiglet-sproutwood.glb"},
	{"id": "amara-wanjiku", "label": "Amara", "path": "res://assets/models/contestants/amara-wanjiku.glb"},
	{"id": "rafaela-iglesias", "label": "Rafaela", "path": "res://assets/models/contestants/rafaela-iglesias.glb"},
	{"id": "pia-barbarigo", "label": "Pia", "path": "res://assets/models/contestants/pia-barbarigo.glb"},
]

const ANIMATIONS := {
	"breathing_idle": "res://assets/animations/breathing_idle.glb",
	"happy_walk": "res://assets/animations/happy_walk.glb",
	"sad_walk": "res://assets/animations/sad_walk.glb",
	"two_hand_wave": "res://assets/animations/two_hand_wave.glb",
	"pointing_forward": "res://assets/animations/pointing_forward.glb",
	"clapping": "res://assets/animations/clapping.glb",
	"cheering": "res://assets/animations/cheering.glb",
	"victory": "res://assets/animations/victory.glb",
	"defeated": "res://assets/animations/defeated.glb",
	"formal_bow": "res://assets/animations/formal_bow.glb",
}

# Somente vozes Edge-TTS HD verificadas ao vivo (zero fallback silencioso para robô!)
const VOICES := [
	{"id": "pt-BR-ThalitaMultilingualNeural", "label": "Thalita HD — Ultra Fluida PT-BR (Recomendada)"},
	{"id": "pt-BR-AntonioNeural", "label": "Antônio — Apresentador Clássico PT-BR (Edge-TTS)"},
	{"id": "en-US-AndrewMultilingualNeural", "label": "Andrew HD — Apresentador Masculino Multilíngue"},
	{"id": "en-US-BrianMultilingualNeural", "label": "Brian HD — Descontraído Multilíngue"},
	{"id": "pt-BR-FranciscaNeural", "label": "Francisca — Apresentadora PT-BR (Edge-TTS)"},
	{"id": "en-US-AvaMultilingualNeural", "label": "Ava HD — Expressiva Multilíngue"},
	{"id": "piper-offline", "label": "Faber — Modo 100% Offline (Piper)"},
]

# Escada progressiva de 7 degraus: Fácil -> Fácil -> Média -> Média -> Difícil -> Difícil -> Milhão!
const PRIZE_LADDER := [
	{"step": 1, "label": "R$ 1 mil", "hit": 1000, "stop": 0, "err": 0, "difficulty": "Fácil", "is_million": false},
	{"step": 2, "label": "R$ 5 mil", "hit": 5000, "stop": 1000, "err": 500, "difficulty": "Fácil", "is_million": false},
	{"step": 3, "label": "R$ 20 mil", "hit": 20000, "stop": 5000, "err": 2500, "difficulty": "Média", "is_million": false},
	{"step": 4, "label": "R$ 50 mil", "hit": 50000, "stop": 20000, "err": 10000, "difficulty": "Média", "is_million": false},
	{"step": 5, "label": "R$ 150 mil", "hit": 150000, "stop": 50000, "err": 25000, "difficulty": "Difícil", "is_million": false},
	{"step": 6, "label": "R$ 500 mil", "hit": 500000, "stop": 150000, "err": 75000, "difficulty": "Difícil", "is_million": false},
	{"step": 7, "label": "R$ 1 MILHÃO", "hit": 1000000, "stop": 500000, "err": 0, "difficulty": "Milhão", "is_million": true},
]

const MINIGAMES := [
	{
		"id": "show_do_buiu",
		"index": 1,
		"name": "Show do Buiu",
		"subtitle": "Escada progressiva até R$ 1.000.000 • 6 Universitários VIP (+20%) • Cartas & Pulos",
		"accent": Color("#21c25e"),
	},
	{
		"id": "roubo_do_cofre",
		"index": 2,
		"name": "Roubo do Cofre",
		"subtitle": "Estilo Brain Show: escolha a categoria e ganhe R$ 60 mil ou roube R$ 50 mil de um amigo!",
		"accent": Color("#f59e0b"),
	},
	{
		"id": "duelo_x1",
		"index": 3,
		"name": "Duelo X1: Mata-Mata",
		"subtitle": "Cada um escolhe um adversário e tira X1 com 10 perguntas cada — quem perder zera o cofre!",
		"accent": Color("#ef4444"),
	},
	{
		"id": "tudo_ou_nada",
		"index": 4,
		"name": "Grande Final: Tudo ou Nada",
		"subtitle": "3 rodadas de aposta secreta (até ALL-IN 100%) — Rodada final vale DOBRO!",
		"accent": Color("#ec4899"),
	},
]

const LETTERS := ["A", "B", "C", "D"]


static func get_avatar_path(avatar_id: String) -> String:
	for a in AVATAR_CATALOG:
		if a["id"] == avatar_id:
			return a["path"]
	return CONTESTANTS[0]["path"]


static func format_money(value: int) -> String:
	var n: int = max(0, value)
	var s: String = str(n)
	var out: String = ""
	var count: int = 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "." + out
	return "R$ " + out


static func get_difficulty_color(diff: String) -> Color:
	match diff:
		"Fácil":
			return Color("#4ade80")
		"Média":
			return Color("#facc15")
		"Difícil":
			return Color("#fb923c")
		"Milhão":
			return Color("#f43f5e")
		_:
			return Color("#38bdf8")


static func get_universitarios_bonus(step_data: Dictionary) -> int:
	return int(round(float(step_data.get("hit", 1000)) * 0.20))


static func load_questions() -> Array:
	var f := FileAccess.open("res://assets/data/questions.json", FileAccess.READ)
	if f == null:
		push_error("Não foi possível abrir res://assets/data/questions.json")
		return []
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) == TYPE_ARRAY:
		return parsed
	return []
