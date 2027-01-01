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
## Voz usada quando voice_id == "auto" (definida por quem apresenta)
var auto_voice: String = "pt-BR-AntonioNeural"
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
var _http_pre: HTTPRequest
var _pre_fila: Array[String] = []
var _sfx_pool: Array[AudioStreamPlayer] = []
var _speak_seq: int = 0
var _active_seq: int = 0
var _sfx_bank: Dictionary = {}
var _bgm_bank: Dictionary = {}
var _current_bgm_mood: String = "off"
var _bgm_duck_tween: Tween = null
var _health_failures: int = 0
var _relaunch_attempts: int = 0
var _last_engine_label: String = ""


func _ready() -> void:
	_setup_studio_audio_buses()

	_voice_player = AudioStreamPlayer.new()
	_voice_player.bus = "Voice"
	_voice_player.volume_db = 2.0
	_voice_player.finished.connect(_on_voice_finished)
	add_child(_voice_player)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.volume_db = -4.0
	add_child(_sfx_player)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = "BGM"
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

	# Grava em segundo plano as próximas falas, para entrarem sem atraso
	_http_pre = HTTPRequest.new()
	_http_pre.timeout = 22.0
	_http_pre.request_completed.connect(func(_r: int, _c: int, _h: PackedStringArray, _b: PackedByteArray): _proxima_gravacao())
	add_child(_http_pre)
	for i in range(4):
		var sp := AudioStreamPlayer.new()
		sp.volume_db = -4.0
		add_child(sp)
		_sfx_pool.append(sp)

	_build_sfx_and_bgm_banks()
	_launch_native_tts_helper()


func _setup_studio_audio_buses() -> void:
	# Bus "Voice" com compressão leve e EQ de rádio/TV para voz encorpada e presente por cima da trilha
	var v_idx: int = AudioServer.get_bus_index("Voice")
	if v_idx == -1:
		AudioServer.add_bus()
		v_idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(v_idx, "Voice")
		AudioServer.set_bus_send(v_idx, "Master")

		var comp := AudioEffectCompressor.new()
		comp.threshold = -14.0
		comp.ratio = 3.2
		comp.gain = 2.5
		comp.attack_us = 12.0
		comp.release_ms = 140.0
		AudioServer.add_bus_effect(v_idx, comp)

		var eq := AudioEffectEQ6.new()
		eq.set_band_gain_db(0, -4.0)  # 32 Hz: limpa graves sub-sônicos
		eq.set_band_gain_db(1, 1.5)   # 100 Hz: corpo de estúdio
		eq.set_band_gain_db(2, -1.0)  # 320 Hz: evita voz abafada
		eq.set_band_gain_db(3, 1.0)   # 1 kHz: clareza de dicção
		eq.set_band_gain_db(4, 2.5)   # 3.2 kHz: presença de apresentador de TV
		eq.set_band_gain_db(5, 1.5)   # 10 kHz: brilho natural
		AudioServer.add_bus_effect(v_idx, eq)

		# Um pouco da sala do estúdio, para a voz soar no palco e não num fone
		var sala := AudioEffectReverb.new()
		sala.room_size = 0.42
		sala.damping = 0.72
		sala.spread = 0.8
		sala.predelay_msec = 28.0
		sala.hipass = 0.25
		sala.dry = 1.0
		sala.wet = 0.085
		AudioServer.add_bus_effect(v_idx, sala)

	# Bus "BGM" dedicado para ducking automático suave (-8 dB enquanto o apresentador fala)
	if AudioServer.get_bus_index("BGM") == -1:
		AudioServer.add_bus()
		var b_idx: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(b_idx, "BGM")
		AudioServer.set_bus_send(b_idx, "Master")


func _exit_tree() -> void:
	if helper_pid > 0:
		OS.kill(helper_pid)
		helper_pid = -1


func _find_native_tts_helper() -> String:
	var exe_dir: String = OS.get_executable_path().get_base_dir()
	var helper_name: String = "buiu_tts.exe" if OS.get_name() == "Windows" else "buiu_tts"
	var candidates := [
		exe_dir.path_join(helper_name),
		ProjectSettings.globalize_path("res://build/win64").path_join(helper_name),
		ProjectSettings.globalize_path("res://tools/buiu_tts").path_join(helper_name),
	]
	for path in candidates:
		if FileAccess.file_exists(path):
			return path
	return ""


