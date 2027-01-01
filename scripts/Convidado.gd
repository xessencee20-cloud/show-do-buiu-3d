class_name Convidado
extends Node

## Este PC entrou na sala de outro. O palco 3D roda aqui mesmo: as cenas chegam prontas de quem abriu
## a sala e são repetidas na ordem; a voz é gerada neste PC. Nenhuma regra do jogo roda deste lado.

const ARQUIVO := "user://convidado.cfg"
const VERSAO_ESTADO := 2
# Só estes movimentos são aceitos de fora
const PODE := {
	"chars": ["face_host_toward", "move_host_to", "reset_all_to_vip", "trigger_host_gesture", "trigger_contestant_reaction", "trigger_all_vip_reaction", "walk_contestant_to_hot_seat", "walk_contestant_back_to_vip", "stage_podium"],
	"cam": ["add_trauma", "punch_in", "set_preset"],
	"stage": ["baixar_placas", "burst_confetti", "clear_follow_spotlight", "erguer_placas", "set_follow_spotlight_node", "set_follow_spotlight_point", "set_mood", "trigger_audience_cheer", "trigger_crowd_cheer", "trigger_crowd_gasp"],
	"led": ["show_blank", "show_podium", "show_question", "show_spotlight", "show_title", "show_universitarios", "show_x1_duel", "show_minigame_banner"],
	"voz": ["play_sfx", "set_bgm_mood", "speak", "stop_speech", "preparar"],
	"jogo": ["toast", "placas"],
}
const COM_PERGUNTA := ["question", "confirm", "reveal", "result", "universitarios", "cartas", "x1_question"]

var jogo # Main
var ativo := false # dentro de uma sala
var sala := ""
var eu := ""
var st: Dictionary = {}
var minha := -1

var _ws: WebSocketPeer = null
var _base := ""
var _tentando := false
var _falhas := 0
var _espera := 0.0
var _prazo := 0.0
var _mandou_ola := false
var _priv: Dictionary = {}
var _antes: Dictionary = {}
var _perfil: Dictionary = {}
var _sinal_perfis := ""
var _sinal_host := ""
var _sinal_janela := ""
var _form_de := -1
var _placas_em := -1
var _votei := false
var _reagiu := 0
var _resumo: Dictionary = {}
var _rotulo: Label = null # aviso da janela "Entrar na sala"

var raiz: Control
var painel: PanelContainer
var lista: VBoxContainer
var form: VBoxContainer
var reacoes: HBoxContainer
var lbl_rede: Label


# ---- entrar

func abrir_janela() -> void:
	jogo._clear_modal()
	jogo._add_modal_title("Entrar na sala", Color.WHITE, 24)
	jogo._add_modal_title("Digite o código que aparece no PC do seu amigo, ou cole o link.", Color("#cbd5e1"), 15)
	var cod := LineEdit.new()
	cod.placeholder_text = "BUIU-XXXXX"
	cod.alignment = HORIZONTAL_ALIGNMENT_CENTER
	cod.custom_minimum_size = Vector2(420, 52)
	cod.add_theme_font_size_override("font_size", 24)
	jogo.modal_box.add_child(cod)
	_rotulo = UiKit.label(jogo.modal_box, "", 15, UiKit.GOLD, 600)
	_rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rotulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var linha := _linha(jogo.modal_box)
	_botao(linha, "Entrar", func(): entrar(cod.text), true)
	_botao(linha, "Voltar", func():
		_desligar()
		jogo._close_modal())
	cod.text_submitted.connect(func(t): entrar(t))
	jogo._show_modal_animated()
	cod.grab_focus()


