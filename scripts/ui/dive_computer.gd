class_name DiveComputer
extends Control
## The wrist computer in the bottom-left corner, kept to what a diver reads at
## a glance and without words:
## - three rings: oxygen (outer, with the % in the middle), health and
##   stamina inside it, each marked by a small glyph where it starts;
## - the depth, large, with a rate arrow;
## - small icon gauges that only show up when they matter: cold, pressure
##   strain, the torch battery (while the torch is on or running low).
## Drawn in code so it scales cleanly; colours shift and pulse when low.

const W := 330.0
const H := 150.0
const CYAN := Color(0.45, 0.93, 1.0)
const RED := Color(1.0, 0.36, 0.36)
const GREEN := Color(0.55, 0.95, 0.5)
const A0 := PI * 0.75          # rings open at the bottom
const SWEEP := PI * 1.5
## [key, colour, shown when (value check), high is bad]
const CHIPS := [
	["warmth", Color(1.0, 0.68, 0.28), false],
	["strain", Color(0.78, 0.55, 1.0), true],
	["battery", Color(1.0, 0.92, 0.4), false],
	["load", Color(0.85, 0.75, 0.6), true],
]

var diver: Diver
var _shown := {"o2": 100.0, "health": 100.0, "stamina": 100.0}
var _rate := 0.0
var _last_depth := 0.0
var _chip_a := {"warmth": 0.0, "strain": 0.0, "battery": 0.0, "load": 0.0}


func _ready() -> void:
	custom_minimum_size = Vector2(W, H)
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if diver == null:
		return
	var k := 1.0 - exp(-6.0 * delta)
	_shown.o2 = lerpf(_shown.o2, diver.oxygen, k)
	_shown.health = lerpf(_shown.health, diver.health, k)
	_shown.stamina = lerpf(_shown.stamina, diver.stamina, k)
	var d := diver.depth()
	if delta > 0.0:
		_rate = lerpf(_rate, (d - _last_depth) / delta, 1.0 - exp(-3.0 * delta))
	_last_depth = d
	for key: String in _chip_a:
		_chip_a[key] = move_toward(_chip_a[key], 1.0 if chip_shown(key) else 0.0, delta * 3.0)
	queue_redraw()


## Whether a small gauge is worth showing right now.
func chip_shown(key: String) -> bool:
	if diver == null or diver.dead:
		return false
	match key:
		"warmth": return diver.warmth < 75.0
		"strain": return diver.strain > 12.0
		"battery": return (diver.flashlight_on and diver.battery < 100.0) or diver.battery < 30.0
		"load": return diver.load_weight() > Diver.LOAD_FULL * 0.35
	return false


func _value(key: String) -> float:
	match key:
		"warmth": return diver.warmth
		"strain": return diver.strain
		"battery": return diver.battery
		"load": return diver.load_weight() / Diver.LOAD_FULL * 100.0
	return 0.0


