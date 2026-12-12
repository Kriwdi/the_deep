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
	"volume": 0.8,
	"graphics": "high",
	"player_name": "",
	"last_ip": "127.0.0.1",
}
var profile := {"coins": 0, "best_depth": 0.0, "dives": 0, "zones_completed": 0}
## Difficulty of the running dive (set by the host for everyone).
var session_difficulty := ""

const PROFILE_PATH := "user://profile.cfg"


func _ready() -> void:
	# Shader globals are declared in project.godot; make sure they exist even
	# where the project settings were not applied (headless export, tools).
	var existing := RenderingServer.global_shader_parameter_get_list()
	for g in ["caustic_strength", "day_light"]:
		if not StringName(g) in existing:
			RenderingServer.global_shader_parameter_add(g, RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 1.0)
	randomize()
	new_seed()
	_load_settings()
	_load_profile()


func new_seed() -> void:
	dive_seed = randi() % 1000000


func difficulty() -> String:
	var d: String = session_difficulty if session_difficulty != "" else settings.get("difficulty", "normal")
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


func _load_profile() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PROFILE_PATH) != OK:
		return
	for k in profile.keys():
		profile[k] = cfg.get_value("profile", k, profile[k])


func save_profile() -> void:
	var cfg := ConfigFile.new()
	for k in profile.keys():
		cfg.set_value("profile", k, profile[k])
	cfg.save(PROFILE_PATH)