func entrar(texto: String) -> void:
	texto = texto.strip_edges()
	_base = jogo.SERVIDOR_PADRAO
	if not jogo.mp_server_url.is_empty() and jogo.mp_server_url != "local":
		_base = jogo.mp_server_url
	var i := texto.to_lower().find("/sala/")
	if i >= 0:
		_base = texto.substr(0, i)
		texto = texto.substr(i + 6)
	var cod := ""
	for ch in texto.to_upper():
		if (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9"):
			cod += ch
	if cod.length() == 9 and cod.begins_with("BUIU"):
		cod = cod.substr(4)
	if cod.length() != 5:
		_avisar("O código tem 5 letras ou números depois de BUIU.")
		return
	sala = "BUIU-" + cod
	_falhas = 0
	_tentando = true
	_ligar()
	_avisar("Entrando... Se o servidor estava dormindo, pode levar 1 minuto.")


func _avisar(t: String) -> void:
	if is_instance_valid(_rotulo):
		_rotulo.text = t
	if lbl_rede != null:
		lbl_rede.text = t


func _ligar() -> void:
	_mandou_ola = false
	_prazo = 80.0
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1024 * 1024
	_ws.max_queued_packets = 4096
	var b := _base.trim_suffix("/")
	if b.begins_with("https://"):
		b = "wss://" + b.substr(8)
	elif b.begins_with("http://"):
		b = "ws://" + b.substr(7)
	elif not b.begins_with("ws"):
		b = "wss://" + b
	if _ws.connect_to_url(b + "/ws") != OK:
		_ws = null
		_tentando = false
		_avisar("Esse endereço não parece certo.")


func _desligar() -> void:
	_tentando = false
	if _ws != null:
		_ws.close()
		_ws.poll()
		_ws = null


func _minha_chave() -> String:
	var cfg := ConfigFile.new()
	cfg.load(ARQUIVO)
	var k := str(cfg.get_value("eu", "chave", ""))
	if k.length() != 48:
		k = Crypto.new().generate_random_bytes(24).hex_encode()
		cfg.set_value("eu", "chave", k)
		cfg.save(ARQUIVO)
	_perfil = cfg.get_value("eu", "perfil", {})
	return k


func _process(delta: float) -> void:
	if not _tentando:
		return
	if _ws == null:
		_espera -= delta
		if _espera <= 0.0:
			_ligar()
		return
	_ws.poll()
	# Lê antes de olhar se fechou: o motivo da recusa chega junto com o encerramento
	while _ws != null and _ws.get_available_packet_count() > 0:
		var pkt := _ws.get_packet()
		if _ws.was_string_packet():
			_receber(pkt.get_string_from_utf8())
	if _ws == null:
		return
	match _ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _mandou_ola:
				_mandou_ola = true
				_ws.send_text(JSON.stringify({"type": "hello", "role": "client", "vista": true, "room": sala, "key": _minha_chave()}))
		WebSocketPeer.STATE_CONNECTING:
			_prazo -= delta
			if _prazo <= 0.0:
				_caiu()
		WebSocketPeer.STATE_CLOSED:
			_caiu()


func _caiu() -> void:
	_ws = null
	_falhas += 1
	if _falhas > (12 if ativo else 2):
		_terminar("Não deu para falar com a sala. Confira a internet e tente de novo.")
		return
	_espera = minf(1.0 * _falhas, 6.0)
	_avisar("Conexão caiu. Voltando...")


func _terminar(motivo: String) -> void:
	_desligar()
	if ativo:
		sair(motivo)
	else:
		_avisar(motivo)


func _receber(bruto: String) -> void:
	var m: Variant = JSON.parse_string(bruto)
	if not (m is Dictionary):
		return
	if m.get("fatal") == true:
		_terminar(str(m.get("error", "A sala foi encerrada.")))
		return
	match str(m.get("type", "")):
		"no_room":
			if not ativo or _falhas > 8:
				_terminar(str(m.get("error", "Sala não encontrada.")))
		"joined":
			eu = str(m.get("client_id", ""))
			_falhas = 0
		"state":
			if m.get("payload") is Dictionary:
				_estado(m["payload"])
		"private_state":
			_priv = m["payload"] if m.get("payload") is Dictionary else {}
			_janela()
		"cena":
			if ativo and m.get("payload") is Array:
				for c in m["payload"]:
					_cena(c)
		"host_disconnected":
			_avisar("O PC que abriu a sala caiu. Esperando voltar...")
		"host_back":
			_avisar("Sala " + sala)


func mandar(acao: String, dados: Dictionary = {}) -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify({"type": "action", "action": acao, "payload": dados}))


# ---- cenas

