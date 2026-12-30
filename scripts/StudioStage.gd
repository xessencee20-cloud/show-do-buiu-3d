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
	"studio": {"beam": Color("#38bdf8"), "accent": Color("#38bdf8"), "wall": Color("#2a1e68")},
	"intro": {"beam": Color("#facc15"), "accent": Color("#facc15"), "wall": Color("#312075")},
	"tension": {"beam": Color("#f59e0b"), "accent": Color("#f59e0b"), "wall": Color("#3b1a5a")},
	"correct": {"beam": Color("#22c55e"), "accent": Color("#22c55e"), "wall": Color("#173a5e")},
	"wrong": {"beam": Color("#ef4444"), "accent": Color("#ef4444"), "wall": Color("#451738")},
	"million": {"beam": Color("#facc15"), "accent": Color("#fde047"), "wall": Color("#472678")},
	"heist": {"beam": Color("#f97316"), "accent": Color("#f59e0b"), "wall": Color("#3f1f52")},
	"duel_x1": {"beam": Color("#ef4444"), "accent": Color("#38bdf8"), "wall": Color("#361858")},
	"finale": {"beam": Color("#ec4899"), "accent": Color("#a855f7"), "wall": Color("#431a6e")},
	"locker": {"beam": Color("#e2e8f0"), "accent": Color("#38bdf8"), "wall": Color("#1e1b4b")},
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
var crowd_torso_mmi: MultiMeshInstance3D
var crowd_head_mmi: MultiMeshInstance3D
var crowd_hair_mmi: MultiMeshInstance3D
var crowd_arms_mmi: MultiMeshInstance3D
var _crowd_specs: Array[Dictionary] = []
var _crowd_cheer_timer: float = 0.0
var _crowd_gasp_timer: float = 0.0

var _stage_static_lights: Array[Light3D] = []
var _locker_lights: Array[Light3D] = []
var _neon_mats: Array[StandardMaterial3D] = []
var _balcony_trim_mats: Array[StandardMaterial3D] = []
var _frieze_mats: Array[StandardMaterial3D] = []
var _runway_stripes: Array[StandardMaterial3D] = []
var _runway_mat: StandardMaterial3D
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
var _target_accent := Color("#38bdf8")
var _current_accent := Color("#38bdf8")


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

	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#121942")
	sky_mat.sky_horizon_color = Color("#241b5e")
	sky_mat.ground_bottom_color = Color("#0b1029")
	sky_mat.ground_horizon_color = Color("#181642")
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# Luz ambiente suave em azul-arroxeado escuro (sem fundo preto vazio e sem estourar pele!)
	env.ambient_light_color = Color("#463b7a")
	env.ambient_light_energy = 0.44

	# Tone Mapping ACES + exposição 1.0 + Glow contido somente nos neons
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0

	env.ssr_enabled = true
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.14
	env.ssr_fade_out = 1.8

	env.ssao_enabled = true
	env.ssao_radius = 0.70
	env.ssao_intensity = 0.75

	env.glow_enabled = true
	env.glow_intensity = 0.22
	env.glow_strength = 0.65
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.45
	env.set_glow_level(0, false)
	env.set_glow_level(1, true)
	env.set_glow_level(2, true)
	env.set_glow_level(3, false)
	env.set_glow_level(4, false)
	env.set_glow_level(5, false)
	env.set_glow_level(6, false)

	env.fog_enabled = false
	env.volumetric_fog_enabled = false

	world_env.environment = env
	add_child(world_env)

	var probe := ReflectionProbe.new()
	probe.size = Vector3(34.0, 15.0, 34.0)
	probe.position = Vector3(0.0, 4.8, -1.0)
	probe.intensity = 0.75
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


