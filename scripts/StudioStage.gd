class_name StudioStage
extends Node3D

## Estúdio de TV 3D Party-Game PC-First — SHOW DO BUIU 3D v3.6.0.
## Estúdio circular azul-marinho/roxo/dourado sem fundo preto vazio, arquibancada curva de 5 degraus
## com 120 bonequinhos 3D estilizados (MultiMeshInstance3D com cores por instância + animação idle/cheer/gasp),
## palco central escalonado, púlpito dourado, 7 bancadas VIP coloridas e iluminação 3-Point ACES sem estouro.

const DAIS_HEIGHT: float = 0.36
const HOT_SEAT_HEIGHT: float = 0.48
const VIP_RISER_Y: float = 0.16
const VIP_CHAIR_HEIGHT: float = 0.46

const CROWD_TIERS: int = 5
const CROWD_PER_TIER_SIDE: int = 12 # 12 * 5 * 2 lados = 120 bonequinhos 3D!
const CROWD_TOTAL: int = CROWD_TIERS * CROWD_PER_TIER_SIDE * 2

const MOODS := {
	"studio": {"accent": Color("#3d7bff")},
	"intro": {"accent": Color("#4c8dff")},
	"tension": {"accent": Color("#7a4dff")},
	"correct": {"accent": Color("#25d07a")},
	"wrong": {"accent": Color("#ff3b52")},
	"million": {"accent": Color("#ffb52e")},
	"heist": {"accent": Color("#ff8a3d")},
	"duel_x1": {"accent": Color("#ff3d5a")},
	"finale": {"accent": Color("#b04dff")},
	"locker": {"accent": Color("#3d7bff")},
}

var host_intro_pos := Vector3(0.0, DAIS_HEIGHT, 1.05)
var host_duel_pos := Vector3(-1.55, DAIS_HEIGHT, -0.35)
var host_duel_rot_y: float = PI * 0.5

var hot_seat_anchor := Vector3(1.55, DAIS_HEIGHT, -0.35)
var hot_seat_stand_anchor := Vector3(1.55, DAIS_HEIGHT, 0.72)
var hot_seat_facing_rot_y: float = -PI * 0.5

var led_wall: LedWall3D
var world_env: WorldEnvironment
var vip_chairs: Array[Dictionary] = []
var hot_chair_node: Node3D = null

# Plateia 3D animada (120 bonequinhos via MultiMeshInstance3D)
const CROWD_BODIES := ["buiu", "windust", "juju", "nynxy", "remix", "fainho"]
const CROWD_POSES := ["idle", "cheer", "clap"]
var _crowd_mms: Array = []
var _crowd_specs: Array[Dictionary] = []
var _crowd_cheer_timer: float = 0.0
var _crowd_gasp_timer: float = 0.0

var _stage_static_lights: Array[Light3D] = []
var _locker_lights: Array[Light3D] = []
var _neon_mats: Array[StandardMaterial3D] = []
var _balcony_trim_mats: Array[StandardMaterial3D] = []
var _fx_mats: Array[ShaderMaterial] = []
var _beams: Array[Dictionary] = []
var _follow_spot_pivot: Node3D
var _follow_spot: SpotLight3D
var _follow_target_node: Node3D = null
var _follow_target_pos := Vector3(0.0, 1.2, 0.0)
var _follow_enabled: bool = false
var _confetti_emitters: Array[CPUParticles3D] = []
var _leader_crown: Node3D
var _crown_target_node: Node3D = null
var _is_locker_lighting: bool = false

var _elapsed: float = 0.0
var _mood_name: String = "studio"
var _target_accent := Color("#3d7bff")
var _current_accent := Color("#3d7bff")


func _ready() -> void:
	_build_environment()
	_build_studio_architecture()
	_build_reflective_floor()
	_build_central_stage()
	_build_vip_chairs()
	_build_curved_bleachers_and_crowd()
	_build_three_point_lighting()
	_build_confetti_cannons()
	_build_leader_crown()

	# Telão LED curvo dourado ao fundo (sem letreiro 3D superior cortando no topo!)
	led_wall = LedWall3D.new()
	led_wall.position = Vector3(0.0, 4.18, -8.30)
	led_wall.scale = Vector3(0.92, 0.85, 1.0)
	add_child(led_wall)


func _build_environment() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#04060f")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#5a6bb5")
	env.ambient_light_energy = 0.34
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.tonemap_white = 6.0

	env.ssr_enabled = true
	env.ssr_max_steps = 56
	env.ssr_fade_in = 0.12
	env.ssr_fade_out = 2.2
	env.ssao_enabled = true
	env.ssao_radius = 0.8
	env.ssao_intensity = 1.6

	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 0.95
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.05
	for lv in range(7):
		env.set_glow_level(lv, lv >= 1 and lv <= 4)

	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.06
	env.fog_enabled = false
	env.volumetric_fog_enabled = false
	world_env.environment = env
	add_child(world_env)

	var probe := ReflectionProbe.new()
	probe.size = Vector3(34.0, 15.0, 34.0)
	probe.position = Vector3(0.0, 4.8, -1.0)
	probe.intensity = 0.8
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(probe)


func set_ultra_quality(ultra: bool) -> void:
	if world_env == null or world_env.environment == null:
		return
	var env := world_env.environment
	env.ssr_enabled = ultra
	env.ssao_enabled = ultra
	env.fog_enabled = false
	env.volumetric_fog_enabled = false


func _make_studio_mat(color: Color, metallic: float = 0.2, roughness: float = 0.55) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m


