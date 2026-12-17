class_name TeamLayer
extends Control
## Where the team is: a teammate off screen or behind the camera gets an
## arrow at the screen edge with their name and distance; one far off on
## screen gets their distance under the name tag. A teammate in trouble (low
## air, badly hurt, freezing, or calling for help) gets a pulsing red ring and
## the reason, and the first time it happens the HUD says so with a beep.
## The remains of fallen teammates show a small cross when near.

const EDGE := 56.0
const FAR := 15.0
const REMAINS_RANGE := 70.0
const ALERT_GAP := 25.0
const SEEK_COLORS := {"crate": Color(1.0, 0.85, 0.4), "mimic": Color(1.0, 0.3, 0.25), "cell": Color(0.3, 0.95, 1.0),
		"relic": Color(1.0, 0.75, 0.3), "oxygen": Color(0.55, 0.9, 1.0), "station": Color(0.45, 1.0, 0.55)}

var dive: Dive
var hud: Node
var _last: Dictionary = {}     # peer id -> last distress reason
var _alerted: Dictionary = {}  # peer id -> time of the last alert


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	if dive == null:
		return
	var now := Time.get_ticks_msec() * 0.001
	for d in dive.divers():
		if d.is_local:
			continue
		var why: String = d.distress()
		var was: String = _last.get(d.peer_id, "")
		_last[d.peer_id] = why
		if why != "" and was == "" and now - float(_alerted.get(d.peer_id, -100.0)) > ALERT_GAP and not dive.lobby:
			_alerted[d.peer_id] = now
			if hud:
				hud.show_message(Loc.t("team_sos_msg", [d.display_name, Loc.t("team_sos_" + why)]))
			Sfx.play("alarm", 0.8, -12.0)
	queue_redraw()


func _draw() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or dive == null:
		return
	var font := get_theme_default_font()
	var vs := size
	var centre := vs * 0.5
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
	var placed: Array[Vector2] = []   # edge arrows already drawn, so they never stack
	for d in dive.divers():
		if d.is_local or d.dead or d == dive.view_diver():
			continue
		var wp: Vector3 = d.global_position + Vector3.UP * 1.0
		var dist := cam.global_position.distance_to(wp)
		var behind := cam.is_position_behind(wp)
		var sp := cam.unproject_position(wp)
		if behind:
			sp = centre - (sp - centre) * 1000.0
		var inside := not behind and sp.x > EDGE and sp.x < vs.x - EDGE and sp.y > EDGE and sp.y < vs.y - EDGE
		var why: String = d.distress()
		var col: Color = d.suit_color.lightened(0.35)
		var txt := ""
		if not inside:
			var dv := sp - centre
			if dv.length() < 0.01:
				dv = Vector2(0, -1)
			var k := minf((centre.x - EDGE) / maxf(absf(dv.x), 0.001), (centre.y - EDGE) / maxf(absf(dv.y), 0.001))
			sp = centre + dv * k
			var dir := dv.normalized()
			var along := Vector2(-dir.y, dir.x)
			for _i in 6:
				var clash := false
				for q in placed:
					if q.distance_to(sp) < 38.0:
						clash = true
				if not clash:
					break
				sp += along * 38.0
			sp = sp.clamp(Vector2(EDGE, EDGE), vs - Vector2(EDGE, EDGE))
			placed.append(sp)
			var tip := sp + dir * 16.0
			var side := Vector2(-dir.y, dir.x) * 9.0
			draw_colored_polygon(PackedVector2Array([tip, sp + side, sp - side]), col)
			draw_circle(sp, 4.0, col)
			txt = "%d m" % int(round(dist))   # the colour says who (see the team strip)
		elif dist > FAR:
			txt = "%d m" % int(round(dist))
		if why != "":
			var red := Color(1.0, 0.3, 0.25, 0.55 + 0.45 * pulse)
			draw_arc(sp, 16.0 + pulse * 6.0, 0.0, TAU, 28, red, 3.0, true)
			if inside:
				var sos := "! " + Loc.t("team_sos_" + why)
				_text(font, sp + Vector2(0, 40.0), sos, 17, Color(1.0, 0.55, 0.45), vs)
		if txt != "":
			_text(font, sp + Vector2(0, -18.0 if not inside else 18.0), txt, 16, col, vs)
	# Hand sonar contacts (the local diver's last ping).
	var me: Diver = dive.local_diver
	if me and me.seek_t > 0.0:
		var fade := clampf(me.seek_t / 3.0, 0.0, 1.0)
		for h: Dictionary in me.seek_hits:
			var n: Node3D = h.node
			if not is_instance_valid(n):
				continue
			if n is LootCrate and (n as LootCrate).opened:
				continue
			var hp := n.global_position + Vector3.UP * 0.5
			if cam.is_position_behind(hp):
				continue
			var p := cam.unproject_position(hp)
			var kind: String = h.kind
			var hc: Color = SEEK_COLORS.get(kind, Color.WHITE)
			hc.a = fade * (0.75 + 0.25 * pulse)
			var r := 9.0
			draw_polyline(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0), p + Vector2(0, -r)]), hc, 2.0, true)
			draw_circle(p, 2.5, hc)
			var hd := cam.global_position.distance_to(hp)
			_text(font, p + Vector2(0, 26.0), "%s · %d m" % [Loc.t("seek_" + kind), int(round(hd))], 14, hc, vs)
	# Fallen teammates' remains, close by.
	for r in (dive.zone.get_children() if dive.zone else []):
		if not r is Remains:
			continue
		var rp: Vector3 = (r as Remains).global_position + Vector3.UP * 0.4
		var rd := cam.global_position.distance_to(rp)
		if rd > REMAINS_RANGE or cam.is_position_behind(rp):
			continue
		var p := cam.unproject_position(rp)
		var a := clampf((REMAINS_RANGE - rd) / 20.0, 0.0, 1.0) * 0.8
		var cc := (r as Remains).suit_color.lightened(0.3)
		cc.a = a
		draw_line(p + Vector2(0, -9), p + Vector2(0, 9), cc, 2.5, true)
		draw_line(p + Vector2(-6, -3), p + Vector2(6, -3), cc, 2.5, true)
		if rd < 30.0:
			_text(font, p + Vector2(0, 26.0), (r as Remains).display_name, 14, cc, vs)


func _text(font: Font, at: Vector2, txt: String, fs: int, col: Color, vs: Vector2) -> void:
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var tp := at + Vector2(-w * 0.5, 0)
	tp.x = clampf(tp.x, 8.0, vs.x - w - 8.0)
	tp.y = clampf(tp.y, 24.0, vs.y - 8.0)
	draw_string_outline(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0, 0, 0, 0.75 * col.a))
	draw_string(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