func _build_studio_architecture() -> void:
	## Arena circular de TV em azul-marinho, roxo real e arcos dourados (referência direta do estúdio!)
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color("#242a6b")
	wall_mat.roughness = 0.72
	wall_mat.metallic = 0.15
	wall_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Parede circular contínua de fundo (cast_shadow OFF para nunca bloquear o Key Light do estúdio!)
	var cyclorama := MeshInstance3D.new()
	cyclorama.name = "StudioCycloramaWall"
	cyclorama.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ccyl := CylinderMesh.new()
	ccyl.top_radius = 17.2
	ccyl.bottom_radius = 17.2
	ccyl.height = 12.6
	ccyl.radial_segments = 64
	ccyl.cap_top = false
	ccyl.cap_bottom = false
	cyclorama.mesh = ccyl
	cyclorama.material_override = wall_mat
	cyclorama.position = Vector3(0.0, 6.1, -1.0)
	add_child(cyclorama)

	# Cúpula/teto azul-marinho com cast_shadow OFF para a luz principal entrar 100% limpa no palco!
	var ceil_mesh := MeshInstance3D.new()
	ceil_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ceil_cyl := CylinderMesh.new()
	ceil_cyl.top_radius = 17.4
	ceil_cyl.bottom_radius = 17.4
	ceil_cyl.height = 0.3
	ceil_cyl.radial_segments = 48
	ceil_mesh.mesh = ceil_cyl
	ceil_mesh.material_override = _make_studio_mat(Color("#151c48"), 0.25, 0.75)
	ceil_mesh.position = Vector3(0.0, 12.3, -1.0)
	add_child(ceil_mesh)

	var arch_blue := _make_studio_mat(Color("#2a2f7d"), 0.32, 0.42)
	var gold_mat := _make_studio_mat(Color("#e5b548"), 0.84, 0.26)
	var truss_mat := _make_studio_mat(Color("#36415c"), 0.86, 0.30)

	# Grande arco azul-real e dourado emoldurando o telão LED ao fundo
	for side in [-1.0, 1.0]:
		var col := MeshInstance3D.new()
		var cbox := BoxMesh.new()
		cbox.size = Vector3(0.72, 9.6, 0.72)
		col.mesh = cbox
		col.material_override = arch_blue
		col.position = Vector3(side * 7.85, 4.8, -8.35)
		add_child(col)

		var gtrim := MeshInstance3D.new()
		var gbox := BoxMesh.new()
		gbox.size = Vector3(0.14, 9.6, 0.78)
		gtrim.mesh = gbox
		gtrim.material_override = gold_mat
		gtrim.position = Vector3(side * 7.45, 4.8, -8.32)
		add_child(gtrim)

		# Painel LED decorativo roxo/ciano acima das arquibancadas esquerda e direita
		var frieze_mat := _make_neon_mat(Color("#7c3aed"), 1.15)
		_frieze_mats.append(frieze_mat)
		var frieze := MeshInstance3D.new()
		var fbox := BoxMesh.new()
		fbox.size = Vector3(7.6, 1.25, 0.14)
		frieze.mesh = fbox
		frieze.material_override = frieze_mat
		frieze.position = Vector3(side * 12.6, 6.25, -4.4)
		frieze.rotation.y = side * -0.82
		add_child(frieze)

		# Moldura dourada superior/inferior do painel lateral
		for fy in [-0.68, 0.68]:
			var fbar := MeshInstance3D.new()
			var fb := BoxMesh.new()
			fb.size = Vector3(7.8, 0.12, 0.20)
			fbar.mesh = fb
			fbar.material_override = gold_mat
			fbar.position = Vector3(side * 12.6, 6.25 + fy, -4.4)
			fbar.rotation.y = side * -0.82
			add_child(fbar)

		# Braço de câmera de TV suspensa (flanqueando esquerda e direita como na referência!)
		var boom := Node3D.new()
		boom.position = Vector3(side * 11.4, 7.6, -2.0)
		boom.rotation.y = side * -0.58
		add_child(boom)

		var arm := MeshInstance3D.new()
		var abox := BoxMesh.new()
		abox.size = Vector3(2.4, 0.14, 0.14)
		arm.mesh = abox
		arm.material_override = truss_mat
		arm.position = Vector3(-side * 0.9, -0.35, 0.0)
		arm.rotation.z = side * 0.24
		boom.add_child(arm)

		var cam_body := MeshInstance3D.new()
		var cambox := BoxMesh.new()
		cambox.size = Vector3(0.42, 0.34, 0.62)
		cam_body.mesh = cambox
		cam_body.material_override = _make_studio_mat(Color("#1e293b"), 0.72, 0.32)
		cam_body.position = Vector3(-side * 1.9, -0.78, 0.0)
		cam_body.rotation.y = side * 0.45
		boom.add_child(cam_body)

		var lens := MeshInstance3D.new()
		var lcyl := CylinderMesh.new()
		lcyl.top_radius = 0.10
		lcyl.bottom_radius = 0.12
		lcyl.height = 0.22
		lens.mesh = lcyl
		lens.material_override = _make_studio_mat(Color("#0f172a"), 0.9, 0.15)
		lens.position = Vector3(-side * 1.9, -0.78, 0.34)
		lens.rotation.x = PI * 0.5
		boom.add_child(lens)

	# Anel superior metálico de iluminação + 16 refletores decorativos quentes (ZERO cones volumétricos!)
	var truss := MeshInstance3D.new()
	var ttorus := TorusMesh.new()
	ttorus.inner_radius = 9.55
	ttorus.outer_radius = 9.85
	ttorus.rings = 64
	truss.mesh = ttorus
	truss.material_override = truss_mat
	truss.position = Vector3(0.0, 8.65, -1.6)
	add_child(truss)

	var lamp_body_mat := _make_studio_mat(Color("#1e293b"), 0.85, 0.25)
	var bulb_mat := _make_neon_mat(Color("#fef08a"), 1.65)
	for i in range(16):
		var ang: float = lerpf(-2.35, 2.35, float(i) / 15.0)
		var lx: float = sin(ang) * 9.65
		var lz: float = -cos(ang) * 9.65 - 1.6
		var housing := MeshInstance3D.new()
		var hcyl := CylinderMesh.new()
		hcyl.top_radius = 0.16
		hcyl.bottom_radius = 0.22
		hcyl.height = 0.30
		housing.mesh = hcyl
		housing.material_override = lamp_body_mat
		housing.position = Vector3(lx, 8.32, lz)
		housing.rotation.x = 0.32
		add_child(housing)

		var lens_glow := MeshInstance3D.new()
		var lsph := SphereMesh.new()
		lsph.radius = 0.15
		lsph.height = 0.18
		lens_glow.mesh = lsph
		lens_glow.material_override = bulb_mat
		lens_glow.position = Vector3(lx, 8.18, lz + 0.06)
		add_child(lens_glow)


