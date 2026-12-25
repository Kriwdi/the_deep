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
	match Options.hud_style():
		"strata": _draw_strata()
		"vials": _draw_vials()
		"gauges": _draw_gauges()
		"pips": _draw_pips()
		"halo": _draw_halo()
		_: _draw_dial()


## "Wrist Dial": the original rings.
func _draw_dial() -> void:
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
	_draw_chips(Vector2(dx, 100), 62.0)


## The small icon gauges (cold, strain, battery, load), laid out from `at`
## along x, each only while it matters.
func _draw_chips(at0: Vector2, step: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	var cx := at0.x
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
		var at := Vector2(cx, at0.y)
		match key:
			"warmth": _glyph_thermo(at, cc)
			"strain": _glyph_pressure(at, cc)
			"battery": _glyph_torch(at, cc)
			"load": _glyph_weight(at, cc)
		var bw := 38.0
		draw_rect(Rect2(at + Vector2(14, -2.5), Vector2(bw, 5)), Color(1, 1, 1, 0.12 * a))
		draw_rect(Rect2(at + Vector2(14, -2.5), Vector2(bw * v, 5)), cc)
		cx += step * a


# ---------------------------------------------------------------- shared

func _o2_col(t: float) -> Color:
	if diver.oxygen < 25.0:
		return Color(1.0, 0.3, 0.25).lerp(Color(1, 0.75, 0.7), 0.5 + 0.5 * sin(t * 7.0))
	if diver.oxygen < 45.0:
		return Color(1.0, 0.75, 0.3)
	return CYAN


func _hp_col(t: float) -> Color:
	return RED.lerp(Color(1, 1, 1), 0.35 + 0.35 * sin(t * 6.0)) if diver.health < 25.0 else RED


func _st_col() -> Color:
	return Color(1.0, 0.75, 0.3) if diver.exhausted else GREEN


## How much of the stamina bar the load takes away (shown, not simulated).
func _load_frac() -> float:
	return clampf(diver.load_weight() / Diver.LOAD_FULL, 0.0, 1.0) * 0.35


func _depth_arrow(at: Vector2, s: float) -> void:
	if absf(_rate) <= 0.15:
		return
	var down := _rate > 0.0
	var fast := absf(_rate) > 2.2 and not down
	var acol := Color(1.0, 0.4, 0.3) if fast else Color(CYAN, 0.85)
	var tip := at + Vector2(0, (1.0 if down else -1.0) * s)
	draw_colored_polygon(PackedVector2Array([tip, at + Vector2(-s * 0.7, 0), at + Vector2(s * 0.7, 0)]), acol)
	draw_line(at, at + Vector2(0, (-0.9 if down else 0.9) * s), acol, 3.0)


func _panel(r: Rect2, radius: int = 10, alpha: float = 0.42) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0.03, 0.05, alpha)
	sb.set_corner_radius_all(radius)
	sb.border_color = Color(CYAN, 0.12)
	sb.set_border_width_all(1)
	draw_style_box(sb, r)


# ---------------------------------------------------------------- strata

