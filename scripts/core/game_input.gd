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
	"toggle_view": [KEY_V],
	"slot_1": [KEY_1],
	"slot_2": [KEY_2],
	"slot_3": [KEY_3],
	"slot_4": [KEY_4],
	"slot_5": [KEY_5],
	"drop_item": [KEY_G],
	"map": [KEY_M],
	"pause": [KEY_ESCAPE],
	"language": [KEY_F1],
	"help": [KEY_H],
}


func _ready() -> void:
	for action in BINDINGS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key in BINDINGS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
