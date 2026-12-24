class_name Jellyfish
extends Node3D
## Drifting translucent jellyfish. Touching it stings (GDD 4: Zone 1 hazards).

const STING_RADIUS := 1.3
const STING_DAMAGE := 12.0

var phase := 0.0   # set by the zone from the seed, so every peer agrees
var drift := 2.0
var hue := 0.85
var _t := 0.0
var _base := Vector3.ZERO
var _cooldown := 0.0
var _glow: OmniLight3D
var _mat: ShaderMaterial


func _ready() -> void:
	Bodies.add(self, 0.7)
	Logbook.tag(self, "jelly")
	_base = position
	var mi := MeshInstance3D.new()
	mi.mesh = SeaLife.jelly_mesh(int(phase) % 3)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/jelly.gdshader")
	m.set_shader_parameter("tint", Color.from_hsv(hue, 0.45, 1.0))
	m.set_shader_parameter("phase", phase)
	mi.material_override = m
	_mat = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var glow := OmniLight3D.new()
	glow.light_color = Color.from_hsv(hue, 0.5, 1.0)
	glow.light_energy = 0.5
	glow.omni_range = 2.5
	glow.shadow_enabled = false
	add_child(glow)
	_glow = glow


func _process(delta: float) -> void:
	# Shared wall clock: all players see the jellyfish in the same place.
	_t = fmod(Time.get_unix_time_from_system(), 100000.0) + phase
	# Each squeeze of the bell (jelly shader, engine clock) jets it up a
	# little; between squeezes it sinks back and its bell sways.
	var pulse_t := Time.get_ticks_msec() * 0.001 * 2.6 + phase
	var jet := sin(pulse_t - 0.9) * 0.09
	position = _base + Vector3(cos(_t * 0.25) * drift, sin(_t * 0.37) * 0.6 + jet, sin(_t * 0.25) * drift)
	rotation.x = sin(_t * 0.31 + phase) * 0.12
	rotation.z = cos(_t * 0.27 + phase * 1.3) * 0.12
	_cooldown -= delta
	var centre := global_position + Vector3(0, -0.4, 0)
	# It lights up as a diver drifts close: a warning before the sting.
	var near := INF
	var ld := WorldBuilder.local_diver(get_tree())
	if ld and not ld.dead:
		near = ld.global_position.distance_to(centre)
	var warn := clampf(1.0 - (near - STING_RADIUS) / 3.0, 0.0, 1.0)
	_glow.light_energy = 0.5 + warn * (2.0 + 0.6 * sin(_t * 12.0))
	_glow.omni_range = 2.5 + warn * 2.0
	if _cooldown > 0.0:
		return
	for d in BuildKit.divers_near(get_tree(), centre, STING_RADIUS):
		var push: Vector3 = (d.global_position - centre).normalized() * 5.0
		d.take_damage(STING_DAMAGE, push, "msg_sting")
		Sfx.play_at("zap", centre, 0.0, 1.0, 4.0)
		_cooldown = 1.2