func _draw() -> void:
	if diver == null:
		return
	var font := get_theme_default_font()
	var t := Time.get_ticks_msec() * 0.001
	# A dark glass dial and a slim strip that ends where its readouts end.
	var oc := Vector2(72, 76)
	var depth_txt := "%.1f" % diver.depth()
	var dw := font.get_string_size(depth_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	var chips_w := 0.0
	for key: String in _chip_a:
		chips_w += 62.0 * float(_chip_a[key])
	var strip_end := maxf(152.0 + dw + 48.0, 152.0 + chips_w + 6.0)
	var strip := StyleBoxFlat.new()
	strip.bg_color = Color(0, 0.03, 0.05, 0.4)
	strip.set_corner_radius_all(30)
	strip.border_color = Color(CYAN, 0.12)
	strip.set_border_width_all(1)
	draw_style_box(strip, Rect2(Vector2(oc.x, 40), Vector2(strip_end - oc.x, 76 if chips_w < 1.0 else 80)))
	draw_circle(oc, 70.0, Color(0, 0.03, 0.05, 0.5))
	draw_arc(oc, 70.5, 0, TAU, 64, Color(CYAN, 0.15), 1.0, true)

	# Oxygen: the outer ring.
	var o2 := clampf(_shown.o2 / 100.0, 0.0, 1.0)
	var col := CYAN
	if diver.oxygen < 25.0:
		col = Color(1.0, 0.3, 0.25).lerp(Color(1, 0.75, 0.7), 0.5 + 0.5 * sin(t * 7.0))
	elif diver.oxygen < 45.0:
		col = Color(1.0, 0.75, 0.3)
	_ring(oc, 60.0, o2, col, 9.0)
	for k in 11:
		var a := A0 + SWEEP * k / 10.0
		var dir := Vector2(cos(a), sin(a))
		draw_line(oc + dir * 67.0, oc + dir * (70.0 if k % 5 == 0 else 68.5), Color(1, 1, 1, 0.4), 1.5)
	# Health and stamina: thinner rings inside.
	var hp := clampf(_shown.health / 100.0, 0.0, 1.0)
	var hc := RED.lerp(Color(1, 1, 1), 0.35 + 0.35 * sin(t * 6.0)) if diver.health < 25.0 else RED
	_ring(oc, 48.0, hp, hc, 5.0)
	var st := clampf(_shown.stamina / 100.0, 0.0, 1.0)
	var sc := Color(1.0, 0.75, 0.3) if diver.exhausted else GREEN
	_ring(oc, 39.0, st, sc, 5.0)
	# Glyphs where the inner rings start (bottom left of the dial).
	var g := oc + Vector2(cos(A0), sin(A0)) * 48.0 + Vector2(-11, 2)
	_glyph_cross(g, 4.0, Color(RED, 0.9))
	var g2 := oc + Vector2(cos(A0), sin(A0)) * 39.0 + Vector2(-3, 12)
	_glyph_bolt(g2, 5.0, Color(GREEN, 0.9))
	_text(font, oc + Vector2(0, -2), "%d" % roundi(_shown.o2), 30, Color(1, 1, 1))
	_text(font, oc + Vector2(0, 22), "O₂", 12, Color(CYAN, 0.85))
	if diver.drowning:
		_text(font, oc + Vector2(0, -28), "!", 20, Color(1, 0.35, 0.3, 0.6 + 0.4 * sin(t * 9.0)))

	# Depth: one big number.
	var dx := 152.0
	_text_left(font, Vector2(dx, 78), depth_txt, 40, Color(1, 1, 1))
	_text_left(font, Vector2(dx + dw + 5, 78), "m", 18, Color(1, 1, 1, 0.6))
	if absf(_rate) > 0.15:
		var down := _rate > 0.0
		var ax := dx + dw + 32.0
		var ay := 62.0
		var fast := absf(_rate) > 2.2 and not down
		var acol := Color(1.0, 0.4, 0.3) if fast else Color(CYAN, 0.85)
		var tip := Vector2(ax, ay + (10.0 if down else -10.0))
		draw_colored_polygon(PackedVector2Array([tip, Vector2(ax - 7, ay), Vector2(ax + 7, ay)]), acol)
		draw_line(Vector2(ax, ay), Vector2(ax, ay + (-9.0 if down else 9.0)), acol, 3.0)

	# Icon gauges, only while they matter.
	var cx := dx
	for c: Array in CHIPS:
		var key: String = c[0]
		var a: float = _chip_a[key]
		if a <= 0.01:
			continue
		var v := clampf(_value(key) / 100.0, 0.0, 1.0)
		var bad: bool = (v > 0.6) if c[2] else (v < 0.25)
		var cc: Color = c[1]
		if bad:
			cc = cc.lerp(Color(1, 1, 1), 0.35 + 0.35 * sin(t * 6.0))
		cc.a *= a
		var at := Vector2(cx, 100)
		match key:
			"warmth": _glyph_thermo(at, cc)
			"strain": _glyph_pressure(at, cc)
			"battery": _glyph_torch(at, cc)
			"load": _glyph_weight(at, cc)
		var bw := 38.0
		draw_rect(Rect2(at + Vector2(14, -2.5), Vector2(bw, 5)), Color(1, 1, 1, 0.12 * a))
		draw_rect(Rect2(at + Vector2(14, -2.5), Vector2(bw * v, 5)), cc)
		cx += 62.0 * a


func _ring(c: Vector2, r: float, v: float, col: Color, w: float) -> void:
	draw_arc(c, r, A0, A0 + SWEEP, 64, Color(1, 1, 1, 0.08), w, true)
	if v > 0.002:
		draw_arc(c, r, A0, A0 + SWEEP * v, 64, Color(col, 0.22), w * 2.0, true)
		draw_arc(c, r, A0, A0 + SWEEP * v, 64, col, w, true)


func _glyph_cross(c: Vector2, s: float, col: Color) -> void:
	draw_rect(Rect2(c + Vector2(-s, -s * 0.35), Vector2(s * 2, s * 0.7)), col)
	draw_rect(Rect2(c + Vector2(-s * 0.35, -s), Vector2(s * 0.7, s * 2)), col)


func _glyph_bolt(c: Vector2, s: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(0.3, -1.2) * s, c + Vector2(-0.6, 0.15) * s, c + Vector2(0.0, 0.15) * s,
		c + Vector2(-0.3, 1.2) * s, c + Vector2(0.6, -0.15) * s, c + Vector2(0.0, -0.15) * s]), col)


func _glyph_thermo(c: Vector2, col: Color) -> void:
	draw_circle(c + Vector2(0, 3), 3.6, col)
	draw_rect(Rect2(c + Vector2(-1.6, -8), Vector2(3.2, 10)), col)


func _glyph_pressure(c: Vector2, col: Color) -> void:
	draw_arc(c, 6.5, PI * 0.8, PI * 2.2, 16, col, 2.0, true)
	draw_line(c, c + Vector2(4.5, -3.5), col, 2.0, true)
	draw_circle(c, 1.6, col)


## A kettlebell: how heavy the diver's load is.
func _glyph_weight(c: Vector2, col: Color) -> void:
	draw_arc(c + Vector2(0, -3.5), 3.2, PI, TAU, 10, col, 2.0, true)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-5.5, -2), c + Vector2(5.5, -2), c + Vector2(6.5, 6), c + Vector2(-6.5, 6)]), col)


func _glyph_torch(c: Vector2, col: Color) -> void:
	draw_rect(Rect2(c + Vector2(-7, -2), Vector2(7, 4)), col)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -3.5), c + Vector2(4, -5), c + Vector2(4, 5), c + Vector2(0, 3.5)]), col)


func _text(font: Font, centre: Vector2, s: String, fs: int, c: Color) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string_outline(font, centre + Vector2(-w * 0.5, fs * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.55))
	draw_string(font, centre + Vector2(-w * 0.5, fs * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)


func _text_left(font: Font, at: Vector2, s: String, fs: int, c: Color) -> void:
	draw_string_outline(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.55))
	draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
