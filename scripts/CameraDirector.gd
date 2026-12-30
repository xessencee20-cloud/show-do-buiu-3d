class_name CameraDirector
extends Node

## Diretor de câmera cinematográfico com transições suaves e rastreamento da caminhada no palco.

var camera: Camera3D
var current_pos := Vector3(0.0, 3.85, 10.6)
var current_look := Vector3(0.0, 2.2, -2.2)
var target_pos := Vector3(0.0, 3.85, 10.6)
var target_look := Vector3(0.0, 2.2, -2.2)
var speed: float = 3.2
var drift_amp: float = 0.08
var elapsed: float = 0.0
var follow_node: Node3D = null
var preset_name: String = "lobby"


func setup(cam: Camera3D) -> void:
	camera = cam
	camera.fov = 44.0
	camera.far = 140.0
	camera.position = current_pos
	camera.look_at(current_look, Vector3.UP)


func set_preset(preset: String, ctx: Dictionary = {}) -> void:
	preset_name = preset
	follow_node = null
	speed = 3.2
	drift_amp = 0.07

	match preset:
		"title_orbit":
			target_pos = Vector3(0.0, 4.1, 11.4)
			target_look = Vector3(0.0, 2.25, -2.6)
			speed = 1.8
			drift_amp = 0.0
		"lobby":
			target_pos = Vector3(0.0, 4.4, 12.2)
			target_look = Vector3(0.0, 1.75, -2.2)
			drift_amp = 0.12
		"wide":
			target_pos = Vector3(0.0, 3.9, 10.6)
			target_look = Vector3(0.0, 2.15, -2.3)
			drift_amp = 0.09
		"host_intro":
			target_pos = Vector3(0.35, 2.05, 4.9)
			target_look = Vector3(0.0, 1.55, 0.8)
			speed = 3.6
		"host_close":
			target_pos = Vector3(-0.25, 2.0, 2.85)
			target_look = Vector3(-1.55, 1.58, -0.35)
			speed = 3.8
		"vip_chair":
			var seat_pos: Vector3 = ctx.get("seat_pos", Vector3(0.0, 0.16, 0.0))
			var dir := (Vector3(0.0, 0.0, 1.4) - seat_pos)
			dir.y = 0.0
			dir = dir.normalized()
			target_pos = seat_pos + dir * 3.05
			target_pos.y = seat_pos.y + 1.62
			target_look = Vector3(seat_pos.x, seat_pos.y + 1.05, seat_pos.z)
			speed = 3.8
			drift_amp = 0.04
		"vip_gallery":
			target_pos = Vector3(0.0, 3.7, 9.6)
			target_look = Vector3(0.0, 1.4, -1.5)
			speed = 3.0
		"walk_track":
			follow_node = ctx.get("actor_node", null)
			speed = 3.8
			drift_amp = 0.03
		"duel":
			target_pos = Vector3(0.1, 2.55, 5.5)
			target_look = Vector3(0.0, 1.95, -1.6)
			speed = 3.2
		"hotseat_close":
			target_pos = Vector3(0.15, 2.0, 2.75)
			target_look = Vector3(1.55, 1.45, -0.35)
			speed = 3.8
			drift_amp = 0.03
		"tension":
			target_pos = Vector3(0.45, 2.15, 3.65)
			target_look = Vector3(0.55, 1.6, -0.5)
			speed = 2.6
			drift_amp = 0.05
		"led_close":
			target_pos = Vector3(0.0, 4.7, 5.3)
			target_look = Vector3(0.0, 5.05, -8.4)
			speed = 4.0
			drift_amp = 0.02
		"celebration":
			target_pos = Vector3(0.0, 3.4, 8.2)
			target_look = Vector3(0.0, 2.4, -2.5)
			speed = 2.8
			drift_amp = 0.15
		_:
			target_pos = Vector3(0.0, 3.9, 10.6)
			target_look = Vector3(0.0, 2.15, -2.3)


func _process(delta: float) -> void:
	if camera == null:
		return
	elapsed += delta

	if preset_name == "title_orbit":
		var ang := sin(elapsed * 0.22) * 0.42
		target_pos = Vector3(sin(ang) * 11.4, 3.95 + cos(elapsed * 0.31) * 0.35, cos(ang) * 11.4)
		target_look = Vector3(0.0, 2.35, -2.6)
	elif follow_node != null and is_instance_valid(follow_node):
		var p: Vector3 = follow_node.global_position
		target_pos = Vector3(p.x * 0.48, p.y + 2.35, max(4.4, p.z + 4.3))
		target_look = Vector3(p.x, p.y + 1.15, p.z)

	var alpha: float = 1.0 - exp(-speed * delta)
	current_pos = current_pos.lerp(target_pos, alpha)
	current_look = current_look.lerp(target_look, alpha)

	var drift_x: float = sin(elapsed * 0.55) * drift_amp
	var drift_y: float = cos(elapsed * 0.42) * (drift_amp * 0.45)

	camera.position = current_pos + Vector3(drift_x, drift_y, 0.0)
	camera.look_at(current_look, Vector3.UP)
