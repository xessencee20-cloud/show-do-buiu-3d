class_name TelaHistorico
extends Control
## Tela "Histórico": ranking geral, títulos com recordes e as últimas partidas.

var hist: Historico
var aba := "ranking"
var _abas: HBoxContainer
var _corpo: VBoxContainer
var _apagar: Button
var _certeza := false


func _init(h: Historico) -> void:
	hist = h


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var fundo := ColorRect.new()
	fundo.color = Color(0.01, 0.015, 0.05, 0.80)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fundo)
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centro)
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(1060, 700)
	p.add_theme_stylebox_override("panel", UiKit.box(Color(0.030, 0.045, 0.105, 0.97), 18, UiKit.LINE, 1, Vector2(30, 24)))
	centro.add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	p.add_child(col)

	var topo := HBoxContainer.new()
	col.add_child(topo)
	var tt := UiKit.label(topo, "Histórico", 32, UiKit.TEXT, 900, true)
	tt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_abas = HBoxContainer.new()
	_abas.add_theme_constant_override("separation", 8)
	topo.add_child(_abas)

	var rolar := ScrollContainer.new()
	rolar.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rolar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(rolar)
	_corpo = VBoxContainer.new()
	_corpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_corpo.add_theme_constant_override("separation", 8)
	rolar.add_child(_corpo)

	var pe := HBoxContainer.new()
	col.add_child(pe)
	_apagar = Button.new()
	_apagar.pressed.connect(func():
		if _certeza:
			hist.apagar()
		_certeza = not _certeza
		_montar())
	pe.add_child(_apagar)
	var vao := Control.new()
	vao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pe.add_child(vao)
	var volta := Button.new()
	volta.text = "Voltar (Esc)"
	volta.pressed.connect(queue_free)
	pe.add_child(volta)
	_montar()


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		queue_free()


func abrir_aba(qual: String) -> void:
	aba = qual
	_certeza = false
	_montar()


func _montar() -> void:
	for c in _abas.get_children() + _corpo.get_children():
		c.queue_free()
	for par in [["ranking", "Ranking"], ["titulos", "Títulos e recordes"], ["partidas", "Partidas"]]:
		var b := Button.new()
		b.text = par[1]
		var liga: bool = aba == par[0]
		for s in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(s, UiKit.box(UiKit.GOLD if liga else Color(1, 1, 1, 0.06 if s == "normal" else 0.14), 10, UiKit.LINE, 0 if liga else 1, Vector2(16, 9)))
		for s in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(s, UiKit.INK if liga else UiKit.TEXT)
		b.pressed.connect(abrir_aba.bind(par[0]))
		_abas.add_child(b)
	var vazio: bool = (hist.dados["partidas"] as Array).is_empty()
	_apagar.visible = not vazio
	_apagar.text = "Apagar tudo mesmo? Clique de novo para confirmar" if _certeza else "Apagar histórico"
	if vazio:
		var esp := Control.new()
		esp.custom_minimum_size.y = 170
		_corpo.add_child(esp)
		_meio(UiKit.label(_corpo, "Nenhuma partida terminada ainda", 24, UiKit.TEXT, 800))
		_meio(UiKit.label(_corpo, "Jogue até o pódio e o resultado aparece aqui.", 16, UiKit.MUTED, 500))
		return
	match aba:
		"ranking":
			_ranking()
		"titulos":
			_titulos()
		"partidas":
			_partidas()


func _meio(l: Label) -> void:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _linha(destaque: bool = false) -> HBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.box(Color(1.0, 0.78, 0.24, 0.14) if destaque else Color(1, 1, 1, 0.04), 12, UiKit.GOLD if destaque else Color.TRANSPARENT, 1 if destaque else 0, Vector2(14, 8)))
	_corpo.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	return h


func _foto(h: HBoxContainer, boneco: String, lado: float = 48.0) -> void:
	h.add_child(UiKit.portrait(GameConfig.get_portrait_for_avatar(boneco), Vector2(lado, lado), 10, UiKit.LINE, 1))


