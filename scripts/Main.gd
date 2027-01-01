extends Node3D

## Controlador principal do SHOW DO BUIU 3D (Edição Steam PC v3.4.0 — Todos os 7 Bonecos 3D Oficiais + 2 Minigames).
## 7 Participantes Oficiais: Buiu, Windust, Essency, Juju, Nynxy, Remix e Fainho.
## 2 Minigames em Dinheiro: 1) Show do Buiu (Show do Milhão)  2) Duelo X1: Mata-Mata (10v10).

const SETTINGS_PATH := "user://show_do_buiu_settings_v3.cfg"
const APP_VERSION := "4.5.0"
## Servidor de salas na internet (plano grátis do Render; receita em render.yaml)
const SERVIDOR_PADRAO := "https://show-do-buiu.onrender.com"
const CONFIG_SCHEMA_VERSION := 420

var stage: StudioStage
var cam_director: CameraDirector
var chars: CharacterDirector
var narrator: AudioNarrator
var convidado: Convidado # este PC entrou na sala de outro

var questions: Array = []
var used_q_ids: Dictionary = {}
var players: Array[Dictionary] = []

# Estado global de Temporada & Minigame
var season_mode: bool = true
var current_minigame: int = 1 # 1 = Show do Buiu (Show do Milhão) | 2 = Duelo X1: Mata-Mata
var phase: String = "title" # title | lobby | intro | splash | walking_in | host_pick | question | confirm | result | walking_out | transition | heist_setup | heist_question | x1_setup | x1_question | finale_wager | finale_answer | scoreboard | podium
var _session_token: int = 0
var selected_host_id: String = "buiu-brainshow"
var host_player_idx: int = 0 # 0..6 = Sempre um dos amigos do lobby apresenta com a própria skin!
var host_picks_questions: bool = false # Se true, apresentador escolhe a pergunta antes de cada rodada
var ultra_quality: bool = true
var timer_enabled: bool = false
var programa_completo: bool = true # 16 perguntas; false = modo rápido com 7
var apresentador_revela: bool = true # quem apresenta aperta para mostrar o resultado
var timer_left: float = 0.0
var timer_active: bool = false

# Estado do Minigame 1 (Show do Buiu)
var active_idx: int = 0
var ladder_idx: int = 0
var current_q: Dictionary = {}
var selected_opt: int = -1
var eliminated_opts: Array[int] = []
var univ_votes: Array[Dictionary] = []
var intro_skipped: bool = false
var waiting_advance: bool = false
var _confirm_yes_cb: Callable = Callable()
var _confirm_no_cb: Callable = Callable()
var _host_picker_spoiler: bool = false
var _host_picker_cat: String = "Todas"

# Estado legado (mantido para compatibilidade caso reativado no futuro)
var heist_turn_idx: int = 0
var heist_category: String = ""
var heist_target_idx: int = -1

# Estado do Minigame 2 (Duelo X1: Mata-Mata — 10 perguntas pra cada 1)
var x1_turn_idx: int = 0
var x1_challenger_idx: int = 0
var x1_opponent_idx: int = 1
var x1_questions_per_player: int = 10
var x1_scores: Array = [0, 0]
var x1_answered: Array = [0, 0]
var x1_active_slot: int = 0 # 0 = Desafiante, 1 = Adversário
var x1_sudden_death: bool = false

# Estado legado (Tudo ou Nada)
var finale_round: int = 0
var finale_wagers: Dictionary = {}
var finale_answers: Dictionary = {}

# Estado do Vestiário 3D / Skin Locker (v3.5.0)
var locker_selected_idx: int = 0
var locker_active_tab: String = "avatar" # avatar | hat | aura | style | studio
var _locker_dragging: bool = false
var _locker_last_mouse_x: float = 0.0

# Referências UI
var hud_layer: CanvasLayer
var lbl_bank: Label
var lbl_tts_status: Label
var lbl_season_badge: Label
var btn_cam: Button
var btn_bgm: Button
var btn_mute: Button
var btn_skip_intro_live: Button

var title_screen: Control
var title_host_opt: OptionButton
var lobby_root: Control
var lobby_panel: PanelContainer
var locker_player_tabs: HBoxContainer
var locker_subtabs_row: HBoxContainer
var locker_content_box: VBoxContainer
var locker_portrait_rect: TextureRect
var locker_name_edit: LineEdit
var locker_bio_edit: LineEdit
var locker_bot_btn: Button
var locker_host_btn: Button
var locker_summary_lbl: Label
var opt_host: OptionButton
var chk_host_picks: CheckBox
var opt_voice: OptionButton
var chk_timer: CheckBox
var opt_quality: OptionButton
var btn_test_voice: Button
var lbl_voice_feedback: Label

var game_hud: Control
var ladder_panel_wrap: Control
var ladder_vbox: BoxContainer
var lbl_active_player: Label
var lbl_q_meta: Label
var lbl_diff_badge: Label
var lbl_timer: Label
var univ_banner: PanelContainer
var lbl_univ_banner: Label
var explanation_banner: PanelContainer
var lbl_explanation_banner: Label
var lbl_question: Label
var opt_buttons: Array[Button] = []
var opt_num_labels: Array[Label] = []
var stakes_footer_row: Control
var stakes_boxes_row: Control
var lbl_val_hit: Label
var lbl_val_stop: Label
var lbl_val_err: Label
var btn_univ: Button
var btn_cards: Button
var btn_placas: Button
var btn_skip: Button
var btn_stop: Button
var btn_read_opts: Button
var tv_lapel_badge: PanelContainer
var hud_portrait: Control
var lbl_lapel_num: Label
var lbl_lapel_name: Label

var modal_backdrop: ColorRect
var modal_card: PanelContainer
var modal_box: VBoxContainer
var modal_center: CenterContainer
var toast_layer: Control

var subtitle_panel: PanelContainer
var lbl_speaker: Label
var lbl_subtitle: Label
var btn_skip_speech: Button
var btn_advance: Button
var vip_strip: HBoxContainer

# Estado e UI do Modo Multiplayer Online (Estilo Jackbox — Link para Amigos)
var jackbox: JackboxManager
var mp_enabled: bool = false
var mp_server_url: String = "" # vazio = servidor padrão na internet; "local" = este PC
var mp_slots: Dictionary = {} # slot_idx (int) -> {"client_id": String, "ready": bool}
var mp_univ_votes: Dictionary = {}
var mp_univ_prazo: float = 0.0
var _mp_sujo: bool = false # há novidade para mandar aos celulares
var _mp_assinatura: String = ""
var _mp_espera: String = "" # de quem o jogo está esperando uma ação
var _mp_espera_t: float = 0.0
var _mp_ultima_reacao: Dictionary = {}
var _mp_perfis_locais: Array = [] # nomes e visuais do dono do PC, devolvidos ao fechar a sala
var mp_univ_reveal_cb: Callable = Callable()
var mp_univ_status_lbl: Label = null
var mp_card_cbs: Array[Callable] = []
var mp_host_cands: Array = []
var mp_host_shuffle_cb: Callable = Callable()
var mp_x1_start_tok: int = -1
var mp_status_banner: String = ""
var mp_reveal_answer: int = -1
var btn_mp_pill: Button
var mp_room_root: Control
var lbl_mp_code: Label
var lbl_mp_url: Label
var lbl_mp_status: Label
var lbl_mp_host_banner: Label
var mp_server_edit: LineEdit
var btn_mp_rede: Button
var mp_roster_box: VBoxContainer
var btn_mp_start_season: Button
var btn_mp_start_m1: Button
var btn_mp_start_x1: Button

var _cam_cycle_idx: int = 0
const CAM_PRESETS := [
	{"id": "wide", "label": "Palco"},
	{"id": "led_close", "label": "Telão LED"},
	{"id": "duel", "label": "Duelo"},
	{"id": "vip_gallery", "label": "VIPs"},
	{"id": "host_close", "label": "Apresentador"},
]

signal manual_advance_pressed
signal host_question_picked(q: Dictionary)

var historico := Historico.new()
var _resumo_partida: Dictionary = {} # última partida encerrada, enviada aos amigos da sala


func _ready() -> void:
	randomize()
	questions = GameConfig.load_questions()
	_init_players_data()
	_load_saved_settings()

	stage = StudioStage.new()
	add_child(stage)
	stage.set_ultra_quality(ultra_quality)

	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam_director = CameraDirector.new()
	add_child(cam_director)
	cam_director.setup(cam)

	chars = CharacterDirector.new()
	add_child(chars)
	chars.setup(stage)
	chars.load_contestants(players)
	_sync_stage_host()

	narrator = AudioNarrator.new()
	add_child(narrator)
	narrator.subtitle_changed.connect(_on_subtitle_changed)
	narrator.speaking_changed.connect(_on_speaking_changed)
	narrator.tts_status_changed.connect(_on_tts_status_changed)
	_apply_saved_audio_settings()

	jackbox = JackboxManager.new()
	add_child(jackbox)
	jackbox.room_opened.connect(_on_jackbox_room_opened)
	jackbox.status_changed.connect(_on_jackbox_status_changed)
	jackbox.client_connected.connect(_on_jackbox_client_connected)
	jackbox.client_disconnected.connect(_on_jackbox_client_disconnected)
	jackbox.client_action.connect(_on_jackbox_action)

	convidado = Convidado.new()
	convidado.jogo = self
	add_child(convidado)

	_build_ui()
	_sync_all_vip_plaques(-1)
	_show_title_screen()
	_eco("voz", "set_bgm_mood", ["studio"])


func _unhandled_input(event: InputEvent) -> void:
	# Rotação 360° com o mouse no Vestiário 3D (arrastando na área do showroom à direita)
	if phase == "lobby":
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and event.position.x > 550.0:
				_locker_dragging = true
				_locker_last_mouse_x = event.position.x
			elif not event.pressed:
				_locker_dragging = false
		elif event is InputEventMouseMotion and _locker_dragging:
			var dx: float = event.position.x - _locker_last_mouse_x
			_locker_last_mouse_x = event.position.x
			chars.rotate_locker_preview(dx * 0.012)
			return

	if not (event is InputEventKey and event.pressed and not event.echo):
		return

	var focused := get_viewport().gui_get_focus_owner()
	if focused is LineEdit:
		if event.keycode == KEY_F11:
			_toggle_fullscreen()
		return

	var can_answer := (phase == "question" or phase == "heist_question" or phase == "x1_question")
	match event.keycode:
		KEY_F11:
			_toggle_fullscreen()
		KEY_V:
			_on_cycle_camera()
		KEY_M:
			_on_toggle_mute()
		KEY_SPACE:
			if waiting_advance:
				_trigger_manual_advance()
		KEY_ENTER, KEY_KP_ENTER:
			if phase == "confirm" and modal_backdrop.visible and _confirm_yes_cb.is_valid():
				_confirm_yes_cb.call()
			elif waiting_advance:
				_trigger_manual_advance()
		KEY_ESCAPE:
			if phase == "confirm" and modal_backdrop.visible and _confirm_no_cb.is_valid():
				_confirm_no_cb.call()
			elif phase == "lobby":
				_show_title_screen()
		KEY_A, KEY_1:
			if can_answer and not eliminated_opts.has(0):
				_pc_clicou(0)
		KEY_B, KEY_2:
			if can_answer and not eliminated_opts.has(1):
				_pc_clicou(1)
		KEY_C, KEY_3:
			if can_answer and not eliminated_opts.has(2):
				_pc_clicou(2)
		KEY_D, KEY_4:
			if can_answer and not eliminated_opts.has(3):
				_pc_clicou(3)


var _cenas: Array = []
var _cenas_t := 0.0
var _mp_vistas: Dictionary = {} # PCs convidados que estão vendo o palco
var _cena_atual: Dictionary = {} # último enquadramento, luz e telão, para quem entra no meio


## Move o palco aqui e guarda o movimento para repetir nos PCs convidados.
func _eco(alvo: String, metodo: String, args: Array) -> void:
	_gravar_cena(alvo, metodo, args)
	_alvo_da_cena(alvo).callv(metodo, args)
	if metodo == "reset_all_to_vip" and mp_enabled:
		_sync_mp_seat_visibility() # vaga livre fica vazia


func _alvo_da_cena(alvo: String) -> Object:
	match alvo:
		"chars": return chars
		"cam": return cam_director
		"led": return stage.led_wall
		"voz": return narrator
	return stage


func _gravar_cena(alvo: String, metodo: String, args: Array) -> void:
	if not mp_enabled or convidado.ativo:
		return
	var c := [alvo, metodo, _codificar(args)]
	if alvo == "led" or metodo in ["set_mood", "set_preset", "set_bgm_mood"]:
		_cena_atual[alvo + ("" if alvo == "led" else metodo)] = c
	if not _mp_vistas.is_empty():
		_cenas.append(c)


func _codificar(v: Variant) -> Variant:
	match typeof(v):
		TYPE_COLOR:
			return {"$c": (v as Color).to_html()}
		TYPE_VECTOR3:
			return {"$v": [v.x, v.y, v.z]}
		TYPE_OBJECT:
			for i in range(chars.contestants.size()):
				if is_instance_valid(v) and chars.contestants[i].get("container") == v:
					return {"$n": i}
			return null
		TYPE_ARRAY:
			return (v as Array).map(_codificar)
		TYPE_DICTIONARY:
			var d := {}
			for k in v:
				d[str(k)] = _codificar(v[k])
			return d
	return v


func _process(delta: float) -> void:
	if convidado.ativo:
		convidado.processar(delta)
	elif mp_enabled:
		_mp_processar(delta)
	if vip_strip != null:
		vip_strip.visible = not (phase in ["title", "lobby"])
	if timer_active and not convidado.ativo and (phase == "question" or phase == "heist_question" or phase == "x1_question"):
		timer_left -= delta
		lbl_timer.text = "%d" % max(0, int(ceil(timer_left)))
		if timer_left <= 10.0:
			lbl_timer.add_theme_color_override("font_color", Color("#f87171"))
		if timer_left <= 0.0:
			timer_active = false
			_close_modal()
			if phase == "heist_question":
				_resolve_heist_answer(-1)
			elif phase == "x1_question":
				_resolve_x1_answer(-1)
			else:
				_resolve_answer(-1)


func _init_players_data() -> void:
	# Todos os 7 bonecos 3D oficiais entram sem chapéu padrão para mostrar o rosto/cabelo/óculos/headset (editável no Vestiário!)
	var sig_hats := ["none", "none", "none", "none", "none", "none", "none"]
	var sig_auras := ["flames_aura", "none", "gold_ring", "none", "neon_cyber", "emerald_vip", "none"]
	var sig_emotes := ["victory", "cheering", "formal_bow", "two_hand_wave", "cheering", "clapping", "victory"]

	players.clear()
	for i in range(GameConfig.CONTESTANTS.size()):
		var c: Dictionary = GameConfig.CONTESTANTS[i]
		players.append({
			"id": i,
			"name": c["name"],
			"avatar_id": c["id"],
			"hat_id": sig_hats[i] if i < sig_hats.size() else "none",
			"aura_id": sig_auras[i] if i < sig_auras.size() else "none",
			"emote_id": sig_emotes[i] if i < sig_emotes.size() else "victory",
			"color": c["color"],
			"bio": str(c.get("bio", "")),
			"is_bot": false,
			"balance": 0,
			"round_earned": 0,
			"bonus": 0,
			"steals_count": 0,
			"x1_wins": 0,
			"biggest_wager_win": 0,
			"finished": false,
			"used_univ": false,
			"used_cards": false,
			"skips_left": GameConfig.pulos_iniciais(),
			"used_placas": false,
			"correct_count": 0,
		})


func _get_player_bio(p: Dictionary) -> String:
	var b: String = str(p.get("bio", "")).strip_edges()
	if not b.is_empty():
		return b
	return GameConfig.get_bio_for_name(str(p.get("name", "")))


func _gravar_nomes() -> void:
	var extras: Array = []
	for i in range(players.size()):
		if _is_slot_playing(i):
			var mot := GameConfig.is_motorized_avatar(str(players[i].get("avatar_id", "")))
			for f in (HostLines.CHAMADA_MOTOR if mot else HostLines.CHAMADA):
				extras.append_array(HostLines.partes(f % players[i]["name"], "hype"))
	narrator.aquecer(extras)


func _reset_match() -> void:
	_gravar_nomes()
	_carregar_usadas()
	for p in players:
		p["balance"] = 0
		p["round_earned"] = 0
		p["bonus"] = 0
		p["steals_count"] = 0
		p["x1_wins"] = 0
		p["biggest_wager_win"] = 0
		p["finished"] = false
		p["used_univ"] = false
		p["used_cards"] = false
		p["skips_left"] = GameConfig.pulos_iniciais()
		p["used_placas"] = false
		p["correct_count"] = 0
	stage.set_leader_crown_target(null)


# =============================================================================
# PERSISTÊNCIA AUTOMÁTICA DAS CONFIGURAÇÕES & SKINS DOS 7 AMIGOS (v3.4)
# =============================================================================
var _saved_voice_id: String = "auto"
var _saved_bgm_enabled: bool = true

func _load_saved_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	var schema_ver: int = int(cfg.get_value("studio", "schema_version", 300))
	selected_host_id = str(cfg.get_value("studio", "host_id", selected_host_id))
	host_player_idx = int(cfg.get_value("studio", "host_player_idx", 0))
	if host_player_idx < 0 or host_player_idx >= players.size():
		host_player_idx = 0
	host_picks_questions = bool(cfg.get_value("studio", "host_picks_questions", false))
	_saved_voice_id = str(cfg.get_value("studio", "voice_id", _saved_voice_id))
	# A voz padrão antiga não mudava com o apresentador: quem nunca escolheu outra passa para a automática
	if schema_ver < 420 and _saved_voice_id == "pt-BR-ThalitaMultilingualNeural":
		_saved_voice_id = "auto"
	programa_completo = bool(cfg.get_value("studio", "programa_completo", true))
	apresentador_revela = bool(cfg.get_value("studio", "apresentador_revela", true))
	GameConfig.set_programa_completo(programa_completo)
	ultra_quality = bool(cfg.get_value("studio", "ultra_quality", true))
	timer_enabled = bool(cfg.get_value("studio", "timer_enabled", false))
	_saved_bgm_enabled = bool(cfg.get_value("studio", "bgm_enabled", true))
	mp_server_url = str(cfg.get_value("studio", "mp_server_url", "")).strip_edges()

	for i in range(players.size()):
		var sec := "player_%d" % i
		if cfg.has_section(sec):
			players[i]["name"] = str(cfg.get_value(sec, "name", players[i]["name"]))
			var saved_av := str(cfg.get_value(sec, "avatar_id", players[i]["avatar_id"]))
			var saved_hat := str(cfg.get_value(sec, "hat_id", players[i]["hat_id"]))
			# Garante que SOMENTE as 7 skins principais oficiais sejam usadas (migra automaticamente skins antigas!)
			if not GameConfig.is_valid_avatar(saved_av):
				saved_av = GameConfig.get_default_avatar_for_slot(i)
				if schema_ver < CONFIG_SCHEMA_VERSION:
					saved_hat = "none"
			players[i]["avatar_id"] = saved_av
			players[i]["hat_id"] = saved_hat
			players[i]["aura_id"] = str(cfg.get_value(sec, "aura_id", players[i]["aura_id"]))
			players[i]["emote_id"] = str(cfg.get_value(sec, "emote_id", players[i]["emote_id"]))
			var saved_col := str(cfg.get_value(sec, "color_hex", "")).strip_edges()
			if not saved_col.is_empty():
				players[i]["color"] = Color.html(saved_col)
			players[i]["is_bot"] = bool(cfg.get_value(sec, "is_bot", false))
			var saved_bio: String = str(cfg.get_value(sec, "bio", "")).strip_edges()
			players[i]["bio"] = saved_bio if not saved_bio.is_empty() else GameConfig.get_bio_for_name(players[i]["name"])


func _apply_saved_audio_settings() -> void:
	narrator.set_voice(_saved_voice_id)
	narrator.set_bgm_enabled(_saved_bgm_enabled)


func _save_settings() -> void:
	if convidado != null and convidado.ativo:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("studio", "schema_version", CONFIG_SCHEMA_VERSION)
	cfg.set_value("studio", "host_id", selected_host_id)
	cfg.set_value("studio", "host_player_idx", host_player_idx)
	cfg.set_value("studio", "host_picks_questions", host_picks_questions)
	cfg.set_value("studio", "voice_id", narrator.voice_id)
	cfg.set_value("studio", "ultra_quality", ultra_quality)
	cfg.set_value("studio", "programa_completo", programa_completo)
	cfg.set_value("studio", "apresentador_revela", apresentador_revela)
	cfg.set_value("studio", "timer_enabled", timer_enabled)
	cfg.set_value("studio", "bgm_enabled", narrator.bgm_enabled)
	cfg.set_value("studio", "mp_server_url", mp_server_url)
	var players: Array = _mp_perfis_locais if not _mp_perfis_locais.is_empty() else self.players
	for i in range(players.size()):
		var sec := "player_%d" % i
		cfg.set_value(sec, "name", players[i]["name"])
		cfg.set_value(sec, "avatar_id", players[i]["avatar_id"])
		cfg.set_value(sec, "hat_id", str(players[i].get("hat_id", "none")))
		cfg.set_value(sec, "aura_id", str(players[i].get("aura_id", "none")))
		cfg.set_value(sec, "emote_id", str(players[i].get("emote_id", "victory")))
		cfg.set_value(sec, "color_hex", "#" + (players[i]["color"] as Color).to_html(false))
		cfg.set_value(sec, "is_bot", players[i]["is_bot"])
		cfg.set_value(sec, "bio", _get_player_bio(players[i]))
	cfg.save(SETTINGS_PATH)


func _get_host_name() -> String:
	if host_player_idx >= 0 and host_player_idx < players.size():
		return str(players[host_player_idx]["name"])
	return str(players[0]["name"]) if not players.is_empty() else "BUIU"


func _is_player_host(idx: int) -> bool:
	return host_player_idx >= 0 and idx == host_player_idx


func _get_competing_indices() -> Array[int]:
	var out: Array[int] = []
	for i in range(players.size()):
		if not _is_player_host(i):
			out.append(i)
	return out


func _sync_stage_host() -> void:
	if chars == null or players.is_empty():
		return
	if host_player_idx < 0 or host_player_idx >= players.size():
		host_player_idx = 0
	var hp: Dictionary = players[host_player_idx]
	var av_id: String = str(hp.get("avatar_id", GameConfig.get_default_avatar_for_slot(host_player_idx)))
	if not GameConfig.is_valid_avatar(av_id):
		av_id = GameConfig.get_default_avatar_for_slot(host_player_idx)
		hp["avatar_id"] = av_id
	selected_host_id = av_id
	chars.load_host_from_avatar(
		av_id,
		str(hp.get("hat_id", "none")),
		str(hp.get("aura_id", "none"))
	)
	chars.set_host_player_slot(host_player_idx)
	if narrator != null:
		narrator.set_auto_voice(GameConfig.voz_do_boneco(av_id))
	if mp_enabled:
		_sync_mp_seat_visibility()


func _set_host_player(idx: int, auto_enable_picker: bool = true) -> void:
	if players.is_empty():
		return
	host_player_idx = clampi(idx if idx >= 0 else 0, 0, players.size() - 1)
	if auto_enable_picker:
		host_picks_questions = true
	_sync_stage_host()
	if phase == "lobby" and not mp_enabled and locker_selected_idx >= 0:
		chars.enter_locker_preview(locker_selected_idx)
	if chk_host_picks != null:
		chk_host_picks.set_pressed_no_signal(host_picks_questions)
	_refresh_host_dropdown_selection()
	_refresh_locker_host_btn()
	_refresh_locker_player_tabs()
	if vip_strip != null:
		_sync_all_vip_plaques(locker_selected_idx if (phase == "lobby" and not mp_enabled) else -1)
	if mp_enabled:
		_refresh_mp_lobby_ui()
		_broadcast_mp_state()
	_save_settings()


func _refresh_host_dropdown_selection() -> void:
	var h_idx := clampi(host_player_idx, 0, max(0, players.size() - 1))
	if opt_host != null and opt_host.item_count > 0:
		opt_host.selected = clampi(h_idx, 0, opt_host.item_count - 1)
	if title_host_opt != null and title_host_opt.item_count > 0:
		title_host_opt.selected = clampi(h_idx, 0, title_host_opt.item_count - 1)


func _refresh_locker_host_btn() -> void:
	if locker_host_btn == null:
		return
	var is_cur_host := _is_player_host(locker_selected_idx)
	if is_cur_host:
		locker_host_btn.text = "Apresentador"
		_style_button(locker_host_btn, Color("#78350f"), Color("#92400e"), Color("#facc15"), Color("#fef08a"), 11)
	else:
		locker_host_btn.text = "Virar apresentador"
		_style_button(locker_host_btn, Color("#1e1b4b"), Color("#312e81"), Color("#a78bfa"), Color("#ede9fe"), 11)


# =============================================================================
# CONSTRUÇÃO DA INTERFACE STEAM PC & BROADCAST DE TV
# =============================================================================
func _make_panel_style(bg: Color, border: Color, radius: int = 14, border_w: int = 2) -> StyleBoxFlat:
	# Mantém a assinatura antiga, mas normaliza para a identidade nova (um painel escuro, contorno discreto)
	var b := bg
	if bg.get_luminance() < 0.10:
		b = Color(UiKit.PANEL, maxf(bg.a, 0.60))
	return UiKit.box(b, clampi(radius, 8, 16), Color(border, 0.30), 1 if border_w > 0 else 0, Vector2(14, 10))


func _style_button(btn: Button, bg: Color, hover: Color, border: Color, text_col: Color = Color.WHITE, font_sz: int = 14) -> void:
	var primary := bg.get_luminance() > 0.24
	var danger := bg.r > 0.5 and bg.g < 0.25 and bg.b < 0.35
	var selected := border.r > 0.9 and border.g > 0.7 and not primary
	var n: StyleBoxFlat
	var h: StyleBoxFlat
	var fg := UiKit.TEXT
	if danger:
		n = UiKit.box(Color("#d9304a"), 11, Color.TRANSPARENT, 0, Vector2(16, 9))
		h = UiKit.box(Color("#f04a63"), 11, Color.TRANSPARENT, 0, Vector2(16, 9))
	elif primary:
		n = UiKit.box(UiKit.GOLD, 11, Color.TRANSPARENT, 0, Vector2(16, 9))
		h = UiKit.box(UiKit.GOLD.lightened(0.28), 11, Color.TRANSPARENT, 0, Vector2(16, 9))
		fg = UiKit.INK
	else:
		n = UiKit.box(Color(0.24, 0.48, 1.0, 0.22) if selected else Color(1, 1, 1, 0.06), 11, UiKit.GOLD if selected else UiKit.LINE, 2 if selected else 1, Vector2(14, 9))
		h = UiKit.box(Color(1, 1, 1, 0.14), 11, UiKit.GOLD if selected else Color(1, 1, 1, 0.3), 2 if selected else 1, Vector2(14, 9))
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", h)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("disabled", UiKit.box(Color(1, 1, 1, 0.03), 11, Color(1, 1, 1, 0.05), 1, Vector2(14, 9)))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(c, fg)
	btn.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.25))
	btn.add_theme_font_override("font", UiKit.font(700 if (primary or danger) else 600))
	btn.add_theme_font_size_override("font_size", clampi(font_sz + 1, 13, 18))
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _build_ui() -> void:
	hud_layer = CanvasLayer.new()
	add_child(hud_layer)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.theme()
	hud_layer.add_child(root)

	var main_vbox := VBoxContainer.new()
	main_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vbox.add_theme_constant_override("separation", 5)
	root.add_child(main_vbox)

	# 1. BARRA SUPERIOR DE TRANSMISSÃO
	var top_bar := PanelContainer.new()
	var tb_style := UiKit.box(Color(0.02, 0.03, 0.08, 0.62), 0, Color.TRANSPARENT, 0, Vector2(22, 7))
	top_bar.add_theme_stylebox_override("panel", tb_style)
	main_vbox.add_child(top_bar)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 10)
	top_bar.add_child(top_hbox)

	UiKit.label(top_hbox, "SHOW DO", 16, UiKit.TEXT, 800, true)
	UiKit.label(top_hbox, "BUIU", 16, UiKit.GOLD, 900, true)
	UiKit.label(top_hbox, "v%s" % APP_VERSION, 12, UiKit.MUTED, 500)

	lbl_season_badge = Label.new()
	lbl_season_badge.text = ""
	lbl_season_badge.add_theme_font_size_override("font_size", 12)
	lbl_season_badge.add_theme_color_override("font_color", UiKit.TEXT)
	top_hbox.add_child(lbl_season_badge)

	lbl_bank = Label.new()
	lbl_bank.text = "%d perguntas PT-BR" % questions.size()
	lbl_bank.add_theme_font_size_override("font_size", 12)
	lbl_bank.add_theme_color_override("font_color", Color("#86efac"))
	lbl_bank.visible = false
	top_hbox.add_child(lbl_bank)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hbox.add_child(spacer)

	lbl_tts_status = Label.new()
	lbl_tts_status.text = "Conectando voz neural HD PT-BR..."
	lbl_tts_status.add_theme_font_size_override("font_size", 12)
	lbl_tts_status.add_theme_color_override("font_color", Color("#bae6fd"))
	top_hbox.add_child(lbl_tts_status)

	btn_mp_pill = Button.new()
	btn_mp_pill.text = "SALA ONLINE"
	btn_mp_pill.visible = false
	_style_button(btn_mp_pill, Color("#0b2c20"), Color("#15803d"), Color("#4ade80"), Color("#bbf7d0"), 12)
	btn_mp_pill.pressed.connect(_copy_mp_join_url)
	top_hbox.add_child(btn_mp_pill)

	btn_cam = Button.new()
	btn_cam.text = "Câmera (V)"
	_style_button(btn_cam, Color("#0f172a"), Color("#1e293b"), Color("#38bdf8"), Color.WHITE, 12)
	btn_cam.pressed.connect(_on_cycle_camera)
	top_hbox.add_child(btn_cam)

	var btn_fs := Button.new()
	btn_fs.text = "Tela Cheia (F11)"
	_style_button(btn_fs, Color("#0f172a"), Color("#1e293b"), Color("#64748b"), Color.WHITE, 12)
	btn_fs.pressed.connect(_toggle_fullscreen)
	top_hbox.add_child(btn_fs)

	btn_bgm = Button.new()
	btn_bgm.text = "Trilha: ON" if narrator.bgm_enabled else "Trilha: OFF"
	_style_button(btn_bgm, Color("#0f172a"), Color("#1e293b"), Color("#a78bfa"), Color.WHITE, 12)
	btn_bgm.pressed.connect(_on_toggle_bgm)
	top_hbox.add_child(btn_bgm)

	btn_mute = Button.new()
	btn_mute.text = "Som (M)"
	_style_button(btn_mute, Color("#0f172a"), Color("#1e293b"), Color("#21c25e"), Color.WHITE, 12)
	btn_mute.pressed.connect(_on_toggle_mute)
	top_hbox.add_child(btn_mute)

	var btn_menu := Button.new()
	btn_menu.text = "Menu"
	_style_button(btn_menu, Color("#0f172a"), Color("#1e293b"), Color("#64748b"), Color.WHITE, 12)
	btn_menu.pressed.connect(_show_title_screen)
	top_hbox.add_child(btn_menu)

	# Botão flutuante de pular abertura
	var intro_row := HBoxContainer.new()
	intro_row.alignment = BoxContainer.ALIGNMENT_END
	intro_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vbox.add_child(intro_row)

	btn_skip_intro_live = Button.new()
	btn_skip_intro_live.text = "Pular abertura e iniciar Minigame 1"
	btn_skip_intro_live.visible = false
	_style_button(btn_skip_intro_live, Color("#0f172a"), Color("#1e293b"), Color("#facc15"), Color("#fef08a"), 14)
	btn_skip_intro_live.pressed.connect(func():
		if convidado.ativo:
			convidado.mandar("skip_intro")
			return
		intro_skipped = true
		_eco("voz", "stop_speech", [])
	)
	intro_row.add_child(btn_skip_intro_live)

	# Área central expansível
	var center_area := Control.new()
	center_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vbox.add_child(center_area)

	_build_title_screen(center_area)
	_build_lobby_panel(center_area)
	_build_game_hud(center_area)

	# 4. RODAPÉ: LEGENDAS + PLACAR VIP DOS 7 JOGADORES
	var bottom_vbox := VBoxContainer.new()
	bottom_vbox.add_theme_constant_override("separation", 5)
	main_vbox.add_child(bottom_vbox)

	subtitle_panel = PanelContainer.new()
	subtitle_panel.visible = false
	subtitle_panel.add_theme_stylebox_override("panel", UiKit.box(Color(0.02, 0.03, 0.08, 0.88), 14, UiKit.LINE, 1, Vector2(18, 10)))
	bottom_vbox.add_child(subtitle_panel)

	var sub_hbox := HBoxContainer.new()
	sub_hbox.add_theme_constant_override("separation", 10)
	subtitle_panel.add_child(sub_hbox)

	lbl_speaker = Label.new()
	lbl_speaker.text = _get_host_name().to_upper()
	lbl_speaker.add_theme_font_size_override("font_size", 14)
	lbl_speaker.add_theme_color_override("font_color", Color("#4ade80"))
	sub_hbox.add_child(lbl_speaker)

	lbl_subtitle = Label.new()
	lbl_subtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_subtitle.add_theme_font_size_override("font_size", 15)
	lbl_subtitle.add_theme_color_override("font_color", Color.WHITE)
	sub_hbox.add_child(lbl_subtitle)

	btn_skip_speech = Button.new()
	btn_skip_speech.text = "Pular Fala"
	btn_skip_speech.visible = false
	_style_button(btn_skip_speech, Color("#1e293b"), Color("#334155"), Color("#64748b"), Color("#e2e8f0"), 12)
	btn_skip_speech.pressed.connect(func(): narrator.stop_speech())
	sub_hbox.add_child(btn_skip_speech)

	btn_advance = Button.new()
	btn_advance.text = "Continuar (Espaço)"
	btn_advance.visible = false
	_style_button(btn_advance, Color("#eab308"), Color("#facc15"), Color("#fef08a"), Color("#0f172a"), 14)
	btn_advance.pressed.connect(_trigger_manual_advance)
	sub_hbox.add_child(btn_advance)

	vip_strip = HBoxContainer.new()
	vip_strip.add_theme_constant_override("separation", 6)
	bottom_vbox.add_child(vip_strip)

	# Camada de popups animados de dinheiro (+R$ / Roubo)
	toast_layer = Control.new()
	toast_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	toast_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_layer)

	# 5. MODAL CENTRAL
	modal_backdrop = ColorRect.new()
	modal_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_backdrop.color = Color(0.005, 0.01, 0.03, 0.66)
	modal_backdrop.visible = false
	root.add_child(modal_backdrop)

	var center_mod := CenterContainer.new()
	modal_center = center_mod
	center_mod.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_backdrop.add_child(center_mod)

	modal_card = PanelContainer.new()
	modal_card.custom_minimum_size = Vector2(740, 0)
	modal_card.add_theme_stylebox_override("panel", UiKit.box(Color(0.035, 0.052, 0.125, 0.985), 20, Color(1.0, 0.78, 0.24, 0.45), 1, Vector2(34, 28)))
	center_mod.add_child(modal_card)

	modal_box = VBoxContainer.new()
	modal_box.add_theme_constant_override("separation", 10)
	modal_card.add_child(modal_box)

	_build_mp_room_panel(root)


