class_name PingLayer
extends Control
## Draws the team's marks (PingMarker) on screen: a ring at the spot with
## who marked it and how far it is; marks off screen or behind the camera
## sit at the screen edge with an arrow pointing their way.

const EDGE := 48.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var font := get_theme_default_font()
	var vs := size
	var centre := vs * 0.5
	for n in get_tree().get_nodes_in_group("ping"):
		var m := n as PingMarker
		if m == null or not is_instance_valid(m):
			continue
		var a := m.alpha()
		var col := m.suit_color.lightened(0.35)
		col.a = a
		var wp := m.global_position
		var dist := cam.global_position.distance_to(wp)
		var behind := cam.is_position_behind(wp)
		var sp := cam.unproject_position(wp)
		if behind:
			sp = centre - (sp - centre) * 1000.0  # mirror so it points the right way
		var inside := not behind and sp.x > EDGE and sp.x < vs.x - EDGE and sp.y > EDGE and sp.y < vs.y - EDGE
		if not inside:
			# Clamp onto the screen edge along the line from the centre.
			var d := sp - centre
			if d.length() < 0.01:
				d = Vector2(0, -1)
			var k := minf((centre.x - EDGE) / maxf(absf(d.x), 0.001), (centre.y - EDGE) / maxf(absf(d.y), 0.001))
			sp = centre + d * k
			var dir := d.normalized()
			var tip := sp + dir * 18.0
			var side := Vector2(-dir.y, dir.x) * 10.0
			draw_colored_polygon(PackedVector2Array([tip, sp + side, sp - side]), col)
		# Arrival pulse, then a steady ring.
		var r := 11.0 + maxf(0.0, 1.0 - m.age() * 1.5) * 26.0
		draw_arc(sp, r, 0.0, TAU, 32, col, 3.0, true)
		draw_circle(sp, 4.0, col)
		var txt := "%s · %d m" % [m.who, int(round(dist))]
		var fs := 18
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var tp := sp + Vector2(-w * 0.5, -22.0)
		tp.x = clampf(tp.x, 8.0, vs.x - w - 8.0)
		tp.y = clampf(tp.y, 24.0, vs.y - 8.0)
		draw_string_outline(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0, 0, 0, 0.75 * a))
		draw_string(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
