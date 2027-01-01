class_name CharacterDirector
extends Node3D

## Gerencia o apresentador e os participantes: escala em metros, pés no piso, cadeiras,
## caminhada pelo palco e reações. Os movimentos do corpo ficam em Gestos.gd.

signal walk_completed(player_idx: int)

var stage: StudioStage
var host_actor: Dictionary = {}
var contestants: Array[Dictionary] = []


func setup(studio_stage: StudioStage) -> void:
	stage = studio_stage


static func _norm_bone(name_str: String) -> String:
	var s := name_str.to_lower()
	for pref in ["mixamorig:", "mixamorig_", "mixamorig1:", "mixamorig1_", "mixamorig"]:
		if s.begins_with(pref):
			s = s.substr(pref.length())
	var out := ""
	for i in range(s.length()):
		var ch := s[i]
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
	return out


func _find_first_of_type(node: Node, type_name: String) -> Node:
	if node.get_class() == type_name:
		return node
	for child in node.get_children():
		var found := _find_first_of_type(child, type_name)
		if found != null:
			return found
	return null


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		_collect_meshes(c, out)


func _measure_true_height_and_min_y(model: Node3D) -> Vector2:
	# Mede altura real em metros usando o maior MeshInstance3D (aabb.size.y * escala acumulada)
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(model, meshes)
	var best_h: float = 0.0
	var best_min_y: float = 0.0
	for m in meshes:
		var aabb: AABB = m.get_aabb()
		var sc_y: float = m.global_transform.basis.get_scale().y
		var h: float = aabb.size.y * sc_y
		if h > best_h:
			best_h = h
			best_min_y = aabb.position.y * sc_y
	if best_h < 0.2:
		return Vector2(1.5, 0.0)
	return Vector2(best_h, best_min_y)


