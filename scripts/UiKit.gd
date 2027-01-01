class_name UiKit
extends RefCounted

## Identidade visual da interface: uma fonte, uma paleta e poucos componentes, usados em todas as telas.

const GOLD := Color("#ffc83d")
const BLUE := Color("#3d7bff")
const GREEN := Color("#2bd67b")
const RED := Color("#ff4d5e")
const TEXT := Color("#f3f6ff")
const MUTED := Color("#9aa7cc")
const PANEL := Color(0.030, 0.045, 0.105, 0.90)
const LINE := Color(0.55, 0.66, 1.0, 0.14)
const INK := Color("#0a1024")

static var _fonts: Dictionary = {}


static func font(weight: int = 500, italic: bool = false) -> Font:
	var key := "%d%s" % [weight, italic]
	if not _fonts.has(key):
		var f := FontVariation.new()
		f.base_font = load("res://assets/fonts/Montserrat-Italic.ttf" if italic else "res://assets/fonts/Montserrat.ttf")
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		_fonts[key] = f
	return _fonts[key]


static func box(bg: Color, radius: int = 14, border: Color = LINE, bw: int = 1, pad: Vector2 = Vector2(16, 12)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y
	s.anti_aliasing_size = 1.0
	return s


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = font(500)
	t.default_font_size = 15
	t.set_color("font_color", "Label", TEXT)
	for kind in ["Button", "OptionButton"]:
		t.set_stylebox("normal", kind, box(Color(1, 1, 1, 0.06), 10, LINE, 1, Vector2(14, 9)))
		t.set_stylebox("hover", kind, box(Color(1, 1, 1, 0.12), 10, Color(1, 1, 1, 0.25), 1, Vector2(14, 9)))
		t.set_stylebox("pressed", kind, box(Color(1, 1, 1, 0.16), 10, GOLD, 1, Vector2(14, 9)))
		t.set_stylebox("focus", kind, StyleBoxEmpty.new())
		t.set_font("font", kind, font(600))
	t.set_stylebox("normal", "LineEdit", box(Color(0, 0, 0, 0.35), 9, LINE, 1, Vector2(12, 7)))
	t.set_stylebox("focus", "LineEdit", box(Color(0, 0, 0, 0.0), 9, GOLD, 1, Vector2(12, 7)))
	t.set_stylebox("focus", "CheckBox", StyleBoxEmpty.new())
	t.set_stylebox("panel", "PopupMenu", box(Color("#0e1634"), 10, LINE, 1, Vector2(10, 8)))
	t.set_stylebox("hover", "PopupMenu", box(Color(1, 1, 1, 0.10), 7, LINE, 0, Vector2(8, 4)))
	t.set_stylebox("panel", "TooltipPanel", box(Color("#0e1634"), 8, LINE, 1, Vector2(10, 6)))
	var grab := box(Color(1, 1, 1, 0.22), 4, LINE, 0, Vector2(3, 3))
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", grab)
	t.set_stylebox("grabber_pressed", "VScrollBar", grab)
	t.set_stylebox("scroll", "VScrollBar", box(Color(0, 0, 0, 0.0), 4, LINE, 0, Vector2(3, 3)))
	return t


static func label(parent: Node, text: String, size: int = 15, color: Color = TEXT, weight: int = 500, italic: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(weight, italic))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if parent != null:
		parent.add_child(l)
	return l


## Retrato recortado em cantos redondos
static func portrait(tex: Texture2D, size: Vector2, radius: int, border: Color = Color.TRANSPARENT, bw: int = 2) -> Control:
	var wrap := Control.new()
	wrap.custom_minimum_size = size
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var clip := Panel.new()
	clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_theme_stylebox_override("panel", box(Color.WHITE, radius, Color.TRANSPARENT, 0, Vector2.ZERO))
	wrap.add_child(clip)
	var t := TextureRect.new()
	t.name = "Foto"
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(t)
	var ring := Panel.new()
	ring.name = "Aro"
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.add_theme_stylebox_override("panel", box(Color.TRANSPARENT, radius, border, bw, Vector2.ZERO))
	wrap.add_child(ring)
	return wrap


static func gradient(from: Color, to: Color, horizontal: bool = true) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, from)
	g.set_color(1, to)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2.ZERO
	gt.fill_to = Vector2(1, 0) if horizontal else Vector2(0, 1)
	gt.width = 256 if horizontal else 8
	gt.height = 8 if horizontal else 256
	var t := TextureRect.new()
	t.texture = gt
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## Item grande do menu principal: título + descrição, com barra lateral que acende
static func menu_item(title: String, desc: String, primary: bool = false) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(430, 66 if not desc.is_empty() else 46)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var n := box(GOLD if primary else Color(0.045, 0.065, 0.15, 0.94), 12, LINE, 0 if primary else 1, Vector2(20, 8))
	var h := box(GOLD.lightened(0.25) if primary else Color(0.10, 0.15, 0.34, 0.92), 12, Color(1, 0.78, 0.24, 0.8), 0 if primary else 1, Vector2(20, 8))
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 22
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	label(col, title, 19 if not desc.is_empty() else 16, INK if primary else TEXT, 800 if primary else 700)
	if not desc.is_empty():
		label(col, desc, 13, Color(0.10, 0.10, 0.20, 0.85) if primary else MUTED, 500)
	return b


static func answer_style(btn: Button, state: String) -> void:
	# state: normal | escolhida | certa | errada | fora
	var bg := Color(0.055, 0.085, 0.215, 0.96)
	var brd := Color(0.45, 0.60, 1.0, 0.35)
	var fg := TEXT
	match state:
		"escolhida":
			bg = Color("#ffb52e")
			brd = Color("#ffe3a0")
			fg = INK
		"certa":
			bg = Color("#18a860")
			brd = Color("#8cf5bd")
		"errada":
			bg = Color("#c42a40")
			brd = Color("#ff9aa6")
		"fora":
			bg = Color(0.03, 0.045, 0.10, 0.55)
			brd = Color(1, 1, 1, 0.06)
			fg = Color(1, 1, 1, 0.22)
	var pad := Vector2(74, 10)
	var n := box(bg, 14, brd, 2, pad)
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("disabled", n)
	var h := box(bg.lightened(0.10) if state == "normal" else bg, 14, GOLD if state == "normal" else brd, 2, pad)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", h)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color"]:
		btn.add_theme_color_override(c, fg)
