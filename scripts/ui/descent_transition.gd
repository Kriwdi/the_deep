class_name DescentTransition
extends CanvasLayer
## The way down between zones: the view sinks into deep blue-black, the new
## zone is built behind it, and the team drops through the water column
## (bubbles streaming up past the mask, marine snow rising, the light fading,
## the depth gauge rolling down) before the new zone fades in, still hidden
## in the silt the arrival stirred up (see ArrivalBeacon).
## Lives under Main so it survives the old dive being freed.

signal covered   # the screen is dark: build the next zone now

const FADE_IN := 0.7
const FALL := 2.6
const FADE_OUT := 1.1

var from_depth := 0.0
var to_depth := 0.0
var caption := ""
var sub := ""

var _t := 0.0
var _phase := 0         # 0 fading in, 1 falling, 2 fading out
var _cover := 0.0       # 0..1 how much of the view the overlay hides
var _canvas: Control
var _rng := RandomNumberGenerator.new()
var _bubbles: Array = []   # [x, y, r, speed, wobble]
var _snow: Array = []      # [x, y, size, speed]


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()  # purely cosmetic
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_draw_view)
	for i in 70:
		_snow.append([_rng.randf(), _rng.randf(), _rng.randf_range(1.0, 3.2), _rng.randf_range(0.12, 0.45)])
	Sfx.play("hiss", 0.6, -4.0)
	Sfx.play("stroke", 0.7, -6.0)


func _process(delta: float) -> void:
	delta = minf(delta, 0.1)  # building the zone stalls a frame or two
	_t += delta
	match _phase:
		0:
			_cover = clampf(_t / FADE_IN, 0.0, 1.0)
			if _t >= FADE_IN:
				_phase = 1
				_t = 0.0
				covered.emit()
				Sfx.play("creak", 0.55, -8.0)
		1:
			_cover = 1.0
			if _t >= FALL:
				_phase = 2
				_t = 0.0
				layer = 0  # the new zone's HUD (its title card) shows through
		2:
			_cover = 1.0 - clampf(_t / FADE_OUT, 0.0, 1.0)
			if _t >= FADE_OUT:
				queue_free()
				return
	# Bubbles stream up from below the mask while the team falls.
	if _phase < 2 and _rng.randf() < delta * 26.0:
		_bubbles.append([_rng.randf_range(0.05, 0.95), 1.1, _rng.randf_range(3.0, 14.0),
				_rng.randf_range(0.35, 0.8), _rng.randf() * TAU])
	for b in _bubbles:
		b[1] -= b[3] * delta
		b[4] += delta * 3.0
	_bubbles = _bubbles.filter(func(b: Array) -> bool: return b[1] > -0.1)
	for s in _snow:
		s[1] -= s[3] * delta * (1.6 if _phase == 1 else 0.6)
		if s[1] < -0.02:
			s[1] = 1.02
			s[0] = _rng.randf()
	_canvas.queue_redraw()


## 0 at the start of the fall, 1 at its end.
func _fall() -> float:
	if _phase == 0:
		return 0.0
	if _phase == 2:
		return 1.0
	return clampf(_t / FALL, 0.0, 1.0)


func _draw_view() -> void:
	var sz := _canvas.size
	var k := _fall()
	var a := _cover
	# Deep water: the faint blue above fades to black as the team sinks.
	var top := Color(0.03, 0.12, 0.17).lerp(Color(0.0, 0.02, 0.04), k)
	var bottom := Color(0.0, 0.03, 0.06).lerp(Color(0.0, 0.0, 0.01), k)
	var bands := 24
	for i in bands:
		var t0 := float(i) / bands
		var c := top.lerp(bottom, t0)
		c.a = a
		_canvas.draw_rect(Rect2(0, sz.y * t0, sz.x, sz.y / bands + 1.0), c)
	# Light shafts from far above, dying out with depth.
	var shaft := (1.0 - k) * 0.08 * a
	if shaft > 0.002:
		for i in 4:
			var x := sz.x * (0.2 + 0.2 * i) + sin(Time.get_ticks_msec() * 0.0004 + i) * 30.0
			var pts := PackedVector2Array([Vector2(x - 30, 0), Vector2(x + 30, 0), Vector2(x + 160, sz.y), Vector2(x - 60, sz.y)])
			_canvas.draw_colored_polygon(pts, Color(0.5, 0.85, 1.0, shaft))
	# Marine snow streaming up past the mask.
	for s in _snow:
		var c := Color(0.75, 0.85, 0.8, 0.5 * a)
		var p := Vector2(s[0] * sz.x, s[1] * sz.y)
		_canvas.draw_line(p, p + Vector2(0, s[2] * 4.0), c, s[2] * 0.6)
	# Bubbles: thin rings with a glint.
	for b in _bubbles:
		var p := Vector2(b[0] * sz.x + sin(b[4]) * 6.0, b[1] * sz.y)
		var r: float = b[2]
		_canvas.draw_arc(p, r, 0.0, TAU, 18, Color(0.75, 0.95, 1.0, 0.55 * a), 1.5, true)
		_canvas.draw_circle(p + Vector2(-r * 0.35, -r * 0.35), r * 0.22, Color(1, 1, 1, 0.6 * a))
	# The depth gauge rolling down and where the team is heading.
	if _phase >= 1:
		var depth := lerpf(from_depth, to_depth, ease(k, -2.2))
		var font := ThemeDB.fallback_font
		var cx := sz.x * 0.5
		var y := sz.y * 0.7
		var ta := a * clampf(_t * 2.0, 0.0, 1.0) if _phase == 1 else a
		_text(font, Loc.t("descent_down").to_upper(), Vector2(cx, y), 22, Color(0.55, 0.93, 1.0, ta))
		_text(font, "%d m" % int(round(depth)), Vector2(cx, y + 58), 52, Color(0.95, 0.97, 1.0, ta))
		var line_w := 260.0
		_canvas.draw_line(Vector2(cx - line_w * 0.5, y + 78), Vector2(cx + line_w * 0.5, y + 78), Color(0.45, 0.93, 1.0, 0.35 * ta), 2.0)
		_canvas.draw_line(Vector2(cx - line_w * 0.5, y + 78), Vector2(cx - line_w * 0.5 + line_w * k, y + 78), Color(0.45, 0.93, 1.0, 0.9 * ta), 2.0)
		if caption != "":
			_text(font, caption, Vector2(cx, y + 112), 24, Color(0.8, 0.88, 0.92, ta * 0.9))


func _text(font: Font, s: String, at: Vector2, size: int, col: Color) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := Vector2(at.x - w * 0.5, at.y)
	_canvas.draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0, 0, 0, col.a * 0.7))
	_canvas.draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