func _make_neon_mat(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.25
	return m


func _fx_mat(code: String) -> ShaderMaterial:
	var m := StudioFx.shader_mat(code)
	_fx_mats.append(m)
	return m


func _build_studio_architecture() -> void:
	## Estúdio noturno: paredes de ripas de LED, pórtico do telão, telões laterais, treliças e feixes móveis
	var wall := StudioFx.part(self, StudioFx.cylinder(17.2, 17.2, 12.6, 96), _fx_mat(StudioFx.WALL), Vector3(0.0, 6.1, -1.0))
	(wall.mesh as CylinderMesh).cap_top = false
	(wall.mesh as CylinderMesh).cap_bottom = false
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ceil_mesh := StudioFx.part(self, StudioFx.cylinder(17.4, 17.4, 0.3), _make_studio_mat(Color("#05070f"), 0.1, 0.95), Vector3(0.0, 12.3, -1.0))
	ceil_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var dark := _make_studio_mat(Color("#0e1532"), 0.55, 0.32)
	var gold := _make_studio_mat(Color("#d9a441"), 0.95, 0.24)
	var gold_line := _make_neon_mat(StudioFx.GOLD, 2.2)
	var truss := _make_studio_mat(Color("#1a2036"), 0.85, 0.38)

	for side in [-1.0, 1.0]:
		# Pórtico em camadas que emoldura o telão
		for k in range(3):
			var x: float = side * (7.35 + float(k) * 0.62)
			var h: float = 7.4 - float(k) * 0.9
			StudioFx.part(self, StudioFx.rounded_box(Vector3(0.46, h, 0.5), 0.1), dark, Vector3(x, h * 0.5, -8.15 + float(k) * 0.28))
			StudioFx.part(self, StudioFx.rounded_box(Vector3(0.035, h - 0.5, 0.03), 0.012, 2), gold_line, Vector3(x - side * 0.16, h * 0.5, -7.88 + float(k) * 0.28))
		# Telão lateral
		var scr := StudioFx.part(self, StudioFx.rounded_box(Vector3(6.6, 2.3, 0.12), 0.05), _make_studio_mat(Color("#0a0f22"), 0.6, 0.3), Vector3(side * 12.5, 6.7, -4.6), Vector3(0.0, side * -0.86, 0.0))
		var q := QuadMesh.new()
		q.size = Vector2(6.3, 2.0)
		StudioFx.part(scr, q, _fx_mat(StudioFx.SCREEN), Vector3(0.0, 0.0, 0.075))
		StudioFx.part(scr, StudioFx.rounded_box(Vector3(6.62, 0.05, 0.16), 0.02, 2), gold, Vector3(0.0, -1.17, 0.0))

	# Treliça dupla no teto com refletores móveis
	for spec in [[9.6, 8.9, 0.07], [9.6, 9.35, 0.07], [5.4, 9.5, 0.06]]:
		StudioFx.part(self, StudioFx.ring(float(spec[0]), float(spec[2])), truss, Vector3(0.0, float(spec[1]), -1.6))
	for i in range(40):
		var a := TAU * float(i) / 40.0
		StudioFx.part(self, StudioFx.cylinder(0.025, 0.025, 0.5, 6), truss, Vector3(sin(a) * 9.6, 9.12, cos(a) * 9.6 - 1.6), Vector3(0.0, -a, 0.5 if i % 2 == 0 else -0.5))
	var lens_mat := _make_neon_mat(Color("#dfe9ff"), 3.0)
	for i in range(14):
		var on_inner := i % 3 == 2
		var ang: float = lerpf(-2.5, 2.5, float(i) / 13.0)
		var rad := 5.4 if on_inner else 9.5
		var head := Node3D.new()
		head.position = Vector3(sin(ang) * rad, 9.1 if on_inner else 8.7, -cos(ang) * rad - 1.6)
		add_child(head)
		StudioFx.part(head, StudioFx.rounded_box(Vector3(0.34, 0.30, 0.46), 0.09), truss, Vector3.ZERO)
		StudioFx.part(head, StudioFx.cylinder(0.13, 0.13, 0.05, 20), lens_mat, Vector3(0.0, 0.0, -0.25), Vector3(PI * 0.5, 0.0, 0.0))
		var bm := StudioFx.shader_mat(StudioFx.BEAM)
		var cone := CylinderMesh.new()
		cone.top_radius = 0.10
		cone.bottom_radius = 1.25
		cone.height = 11.0
		cone.radial_segments = 28
		cone.cap_top = false
		cone.cap_bottom = false
		var beam := StudioFx.part(head, cone, bm, Vector3(0.0, 0.0, -5.7), Vector3(PI * 0.5, 0.0, 0.0))
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_beams.append({"head": head, "mat": bm, "phase": float(i) * 1.37, "gold": i % 4 == 1, "aim": Vector3(sin(ang) * 3.2, 0.0, -cos(ang) * 2.4)})


func _build_reflective_floor() -> void:
	StudioFx.part(self, StudioFx.cylinder(17.4, 17.4, 0.08, 96), _fx_mat(StudioFx.FLOOR), Vector3(0.0, -0.04, 0.0))


func _build_central_stage() -> void:
	## Palco em 3 degraus com fio de ouro, púlpito do apresentador e poltrona central
	var side_mat := _make_studio_mat(Color("#0d1434"), 0.6, 0.24)
	var top_mat := _fx_mat(StudioFx.DAIS)
	for st in [[3.62, 0.06], [3.30, 0.18], [3.0, 0.30]]:
		var r: float = st[0]
		var y: float = st[1]
		StudioFx.part(self, StudioFx.cylinder(r, r, 0.12, 96), top_mat if y > 0.25 else side_mat, Vector3(0.0, y, -0.35))
		var tm := _make_neon_mat(StudioFx.GOLD if y > 0.25 else StudioFx.BLUE, 2.4 if y > 0.25 else 1.7)
		_neon_mats.append(tm)
		StudioFx.part(self, StudioFx.ring(r, 0.013), tm, Vector3(0.0, y + 0.052, -0.35))

	var gold := _make_studio_mat(Color("#d9a441"), 0.95, 0.22)
	var body := _make_studio_mat(Color("#101a44"), 0.5, 0.25)
	var pod := Node3D.new()
	pod.position = Vector3(-1.05, DAIS_HEIGHT, -0.35)
	pod.rotation.y = PI * 0.16
	add_child(pod)
	StudioFx.part(pod, StudioFx.cylinder(0.34, 0.40, 0.05), gold, Vector3(0.0, 0.025, 0.0))
	StudioFx.part(pod, StudioFx.rounded_box(Vector3(0.50, 0.92, 0.34), 0.13, 6), body, Vector3(0.0, 0.52, 0.0))
	var qm := QuadMesh.new()
	qm.size = Vector2(0.30, 0.62)
	StudioFx.part(pod, qm, _fx_mat(StudioFx.SCREEN), Vector3(0.0, 0.52, 0.173))
	StudioFx.part(pod, StudioFx.rounded_box(Vector3(0.80, 0.055, 0.50), 0.027, 4), gold, Vector3(0.0, 1.02, 0.02), Vector3(0.14, 0.0, 0.0))
	StudioFx.part(pod, StudioFx.rounded_box(Vector3(0.72, 0.02, 0.42), 0.01, 2), body, Vector3(0.0, 1.052, 0.025), Vector3(0.14, 0.0, 0.0))
	var mic := _make_studio_mat(Color("#0b0e18"), 0.8, 0.35)
	StudioFx.part(pod, StudioFx.cylinder(0.008, 0.010, 0.30, 10), mic, Vector3(0.16, 1.18, 0.02), Vector3(-0.35, 0.0, 0.0))
	var tip := CapsuleMesh.new()
	tip.radius = 0.022
	tip.height = 0.085
	StudioFx.part(pod, tip, mic, Vector3(0.16, 1.33, -0.04), Vector3(-0.55, 0.0, 0.0))

	StudioFx.part(self, StudioFx.ring(0.62, 0.014), _make_neon_mat(StudioFx.GOLD, 2.6), hot_seat_anchor + Vector3(0.0, 0.01, 0.0))
	var hot_chair := _create_studio_chair(StudioFx.GOLD, HOT_SEAT_HEIGHT, true)
	hot_chair.position = hot_seat_anchor
	hot_chair.rotation.y = hot_seat_facing_rot_y
	add_child(hot_chair)
	hot_chair_node = hot_chair


func _create_studio_chair(accent: Color, seat_height: float, is_hot: bool) -> Node3D:
	## Poltrona estofada de cantos arredondados, com encosto envolvente e fio de luz na cor do jogador
	var group := Node3D.new()
	var fabric := _make_studio_mat(Color("#16225a") if is_hot else Color("#121a40"), 0.05, 0.62)
	fabric.rim_enabled = true
	fabric.rim = 0.5
	fabric.rim_tint = 0.6
	var gold := _make_studio_mat(Color("#d9a441"), 0.95, 0.24)
	var neon := _make_neon_mat(accent, 1.9)

	StudioFx.part(group, StudioFx.cylinder(0.30, 0.35, 0.035), gold, Vector3(0.0, 0.018, 0.0))
	StudioFx.part(group, StudioFx.cylinder(0.045, 0.06, maxf(0.15, seat_height - 0.14), 24), gold, Vector3(0.0, 0.03 + (seat_height - 0.14) * 0.5, 0.0))
	StudioFx.part(group, StudioFx.rounded_box(Vector3(0.66, 0.16, 0.60), 0.07, 5), fabric, Vector3(0.0, seat_height - 0.08, 0.02))

	var back_h: float = 0.92 if is_hot else 0.80
	# Encosto em 3 gomos, abraçando as costas
	for k in [-1, 0, 1]:
		var w: float = 0.30 if k == 0 else 0.20
		var px: float = float(k) * 0.235
		StudioFx.part(group, StudioFx.rounded_box(Vector3(w, back_h - absf(float(k)) * 0.10, 0.11), 0.05, 5), fabric,
			Vector3(px, seat_height + back_h * 0.5 - 0.03 - absf(float(k)) * 0.03, -0.29 + absf(float(k)) * 0.035), Vector3(-0.09, float(k) * -0.32, 0.0))
	StudioFx.part(group, StudioFx.rounded_box(Vector3(0.62, 0.022, 0.03), 0.01, 2), neon, Vector3(0.0, seat_height - 0.165, 0.30))
	for sx in [-1.0, 1.0]:
		StudioFx.part(group, StudioFx.rounded_box(Vector3(0.018, back_h * 0.78, 0.018), 0.008, 2), neon, Vector3(sx * 0.345, seat_height + back_h * 0.46, -0.235), Vector3(-0.09, 0.0, 0.0))
		StudioFx.part(group, StudioFx.rounded_box(Vector3(0.07, 0.10, 0.42), 0.034, 4), fabric, Vector3(sx * 0.36, seat_height + 0.03, -0.05))
	return group


func _create_vip_plaque(chair_idx: int, player_name: String, money: int, accent: Color) -> Dictionary:
	var root := Node3D.new()

	StudioFx.part(root, StudioFx.rounded_box(Vector3(1.20, 0.48, 0.10), 0.045, 5), _make_studio_mat(Color("#0d1434"), 0.6, 0.25), Vector3.ZERO)

	var vp := SubViewport.new()
	vp.size = Vector2i(512, 192)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)

	var bg := ColorRect.new()
	bg.size = Vector2(512, 192)
	bg.color = Color("#0b1230")
	vp.add_child(bg)
	var border_panel := Panel.new()
	border_panel.size = Vector2(512, 192)
	var bstyle := StyleBoxFlat.new()
	bstyle.bg_color = Color(0, 0, 0, 0)
	bstyle.border_color = Color(1, 1, 1, 0.0)
	bstyle.set_border_width_all(7)
	border_panel.add_theme_stylebox_override("panel", bstyle)
	vp.add_child(border_panel)
	var bar := ColorRect.new()
	bar.position = Vector2(0, 0)
	bar.size = Vector2(14, 192)
	bar.color = accent
	vp.add_child(bar)
	var name_lbl := Label.new()
	name_lbl.position = Vector2(34, 20)
	name_lbl.size = Vector2(460, 70)
	name_lbl.clip_text = true
	name_lbl.text = player_name.to_upper()
	name_lbl.add_theme_font_override("font", UiKit.font(800))
	name_lbl.add_theme_font_size_override("font_size", 54)
	name_lbl.add_theme_color_override("font_color", Color.WHITE)
	vp.add_child(name_lbl)
	var money_lbl := Label.new()
	money_lbl.position = Vector2(34, 98)
	money_lbl.size = Vector2(460, 70)
	money_lbl.text = GameConfig.format_money(money)
	money_lbl.add_theme_font_override("font", UiKit.font(700))
	money_lbl.add_theme_font_size_override("font_size", 50)
	money_lbl.add_theme_color_override("font_color", StudioFx.GOLD)
	vp.add_child(money_lbl)

	var face := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.12, 0.41)
	face.mesh = quad
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_texture = vp.get_texture()
	face.material_override = fmat
	face.position.z = 0.054
	root.add_child(face)

	return {
		"root": root,
		"bg": bg,
		"border_style": bstyle,
		"bar": bar,
		"name_lbl": name_lbl,
		"money_lbl": money_lbl,
	}


