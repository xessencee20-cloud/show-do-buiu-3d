class_name JackboxManager
extends Node

## Gerenciador nativo do Modo Multiplayer Jackbox (Godot 4 WebSocketPeer -> buiu_relay).
## - Auto-inicia buiu_relay.exe localmente (porta 18770) ou conecta em URL na nuvem (wss://... / https://...).
## - Recebe ações dos celulares/navegadores dos amigos e distribui o estado ao vivo do estúdio 3D.

signal room_opened(room_code: String, join_url: String, join_urls: Array)
signal status_changed(is_online: bool, label: String)
signal client_connected(client_id: String, vista: bool)
signal client_disconnected(client_id: String)
signal client_action(client_id: String, action: String, payload: Dictionary)

const LOCAL_RELAY_PORT := 18770

var active: bool = false
var connected: bool = false
var room_code: String = ""
var join_url: String = ""
var server_base_url: String = ""
var join_urls: Array = []

var _ws: WebSocketPeer = null
var _relay_pid: int = -1
var _last_state_json: String = ""
var _reconnect_timer: float = 0.0
var _connect_delay: float = 0.0
var _chave: String = "" # prova que a sala é deste jogo; nunca aparece na tela
var _tentativa_porta: int = 0
var _espera_sala: float = 0.0
var _falhas: int = 0
var _was_open: bool = false


func _exit_tree() -> void:
	close_room()


func _find_local_relay_binary() -> String:
	var exe_dir := OS.get_executable_path().get_base_dir()
	var is_win := OS.get_name() == "Windows"
	var bin_name := "buiu_relay.exe" if is_win else "buiu_relay"
	var candidates := [
		exe_dir.path_join(bin_name),
		ProjectSettings.globalize_path("res://build/win64/" + bin_name),
		ProjectSettings.globalize_path("res://build/linux/buiu_relay_linux"),
		"/tmp/buiu_relay_linux",
	]
	for p in candidates:
		if FileAccess.file_exists(p):
			return p
	return ""


func _ensure_local_relay_running() -> void:
	if _relay_pid > 0 and OS.is_process_running(_relay_pid):
		return
	var bin := _find_local_relay_binary()
	if bin.is_empty():
		print("[JackboxManager] Binário local buiu_relay não encontrado — tentando conectar na porta %d." % LOCAL_RELAY_PORT)
		return
	_relay_pid = OS.create_process(bin, ["--port", str(LOCAL_RELAY_PORT + _tentativa_porta), "--parent-pid", str(OS.get_process_id())], false)


func _eh_local() -> bool:
	return server_base_url.is_empty() or server_base_url.contains("127.0.0.1") or server_base_url.contains("localhost")


func _build_ws_url() -> String:
	var b := server_base_url
	if _eh_local():
		b = "ws://127.0.0.1:%d" % (LOCAL_RELAY_PORT + _tentativa_porta)
	elif b.begins_with("https://"):
		b = "wss://" + b.substr(8)
	elif b.begins_with("http://"):
		b = "ws://" + b.substr(7)
	elif not b.begins_with("ws://") and not b.begins_with("wss://"):
		b = "wss://" + b
	return b.trim_suffix("/") + "/ws"


func open_room(custom_server_url: String = "") -> void:
	close_room()
	active = true
	server_base_url = custom_server_url.strip_edges().trim_suffix("/")
	# Se colarem o link inteiro da sala, fica só o endereço do servidor
	var corte := server_base_url.find("/sala/")
	if corte > 0:
		server_base_url = server_base_url.substr(0, corte)
	_tentativa_porta = 0
	_falhas = 0
	_iniciar_ligacao()
	status_changed.emit(false, "Abrindo a sala..." if _eh_local() else "Chamando o servidor... a primeira vez pode levar 1 minuto")


func _iniciar_ligacao() -> void:
	if _eh_local():
		_ensure_local_relay_running()
		_connect_delay = 0.35
	else:
		_connect_delay = 0.05


func close_room() -> void:
	active = false
	connected = false
	_was_open = false
	_reconnect_timer = 0.0
	_connect_delay = 0.0
	if _ws != null:
		_send_raw(JSON.stringify({"type": "close_room"}))
		_ws.poll()
		_ws.close()
		_ws.poll()
		_ws = null
	room_code = ""
	_chave = ""
	join_url = ""
	join_urls = []
	_last_state_json = ""
	_encerrar_relay()
	status_changed.emit(false, "Sala fechada")


func _encerrar_relay() -> void:
	if _relay_pid > 0:
		if OS.is_process_running(_relay_pid):
			OS.kill(_relay_pid)
		_relay_pid = -1


