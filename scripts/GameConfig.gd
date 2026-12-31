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
		"path": "res://assets/models/contestants/buiu-brainshow.glb",
		"portrait": "res://assets/portraits/buiu.jpg",
		"color": Color("#ef4444"),
		"bio": "Cria do Rio de Janeiro, do complexo, ele vem pra mostrar que é o ser mais inteligente da história, flamenguista nato!",
	},
	{
		"id": "windust-brainshow",
		"name": "Windust",
		"full_name": "Windust (Brain Show 3D)",
		"path": "res://assets/models/contestants/windust-brainshow.glb",
		"portrait": "res://assets/portraits/windust.jpg",
		"color": Color("#f59e0b"),
		"bio": "Teve sua cara queimada na infância, agora cuida de crianças de ONG, dirige ônibus por toda São Paulo e é eleitor ferrenho do Painho!",
	},
	{
		"id": "essency-brainshow",
		"name": "Essency",
		"full_name": "Essency (Brain Show 3D • Motorizada)",
		"path": "res://assets/models/contestants/essency-brainshow.glb",
		"portrait": "res://assets/portraits/essency.jpg",
		"color": Color("#ec4899"),
		"bio": "Um dos melhores do mundo em tudo!",
	},
	{
		"id": "juju-brainshow",
		"name": "Juju",
		"full_name": "Juju (Brain Show 3D)",
		"path": "res://assets/models/contestants/juju-brainshow.glb",
		"portrait": "res://assets/portraits/juju.jpg",
		"color": Color("#38bdf8"),
		"bio": "Chegando com tudo no estúdio pronta para dominar o palco e levar o prêmio milionário!",
	},
	{
		"id": "nynxy-brainshow",
		"name": "Nynxy",
		"full_name": "Nynxy (Brain Show 3D)",
		"path": "res://assets/models/contestants/nynxy-brainshow.glb",
		"portrait": "res://assets/portraits/nynxy.jpg",
		"color": Color("#a78bfa"),
		"bio": "Uma pessoa com TDAH altíssimo e mono Soraka, agora é padeira e macumbeira!",
	},
	{
		"id": "remix-brainshow",
		"name": "Remix",
		"full_name": "Remix (Brain Show 3D)",
		"path": "res://assets/models/contestants/remix-brainshow.glb",
		"portrait": "res://assets/portraits/remix.jpg",
		"color": Color("#22c55e"),
		"bio": "Sempre na estratégia fina, pronto pra virar qualquer jogo no palco do Show do Buiu!",
	},
	{
		"id": "fainho-brainshow",
		"name": "Fainho",
		"full_name": "Fainho (Brain Show 3D)",
		"path": "res://assets/models/contestants/fainho-brainshow.glb",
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


static func get_portrait_for_name(player_name: String) -> String:
	var target := player_name.strip_edges().to_lower()
	for c in CONTESTANTS:
		if str(c["name"]).to_lower() == target:
			return str(c.get("portrait", ""))
	return ""


# Catálogo completo de avatares 3D (7 Brain Show 3D + 7 Realistas da Turma + 9 Clássicos)
const AVATAR_CATALOG := [
	{"id": "buiu-brainshow", "label": "Buiu (Brain Show 3D)", "rarity": "LENDÁRIO", "custom": true, "motorized": false, "height": 1.52, "path": "res://assets/models/contestants/buiu-brainshow.glb"},
	{"id": "windust-brainshow", "label": "Windust (Brain Show 3D)", "rarity": "LENDÁRIO", "custom": true, "motorized": false, "height": 1.52, "path": "res://assets/models/contestants/windust-brainshow.glb"},
	{"id": "essency-brainshow", "label": "Essency (Brain Show • Motorizada)", "rarity": "LENDÁRIO", "custom": true, "motorized": true, "height": 1.35, "path": "res://assets/models/contestants/essency-brainshow.glb"},
	{"id": "juju-brainshow", "label": "Juju (Brain Show 3D)", "rarity": "LENDÁRIO", "custom": true, "motorized": false, "height": 1.50, "path": "res://assets/models/contestants/juju-brainshow.glb"},
	{"id": "nynxy-brainshow", "label": "Nynxy (Brain Show 3D)", "rarity": "LENDÁRIO", "custom": true, "motorized": false, "height": 1.50, "path": "res://assets/models/contestants/nynxy-brainshow.glb"},
	{"id": "remix-brainshow", "label": "Remix (Brain Show 3D)", "rarity": "LENDÁRIO", "custom": true, "motorized": false, "height": 1.52, "path": "res://assets/models/contestants/remix-brainshow.glb"},
	{"id": "fainho-brainshow", "label": "Fainho (Brain Show 3D)", "rarity": "LENDÁRIO", "custom": true, "motorized": false, "height": 1.54, "path": "res://assets/models/contestants/fainho-brainshow.glb"},
	{"id": "buiu-custom", "label": "Buiu (Realista 3D)", "rarity": "ÉPICO", "custom": true, "motorized": false, "height": 1.75, "path": "res://assets/models/contestants/buiu-custom.glb"},
	{"id": "windust-custom", "label": "Windust (Realista 3D)", "rarity": "ÉPICO", "custom": true, "motorized": false, "height": 1.75, "path": "res://assets/models/contestants/windust-custom.glb"},
	{"id": "essency-custom", "label": "Essency (Realista • Motorizada)", "rarity": "ÉPICO", "custom": true, "motorized": true, "height": 1.35, "path": "res://assets/models/contestants/essency-custom.glb"},
	{"id": "juju-custom", "label": "Juju (Realista 3D)", "rarity": "ÉPICO", "custom": true, "motorized": false, "height": 1.75, "path": "res://assets/models/contestants/juju-custom.glb"},
	{"id": "nynxy-custom", "label": "Nynxy (Realista 3D)", "rarity": "ÉPICO", "custom": true, "motorized": false, "height": 1.75, "path": "res://assets/models/contestants/nynxy-custom.glb"},
	{"id": "remix-custom", "label": "Remix (Realista 3D)", "rarity": "ÉPICO", "custom": true, "motorized": false, "height": 1.75, "path": "res://assets/models/contestants/remix-custom.glb"},
	{"id": "fainho-custom", "label": "Fainho (Realista 3D)", "rarity": "ÉPICO", "custom": true, "motorized": false, "height": 1.75, "path": "res://assets/models/contestants/fainho-custom.glb"},
	{"id": "rowan-abernathy", "label": "Rowan (Clássico)", "rarity": "COMUM", "custom": false, "motorized": false, "height": 1.44, "path": "res://assets/models/contestants/rowan-abernathy.glb"},
	{"id": "bo-liang", "label": "Bo Liang (Clássico)", "rarity": "COMUM", "custom": false, "motorized": false, "height": 1.44, "path": "res://assets/models/contestants/bo-liang.glb"},
	{"id": "freja-madsen", "label": "Freja (Clássico)", "rarity": "COMUM", "custom": false, "motorized": false, "height": 1.44, "path": "res://assets/models/contestants/freja-madsen.glb"},
	{"id": "kavya-joshi", "label": "Kavya (Clássico)", "rarity": "COMUM", "custom": false, "motorized": false, "height": 1.44, "path": "res://assets/models/contestants/kavya-joshi.glb"},
	{"id": "zoraida-juarez", "label": "Zoraida (Clássico)", "rarity": "COMUM", "custom": false, "motorized": false, "height": 1.44, "path": "res://assets/models/contestants/zoraida-juarez.glb"},
	{"id": "twiglet-sproutwood", "label": "Twiglet (Clássico)", "rarity": "COMUM", "custom": false, "motorized": false, "height": 1.44, "path": "res://assets/models/contestants/twiglet-sproutwood.glb"},
	{"id": "amara-wanjiku", "label": "Amara (Clássico)", "rarity": "COMUM", "custom": false, "motorized": false, "height": 1.44, "path": "res://assets/models/contestants/amara-wanjiku.glb"},
	{"id": "rafaela-iglesias", "label": "Rafaela (Clássico)", "rarity": "RARO", "custom": false, "motorized": false, "height": 1.44, "path": "res://assets/models/contestants/rafaela-iglesias.glb"},
	{"id": "pia-barbarigo", "label": "Pia (Clássico)", "rarity": "RARO", "custom": false, "motorized": false, "height": 1.44, "path": "res://assets/models/contestants/pia-barbarigo.glb"},
]


static func is_motorized_avatar(avatar_id: String) -> bool:
	for a in AVATAR_CATALOG:
		if str(a["id"]) == avatar_id:
			return bool(a.get("motorized", false))
	return false


static func get_avatar_target_height(avatar_id: String) -> float:
	for a in AVATAR_CATALOG:
		if str(a["id"]) == avatar_id:
			return float(a.get("height", 1.75))
	return 1.75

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

# Foco oficial nos 2 Minigames principais: 1) Show do Buiu (Show do Milhão)  2) Duelo X1: Mata-Mata
const MINIGAMES := [
	{
		"id": "show_do_buiu",
		"index": 1,
		"name": "Show do Buiu",
		"subtitle": "Show do Milhão • Escada progressiva até R$ 1.000.000 • 6 Universitários VIP (+20%) • Cartas & Pulos",
		"accent": Color("#21c25e"),
	},
	{
		"id": "duelo_x1",
		"index": 2,
		"name": "Duelo X1: Mata-Mata",
		"subtitle": "Cada um escolhe um adversário e tira X1 com 10 perguntas cada — quem perder zera o cofre!",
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