func _cena(c: Variant) -> void:
	if not (c is Array) or c.size() != 3 or not (c[2] is Array):
		return
	var alvo := str(c[0])
	var met := str(c[1])
	if not PODE.has(alvo) or not (met in PODE[alvo]):
		return
	var a: Array = _abrir(c[2])
	if alvo == "jogo":
		if met == "toast" and a.size() == 2 and a[1] is Color:
			jogo._show_money_toast(str(a[0]).left(120), a[1])
		elif met == "placas" and a.size() == 1:
			_placas_em = int(a[0])
			jogo._sync_all_vip_plaques(_placas_em)
		return
	if met == "stage_podium":
		var tres: Array[int] = []
		for x in a[0] if a.size() > 0 and a[0] is Array else []:
			if x is float and x >= 0 and x < jogo.players.size():
				tres.append(int(x))
		a = [tres]
	var obj: Object = jogo._alvo_da_cena(alvo)
	if a.size() <= obj.get_method_argument_count(met):
		obj.callv(met, a)
		if met == "reset_all_to_vip":
			jogo._sync_mp_seat_visibility()


func _abrir(v: Variant) -> Variant:
	if v is Array:
		return v.map(_abrir)
	if v is Dictionary:
		if v.size() == 1:
			if v.has("$c"):
				return Color.html(str(v["$c"])) if Color.html_is_valid(str(v["$c"])) else Color.WHITE
			if v.has("$v") and v["$v"] is Array and v["$v"].size() == 3:
				return Vector3(float(v["$v"][0]), float(v["$v"][1]), float(v["$v"][2]))
			if v.has("$n"):
				var i := int(v["$n"])
				return jogo.chars.contestants[i]["container"] if i >= 0 and i < jogo.chars.contestants.size() else null
		var d := {}
		for k in v:
			d[k] = _abrir(v[k])
		return d
	return v


# ---- estado

func _comecar() -> void:
	ativo = true
	jogo._session_token += 1
	jogo.timer_active = false
	jogo.waiting_advance = false
	jogo._close_modal()
	_antes = {"host": jogo.host_player_idx, "picks": jogo.host_picks_questions, "completo": jogo.programa_completo}
	jogo._mp_perfis_locais = jogo.players.duplicate(true)
	jogo.mp_enabled = true
	jogo.mp_slots.clear()
	jogo.narrator.stop_speech()
	jogo.title_screen.visible = false
	jogo.lobby_panel.visible = false
	jogo.chars.exit_locker_preview()
	jogo.chars.reset_all_to_vip()
	jogo.cam_director.set_preset("wide")
	_sinal_perfis = ""
	_sinal_host = ""
	_sinal_janela = ""
	_form_de = -1
	_placas_em = -1
	_montar()


func sair(motivo: String = "") -> void:
	_desligar()
	ativo = false
	st = {}
	_priv = {}
	minha = -1
	if raiz != null:
		raiz.visible = false
	jogo.mp_enabled = false
	jogo.mp_slots.clear()
	for i in range(jogo.players.size()):
		jogo._mp_restaurar_perfil(i)
		jogo.players[i]["color"] = jogo._mp_perfis_locais[i]["color"]
		jogo.players[i]["balance"] = 0
	jogo._mp_perfis_locais.clear()
	jogo.host_player_idx = _antes["host"]
	jogo.host_picks_questions = _antes["picks"]
	jogo.programa_completo = _antes["completo"]
	GameConfig.set_programa_completo(jogo.programa_completo)
	for b in jogo.opt_buttons:
		b.mouse_filter = Control.MOUSE_FILTER_STOP
	jogo.stakes_footer_row.modulate.a = 1.0
	jogo.lbl_timer.visible = false
	jogo.btn_advance.visible = false
	jogo._sync_stage_host()
	jogo._sync_mp_seat_visibility()
	jogo._sync_all_vip_plaques(-1)
	jogo._show_title_screen()
	if not motivo.is_empty():
		jogo._show_money_toast(motivo, Color("#f59e0b"))