func _build_vip_chairs() -> void:
	## 7 Bancadas VIP em semicírculo colorido bem enquadrado na câmera (sem sobrepor o menu lateral!)
	var specs := [
		{"x": -5.95, "z": 1.65, "y": VIP_RISER_Y, "rot_y": 0.46},
		{"x": -5.35, "z": -0.68, "y": VIP_RISER_Y, "rot_y": 0.72},
		{"x": -4.15, "z": -2.95, "y": VIP_RISER_Y, "rot_y": 0.96},
		{"x": 0.0, "z": -4.75, "y": 0.36, "rot_y": 0.0},
		{"x": 4.15, "z": -2.95, "y": VIP_RISER_Y, "rot_y": -0.96},
		{"x": 5.35, "z": -0.68, "y": VIP_RISER_Y, "rot_y": -0.72},
		{"x": 5.95, "z": 1.65, "y": VIP_RISER_Y, "rot_y": -0.46},
	]

	var riser_mat := _make_studio_mat(Color("#0d1434"), 0.6, 0.24)
	var gold_mat := _make_studio_mat(Color("#e5b548"), 0.84, 0.26)

	for idx in range(specs.size()):
		var spec: Dictionary = specs[idx]
		var def: Dictionary = GameConfig.CONTESTANTS[idx]
		var accent: Color = def["color"]
		var riser_y: float = float(spec["y"])
		var base_pos := Vector3(float(spec["x"]), riser_y, float(spec["z"]))
		var rot_y: float = float(spec["rot_y"])

		var pad := MeshInstance3D.new()
		var pcyl := CylinderMesh.new()
		pcyl.top_radius = 0.96
		pcyl.bottom_radius = 1.08
		pcyl.height = riser_y
		pad.mesh = pcyl
		pad.material_override = riser_mat
		pad.position = Vector3(base_pos.x, riser_y * 0.5, base_pos.z)
		add_child(pad)

		var ring_mat := _make_neon_mat(accent, 1.9)
		StudioFx.part(self, StudioFx.ring(0.97, 0.013), ring_mat, Vector3(base_pos.x, riser_y + 0.004, base_pos.z))

		var chair := _create_studio_chair(accent, VIP_CHAIR_HEIGHT, false)
		chair.position = base_pos
		chair.rotation.y = rot_y
		add_child(chair)

		var forward := Vector3(sin(rot_y), 0.0, cos(rot_y))

		# Placa legível com Nome + R$ + mini botão de quiz colorido na bancada VIP
		var plaque := _create_vip_plaque(idx, def["name"], 0, accent)
		var plaque_node: Node3D = plaque["root"]
		plaque_node.position = base_pos + forward * 0.98 + Vector3(0.0, 0.25, 0.0)
		plaque_node.rotation = Vector3(-0.22, rot_y, 0.0)
		add_child(plaque_node)

		var buzzer := MeshInstance3D.new()
		var bsph := SphereMesh.new()
		bsph.radius = 0.065
		bsph.height = 0.08
		buzzer.mesh = bsph
		buzzer.material_override = ring_mat
		buzzer.position = base_pos + forward * 0.98 + Vector3(0.0, 0.50, 0.0)
		add_child(buzzer)

		var buzzer_rim := MeshInstance3D.new()
		var br_cyl := CylinderMesh.new()
		br_cyl.top_radius = 0.085
		br_cyl.bottom_radius = 0.095
		br_cyl.height = 0.03
		buzzer_rim.mesh = br_cyl
		buzzer_rim.material_override = gold_mat
		buzzer_rim.position = base_pos + forward * 0.98 + Vector3(0.0, 0.475, 0.0)
		add_child(buzzer_rim)

		var stand_anchor := Vector3(base_pos.x, 0.02, base_pos.z) + forward * 1.48

		vip_chairs.append({
			"index": idx,
			"seat_anchor": base_pos,
			"stand_anchor": stand_anchor,
			"facing_rot_y": rot_y,
			"seat_height": VIP_CHAIR_HEIGHT,
			"chair_node": chair,
			"ring_mat": ring_mat,
			"plaque": plaque,
			"color": accent,
		})