func _build_reflective_floor() -> void:
	var floor_mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 17.4
	cyl.bottom_radius = 17.4
	cyl.height = 0.08
	cyl.radial_segments = 72
	floor_mesh.mesh = cyl
	floor_mesh.position = Vector3(0.0, -0.04, 0.0)

	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color("#131c44")
	floor_mat.metallic = 0.62
	floor_mat.roughness = 0.18
	floor_mat.clearcoat_enabled = true
	floor_mat.clearcoat = 0.85
	floor_mat.clearcoat_roughness = 0.08
	floor_mesh.material_override = floor_mat
	add_child(floor_mesh)

	# Anéis suaves no piso (emissão contida para não estourar Bloom!)
	var ring_specs := [
		{"r": 4.25, "c": Color("#38bdf8"), "e": 1.15},
		{"r": 7.60, "c": Color("#818cf8"), "e": 1.05},
		{"r": 8.65, "c": Color("#eab308"), "e": 0.90},
	]
	for spec in ring_specs:
		var mat := _make_neon_mat(spec["c"], float(spec["e"]))
		_neon_mats.append(mat)
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = float(spec["r"]) - 0.04
		torus.outer_radius = float(spec["r"]) + 0.04
		torus.rings = 72
		torus.ring_segments = 12
		ring.mesh = torus
		ring.material_override = mat
		ring.position = Vector3(0.0, 0.012, -0.35)
		add_child(ring)

	# Passarela iluminada central até o palco
	_runway_mat = StandardMaterial3D.new()
	_runway_mat.albedo_color = Color("#1c2b63")
	_runway_mat.metallic = 0.45
	_runway_mat.roughness = 0.22
	_runway_mat.emission_enabled = true
	_runway_mat.emission = Color("#38bdf8")
	_runway_mat.emission_energy_multiplier = 0.35

	var runway := MeshInstance3D.new()
	var rbox := BoxMesh.new()
	rbox.size = Vector3(2.1, 0.022, 4.4)
	runway.mesh = rbox
	runway.material_override = _runway_mat
	runway.position = Vector3(0.15, 0.011, 3.10)
	add_child(runway)

	for s in range(6):
		var smat := _make_neon_mat(Color("#facc15"), 0.95)
		_runway_stripes.append(smat)
		var stripe := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = Vector3(1.75, 0.010, 0.11)
		stripe.mesh = sbox
		stripe.material_override = smat
		stripe.position = Vector3(0.15, 0.024, 4.85 - float(s) * 0.56)
		add_child(stripe)