func _normalize_character_materials(model: Node3D, scene_path: String = "") -> ShaderMaterial:
	var face_mat: ShaderMaterial = null
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(model, meshes)
	for m in meshes:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if m.mesh == null:
			continue
		var surf_cnt: int = m.mesh.get_surface_count()
		for s in range(surf_cnt):
			var src_mat: Material = m.get_active_material(s)
			if src_mat == null:
				src_mat = m.mesh.surface_get_material(s)
			if src_mat is StandardMaterial3D:
				var fm := FaceFx.material_for(scene_path, (src_mat as StandardMaterial3D).albedo_texture)
				if fm != null:
					m.set_surface_override_material(s, fm)
					face_mat = fm
					continue
				var mat: StandardMaterial3D = (src_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				mat.emission_enabled = false
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
				# Acabamento de boneco de vinil: brilho suave e contorno de luz para destacar do cenário
				mat.roughness = 0.52
				mat.metallic = 0.0
				mat.metallic_specular = 0.38
				mat.rim_enabled = true
				mat.rim = 0.14
				mat.rim_tint = 0.55
				mat.albedo_color = Color(1.0, 1.0, 1.0, mat.albedo_color.a)
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				m.set_surface_override_material(s, mat)
	return face_mat


func _prepare_rig(scene_path: String, target_height: float) -> Dictionary:
	var packed: PackedScene = load(scene_path)
	var container := Node3D.new()
	if packed == null:
		push_error("Modelo GLB não encontrado: %s" % scene_path)
		return {"container": container}

	var model: Node3D = packed.instantiate() as Node3D
	container.add_child(model)
	add_child(container)
	var face_mat := _normalize_character_materials(model, scene_path)

	# Escala real exata em metros (1.82m apresentador, 1.75m participantes, 1.35m motorizado) e pés alinhados em y = 0
	var dims := _measure_true_height_and_min_y(model)
	var raw_height: float = dims.x
	var raw_min_y: float = dims.y
	var sc: float = clampf(target_height / maxf(raw_height, 0.5), 0.65, 1.35)
	model.scale = Vector3.ONE * sc
	var ground_offset_y: float = -raw_min_y * sc
	model.position.y = ground_offset_y

	var skel: Skeleton3D = _find_first_of_type(model, "Skeleton3D") as Skeleton3D
	var bone_map := {}
	var bones := {
		"hips": -1,
		"head": -1,
		"l_upleg": -1,
		"r_upleg": -1,
		"l_leg": -1,
		"r_leg": -1,
		"l_arm": -1,
		"r_arm": -1,
		"l_forearm": -1,
		"r_forearm": -1,
		"hips_height": target_height * 0.52,
		"head_crown_y": 0.21 if target_height >= 1.65 else 0.26,
		"head_scale": 0.78 if target_height >= 1.65 else 1.0,
	}

	if skel != null:
		for b in range(skel.get_bone_count()):
			var bname := skel.get_bone_name(b)
			var norm := _norm_bone(bname)
			bone_map[norm] = bname
			if norm == "hips":
				bones["hips"] = b
			elif norm == "head":
				bones["head"] = b
			elif norm == "leftupleg":
				bones["l_upleg"] = b
			elif norm == "rightupleg":
				bones["r_upleg"] = b
			elif norm == "leftleg":
				bones["l_leg"] = b
			elif norm == "rightleg":
				bones["r_leg"] = b
			elif norm == "leftarm":
				bones["l_arm"] = b
			elif norm == "rightarm":
				bones["r_arm"] = b
			elif norm == "leftforearm":
				bones["l_forearm"] = b
			elif norm == "rightforearm":
				bones["r_forearm"] = b

		if int(bones["hips"]) >= 0:
			var hips_world_y: float = (skel.global_transform * skel.get_bone_global_rest(int(bones["hips"])).origin).y - container.global_position.y
			bones["hips_height"] = clampf(hips_world_y, 0.35, 1.25)
		if int(bones["head"]) >= 0:
			var head_world_y: float = (skel.global_transform * skel.get_bone_global_rest(int(bones["head"])).origin).y - container.global_position.y
			var crown_h: float = clampf(target_height - head_world_y, 0.14, 1.0)
			bones["head_crown_y"] = crown_h
			if crown_h > 0.34:
				bones["head_scale"] = clampf(crown_h / 0.33, 1.15, 1.45)
			if crown_h > 0.6:
				# Boneco cabeçudo: chapéu maior e encaixado na curva do cabelo
				bones["head_crown_y"] = crown_h - 0.045
				bones["head_scale"] = 1.85

	var rig := {
		"container": container,
		"model": model,
		"skeleton": skel,
		"g": Gestos.preparar(skel, model, scene_path, bone_map),
		"gesto": "breathing_idle",
		"gesto_t": 0.0,
		"gesto_dur": 2.5,
		"ground_offset_y": ground_offset_y,
		"bones": bones,
		"current_anim": "",
		"sit_blend": 0.0,
		"sit_target": 0.0,
		"seat_surface_offset": 0.0,
		"is_talking": false,
		"face_mat": face_mat,
		"altura": target_height,
	}

	return rig


var _host_player_slot: int = -1


func load_host(host_id: String = "julian-ashworth") -> void:
	if host_actor.has("container") and is_instance_valid(host_actor["container"]):
		host_actor["container"].queue_free()

	var def: Dictionary = GameConfig.HOSTS[0]
	for h in GameConfig.HOSTS:
		if h["id"] == host_id:
			def = h
			break

	var rig := _prepare_rig(def["path"], 1.82)
	var container: Node3D = rig["container"]
	container.position = stage.host_intro_pos
	container.rotation.y = 0.0

	host_actor = rig
	host_actor["id"] = def["id"]
	host_actor["is_motorized"] = false
	host_actor["base_scale"] = rig["model"].scale
	host_actor["motor_reaction"] = "breathing_idle"
	host_actor["target_pos"] = stage.host_intro_pos
	host_actor["target_rot_y"] = 0.0
	host_actor["gesture_timer"] = 0.0
	play_actor_anim(host_actor, "breathing_idle")


func load_host_from_avatar(avatar_id: String, hat_id: String = "none", aura_id: String = "none") -> void:
	if host_actor.has("container") and is_instance_valid(host_actor["container"]):
		host_actor["container"].queue_free()

	var model_path: String = GameConfig.get_avatar_path(avatar_id)
	var is_mot: bool = GameConfig.is_motorized_avatar(avatar_id)
	var target_h: float = GameConfig.get_avatar_target_height(avatar_id)
	var rig := _prepare_rig(model_path, target_h)
	var container: Node3D = rig["container"]
	container.position = stage.host_intro_pos
	container.rotation.y = 0.0

	host_actor = rig
	host_actor["id"] = avatar_id
	host_actor["is_motorized"] = is_mot
	host_actor["base_scale"] = rig["model"].scale
	host_actor["motor_reaction"] = "breathing_idle"
	host_actor["target_pos"] = stage.host_intro_pos
	host_actor["target_rot_y"] = 0.0
	host_actor["gesture_timer"] = 0.0
	host_actor["hat_node"] = null
	host_actor["aura_node"] = null
	play_actor_anim(host_actor, "breathing_idle")
	_apply_cosmetics_to_actor(host_actor, hat_id, aura_id)


func set_host_player_slot(player_idx: int) -> void:
	_host_player_slot = player_idx
	for i in range(contestants.size()):
		var actor: Dictionary = contestants[i]
		var is_host_slot := (i == _host_player_slot)
		var is_mot: bool = bool(actor.get("is_motorized", false))
		if is_instance_valid(actor.get("container")):
			(actor["container"] as Node3D).visible = not is_host_slot
		stage.set_vip_chair_visible(i, (not is_mot) and (not is_host_slot))


var _locker_preview_idx: int = -1
var _locker_preview_yaw: float = 0.0
const LOCKER_SHOWCASE_POS := Vector3(1.05, StudioStage.DAIS_HEIGHT, 0.85)


func load_contestants(players: Array) -> void:
	_locker_preview_idx = -1
	stage.set_hot_chair_visible(true)
	for c in contestants:
		if c.has("container") and is_instance_valid(c["container"]):
			c["container"].queue_free()
	contestants.clear()

	for idx in range(players.size()):
		var p: Dictionary = players[idx]
		var av_id: String = str(p.get("avatar_id", ""))
		var model_path: String = GameConfig.get_avatar_path(av_id)
		var is_motorized: bool = GameConfig.is_motorized_avatar(av_id)
		var target_h: float = GameConfig.get_avatar_target_height(av_id)
		var rig := _prepare_rig(model_path, target_h)
		var chair: Dictionary = stage.vip_chairs[idx]
		var container: Node3D = rig["container"]
		container.position = chair["seat_anchor"]
		container.rotation.y = float(chair["facing_rot_y"])

		# Personagem motorizado (Essency) usa sua própria cadeira no lugar da cadeira VIP fixa (sem duplicar!)
		stage.set_vip_chair_visible(idx, not is_motorized)

		rig["index"] = idx
		rig["avatar_id"] = av_id
		rig["is_motorized"] = is_motorized
		rig["base_scale"] = rig["model"].scale
		rig["motor_speed"] = 0.0
		rig["motor_pitch"] = 0.0
		rig["motor_reaction"] = "breathing_idle"
		rig["state"] = "seated_vip"
		rig["sit_blend"] = 0.0 if is_motorized else 1.0
		rig["sit_target"] = 0.0 if is_motorized else 1.0
		rig["seat_surface_offset"] = 0.0 if is_motorized else (float(chair["seat_height"]) - float(rig["bones"]["hips_height"]) + 0.05)
		rig["walk_path"] = []
		rig["walk_seg"] = 0
		rig["walk_anim"] = "happy_walk"
		rig["reaction_timer"] = 0.0
		rig["hat_node"] = null
		rig["aura_node"] = null
		play_actor_anim(rig, "breathing_idle")
		contestants.append(rig)
		apply_contestant_cosmetics(idx, str(p.get("hat_id", "none")), str(p.get("aura_id", "none")))


func swap_contestant_avatar(idx: int, avatar_id: String, hat_id: String = "none", aura_id: String = "none") -> void:
	if idx < 0 or idx >= contestants.size():
		return
	var was_locker := (_locker_preview_idx == idx)
	var model_path: String = GameConfig.get_avatar_path(avatar_id)
	var is_motorized: bool = GameConfig.is_motorized_avatar(avatar_id)
	var old: Dictionary = contestants[idx]
	if old.has("container") and is_instance_valid(old["container"]):
		old["container"].queue_free()

	var target_h: float = GameConfig.get_avatar_target_height(avatar_id)
	var rig := _prepare_rig(model_path, target_h)
	var chair: Dictionary = stage.vip_chairs[idx]
	var container: Node3D = rig["container"]
	stage.set_vip_chair_visible(idx, not is_motorized)
	if was_locker:
		container.position = LOCKER_SHOWCASE_POS
		container.rotation.y = _locker_preview_yaw
		rig["state"] = "locker_preview"
		rig["sit_blend"] = 0.0
		rig["sit_target"] = 0.0
	else:
		container.position = chair["seat_anchor"]
		container.rotation.y = float(chair["facing_rot_y"])
		rig["state"] = "seated_vip"
		rig["sit_blend"] = 0.0 if is_motorized else 1.0
		rig["sit_target"] = 0.0 if is_motorized else 1.0

	rig["index"] = idx
	rig["avatar_id"] = avatar_id
	rig["is_motorized"] = is_motorized
	rig["base_scale"] = rig["model"].scale
	rig["motor_speed"] = 0.0
	rig["motor_pitch"] = 0.0
	rig["motor_reaction"] = "breathing_idle"
	rig["seat_surface_offset"] = 0.0 if is_motorized else (float(chair["seat_height"]) - float(rig["bones"]["hips_height"]) + 0.05)
	rig["walk_path"] = []
	rig["walk_seg"] = 0
	rig["walk_anim"] = "happy_walk"
	rig["reaction_timer"] = 0.0
	rig["hat_node"] = null
	rig["aura_node"] = null
	play_actor_anim(rig, "breathing_idle")
	contestants[idx] = rig
	apply_contestant_cosmetics(idx, hat_id, aura_id)


func apply_contestant_cosmetics(idx: int, hat_id: String, aura_id: String) -> void:
	if idx < 0 or idx >= contestants.size():
		return
	_apply_cosmetics_to_actor(contestants[idx], hat_id, aura_id)


func _apply_cosmetics_to_actor(rig: Dictionary, hat_id: String, aura_id: String) -> void:
	if rig.is_empty():
		return
	# Remove cosméticos anteriores com segurança
	if rig.get("hat_node") != null and is_instance_valid(rig["hat_node"]):
		rig["hat_node"].queue_free()
		rig["hat_node"] = null
	if rig.get("aura_node") != null and is_instance_valid(rig["aura_node"]):
		rig["aura_node"].queue_free()
		rig["aura_node"] = null

	# 1. Acessório 3D na Cabeça (BoneAttachment3D no osso Head do Mixamo, ajustado ao topo real do crânio!)
	var skel: Skeleton3D = rig.get("skeleton", null)
	var head_idx: int = int(rig["bones"].get("head", -1))
	var crown_y: float = float(rig["bones"].get("head_crown_y", 0.21))
	var h_scale: float = float(rig["bones"].get("head_scale", 0.78))
	if hat_id != "none":
		if skel != null and head_idx >= 0:
			var att := BoneAttachment3D.new()
			att.bone_name = skel.get_bone_name(head_idx)
			skel.add_child(att)
			var prop := _build_hat_mesh(hat_id, crown_y, h_scale)
			var head_scale_y: float = maxf(0.15, skel.global_transform.basis.get_scale().y)
			prop.scale = Vector3.ONE * (1.0 / head_scale_y)
			att.add_child(prop)
			rig["hat_node"] = att
		elif bool(rig.get("is_motorized", false)) and is_instance_valid(rig["model"]):
			var anchor := Node3D.new()
			var is_chibi_mot: bool = str(rig.get("avatar_id", "")).ends_with("-brainshow")
			anchor.position = Vector3(0.0, 1.20, -0.02 if is_chibi_mot else -0.04)
			var prop := _build_hat_mesh(hat_id, 0.21, 1.75 if is_chibi_mot else 0.78)
			anchor.add_child(prop)
			rig["model"].add_child(anchor)
			rig["hat_node"] = anchor

	# 2. Aura 3D no corpo/pés ou ao redor das rodas (anel luminoso giratório + partículas subindo!)
	if aura_id != "none" and is_instance_valid(rig["container"]):
		var aura := _build_aura_node(aura_id)
		rig["container"].add_child(aura)
		rig["aura_node"] = aura


func _make_cosmetic_mat(col: Color, metallic: float = 0.25, rough: float = 0.35, emissive_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metallic
	m.roughness = rough
	if emissive_energy > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emissive_energy
	return m


func _build_hat_mesh(hat_id: String, crown_y: float = 0.21, h_scale: float = 0.78) -> Node3D:
	# Todos os chapéus ficam ancorados rentes ao topo real do crânio (crown_y) sem flutuar!
	var root := Node3D.new()
	var s := h_scale
	match hat_id:
		"top_hat":
			var black := _make_cosmetic_mat(Color("#0f172a"), 0.2, 0.45)
			var gold := _make_cosmetic_mat(Color("#facc15"), 0.92, 0.18, 0.45)
			var brim := MeshInstance3D.new()
			var bc := CylinderMesh.new()
			bc.top_radius = 0.20 * s
			bc.bottom_radius = 0.20 * s
			bc.height = 0.024 * s
			brim.mesh = bc
			brim.material_override = black
			brim.position = Vector3(0.0, crown_y - 0.022, 0.0)
			root.add_child(brim)
			var body := MeshInstance3D.new()
			var tc := CylinderMesh.new()
			tc.top_radius = 0.145 * s
			tc.bottom_radius = 0.130 * s
			tc.height = 0.22 * s
			body.mesh = tc
			body.material_override = black
			body.position = Vector3(0.0, crown_y + 0.09 * s - 0.02, 0.0)
			root.add_child(body)
			var ribbon := MeshInstance3D.new()
			var rc := CylinderMesh.new()
			rc.top_radius = 0.136 * s
			rc.bottom_radius = 0.134 * s
			rc.height = 0.04 * s
			ribbon.mesh = rc
			ribbon.material_override = gold
			ribbon.position = Vector3(0.0, crown_y + 0.01 * s, 0.0)
			root.add_child(ribbon)
		"crown_mini":
			var gold := _make_cosmetic_mat(Color("#facc15"), 0.96, 0.14, 0.75)
			var gem := _make_cosmetic_mat(Color("#22c55e"), 0.5, 0.1, 1.8)
			var band := MeshInstance3D.new()
			var tor := TorusMesh.new()
			tor.inner_radius = 0.105 * s
			tor.outer_radius = 0.140 * s
			band.mesh = tor
			band.material_override = gold
			band.position = Vector3(0.0, crown_y - 0.018, 0.0)
			root.add_child(band)
			for i in range(5):
				var ang := float(i) * TAU / 5.0
				var sp := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.008 * s
				cm.bottom_radius = 0.034 * s
				cm.height = 0.115 * s
				sp.mesh = cm
				sp.material_override = gold
				sp.position = Vector3(sin(ang) * 0.12 * s, crown_y + 0.04 * s, cos(ang) * 0.12 * s)
				root.add_child(sp)
				var j := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.018 * s
				sm.height = 0.036 * s
				j.mesh = sm
				j.material_override = gem
				j.position = Vector3(sin(ang) * 0.12 * s, crown_y + 0.10 * s, cos(ang) * 0.12 * s)
				root.add_child(j)
		"party_cone":
			var cone_mat := _make_cosmetic_mat(Color("#ec4899"), 0.18, 0.42, 0.35)
			var pom_mat := _make_cosmetic_mat(Color("#facc15"), 0.25, 0.35, 1.1)
			var cone_h: float = 0.25 * s
			var c := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.008 * s
			cm.bottom_radius = 0.115 * s
			cm.height = cone_h
			c.mesh = cm
			c.material_override = cone_mat
			# Base encaixada rente no cabelo (sem flutuar!)
			c.position = Vector3(0.0, crown_y + cone_h * 0.5 - 0.032, -0.01)
			c.rotation.x = -0.07
			root.add_child(c)
			var pom := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.036 * s
			sm.height = 0.072 * s
			pom.mesh = sm
			pom.material_override = pom_mat
			pom.position = Vector3(0.0, crown_y + cone_h - 0.030, -0.025)
			root.add_child(pom)
		"halo_gold":
			var halo_mat := _make_cosmetic_mat(Color("#fde047"), 0.85, 0.15, 2.0)
			var h := MeshInstance3D.new()
			var tor := TorusMesh.new()
			tor.inner_radius = 0.145 * s
			tor.outer_radius = 0.175 * s
			h.mesh = tor
			h.material_override = halo_mat
			h.position = Vector3(0.0, crown_y + 0.10, 0.0)
			root.add_child(h)
		"visor_cyber":
			var frame := _make_cosmetic_mat(Color("#0f172a"), 0.9, 0.2)
			var lens := _make_cosmetic_mat(Color("#06b6d4"), 0.5, 0.1, 2.0)
			var eye_y: float = crown_y - 0.105 * s
			var v := MeshInstance3D.new()
			var vb := BoxMesh.new()
			vb.size = Vector3(0.24 * s, 0.072 * s, 0.06 * s)
			v.mesh = vb
			v.material_override = lens
			v.position = Vector3(0.0, eye_y, 0.135 * s)
			root.add_child(v)
			var f := MeshInstance3D.new()
			var fb := BoxMesh.new()
			fb.size = Vector3(0.26 * s, 0.086 * s, 0.045 * s)
			f.mesh = fb
			f.material_override = frame
			f.position = Vector3(0.0, eye_y, 0.122 * s)
			root.add_child(f)
		"cap_flame":
			var red := _make_cosmetic_mat(Color("#dc2626"), 0.15, 0.55, 0.12)
			var blk := _make_cosmetic_mat(Color("#09090b"), 0.20, 0.45)
			var dome := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.168 * s
			sm.height = 0.160 * s
			dome.mesh = sm
			dome.scale = Vector3(1.0, 1.0, 1.22)
			dome.material_override = red
			# Copa do boné envolve todo o topete/cabelo sem atravessar e sem flutuar!
			dome.position = Vector3(0.0, crown_y + 0.048, 0.014)
			root.add_child(dome)
			var stripe := MeshInstance3D.new()
			var stc := CylinderMesh.new()
			stc.top_radius = 0.169 * s
			stc.bottom_radius = 0.171 * s
			stc.height = 0.032 * s
			stripe.mesh = stc
			stripe.scale = Vector3(1.0, 1.0, 1.22)
			stripe.material_override = blk
			stripe.position = Vector3(0.0, crown_y + 0.022, 0.014)
			root.add_child(stripe)
			var bill := MeshInstance3D.new()
			var bb := BoxMesh.new()
			bb.size = Vector3(0.205 * s, 0.016 * s, 0.145 * s)
			bill.mesh = bb
			bill.material_override = blk
			bill.position = Vector3(0.0, crown_y + 0.010, 0.170 * s)
			bill.rotation.x = 0.10
			root.add_child(bill)
		"wizard_hat":
			var purp := _make_cosmetic_mat(Color("#7c3aed"), 0.25, 0.42, 0.35)
			var star := _make_cosmetic_mat(Color("#facc15"), 0.9, 0.15, 1.6)
			var brim := MeshInstance3D.new()
			var bc := CylinderMesh.new()
			bc.top_radius = 0.24 * s
			bc.bottom_radius = 0.26 * s
			bc.height = 0.024 * s
			brim.mesh = bc
			brim.material_override = purp
			brim.position = Vector3(0.0, crown_y - 0.025, 0.0)
			root.add_child(brim)
			var tip := MeshInstance3D.new()
			var tc := CylinderMesh.new()
			tc.top_radius = 0.012 * s
			tc.bottom_radius = 0.145 * s
			tc.height = 0.34 * s
			tip.mesh = tc
			tip.material_override = purp
			tip.position = Vector3(0.0, crown_y + 0.14 * s - 0.02, -0.025)
			tip.rotation.x = -0.20
			root.add_child(tip)
			var band := MeshInstance3D.new()
			var rc := CylinderMesh.new()
			rc.top_radius = 0.148 * s
			rc.bottom_radius = 0.154 * s
			rc.height = 0.036 * s
			band.mesh = rc
			band.material_override = star
			band.position = Vector3(0.0, crown_y + 0.005, 0.0)
			root.add_child(band)
	return root


func _build_aura_node(aura_id: String) -> Node3D:
	var root := Node3D.new()
	var col := Color("#facc15")
	for a in GameConfig.AURAS_CATALOG:
		if a["id"] == aura_id:
			col = a["color"]
			break

	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.56
	tor.outer_radius = 0.61
	ring.mesh = tor
	ring.material_override = _make_cosmetic_mat(col, 0.35, 0.28, 1.35)
	ring.position = Vector3(0.0, 0.05, 0.0)
	root.add_child(ring)

	var orb_shader := Shader.new()
	orb_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform vec3 orb_color : source_color = vec3(0.98, 0.80, 0.08);
uniform float orb_alpha = 0.68;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
		vec4(0.0, 1.0, 0.0, 0.0),
		vec4(normalize(INV_VIEW_MATRIX[2].xyz), 0.0),
		MODEL_MATRIX[3]
	);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0)
	);
}
void fragment() {
	float d = length(UV - vec2(0.5));
	float mask = smoothstep(0.50, 0.08, d);
	if (mask < 0.02) discard;
	float core = smoothstep(0.28, 0.0, d);
	ALBEDO = mix(orb_color, vec3(1.0), core * 0.45);
	ALPHA = mask * orb_alpha;
}
"""
	var smat := ShaderMaterial.new()
	smat.shader = orb_shader
	smat.set_shader_parameter("orb_color", Vector3(col.r, col.g, col.b))
	smat.set_shader_parameter("orb_alpha", 0.62)

	var cp := CPUParticles3D.new()
	cp.position = Vector3(0.0, 0.08, 0.0)
	cp.amount = 22
	cp.lifetime = 1.5
	cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	cp.emission_ring_radius = 0.80
	cp.emission_ring_inner_radius = 0.60
	cp.emission_ring_height = 0.06
	cp.direction = Vector3(0.0, 1.0, 0.0)
	cp.spread = 8.0
	cp.gravity = Vector3(0.0, 0.12, 0.0)
	cp.initial_velocity_min = 0.25
	cp.initial_velocity_max = 0.55
	var quad := QuadMesh.new()
	quad.size = Vector2(0.055, 0.055)
	quad.material = smat
	cp.mesh = quad
	root.add_child(cp)
	return root


## Abertura: a turma em pé no palco, em V, olhando para a câmera
func enter_title_lineup() -> void:
	var order: Array[int] = []
	for i in range(contestants.size()):
		if i != _host_player_slot:
			order.append(i)
	var base := Vector3(0.0, StudioStage.DAIS_HEIGHT, 1.15)
	if not host_actor.is_empty():
		host_actor["container"].position = base
		host_actor["target_pos"] = base
		host_actor["target_rot_y"] = 0.0
	for k in range(order.size()):
		var i: int = order[k]
		var actor: Dictionary = contestants[i]
		var side: float = -1.0 if k % 2 == 0 else 1.0
		var rank: float = float(k / 2) + 1.0
		actor["state"] = "title_lineup"
		actor["sit_target"] = 0.0
		actor["sit_blend"] = 0.0
		actor["container"].position = base + Vector3(side * rank * 0.92, 0.0, -rank * 0.50)
		actor["container"].rotation.y = -side * rank * 0.10
		stage.set_vip_chair_visible(i, true)
		play_actor_anim(actor, "breathing_idle")


## Final: campeão na frente, 2º e 3º ao lado; quem apresenta fica ao fundo
func stage_podium(top: Array[int]) -> void:
	var spots := [Vector3(0.0, 0.0, 1.30), Vector3(-1.15, 0.0, 0.55), Vector3(1.15, 0.0, 0.55)]
	for k in range(mini(top.size(), 3)):
		if top[k] < 0 or top[k] >= contestants.size():
			continue
		var actor: Dictionary = contestants[top[k]]
		actor["state"] = "podium"
		actor["sit_target"] = 0.0
		actor["sit_blend"] = 0.0
		actor["container"].position = Vector3(0.0, StudioStage.DAIS_HEIGHT, 0.0) + spots[k]
		actor["container"].rotation.y = -float(spots[k].x) * 0.12
	if not host_actor.is_empty():
		var hp := Vector3(2.1, StudioStage.DAIS_HEIGHT, -0.9)
		host_actor["container"].position = hp
		host_actor["target_pos"] = hp
		host_actor["target_rot_y"] = -0.35


func enter_locker_preview(idx: int) -> void:
	if idx < 0 or idx >= contestants.size():
		return
	if _locker_preview_idx >= 0 and _locker_preview_idx != idx:
		exit_locker_preview()
	_locker_preview_idx = idx
	_locker_preview_yaw = -0.25
	var actor: Dictionary = contestants[idx]
	actor["state"] = "locker_preview"
	actor["sit_target"] = 0.0
	actor["sit_blend"] = 0.0
	actor["walk_path"] = []
	actor["container"].visible = true
	actor["container"].position = LOCKER_SHOWCASE_POS
	actor["container"].rotation.y = _locker_preview_yaw
	# no vestiário só aparece quem está sendo editado
	if not host_actor.is_empty() and is_instance_valid(host_actor.get("container")):
		(host_actor["container"] as Node3D).visible = false
	play_actor_anim(actor, "breathing_idle", 0.18)
	actor["reaction_timer"] = 0.0


func rotate_locker_preview(delta_yaw: float) -> void:
	if _locker_preview_idx < 0 or _locker_preview_idx >= contestants.size():
		return
	_locker_preview_yaw += delta_yaw
	contestants[_locker_preview_idx]["container"].rotation.y = _locker_preview_yaw


func exit_locker_preview() -> void:
	if not host_actor.is_empty() and is_instance_valid(host_actor.get("container")):
		(host_actor["container"] as Node3D).visible = true
	if _locker_preview_idx < 0 or _locker_preview_idx >= contestants.size():
		_locker_preview_idx = -1
		return
	var idx := _locker_preview_idx
	_locker_preview_idx = -1
	var actor: Dictionary = contestants[idx]
	var chair: Dictionary = stage.vip_chairs[idx]
	var is_mot: bool = bool(actor.get("is_motorized", false))
	var is_host_slot := (idx == _host_player_slot)
	actor["state"] = "seated_vip"
	actor["sit_target"] = 0.0 if is_mot else 1.0
	actor["sit_blend"] = 0.0 if is_mot else 1.0
	actor["container"].visible = not is_host_slot
	actor["container"].position = chair["seat_anchor"]
	actor["container"].rotation.y = float(chair["facing_rot_y"])
	actor["seat_surface_offset"] = 0.0 if is_mot else (float(chair["seat_height"]) - float(actor["bones"]["hips_height"]) + 0.05)
	play_actor_anim(actor, "breathing_idle", 0.2)


func get_contestant_node(idx: int) -> Node3D:
	if idx < 0 or idx >= contestants.size():
		return null
	var c: Variant = contestants[idx].get("container", null)
	if c != null and is_instance_valid(c):
		return c as Node3D
	return null


func play_actor_anim(actor: Dictionary, clip_key: String, _blend: float = 0.24) -> void:
	if actor.is_empty():
		return
	var clip := clip_key if Gestos.TODOS.has(clip_key) else "breathing_idle"
	# Cadeira motorizada (Essency) nunca usa caminhada humana
	if bool(actor.get("is_motorized", false)):
		if clip == "happy_walk" or clip == "sad_walk":
			clip = "driving"
		actor["motor_reaction"] = clip
	var nome := ("motor/" if bool(actor.get("is_motorized", false)) else "buiu/") + clip
	if str(actor.get("current_anim", "")) == nome:
		return
	actor["current_anim"] = nome
	actor["gesto"] = clip
	actor["gesto_t"] = 0.0


## Gesto com duração: repetir o mesmo gesto recomeça o movimento
func _reagir(actor: Dictionary, clip_key: String, duration: float) -> void:
	actor["current_anim"] = ""
	actor["gesto_dur"] = duration
	play_actor_anim(actor, clip_key)


func trigger_host_gesture(clip_key: String, duration: float = 2.4) -> void:
	if host_actor.is_empty():
		return
	_reagir(host_actor, clip_key, duration)
	host_actor["gesture_timer"] = duration


func move_host_to(pos: Vector3, rot_y: float) -> void:
	if host_actor.is_empty():
		return
	host_actor["target_pos"] = pos
	host_actor["target_rot_y"] = rot_y


func face_host_toward(point: Vector3) -> void:
	if host_actor.is_empty():
		return
	var p: Vector3 = host_actor["target_pos"]
	host_actor["target_rot_y"] = atan2(point.x - p.x, point.z - p.z)


func set_host_talking(flag: bool, tom: String = "") -> void:
	if host_actor.is_empty():
		return
	host_actor["is_talking"] = flag
	if not tom.is_empty():
		host_actor["tom"] = tom
	if flag:
		host_actor["calado"] = 0.0


## Enquanto fala, quem apresenta gesticula conforme o tom e dá uns passos pelo palco.
## Roda em cada computador por conta própria: é só enfeite, não muda nada do jogo.
func _animar_fala_do_host(delta: float, parado: bool) -> void:
	var fala: bool = bool(host_actor.get("is_talking", false))
	if not fala:
		host_actor["calado"] = float(host_actor.get("calado", 9.0)) + delta
	# Pausa curta entre frases não desfaz o gesto
	var ativo: bool = float(host_actor.get("calado", 9.0)) < 0.7
	if not ativo:
		host_actor["passeio"] = 0.0
		if bool(host_actor.get("gesto_fala", false)):
			host_actor["gesto_fala"] = false
			if float(host_actor["gesture_timer"]) <= 0.0 and parado:
				play_actor_anim(host_actor, "breathing_idle")
		return
	var pt: float = float(host_actor.get("passeio_t", 1.6)) - delta
	if pt <= 0.0:
		pt = randf_range(2.6, 4.6)
		var atual: float = float(host_actor.get("passeio", 0.0))
		host_actor["passeio"] = randf_range(0.22, 0.42) * (-1.0 if atual > 0.0 or (atual == 0.0 and randf() < 0.5) else 1.0)
	host_actor["passeio_t"] = pt
	if float(host_actor["gesture_timer"]) > 0.0 or not parado:
		return
	var ft: float = float(host_actor.get("fala_t", 0.0)) - delta
	if ft <= 0.0 or not bool(host_actor.get("gesto_fala", false)):
		var ops: Array = Gestos.lista_fala(str(host_actor.get("tom", "normal")))
		var novo: String = ops[randi() % ops.size()]
		if novo == str(host_actor.get("gesto", "")):
			novo = ops[(ops.find(novo) + 1) % ops.size()]
		ft = randf_range(1.5, 2.7)
		host_actor["gesto_dur"] = ft
		play_actor_anim(host_actor, novo)
		host_actor["gesto_fala"] = true
	host_actor["fala_t"] = ft


func trigger_contestant_reaction(idx: int, clip_key: String, duration: float = 2.4) -> void:
	if idx < 0 or idx >= contestants.size():
		return
	if str(contestants[idx].get("state", "")).begins_with("walking"):
		return
	_reagir(contestants[idx], Gestos.do_grupo(clip_key, idx), duration)
	contestants[idx]["reaction_timer"] = duration


func trigger_all_vip_reaction(except_idx: int, clip_key: String, duration: float = 2.5) -> void:
	for i in range(contestants.size()):
		if i == except_idx:
			continue
		var st: String = str(contestants[i].get("state", ""))
		if st == "seated_vip":
			_reagir(contestants[i], Gestos.do_grupo(clip_key, i), duration)
			contestants[i]["reaction_timer"] = duration


func walk_contestant_to_hot_seat(idx: int) -> void:
	if idx < 0 or idx >= contestants.size():
		walk_completed.emit(idx)
		return
	var actor: Dictionary = contestants[idx]
	var chair: Dictionary = stage.vip_chairs[idx]
	var is_mot: bool = bool(actor.get("is_motorized", false))
	var seat_p: Vector3 = chair["seat_anchor"]
	var dais_step := Vector3(1.65, StudioStage.DAIS_HEIGHT, 1.55)

	# Quando Essency (cadeira motorizada) vai para a cadeira quente, oculta a cadeira quente fixa para não duplicar assento!
	stage.set_hot_chair_visible(not is_mot)

	var path: Array = [chair["stand_anchor"]]
	if absf(seat_p.x) < 1.2 and seat_p.z < -3.5:
		path.append(Vector3(3.45, 0.04, -2.55))
		path.append(Vector3(3.25, 0.04, 1.85))
		path.append(Vector3(1.9, 0.04, 2.55))
	else:
		var runway_entry := Vector3(-1.4 if seat_p.x < 0.0 else 1.9, 0.04, 2.65)
		path.append(runway_entry)
	path.append(dais_step)
	path.append(stage.hot_seat_stand_anchor)
	path.append(stage.hot_seat_anchor)

	actor["state"] = "walking_in"
	actor["sit_target"] = 0.0
	actor["walk_anim"] = "driving" if is_mot else "happy_walk"
	actor["walk_path"] = path
	actor["walk_seg"] = 0
	actor["motor_speed"] = 0.0
	play_actor_anim(actor, actor["walk_anim"], 0.2)
	move_host_to(stage.host_duel_pos, stage.host_duel_rot_y)


func walk_contestant_back_to_vip(idx: int, happy: bool) -> void:
	if idx < 0 or idx >= contestants.size():
		walk_completed.emit(idx)
		return
	var actor: Dictionary = contestants[idx]
	var chair: Dictionary = stage.vip_chairs[idx]
	var is_mot: bool = bool(actor.get("is_motorized", false))
	var seat_p: Vector3 = chair["seat_anchor"]
	var dais_step := Vector3(1.65, StudioStage.DAIS_HEIGHT, 1.55)

	var path: Array = [stage.hot_seat_stand_anchor, dais_step]
	if absf(seat_p.x) < 1.2 and seat_p.z < -3.5:
		path.append(Vector3(1.9, 0.04, 2.55))
		path.append(Vector3(3.25, 0.04, 1.85))
		path.append(Vector3(3.45, 0.04, -2.55))
	else:
		var runway_entry := Vector3(-1.4 if seat_p.x < 0.0 else 1.9, 0.04, 2.65)
		path.append(runway_entry)
	path.append(chair["stand_anchor"])
	path.append(chair["seat_anchor"])

	actor["state"] = "walking_out"
	actor["sit_target"] = 0.0
	actor["walk_anim"] = "driving" if is_mot else ("happy_walk" if happy else "sad_walk")
	actor["walk_path"] = path
	actor["walk_seg"] = 0
	actor["motor_speed"] = 0.0
	play_actor_anim(actor, actor["walk_anim"], 0.22)


func reset_all_to_vip() -> void:
	_locker_preview_idx = -1
	stage.set_hot_chair_visible(true)
	for idx in range(contestants.size()):
		var actor: Dictionary = contestants[idx]
		var chair: Dictionary = stage.vip_chairs[idx]
		var is_mot: bool = bool(actor.get("is_motorized", false))
		var is_host_slot := (idx == _host_player_slot)
		stage.set_vip_chair_visible(idx, (not is_mot) and (not is_host_slot))
		actor["container"].visible = not is_host_slot
		actor["state"] = "seated_vip"
		actor["sit_target"] = 0.0 if is_mot else 1.0
		actor["sit_blend"] = 0.0 if is_mot else 1.0
		actor["walk_path"] = []
		actor["motor_speed"] = 0.0
		actor["motor_pitch"] = 0.0
		actor["container"].position = chair["seat_anchor"]
		actor["container"].rotation.y = float(chair["facing_rot_y"])
		if is_mot and is_instance_valid(actor.get("model")):
			var m: Node3D = actor["model"]
			m.rotation = Vector3.ZERO
			m.scale = actor.get("base_scale", Vector3.ONE)
			m.position.y = float(actor["ground_offset_y"])
		actor["seat_surface_offset"] = 0.0 if is_mot else (float(chair["seat_height"]) - float(actor["bones"]["hips_height"]) + 0.05)
		play_actor_anim(actor, "breathing_idle")

	if not host_actor.is_empty():
		host_actor["container"].visible = true
		host_actor["container"].position = stage.host_intro_pos
		host_actor["target_pos"] = stage.host_intro_pos
		host_actor["container"].rotation.y = 0.0
		host_actor["target_rot_y"] = 0.0
		play_actor_anim(host_actor, "breathing_idle")


func _update_motorized_actor_fx(actor: Dictionary, delta: float, is_moving: bool, accel_sign: float) -> void:
	var model: Node3D = actor.get("model", null)
	if model == null or not is_instance_valid(model):
		return
	var t: float = float(Time.get_ticks_msec()) * 0.001 + float(actor.get("index", 0)) * 0.9
	var base_sc: Vector3 = actor.get("base_scale", Vector3.ONE)
	var react: String = str(actor.get("motor_reaction", "breathing_idle"))

	# Inclinação sutil de aceleração/frenagem da cadeira motorizada (mantendo rodas no chão Y=0!)
	var target_pitch: float = 0.0
	var target_roll: float = 0.0
	var target_yaw_off: float = 0.0
	var sc_y_mult: float = 1.0

	if is_moving:
		# Acelera: leve inclinação pra trás (-X); freando: leve inclinação pra frente (+X)
		target_pitch = -0.042 * accel_sign
		sc_y_mult = 1.0 + sin(t * 14.0) * 0.004
	else:
		match react:
			"cheering", "victory":
				sc_y_mult = 1.0 + absf(sin(t * 6.5)) * 0.032
				target_yaw_off = sin(t * 5.2) * 0.14
				target_roll = sin(t * 5.2) * 0.035
			"two_hand_wave", "clapping":
				sc_y_mult = 1.0 + sin(t * 5.0) * 0.015
				target_yaw_off = sin(t * 3.8) * 0.09
				target_pitch = 0.025
			"defeated":
				sc_y_mult = 0.985
				target_pitch = 0.055
			_:
				# Respiração sutil sem distorcer a cadeira motorizada
				sc_y_mult = 1.0 + sin(t * 2.3) * 0.006

	var k: float = 1.0 - exp(-8.0 * delta)
	model.rotation.x = lerpf(model.rotation.x, target_pitch, k)
	model.rotation.z = lerpf(model.rotation.z, target_roll, k)
	model.rotation.y = lerpf(model.rotation.y, target_yaw_off, k)
	model.scale = Vector3(base_sc.x, lerpf(model.scale.y, base_sc.y * sc_y_mult, k), base_sc.z)
	var tilt_lift: float = absf(sin(model.rotation.x)) * 0.40 + absf(sin(model.rotation.z)) * 0.32
	model.position.y = float(actor["ground_offset_y"]) + tilt_lift


func _process(delta: float) -> void:
	FaceFx.update(host_actor, delta)
	for actor in contestants:
		FaceFx.update(actor, delta)
		# Altura do topo da cabeça (em pé ou sentado), usada pela coroa do líder
		if is_instance_valid(actor.get("model")):
			actor["container"].set_meta("topo", actor["model"].position.y - float(actor["ground_offset_y"]) + float(actor.get("altura", 1.62)))

	# Atualiza movimentação do apresentador (humanoide ou motorizado)
	if not host_actor.is_empty() and is_instance_valid(host_actor["container"]):
		var c: Node3D = host_actor["container"]
		var tpos: Vector3 = host_actor["target_pos"]
		var host_mot: bool = bool(host_actor.get("is_motorized", false))
		# O passeio é sempre para os lados dele, nunca para cima da bancada
		var ry: float = float(host_actor["target_rot_y"])
		var de_lado := Vector3(cos(ry), 0.0, -sin(ry))
		# Perto da marca ele só passeia um pouco; longe, caminha de verdade
		var perto: bool = c.position.distance_to(tpos) < 0.62 and (not host_actor.get("indo", false))
		if perto and not host_mot:
			tpos += de_lado * float(host_actor.get("passeio", 0.0))
		var dist := c.position.distance_to(tpos)
		var host_moving := dist > 0.04 and not (perto and not host_mot)
		host_actor["indo"] = host_moving
		var anda := 0.0
		if perto and not host_mot:
			anda = clampf(dist * 3.0, 0.0, 0.62) if dist > 0.015 else 0.0
			c.position = c.position.move_toward(tpos, anda * delta)
		host_actor["anda"] = lerpf(float(host_actor.get("anda", 0.0)), anda, minf(1.0, 9.0 * delta))
		if host_moving:
			var dir := (tpos - c.position).normalized()
			c.position += dir * minf(dist, (2.2 if host_mot else 2.5) * delta)
			c.rotation.y = lerp_angle(c.rotation.y, atan2(dir.x, dir.z), minf(1.0, (5.5 if host_mot else 7.0) * delta))
			play_actor_anim(host_actor, "driving" if host_mot else "happy_walk", 0.18)
		else:
			if not perto or host_mot:
				c.position = tpos
			var giro: float = signf((tpos - c.position).dot(de_lado)) * 0.38 * clampf(anda * 2.0, 0.0, 1.0)
			c.rotation.y = lerp_angle(c.rotation.y, float(host_actor["target_rot_y"]) + giro, minf(1.0, 5.5 * delta))
			if host_actor.get("current_anim", "") in ["buiu/happy_walk", "motor/driving"]:
				play_actor_anim(host_actor, "breathing_idle", 0.22)

		var gt: float = float(host_actor["gesture_timer"])
		if gt > 0.0:
			gt -= delta
			host_actor["gesture_timer"] = gt
			if gt <= 0.0 and not host_moving:
				play_actor_anim(host_actor, "breathing_idle", 0.26)
		_animar_fala_do_host(delta, not host_moving)
		Gestos.aplicar(host_actor, delta)
		if host_mot:
			_update_motorized_actor_fx(host_actor, delta, host_moving, 1.0 if dist > 0.35 else -0.4)

	# Atualiza os 7 participantes (sit_blend + caminhada ou deslocamento motorizado suave)
	for actor in contestants:
		if not is_instance_valid(actor["container"]):
			continue

		var is_mot: bool = bool(actor.get("is_motorized", false))
		if not is_mot:
			# Comemoração tira a pessoa da cadeira; quando acaba, ela senta de novo
			var alvo_sentar: float = float(actor["sit_target"])
			actor["tem_cadeira"] = alvo_sentar > 0.5 and str(actor["state"]).begins_with("seated")
			if bool(actor["tem_cadeira"]) and Gestos.LEVANTA.has(str(actor.get("gesto", ""))):
				alvo_sentar = 0.0
			var sit_speed: float = 9.0 if alvo_sentar < 0.5 else 5.5
			actor["sit_blend"] = lerpf(float(actor["sit_blend"]), alvo_sentar, 1.0 - exp(-sit_speed * delta))
		else:
			actor["sit_blend"] = 0.0

		var st: String = actor["state"]
		var mot_moving := false
		var mot_accel_sign := 0.0

		if (st == "walking_in" or st == "walking_out") and actor["walk_path"].size() > 0:
			var path: Array = actor["walk_path"]
			var seg: int = int(actor["walk_seg"])
			var target: Vector3 = path[seg]
			var c: Node3D = actor["container"]
			var diff: Vector3 = target - c.position
			var dist: float = diff.length()
			if dist < 0.08:
				c.position = target
				seg += 1
				actor["walk_seg"] = seg
				if seg >= path.size():
					actor["walk_path"] = []
					actor["motor_speed"] = 0.0
					var idx: int = int(actor["index"])
					if st == "walking_in":
						actor["state"] = "seated_hotseat"
						actor["sit_target"] = 0.0 if is_mot else 1.0
						c.position = stage.hot_seat_anchor
						c.rotation.y = stage.hot_seat_facing_rot_y
						actor["seat_surface_offset"] = 0.0 if is_mot else (StudioStage.HOT_SEAT_HEIGHT - float(actor["bones"]["hips_height"]) + 0.05)
					else:
						var chair: Dictionary = stage.vip_chairs[idx]
						actor["state"] = "seated_vip"
						actor["sit_target"] = 0.0 if is_mot else 1.0
						c.position = chair["seat_anchor"]
						c.rotation.y = float(chair["facing_rot_y"])
						actor["seat_surface_offset"] = 0.0 if is_mot else (float(chair["seat_height"]) - float(actor["bones"]["hips_height"]) + 0.05)
						if is_mot:
							stage.set_hot_chair_visible(true)
					play_actor_anim(actor, "breathing_idle", 0.24)
					walk_completed.emit(idx)
			else:
				var spd: float = 2.35
				if is_mot:
					mot_moving = true
					var is_last_seg: bool = (seg == path.size() - 1)
					var desired_spd: float = clampf(dist * 2.2, 0.55, 2.25) if is_last_seg else 2.25
					var prev_spd: float = float(actor.get("motor_speed", 0.0))
					spd = move_toward(prev_spd, desired_spd, 3.2 * delta)
					actor["motor_speed"] = spd
					mot_accel_sign = clampf((spd - prev_spd) / maxf(0.001, delta * 2.0), -1.0, 1.0)
				else:
					spd = 1.75 if actor["walk_anim"] == "sad_walk" else 2.35
				c.position += diff.normalized() * minf(dist, spd * delta)
				var hdist := Vector2(diff.x, diff.z).length()
				if hdist > 0.04:
					var steer_rate: float = 5.5 if is_mot else 8.5
					c.rotation.y = lerp_angle(c.rotation.y, atan2(diff.x, diff.z), minf(1.0, steer_rate * delta))

		if is_mot:
			_update_motorized_actor_fx(actor, delta, mot_moving, mot_accel_sign)

		var rt: float = float(actor["reaction_timer"])
		if rt > 0.0:
			rt -= delta
			actor["reaction_timer"] = rt
			if rt <= 0.0 and st != "walking_in" and st != "walking_out":
				play_actor_anim(actor, "breathing_idle", 0.25)
		if (actor["container"] as Node3D).visible:
			Gestos.aplicar(actor, delta)
