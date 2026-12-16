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
	"map": [KEY_M],
	"pause": [KEY_ESCAPE],
	"language": [KEY_F1],
	"help": [KEY_H],
}


## Actions the player may rebind (Controls panel); the first key of each
## is replaced, extra defaults (arrow keys) stay.
const REBINDABLE := ["move_forward", "move_back", "move_left", "move_right", "swim_up", "swim_down",
		"sprint", "interact", "flashlight", "ping", "drop_item", "map", "help"]


func _ready() -> void:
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
