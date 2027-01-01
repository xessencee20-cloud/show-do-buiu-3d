class_name LedWall3D
extends Node3D

## Telão LED curvo 2K nítido com SubViewport -> ViewportTexture.
## Modos: Título, Destaque VIP, Pergunta + Barra de Prêmios, Universitários ao vivo, Cartas e Pódio Top 3.

var viewport: SubViewport
var screen_mesh: MeshInstance3D
var trim_mat: StandardMaterial3D

var bg_rect: ColorRect
var top_bar: ColorRect
var bottom_bar: ColorRect
var badge_label: Label
var title_label: Label
var subtitle_label: Label
var stakes_box: HBoxContainer
var stake_hit_val: Label
var stake_stop_val: Label
var stake_err_val: Label
var custom_cards_box: HBoxContainer
var ladder_strip: HBoxContainer


func _ready() -> void:
	_build_viewport_ui()
	_build_curved_mesh()
	show_title("SHOW DO BUIU", "PRÊMIO MÁXIMO: R$ 1.000.000", Color("#ffc83d"))


func _build_viewport_ui() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1920, 640)
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = UiKit.theme()
	viewport.add_child(root)

	bg_rect = ColorRect.new()
	bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_rect.color = Color("#1b1966")
	root.add_child(bg_rect)

	bg_rect.material = StudioFx.shader_mat(StudioFx.LED_BG)

	top_bar = ColorRect.new()
	top_bar.position = Vector2(72, 22)
	top_bar.size = Vector2(1776, 12)
	top_bar.color = Color("#facc15")
	root.add_child(top_bar)

	bottom_bar = ColorRect.new()
	bottom_bar.position = Vector2(72, 606)
	bottom_bar.size = Vector2(1776, 12)
	bottom_bar.color = Color("#38bdf8")
	root.add_child(bottom_bar)

	var vbox := VBoxContainer.new()
	vbox.position = Vector2(96, 42)
	vbox.size = Vector2(1728, 556)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	root.add_child(vbox)

	badge_label = Label.new()
	badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_label.add_theme_font_size_override("font_size", 32)
	badge_label.add_theme_color_override("font_color", Color("#bae6fd"))
	vbox.add_child(badge_label)

	title_label = Label.new()
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_label.add_theme_font_size_override("font_size", 118)
	title_label.add_theme_font_override("font", UiKit.font(900, true))
	title_label.add_theme_color_override("font_color", UiKit.GOLD)
	title_label.add_theme_color_override("font_outline_color", Color("#1e1b4b"))
	title_label.add_theme_constant_override("outline_size", 0)
	title_label.add_theme_color_override("font_shadow_color", Color(0.05, 0.04, 0.22, 0.90))
	title_label.add_theme_constant_override("shadow_offset_y", 7)
	vbox.add_child(title_label)

	subtitle_label = Label.new()
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle_label.add_theme_font_size_override("font_size", 46)
	subtitle_label.add_theme_color_override("font_color", Color("#ffffff"))
	vbox.add_child(subtitle_label)

	custom_cards_box = HBoxContainer.new()
	custom_cards_box.alignment = BoxContainer.ALIGNMENT_CENTER
	custom_cards_box.add_theme_constant_override("separation", 24)
	custom_cards_box.visible = false
	vbox.add_child(custom_cards_box)

	stakes_box = HBoxContainer.new()
	stakes_box.alignment = BoxContainer.ALIGNMENT_CENTER
	stakes_box.add_theme_constant_override("separation", 34)
	stakes_box.visible = false
	vbox.add_child(stakes_box)

	stake_hit_val = _make_stake_pill(stakes_box, "SE ACERTAR", Color("#22c55e"))
	stake_stop_val = _make_stake_pill(stakes_box, "SE PARAR", Color("#facc15"))
	stake_err_val = _make_stake_pill(stakes_box, "SE ERRAR", Color("#f87171"))

	ladder_strip = HBoxContainer.new()
	ladder_strip.alignment = BoxContainer.ALIGNMENT_CENTER
	ladder_strip.add_theme_constant_override("separation", 12)
	ladder_strip.visible = false
	vbox.add_child(ladder_strip)


func _make_stake_pill(parent: HBoxContainer, title: String, accent: Color) -> Label:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(420, 102)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.24, 0.92)
	style.border_color = accent
	style.set_border_width_all(4)
	style.set_corner_radius_all(18)
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(col)

	var lbl := Label.new()
	lbl.text = title
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.add_theme_color_override("font_color", accent)
	col.add_child(lbl)

	var val := Label.new()
	val.text = "R$ 0"
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val.add_theme_font_size_override("font_size", 42)
	val.add_theme_color_override("font_color", Color.WHITE)
	col.add_child(val)
	return val


