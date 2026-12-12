extends Node
## Localization: every player-facing string lives in res://locale/<lang>.json.
## Use Loc.t("key") or Loc.t("key", [args]) — never hard-code text in scripts.

signal language_changed

## Languages that have a file. Planned (GDD 16): de, es, it, ru, pl.
const AVAILABLE := ["en", "hu"]

var current := "en"
var _strings: Dictionary = {}
var _fallback: Dictionary = {}


func _ready() -> void:
	_fallback = _load_file("en")
	var lang: String = GameState.settings.get("language", "")
	if lang == "":
		lang = OS.get_locale_language()
	if not lang in AVAILABLE:
		lang = "en"
	set_language(lang)


func _load_file(lang: String) -> Dictionary:
	var path := "res://locale/%s.json" % lang
	if not FileAccess.file_exists(path):
		push_warning("Missing language file: " + path)
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


func set_language(lang: String) -> void:
	current = lang
	_strings = _load_file(lang)
	GameState.settings["language"] = lang
	GameState.save_settings()
	language_changed.emit()


func cycle_language() -> void:
	var i := AVAILABLE.find(current)
	set_language(AVAILABLE[(i + 1) % AVAILABLE.size()])


func t(key: String, args: Array = []) -> String:
	var s := str(_strings.get(key, _fallback.get(key, key)))
	if not args.is_empty():
		s = s % args
	return s