# =============================================================================
# TELA INICIAL ESTILO STEAM PC (SOBRE O ESTÚDIO 3D AO VIVO)
# =============================================================================
func _build_title_screen(parent: Control) -> void:
	title_screen = Control.new()
	title_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(title_screen)

	var shade := UiKit.gradient(Color(0.01, 0.015, 0.05, 0.94), Color(0.01, 0.015, 0.05, 0.0))
	shade.anchor_right = 0.52
	shade.anchor_bottom = 1.0
	shade.offset_top = -14
	shade.offset_bottom = 80
	title_screen.add_child(shade)

	var col := VBoxContainer.new()
	col.anchor_bottom = 1.0
	col.offset_left = 72
	col.offset_right = 540
	col.offset_bottom = -34
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 9)
	title_screen.add_child(col)

	var logo := VBoxContainer.new()
	logo.add_theme_constant_override("separation", -34)
	col.add_child(logo)
	UiKit.label(logo, "SHOW DO", 46, UiKit.TEXT, 800, true)
	var big := UiKit.label(logo, "BUIU", 148, UiKit.GOLD, 900, true)
	big.add_theme_color_override("font_shadow_color", Color(1.0, 0.55, 0.05, 0.35))
	big.add_theme_constant_override("shadow_offset_y", 6)
	big.add_theme_constant_override("shadow_outline_size", 14)
	UiKit.label(col, "Sete amigos, um milhão na mesa. Quem sai mais rico?", 16, UiKit.MUTED, 500)
	var gap := Control.new()
	gap.custom_minimum_size.y = 12
	col.add_child(gap)

	var btn_season := UiKit.menu_item("Jogar temporada", "Show do Milhão + Duelo X1 no mesmo PC", true)
	btn_season.pressed.connect(func(): _start_season(false))
	col.add_child(btn_season)
	var online := HBoxContainer.new()
	online.add_theme_constant_override("separation", 9)
	col.add_child(online)
	for spec in [["Abrir sala", "Você recebe a galera", _open_multiplayer_lobby], ["Entrar na sala", "Com o código do amigo", convidado.abrir_janela]]:
		var b := UiKit.menu_item(str(spec[0]), str(spec[1]))
		b.custom_minimum_size.x = 0
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(spec[2])
		online.add_child(b)

	var duo := HBoxContainer.new()
	duo.add_theme_constant_override("separation", 9)
	col.add_child(duo)
	for spec in [["Show do Milhão", 1], ["Duelo X1", 2]]:
		var b := UiKit.menu_item(str(spec[0]), "")
		b.custom_minimum_size.x = 0
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var num: int = spec[1]
		b.pressed.connect(func(): _start_single_minigame(num))
		duo.add_child(b)

	var trio := HBoxContainer.new()
	trio.add_theme_constant_override("separation", 9)
	col.add_child(trio)
	for spec in [["Vestiário e ajustes", _open_lobby_editor], ["Histórico", _abrir_historico]]:
		var b := UiKit.menu_item(str(spec[0]), "")
		b.custom_minimum_size.x = 0
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(spec[1])
		trio.add_child(b)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 9)
	col.add_child(foot)
	var btn_quick := UiKit.menu_item("Sem abertura", "")
	btn_quick.tooltip_text = "Começa a temporada direto na primeira pergunta"
	btn_quick.custom_minimum_size.x = 0
	btn_quick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_quick.pressed.connect(func(): _start_season(true))
	foot.add_child(btn_quick)
	var btn_quit := UiKit.menu_item("Sair", "")
	btn_quit.custom_minimum_size.x = 120
	btn_quit.pressed.connect(func(): get_tree().quit())
	foot.add_child(btn_quit)

	# Quem apresenta (canto inferior direito)
	var host_card := PanelContainer.new()
	host_card.anchor_left = 1.0
	host_card.anchor_right = 1.0
	host_card.anchor_top = 1.0
	host_card.anchor_bottom = 1.0
	host_card.offset_left = -396
	host_card.offset_right = -36
	host_card.offset_top = -98
	host_card.offset_bottom = -30
	host_card.add_theme_stylebox_override("panel", UiKit.box(UiKit.PANEL, 14))
	title_screen.add_child(host_card)
	var hr := HBoxContainer.new()
	hr.add_theme_constant_override("separation", 12)
	host_card.add_child(hr)
	UiKit.label(hr, "Apresentador", 14, UiKit.MUTED, 600)
	title_host_opt = OptionButton.new()
	title_host_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for j in range(players.size()):
		title_host_opt.add_item(str(players[j]["name"]))
	title_host_opt.selected = clampi(host_player_idx, 0, max(0, players.size() - 1))
	title_host_opt.item_selected.connect(func(idx: int):
		_set_host_player(idx, true)
		chars.enter_title_lineup()
		_eco("chars", "trigger_host_gesture", ["two_hand_wave", 2.0])
		_eco("voz", "play_sfx", ["equip_skin"])
	)
	hr.add_child(title_host_opt)


func _show_title_screen() -> void:
	if convidado.ativo:
		convidado.sair()
		return
	_session_token += 1
	timer_active = false
	intro_skipped = true
	_locker_dragging = false
	_eco("voz", "stop_speech", [])
	_eco("voz", "set_bgm_mood", ["studio"])
	_trigger_manual_advance()
	_eco("stage", "baixar_placas", [])
	_close_modal()
	_eco("stage", "clear_follow_spotlight", [])
	chars.exit_locker_preview()
	_eco("chars", "reset_all_to_vip", [])
	_eco("stage", "set_mood", ["studio"])
	if not mp_enabled:
		chars.enter_title_lineup()
	_eco("cam", "set_preset", ["title_orbit"])
	_eco("led", "show_title", ["SHOW DO BUIU", "VALENDO R$ 1.000.000", UiKit.GOLD])
	game_hud.visible = false
	if lobby_root != null:
		lobby_root.visible = false
	if mp_room_root != null:
		mp_room_root.visible = false
	lobby_panel.visible = false
	btn_skip_intro_live.visible = false
	subtitle_panel.visible = false
	title_screen.visible = true
	lbl_season_badge.text = ("SALA %s • %d ONLINE" % [jackbox.room_code, _get_connected_human_count()]) if mp_enabled else ""
	phase = "title"
	_sync_mp_seat_visibility()
	_update_leader_crown()
	_broadcast_mp_state()


func _open_lobby_editor() -> void:
	_eco("voz", "play_sfx", ["whoosh"])
	title_screen.visible = false
	game_hud.visible = false
	_close_modal()
	lobby_root.visible = true
	lobby_panel.visible = true
	phase = "lobby"
	_eco("chars", "reset_all_to_vip", [])
	_eco("stage", "set_mood", ["locker"])
	_eco("cam", "set_preset", ["locker_showcase"])
	lbl_season_badge.text = ""
	_select_locker_player(clampi(locker_selected_idx, 0, players.size() - 1))


# =============================================================================
# VESTIÁRIO 3D / SHOWROOM DE SKINS ESTILO STEAM (PRONTO PARA LOJA / DLC!)
# =============================================================================
var locker_studio_box: VBoxContainer

func _build_lobby_panel(parent: Control) -> void:
	lobby_root = Control.new()
	lobby_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lobby_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lobby_root.visible = false
	parent.add_child(lobby_root)

	var layout := HBoxContainer.new()
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_theme_constant_override("separation", 12)
	lobby_root.add_child(layout)

	# --- COLUNA ESQUERDA: PAINEL GLASSMORPHIC DO VESTIÁRIO (535px) ---
	var left_margin := MarginContainer.new()
	left_margin.add_theme_constant_override("margin_left", 18)
	left_margin.add_theme_constant_override("margin_top", 8)
	left_margin.add_theme_constant_override("margin_bottom", 8)
	layout.add_child(left_margin)

	lobby_panel = PanelContainer.new()
	lobby_panel.visible = false
	lobby_panel.custom_minimum_size = Vector2(560, 0)
	lobby_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lobby_panel.add_theme_stylebox_override("panel", UiKit.box(Color(0.025, 0.038, 0.095, 0.93), 20, UiKit.LINE, 1, Vector2(22, 20)))
	left_margin.add_child(lobby_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	lobby_panel.add_child(col)

	# Cabeçalho estilo Steam Locker + Moedas (Pronto para Loja futura)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	col.add_child(head)

	var title := Label.new()
	title.text = "Vestiário"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override("font", UiKit.font(800))
	title.add_theme_font_size_override("font_size", 28)
	head.add_child(title)

	var coin_pill := PanelContainer.new()
	coin_pill.add_theme_stylebox_override("panel", _make_panel_style(Color(0.18, 0.13, 0.02, 0.95), Color("#facc15"), 10, 1))
	coin_pill.visible = false
	head.add_child(coin_pill)
	var coin_lbl := Label.new()
	coin_lbl.text = "LOJA BETA: TUDO LIBERADO"
	coin_lbl.add_theme_font_size_override("font_size", 11)
	coin_lbl.add_theme_color_override("font_color", Color("#fde047"))
	coin_pill.add_child(coin_lbl)

	# Barra de Seleção dos 7 Amigos VIP
	locker_player_tabs = HBoxContainer.new()
	locker_player_tabs.add_theme_constant_override("separation", 4)
	col.add_child(locker_player_tabs)

	# Cartão de Identidade do Jogador Selecionado (Retrato Oficial + Nome + Humano/Bot + Bio de Anúncio)
	var id_card := PanelContainer.new()
	id_card.add_theme_stylebox_override("panel", UiKit.box(Color(1, 1, 1, 0.035), 14, UiKit.LINE, 1, Vector2(14, 12)))
	col.add_child(id_card)

	var id_wrap := HBoxContainer.new()
	id_wrap.add_theme_constant_override("separation", 10)
	id_card.add_child(id_wrap)

	locker_portrait_rect = TextureRect.new()
	locker_portrait_rect.custom_minimum_size = Vector2(64, 76)
	locker_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	locker_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	locker_portrait_rect.visible = false
	id_wrap.add_child(locker_portrait_rect)

	var id_col := VBoxContainer.new()
	id_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	id_col.add_theme_constant_override("separation", 6)
	id_wrap.add_child(id_col)

	var id_row := HBoxContainer.new()
	id_row.add_theme_constant_override("separation", 8)
	id_col.add_child(id_row)

	var nl := Label.new()
	nl.text = "Nome:"
	nl.add_theme_font_size_override("font_size", 12)
	nl.add_theme_color_override("font_color", Color("#94a3b8"))
	id_row.add_child(nl)

	locker_name_edit = LineEdit.new()
	locker_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	locker_name_edit.max_length = 14
	locker_name_edit.text_changed.connect(func(new_txt: String):
		if locker_selected_idx < 0 or locker_selected_idx >= players.size():
			return
		var clean := new_txt.strip_edges()
		players[locker_selected_idx]["name"] = clean if not clean.is_empty() else "Jogador %d" % (locker_selected_idx + 1)
		_refresh_locker_player_tabs()
		_sync_all_vip_plaques(locker_selected_idx)
		_update_locker_led_banner()
		_save_settings()
	)
	id_row.add_child(locker_name_edit)

	locker_bot_btn = Button.new()
	locker_bot_btn.text = "Humano"
	_style_button(locker_bot_btn, Color("#0f2847"), Color("#183d6b"), Color("#38bdf8"), Color.WHITE, 11)
	locker_bot_btn.pressed.connect(func():
		var idx := locker_selected_idx
		players[idx]["is_bot"] = not bool(players[idx]["is_bot"])
		locker_bot_btn.text = "Bot IA" if bool(players[idx]["is_bot"]) else "Humano"
		_eco("voz", "play_sfx", ["ui_click"])
		_save_settings()
	)
	id_row.add_child(locker_bot_btn)

	locker_host_btn = Button.new()
	locker_host_btn.text = "Virar apresentador"
	_style_button(locker_host_btn, Color("#1e1b4b"), Color("#312e81"), Color("#a78bfa"), Color("#ede9fe"), 11)
	locker_host_btn.pressed.connect(func():
		var idx := locker_selected_idx
		if _is_player_host(idx):
			_show_money_toast("%s já é o(a) Apresentador(a)! Selecione outro amigo para passar o microfone." % players[idx]["name"], Color("#facc15"))
			return
		_set_host_player(idx, true)
		_eco("chars", "trigger_host_gesture", ["two_hand_wave", 1.8])
		_eco("voz", "play_sfx", ["equip_skin"])
		_show_money_toast("%s assumiu como Apresentador(a) usando a própria skin!" % players[idx]["name"], Color("#facc15"))
	)
	id_row.add_child(locker_host_btn)

	var bio_row := HBoxContainer.new()
	bio_row.add_theme_constant_override("separation", 8)
	id_col.add_child(bio_row)

	var bl := Label.new()
	bl.text = "Anúncio:"
	bl.add_theme_font_size_override("font_size", 12)
	bl.add_theme_color_override("font_color", Color("#94a3b8"))
	bio_row.add_child(bl)

	locker_bio_edit = LineEdit.new()
	locker_bio_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	locker_bio_edit.placeholder_text = "Frase falada pelo apresentador na abertura..."
	locker_bio_edit.add_theme_font_size_override("font_size", 12)
	locker_bio_edit.text_changed.connect(func(new_bio: String):
		if locker_selected_idx < 0 or locker_selected_idx >= players.size():
			return
		players[locker_selected_idx]["bio"] = new_bio.strip_edges()
		locker_bio_edit.tooltip_text = new_bio
		_update_locker_led_banner()
		_save_settings()
	)
	bio_row.add_child(locker_bio_edit)

	# 5 Abas de Categoria do Vestiário
	locker_subtabs_row = HBoxContainer.new()
	locker_subtabs_row.add_theme_constant_override("separation", 5)
	col.add_child(locker_subtabs_row)

	# Área de Scroll com os itens da aba ativa
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)

	var scroll_inner := VBoxContainer.new()
	scroll_inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_inner.add_theme_constant_override("separation", 8)
	scroll.add_child(scroll_inner)

	locker_content_box = VBoxContainer.new()
	locker_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	locker_content_box.add_theme_constant_override("separation", 8)
	scroll_inner.add_child(locker_content_box)

	# Aba persistente de Estúdio & Voz (nunca destruída ao trocar de aba para manter teste de voz estável!)
	locker_studio_box = VBoxContainer.new()
	locker_studio_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	locker_studio_box.add_theme_constant_override("separation", 9)
	locker_studio_box.visible = false
	scroll_inner.add_child(locker_studio_box)
	_build_locker_studio_controls(locker_studio_box)

	# Rodapé do Vestiário
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	col.add_child(foot)

	var btn_back := Button.new()
	btn_back.text = "← Menu"
	_style_button(btn_back, Color("#0f172a"), Color("#1e293b"), Color("#94a3b8"), Color.WHITE, 13)
	btn_back.pressed.connect(_show_title_screen)
	foot.add_child(btn_back)

	var btn_start := Button.new()
	btn_start.text = "Começar temporada"
	btn_start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_start.custom_minimum_size = Vector2(0, 42)
	_style_button(btn_start, Color("#21c25e"), Color("#34d399"), Color("#86efac"), Color("#022c22"), 14)
	btn_start.pressed.connect(func(): _start_season(false))
	foot.add_child(btn_start)

	# --- LADO DIREITO: SHOWROOM 3D ABERTO + CONTROLES FLUTUANTES DE 360° ---
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.alignment = BoxContainer.ALIGNMENT_END
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(right_col)

	var right_margin := MarginContainer.new()
	right_margin.add_theme_constant_override("margin_right", 24)
	right_margin.add_theme_constant_override("margin_bottom", 12)
	right_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_col.add_child(right_margin)

	var turntable_panel := PanelContainer.new()
	turntable_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	turntable_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.02, 0.06, 0.14, 0.86), Color("#38bdf8"), 14, 2))
	right_margin.add_child(turntable_panel)

	var tt_col := VBoxContainer.new()
	tt_col.add_theme_constant_override("separation", 6)
	turntable_panel.add_child(tt_col)

	locker_summary_lbl = Label.new()
	locker_summary_lbl.text = "BUIU • Arraste na tela para girar 360°"
	locker_summary_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	locker_summary_lbl.add_theme_font_size_override("font_size", 12)
	locker_summary_lbl.add_theme_color_override("font_color", Color("#fef08a"))
	tt_col.add_child(locker_summary_lbl)

	var tt_row := HBoxContainer.new()
	tt_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tt_row.add_theme_constant_override("separation", 8)
	tt_col.add_child(tt_row)

	var btn_rot_l := Button.new()
	btn_rot_l.text = "Girar para a esquerda"
	_style_button(btn_rot_l, Color("#0f172a"), Color("#1e293b"), Color("#38bdf8"), Color.WHITE, 12)
	btn_rot_l.pressed.connect(func():
		chars.rotate_locker_preview(-0.55)
		_eco("voz", "play_sfx", ["ui_click"])
	)
	tt_row.add_child(btn_rot_l)

	var btn_emote := Button.new()
	btn_emote.text = "Ver comemoração"
	_style_button(btn_emote, Color("#3b1d6b"), Color("#582c9e"), Color("#c084fc"), Color("#faf5ff"), 12)
	btn_emote.pressed.connect(func():
		var emo := str(players[locker_selected_idx].get("emote_id", "victory"))
		_eco("chars", "trigger_contestant_reaction", [locker_selected_idx, emo, 2.8])
		_eco("voz", "play_sfx", ["equip_skin"])
	)
	tt_row.add_child(btn_emote)

	var btn_rot_r := Button.new()
	btn_rot_r.text = "Girar para a direita"
	_style_button(btn_rot_r, Color("#0f172a"), Color("#1e293b"), Color("#38bdf8"), Color.WHITE, 12)
	btn_rot_r.pressed.connect(func():
		chars.rotate_locker_preview(0.55)
		_eco("voz", "play_sfx", ["ui_click"])
	)
	tt_row.add_child(btn_rot_r)


func _build_locker_studio_controls(parent: VBoxContainer) -> void:
	var lbl_h := Label.new()
	lbl_h.text = "APRESENTADOR 3D DO PALCO (USA A SKIN EXATA DO AMIGO ESCOLHIDO):"
	lbl_h.add_theme_font_size_override("font_size", 12)
	lbl_h.add_theme_color_override("font_color", Color("#fef08a"))
	parent.add_child(lbl_h)

	opt_host = OptionButton.new()
	opt_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for j in range(players.size()):
		opt_host.add_item("%s (Apresenta com a própria skin • os outros jogam)" % str(players[j]["name"]))
	_refresh_host_dropdown_selection()
	opt_host.item_selected.connect(func(idx: int):
		_set_host_player(idx, true)
		_eco("chars", "trigger_host_gesture", ["two_hand_wave", 2.0])
		_eco("voz", "play_sfx", ["equip_skin"])
	)
	parent.add_child(opt_host)

	chk_host_picks = CheckBox.new()
	chk_host_picks.text = "Apresentador escolhe as perguntas antes de cada rodada (Modo Host)"
	chk_host_picks.button_pressed = host_picks_questions
	chk_host_picks.add_theme_font_size_override("font_size", 12)
	chk_host_picks.add_theme_color_override("font_color", Color("#86efac"))
	chk_host_picks.toggled.connect(func(on: bool):
		host_picks_questions = on
		_eco("voz", "play_sfx", ["ui_click"])
		_save_settings()
	)
	parent.add_child(chk_host_picks)

	var chk_prog := CheckBox.new()
	chk_prog.text = "Programa completo: 16 perguntas até o milhão (desligado = rápido, 7)"
	chk_prog.button_pressed = programa_completo
	chk_prog.add_theme_font_size_override("font_size", 12)
	chk_prog.toggled.connect(func(on: bool):
		programa_completo = on
		GameConfig.set_programa_completo(on)
		for pl in players:
			pl["skips_left"] = GameConfig.pulos_iniciais()
		_eco("voz", "play_sfx", ["ui_click"])
		_save_settings()
	)
	parent.add_child(chk_prog)

	var chk_rev := CheckBox.new()
	chk_rev.text = "Apresentador aperta Espaço para revelar o resultado"
	chk_rev.button_pressed = apresentador_revela
	chk_rev.add_theme_font_size_override("font_size", 12)
	chk_rev.toggled.connect(func(on: bool):
		apresentador_revela = on
		_eco("voz", "play_sfx", ["ui_click"])
		_save_settings()
	)
	parent.add_child(chk_rev)

	var lbl_v := Label.new()
	lbl_v.text = "VOZ NEURAL HD PT-BR (96KBPS):"
	lbl_v.add_theme_font_size_override("font_size", 12)
	lbl_v.add_theme_color_override("font_color", Color("#38bdf8"))
	parent.add_child(lbl_v)

	var v_row := HBoxContainer.new()
	v_row.add_theme_constant_override("separation", 8)
	parent.add_child(v_row)

	opt_voice = OptionButton.new()
	opt_voice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(GameConfig.VOICES.size()):
		var v: Dictionary = GameConfig.VOICES[i]
		opt_voice.add_item(v["label"])
		if v["id"] == narrator.voice_id:
			opt_voice.selected = i
	opt_voice.item_selected.connect(func(idx: int):
		narrator.set_voice(GameConfig.VOICES[idx]["id"])
		_eco("voz", "play_sfx", ["ui_click"])
		_save_settings()
	)
	v_row.add_child(opt_voice)

	btn_test_voice = Button.new()
	btn_test_voice.text = "Testar"
	_style_button(btn_test_voice, Color("#133054"), Color("#1e497a"), Color("#38bdf8"), Color.WHITE, 12)
	btn_test_voice.pressed.connect(_on_test_voice)
	v_row.add_child(btn_test_voice)

	lbl_voice_feedback = Label.new()
	lbl_voice_feedback.text = "Na automática, a voz muda com quem apresenta. Atalhos: A/B/C/D ou 1-4, Espaço avança, F11 tela cheia."
	lbl_voice_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_voice_feedback.add_theme_font_size_override("font_size", 11)
	lbl_voice_feedback.add_theme_color_override("font_color", Color("#94a3b8"))
	parent.add_child(lbl_voice_feedback)

	var g_row := HBoxContainer.new()
	g_row.add_theme_constant_override("separation", 10)
	parent.add_child(g_row)

	opt_quality = OptionButton.new()
	opt_quality.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt_quality.add_item("Gráficos: Ultra PC (Glow + SSAO)")
	opt_quality.add_item("Gráficos: Alto")
	opt_quality.selected = 0 if ultra_quality else 1
	opt_quality.item_selected.connect(func(idx: int):
		ultra_quality = (idx == 0)
		stage.set_ultra_quality(ultra_quality)
		_eco("voz", "play_sfx", ["ui_click"])
		_save_settings()
	)
	g_row.add_child(opt_quality)

	chk_timer = CheckBox.new()
	chk_timer.text = "Cronômetro 35s"
	chk_timer.button_pressed = timer_enabled
	chk_timer.toggled.connect(func(on: bool):
		timer_enabled = on
		_eco("voz", "play_sfx", ["ui_click"])
		_save_settings()
	)
	g_row.add_child(chk_timer)

	var util_row := HBoxContainer.new()
	util_row.add_theme_constant_override("separation", 8)
	parent.add_child(util_row)

	var btn_shuffle := Button.new()
	btn_shuffle.text = "Sortear Ordem da Turma"
	btn_shuffle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(btn_shuffle, Color("#132b4a"), Color("#1e4473"), Color("#38bdf8"), Color("#e0f2fe"), 12)
	btn_shuffle.pressed.connect(_on_shuffle_players)
	util_row.add_child(btn_shuffle)

	var btn_reset_names := Button.new()
	btn_reset_names.text = "Restaurar Turma Oficial"
	btn_reset_names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(btn_reset_names, Color("#1e293b"), Color("#334155"), Color("#94a3b8"), Color.WHITE, 12)
	btn_reset_names.pressed.connect(func():
		host_player_idx = 0
		host_picks_questions = false
		_init_players_data()
		chars.load_contestants(players)
		_sync_stage_host()
		if chk_host_picks != null:
			chk_host_picks.set_pressed_no_signal(false)
		_refresh_host_dropdown_selection()
		_select_locker_player(0)
		_sync_all_vip_plaques(0)
		_save_settings()
		_eco("voz", "play_sfx", ["equip_skin"])
	)
	util_row.add_child(btn_reset_names)


func _select_locker_player(idx: int) -> void:
	locker_selected_idx = clampi(idx, 0, players.size() - 1)
	var p: Dictionary = players[locker_selected_idx]
	chars.enter_locker_preview(locker_selected_idx)
	_eco("stage", "set_follow_spotlight_node", [chars.get_contestant_node(locker_selected_idx)])
	if locker_portrait_rect != null:
		var ppath := GameConfig.get_portrait_path_for_avatar(str(p["avatar_id"]))
		if not ppath.is_empty() and ResourceLoader.exists(ppath):
			locker_portrait_rect.texture = load(ppath) as Texture2D
			locker_portrait_rect.visible = true
		else:
			locker_portrait_rect.visible = false
	if locker_name_edit != null:
		locker_name_edit.text = str(p["name"])
	if locker_bio_edit != null:
		var bio := _get_player_bio(p)
		locker_bio_edit.text = bio
		locker_bio_edit.tooltip_text = bio
	if locker_bot_btn != null:
		locker_bot_btn.text = "Bot IA" if bool(p["is_bot"]) else "Humano"
	_refresh_locker_host_btn()
	_sync_all_vip_plaques(locker_selected_idx)
	_refresh_locker_player_tabs()
	_refresh_locker_subtabs()
	_refresh_locker_content()
	_update_locker_led_banner()


func _set_locker_tab(tab_id: String) -> void:
	locker_active_tab = tab_id
	_eco("voz", "play_sfx", ["ui_click"])
	_refresh_locker_subtabs()
	_refresh_locker_content()


func _update_locker_led_banner() -> void:
	if locker_selected_idx < 0 or locker_selected_idx >= players.size():
		return
	var p: Dictionary = players[locker_selected_idx]
	var hat_name := "Sem Chapéu"
	for h in GameConfig.HATS_CATALOG:
		if h["id"] == str(p.get("hat_id", "none")):
			hat_name = str(h["name"])
			break
	var aura_name := "Sem Aura"
	for a in GameConfig.AURAS_CATALOG:
		if a["id"] == str(p.get("aura_id", "none")):
			aura_name = str(a["name"])
			break
	if locker_summary_lbl != null:
		locker_summary_lbl.text = "%s  •  %s  •  %s  •  Arraste para girar" % [str(p["name"]).to_upper(), hat_name, aura_name]
	_eco("led", "show_blank", [p["color"]])


func _refresh_locker_player_tabs() -> void:
	if locker_player_tabs == null:
		return
	for c in locker_player_tabs.get_children():
		c.queue_free()
	locker_player_tabs.add_theme_constant_override("separation", 8)
	for i in range(players.size()):
		var p: Dictionary = players[i]
		var is_sel := (i == locker_selected_idx)
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 92)
		btn.tooltip_text = str(p["name"])
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for st in ["normal", "hover", "pressed", "focus"]:
			btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.add_theme_constant_override("separation", 4)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(v)
		var ph := UiKit.portrait(GameConfig.get_portrait_for_avatar(str(p["avatar_id"])), Vector2(0, 68), 12, UiKit.GOLD if is_sel else Color(1, 1, 1, 0.10), 3 if is_sel else 1)
		ph.modulate = Color.WHITE if is_sel else Color(0.72, 0.76, 0.9)
		v.add_child(ph)
		var nl := UiKit.label(v, str(p["name"]), 12, UiKit.GOLD if _is_player_host(i) else (UiKit.TEXT if is_sel else UiKit.MUTED), 700 if is_sel else 600)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.clip_text = true
		var cap := i
		btn.pressed.connect(func():
			_eco("voz", "play_sfx", ["ui_click"])
			_select_locker_player(cap)
		)
		locker_player_tabs.add_child(btn)


func _refresh_locker_subtabs() -> void:
	if locker_subtabs_row == null:
		return
	for c in locker_subtabs_row.get_children():
		c.queue_free()
	var tabs := [
		{"id": "avatar", "label": "Boneco"},
		{"id": "hat", "label": "Chapéu"},
		{"id": "aura", "label": "Aura"},
		{"id": "style", "label": "Cor e emote"},
		{"id": "studio", "label": "Ajustes"},
	]
	for t in tabs:
		var is_sel := (str(t["id"]) == locker_active_tab)
		var b := Button.new()
		b.text = str(t["label"])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_button(
			b,
			Color("#1d4ed8") if is_sel else Color("#0f172a"),
			Color("#2563eb") if is_sel else Color("#1e293b"),
			Color("#facc15") if is_sel else Color("#334155"),
			Color("#fef08a") if is_sel else Color("#cbd5e1"),
			11
		)
		var tid := str(t["id"])
		b.pressed.connect(func(): _set_locker_tab(tid))
		locker_subtabs_row.add_child(b)


func _make_skin_card_button(_icon: String, item_name: String, rarity: String, _price_coins: int, is_equipped: bool) -> Button:
	var rcol := UiKit.GOLD if rarity in ["LENDÁRIO", "PRINCIPAL"] else GameConfig.get_rarity_color(rarity)
	var b := Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 64)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_style_button(b, Color("#0f172a"), Color("#1e293b"), Color("#facc15") if is_equipped else Color("#334155"), Color.WHITE, 14)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 18
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	UiKit.label(v, item_name, 16, UiKit.TEXT, 700)
	UiKit.label(v, "Em uso" if is_equipped else rarity.capitalize(), 13, UiKit.GREEN if is_equipped else rcol, 600)
	return b


