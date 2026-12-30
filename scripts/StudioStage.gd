class_name StudioStage
extends Node3D

## Estúdio de TV 3D Forward+ para PC — SHOW DO BUIU (Edição Polida).
## VolumetricFog + 6 SpotLight3D + Follow-Spot dinâmico, reflexos SSR + ReflectionProbe,
## 8 pilares LED pulsantes, passarela animada, plateia luminosa viva, microfone de ouro e 3 canhões de confete.

const DAIS_HEIGHT: float = 0.36
const HOT_SEAT_HEIGHT: float = 0.48
const VIP_RISER_Y: float = 0.16
const VIP_CHAIR_HEIGHT: float = 0.46

const MOODS := {
	"studio": {"beam": Color("#38bdf8"), "accent": Color("#21c25e"), "energy": 14.5},
	"intro": {"beam": Color("#22c55e"), "accent": Color("#facc15"), "energy": 18.0},
	"tension": {"beam": Color("#f59e0b"), "accent": Color("#f59e0b"), "energy": 20.5},
	"correct": {"beam": Color("#22c55e"), "accent": Color("#34d399"), "energy": 21.5},
	"wrong": {"beam": Color("#ef4444"), "accent": Color("#f87171"), "energy": 19.5},
	"million": {"beam": Color("#facc15"), "accent": Color("#fde047"), "energy": 24.5},
	"heist": {"beam": Color("#f97316"), "accent": Color("#f59e0b"), "energy": 21.0},
	"duel_x1": {"beam": Color("#ef4444"), "accent": Color("#38bdf8"), "energy": 22.0},
	"finale": {"beam": Color("#ec4899"), "accent": Color("#a855f7"), "energy": 22.5},
	"locker": {"beam": Color("#f8fafc"), "accent": Color("#38bdf8"), "energy": 9.5},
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

var _spot_lights: Array[Dictionary] = []
var _beam_mats: Array[ShaderMaterial] = []
var _neon_mats: Array[StandardMaterial3D] = []
var _pillar_led_mats: Array[StandardMaterial3D] = []
var _runway_stripes: Array[StandardMaterial3D] = []
var _runway_mat: StandardMaterial3D
var _follow_spot_pivot: Node3D
var _follow_spot: SpotLight3D
var _follow_target_node: Node3D = null
var _follow_target_pos := Vector3(0.0, 1.2, 0.0)
var _follow_enabled: bool = false
var _audience_light_mat: StandardMaterial3D
var _audience_cheer_timer: float = 0.0
var _confetti_emitters: Array[CPUParticles3D] = []
var _leader_crown: Node3D
var _crown_target_node: Node3D = null

var _elapsed: float = 0.0
var _mood_name: String = "studio"
var _target_beam_color := Color("#38bdf8")
var _current_beam_color := Color("#38bdf8")
var _target_accent := Color("#21c25e")
var _current_accent := Color("#21c25e")
var _target_energy: float = 14.5


func _ready() -> void:
	_build_environment()
	_build_reflective_floor()
	_build_central_stage()
	_build_vip_chairs()
	_build_lighting_and_volumetrics()
	_build_studio_pillars_and_audience()
	_build_confetti_cannons()
	_build_leader_crown()
	_build_studio_marquee()

	led_wall = LedWall3D.new()
	led_wall.position = Vector3(0.0, 5.15, -8.4)
	add_child(led_wall)


func _build_environment() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()

	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#030816")
	sky_mat.sky_horizon_color = Color("#091936")
	sky_mat.ground_bottom_color = Color("#02050c")
	sky_mat.ground_horizon_color = Color("#07142b")
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#a8d1ff")
	env.ambient_light_energy = 0.52
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.12

	env.ssr_enabled = true
	env.ssr_max_steps = 64
	env.ssr_fade_in = 0.12
	env.ssr_fade_out = 1.8

	env.ssao_enabled = true
	env.ssao_radius = 0.85
	env.ssao_intensity = 1.1

	env.glow_enabled = true
	env.glow_intensity = 0.68
	env.glow_bloom = 0.26
	env.glow_hdr_threshold = 1.05

	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.015
	env.volumetric_fog_albedo = Color("#a5d8ff")
	env.volumetric_fog_anisotropy = 0.68
	env.volumetric_fog_length = 38.0

	world_env.environment = env
	add_child(world_env)

	var probe := ReflectionProbe.new()
	probe.size = Vector3(30.0, 14.0, 30.0)
	probe.position = Vector3(0.0, 4.5, -1.0)
	probe.intensity = 1.2
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(probe)


func set_ultra_quality(ultra: bool) -> void:
	if world_env == null or world_env.environment == null:
		return
	var env := world_env.environment
	env.ssr_enabled = ultra
	env.ssao_enabled = ultra
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.015 if ultra else 0.007


func _build_reflective_floor() -> void:
	var floor_mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 17.0
	cyl.bottom_radius = 17.0
	cyl.height = 0.08
	cyl.radial_segments = 72
	floor_mesh.mesh = cyl
	floor_mesh.position = Vector3(0.0, -0.04, 0.0)

	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color("#061022")
	floor_mat.metallic = 0.80
	floor_mat.roughness = 0.08
	floor_mat.clearcoat_enabled = true
	floor_mat.clearcoat = 1.0
	floor_mat.clearcoat_roughness = 0.05
	floor_mesh.material_override = floor_mat
	add_child(floor_mesh)

	var ring_specs := [
		{"r": 3.65, "c": Color("#21c25e")},
		{"r": 6.90, "c": Color("#38bdf8")},
		{"r": 10.6, "c": Color("#facc15")},
	]
	for spec in ring_specs:
		var mat := _make_neon_mat(spec["c"], 2.3)
		_neon_mats.append(mat)
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = float(spec["r"]) - 0.045
		torus.outer_radius = float(spec["r"]) + 0.045
		torus.rings = 72
		torus.ring_segments = 12
		ring.mesh = torus
		ring.material_override = mat
		ring.position = Vector3(0.0, 0.012, 0.0)
		add_child(ring)

	# Passarela iluminada central + faixas LED sequenciais que correm até o palco
	_runway_mat = StandardMaterial3D.new()
	_runway_mat.albedo_color = Color("#0d2847")
	_runway_mat.metallic = 0.55
	_runway_mat.roughness = 0.14
	_runway_mat.emission_enabled = true
	_runway_mat.emission = Color("#21c25e")
	_runway_mat.emission_energy_multiplier = 0.75

	var runway := MeshInstance3D.new()
	var rbox := BoxMesh.new()
	rbox.size = Vector3(2.2, 0.024, 4.6)
	runway.mesh = rbox
	runway.material_override = _runway_mat
	runway.position = Vector3(0.15, 0.012, 3.05)
	add_child(runway)

	for s in range(7):
		var smat := _make_neon_mat(Color("#facc15"), 1.6)
		_runway_stripes.append(smat)
		var stripe := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = Vector3(1.85, 0.012, 0.12)
		stripe.mesh = sbox
		stripe.material_override = smat
		stripe.position = Vector3(0.15, 0.026, 4.9 - float(s) * 0.58)
		add_child(stripe)


func _build_central_stage() -> void:
	var dais_mat := StandardMaterial3D.new()
	dais_mat.albedo_color = Color("#0a162f")
	dais_mat.metallic = 0.58
	dais_mat.roughness = 0.14
	dais_mat.clearcoat_enabled = true
	dais_mat.clearcoat = 0.92

	var dais := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 2.95
	cyl.bottom_radius = 3.18
	cyl.height = DAIS_HEIGHT
	cyl.radial_segments = 64
	dais.mesh = cyl
	dais.material_override = dais_mat
	dais.position = Vector3(0.0, DAIS_HEIGHT * 0.5, -0.35)
	add_child(dais)

	var dais_trim_mat := _make_neon_mat(Color("#21c25e"), 2.8)
	_neon_mats.append(dais_trim_mat)
	var dais_trim := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 2.96
	torus.outer_radius = 3.04
	torus.rings = 72
	dais_trim.mesh = torus
	dais_trim.material_override = dais_trim_mat
	dais_trim.position = Vector3(0.0, DAIS_HEIGHT - 0.01, -0.35)
	add_child(dais_trim)

	# Degrau frontal iluminado
	var step := MeshInstance3D.new()
	var sbox := BoxMesh.new()
	sbox.size = Vector3(2.2, DAIS_HEIGHT * 0.5, 0.56)
	step.mesh = sbox
	step.material_override = dais_mat
	step.position = Vector3(0.65, DAIS_HEIGHT * 0.25, 2.75)
	add_child(step)

	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = Color("#1e293b")
	metal_mat.metallic = 0.92
	metal_mat.roughness = 0.18

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color("#facc15")
	gold_mat.metallic = 0.95
	gold_mat.roughness = 0.15

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.08, 0.24, 0.42, 0.80)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.metallic = 0.25
	glass_mat.roughness = 0.06
	glass_mat.clearcoat_enabled = true

	var tbase := MeshInstance3D.new()
	var tbcyl := CylinderMesh.new()
	tbcyl.top_radius = 0.44
	tbcyl.bottom_radius = 0.62
	tbcyl.height = 0.72
	tbase.mesh = tbcyl
	tbase.material_override = metal_mat
	tbase.position = Vector3(0.0, DAIS_HEIGHT + 0.36, -0.35)
	add_child(tbase)

	var ttop := MeshInstance3D.new()
	var ttcyl := CylinderMesh.new()
	ttcyl.top_radius = 0.84
	ttcyl.bottom_radius = 0.78
	ttcyl.height = 0.08
	ttop.mesh = ttcyl
	ttop.material_override = glass_mat
	ttop.position = Vector3(0.0, DAIS_HEIGHT + 0.76, -0.35)
	add_child(ttop)

	var tglow := MeshInstance3D.new()
	var ttorus := TorusMesh.new()
	ttorus.inner_radius = 0.79
	ttorus.outer_radius = 0.84
	tglow.mesh = ttorus
	tglow.material_override = dais_trim_mat
	tglow.position = Vector3(0.0, DAIS_HEIGHT + 0.77, -0.35)
	add_child(tglow)

	# Monitores inclinados com tela azul-esmeralda luminosa na mesa central
	var mon_screen_mat := _make_neon_mat(Color("#0ea5e9"), 1.3)
	for ox in [-0.36, 0.36]:
		var mon := MeshInstance3D.new()
		var mbox := BoxMesh.new()
		mbox.size = Vector3(0.28, 0.04, 0.36)
		mon.mesh = mbox
		mon.material_override = metal_mat
		mon.position = Vector3(ox, DAIS_HEIGHT + 0.84, -0.35)
		mon.rotation.z = -0.35 if ox < 0.0 else 0.35
		add_child(mon)

		var scr := MeshInstance3D.new()
		var sbm := BoxMesh.new()
		sbm.size = Vector3(0.24, 0.01, 0.30)
		scr.mesh = sbm
		scr.material_override = mon_screen_mat
		scr.position = Vector3(ox, DAIS_HEIGHT + 0.865, -0.35)
		scr.rotation.z = -0.35 if ox < 0.0 else 0.35
		add_child(scr)

	# Púlpito do apresentador + microfone dourado de estúdio
	var podium := MeshInstance3D.new()
	var pcyl := CylinderMesh.new()
	pcyl.top_radius = 0.24
	pcyl.bottom_radius = 0.35
	pcyl.height = 0.94
	podium.mesh = pcyl
	podium.material_override = metal_mat
	podium.position = Vector3(-1.05, DAIS_HEIGHT + 0.47, -0.35)
	add_child(podium)

	var mic_stem := MeshInstance3D.new()
	var mscyl := CylinderMesh.new()
	mscyl.top_radius = 0.012
	mscyl.bottom_radius = 0.016
	mscyl.height = 0.28
	mic_stem.mesh = mscyl
	mic_stem.material_override = gold_mat
	mic_stem.position = Vector3(-1.05, DAIS_HEIGHT + 1.08, -0.35)
	mic_stem.rotation.z = 0.28
	add_child(mic_stem)

	var mic_head := MeshInstance3D.new()
	var msph := SphereMesh.new()
	msph.radius = 0.042
	msph.height = 0.084
	mic_head.mesh = msph
	mic_head.material_override = gold_mat
	mic_head.position = Vector3(-1.12, DAIS_HEIGHT + 1.21, -0.35)
	add_child(mic_head)

	# Cadeira Quente Central
	var hot_chair := _create_studio_chair(Color("#facc15"), HOT_SEAT_HEIGHT, true)
	hot_chair.position = hot_seat_anchor
	hot_chair.rotation.y = hot_seat_facing_rot_y
	add_child(hot_chair)
	hot_chair_node = hot_chair


