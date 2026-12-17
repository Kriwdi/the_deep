extends Node
## Global session state: dive seed, difficulty and persistent settings.

const SETTINGS_PATH := "user://settings.cfg"

const DIFFICULTIES := ["easy", "normal", "hard", "extreme"]
## Multipliers applied by the survival systems (GDD section 10).
const DIFFICULTY := {
	# oxygen/cold/strain/damage: multipliers on the survival systems;
	# station: % of tank per second at an air station; supply: extra (+) or
	# fewer (-) items in the start pack; loot: chance of an extra item per crate.
	"easy": {"oxygen": 0.75, "cold": 0.6, "strain": 0.6, "damage": 0.6, "station": 9.0, "supply": 2, "loot": 0.4},
	"normal": {"oxygen": 1.0, "cold": 1.0, "strain": 1.0, "damage": 1.0, "station": 6.0, "supply": 0, "loot": 0.2},
	"hard": {"oxygen": 1.2, "cold": 1.25, "strain": 1.2, "damage": 1.25, "station": 4.0, "supply": 0, "loot": 0.12},
	"extreme": {"oxygen": 1.4, "cold": 1.5, "strain": 1.4, "damage": 1.5, "station": 3.0, "supply": -1, "loot": 0.06},
}

var dive_seed: int = 0
var settings := {
	"language": "",
	"difficulty": "normal",
	"mouse_sensitivity": 0.0025,
	"volume": 0.8,
	"graphics": "high",
	"player_name": "",
	"last_ip": "127.0.0.1",
	"start_zone": 1,
	"route_picks": {},  # stage ("2".."4") -> world id or "auto" (Biome)
	"binds": {},
	"fov": 75.0,
	"music": 0.6,
	"invert_y": false,
	"head_motion": true,
	"fullscreen": false,
	"vsync": true,
	"render_scale": 1.0,
	"max_fps": 0,
	"show_fps": false,
}
var profile := {"coins": 0, "best_depth": 0.0, "dives": 0, "zones_completed": 0, "endings": "", "tips": ""}
## Difficulty of the running dive (set by the host for everyone).
var session_difficulty := ""
## The local diver's bag and flashlight charge, taken down to the next zone.
var carry := {}
## Depth samples of every diver over the whole run (Dive.sample_log), for the
## end-of-run graph: {t, zones: [[time, zone]], divers: {peer: track}}.
var run_log := {"t": 0.0, "zones": [], "divers": {}}
## This run's worlds: stage -> biome id (see Biome), from the dive data.
var route := {}

const PROFILE_PATH := "user://profile.cfg"
## Scanned textures and models ship in a separate pack next to the game, so a
## game update only has to replace the small main pack (see tools/build_installer.sh).
const ASSET_PACK := "DEEP_assets.pck"


func _init() -> void:
	# GameState is the first autoload: mount the asset pack before anything
	# loads a texture or model from assets/ph.
	if FileAccess.file_exists("res://assets/ph/CREDITS.json"):
		return  # running from the project folder, or the pack is already in
	var p := OS.get_executable_path().get_base_dir().path_join(ASSET_PACK)
	if not FileAccess.file_exists(p):
		push_error("missing " + p)
	elif not ProjectSettings.load_resource_pack(p, false):
		push_error("could not load " + p)


func _ready() -> void:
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


## Which zone a new dive starts in (the menu lets players pick any zone that
## is built, so the deeper zones can be played without the ones before).
func start_zone() -> int:
	return clampi(int(settings.get("start_zone", 1)), 1, Zone.LAST_ZONE)


func cycle_start_zone() -> void:
	settings["start_zone"] = start_zone() % Zone.LAST_ZONE + 1
	save_settings()


## The host's pick for a stage's world: auto (the seed decides) or one of
## the stage's worlds (Biome.STAGES).
func route_pick(stage: int) -> String:
	var picks: Dictionary = settings.get("route_picks", {})
	return str(picks.get(str(stage), "auto"))


func cycle_route(stage: int) -> void:
	var opts: Array = ["auto"] + Array(Biome.STAGES[stage])
	var picks: Dictionary = settings.get("route_picks", {}).duplicate()
	picks[str(stage)] = opts[(opts.find(route_pick(stage)) + 1) % opts.size()]
	settings["route_picks"] = picks
	save_settings()


func set_difficulty(id: String) -> void:
	if DIFFICULTY.has(id):
		settings["difficulty"] = id
		save_settings()


## Short lines for the planner's difficulty card: what changes against Normal.
func diff_lines(id: String) -> Array[String]:
	var d: Dictionary = DIFFICULTY[id]
	var out: Array[String] = []
	out.append(Loc.t("diff_line_air", [roundi(float(d.oxygen) * 100.0)]))
	out.append(Loc.t("diff_line_cold", [roundi(float(d.cold) * 100.0)]))
	out.append(Loc.t("diff_line_damage", [roundi(float(d.damage) * 100.0)]))
	out.append(Loc.t("diff_line_station", [roundi(float(d.station) * 10.0)]))
	out.append(Loc.t("diff_line_supply_" + ("more" if int(d.supply) > 0 else "less" if int(d.supply) < 0 else "std")))
	return out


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


## Endings are collectible (GDD 12.3): remember which ones were seen.
func record_ending(id: String) -> void:
	var seen := String(profile.get("endings", "")).split(",", false)
	if not id in seen:
		seen.append(id)
		profile["endings"] = ",".join(seen)
		save_profile()


func endings_seen() -> int:
	return String(profile.get("endings", "")).split(",", false).size()


func save_profile() -> void:
	var cfg := ConfigFile.new()
	for k in profile.keys():
		cfg.set_value("profile", k, profile[k])
	cfg.save(PROFILE_PATH)