func _refresh_locker_content() -> void:
	if locker_content_box == null:
		return
	for c in locker_content_box.get_children():
		c.queue_free()

	var show_studio := (locker_active_tab == "studio")
	locker_content_box.visible = not show_studio
	if locker_studio_box != null:
		locker_studio_box.visible = show_studio
	if show_studio:
		return

	var p: Dictionary = players[locker_selected_idx]
	match locker_active_tab:
		"avatar":
			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", 6)
			grid.add_theme_constant_override("v_separation", 6)
			locker_content_box.add_child(grid)
			grid.columns = 4
			for av in GameConfig.AVATAR_CATALOG:
				var av_id := str(av["id"])
				var eq := (str(p["avatar_id"]) == av_id)
				var b := Button.new()
				b.custom_minimum_size = Vector2(122, 172)
				b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
				for st in ["normal", "hover", "pressed", "focus"]:
					b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
				var bv := VBoxContainer.new()
				bv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				bv.add_theme_constant_override("separation", 5)
				bv.mouse_filter = Control.MOUSE_FILTER_IGNORE
				b.add_child(bv)
				bv.add_child(UiKit.portrait(GameConfig.get_portrait_for_avatar(av_id), Vector2(0, 144), 14, UiKit.GOLD if eq else Color(1, 1, 1, 0.12), 3 if eq else 1))
				var bl2 := UiKit.label(bv, str(av["label"]).replace(" (Motorizada)", ""), 14, UiKit.GOLD if eq else UiKit.TEXT, 700)
				bl2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				b.pressed.connect(func():
					players[locker_selected_idx]["avatar_id"] = av_id
					chars.swap_contestant_avatar(
						locker_selected_idx,
						av_id,
						str(players[locker_selected_idx].get("hat_id", "none")),
						str(players[locker_selected_idx].get("aura_id", "none"))
					)
					if _is_player_host(locker_selected_idx):
						_sync_stage_host()
						chars.enter_locker_preview(locker_selected_idx)
					_eco("stage", "set_follow_spotlight_node", [chars.get_contestant_node(locker_selected_idx)])
					_eco("chars", "trigger_contestant_reaction", [locker_selected_idx, "two_hand_wave", 2.0])
					_eco("voz", "play_sfx", ["equip_skin"])
					_save_settings()
					_refresh_locker_content()
					_update_locker_led_banner()
				)
				grid.add_child(b)

		"hat":
			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", 6)
			grid.add_theme_constant_override("v_separation", 6)
			locker_content_box.add_child(grid)
			for h in GameConfig.HATS_CATALOG:
				var hid := str(h["id"])
				var eq := (str(p.get("hat_id", "none")) == hid)
				var b := _make_skin_card_button(str(h["icon"]), str(h["name"]), str(h["rarity"]), int(h["price_coins"]), eq)
				b.pressed.connect(func():
					players[locker_selected_idx]["hat_id"] = hid
					chars.apply_contestant_cosmetics(locker_selected_idx, hid, str(players[locker_selected_idx].get("aura_id", "none")))
					if _is_player_host(locker_selected_idx):
						_sync_stage_host()
						chars.enter_locker_preview(locker_selected_idx)
					_eco("chars", "trigger_contestant_reaction", [locker_selected_idx, "cheering", 1.8])
					_eco("voz", "play_sfx", ["equip_skin"])
					_save_settings()
					_refresh_locker_content()
					_update_locker_led_banner()
				)
				grid.add_child(b)

		"aura":
			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", 6)
			grid.add_theme_constant_override("v_separation", 6)
			locker_content_box.add_child(grid)
			for a in GameConfig.AURAS_CATALOG:
				var aid := str(a["id"])
				var eq := (str(p.get("aura_id", "none")) == aid)
				var b := _make_skin_card_button(str(a["icon"]), str(a["name"]), str(a["rarity"]), int(a["price_coins"]), eq)
				b.pressed.connect(func():
					players[locker_selected_idx]["aura_id"] = aid
					chars.apply_contestant_cosmetics(locker_selected_idx, str(players[locker_selected_idx].get("hat_id", "none")), aid)
					if _is_player_host(locker_selected_idx):
						_sync_stage_host()
						chars.enter_locker_preview(locker_selected_idx)
					_eco("chars", "trigger_contestant_reaction", [locker_selected_idx, "victory", 2.0])
					_eco("voz", "play_sfx", ["equip_skin"])
					_save_settings()
					_refresh_locker_content()
					_update_locker_led_banner()
				)
				grid.add_child(b)

		"style":
			var c_lbl := Label.new()
			c_lbl.text = "COR NEON DA CADEIRA VIP & PLACAR:"
			c_lbl.add_theme_font_size_override("font_size", 12)
			c_lbl.add_theme_color_override("font_color", Color("#fef08a"))
			locker_content_box.add_child(c_lbl)

			var c_grid := GridContainer.new()
			c_grid.columns = 4
			c_grid.add_theme_constant_override("h_separation", 6)
			c_grid.add_theme_constant_override("v_separation", 6)
			locker_content_box.add_child(c_grid)
			var cur_hex := (p["color"] as Color).to_html(false)
			for ct in GameConfig.COLOR_THEMES_CATALOG:
				var col_val: Color = ct["color"]
				var is_eq := (col_val.to_html(false) == cur_hex)
				var cb := Button.new()
				cb.text = ("" if is_eq else "") + str(ct["name"])
				cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				_style_button(cb, col_val.darkened(0.55), col_val.darkened(0.35), Color("#fef08a") if is_eq else col_val, Color.WHITE, 11)
				cb.pressed.connect(func():
					players[locker_selected_idx]["color"] = col_val
					_eco("voz", "play_sfx", ["equip_skin"])
					_sync_all_vip_plaques(locker_selected_idx)
					_refresh_locker_player_tabs()
					_refresh_locker_content()
					_update_locker_led_banner()
					_save_settings()
				)
				c_grid.add_child(cb)

			var e_lbl := Label.new()
			e_lbl.text = "EMOTE DE VITÓRIA (TOCA AO GANHAR!):"
			e_lbl.add_theme_font_size_override("font_size", 12)
			e_lbl.add_theme_color_override("font_color", Color("#c084fc"))
			locker_content_box.add_child(e_lbl)

			var e_grid := GridContainer.new()
			e_grid.columns = 2
			e_grid.add_theme_constant_override("h_separation", 6)
			e_grid.add_theme_constant_override("v_separation", 6)
			locker_content_box.add_child(e_grid)
			for em in GameConfig.EMOTES_CATALOG:
				var eid := str(em["id"])
				var eq := (str(p.get("emote_id", "victory")) == eid)
				var eb := _make_skin_card_button(str(em["icon"]), str(em["name"]), str(em["rarity"]), int(em["price_coins"]), eq)
				eb.pressed.connect(func():
					players[locker_selected_idx]["emote_id"] = eid
					_eco("chars", "trigger_contestant_reaction", [locker_selected_idx, eid, 2.8])
					_eco("voz", "play_sfx", ["equip_skin"])
					_save_settings()
					_refresh_locker_content()
				)
				e_grid.add_child(eb)


func _on_shuffle_players() -> void:
	players.shuffle()
	for i in range(players.size()):
		players[i]["id"] = i
	chars.load_contestants(players)
	_select_locker_player(0)
	_sync_all_vip_plaques(0)
	_save_settings()
	_eco("voz", "play_sfx", ["select"])


func _build_game_hud(parent: Control) -> void:
	## Transmissão de TV: o participante ocupa a tela e a pergunta entra no terço de baixo
	game_hud = Control.new()
	game_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_hud.visible = false
	parent.add_child(game_hud)

	var shade := UiKit.gradient(Color(0.01, 0.015, 0.05, 0.0), Color(0.01, 0.015, 0.05, 0.92), false)
	shade.anchor_top = 0.42
	shade.anchor_right = 1.0
	shade.anchor_bottom = 1.0
	shade.offset_bottom = 130
	game_hud.add_child(shade)

	# --- Escada de prêmios, na lateral direita ---
	ladder_panel_wrap = PanelContainer.new()
	ladder_panel_wrap.anchor_left = 1.0
	ladder_panel_wrap.anchor_right = 1.0
	ladder_panel_wrap.offset_left = -232
	ladder_panel_wrap.offset_right = -28
	ladder_panel_wrap.offset_top = 22
	ladder_panel_wrap.add_theme_stylebox_override("panel", UiKit.box(Color(0.02, 0.03, 0.08, 0.72), 16, UiKit.LINE, 1, Vector2(10, 10)))
	game_hud.add_child(ladder_panel_wrap)
	ladder_vbox = VBoxContainer.new()
	ladder_vbox.add_theme_constant_override("separation", 4)
	ladder_panel_wrap.add_child(ladder_vbox)

	# --- Ajudas, na lateral esquerda ---
	stakes_footer_row = VBoxContainer.new()
	stakes_footer_row.offset_left = 28
	stakes_footer_row.offset_top = 22
	stakes_footer_row.offset_right = 232
	(stakes_footer_row as VBoxContainer).add_theme_constant_override("separation", 8)
	game_hud.add_child(stakes_footer_row)
	UiKit.label(stakes_footer_row, "Ajudas", 14, UiKit.MUTED, 600)
	btn_univ = _make_help_button(stakes_footer_row, "Universitários", _open_universitarios)
	btn_placas = _make_help_button(stakes_footer_row, "Placas", _open_placas)
	btn_cards = _make_help_button(stakes_footer_row, "Cartas", _open_cartas)
	btn_skip = _make_help_button(stakes_footer_row, "Pular (2)", _use_skip)
	btn_stop = _make_help_button(stakes_footer_row, "Parar", _confirm_stop)

	# --- Terço inferior ---
	var lower := VBoxContainer.new()
	lower.anchor_left = 0.5
	lower.anchor_right = 0.5
	lower.anchor_top = 1.0
	lower.anchor_bottom = 1.0
	lower.offset_left = -600
	lower.offset_right = 600
	lower.offset_bottom = -12
	lower.grow_vertical = Control.GROW_DIRECTION_BEGIN
	lower.add_theme_constant_override("separation", 10)
	lower.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_hud.add_child(lower)

	univ_banner = PanelContainer.new()
	univ_banner.visible = false
	univ_banner.add_theme_stylebox_override("panel", UiKit.box(Color(0.06, 0.10, 0.26, 0.94), 12, Color(0.45, 0.60, 1.0, 0.4)))
	univ_banner.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	univ_banner.custom_minimum_size.x = 1130
	lower.add_child(univ_banner)
	lbl_univ_banner = UiKit.label(univ_banner, "", 15, UiKit.TEXT, 600)
	lbl_univ_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	explanation_banner = PanelContainer.new()
	explanation_banner.visible = false
	explanation_banner.add_theme_stylebox_override("panel", UiKit.box(Color(0.03, 0.045, 0.11, 0.96), 12, Color(1.0, 0.78, 0.24, 0.55)))
	lower.add_child(explanation_banner)
	lbl_explanation_banner = UiKit.label(explanation_banner, "", 16, UiKit.TEXT, 600)
	lbl_explanation_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# Linha de identificação: retrato + nome | valendo | tempo
	var idr := HBoxContainer.new()
	idr.add_theme_constant_override("separation", 14)
	idr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lower.add_child(idr)
	tv_lapel_badge = PanelContainer.new()
	tv_lapel_badge.add_theme_stylebox_override("panel", UiKit.box(UiKit.PANEL, 14, UiKit.LINE, 1, Vector2(8, 7)))
	tv_lapel_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	idr.add_child(tv_lapel_badge)
	var lr := HBoxContainer.new()
	lr.add_theme_constant_override("separation", 12)
	tv_lapel_badge.add_child(lr)
	hud_portrait = UiKit.portrait(null, Vector2(46, 46), 10)
	lr.add_child(hud_portrait)
	var lc := VBoxContainer.new()
	lc.add_theme_constant_override("separation", -3)
	lc.alignment = BoxContainer.ALIGNMENT_CENTER
	lr.add_child(lc)
	lbl_lapel_name = UiKit.label(lc, "BUIU", 20, UiKit.TEXT, 800)
	lbl_active_player = UiKit.label(lc, "", 13, UiKit.MUTED, 500)
	lbl_lapel_num = UiKit.label(lr, "1", 1, Color.TRANSPARENT)
	lbl_lapel_num.visible = false
	var sp1 := Control.new()
	sp1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	idr.add_child(sp1)
	stakes_boxes_row = HBoxContainer.new()
	(stakes_boxes_row as HBoxContainer).add_theme_constant_override("separation", 8)
	stakes_boxes_row.size_flags_vertical = Control.SIZE_SHRINK_END
	idr.add_child(stakes_boxes_row)
	lbl_val_err = _make_tv_stake_box(stakes_boxes_row as HBoxContainer, "Errar", UiKit.RED)
	lbl_val_stop = _make_tv_stake_box(stakes_boxes_row as HBoxContainer, "Parar", UiKit.MUTED)
	lbl_val_hit = _make_tv_stake_box(stakes_boxes_row as HBoxContainer, "Acertar", UiKit.GREEN)
	lbl_timer = UiKit.label(idr, "", 34, UiKit.GOLD, 900)
	lbl_timer.visible = false

	# Cartão da pergunta
	var q_card := PanelContainer.new()
	q_card.add_theme_stylebox_override("panel", UiKit.box(Color(0.035, 0.052, 0.135, 0.97), 18, Color(1.0, 0.78, 0.24, 0.55), 2, Vector2(28, 14)))
	lower.add_child(q_card)
	var qc := VBoxContainer.new()
	qc.add_theme_constant_override("separation", 4)
	q_card.add_child(qc)
	var qh := HBoxContainer.new()
	qh.add_theme_constant_override("separation", 14)
	qc.add_child(qh)
	lbl_q_meta = UiKit.label(qh, "", 14, UiKit.MUTED, 600)
	lbl_diff_badge = UiKit.label(qh, "", 14, UiKit.GOLD, 700)
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qh.add_child(sp2)
	btn_read_opts = Button.new()
	btn_read_opts.text = "Ouvir pergunta"
	_style_button(btn_read_opts, Color("#0f2442"), Color("#193966"), Color("#38bdf8"), Color.WHITE, 12)
	btn_read_opts.pressed.connect(_on_read_question_and_options)
	qh.add_child(btn_read_opts)
	lbl_question = UiKit.label(qc, "", 27, UiKit.TEXT, 700)
	lbl_question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_question.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl_question.custom_minimum_size = Vector2(0, 66)

	# Respostas em duas colunas
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	lower.add_child(grid)
	opt_buttons.clear()
	opt_num_labels.clear()
	for i in range(4):
		var b := Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 62)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_override("font", UiKit.font(700))
		b.add_theme_font_size_override("font_size", 20)
		UiKit.answer_style(b, "normal")
		var opt_cap := i
		b.pressed.connect(func(): _pc_clicou(opt_cap))
		grid.add_child(b)
		opt_buttons.append(b)
		var nl := UiKit.label(b, GameConfig.LETTERS[i], 26, UiKit.GOLD, 900, true)
		nl.anchor_bottom = 1.0
		nl.offset_left = 6
		nl.offset_right = 66
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		opt_num_labels.append(nl)


func _make_help_button(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(204, 46)
	_style_button(b, Color("#0a241a"), Color("#11402e"), Color("#334155"), Color.WHITE, 15)
	b.add_theme_stylebox_override("normal", UiKit.box(Color(0.03, 0.045, 0.11, 0.80), 12, UiKit.LINE, 1, Vector2(18, 9)))
	b.pressed.connect(func():
		if _pc_pode(_vez_de()):
			cb.call()
	)
	parent.add_child(b)
	return b


func _style_tv_option_button(btn: Button, bg: Color, _hover: Color, _border: Color, _text_col: Color) -> void:
	# traduz as cores antigas para os estados novos da resposta
	var state := "normal"
	if bg.a < 0.5:
		state = "fora"
	elif bg.g > bg.r and bg.g > bg.b and bg.g > 0.4:
		state = "certa"
	elif bg.r > 0.5 and bg.g < 0.2:
		state = "errada"
	elif bg.r > 0.6:
		state = "escolhida"
	UiKit.answer_style(btn, state)


func _make_tv_stake_box(parent: HBoxContainer, caption: String, accent: Color) -> Label:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.box(UiKit.PANEL, 12, UiKit.LINE, 1, Vector2(16, 6)))
	parent.add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -3)
	p.add_child(col)
	UiKit.label(col, caption, 12, accent, 700)
	return UiKit.label(col, "R$ 0", 18, UiKit.TEXT, 800)


func _sync_tv_lapel_badge(p_idx: int) -> void:
	if tv_lapel_badge == null or p_idx < 0 or p_idx >= players.size():
		return
	var p: Dictionary = players[p_idx]
	lbl_lapel_num.text = str(p_idx + 1)
	lbl_lapel_name.text = str(p["name"]).to_upper()
	var ptex := GameConfig.get_portrait_for_avatar(str(p.get("avatar_id", "")))
	if hud_portrait != null:
		(hud_portrait.find_child("Foto", true, false) as TextureRect).texture = ptex
	tv_lapel_badge.visible = true


func _focus_answer_closeup_on(p_idx: int) -> void:
	if p_idx < 0 or p_idx >= chars.contestants.size():
		return
	var rig: Dictionary = chars.contestants[p_idx]
	var c: Node3D = rig["container"]
	_eco("cam", "set_preset", ["answer_closeup", {
		"actor_pos": c.global_position,
		"actor_rot_y": c.rotation.y,
		"is_motorized": bool(rig.get("is_motorized", false)),
	}])
	_sync_tv_lapel_badge(p_idx)


func _show_money_toast(msg: String, accent: Color = Color("#4ade80")) -> void:
	_gravar_cena("jogo", "toast", [msg, accent])
	if toast_layer == null:
		return
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.02, 0.07, 0.16, 0.95), accent, 16, 3))
	var lbl := Label.new()
	lbl.text = msg
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.add_theme_color_override("font_color", accent)
	panel.add_child(lbl)
	toast_layer.add_child(panel)

	var vp_sz := get_viewport().get_visible_rect().size
	# No alto, para não tapar o rosto de quem está comemorando
	panel.position = Vector2((vp_sz.x - panel.get_combined_minimum_size().x) * 0.5, vp_sz.y * 0.13)
	panel.modulate.a = 0.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(panel, "modulate:a", 1.0, 0.25)
	tw.tween_property(panel, "position:y", panel.position.y - 52.0, 2.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(panel, "modulate:a", 0.0, 0.45)
	tw.chain().tween_callback(panel.queue_free)


func _get_leader_index() -> int:
	var best_idx := -1
	var best_val := 0
	for i in range(players.size()):
		if _is_player_host(i):
			continue
		var b := int(players[i]["balance"])
		if b > best_val:
			best_val = b
			best_idx = i
	return best_idx


var _last_leader_idx: int = -1
func _update_leader_crown() -> void:
	var lid := _get_leader_index()
	if lid >= 0:
		stage.set_leader_crown_target(chars.get_contestant_node(lid))
		if lid != _last_leader_idx and _last_leader_idx != -1:
			_eco("voz", "play_sfx", ["crown_shift"])
	else:
		stage.set_leader_crown_target(null)
	_last_leader_idx = lid


func _sync_all_vip_plaques(highlight_idx: int) -> void:
	_gravar_cena("jogo", "placas", [highlight_idx])
	var leader_idx := _get_leader_index()
	for i in range(players.size()):
		var p: Dictionary = players[i]
		var is_h := _is_player_host(i)
		var is_empty_mp: bool = mp_enabled and not _has_connected_client(i)
		var disp_name: String = "VAGA LIVRE" if is_empty_mp else (("HOST: " + str(p["name"])) if is_h else (("" + str(p["name"])) if i == leader_idx else str(p["name"])))
		var p_col: Color = Color("#475569") if is_empty_mp else (Color("#facc15") if is_h else p["color"])
		stage.update_vip_plaque(i, disp_name, 0 if is_empty_mp else int(p["balance"]), p_col, i == highlight_idx and not is_empty_mp)
	stage.highlight_vip_chair(highlight_idx)
	_update_leader_crown()

	for c in vip_strip.get_children():
		c.queue_free()
	for i in range(players.size()):
		var p: Dictionary = players[i]
		var is_h := _is_player_host(i)
		var is_empty_mp: bool = mp_enabled and not _has_connected_client(i)
		var on := i == highlight_idx and not is_empty_mp
		var chip := PanelContainer.new()
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.add_theme_stylebox_override("panel", UiKit.box(Color(0.10, 0.16, 0.40, 0.95) if on else Color(0.02, 0.03, 0.08, 0.80), 12, UiKit.GOLD if on else UiKit.LINE, 2 if on else 1, Vector2(7, 6)))
		vip_strip.add_child(chip)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		chip.add_child(hb)
		var ph := UiKit.portrait(GameConfig.get_portrait_for_avatar(str(p["avatar_id"])), Vector2(36, 36), 9, p["color"], 2)
		ph.modulate = Color(1, 1, 1, 0.25) if is_empty_mp else Color.WHITE
		hb.add_child(ph)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", -3)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(v)
		var nl := UiKit.label(v, "Vaga livre" if is_empty_mp else str(p["name"]), 14, UiKit.MUTED if is_empty_mp else UiKit.TEXT, 700)
		nl.clip_text = true
		UiKit.label(v, "" if is_empty_mp else ("Apresenta" if is_h else GameConfig.format_money(int(p["balance"]))), 13, UiKit.MUTED if is_h else (UiKit.GOLD if i == leader_idx else Color("#c9d4f5")), 600)


# =============================================================================
# CONTROLES GERAIS E VOZ HD
# =============================================================================
func _on_cycle_camera() -> void:
	_cam_cycle_idx = (_cam_cycle_idx + 1) % CAM_PRESETS.size()
	var preset: Dictionary = CAM_PRESETS[_cam_cycle_idx]
	_eco("cam", "set_preset", [preset["id"]])
	btn_cam.text = "Câmera: %s" % preset["label"]


func _toggle_fullscreen() -> void:
	var mode := DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _on_toggle_bgm() -> void:
	narrator.set_bgm_enabled(not narrator.bgm_enabled)
	btn_bgm.text = "Trilha: ON" if narrator.bgm_enabled else "Trilha: OFF"
	_save_settings()


func _on_toggle_mute() -> void:
	narrator.set_muted(not narrator.muted)
	btn_mute.text = "Mudo (M)" if narrator.muted else "Som (M)"


func _on_subtitle_changed(speaker: String, text: String) -> void:
	subtitle_panel.visible = true
	lbl_speaker.text = speaker
	lbl_subtitle.text = text


func _on_speaking_changed(flag: bool) -> void:
	chars.set_host_talking(flag, narrator.tom_da_fala())
	if btn_skip_speech != null:
		btn_skip_speech.visible = flag
	if flag and btn_test_voice != null and btn_test_voice.disabled:
		lbl_voice_feedback.text = "Reproduzindo voz neural HD PT-BR..."
		lbl_voice_feedback.add_theme_color_override("font_color", Color("#4ade80"))


func _on_tts_status_changed(ready: bool, label: String) -> void:
	lbl_tts_status.text = ("" if ready else "○ ") + label
	lbl_tts_status.add_theme_color_override("font_color", Color("#4ade80") if ready else Color("#fbbf24"))


func _on_test_voice() -> void:
	btn_test_voice.disabled = true
	lbl_voice_feedback.text = "Sintetizando voz neural HD PT-BR..."
	lbl_voice_feedback.add_theme_color_override("font_color", Color("#93c5fd"))
	_eco("chars", "trigger_host_gesture", ["two_hand_wave", 2.6])
	_eco("voz", "speak", ["{grito}Boa noite, Brasil! {300}{abertura}Tá no ar o Show do Buiu! {400}{suspense}A sua resposta está... {900}{vitoria}CERTA!", _get_host_name().to_upper(), "abertura"])
	var res: Array = await narrator.speech_finished
	btn_test_voice.disabled = false
	if bool(res[0]):
		lbl_voice_feedback.text = "Voz HD reproduzida via %s (%.1fs)" % [str(res[1]), float(res[2])]
		lbl_voice_feedback.add_theme_color_override("font_color", Color("#4ade80"))
	elif str(res[1]) == "canceled":
		lbl_voice_feedback.text = ""
	else:
		lbl_voice_feedback.text = "Falha na voz neural: %s" % str(res[3])
		lbl_voice_feedback.add_theme_color_override("font_color", Color("#f87171"))


func _on_read_question_and_options() -> void:
	if current_q.is_empty():
		return
	var opts: Array = current_q["options"]
	var parts: Array[String] = [str(current_q["question"])]
	for i in range(4):
		if not eliminated_opts.has(i):
			parts.append("Letra %s, %s." % [GameConfig.LETTERS[i], str(opts[i])])
	_eco("chars", "trigger_host_gesture", ["pointing_forward", 2.2])
	_eco("voz", "speak", [" ".join(parts), _get_host_name().to_upper(), "normal"])


func _speak_and_wait(text: String, mood: String = "normal") -> void:
	_eco("voz", "speak", [text, _get_host_name().to_upper(), mood])
	if narrator.muted:
		await get_tree().create_timer(1.1).timeout
		return
	await narrator.speech_finished


# =============================================================================
# GERENCIADOR DE TEMPORADA (4 MINIGAMES EM DINHEIRO)
# =============================================================================
func _start_season(skip_intro: bool) -> void:
	_session_token += 1
	var tok := _session_token
	_locker_dragging = false
	season_mode = true
	current_minigame = 1
	_save_settings()
	_reset_match()
	historico.iniciar("temporada")
	_eco("stage", "clear_follow_spotlight", [])
	chars.exit_locker_preview()
	_eco("chars", "reset_all_to_vip", [])
	_sync_mp_seat_visibility()
	_sync_all_vip_plaques(-1)
	title_screen.visible = false
	if lobby_root != null:
		lobby_root.visible = false
	if mp_room_root != null:
		mp_room_root.visible = false
	lobby_panel.visible = false
	game_hud.visible = false
	_close_modal()
	intro_skipped = false
	_broadcast_mp_state()

	if not skip_intro:
		await _run_auditorium_opening(tok)
		if tok != _session_token:
			return

	await _launch_minigame(1, tok)


func _start_single_minigame(mg_num: int) -> void:
	_session_token += 1
	var tok := _session_token
	_locker_dragging = false
	season_mode = false
	current_minigame = clampi(mg_num, 1, GameConfig.MINIGAMES.size())
	_save_settings()
	_reset_match()
	historico.iniciar({1: "milhao", 2: "x1"}.get(current_minigame, "outro"))
	# Em modo avulso para o Duelo X1 (Minigame 2), dá R$ 150.000 iniciais para valer pontos no cofre!
	if current_minigame == 2:
		for p in players:
			p["balance"] = 150000
	_eco("stage", "clear_follow_spotlight", [])
	chars.exit_locker_preview()
	_eco("chars", "reset_all_to_vip", [])
	_sync_mp_seat_visibility()
	_sync_all_vip_plaques(-1)
	title_screen.visible = false
	if lobby_root != null:
		lobby_root.visible = false
	if mp_room_root != null:
		mp_room_root.visible = false
	lobby_panel.visible = false
	game_hud.visible = false
	_close_modal()
	_broadcast_mp_state()
	await _launch_minigame(current_minigame, tok)


func _launch_minigame(mg_num: int, tok: int) -> void:
	if tok != _session_token:
		return
	current_minigame = clampi(mg_num, 1, GameConfig.MINIGAMES.size())
	var mg_info: Dictionary = GameConfig.MINIGAMES[current_minigame - 1]
	lbl_season_badge.text = "%d de %d  •  %s" % [current_minigame, GameConfig.MINIGAMES.size(), str(mg_info["name"])]
	await _show_minigame_splash(mg_info, tok)
	if tok != _session_token:
		return

	match current_minigame:
		1:
			await _start_player_turn(0, tok)
		2:
			await _start_x1_minigame(tok)


func _show_minigame_splash(mg_info: Dictionary, tok: int) -> void:
	phase = "splash"
	game_hud.visible = false
	_eco("chars", "reset_all_to_vip", [])
	var idx: int = int(mg_info["index"])
	var accent: Color = mg_info["accent"]
	_eco("stage", "set_mood", ["intro" if idx == 1 else "duel_x1"])
	_eco("voz", "set_bgm_mood", ["studio"])
	_eco("voz", "play_sfx", ["minigame_fanfare"])
	_eco("stage", "trigger_audience_cheer", [3.2])
	_eco("cam", "set_preset", ["wide"])
	_eco("led", "show_minigame_banner", [idx, mg_info["name"], mg_info["subtitle"], accent])
	_eco("chars", "trigger_host_gesture", ["two_hand_wave", 2.8])
	_eco("chars", "trigger_all_vip_reaction", [-1, "cheering", 2.8])

	_clear_modal()
	_place_modal("baixo")
	_add_modal_title("Rodada %d de %d" % [idx, GameConfig.MINIGAMES.size()], accent, 14)
	_add_modal_title(str(mg_info["name"]).to_upper(), Color("#fef08a"), 28)
	_add_modal_title(str(mg_info["subtitle"]), Color.WHITE, 16)

	var go_btn := Button.new()
	go_btn.text = "Começar (Espaço)"
	go_btn.custom_minimum_size = Vector2(0, 48)
	_style_button(go_btn, UiKit.GOLD, UiKit.GOLD, UiKit.GOLD, Color.WHITE, 16)
	go_btn.pressed.connect(_trigger_manual_advance)
	modal_box.add_child(go_btn)
	_show_modal_animated()

	var line := ""
	if idx == 1:
		line = "{hype}Primeiro desafio da noite! {300}São %s perguntas entre você e um milhão de reais! {400}{ironia}Começa fácil... {450}{suspense}mas termina de um jeito que eu não desejo nem pro meu cunhado!" % ("dezesseis" if GameConfig.programa_completo() else "sete")
	else:
		line = "Segura a rivalidade! Começa agora o segundo e decisivo minigame: Duelo X1 Mata-Mata! Cada um vai escolher um adversário e tirar um X1 com dez perguntas para cada um! Atenção: quem perder o duelo, zera o cofre!"
	_eco("voz", "speak", [line, _get_host_name().to_upper(), "hype"])

	await _wait_manual_advance("Começar a %dª parte" % idx)
	_close_modal()
	if tok != _session_token:
		return


func _show_season_scoreboard(next_mg: int, tok: int) -> void:
	if tok != _session_token:
		return
	phase = "scoreboard"
	game_hud.visible = false
	_eco("chars", "reset_all_to_vip", [])
	_eco("stage", "set_mood", ["intro"])
	_eco("voz", "set_bgm_mood", ["studio"])
	_eco("voz", "play_sfx", ["applause"])
	_eco("cam", "set_preset", ["vip_gallery"])

	var ranked: Array = []
	for i in range(players.size()):
		if _is_slot_playing(i):
			ranked.append(players[i])
	if ranked.is_empty():
		ranked = players.duplicate()
	ranked.sort_custom(func(a, b): return int(a["balance"]) > int(b["balance"]))
	var leader: Dictionary = ranked[0]
	_eco("led", "show_title", ["PLACAR DA TEMPORADA", "LÍDER: %s COM %s!" % [leader["name"], GameConfig.format_money(int(leader["balance"]))], Color("#facc15")])

	_clear_modal()
	_place_modal("lado")
	_add_modal_title("Placar parcial", Color("#facc15"), 14)
	_add_modal_title("Líder atual: %s (%s)" % [leader["name"], GameConfig.format_money(int(leader["balance"]))], Color.WHITE, 22)

	_add_rank_rows(ranked, false)

	var next_info: Dictionary = GameConfig.MINIGAMES[next_mg - 1]
	var next_btn := Button.new()
	next_btn.text = "Próximo: %s (Espaço)" % str(next_info["name"])
	next_btn.custom_minimum_size = Vector2(0, 48)
	_style_button(next_btn, Color("#21c25e"), Color("#34d399"), Color("#86efac"), Color("#022c22"), 15)
	next_btn.pressed.connect(_trigger_manual_advance)
	modal_box.add_child(next_btn)
	_show_modal_animated()

	_eco("voz", "speak", ["Fim do minigame! No placar geral, quem lidera com a coroa é %s, somando %s no cofre! Mas nada está decidido, porque vem aí o minigame %s!" % [
		leader["name"], GameConfig.format_money(int(leader["balance"])), next_info["name"]
	], _get_host_name().to_upper(), "hype"])

	await _wait_manual_advance("Ir para a %dª parte" % next_mg)
	_close_modal()
	if tok != _session_token:
		return
	await _launch_minigame(next_mg, tok)


func _run_auditorium_opening(tok: int) -> void:
	phase = "intro"
	btn_skip_intro_live.visible = true
	_eco("stage", "set_mood", ["intro"])
	_eco("voz", "set_bgm_mood", ["studio"])
	_eco("voz", "play_sfx", ["fanfare"])
	_eco("stage", "trigger_audience_cheer", [3.0])
	_eco("led", "show_title", ["SHOW DO BUIU", "AO VIVO COM OS 7 AMIGOS!", Color("#21c25e")])
	_eco("cam", "set_preset", ["host_intro"])
	_eco("chars", "move_host_to", [stage.host_intro_pos, 0.0])
	_eco("chars", "trigger_host_gesture", ["two_hand_wave", 2.8])
	_eco("chars", "trigger_all_vip_reaction", [-1, "clapping", 3.0])

	await _speak_and_wait(HostLines.sortear("abertura", HostLines.ABERTURA), "abertura")
	if tok != _session_token or intro_skipped or phase != "intro":
		btn_skip_intro_live.visible = false
		_eco("stage", "clear_follow_spotlight", [])
		return

	_eco("chars", "trigger_host_gesture", ["formal_bow", 2.2])
	await _speak_and_wait("{hype}Agora me ajuda a receber essa turma! {250}{ironia}Uns vieram pelo dinheiro... {350}outros pela fama!", "hype")
	if tok != _session_token or intro_skipped or phase != "intro":
		btn_skip_intro_live.visible = false
		_eco("stage", "clear_follow_spotlight", [])
		return

	for i in range(players.size()):
		if tok != _session_token or intro_skipped or phase != "intro":
			break
		if not _is_slot_playing(i):
			continue
		var p: Dictionary = players[i]
		var chair: Dictionary = stage.vip_chairs[i]
		var bio: String = _get_player_bio(p)
		_sync_all_vip_plaques(i)
		_eco("stage", "set_follow_spotlight_point", [chair["seat_anchor"] + Vector3(0.0, 0.8, 0.0)])
		_eco("chars", "face_host_toward", [chair["seat_anchor"]])
		_eco("chars", "trigger_host_gesture", ["pointing_forward", 2.4])
		_eco("chars", "trigger_contestant_reaction", [i, "two_hand_wave", 3.0])
		_eco("cam", "set_preset", ["vip_chair", {"seat_pos": chair["seat_anchor"]}])
		_eco("led", "show_spotlight", [p["name"], i + 1, GameConfig.format_money(int(p["balance"])), p["color"], bio])
		_eco("voz", "play_sfx", ["applause"])
		var intro_line := "{hype}Na cadeira número %d... {350}{grito}%s! {300}{normal}%s" % [i + 1, p["name"], bio] if not bio.is_empty() else "{hype}Na cadeira número %d... {350}{grito}%s!" % [i + 1, p["name"]]
		await _speak_and_wait(intro_line, "hype")

	_eco("stage", "clear_follow_spotlight", [])
	btn_skip_intro_live.visible = false
	_sync_all_vip_plaques(-1)


# =============================================================================
# SORTEIO DE PERGUNTAS COM PROGRESSÃO REAL DE DIFICULDADE E CATEGORIA
# =============================================================================
func _draw_question(diff: String, category_filter: String = "") -> Dictionary:
	var pool: Array = []
	for q in questions:
		if used_q_ids.has(int(q["id"])):
			continue
		if not category_filter.is_empty() and q["category"] != category_filter:
			continue
		if not diff.is_empty() and q["difficulty"] != diff:
			continue
		pool.append(q)

	# Fallback 1: mesma categoria em qualquer dificuldade não usada
	if pool.is_empty() and not category_filter.is_empty():
		for q in questions:
			if not used_q_ids.has(int(q["id"])) and q["category"] == category_filter:
				pool.append(q)

	# Fallback 2: mesma dificuldade em qualquer categoria não usada
	if pool.is_empty() and not diff.is_empty():
		for q in questions:
			if not used_q_ids.has(int(q["id"])) and q["difficulty"] == diff:
				pool.append(q)

	# Fallback 3: qualquer pergunta não usada
	if pool.is_empty():
		for q in questions:
			if not used_q_ids.has(int(q["id"])):
				pool.append(q)

	if pool.is_empty():
		used_q_ids.clear()
		pool = questions

	var picked: Dictionary = _sortear_variado(pool, 1)[0]
	_marcar_usada(picked["id"])
	return _with_shuffled_options(picked)


## Sorteia primeiro a categoria e depois a pergunta: uma categoria grande não toma conta do programa.
func _sortear_variado(pool: Array, quantas: int) -> Array:
	var por_cat := {}
	for q in pool:
		if not por_cat.has(q["category"]):
			por_cat[q["category"]] = []
		por_cat[q["category"]].append(q)
	var cats: Array = por_cat.keys()
	cats.shuffle()
	# evita a mesma categoria duas vezes seguidas quando há escolha
	if cats.size() > 1 and cats[0] == _ultima_categoria:
		cats.append(cats.pop_front())
	var out: Array = []
	var k := 0
	while out.size() < mini(quantas, pool.size()):
		var grupo: Array = por_cat[cats[k % cats.size()]]
		k += 1
		if grupo.is_empty():
			continue
		out.append(grupo.pop_at(randi() % grupo.size()))
	if quantas == 1:
		_ultima_categoria = str(out[0]["category"])
	return out


var _ultima_categoria := ""
const USADAS_PATH := "user://perguntas_usadas.json"


## O que já saiu fica anotado neste PC, para não repetir de uma partida para a outra.
func _marcar_usada(id: Variant) -> void:
	if not (id is int or id is float):
		return # pergunta escrita na hora
	used_q_ids[int(id)] = true
	_usadas_sujo = true
	_salvar_usadas.call_deferred()


var _usadas_sujo := false


func _salvar_usadas() -> void:
	if not _usadas_sujo:
		return
	_usadas_sujo = false
	var f := FileAccess.open(USADAS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(used_q_ids.keys()))


func _carregar_usadas() -> void:
	used_q_ids.clear()
	if not FileAccess.file_exists(USADAS_PATH):
		return
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(USADAS_PATH))
	if v is Array:
		for id in v:
			if id is float:
				used_q_ids[int(id)] = true
	# Nível quase esgotado volta inteiro para o sorteio
	for d in ["Fácil", "Média", "Difícil", "Milhão"]:
		var ids: Array = []
		var livres := 0
		for q in questions:
			if q["difficulty"] == d:
				ids.append(int(q["id"]))
				livres += 0 if used_q_ids.has(int(q["id"])) else 1
		if livres < mini(40, ids.size() / 3):
			for id in ids:
				used_q_ids.erase(id)