func _build_central_stage() -> void:
	## Palco central circular em 3 degraus concêntricos azul-marinho/roxo + bordas suaves + púlpito dourado!
	var dais_mat := StandardMaterial3D.new()
	dais_mat.albedo_color = Color("#18275c")
	dais_mat.metallic = 0.48
	dais_mat.roughness = 0.20
	dais_mat.clearcoat_enabled = true
	dais_mat.clearcoat = 0.85

	var step_specs := [
		{"r_top": 3.55, "r_bot": 3.72, "h": 0.12, "y": 0.06, "c": Color("#818cf8")},
		{"r_top": 3.25, "r_bot": 3.40, "h": 0.12, "y": 0.18, "c": Color("#38bdf8")},
		{"r_top": 2.95, "r_bot": 3.08, "h": 0.12, "y": 0.30, "c": Color("#facc15")},
	]
	for st in step_specs:
		var tier := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = float(st["r_top"])
		cyl.bottom_radius = float(st["r_bot"])
		cyl.height = float(st["h"])
		cyl.radial_segments = 64
		tier.mesh = cyl
		tier.material_override = dais_mat
		tier.position = Vector3(0.0, float(st["y"]), -0.35)
		add_child(tier)

		var trim_mat := _make_neon_mat(st["c"], 1.10)
		_neon_mats.append(trim_mat)
		var trim := MeshInstance3D.new()
		var tor := TorusMesh.new()
		tor.inner_radius = float(st["r_top"]) - 0.03
		tor.outer_radius = float(st["r_top"]) + 0.03
		tor.rings = 72
		trim.mesh = tor
		trim.material_override = trim_mat
		trim.position = Vector3(0.0, float(st["y"]) + float(st["h"]) * 0.5 - 0.005, -0.35)
		add_child(trim)

	# Púlpito real azul e dourado do apresentador (inspirado direto na imagem de referência!)
	var royal_blue := _make_studio_mat(Color("#25378a"), 0.32, 0.34)
	var gold_mat := _make_studio_mat(Color("#e8ba4c"), 0.88, 0.22)
	var screen_glow := _make_neon_mat(Color("#38bdf8"), 1.05)

	var podium_root := Node3D.new()
	podium_root.position = Vector3(-1.05, DAIS_HEIGHT, -0.35)
	podium_root.rotation.y = PI * 0.16
	add_child(podium_root)

	var pbase := MeshInstance3D.new()
	var pb_box := BoxMesh.new()
	pb_box.size = Vector3(0.84, 0.10, 0.62)
	pbase.mesh = pb_box
	pbase.material_override = gold_mat
	pbase.position = Vector3(0.0, 0.05, 0.0)
	podium_root.add_child(pbase)

	var pbody := MeshInstance3D.new()
	var pbody_box := BoxMesh.new()
	pbody_box.size = Vector3(0.68, 0.88, 0.46)
	pbody.mesh = pbody_box
	pbody.material_override = royal_blue
	pbody.position = Vector3(0.0, 0.54, 0.0)
	podium_root.add_child(pbody)

	var ppanel := MeshInstance3D.new()
	var pp_box := BoxMesh.new()
	pp_box.size = Vector3(0.46, 0.58, 0.04)
	ppanel.mesh = pp_box
	ppanel.material_override = screen_glow
	ppanel.position = Vector3(0.0, 0.54, 0.23)
	podium_root.add_child(ppanel)

	var ptop := MeshInstance3D.new()
	var pt_box := BoxMesh.new()
	pt_box.size = Vector3(0.88, 0.09, 0.62)
	ptop.mesh = pt_box
	ptop.material_override = gold_mat
	ptop.position = Vector3(0.0, 1.01, 0.02)
	ptop.rotation.x = 0.10
	podium_root.add_child(ptop)

	# 2 microfones gooseneck dourados/pretos no púlpito
	var mic_dark := _make_studio_mat(Color("#1e293b"), 0.85, 0.25)
	for mx in [-0.18, 0.18]:
		var stem := MeshInstance3D.new()
		var scyl := CylinderMesh.new()
		scyl.top_radius = 0.010
		scyl.bottom_radius = 0.013
		scyl.height = 0.24
		stem.mesh = scyl
		stem.material_override = mic_dark
		stem.position = Vector3(mx, 1.15, 0.08)
		stem.rotation.x = -0.30
		podium_root.add_child(stem)

		var tip := MeshInstance3D.new()
		var tsph := SphereMesh.new()
		tsph.radius = 0.026
		tsph.height = 0.052
		tip.mesh = tsph
		tip.material_override = gold_mat
		tip.position = Vector3(mx, 1.26, 0.01)
		podium_root.add_child(tip)

	# Ponto de destaque (Hot Seat) — poltrona azul-real e dourada (oculta automaticamente para o Essency!)
	var hot_ring := MeshInstance3D.new()
	var htor := TorusMesh.new()
	htor.inner_radius = 0.56
	htor.outer_radius = 0.62
	hot_ring.mesh = htor
	hot_ring.material_override = _make_neon_mat(Color("#facc15"), 1.25)
	hot_ring.position = hot_seat_anchor + Vector3(0.0, 0.012, 0.0)
	add_child(hot_ring)

	var hot_chair := _create_studio_chair(Color("#facc15"), HOT_SEAT_HEIGHT, true)
	hot_chair.position = hot_seat_anchor
	hot_chair.rotation.y = hot_seat_facing_rot_y
	add_child(hot_chair)
	hot_chair_node = hot_chair