func _estado(novo: Dictionary) -> void:
	if int(novo.get("v", 0)) != VERSAO_ESTADO:
		_terminar("As versões do jogo são diferentes. Atualizem os dois e tentem de novo.")
		return
	if not (novo.get("players") is Array) or novo["players"].size() != jogo.players.size():
		return
	if not ativo:
		_comecar()
	st = novo
	var fase := str(st.get("phase", ""))
	jogo.phase = fase
	if bool(st.get("completo", true)) != jogo.programa_completo:
		jogo.programa_completo = bool(st["completo"])
		GameConfig.set_programa_completo(jogo.programa_completo)
	_pessoas()
	jogo.active_idx = _idx("active_idx")
	jogo.ladder_idx = clampi(int(st.get("ladder_idx", 0)), 0, GameConfig.PRIZE_LADDER.size() - 1)
	jogo.current_minigame = int(st.get("minigame", 1))
	jogo.selected_opt = int(st.get("selected_opt", -1))
	jogo.eliminated_opts.clear()
	for o in st.get("eliminated_opts", []):
		jogo.eliminated_opts.append(int(o))
	var q: Dictionary = st.get("question", {})
	jogo.current_q = {"category": str(q.get("category", "")), "question": str(q.get("question", "")), "options": q.get("options", []), "difficulty": str(st.get("diff_tier", ""))}
	var x: Dictionary = st.get("x1", {})
	jogo.x1_challenger_idx = clampi(int(x.get("challenger_idx", 0)), 0, 6)
	jogo.x1_opponent_idx = clampi(int(x.get("opponent_idx", 1)), 0, 6)
	jogo.x1_active_slot = 0 if int(x.get("active_player_idx", 0)) == jogo.x1_challenger_idx else 1
	jogo.x1_scores = [int(x.get("score0", 0)), int(x.get("score1", 0))]
	var feitas := int(x.get("q_num", 1)) - (0 if fase == "result" else 1)
	jogo.x1_answered = [feitas, feitas]
	jogo.x1_questions_per_player = int(x.get("q_total", 10))
	jogo.x1_sudden_death = bool(x.get("sudden_death", false))
	if fase != "universitarios":
		_votei = false
	_hud(fase)
	_entrou_no_meio(fase)
	_janela()
	_lobby(fase)


func _idx(k: String) -> int:
	return clampi(int(st.get(k, 0)), 0, jogo.players.size() - 1)


func _pessoas() -> void:
	var sinal := ""
	minha = -1
	jogo.mp_slots.clear()
	for i in range(jogo.players.size()):
		var n: Dictionary = st["players"][i]
		var p: Dictionary = jogo.players[i]
		var cid := str(n.get("client_id", ""))
		if not cid.is_empty():
			jogo.mp_slots[i] = {"client_id": cid, "ready": n.get("ready") == true, "online": n.get("online") == true}
			if cid == eu:
				minha = i
		var visual := [str(n.get("avatar_id", "")), str(n.get("hat_id", "none")), str(n.get("aura_id", "none"))]
		if GameConfig.is_valid_avatar(visual[0]) and visual[0] != str(p["avatar_id"]):
			p["avatar_id"] = visual[0]
			jogo.chars.swap_contestant_avatar(i, visual[0], visual[1], visual[2])
		elif visual[1] != str(p["hat_id"]) or visual[2] != str(p["aura_id"]):
			jogo.chars.apply_contestant_cosmetics(i, visual[1], visual[2])
		p["hat_id"] = visual[1]
		p["aura_id"] = visual[2]
		p["emote_id"] = str(n.get("emote_id", "cheering"))
		p["name"] = str(n.get("name", "")).left(16)
		p["bio"] = str(n.get("bio", "")).left(120)
		p["is_bot"] = false
		for k in ["balance", "correct_count", "x1_wins"]:
			p[k] = int(n.get(k, 0))
		if Color.html_is_valid(str(n.get("color", ""))):
			p["color"] = Color.html(str(n["color"]))
		sinal += "%s|%s|%s|%s;" % [cid, p["name"], visual[0], n.get("online")]
	var h := _idx("host_player_idx")
	jogo.host_player_idx = h
	var sh := "%d|%s|%s|%s" % [h, jogo.players[h]["avatar_id"], jogo.players[h]["hat_id"], jogo.players[h]["aura_id"]]
	sinal += sh
	if sh != _sinal_host:
		_sinal_host = sh
		jogo._sync_stage_host()
	if sinal != _sinal_perfis:
		_sinal_perfis = sinal
		jogo._sync_mp_seat_visibility()
		jogo._sync_all_vip_plaques(_placas_em)
	# ajudas de quem está na cadeira
	var a: Dictionary = jogo.players[_idx("active_idx")]
	var aj: Dictionary = st.get("helps", {})
	a["used_univ"] = aj.get("univ") != true
	a["used_cards"] = aj.get("cards") != true
	a["used_placas"] = aj.get("placas") != true
	a["skips_left"] = int(aj.get("skips", 0))