## Devolve uma cópia da pergunta com as alternativas embaralhadas e o gabarito corrigido.
## O banco tem a resposta concentrada em B (68% no nível Milhão), o que dava para decorar.
func _with_shuffled_options(q: Dictionary) -> Dictionary:
	var out: Dictionary = q.duplicate(true)
	var src: Array = q["options"]
	var order: Array = range(src.size())
	order.shuffle()
	var opts: Array = []
	for i in order:
		opts.append(src[i])
	out["options"] = opts
	out["answer"] = order.find(int(q["answer"]))
	return out


func _get_random_categories(count: int = 4) -> Array[String]:
	var cat_map := {}
	for q in questions:
		cat_map[str(q["category"])] = true
	var cats: Array[String] = []
	for k in cat_map.keys():
		cats.append(str(k))
	cats.shuffle()
	return cats.slice(0, min(count, cats.size()))


func _get_all_categories() -> Array[String]:
	var cat_map := {}
	for q in questions:
		cat_map[str(q["category"])] = true
	var cats: Array[String] = []
	for k in cat_map.keys():
		cats.append(str(k))
	cats.sort()
	return cats


func _draw_question_candidates(diff: String, count: int = 4, category_filter: String = "") -> Array:
	var pool: Array = []
	for q in questions:
		if used_q_ids.has(int(q["id"])):
			continue
		if not category_filter.is_empty() and category_filter != "Todas" and str(q["category"]) != category_filter:
			continue
		if not diff.is_empty() and str(q["difficulty"]) != diff:
			continue
		pool.append(q)
	if pool.size() < count and not category_filter.is_empty() and category_filter != "Todas":
		for q in questions:
			if not used_q_ids.has(int(q["id"])) and str(q["category"]) == category_filter and not pool.has(q):
				pool.append(q)
	if pool.size() < count and not diff.is_empty():
		for q in questions:
			if not used_q_ids.has(int(q["id"])) and str(q["difficulty"]) == diff and not pool.has(q):
				pool.append(q)
	if pool.is_empty():
		pool = questions.duplicate()
	var out: Array = []
	for q in _sortear_variado(pool, count):
		out.append(_with_shuffled_options(q))
	return out


func _open_host_question_picker_modal(diff_tier: String, target_name: String, prize_label: String, tok: int, custom_mode: bool = false) -> void:
	if tok != _session_token:
		return
	if mp_enabled and _mp_online(host_player_idx) and host_player_idx != _slot_local():
		_mp_escolha_no_celular(diff_tier, target_name, prize_label)
		return
	var host_name := _get_host_name()
	_clear_modal()
	_add_modal_title("PAINEL DO APRESENTADOR (%s)" % host_name.to_upper(), Color("#facc15"), 14)
	_add_modal_title("Escolha a pergunta para %s • %s (dificuldade: %s)" % [target_name, prize_label, diff_tier], Color.WHITE, 18)

	if custom_mode:
		_add_modal_title("ESCREVA SUA PRÓPRIA PERGUNTA PARA TROLLAR OU DESAFIAR!", Color("#86efac"), 13)
		var q_edit := LineEdit.new()
		q_edit.placeholder_text = "Digite o enunciado da pergunta..."
		modal_box.add_child(q_edit)

		var opt_edits: Array[LineEdit] = []
		for i in range(4):
			var oe := LineEdit.new()
			oe.placeholder_text = "Alternativa %d..." % (i + 1)
			modal_box.add_child(oe)
			opt_edits.append(oe)

		var ans_row := HBoxContainer.new()
		ans_row.alignment = BoxContainer.ALIGNMENT_CENTER
		ans_row.add_theme_constant_override("separation", 8)
		modal_box.add_child(ans_row)

		var albl := Label.new()
		albl.text = "Resposta correta:"
		albl.add_theme_color_override("font_color", Color("#fef08a"))
		ans_row.add_child(albl)

		var ans_opt := OptionButton.new()
		for i in range(4):
			ans_opt.add_item("Opção %d" % (i + 1))
		ans_row.add_child(ans_opt)

		var err_lbl := Label.new()
		err_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		err_lbl.add_theme_color_override("font_color", Color("#f87171"))
		err_lbl.visible = false
		modal_box.add_child(err_lbl)

		var act_row := HBoxContainer.new()
		act_row.alignment = BoxContainer.ALIGNMENT_CENTER
		act_row.add_theme_constant_override("separation", 10)
		modal_box.add_child(act_row)

		var btn_back := Button.new()
		btn_back.text = "← Voltar às 4 Sugestões"
		_style_button(btn_back, Color("#1e293b"), Color("#334155"), Color("#94a3b8"), Color.WHITE, 13)
		btn_back.pressed.connect(func(): _open_host_question_picker_modal(diff_tier, target_name, prize_label, tok, false))
		act_row.add_child(btn_back)

		var btn_send := Button.new()
		btn_send.text = "LANÇAR PERGUNTA NO AR!"
		_style_button(btn_send, Color("#16a34a"), Color("#22c55e"), Color("#86efac"), Color.WHITE, 14)
		btn_send.pressed.connect(func():
			var qt := q_edit.text.strip_edges()
			var opts: Array = []
			for oe in opt_edits:
				opts.append(oe.text.strip_edges())
			if qt.is_empty() or opts.has(""):
				err_lbl.text = "Preencha a pergunta e todas as 4 alternativas!"
				err_lbl.visible = true
				return
			var custom_q := {
				"id": "custom_%d" % Time.get_ticks_msec(),
				"category": "Pergunta do %s" % host_name,
				"difficulty": diff_tier,
				"question": qt,
				"options": opts,
				"answer": ans_opt.selected,
				"explanation": "Pergunta especial escolhida ao vivo por %s!" % host_name,
			}
			_close_modal()
			host_question_picked.emit(custom_q)
		)
		act_row.add_child(btn_send)
		_show_modal_animated()
		return

	# Barra de filtro por categoria + spoiler
	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 8)
	modal_box.add_child(filter_row)

	var flbl := Label.new()
	flbl.text = "Categoria:"
	flbl.add_theme_font_size_override("font_size", 12)
	flbl.add_theme_color_override("font_color", Color("#93c5fd"))
	filter_row.add_child(flbl)

	var cat_opt := OptionButton.new()
	cat_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var all_cats: Array[String] = ["Todas"]
	all_cats.append_array(_get_all_categories())
	for ci in range(all_cats.size()):
		cat_opt.add_item(all_cats[ci])
		if all_cats[ci] == _host_picker_cat:
			cat_opt.selected = ci
	cat_opt.item_selected.connect(func(ci: int):
		_host_picker_cat = all_cats[ci]
		_eco("voz", "play_sfx", ["ui_click"])
		_open_host_question_picker_modal(diff_tier, target_name, prize_label, tok, false)
	)
	filter_row.add_child(cat_opt)

	var btn_sp := Button.new()
	btn_sp.text = "Gabarito: ON" if _host_picker_spoiler else "Gabarito: Oculto"
	_style_button(btn_sp, Color("#78350f") if _host_picker_spoiler else Color("#0f172a"), Color("#1e293b"), Color("#facc15") if _host_picker_spoiler else Color("#475569"), Color.WHITE, 12)
	btn_sp.pressed.connect(func():
		_host_picker_spoiler = not _host_picker_spoiler
		_eco("voz", "play_sfx", ["ui_click"])
		_open_host_question_picker_modal(diff_tier, target_name, prize_label, tok, false)
	)
	filter_row.add_child(btn_sp)

	var candidates: Array = _draw_question_candidates(diff_tier, 4, _host_picker_cat)
	mp_host_cands = candidates
	mp_host_shuffle_cb = func(): _open_host_question_picker_modal(diff_tier, target_name, prize_label, tok, false)
	_send_mp_host_candidates(diff_tier, target_name, prize_label, candidates)
	_gravar_candidatas(candidates)
	for cand in candidates:
		var qdict: Dictionary = cand
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.10, 0.18, 0.94), Color("#2563eb"), 10, 1))
		modal_box.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 2)
		row.add_child(info)

		var meta_l := Label.new()
		meta_l.text = "%s  •  Dificuldade: %s" % [str(qdict["category"]).to_upper(), str(qdict["difficulty"])]
		meta_l.add_theme_font_size_override("font_size", 11)
		meta_l.add_theme_color_override("font_color", GameConfig.get_difficulty_color(str(qdict["difficulty"])))
		info.add_child(meta_l)

		var q_l := Label.new()
		q_l.text = str(qdict["question"])
		q_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		q_l.add_theme_font_size_override("font_size", 13)
		q_l.add_theme_color_override("font_color", Color.WHITE)
		info.add_child(q_l)

		if _host_picker_spoiler:
			var ans_i: int = int(qdict["answer"])
			var sp_l := Label.new()
			sp_l.text = "Resposta: %d) %s" % [ans_i + 1, str(qdict["options"][ans_i])]
			sp_l.add_theme_font_size_override("font_size", 11)
			sp_l.add_theme_color_override("font_color", Color("#4ade80"))
			info.add_child(sp_l)

		var pick_btn := Button.new()
		pick_btn.text = "Perguntar"
		pick_btn.custom_minimum_size = Vector2(118, 42)
		_style_button(pick_btn, Color("#059669"), Color("#10b981"), Color("#86efac"), Color.WHITE, 13)
		pick_btn.pressed.connect(func():
			_marcar_usada(qdict["id"])
			_eco("voz", "play_sfx", ["select"])
			_close_modal()
			host_question_picked.emit(qdict)
		)
		row.add_child(pick_btn)

	var bot_row := HBoxContainer.new()
	bot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_row.add_theme_constant_override("separation", 8)
	modal_box.add_child(bot_row)

	var btn_reroll := Button.new()
	btn_reroll.text = "Sortear Outras 4"
	_style_button(btn_reroll, Color("#132b4a"), Color("#1e4473"), Color("#38bdf8"), Color("#e0f2fe"), 12)
	btn_reroll.pressed.connect(func():
		_eco("voz", "play_sfx", ["ui_click"])
		_open_host_question_picker_modal(diff_tier, target_name, prize_label, tok, false)
	)
	bot_row.add_child(btn_reroll)

	var btn_custom := Button.new()
	btn_custom.text = "Criar Pergunta Própria"
	_style_button(btn_custom, Color("#241242"), Color("#3b1d6b"), Color("#c084fc"), Color("#f3e8ff"), 12)
	btn_custom.pressed.connect(func():
		_eco("voz", "play_sfx", ["ui_click"])
		_open_host_question_picker_modal(diff_tier, target_name, prize_label, tok, true)
	)
	bot_row.add_child(btn_custom)

	var btn_rand := Button.new()
	btn_rand.text = "Aleatória"
	_style_button(btn_rand, Color("#1e293b"), Color("#334155"), Color("#94a3b8"), Color.WHITE, 12)
	btn_rand.pressed.connect(func():
		var rq := _draw_question(diff_tier, "" if _host_picker_cat == "Todas" else _host_picker_cat)
		_eco("voz", "play_sfx", ["select"])
		_close_modal()
		host_question_picked.emit(rq)
	)
	bot_row.add_child(btn_rand)

	_show_modal_animated()


func _await_host_picked_question(diff_tier: String, target_name: String, prize_label: String, tok: int) -> Dictionary:
	phase = "host_pick"
	game_hud.visible = false
	_eco("cam", "set_preset", ["host_close"])
	_eco("chars", "trigger_host_gesture", ["pointing_forward", 1.8])
	_open_host_question_picker_modal(diff_tier, target_name, prize_label, tok, false)
	var picked: Dictionary = await host_question_picked
	_marcar_usada(picked.get("id"))
	mp_host_cands.clear()
	if mp_enabled and _has_connected_client(host_player_idx):
		jackbox.send_private_state(str(mp_slots[host_player_idx]["client_id"]), {"kind": "clear"})
	return picked


# =============================================================================
# MINIGAME 1: SHOW DO BUIU (ESCADA PROGRESSIVA ATÉ R$ 1.000.000)
# =============================================================================
func _start_player_turn(p_idx: int, tok: int = -1) -> void:
	if tok == -1:
		tok = _session_token
	if tok != _session_token:
		return
	while p_idx < players.size() and not _is_slot_playing(p_idx):
		p_idx += 1
	if p_idx >= players.size():
		if season_mode:
			await _show_season_scoreboard(2, tok)
		else:
			await _show_final_podium()
		return

	active_idx = p_idx
	ladder_idx = 0
	selected_opt = -1
	eliminated_opts.clear()
	univ_votes.clear()

	var p: Dictionary = players[p_idx]
	var chair: Dictionary = stage.vip_chairs[p_idx]
	phase = "walking_in"
	mp_reveal_answer = -1
	mp_status_banner = "%s está indo para a Cadeira Quente!" % p["name"]
	_broadcast_mp_state()
	game_hud.visible = false
	_sync_all_vip_plaques(p_idx)
	_eco("stage", "set_mood", ["intro"])
	_eco("voz", "set_bgm_mood", ["studio"])
	_eco("voz", "play_sfx", ["walk"])
	_eco("stage", "trigger_audience_cheer", [2.8])
	_eco("led", "show_title", ["VEM PRO PALCO, %s!" % p["name"], "CADEIRA QUENTE • SHOW DO BUIU", Color("#21c25e")])

	_eco("chars", "face_host_toward", [chair["seat_anchor"]])
	_eco("chars", "trigger_host_gesture", ["pointing_forward", 2.4])
	_eco("chars", "trigger_all_vip_reaction", [p_idx, "clapping", 3.2])
	_eco("cam", "set_preset", ["vip_chair", {"seat_pos": chair["seat_anchor"]}])
	_eco("stage", "set_follow_spotlight_node", [chars.contestants[p_idx]["container"]])

	var is_mot: bool = GameConfig.is_motorized_avatar(str(p.get("avatar_id", "")))
	var call_line := HostLines.sortear("motor", HostLines.CHAMADA_MOTOR) % p["name"] if is_mot else HostLines.sortear("chamada", HostLines.CHAMADA) % p["name"]
	_eco("voz", "speak", [call_line, _get_host_name().to_upper(), "hype"])
	_adiantar_pergunta(p_idx, 0)

	await get_tree().create_timer(0.55).timeout
	if tok != _session_token or phase != "walking_in":
		return
	_eco("cam", "set_preset", ["walk_track", {"actor_node": chars.contestants[p_idx]["container"]}])
	_eco("chars", "walk_contestant_to_hot_seat", [p_idx])
	await chars.walk_completed
	if tok != _session_token or phase != "walking_in":
		return

	_eco("stage", "clear_follow_spotlight", [])
	_eco("cam", "set_preset", ["duel"])
	_eco("chars", "trigger_host_gesture", ["clapping", 1.8])
	await _present_current_question(tok)


func _present_current_question(tok: int = -1) -> void:
	if tok == -1:
		tok = _session_token
	if tok != _session_token:
		return
	timer_active = false
	var p: Dictionary = players[active_idx]
	var step: Dictionary = GameConfig.PRIZE_LADDER[ladder_idx]
	if host_picks_questions:
		current_q = await _await_host_picked_question(step["difficulty"], str(p["name"]), str(step["label"]), tok)
		if tok != _session_token or current_q.is_empty():
			return
	elif _adiantada.get("chave", "") == _chave_pergunta(active_idx, ladder_idx):
		current_q = _adiantada["q"]
	else:
		current_q = _draw_question(step["difficulty"])
	selected_opt = -1
	eliminated_opts.clear()
	univ_votes.clear()
	mp_reveal_answer = -1
	mp_status_banner = ""
	phase = "question"
	_broadcast_mp_state()

	ladder_panel_wrap.visible = true
	stakes_footer_row.visible = true
	explanation_banner.visible = false
	var is_mil := bool(step["is_million"])
	_eco("stage", "set_mood", ["million" if is_mil else ("tension" if GameConfig.degrau_tenso(step) else "studio")])
	_eco("voz", "set_bgm_mood", ["million" if is_mil else ("tension" if GameConfig.degrau_tenso(step) else "studio")])
	_focus_answer_closeup_on(active_idx)
	_eco("led", "show_question", [
		p["name"],
		current_q["category"],
		step["label"],
		current_q["question"],
		GameConfig.format_money(int(step["hit"])),
		GameConfig.format_money(int(step["stop"])),
		GameConfig.format_money(int(step["err"])),
		Color("#facc15") if is_mil else GameConfig.get_difficulty_color(step["difficulty"]),
		ladder_idx,
		step["difficulty"]
	])

	_render_question_hud()
	game_hud.visible = true

	if timer_enabled:
		timer_left = 35.0
		timer_active = true
		lbl_timer.visible = true
		lbl_timer.add_theme_color_override("font_color", Color("#38bdf8"))
	else:
		lbl_timer.visible = false

	_eco("chars", "trigger_host_gesture", ["pointing_forward", 2.0])
	_eco("chars", "trigger_contestant_reaction", [active_idx, "pensar", 9.0])
	var tenso := GameConfig.degrau_tenso(step)
	var fala: String = _adiantada["fala"] if _adiantada.get("chave", "") == _chave_pergunta(active_idx, ladder_idx) else _fala_da_pergunta(step, p, current_q)
	_adiantada = {}
	_eco("voz", "speak", [fala, _get_host_name().to_upper(), "tension" if tenso else "hype"])
	_preparar_falas_de_resultado()
	if ladder_idx + 1 < GameConfig.PRIZE_LADDER.size():
		_adiantar_pergunta(active_idx, ladder_idx + 1)
	if is_mil:
		_cronometro_do_milhao(tok)

	if bool(p["is_bot"]):
		await get_tree().create_timer(2.0 if narrator.muted else 4.5).timeout
		if tok == _session_token and phase == "question":
			var avail: Array[int] = []
			for i in range(4):
				if not eliminated_opts.has(i):
					avail.append(i)
			var ans: int = int(current_q["answer"])
			var acc := 0.82 if step["difficulty"] == "Fácil" else (0.70 if step["difficulty"] == "Média" else (0.55 if step["difficulty"] == "Difícil" else 0.42))
			var pick: int = ans if randf() < acc else avail[randi() % avail.size()]
			_resolve_answer(pick)


func _render_question_hud() -> void:
	var p: Dictionary = players[active_idx]
	var step: Dictionary = GameConfig.PRIZE_LADDER[ladder_idx]
	var diff_str: String = str(step["difficulty"])
	_sync_tv_lapel_badge(active_idx)

	for c in ladder_vbox.get_children():
		ladder_vbox.remove_child(c)
		c.queue_free()
	ladder_panel_wrap.set_deferred("size", Vector2(ladder_panel_wrap.size.x, 0))
	var compacta := GameConfig.PRIZE_LADDER.size() > 8
	ladder_vbox.add_theme_constant_override("separation", 0 if compacta else 4)
	for i in range(GameConfig.PRIZE_LADDER.size() - 1, -1, -1):
		var rung: Dictionary = GameConfig.PRIZE_LADDER[i]
		var cur := i == ladder_idx
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", UiKit.box(UiKit.GOLD if cur else Color(1, 1, 1, 0.0), 7 if compacta else 9, Color.TRANSPARENT, 0, Vector2(10, 1) if compacta else Vector2(12, 7)))
		ladder_vbox.add_child(box)
		var hb := HBoxContainer.new()
		box.add_child(hb)
		var tcol := UiKit.INK if cur else (UiKit.GREEN if i < ladder_idx else (UiKit.GOLD if bool(rung["is_million"]) else UiKit.MUTED))
		var nl := UiKit.label(hb, str(i + 1), 12 if compacta else 14, Color(tcol, 0.7), 700)
		nl.custom_minimum_size.x = 24
		UiKit.label(hb, GameConfig.format_money(int(rung["hit"])), (14 if compacta else 16) + (1 if cur else 0), tcol, 800 if (cur or bool(rung["is_million"])) else 600)

	lbl_active_player.text = "No cofre: %s" % [
		GameConfig.format_money(int(p["balance"])),
	]
	lbl_diff_badge.text = "Dificuldade: %s" % diff_str
	lbl_diff_badge.add_theme_color_override("font_color", GameConfig.get_difficulty_color(diff_str))
	lbl_q_meta.text = "%s  •  %d/%d" % [current_q["category"], int(step["step"]), GameConfig.PRIZE_LADDER.size()]
	lbl_question.text = str(current_q["question"])

	lbl_val_hit.text = GameConfig.format_tv_stake(int(step["hit"]))
	lbl_val_stop.text = GameConfig.format_tv_stake(int(step["stop"]))
	lbl_val_err.text = GameConfig.format_tv_stake(int(step["err"]))

	if not univ_votes.is_empty():
		var parts: Array[String] = []
		for v in univ_votes:
			var fp: Dictionary = players[int(v["player_idx"])]
			parts.append("%s: %d" % [fp["name"], int(v["opt_idx"]) + 1])
		lbl_univ_banner.text = "Universitários (+%s): %s" % [
			GameConfig.format_money(GameConfig.get_universitarios_bonus(step)),
			"  |  ".join(parts),
		]
		univ_banner.visible = true
	else:
		univ_banner.visible = false

	var opts: Array = current_q["options"]
	for i in range(4):
		var b := opt_buttons[i]
		b.text = str(opts[i])
		var is_elim := eliminated_opts.has(i)
		b.disabled = is_elim
		if i < opt_num_labels.size():
			opt_num_labels[i].add_theme_color_override("font_color", Color(1, 1, 1, 0.18) if is_elim else (UiKit.INK if i == selected_opt else UiKit.GOLD))
		if is_elim:
			_style_tv_option_button(b, Color(0.06, 0.08, 0.14, 0.3), Color(0.06, 0.08, 0.14, 0.3), Color(0.25, 0.3, 0.35, 0.25), Color(0.5, 0.55, 0.6, 0.4))
		elif i == selected_opt:
			_style_tv_option_button(b, Color("#b45309"), Color("#d97706"), Color("#facc15"), Color("#fef08a"))
		else:
			_style_tv_option_button(b, Color("#2563eb"), Color("#3b82f6"), Color("#93c5fd"), Color.WHITE)

	var is_mil := bool(step["is_million"])
	btn_univ.disabled = bool(p["used_univ"]) or is_mil
	btn_cards.disabled = bool(p["used_cards"]) or is_mil
	btn_placas.disabled = bool(p.get("used_placas", false)) or is_mil
	btn_skip.disabled = int(p["skips_left"]) <= 0 or is_mil
	btn_skip.text = "Pular (%d)" % int(p["skips_left"])
	btn_stop.disabled = int(step["stop"]) <= 0
	btn_stop.text = "Parar"


func _on_option_clicked(opt_idx: int) -> void:
	if convidado.ativo:
		convidado.responder(opt_idx)
		return
	if phase == "heist_question":
		_on_heist_option_clicked(opt_idx)
		return
	if phase == "x1_question":
		_on_x1_option_clicked(opt_idx)
		return
	if phase != "question":
		return
	phase = "confirm"
	selected_opt = opt_idx
	_eco("voz", "play_sfx", ["select"])
	_eco("voz", "play_sfx", ["suspense"])
	_eco("voz", "set_bgm_mood", ["tension"])
	_eco("stage", "set_mood", ["tension"])
	_focus_answer_closeup_on(active_idx)
	_render_question_hud()

	var letter: String = GameConfig.LETTERS[opt_idx]
	var choice_text: String = str(current_q["options"][opt_idx])
	var host_name := _get_host_name()

	var on_yes := func():
		_close_modal()
		await _suspense_before_reveal()
		if phase == "reveal":
			_resolve_answer(opt_idx)
	var on_no := func():
		_close_modal()
		selected_opt = -1
		phase = "question"
		var step: Dictionary = GameConfig.PRIZE_LADDER[ladder_idx]
		_eco("stage", "set_mood", ["million" if bool(step["is_million"]) else "studio"])
		_eco("voz", "set_bgm_mood", ["million" if bool(step["is_million"]) else "studio"])
		_focus_answer_closeup_on(active_idx)
		_render_question_hud()
		_broadcast_mp_state()

	_confirm_yes_cb = on_yes
	_confirm_no_cb = on_no
	_broadcast_mp_state()

	_clear_modal()
	_place_modal("rodape")
	_add_modal_title("%s: %s" % [letter, choice_text], Color.WHITE, 24)
	_add_modal_title("Posso perguntar? Você tem certeza?", Color("#cbd5e1"), 16)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	modal_box.add_child(row)

	var yes_btn := Button.new()
	yes_btn.text = "Sim, pode perguntar! (Enter)"
	_style_button(yes_btn, Color("#21c25e"), Color("#34d399"), Color("#86efac"), Color("#022c22"), 15)
	yes_btn.pressed.connect(on_yes)
	row.add_child(yes_btn)

	var no_btn := Button.new()
	no_btn.text = "Trocar resposta (Esc)"
	_style_button(no_btn, Color("#1e293b"), Color("#334155"), Color("#94a3b8"), Color.WHITE, 14)
	no_btn.pressed.connect(on_no)
	row.add_child(no_btn)

	_show_modal_animated()
	_eco("chars", "trigger_host_gesture", ["pointing_forward", 2.2])
	_eco("voz", "speak", [(_fala_certeza if not _fala_certeza.is_empty() else HostLines.sortear("certeza", HostLines.CERTEZA)) % [letter, choice_text], host_name.to_upper(), "suspense"])


## Pausa dramática: câmera fecha no rosto, a luz baixa e o tambor rufa.
## Com "apresentador revela", quem apresenta decide a hora de mostrar o resultado.
func _suspense_before_reveal() -> void:
	var tok := _session_token
	var certa := selected_opt == int(current_q["answer"])
	_gravar_cena("voz", "preparar", [_fala_certa if certa else _fala_errada, "acerto" if certa else "erro"])
	phase = "reveal"
	timer_active = false
	for b in opt_buttons:
		b.disabled = true
	# Ninguém relaxa até o resultado sair (a reação ao resultado encerra estas)
	_eco("chars", "trigger_contestant_reaction", [active_idx, "roer_unha", 60.0])
	_eco("chars", "trigger_all_vip_reaction", [active_idx, "tensao", 60.0])
	_eco("stage", "set_mood", ["tension"])
	_eco("cam", "punch_in", [])
	_broadcast_mp_state()
	if apresentador_revela and (not mp_enabled or _mp_online(host_player_idx)) and not bool(players[host_player_idx]["is_bot"]):
		_eco("voz", "play_sfx", ["suspense"])
		_eco("voz", "speak", [_fala_revelar, _get_host_name().to_upper(), "suspense"])
		await _wait_manual_advance("%s, revele a resposta" % _get_host_name())
		if tok != _session_token:
			return
	_eco("voz", "stop_speech", [])
	_eco("voz", "play_sfx", ["drumroll"])
	await get_tree().create_timer(2.55).timeout
	if tok != _session_token:
		phase = "title" if phase == "reveal" else phase


var _fala_certa: String = ""
var _fala_errada: String = ""


# Pergunta sorteada antes da hora, com a fala já gravando enquanto a atual está no ar
var _adiantada: Dictionary = {}


func _chave_pergunta(p_idx: int, degrau: int) -> String:
	return "%d|%d|%d|%d" % [_session_token, p_idx, degrau, GameConfig.PRIZE_LADDER.size()]


func _adiantar_pergunta(p_idx: int, degrau: int) -> void:
	if host_picks_questions or not narrator.backend_ready or narrator.muted:
		return
	var step: Dictionary = GameConfig.PRIZE_LADDER[degrau]
	var q := _draw_question(step["difficulty"])
	_adiantada = {"chave": _chave_pergunta(p_idx, degrau), "q": q, "fala": _fala_da_pergunta(step, players[p_idx], q)}
	narrator.preparar(_adiantada["fala"], "tension" if GameConfig.degrau_tenso(step) else "hype")


var _valendo: Dictionary = {}


## O apresentador ainda está escolhendo: grava as quatro opções para a escolhida sair na hora.
func _gravar_candidatas(cands: Array) -> void:
	for q in cands:
		if current_minigame == 2:
			narrator.preparar(_fala_do_x1(q), "tension" if x1_sudden_death else "normal")
		else:
			var step: Dictionary = GameConfig.PRIZE_LADDER[ladder_idx]
			narrator.preparar(_fala_da_pergunta(step, players[active_idx], q), "tension" if GameConfig.degrau_tenso(step) else "hype")


func _fala_do_x1(q: Dictionary, lado: int = -1) -> String:
	var l := lado if lado >= 0 else x1_active_slot
	var nome: String = players[x1_challenger_idx if l == 0 else x1_opponent_idx]["name"]
	var abre := ("{suspense}Morte súbita! {300}%s... {400}" % nome) if x1_sudden_death else ("{hype}Pergunta %d, {120}%s! {300}{pergunta}" % [int(x1_answered[l]) + 1, nome])
	return "%s %s" % [abre, q["question"]]


func _fala_resultado_x1(certo: bool) -> String:
	var pontos := [int(x1_scores[0]), int(x1_scores[1])]
	if certo:
		pontos[x1_active_slot] += 1
	var a: String = players[x1_challenger_idx]["name"]
	var b: String = players[x1_opponent_idx]["name"]
	if certo:
		return "{vitoria}Ponto de %s! {250}{acerto}%s %d, {120}%s %d!" % [a if x1_active_slot == 0 else b, a, pontos[0], b, pontos[1]]
	return "{erro}Errou! {250}A certa era %s. {250}{normal}%s %d, {120}%s %d." % [str(current_q["options"][int(current_q["answer"])]), a, pontos[0], b, pontos[1]]


func _preparar_x1() -> void:
	narrator.preparar(_fala_resultado_x1(true), "celebrate")
	narrator.preparar(_fala_resultado_x1(false), "normal")
	var outro := 1 - x1_active_slot
	var n := int(x1_answered[outro]) + 1
	if host_picks_questions or not narrator.backend_ready or narrator.muted or n > x1_questions_per_player:
		return
	var q := _draw_question(_get_x1_difficulty_for_q(n, false))
	_adiantada = {"chave": "x1|%d|%d|%d" % [_session_token, outro, n], "q": q}
	narrator.preparar(_fala_do_x1(q, outro), "normal")


func _fala_da_pergunta(step: Dictionary, p: Dictionary, q: Dictionary) -> String:
	var chave := "%s|%s" % [step["step"], p["name"]]
	if _valendo.get("chave", "") != chave:
		_valendo = {"chave": chave, "fala": HostLines.sortear("valendo" + str(step["difficulty"]), HostLines.VALENDO[step["difficulty"]]) % [GameConfig.format_money(int(step["hit"])), p["name"]]}
	var fala: String = _valendo["fala"]
	fala += " {400}{%s}%s" % ["tension" if GameConfig.degrau_tenso(step) else "pergunta", q["question"]]
	if bool(step["is_million"]):
		# Na pergunta do milhão o apresentador lê as alternativas
		for i in range(4):
			fala += " {350}Letra %s, {120}%s." % [GameConfig.LETTERS[i], str(q["options"][i])]
	return fala


var _fala_certeza: String = ""
var _fala_revelar: String = ""


## Sorteia e já manda gravar as duas reações, para a voz entrar na hora em que a resposta aparece.
func _preparar_falas_de_resultado() -> void:
	var p: Dictionary = players[active_idx]
	var step: Dictionary = GameConfig.PRIZE_LADDER[ladder_idx]
	var ans: int = int(current_q["answer"])
	var exp_txt: String = str(current_q.get("explanation", "")).strip_edges()
	if bool(step["is_million"]):
		_fala_certa = "{suspense}A resposta... {900}{sussurro}que vale um milhão de reais... {1200}{suspense}está... {1400}{grito}CERTA! {300}{vitoria}%s é o novo milionário do Show do Buiu! {250}{grito}Um milhão de reais!" % p["name"]
	else:
		_fala_certa = "%s {450}{normal}%s {350}{acerto}%s já tem %s!" % [HostLines.sortear("acerto", HostLines.ACERTO), exp_txt, p["name"], GameConfig.format_money(int(step["hit"]))]
	var cons: int = int(step["err"])
	var resto := "Mas %s ainda leva %s para o cofre." % [p["name"], GameConfig.format_money(cons)] if cons > 0 else ("Quinhentos mil reais... {500}que viraram poeira." if bool(step["is_million"]) else "%s sai de mãos abanando, mas o jogo ainda não acabou!" % p["name"])
	_fala_errada = "%s {500}{normal}A certa era letra %s, {150}%s. {400}%s" % [HostLines.sortear("erro", HostLines.ERRO), GameConfig.LETTERS[ans], str(current_q["options"][ans]), resto]
	narrator.preparar(_fala_certa, "acerto")
	narrator.preparar(_fala_errada, "erro")
	var f := HostLines.sortear("revelar", HostLines.REVELAR)
	_fala_revelar = f % p["name"] if f.contains("%s") else f
	narrator.preparar(_fala_revelar, "suspense")
	# "Letra B, França": grava as quatro para a confirmação sair na hora do clique
	_fala_certeza = HostLines.sortear("certeza", HostLines.CERTEZA)
	for i in range(4):
		if not eliminated_opts.has(i):
			narrator.preparar(_fala_certeza % [GameConfig.LETTERS[i], str(current_q["options"][i])], "suspense")


