class_name CompassBar
extends Control
## Heading tape at the top of the screen: cardinal points and degree ticks
## slide past a centre mark; teammates show as coloured pins, and the safe
## room as an amber hatch mark once the sonar map has charted it.

const W := 560.0
const H := 44.0
const SPAN := 140.0  # degrees visible across the tape
const CYAN := Color(0.45, 0.93, 1.0)
const NAMES := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}

var dive: Dive
var map: DiveMap


func _ready() -> void:
	custom_minimum_size = Vector2(W, H)
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


## World direction (north = -Z) to a compass bearing in degrees.
static func bearing(dir: Vector3) -> float:
	return fposmod(rad_to_deg(atan2(dir.x, -dir.z)), 360.0)


func _x_for(deg: float, heading: float) -> float:
	var rel := fposmod(deg - heading + 180.0, 360.0) - 180.0
	return W * 0.5 + rel / SPAN * W


func _draw() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var fwd := -cam.global_basis.z
	var heading := bearing(Vector3(fwd.x, 0, fwd.z))
	var font := get_theme_default_font()
	# Tape background fading out at both ends.
	var steps := 24
	for i in steps:
		var x0 := W * i / steps
		var f := 1.0 - absf((i + 0.5) / steps - 0.5) * 2.0
		draw_rect(Rect2(x0, 6, W / steps + 1.0, H - 12), Color(0.01, 0.05, 0.08, 0.5 * pow(f, 0.6)))
	draw_line(Vector2(W * 0.15, H - 6), Vector2(W * 0.85, H - 6), Color(CYAN, 0.35), 1.0)
	# Ticks every 5 degrees, labels on the cardinal points.
	var start := int(floor((heading - SPAN * 0.5) / 5.0)) * 5
	for d in range(start, int(heading + SPAN * 0.5) + 5, 5):
		var x := _x_for(d, heading)
		if x < 0.0 or x > W:
			continue
		var fade := 1.0 - absf(x - W * 0.5) / (W * 0.5)
		var deg := posmod(d, 360)
		if NAMES.has(deg):
			var s: String = NAMES[deg]
			var fs := 20 if s.length() == 1 else 15
			var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var c := Color(1.0, 0.85, 0.45) if deg == 0 else Color(1, 1, 1)
			draw_string(font, Vector2(x - w * 0.5, H - 14), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(c, fade))
		elif deg % 15 == 0:
			draw_line(Vector2(x, H - 16), Vector2(x, H - 7), Color(1, 1, 1, 0.55 * fade), 1.5)
		else:
			draw_line(Vector2(x, H - 11), Vector2(x, H - 7), Color(1, 1, 1, 0.3 * fade), 1.0)
	# Markers.
	var me := cam.global_position
	if dive:
		for d in dive.divers():
			if d.is_local or d.dead:
				continue
			var to: Vector3 = d.global_position - me
			var x := _x_for(bearing(to), heading)
			if x < 8.0 or x > W - 8.0:
				continue
			var pc: Color = d.suit_color.lightened(0.3)
			draw_circle(Vector2(x, 10), 5.0, Color(0, 0, 0, 0.7))
			draw_circle(Vector2(x, 10), 3.5, pc)
		if map and dive.zone and dive.zone.safe_room and map.knows_safe_room():
			var sp: Vector3 = dive.zone.safe_room.global_position - me
			var x := clampf(_x_for(bearing(sp), heading), 10.0, W - 10.0)
			var hc := Color(1.0, 0.75, 0.3)
			draw_rect(Rect2(x - 6, 3, 12, 12), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(x - 5, 4, 10, 10), hc, false, 2.0)
			var dist := "%d m" % roundi(Vector2(sp.x, sp.z).length())
			var w2 := font.get_string_size(dist, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string(font, Vector2(x - w2 * 0.5, H + 8), dist, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(hc, 0.85))
	# Centre mark and heading number.
	draw_colored_polygon(PackedVector2Array([Vector2(W * 0.5, H - 4), Vector2(W * 0.5 - 6, H + 4), Vector2(W * 0.5 + 6, H + 4)]), CYAN)