func _launch_native_tts_helper() -> void:
	var path := _find_native_tts_helper()
	if not path.is_empty():
		if helper_pid > 0:
			OS.kill(helper_pid)
			helper_pid = -1
		helper_pid = OS.create_process(path, ["--port", str(TTS_PORT), "--parent-pid", str(OS.get_process_id())], false)
		print("[AudioNarrator] Iniciando motor de voz nativo: %s (pid=%d, porta=%d)" % [path, helper_pid, TTS_PORT])
	else:
		print("[AudioNarrator] Aviso: binário nativo buiu_tts não encontrado localmente — verificando porta %d." % TTS_PORT)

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
			_health_failures = 0
			piper_offline_ready = bool(data.get("piperOffline", false))
			var label := "Voz Neural HD PT-BR (Edge-TTS + Estúdio)" if piper_offline_ready else "Voz Neural HD PT-BR (Edge-TTS)"
			_last_engine_label = label
			tts_status_changed.emit(true, label)
			return
	backend_ready = false
	_health_failures += 1
	if _health_failures >= 3 and _relaunch_attempts < 3:
		_health_failures = 0
		_relaunch_attempts += 1
		tts_status_changed.emit(false, "Reconectando motor de voz (%d/3)..." % _relaunch_attempts)
		_launch_native_tts_helper()
		return
	var hint := "Sem motor de voz (porta %d)" % TTS_PORT if _relaunch_attempts >= 3 else "Aguardando motor de voz..."
	tts_status_changed.emit(false, hint)
	get_tree().create_timer(2.0).timeout.connect(check_health)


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


func _get_bgm_base_db() -> float:
	match _current_bgm_mood:
		"tension":
			return -12.0
		"million":
			return -14.0
		_:
			return -18.5


func set_bgm_mood(mood: String) -> void:
	if _current_bgm_mood == mood and _bgm_player.playing:
		return
	_current_bgm_mood = mood
	if muted or not bgm_enabled or mood == "off" or not _bgm_bank.has(mood):
		_bgm_player.stop()
		return
	_bgm_player.stream = _bgm_bank[mood]
	_bgm_player.volume_db = _get_bgm_base_db() - (8.0 if is_speaking else 0.0)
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
			var target_db := _get_bgm_base_db() - (8.0 if flag else 0.0)
			if _bgm_duck_tween != null and _bgm_duck_tween.is_running():
				_bgm_duck_tween.kill()
			_bgm_duck_tween = create_tween()
			_bgm_duck_tween.tween_property(_bgm_player, "volume_db", target_db, 0.14 if flag else 0.45)
		speaking_changed.emit(flag)


func speak(text: String, speaker: String = "BUIU", mood: String = "normal") -> void:
	var clean := text.strip_edges()
	if clean.is_empty():
		speech_finished.emit(true, "empty", 0.0, "")
		return

	subtitle_changed.emit(speaker, HostLines.legenda(clean))

	if muted:
		speech_finished.emit(true, "muted", 0.0, "")
		return

	_speak_seq += 1
	_active_seq = _speak_seq
	_http_tts.cancel_request()
	if _voice_player.playing:
		_voice_player.stop()
	_set_speaking(false)

	var err := _http_tts.request(_url_fala(clean, mood))
	if err != OK:
		speech_finished.emit(false, "none", 0.0, "Erro ao requisitar TTS local (%d)" % err)


func ocupado() -> bool:
	return is_speaking or (_http_tts != null and _http_tts.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED)


func voz_atual() -> String:
	return auto_voice if voice_id == "auto" else voice_id


func _url_fala(texto: String, mood: String) -> String:
	return "%s/tts?text=%s&voice=%s&emocao=%s" % [TTS_BASE, texto.uri_encode(), voz_atual().uri_encode(), mood.uri_encode()]


## Deixa a fala pronta no cache do motor de voz. Não toca nada.
func preparar(texto: String, mood: String = "normal") -> void:
	if muted or not backend_ready or texto.strip_edges().is_empty():
		return
	_pre_fila.append(_url_fala(texto.strip_edges(), mood))
	if _pre_fila.size() > 6:
		_pre_fila.pop_front()
	if _http_pre.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
		_proxima_gravacao()


func _proxima_gravacao() -> void:
	if _pre_fila.is_empty() or _http_pre == null:
		return
	if _http_pre.request(_pre_fila.pop_front()) != OK:
		_pre_fila.clear()


