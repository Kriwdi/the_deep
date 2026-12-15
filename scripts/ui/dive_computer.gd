class_name DiveComputer
extends Control
## The wrist computer in the bottom-left corner: a ring gauge for oxygen,
## a large depth readout with the ascent/descent rate, and segmented bars
## for stamina, health, warmth, pressure strain and torch battery. Drawn in
## code so it scales cleanly; colours shift and pulse when a value is low.

const W := 430.0
const H := 196.0
const CYAN := Color(0.45, 0.93, 1.0)
const BARS := [
	["stamina", "bar_stamina", Color(0.55, 0.95, 0.45), false],
	["health", "bar_health", Color(1.0, 0.38, 0.38), false],
	["warmth", "bar_warmth", Color(1.0, 0.68, 0.28), false],
	["strain", "bar_strain", Color(0.78, 0.55, 1.0), true],  # high is bad
	["battery", "bar_light", Color(1.0, 0.92, 0.4), false],
]

var diver: Diver
var _shown_o2 := 100.0
var _rate := 0.0
var _last_depth := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(W, H)
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if diver == null:
		return
	_shown_o2 = lerpf(_shown_o2, diver.oxygen, 1.0 - exp(-6.0 * delta))
	var d := diver.depth()
	if delta > 0.0:
		_rate = lerpf(_rate, (d - _last_depth) / delta, 1.0 - exp(-3.0 * delta))
	_last_depth = d
	queue_redraw()


func _value(key: String) -> float:
	match key:
		"stamina": return diver.stamina
		"health": return diver.health
		"warmth": return diver.warmth
		"strain": return diver.strain
		"battery": return diver.battery
	return 0.0


func _draw() -> void:
	if diver == null:
		return
	var font := get_theme_default_font()
	var t := Time.get_ticks_msec() * 0.001
	# Housing: dark glass with a bright rim and corner brackets.
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.01, 0.05, 0.08, 0.62)
	box.set_corner_radius_all(18)
	box.set_border_width_all(2)
	box.border_color = Color(CYAN, 0.35)
	box.shadow_color = Color(0, 0, 0, 0.35)
	box.shadow_size = 8
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	for c in [Vector2(10, 10), Vector2(W - 10, 10), Vector2(10, H - 10), Vector2(W - 10, H - 10)]:
		var sx := 1.0 if c.x < W * 0.5 else -1.0
		var sy := 1.0 if c.y < H * 0.5 else -1.0
		draw_line(c, c + Vector2(16 * sx, 0), Color(CYAN, 0.8), 2.0)
		draw_line(c, c + Vector2(0, 16 * sy), Color(CYAN, 0.8), 2.0)

	# Oxygen ring.
	var oc := Vector2(98, 98)
	var r := 66.0
	var o2 := clampf(_shown_o2 / 100.0, 0.0, 1.0)
	var col := CYAN
	if diver.oxygen < 25.0:
		col = Color(1.0, 0.3, 0.25).lerp(Color(1, 0.75, 0.7), 0.5 + 0.5 * sin(t * 7.0))
	elif diver.oxygen < 45.0:
		col = Color(1.0, 0.75, 0.3)
	var a0 := PI * 0.75
	var sweep := PI * 1.5
	draw_arc(oc, r, a0, a0 + sweep, 64, Color(1, 1, 1, 0.09), 12.0, true)
	if o2 > 0.002:
		draw_arc(oc, r, a0, a0 + sweep * o2, 64, Color(col, 0.28), 20.0, true)  # glow
		draw_arc(oc, r, a0, a0 + sweep * o2, 64, col, 10.0, true)
	for k in 11:
		var a := a0 + sweep * k / 10.0
		var dir := Vector2(cos(a), sin(a))
		var inner := r - (14.0 if k % 5 == 0 else 10.0)
		draw_line(oc + dir * inner, oc + dir * (r - 7.0), Color(1, 1, 1, 0.35), 1.5)
	_text(font, oc + Vector2(0, -18), "O2", 16, Color(CYAN, 0.8))
	_text(font, oc + Vector2(0, 14), "%d%%" % roundi(_shown_o2), 34, Color(1, 1, 1))
	if diver.drowning:
		_text(font, oc + Vector2(0, 44), "!!", 18, Color(1, 0.35, 0.3))

	# Depth readout.
	var dx := 186.0
	_text_left(font, Vector2(dx, 40), Loc.t("hud_depth_label"), 14, Color(CYAN, 0.75))
	var depth_txt := "%.1f" % diver.depth()
	_text_left(font, Vector2(dx, 84), depth_txt, 44, Color(1, 1, 1))
	var dw := font.get_string_size(depth_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
	_text_left(font, Vector2(dx + dw + 6, 84), "m", 20, Color(1, 1, 1, 0.7))
	# Ascent / descent arrow.
	var ax := W - 34.0
	if absf(_rate) > 0.15:
		var down := _rate > 0.0
		var ay := 64.0
		var fast := absf(_rate) > 2.2 and not down
		var acol := Color(1.0, 0.4, 0.3) if fast else Color(CYAN, 0.9)
		var tip := Vector2(ax, ay + (14.0 if down else -14.0))
		draw_colored_polygon(PackedVector2Array([tip, Vector2(ax - 10, ay), Vector2(ax + 10, ay)]), acol)
		draw_line(Vector2(ax, ay), Vector2(ax, ay + (-12.0 if down else 12.0)), acol, 4.0)
	_text_left(font, Vector2(dx, 106), Loc.t("hud_max_short", [diver.max_depth]), 14, Color(1, 1, 1, 0.55))

	# Status bars: ten segments each.
	var by := 124.0
	for i in BARS.size():
		var b: Array = BARS[i]
		var v := clampf(_value(b[0]) / 100.0, 0.0, 1.0)
		var bad: bool = (v > 0.6) if b[3] else (v < 0.25)
		var bc: Color = b[2]
		if bad:
			bc = bc.lerp(Color(1, 1, 1), 0.35 + 0.35 * sin(t * 6.0))
		var y := by + i * 13.0
		_text_left(font, Vector2(dx, y + 5), Loc.t(b[1]), 11, Color(1, 1, 1, 0.6))
		var sx0 := dx + 92.0
		var seg_w := 13.0
		for s in 10:
			var on := v * 10.0 > s + 0.25
			var rr := Rect2(sx0 + s * (seg_w + 2.0), y - 4.0, seg_w, 8.0)
			draw_rect(rr, Color(bc, 0.95) if on else Color(1, 1, 1, 0.08))


func _text(font: Font, centre: Vector2, s: String, fs: int, c: Color) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string_outline(font, centre + Vector2(-w * 0.5, fs * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.6))
	draw_string(font, centre + Vector2(-w * 0.5, fs * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)


func _text_left(font: Font, at: Vector2, s: String, fs: int, c: Color) -> void:
	draw_string_outline(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.6))
	draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
