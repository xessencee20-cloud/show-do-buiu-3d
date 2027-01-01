class_name Historico
extends RefCounted
## Memória do programa entre uma partida e outra: ranking, recordes e títulos.
## Guarda em user://historico.json. Robôs aparecem na partida, mas não entram no ranking.

const CAMINHO := "user://historico.json"
const MAX_PARTIDAS := 60
const MODOS := {"temporada": "Temporada", "milhao": "Show do Milhão", "x1": "Duelo X1", "outro": "Partida"}
## O que se soma de cada pessoa durante a partida
const SOMAS := ["acertos", "erros", "paradas", "milhoes", "bonus", "palpites_bons", "palpites_ruins", "x1_vitorias", "x1_derrotas", "roubos"]

## chave no acumulado, título, formato do valor e o que precisa para valer
const TITULOS := [
	{"id": "rei", "nome": "Rei do Show", "campo": "vitorias", "frase": "%s vitórias", "um": "1 vitória", "sobre": "quem mais venceu partidas"},
	{"id": "milhao", "nome": "Dono do Milhão", "campo": "milhoes", "frase": "%s vezes no milhão", "um": "1 vez no milhão", "sobre": "quem mais acertou a pergunta do milhão"},
	{"id": "univ", "nome": "Rei dos Universitários", "campo": "bonus", "dinheiro": true, "frase": "%s em bônus", "sobre": "quem mais ganhou ajudando os outros"},
	{"id": "x1", "nome": "Rei do X1", "campo": "x1_vitorias", "frase": "%s duelos vencidos", "um": "1 duelo vencido", "sobre": "quem mais venceu duelos"},
	{"id": "sabichao", "nome": "Sabichão", "campo": "aproveitamento", "frase": "%s%% de acerto", "sobre": "maior aproveitamento, com pelo menos 10 respostas"},
	{"id": "embalo", "nome": "Embalado", "campo": "sequencia", "minimo": 3, "frase": "%s certas seguidas", "sobre": "maior sequência de acertos"},
	{"id": "pefrio", "nome": "Maior Pé-Frio", "campo": "erros", "ruim": true, "frase": "%s eliminações", "um": "1 eliminação", "sobre": "quem mais caiu errando"},
	{"id": "furado", "nome": "Universitário Furado", "campo": "palpites_ruins", "ruim": true, "frase": "%s palpites errados", "um": "1 palpite errado", "sobre": "quem mais ajudou a errar"},
	{"id": "freio", "nome": "Pé no Freio", "campo": "paradas", "ruim": true, "frase": "parou %s vezes", "um": "parou 1 vez", "sobre": "quem mais preferiu parar"},
]

var caminho := CAMINHO
var dados := {"versao": 1, "pessoas": {}, "partidas": []}
var _atual: Dictionary = {} # índice do jogador -> números desta partida
var _modo := ""


func _init(arquivo: String = CAMINHO) -> void:
	caminho = arquivo
	var t := FileAccess.get_file_as_string(caminho) if FileAccess.file_exists(caminho) else ""
	if t.is_empty():
		return
	var d: Variant = JSON.parse_string(t)
	if d is Dictionary and d.get("pessoas") is Dictionary and d.get("partidas") is Array:
		dados = d
	else:
		# Arquivo estragado: guarda uma cópia e recomeça, em vez de travar o jogo
		DirAccess.copy_absolute(ProjectSettings.globalize_path(caminho), ProjectSettings.globalize_path(caminho + ".defeito"))


func _salvar() -> void:
	# Grava ao lado e troca, para uma queda de energia não apagar tudo
	var f := FileAccess.open(caminho + ".novo", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(dados))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(caminho + ".novo"), ProjectSettings.globalize_path(caminho))


func apagar() -> void:
	dados = {"versao": 1, "pessoas": {}, "partidas": []}
	_salvar()


# ---- durante a partida

func iniciar(modo: String) -> void:
	_modo = modo
	_atual = {}


func aberta() -> bool:
	return not _modo.is_empty()


func _de(idx: int) -> Dictionary:
	if not _atual.has(idx):
		var n := {"sequencia": 0, "_seq": 0, "caiu_valendo": 0}
		for c in SOMAS:
			n[c] = 0
		_atual[idx] = n
	return _atual[idx]


func somar(idx: int, campo: String, valor: int = 1) -> void:
	if aberta() and idx >= 0:
		var n := _de(idx)
		n[campo] = int(n.get(campo, 0)) + valor


