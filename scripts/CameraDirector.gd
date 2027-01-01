class_name CameraDirector
extends Node

## Diretor de câmera cinematográfico AAA com transições suaves, FOV dinâmico de tensão,
## screen-shake (camera punch), órbita Steam e close-up 3D de Vestiário/Showroom.

var camera: Camera3D
var current_pos := Vector3(0.0, 3.85, 10.6)
var current_look := Vector3(0.0, 2.2, -2.2)
var target_pos := Vector3(0.0, 3.85, 10.6)
var target_look := Vector3(0.0, 2.2, -2.2)
var target_fov: float = 44.0
var speed: float = 3.2
var drift_amp: float = 0.08
var elapsed: float = 0.0
var trauma: float = 0.0
var follow_node: Node3D = null
var preset_name: String = "title_orbit"


func setup(cam: Camera3D) -> void:
	camera = cam
	camera.fov = 44.0
	var attr := CameraAttributesPractical.new()
	attr.dof_blur_amount = 0.07
	attr.dof_blur_far_transition = 3.5
	camera.attributes = attr
	camera.far = 140.0
	camera.position = current_pos
	camera.look_at(current_look, Vector3.UP)


func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


func set_preset(preset: String, ctx: Dictionary = {}) -> void:
	preset_name = preset
	follow_node = null
	speed = 3.4
	drift_amp = 0.07
	target_fov = 44.0

	match preset:
		"title_orbit":
			target_pos = Vector3(0.0, 1.8, 8.4)
			target_look = Vector3(-1.75, 1.95, -0.6)
			speed = 1.8
			drift_amp = 0.0
			target_fov = 40.0
		"locker_showcase":
			# Close cinematográfico corpo inteiro (1.75m + chapéus e cadeira motorizada) no centro-direita!
			target_pos = Vector3(0.10, 1.58, 4.55)
			target_look = Vector3(0.36, 1.22, 0.88)
			speed = 4.6
			drift_amp = 0.015
			target_fov = 40.0
		"lobby":
			target_pos = Vector3(0.0, 4.4, 12.4)
			target_look = Vector3(0.0, 2.45, -2.2)
			drift_amp = 0.10
			target_fov = 47.0
		"wide":
			target_pos = Vector3(0.0, 3.95, 11.7)
			target_look = Vector3(0.0, 2.65, -2.4)
			drift_amp = 0.08
			target_fov = 47.5
		"host_intro":
			target_pos = Vector3(0.35, 2.05, 4.9)
			target_look = Vector3(0.0, 1.55, 0.8)
			speed = 3.8
			target_fov = 41.0
		"host_close":
			target_pos = Vector3(-0.25, 2.0, 2.85)
			target_look = Vector3(-1.55, 1.58, -0.35)
			speed = 4.0
			target_fov = 39.0
		"vip_chair":
			var seat_pos: Vector3 = ctx.get("seat_pos", Vector3(0.0, 0.16, 0.0))
			var dir := (Vector3(0.0, 0.0, 1.4) - seat_pos)
			dir.y = 0.0
			dir = dir.normalized()
			target_pos = seat_pos + dir * 3.05
			target_pos.y = seat_pos.y + 1.62
			target_look = Vector3(seat_pos.x, seat_pos.y + 1.05, seat_pos.z)
			speed = 4.0
			drift_amp = 0.035
			target_fov = 40.0
		"vip_gallery":
			target_pos = Vector3(0.0, 3.7, 9.6)
			target_look = Vector3(0.0, 1.4, -1.5)
			speed = 3.2
		"plateia":
			target_pos = Vector3(0.0, 2.9, 7.4)
			target_look = Vector3(0.0, 2.75, -3.0)
			speed = 2.6
			drift_amp = 0.16
			target_fov = 60.0
		"walk_track":
			follow_node = ctx.get("actor_node", null)
			speed = 4.0
			drift_amp = 0.03
		"duel":
			target_pos = Vector3(0.1, 2.55, 5.5)
			target_look = Vector3(0.0, 1.95, -1.6)
			speed = 3.4
		"hotseat_close":
			# De frente para quem respondeu, com espaço para o pulo acima do painel da pergunta
			target_pos = Vector3(-0.55, 1.75, 3.55)
			target_look = Vector3(1.22, 1.02, -0.30)
			speed = 4.0
			drift_amp = 0.03
			target_fov = 39.0
		"answer_closeup":
			# Enquadramento TV Show do Milhão (50/50): participante em close-up na metade DIREITA da tela!
			var apos: Vector3 = ctx.get("actor_pos", Vector3(1.55, 0.36, -0.35))
			var arot: float = float(ctx.get("actor_rot_y", -PI * 0.5))
			var is_mot: bool = bool(ctx.get("is_motorized", false))
			var fwd := Vector3(sin(arot), 0.0, cos(arot)).normalized()
			var cam_dir: Vector3 = (fwd + Vector3(0.0, 0.0, 0.36 if absf(fwd.x) > 0.7 else 0.0)).normalized()
			var dist: float = 2.7
			var look_y: float = apos.y + (0.74 if is_mot else 0.80)
			var cam_y: float = look_y + 0.30
			var cam_fwd := (-cam_dir).normalized()
			var cam_right := cam_fwd.cross(Vector3.UP).normalized()
			target_pos = Vector3(apos.x, 0.0, apos.z) + cam_dir * dist + Vector3(0.0, cam_y, 0.0)
			target_look = Vector3(apos.x, look_y, apos.z) - cam_right * 0.0
			speed = 4.8
			drift_amp = 0.014
			target_fov = 42.0
		"podium":
			target_pos = Vector3(-0.9, 1.75, 6.6)
			target_look = Vector3(-1.05, 1.45, 0.2)
			speed = 2.4
			drift_amp = 0.10
			target_fov = 40.0
		"tension":
			target_pos = Vector3(0.45, 2.15, 3.65)
			target_look = Vector3(0.55, 1.6, -0.5)
			speed = 2.8
			drift_amp = 0.04
			target_fov = 36.5
		"led_close":
			target_pos = Vector3(0.0, 4.7, 5.3)
			target_look = Vector3(0.0, 5.05, -8.4)
			speed = 4.2
			drift_amp = 0.02
		"celebration":
			target_pos = Vector3(0.0, 3.4, 8.2)
			target_look = Vector3(0.0, 2.4, -2.5)
			speed = 2.8
			drift_amp = 0.14
			target_fov = 46.0
		_:
			target_pos = Vector3(0.0, 3.9, 10.6)
			target_look = Vector3(0.0, 2.15, -2.3)