func _create_studio_chair(accent: Color, seat_height: float, is_hot: bool) -> Node3D:
	var group := Node3D.new()

	var leather := StandardMaterial3D.new()
	leather.albedo_color = Color("#121e3a") if is_hot else Color("#0f172a")
	leather.roughness = 0.36
	leather.metallic = 0.18

	var chrome := StandardMaterial3D.new()
	chrome.albedo_color = Color("#cbd5e1")
	chrome.metallic = 0.94
	chrome.roughness = 0.14

	var neon := _make_neon_mat(accent, 2.5 if is_hot else 1.8)

	var base := MeshInstance3D.new()
	var bcyl := CylinderMesh.new()
	bcyl.top_radius = 0.32
	bcyl.bottom_radius = 0.38
	bcyl.height = 0.06
	base.mesh = bcyl
	base.material_override = chrome
	base.position.y = 0.03
	group.add_child(base)

	var ring := MeshInstance3D.new()
	var rtorus := TorusMesh.new()
	rtorus.inner_radius = 0.34
	rtorus.outer_radius = 0.38
	ring.mesh = rtorus
	ring.material_override = neon
	ring.position.y = 0.065
	group.add_child(ring)

	var stem_h: float = maxf(0.18, seat_height - 0.14)
	var stem := MeshInstance3D.new()
	var scyl := CylinderMesh.new()
	scyl.top_radius = 0.065
	scyl.bottom_radius = 0.08
	scyl.height = stem_h
	stem.mesh = scyl
	stem.material_override = chrome
	stem.position.y = 0.06 + stem_h * 0.5
	group.add_child(stem)

	var cushion := MeshInstance3D.new()
	var cbox := BoxMesh.new()
	cbox.size = Vector3(0.64, 0.10, 0.58)
	cushion.mesh = cbox
	cushion.material_override = leather
	cushion.position = Vector3(0.0, seat_height - 0.05, 0.02)
	group.add_child(cushion)

	var back_h: float = 0.88 if is_hot else 0.78
	var back := MeshInstance3D.new()
	var bbox := BoxMesh.new()
	bbox.size = Vector3(0.62, back_h, 0.11)
	back.mesh = bbox
	back.material_override = leather
	back.position = Vector3(0.0, seat_height + back_h * 0.5 - 0.02, -0.25)
	back.rotation.x = -0.08
	group.add_child(back)

	for sx in [-0.31, 0.31]:
		var strip := MeshInstance3D.new()
		var stbox := BoxMesh.new()
		stbox.size = Vector3(0.036, back_h * 0.84, 0.045)
		strip.mesh = stbox
		strip.material_override = neon
		strip.position = Vector3(sx, seat_height + back_h * 0.5 - 0.02, -0.22)
		strip.rotation.x = -0.08
		group.add_child(strip)

		var arm := MeshInstance3D.new()
		var abox := BoxMesh.new()
		abox.size = Vector3(0.08, 0.06, 0.44)
		arm.mesh = abox
		arm.material_override = leather
		arm.position = Vector3(sx * 1.05, seat_height + 0.22, -0.02)
		group.add_child(arm)

	return group