## "Strata": long segmented bars stacked like rock layers, the stamina bar
## widest and striped; what the load takes off it shows as a hatched block
## at its end.
func _draw_strata() -> void:
	var font := get_theme_default_font()
	var t := Time.get_ticks_msec() * 0.001
	var x0 := 34.0
	var bw := 250.0
	_panel(Rect2(Vector2(4, 14), Vector2(292, 104)), 8, 0.36)
	# Depth along the top.
	var depth_txt := "%.1f" % diver.depth()
	_text_left(font, Vector2(x0, 38), depth_txt, 24, Color(1, 1, 1))
	var dw := font.get_string_size(depth_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	_text_left(font, Vector2(x0 + dw + 4, 38), "m", 14, Color(1, 1, 1, 0.6))
	_depth_arrow(Vector2(x0 + dw + 26, 30), 7.0)
	# Oxygen and health: 20 segments each.
	var rows := [[_shown.o2, _o2_col(t), "o2", 52.0], [_shown.health, _hp_col(t), "hp", 68.0]]
	for row: Array in rows:
		var v := clampf(float(row[0]) / 100.0, 0.0, 1.0)
		var y: float = row[3]
		var n := 20
		var seg := bw / n
		for i in n:
			var f := clampf(v * n - i, 0.0, 1.0)
			var r := Rect2(Vector2(x0 + i * seg, y - 4), Vector2(seg - 2.0, 8))
			draw_rect(r, Color(1, 1, 1, 0.1))
			if f > 0.0:
				draw_rect(Rect2(r.position, Vector2(r.size.x * f, r.size.y)), row[1])
		if row[2] == "o2":
			_text(font, Vector2(18, y), "O₂", 12, Color(CYAN, 0.9))
		else:
			_glyph_cross(Vector2(18, y), 4.0, Color(RED, 0.9))
	# Stamina: one thick striped bar.
	var sy := 90.0
	var sh := 16.0
	var st := clampf(_shown.stamina / 100.0, 0.0, 1.0)
	var lf := _load_frac()
	var usable := bw * (1.0 - lf)
	draw_rect(Rect2(Vector2(x0, sy - sh * 0.5), Vector2(bw, sh)), Color(1, 1, 1, 0.08))
	var fill := usable * st
	var sc := _st_col()
	draw_rect(Rect2(Vector2(x0, sy - sh * 0.5), Vector2(fill, sh)), sc)
	# Diagonal stripes over the fill.
	var k := 0.0
	while k < fill + sh:
		var a := Vector2(x0 + k, sy + sh * 0.5)
		var b := Vector2(x0 + k + sh, sy - sh * 0.5)
		if a.x < x0 + fill:
			b.x = minf(b.x, x0 + fill)
			draw_line(Vector2(maxf(a.x, x0), a.y - maxf(0.0, x0 - a.x)), b, Color(1, 1, 1, 0.18), 3.0)
		k += 9.0
	# The load's share: hatched dark block at the end.
	if lf > 0.01:
		var lx := x0 + usable
		draw_rect(Rect2(Vector2(lx, sy - sh * 0.5), Vector2(bw - usable, sh)), Color(0.55, 0.42, 0.3, 0.55))
		var j := 0.0
		while j < bw - usable:
			draw_line(Vector2(lx + j, sy + sh * 0.5), Vector2(minf(lx + j + 6.0, x0 + bw), sy - sh * 0.5), Color(0, 0, 0, 0.35), 2.0)
			j += 6.0
	_glyph_bolt(Vector2(18, sy), 5.0, Color(GREEN, 0.9))
	if diver.drowning:
		_text(font, Vector2(x0 + bw - 8, 36), "!", 20, Color(1, 0.35, 0.3, 0.6 + 0.4 * sin(t * 9.0)))
	_draw_chips(Vector2(x0, 134), 64.0)


# ---------------------------------------------------------------- vials

## "Tide Vials": three glass tubes with the level of each vital, a wavy
## surface, bubbles rising in the oxygen; the depth beside them.
func _draw_vials() -> void:
	var font := get_theme_default_font()
	var t := Time.get_ticks_msec() * 0.001
	_panel(Rect2(Vector2(8, 6), Vector2(118, 132)), 14, 0.36)
	var vials := [[_shown.o2, _o2_col(t), 0], [_shown.health, _hp_col(t), 1], [_shown.stamina * (1.0 - _load_frac()), _st_col(), 2]]
	for vi: Array in vials:
		var i: int = vi[2]
		var x := 22.0 + i * 34.0
		var top := 16.0
		var h := (102.0 if i == 0 else 92.0)
		var w := (24.0 if i == 0 else 20.0)
		top += 102.0 - h
		var r := Rect2(Vector2(x, top), Vector2(w, h))
		var glass := StyleBoxFlat.new()
		glass.bg_color = Color(1, 1, 1, 0.07)
		glass.set_corner_radius_all(int(w * 0.5))
		glass.border_color = Color(1, 1, 1, 0.35)
		glass.set_border_width_all(1)
		draw_style_box(glass, r)
		var v := clampf(float(vi[0]) / 100.0, 0.0, 1.0)
		var lh := (h - 6.0) * v
		var c: Color = vi[1]
		if lh > 1.0:
			var pts := PackedVector2Array()
			var y0 := top + h - 3.0 - lh
			var n := 8
			for k in n + 1:
				var u := float(k) / n
				pts.append(Vector2(x + 3.0 + u * (w - 6.0), y0 + sin(t * 3.0 + u * 6.0 + i) * minf(1.6, lh * 0.2)))
			pts.append(Vector2(x + w - 3.0, top + h - 3.0))
			pts.append(Vector2(x + 3.0, top + h - 3.0))
			draw_colored_polygon(pts, Color(c, 0.85))
			draw_line(Vector2(x + 5.0, y0 + 3.0), Vector2(x + 5.0, top + h - 6.0), Color(1, 1, 1, 0.25), 2.0)
			if i == 0:
				for b in 4:
					var ph := fmod(t * 0.35 + b * 0.27, 1.0)
					var by := top + h - 6.0 - ph * (lh - 6.0)
					draw_arc(Vector2(x + 8.0 + fmod(b * 5.3, w - 14.0), by), 1.8, 0, TAU, 8, Color(1, 1, 1, 0.5 * (1.0 - ph)), 1.0)
		for tick in 4:
			var ty := top + 3.0 + (h - 6.0) * (tick + 1) / 5.0
			draw_line(Vector2(x + w - 6.0, ty), Vector2(x + w - 2.0, ty), Color(1, 1, 1, 0.3), 1.0)
		var label := Vector2(x + w * 0.5, 128)
		match i:
			0: _text(font, label, "O₂", 11, Color(CYAN, 0.9))
			1: _glyph_cross(label, 3.5, Color(RED, 0.9))
			2: _glyph_bolt(label, 4.5, Color(GREEN, 0.9))
	var depth_txt := "%.1f" % diver.depth()
	_text_left(font, Vector2(140, 70), depth_txt, 36, Color(1, 1, 1))
	var dw := font.get_string_size(depth_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
	_text_left(font, Vector2(144 + dw, 70), "m", 16, Color(1, 1, 1, 0.6))
	_depth_arrow(Vector2(170 + dw, 56), 8.0)
	_text_left(font, Vector2(142, 96), "%d%%" % roundi(_shown.o2), 16, Color(CYAN, 0.8))
	if diver.drowning:
		_text(font, Vector2(34, 10), "!", 18, Color(1, 0.35, 0.3, 0.6 + 0.4 * sin(t * 9.0)))
	_draw_chips(Vector2(142, 122), 60.0)


# ---------------------------------------------------------------- gauges

## "Bathyscaphe": brass-rimmed needle gauges like an old submersible's
## panel, and a mechanical depth counter.
func _draw_gauges() -> void:
	var font := get_theme_default_font()
	var t := Time.get_ticks_msec() * 0.001
	var brass := Color(0.86, 0.68, 0.36)
	var dials := [[Vector2(58, 66), 50.0, _shown.o2, _o2_col(t), "O₂"], [Vector2(150, 92), 30.0, _shown.health, _hp_col(t), "+"], [Vector2(222, 92), 30.0, _shown.stamina, _st_col(), "~"]]
	for dd: Array in dials:
		var c: Vector2 = dd[0]
		var r: float = dd[1]
		draw_circle(c, r + 4.0, Color(0.12, 0.09, 0.05, 0.75))
		draw_arc(c, r + 3.0, 0, TAU, 48, brass, 3.0, true)
		draw_circle(c, r, Color(0.93, 0.9, 0.82, 0.88))
		var a0 := PI * 0.8
		var sweep := PI * 1.4
		# A red band at the low end.
		draw_arc(c, r * 0.82, a0, a0 + sweep * 0.25, 16, Color(0.8, 0.15, 0.1, 0.8), r * 0.12, true)
		for k in 11:
			var a := a0 + sweep * k / 10.0
			var dir := Vector2(cos(a), sin(a))
			draw_line(c + dir * r * (0.78 if k % 5 == 0 else 0.86), c + dir * r * 0.95, Color(0.1, 0.1, 0.1, 0.85), 2.0 if k % 5 == 0 else 1.0)
		if dd[4] == "~":
			# The load lowers the stop of the stamina gauge.
			var lf := _load_frac()
			if lf > 0.01:
				draw_arc(c, r * 0.82, a0 + sweep * (1.0 - lf), a0 + sweep, 12, Color(0.4, 0.3, 0.2, 0.7), r * 0.12, true)
		var v := clampf(float(dd[2]) / 100.0, 0.0, 1.0)
		var wob := sin(t * 11.0 + r) * 0.006
		var na := a0 + sweep * clampf(v + wob, 0.0, 1.0)
		var nd := Vector2(cos(na), sin(na))
		draw_line(c - nd * r * 0.15, c + nd * r * 0.85, Color(0.12, 0.1, 0.1), 2.5 if r > 40.0 else 2.0, true)
		draw_circle(c, r * 0.1, brass)
		var lc: Color = dd[3]
		match dd[4]:
			"O₂": _text(font, c + Vector2(0, r * 0.45), "O₂", 14, Color(0.1, 0.35, 0.45))
			"+": _glyph_cross(c + Vector2(0, r * 0.5), 3.0, lc)
			"~": _glyph_bolt(c + Vector2(0, r * 0.5), 3.5, lc)
	# Depth counter: white digits in dark windows.
	var depth_txt := "%05.1f" % minf(diver.depth(), 999.9)
	var x := 118.0
	var y := 22.0
	draw_rect(Rect2(Vector2(x - 4, y - 4), Vector2(depth_txt.length() * 17.0 + 30.0, 34)), Color(0.12, 0.09, 0.05, 0.8))
	draw_rect(Rect2(Vector2(x - 4, y - 4), Vector2(depth_txt.length() * 17.0 + 30.0, 34)), brass, false, 2.0)
	for i in depth_txt.length():
		var ch := depth_txt[i]
		if ch == ".":
			_text(font, Vector2(x + i * 17.0 + 7.0, y + 15.0), ".", 20, Color(1, 1, 1))
			continue
		draw_rect(Rect2(Vector2(x + i * 17.0, y), Vector2(14, 26)), Color(0.03, 0.03, 0.03))
		_text(font, Vector2(x + i * 17.0 + 7.0, y + 13.0), ch, 20, Color(0.95, 0.93, 0.85))
	_text_left(font, Vector2(x + depth_txt.length() * 17.0 + 4.0, y + 20.0), "m", 14, brass)
	_depth_arrow(Vector2(x + depth_txt.length() * 17.0 + 40.0, y + 12.0), 7.0)
	if diver.drowning:
		_text(font, Vector2(58, 10), "!", 20, Color(1, 0.35, 0.3, 0.6 + 0.4 * sin(t * 9.0)))
	_draw_chips(Vector2(118, 136), 62.0)


# ---------------------------------------------------------------- pips

## "Whisper": ten small pips per vital and the depth, nearly invisible while
## everything is fine.
func _draw_pips() -> void:
	var font := get_theme_default_font()
	var t := Time.get_ticks_msec() * 0.001
	var calm := diver.oxygen > 85.0 and diver.health > 85.0 and diver.stamina > 85.0
	var al := 0.4 if calm else 1.0
	var rows := [[_shown.o2, _o2_col(t)], [_shown.health, _hp_col(t)], [_shown.stamina * (1.0 - _load_frac()), _st_col()]]
	for j in rows.size():
		var v := clampf(float(rows[j][0]) / 100.0, 0.0, 1.0)
		var c: Color = rows[j][1]
		for i in 10:
			var f := clampf(v * 10.0 - i, 0.0, 1.0)
			var p := Vector2(30.0 + i * 13.0, 84.0 + j * 16.0)
			draw_circle(p, 4.0, Color(1, 1, 1, 0.12 * al))
			if f > 0.0:
				draw_circle(p, 4.0 * (0.4 + 0.6 * f), Color(c, al))
	var depth_txt := "%.0f m" % diver.depth()
	_text_left(font, Vector2(24, 66), depth_txt, 20, Color(1, 1, 1, maxf(al, 0.7)))
	_depth_arrow(Vector2(100, 60), 6.0)
	if diver.drowning:
		_text(font, Vector2(170, 84), "!", 18, Color(1, 0.35, 0.3, 0.6 + 0.4 * sin(t * 9.0)))
	_draw_chips(Vector2(30, 140), 62.0)


# ---------------------------------------------------------------- halo

## "Halo": thin arcs round the crosshair (oxygen left, stamina right,
## health underneath), fading out while full; only the depth and the small
## gauges stay in the corner.
func _draw_halo() -> void:
	var font := get_theme_default_font()
	var t := Time.get_ticks_msec() * 0.001
	var vp := get_viewport_rect().size
	var c := vp * 0.5 - global_position
	var r := 64.0
	var arcs := [[_shown.o2, _o2_col(t), PI * 0.66, PI * 0.68], [_shown.stamina, _st_col(), PI * 0.34, -PI * 0.68], [_shown.health, _hp_col(t), PI * 0.6, -PI * 0.2]]
	for a: Array in arcs:
		var v := clampf(float(a[0]) / 100.0, 0.0, 1.0)
		var vis := 1.0 - smoothstep(0.9, 1.0, v)
		if vis <= 0.01:
			continue
		var start: float = a[2]
		var sweep: float = a[3]
		var col: Color = a[1]
		draw_arc(c, r, start, start + sweep, 32, Color(1, 1, 1, 0.12 * vis), 3.0, true)
		if v > 0.005:
			draw_arc(c, r, start, start + sweep * v, 32, Color(col, 0.85 * vis), 3.0, true)
	var lf := _load_frac()
	if lf > 0.01:
		var s0 := PI * 0.34 - PI * 0.68
		draw_arc(c, r + 5.0, s0, s0 + PI * 0.68 * lf, 12, Color(0.85, 0.75, 0.6, 0.6), 2.0, true)
	var depth_txt := "%.1f" % diver.depth()
	_panel(Rect2(Vector2(14, 70), Vector2(150, 44)), 12, 0.3)
	_text_left(font, Vector2(26, 101), depth_txt, 28, Color(1, 1, 1))
	var dw := font.get_string_size(depth_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	_text_left(font, Vector2(30 + dw, 101), "m", 14, Color(1, 1, 1, 0.6))
	_depth_arrow(Vector2(52 + dw, 90), 7.0)
	if diver.drowning:
		_text(font, c + Vector2(0, -r - 14.0), "!", 20, Color(1, 0.35, 0.3, 0.6 + 0.4 * sin(t * 9.0)))
	_draw_chips(Vector2(26, 134), 62.0)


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