func _on_tts_http_completed(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if _active_seq != _speak_seq:
		return

	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200 or body.size() < 256:
		_set_speaking(false)
		var msg := "HTTP %d" % response_code if result == HTTPRequest.RESULT_SUCCESS else "Falha de conexão local (%d)" % result
		tts_status_changed.emit(false, "⚠ Voz offline/indisponível (%s)" % msg)
		speech_finished.emit(false, "error", 0.0, msg)
		if result != HTTPRequest.RESULT_SUCCESS:
			check_health()
		return

	var content_type := ""
	var engine_used := "edge-tts-hd"
	var voice_used := voice_id
	for h in headers:
		var lower := h.to_lower()
		if lower.begins_with("content-type:"):
			content_type = lower.substr(13).strip_edges()
		elif lower.begins_with("x-tts-engine:"):
			engine_used = h.substr(13).strip_edges()
		elif lower.begins_with("x-tts-voice:"):
			voice_used = h.substr(12).strip_edges()

	# Aviso explícito caso caia em modo offline Piper (zero fallback robótico silencioso!)
	var next_label := ""
	if engine_used.contains("piper"):
		next_label = "⚠ Modo Offline (Piper — sem Edge-TTS)"
	else:
		var short_v := voice_used.replace("pt-BR-", "").replace("en-US-", "").replace("fr-FR-", "").replace("it-IT-", "").replace("de-DE-", "").replace("MultilingualNeural", " HD").replace("Neural", "")
		next_label = "Voz Neural HD: %s" % short_v
	if next_label != _last_engine_label:
		_last_engine_label = next_label
		tts_status_changed.emit(not engine_used.contains("piper"), next_label)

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
	var eng: String = str(_voice_player.get_meta("engine_used", "edge-tts-hd"))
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
	_sfx_bank["applause"] = _synth_palmas(3.2, 46.0)
	_sfx_bank["ovation"] = _synth_palmas(5.5, 95.0)
	_sfx_bank["drumroll"] = _synth_rufo(2.6)
	_sfx_bank["gasp"] = _synth_ohh(1.7)
	_sfx_bank["tick"] = _synth_sequence([1760.0], 0.02, 0.05, 0.16)
	_sfx_bank["vinheta"] = _synth_sequence([196.0, 261.63, 329.63, 392.0, 523.25, 392.0, 523.25, 659.25], 0.12, 0.7, 0.24)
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
	# Vários sons ao mesmo tempo (aplauso não corta a vinheta)
	var livre := _sfx_player
	for sp in _sfx_pool:
		if not sp.playing:
			livre = sp
			break
	livre.stream = _sfx_bank[name_key]
	livre.play()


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


func _wav_de(am: PackedFloat32Array, rate: int = 22050) -> AudioStreamWAV:
	var pico := 0.001
	for v in am:
		pico = maxf(pico, absf(v))
	var g := minf(1.0, 0.8 / pico)
	var pcm := PackedByteArray()
	pcm.resize(am.size() * 2)
	for i in range(am.size()):
		pcm.encode_s16(i * 2, int(am[i] * g * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.mix_rate = rate
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.data = pcm
	return wav


## Aplauso feito de palmas soltas (estalos curtos em horas aleatórias), não de chiado.
func _synth_palmas(dur: float, por_seg: float) -> AudioStreamWAV:
	var rate := 22050
	var am := PackedFloat32Array()
	am.resize(int(dur * rate))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for k in range(int(dur * por_seg)):
		var t0 := rng.randf() * (dur - 0.08)
		var env_g := minf(1.0, t0 / 0.35) * clampf((dur - t0) / (dur * 0.45), 0.0, 1.0)
		var amp := rng.randf_range(0.05, 0.20) * env_g
		var tom := rng.randf_range(750.0, 1900.0)
		var ini := int(t0 * rate)
		var lp := 0.0
		for i in range(int(0.035 * rate)):
			var t := float(i) / rate
			lp = lp * 0.45 + rng.randf_range(-1.0, 1.0) * 0.55
			am[ini + i] += (lp * 0.8 + sin(TAU * tom * t) * 0.35) * exp(-t * 150.0) * amp
	return _wav_de(am)


## Rufar de tambor crescendo até a batida final.
func _synth_rufo(dur: float) -> AudioStreamWAV:
	var rate := 22050
	var am := PackedFloat32Array()
	am.resize(int((dur + 0.5) * rate))
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var t0 := 0.0
	while t0 < dur:
		var forca := 0.10 + 0.30 * pow(t0 / dur, 1.6)
		var ini := int(t0 * rate)
		for i in range(int(0.07 * rate)):
			if ini + i >= am.size():
				break
			var t := float(i) / rate
			am[ini + i] += (sin(TAU * 185.0 * t) * 0.5 + rng.randf_range(-1.0, 1.0) * 0.5) * exp(-t * 55.0) * forca
		t0 += rng.randf_range(0.036, 0.046)
	var fim := int(dur * rate)
	for i in range(int(0.48 * rate)):
		var t := float(i) / rate
		am[fim + i] += (sin(TAU * (78.0 - 40.0 * t) * t) * 0.9 + rng.randf_range(-1.0, 1.0) * 0.35 * exp(-t * 30.0)) * exp(-t * 8.0) * 0.8
	return _wav_de(am)


## "Ohhh" da plateia: muitas vozes desafinadas descendo juntas.
func _synth_ohh(dur: float) -> AudioStreamWAV:
	var rate := 22050
	var am := PackedFloat32Array()
	am.resize(int(dur * rate))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for v in range(16):
		var f0 := rng.randf_range(120.0, 290.0)
		var atraso := rng.randf() * 0.18
		var fase := rng.randf() * TAU
		for i in range(int(atraso * rate), am.size()):
			var t := float(i) / rate - atraso
			var env := minf(1.0, t / 0.15) * pow(maxf(0.0, 1.0 - t / (dur - atraso)), 1.3)
			fase += TAU * f0 * (1.08 - 0.22 * t / dur) / rate
			am[i] += (sin(fase) + 0.55 * sin(fase * 2.0) + 0.28 * sin(fase * 3.0)) * env * 0.03
	return _wav_de(am)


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
