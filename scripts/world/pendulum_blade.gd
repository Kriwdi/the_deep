class_name PendulumBlade
extends Node3D
## A temple trap: a heavy bronze crescent on a long rod, hung from the
## ceiling of a corridor and swinging across it on the shared clock (every
## peer sees the same blade in the same place). It cuts hard and throws the
## diver along its swing. Time the crossing: dart through as it rises away.
## The node sits at the pivot; local X is across the corridor.

const HALF := 1.7      # half the crescent's width (along the swing)
const REACH := 0.95    # how close to the edge still cuts
const DAMAGE := 28.0

var length := 7.0
var amp := 1.05        # radians either side
var phase := 0.0
var brisk := 1.0       # deeper in the gallery the blades swing faster
var lever: TrapLever   # jams this blade while pulled
var _period := 5.0
var _arm: Node3D
var _cool := 0.0
var _last_side := 0.0


func _ready() -> void:
	Logbook.tag(self, "pendulum")
	_period = TAU * sqrt(length / 9.8) * 0.75 / brisk  # brisker than real
	_arm = Node3D.new()
	add_child(_arm)
	var st := MeshLib.begin()
	var bronze := Color(0.55, 0.42, 0.22)
	MeshLib.tube_into(st, [Vector3.ZERO, Vector3(0, -length + 0.4, 0)], [0.09, 0.09], 6, bronze.darkened(0.3))
	MeshLib.sphere_into(st, Vector3.ZERO, Vector3.ONE * 0.3, bronze.darkened(0.2), 8, 4)
	# The crescent: a curved fan of thin plates, sharp edge down.
	var n := 17
	for i in n:
		var t := float(i) / (n - 1) * 2.0 - 1.0
		var x := t * HALF
		var y := -length - 0.45 * (1.0 - t * t)
		var b := Basis(Vector3(0, 0, 1), -t * 0.5)
		MeshLib.box_into(st, Vector3(x, y + 0.25, 0), Vector3(HALF / n + 0.04, 0.32, 0.04), bronze.lerp(Color(0.8, 0.72, 0.5), 0.3 + 0.2 * absf(t)), b)
	MeshLib.box_into(st, Vector3(0, -length + 0.5, 0), Vector3(0.35, 0.25, 0.12), bronze)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, false)
	mi.material_override = SeaLife.textured_mat("rusty_metal_02", "", 0.5, 0.35, 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 120.0
	_arm.add_child(mi)
	# A ceiling mount.
	var mount := MeshLib.begin()
	MeshLib.box_into(mount, Vector3(0, 0.3, 0), Vector3(0.6, 0.3, 0.5), Color(0.5, 0.48, 0.42))
	var mm := MeshInstance3D.new()
	mm.mesh = MeshLib.finish(mount, false)
	mm.material_override = LostCity.stone_mat()
	add_child(mm)


func _angle(t: float) -> float:
	return amp * sin(TAU * t / _period + phase)


## The blade's edge (two ends) in world space.
func edge() -> Array:
	var b := global_transform.basis * Basis(Vector3(0, 0, 1), _arm.rotation.z)
	var c := global_position + b * Vector3(0, -length - 0.2, 0)
	var tan := b * Vector3(1, 0, 0)
	return [c - tan * HALF, c + tan * HALF]


func _process(delta: float) -> void:
	var now := WorldBuilder.clock(get_tree())
	var t := lever.time(now) if lever else now
	var a := _angle(t)
	_arm.rotation.z = a
	var side := signf(a)
	var d := WorldBuilder.local_diver(get_tree())
	if d != null and side != _last_side and d.global_position.distance_to(global_position) < length + 10.0:
		Sfx.play_at("stroke", global_position + global_transform.basis * Vector3(0, -length, 0), -4.0, 0.5, 6.0, 40.0)
	_last_side = side
	_cool -= delta
	if d == null or d.dead or _cool > 0.0 or (lever and lever.jammed(now)):
		return
	var e := edge()
	var p := d.global_position + Vector3(0, 0.4, 0)
	var q := Geometry3D.get_closest_point_to_segment(p, e[0], e[1])
	if p.distance_to(q) > REACH:
		return
	_cool = 1.2
	var swing := global_transform.basis * Vector3(cos(a), sin(a), 0) * signf(cos(TAU * t / _period + phase))
	d.take_damage(DAMAGE, swing.normalized() * 7.0, "msg_pendulum")