func _build_curved_mesh() -> void:
	var width: float = 14.4
	var height: float = 4.8
	var segs: int = 36

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in range(segs):
		var u0: float = float(i) / float(segs)
		var u1: float = float(i + 1) / float(segs)
		var x0: float = (u0 - 0.5) * width
		var x1: float = (u1 - 0.5) * width
		var z0: float = (x0 * x0) * 0.017
		var z1: float = (x1 * x1) * 0.017

		var v_bl := Vector3(x0, -height * 0.5, z0)
		var v_br := Vector3(x1, -height * 0.5, z1)
		var v_tr := Vector3(x1, height * 0.5, z1)
		var v_tl := Vector3(x0, height * 0.5, z0)

		st.set_uv(Vector2(u0, 0.0))
		st.add_vertex(v_tl)
		st.set_uv(Vector2(u1, 0.0))
		st.add_vertex(v_tr)
		st.set_uv(Vector2(u1, 1.0))
		st.add_vertex(v_br)

		st.set_uv(Vector2(u0, 0.0))
		st.add_vertex(v_tl)
		st.set_uv(Vector2(u1, 1.0))
		st.add_vertex(v_br)
		st.set_uv(Vector2(u0, 1.0))
		st.add_vertex(v_bl)

	st.generate_normals()
	var mesh: ArrayMesh = st.commit()

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = viewport.get_texture()
	mat.cull_mode = BaseMaterial3D.CULL_BACK

	screen_mesh = MeshInstance3D.new()
	screen_mesh.mesh = mesh
	screen_mesh.material_override = mat
	add_child(screen_mesh)

	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color("#0e1532")
	frame_mat.metallic = 0.72
	frame_mat.roughness = 0.28

	# Moldura dourada brilhante estilo estúdio de TV party-game (sem estourar bloom!)
	trim_mat = StandardMaterial3D.new()
	trim_mat.albedo_color = Color("#eab308")
	trim_mat.metallic = 0.85
	trim_mat.roughness = 0.22
	trim_mat.emission_enabled = true
	trim_mat.emission = Color("#f59e0b")
	trim_mat.emission_energy_multiplier = 2.0

	var edge_z: float = ((width * 0.5) * (width * 0.5)) * 0.017
	for side in [-1.0, 1.0]:
		var col := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.24, height + 0.3, 0.30)
		col.mesh = box
		col.material_override = frame_mat
		col.position = Vector3(side * (width * 0.5 + 0.16), 0.0, edge_z - 0.06)
		add_child(col)

		var strip := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = Vector3(0.05, height + 0.1, 0.06)
		strip.mesh = sbox
		strip.material_override = trim_mat
		strip.position = Vector3(side * (width * 0.5 + 0.06), 0.0, edge_z + 0.12)
		add_child(strip)

	for y_off in [height * 0.5 + 0.1, -height * 0.5 - 0.1]:
		var bar := MeshInstance3D.new()
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(width + 0.5, 0.16, 0.5)
		bar.mesh = bmesh
		bar.material_override = frame_mat
		bar.position = Vector3(0, y_off, edge_z * 0.45)
		add_child(bar)


func _set_accent(accent: Color) -> void:
	if top_bar:
		top_bar.color = accent
	if bottom_bar:
		bottom_bar.color = accent
	if bg_rect != null and bg_rect.material is ShaderMaterial:
		(bg_rect.material as ShaderMaterial).set_shader_parameter("accent", Vector3(accent.r, accent.g, accent.b).lerp(Vector3(0.16, 0.32, 0.95), 0.55))
	if trim_mat:
		trim_mat.albedo_color = accent
		trim_mat.emission = accent


func _reset_dynamic_boxes() -> void:
	stakes_box.visible = false
	custom_cards_box.visible = false
	ladder_strip.visible = false
	for c in custom_cards_box.get_children():
		c.queue_free()
	for c in ladder_strip.get_children():
		c.queue_free()


func show_blank(accent: Color) -> void:
	_reset_dynamic_boxes()
	_set_accent(accent)
	badge_label.text = ""
	title_label.text = ""
	subtitle_label.text = ""