func _create_studio_chair(accent: Color, seat_height: float, is_hot: bool) -> Node3D:
	## Poltrona de TV azul-real com detalhes dourados e abas baixas (nunca atravessa os braços dos bonecos!)
	var group := Node3D.new()

	var velvet := StandardMaterial3D.new()
	velvet.albedo_color = Color("#203a8f") if is_hot else Color("#182961")
	velvet.roughness = 0.52
	velvet.metallic = 0.12

	var gold := _make_studio_mat(Color("#e5b548"), 0.86, 0.24)
	var neon := _make_neon_mat(accent, 1.35 if is_hot else 1.15)

	var base := MeshInstance3D.new()
	var bcyl := CylinderMesh.new()
	bcyl.top_radius = 0.34
	bcyl.bottom_radius = 0.40
	bcyl.height = 0.06
	base.mesh = bcyl
	base.material_override = gold
	base.position.y = 0.03
	group.add_child(base)

	var ring := MeshInstance3D.new()
	var rtorus := TorusMesh.new()
	rtorus.inner_radius = 0.36
	rtorus.outer_radius = 0.40
	ring.mesh = rtorus
	ring.material_override = neon
	ring.position.y = 0.065
	group.add_child(ring)

	var stem_h: float = maxf(0.18, seat_height - 0.14)
	var stem := MeshInstance3D.new()
	var scyl := CylinderMesh.new()
	scyl.top_radius = 0.065
	scyl.bottom_radius = 0.085
	scyl.height = stem_h
	stem.mesh = scyl
	stem.material_override = gold
	stem.position.y = 0.06 + stem_h * 0.5
	group.add_child(stem)

	var cushion := MeshInstance3D.new()
	var cbox := BoxMesh.new()
	cbox.size = Vector3(0.68, 0.11, 0.58)
	cushion.mesh = cbox
	cushion.material_override = velvet
	cushion.position = Vector3(0.0, seat_height - 0.05, 0.02)
	group.add_child(cushion)

	var back_h: float = 0.90 if is_hot else 0.78
	var back := MeshInstance3D.new()
	var bbox := BoxMesh.new()
	bbox.size = Vector3(0.66, back_h, 0.11)
	back.mesh = bbox
	back.material_override = velvet
	back.position = Vector3(0.0, seat_height + back_h * 0.5 - 0.02, -0.27)
	back.rotation.x = -0.09
	group.add_child(back)

	# Moldura dourada no topo do encosto
	var top_trim := MeshInstance3D.new()
	var ttbox := BoxMesh.new()
	ttbox.size = Vector3(0.70, 0.055, 0.13)
	top_trim.mesh = ttbox
	top_trim.material_override = gold
	top_trim.position = Vector3(0.0, seat_height + back_h - 0.02, -0.31)
	group.add_child(top_trim)

	for sx in [-0.33, 0.33]:
		var strip := MeshInstance3D.new()
		var stbox := BoxMesh.new()
		stbox.size = Vector3(0.036, back_h * 0.84, 0.045)
		strip.mesh = stbox
		strip.material_override = neon
		strip.position = Vector3(sx, seat_height + back_h * 0.5 - 0.02, -0.24)
		strip.rotation.x = -0.09
		group.add_child(strip)

		# Aba lateral baixa (zero colisão com braços!)
		var bolster := MeshInstance3D.new()
		var abox := BoxMesh.new()
		abox.size = Vector3(0.055, 0.09, 0.42)
		bolster.mesh = abox
		bolster.material_override = velvet
		bolster.position = Vector3(sx * 1.07, seat_height + 0.02, -0.05)
		group.add_child(bolster)

	return group