func _build_curved_bleachers_and_crowd() -> void:
	## Arquibancada curva em 5 degraus (esquerda e direita) + 120 bonequinhos 3D estilizados (MultiMeshInstance3D)
	var step_mat := _make_studio_mat(Color("#080c1c"), 0.1, 0.85)
	var riser_wall_mat := _make_studio_mat(Color("#0c1230"), 0.55, 0.3)
	var gold_rail_mat := _make_studio_mat(Color("#e5b548"), 0.82, 0.28)
	var balcony_glow := _make_neon_mat(StudioFx.BLUE, 1.8)
	_balcony_trim_mats.append(balcony_glow)

	var center_z: float = -0.60
	var base_r: float = 9.25
	var tier_dr: float = 1.12
	var tier_dh: float = 0.68

	# Constrói os 5 degraus curvos + mureta frontal com moldura dourada e neon azul/roxo nos 2 lados
	var wing_angles := [
		{"start": deg_to_rad(-124.0), "end": deg_to_rad(-36.0)},
		{"start": deg_to_rad(36.0), "end": deg_to_rad(124.0)},
	]

	for wing in wing_angles:
		var a0: float = float(wing["start"])
		var a1: float = float(wing["end"])
		var segs: int = 12
		var da: float = (a1 - a0) / float(segs)

		# Mureta frontal curva estilo varanda de TV com painel iluminado + corrimão dourado
		for s in range(segs):
			var ang: float = a0 + (float(s) + 0.5) * da
			var r_wall: float = base_r - 0.55
			var arc_len: float = r_wall * absf(da) + 0.14
			var wx: float = sin(ang) * r_wall
			var wz: float = -cos(ang) * r_wall + center_z

			var wall := MeshInstance3D.new()
			var wbox := BoxMesh.new()
			wbox.size = Vector3(arc_len, 0.92, 0.22)
			wall.mesh = wbox
			wall.material_override = riser_wall_mat
			wall.position = Vector3(wx, 0.46, wz)
			wall.rotation.y = -ang
			add_child(wall)

			var rail := MeshInstance3D.new()
			var rbox := BoxMesh.new()
			rbox.size = Vector3(arc_len + 0.04, 0.05, 0.26)
			rail.mesh = rbox
			rail.material_override = gold_rail_mat
			rail.position = Vector3(wx, 0.95, wz)
			rail.rotation.y = -ang
			add_child(rail)

			if true:
				var strip := MeshInstance3D.new()
				var sbox := BoxMesh.new()
				sbox.size = Vector3(arc_len * 0.98, 0.03, 0.03)
				strip.mesh = sbox
				strip.material_override = balcony_glow
				strip.position = Vector3(sin(ang) * (r_wall - 0.13), 0.74, -cos(ang) * (r_wall - 0.12) + center_z)
				strip.rotation.y = -ang
				add_child(strip)

		# 5 degraus crescentes da arquibancada
		for t in range(CROWD_TIERS):
			var rt: float = base_r + float(t) * tier_dr
			var yt: float = 0.68 + float(t) * tier_dh
			var step_h: float = yt
			for s in range(segs):
				var ang: float = a0 + (float(s) + 0.5) * da
				var arc_w: float = rt * absf(da) + 0.18
				var sx: float = sin(ang) * rt
				var sz: float = -cos(ang) * rt + center_z

				var tread := MeshInstance3D.new()
				var tbox := BoxMesh.new()
				tbox.size = Vector3(arc_w, step_h, tier_dr + 0.12)
				tread.mesh = tbox
				tread.material_override = step_mat
				tread.position = Vector3(sx, step_h * 0.5, sz)
				tread.rotation.y = -ang
				add_child(tread)

	# 120 pessoas: 6 corpos x 3 poses (parado, comemorando, batendo palma), com roupa variada e na penumbra
	var rng := RandomNumberGenerator.new()
	rng.seed = 202607
	_crowd_specs.clear()
	var counts := {}
	for w_i in range(2):
		var wing: Dictionary = wing_angles[w_i]
		var a0: float = float(wing["start"]) + 0.06
		var a1: float = float(wing["end"]) - 0.06
		for t in range(CROWD_TIERS):
			var rt: float = base_r + float(t) * tier_dr + 0.08
			var yt: float = 0.68 + float(t) * tier_dh
			for k in range(CROWD_PER_TIER_SIDE):
				var frac: float = (float(k) + 0.5) / float(CROWD_PER_TIER_SIDE)
				var ang: float = lerpf(a0, a1, clampf(frac + (0.025 if t % 2 == 1 else -0.025) + rng.randf_range(-0.012, 0.012), 0.03, 0.97))
				var px: float = sin(ang) * (rt + rng.randf_range(-0.10, 0.10))
				var pz: float = -cos(ang) * (rt + rng.randf_range(-0.10, 0.10)) + center_z
				var body: int = rng.randi() % CROWD_BODIES.size()
				counts[body] = int(counts.get(body, 0)) + 1
				_crowd_specs.append({
					"pos": Vector3(px, yt - 0.10, pz),
					"yaw": atan2(-px, -0.35 - pz) + rng.randf_range(-0.18, 0.18),
					"scale": rng.randf_range(0.93, 1.07),
					"phase": rng.randf_range(0.0, TAU),
					"speed": rng.randf_range(1.5, 2.6),
					"tier": t,
					"body": body,
					"slot": int(counts[body]) - 1,
					"clapper": rng.randf() < 0.45,
					"tint": Color.from_hsv(rng.randf(), rng.randf_range(0.0, 0.45), rng.randf_range(0.55, 1.0)),
				})

	var crowd_mat := StandardMaterial3D.new()
	crowd_mat.vertex_color_use_as_albedo = true
	crowd_mat.vertex_color_is_srgb = true
	crowd_mat.albedo_color = Color(0.34, 0.38, 0.58)
	crowd_mat.roughness = 0.8
	crowd_mat.rim_enabled = true
	crowd_mat.rim = 0.6
	crowd_mat.rim_tint = 0.3
	_crowd_mms.clear()
	for b in range(CROWD_BODIES.size()):
		var row: Array = []
		for pose in CROWD_POSES:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = load("res://assets/crowd/%s_%s.res" % [CROWD_BODIES[b], pose])
			mm.instance_count = int(counts.get(b, 0))
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "Plateia_%s_%s" % [CROWD_BODIES[b], pose]
			mmi.multimesh = mm
			mmi.material_override = crowd_mat
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi)
			row.append(mm)
		_crowd_mms.append(row)
	for sp in _crowd_specs:
		for mm in _crowd_mms[int(sp["body"])]:
			(mm as MultiMesh).set_instance_color(int(sp["slot"]), sp["tint"])

	var phone := QuadMesh.new()
	phone.size = Vector2(0.20, 0.20)
	var mm_ph := MultiMesh.new()
	mm_ph.transform_format = MultiMesh.TRANSFORM_3D
	mm_ph.mesh = phone
	mm_ph.instance_count = 34
	for i in range(mm_ph.instance_count):
		var sp: Dictionary = _crowd_specs[(i * 37) % _crowd_specs.size()]
		mm_ph.set_instance_transform(i, Transform3D(Basis(), (sp["pos"] as Vector3) + Vector3(0.0, 0.55, 0.0) + Basis(Vector3.UP, float(sp["yaw"])) * Vector3(0.16, 0.0, 0.30)))
	var phones := MultiMeshInstance3D.new()
	phones.multimesh = mm_ph
	phones.material_override = StudioFx.shader_mat(StudioFx.PHONES)
	phones.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(phones)

	_update_crowd_transforms(0.0)


