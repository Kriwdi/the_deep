class_name DepthGraph
extends Control
## Depth-over-time chart of the whole run, one line per diver, drawn from
## GameState.run_log (filled by Dive.sample_log). Shown when the team is lost
## and when a zone is completed.

const PAD_L := 46.0
const PAD_R := 10.0
const PAD_T := 10.0
const PAD_B := 22.0

var run: Dictionary = {}


func _init(run_log: Dictionary = {}) -> void:
	run = run_log
	custom_minimum_size = Vector2(600, 230)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


static func tracks(run_log: Dictionary) -> Array:
	var out: Array = []
	var ds: Dictionary = run_log.get("divers", {})
	for k in ds:
		out.append(ds[k])
	out.sort_custom(func(a, b) -> bool: return float(a.max) > float(b.max))
	return out


func _draw() -> void:
	var font := get_theme_default_font()
	var area := Rect2(PAD_L, PAD_T, size.x - PAD_L - PAD_R, size.y - PAD_T - PAD_B)
	draw_rect(area, Color(0.01, 0.05, 0.08, 0.7))
	var t_end := maxf(float(run.get("t", 0.0)), 10.0)
	var deepest := 10.0
	for tr in tracks(run):
		deepest = maxf(deepest, float(tr.max))
	var step := 10.0 if deepest <= 60.0 else (25.0 if deepest <= 150.0 else 50.0)
	var d_end := ceilf(deepest / step) * step
	var to_px := func(t: float, d: float) -> Vector2:
		return Vector2(area.position.x + area.size.x * t / t_end, area.position.y + area.size.y * d / d_end)

	# depth grid (down is deeper)
	var d := 0.0
	while d <= d_end + 0.1:
		var y: float = to_px.call(0.0, d).y
		draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), Color(0.3, 0.7, 0.8, 0.15), 1.0)
		draw_string(font, Vector2(2, y + 5), "%d m" % int(d), HORIZONTAL_ALIGNMENT_LEFT, PAD_L - 6, 12, Color(0.6, 0.85, 0.9, 0.8))
		d += step
	# zone changes
	for z in run.get("zones", []):
		var x: float = to_px.call(float(z[0]), 0.0).x
		if z[0] > 0.5:
			_dashed(Vector2(x, area.position.y), Vector2(x, area.end.y), Color(0.6, 0.95, 1.0, 0.35))
		draw_string(font, Vector2(x + 3, area.end.y - 4), Loc.t("graph_zone", [int(z[1])]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.6, 0.95, 1.0, 0.6))
	# time labels
	var mins := int(t_end / 60.0)
	var every := maxi(1, int(ceil(mins / 6.0)))
	for m in range(0, mins + 1, every):
		var x: float = to_px.call(m * 60.0, 0.0).x
		draw_string(font, Vector2(x - 8, size.y - 5), "%d:00" % m, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.6, 0.85, 0.9, 0.8))
	# divers
	for tr in tracks(run):
		var col: Color = tr.color
		var pts: Array = tr.pts
		var line := PackedVector2Array()
		for p in pts:
			line.append(to_px.call(p.x, p.y))
		if line.size() >= 2:
			draw_polyline(line, Color(col, 0.35), 6.0, true)
			draw_polyline(line, col.lightened(0.25), 2.2, true)
		var deaths: Array = tr.get("deaths", [])
		for dv in deaths:
			_cross(to_px.call(dv.x, dv.y), Color(1.0, 0.45, 0.4))
		if not pts.is_empty() and deaths.is_empty():
			draw_circle(line[line.size() - 1], 4.0, col.lightened(0.4))
		# deepest point
		var best := Vector2.ZERO
		for p in pts:
			if p.y >= best.y:
				best = p
		if best.y > 0.0:
			draw_circle(to_px.call(best.x, best.y), 3.0, Color(1, 1, 1, 0.9))
	draw_rect(area, Color(0.3, 0.8, 0.9, 0.4), false, 1.0)


func _cross(c: Vector2, col: Color) -> void:
	var r := 6.0
	draw_line(c + Vector2(-r, -r), c + Vector2(r, r), col, 2.5)
	draw_line(c + Vector2(-r, r), c + Vector2(r, -r), col, 2.5)


func _dashed(a: Vector2, b: Vector2, col: Color) -> void:
	var n := int(a.distance_to(b) / 8.0)
	for i in range(0, n, 2):
		draw_line(a.lerp(b, float(i) / n), a.lerp(b, float(i + 1) / n), col, 1.0)