func show_title(title: String, subtitle: String, accent: Color = Color("#ffc83d")) -> void:
	_reset_dynamic_boxes()
	_set_accent(accent)
	badge_label.text = "AO VIVO  •  ESTÚDIO SHOW DO BUIU"
	title_label.add_theme_font_size_override("font_size", 168 if title.length() <= 13 else (118 if title.length() <= 20 else 86))
	title_label.text = title.to_upper()
	subtitle_label.visible = true
	subtitle_label.text = subtitle.to_upper()
	subtitle_label.add_theme_color_override("font_color", Color("#f3f6ff"))


func show_spotlight(player_name: String, chair_num: int, money_text: String, accent: Color, bio_text: String = "") -> void:
	_reset_dynamic_boxes()
	_set_accent(accent)
	badge_label.text = "APRESENTAÇÃO VIP  •  CADEIRA #%d  •  COFRE: %s" % [chair_num, money_text]
	title_label.add_theme_font_size_override("font_size", 104)
	title_label.text = player_name.to_upper()
	subtitle_label.visible = true
	if not bio_text.strip_edges().is_empty():
		subtitle_label.add_theme_font_size_override("font_size", 36 if bio_text.length() > 85 else 42)
		subtitle_label.text = bio_text
		subtitle_label.add_theme_color_override("font_color", Color("#fef08a"))
	else:
		subtitle_label.add_theme_font_size_override("font_size", 46)
		subtitle_label.text = "COFRE ATUAL: %s" % money_text
		subtitle_label.add_theme_color_override("font_color", Color("#4ade80"))


func show_question(player_name: String, category: String, prize_label: String, q_text: String, hit_t: String, stop_t: String, err_t: String, accent: Color, current_step_idx: int = 0, diff_label: String = "") -> void:
	_reset_dynamic_boxes()
	_set_accent(accent)
	var d_tag := ("  •  NÍVEL %s" % diff_label.to_upper()) if not diff_label.is_empty() else ""
	badge_label.text = "%s  •  %s%s  •  VALENDO %s" % [player_name.to_upper(), category.to_upper(), d_tag, prize_label.to_upper()]
	var q_sz := 42 if q_text.length() > 110 else (50 if q_text.length() > 75 else 60)
	title_label.add_theme_font_size_override("font_size", q_sz)
	title_label.text = q_text
	subtitle_label.visible = false
	stakes_box.visible = true
	stake_hit_val.text = hit_t
	stake_stop_val.text = stop_t
	stake_err_val.text = err_t

	if current_step_idx >= 0:
		ladder_strip.visible = true
		# Mostra até 7 degraus em volta do atual
		var total := GameConfig.PRIZE_LADDER.size()
		var ini := clampi(current_step_idx - 3, 0, maxi(0, total - 7))
		for i in range(ini, mini(total, ini + 7)):
			var rung: Dictionary = GameConfig.PRIZE_LADDER[i]
			var pill := PanelContainer.new()
			pill.custom_minimum_size = Vector2(215, 48)
			var st := StyleBoxFlat.new()
			if i == current_step_idx:
				st.bg_color = Color("#facc15")
				st.border_color = Color.WHITE
			elif i < current_step_idx:
				st.bg_color = Color(0.08, 0.35, 0.2, 0.9)
				st.border_color = Color("#4ade80")
			else:
				st.bg_color = Color(0.04, 0.09, 0.2, 0.85)
				st.border_color = Color(0.25, 0.35, 0.5, 0.5)
			st.set_border_width_all(2)
			st.set_corner_radius_all(10)
			pill.add_theme_stylebox_override("panel", st)
			ladder_strip.add_child(pill)

			var l := Label.new()
			l.text = rung["label"]
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.add_theme_font_size_override("font_size", 24)
			l.add_theme_color_override("font_color", Color("#0f172a") if i == current_step_idx else (Color("#86efac") if i < current_step_idx else Color("#cbd5e1")))
			pill.add_child(l)


func show_minigame_banner(num: int, mg_title: String, mg_sub: String, accent: Color) -> void:
	_reset_dynamic_boxes()
	_set_accent(accent)
	badge_label.text = "TEMPORADA SHOW DO BUIU  •  MINIGAME %d DE %d " % [num, GameConfig.MINIGAMES.size()]
	title_label.add_theme_font_size_override("font_size", 96)
	title_label.text = mg_title.to_upper()
	subtitle_label.visible = true
	subtitle_label.text = mg_sub.to_upper()
	subtitle_label.add_theme_color_override("font_color", Color("#fef08a"))


