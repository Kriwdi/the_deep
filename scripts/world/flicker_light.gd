class_name FlickerLight
extends OmniLight3D
## An old lamp: a soft, uneven glow that wavers a little, now and then
## dimming for a moment (never a hard strobe: that read as the screen
## flickering).

var _t := 0.0
var _base := 1.0
var _goal := 1.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_base = light_energy
	_rng.seed = hash(name)
	shadow_enabled = false


func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		var r := _rng.randf()
		if r < 0.05:
			_goal = 0.45  # a brief dip
			_t = _rng.randf_range(0.12, 0.3)
		else:
			_goal = _rng.randf_range(0.82, 1.0)
			_t = _rng.randf_range(0.25, 0.9)
	light_energy = lerpf(light_energy, _base * _goal, 1.0 - exp(-10.0 * delta))
