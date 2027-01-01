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

# Os 7 participantes oficiais do SHOW DO BUIU (Estilo Brain Show 3D + retratos fofinhos!)
const CONTESTANTS := [
	{
		"id": "buiu-brainshow",
		"name": "Buiu",
		"full_name": "Buiu (Brain Show 3D)",
		"path": "res://assets/characters/buiu.scn",
		"portrait": "res://assets/portraits/buiu.jpg",
		"color": Color("#ef4444"),
		"bio": "Cria do Rio de Janeiro, do complexo, ele vem pra mostrar que é o ser mais inteligente da história, flamenguista nato!",
	},
	{
		"id": "windust-brainshow",
		"name": "Windust",
		"full_name": "Windust (Brain Show 3D)",
		"path": "res://assets/characters/windust.scn",
		"portrait": "res://assets/portraits/windust.jpg",
		"color": Color("#f59e0b"),
		"bio": "Teve sua cara queimada na infância, agora cuida de crianças de ONG, dirige ônibus por toda São Paulo e é eleitor ferrenho do Painho!",
	},
	{
		"id": "essency-brainshow",
		"name": "Essency",
		"full_name": "Essency (Brain Show 3D • Motorizada)",
		"path": "res://assets/characters/essency.scn",
		"portrait": "res://assets/portraits/essency.jpg",
		"color": Color("#ec4899"),
		"bio": "Um dos melhores do mundo em tudo!",
	},
	{
		"id": "juju-brainshow",
		"name": "Juju",
		"full_name": "Juju (Brain Show 3D)",
		"path": "res://assets/characters/juju.scn",
		"portrait": "res://assets/portraits/juju.jpg",
		"color": Color("#38bdf8"),
		"bio": "Chegando com tudo no estúdio pronta para dominar o palco e levar o prêmio milionário!",
	},
	{
		"id": "nynxy-brainshow",
		"name": "Nynxy",
		"full_name": "Nynxy (Brain Show 3D)",
		"path": "res://assets/characters/nynxy.scn",
		"portrait": "res://assets/portraits/nynxy.jpg",
		"color": Color("#a78bfa"),
		"bio": "Uma pessoa com TDAH altíssimo e mono Soraka, agora é padeira e macumbeira!",
	},
	{
		"id": "remix-brainshow",
		"name": "Remix",
		"full_name": "Remix (Brain Show 3D)",
		"path": "res://assets/characters/remix.scn",
		"portrait": "res://assets/portraits/remix.jpg",
		"color": Color("#22c55e"),
		"bio": "Sempre na estratégia fina, pronto pra virar qualquer jogo no palco do Show do Buiu!",
	},
	{
		"id": "fainho-brainshow",
		"name": "Fainho",
		"full_name": "Fainho (Brain Show 3D)",
		"path": "res://assets/characters/fainho.scn",
		"portrait": "res://assets/portraits/fainho.jpg",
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


static func get_portrait_path_for_avatar(avatar_id: String) -> String:
	for c in CONTESTANTS:
		if str(c["id"]) == avatar_id:
			return str(c["portrait"])
	return str(CONTESTANTS[0]["portrait"])


static func get_portrait_for_avatar(avatar_id: String) -> Texture2D:
	return load(get_portrait_path_for_avatar(avatar_id)) as Texture2D


static func get_portrait_for_name(player_name: String) -> String:
	var target := player_name.strip_edges().to_lower()
	for c in CONTESTANTS:
		if str(c["name"]).to_lower() == target:
			return str(c.get("portrait", ""))
	return ""


# Catálogo oficial: SOMENTE as 7 skins principais da turma (Brain Show 3D)
const AVATAR_CATALOG := [
	{"id": "buiu-brainshow", "label": "Buiu", "rarity": "PRINCIPAL", "custom": true, "motorized": false, "height": 1.62, "path": "res://assets/characters/buiu.scn"},
	{"id": "windust-brainshow", "label": "Windust", "rarity": "PRINCIPAL", "custom": true, "motorized": false, "height": 1.62, "path": "res://assets/characters/windust.scn"},
	{"id": "essency-brainshow", "label": "Essency (Motorizada)", "rarity": "PRINCIPAL", "custom": true, "motorized": true, "height": 1.52, "path": "res://assets/characters/essency.scn"},
	{"id": "juju-brainshow", "label": "Juju", "rarity": "PRINCIPAL", "custom": true, "motorized": false, "height": 1.62, "path": "res://assets/characters/juju.scn"},
	{"id": "nynxy-brainshow", "label": "Nynxy", "rarity": "PRINCIPAL", "custom": true, "motorized": false, "height": 1.62, "path": "res://assets/characters/nynxy.scn"},
	{"id": "remix-brainshow", "label": "Remix", "rarity": "PRINCIPAL", "custom": true, "motorized": false, "height": 1.62, "path": "res://assets/characters/remix.scn"},
	{"id": "fainho-brainshow", "label": "Fainho", "rarity": "PRINCIPAL", "custom": true, "motorized": false, "height": 1.62, "path": "res://assets/characters/fainho.scn"},
]


static func is_valid_avatar(avatar_id: String) -> bool:
	for a in AVATAR_CATALOG:
		if str(a["id"]) == avatar_id:
			return true
	return false


static func get_default_avatar_for_slot(slot_idx: int) -> String:
	if slot_idx >= 0 and slot_idx < CONTESTANTS.size():
		return str(CONTESTANTS[slot_idx]["id"])
	return str(CONTESTANTS[0]["id"])


static func is_motorized_avatar(avatar_id: String) -> bool:
	for a in AVATAR_CATALOG:
		if str(a["id"]) == avatar_id:
			return bool(a.get("motorized", false))
	return false


static func get_avatar_target_height(avatar_id: String) -> float:
	for a in AVATAR_CATALOG:
		if str(a["id"]) == avatar_id:
			return float(a.get("height", 1.62))
	return 1.62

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
	{"id": "auto", "label": "Automática: combina com quem apresenta"},
	{"id": "pt-BR-AntonioNeural", "label": "Antônio — Apresentador Masculino PT-BR (Nativo)"},
	{"id": "fr-FR-RemyMultilingualNeural", "label": "Remy HD — Voz Grave de Auditório (Multilíngue PT-BR)"},
	{"id": "it-IT-GiuseppeMultilingualNeural", "label": "Giuseppe HD — Empolgado de Palco (Multilíngue PT-BR)"},
	{"id": "en-US-AndrewMultilingualNeural", "label": "Andrew HD — Apresentador Carismático (Multilíngue PT-BR)"},
	{"id": "en-US-BrianMultilingualNeural", "label": "Brian HD — Descontraído (Multilíngue PT-BR)"},
	{"id": "de-DE-FlorianMultilingualNeural", "label": "Florian HD — Locutor de Estúdio (Multilíngue PT-BR)"},
	{"id": "pt-BR-ThalitaMultilingualNeural", "label": "Thalita HD — Ultra Fluida PT-BR (Feminina)"},
	{"id": "pt-BR-FranciscaNeural", "label": "Francisca — Apresentadora PT-BR (Feminina)"},
	{"id": "en-US-AvaMultilingualNeural", "label": "Ava HD — Expressiva (Multilíngue PT-BR)"},
	{"id": "piper-offline", "label": "Faber — Modo 100% Offline (Piper)"},
]

# Programa completo: 16 perguntas em 3 rodadas + a pergunta do milhão.
# Parar leva o que já ganhou; errar leva metade; na última, errar perde tudo.
const LADDER_COMPLETA := [
	{"step": 1, "label": "R$ 1 mil", "hit": 1000, "stop": 0, "err": 0, "difficulty": "Fácil", "is_million": false},
	{"step": 2, "label": "R$ 2 mil", "hit": 2000, "stop": 1000, "err": 500, "difficulty": "Fácil", "is_million": false},
	{"step": 3, "label": "R$ 3 mil", "hit": 3000, "stop": 2000, "err": 1000, "difficulty": "Fácil", "is_million": false},
	{"step": 4, "label": "R$ 4 mil", "hit": 4000, "stop": 3000, "err": 1500, "difficulty": "Fácil", "is_million": false},
	{"step": 5, "label": "R$ 5 mil", "hit": 5000, "stop": 4000, "err": 2000, "difficulty": "Fácil", "is_million": false},
	{"step": 6, "label": "R$ 10 mil", "hit": 10000, "stop": 5000, "err": 2500, "difficulty": "Média", "is_million": false},
	{"step": 7, "label": "R$ 20 mil", "hit": 20000, "stop": 10000, "err": 5000, "difficulty": "Média", "is_million": false},
	{"step": 8, "label": "R$ 30 mil", "hit": 30000, "stop": 20000, "err": 10000, "difficulty": "Média", "is_million": false},
	{"step": 9, "label": "R$ 40 mil", "hit": 40000, "stop": 30000, "err": 15000, "difficulty": "Média", "is_million": false},
	{"step": 10, "label": "R$ 50 mil", "hit": 50000, "stop": 40000, "err": 20000, "difficulty": "Média", "is_million": false},
	{"step": 11, "label": "R$ 100 mil", "hit": 100000, "stop": 50000, "err": 25000, "difficulty": "Difícil", "is_million": false},
	{"step": 12, "label": "R$ 200 mil", "hit": 200000, "stop": 100000, "err": 50000, "difficulty": "Difícil", "is_million": false},
	{"step": 13, "label": "R$ 300 mil", "hit": 300000, "stop": 200000, "err": 100000, "difficulty": "Difícil", "is_million": false},
	{"step": 14, "label": "R$ 400 mil", "hit": 400000, "stop": 300000, "err": 150000, "difficulty": "Difícil", "is_million": false},
	{"step": 15, "label": "R$ 500 mil", "hit": 500000, "stop": 400000, "err": 200000, "difficulty": "Difícil", "is_million": false},
	{"step": 16, "label": "R$ 1 MILHÃO", "hit": 1000000, "stop": 500000, "err": 0, "difficulty": "Milhão", "is_million": true},
]

# Modo rápido: 7 perguntas
const LADDER_RAPIDA := [
	{"step": 1, "label": "R$ 1 mil", "hit": 1000, "stop": 0, "err": 0, "difficulty": "Fácil", "is_million": false},
	{"step": 2, "label": "R$ 5 mil", "hit": 5000, "stop": 1000, "err": 500, "difficulty": "Fácil", "is_million": false},
	{"step": 3, "label": "R$ 20 mil", "hit": 20000, "stop": 5000, "err": 2500, "difficulty": "Média", "is_million": false},
	{"step": 4, "label": "R$ 50 mil", "hit": 50000, "stop": 20000, "err": 10000, "difficulty": "Média", "is_million": false},
	{"step": 5, "label": "R$ 150 mil", "hit": 150000, "stop": 50000, "err": 25000, "difficulty": "Difícil", "is_million": false},
	{"step": 6, "label": "R$ 500 mil", "hit": 500000, "stop": 150000, "err": 75000, "difficulty": "Difícil", "is_million": false},
	{"step": 7, "label": "R$ 1 MILHÃO", "hit": 1000000, "stop": 500000, "err": 0, "difficulty": "Milhão", "is_million": true},
]

static var PRIZE_LADDER: Array = LADDER_COMPLETA


static func set_programa_completo(ligado: bool) -> void:
	PRIZE_LADDER = LADDER_COMPLETA if ligado else LADDER_RAPIDA


static func programa_completo() -> bool:
	return PRIZE_LADDER.size() == LADDER_COMPLETA.size()


static func pulos_iniciais() -> int:
	return 3 if programa_completo() else 2


## Número da rodada que começa neste degrau (2, 3 ou 4 = milhão), ou 0 se não começa nenhuma.
static func rodada_que_comeca(idx: int) -> int:
	if not programa_completo():
		return 0
	return {5: 2, 10: 3, 15: 4}.get(idx, 0)


static func degrau_tenso(step: Dictionary) -> bool:
	return str(step.get("difficulty", "")) in ["Difícil", "Milhão"]


# Foco oficial nos 2 Minigames principais: 1) Show do Buiu (Show do Milhão)  2) Duelo X1: Mata-Mata
const MINIGAMES := [
	{
		"id": "show_do_buiu",
		"index": 1,
		"name": "Show do Buiu",
		"subtitle": "Perguntas até R$ 1.000.000, com universitários, placas, cartas e pulos",
		"accent": Color("#21c25e"),
	},
	{
		"id": "duelo_x1",
		"index": 2,
		"name": "Duelo X1: Mata-Mata",
		"subtitle": "Escolha um rival. Quem perder zera o cofre.",
		"accent": Color("#ef4444"),
	},
]

const LETTERS := ["A", "B", "C", "D"]

# =============================================================================
# CATÁLOGO MODULAR DE SKINS & COSMÉTICOS (PRONTO PARA LOJA / DLC STEAM!)
# =============================================================================
const RARITY_COLORS := {
	"COMUM": Color("#94a3b8"),
	"RARO": Color("#38bdf8"),
	"ÉPICO": Color("#c084fc"),
	"LENDÁRIO": Color("#facc15"),
	"PRINCIPAL": Color("#facc15"),
}

const HATS_CATALOG := [
	{"id": "none", "name": "Sem Acessório", "rarity": "COMUM", "price_coins": 0, "icon": "✖️"},
	{"id": "cap_flame", "name": "Boné Rubro-Negro", "rarity": "RARO", "price_coins": 400, "icon": "🧢"},
	{"id": "party_cone", "name": "Chapéu Festa Neon", "rarity": "COMUM", "price_coins": 250, "icon": "🥳"},
	{"id": "top_hat", "name": "Cartola Milionária", "rarity": "ÉPICO", "price_coins": 900, "icon": "🎩"},
	{"id": "visor_cyber", "name": "Visor Cyber Neon", "rarity": "ÉPICO", "price_coins": 950, "icon": "🕶️"},
	{"id": "wizard_hat", "name": "Chapéu Místico", "rarity": "ÉPICO", "price_coins": 1000, "icon": "🧙"},
	{"id": "crown_mini", "name": "Coroa Real VIP", "rarity": "LENDÁRIO", "price_coins": 1800, "icon": "👑"},
	{"id": "halo_gold", "name": "Auréola Dourada", "rarity": "LENDÁRIO", "price_coins": 2000, "icon": "😇"},
]

const AURAS_CATALOG := [
	{"id": "none", "name": "Sem Aura", "rarity": "COMUM", "price_coins": 0, "color": Color("#64748b"), "icon": "✖️"},
	{"id": "emerald_vip", "name": "Brilho Esmeralda", "rarity": "RARO", "price_coins": 500, "color": Color("#22c55e"), "icon": "💚"},
	{"id": "neon_cyber", "name": "Pulso Cyber", "rarity": "ÉPICO", "price_coins": 1100, "color": Color("#06b6d4"), "icon": "⚡"},
	{"id": "flames_aura", "name": "Chamas da Arena", "rarity": "ÉPICO", "price_coins": 1200, "color": Color("#f97316"), "icon": "🔥"},
	{"id": "gold_ring", "name": "Aura Milionária", "rarity": "LENDÁRIO", "price_coins": 2200, "color": Color("#facc15"), "icon": "✨"},
]

const EMOTES_CATALOG := [
	{"id": "victory", "name": "Vitória Épica", "rarity": "RARO", "price_coins": 400, "icon": "🏆"},
	{"id": "cheering", "name": "Torcida Insana", "rarity": "COMUM", "price_coins": 200, "icon": "🎉"},
	{"id": "two_hand_wave", "name": "Aceno VIP", "rarity": "COMUM", "price_coins": 150, "icon": "👋"},
	{"id": "formal_bow", "name": "Reverência Gala", "rarity": "ÉPICO", "price_coins": 750, "icon": "🎩"},
	{"id": "clapping", "name": "Aplauso Deboche", "rarity": "RARO", "price_coins": 450, "icon": "👏"},
]

const COLOR_THEMES_CATALOG := [
	{"id": "sky", "name": "Azul Estúdio", "color": Color("#38bdf8")},
	{"id": "gold", "name": "Ouro Real", "color": Color("#f59e0b")},
	{"id": "pink", "name": "Rosa Neon", "color": Color("#ec4899")},
	{"id": "violet", "name": "Roxo Místico", "color": Color("#a78bfa")},
	{"id": "cyan", "name": "Ciano Cyber", "color": Color("#06b6d4")},
	{"id": "emerald", "name": "Esmeralda VIP", "color": Color("#22c55e")},
	{"id": "crimson", "name": "Rubro-Negro", "color": Color("#ef4444")},
	{"id": "coral", "name": "Coral Show", "color": Color("#fb7185")},
]


static func get_rarity_color(rarity: String) -> Color:
	return RARITY_COLORS.get(rarity, Color("#94a3b8"))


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


static func format_tv_stake(value: int) -> String:
	var n: int = max(0, value)
	if n == 0:
		return "R$ 0"
	if n >= 1000000:
		var m := n / 1000000
		return "%d MILHÃO" % m if m == 1 else "%d MILHÕES" % m
	if n >= 1000 and n % 1000 == 0:
		return "%d MIL" % (n / 1000)
	return format_money(n)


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


## Voz que combina com o boneco que apresenta
static func voz_do_boneco(avatar_id: String) -> String:
	return "pt-BR-ThalitaMultilingualNeural" if avatar_id.begins_with("juju") or avatar_id.begins_with("nynxy") else "pt-BR-AntonioNeural"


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