func show_x1_duel(p1_name: String, p1_score: int, p1_color: Color, p2_name: String, p2_score: int, p2_color: Color, active_slot: int, q_num: int, total_q: int, q_text: String, is_sudden_death: bool = false) -> void:
	_reset_dynamic_boxes()
	var accent := p1_color if active_slot == 0 else p2_color
	_set_accent(accent)
	var round_tag := "MORTE SÚBITA!" if is_sudden_death else ("PERGUNTA %d DE %d" % [q_num, total_q])
	var turn_name := p1_name if active_slot == 0 else p2_name
	badge_label.text = "DUELO X1 MATA-MATA  •  VEZ DE %s  •  %s  •  QUEM PERDER ZERA O COFRE!" % [turn_name.to_upper(), round_tag]
	var q_sz := 42 if q_text.length() > 105 else (50 if q_text.length() > 70 else 58)
	title_label.add_theme_font_size_override("font_size", q_sz)
	title_label.text = q_text
	subtitle_label.visible = false
	custom_cards_box.visible = true

	var specs := [
		{"name": p1_name, "score": p1_score, "color": p1_color, "active": active_slot == 0, "role": "DESAFIANTE"},
		{"name": p2_name, "score": p2_score, "color": p2_color, "active": active_slot == 1, "role": "ADVERSÁRIO"},
	]
	for i in range(2):
		if i == 1:
			var vs := Label.new()
			vs.text = "VS"
			vs.add_theme_font_size_override("font_size", 62)
			vs.add_theme_color_override("font_color", Color("#facc15"))
			custom_cards_box.add_child(vs)
		var sp: Dictionary = specs[i]
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(520, 155)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.10, 0.14, 0.25, 0.96) if bool(sp["active"]) else Color(0.03, 0.07, 0.16, 0.90)
		st.border_color = Color("#facc15") if bool(sp["active"]) else sp["color"]
		st.set_border_width_all(6 if bool(sp["active"]) else 3)
		st.set_corner_radius_all(18)
		card.add_theme_stylebox_override("panel", st)
		custom_cards_box.add_child(card)

		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(col)

		var rl := Label.new()
		rl.text = "%s  •  %s" % [sp["role"], str(sp["name"]).to_upper()]
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rl.add_theme_font_size_override("font_size", 28)
		rl.add_theme_color_override("font_color", sp["color"])
		col.add_child(rl)

		var sl := Label.new()
		sl.text = "%d ACERTOS" % int(sp["score"])
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sl.add_theme_font_size_override("font_size", 50)
		sl.add_theme_color_override("font_color", Color("#fef08a") if bool(sp["active"]) else Color.WHITE)
		col.add_child(sl)


func show_heist_duel(attacker_name: String, target_name: String, category: String, q_text: String, accent: Color) -> void:
	_reset_dynamic_boxes()
	_set_accent(accent)
	if target_name.is_empty():
		badge_label.text = "ROUBO DO COFRE  •  %s ESCOLHEU %s  •  VALENDO R$ 60.000" % [attacker_name.to_upper(), category.to_upper()]
	else:
		badge_label.text = "ASSALTO AO COFRE!  %s  VS  %s  •  %s  •  ROUBO DE R$ 50.000!" % [attacker_name.to_upper(), target_name.to_upper(), category.to_upper()]
	var q_sz := 44 if q_text.length() > 105 else (54 if q_text.length() > 70 else 64)
	title_label.add_theme_font_size_override("font_size", q_sz)
	title_label.text = q_text
	subtitle_label.visible = true
	if target_name.is_empty():
		subtitle_label.text = "ACERTO: +R$ 60.000 NO COFRE  •  ERRO: R$ 0"
	else:
		subtitle_label.text = "ACERTO: ROUBA ATÉ R$ 50.000 DE %s  •  ERRO: %s GANHA +R$ 25.000!" % [target_name.to_upper(), target_name.to_upper()]
	subtitle_label.add_theme_color_override("font_color", Color("#fde047"))


