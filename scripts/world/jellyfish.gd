class_name Jellyfish
extends Node3D
## Drifting jellyfish. Touching it stings (GDD 4: Zone 1 hazards).

const STING_RADIUS := 1.3
const STING_DAMAGE := 12.0

var phase := 0.0   # set by the zone from the seed, so every peer agrees
var drift := 2.0
var hue := 0.85
var _t := 0.0
var _base := Vector3.ZERO
var _cooldown := 0.0
var _bell: MeshInstance3D


func _ready() -> void:
	_base = position
	var c := Color.from_hsv(hue, 0.45, 1.0)
	var bell := SphereMesh.new()
	bell.radius = 0.5
	bell.height = 0.5
	bell.is_hemisphere = true
	bell.radial_segments = 10
	bell.rings = 4
	_bell = BuildKit.mesh(self, bell, Vector3.ZERO, BuildKit.mat(c, 0.7, 0.75))
	for i in 6:
		var a := TAU * i / 6.0
		var len := 0.8 + 0.6 * fposmod(phase * (i + 1) * 0.37, 1.0)
		BuildKit.mesh(self, BuildKit.cylinder(0.02, 0.01, len, 3),
				Vector3(cos(a) * 0.3, -len * 0.5, sin(a) * 0.3), BuildKit.mat(c, 0.5, 0.6))


func _process(delta: float) -> void:
	# Shared wall clock: all players see the jellyfish in the same place.
	_t = fmod(Time.get_unix_time_from_system(), 100000.0) + phase
	position = _base + Vector3(cos(_t * 0.25) * drift, sin(_t * 1.1) * 0.6, sin(_t * 0.25) * drift)
	var pulse := sin(_t * 3.0) * 0.12
	_bell.scale = Vector3(1.0 + pulse, 1.0 - pulse, 1.0 + pulse)
	_cooldown -= delta
	if _cooldown > 0.0:
		return
	var centre := global_position + Vector3(0, -0.4, 0)
	for d in BuildKit.divers_near(get_tree(), centre, STING_RADIUS):
		var push: Vector3 = (d.global_position - centre).normalized() * 5.0
		d.take_damage(STING_DAMAGE, push, "msg_sting")
		_cooldown = 1.2
