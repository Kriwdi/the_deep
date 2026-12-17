extends Node
## Registers input actions at startup (physical keys, so QWERTZ/AZERTY work too).

const BINDINGS := {
	"move_forward": [KEY_W, KEY_UP],
	"move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"swim_up": [KEY_SPACE],
	"swim_down": [KEY_C, KEY_CTRL],
	"sprint": [KEY_SHIFT],
	"interact": [KEY_E],
	"flashlight": [KEY_F],
	"slot_1": [KEY_1],
	"slot_2": [KEY_2],
	"slot_3": [KEY_3],
	"slot_4": [KEY_4],
	"slot_5": [KEY_5],
	"drop_item": [KEY_G],
	"ping": [KEY_Q],
	"tow": [KEY_T],
	"callout": [KEY_V],
	"map": [KEY_M],
	"pause": [KEY_ESCAPE],
	"language": [KEY_F1],
	"help": [KEY_H],
	"slot_prev": [],
	"slot_next": [],
	"look_left": [],
	"look_right": [],
	"look_up": [],
	"look_down": [],
}

## Gamepad layout (fixed): buttons, or [axis, direction] for sticks and triggers.
const PAD := {
	"move_forward": [[JOY_AXIS_LEFT_Y, -1.0]],
	"move_back": [[JOY_AXIS_LEFT_Y, 1.0]],
	"move_left": [[JOY_AXIS_LEFT_X, -1.0]],
	"move_right": [[JOY_AXIS_LEFT_X, 1.0]],
	"look_left": [[JOY_AXIS_RIGHT_X, -1.0]],
	"look_right": [[JOY_AXIS_RIGHT_X, 1.0]],
	"look_up": [[JOY_AXIS_RIGHT_Y, -1.0]],
	"look_down": [[JOY_AXIS_RIGHT_Y, 1.0]],
	"swim_up": [JOY_BUTTON_A],
	"swim_down": [JOY_BUTTON_B],
	"sprint": [JOY_BUTTON_LEFT_STICK, [JOY_AXIS_TRIGGER_LEFT, 1.0]],
	"interact": [JOY_BUTTON_X, [JOY_AXIS_TRIGGER_RIGHT, 1.0]],
	"flashlight": [JOY_BUTTON_Y],
	"ping": [JOY_BUTTON_DPAD_UP],
	"tow": [JOY_BUTTON_DPAD_LEFT],
	"drop_item": [JOY_BUTTON_DPAD_DOWN],
	"help": [JOY_BUTTON_DPAD_RIGHT],
	"callout": [JOY_BUTTON_RIGHT_STICK],
	"slot_prev": [JOY_BUTTON_LEFT_SHOULDER],
	"slot_next": [JOY_BUTTON_RIGHT_SHOULDER],
	"map": [JOY_BUTTON_BACK],
	"pause": [JOY_BUTTON_START],
}

## True while the last input came from a gamepad (menus then keep a focused button).
var using_pad := false
## Set by the HUD while one of its menus is open (the right stick then
## leaves the camera alone).
var menu_open := false


## Actions the player may rebind (Controls panel); the first key of each
## is replaced, extra defaults (arrow keys) stay.
const REBINDABLE := ["move_forward", "move_back", "move_left", "move_right", "swim_up", "swim_down",
		"sprint", "interact", "flashlight", "ping", "tow", "callout", "drop_item", "map", "help"]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # menus open while the game is paused
	for action in BINDINGS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
	apply_binds()


## (Re)builds every action's keys from the defaults and the saved binds.
func apply_binds() -> void:
	var custom: Dictionary = GameState.settings.get("binds", {})
	for action in BINDINGS:
		InputMap.action_erase_events(action)
		var keys: Array = (BINDINGS[action] as Array).duplicate()
		if custom.has(action):
			keys[0] = int(custom[action])
		for key in keys:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
		for p in PAD.get(action, []):
			if p is Array:
				var m := InputEventJoypadMotion.new()
				m.axis = p[0]
				m.axis_value = p[1]
				InputMap.action_add_event(action, m)
			else:
				var b := InputEventJoypadButton.new()
				b.button_index = p
				InputMap.action_add_event(action, b)
	for a in ["look_left", "look_right", "look_up", "look_down"]:
		InputMap.action_set_deadzone(a, 0.15)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		using_pad = true
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			_ensure_focus()
	elif event is InputEventMouseMotion or event is InputEventMouseButton or event is InputEventKey:
		using_pad = false


## With a gamepad in a menu, some button must hold the focus so the d-pad
## and A work. The newest visible panel in group "pad_focus" wins, else the
## first visible button anywhere.
func _ensure_focus() -> void:
	var fo := get_viewport().gui_get_focus_owner()
	if fo and fo.is_visible_in_tree():
		return
	var roots := get_tree().get_nodes_in_group("pad_focus")
	roots.reverse()
	for r in roots:
		if (r as CanvasItem).is_visible_in_tree():
			var b := first_button(r)
			if b:
				b.grab_focus()
				return
	var b2 := first_button(get_tree().root)
	if b2:
		b2.grab_focus()


static func first_button(n: Node) -> Button:
	for c in n.get_children():
		if c is Button and (c as Button).is_visible_in_tree() and not (c as Button).disabled:
			return c
		var f := first_button(c)
		if f:
			return f
	return null


## The key that does the action now (physical keycode).
func key_of(action: String) -> int:
	var custom: Dictionary = GameState.settings.get("binds", {})
	return int(custom.get(action, BINDINGS[action][0]))


func set_bind(action: String, physical_key: int) -> void:
	var custom: Dictionary = GameState.settings.get("binds", {}).duplicate()
	# A key does one thing: whatever used it before gets its default back.
	for other in custom.keys():
		if other != action and int(custom[other]) == physical_key:
			custom.erase(other)
	if physical_key == int(BINDINGS[action][0]):
		custom.erase(action)
	else:
		custom[action] = physical_key
	GameState.settings["binds"] = custom
	GameState.save_settings()
	apply_binds()


func reset_binds() -> void:
	GameState.settings["binds"] = {}
	GameState.save_settings()
	apply_binds()


static func key_name(physical_key: int) -> String:
	var k := DisplayServer.keyboard_get_keycode_from_physical(physical_key as Key)
	return OS.get_keycode_string(k if k != KEY_NONE else physical_key)