func show_finale_wagers(round_num: int, category: String, diff_label: String, mult: int, wagers_info: Array) -> void:
	_reset_dynamic_boxes()
	var accent := Color("#facc15") if mult >= 2 else Color("#ec4899")
	_set_accent(accent)
	var mult_str := "  •  VALENDO DOBRO (2x)!" if mult >= 2 else ""
	badge_label.text = "GRANDE FINAL TUDO OU NADA  •  RODADA %d/3  •  %s (%s)%s" % [round_num, category.to_upper(), diff_label.to_upper(), mult_str]
	title_label.add_theme_font_size_override("font_size", 66)
	title_label.text = "APOSTAS NA MESA!"
	subtitle_label.visible = false
	custom_cards_box.visible = true

	for item in wagers_info:
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(220, 170)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.05, 0.08, 0.19, 0.95)
		st.border_color = item["color"]
		st.set_border_width_all(4)
		st.set_corner_radius_all(16)
		card.add_theme_stylebox_override("panel", st)
		custom_cards_box.add_child(card)

		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(col)

		var nl := Label.new()
		nl.text = str(item["name"]).to_upper().substr(0, 10)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.add_theme_font_size_override("font_size", 28)
		nl.add_theme_color_override("font_color", item["color"])
		col.add_child(nl)

		var wl := Label.new()
		wl.text = str(item["wager_text"])
		wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		wl.add_theme_font_size_override("font_size", 32)
		wl.add_theme_color_override("font_color", Color("#fde047"))
		col.add_child(wl)

		var tag := Label.new()
		tag.text = str(item.get("tag", ""))
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.add_theme_font_size_override("font_size", 22)
		tag.add_theme_color_override("font_color", Color("#4ade80"))
		col.add_child(tag)


func show_universitarios(votes_info: Array, bonus_text: String) -> void:
	_reset_dynamic_boxes()
	_set_accent(Color("#38bdf8"))
	badge_label.text = "UNIVERSITÁRIOS NAS CADEIRAS VIP  •  BÔNUS 20%% (+%s)" % bonus_text
	title_label.add_theme_font_size_override("font_size", 66)
	title_label.text = "PALPITES DOS %d AMIGOS!" % votes_info.size()
	subtitle_label.visible = false
	custom_cards_box.visible = true

	var cw: int = 258 if votes_info.size() >= 6 else 300
	for item in votes_info:
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(cw, 175)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.03, 0.08, 0.18, 0.95)
		st.border_color = item["color"]
		st.set_border_width_all(5)
		st.set_corner_radius_all(18)
		card.add_theme_stylebox_override("panel", st)
		custom_cards_box.add_child(card)

		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(col)

		var nl := Label.new()
		nl.text = str(item["name"]).to_upper().substr(0, 11)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.add_theme_font_size_override("font_size", 30)
		nl.add_theme_color_override("font_color", item["color"])
		col.add_child(nl)

		var ll := Label.new()
		ll.text = str(item["letter"])
		ll.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ll.add_theme_font_size_override("font_size", 74)
		ll.add_theme_color_override("font_color", Color("#fef08a"))
		col.add_child(ll)


func show_podium(ranked_players: Array) -> void:
	_reset_dynamic_boxes()
	_set_accent(Color("#facc15"))
	badge_label.text = "GRANDE FINAL DA TEMPORADA  •  SHOW DO BUIU"
	title_label.add_theme_font_size_override("font_size", 72)
	title_label.text = "CAMPEÃO: %s!" % str(ranked_players[0]["name"]).to_upper()
	subtitle_label.visible = false
	custom_cards_box.visible = true

	var medals := ["1º LUGAR", "2º LUGAR", "3º LUGAR"]
	for i in range(min(3, ranked_players.size())):
		var rp: Dictionary = ranked_players[i]
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(480, 185)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.12, 0.10, 0.03, 0.95) if i == 0 else Color(0.03, 0.08, 0.18, 0.95)
		st.border_color = Color("#facc15") if i == 0 else rp["color"]
		st.set_border_width_all(5 if i == 0 else 4)
		st.set_corner_radius_all(20)
		card.add_theme_stylebox_override("panel", st)
		custom_cards_box.add_child(card)

		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(col)

		var m := Label.new()
		m.text = medals[i]
		m.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		m.add_theme_font_size_override("font_size", 28)
		m.add_theme_color_override("font_color", Color("#facc15") if i == 0 else Color("#cbd5e1"))
		col.add_child(m)

		var n := Label.new()
		n.text = str(rp["name"]).to_upper()
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.add_theme_font_size_override("font_size", 46)
		n.add_theme_color_override("font_color", Color.WHITE)
		col.add_child(n)

		var val := Label.new()
		val.text = GameConfig.format_money(int(rp["balance"]))
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		val.add_theme_font_size_override("font_size", 44)
		val.add_theme_color_override("font_color", Color("#4ade80"))
		col.add_child(val)