func _create_vip_plaque(chair_idx: int, player_name: String, money: int, accent: Color) -> Dictionary:
	var root := Node3D.new()

	var housing := MeshInstance3D.new()
	var hbox := BoxMesh.new()
	hbox.size = Vector3(1.18, 0.46, 0.09)
	housing.mesh = hbox
	housing.material_override = _make_studio_mat(Color("#1b2554"), 0.58, 0.28)
	root.add_child(housing)

	var vp := SubViewport.new()
	vp.size = Vector2i(512, 192)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)

	var bg := ColorRect.new()
	bg.size = Vector2(512, 192)
	bg.color = Color("#0c1538")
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
	tag_lbl.text = "BANCADA VIP #%d" % (chair_idx + 1)
	tag_lbl.add_theme_font_size_override("font_size", 22)
	tag_lbl.add_theme_color_override("font_color", Color("#090f24"))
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
	face.position.z = 0.048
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

	var riser_mat := _make_studio_mat(Color("#152152"), 0.45, 0.28)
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

		var ring_mat := _make_neon_mat(accent, 1.18)
		var ring := MeshInstance3D.new()
		var rtorus := TorusMesh.new()
		rtorus.inner_radius = 0.95
		rtorus.outer_radius = 1.00
		ring.mesh = rtorus
		ring.material_override = ring_mat
		ring.position = Vector3(base_pos.x, riser_y + 0.008, base_pos.z)
		add_child(ring)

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
	var step_mat := _make_studio_mat(Color("#192252"), 0.25, 0.65)
	var riser_wall_mat := _make_studio_mat(Color("#1e2a66"), 0.35, 0.45)
	var gold_rail_mat := _make_studio_mat(Color("#e5b548"), 0.82, 0.28)
	var balcony_glow := _make_neon_mat(Color("#38bdf8"), 1.05)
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
			rbox.size = Vector3(arc_len + 0.04, 0.11, 0.30)
			rail.mesh = rbox
			rail.material_override = gold_rail_mat
			rail.position = Vector3(wx, 0.95, wz)
			rail.rotation.y = -ang
			add_child(rail)

			if s % 2 == 0:
				var strip := MeshInstance3D.new()
				var sbox := BoxMesh.new()
				sbox.size = Vector3(arc_len * 0.85, 0.28, 0.05)
				strip.mesh = sbox
				strip.material_override = balcony_glow
				strip.position = Vector3(sin(ang) * (r_wall - 0.12), 0.48, -cos(ang) * (r_wall - 0.12) + center_z)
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

	# =========================================================================
	# 120 BONEQUINHOS 3D ESTILIZADOS DA PLATEIA (MultiMeshInstance3D + set_instance_color!)
	# =========================================================================
	var shirt_palette := [
		Color("#ef4444"), Color("#f97316"), Color("#eab308"), Color("#22c55e"),
		Color("#06b6d4"), Color("#3b82f6"), Color("#8b5cf6"), Color("#ec4899"),
		Color("#14b8a6"), Color("#f43f5e"), Color("#a855f7"), Color("#38bdf8"),
	]
	var skin_palette := [
		Color("#f5cfa8"), Color("#e8b88d"), Color("#d69c72"),
		Color("#b77b52"), Color("#8a5436"), Color("#f2d5ba"),
	]
	var hair_palette := [
		Color("#1f1a17"), Color("#3b281c"), Color("#6b4423"),
		Color("#c48b3b"), Color("#a93f1f"), Color("#2c252b"),
	]

	var torso_mesh := CapsuleMesh.new()
	torso_mesh.radius = 0.19
	torso_mesh.height = 0.62
	torso_mesh.radial_segments = 12
	torso_mesh.rings = 4

	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.185
	head_mesh.height = 0.37
	head_mesh.radial_segments = 14
	head_mesh.rings = 8

	var hair_mesh := SphereMesh.new()
	hair_mesh.radius = 0.192
	hair_mesh.height = 0.25
	hair_mesh.radial_segments = 12
	hair_mesh.rings = 6

	var arm_mesh := CapsuleMesh.new()
	arm_mesh.radius = 0.062
	arm_mesh.height = 0.38
	arm_mesh.radial_segments = 8
	arm_mesh.rings = 3

	var crowd_mat := StandardMaterial3D.new()
	crowd_mat.vertex_color_use_as_albedo = true
	crowd_mat.roughness = 0.72
	crowd_mat.metallic = 0.04

	var mm_torso := MultiMesh.new()
	mm_torso.transform_format = MultiMesh.TRANSFORM_3D
	mm_torso.use_colors = true
	mm_torso.mesh = torso_mesh
	mm_torso.instance_count = CROWD_TOTAL

	var mm_head := MultiMesh.new()
	mm_head.transform_format = MultiMesh.TRANSFORM_3D
	mm_head.use_colors = true
	mm_head.mesh = head_mesh
	mm_head.instance_count = CROWD_TOTAL

	var mm_hair := MultiMesh.new()
	mm_hair.transform_format = MultiMesh.TRANSFORM_3D
	mm_hair.use_colors = true
	mm_hair.mesh = hair_mesh
	mm_hair.instance_count = CROWD_TOTAL

	var mm_arms := MultiMesh.new()
	mm_arms.transform_format = MultiMesh.TRANSFORM_3D
	mm_arms.use_colors = true
	mm_arms.mesh = arm_mesh
	mm_arms.instance_count = CROWD_TOTAL * 2

	var rng := RandomNumberGenerator.new()
	rng.seed = 202607
	_crowd_specs.clear()

	var idx := 0
	for w_i in range(2):
		var wing: Dictionary = wing_angles[w_i]
		var a0: float = float(wing["start"]) + 0.06
		var a1: float = float(wing["end"]) - 0.06
		for t in range(CROWD_TIERS):
			var rt: float = base_r + float(t) * tier_dr + 0.08
			var yt: float = 0.68 + float(t) * tier_dh
			for k in range(CROWD_PER_TIER_SIDE):
				var frac: float = (float(k) + 0.5) / float(CROWD_PER_TIER_SIDE)
				# Leve intercalação entre degraus para todos os rostinhos ficarem visíveis!
				var stagger: float = (0.025 if t % 2 == 1 else -0.025)
				var ang: float = lerpf(a0, a1, clampf(frac + stagger, 0.03, 0.97))
				var px: float = sin(ang) * (rt + rng.randf_range(-0.08, 0.08))
				var pz: float = -cos(ang) * (rt + rng.randf_range(-0.08, 0.08)) + center_z
				var base_pos := Vector3(px, yt, pz)
				# Vira de frente para o palco central (0, y, -0.35)
				var yaw: float = atan2(0.0 - px, -0.35 - pz) + rng.randf_range(-0.12, 0.12)
				var sc: float = rng.randf_range(0.90, 1.12)

				var shirt_c: Color = shirt_palette[rng.randi() % shirt_palette.size()]
				var skin_c: Color = skin_palette[rng.randi() % skin_palette.size()]
				var hair_c: Color = hair_palette[rng.randi() % hair_palette.size()]

				mm_torso.set_instance_color(idx, shirt_c)
				mm_head.set_instance_color(idx, skin_c)
				mm_hair.set_instance_color(idx, hair_c)
				mm_arms.set_instance_color(idx * 2, shirt_c.lerp(skin_c, 0.35))
				mm_arms.set_instance_color(idx * 2 + 1, shirt_c.lerp(skin_c, 0.35))

				_crowd_specs.append({
					"pos": base_pos,
					"yaw": yaw,
					"scale": sc,
					"phase": rng.randf_range(0.0, TAU),
					"speed": rng.randf_range(1.9, 3.1),
					"tier": t,
				})
				idx += 1

	crowd_torso_mmi = MultiMeshInstance3D.new()
	crowd_torso_mmi.name = "CrowdTorsoMMI"
	crowd_torso_mmi.multimesh = mm_torso
	crowd_torso_mmi.material_override = crowd_mat
	add_child(crowd_torso_mmi)

	crowd_head_mmi = MultiMeshInstance3D.new()
	crowd_head_mmi.name = "CrowdHeadMMI"
	crowd_head_mmi.multimesh = mm_head
	crowd_head_mmi.material_override = crowd_mat
	add_child(crowd_head_mmi)

	crowd_hair_mmi = MultiMeshInstance3D.new()
	crowd_hair_mmi.name = "CrowdHairMMI"
	crowd_hair_mmi.multimesh = mm_hair
	crowd_hair_mmi.material_override = crowd_mat
	add_child(crowd_hair_mmi)

	crowd_arms_mmi = MultiMeshInstance3D.new()
	crowd_arms_mmi.name = "CrowdArmsMMI"
	crowd_arms_mmi.multimesh = mm_arms
	crowd_arms_mmi.material_override = crowd_mat
	add_child(crowd_arms_mmi)

	_update_crowd_transforms(0.0)