## Pergunta do milhão: 20 segundos, contados depois que o apresentador termina de ler.
func _cronometro_do_milhao(tok: int) -> void:
	var q_id: Variant = current_q.get("id")
	timer_active = false
	timer_left = 20.0
	lbl_timer.visible = true
	lbl_timer.text = "20"
	lbl_timer.add_theme_color_override("font_color", UiKit.GOLD)
	if narrator.muted:
		await get_tree().create_timer(3.0).timeout
	else:
		await narrator.speech_finished
	if tok == _session_token and is_instance_valid(lbl_timer) and current_q.get("id") == q_id and phase in ["question", "confirm"]:
		timer_active = true


## Vinheta entre as rodadas do programa completo
func _vinheta_da_rodada(rodada: int, tok: int) -> void:
	phase = "transition"
	game_hud.visible = false
	var milhao := rodada == 4
	_eco("voz", "set_bgm_mood", ["million" if milhao else "studio"])
	_eco("stage", "set_mood", ["million" if milhao else "intro"])
	_eco("cam", "set_preset", ["tension" if milhao else "wide"])
	var faixa: Array = [[0, 4], [5, 9], [10, 14], [15, 15]][rodada - 1]
	var de: String = GameConfig.format_money(int(GameConfig.PRIZE_LADDER[faixa[0]]["hit"]))
	var ate: String = GameConfig.format_money(int(GameConfig.PRIZE_LADDER[faixa[1]]["hit"]))
	if milhao:
		_eco("led", "show_title", ["A PERGUNTA DO MILHÃO", "SEM AJUDA  •  20 SEGUNDOS  •  TUDO OU NADA", UiKit.GOLD])
	else:
		_eco("led", "show_title", ["%sª RODADA" % rodada, "DE %s ATÉ %s" % [de, ate], UiKit.GOLD if rodada == 3 else Color("#3d7bff")])
		_eco("stage", "trigger_audience_cheer", [3.0])
		_eco("voz", "play_sfx", ["applause"])
	_eco("voz", "play_sfx", ["vinheta"])
	_eco("chars", "trigger_all_vip_reaction", [active_idx, "clapping", 3.0])
	var f: String = HostLines.RODADAS[rodada - 1]
	_falar_e_seguir(f % players[active_idx]["name"] if f.contains("%s") else f, "hype")
	await _wait_manual_advance("Ver a pergunta do milhão" if milhao else "Começar a %dª rodada" % rodada)
	if tok == _session_token:
		_eco("voz", "stop_speech", [])


## Fala e avança sozinho quando termina (Espaço continua adiantando).
func _falar_e_seguir(texto: String, mood: String) -> void:
	var tok := _session_token
	_eco("voz", "speak", [texto, _get_host_name().to_upper(), mood])
	_avancar_quando_calar(tok, 0.8)


func _avancar_quando_calar(tok: int, folga: float) -> void:
	var id := _espera_id + 1 # a espera que começa logo depois desta chamada
	await get_tree().create_timer(2.2).timeout
	while tok == _session_token and waiting_advance and _espera_id == id and narrator.ocupado():
		await get_tree().create_timer(0.2).timeout
	await get_tree().create_timer(folga).timeout
	if tok == _session_token and waiting_advance and _espera_id == id:
		_trigger_manual_advance()


func _resolve_answer(chosen_idx: int) -> void:
	var tok := _session_token
	timer_active = false
	phase = "result"
	var p: Dictionary = players[active_idx]
	var step: Dictionary = GameConfig.PRIZE_LADDER[ladder_idx]
	var ans: int = int(current_q["answer"])
	var is_correct := (chosen_idx == ans)
	var exp_txt: String = str(current_q.get("explanation", "")).strip_edges()
	historico.respondeu(active_idx, is_correct, int(step["hit"]))
	if is_correct and bool(step["is_million"]):
		historico.somar(active_idx, "milhoes")
	for v in univ_votes:
		historico.somar(int(v["player_idx"]), "palpites_bons" if int(v["opt_idx"]) == ans else "palpites_ruins")
	mp_reveal_answer = ans
	mp_status_banner = ("Acertou! " + exp_txt) if is_correct else ("Errou. A certa era a letra %s. %s" % [GameConfig.LETTERS[ans], exp_txt])
	_broadcast_mp_state()

	for i in range(4):
		var b := opt_buttons[i]
		b.disabled = true
		if i == ans:
			_style_tv_option_button(b, Color("#059669"), Color("#059669"), Color("#34d399"), Color.WHITE)
		elif i == chosen_idx:
			_style_tv_option_button(b, Color("#991b1b"), Color("#991b1b"), Color("#f87171"), Color.WHITE)

	if is_correct:
		p["correct_count"] = int(p["correct_count"]) + 1
		var bonus_each: int = GameConfig.get_universitarios_bonus(step)
		var bonus_names: Array[String] = []
		for v in univ_votes:
			if int(v["opt_idx"]) == ans:
				var fidx: int = int(v["player_idx"])
				players[fidx]["balance"] = int(players[fidx]["balance"]) + bonus_each
				players[fidx]["bonus"] = int(players[fidx]["bonus"]) + bonus_each
				historico.somar(fidx, "bonus", bonus_each)
				bonus_names.append(str(players[fidx]["name"]))
				_eco("chars", "trigger_contestant_reaction", [fidx, "cheering", 3.0])
		if not bonus_names.is_empty():
			_sync_all_vip_plaques(active_idx)

		var bonus_speech := ""
		var bonus_note := ""
		if not bonus_names.is_empty():
			bonus_speech = " {300}{hype}E tem bônus de %s pra %s!" % [GameConfig.format_money(bonus_each), ", ".join(bonus_names)]
			bonus_note = "  •  Bônus 20%% (+%s): %s" % [GameConfig.format_money(bonus_each), ", ".join(bonus_names)]

		lbl_explanation_banner.text = "CERTA RESPOSTA! %s%s" % [exp_txt, bonus_note]
		explanation_banner.visible = true

		if bool(step["is_million"]):
			p["balance"] = int(p["balance"]) + int(step["hit"])
			p["round_earned"] = int(p["round_earned"]) + int(step["hit"])
			p["finished"] = true
			_sync_all_vip_plaques(active_idx)
			_show_money_toast("+R$ 1.000.000 PARA %s!" % str(p["name"]).to_upper(), Color("#facc15"))
			_eco("stage", "set_mood", ["million"])
			_eco("stage", "burst_confetti", [true])
			_eco("voz", "set_bgm_mood", ["studio"])
			_eco("cam", "set_preset", ["celebration"])
			_eco("cam", "add_trauma", [0.30])
			_eco("led", "show_title", ["UM MILHÃO DE REAIS!", "%s ZEROU O SHOW DO BUIU!" % p["name"], Color("#facc15")])
			_eco("voz", "play_sfx", ["million"])
			_eco("chars", "trigger_host_gesture", ["cheering", 3.5])
			_eco("chars", "trigger_contestant_reaction", [active_idx, str(p.get("emote_id", "victory")), 3.8])
			_eco("chars", "trigger_all_vip_reaction", [active_idx, "festa", 3.5])
			_eco("voz", "play_sfx", ["ovation"])
			_eco("voz", "speak", [_fala_do_resultado(_fala_certa, bonus_speech), _get_host_name().to_upper(), "acerto"])
			await _wait_manual_advance("Voltar para Cadeira VIP com R$ 1.000.000")
			if tok != _session_token:
				return
			await _finish_player_turn(true, tok)
		else:
			_show_money_toast("%s garantiu %s!" % [p["name"], GameConfig.format_money(int(step["hit"]))], Color("#4ade80"))
			_eco("stage", "set_mood", ["correct"])
			_eco("stage", "burst_confetti", [false])
			_eco("voz", "set_bgm_mood", ["studio"])
			_eco("cam", "set_preset", ["hotseat_close"])
			_eco("led", "show_title", ["CERTA RESPOSTA!", "%s GARANTIU %s" % [p["name"], GameConfig.format_money(int(step["hit"]))], Color("#21c25e")])
			_eco("voz", "play_sfx", ["correct"])
			_eco("chars", "trigger_host_gesture", ["clapping", 2.5])
			_eco("chars", "trigger_contestant_reaction", [active_idx, str(p.get("emote_id", "cheering")), 2.5])
			_eco("chars", "trigger_all_vip_reaction", [active_idx, "clapping", 2.5])
			_eco("voz", "play_sfx", ["applause"])
			_eco("voz", "speak", [_fala_do_resultado(_fala_certa, bonus_speech), _get_host_name().to_upper(), "acerto"])
			if bool(p["is_bot"]):
				_avancar_quando_calar(tok, 0.6)
			await _wait_manual_advance("Próxima pergunta (%s)" % GameConfig.PRIZE_LADDER[ladder_idx + 1]["label"])
			if tok != _session_token:
				return
			ladder_idx += 1
			var rodada := GameConfig.rodada_que_comeca(ladder_idx)
			if rodada > 0:
				await _vinheta_da_rodada(rodada, tok)
				if tok != _session_token:
					return
			await _present_current_question(tok)
	else:
		var cons: int = int(step["err"])
		if cons > 0:
			p["balance"] = int(p["balance"]) + cons
			p["round_earned"] = int(p["round_earned"]) + cons
		p["finished"] = true
		_sync_all_vip_plaques(active_idx)
		if cons > 0:
			_show_money_toast("Consolação: +%s para %s" % [GameConfig.format_money(cons), p["name"]], Color("#fb923c"))
		_eco("stage", "set_mood", ["wrong"])
		_eco("stage", "trigger_crowd_gasp", [2.6])
		_eco("voz", "set_bgm_mood", ["off"])
		_eco("cam", "set_preset", ["hotseat_close"])
		_eco("cam", "add_trauma", [0.22])
		_eco("led", "show_title", [
			"TEMPO ESGOTADO!" if chosen_idx == -1 else "QUE PENA! ERROU!",
			"CERTA: %s — %s" % [GameConfig.LETTERS[ans], str(current_q["options"][ans])],
			Color("#ef4444")
		])
		lbl_explanation_banner.text = "Resposta certa: %s) %s. %s" % [GameConfig.LETTERS[ans], str(current_q["options"][ans]), exp_txt]
		explanation_banner.visible = true
		_eco("voz", "play_sfx", ["wrong"])
		_eco("chars", "trigger_contestant_reaction", [active_idx, "defeated", 3.0])
		_eco("chars", "trigger_all_vip_reaction", [active_idx, "lamento", 2.6])
		_eco("chars", "trigger_host_gesture", ["ombros", 1.6])
		_eco("voz", "play_sfx", ["gasp"])
		if chosen_idx == -1:
			_fala_errada = "{grito}Acabou o tempo! {700}{erro}O relógio não perdoa. {400}A certa era letra %s, {150}%s." % [GameConfig.LETTERS[ans], str(current_q["options"][ans])]
		_eco("voz", "speak", [_fala_errada, _get_host_name().to_upper(), "erro"])
		if bool(p["is_bot"]):
			_avancar_quando_calar(tok, 0.6)
		await _wait_manual_advance("Voltar para Cadeira VIP")
		if tok != _session_token:
			return
		await _finish_player_turn(false, tok)


## Junta o bônus dos universitários à reação que já estava gravada.
func _fala_do_resultado(base: String, extra: String) -> String:
	return base + extra


func _confirm_stop() -> void:
	if convidado.ativo:
		convidado.mandar("use_help", {"help": "parar"})
		return
	if phase != "question":
		return
	var step: Dictionary = GameConfig.PRIZE_LADDER[ladder_idx]
	if int(step["stop"]) <= 0:
		return
	timer_active = false
	phase = "confirm"

	var on_yes := func():
		_close_modal()
		_execute_stop(int(step["stop"]))
	var on_no := func():
		_close_modal()
		phase = "question"
		if timer_enabled:
			timer_active = true
		_broadcast_mp_state()
	_confirm_yes_cb = on_yes
	_confirm_no_cb = on_no
	_broadcast_mp_state()

	_clear_modal()
	_add_modal_title("PARAR E GARANTIR O COFRE", Color("#facc15"), 14)
	_add_modal_title("Quer parar agora e levar %s?" % GameConfig.format_money(int(step["stop"])), Color.WHITE, 21)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	modal_box.add_child(row)

	var yes_btn := Button.new()
	yes_btn.text = "Sim, vou parar! (Enter)"
	_style_button(yes_btn, Color("#eab308"), Color("#facc15"), Color("#fef08a"), Color("#0f172a"), 15)
	yes_btn.pressed.connect(on_yes)
	row.add_child(yes_btn)

	var no_btn := Button.new()
	no_btn.text = "Continuar jogando (Esc)"
	_style_button(no_btn, Color("#1e293b"), Color("#334155"), Color("#94a3b8"), Color.WHITE, 14)
	no_btn.pressed.connect(on_no)
	row.add_child(no_btn)
	_show_modal_animated()


func _execute_stop(amount: int) -> void:
	var tok := _session_token
	var p: Dictionary = players[active_idx]
	p["balance"] = int(p["balance"]) + amount
	p["round_earned"] = int(p["round_earned"]) + amount
	p["finished"] = true
	historico.somar(active_idx, "paradas")
	_sync_all_vip_plaques(active_idx)
	_show_money_toast("%s guardou +%s no cofre!" % [p["name"], GameConfig.format_money(amount)], Color("#facc15"))
	phase = "result"
	_eco("stage", "set_mood", ["intro"])
	_eco("voz", "set_bgm_mood", ["studio"])
	_eco("cam", "set_preset", ["duel"])
	_eco("led", "show_title", ["PAROU NO COFRE!", "%s LEVOU %s!" % [p["name"], GameConfig.format_money(amount)], Color("#f59e0b")])
	_eco("voz", "play_sfx", ["stop"])
	_eco("chars", "trigger_host_gesture", ["clapping", 2.4])
	_eco("chars", "trigger_contestant_reaction", [active_idx, "cheering", 2.4])
	_eco("chars", "trigger_all_vip_reaction", [active_idx, "clapping", 2.4])
	_eco("voz", "speak", [HostLines.sortear("parou", HostLines.PAROU) % [p["name"], GameConfig.format_money(amount)], _get_host_name().to_upper(), "celebrate"])
	await _wait_manual_advance("Voltar para Cadeira VIP")
	if tok != _session_token:
		return
	await _finish_player_turn(true, tok)


func _finish_player_turn(happy: bool, tok: int = -1) -> void:
	if tok == -1:
		tok = _session_token
	if tok != _session_token:
		return
	phase = "walking_out"
	game_hud.visible = false
	_eco("stage", "set_mood", ["studio"])
	_eco("voz", "set_bgm_mood", ["studio"])
	_eco("stage", "set_follow_spotlight_node", [chars.contestants[active_idx]["container"]])
	_eco("cam", "set_preset", ["walk_track", {"actor_node": chars.contestants[active_idx]["container"]}])
	_eco("chars", "walk_contestant_back_to_vip", [active_idx, happy])
	await chars.walk_completed
	_eco("stage", "clear_follow_spotlight", [])
	if tok != _session_token or phase != "walking_out":
		return
	_sync_all_vip_plaques(-1)
	await _start_player_turn(active_idx + 1, tok)


# =============================================================================
# AJUDAS DO MINIGAME 1: UNIVERSITÁRIOS (6 VIPS + BÔNUS 20%), PLACAS, CARTAS E PULOS
# =============================================================================
func _open_universitarios() -> void:
	if convidado.ativo:
		convidado.mandar("use_help", {"help": "universitarios"})
		return
	var p: Dictionary = players[active_idx]
	var step: Dictionary = GameConfig.PRIZE_LADDER[ladder_idx]
	if bool(p["used_univ"]) or bool(step["is_million"]) or phase != "question":
		return

	var bonus_each: int = GameConfig.get_universitarios_bonus(step)
	var avail: Array[int] = []
	for i in range(4):
		if not eliminated_opts.has(i):
			avail.append(i)
	var ans: int = int(current_q["answer"])

	var votes := {}
	var friend_indices: Array[int] = []
	for idx in range(players.size()):
		if idx == active_idx or not _is_slot_playing(idx):
			continue
		friend_indices.append(idx)
		if bool(players[idx]["is_bot"]):
			if randf() < 0.28:
				var wrongs := avail.filter(func(x): return x != ans)
				votes[idx] = wrongs[randi() % wrongs.size()] if not wrongs.is_empty() else avail[0]
			else:
				votes[idx] = ans if randf() < 0.8 else avail[randi() % avail.size()]
		else:
			votes[idx] = avail[0]
	if friend_indices.is_empty():
		_show_money_toast("Não há ninguém nas cadeiras para ajudar", Color("#f59e0b"))
		return
	p["used_univ"] = true
	_render_question_hud()
	_eco("voz", "play_sfx", ["suspense"])
	_eco("stage", "set_mood", ["tension"])
	_eco("cam", "set_preset", ["vip_gallery"])
	_eco("chars", "trigger_all_vip_reaction", [active_idx, "two_hand_wave", 2.6])

	phase = "universitarios"
	if mp_enabled:
		mp_univ_votes.clear()
		mp_univ_prazo = 45.0
		mp_univ_status_lbl = null

	_eco("voz", "speak", ["{hype}Universitários, acordem! {350}{ironia}%s está pedindo socorro! {400}{hype}Quem ajudar certo leva %s de bônus!" % [p["name"], GameConfig.format_money(bonus_each)], _get_host_name().to_upper(), "hype"])

	_clear_modal()
	_add_modal_title("UNIVERSITÁRIOS NAS CADEIRAS VIP", Color("#4ade80"), 14)
	_add_modal_title("Os %d amigos vão ajudar ou blefar?" % friend_indices.size(), Color.WHITE, 20)
	_add_modal_title("Bônus de 20%% (+%s) para cada amigo que marcar a certa!" % GameConfig.format_money(bonus_each), Color("#fef08a"), 14)

	if mp_enabled:
		mp_univ_status_lbl = Label.new()
		mp_univ_status_lbl.text = "Votação secreta nos celulares: 0 de %d" % friend_indices.size()
		mp_univ_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mp_univ_status_lbl.add_theme_font_size_override("font_size", 15)
		mp_univ_status_lbl.add_theme_color_override("font_color", Color("#c4b5fd"))
		modal_box.add_child(mp_univ_status_lbl)

	for fidx in friend_indices:
		var fp: Dictionary = players[fidx]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		modal_box.add_child(row)

		var nlbl := Label.new()
		nlbl.text = "VIP #%d • %s" % [fidx + 1, fp["name"]]
		nlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nlbl.add_theme_font_size_override("font_size", 14)
		nlbl.add_theme_color_override("font_color", fp["color"])
		row.add_child(nlbl)

		if mp_enabled and fidx == _slot_local():
			for oidx in avail:
				var vb := Button.new()
				vb.text = GameConfig.LETTERS[oidx]
				vb.custom_minimum_size = Vector2(44, 34)
				_style_button(vb, Color("#1e293b"), Color("#334155"), Color("#475569"), Color.WHITE, 14)
				var oc := oidx
				vb.pressed.connect(func():
					_on_jackbox_action(PC_LOCAL, "univ_vote", {"opt_idx": oc})
					for irmao in vb.get_parent().get_children():
						if irmao is Button:
							irmao.disabled = true
					vb.text += " votado"
				)
				row.add_child(vb)
		elif mp_enabled:
			var ml := Label.new()
			ml.name = "mp_univ_slot_%d" % fidx
			ml.text = "Votando..."
			ml.add_theme_color_override("font_color", Color("#93c5fd"))
			row.add_child(ml)
		elif bool(fp["is_bot"]):
			var bl := Label.new()
			bl.text = "Palpite secreto pronto "
			bl.add_theme_color_override("font_color", Color("#94a3b8"))
			row.add_child(bl)
		else:
			var grp_btns: Array[Button] = []
			for oidx in avail:
				var ob := Button.new()
				ob.text = str(oidx + 1)
				ob.custom_minimum_size = Vector2(38, 34)
				_style_button(ob, Color("#21c25e") if votes[fidx] == oidx else Color("#1e293b"), Color("#334155"), Color("#475569"), Color("#022c22") if votes[fidx] == oidx else Color.WHITE, 14)
				grp_btns.append(ob)
				var f_cap := fidx
				var o_cap := oidx
				ob.pressed.connect(func():
					votes[f_cap] = o_cap
					for k in range(avail.size()):
						var sel: bool = (avail[k] == o_cap)
						_style_button(grp_btns[k], Color("#21c25e") if sel else Color("#1e293b"), Color("#334155"), Color("#475569"), Color("#022c22") if sel else Color.WHITE, 14)
				)
				row.add_child(ob)

	var revealed_once := [false]
	var do_reveal := func():
		if revealed_once[0]:
			return
		revealed_once[0] = true
		mp_univ_reveal_cb = Callable()
		mp_univ_status_lbl = null
		univ_votes.clear()
		var speech_parts: Array[String] = []
		var led_cards: Array = []
		for fidx in friend_indices:
			if mp_enabled and not mp_univ_votes.has(fidx):
				continue # quem não votou não conta
			var chosen_o: int = int(mp_univ_votes[fidx]) if mp_enabled else int(votes[fidx])
			var l_str: String = GameConfig.LETTERS[chosen_o]
			univ_votes.append({"player_idx": fidx, "opt_idx": chosen_o})
			speech_parts.append("%s foi na %s" % [players[fidx]["name"], l_str])
			led_cards.append({"name": players[fidx]["name"], "color": players[fidx]["color"], "letter": l_str})
		_close_modal()
		phase = "question"
		_eco("stage", "set_mood", ["studio"])
		_focus_answer_closeup_on(active_idx)
		_eco("led", "show_universitarios", [led_cards, GameConfig.format_money(bonus_each)])
		_render_question_hud()
		mp_status_banner = ("Universitários: " + ", ".join(speech_parts)) if not speech_parts.is_empty() else "Nenhum universitário votou"
		_broadcast_mp_state()
		if speech_parts.is_empty():
			_eco("voz", "speak", ["{suspense}Silêncio nas cadeiras... {500}{ironia}ninguém votou, %s. Bela turma a sua!" % p["name"], _get_host_name().to_upper(), "hype"])
			return
		_eco("voz", "speak", ["{hype}%s. {500}{suspense}E aí, %s... {500}{ironia}você confia nessa gente?" % [", {200}".join(speech_parts), p["name"]], _get_host_name().to_upper(), "hype"])

	mp_univ_reveal_cb = do_reveal

	var rev_btn := Button.new()
	rev_btn.text = "Revelar Palpites dos %d Amigos no Telão" % friend_indices.size()
	_style_button(rev_btn, Color("#21c25e"), Color("#34d399"), Color("#86efac"), Color("#022c22"), 15)
	rev_btn.pressed.connect(do_reveal)
	modal_box.add_child(rev_btn)
	_show_modal_animated()
	_broadcast_mp_state()


## Placas: a plateia levanta a letra em que acredita. Quanto mais difícil, menos gente sabe.
func _open_placas() -> void:
	if convidado.ativo:
		convidado.mandar("use_help", {"help": "placas"})
		return
	var p: Dictionary = players[active_idx]
	var step: Dictionary = GameConfig.PRIZE_LADDER[ladder_idx]
	if bool(p.get("used_placas", false)) or bool(step["is_million"]) or phase != "question":
		return
	var tok := _session_token
	p["used_placas"] = true
	phase = "placas"
	timer_active = false
	game_hud.visible = false
	_broadcast_mp_state()
	var ans: int = int(current_q["answer"])
	var sabem: float = {"Fácil": 0.74, "Média": 0.54, "Difícil": 0.36}.get(str(step["difficulty"]), 0.4) + randf_range(-0.10, 0.10)
	var pct := [0.0, 0.0, 0.0, 0.0]
	var pesos := [0.0, 0.0, 0.0, 0.0]
	var soma := 0.0
	for i in range(4):
		if i != ans and not eliminated_opts.has(i):
			pesos[i] = randf_range(0.25, 1.0)
			soma += pesos[i]
	for i in range(4):
		pct[i] = sabem if i == ans else ((1.0 - sabem) * pesos[i] / soma if soma > 0.0 else 0.0)
	if soma <= 0.0:
		pct[ans] = 1.0
	_eco("stage", "set_mood", ["intro"])
	_eco("cam", "set_preset", ["plateia"])
	_eco("led", "show_title", ["PLACAS!", "A PLATEIA RESPONDE", UiKit.GOLD])
	_eco("voz", "speak", [HostLines.sortear("placas", HostLines.PLACAS), _get_host_name().to_upper(), "hype"])
	await get_tree().create_timer(1.6).timeout
	if tok != _session_token or phase != "placas":
		return
	_eco("voz", "play_sfx", ["whoosh"])
	_eco("stage", "erguer_placas", [pct])
	await get_tree().create_timer(3.4).timeout
	_eco("stage", "baixar_placas", [])
	if tok != _session_token or phase != "placas":
		return
	# arredonda fechando em 100
	var n := [0, 0, 0, 0]
	var resto := 100
	for i in range(4):
		if i != ans:
			n[i] = int(round(pct[i] * 100.0))
			resto -= n[i]
	n[ans] = resto
	var partes: Array[String] = []
	var maior := 0
	for i in range(4):
		if not eliminated_opts.has(i):
			partes.append("%s: %d%%" % [GameConfig.LETTERS[i], n[i]])
		if n[i] > n[maior]:
			maior = i
	phase = "question"
	_eco("stage", "set_mood", ["tension" if GameConfig.degrau_tenso(step) else "studio"])
	_focus_answer_closeup_on(active_idx)
	_eco("led", "show_title", ["  ".join(partes), "VOTO DA PLATEIA", UiKit.GOLD])
	_render_question_hud()
	lbl_univ_banner.text = "Plateia:   " + "     ".join(partes)
	univ_banner.visible = true
	game_hud.visible = true
	if timer_enabled:
		timer_active = true
	_broadcast_mp_state()
	_eco("voz", "speak", ["{hype}%d por cento da plateia foi de letra %s! {450}{ironia}Mas plateia também erra, viu, %s?" % [n[maior], GameConfig.LETTERS[maior], p["name"]], _get_host_name().to_upper(), "hype"])


func _open_cartas() -> void:
	if convidado.ativo:
		convidado.mandar("use_help", {"help": "cartas"})
		return
	var tok := _session_token
	var p: Dictionary = players[active_idx]
	var step: Dictionary = GameConfig.PRIZE_LADDER[ladder_idx]
	if bool(p["used_cards"]) or bool(step["is_million"]) or phase != "question":
		return

	p["used_cards"] = true
	phase = "cartas"
	_render_question_hud()
	_eco("voz", "play_sfx", ["suspense"])

	var deck := [
		{"label": "K", "name": "Rei", "elim": 0},
		{"label": "A", "name": "Ás", "elim": 1},
		{"label": "2", "name": "Dois", "elim": 2},
		{"label": "3", "name": "Três", "elim": 3},
	]
	deck.shuffle()

	_eco("voz", "speak", ["{hype}Hora das cartas, %s! {400}{suspense}Quatro cartas na mesa... {400}escolhe uma." % p["name"], _get_host_name().to_upper(), "hype"])

	_clear_modal()
	_add_modal_title("AJUDA DAS CARTAS", Color("#facc15"), 14)
	_add_modal_title("Escolha uma carta da mesa!", Color.WHITE, 20)

	var crow := HBoxContainer.new()
	crow.alignment = BoxContainer.ALIGNMENT_CENTER
	crow.add_theme_constant_override("separation", 12)
	modal_box.add_child(crow)

	var res_lbl := Label.new()
	res_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	res_lbl.add_theme_font_size_override("font_size", 15)
	res_lbl.add_theme_color_override("font_color", Color("#86efac"))

	var picked_flag := [false]
	mp_card_cbs.clear()
	for i in range(4):
		var cbtn := Button.new()
		cbtn.text = "\nBUIU"
		cbtn.custom_minimum_size = Vector2(115, 130)
		_style_button(cbtn, Color("#0f294a"), Color("#1b4375"), Color("#facc15"), Color("#facc15"), 20)
		var card_cap: Dictionary = deck[i]
		var pick_cb := func():
			if picked_flag[0]:
				return
			picked_flag[0] = true
			mp_card_cbs.clear()
			_eco("voz", "play_sfx", ["card"])
			cbtn.text = "%s\n%s" % [card_cap["label"], card_cap["name"]]
			_style_button(cbtn, Color("#fef08a"), Color("#fef08a"), Color("#f59e0b"), Color("#0f172a"), 22)

			var ans: int = int(current_q["answer"])
			var wrongs: Array[int] = []
			for k in range(4):
				if k != ans and not eliminated_opts.has(k):
					wrongs.append(k)
			wrongs.shuffle()
			var elim_count: int = min(int(card_cap["elim"]), wrongs.size())
			for k in range(elim_count):
				eliminated_opts.append(wrongs[k])

			if elim_count == 0:
				res_lbl.text = "Carta Rei! Nenhuma alternativa errada eliminada."
				_eco("led", "show_title", ["CARTA REI!", "0 ALTERNATIVAS ELIMINADAS", Color("#f59e0b")])
				_eco("voz", "speak", ["{suspense}Tirou... {700}{erro}o Rei. {400}{ironia}Bonito, elegante e não serve pra nada!", _get_host_name().to_upper(), "normal"])
			else:
				res_lbl.text = "Carta %s! Eliminadas %d alternativas erradas!" % [card_cap["name"], elim_count]
				_eco("led", "show_title", ["CARTA %s!" % str(card_cap["name"]).to_upper(), "%d ERRADAS ELIMINADAS!" % elim_count, Color("#21c25e")])
				_eco("voz", "speak", ["{suspense}Tirou... {700}{acerto}a carta %s! {250}São %d alternativas erradas a menos!" % [card_cap["name"], elim_count], _get_host_name().to_upper(), "celebrate"])

			await get_tree().create_timer(1.8).timeout
			if tok != _session_token:
				return
			_close_modal()
			phase = "question"
			_render_question_hud()
			_broadcast_mp_state()
		cbtn.pressed.connect(pick_cb)
		mp_card_cbs.append(pick_cb)
		crow.add_child(cbtn)

	modal_box.add_child(res_lbl)
	_show_modal_animated()
	_broadcast_mp_state()


func _use_skip() -> void:
	if convidado.ativo:
		convidado.mandar("use_help", {"help": "pular"})
		return
	var tok := _session_token
	var p: Dictionary = players[active_idx]
	var step: Dictionary = GameConfig.PRIZE_LADDER[ladder_idx]
	if int(p["skips_left"]) <= 0 or bool(step["is_million"]) or phase != "question":
		return
	phase = "transition"
	timer_active = false
	p["skips_left"] = int(p["skips_left"]) - 1
	for b in opt_buttons:
		b.disabled = true
	btn_skip.disabled = true
	btn_univ.disabled = true
	btn_cards.disabled = true
	btn_placas.disabled = true
	btn_stop.disabled = true
	_eco("voz", "play_sfx", ["select"])
	await _speak_and_wait(HostLines.sortear("pulo", HostLines.PULO) % ("Ainda tem %d na manga." % int(p["skips_left"]) if int(p["skips_left"]) > 1 else ("Só tem mais um!" if int(p["skips_left"]) == 1 else "E acabaram os pulos!")), "hype")
	if tok != _session_token:
		return
	await _present_current_question(tok)


# =============================================================================
# MINIGAME 2: ROUBO DO COFRE (ESTILO BRAIN SHOW — CATEGORIAS E ASSALTO)
# =============================================================================
func _start_heist_minigame(tok: int) -> void:
	if tok != _session_token:
		return
	heist_turn_idx = 0
	await _run_heist_turn(0, tok)


func _run_heist_turn(p_idx: int, tok: int) -> void:
	if tok != _session_token:
		return
	if p_idx >= players.size():
		if season_mode:
			await _show_season_scoreboard(3, tok)
		else:
			await _show_final_podium()
		return

	heist_turn_idx = p_idx
	active_idx = p_idx
	heist_category = ""
	heist_target_idx = -1
	eliminated_opts.clear()
	selected_opt = -1
	var p: Dictionary = players[p_idx]
	var chair: Dictionary = stage.vip_chairs[p_idx]

	phase = "walking_in"
	game_hud.visible = false
	_sync_all_vip_plaques(p_idx)
	_eco("stage", "set_mood", ["heist"])
	_eco("voz", "set_bgm_mood", ["studio"])
	_eco("voz", "play_sfx", ["walk"])
	_eco("stage", "trigger_audience_cheer", [2.4])
	_eco("led", "show_title", ["ROUBO DO COFRE!", "VEZ DE %s ESCOLHER O ALVO!" % p["name"], Color("#f59e0b")])

	_eco("chars", "face_host_toward", [chair["seat_anchor"]])
	_eco("chars", "trigger_host_gesture", ["pointing_forward", 2.2])
	_eco("chars", "trigger_all_vip_reaction", [p_idx, "clapping", 2.8])
	_eco("stage", "set_follow_spotlight_node", [chars.contestants[p_idx]["container"]])
	_eco("cam", "set_preset", ["walk_track", {"actor_node": chars.contestants[p_idx]["container"]}])
	_eco("voz", "speak", ["Vem pro centro, %s! Hora de escolher a categoria e decidir se joga seguro ou rouba o cofre de um amigo!" % p["name"], _get_host_name().to_upper(), "hype"])

	_eco("chars", "walk_contestant_to_hot_seat", [p_idx])
	await chars.walk_completed
	_eco("stage", "clear_follow_spotlight", [])
	if tok != _session_token or phase != "walking_in":
		return

	phase = "heist_setup"
	_eco("cam", "set_preset", ["duel"])
	var cats := _get_random_categories(4)

	if bool(p["is_bot"]):
		await get_tree().create_timer(1.2).timeout
		if tok != _session_token:
			return
		heist_category = cats[randi() % cats.size()]
		# Bot prefere roubar quem tem mais dinheiro (70% das vezes)
		var richest := -1
		var max_b := 0
		for i in range(players.size()):
			if i != p_idx and int(players[i]["balance"]) > max_b:
				max_b = int(players[i]["balance"])
				richest = i
		heist_target_idx = richest if (richest >= 0 and randf() < 0.72) else -1
		await _present_heist_question(tok)
		return

	_open_heist_setup_modal(p, cats, tok)