## Resposta na cadeira quente ou no X1. "valendo" é o prêmio que estava em jogo; só a cadeira quente elimina.
func respondeu(idx: int, certo: bool, valendo: int = 0, elimina: bool = true) -> void:
	if not aberta() or idx < 0:
		return
	var n := _de(idx)
	if certo:
		n["acertos"] += 1
		n["_seq"] += 1
		n["sequencia"] = maxi(n["sequencia"], n["_seq"])
	else:
		n["_seq"] = 0
		if elimina:
			n["erros"] += 1
			n["caiu_valendo"] = maxi(n["caiu_valendo"], valendo)
		else:
			n["erros_x1"] = int(n.get("erros_x1", 0)) + 1


## Encerra a partida. Devolve o resumo (com os títulos da noite e os recordes batidos), ou vazio se já tinha sido encerrada.
func fechar(ranked: Array, apresentador: String) -> Dictionary:
	if not aberta() or ranked.is_empty():
		return {}
	var r := {"id": "%d-%d" % [int(Time.get_unix_time_from_system()), randi() % 100000], "quando": Time.get_datetime_string_from_system(false, true).substr(0, 16), "modo": _modo, "apresentador": apresentador, "jogadores": []}
	for p in ranked:
		var n := _de(int(p["id"])).duplicate()
		n.erase("_seq")
		n["nome"] = str(p["name"])
		n["boneco"] = str(p.get("avatar_id", ""))
		n["premio"] = int(p["balance"])
		n["robo"] = bool(p.get("is_bot", false))
		r["jogadores"].append(n)
	_modo = ""
	return registrar(r)


## Guarda uma partida pronta (daqui ou recebida de quem abriu a sala). A mesma partida nunca entra duas vezes.
func registrar(bruto: Dictionary) -> Dictionary:
	var r := _limpar(bruto)
	if r.is_empty():
		return {}
	for m in dados["partidas"]:
		if str(m.get("id", "")) == r["id"]:
			return {}
	r["titulos"] = titulos_da_noite(r)
	var antes := recordes()
	var tinha: bool = not (dados["partidas"] as Array).is_empty()
	for i in range(r["jogadores"].size()):
		var n: Dictionary = r["jogadores"][i]
		if n["robo"]:
			continue
		var k := chave(n["nome"])
		var t: Dictionary = dados["pessoas"].get(k, {})
		t["nome"] = n["nome"]
		t["boneco"] = n["boneco"]
		t["partidas"] = int(t.get("partidas", 0)) + 1
		t["vitorias"] = int(t.get("vitorias", 0)) + (1 if i == 0 and int(n["premio"]) > 0 else 0)
		if r["modo"] != "x1":
			# No X1 avulso todo mundo começa com dinheiro dado, então não conta como prêmio
			t["total"] = int(t.get("total", 0)) + int(n["premio"])
			t["melhor"] = maxi(int(t.get("melhor", 0)), int(n["premio"]))
		t["sequencia"] = maxi(int(t.get("sequencia", 0)), int(n["sequencia"]))
		t["erros_x1"] = int(t.get("erros_x1", 0)) + int(n["erros_x1"])
		for c in SOMAS:
			t[c] = int(t.get(c, 0)) + int(n[c])
		dados["pessoas"][k] = t
	dados["partidas"].push_front(r)
	if dados["partidas"].size() > MAX_PARTIDAS:
		dados["partidas"].resize(MAX_PARTIDAS)
	_salvar()
	r = r.duplicate(true)
	r["recordes"] = _batidos(antes, recordes()) if tinha else []
	return r


## Confere tipos e tamanhos: o resumo pode ter vindo pela internet
static func _limpar(b: Dictionary) -> Dictionary:
	if not (b.get("jogadores") is Array) or str(b.get("id", "")).is_empty():
		return {}
	var modo := str(b.get("modo", "outro"))
	var r := {"id": str(b["id"]).left(40), "quando": str(b.get("quando", "")).left(16), "modo": modo if MODOS.has(modo) else "outro", "apresentador": str(b.get("apresentador", "")).left(24), "jogadores": []}
	for q in (b["jogadores"] as Array).slice(0, 7):
		if not (q is Dictionary) or str(q.get("nome", "")).strip_edges().is_empty():
			continue
		var n := {"nome": str(q["nome"]).strip_edges().left(24), "boneco": str(q.get("boneco", "")).left(40), "robo": bool(q.get("robo", false))}
		for c in SOMAS + ["sequencia", "premio", "caiu_valendo", "erros_x1"]:
			var v: Variant = q.get(c, 0)
			n[c] = clampi(int(v), 0, 100_000_000) if (v is int or v is float) else 0
		r["jogadores"].append(n)
	return r if not r["jogadores"].is_empty() else {}


