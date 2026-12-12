extends Node
## Global session state: dive seed, difficulty and persistent settings.

const SETTINGS_PATH := "user://settings.cfg"

const DIFFICULTIES := ["easy", "normal", "hard", "extreme"]
## Multipliers applied by the survival systems (GDD section 10).
const DIFFICULTY := {
	"easy": {"oxygen": 0.75, "cold": 0.6, "strain": 0.6, "damage": 0.6},
	"normal": {"oxygen": 1.0, "cold": 1.0, "strain": 1.0, "damage": 1.0},
	"hard": {"oxygen": 1.2, "cold": 1.25, "strain": 1.2, "damage": 1.25},
	"extreme": {"oxygen": 1.45, "cold": 1.5, "strain": 1.4, "damage": 1.5},
}

var dive_seed: int = 0
var settings := {
	"language": "",
	"difficulty": "normal",
	"mouse_sensitivity": 0.0025,
	"fps_view": false,
}


func _ready() -> void:
	randomize()
	new_seed()
	_load_settings()


func new_seed() -> void:
	dive_seed = randi() % 1000000


func difficulty() -> String:
	var d: String = settings.get("difficulty", "normal")
	return d if DIFFICULTY.has(d) else "normal"


func diff() -> Dictionary:
	return DIFFICULTY[difficulty()]


func cycle_difficulty() -> void:
	var i := DIFFICULTIES.find(difficulty())
	settings["difficulty"] = DIFFICULTIES[(i + 1) % DIFFICULTIES.size()]
	save_settings()


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	for k in settings.keys():
		settings[k] = cfg.get_value("settings", k, settings[k])


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for k in settings.keys():
		cfg.set_value("settings", k, settings[k])
	cfg.save(SETTINGS_PATH)