func _open_heist_setup_modal(p: Dictionary, cats: Array[String], tok: int) -> void:
	heist_category = cats[0]
	heist_target_idx = -1

	_clear_modal()
	_add_modal_title("MINIGAME 2: ROUBO DO COFRE (%d/7)" % (active_idx + 1), Color("#f59e0b"), 14)
	_add_modal_title("%s, escolha a categoria e sua estratégia!" % p["name"], Color.WHITE, 21)

	var cat_lbl := Label.new()
	cat_lbl.text = "1⃣ ESCOLHA A CATEGORIA DA PERGUNTA:"
	cat_lbl.add_theme_font_size_override("font_size", 13)
	cat_lbl.add_theme_color_override("font_color", Color("#93c5fd"))
	modal_box.add_child(cat_lbl)

	var cat_grid := GridContainer.new()
	cat_grid.columns = 2
	cat_grid.add_theme_constant_override("h_separation", 8)
	cat_grid.add_theme_constant_override("v_separation", 6)
	modal_box.add_child(cat_grid)

	var cat_btns: Array[Button] = []
	for i in range(cats.size()):
		var cb := Button.new()
		cb.text = "" + cats[i]
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.custom_minimum_size = Vector2(0, 38)
		_style_button(cb, Color("#21c25e") if i == 0 else Color("#0f172a"), Color("#1e293b"), Color("#38bdf8"), Color("#022c22") if i == 0 else Color.WHITE, 14)
		cat_btns.append(cb)
		var c_cap := cats[i]
		var idx_cap := i
		cb.pressed.connect(func():
			heist_category = c_cap
			_eco("voz", "play_sfx", ["select"])
			for k in range(cat_btns.size()):
				var sel := (k == idx_cap)
				_style_button(cat_btns[k], Color("#21c25e") if sel else Color("#0f172a"), Color("#1e293b"), Color("#38bdf8"), Color("#022c22") if sel else Color.WHITE, 14)
		)
		cat_grid.add_child(cb)

	var tgt_lbl := Label.new()
	tgt_lbl.text = "2⃣ ESCOLHA SUA JOGADA (SEGURO +R$ 60 MIL ou ROUBAR R$ 50 MIL DE UM AMIGO!):"
	tgt_lbl.add_theme_font_size_override("font_size", 13)
	tgt_lbl.add_theme_color_override("font_color", Color("#fde047"))
	modal_box.add_child(tgt_lbl)

	var tgt_grid := GridContainer.new()
	tgt_grid.columns = 2
	tgt_grid.add_theme_constant_override("h_separation", 8)
	tgt_grid.add_theme_constant_override("v_separation", 6)
	modal_box.add_child(tgt_grid)

	var tgt_btns: Array[Button] = []
	var tgt_ids: Array[int] = [-1]
	var safe_btn := Button.new()
	safe_btn.text = "Jogar Seguro (+R$ 60.000)"
	safe_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(safe_btn, Color("#eab308"), Color("#facc15"), Color("#fef08a"), Color("#0f172a"), 13)
	tgt_btns.append(safe_btn)
	tgt_grid.add_child(safe_btn)

	for i in range(players.size()):
		if i == active_idx:
			continue
		var fp: Dictionary = players[i]
		var fb := Button.new()
		fb.text = "Roubar %s (%s)" % [fp["name"], GameConfig.format_money(int(fp["balance"]))]
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_button(fb, Color("#1e1b33"), Color("#3a1e3d"), fp["color"], Color.WHITE, 13)
		tgt_btns.append(fb)
		tgt_ids.append(i)
		tgt_grid.add_child(fb)

	for b_idx in range(tgt_btns.size()):
		var b_cap := b_idx
		tgt_btns[b_idx].pressed.connect(func():
			heist_target_idx = tgt_ids[b_cap]
			_eco("voz", "play_sfx", ["select"])
			for k in range(tgt_btns.size()):
				var sel := (k == b_cap)
				var is_safe := (tgt_ids[k] == -1)
				if sel:
					_style_button(tgt_btns[k], Color("#f59e0b") if not is_safe else Color("#eab308"), Color("#fbbf24"), Color("#fef08a"), Color("#0f172a"), 13)
				else:
					_style_button(tgt_btns[k], Color("#0f172a") if is_safe else Color("#1e1b33"), Color("#334155"), Color("#64748b"), Color.WHITE, 13)
		)

	var launch_btn := Button.new()
	launch_btn.text = "MANDAR A PERGUNTA!"
	launch_btn.custom_minimum_size = Vector2(0, 46)
	_style_button(launch_btn, Color("#f59e0b"), Color("#fbbf24"), Color("#fef08a"), Color("#0f172a"), 16)
	launch_btn.pressed.connect(func():
		_close_modal()
		_present_heist_question(tok)
	)
	modal_box.add_child(launch_btn)
	_show_modal_animated()


func _present_heist_question(tok: int) -> void:
	if tok != _session_token:
		return
	var p: Dictionary = players[active_idx]
	var diff_pick := "Difícil" if heist_target_idx >= 0 else "Média"
	current_q = _draw_question(diff_pick, heist_category)
	phase = "heist_question"
	selected_opt = -1
	eliminated_opts.clear()

	ladder_panel_wrap.visible = false
	stakes_footer_row.visible = false
	univ_banner.visible = false
	explanation_banner.visible = false

	var target_name := ""
	if heist_target_idx >= 0:
		target_name = str(players[heist_target_idx]["name"])
		_eco("stage", "set_mood", ["heist"])
		_eco("voz", "set_bgm_mood", ["tension"])
		_eco("cam", "set_preset", ["vip_chair", {"seat_pos": stage.vip_chairs[heist_target_idx]["seat_anchor"]}])
		_eco("chars", "trigger_contestant_reaction", [heist_target_idx, "defeated", 1.8])
		_eco("voz", "play_sfx", ["suspense"])
	else:
		_eco("stage", "set_mood", ["studio"])
		_eco("voz", "set_bgm_mood", ["studio"])
		_eco("cam", "set_preset", ["duel"])

	stage.led_wall.show_heist_duel(p["name"], target_name, heist_category, current_q["question"], Color("#f59e0b"))

	lbl_active_player.text = "%s  •  %s" % [
		p["name"],
		("ASSALTO AO COFRE DE %s!" % target_name.to_upper()) if heist_target_idx >= 0 else "JOGADA SEGURA (+R$ 60.000)",
	]
	lbl_diff_badge.text = "NÍVEL %s" % str(current_q["difficulty"]).to_upper()
	lbl_diff_badge.add_theme_color_override("font_color", GameConfig.get_difficulty_color(str(current_q["difficulty"])))
	lbl_q_meta.text = "%s  •  Roubo %d/7" % [heist_category, active_idx + 1]
	lbl_question.text = current_q["question"]

	var opts: Array = current_q["options"]
	for i in range(4):
		var b := opt_buttons[i]
		b.text = "  %s)  %s" % [GameConfig.LETTERS[i], str(opts[i])]
		b.disabled = false
		_style_button(b, Color("#0d1e40"), Color("#123952"), Color("#f59e0b") if heist_target_idx >= 0 else Color("#475569"), Color.WHITE, 16)

	game_hud.visible = true
	if timer_enabled:
		timer_left = 35.0
		timer_active = true
		lbl_timer.visible = true
	else:
		lbl_timer.visible = false

	if heist_target_idx >= 0:
		_eco("voz", "speak", ["Atenção, %s! %s colocou o seu cofre na mira na categoria %s! Se acertar, rouba R$ 50.000! A pergunta é: %s" % [target_name, p["name"], heist_category, current_q["question"]], _get_host_name().to_upper(), "tension"])
	else:
		_eco("voz", "speak", ["%s jogou seguro na categoria %s valendo R$ 60.000! %s" % [p["name"], heist_category, current_q["question"]], _get_host_name().to_upper(), "normal"])

	if bool(p["is_bot"]):
		await get_tree().create_timer(2.0).timeout
		if tok == _session_token and phase == "heist_question":
			var ans: int = int(current_q["answer"])
			var pick: int = ans if randf() < 0.65 else randi() % 4
			_resolve_heist_answer(pick)


func _on_heist_option_clicked(opt_idx: int) -> void:
	if phase != "heist_question":
		return
	_eco("voz", "play_sfx", ["select"])
	_resolve_heist_answer(opt_idx)


func _resolve_heist_answer(chosen_idx: int) -> void:
	var tok := _session_token
	timer_active = false
	phase = "result"
	var p: Dictionary = players[active_idx]
	var ans: int = int(current_q["answer"])
	var is_correct := (chosen_idx == ans)
	var exp_txt: String = str(current_q.get("explanation", "")).strip_edges()

	historico.respondeu(active_idx, is_correct, 0, false)
	if is_correct and heist_target_idx >= 0:
		historico.somar(active_idx, "roubos")
	for i in range(4):
		var b := opt_buttons[i]
		b.disabled = true
		if i == ans:
			_style_button(b, Color("#065f46"), Color("#065f46"), Color("#34d399"), Color.WHITE, 16)
		elif i == chosen_idx:
			_style_button(b, Color("#7f1d1d"), Color("#7f1d1d"), Color("#f87171"), Color.WHITE, 16)

	var happy_walk := is_correct
	if heist_target_idx >= 0:
		var victim: Dictionary = players[heist_target_idx]
		if is_correct:
			p["correct_count"] = int(p["correct_count"]) + 1
			p["steals_count"] = int(p["steals_count"]) + 1
			var stolen: int = min(int(victim["balance"]), 50000)
			victim["balance"] = max(0, int(victim["balance"]) - stolen)
			var gain: int = max(stolen, 50000)
			p["balance"] = int(p["balance"]) + gain
			_sync_all_vip_plaques(active_idx)
			_show_money_toast("%s ROUBOU +%s DE %s!" % [str(p["name"]).to_upper(), GameConfig.format_money(gain), str(victim["name"]).to_upper()], Color("#f59e0b"))
			_eco("stage", "set_mood", ["correct"])
			_eco("stage", "burst_confetti", [true])
			_eco("voz", "play_sfx", ["heist_steal"])
			_eco("cam", "set_preset", ["duel"])
			_eco("cam", "add_trauma", [0.28])
			_eco("chars", "trigger_contestant_reaction", [active_idx, str(p.get("emote_id", "victory")), 3.0])
			_eco("chars", "trigger_contestant_reaction", [heist_target_idx, "defeated", 3.2])
			_eco("led", "show_title", ["COFRE ROUBADO!", "%s LEVOU %s DE %s!" % [p["name"], GameConfig.format_money(gain), victim["name"]], Color("#f59e0b")])
			lbl_explanation_banner.text = "ASSALTO CONCLUÍDO! %s ganhou +%s (roubou %s de %s)! %s" % [p["name"], GameConfig.format_money(gain), GameConfig.format_money(stolen), victim["name"], exp_txt]
			explanation_banner.visible = true
			_eco("voz", "speak", ["Assalto perfeito! %s acertou e levou %s, tirando %s direto do cofre de %s!" % [p["name"], GameConfig.format_money(gain), GameConfig.format_money(stolen), victim["name"]], _get_host_name().to_upper(), "celebrate"])
		else:
			victim["balance"] = int(victim["balance"]) + 25000
			_sync_all_vip_plaques(heist_target_idx)
			_show_money_toast("%s DEFENDEU O COFRE E GANHOU +R$ 25.000!" % str(victim["name"]).to_upper(), Color("#38bdf8"))
			_eco("stage", "set_mood", ["wrong"])
			_eco("voz", "play_sfx", ["wrong"])
			_eco("cam", "set_preset", ["vip_chair", {"seat_pos": stage.vip_chairs[heist_target_idx]["seat_anchor"]}])
			_eco("cam", "add_trauma", [0.18])
			_eco("chars", "trigger_contestant_reaction", [active_idx, "defeated", 2.8])
			_eco("chars", "trigger_contestant_reaction", [heist_target_idx, str(victim.get("emote_id", "cheering")), 3.0])
			_eco("led", "show_title", ["ASSALTO FRACASSOU!", "%s DEFENDEU E GANHOU +R$ 25.000!" % victim["name"], Color("#ef4444")])
			lbl_explanation_banner.text = "FALHOU O ROUBO! Certa: %s) %s. %s ganhou +R$ 25.000 de defesa!" % [GameConfig.LETTERS[ans], str(current_q["options"][ans]), victim["name"]]
			explanation_banner.visible = true
			_eco("voz", "speak", ["O feitiço virou contra o feiticeiro! %s errou o roubo e %s ganhou R$ 25.000 por defender o cofre! A resposta certa era %s." % [p["name"], victim["name"], str(current_q["options"][ans])], _get_host_name().to_upper(), "hype"])
	else:
		if is_correct:
			p["correct_count"] = int(p["correct_count"]) + 1
			p["balance"] = int(p["balance"]) + 60000
			_sync_all_vip_plaques(active_idx)
			_show_money_toast("+R$ 60.000 PARA %s!" % str(p["name"]).to_upper(), Color("#4ade80"))
			_eco("stage", "set_mood", ["correct"])
			_eco("stage", "burst_confetti", [false])
			_eco("voz", "play_sfx", ["correct"])
			_eco("chars", "trigger_contestant_reaction", [active_idx, "cheering", 2.6])
			_eco("led", "show_title", ["NA CONTA!", "%s GARANTIU +R$ 60.000!" % p["name"], Color("#22c55e")])
			lbl_explanation_banner.text = "CERTA RESPOSTA! +R$ 60.000 no cofre de %s! %s" % [p["name"], exp_txt]
			explanation_banner.visible = true
			_eco("voz", "speak", ["Jogada segura e certeira! %s acertou e colocou R$ 60.000 limpos no cofre!" % p["name"], _get_host_name().to_upper(), "celebrate"])
		else:
			_eco("stage", "set_mood", ["wrong"])
			_eco("voz", "play_sfx", ["wrong"])
			_eco("chars", "trigger_contestant_reaction", [active_idx, "defeated", 2.6])
			_eco("led", "show_title", ["PASSOU PERTO!", "CERTA: %s — %s" % [GameConfig.LETTERS[ans], str(current_q["options"][ans])], Color("#ef4444")])
			lbl_explanation_banner.text = "Resposta certa: %s) %s. %s" % [GameConfig.LETTERS[ans], str(current_q["options"][ans]), exp_txt]
			explanation_banner.visible = true
			_eco("voz", "speak", ["Não foi dessa vez, %s! A resposta certa era %s." % [p["name"], str(current_q["options"][ans])], _get_host_name().to_upper(), "normal"])

	await _wait_manual_advance("Próximo participante do Roubo do Cofre")
	if tok != _session_token:
		return

	phase = "walking_out"
	game_hud.visible = false
	_eco("stage", "set_follow_spotlight_node", [chars.contestants[active_idx]["container"]])
	_eco("cam", "set_preset", ["walk_track", {"actor_node": chars.contestants[active_idx]["container"]}])
	_eco("chars", "walk_contestant_back_to_vip", [active_idx, happy_walk])
	await chars.walk_completed
	_eco("stage", "clear_follow_spotlight", [])
	if tok != _session_token:
		return
	await _run_heist_turn(heist_turn_idx + 1, tok)


# =============================================================================
# MINIGAME 3: DUELO X1 MATA-MATA (10 PERGUNTAS PRA CADA 1 — QUEM PERDE ZERA!)
# =============================================================================
func _start_x1_minigame(tok: int) -> void:
	if tok != _session_token:
		return
	x1_turn_idx = 0
	x1_questions_per_player = 10
	await _run_x1_turn(0, tok)


func _run_x1_turn(p_idx: int, tok: int) -> void:
	if tok != _session_token:
		return
	while p_idx < players.size() and not _is_slot_playing(p_idx):
		p_idx += 1
	if p_idx >= players.size():
		await _show_final_podium()
		return

	x1_turn_idx = p_idx
	x1_challenger_idx = p_idx
	active_idx = p_idx
	x1_scores = [0, 0]
	x1_answered = [0, 0]
	x1_active_slot = 0
	x1_sudden_death = false
	eliminated_opts.clear()
	selected_opt = -1

	var p: Dictionary = players[p_idx]
	var chair: Dictionary = stage.vip_chairs[p_idx]

	phase = "walking_in"
	mp_reveal_answer = -1
	mp_status_banner = "%s está indo escolher seu adversário no X1!" % p["name"]
	_broadcast_mp_state()
	game_hud.visible = false
	_sync_all_vip_plaques(p_idx)
	_eco("stage", "set_mood", ["duel_x1"])
	_eco("voz", "set_bgm_mood", ["studio"])
	_eco("voz", "play_sfx", ["walk"])
	_eco("stage", "trigger_audience_cheer", [2.4])
	_eco("led", "show_title", ["DUELO X1 MATA-MATA!", "DESAFIANTE: %s • ESCOLHA SEU ADVERSÁRIO!" % p["name"], Color("#ef4444")])

	_eco("chars", "face_host_toward", [chair["seat_anchor"]])
	_eco("chars", "trigger_host_gesture", ["pointing_forward", 2.2])
	_eco("chars", "trigger_all_vip_reaction", [p_idx, "clapping", 2.8])
	_eco("stage", "set_follow_spotlight_node", [chars.contestants[p_idx]["container"]])
	_eco("cam", "set_preset", ["walk_track", {"actor_node": chars.contestants[p_idx]["container"]}])
	_eco("voz", "speak", ["{grito}Vem pro centro da arena, %s! {300}{hype}São %d perguntas no X1. {300}{ironia}Escolhe bem quem você vai irritar hoje!" % [p["name"], x1_questions_per_player], _get_host_name().to_upper(), "hype"])

	_eco("chars", "walk_contestant_to_hot_seat", [p_idx])
	await chars.walk_completed
	_eco("stage", "clear_follow_spotlight", [])
	if tok != _session_token or phase != "walking_in":
		return

	phase = "x1_setup"
	_eco("cam", "set_preset", ["duel"])

	if bool(p["is_bot"]):
		await get_tree().create_timer(1.0).timeout
		if tok != _session_token:
			return
		var best_opp := -1
		var max_b := -1
		for i in range(players.size()):
			if i != p_idx and _is_slot_playing(i) and int(players[i]["balance"]) > max_b:
				max_b = int(players[i]["balance"])
				best_opp = i
		if best_opp < 0:
			best_opp = (p_idx + 1) % players.size()
		x1_opponent_idx = best_opp
		await _begin_x1_match(tok)
		return

	_open_x1_setup_modal(p, tok)


func _open_x1_setup_modal(p: Dictionary, tok: int) -> void:
	mp_x1_start_tok = tok
	x1_opponent_idx = -1
	var max_b := -1
	for i in range(players.size()):
		if i != x1_challenger_idx and _is_slot_playing(i) and int(players[i]["balance"]) > max_b:
			max_b = int(players[i]["balance"])
			x1_opponent_idx = i
	if x1_opponent_idx < 0:
		for i in range(players.size()):
			if i != x1_challenger_idx and _is_slot_playing(i):
				x1_opponent_idx = i
				break
	if x1_opponent_idx < 0:
		x1_opponent_idx = (x1_challenger_idx + 1) % players.size()

	_clear_modal()
	_add_modal_title("MINIGAME 2: DUELO X1 MATA-MATA", Color("#ef4444"), 14)
	_add_modal_title("%s, escolha quem você vai desafiar no X1!" % p["name"], Color.WHITE, 21)
	_add_modal_title("Regra: 10 perguntas pra cada 1 • Empate = Morte Súbita • Quem perder ZERA o cofre e o vencedor leva o prêmio!", Color("#fef08a"), 13)

	var opp_grid := GridContainer.new()
	opp_grid.columns = 2
	opp_grid.add_theme_constant_override("h_separation", 8)
	opp_grid.add_theme_constant_override("v_separation", 6)
	modal_box.add_child(opp_grid)

	var opp_btns: Array[Button] = []
	var opp_ids: Array[int] = []
	for i in range(players.size()):
		if i == x1_challenger_idx or not _is_slot_playing(i):
			continue
		var fp: Dictionary = players[i]
		var ob := Button.new()
		ob.text = "%s — Cofre: %s" % [fp["name"], GameConfig.format_money(int(fp["balance"]))]
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ob.custom_minimum_size = Vector2(0, 40)
		var is_sel := (i == x1_opponent_idx)
		_style_button(ob, Color("#dc2626") if is_sel else Color("#17192b"), Color("#991b1b"), Color("#fef08a") if is_sel else fp["color"], Color.WHITE, 14)
		opp_btns.append(ob)
		opp_ids.append(i)
		opp_grid.add_child(ob)

	for b_idx in range(opp_btns.size()):
		var b_cap := b_idx
		opp_btns[b_idx].pressed.connect(func():
			x1_opponent_idx = opp_ids[b_cap]
			_eco("voz", "play_sfx", ["select"])
			for k in range(opp_btns.size()):
				var sel := (k == b_cap)
				var col: Color = players[opp_ids[k]]["color"]
				_style_button(opp_btns[k], Color("#dc2626") if sel else Color("#17192b"), Color("#991b1b"), Color("#fef08a") if sel else col, Color.WHITE, 14)
		)

	var len_row := HBoxContainer.new()
	len_row.alignment = BoxContainer.ALIGNMENT_CENTER
	len_row.add_theme_constant_override("separation", 10)
	modal_box.add_child(len_row)

	var len_lbl := Label.new()
	len_lbl.text = "Perguntas por jogador:"
	len_lbl.add_theme_font_size_override("font_size", 13)
	len_lbl.add_theme_color_override("font_color", Color("#93c5fd"))
	len_row.add_child(len_lbl)

	var btn_10 := Button.new()
	btn_10.text = "10 perguntas cada (Padrão)"
	var btn_5 := Button.new()
	btn_5.text = "5 perguntas cada (Rápido)"
	_style_button(btn_10, Color("#21c25e") if x1_questions_per_player == 10 else Color("#1e293b"), Color("#334155"), Color("#86efac"), Color("#022c22") if x1_questions_per_player == 10 else Color.WHITE, 12)
	_style_button(btn_5, Color("#21c25e") if x1_questions_per_player == 5 else Color("#1e293b"), Color("#334155"), Color("#86efac"), Color("#022c22") if x1_questions_per_player == 5 else Color.WHITE, 12)
	btn_10.pressed.connect(func():
		x1_questions_per_player = 10
		_style_button(btn_10, Color("#21c25e"), Color("#34d399"), Color("#86efac"), Color("#022c22"), 12)
		_style_button(btn_5, Color("#1e293b"), Color("#334155"), Color("#475569"), Color.WHITE, 12)
	)
	btn_5.pressed.connect(func():
		x1_questions_per_player = 5
		_style_button(btn_5, Color("#21c25e"), Color("#34d399"), Color("#86efac"), Color("#022c22"), 12)
		_style_button(btn_10, Color("#1e293b"), Color("#334155"), Color("#475569"), Color.WHITE, 12)
	)
	len_row.add_child(btn_10)
	len_row.add_child(btn_5)

	var start_x1 := Button.new()
	start_x1.text = "COMEÇAR DUELO X1 AGORA!"
	start_x1.custom_minimum_size = Vector2(0, 48)
	_style_button(start_x1, Color("#dc2626"), Color("#ef4444"), Color("#fef08a"), Color.WHITE, 16)
	start_x1.pressed.connect(func():
		_close_modal()
		_begin_x1_match(tok)
	)
	modal_box.add_child(start_x1)
	_show_modal_animated()
	_broadcast_mp_state()


func _begin_x1_match(tok: int) -> void:
	if tok != _session_token:
		return
	x1_scores = [0, 0]
	x1_answered = [0, 0]
	x1_active_slot = 0
	x1_sudden_death = false

	var p1: Dictionary = players[x1_challenger_idx]
	var p2: Dictionary = players[x1_opponent_idx]
	_eco("voz", "play_sfx", ["suspense"])
	_eco("stage", "set_mood", ["duel_x1"])
	_eco("led", "show_title", ["%s  VS  %s" % [p1["name"], p2["name"]], "DUELO X1 • %d PERGUNTAS PRA CADA • QUEM PERDER ZERA!" % x1_questions_per_player, Color("#ef4444")])
	_eco("chars", "trigger_contestant_reaction", [x1_opponent_idx, "two_hand_wave", 2.2])
	await _speak_and_wait("{grito}Duelo confirmado! {300}{hype}%s contra %s! {300}São %d perguntas para cada um! {300}{suspense}Quem perder... {500}zera o cofre!" % [p1["name"], p2["name"], x1_questions_per_player], "hype")
	if tok != _session_token:
		return
	await _present_x1_question(tok)


func _get_x1_difficulty_for_q(q_index_1based: int, is_sd: bool) -> String:
	if is_sd or q_index_1based >= x1_questions_per_player:
		return "Milhão"
	var ratio: float = float(q_index_1based) / float(max(1, x1_questions_per_player))
	if ratio <= 0.35:
		return "Fácil"
	elif ratio <= 0.65:
		return "Média"
	return "Difícil"


func _present_x1_question(tok: int) -> void:
	if tok != _session_token:
		return
	var p1: Dictionary = players[x1_challenger_idx]
	var p2: Dictionary = players[x1_opponent_idx]
	var cur_player_idx: int = x1_challenger_idx if x1_active_slot == 0 else x1_opponent_idx
	var cur_p: Dictionary = players[cur_player_idx]
	var q_num: int = x1_answered[x1_active_slot] + 1
	var diff_tier := _get_x1_difficulty_for_q(q_num, x1_sudden_death)

	if host_picks_questions:
		var lbl_x1 := "Duelo X1 • %d/%d" % [q_num, x1_questions_per_player]
		current_q = await _await_host_picked_question(diff_tier, str(cur_p["name"]), lbl_x1, tok)
		if tok != _session_token or current_q.is_empty():
			return
	elif _adiantada.get("chave", "") == "x1|%d|%d|%d" % [_session_token, x1_active_slot, q_num] and not x1_sudden_death:
		current_q = _adiantada["q"]
	else:
		current_q = _draw_question(diff_tier)
	_adiantada = {}
	phase = "x1_question"
	selected_opt = -1
	eliminated_opts.clear()
	mp_reveal_answer = -1
	mp_status_banner = ""
	_broadcast_mp_state()

	ladder_panel_wrap.visible = false
	stakes_footer_row.visible = false
	univ_banner.visible = false
	explanation_banner.visible = false

	_sync_all_vip_plaques(cur_player_idx)
	_eco("stage", "set_mood", ["million" if x1_sudden_death else "duel_x1"])
	_eco("voz", "set_bgm_mood", ["million" if x1_sudden_death else "tension"])
	if x1_active_slot == 0:
		_eco("stage", "clear_follow_spotlight", [])
	else:
		var opp_chair: Dictionary = stage.vip_chairs[x1_opponent_idx]
		_eco("stage", "set_follow_spotlight_point", [opp_chair["seat_anchor"] + Vector3(0.0, 0.85, 0.0)])
	_focus_answer_closeup_on(cur_player_idx)

	_eco("led", "show_x1_duel", [
		p1["name"], x1_scores[0], p1["color"],
		p2["name"], x1_scores[1], p2["color"],
		x1_active_slot, q_num, x1_questions_per_player,
		current_q["question"], x1_sudden_death
	])

	_render_x1_hud()
	game_hud.visible = true
	if timer_enabled:
		timer_left = 30.0
		timer_active = true
		lbl_timer.visible = true
		lbl_timer.add_theme_color_override("font_color", Color("#38bdf8"))
	else:
		lbl_timer.visible = false

	_eco("voz", "speak", [_fala_do_x1(current_q), _get_host_name().to_upper(), "tension" if x1_sudden_death else "normal"])
	_preparar_x1()

	if bool(cur_p["is_bot"]):
		await get_tree().create_timer(1.4).timeout
		if tok == _session_token and phase == "x1_question":
			var ans: int = int(current_q["answer"])
			var acc := 0.78 if diff_tier == "Fácil" else (0.65 if diff_tier == "Média" else (0.52 if diff_tier == "Difícil" else 0.42))
			var pick: int = ans if randf() < acc else randi() % 4
			_resolve_x1_answer(pick)


func _render_x1_hud() -> void:
	var p1: Dictionary = players[x1_challenger_idx]
	var p2: Dictionary = players[x1_opponent_idx]
	var q_num: int = maxi(1, int(x1_answered[x1_active_slot]) + (0 if phase == "result" else 1))
	var diff_tier := _get_x1_difficulty_for_q(q_num, x1_sudden_death)
	var role_tag := "Desafiante" if x1_active_slot == 0 else "Adversário"
	var sd_txt := "MORTE SÚBITA" if x1_sudden_death else ("Pergunta %d/%d" % [q_num, x1_questions_per_player])
	lbl_active_player.text = "%s  •  %s %d x %d %s" % [
		role_tag, p1["name"], x1_scores[0], x1_scores[1], p2["name"]
	]
	lbl_diff_badge.text = "Dificuldade: %s" % diff_tier
	lbl_diff_badge.add_theme_color_override("font_color", GameConfig.get_difficulty_color(diff_tier))
	lbl_q_meta.text = "%s • %s" % [current_q["category"], sd_txt]
	lbl_question.text = str(current_q["question"])

	var opts: Array = current_q["options"]
	for i in range(4):
		var b := opt_buttons[i]
		b.text = str(opts[i])
		b.disabled = false
		if i < opt_num_labels.size():
			opt_num_labels[i].add_theme_color_override("font_color", UiKit.GOLD)
		_style_tv_option_button(b, Color("#2563eb"), Color("#3b82f6"), Color("#93c5fd"), Color.WHITE)


func _on_x1_option_clicked(opt_idx: int) -> void:
	if phase != "x1_question":
		return
	_eco("voz", "play_sfx", ["select"])
	_resolve_x1_answer(opt_idx)


func _resolve_x1_answer(chosen_idx: int) -> void:
	var tok := _session_token
	timer_active = false
	phase = "result"

	var cur_player_idx: int = x1_challenger_idx if x1_active_slot == 0 else x1_opponent_idx
	var cur_p: Dictionary = players[cur_player_idx]
	var p1: Dictionary = players[x1_challenger_idx]
	var p2: Dictionary = players[x1_opponent_idx]
	var ans: int = int(current_q["answer"])
	var is_correct := (chosen_idx == ans)
	var exp_txt: String = str(current_q.get("explanation", "")).strip_edges()

	selected_opt = chosen_idx
	var fala_res := _fala_resultado_x1(is_correct)
	historico.respondeu(cur_player_idx, is_correct, 0, false)
	x1_answered[x1_active_slot] += 1
	if is_correct:
		x1_scores[x1_active_slot] += 1
		cur_p["correct_count"] = int(cur_p["correct_count"]) + 1
	mp_reveal_answer = ans
	mp_status_banner = ("PONTO PARA %s! (%d x %d)" % [cur_p["name"], x1_scores[0], x1_scores[1]]) if is_correct else ("Errou. A certa era a letra %s" % GameConfig.LETTERS[ans])
	_broadcast_mp_state()

	for i in range(4):
		var b := opt_buttons[i]
		b.disabled = true
		if i == ans:
			_style_tv_option_button(b, Color("#059669"), Color("#059669"), Color("#34d399"), Color.WHITE)
		elif i == chosen_idx:
			_style_tv_option_button(b, Color("#991b1b"), Color("#991b1b"), Color("#f87171"), Color.WHITE)

	if is_correct:
		_eco("voz", "play_sfx", ["correct"])
		_eco("stage", "set_mood", ["correct"])
		_eco("stage", "trigger_crowd_cheer", [2.0])
		_eco("chars", "trigger_contestant_reaction", [cur_player_idx, "cheering", 2.0])
		lbl_explanation_banner.text = "PONTO PARA %s! Placar X1: %s %d x %d %s  •  %s" % [
			str(cur_p["name"]).to_upper(), p1["name"], x1_scores[0], x1_scores[1], p2["name"], exp_txt
		]
		_eco("voz", "speak", [fala_res, _get_host_name().to_upper(), "celebrate" if is_correct else "normal"])
	else:
		_eco("voz", "play_sfx", ["wrong"])
		_eco("stage", "set_mood", ["wrong"])
		_eco("stage", "trigger_crowd_gasp", [2.0])
		_eco("chars", "trigger_contestant_reaction", [cur_player_idx, "defeated", 2.0])
		lbl_explanation_banner.text = "ERROU! Certa: %s) %s. Placar X1: %s %d x %d %s" % [
			GameConfig.LETTERS[ans], str(current_q["options"][ans]), p1["name"], x1_scores[0], x1_scores[1], p2["name"]
		]
		_eco("voz", "speak", [fala_res, _get_host_name().to_upper(), "celebrate" if is_correct else "normal"])
	explanation_banner.visible = true

	# Verifica se ambos completaram a rodada atual (slot 1 acabou de responder)
	var duel_over := false
	var enter_sd := false
	if x1_active_slot == 1 and x1_answered[0] >= x1_questions_per_player and x1_answered[1] >= x1_questions_per_player:
		if x1_scores[0] != x1_scores[1]:
			duel_over = true
		else:
			enter_sd = true

	var next_label := "Ver Resultado Final do X1" if duel_over else ("Ir para Morte Súbita!" if enter_sd else ("Próxima vez: %s" % (p2["name"] if x1_active_slot == 0 else p1["name"])))
	await _wait_manual_advance(next_label)
	if tok != _session_token:
		return

	if duel_over:
		await _finish_x1_duel(tok)
	else:
		if enter_sd:
			x1_sudden_death = true
			_eco("voz", "play_sfx", ["suspense"])
			_show_money_toast("EMPATE! MORTE SÚBITA NO X1!", Color("#facc15"))
		x1_active_slot = 1 - x1_active_slot
		await _present_x1_question(tok)