func crowd_count() -> int:
	return _crowd_specs.size()


func _update_crowd_transforms(t_sec: float) -> void:
	if _crowd_mms.is_empty():
		return
	var cheer_w: float = clampf(_crowd_cheer_timer / 0.65, 0.0, 1.0)
	var gasp_w: float = clampf(_crowd_gasp_timer / 0.55, 0.0, 1.0)
	var hidden := Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0.0, -50.0, 0.0))
	for sp in _crowd_specs:
		var ph: float = float(sp["phase"])
		var spd: float = float(sp["speed"])
		var sway: float = sin(t_sec * spd + ph) * 0.03
		var jump: float = absf(sin(t_sec * 7.4 + ph)) * 0.16 * cheer_w
		var pitch: float = -0.16 * gasp_w
		var pose := 0
		if _placas_alvo > 0.5:
			pose = 1
		elif cheer_w > 0.05:
			# quem bate palma alterna rápido entre parado e palma; os outros levantam os braços
			pose = (2 if fmod(t_sec * 5.0 + ph, 1.0) < 0.55 else 0) if bool(sp["clapper"]) else 1
		var basis := Basis(Vector3.UP, float(sp["yaw"]) + sway) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.FORWARD, sway * (1.0 + cheer_w * 2.0))
		var xf := Transform3D(basis.scaled(Vector3.ONE * float(sp["scale"])), (sp["pos"] as Vector3) + Vector3(0.0, jump, 0.0))
		var row: Array = _crowd_mms[int(sp["body"])]
		for k in range(3):
			(row[k] as MultiMesh).set_instance_transform(int(sp["slot"]), xf if k == pose else hidden)


