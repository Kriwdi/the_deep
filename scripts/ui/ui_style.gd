class_name UiStyle
## Shared look for menus and overlays.

static var _theme: Theme


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font_size = 20
	var normal := _box(Color(0.04, 0.16, 0.22, 0.85), Color(0.3, 0.75, 0.85, 0.5))
	var hover := _box(Color(0.08, 0.3, 0.38, 0.95), Color(0.5, 0.95, 1.0, 0.9))
	var pressed := _box(Color(0.02, 0.1, 0.14, 0.95), Color(0.5, 0.95, 1.0, 0.9))
	for s in [["normal", normal], ["hover", hover], ["pressed", pressed], ["focus", hover], ["disabled", normal]]:
		t.set_stylebox(s[0], "Button", s[1])
	t.set_color("font_color", "Button", Color(0.85, 0.97, 1.0))
	t.set_color("font_hover_color", "Button", Color(1, 1, 1))
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.6, 0.65))
	var edit := _box(Color(0.01, 0.06, 0.09, 0.9), Color(0.3, 0.75, 0.85, 0.5))
	t.set_stylebox("normal", "LineEdit", edit)
	t.set_stylebox("focus", "LineEdit", _box(Color(0.01, 0.06, 0.09, 0.9), Color(0.5, 0.95, 1.0, 0.9)))
	t.set_color("font_color", "LineEdit", Color(0.9, 1, 1))
	t.set_stylebox("panel", "PanelContainer", panel_box())
	_theme = t
	return t


static func panel_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.06, 0.1, 0.84)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(20)
	sb.border_color = Color(0.3, 0.8, 0.9, 0.55)
	sb.set_border_width_all(2)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 8
	return sb


static func _box(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


static func label(parent: Node, text: String, size: int, color: Color = Color(0.9, 0.97, 1.0)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l