func _finish_x1_duel(tok: int) -> void:
	if tok != _session_token:
		return
	phase = "result"
	game_hud.visible = false
	_eco("stage", "clear_follow_spotlight", [])

	var challenger_won: bool = (int(x1_scores[0]) > int(x1_scores[1]))
	var winner_idx: int = x1_challenger_idx if challenger_won else x1_opponent_idx
	var loser_idx: int = x1_opponent_idx if challenger_won else x1_challenger_idx
	var winner: Dictionary = players[winner_idx]
	var loser: Dictionary = players[loser_idx]

	var lost_points: int = int(loser["balance"])
	loser["balance"] = 0
	var reward: int = max(lost_points, 100000)
	winner["balance"] = int(winner["balance"]) + reward
	winner["x1_wins"] = int(winner["x1_wins"]) + 1
	historico.somar(winner_idx, "x1_vitorias")
	historico.somar(loser_idx, "x1_derrotas")

	_sync_all_vip_plaques(winner_idx)
	_eco("stage", "set_mood", ["million"])
	_eco("stage", "burst_confetti", [true])
	_eco("voz", "set_bgm_mood", ["studio"])
	_eco("voz", "play_sfx", ["heist_steal"])
	_eco("cam", "set_preset", ["celebration"])
	_eco("cam", "add_trauma", [0.36])
	_eco("chars", "trigger_contestant_reaction", [winner_idx, str(winner.get("emote_id", "victory")), 3.6])
	_eco("chars", "trigger_contestant_reaction", [loser_idx, "defeated", 3.6])
	_eco("chars", "trigger_host_gesture", ["cheering", 3.2])

	var p1: Dictionary = players[x1_challenger_idx]
	var p2: Dictionary = players[x1_opponent_idx]
	var score_line := "%s %d x %d %s" % [p1["name"], x1_scores[0], x1_scores[1], p2["name"]]
	_eco("led", "show_title", ["%s VENCEU O X1!" % winner["name"], "%s • %s PERDEU TUDO (%s)!" % [score_line, loser["name"], GameConfig.format_money(lost_points)], Color("#facc15")])
	_show_money_toast("%s VENCEU (+%s)! %s ZEROU O COFRE!" % [str(winner["name"]).to_upper(), GameConfig.format_money(reward), str(loser["name"]).to_upper()], Color("#ef4444"))

	_clear_modal()
	_add_modal_title("FIM DO DUELO X1 MATA-MATA!", Color("#ef4444"), 15)
	_add_modal_title("%s VENCEU POR %s!" % [str(winner["name"]).to_upper(), score_line], Color("#fef08a"), 23)
	_add_modal_title("%s perdeu o X1 e perdeu todos os pontos do cofre (%s -> R$ 0)!" % [loser["name"], GameConfig.format_money(lost_points)], Color("#fca5a5"), 15)
	_add_modal_title("%s faturou +%s e agora soma %s!" % [winner["name"], GameConfig.format_money(reward), GameConfig.format_money(int(winner["balance"]))], Color("#4ade80"), 16)

	var cont_btn := Button.new()
	cont_btn.text = "Próximo Desafiante do Duelo X1 (Espaço)" if x1_turn_idx + 1 < players.size() else "Encerrar Duelo X1 (Espaço)"
	cont_btn.custom_minimum_size = Vector2(0, 44)
	_style_button(cont_btn, Color("#21c25e"), Color("#34d399"), Color("#86efac"), Color("#022c22"), 15)
	cont_btn.pressed.connect(_trigger_manual_advance)
	modal_box.add_child(cont_btn)
	_show_modal_animated()

	_eco("voz", "speak", ["Fim de papo no Duelo X1! %s venceu %s por %d a %d! Com a derrota, %s perdeu os pontos e zerou o cofre, enquanto %s faturou %s!" % [
		winner["name"], loser["name"], max(x1_scores[0], x1_scores[1]), min(x1_scores[0], x1_scores[1]),
		loser["name"], winner["name"], GameConfig.format_money(reward)
	], _get_host_name().to_upper(), "celebrate"])

	await _wait_manual_advance("Continuar")
	_close_modal()
	if tok != _session_token:
		return

	phase = "walking_out"
	_eco("stage", "set_follow_spotlight_node", [chars.contestants[x1_challenger_idx]["container"]])
	_eco("cam", "set_preset", ["walk_track", {"actor_node": chars.contestants[x1_challenger_idx]["container"]}])
	_eco("chars", "walk_contestant_back_to_vip", [x1_challenger_idx, challenger_won])
	await chars.walk_completed
	_eco("stage", "clear_follow_spotlight", [])
	if tok != _session_token:
		return
	await _run_x1_turn(x1_turn_idx + 1, tok)


# =============================================================================
# MINIGAME 4: GRANDE FINAL TUDO OU NADA (3 RODADAS DE APOSTA SECRETA — 2x)
# =============================================================================
func _start_finale_minigame(tok: int) -> void:
	if tok != _session_token:
		return
	_eco("chars", "reset_all_to_vip", [])
	finale_round = 1
	await _run_finale_round(1, tok)


func _run_finale_round(round_num: int, tok: int) -> void:
	if tok != _session_token:
		return
	if round_num > 3:
		await _show_final_podium()
		return

	finale_round = round_num
	finale_wagers.clear()
	finale_answers.clear()
	var diff_tier := "Média" if round_num == 1 else ("Difícil" if round_num == 2 else "Milhão")
	var mult := 2 if round_num == 3 else 1
	current_q = _draw_question(diff_tier)

	phase = "finale_wager"
	game_hud.visible = false
	_eco("stage", "set_mood", ["million" if round_num == 3 else "finale"])
	_eco("voz", "set_bgm_mood", ["million" if round_num == 3 else "tension"])
	_eco("cam", "set_preset", ["vip_gallery"])

	var cat_name := str(current_q["category"])
	_eco("led", "show_title", [
		"RODADA %d/3 • %s" % [round_num, cat_name.to_upper()],
		"RODADA FINAL VALENDO DOBRO (2x)!" if mult == 2 else ("TEMA REVELADO • NÍVEL %s • FAÇAM SUAS APOSTAS!" % diff_tier.to_upper()),
		Color("#facc15") if mult == 2 else Color("#ec4899")
	])

	var pct_choices := [0.25, 0.50, 0.75, 1.0]
	var pct_labels := ["25%", "50%", "75%", "ALL-IN"]
	var chosen_pct := {}

	for i in range(players.size()):
		var base_bank: int = max(40000, int(players[i]["balance"]))
		var default_p: float = 0.50 if not bool(players[i]["is_bot"]) else pct_choices[randi() % pct_choices.size()]
		chosen_pct[i] = default_p
		finale_wagers[i] = int(round(float(base_bank) * default_p))

	_clear_modal()
	_add_modal_title("GRANDE FINAL TUDO OU NADA — RODADA %d DE 3 %s" % [round_num, "(DOBRO 2x!)" if mult == 2 else ""], Color("#facc15") if mult == 2 else Color("#ec4899"), 15)
	_add_modal_title("Tema: %s  •  Nível: %s" % [cat_name, diff_tier], Color.WHITE, 22)
	_add_modal_title("Quem estiver com R$ 0 recebe R$ 40.000 de crédito de virada para apostar!", Color("#93c5fd"), 12)

	for i in range(players.size()):
		var fp: Dictionary = players[i]
		var base_bank: int = max(40000, int(fp["balance"]))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		modal_box.add_child(row)

		var nlbl := Label.new()
		nlbl.text = "%s (%s)" % [fp["name"], GameConfig.format_money(int(fp["balance"]))]
		nlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nlbl.add_theme_font_size_override("font_size", 14)
		nlbl.add_theme_color_override("font_color", fp["color"])
		row.add_child(nlbl)

		if bool(fp["is_bot"]):
			var bl := Label.new()
			bl.text = "Aposta definida: %s " % GameConfig.format_money(int(finale_wagers[i]))
			bl.add_theme_color_override("font_color", Color("#fde047"))
			row.add_child(bl)
		else:
			var wbtns: Array[Button] = []
			for p_i in range(pct_choices.size()):
				var wb := Button.new()
				var amt := int(round(float(base_bank) * pct_choices[p_i]))
				wb.text = "%s (%s)" % [pct_labels[p_i], GameConfig.format_money(amt)]
				_style_button(wb, Color("#ec4899") if p_i == 1 else Color("#1e293b"), Color("#334155"), Color("#facc15") if p_i == 3 else Color("#475569"), Color.WHITE, 11)
				wbtns.append(wb)
				var i_cap := i
				var pi_cap := p_i
				var amt_cap := amt
				wb.pressed.connect(func():
					finale_wagers[i_cap] = amt_cap
					_eco("voz", "play_sfx", ["select"])
					for k in range(wbtns.size()):
						var sel := (k == pi_cap)
						_style_button(wbtns[k], Color("#ec4899") if sel else Color("#1e293b"), Color("#334155"), Color("#facc15") if k == 3 else Color("#475569"), Color.WHITE, 11)
				)
				row.add_child(wb)

	var lock_btn := Button.new()
	lock_btn.text = "TRAVAR APOSTAS E REVELAR A PERGUNTA!"
	lock_btn.custom_minimum_size = Vector2(0, 46)
	_style_button(lock_btn, Color("#eab308"), Color("#facc15"), Color("#fef08a"), Color("#0f172a"), 15)
	lock_btn.pressed.connect(func():
		_eco("voz", "play_sfx", ["wager_lock"])
		_close_modal()
		_open_finale_answer_modal(round_num, mult, tok)
	)
	modal_box.add_child(lock_btn)
	_show_modal_animated()

	var wager_line := "Rodada %d do Tudo ou Nada! O tema é %s, nível %s! %s Façam suas apostas na mesa!" % [
		round_num, cat_name, diff_tier, "Atenção: esta última rodada vale o dobro!" if mult == 2 else ""
	]
	_eco("voz", "speak", [wager_line, _get_host_name().to_upper(), "hype"])


func _open_finale_answer_modal(round_num: int, mult: int, tok: int) -> void:
	if tok != _session_token:
		return
	phase = "finale_answer"
	_eco("cam", "set_preset", ["led_close"])

	var w_info: Array = []
	for i in range(players.size()):
		var w := int(finale_wagers[i])
		var base_b: int = max(40000, int(players[i]["balance"]))
		w_info.append({
			"name": players[i]["name"],
			"color": players[i]["color"],
			"wager_text": GameConfig.format_money(w),
			"tag": "ALL-IN!" if w >= base_b else ("2x!" if mult == 2 else ""),
		})
	stage.led_wall.show_finale_wagers(round_num, current_q["category"], current_q["difficulty"], mult, w_info)

	var ans: int = int(current_q["answer"])
	for i in range(players.size()):
		if bool(players[i]["is_bot"]):
			finale_answers[i] = ans if randf() < 0.62 else randi() % 4
		else:
			finale_answers[i] = 0

	_clear_modal()
	_add_modal_title("RODADA %d/3 • %s • %s" % [round_num, str(current_q["category"]).to_upper(), "VALENDO DOBRO 2x!" if mult == 2 else "TUDO OU NADA"], Color("#facc15"), 14)
	_add_modal_title(str(current_q["question"]), Color.WHITE, 19)

	var opts: Array = current_q["options"]
	var opt_preview := GridContainer.new()
	opt_preview.columns = 2
	opt_preview.add_theme_constant_override("h_separation", 10)
	opt_preview.add_theme_constant_override("v_separation", 4)
	modal_box.add_child(opt_preview)
	for o_i in range(4):
		var ol := Label.new()
		ol.text = "%s) %s" % [GameConfig.LETTERS[o_i], str(opts[o_i])]
		ol.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ol.add_theme_font_size_override("font_size", 14)
		ol.add_theme_color_override("font_color", Color("#fef08a"))
		opt_preview.add_child(ol)

	for i in range(players.size()):
		var fp: Dictionary = players[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		modal_box.add_child(row)

		var nlbl := Label.new()
		nlbl.text = "%s (aposta %s)" % [fp["name"], GameConfig.format_money(int(finale_wagers[i]))]
		nlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nlbl.add_theme_font_size_override("font_size", 14)
		nlbl.add_theme_color_override("font_color", fp["color"])
		row.add_child(nlbl)

		if bool(fp["is_bot"]):
			var bl := Label.new()
			bl.text = "Resposta travada "
			bl.add_theme_color_override("font_color", Color("#94a3b8"))
			row.add_child(bl)
		else:
			var abtns: Array[Button] = []
			for o_i in range(4):
				var ab := Button.new()
				ab.text = GameConfig.LETTERS[o_i]
				ab.custom_minimum_size = Vector2(40, 32)
				_style_button(ab, Color("#21c25e") if o_i == 0 else Color("#1e293b"), Color("#334155"), Color("#475569"), Color("#022c22") if o_i == 0 else Color.WHITE, 13)
				abtns.append(ab)
				var i_cap := i
				var o_cap := o_i
				ab.pressed.connect(func():
					finale_answers[i_cap] = o_cap
					for k in range(4):
						var sel := (k == o_cap)
						_style_button(abtns[k], Color("#21c25e") if sel else Color("#1e293b"), Color("#334155"), Color("#475569"), Color("#022c22") if sel else Color.WHITE, 13)
				)
				row.add_child(ab)

	var rev_btn := Button.new()
	rev_btn.text = "REVELAR RESPOSTA E ACERTAR AS CONTAS!"
	rev_btn.custom_minimum_size = Vector2(0, 46)
	_style_button(rev_btn, Color("#21c25e"), Color("#34d399"), Color("#86efac"), Color("#022c22"), 15)
	rev_btn.pressed.connect(func():
		_close_modal()
		_resolve_finale_round(round_num, mult, tok)
	)
	modal_box.add_child(rev_btn)
	_show_modal_animated()

	var read_opts: Array[String] = [str(current_q["question"])]
	for o_i in range(4):
		read_opts.append("Letra %s, %s." % [GameConfig.LETTERS[o_i], str(opts[o_i])])
	_eco("voz", "speak", ["Apostas travadas! Lá vai a pergunta: " + " ".join(read_opts), _get_host_name().to_upper(), "tension"])


func _resolve_finale_round(round_num: int, mult: int, tok: int) -> void:
	if tok != _session_token:
		return
	phase = "result"
	var ans: int = int(current_q["answer"])
	var ans_txt: String = str(current_q["options"][ans])
	var exp_txt: String = str(current_q.get("explanation", "")).strip_edges()

	var winners: Array[String] = []
	var summary_lines: Array[String] = []
	for i in range(players.size()):
		var p: Dictionary = players[i]
		var w: int = int(finale_wagers[i])
		var pick: int = int(finale_answers[i])
		if pick == ans:
			var win_val: int = w * mult
			p["balance"] = int(p["balance"]) + win_val
			p["correct_count"] = int(p["correct_count"]) + 1
			if win_val > int(p["biggest_wager_win"]):
				p["biggest_wager_win"] = win_val
			winners.append(str(p["name"]))
			summary_lines.append("%s (%s): +%s  ->  %s" % [p["name"], GameConfig.LETTERS[pick], GameConfig.format_money(win_val), GameConfig.format_money(int(p["balance"]))])
			_eco("chars", "trigger_contestant_reaction", [i, "victory", 3.2])
		else:
			p["balance"] = max(0, int(p["balance"]) - w)
			summary_lines.append("%s (%s): -%s  ->  %s" % [p["name"], GameConfig.LETTERS[pick], GameConfig.format_money(w), GameConfig.format_money(int(p["balance"]))])
			_eco("chars", "trigger_contestant_reaction", [i, "defeated", 3.0])

	_sync_all_vip_plaques(-1)
	_eco("cam", "set_preset", ["celebration"])
	_eco("stage", "set_mood", ["correct" if not winners.is_empty() else "wrong"])
	if not winners.is_empty():
		_eco("stage", "burst_confetti", [mult == 2])
		_eco("voz", "play_sfx", ["million" if mult == 2 else "correct"])
	else:
		_eco("voz", "play_sfx", ["wrong"])

	_eco("led", "show_title", ["CERTA: %s — %s" % [GameConfig.LETTERS[ans], ans_txt], "%d AMIGOS ACERTARAM A APOSTA!" % winners.size(), Color("#22c55e") if not winners.is_empty() else Color("#ef4444")])

	_clear_modal()
	_add_modal_title("RESULTADO DA RODADA %d/3" % round_num, Color("#facc15"), 15)
	_add_modal_title("Resposta certa: %s) %s" % [GameConfig.LETTERS[ans], ans_txt], Color("#4ade80"), 20)
	if not exp_txt.is_empty():
		_add_modal_title(exp_txt, Color("#cbd5e1"), 13)
	for sl in summary_lines:
		var lbl := Label.new()
		lbl.text = sl
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", Color("#86efac") if sl.begins_with("") else Color("#fca5a5"))
		modal_box.add_child(lbl)

	var next_btn := Button.new()
	next_btn.text = "IR PARA O GRANDE PÓDIO! (Espaço)" if round_num == 3 else ("RODADA %d/3 (Espaço)" % (round_num + 1))
	next_btn.custom_minimum_size = Vector2(0, 44)
	_style_button(next_btn, Color("#21c25e"), Color("#34d399"), Color("#86efac"), Color("#022c22"), 15)
	next_btn.pressed.connect(_trigger_manual_advance)
	modal_box.add_child(next_btn)
	_show_modal_animated()

	var win_speech := ("Acertaram a aposta: %s!" % ", ".join(winners)) if not winners.is_empty() else "Ninguém acertou essa! Os cofres tremeram!"
	_eco("voz", "speak", ["A resposta certa é letra %s, %s! %s" % [GameConfig.LETTERS[ans], ans_txt, win_speech], _get_host_name().to_upper(), "celebrate" if not winners.is_empty() else "normal"])

	await _wait_manual_advance("Continuar")
	_close_modal()
	if tok != _session_token:
		return
	await _run_finale_round(round_num + 1, tok)


# =============================================================================
# GRANDE PÓDIO FINAL DA TEMPORADA & PRÊMIOS ESTILO BRAIN SHOW
# =============================================================================
func _show_final_podium() -> void:
	phase = "podium"
	game_hud.visible = false
	_eco("chars", "reset_all_to_vip", [])
	_eco("stage", "set_mood", ["million"])
	_eco("stage", "burst_confetti", [true])
	_eco("voz", "set_bgm_mood", ["studio"])
	_eco("cam", "set_preset", ["podium"])

	var ranked: Array = []
	for i in range(players.size()):
		if _is_slot_playing(i):
			ranked.append(players[i])
	if ranked.is_empty():
		ranked = players.duplicate()
	ranked.sort_custom(func(a, b): return int(a["balance"]) > int(b["balance"]) or (int(a["balance"]) == int(b["balance"]) and int(a["correct_count"]) > int(b["correct_count"])))
	var champ: Dictionary = ranked[0]
	_resumo_partida = historico.fechar(ranked, _get_host_name())
	_broadcast_mp_state()

	_sync_all_vip_plaques(int(champ["id"]))
	_eco("led", "show_podium", [ranked])
	_eco("voz", "play_sfx", ["million"])
	_eco("chars", "trigger_host_gesture", ["cheering", 4.0])
	_eco("chars", "trigger_all_vip_reaction", [-1, "victory", 4.0])
	var top3: Array[int] = []
	for rp in ranked.slice(0, 3):
		top3.append(players.find(rp))
	_eco("chars", "stage_podium", [top3])
	for k in range(top3.size()):
		_eco("chars", "trigger_contestant_reaction", [top3[k], str(players[top3[k]].get("emote_id", "victory")) if k == 0 else "clapping", 6.0])

	_clear_modal()
	_place_modal("lado")
	_add_modal_title("Fim de temporada", Color("#facc15"), 14)
	_add_modal_title("%s venceu!" % str(champ["name"]), Color.WHITE, 30)

	_add_rank_rows(ranked, true)

	_mostrar_titulos(_resumo_partida)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	modal_box.add_child(row)

	var again := Button.new()
	again.text = "Jogar de novo"
	_style_button(again, Color("#21c25e"), Color("#34d399"), Color("#86efac"), Color("#022c22"), 15)
	again.pressed.connect(func(): _start_season(false))
	row.add_child(again)

	var back := Button.new()
	back.text = "Menu principal"
	_style_button(back, Color("#1e293b"), Color("#334155"), Color("#94a3b8"), Color.WHITE, 14)
	back.pressed.connect(_show_title_screen)
	row.add_child(back)

	var ver := Button.new()
	ver.text = "Histórico"
	_style_button(ver, Color("#1e293b"), Color("#334155"), Color("#94a3b8"), Color.WHITE, 14)
	ver.pressed.connect(_abrir_historico)
	row.add_child(ver)

	_show_modal_animated()
	_eco("voz", "play_sfx", ["ovation"])
	_eco("voz", "speak", ["{suspense}E o campeão da noite... {700}{sussurro}com %s no cofre... {1000}{grito}é %s! {350}{vitoria}De pé, auditório! {300}" % [GameConfig.format_money(int(champ["balance"])), champ["name"]] + _fala_dos_titulos(_resumo_partida) + "{hype}Muito obrigado, Brasil, e até o próximo Show do Buiu!", _get_host_name().to_upper(), "celebrate"])


# =============================================================================
# UTILITÁRIOS DE MODAL E AVANÇO MANUAL
# =============================================================================
## Posição da janela: "centro" escurece o palco; "baixo" e "lado" deixam os bonecos aparecendo
func _place_modal(where: String) -> void:
	if modal_center == null:
		return
	modal_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_backdrop.color.a = 0.62
	match where:
		"baixo":
			modal_center.anchor_top = 0.55
			modal_center.anchor_bottom = 0.93
			modal_backdrop.color.a = 0.20
		"rodape":
			modal_center.anchor_top = 0.785
			modal_backdrop.color.a = 0.12
		"lado":
			modal_center.anchor_right = 0.44
			modal_backdrop.color.a = 0.0


## Recordes batidos e títulos da noite, embaixo da classificação
func _mostrar_titulos(resumo: Dictionary) -> void:
	for rec in resumo.get("recordes", []):
		_add_modal_title("Novo recorde! %s: %s (%s)" % [rec["titulo"], rec["nome"], rec["detalhe"]], Color("#facc15"), 14)
	for t in resumo.get("titulos", []):
		_add_modal_title("%s: %s  •  %s" % [t["titulo"], t["nome"], t["detalhe"]], Color("#f87171") if t["id"] == "pefrio" else Color("#4ade80"), 13)


func _fala_dos_titulos(resumo: Dictionary) -> String:
	var s := ""
	if not resumo.get("recordes", []).is_empty():
		var rec: Dictionary = resumo["recordes"][0]
		s += "{grito}E tem recorde novo no programa! {250}{hype}%s, de %s! {400}" % [rec["titulo"], rec["nome"]]
	for t in resumo.get("titulos", []):
		if t["id"] == "pefrio":
			s += "{ironia}E o troféu pé-frio da noite vai para... {600}%s! {450}" % t["nome"]
	return s


func _abrir_historico() -> void:
	_eco("voz", "play_sfx", ["ui_click"])
	# Acima das janelas, porque também abre a partir do pódio
	modal_backdrop.get_parent().add_child(TelaHistorico.new(historico))


func _add_rank_rows(ranked: Array, details: bool) -> void:
	for i in range(ranked.size()):
		var rp: Dictionary = ranked[i]
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UiKit.box(Color(1.0, 0.78, 0.24, 0.16) if i == 0 else Color(1, 1, 1, 0.04), 12, UiKit.GOLD if i == 0 else Color.TRANSPARENT, 1 if i == 0 else 0, Vector2(12, 7)))
		modal_box.add_child(row)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 14)
		row.add_child(hb)
		var pos := UiKit.label(hb, str(i + 1), 24, UiKit.GOLD if i == 0 else UiKit.MUTED, 900, true)
		pos.custom_minimum_size.x = 26
		hb.add_child(UiKit.portrait(GameConfig.get_portrait_for_avatar(str(rp["avatar_id"])), Vector2(44, 44), 10, rp["color"], 2))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", -2)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(v)
		UiKit.label(v, str(rp["name"]), 18, UiKit.TEXT, 700)
		if details:
			UiKit.label(v, "%d acertos  •  %d vitórias no X1" % [int(rp["correct_count"]), int(rp["x1_wins"])], 13, UiKit.MUTED, 500)
		var m := UiKit.label(hb, GameConfig.format_money(int(rp["balance"])), 19, UiKit.GOLD if i == 0 else UiKit.TEXT, 800)
		m.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _clear_modal() -> void:
	_place_modal("centro")
	for c in modal_box.get_children():
		c.queue_free()


func _add_modal_title(txt: String, col: Color, sz: int) -> void:
	var l := UiKit.label(modal_box, txt, sz + (5 if sz >= 19 else 2), UiKit.TEXT if sz >= 19 else (UiKit.GOLD if sz == 14 else Color(col, 1.0).lerp(UiKit.TEXT, 0.45)), 800 if sz >= 19 else 600)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _show_modal_animated() -> void:
	modal_backdrop.visible = true
	if modal_card != null:
		modal_card.pivot_offset = modal_card.size * 0.5
		modal_card.scale = Vector2(0.92, 0.92)
		modal_card.modulate.a = 0.0
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(modal_card, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(modal_card, "modulate:a", 1.0, 0.16)
	if narrator != null:
		_eco("voz", "play_sfx", ["whoosh"])


func _close_modal() -> void:
	modal_backdrop.visible = false
	_confirm_yes_cb = Callable()
	_confirm_no_cb = Callable()


var _espera_id: int = 0


func _wait_manual_advance(label_txt: String) -> void:
	_espera_id += 1
	waiting_advance = true
	btn_advance.text = "%s (Espaço)" % label_txt
	btn_advance.visible = not (modal_backdrop.visible and phase in ["splash", "scoreboard"])
	await manual_advance_pressed
	waiting_advance = false
	btn_advance.visible = false


func _trigger_manual_advance() -> void:
	if convidado.ativo:
		convidado.avancar()
		return
	if waiting_advance:
		waiting_advance = false
		btn_advance.visible = false
		manual_advance_pressed.emit()


# =============================================================================
# MULTIPLAYER: o PC mostra o palco e cada amigo joga pelo celular ou navegador
# =============================================================================
func _has_connected_client(slot_idx: int) -> bool:
	if not mp_slots.has(slot_idx):
		return false
	return not str(mp_slots[slot_idx].get("client_id", "")).is_empty()


func _is_slot_playing(slot_idx: int) -> bool:
	if _is_player_host(slot_idx):
		return false
	if not mp_enabled:
		return true
	return _has_connected_client(slot_idx)


func _get_connected_human_count() -> int:
	var n := 0
	for k in mp_slots.keys():
		if not str(mp_slots[k].get("client_id", "")).is_empty():
			n += 1
	return n


func _get_playing_human_count() -> int:
	var n := 0
	for i in range(players.size()):
		if _is_slot_playing(i):
			n += 1
	return n


func _find_slot_by_client_id(cid: String) -> int:
	if cid.is_empty():
		return -1
	for k in mp_slots.keys():
		if str(mp_slots[k].get("client_id", "")) == cid:
			return int(k)
	return -1


func _sync_mp_seat_visibility() -> void:
	if chars == null or chars.contestants.is_empty():
		return
	for i in range(chars.contestants.size()):
		var c: Dictionary = chars.contestants[i]
		var is_h := _is_player_host(i)
		var occupied := (not mp_enabled) or _has_connected_client(i)
		if is_instance_valid(c.get("container")):
			(c["container"] as Node3D).visible = occupied and (not is_h)
		var is_mot: bool = bool(c.get("is_motorized", false))
		stage.set_vip_chair_visible(i, (not is_h) and ((not is_mot) or (not occupied)))


func _build_mp_room_panel(root: Control) -> void:
	mp_room_root = Control.new()
	mp_room_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mp_room_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mp_room_root.visible = false
	root.add_child(mp_room_root)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_top", 62)
	margin.add_theme_constant_override("margin_bottom", 62)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mp_room_root.add_child(margin)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(490, 0)
	card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.03, 0.06, 0.16, 0.94), Color("#facc15"), 18, 2))
	margin.add_child(card)

	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(sc)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 10)
	sc.add_child(col)

	var hdr := Label.new()
	hdr.text = "JOGAR COM OS AMIGOS"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 16)
	hdr.add_theme_color_override("font_color", Color("#fef08a"))
	col.add_child(hdr)

	var sub := Label.new()
	sub.text = "Quem tem o jogo clica em Entrar na sala e digita o código para ver o palco. Quem não tem abre o link no celular."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", Color("#cbd5e1"))
	col.add_child(sub)

	var code_box := PanelContainer.new()
	code_box.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.04, 0.22, 0.95), Color("#a78bfa"), 14, 2))
	col.add_child(code_box)

	var ccol := VBoxContainer.new()
	ccol.add_theme_constant_override("separation", 4)
	code_box.add_child(ccol)

	lbl_mp_status = Label.new()
	lbl_mp_status.text = "Abrindo servidor de salas..."
	lbl_mp_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_mp_status.add_theme_font_size_override("font_size", 12)
	lbl_mp_status.add_theme_color_override("font_color", Color("#86efac"))
	ccol.add_child(lbl_mp_status)

	lbl_mp_code = Label.new()
	lbl_mp_code.text = "BUIU-...."
	lbl_mp_code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_mp_code.add_theme_font_size_override("font_size", 36)
	lbl_mp_code.add_theme_color_override("font_color", Color("#facc15"))
	ccol.add_child(lbl_mp_code)

	lbl_mp_url = Label.new()
	lbl_mp_url.text = "Aguardando link da sala..."
	lbl_mp_url.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_mp_url.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_mp_url.add_theme_font_size_override("font_size", 13)
	lbl_mp_url.add_theme_color_override("font_color", Color("#38bdf8"))
	ccol.add_child(lbl_mp_url)

	var btn_copy := Button.new()
	btn_copy.text = "Copiar o link da sala"
	btn_copy.custom_minimum_size = Vector2(0, 40)
	_style_button(btn_copy, Color("#1d4ed8"), Color("#2563eb"), Color("#93c5fd"), Color.WHITE, 13)
	btn_copy.pressed.connect(_copy_mp_join_url)
	ccol.add_child(btn_copy)

	# Configuração opcional de servidor na nuvem (vazio = servidor local buiu_relay.exe na porta 18770)
	var srv_row := HBoxContainer.new()
	srv_row.add_theme_constant_override("separation", 6)
	col.add_child(srv_row)

	mp_server_edit = LineEdit.new()
	mp_server_edit.placeholder_text = "Outro servidor (opcional)"
	mp_server_edit.text = "" if mp_server_url == "local" else mp_server_url
	mp_server_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	srv_row.add_child(mp_server_edit)

	var btn_srv := Button.new()
	btn_srv.text = "Conectar"
	_style_button(btn_srv, Color("#0f172a"), Color("#1e293b"), Color("#38bdf8"), Color.WHITE, 12)
	btn_srv.pressed.connect(func():
		_trocar_servidor(mp_server_edit.text.strip_edges())
	)
	srv_row.add_child(btn_srv)

	btn_mp_rede = Button.new()
	_style_button(btn_mp_rede, Color("#0f172a"), Color("#1e293b"), Color("#38bdf8"), Color.WHITE, 12)
	btn_mp_rede.pressed.connect(func(): _trocar_servidor("" if mp_server_url == "local" else "local"))
	col.add_child(btn_mp_rede)
	_rotular_rede()

	lbl_mp_host_banner = Label.new()
	lbl_mp_host_banner.text = "APRESENTADOR ATUAL: Buiu (usa a própria skin no palco!)"
	lbl_mp_host_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_mp_host_banner.add_theme_font_size_override("font_size", 12)
	lbl_mp_host_banner.add_theme_color_override("font_color", Color("#fef08a"))
	col.add_child(lbl_mp_host_banner)

	var r_hdr := Label.new()
	r_hdr.text = "Quem está na sala"
	r_hdr.add_theme_font_size_override("font_size", 11)
	r_hdr.add_theme_color_override("font_color", Color("#94a3b8"))
	col.add_child(r_hdr)

	mp_roster_box = VBoxContainer.new()
	mp_roster_box.add_theme_constant_override("separation", 5)
	col.add_child(mp_roster_box)

	btn_mp_start_season = Button.new()
	btn_mp_start_season.text = "Esperando participantes"
	btn_mp_start_season.custom_minimum_size = Vector2(0, 46)
	_style_button(btn_mp_start_season, Color("#21c25e"), Color("#34d399"), Color("#86efac"), Color("#022c22"), 14)
	btn_mp_start_season.pressed.connect(func():
		if _get_playing_human_count() < 2:
			_show_money_toast("Conecte pelo menos 2 participantes além do Apresentador!", Color("#f59e0b"))
			return
		_start_season(false)
	)
	col.add_child(btn_mp_start_season)

	var mg_row := HBoxContainer.new()
	mg_row.add_theme_constant_override("separation", 8)
	col.add_child(mg_row)

	btn_mp_start_m1 = Button.new()
	btn_mp_start_m1.text = "Só as perguntas"
	btn_mp_start_m1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(btn_mp_start_m1, Color("#0b2c20"), Color("#124733"), Color("#22c55e"), Color("#bbf7d0"), 13)
	btn_mp_start_m1.pressed.connect(func():
		if _get_playing_human_count() < 1:
			_show_money_toast("Pelo menos 1 participante além do Apresentador precisa entrar!", Color("#f59e0b"))
			return
		_start_single_minigame(1)
	)
	mg_row.add_child(btn_mp_start_m1)

	btn_mp_start_x1 = Button.new()
	btn_mp_start_x1.text = "Só Duelo X1"
	btn_mp_start_x1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(btn_mp_start_x1, Color("#450a0a"), Color("#7f1d1d"), Color("#ef4444"), Color("#fecaca"), 13)
	btn_mp_start_x1.pressed.connect(func():
		if _get_playing_human_count() < 2:
			_show_money_toast("O Duelo X1 precisa de pelo menos 2 participantes além do Apresentador!", Color("#f59e0b"))
			return
		_start_single_minigame(2)
	)
	mg_row.add_child(btn_mp_start_x1)

	var btn_close := Button.new()
	btn_close.text = "Fechar a sala"
	_style_button(btn_close, Color("#2a0f18"), Color("#451a28"), Color("#f87171"), Color("#fecaca"), 12)
	btn_close.pressed.connect(_close_multiplayer_room)
	col.add_child(btn_close)