func _update_crowd_transforms(t_sec: float) -> void:
	if crowd_torso_mmi == null or _crowd_specs.is_empty():
		return
	var mm_t := crowd_torso_mmi.multimesh
	var mm_h := crowd_head_mmi.multimesh
	var mm_hr := crowd_hair_mmi.multimesh
	var mm_a := crowd_arms_mmi.multimesh

	var cheer_w: float = clampf(_crowd_cheer_timer / 0.65, 0.0, 1.0)
	var gasp_w: float = clampf(_crowd_gasp_timer / 0.55, 0.0, 1.0)

	for i in range(_crowd_specs.size()):
		var sp: Dictionary = _crowd_specs[i]
		var base_pos: Vector3 = sp["pos"]
		var yaw: float = float(sp["yaw"])
		var sc: float = float(sp["scale"])
		var ph: float = float(sp["phase"])
		var spd: float = float(sp["speed"])
		var tier: int = int(sp["tier"])

		# Balanço leve constante (idle) + pulinhos sincronizados no cheer + susto no gasp!
		var idle_sway: float = sin(t_sec * spd + ph) * 0.075
		var idle_bob: float = absf(sin(t_sec * spd * 0.7 + ph)) * 0.025
		var cheer_jump: float = absf(sin(t_sec * 8.2 + float(tier) * 0.45 + ph * 0.35)) * 0.30 * cheer_w
		var gasp_drop: float = -0.07 * gasp_w
		var pitch: float = (-0.24 * gasp_w) + (0.06 * sin(t_sec * 8.2 + ph) * cheer_w)

		var root_pos := base_pos + Vector3(0.0, (0.30 + idle_bob + cheer_jump + gasp_drop) * sc, 0.0)
		var root_basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.FORWARD, idle_sway)
		var sc_basis := root_basis.scaled(Vector3.ONE * sc)

		mm_t.set_instance_transform(i, Transform3D(sc_basis, root_pos))

		var head_pos := root_pos + root_basis * Vector3(0.0, 0.49 * sc, 0.0)
		var head_nod := root_basis * Basis(Vector3.RIGHT, sin(t_sec * spd * 1.1 + ph) * 0.06)
		mm_h.set_instance_transform(i, Transform3D(head_nod.scaled(Vector3.ONE * sc), head_pos))

		var hair_pos := head_pos + head_nod * Vector3(0.0, 0.095 * sc, -0.03 * sc)
		mm_hr.set_instance_transform(i, Transform3D(head_nod.scaled(Vector3.ONE * sc), hair_pos))

		# Braços esquerdo e direito: relaxados no idle, levantados alto agitando no cheer, erguidos no susto no gasp!
		for side_i in range(2):
			var sign_x: float = -1.0 if side_i == 0 else 1.0
			var shoulder := root_pos + root_basis * Vector3(sign_x * 0.235 * sc, 0.17 * sc, 0.02 * sc)
			var idle_ang: float = sign_x * (0.28 + sin(t_sec * spd + ph + float(side_i)) * 0.10)
			var cheer_ang: float = sign_x * (2.52 + sin(t_sec * 12.5 + ph + float(side_i) * 1.4) * 0.28)
			var gasp_ang: float = sign_x * 1.45
			var arm_z: float = lerpf(idle_ang, cheer_ang, cheer_w)
			arm_z = lerpf(arm_z, gasp_ang, gasp_w)
			var arm_x: float = lerpf(-0.18, -0.85, gasp_w)
			var arm_basis := root_basis * Basis(Vector3.RIGHT, arm_x) * Basis(Vector3.FORWARD, arm_z)
			var arm_center := shoulder + arm_basis * Vector3(0.0, -0.14 * sc, 0.0)
			mm_a.set_instance_transform(i * 2 + side_i, Transform3D(arm_basis.scaled(Vector3.ONE * sc), arm_center))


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
	key.light_energy = 1.05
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
	fill.light_energy = 0.42
	fill.shadow_enabled = false
	fill.position = Vector3(-6.0, 4.5, 5.5)
	add_child(fill)
	fill.look_at(Vector3(0.0, 1.2, -0.5), Vector3.UP)
	_stage_static_lights.append(fill)

	# 3. RIM LIGHT traseira discreta (recorta silhueta dos 7 amigos e da plateia!)
	var rim := DirectionalLight3D.new()
	rim.name = "StageRimDir"
	rim.light_color = Color("#a5b4fc")
	rim.light_energy = 0.48
	rim.shadow_enabled = false
	rim.position = Vector3(0.0, 7.8, -10.5)
	add_child(rim)
	rim.look_at(Vector3(0.0, 1.4, 0.0), Vector3.UP)
	_stage_static_lights.append(rim)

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
	l_key.light_energy = 0.88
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
	l_rim.light_energy = 0.55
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
	(p["bg"] as ColorRect).color = Color("#182b66") if highlight else Color("#0c1538")
	(p["border_style"] as StyleBoxFlat).border_color = Color("#facc15") if highlight else color
	(p["bar"] as ColorRect).color = color
	(p["name_lbl"] as Label).text = player_name.to_upper().substr(0, 14)
	(p["money_lbl"] as Label).text = GameConfig.format_money(balance)