func _hud(fase: String) -> void:
	var hud: Dictionary = st.get("hud", {})
	var x1: bool = fase.begins_with("x1_") or (fase == "result" and jogo.current_minigame == 2)
	var ops: Array = jogo.current_q["options"]
	if fase in COM_PERGUNTA and ops.size() == 4:
		if x1:
			jogo._render_x1_hud()
		else:
			jogo._render_question_hud()
		var certa := int(st.get("reveal_answer", -1))
		for i in range(4):
			var b: Button = jogo.opt_buttons[i]
			if certa >= 0 and i == certa:
				UiKit.answer_style(b, "certa")
			elif certa >= 0 and i == jogo.selected_opt:
				UiKit.answer_style(b, "errada")
	var vez: bool = minha >= 0 and ((fase == "question" and minha == jogo.active_idx) or (fase == "x1_question" and minha == jogo._vez_de()))
	for b in jogo.opt_buttons:
		b.mouse_filter = Control.MOUSE_FILTER_STOP if vez else Control.MOUSE_FILTER_IGNORE
	for b in [jogo.btn_univ, jogo.btn_cards, jogo.btn_placas, jogo.btn_skip, jogo.btn_stop]:
		if not vez:
			b.disabled = true
	jogo.game_hud.visible = hud.get("ver") == true and ops.size() == 4
	jogo.ladder_panel_wrap.visible = hud.get("escada") == true
	jogo.stakes_footer_row.visible = hud.get("premios") == true
	jogo.explanation_banner.visible = not str(hud.get("explica", "")).is_empty()
	jogo.lbl_explanation_banner.text = str(hud.get("explica", ""))
	jogo.univ_banner.visible = not str(hud.get("votos", "")).is_empty()
	jogo.lbl_univ_banner.text = str(hud.get("votos", ""))
	var t := int(st.get("timer", -1))
	jogo.timer_left = float(t)
	jogo.lbl_timer.visible = t >= 0
	var av: Dictionary = st.get("advance", {})
	var apresento: bool = minha >= 0 and minha == jogo.host_player_idx
	jogo.btn_advance.visible = apresento and not av.is_empty()
	if jogo.btn_advance.visible:
		jogo.btn_advance.text = "%s (Espaço)" % str(av.get("label", "Continuar"))
		jogo.subtitle_panel.visible = true
	jogo.btn_skip_intro_live.visible = apresento and fase == "intro"
	jogo.waiting_advance = jogo.btn_advance.visible


## Quem entra no meio da partida ainda não viu a caminhada até a cadeira.
func _entrou_no_meio(fase: String) -> void:
	if fase in ["lobby", "title", "intro", "splash", "scoreboard", "podium", "walking_in", "walking_out"]:
		return
	var i: int = jogo.x1_challenger_idx if fase.begins_with("x1_") or jogo.current_minigame == 2 else jogo.active_idx
	if jogo._has_connected_client(i) and str(jogo.chars.contestants[i].get("state", "")) == "seated_vip":
		jogo.chars.walk_contestant_to_hot_seat(i)


func processar(delta: float) -> void:
	if jogo.lbl_timer.visible:
		jogo.timer_left = maxf(0.0, jogo.timer_left - delta)
		jogo.lbl_timer.text = str(int(ceil(jogo.timer_left)))


func responder(opt: int) -> void:
	if opt in jogo.eliminated_opts:
		return
	mandar("x1_answer" if jogo.phase == "x1_question" else "select_option", {"opt_idx": opt})


func avancar() -> void:
	var av: Dictionary = st.get("advance", {})
	if not av.is_empty() and minha >= 0 and minha == jogo.host_player_idx:
		mandar("host_advance", {"id": int(av.get("id", -1))})


# ---- janelas de decisão

func _linha(pai: Node) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 10)
	pai.add_child(h)
	return h


func _botao(pai: Node, texto: String, cb: Callable, forte: bool = false) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(0, 42)
	jogo._style_button(b, UiKit.GOLD if forte else Color("#1e293b"), UiKit.GOLD if forte else Color("#334155"), UiKit.GOLD, Color("#1b1400") if forte else Color.WHITE, 15)
	b.pressed.connect(cb)
	pai.add_child(b)
	return b


