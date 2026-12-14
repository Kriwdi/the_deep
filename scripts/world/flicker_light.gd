class_name FlickerLight
extends OmniLight3D
## A failing lamp: mostly on, with short random dropouts and buzzing.

var _t := 0.0
var _base := 1.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_base = light_energy
	_rng.seed = hash(name)
	shadow_enabled = false


func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = _rng.randf_range(0.04, 0.5)
		var r := _rng.randf()
		light_energy = _base * (0.05 if r < 0.18 else (0.5 if r < 0.3 else 1.0))