func highlight_vip_chair(active_idx: int) -> void:
	for i in range(vip_chairs.size()):
		var mat: StandardMaterial3D = vip_chairs[i]["ring_mat"]
		mat.emission_energy_multiplier = 1.45 if i == active_idx else 1.15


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
		env.tonemap_exposure = 1.0
		if _is_locker_lighting:
			env.ambient_light_energy = 0.34
			env.glow_hdr_threshold = 1.85
			env.glow_intensity = 0.18
			env.glow_bloom = 0.04
		else:
			env.ambient_light_energy = 0.44
			env.glow_hdr_threshold = 1.45
			env.glow_intensity = 0.22
			env.glow_bloom = 0.06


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

	# Coroa dourada 3D flutuando acima da cabeça do líder
	if _leader_crown != null and _crown_target_node != null and is_instance_valid(_crown_target_node):
		var crown_goal := _crown_target_node.global_position + Vector3(0.0, 1.82 + sin(_elapsed * 3.2) * 0.09, 0.0)
		_leader_crown.global_position = _leader_crown.global_position.lerp(crown_goal, 1.0 - exp(-6.0 * delta))
		_leader_crown.rotation.y += delta * 1.45

	# Follow-spot acompanhando participante fora do Vestiário
	if _follow_enabled and not _is_locker_lighting and _follow_spot_pivot != null:
		var aim_pt := _follow_target_pos
		if _follow_target_node != null and is_instance_valid(_follow_target_node):
			aim_pt = _follow_target_node.global_position + Vector3(0.0, 1.0, 0.0)
		_follow_spot_pivot.look_at(aim_pt, Vector3.UP)

	# Painéis laterais e passarela acompanhando o clima do estúdio com brilho suave
	var pulse := 0.92 + 0.14 * sin(_elapsed * 2.4)
	for fm in _frieze_mats:
		fm.emission = Color("#7c3aed").lerp(_current_accent, 0.35)
		fm.emission_energy_multiplier = 1.05 * pulse
	for bm in _balcony_trim_mats:
		bm.emission = Color("#38bdf8").lerp(_current_accent, 0.40)
		bm.emission_energy_multiplier = 1.05 * pulse

	if _runway_mat:
		_runway_mat.emission = _current_accent
		_runway_mat.emission_energy_multiplier = 0.32 + 0.12 * sin(_elapsed * 2.2)

	for s in range(_runway_stripes.size()):
		var wave := 0.5 + 0.5 * sin(_elapsed * 4.5 - float(s) * 0.85)
		_runway_stripes[s].emission = _current_accent
		_runway_stripes[s].emission_energy_multiplier = 0.45 + wave * 0.85
