class_name DiveMap
extends Control
## The dive computer's sonar map (M): a top-down chart of the zone that only
## shows what the team has already explored, with every diver as a dot.
## Built from the zone layout, so it always matches the seed.

const M_PER_PX := 2.0
const REVEAL_M := 26.0

var zone: Zone
var dive: Dive
var _base: Image
var _shown: Image
var _tex: ImageTexture
var _rect: TextureRect
var _dots: Control
var _timer := 0.0
var _w := 0
var _h := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Already in the tree here: plain set_anchors_preset would keep the zero
	# size it was created with.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0, 0.03, 0.05, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_build_base()
	_rect = TextureRect.new()
	_rect.texture = _tex
	_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.offset_top = 40
	_rect.offset_bottom = -40
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	_dots = Control.new()
	_dots.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots.draw.connect(_draw_dots)
	add_child(_dots)


func _build_base() -> void:
	var lay := zone.layout
	_w = int((ZoneLayout.X_MAX - ZoneLayout.X_MIN) / M_PER_PX)
	_h = int((ZoneLayout.Z_MAX - ZoneLayout.Z_MIN) / M_PER_PX)
	_base = Image.create(_w, _h, false, Image.FORMAT_RGBA8)
	for py in _h:
		for px in _w:
			var x := ZoneLayout.X_MIN + px * M_PER_PX
			var z := ZoneLayout.Z_MAX - py * M_PER_PX
			var y := lay.floor_height(x, z)
			var c: Color
			if y < 0.0:
				# Sonar green, brighter where it is shallow; depth contours.
				var d := clampf(-y / 60.0, 0.0, 1.0)
				c = Color(0.25, 0.95, 0.75).lerp(Color(0.02, 0.25, 0.3), d)
				if fposmod(-y, 10.0) < 0.6:
					c = c.lightened(0.25)
			else:
				c = Color(0.06, 0.1, 0.1)
			_base.set_pixel(px, py, c)
	for t in lay.tunnels:
		var pts: Array = t.pts
		for i in pts.size() - 1:
			for k in 30:
				var p: Vector3 = pts[i].lerp(pts[i + 1], k / 30.0)
				var q := _to_px(p)
				for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
					var r: Vector2i = q + o
					if r.x >= 0 and r.x < _w and r.y >= 0 and r.y < _h:
						_base.set_pixel(r.x, r.y, Color(0.95, 0.75, 0.3))
	_shown = Image.create(_w, _h, false, Image.FORMAT_RGBA8)
	_shown.fill(Color(0, 0, 0, 0))
	_tex = ImageTexture.create_from_image(_shown)


func _to_px(p: Vector3) -> Vector2i:
	return Vector2i(int((p.x - ZoneLayout.X_MIN) / M_PER_PX), int((ZoneLayout.Z_MAX - p.z) / M_PER_PX))


## Called every frame by the HUD, visible or not: the sonar keeps charting.
func track(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 0.5
	var r := int(REVEAL_M / M_PER_PX)
	var changed := false
	for d in dive.divers():
		var c := _to_px(d.global_position)
		for oy in range(-r, r + 1):
			for ox in range(-r, r + 1):
				if ox * ox + oy * oy > r * r:
					continue
				var px := c.x + ox
				var py := c.y + oy
				if px < 0 or px >= _w or py < 0 or py >= _h:
					continue
				if _shown.get_pixel(px, py).a < 0.5:
					_shown.set_pixel(px, py, _base.get_pixel(px, py))
					changed = true
	if changed:
		_tex.update(_shown)
	if visible:
		_dots.queue_redraw()


func _process(_delta: float) -> void:
	if visible:
		_dots.queue_redraw()


## True once a diver has charted the water around the safe room.
func knows_safe_room() -> bool:
	var sr := _to_px(zone.safe_room.global_position)
	return sr.x >= 0 and sr.x < _w and sr.y >= 0 and sr.y < _h and _shown.get_pixel(sr.x, sr.y).a > 0.5


func _draw_dots() -> void:
	# Fit of the texture inside _rect (keep aspect, centred).
	var area := _rect.get_rect()
	var s := minf(area.size.x / _w, area.size.y / _h)
	var origin := area.position + (area.size - Vector2(_w, _h) * s) * 0.5
	var font := get_theme_default_font()
	_dots.draw_string(font, Vector2(origin.x, origin.y - 12), Loc.t("map_title"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
	for d in dive.divers():
		var q := _to_px(d.global_position)
		var at := origin + Vector2(q) * s
		var col: Color = d.suit_color
		if d.dead:
			col = Color(0.5, 0.5, 0.5)
		_dots.draw_circle(at, 6.0, Color(0, 0, 0, 0.8))
		_dots.draw_circle(at, 4.5, col.lightened(0.3))
		if d == dive.local_diver:
			var yaw: float = d.cam_yaw.global_rotation.y
			var fwd := Vector2(-sin(yaw), cos(yaw))  # world -Z is down on the map
			_dots.draw_line(at, at + fwd * 16.0, Color(1, 1, 1), 2.0)
		_dots.draw_string(font, at + Vector2(8, -6), d.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
	# The safe room is marked once someone has seen it.
	var sr := _to_px(zone.safe_room.global_position)
	if sr.x >= 0 and sr.x < _w and sr.y >= 0 and sr.y < _h and _shown.get_pixel(sr.x, sr.y).a > 0.5:
		var at2 := origin + Vector2(sr) * s
		_dots.draw_rect(Rect2(at2 - Vector2(7, 7), Vector2(14, 14)), Color(1.0, 0.8, 0.4), false, 2.5)
		_dots.draw_string(font, at2 + Vector2(10, 5), Loc.t("sign_safe_room"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