# --- Placas da plateia: A, B, C e D erguidas acima das cabeças ---
const PLACA_CORES := [Color("#3d7bff"), Color("#f43f5e"), Color("#22c55e"), Color("#f59e0b")]
var _placas: Array = []
var _placas_dono: Array[int] = []
var _placas_alt: float = 0.0
var _placas_alvo: float = 0.0


func _montar_placas() -> void:
	for k in range(4):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = PLACA_CORES[k]
		mat.emission_enabled = true
		mat.emission = PLACA_CORES[k]
		mat.emission_energy_multiplier = 0.55
		var letra := TextMesh.new()
		letra.text = GameConfig.LETTERS[k]
		# a fonte do jogo tem contornos sobrepostos, que viram buracos em malha 3D
		letra.font = ThemeDB.fallback_font
		letra.font_size = 44
		letra.pixel_size = 0.0098
		letra.depth = 0.02
		var branco := StandardMaterial3D.new()
		branco.albedo_color = Color.WHITE
		branco.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var par: Array = []
		for m in [[StudioFx.rounded_box(Vector3(0.46, 0.46, 0.04), 0.02, 3), mat], [letra, branco]]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = m[0]
			mm.instance_count = _crowd_specs.size()
			var node := MultiMeshInstance3D.new()
			node.multimesh = mm
			node.material_override = m[1]
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.visible = false
			add_child(node)
			par.append(node)
		_placas.append(par)


## Ergue as placas; pct = quanto da plateia (0..1) votou em cada letra.
func erguer_placas(pct: Array) -> void:
	if _placas.is_empty():
		_montar_placas()
	_placas_dono.clear()
	for i in range(_crowd_specs.size()):
		var r := randf()
		var k := 0
		while k < 3 and r > float(pct[k]):
			r -= float(pct[k])
			k += 1
		_placas_dono.append(k)
	_placas_alvo = 1.0
	_crowd_gasp_timer = 0.0


func baixar_placas() -> void:
	_placas_alvo = 0.0


func placas_erguidas() -> bool:
	return _placas_alvo > 0.5


func _atualizar_placas(delta: float) -> void:
	if _placas.is_empty() or (_placas_alvo == 0.0 and _placas_alt == 0.0):
		return
	_placas_alt = move_toward(_placas_alt, _placas_alvo, delta * 2.2)
	var some := Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0.0, -50.0, 0.0))
	for k in range(4):
		for node in _placas[k]:
			node.visible = _placas_alt > 0.0
	for i in range(_placas_dono.size()):
		var sp: Dictionary = _crowd_specs[i]
		var ph: float = float(sp["phase"])
		var sobe := clampf(_placas_alt * 1.6 - fmod(ph, 0.6), 0.0, 1.0)
		sobe = 1.0 - pow(1.0 - sobe, 3.0)
		var b := Basis(Vector3.UP, float(sp["yaw"]) + sin(_elapsed * 2.6 + ph) * 0.10) * Basis(Vector3.BACK, sin(_elapsed * 3.1 + ph) * 0.07)
		var pos: Vector3 = (sp["pos"] as Vector3) + Vector3(0.0, lerpf(0.25, 1.52, sobe) * float(sp["scale"]), 0.0) + b.z * 0.16
		for k in range(4):
			var meu: bool = k == _placas_dono[i] and sobe > 0.01
			(_placas[k][0].multimesh as MultiMesh).set_instance_transform(i, Transform3D(b, pos) if meu else some)
			(_placas[k][1].multimesh as MultiMesh).set_instance_transform(i, Transform3D(b, pos + b.z * 0.028) if meu else some)


func trigger_crowd_cheer(duration: float = 3.2) -> void:
	_crowd_gasp_timer = 0.0
	_crowd_cheer_timer = maxf(_crowd_cheer_timer, duration)


func trigger_crowd_gasp(duration: float = 2.2) -> void:
	_crowd_cheer_timer = 0.0
	_crowd_gasp_timer = maxf(_crowd_gasp_timer, duration)


func trigger_audience_cheer(duration: float = 2.6) -> void:
	trigger_crowd_cheer(duration)