func _janela() -> void:
	if not ativo:
		return
	var f: String = jogo.phase
	var vez: bool = minha >= 0 and minha == jogo.active_idx
	var apresento: bool = minha >= 0 and minha == jogo.host_player_idx
	var sinal := f + "|" + str(minha)
	match f:
		"confirm":
			sinal += "|%s|%d" % [vez, jogo.selected_opt]
		"universitarios":
			sinal += "|%s|%s" % [_votei, jogo.current_q["question"]]
		"host_pick":
			sinal += "|%s" % [JSON.stringify(_priv) if apresento else ""]
		"x1_setup":
			sinal += "|%s" % [str(st.get("x1", {}).get("eligible_targets", []))]
	if sinal == _sinal_janela:
		return
	_sinal_janela = sinal
	jogo._close_modal()
	match f:
		"confirm" when vez:
			var s: int = jogo.selected_opt
			jogo._clear_modal()
			jogo._place_modal("rodape")
			if s >= 0:
				jogo._add_modal_title("%s: %s" % [GameConfig.LETTERS[s], str(jogo.current_q["options"][s])], Color.WHITE, 24)
			jogo._add_modal_title("Você tem certeza?" if s >= 0 else "Quer parar e levar %s?" % GameConfig.format_money(int(st.get("stakes", {}).get("stop", 0))), Color("#cbd5e1"), 16 if s >= 0 else 22)
			var l := _linha(jogo.modal_box)
			var sim := func(): mandar("confirm_answer", {"confirmed": true})
			var nao := func(): mandar("confirm_answer", {"confirmed": false})
			_botao(l, "Sim (Enter)", sim, true)
			_botao(l, "Voltar (Esc)", nao)
			jogo._show_modal_animated()
			jogo._confirm_yes_cb = sim
			jogo._confirm_no_cb = nao
		"cartas" when vez:
			_titulo("Escolha uma carta", "O rei não tira nada. Ás, dois e três tiram essa quantidade de erradas.")
			var l := _linha(jogo.modal_box)
			for i in range(4):
				_botao(l, str(i + 1), func(): mandar("pick_card", {"card_idx": i})).custom_minimum_size = Vector2(110, 140)
			jogo._show_modal_animated()
		"universitarios" when minha >= 0 and not vez and not apresento:
			if _votei:
				_titulo("Palpite enviado", "Ninguém vê até a revelação.")
			else:
				_titulo("%s pediu a sua ajuda" % jogo.players[jogo.active_idx]["name"], str(jogo.current_q["question"]))
				for i in range(4):
					if not (i in jogo.eliminated_opts):
						_botao(jogo.modal_box, "%s   %s" % [GameConfig.LETTERS[i], str(jogo.current_q["options"][i])], func():
							_votei = true
							mandar("univ_vote", {"opt_idx": i})
							_janela())
			jogo._show_modal_animated()
		"host_pick":
			if apresento and str(_priv.get("kind", "")) == "host_pick":
				_titulo("Escolha a pergunta", "Para %s, %s. Só você vê a resposta." % [str(_priv.get("target_name", "")), str(_priv.get("prize_label", ""))])
				var cands: Array = _priv.get("candidates", [])
				for i in range(cands.size()):
					var c: Dictionary = cands[i]
					var certa := clampi(int(c.get("answer", 0)), 0, 3)
					var b := _botao(jogo.modal_box, "%s\n%s: %s" % [str(c.get("question", "")), GameConfig.LETTERS[certa], str(c.get("options", ["", "", "", ""])[certa])], func(): mandar("host_pick_question", {"candidate_idx": i}))
					b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
					b.custom_minimum_size = Vector2(620, 66)
				_botao(jogo.modal_box, "Ver outras quatro", func(): mandar("host_shuffle_questions"))
				jogo._show_modal_animated()
		"x1_setup" when minha >= 0 and minha == jogo.x1_challenger_idx:
			_titulo("Quem você desafia?", "São %d perguntas para cada um. Quem perder fica com o cofre zerado." % jogo.x1_questions_per_player)
			for v in st.get("x1", {}).get("eligible_targets", []):
				var i := clampi(int(v), 0, 6)
				_botao(jogo.modal_box, "%s   %s" % [jogo.players[i]["name"], GameConfig.format_money(int(jogo.players[i]["balance"]))], func(): mandar("x1_pick_opponent", {"target_idx": i}))
			jogo._show_modal_animated()
		"scoreboard", "podium":
			jogo._clear_modal()
			jogo._place_modal("lado")
			jogo._add_modal_title("Resultado final" if f == "podium" else "Placar", Color.WHITE, 24)
			var ordem: Array = []
			for i in range(jogo.players.size()):
				if jogo._is_slot_playing(i):
					ordem.append(jogo.players[i])
			ordem.sort_custom(func(a, b): return int(a["balance"]) > int(b["balance"]))
			jogo._add_rank_rows(ordem, true)
			# A partida do amigo também entra no histórico deste computador (uma vez só)
			if f == "podium" and st.get("resumo") is Dictionary and not (st["resumo"] as Dictionary).is_empty():
				var novo: Dictionary = jogo.historico.registrar(st["resumo"])
				if not novo.is_empty():
					_resumo = novo
				jogo._mostrar_titulos(_resumo)
			if f == "podium" and apresento:
				_botao(jogo.modal_box, "Voltar para a sala", func(): mandar("back_lobby"), true)
			jogo._show_modal_animated()


