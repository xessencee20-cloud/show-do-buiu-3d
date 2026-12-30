class_name AudioNarrator
extends Node

## Dublagem neural PT-BR nativa sem Python (buiu_tts.exe: Edge-TTS + Piper PT-BR offline + cache em disco)
## + Trilha sonora ambiente de estúdio / batimento cardíaco de tensão + SFX de auditório (aplausos, rufar, vinhetas).

signal subtitle_changed(speaker: String, text: String)
signal speaking_changed(is_speaking: bool)
signal tts_status_changed(ready: bool, label: String)
signal speech_finished(ok: bool, engine_used: String, duration: float, err_msg: String)

const TTS_PORT := 18765
const TTS_BASE := "http://127.0.0.1:18765"

var voice_id: String = "pt-BR-ThalitaMultilingualNeural"
var muted: bool = false
var bgm_enabled: bool = true
var is_speaking: bool = false
var helper_pid: int = -1
var backend_ready: bool = false
var piper_offline_ready: bool = false

var _voice_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _bgm_player: AudioStreamPlayer
var _http_tts: HTTPRequest
var _http_health: HTTPRequest
var _speak_seq: int = 0
var _active_seq: int = 0
var _sfx_bank: Dictionary = {}
var _bgm_bank: Dictionary = {}
var _current_bgm_mood: String = "off"


func _ready() -> void:
	_voice_player = AudioStreamPlayer.new()
	_voice_player.volume_db = 2.5
	_voice_player.finished.connect(_on_voice_finished)
	add_child(_voice_player)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.volume_db = -4.0
	add_child(_sfx_player)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.volume_db = -17.0
	add_child(_bgm_player)

	_http_tts = HTTPRequest.new()
	_http_tts.timeout = 22.0
	_http_tts.request_completed.connect(_on_tts_http_completed)
	add_child(_http_tts)

	_http_health = HTTPRequest.new()
	_http_health.timeout = 4.0
	_http_health.request_completed.connect(_on_health_completed)
	add_child(_http_health)

	_build_sfx_and_bgm_banks()
	_launch_native_tts_helper()


func _exit_tree() -> void:
	if helper_pid > 0:
		OS.kill(helper_pid)
		helper_pid = -1


func _launch_native_tts_helper() -> void:
	var exe_dir: String = OS.get_executable_path().get_base_dir()
	var helper_name: String = "buiu_tts.exe" if OS.get_name() == "Windows" else "buiu_tts"
	var candidates := [
		exe_dir.path_join(helper_name),
		ProjectSettings.globalize_path("res://build/win64").path_join(helper_name),
	]
	for path in candidates:
		if FileAccess.file_exists(path):
			helper_pid = OS.create_process(path, ["--port", str(TTS_PORT), "--parent-pid", str(OS.get_process_id())], false)
			break

	var timer := get_tree().create_timer(0.6)
	timer.timeout.connect(check_health)


func check_health() -> void:
	if _http_health.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return
	var err := _http_health.request(TTS_BASE + "/health")
	if err != OK:
		backend_ready = false
		tts_status_changed.emit(false, "Motor de voz iniciando...")


func _on_health_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and response_code == 200:
		var data: Variant = JSON.parse_string(body.get_string_from_utf8())
		if typeof(data) == TYPE_DICTIONARY and data.get("status") == "ok":
			backend_ready = true
			piper_offline_ready = bool(data.get("piperOffline", false))
			var label := "Voz Neural HD PT-BR (Edge-TTS 96kbps + Offline)" if piper_offline_ready else "Voz Neural HD PT-BR (Edge-TTS 96kbps)"
			tts_status_changed.emit(true, label)
			return
	backend_ready = false
	tts_status_changed.emit(false, "Aguardando motor de voz...")
	get_tree().create_timer(1.5).timeout.connect(check_health)