static func chave(nome: String) -> String:
	return nome.strip_edges().to_lower()


# ---- títulos e recordes

static func _maior(jogadores: Array, campo: String) -> Dictionary:
	var m: Dictionary = {}
	for n in jogadores:
		if int(n[campo]) > int(m.get(campo, 0)):
			m = n
	return m


static func titulos_da_noite(r: Dictionary) -> Array:
	var js: Array = r["jogadores"]
	var out: Array = []
	var u := _maior(js, "bonus")
	if not u.is_empty():
		out.append({"id": "univ", "titulo": "Rei dos Universitários", "nome": u["nome"], "detalhe": "+" + GameConfig.format_money(u["bonus"])})
	var x := _maior(js, "x1_vitorias")
	if not x.is_empty():
		out.append({"id": "x1", "titulo": "Rei do X1", "nome": x["nome"], "detalhe": "%d %s" % [x["x1_vitorias"], "duelo" if int(x["x1_vitorias"]) == 1 else "duelos"]})
	var e := _maior(js, "sequencia")
	if not e.is_empty() and int(e["sequencia"]) >= 5:
		out.append({"id": "embalo", "titulo": "Embalado da Noite", "nome": e["nome"], "detalhe": "%d certas seguidas" % e["sequencia"]})
	var f := _maior(js, "caiu_valendo")
	if not f.is_empty():
		out.append({"id": "pefrio", "titulo": "Pé-Frio da Noite", "nome": f["nome"], "detalhe": "caiu valendo " + GameConfig.format_money(f["caiu_valendo"])})
	return out


static func aproveitamento(t: Dictionary) -> int:
	var total: int = int(t.get("acertos", 0)) + int(t.get("erros", 0)) + int(t.get("erros_x1", 0))
	return roundi(100.0 * int(t.get("acertos", 0)) / total) if total >= 10 else 0


## Quem tem cada título hoje. Empate fica com quem tem menos partidas (precisou de menos para chegar lá).
func titulos() -> Array:
	var out: Array = []
	for d in TITULOS:
		var dono: Dictionary = {}
		var valor := 0
		for k in dados["pessoas"]:
			var t: Dictionary = dados["pessoas"][k]
			var v: int = aproveitamento(t) if d["campo"] == "aproveitamento" else int(t.get(d["campo"], 0))
			if v < int(d.get("minimo", 1)):
				continue
			if v > valor or (v == valor and int(t["partidas"]) < int(dono.get("partidas", 0))):
				valor = v
				dono = t
		var s := ""
		if not dono.is_empty():
			s = str(d["um"]) if valor == 1 and d.has("um") else str(d["frase"]) % (GameConfig.format_money(valor) if d.get("dinheiro", false) else str(valor))
		out.append({"id": d["id"], "nome": d["nome"], "sobre": d["sobre"], "ruim": d.get("ruim", false), "dono": dono, "detalhe": s})
	return out


func recordes() -> Dictionary:
	var r := {}
	for par in [["melhor", "Maior prêmio numa partida"], ["sequencia", "Maior sequência de acertos"], ["total", "Mais dinheiro somado"]]:
		for k in dados["pessoas"]:
			var t: Dictionary = dados["pessoas"][k]
			if int(t.get(par[0], 0)) > int(r.get(par[0], {}).get("valor", 0)):
				r[par[0]] = {"nome": t["nome"], "boneco": t["boneco"], "valor": int(t[par[0]]), "titulo": par[1]}
	return r


static func _batidos(antes: Dictionary, depois: Dictionary) -> Array:
	var out: Array = []
	for c in ["melhor", "sequencia"]:
		if depois.has(c) and int(depois[c]["valor"]) > int(antes.get(c, {}).get("valor", 0)):
			var v: int = depois[c]["valor"]
			out.append({"titulo": depois[c]["titulo"], "nome": depois[c]["nome"], "detalhe": GameConfig.format_money(v) if c == "melhor" else "%d certas" % v})
	return out


func ranking() -> Array:
	var l: Array = dados["pessoas"].values()
	l.sort_custom(func(a, b):
		for c in ["vitorias", "total", "acertos"]:
			if int(a.get(c, 0)) != int(b.get(c, 0)):
				return int(a.get(c, 0)) > int(b.get(c, 0))
		return str(a["nome"]) < str(b["nome"]))
	return l