func _create_vip_plaque(chair_idx: int, player_name: String, money: int, accent: Color) -> Dictionary:
	var root := Node3D.new()

	var housing := MeshInstance3D.new()
	var hbox := BoxMesh.new()
	hbox.size = Vector3(1.18, 0.46, 0.08)
	housing.mesh = hbox
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color("#0f172a")
	hmat.metallic = 0.82
	hmat.roughness = 0.24
	housing.material_override = hmat
	root.add_child(housing)

	var vp := SubViewport.new()
	vp.size = Vector2i(512, 192)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)

	var bg := ColorRect.new()
	bg.size = Vector2(512, 192)
	bg.color = Color("#050d1e")
	vp.add_child(bg)

	var border_panel := Panel.new()
	border_panel.size = Vector2(512, 192)
	var bstyle := StyleBoxFlat.new()
	bstyle.bg_color = Color(0, 0, 0, 0)
	bstyle.border_color = accent
	bstyle.set_border_width_all(8)
	border_panel.add_theme_stylebox_override("panel", bstyle)
	vp.add_child(border_panel)

	var bar := ColorRect.new()
	bar.position = Vector2(8, 8)
	bar.size = Vector2(496, 38)
	bar.color = accent
	vp.add_child(bar)

	var tag_lbl := Label.new()
	tag_lbl.position = Vector2(8, 10)
	tag_lbl.size = Vector2(496, 34)
	tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag_lbl.text = "CADEIRA VIP #%d" % (chair_idx + 1)
	tag_lbl.add_theme_font_size_override("font_size", 22)
	tag_lbl.add_theme_color_override("font_color", Color("#020617"))
	vp.add_child(tag_lbl)

	var name_lbl := Label.new()
	name_lbl.position = Vector2(12, 56)
	name_lbl.size = Vector2(488, 56)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.text = player_name.to_upper()
	name_lbl.add_theme_font_size_override("font_size", 42)
	name_lbl.add_theme_color_override("font_color", Color.WHITE)
	vp.add_child(name_lbl)

	var money_lbl := Label.new()
	money_lbl.position = Vector2(12, 118)
	money_lbl.size = Vector2(488, 56)
	money_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	money_lbl.text = GameConfig.format_money(money)
	money_lbl.add_theme_font_size_override("font_size", 40)
	money_lbl.add_theme_color_override("font_color", Color("#4ade80"))
	vp.add_child(money_lbl)

	var face := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.12, 0.41)
	face.mesh = quad
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_texture = vp.get_texture()
	face.material_override = fmat
	face.position.z = 0.044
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
	# 7 cadeiras VIP em semicírculo de TV (3 esquerda, 1 centro elevado, 3 direita)
	var specs := [
		{"x": -6.15, "z": 1.65, "y": VIP_RISER_Y, "rot_y": 0.48},
		{"x": -5.55, "z": -0.65, "y": VIP_RISER_Y, "rot_y": 0.72},
		{"x": -4.25, "z": -2.95, "y": VIP_RISER_Y, "rot_y": 0.96},
		{"x": 0.0, "z": -4.85, "y": 0.36, "rot_y": 0.0},
		{"x": 4.25, "z": -2.95, "y": VIP_RISER_Y, "rot_y": -0.96},
		{"x": 5.55, "z": -0.65, "y": VIP_RISER_Y, "rot_y": -0.72},
		{"x": 6.15, "z": 1.65, "y": VIP_RISER_Y, "rot_y": -0.48},
	]

	var riser_mat := StandardMaterial3D.new()
	riser_mat.albedo_color = Color("#0b152a")
	riser_mat.metallic = 0.52
	riser_mat.roughness = 0.25

	for idx in range(specs.size()):
		var spec: Dictionary = specs[idx]
		var def: Dictionary = GameConfig.CONTESTANTS[idx]
		var accent: Color = def["color"]
		var riser_y: float = float(spec["y"])
		var base_pos := Vector3(float(spec["x"]), riser_y, float(spec["z"]))
		var rot_y: float = float(spec["rot_y"])

		var pad := MeshInstance3D.new()
		var pcyl := CylinderMesh.new()
		pcyl.top_radius = 0.95
		pcyl.bottom_radius = 1.06
		pcyl.height = riser_y
		pad.mesh = pcyl
		pad.material_override = riser_mat
		pad.position = Vector3(base_pos.x, riser_y * 0.5, base_pos.z)
		add_child(pad)

		var ring_mat := _make_neon_mat(accent, 1.8)
		var ring := MeshInstance3D.new()
		var rtorus := TorusMesh.new()
		rtorus.inner_radius = 0.94
		rtorus.outer_radius = 0.99
		ring.mesh = rtorus
		ring.material_override = ring_mat
		ring.position = Vector3(base_pos.x, riser_y + 0.006, base_pos.z)
		add_child(ring)

		var chair := _create_studio_chair(accent, VIP_CHAIR_HEIGHT, false)
		chair.position = base_pos
		chair.rotation.y = rot_y
		add_child(chair)

		var forward := Vector3(sin(rot_y), 0.0, cos(rot_y))
		var plaque := _create_vip_plaque(idx, def["name"], 0, accent)
		var plaque_node: Node3D = plaque["root"]
		plaque_node.position = base_pos + forward * 0.96 + Vector3(0.0, 0.24, 0.0)
		plaque_node.rotation = Vector3(-0.22, rot_y, 0.0)
		add_child(plaque_node)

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
	(p["bg"] as ColorRect).color = Color("#0b2942") if highlight else Color("#050d1e")
	(p["border_style"] as StyleBoxFlat).border_color = Color("#facc15") if highlight else color
	(p["bar"] as ColorRect).color = color
	(p["name_lbl"] as Label).text = player_name.to_upper().substr(0, 14)
	(p["money_lbl"] as Label).text = GameConfig.format_money(balance)