func set_voice(v_id: String) -> void:
	var valid := false
	for v in GameConfig.VOICES:
		if v["id"] == v_id:
			valid = true
			break
	voice_id = v_id if valid else "pt-BR-ThalitaMultilingualNeural"


func set_muted(flag: bool) -> void:
	muted = flag
	if muted:
		stop_speech()
		_bgm_player.stop()
	elif bgm_enabled and _current_bgm_mood != "off":
		set_bgm_mood(_current_bgm_mood)


func set_bgm_enabled(flag: bool) -> void:
	bgm_enabled = flag
	if not bgm_enabled or muted:
		_bgm_player.stop()
	elif _current_bgm_mood != "off":
		var mood := _current_bgm_mood
		_current_bgm_mood = "off"
		set_bgm_mood(mood)


func set_bgm_mood(mood: String) -> void:
	if _current_bgm_mood == mood and _bgm_player.playing:
		return
	_current_bgm_mood = mood
	if muted or not bgm_enabled or mood == "off" or not _bgm_bank.has(mood):
		_bgm_player.stop()
		return
	_bgm_player.stream = _bgm_bank[mood]
	_bgm_player.volume_db = -12.0 if mood == "tension" else (-14.0 if mood == "million" else -19.0)
	_bgm_player.play()


func stop_speech() -> void:
	var was_busy := is_speaking or _http_tts.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED
	_speak_seq += 1
	_http_tts.cancel_request()
	if _voice_player.playing:
		_voice_player.stop()
	_set_speaking(false)
	if was_busy:
		speech_finished.emit(false, "canceled", 0.0, "")


func _set_speaking(flag: bool) -> void:
	if is_speaking != flag:
		is_speaking = flag
		if _bgm_player != null and _bgm_player.playing:
			var base_db := -12.0 if _current_bgm_mood == "tension" else -19.0
			_bgm_player.volume_db = base_db - (5.0 if flag else 0.0)
		speaking_changed.emit(flag)


func speak(text: String, speaker: String = "BUIU", mood: String = "normal") -> void:
	var clean := text.strip_edges()
	if clean.is_empty():
		speech_finished.emit(true, "empty", 0.0, "")
		return

	subtitle_changed.emit(speaker, clean)

	if muted:
		speech_finished.emit(true, "muted", 0.0, "")
		return

	_speak_seq += 1
	_active_seq = _speak_seq
	_http_tts.cancel_request()
	if _voice_player.playing:
		_voice_player.stop()
	_set_speaking(false)

	var url := "%s/tts?text=%s&voice=%s&mood=%s" % [
		TTS_BASE,
		clean.uri_encode(),
		voice_id.uri_encode(),
		mood.uri_encode(),
	]
	var err := _http_tts.request(url)
	if err != OK:
		speech_finished.emit(false, "none", 0.0, "Erro ao requisitar TTS local (%d)" % err)


