class_name InfoStrip
extends Control
## Top-left status without sentences: hatch power as cell pips (and a +N for
## the cells in the bag), coins, and the time of day while the sun matters;
## below it one compact row per teammate (colour, name, air and health bars,
## depth, a pulsing mark when they need help). The lobby keeps its short lines.

const CYAN := Color(0.45, 0.93, 1.0)
const GOLD := Color(1.0, 0.82, 0.35)
const ROW := 22.0

var hud: Node
var lines: Array[String] = []   # lobby text, drawn small instead of the icons


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if hud == null or hud.diver == null:
		return
	var dive: Dive = hud.dive
	var me: Diver = hud.diver
	var font := get_theme_default_font()
	var t := Time.get_ticks_msec() * 0.001
	var y := 6.0
	if dive.lobby:
		for l in lines:
			_pill(Rect2(0, y - 2, font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 20, 22))
			_txt(font, Vector2(10, y + 14), l, 14, Color(1, 1, 1, 0.85))
			y += 26.0
		return
	# Cells, coins, clock in one pill.
	var x := 12.0
	var w := 0.0
	var need := Zone.CELLS_NEEDED
	var carried := me.item_count("cell")
	var clock: bool = hud.atmosphere != null and hud.atmosphere.use_day_cycle
	w = 26.0 + need * 14.0 + (26.0 if carried > 0 else 0.0) + 74.0 + (86.0 if clock else 0.0)
	_pill(Rect2(0, y - 4, w, 30))
	var done := dive.cells_in >= need
	_glyph_cell(Vector2(x + 4, y + 11), GOLD if done else CYAN)
	x += 20.0
	for i in need:
		var on := i < dive.cells_in
		var c := Vector2(x + i * 14.0 + 5, y + 11)
		if on:
			draw_circle(c, 4.6, GOLD if done else CYAN)
		else:
			draw_arc(c, 4.2, 0, TAU, 16, Color(1, 1, 1, 0.4), 1.5, true)
	x += need * 14.0 + 4.0
	if carried > 0:
		_txt(font, Vector2(x, y + 16), "+%d" % carried, 14, Color(CYAN, 0.85))
		x += 26.0
	x += 8.0
	draw_circle(Vector2(x + 6, y + 11), 6.5, GOLD)
	draw_circle(Vector2(x + 6, y + 11), 3.6, GOLD.darkened(0.35))
	_txt(font, Vector2(x + 17, y + 17), str(me.money), 16, Color(1, 1, 1, 0.92))
	x += 66.0
	if clock:
		var day: float = hud.atmosphere.day_factor
		var cc := Color(1.0, 0.85, 0.45) if day > 0.3 else Color(0.7, 0.8, 1.0)
		draw_arc(Vector2(x + 6, y + 11), 6.0, 0, TAU, 16, cc, 1.6, true)
		draw_line(Vector2(x + 6, y + 11), Vector2(x + 6, y + 7), cc, 1.6)
		draw_line(Vector2(x + 6, y + 11), Vector2(x + 9, y + 12), cc, 1.6)
		_txt(font, Vector2(x + 17, y + 17), hud.atmosphere.clock_text(), 15, Color(1, 1, 1, 0.8))
	y += 38.0
	# Teammates.
	var mates: Array = []
	for d in dive.divers():
		if d != me:
			mates.append(d)
	if mates.is_empty():
		return
	_pill(Rect2(0, y - 4, 262, mates.size() * ROW + 8))
	if me.buddy and not me.dead:
		# Buddy link: two linked rings at the pill's corner.
		draw_arc(Vector2(250, y - 4), 4.0, 0, TAU, 12, Color(CYAN, 0.9), 1.6, true)
		draw_arc(Vector2(256, y - 4), 4.0, 0, TAU, 12, Color(CYAN, 0.9), 1.6, true)
	for d: Diver in mates:
		var cy := y + ROW * 0.5
		draw_circle(Vector2(12, cy), 5.0, d.suit_color if not d.dead else Color(0.5, 0.5, 0.5))
		var name_col := Color(1, 1, 1, 0.9) if not d.dead else Color(1, 1, 1, 0.4)
		var nm := d.display_name.substr(0, 12)
		_txt(font, Vector2(24, cy + 5), nm, 13, name_col)
		if d.dead:
			draw_line(Vector2(136, cy - 4), Vector2(144, cy + 4), Color(1, 0.4, 0.35), 2.0)
			draw_line(Vector2(144, cy - 4), Vector2(136, cy + 4), Color(1, 0.4, 0.35), 2.0)
		else:
			_bar(Vector2(134, cy - 5), clampf(d.oxygen / 100.0, 0, 1), CYAN)
			_bar(Vector2(134, cy + 2), clampf(d.health / 100.0, 0, 1), Color(1.0, 0.38, 0.38))
			_txt(font, Vector2(196, cy + 5), "%d m" % roundi(d.depth()), 12, Color(1, 1, 1, 0.6))
			if d.distress() != "":
				var a := 0.5 + 0.5 * sin(t * 8.0)
				draw_circle(Vector2(246, cy), 7.0, Color(1, 0.3, 0.25, 0.4 + 0.5 * a))
				_txt(font, Vector2(243.5, cy + 5), "!", 13, Color(1, 1, 1))
		y += ROW


func _bar(at: Vector2, v: float, c: Color) -> void:
	draw_rect(Rect2(at, Vector2(54, 4)), Color(1, 1, 1, 0.12))
	draw_rect(Rect2(at, Vector2(54 * v, 4)), c)


func _pill(r: Rect2) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0.03, 0.05, 0.42)
	sb.set_corner_radius_all(12)
	draw_style_box(sb, r)


func _glyph_cell(c: Vector2, col: Color) -> void:
	draw_rect(Rect2(c + Vector2(-4, -7), Vector2(8, 14)), col, false, 1.6)
	draw_rect(Rect2(c + Vector2(-2, -9), Vector2(4, 2)), col)
	draw_colored_polygon(PackedVector2Array([c + Vector2(1, -5), c + Vector2(-2, 1), c + Vector2(0, 1), c + Vector2(-1, 5), c + Vector2(2, -1), c + Vector2(0, -1)]), col)


func _txt(font: Font, at: Vector2, s: String, fs: int, c: Color) -> void:
	draw_string_outline(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.5))
	draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
