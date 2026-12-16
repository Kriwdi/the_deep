class_name DepthGraph
extends Control
## The run as a chart: depth over time, one line per diver in their suit
## colour, drawn from GameState.run_log (filled by Dive.sample_log). Each
## zone of the run is a tinted band in its world's colour with its name on
## top; deaths are marked with a skull (numbered when a diver fell more than
## once), recalls with a ring where the line starts again, and every line
## ends in its diver's name. The lines draw themselves in over a few seconds.
## Shown when the team is lost, at the ending and on the Dive Station screen.

const PAD_L := 52.0
const PAD_R := 86.0
const PAD_T := 30.0
const PAD_B := 24.0
const REVEAL_TIME := 2.8

var run: Dictionary = {}
var animate := true
var _reveal := 0.0


func _init(run_log: Dictionary = {}, big: bool = false) -> void:
	run = run_log
	custom_minimum_size = Vector2(860, 340) if big else Vector2(600, 230)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS  # draws in also on a paused screen


func _process(delta: float) -> void:
	if not animate:
		_reveal = 1.0
		set_process(false)
		queue_redraw()
		return
	_reveal = minf(1.0, _reveal + delta / REVEAL_TIME)
	queue_redraw()
	if _reveal >= 1.0:
		set_process(false)


static func tracks(run_log: Dictionary) -> Array:
	var out: Array = []
	var ds: Dictionary = run_log.get("divers", {})
	for k in ds:
		out.append(ds[k])
	out.sort_custom(func(a, b) -> bool: return float(a.max) > float(b.max))
	return out


## The run's zones as [start, end, stage, biome].
func _zone_spans(t_end: float) -> Array:
	var zs: Array = run.get("zones", [])
	var out: Array = []
	for i in zs.size():
		var z: Array = zs[i]
		var t1: float = float(zs[i + 1][0]) if i + 1 < zs.size() else t_end
		var b := str(z[2]) if z.size() > 2 else str(Biome.STAGES.get(int(z[1]), ["reef"])[0])
		out.append([float(z[0]), t1, int(z[1]), b])
	return out