func _pick_fallback_connected_host(exclude_slot: int = -1) -> int:
	for i in range(players.size()):
		if i != exclude_slot and _has_connected_client(i):
			return i
	return 0


func _servidor_da_sala() -> String:
	if mp_server_url == "local":
		return ""
	return mp_server_url if not mp_server_url.is_empty() else SERVIDOR_PADRAO


func _rotular_rede() -> void:
	if btn_mp_rede != null:
		btn_mp_rede.text = "Jogando na rede local. Mudar para internet" if mp_server_url == "local" else "Jogando pela internet. Mudar para rede local ou Radmin"


func _trocar_servidor(novo: String) -> void:
	mp_server_url = novo
	_save_settings()
	for v in mp_slots.keys():
		_mp_restaurar_perfil(v)
	mp_slots.clear()
	jackbox.open_room(_servidor_da_sala())
	_rotular_rede()
	_sync_mp_seat_visibility()
	_sync_all_vip_plaques(-1)
	_refresh_mp_lobby_ui()


func _open_multiplayer_lobby() -> void:
	_session_token += 1
	mp_enabled = true
	phase = "lobby"
	title_screen.visible = false
	if lobby_root != null:
		lobby_root.visible = false
	lobby_panel.visible = false
	game_hud.visible = false
	_close_modal()
	chars.exit_locker_preview()
	_eco("chars", "reset_all_to_vip", [])
	_eco("cam", "set_preset", ["wide"])
	_eco("stage", "set_mood", ["studio"])
	mp_room_root.visible = true
	btn_mp_pill.visible = true
	if mp_server_edit != null:
		mp_server_edit.text = "" if mp_server_url == "local" else mp_server_url
	_rotular_rede()

	if _mp_perfis_locais.is_empty():
		_mp_perfis_locais = players.duplicate(true)
	if not jackbox.active:
		mp_slots.clear()
		jackbox.open_room(_servidor_da_sala())

	_sync_stage_host()
	_sync_mp_seat_visibility()
	_sync_all_vip_plaques(-1)
	_refresh_mp_lobby_ui()
	_broadcast_mp_state()


func _close_multiplayer_room() -> void:
	mp_enabled = false
	mp_slots.clear()
	jackbox.close_room()
	for i in range(players.size()):
		_mp_restaurar_perfil(i)
	_mp_perfis_locais.clear()
	if btn_mp_pill != null:
		btn_mp_pill.visible = false
	if mp_room_root != null:
		mp_room_root.visible = false
	_sync_stage_host()
	_sync_mp_seat_visibility()
	_sync_all_vip_plaques(-1)
	_show_title_screen()


func _copy_mp_join_url() -> void:
	if jackbox == null or jackbox.join_url.is_empty():
		_show_money_toast("Aguardando link da sala...", Color("#f59e0b"))
		return
	DisplayServer.clipboard_set(jackbox.join_url)
	_show_money_toast("Link copiado: %s" % jackbox.join_url, Color("#4ade80"))


func _refresh_mp_lobby_ui() -> void:
	if mp_roster_box == null or convidado.ativo:
		return
	for c in mp_roster_box.get_children():
		c.queue_free()

	var playing_cnt := _get_playing_human_count()
	var total_cnt := _get_connected_human_count()
	if lbl_mp_host_banner != null:
		var hname := _get_host_name()
		if _has_connected_client(host_player_idx):
			lbl_mp_host_banner.text = "APRESENTADOR(A): %s (com a própria skin no palco • %d participantes)" % [hname.to_upper(), playing_cnt]
			lbl_mp_host_banner.add_theme_color_override("font_color", Color("#fef08a"))
		else:
			lbl_mp_host_banner.text = "APRESENTADOR(A): %s (escolha abaixo qualquer amigo conectado!)" % hname.to_upper()
			lbl_mp_host_banner.add_theme_color_override("font_color", Color("#c4b5fd"))

	if btn_mp_pill != null and mp_enabled:
		var rcode_lbl := jackbox.room_code if not jackbox.room_code.is_empty() else "SALA"
		btn_mp_pill.text = "%s • %d ONLINE (Copiar Link)" % [rcode_lbl, total_cnt]
		btn_mp_pill.visible = true
		if lbl_season_badge != null and (phase == "lobby" or phase == "title"):
			lbl_season_badge.text = "SALA %s • %d ONLINE" % [rcode_lbl, total_cnt]

	for i in range(players.size()):
		var p: Dictionary = players[i]
		var occ := _has_connected_client(i)
		var is_h := _is_player_host(i)
		var is_rdy := occ and bool(mp_slots[i].get("ready", false))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		mp_roster_box.add_child(row)

		var lbl := Label.new()
		if occ:
			var tag := "Caiu, guardando o lugar" if not _mp_online(i) else ("Apresenta" if is_h else ("Pronto" if is_rdy else "Participante"))
			lbl.text = "#%d %s — %s" % [i + 1, p["name"], tag]
			lbl.add_theme_color_override("font_color", Color("#fef08a") if (is_h or is_rdy) else p["color"])
		else:
			lbl.text = "#%d %s — Vaga livre" % [i + 1, p["name"]]
			lbl.add_theme_color_override("font_color", Color("#64748b"))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 12)
		row.add_child(lbl)

		if not occ and _slot_local() < 0:
			var sb := Button.new()
			sb.text = "Sentar aqui"
			sb.custom_minimum_size = Vector2(110, 26)
			_style_button(sb, Color("#0f172a"), Color("#1e293b"), Color("#38bdf8"), Color.WHITE, 11)
			var livre := i
			sb.pressed.connect(func(): _on_jackbox_action(PC_LOCAL, "claim_slot", {"slot_idx": livre}))
			row.add_child(sb)

		if occ:
			var hbtn := Button.new()
			hbtn.text = "Apresentando" if is_h else "Pôr para apresentar"
			hbtn.custom_minimum_size = Vector2(124, 26)
			if is_h:
				_style_button(hbtn, Color("#78350f"), Color("#92400e"), Color("#facc15"), Color("#fef08a"), 11)
			else:
				_style_button(hbtn, Color("#1e1b4b"), Color("#312e81"), Color("#a78bfa"), Color("#ede9fe"), 11)
			var cap_i := i
			hbtn.pressed.connect(func():
				_set_host_player(cap_i, true)
				_eco("chars", "trigger_host_gesture", ["two_hand_wave", 1.8])
				_eco("voz", "play_sfx", ["equip_skin"])
				_show_money_toast("%s agora é o(a) Apresentador(a) com a própria skin!" % players[cap_i]["name"], Color("#facc15"))
			)
			row.add_child(hbtn)
			var rem := Button.new()
			rem.text = "Levantar" if i == _slot_local() else "Remover"
			rem.custom_minimum_size = Vector2(70, 26)
			_style_button(rem, Color("#2a0f18"), Color("#451a28"), Color("#f87171"), Color("#fecaca"), 11)
			rem.pressed.connect(func():
				if mp_slots.has(cap_i) and cap_i != _slot_local():
					jackbox.kick_client(str(mp_slots[cap_i]["client_id"]))
				_mp_liberar(cap_i)
			)
			row.add_child(rem)

	if btn_mp_start_season != null:
		if playing_cnt >= 2:
			btn_mp_start_season.text = "Começar o show com %d participantes" % playing_cnt
			btn_mp_start_season.disabled = false
		else:
			btn_mp_start_season.text = "Esperando participantes (%d de 2, fora quem apresenta)" % playing_cnt
			btn_mp_start_season.disabled = false


func _on_jackbox_room_opened(code: String, url: String, todos: Array) -> void:
	# Depois de uma queda do servidor, quem estiver na sala é avisado logo em seguida
	_mp_vistas.clear()
	for v in mp_slots.keys():
		if str(mp_slots[v]["client_id"]) != PC_LOCAL:
			mp_slots[v]["online"] = false
			mp_slots[v]["fora"] = 0.0
	if lbl_mp_code != null:
		lbl_mp_code.text = code
	if lbl_mp_url != null:
		lbl_mp_url.text = url
		if todos.size() > 1:
			# Radmin, Hamachi e Wi-Fi têm endereços diferentes: mostra os outros também
			lbl_mp_url.text += "\nSe não abrir, tente: " + "   ".join(todos.slice(1, 4))
	if lbl_mp_status != null:
		lbl_mp_status.text = "Sala aberta. Mande o link para os amigos."
		lbl_mp_status.add_theme_color_override("font_color", Color("#4ade80"))
	_eco("led", "show_title", ["SALA %s" % code, "ENTRE PELO CELULAR EM " + url.get_slice("/sala/", 0).trim_prefix("http://").trim_prefix("https://"), Color("#a78bfa")])
	lbl_season_badge.text = "SALA %s • %d ONLINE" % [code, _get_connected_human_count()]
	_refresh_mp_lobby_ui()
	_broadcast_mp_state()


func _on_jackbox_status_changed(is_online: bool, label_txt: String) -> void:
	if lbl_mp_status != null:
		lbl_mp_status.text = ("" if is_online else "") + label_txt
		lbl_mp_status.add_theme_color_override("font_color", Color("#4ade80") if is_online else Color("#facc15"))


func _on_jackbox_client_connected(cid: String, vista: bool = false) -> void:
	if vista:
		_mp_vistas[cid] = true
		jackbox.enviar_cenas(_cena_atual.values(), cid)
	var v := _find_slot_by_client_id(cid)
	if v >= 0 and not _mp_online(v):
		mp_slots[v]["online"] = true
		if phase != "lobby" and phase != "title":
			_show_money_toast("%s voltou!" % players[v]["name"], Color("#4ade80"))
		_refresh_mp_lobby_ui()
	_broadcast_mp_state()


func _on_jackbox_client_disconnected(cid: String) -> void:
	_mp_vistas.erase(cid)
	var v := _find_slot_by_client_id(cid)
	if v < 0:
		return
	# O lugar fica guardado: o celular pode só ter bloqueado a tela
	mp_slots[v]["online"] = false
	mp_slots[v]["fora"] = 0.0
	if phase != "lobby" and phase != "title":
		_show_money_toast("%s caiu. O lugar fica guardado." % players[v]["name"], Color("#f59e0b"))
	_refresh_mp_lobby_ui()
	_broadcast_mp_state()


const PC_LOCAL := "local" # quem está no PC que abriu a sala


func _slot_local() -> int:
	return _find_slot_by_client_id(PC_LOCAL)


## Quem está neste PC só mexe na própria vez (ou por alguém que caiu). Sem cadeira, ele é o operador e pode tudo.
func _pc_pode(slot: int) -> bool:
	return not mp_enabled or convidado.ativo or _slot_local() < 0 or slot == _slot_local() or not _mp_online(slot)


func _vez_de() -> int:
	if phase.begins_with("x1"):
		return x1_challenger_idx if x1_active_slot == 0 else x1_opponent_idx
	return active_idx


func _pc_clicou(opt_idx: int) -> void:
	if _pc_pode(_vez_de()):
		_on_option_clicked(opt_idx)
	else:
		_show_money_toast("Agora é a vez de %s" % players[_vez_de()]["name"], Color("#f59e0b"))


func _mp_online(slot_idx: int) -> bool:
	return _has_connected_client(slot_idx) and bool(mp_slots[slot_idx].get("online", true))


func _mp_liberar(v: int) -> void:
	mp_slots.erase(v)
	_mp_restaurar_perfil(v)
	if host_player_idx == v:
		_set_host_player(_pick_fallback_connected_host(v), false)
	_sync_mp_seat_visibility()
	_sync_all_vip_plaques(-1)
	_refresh_mp_lobby_ui()
	_broadcast_mp_state()


## Cadeira que ficou vazia volta a ter o nome e o visual que o dono do PC escolheu.
func _mp_restaurar_perfil(v: int) -> void:
	if v >= _mp_perfis_locais.size():
		return
	var antes: Dictionary = _mp_perfis_locais[v]
	var trocou := str(players[v]["avatar_id"]) != str(antes["avatar_id"])
	for k in ["name", "bio", "avatar_id", "hat_id", "aura_id", "emote_id", "is_bot"]:
		players[v][k] = antes[k]
	if trocou:
		chars.swap_contestant_avatar(v, antes["avatar_id"], antes["hat_id"], antes["aura_id"])
	else:
		chars.apply_contestant_cosmetics(v, antes["hat_id"], antes["aura_id"])


## Quem precisa agir agora: [cadeira, o que fazer se essa pessoa sumir]. Cadeira -1 = ninguém.
func _mp_quem_falta() -> Array:
	match phase:
		"question":
			return [active_idx, func(): _resolve_answer(-1)]
		"x1_question":
			return [x1_challenger_idx if x1_active_slot == 0 else x1_opponent_idx, func(): _resolve_x1_answer(-1)]
		"confirm":
			return [active_idx, func():
				if _confirm_yes_cb.is_valid():
					_confirm_yes_cb.call()]
		"cartas":
			return [active_idx, func():
				if not mp_card_cbs.is_empty():
					mp_card_cbs[randi() % mp_card_cbs.size()].call()]
		"x1_setup":
			return [x1_challenger_idx, func():
				_close_modal()
				_begin_x1_match(mp_x1_start_tok)]
		"host_pick":
			return [host_player_idx, _mp_sortear_candidata]
	if waiting_advance:
		return [host_player_idx, _trigger_manual_advance]
	return [-1, Callable()]


func _mp_processar(delta: float) -> void:
	for v in mp_slots.keys():
		if not bool(mp_slots[v].get("online", true)):
			mp_slots[v]["fora"] = float(mp_slots[v].get("fora", 0.0)) + delta
			if phase == "lobby" and float(mp_slots[v]["fora"]) > 25.0:
				_mp_liberar(v)
				break
	# Ninguém trava o programa: depois de 30 s fora, o jogo segue por quem caiu
	var falta := _mp_quem_falta()
	var chave := "%s|%d|%d|%d|%s" % [phase, falta[0], _espera_id if waiting_advance else -1, _session_token, str(current_q.get("id", ""))]
	if chave != _mp_espera:
		_mp_espera = chave
		_mp_espera_t = 0.0
	_mp_espera_t += delta
	var quem: int = falta[0]
	if quem >= 0 and not _mp_online(quem):
		var fora: float = float(mp_slots[quem].get("fora", 99.0)) if mp_slots.has(quem) else 99.0
		if fora >= 30.0 and _mp_espera_t >= 4.0:
			_mp_espera_t = 0.0
			(falta[1] as Callable).call()
	if phase == "universitarios":
		mp_univ_prazo -= delta
		_mp_conferir_votos()
	# Junta várias mudanças do mesmo quadro em um envio só
	var ass := "%s|%s|%d|%s|%d|%s|%s|%s" % [phase, waiting_advance, _espera_id, timer_active, active_idx, game_hud.visible, explanation_banner.visible, univ_banner.visible]
	if ass != _mp_assinatura:
		_mp_assinatura = ass
		_mp_sujo = true
	_cenas_t += delta
	if _mp_sujo:
		_mp_sujo = false
		_enviar_estado_mp()
	# O estado vai antes: as cenas usam nomes e saldos já atualizados
	if not _cenas.is_empty() and _cenas_t >= 0.04:
		_cenas_t = 0.0
		jackbox.enviar_cenas(_cenas)
		_cenas = []


func _mp_eleitores() -> Array:
	var out: Array = []
	for i in range(players.size()):
		if i != active_idx and _is_slot_playing(i) and _mp_online(i):
			out.append(i)
	return out


func _mp_conferir_votos() -> void:
	if not mp_univ_reveal_cb.is_valid():
		return
	var faltam := 0
	for i in _mp_eleitores():
		if not mp_univ_votes.has(i):
			faltam += 1
	if faltam == 0 or mp_univ_prazo <= 0.0:
		mp_univ_reveal_cb.call()


func _mp_sortear_candidata() -> void:
	if phase != "host_pick" or mp_host_cands.is_empty():
		return
	var q: Dictionary = mp_host_cands[randi() % mp_host_cands.size()]
	_close_modal()
	host_question_picked.emit(q)


## O gabarito vai só para o celular de quem apresenta. Aqui no telão, apenas um aviso.
func _mp_escolha_no_celular(diff_tier: String, target_name: String, prize_label: String) -> void:
	mp_host_cands = _draw_question_candidates(diff_tier, 4, _host_picker_cat)
	mp_host_shuffle_cb = func(): _mp_escolha_no_celular(diff_tier, target_name, prize_label)
	_send_mp_host_candidates(diff_tier, target_name, prize_label, mp_host_cands)
	_gravar_candidatas(mp_host_cands)
	_clear_modal()
	_place_modal("lado")
	_add_modal_title("%s está escolhendo a pergunta" % _get_host_name(), Color.WHITE, 22)
	_add_modal_title("Para %s  •  %s" % [target_name, prize_label], Color("#cbd5e1"), 15)
	var b := Button.new()
	b.text = "Sortear uma pergunta"
	_style_button(b, Color("#1e293b"), Color("#334155"), Color("#94a3b8"), Color.WHITE, 14)
	b.pressed.connect(_mp_sortear_candidata)
	modal_box.add_child(b)
	_show_modal_animated()


func _send_mp_host_candidates(diff_tier: String, target_name: String, prize_label: String, cands: Array) -> void:
	if not mp_enabled or host_player_idx < 0 or not _has_connected_client(host_player_idx):
		return
	var host_cid: String = str(mp_slots[host_player_idx].get("client_id", ""))
	if host_cid.is_empty():
		return
	var clean_cands: Array = []
	for q in cands:
		clean_cands.append({
			"category": str(q.get("category", "")),
			"question": str(q.get("question", "")),
			"options": q.get("options", []),
			"answer": int(q.get("answer", 0)),
		})
	jackbox.send_private_state(host_cid, {
		"kind": "host_pick",
		"diff_tier": diff_tier,
		"target_name": target_name,
		"prize_label": prize_label,
		"candidates": clean_cands,
	})
	_broadcast_mp_state()


## Avisa que algo mudou; o envio sai no próximo quadro.
func _broadcast_mp_state() -> void:
	_mp_sujo = true


func _enviar_estado_mp() -> void:
	if not mp_enabled or jackbox == null or not jackbox.active:
		return
	var p_list: Array = []
	for i in range(players.size()):
		var p: Dictionary = players[i]
		var slot_info: Dictionary = mp_slots.get(i, {})
		p_list.append({
			"index": i,
			"name": str(p.get("name", "")),
			"bio": _get_player_bio(p),
			"balance": int(p.get("balance", 0)),
			"avatar_id": str(p.get("avatar_id", "")),
			"hat_id": str(p.get("hat_id", "none")),
			"aura_id": str(p.get("aura_id", "none")),
			"emote_id": str(p.get("emote_id", "cheering")),
			"client_id": str(slot_info.get("client_id", "")),
			"ready": bool(slot_info.get("ready", false)),
			"online": _mp_online(i),
			"color": (p["color"] as Color).to_html(false),
			"correct_count": int(p.get("correct_count", 0)),
			"x1_wins": int(p.get("x1_wins", 0)),
		})

	var step: Dictionary = GameConfig.PRIZE_LADDER[clampi(ladder_idx, 0, GameConfig.PRIZE_LADDER.size() - 1)]
	var active_p: Dictionary = players[clampi(active_idx, 0, players.size() - 1)]
	var q_pub := {}
	if not current_q.is_empty():
		q_pub = {
			"category": str(current_q.get("category", "")),
			"question": str(current_q.get("question", "")),
			"options": current_q.get("options", []),
		}

	var elig_x1: Array = []
	for i in range(players.size()):
		if i != x1_challenger_idx and _is_slot_playing(i) and _mp_online(i):
			elig_x1.append(i)

	var x1_active_p_idx := x1_challenger_idx if x1_active_slot == 0 else x1_opponent_idx
	var state := {
		"v": 2,
		"completo": programa_completo,
		"ladder_idx": ladder_idx,
		"hud": {
			"ver": game_hud.visible,
			"escada": ladder_panel_wrap.visible,
			"premios": stakes_footer_row.visible,
			"explica": lbl_explanation_banner.text if explanation_banner.visible else "",
			"votos": lbl_univ_banner.text if univ_banner.visible else "",
		},
		"phase": phase,
		"resumo": _resumo_partida if phase == "podium" else {},
		"minigame": current_minigame,
		"host_player_idx": host_player_idx,
		"active_idx": active_idx,
		"selected_opt": selected_opt,
		"eliminated_opts": eliminated_opts.duplicate(),
		"reveal_answer": mp_reveal_answer,
		"status_banner": mp_status_banner,
		"step_label": str(step.get("label", "")),
		"diff_tier": str(current_q.get("difficulty", step.get("difficulty", ""))),
		"stakes": {
			"hit": int(step.get("hit", 0)),
			"stop": int(step.get("stop", 0)),
			"err": int(step.get("err", 0)),
		},
		"helps": {
			"placas": (not bool(active_p.get("used_placas", false))) and (not bool(step.get("is_million", false))),
			"univ": _get_playing_human_count() > 1 and (not bool(active_p.get("used_univ", false))) and (not bool(step.get("is_million", false))),
			"cards": (not bool(active_p.get("used_cards", false))) and (not bool(step.get("is_million", false))),
			"skips": 0 if bool(step.get("is_million", false)) else int(active_p.get("skips_left", 0)),
		},
		"univ_votaram": mp_univ_votes.keys() if phase == "universitarios" else [],
		"advance": {"id": _espera_id, "label": btn_advance.text.trim_suffix(" (Espaço)")} if waiting_advance else {},
		"timer": int(ceil(timer_left)) if timer_active else -1,
		"can_start": _get_playing_human_count(),
		"question": q_pub,
		"x1": {
			"challenger_idx": x1_challenger_idx,
			"opponent_idx": x1_opponent_idx,
			"active_player_idx": x1_active_p_idx,
			"score0": int(x1_scores[0]),
			"score1": int(x1_scores[1]),
			"q_num": maxi(1, int(x1_answered[x1_active_slot]) + (0 if phase == "result" else 1)),
			"q_total": x1_questions_per_player,
			"sudden_death": x1_sudden_death,
			"eligible_targets": elig_x1,
		},
		"players": p_list,
	}
	jackbox.broadcast_state(state)


## Números vindos de fora: só inteiros pequenos passam; qualquer outra coisa vira -1.
func _mp_num(payload: Dictionary, k: String) -> int:
	var v: Variant = payload.get(k)
	if (v is float or v is int) and absf(float(v)) < 100000.0 and float(v) == floorf(float(v)):
		return int(v)
	return -1


## Textos vindos de fora: sem caracteres de controle nem chaves (que seriam comandos da voz).
func _mp_texto(payload: Dictionary, k: String, maximo: int) -> String:
	var v: Variant = payload.get(k)
	if not (v is String):
		return ""
	var out := ""
	for ch: String in (v as String).left(maximo * 4):
		var c := ch.unicode_at(0)
		# controles, sinais invisíveis e os que invertem a direção do texto
		if c < 32 or (c >= 127 and c < 160) or ch in ["{", "}", "<", ">", "%"] or (c >= 0x200B and c <= 0x200F) or (c >= 0x2028 and c <= 0x202E) or (c >= 0x2060 and c <= 0x206F) or c == 0xFEFF:
			continue
		out += ch
	return out.strip_edges().left(maximo).strip_edges()


func _mp_do_catalogo(payload: Dictionary, k: String, catalogo: Array, atual: String) -> String:
	for c in catalogo:
		if payload.get(k) is String and str(c["id"]) == str(payload[k]):
			return str(c["id"])
	return atual


func _mp_pode_reagir(v: int) -> bool:
	var agora := Time.get_ticks_msec()
	if agora - int(_mp_ultima_reacao.get(v, -5000)) < 1800:
		return false
	_mp_ultima_reacao[v] = agora
	return true


func _on_jackbox_action(cid: String, action: String, payload: Dictionary) -> void:
	if not mp_enabled or cid.is_empty():
		return
	var my_slot := _find_slot_by_client_id(cid)

	match action:
		"claim_slot":
			if phase != "lobby":
				return
			var target := _mp_num(payload, "slot_idx")
			if target < 0 or target >= players.size() or target == my_slot or _has_connected_client(target):
				return
			var was_host := (my_slot >= 0 and host_player_idx == my_slot)
			if my_slot >= 0:
				mp_slots.erase(my_slot)
				_mp_restaurar_perfil(my_slot)
			mp_slots[target] = {"client_id": cid, "ready": false, "online": true}
			players[target]["is_bot"] = false
			if was_host or (not _has_connected_client(host_player_idx)):
				_set_host_player(target, true)
			else:
				_sync_mp_seat_visibility()
				_sync_all_vip_plaques(target)
			if _is_player_host(target):
				_eco("chars", "trigger_host_gesture", ["two_hand_wave", 2.0])
			else:
				_eco("chars", "trigger_contestant_reaction", [target, "cheering", 2.2])
			_eco("stage", "trigger_crowd_cheer", [1.4])
			_eco("voz", "play_sfx", ["ui_click"])
			_show_money_toast("%s entrou%s" % [players[target]["name"], " e vai apresentar!" if _is_player_host(target) else "!"], players[target]["color"])
			_refresh_mp_lobby_ui()
			_broadcast_mp_state()

		"release_slot":
			if my_slot >= 0 and phase == "lobby":
				_mp_liberar(my_slot)

		"toggle_ready":
			if my_slot < 0 or phase != "lobby":
				return
			mp_slots[my_slot]["ready"] = not bool(mp_slots[my_slot].get("ready", false))
			if bool(mp_slots[my_slot]["ready"]):
				if _is_player_host(my_slot):
					_eco("chars", "trigger_host_gesture", ["victory", 1.8])
				else:
					_eco("chars", "trigger_contestant_reaction", [my_slot, "victory", 1.8])
				_eco("voz", "play_sfx", ["select"])
			_refresh_mp_lobby_ui()
			_broadcast_mp_state()

		"set_host_slot":
			# Só quem apresenta passa o microfone; se ninguém ativo apresenta, qualquer um na cadeira pode pegar
			if phase != "lobby" or my_slot < 0 or (my_slot != host_player_idx and _mp_online(host_player_idx)):
				return
			var target_h := _mp_num(payload, "slot_idx")
			if target_h < 0 or target_h == host_player_idx or not _mp_online(target_h):
				return
			_set_host_player(target_h, true)
			_eco("chars", "trigger_host_gesture", ["two_hand_wave", 2.0])
			_eco("voz", "play_sfx", ["equip_skin"])
			_show_money_toast("%s vai apresentar!" % players[target_h]["name"], Color("#facc15"))

		"start_show":
			if phase == "lobby" and my_slot == host_player_idx and _get_playing_human_count() >= 2:
				_start_season(false)

		"back_lobby":
			if phase == "podium" and my_slot == host_player_idx:
				_open_multiplayer_lobby()

		"host_advance":
			# O número da espera evita que um toque atrasado pule a tela seguinte
			if my_slot >= 0 and my_slot == host_player_idx and waiting_advance and _mp_num(payload, "id") == _espera_id:
				_trigger_manual_advance()

		"skip_intro":
			if my_slot >= 0 and my_slot == host_player_idx and phase == "intro":
				btn_skip_intro_live.pressed.emit()

		"customize":
			if my_slot < 0 or phase != "lobby":
				return
			var p: Dictionary = players[my_slot]
			var new_name := _mp_texto(payload, "name", 16)
			for i in range(players.size()):
				if i != my_slot and _has_connected_client(i) and str(players[i]["name"]).to_lower() == new_name.to_lower():
					new_name = "" # dois com o mesmo nome confundem (e permitem se passar por outro)
			if not new_name.is_empty():
				p["name"] = new_name
			var new_bio := _mp_texto(payload, "bio", 120)
			if not new_bio.is_empty():
				p["bio"] = new_bio
			var new_av := _mp_texto(payload, "avatar_id", 40)
			var new_hat := _mp_do_catalogo(payload, "hat_id", GameConfig.HATS_CATALOG, str(p.get("hat_id", "none")))
			var new_aura := _mp_do_catalogo(payload, "aura_id", GameConfig.AURAS_CATALOG, str(p.get("aura_id", "none")))
			var new_em := _mp_do_catalogo(payload, "emote_id", GameConfig.EMOTES_CATALOG, str(p.get("emote_id", "cheering")))
			p["hat_id"] = new_hat
			p["aura_id"] = new_aura
			p["emote_id"] = new_em
			if GameConfig.is_valid_avatar(new_av) and new_av != str(p["avatar_id"]):
				p["avatar_id"] = new_av
				chars.swap_contestant_avatar(my_slot, new_av, new_hat, new_aura)
			else:
				chars.apply_contestant_cosmetics(my_slot, new_hat, new_aura)
			if host_player_idx == my_slot:
				_sync_stage_host()
			_sync_mp_seat_visibility()
			_sync_all_vip_plaques(my_slot)
			_refresh_mp_lobby_ui()
			_broadcast_mp_state()

		"test_emote":
			if my_slot < 0 or phase != "lobby" or not _mp_pode_reagir(my_slot):
				return
			var em := _mp_do_catalogo(payload, "emote_id", GameConfig.EMOTES_CATALOG, "cheering")
			if _is_player_host(my_slot):
				_eco("chars", "trigger_host_gesture", [em, 2.2])
			else:
				_eco("chars", "trigger_contestant_reaction", [my_slot, em, 2.2])

		"select_option":
			if phase != "question" or my_slot != active_idx:
				return
			var opt_i := _mp_num(payload, "opt_idx")
			if opt_i >= 0 and opt_i < 4 and not eliminated_opts.has(opt_i):
				_on_option_clicked(opt_i)

		"confirm_answer":
			if phase != "confirm" or my_slot != active_idx:
				return
			if payload.get("confirmed") is bool and payload["confirmed"]:
				if _confirm_yes_cb.is_valid():
					_confirm_yes_cb.call()
			else:
				if _confirm_no_cb.is_valid():
					_confirm_no_cb.call()

		"use_help":
			if phase != "question" or my_slot != active_idx:
				return
			match _mp_texto(payload, "help", 20):
				"universitarios":
					_open_universitarios()
				"cartas":
					_open_cartas()
				"placas":
					_open_placas()
				"pular":
					_use_skip()
				"parar":
					_confirm_stop()

		"pick_card":
			if phase != "cartas" or my_slot != active_idx:
				return
			var ci := _mp_num(payload, "card_idx")
			if ci >= 0 and ci < mp_card_cbs.size() and mp_card_cbs[ci].is_valid():
				mp_card_cbs[ci].call()

		"univ_vote":
			if phase != "universitarios" or my_slot < 0 or my_slot == active_idx or _is_player_host(my_slot):
				return
			var o_idx := _mp_num(payload, "opt_idx")
			if o_idx < 0 or o_idx > 3 or eliminated_opts.has(o_idx):
				return
			mp_univ_votes[my_slot] = o_idx
			var slot_lbl: Label = modal_box.find_child("mp_univ_slot_%d" % my_slot, true, false) as Label
			if slot_lbl != null:
				slot_lbl.text = "Votou"
				slot_lbl.add_theme_color_override("font_color", Color("#4ade80"))
			if mp_univ_status_lbl != null:
				mp_univ_status_lbl.text = "Votação secreta nos celulares: %d de %d" % [mp_univ_votes.size(), _mp_eleitores().size()]
			_eco("voz", "play_sfx", ["select"])
			_broadcast_mp_state()
			_mp_conferir_votos()

		"host_pick_question":
			if phase != "host_pick" or my_slot != host_player_idx:
				return
			var ci := _mp_num(payload, "candidate_idx")
			if ci >= 0 and ci < mp_host_cands.size():
				var picked_q: Dictionary = mp_host_cands[ci]
				_close_modal()
				host_question_picked.emit(picked_q)

		"host_shuffle_questions":
			if phase != "host_pick" or my_slot != host_player_idx:
				return
			if mp_host_shuffle_cb.is_valid():
				mp_host_shuffle_cb.call()

		"x1_pick_opponent":
			if phase != "x1_setup" or my_slot != x1_challenger_idx:
				return
			var t_idx := _mp_num(payload, "target_idx")
			if t_idx >= 0 and t_idx < players.size() and t_idx != x1_challenger_idx and _is_slot_playing(t_idx) and _mp_online(t_idx):
				x1_opponent_idx = t_idx
				_close_modal()
				_begin_x1_match(mp_x1_start_tok)

		"x1_answer":
			if phase != "x1_question":
				return
			var expected_slot := x1_challenger_idx if x1_active_slot == 0 else x1_opponent_idx
			if my_slot != expected_slot:
				return
			var opt_i := _mp_num(payload, "opt_idx")
			if opt_i >= 0 and opt_i < 4:
				_on_x1_option_clicked(opt_i)

		"react":
			if my_slot < 0 or not _mp_pode_reagir(my_slot):
				return
			var r_kind := _mp_texto(payload, "reaction", 12)
			var pname: String = str(players[my_slot]["name"])
			var is_h := _is_player_host(my_slot)
			match r_kind:
				"clap":
					if is_h:
						_eco("chars", "trigger_host_gesture", ["clapping", 2.0])
					else:
						_eco("chars", "trigger_contestant_reaction", [my_slot, "clapping", 2.0])
					_eco("voz", "play_sfx", ["applause"])
					_show_money_toast("%s aplaudiu!" % pname, players[my_slot]["color"])
				"cheer":
					if is_h:
						_eco("chars", "trigger_host_gesture", ["cheering", 2.2])
					else:
						_eco("chars", "trigger_contestant_reaction", [my_slot, "cheering", 2.2])
					_eco("stage", "trigger_crowd_cheer", [1.8])
					_show_money_toast("%s está torcendo!" % pname, Color("#facc15"))
				"laugh":
					if is_h:
						_eco("chars", "trigger_host_gesture", ["two_hand_wave", 2.0])
					else:
						_eco("chars", "trigger_contestant_reaction", [my_slot, "two_hand_wave", 2.0])
					_show_money_toast("%s mandou um blefe!" % pname, Color("#c084fc"))
				"gasp":
					if is_h:
						_eco("chars", "trigger_host_gesture", ["defeated", 1.8])
					else:
						_eco("chars", "trigger_contestant_reaction", [my_slot, "defeated", 1.8])
					_eco("stage", "trigger_crowd_gasp", [1.4])
					_show_money_toast("%s ficou em choque!" % pname, Color("#f87171"))