func highlight_vip_chair(active_idx: int) -> void:
	for i in range(vip_chairs.size()):
		var mat: StandardMaterial3D = vip_chairs[i]["ring_mat"]
		mat.emission_energy_multiplier = 4.0 if i == active_idx else 1.7


func set_follow_spotlight_node(target_node: Node3D) -> void:
	_follow_target_node = target_node
	_follow_enabled = (target_node != null)
	if _follow_spot:
		_follow_spot.visible = _follow_enabled


func set_follow_spotlight_point(world_pt: Vector3) -> void:
	_follow_target_node = null
	_follow_target_pos = world_pt
	_follow_enabled = true
	if _follow_spot:
		_follow_spot.visible = true


func clear_follow_spotlight() -> void:
	_follow_target_node = null
	_follow_enabled = false
	if _follow_spot:
		_follow_spot.visible = false


func _build_lighting_and_volumetrics() -> void:
	var key := SpotLight3D.new()
	key.light_color = Color("#fff7ed")
	key.light_energy = 26.0
	key.spot_range = 34.0
	key.spot_angle = 48.0
	key.spot_attenuation = 1.2
	key.shadow_enabled = true
	key.shadow_blur = 1.6
	key.light_volumetric_fog_energy = 1.5
	key.position = Vector3(0.5, 9.5, 7.6)
	add_child(key)
	key.look_at(Vector3(0.0, 1.2, -0.5), Vector3.UP)

	var rim := DirectionalLight3D.new()
	rim.light_color = Color("#7dd3fc")
	rim.light_energy = 0.9
	rim.position = Vector3(0.0, 8.0, -9.0)
	add_child(rim)
	rim.look_at(Vector3(0.0, 1.2, 0.0), Vector3.UP)

	for side_x in [-5.4, 5.4]:
		var vl := SpotLight3D.new()
		vl.light_color = Color("#fff7ed")
		vl.light_energy = 24.0
		vl.spot_range = 22.0
		vl.spot_angle = 52.0
		vl.position = Vector3(side_x * 0.92, 6.4, 4.2)
		add_child(vl)
		vl.look_at(Vector3(side_x, 0.9, -0.6), Vector3.UP)

	# Refletor seguidor de TV (acompanha participante na caminhada ou destaque VIP!)
	_follow_spot_pivot = Node3D.new()
	_follow_spot_pivot.position = Vector3(0.0, 8.9, 4.8)
	add_child(_follow_spot_pivot)
	_follow_spot = SpotLight3D.new()
	_follow_spot.light_color = Color("#fffbeb")
	_follow_spot.light_energy = 14.5
	_follow_spot.spot_range = 24.0
	_follow_spot.spot_angle = 18.0
	_follow_spot.light_volumetric_fog_energy = 3.2
	_follow_spot.visible = false
	_follow_spot_pivot.add_child(_follow_spot)

	var truss_mat := StandardMaterial3D.new()
	truss_mat.albedo_color = Color("#1e293b")
	truss_mat.metallic = 0.92
	truss_mat.roughness = 0.25

	var truss := MeshInstance3D.new()
	var ttorus := TorusMesh.new()
	ttorus.inner_radius = 7.65
	ttorus.outer_radius = 7.95
	ttorus.rings = 64
	truss.mesh = ttorus
	truss.material_override = truss_mat
	truss.position = Vector3(0.0, 8.6, -1.2)
	add_child(truss)

	var beam_shader := Shader.new()
	beam_shader.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