func _draw() -> void:
	var font := get_theme_default_font()
	var area := Rect2(PAD_L, PAD_T, size.x - PAD_L - PAD_R, size.y - PAD_T - PAD_B)
	# deep-water backdrop: lighter at the top, dark at the bottom
	var bg := PackedColorArray([Color(0.03, 0.12, 0.17, 0.85), Color(0.03, 0.12, 0.17, 0.85),
			Color(0.0, 0.02, 0.05, 0.92), Color(0.0, 0.02, 0.05, 0.92)])
	draw_polygon(PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end,
			Vector2(area.position.x, area.end.y)]), bg)
	var t_end := maxf(float(run.get("t", 0.0)), 10.0)
	var deepest := 10.0
	for tr in tracks(run):
		deepest = maxf(deepest, float(tr.max))
	var step := 10.0 if deepest <= 60.0 else (25.0 if deepest <= 150.0 else 50.0)
	var d_end := ceilf(deepest * 1.05 / step) * step
	var to_px := func(t: float, d: float) -> Vector2:
		return Vector2(area.position.x + area.size.x * t / t_end, area.position.y + area.size.y * d / d_end)
	var t_now := t_end * _reveal

	# zone bands in their world's colour, with the name on top
	for span in _zone_spans(t_end):
		var x0: float = to_px.call(span[0], 0.0).x
		var x1: float = to_px.call(span[1], 0.0).x
		var col := Biome.color(span[3])
		draw_rect(Rect2(x0, area.position.y, x1 - x0, area.size.y), Color(col, 0.1))
		draw_rect(Rect2(x0, area.position.y - 6, x1 - x0, 4), Color(col, 0.85))
		if float(span[0]) > 0.5:
			_dashed(Vector2(x0, area.position.y), Vector2(x0, area.end.y), Color(col, 0.5))
		var name_s := "%d · %s" % [span[2], Biome.title(span[3])]
		var w := x1 - x0 - 6.0
		if w > 30.0:
			draw_string(font, Vector2(x0 + 4, area.position.y - 10), name_s, HORIZONTAL_ALIGNMENT_LEFT, w, 13, Color(col.lightened(0.3), 0.95))
	# depth grid (down is deeper)
	var d := 0.0
	while d <= d_end + 0.1:
		var y: float = to_px.call(0.0, d).y
		draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), Color(0.3, 0.7, 0.8, 0.12), 1.0)
		draw_string(font, Vector2(2, y + 5), "%d m" % int(d), HORIZONTAL_ALIGNMENT_RIGHT, PAD_L - 8, 12, Color(0.6, 0.85, 0.9, 0.8))
		d += step
	# time labels
	var mins := int(t_end / 60.0)
	var every := maxi(1, int(ceil(mins / 8.0)))
	for m in range(0, mins + 1, every):
		var x: float = to_px.call(m * 60.0, 0.0).x
		draw_string(font, Vector2(x - 8, size.y - 5), "%d:00" % m, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.6, 0.85, 0.9, 0.8))

	# divers: lines broken where they fell, revealed over time
	var labels: Array = []
	for tr in tracks(run):
		var col: Color = tr.color
		var pts: Array = tr.pts
		var deaths: Array = tr.get("deaths", [])
		var revives: Array = tr.get("revives", [])
		var seg := PackedVector2Array()
		var last_p := Vector2.ZERO
		var prev_t := -1.0
		for p in pts:
			if p.x > t_now:
				break
			# a death between the previous point and this one breaks the line
			var broke := false
			for dv in deaths:
				if prev_t >= 0.0 and dv.x >= prev_t and dv.x <= p.x:
					broke = true
			if broke:
				_line(seg, col)
				seg = PackedVector2Array()
			seg.append(to_px.call(p.x, p.y))
			last_p = seg[seg.size() - 1]
			prev_t = p.x
		_line(seg, col)
		for rv in revives:
			if rv.x <= t_now:
				var c: Vector2 = to_px.call(rv.x, rv.y)
				draw_arc(c, 6.0, 0.0, TAU, 16, Color(0.5, 1.0, 0.7, 0.95), 2.0, true)
		var n := 0
		for dv in deaths:
			n += 1
			if dv.x <= t_now:
				_skull(to_px.call(dv.x, dv.y), col, n if deaths.size() > 1 else 0, font)
		# deepest point
		var best := Vector2.ZERO
		for p in pts:
			if p.y >= best.y and p.x <= t_now:
				best = p
		if best.y > 0.0:
			var bp: Vector2 = to_px.call(best.x, best.y)
			draw_circle(bp, 3.5, Color(1, 1, 1, 0.95))
			if _reveal >= 1.0 and bp.distance_to(last_p) > 70.0:
				draw_string(font, bp + Vector2(-20, 16), "%d m" % int(best.y), HORIZONTAL_ALIGNMENT_CENTER, 40, 11, Color(col.lightened(0.5), 0.9))
		if seg.size() > 0 and (deaths.is_empty() or not tr.get("down", false)):
			draw_circle(last_p, 4.5, col.lightened(0.4))
		if seg.size() > 0 or not deaths.is_empty():
			var at: Vector2 = last_p
			if tr.get("down", false) and not deaths.is_empty():
				at = to_px.call(deaths[-1].x, deaths[-1].y) + Vector2(12, 0)  # past the skull
			labels.append([at, str(tr.name), col])
	# names at the line ends, nudged apart so they do not overlap
	labels.sort_custom(func(a, b) -> bool: return a[0].y < b[0].y)
	var last_y := -100.0
	for lb in labels:
		var p: Vector2 = lb[0]
		var y := maxf(p.y, last_y + 15.0)
		last_y = y
		var x := minf(p.x + 8.0, area.end.x + 4.0) if _reveal >= 1.0 else p.x + 8.0
		draw_string(font, Vector2(x, y + 4), lb[1], HORIZONTAL_ALIGNMENT_LEFT, PAD_R + 40, 13, (lb[2] as Color).lightened(0.35))
	draw_rect(area, Color(0.3, 0.8, 0.9, 0.4), false, 1.0)


func _line(seg: PackedVector2Array, col: Color) -> void:
	if seg.size() < 2:
		return
	draw_polyline(seg, Color(col, 0.18), 10.0, true)
	draw_polyline(seg, Color(col, 0.4), 5.0, true)
	draw_polyline(seg, col.lightened(0.3), 2.2, true)


## A small skull in the diver's colour where they fell (with the count).
func _skull(c: Vector2, col: Color, n: int, font: Font) -> void:
	var bone := Color(0.95, 0.93, 0.88)
	draw_circle(c, 9.0, Color(col, 0.55))
	draw_circle(c + Vector2(0, -1.5), 6.0, bone)
	draw_rect(Rect2(c + Vector2(-3.5, 2.5), Vector2(7, 4)), bone)
	draw_circle(c + Vector2(-2.3, -1.8), 1.7, Color(0.1, 0.05, 0.05))
	draw_circle(c + Vector2(2.3, -1.8), 1.7, Color(0.1, 0.05, 0.05))
	draw_line(c + Vector2(-1.2, 4.5), c + Vector2(-1.2, 6.5), Color(0.1, 0.05, 0.05), 1.0)
	draw_line(c + Vector2(1.2, 4.5), c + Vector2(1.2, 6.5), Color(0.1, 0.05, 0.05), 1.0)
	if n > 0:
		draw_string(font, c + Vector2(9, -6), "×%d" % n, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.6, 0.55))


func _dashed(a: Vector2, b: Vector2, col: Color) -> void:
	var n := int(a.distance_to(b) / 8.0)
	for i in range(0, n, 2):
		draw_line(a.lerp(b, float(i) / n), a.lerp(b, float(i + 1) / n), col, 1.0)
