class_name CalloutWheel
extends Control
## Quick callouts for the team: hold V (gamepad: R3), point with the mouse
## or the right stick at a slice, let go to send it (`Dive.send_callout`).
## Letting go in the middle sends nothing. While it is open the view stays
## still.

const RADIUS := 150.0
const INNER := 46.0
const PICK := 40.0  # how far the pointer must move off centre to pick

var dive: Dive
var open := false
var _aim := Vector2.ZERO
var _sel := -1
var _open_t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _input(event: InputEvent) -> void:
	if dive == null or dive.local_diver == null:
		return
	if event.is_action_pressed("callout") and not open and _can_open():
		open = true
		_aim = Vector2.ZERO
		_sel = -1
		_open_t = 0.0
		visible = true
		get_viewport().set_input_as_handled()
	elif event.is_action_released("callout") and open:
		_close(true)
		get_viewport().set_input_as_handled()
	elif open and event is InputEventMouseMotion:
		_aim = (_aim + event.relative).limit_length(RADIUS)
		get_viewport().set_input_as_handled()
	elif open and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_close(false)
		get_viewport().set_input_as_handled()


func _can_open() -> bool:
	return not dive.local_diver.dead and not GameInput.menu_open


func _close(send: bool) -> void:
	open = false
	visible = false
	if send and _sel >= 0:
		dive.send_callout(Dive.CALLOUTS[_sel])


func _process(delta: float) -> void:
	if not open:
		return
	_open_t += delta
	if dive.local_diver == null or dive.local_diver.dead:
		_close(false)
		return
	var pad := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if pad.length() > 0.5:
		_aim = pad * RADIUS
	_sel = slice_at(_aim)
	queue_redraw()


## The slice the pointer points at (-1 in the middle). Slice 0 is straight up,
## the rest follow clockwise.
static func slice_at(aim: Vector2) -> int:
	if aim.length() < PICK:
		return -1
	var n := Dive.CALLOUTS.size()
	var ang := fposmod(atan2(aim.x, -aim.y) + PI / n, TAU)
	return int(ang / (TAU / n)) % n


func _draw() -> void:
	var c := size * 0.5
	var n := Dive.CALLOUTS.size()
	var font := get_theme_default_font()
	var a := clampf(_open_t * 8.0, 0.0, 1.0)
	draw_circle(c, RADIUS + 8.0, Color(0.0, 0.05, 0.08, 0.55 * a))
	for i in n:
		var a0 := -PI * 0.5 + (i - 0.5) * TAU / n
		var a1 := a0 + TAU / n
		var pts := PackedVector2Array()
		for k in 9:
			var t := lerpf(a0, a1, k / 8.0)
			pts.append(c + Vector2(cos(t), sin(t)) * RADIUS)
		for k in 9:
			var t := lerpf(a1, a0, k / 8.0)
			pts.append(c + Vector2(cos(t), sin(t)) * INNER)
		var on := i == _sel
		var urgent: bool = Dive.CALLOUTS[i] in ["help", "air", "danger"]
		var col := Color(0.95, 0.4, 0.3) if urgent else Color(0.45, 0.85, 1.0)
		draw_colored_polygon(pts, Color(col, (0.55 if on else 0.14) * a))
		var mid := (a0 + a1) * 0.5
		var txt := Loc.t("callout_" + Dive.CALLOUTS[i])
		var fs := 19 if on else 16
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var p := c + Vector2(cos(mid), sin(mid)) * (INNER + RADIUS) * 0.5 + Vector2(-w * 0.5, fs * 0.35)
		draw_string_outline(font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.8 * a))
		draw_string(font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, a) if on else Color(0.85, 0.92, 0.95, 0.85 * a))
	draw_arc(c, INNER, 0.0, TAU, 32, Color(0.6, 0.9, 1.0, 0.5 * a), 2.0, true)
	draw_circle(c + _aim.limit_length(RADIUS - 10.0), 5.0, Color(1, 1, 1, 0.9 * a))