## Fecha no rosto devagar (suspense)
func punch_in() -> void:
	follow_node = null
	preset_name = "suspense"
	var dir := current_pos - current_look
	target_look = current_look + Vector3(0.0, 0.16, 0.0)
	target_pos = target_look + dir * 0.86
	target_fov = 37.0
	speed = 1.5
	drift_amp = 0.01


func _process(delta: float) -> void:
	if camera == null:
		return
	elapsed += delta

	if preset_name == "title_orbit":
		var ang := 0.10 + sin(elapsed * 0.20) * 0.13
		target_pos = Vector3(sin(ang) * 8.4 - 0.7, 1.75 + cos(elapsed * 0.27) * 0.12, cos(ang) * 8.4)
		target_look = Vector3(-1.75, 1.95, -0.6)
	elif follow_node != null and is_instance_valid(follow_node):
		var p: Vector3 = follow_node.global_position
		target_pos = Vector3(p.x * 0.48, p.y + 2.35, max(4.4, p.z + 4.3))
		target_look = Vector3(p.x, p.y + 1.15, p.z)

	var alpha: float = 1.0 - exp(-speed * delta)
	current_pos = current_pos.lerp(target_pos, alpha)
	current_look = current_look.lerp(target_look, alpha)
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-4.0 * delta))

	# fundo desfocado nos closes, tudo nítido nos planos abertos
	var attr := camera.attributes as CameraAttributesPractical
	if attr != null:
		attr.dof_blur_far_enabled = preset_name in ["answer_closeup", "suspense", "hotseat_close", "host_close", "locker_showcase"]
		attr.dof_blur_far_distance = current_pos.distance_to(current_look) + 1.3

	var drift_x: float = sin(elapsed * 0.55) * drift_amp
	var drift_y: float = cos(elapsed * 0.42) * (drift_amp * 0.45)

	var shake_off := Vector3.ZERO
	if trauma > 0.001:
		var mag := trauma * trauma * 0.22
		shake_off = Vector3(sin(elapsed * 47.0) * mag, cos(elapsed * 53.0) * mag, 0.0)
		trauma = maxf(0.0, trauma - delta * 1.9)

	camera.position = current_pos + Vector3(drift_x, drift_y, 0.0) + shake_off
	camera.look_at(current_look, Vector3.UP)