func _build_three_point_lighting() -> void:
	## Iluminação 3-Point limpa e calibrada (ZERO cones de holofote aditivos e ZERO estouro branco!)
	# 1. KEY LIGHT quente suave (palco principal — sem sombra do teto!)
	var key := DirectionalLight3D.new()
	key.name = "StageKeyDir"
	key.light_color = Color("#fff5e8")
	key.light_energy = 0.95
	key.shadow_enabled = true
	key.shadow_bias = 0.14
	key.shadow_normal_bias = 1.6
	key.shadow_blur = 2.0
	key.position = Vector3(4.5, 9.2, 7.2)
	add_child(key)
	key.look_at(Vector3(0.0, 1.1, -0.5), Vector3.UP)
	_stage_static_lights.append(key)

	# 2. FILL LIGHT fria lateral suave (equilibra sombras no rosto/queixo sem lavar cores!)
	var fill := DirectionalLight3D.new()
	fill.name = "StageFillDir"
	fill.light_color = Color("#c4ddff")
	fill.light_energy = 0.30
	fill.shadow_enabled = false
	fill.position = Vector3(-6.0, 4.5, 5.5)
	add_child(fill)
	fill.look_at(Vector3(0.0, 1.2, -0.5), Vector3.UP)
	_stage_static_lights.append(fill)

	# 3. RIM LIGHT traseira discreta (recorta silhueta dos 7 amigos e da plateia!)
	var rim := DirectionalLight3D.new()
	rim.name = "StageRimDir"
	rim.light_color = Color("#7ea2ff")
	rim.light_energy = 0.95
	rim.shadow_enabled = false
	rim.position = Vector3(0.0, 7.8, -10.5)
	add_child(rim)
	rim.look_at(Vector3(0.0, 1.4, 0.0), Vector3.UP)
	_stage_static_lights.append(rim)

	# Luz de palco concentrada no centro + contraluz dourada lateral
	for sp in [[Vector3(1.5, 8.6, 6.0), Vector3(0.0, 1.0, -0.3), Color("#fff1dc"), 7.0, 24.0], [Vector3(-8.0, 6.5, -6.5), Vector3(0.0, 1.0, 0.0), Color("#ffb84a"), 9.0, 32.0], [Vector3(8.0, 6.5, -6.5), Vector3(0.0, 1.0, 0.0), Color("#5f8dff"), 9.0, 32.0]]:
		var sl := SpotLight3D.new()
		sl.light_color = sp[2]
		sl.light_energy = sp[3]
		sl.spot_range = 24.0
		sl.spot_attenuation = 0.8
		sl.spot_angle = sp[4]
		sl.light_specular = 0.12
		sl.position = sp[0]
		add_child(sl)
		sl.look_at(sp[1], Vector3.UP)
		_stage_static_lights.append(sl)

	# Refletor seguidor contido (apenas destaque sutil no jogador da vez, desligado no Vestiário!)
	_follow_spot_pivot = Node3D.new()
	_follow_spot_pivot.position = Vector3(0.0, 8.6, 4.4)
	add_child(_follow_spot_pivot)
	_follow_spot = SpotLight3D.new()
	_follow_spot.name = "FollowSpot"
	_follow_spot.light_color = Color("#fffbeb")
	_follow_spot.light_energy = 2.8
	_follow_spot.spot_range = 22.0
	_follow_spot.spot_angle = 20.0
	_follow_spot.visible = false
	_follow_spot_pivot.add_child(_follow_spot)

	# =========================================================================
	# RIG 3-POINT DEDICADO DO VESTIÁRIO 3D (MÁXIMO 3 LUZES LIMPAS!)
	# =========================================================================
	var l_key := DirectionalLight3D.new()
	l_key.name = "LockerKeyDir"
	l_key.light_color = Color("#fff6eb")
	l_key.light_energy = 1.0
	l_key.shadow_enabled = true
	l_key.shadow_bias = 0.12
	l_key.shadow_normal_bias = 1.4
	l_key.position = Vector3(3.2, 4.5, 4.2)
	add_child(l_key)
	l_key.look_at(Vector3(1.05, 1.15, 0.85), Vector3.UP)
	l_key.visible = false
	_locker_lights.append(l_key)

	var l_fill := DirectionalLight3D.new()
	l_fill.name = "LockerFillDir"
	l_fill.light_color = Color("#cfe2ff")
	l_fill.light_energy = 0.28
	l_fill.shadow_enabled = false
	l_fill.position = Vector3(-3.0, 2.8, 3.5)
	add_child(l_fill)
	l_fill.look_at(Vector3(1.05, 1.10, 0.85), Vector3.UP)
	l_fill.visible = false
	_locker_lights.append(l_fill)

	var l_rim := SpotLight3D.new()
	l_rim.name = "LockerRimSpot"
	l_rim.light_color = Color("#c7d2fe")
	l_rim.light_energy = 4.0
	l_rim.spot_range = 12.0
	l_rim.spot_angle = 42.0
	l_rim.shadow_enabled = false
	l_rim.position = Vector3(1.05, 3.4, -2.6)
	add_child(l_rim)
	l_rim.look_at(Vector3(1.05, 1.25, 0.85), Vector3.UP)
	l_rim.visible = false
	_locker_lights.append(l_rim)


func set_vip_chair_visible(index: int, is_visible: bool) -> void:
	if index < 0 or index >= vip_chairs.size():
		return
	var cnode: Variant = vip_chairs[index].get("chair_node", null)
	if cnode != null and is_instance_valid(cnode):
		(cnode as Node3D).visible = is_visible


func set_hot_chair_visible(is_visible: bool) -> void:
	if hot_chair_node != null and is_instance_valid(hot_chair_node):
		hot_chair_node.visible = is_visible


func update_vip_plaque(index: int, player_name: String, balance: int, color: Color, highlight: bool = false) -> void:
	if index < 0 or index >= vip_chairs.size():
		return
	var chair: Dictionary = vip_chairs[index]
	var p: Dictionary = chair["plaque"]
	(p["bg"] as ColorRect).color = Color("#1c2c6e") if highlight else Color("#0b1230")
	(p["border_style"] as StyleBoxFlat).border_color = StudioFx.GOLD if highlight else Color(1, 1, 1, 0.0)
	(p["bar"] as ColorRect).color = color
	(p["name_lbl"] as Label).text = player_name.to_upper().substr(0, 14)
	(p["money_lbl"] as Label).text = GameConfig.format_money(balance)


func highlight_vip_chair(active_idx: int) -> void:
	for i in range(vip_chairs.size()):
		var mat: StandardMaterial3D = vip_chairs[i]["ring_mat"]
		mat.emission_energy_multiplier = 3.4 if i == active_idx else 1.7


func set_follow_spotlight_node(target_node: Node3D) -> void:
	_follow_target_node = target_node
	_follow_enabled = (target_node != null)
	if _follow_spot:
		_follow_spot.visible = _follow_enabled and not _is_locker_lighting


func set_follow_spotlight_point(world_pt: Vector3) -> void:
	_follow_target_node = null
	_follow_target_pos = world_pt
	_follow_enabled = true
	if _follow_spot:
		_follow_spot.visible = not _is_locker_lighting


func clear_follow_spotlight() -> void:
	_follow_target_node = null
	_follow_enabled = false
	if _follow_spot:
		_follow_spot.visible = false


func _build_confetti_cannons() -> void:
	var cfgs := [
		{"pos": Vector3(-3.4, 7.0, -0.4), "color": Color("#facc15")},
		{"pos": Vector3(0.0, 7.4, -0.4), "color": Color("#38bdf8")},
		{"pos": Vector3(3.4, 7.0, -0.4), "color": Color("#ec4899")},
	]
	for cfg in cfgs:
		var cp := CPUParticles3D.new()
		cp.position = cfg["pos"]
		cp.emitting = false
		cp.one_shot = true
		cp.amount = 140
		cp.lifetime = 3.8
		cp.explosiveness = 0.42
		cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		cp.emission_box_extents = Vector3(2.2, 0.4, 1.8)
		cp.direction = Vector3(0.0, -1.0, 0.0)
		cp.spread = 45.0
		cp.initial_velocity_min = 1.2
		cp.initial_velocity_max = 3.2
		cp.gravity = Vector3(0.0, -2.3, 0.0)
		var quad := QuadMesh.new()
		quad.size = Vector2(0.14, 0.08)
		var qmat := StandardMaterial3D.new()
		qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		qmat.albedo_color = cfg["color"]
		quad.material = qmat
		cp.mesh = quad
		add_child(cp)
		_confetti_emitters.append(cp)


