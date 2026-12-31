class_name JackboxManager
extends Node

## Gerenciador nativo do Modo Multiplayer Jackbox (Godot 4 WebSocketPeer -> buiu_relay).
## - Auto-inicia buiu_relay.exe localmente (porta 18770) ou conecta em URL na nuvem (wss://... / https://...).
## - Recebe ações dos celulares/navegadores dos amigos e distribui o estado ao vivo do estúdio 3D.

signal room_opened(room_code: String, join_url: String, lan_ips: Array)
signal status_changed(is_online: bool, label: String)
signal client_connected(client_id: String)
signal client_disconnected(client_id: String)
signal client_action(client_id: String, action: String, payload: Dictionary)

const LOCAL_RELAY_PORT := 18770

var active: bool = false
var connected: bool = false
var room_code: String = ""
var join_url: String = ""
var server_base_url: String = ""
var lan_ips: Array = []

var _ws: WebSocketPeer = null
var _relay_pid: int = -1
var _last_state_json: String = ""
var _reconnect_timer: float = 0.0
var _connect_delay: float = 0.0
var _desired_ws_url: String = ""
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
	_relay_pid = OS.create_process(bin, ["--port", str(LOCAL_RELAY_PORT)], false)
	print("[JackboxManager] Servidor local buiu_relay iniciado (PID=%d, porta=%d)" % [_relay_pid, LOCAL_RELAY_PORT])


func _build_ws_url(base_url: String, code_hint: String) -> String:
	var raw := base_url.strip_edges()
	if raw.is_empty():
		raw = "http://127.0.0.1:%d" % LOCAL_RELAY_PORT
	var ws_base := raw
	if ws_base.begins_with("https://"):
		ws_base = "wss://" + ws_base.substr(8)
	elif ws_base.begins_with("http://"):
		ws_base = "ws://" + ws_base.substr(7)
	elif not ws_base.begins_with("ws://") and not ws_base.begins_with("wss://"):
		ws_base = "wss://" + ws_base
	ws_base = ws_base.trim_suffix("/")
	var rparam := code_hint if not code_hint.is_empty() else "AUTO"
	return "%s/ws?role=host&room=%s" % [ws_base, rparam.uri_encode()]


func open_room(custom_server_url: String = "") -> void:
	close_room()
	active = true
	connected = false
	room_code = ""
	join_url = ""
	server_base_url = custom_server_url.strip_edges()
	_was_open = false

	if server_base_url.is_empty() or server_base_url.contains("127.0.0.1") or server_base_url.contains("localhost"):
		_ensure_local_relay_running()
		_connect_delay = 0.35
	else:
		_connect_delay = 0.05

	_desired_ws_url = _build_ws_url(server_base_url, "")
	status_changed.emit(false, "Abrindo sala online...")


func close_room() -> void:
	active = false
	connected = false
	_was_open = false
	if _ws != null:
		_ws.close()
		_ws = null
	room_code = ""
	join_url = ""
	_last_state_json = ""
	if _relay_pid > 0:
		if OS.is_process_running(_relay_pid):
			OS.kill(_relay_pid)
		_relay_pid = -1
	status_changed.emit(false, "Modo Local (Offline)")


func _connect_ws_now() -> void:
	if not active:
		return
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 512 * 1024
	_ws.outbound_buffer_size = 512 * 1024
	var url := _build_ws_url(server_base_url, room_code)
	_desired_ws_url = url
	var err := _ws.connect_to_url(url)
	if err != OK:
		status_changed.emit(false, "Reconectando ao servidor de salas...")
		_reconnect_timer = 2.0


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
			_connect_ws_now()
		return
	if _ws == null:
		return

	_ws.poll()
	var st := _ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if not _was_open:
			_was_open = true
			connected = true
			status_changed.emit(true, "Conectado • Aguardando código...")
		while _ws.get_available_packet_count() > 0:
			var pkt := _ws.get_packet()
			if _ws.was_string_packet():
				_handle_message(pkt.get_string_from_utf8())
	elif st == WebSocketPeer.STATE_CLOSED:
		connected = false
		_was_open = false
		_ws = null
		status_changed.emit(false, "Reconectando ao servidor de salas...")
		_reconnect_timer = 2.0


func _handle_message(raw: String) -> void:
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var msg: Dictionary = parsed
	var mtype: String = str(msg.get("type", ""))
	match mtype:
		"room_created":
			room_code = str(msg.get("room", ""))
			join_url = str(msg.get("join_url", ""))
			var ips_v: Variant = msg.get("lan_ips", [])
			lan_ips = ips_v if ips_v is Array else []
			connected = true
			status_changed.emit(true, "SALA %s AO VIVO" % room_code)
			room_opened.emit(room_code, join_url, lan_ips)
			if not _last_state_json.is_empty():
				_send_raw(_last_state_json)
		"client_connected":
			client_connected.emit(str(msg.get("client_id", "")))
		"client_disconnected":
			client_disconnected.emit(str(msg.get("client_id", "")))
		"action":
			var cid := str(msg.get("client_id", ""))
			var act := str(msg.get("action", ""))
			var p: Variant = msg.get("payload", {})
			var payload: Dictionary = p if p is Dictionary else {}
			client_action.emit(cid, act, payload)


func _send_raw(json_str: String) -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(json_str)


func broadcast_state(state_payload: Dictionary) -> void:
	if not active:
		return
	var env := {
		"type": "state",
		"room": room_code,
		"payload": state_payload,
	}
	_last_state_json = JSON.stringify(env)
	_send_raw(_last_state_json)


func send_private_state(target_client_id: String, payload: Dictionary) -> void:
	if not active or target_client_id.is_empty():
		return
	var env := {
		"type": "private_state",
		"room": room_code,
		"target_client_id": target_client_id,
		"payload": payload,
	}
	_send_raw(JSON.stringify(env))


func kick_client(target_client_id: String) -> void:
	if not active or target_client_id.is_empty():
		return
	var env := {
		"type": "kick_client",
		"room": room_code,
		"target_client_id": target_client_id,
	}
	_send_raw(JSON.stringify(env))