func _nome(h: HBoxContainer, nome: String, sub: String) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	UiKit.label(v, nome, 18, UiKit.TEXT, 700).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if not sub.is_empty():
		var s := UiKit.label(v, sub, 13, UiKit.MUTED, 500)
		s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _coluna(h: HBoxContainer, valor: String, rotulo: String, larg: float, cor: Color = UiKit.TEXT) -> void:
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = larg
	v.add_theme_constant_override("separation", -2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	for par in [[valor, 17, cor, 800], [rotulo, 12, UiKit.MUTED, 500]]:
		UiKit.label(v, par[0], par[1], par[2], par[3]).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _ranking() -> void:
	var por_nome := {}
	for t in hist.titulos():
		if not (t["dono"] as Dictionary).is_empty():
			var k := Historico.chave(t["dono"]["nome"])
			por_nome[k] = (por_nome.get(k, []) as Array) + [t["nome"]]
	var l := hist.ranking()
	for i in range(l.size()):
		var t: Dictionary = l[i]
		var h := _linha(i == 0)
		var pos := UiKit.label(h, str(i + 1), 24, UiKit.GOLD if i == 0 else UiKit.MUTED, 900, true)
		pos.custom_minimum_size.x = 28
		_foto(h, str(t["boneco"]))
		_nome(h, str(t["nome"]), "  •  ".join(por_nome.get(Historico.chave(t["nome"]), [])))
		var ap := Historico.aproveitamento(t)
		_coluna(h, str(int(t["vitorias"])), "vitórias", 74, UiKit.GOLD)
		_coluna(h, str(int(t["partidas"])), "partidas", 74)
		_coluna(h, "%d%%" % ap if ap > 0 else "–", "de acerto", 78)
		_coluna(h, GameConfig.format_money(int(t.get("melhor", 0))), "melhor noite", 128)
		_coluna(h, GameConfig.format_money(int(t.get("total", 0))), "no total", 138)


func _titulos() -> void:
	var rec := hist.recordes()
	if not rec.is_empty():
		UiKit.label(_corpo, "Recordes", 15, UiKit.GOLD, 700)
		var g := HBoxContainer.new()
		g.add_theme_constant_override("separation", 8)
		_corpo.add_child(g)
		for c in ["melhor", "sequencia", "total"]:
			if not rec.has(c):
				continue
			var p := PanelContainer.new()
			p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			p.add_theme_stylebox_override("panel", UiKit.box(Color(1.0, 0.78, 0.24, 0.10), 12, Color(1.0, 0.78, 0.24, 0.45), 1, Vector2(16, 12)))
			g.add_child(p)
			var v := VBoxContainer.new()
			v.add_theme_constant_override("separation", 0)
			p.add_child(v)
			UiKit.label(v, rec[c]["titulo"], 13, UiKit.MUTED, 600)
			UiKit.label(v, "%d seguidas" % rec[c]["valor"] if c == "sequencia" else GameConfig.format_money(rec[c]["valor"]), 23, UiKit.GOLD, 900)
			UiKit.label(v, rec[c]["nome"], 15, UiKit.TEXT, 700)
	UiKit.label(_corpo, "Títulos", 15, UiKit.GOLD, 700)
	for t in hist.titulos():
		var dono: Dictionary = t["dono"]
		var h := _linha()
		_nome(h, t["nome"], t["sobre"])
		if dono.is_empty():
			_coluna(h, "Vago", "ninguém ainda", 200, UiKit.MUTED)
		else:
			_coluna(h, str(dono["nome"]), t["detalhe"], 260, UiKit.RED if t["ruim"] else UiKit.GREEN)
			_foto(h, str(dono["boneco"]), 42.0)


func _partidas() -> void:
	for m in hist.dados["partidas"]:
		var js: Array = m["jogadores"]
		var q := str(m["quando"]) # aaaa-mm-dd hh:mm
		var data := "%s/%s/%s às %s" % [q.substr(8, 2), q.substr(5, 2), q.substr(0, 4), q.substr(11, 5)] if q.length() >= 16 else q
		var h := _linha()
		_foto(h, str(js[0]["boneco"]))
		var resto: Array[String] = []
		for n in js.slice(1):
			resto.append("%s %s" % [n["nome"], GameConfig.format_money(int(n["premio"]))])
		_nome(h, "%s venceu" % js[0]["nome"] if int(js[0]["premio"]) > 0 else "Ninguém levou nada", "  •  ".join(resto))
		_coluna(h, GameConfig.format_money(int(js[0]["premio"])), "prêmio", 130, UiKit.GOLD)
		_coluna(h, str(Historico.MODOS.get(m["modo"], "Partida")), data, 190)