func _build_leader_crown() -> void:
	_leader_crown = Node3D.new()
	_leader_crown.visible = false
	add_child(_leader_crown)

	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("#facc15")
	gold.metallic = 0.94
	gold.roughness = 0.16
	gold.emission_enabled = true
	gold.emission = Color("#f59e0b")
	gold.emission_energy_multiplier = 0.70

	var gem := _make_neon_mat(Color("#38bdf8"), 1.6)

	var band := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.16
	torus.outer_radius = 0.22
	band.mesh = torus
	band.material_override = gold
	_leader_crown.add_child(band)

	for i in range(5):
		var ang := float(i) * TAU / 5.0
		var spike := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.01
		cone.bottom_radius = 0.055
		cone.height = 0.19
		spike.mesh = cone
		spike.material_override = gold
		spike.position = Vector3(sin(ang) * 0.18, 0.11, cos(ang) * 0.18)
		_leader_crown.add_child(spike)

		var jewel := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.032
		sph.height = 0.064
		jewel.mesh = sph
		jewel.material_override = gem
		jewel.position = Vector3(sin(ang) * 0.18, 0.21, cos(ang) * 0.18)
		_leader_crown.add_child(jewel)


func set_leader_crown_target(target: Node3D) -> void:
	_crown_target_node = target
	if _leader_crown != null:
		_leader_crown.visible = (target != null and is_instance_valid(target))


func burst_confetti(gold: bool = false) -> void:
	trigger_crowd_cheer(3.6)
	var colors := [Color("#facc15"), Color("#fde047"), Color("#f59e0b")] if gold else [Color("#facc15"), Color("#38bdf8"), Color("#ec4899")]
	for i in range(_confetti_emitters.size()):
		var cp := _confetti_emitters[i]
		var qmat: StandardMaterial3D = cp.mesh.material
		qmat.albedo_color = colors[i % colors.size()]
		cp.restart()
		cp.emitting = true


func set_mood(mood_name: String) -> void:
	_mood_name = mood_name
	var m: Dictionary = MOODS.get(mood_name, MOODS["studio"])
	_target_accent = m["accent"]
	_is_locker_lighting = (mood_name == "locker")

	for l in _stage_static_lights:
		if is_instance_valid(l):
			l.visible = not _is_locker_lighting
	for l in _locker_lights:
		if is_instance_valid(l):
			l.visible = _is_locker_lighting
	if _follow_spot != null:
		_follow_spot.visible = _follow_enabled and not _is_locker_lighting

	if world_env != null and world_env.environment != null:
		var env := world_env.environment
		env.fog_enabled = false
		env.volumetric_fog_enabled = false
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 1.08
		if _is_locker_lighting:
			env.ambient_light_energy = 0.38
		else:
			env.ambient_light_energy = 0.34


func audit_scene_lights(context_label: String = "") -> void:
	print("=== AUDITORIA DE LUZES E PLATEIA [%s] (mood=%s) ===" % [context_label, _mood_name])
	var stack: Array = [self]
	var active_cnt := 0
	while not stack.is_empty():
		var cur = stack.pop_back()
		if cur is Light3D:
			var l := cur as Light3D
			var eff_vis := l.is_visible_in_tree()
			if eff_vis:
				active_cnt += 1
			print("  [%s] %-16s (%s) energy=%.2f" % ["ON " if eff_vis else "OFF", l.name, l.get_class(), l.light_energy])
		for ch in cur.get_children():
			stack.append(ch)
	var env := world_env.environment
	print("  RESUMO: %d luzes ativas | plateia_3d=%d | cones=0 | exposure=%.2f glow_int=%.2f bloom=%.2f" % [
		active_cnt, _crowd_specs.size(), env.tonemap_exposure, env.glow_intensity, env.glow_bloom
	])


func _process(delta: float) -> void:
	_elapsed += delta
	var alpha: float = 1.0 - exp(-3.5 * delta)
	_current_accent = _current_accent.lerp(_target_accent, alpha)

	if _crowd_cheer_timer > 0.0:
		_crowd_cheer_timer = maxf(0.0, _crowd_cheer_timer - delta)
	if _crowd_gasp_timer > 0.0:
		_crowd_gasp_timer = maxf(0.0, _crowd_gasp_timer - delta)

	# Anima os 120 bonequinhos da arquibancada (balanço idle + pulinhos/braços no cheer + susto no gasp!)
	_update_crowd_transforms(_elapsed)
	_atualizar_placas(delta)

	# Coroa dourada 3D flutuando acima da cabeça do líder
	if _leader_crown != null and _crown_target_node != null and is_instance_valid(_crown_target_node):
		var crown_goal := _crown_target_node.global_position + Vector3(0.0, float(_crown_target_node.get_meta("topo", 1.95)) + 0.07 + sin(_elapsed * 3.2) * 0.02, 0.0)
		_leader_crown.global_position = _leader_crown.global_position.lerp(crown_goal, 1.0 - exp(-12.0 * delta))
		_leader_crown.rotation.y += delta * 1.45

	# Follow-spot acompanhando participante fora do Vestiário
	if _follow_enabled and not _is_locker_lighting and _follow_spot_pivot != null:
		var aim_pt := _follow_target_pos
		if _follow_target_node != null and is_instance_valid(_follow_target_node):
			aim_pt = _follow_target_node.global_position + Vector3(0.0, 1.0, 0.0)
		_follow_spot_pivot.look_at(aim_pt, Vector3.UP)

	# Piso, paredes, telões e feixes acompanham o clima da cena
	for fm in _fx_mats:
		fm.set_shader_parameter("accent", Vector3(_current_accent.r, _current_accent.g, _current_accent.b))
	for bm in _balcony_trim_mats:
		bm.emission = _current_accent
	var party: float = clampf(_crowd_cheer_timer, 0.0, 1.0)
	var calm: float = 0.35 if _mood_name in ["tension", "million"] else 1.0
	for b in _beams:
		var ph: float = float(b["phase"])
		var spd: float = (0.45 + party * 1.9) * calm
		var t: float = _elapsed * spd + ph
		var aim: Vector3 = (b["aim"] as Vector3) + Vector3(sin(t) * 3.4, 0.0, cos(t * 0.8 + ph) * 2.6)
		(b["head"] as Node3D).look_at(aim, Vector3.UP)
		var c: Color = StudioFx.GOLD if bool(b["gold"]) else _current_accent
		(b["mat"] as ShaderMaterial).set_shader_parameter("tint", Vector3(c.r, c.g, c.b))
		(b["mat"] as ShaderMaterial).set_shader_parameter("strength", (0.05 if _is_locker_lighting else 0.13) + party * 0.14)