func _titulo(t: String, sub: String) -> void:
	jogo._clear_modal()
	jogo._add_modal_title(t, Color.WHITE, 24)
	jogo._add_modal_title(sub, Color("#cbd5e1"), 16)


# ---- saguão

func _montar() -> void:
	if raiz != null:
		raiz.visible = true
		return
	raiz = Control.new()
	raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	jogo.title_screen.get_parent().add_child(raiz)

	painel = PanelContainer.new()
	painel.anchor_bottom = 1.0
	painel.offset_right = 500
	painel.offset_left = 10
	painel.add_theme_stylebox_override("panel", UiKit.box(UiKit.PANEL, 16, UiKit.LINE, 1, Vector2(18, 14)))
	raiz.add_child(painel)
	var rolar := ScrollContainer.new()
	rolar.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	painel.add_child(rolar)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 10)
	rolar.add_child(col)
	lbl_rede = UiKit.label(col, "Sala " + sala, 15, UiKit.MUTED, 600)
	lbl_rede.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lista = VBoxContainer.new()
	lista.add_theme_constant_override("separation", 7)
	col.add_child(lista)
	form = VBoxContainer.new()
	form.add_theme_constant_override("separation", 8)
	col.add_child(form)
	_botao(col, "Sair da sala", func(): sair())

	reacoes = HBoxContainer.new()
	reacoes.anchor_left = 0.5
	reacoes.anchor_right = 0.5
	reacoes.offset_left = -210
	reacoes.offset_right = 210
	reacoes.offset_top = 6
	reacoes.alignment = BoxContainer.ALIGNMENT_CENTER
	reacoes.add_theme_constant_override("separation", 8)
	raiz.add_child(reacoes)
	for r in [["Aplaudir", "clap"], ["Torcer", "cheer"], ["Zoar", "laugh"], ["Susto", "gasp"]]:
		var k: String = r[1]
		_botao(reacoes, str(r[0]), func():
			if Time.get_ticks_msec() - _reagiu > 2000:
				_reagiu = Time.get_ticks_msec()
				mandar("react", {"reaction": k}))


var _sinal_lista := ""


func _lobby(fase: String) -> void:
	lbl_rede.text = "Sala " + sala
	painel.visible = fase == "lobby"
	var vez: bool = fase in ["question", "x1_question"] and minha == jogo._vez_de()
	reacoes.visible = fase != "lobby" and minha >= 0 and not vez
	jogo.lbl_season_badge.text = "%s  •  %s" % [sala, jogo.players[minha]["name"] if minha >= 0 else "assistindo"]
	if fase != "lobby":
		_sinal_lista = ""
		_form_de = -1
		return
	var sinal := str(minha) + _sinal_perfis + str(jogo.mp_slots) + str(st.get("can_start", 0))
	if sinal != _sinal_lista:
		_sinal_lista = sinal
		_listar()
	if _form_de != minha:
		_form_de = minha
		_formulario()
		if minha >= 0 and not _perfil.is_empty():
			mandar("customize", _perfil)