uniform vec3 beam_color : source_color = vec3(0.22, 0.74, 0.97);
uniform float intensity = 0.17;
void fragment() {
	float fresnel = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.7);
	float vfade = smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.75, UV.y);
	ALBEDO = beam_color;
	ALPHA = fresnel * vfade * intensity;
}
"""

	var beam_cfgs := [
		{"pos": Vector3(-5.8, 8.4, -3.5), "aim": Vector3(-1.4, 0.36, -0.35), "phase": 0.0},
		{"pos": Vector3(5.8, 8.4, -3.5), "aim": Vector3(1.4, 0.36, -0.35), "phase": 1.1},
		{"pos": Vector3(-3.2, 8.5, -5.6), "aim": Vector3(-5.0, 0.30, -0.70), "phase": 2.2},
		{"pos": Vector3(3.2, 8.5, -5.6), "aim": Vector3(5.0, 0.30, -0.70), "phase": 3.3},
		{"pos": Vector3(-4.4, 8.4, 2.8), "aim": Vector3(0.0, 0.36, -0.35), "phase": 4.4},
		{"pos": Vector3(4.4, 8.4, 2.8), "aim": Vector3(0.0, 0.36, -0.35), "phase": 5.5},
	]

	for cfg in beam_cfgs:
		var origin: Vector3 = cfg["pos"]
		var aim: Vector3 = cfg["aim"]
		var pivot := Node3D.new()
		pivot.position = origin
		add_child(pivot)
		pivot.look_at(aim, Vector3.UP)

		var spot := SpotLight3D.new()
		spot.light_color = Color("#38bdf8")
		spot.light_energy = 14.0
		spot.spot_range = 20.0
		spot.spot_angle = 22.0
		spot.light_volumetric_fog_energy = 4.2
		pivot.add_child(spot)

		var dist: float = origin.distance_to(aim)
		var cone := MeshInstance3D.new()
		var cmesh := CylinderMesh.new()
		cmesh.top_radius = 0.16
		cmesh.bottom_radius = 1.9
		cmesh.height = dist
		cmesh.cap_top = false
		cmesh.cap_bottom = false
		cmesh.radial_segments = 24
		cone.mesh = cmesh
		cone.rotation.x = PI * 0.5
		cone.position.z = -dist * 0.5
		var smat := ShaderMaterial.new()
		smat.shader = beam_shader
		cone.material_override = smat
		pivot.add_child(cone)

		_beam_mats.append(smat)
		_spot_lights.append({
			"pivot": pivot,
			"spot": spot,
			"base_aim": aim,
			"phase": float(cfg["phase"]),
		})


func _build_studio_pillars_and_audience() -> void:
	# 8 colunas arquitetônicas com faixas LED verticais contornando o estúdio
	var pillar_metal := StandardMaterial3D.new()
	pillar_metal.albedo_color = Color("#0f172a")
	pillar_metal.metallic = 0.88
	pillar_metal.roughness = 0.24

	for i in range(8):
		var angle := deg_to_rad(-145.0 + float(i) * (290.0 / 7.0))
		var r := 11.4
		var px := sin(angle) * r
		var pz := -cos(angle) * r - 0.8
		if absf(px) < 7.6 and pz < -6.5:
			continue # Não obstruir o telão LED gigante

		var col := MeshInstance3D.new()
		var cbox := BoxMesh.new()
		cbox.size = Vector3(0.42, 8.2, 0.42)
		col.mesh = cbox
		col.material_override = pillar_metal
		col.position = Vector3(px, 4.1, pz)
		col.rotation.y = -angle
		add_child(col)

		var led_mat := _make_neon_mat(Color("#21c25e"), 2.0)
		_pillar_led_mats.append(led_mat)
		var strip := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = Vector3(0.11, 7.6, 0.08)
		strip.mesh = sbox
		strip.material_override = led_mat
		strip.position = Vector3(px - sin(angle) * 0.22, 4.1, pz + cos(angle) * 0.22)
		strip.rotation.y = -angle
		add_child(strip)

	# Arquibancadas escuras + plateia luminosa viva via MultiMeshInstance3D
	var tier_mat := StandardMaterial3D.new()
	tier_mat.albedo_color = Color("#050c1c")
	tier_mat.roughness = 0.85

	for t in range(3):
		var tier := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 12.6 + float(t) * 1.4
		cyl.bottom_radius = 13.0 + float(t) * 1.4
		cyl.height = 0.72
		cyl.radial_segments = 48
		cyl.cap_top = false
		cyl.cap_bottom = false
		tier.mesh = cyl
		tier.material_override = tier_mat
		tier.position = Vector3(0.0, 0.36 + float(t) * 0.72, -1.0)
		add_child(tier)

	# 180 pontos luminosos de plateia/estúdio que vibram em comemorações
	_audience_light_mat = _make_neon_mat(Color("#bae6fd"), 2.2)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var sph := SphereMesh.new()
	sph.radius = 0.075
	sph.height = 0.15
	sph.radial_segments = 8
	sph.rings = 4
	mm.mesh = sph
	mm.instance_count = 180

	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for i in range(180):
		var ang := rng.randf_range(-2.35, 2.35)
		var rad := rng.randf_range(12.3, 15.6)
		var y := rng.randf_range(0.85, 3.4)
		var pos := Vector3(sin(ang) * rad, y, -cos(ang) * rad - 0.8)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos))

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _audience_light_mat
	add_child(mmi)


func _build_confetti_cannons() -> void:
	var cfgs := [
		{"pos": Vector3(-3.2, 6.8, -0.4), "color": Color("#facc15")},
		{"pos": Vector3(0.0, 7.3, -0.4), "color": Color("#4ade80")},
		{"pos": Vector3(3.2, 6.8, -0.4), "color": Color("#38bdf8")},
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
		cp.emission_box_extents = Vector3(1.8, 0.4, 1.5)
		cp.direction = Vector3(0.0, -1.0, 0.0)
		cp.spread = 42.0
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
	gold.metallic = 0.96
	gold.roughness = 0.14
	gold.emission_enabled = true
	gold.emission = Color("#f59e0b")
	gold.emission_energy_multiplier = 0.85

	var gem := _make_neon_mat(Color("#22c55e"), 2.4)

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

	var crown_light := OmniLight3D.new()
	crown_light.light_color = Color("#fde047")
	crown_light.light_energy = 1.6
	crown_light.omni_range = 2.6
	crown_light.position = Vector3(0.0, 0.15, 0.0)
	_leader_crown.add_child(crown_light)


func set_leader_crown_target(target: Node3D) -> void:
	_crown_target_node = target
	if _leader_crown != null:
		_leader_crown.visible = (target != null and is_instance_valid(target))


func _build_studio_marquee() -> void:
	var sign_lbl := Label3D.new()
	sign_lbl.text = "★  SHOW DO BUIU  ★"
	sign_lbl.font_size = 128
	sign_lbl.outline_size = 22
	sign_lbl.modulate = Color("#fef08a")
	sign_lbl.outline_modulate = Color("#15803d")
	sign_lbl.position = Vector3(0.0, 8.05, -8.15)
	sign_lbl.pixel_size = 0.0085
	add_child(sign_lbl)

	# Iluminação dedicada para a cadeira VIP #4 (centro-traseira elevada)
	var back_vip := SpotLight3D.new()
	back_vip.light_color = Color("#e0f2fe")
	back_vip.light_energy = 16.0
	back_vip.spot_range = 16.0
	back_vip.spot_angle = 36.0
	back_vip.position = Vector3(0.0, 6.4, -1.6)
	add_child(back_vip)
	back_vip.look_at(Vector3(0.0, 1.1, -4.85), Vector3.UP)

	# Partículas atmosféricas douradas flutuando sob os holofotes volumétricos
	var motes := CPUParticles3D.new()
	motes.position = Vector3(0.0, 3.6, -0.5)
	motes.amount = 75
	motes.lifetime = 8.0
	motes.preprocess = 4.0
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(8.5, 3.0, 6.5)
	motes.direction = Vector3(0.0, 1.0, 0.0)
	motes.spread = 180.0
	motes.gravity = Vector3(0.0, 0.03, 0.0)
	motes.initial_velocity_min = 0.04
	motes.initial_velocity_max = 0.14
	var mq := QuadMesh.new()
	mq.size = Vector2(0.045, 0.045)
	var mmat := StandardMaterial3D.new()
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmat.albedo_color = Color(1.0, 0.94, 0.65, 0.45)
	mq.material = mmat
	motes.mesh = mq
	add_child(motes)


func burst_confetti(gold: bool = false) -> void:
	_audience_cheer_timer = 3.5
	var colors := [Color("#facc15"), Color("#fde047"), Color("#f59e0b")] if gold else [Color("#facc15"), Color("#4ade80"), Color("#38bdf8")]
	for i in range(_confetti_emitters.size()):
		var cp := _confetti_emitters[i]
		var qmat: StandardMaterial3D = cp.mesh.material
		qmat.albedo_color = colors[i % colors.size()]
		cp.restart()
		cp.emitting = true


func trigger_audience_cheer(duration: float = 2.6) -> void:
	_audience_cheer_timer = maxf(_audience_cheer_timer, duration)


func set_mood(mood_name: String) -> void:
	_mood_name = mood_name
	var m: Dictionary = MOODS.get(mood_name, MOODS["studio"])
	_target_beam_color = m["beam"]
	_target_accent = m["accent"]
	_target_energy = float(m["energy"])


func _make_neon_mat(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.2
	return m


func _process(delta: float) -> void:
	_elapsed += delta
	var alpha: float = 1.0 - exp(-3.5 * delta)
	_current_beam_color = _current_beam_color.lerp(_target_beam_color, alpha)
	_current_accent = _current_accent.lerp(_target_accent, alpha)

	var pulse: float = 1.0
	if _mood_name == "tension":
		pulse = 0.72 + 0.35 * absf(sin(_elapsed * 3.8))
	elif _mood_name == "million" or _mood_name == "finale":
		pulse = 0.85 + 0.45 * absf(sin(_elapsed * 6.0))

	for i in range(_spot_lights.size()):
		var item: Dictionary = _spot_lights[i]
		var pivot: Node3D = item["pivot"]
		var spot: SpotLight3D = item["spot"]
		var base_aim: Vector3 = item["base_aim"]
		var phase: float = item["phase"]

		spot.light_color = _current_beam_color
		spot.light_energy = lerpf(spot.light_energy, _target_energy * pulse, alpha)
		var aim := base_aim + Vector3(sin(_elapsed * 0.45 + phase) * 0.65, 0.0, cos(_elapsed * 0.35 + phase) * 0.45)
		pivot.look_at(aim, Vector3.UP)

		if i < _beam_mats.size():
			_beam_mats[i].set_shader_parameter("beam_color", Vector3(_current_beam_color.r, _current_beam_color.g, _current_beam_color.b))

	# Coroa dourada 3D flutuando acima da cabeça do líder em dinheiro
	if _leader_crown != null and _crown_target_node != null and is_instance_valid(_crown_target_node):
		var crown_goal := _crown_target_node.global_position + Vector3(0.0, 1.82 + sin(_elapsed * 3.2) * 0.09, 0.0)
		_leader_crown.global_position = _leader_crown.global_position.lerp(crown_goal, 1.0 - exp(-6.0 * delta))
		_leader_crown.rotation.y += delta * 1.45

	# Follow-spot acompanhando participante em tempo real
	if _follow_enabled and _follow_spot_pivot != null:
		var aim_pt := _follow_target_pos
		if _follow_target_node != null and is_instance_valid(_follow_target_node):
			aim_pt = _follow_target_node.global_position + Vector3(0.0, 1.0, 0.0)
		_follow_spot_pivot.look_at(aim_pt, Vector3.UP)

	# Pilares LED acompanhando clima do estúdio
	for idx in range(_pillar_led_mats.size()):
		var pmat := _pillar_led_mats[idx]
		pmat.albedo_color = _current_accent
		pmat.emission = _current_accent
		pmat.emission_energy_multiplier = (1.6 + 0.7 * sin(_elapsed * 2.5 + float(idx) * 0.7)) * pulse

	# Passarela com faixas LED correndo na direção do palco central
	if _runway_mat:
		_runway_mat.emission = _current_accent
		_runway_mat.emission_energy_multiplier = 0.65 + 0.22 * sin(_elapsed * 2.2)

	for s in range(_runway_stripes.size()):
		var wave := 0.5 + 0.5 * sin(_elapsed * 5.0 - float(s) * 0.85)
		_runway_stripes[s].emission = _current_accent
		_runway_stripes[s].emission_energy_multiplier = 0.6 + wave * 2.6

	# Plateia vibrando em comemorações
	if _audience_cheer_timer > 0.0:
		_audience_cheer_timer -= delta
		if _audience_light_mat:
			_audience_light_mat.emission = _current_accent
			_audience_light_mat.emission_energy_multiplier = 2.0 + 2.4 * absf(sin(_elapsed * 10.0))
	elif _audience_light_mat:
		_audience_light_mat.emission = Color("#bae6fd")
		_audience_light_mat.emission_energy_multiplier = 1.6 + 0.35 * sin(_elapsed * 1.6)