func _on_tts_http_completed(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if _active_seq != _speak_seq:
		return

	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200 or body.size() < 256:
		_set_speaking(false)
		var msg := "HTTP %d" % response_code if result == HTTPRequest.RESULT_SUCCESS else "Falha de conexão local (%d)" % result
		speech_finished.emit(false, "error", 0.0, msg)
		return

	var content_type := ""
	var engine_used := "edge-tts"
	for h in headers:
		var lower := h.to_lower()
		if lower.begins_with("content-type:"):
			content_type = lower.substr(13).strip_edges()
		elif lower.begins_with("x-tts-engine:"):
			engine_used = h.substr(13).strip_edges()

	var stream: AudioStream = null
	if content_type.contains("wav") or (body.size() >= 4 and body.slice(0, 4).get_string_from_ascii() == "RIFF"):
		stream = _decode_wav(body)
	else:
		var mp3 := AudioStreamMP3.new()
		mp3.data = body
		stream = mp3

	if stream == null:
		_set_speaking(false)
		speech_finished.emit(false, engine_used, 0.0, "Falha ao decodificar áudio")
		return

	_voice_player.stream = stream
	_voice_player.set_meta("engine_used", engine_used)
	_voice_player.play()
	_set_speaking(true)


func _on_voice_finished() -> void:
	_set_speaking(false)
	var dur: float = _voice_player.stream.get_length() if _voice_player.stream != null else 0.0
	var eng: String = str(_voice_player.get_meta("engine_used", "edge-tts"))
	speech_finished.emit(true, eng, dur, "")


func _decode_wav(bytes: PackedByteArray) -> AudioStreamWAV:
	if bytes.size() < 44:
		return null
	var channels: int = bytes.decode_u16(22)
	var sample_rate: int = bytes.decode_u32(24)
	var bits: int = bytes.decode_u16(34)

	var offset: int = 12
	var data_start: int = 44
	var data_size: int = bytes.size() - 44
	while offset + 8 <= bytes.size():
		var chunk_id := bytes.slice(offset, offset + 4).get_string_from_ascii()
		var chunk_len: int = bytes.decode_u32(offset + 4)
		if chunk_id == "data":
			data_start = offset + 8
			data_size = min(chunk_len, bytes.size() - data_start)
			break
		offset += 8 + chunk_len

	var wav := AudioStreamWAV.new()
	wav.mix_rate = sample_rate
	wav.stereo = (channels == 2)
	wav.format = AudioStreamWAV.FORMAT_16_BITS if bits == 16 else AudioStreamWAV.FORMAT_8_BITS
	wav.data = bytes.slice(data_start, data_start + data_size)
	return wav


# =============================================================================
# EFEITOS SONOROS + TRILHA DE ESTÚDIO E BATIMENTO DE TENSÃO (PCM NATIVO)
# =============================================================================
func _build_sfx_and_bgm_banks() -> void:
	_sfx_bank["fanfare"] = _synth_sequence([261.63, 329.63, 392.0, 523.25, 659.25], 0.10, 0.30, 0.24)
	_sfx_bank["walk"] = _synth_sequence([329.63, 392.0, 493.88, 659.25], 0.08, 0.22, 0.20)
	_sfx_bank["select"] = _synth_sequence([440.0, 554.37], 0.06, 0.10, 0.18)
	_sfx_bank["suspense"] = _synth_chord([110.0, 164.81, 220.0], 0.85, 0.20)
	_sfx_bank["card"] = _synth_sequence([620.0, 880.0], 0.05, 0.08, 0.16)
	_sfx_bank["correct"] = _synth_sequence([523.25, 659.25, 783.99, 1046.5], 0.08, 0.24, 0.25)
	_sfx_bank["million"] = _synth_sequence([523.25, 659.25, 783.99, 1046.5, 783.99, 1046.5, 1318.5], 0.09, 0.35, 0.28)
	_sfx_bank["wrong"] = _synth_sequence([220.0, 185.0, 138.59], 0.18, 0.32, 0.24)
	_sfx_bank["stop"] = _synth_sequence([392.0, 523.25], 0.12, 0.28, 0.20)
	_sfx_bank["applause"] = _synth_applause(1.8)
	_sfx_bank["heist_steal"] = _synth_sequence([392.0, 493.88, 587.33, 783.99, 987.77], 0.07, 0.26, 0.26)
	_sfx_bank["wager_lock"] = _synth_chord([130.81, 196.0, 261.63], 0.65, 0.25)
	_sfx_bank["minigame_fanfare"] = _synth_sequence([293.66, 369.99, 440.0, 587.33, 739.99, 880.0], 0.08, 0.35, 0.27)
	_sfx_bank["crown_shift"] = _synth_sequence([659.25, 783.99, 987.77, 1318.5], 0.06, 0.22, 0.22)
	_sfx_bank["ui_click"] = _synth_sequence([587.33], 0.02, 0.06, 0.14)
	_sfx_bank["equip_skin"] = _synth_sequence([523.25, 659.25, 1046.5], 0.05, 0.18, 0.22)
	_sfx_bank["whoosh"] = _synth_sequence([260.0, 420.0, 640.0], 0.04, 0.12, 0.14)

	_bgm_bank["studio"] = _synth_studio_loop(4.0)
	_bgm_bank["tension"] = _synth_heartbeat_loop(1.2)
	_bgm_bank["million"] = _synth_heartbeat_loop(0.92)


func play_sfx(name_key: String) -> void:
	if muted or not _sfx_bank.has(name_key):
		return
	_sfx_player.stream = _sfx_bank[name_key]
	_sfx_player.play()


func _synth_sequence(freqs: Array, step_sec: float, tail_sec: float, amp: float) -> AudioStreamWAV:
	var rate := 22050
	var total_sec := float(freqs.size()) * step_sec + tail_sec
	var count := int(total_sec * rate)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(rate)
		var sample := 0.0
		for idx in range(freqs.size()):
			var start_t := float(idx) * step_sec
			var dt := t - start_t
			if dt >= 0.0 and dt < step_sec + tail_sec:
				var env := minf(1.0, dt / 0.015) * exp(-dt * 4.5)
				sample += sin(TAU * float(freqs[idx]) * dt) * env * amp
		pcm.encode_s16(i * 2, int(clampf(sample, -0.95, 0.95) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.mix_rate = rate
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.data = pcm
	return wav


func _synth_chord(freqs: Array, dur_sec: float, amp: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(dur_sec * rate)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(rate)
		var env := minf(1.0, t / 0.05) * maxf(0.0, 1.0 - t / dur_sec)
		var sample := 0.0
		for f in freqs:
			sample += sin(TAU * float(f) * t) * env * (amp / float(freqs.size()))
		pcm.encode_s16(i * 2, int(clampf(sample, -0.95, 0.95) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.mix_rate = rate
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.data = pcm
	return wav


func _synth_applause(dur_sec: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(dur_sec * rate)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	var lp := 0.0
	for i in range(count):
		var t := float(i) / float(rate)
		var env := minf(1.0, t / 0.12) * maxf(0.0, 1.0 - t / dur_sec)
		var flutter := 0.65 + 0.35 * sin(TAU * 13.0 * t) * sin(TAU * 7.3 * t)
		var n := rng.randf_range(-1.0, 1.0)
		lp = lp * 0.72 + n * 0.28
		var sample := lp * env * flutter * 0.26
		pcm.encode_s16(i * 2, int(clampf(sample, -0.95, 0.95) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.mix_rate = rate
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.data = pcm
	return wav


func _synth_studio_loop(dur_sec: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(dur_sec * rate)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var chords := [
		[130.81, 196.00, 246.94],
		[146.83, 220.00, 261.63],
	]
	for i in range(count):
		var t := float(i) / float(rate)
		var bar := int(floor(t / 2.0)) % 2
		var pulse := 0.75 + 0.25 * sin(TAU * 1.0 * t)
		var sample := 0.0
		for f in chords[bar]:
			sample += sin(TAU * float(f) * t) * 0.065 * pulse
		pcm.encode_s16(i * 2, int(clampf(sample, -0.95, 0.95) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.mix_rate = rate
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	wav.data = pcm
	return wav


func _synth_heartbeat_loop(dur_sec: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(dur_sec * rate)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(rate)
		var sample := 0.0
		# "Tum-tum" cardíaco grave + drone de suspense
		for beat_t in [0.0, 0.22]:
			var dt := t - float(beat_t)
			if dt >= 0.0 and dt < 0.20:
				var env := minf(1.0, dt / 0.012) * exp(-dt * 18.0)
				sample += sin(TAU * 62.0 * dt) * env * 0.42
		sample += sin(TAU * 98.0 * t) * 0.055 + sin(TAU * 146.83 * t) * 0.035
		pcm.encode_s16(i * 2, int(clampf(sample, -0.95, 0.95) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.mix_rate = rate
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	wav.data = pcm
	return wav