func _listar() -> void:
	for c in lista.get_children():
		c.queue_free()
	var host: int = jogo.host_player_idx
	var host_vivo: bool = jogo._mp_online(host)
	var t := "Escolha seu boneco"
	if minha >= 0:
		t = "Você apresenta" if minha == host else "%s, você está dentro" % jogo.players[minha]["name"]
	UiKit.label(lista, t, 23, UiKit.TEXT, 800)
	for i in range(jogo.players.size()):
		var p: Dictionary = jogo.players[i]
		var dono := str(jogo.mp_slots.get(i, {}).get("client_id", ""))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 11)
		h.custom_minimum_size.y = 46
		lista.add_child(h)
		var foto := UiKit.portrait(GameConfig.get_portrait_for_avatar(str(p["avatar_id"])), Vector2(44, 44), 10, UiKit.GOLD if i == minha else p["color"], 2)
		foto.modulate.a = 1.0 if dono.is_empty() or i == minha else 0.55
		h.add_child(foto)
		var n := UiKit.label(h, str(p["name"]), 17, UiKit.TEXT, 700)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if dono.is_empty():
			_botao(h, "Sentar", func(): mandar("claim_slot", {"slot_idx": i})).size_flags_vertical = Control.SIZE_SHRINK_CENTER
			continue
		var vivo: bool = jogo._mp_online(i)
		if vivo and i != host and ((minha == host and minha >= 0) or (not host_vivo and i == minha)):
			_botao(h, "Passar microfone" if i != minha else "Quero apresentar", func(): mandar("set_host_slot", {"slot_idx": i})).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var est := "Apresenta" if i == host else ("Caiu" if not vivo else ("Pronto" if jogo.mp_slots[i]["ready"] else "Na sala"))
		var e := UiKit.label(h, est, 14, UiKit.GOLD if i == host else UiKit.MUTED, 600)
		e.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if minha >= 0 and minha == host:
		var falta := 2 - int(st.get("can_start", 0))
		if falta <= 0:
			_botao(lista, "Começar o show", func(): mandar("start_show"), true)
		else:
			UiKit.label(lista, "Falta 1 participante para começar" if falta == 1 else "Faltam 2 participantes para começar", 15, UiKit.MUTED, 600)
	elif minha >= 0:
		_botao(lista, "Pronto. Clique para desfazer" if jogo.mp_slots[minha]["ready"] else "Estou pronto", func(): mandar("toggle_ready"), not jogo.mp_slots[minha]["ready"])


func _formulario() -> void:
	for c in form.get_children():
		c.queue_free()
	if minha < 0:
		return
	var p: Dictionary = jogo.players[minha]
	UiKit.label(form, "Seu visual", 18, UiKit.TEXT, 800)
	var nome := LineEdit.new()
	nome.text = str(_perfil.get("name", p["name"]))
	nome.max_length = 16
	nome.placeholder_text = "Seu nome"
	nome.custom_minimum_size.y = 40
	form.add_child(nome)
	var grade := GridContainer.new()
	grade.columns = 2
	grade.add_theme_constant_override("h_separation", 8)
	grade.add_theme_constant_override("v_separation", 8)
	form.add_child(grade)
	var bonecos: Array = []
	for c in GameConfig.CONTESTANTS:
		bonecos.append({"id": c["id"], "name": c["name"]})
	var campos := {}
	var salvar := func():
		var d := {"name": nome.text}
		for k in campos:
			d[k] = str(campos[k].get_selected_metadata())
		mandar("customize", d)
		_perfil = {"name": d["name"], "hat_id": d["hat_id"], "aura_id": d["aura_id"], "emote_id": d["emote_id"]}
		var cfg := ConfigFile.new()
		cfg.load(ARQUIVO)
		cfg.set_value("eu", "perfil", _perfil)
		cfg.save(ARQUIVO)
	for par in [["avatar_id", bonecos], ["hat_id", GameConfig.HATS_CATALOG], ["aura_id", GameConfig.AURAS_CATALOG], ["emote_id", GameConfig.EMOTES_CATALOG]]:
		var o := OptionButton.new()
		o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		o.custom_minimum_size.y = 40
		o.clip_text = true
		for it in par[1]:
			o.add_item(str(it["name"]))
			o.set_item_metadata(o.item_count - 1, it["id"])
			if str(it["id"]) == str(_perfil.get(par[0], p[par[0]])):
				o.selected = o.item_count - 1
		campos[par[0]] = o
		o.item_selected.connect(func(_i): salvar.call())
		grade.add_child(o)
	var l := _linha(form)
	_botao(l, "Salvar", salvar, true)
	_botao(l, "Trocar de boneco", func(): mandar("release_slot"))
	nome.text_submitted.connect(func(_t): salvar.call())