func _connect_ws_now() -> void:
	if not active:
		return
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 512 * 1024
	_ws.outbound_buffer_size = 512 * 1024
	# Servidor gratuito na nuvem dorme: a primeira ligação espera ele acordar
	_espera_sala = 6.0 if _eh_local() else 80.0
	if _ws.connect_to_url(_build_ws_url()) != OK:
		_ws = null
		_caiu("Endereço do servidor inválido")


func _caiu(motivo: String) -> void:
	connected = false
	_was_open = false
	if _ws != null:
		_ws.close()
		_ws = null
	# Porta ocupada por outro programa (ou por uma versão antiga que ficou aberta): tenta a próxima
	# Se o nosso servidor continua rodando, ele só está demorando a abrir (antivírus, PC lento)
	_falhas += 1
	_reconnect_timer = 2.0
	if _eh_local() and room_code.is_empty():
		if _relay_pid > 0 and OS.is_process_running(_relay_pid) and _falhas < 6:
			_reconnect_timer = 0.7
		else:
			_encerrar_relay()
			_falhas = 0
			_tentativa_porta = (_tentativa_porta + 1) % 5
	status_changed.emit(false, motivo + " — tentando de novo...")


func _process(delta: float) -> void:
	if not active:
		return
	if _connect_delay > 0.0:
		_connect_delay -= delta
		if _connect_delay <= 0.0:
			_connect_ws_now()
		return
	if _reconnect_timer > 0.0:
		_reconnect_timer -= delta
		if _reconnect_timer <= 0.0:
			_iniciar_ligacao()
		return
	if _ws == null:
		return

	_ws.poll()
	var st := _ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if not _was_open:
			_was_open = true
			# O código e a chave secreta vão na primeira mensagem, nunca no endereço
			_send_raw(JSON.stringify({"type": "hello", "role": "host", "room": room_code, "key": _chave}))
			status_changed.emit(false, "Conectado, pegando o código...")
		while _ws != null and _ws.get_available_packet_count() > 0:
			var pkt := _ws.get_packet()
			if _ws.was_string_packet():
				_handle_message(pkt.get_string_from_utf8())
	elif st == WebSocketPeer.STATE_CLOSED:
		_caiu("Sem conexão com a sala" if not room_code.is_empty() else "Não deu para abrir a sala")
		return
	if not connected and _ws != null:
		_espera_sala -= delta
		if _espera_sala <= 0.0:
			_caiu("O servidor não respondeu")


func _handle_message(raw: String) -> void:
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var msg: Dictionary = parsed
	var cid := str(msg.get("client_id", ""))
	match str(msg.get("type", "")):
		"room_created":
			room_code = str(msg.get("room", ""))
			_chave = str(msg.get("key", ""))
			join_url = str(msg.get("join_url", ""))
			var u: Variant = msg.get("join_urls", [])
			join_urls = u if u is Array else []
			connected = true
			status_changed.emit(true, "Sala aberta")
			room_opened.emit(room_code, join_url, join_urls)
			if not _last_state_json.is_empty():
				_send_raw(_last_state_json)
		"client_connected":
			client_connected.emit(cid, msg.get("vista") == true)
		"client_disconnected":
			client_disconnected.emit(cid)
		"action":
			var p: Variant = msg.get("payload", {})
			client_action.emit(cid, str(msg.get("action", "")), p if p is Dictionary else {})
		"error":
			_caiu(str(msg.get("error", "Erro no servidor")))


func _send_raw(json_str: String) -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(json_str)


func broadcast_state(state_payload: Dictionary) -> void:
	if not active:
		return
	var env := {
		"type": "state",
		"payload": state_payload,
	}
	_last_state_json = JSON.stringify(env)
	_send_raw(_last_state_json)


## Movimentos do palco para os PCs convidados (alvo vazio = todos).
func enviar_cenas(cenas: Array, alvo: String = "") -> void:
	if active and not cenas.is_empty():
		_send_raw(JSON.stringify({"type": "cena", "target_client_id": alvo, "payload": cenas}))


func send_private_state(target_client_id: String, payload: Dictionary) -> void:
	if not active or target_client_id.is_empty():
		return
	var env := {
		"type": "private_state",
		"target_client_id": target_client_id,
		"payload": payload,
	}
	_send_raw(JSON.stringify(env))


func kick_client(target_client_id: String) -> void:
	if not active or target_client_id.is_empty():
		return
	var env := {
		"type": "kick_client",
		"target_client_id": target_client_id,
	}
	_send_raw(JSON.stringify(env))
