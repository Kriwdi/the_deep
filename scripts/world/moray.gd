class_name Moray
extends Node3D
## A moray eel in a hole in the rock (GDD 4: Zone 1 hazards). It sways in
## its hole and lunges at divers who come too close in front of it.
## Faces -Z (out of the wall), like look_at.

const REACH := 2.6
const DAMAGE := 14.0

var _eel: Node3D
var _jaw: Node3D
var _t := 0.0
var _lunge := 0.0
var _cooldown := 0.0


func _ready() -> void:
	_t = float(hash(str(position))) * 0.001
	# Dark hole ringed with rough rock.
	var hole := SphereMesh.new()
	hole.radius = 0.55
	hole.height = 0.7
	BuildKit.mesh(self, hole, Vector3(0, 0, 0.25), BuildKit.mat(Color(0.02, 0.02, 0.025)), Vector3.ZERO, Vector3(1, 1, 0.6))
	var rim := TorusMesh.new()
	rim.inner_radius = 0.45
	rim.outer_radius = 0.85
	rim.rings = 10
	rim.ring_segments = 6
	BuildKit.mesh(self, rim, Vector3(0, 0, -0.02), Assets.surface("rock_face_03", 1.5, Color(0.6, 0.6, 0.58)),
			Vector3(PI / 2, 0, 0), Vector3(1, 0.7, 1))
	_eel = Node3D.new()
	add_child(_eel)
	var mat := SeaLife.creature_mat(0, {"amp": 0.0, "sheen": 0.25})
	var body := MeshInstance3D.new()
	body.mesh = MeshLib.cached("moray_body", func() -> ArrayMesh:
		var st := MeshLib.begin()
		var pts := []
		var radii := []
		for i in 12:
			var k := i / 11.0
			pts.append(Vector3(sin(k * 3.0) * 0.06, 0, 1.6 - k * 1.6))
			radii.append(lerpf(0.11, 0.13, sin(k * PI)) * (1.0 - k * 0.1))
		MeshLib.tube_into(st, pts, radii, 10, Color(0.22, 0.28, 0.12), Color(0.36, 0.4, 0.16), false)
		# Spotted skin.
		var rng := RandomNumberGenerator.new()
		rng.seed = 41
		for i in 40:
			var z := rng.randf_range(0.05, 1.5)
			var a := rng.randf() * TAU
			MeshLib.sphere_into(st, Vector3(cos(a) * 0.115, sin(a) * 0.115, z), Vector3(0.03, 0.03, 0.03), Color(0.75, 0.7, 0.4), 5, 3)
		# Head with dorsal fin ridge.
		MeshLib.sphere_into(st, Vector3(0, 0.0, -0.06), Vector3(0.12, 0.12, 0.2), Color(0.3, 0.34, 0.14), 12, 7)
		for i in 8:
			MeshLib.fin_into(st, [Vector3(0, 0.1, i * 0.18), Vector3(0, 0.17, i * 0.18 + 0.09), Vector3(0, 0.1, i * 0.18 + 0.2)], Color(0.3, 0.32, 0.14))
		MeshLib.sphere_into(st, Vector3(0.07, 0.06, -0.14), Vector3(0.025, 0.025, 0.025), Color(0.85, 0.8, 0.3), 6, 4)
		MeshLib.sphere_into(st, Vector3(-0.07, 0.06, -0.14), Vector3(0.025, 0.025, 0.025), Color(0.85, 0.8, 0.3), 6, 4)
		return MeshLib.finish(st, true))
	body.material_override = mat
	_eel.add_child(body)
	_jaw = Node3D.new()
	_jaw.position = Vector3(0, -0.04, -0.02)
	_eel.add_child(_jaw)
	var jaw := MeshInstance3D.new()
	jaw.mesh = MeshLib.cached("moray_jaw", func() -> ArrayMesh:
		var st := MeshLib.begin()
		MeshLib.sphere_into(st, Vector3(0, -0.02, -0.1), Vector3(0.09, 0.05, 0.17), Color(0.4, 0.42, 0.2), 10, 5)
		return MeshLib.finish(st, true))
	jaw.material_override = mat
	_jaw.add_child(jaw)


func _process(delta: float) -> void:
	_t += delta
	_cooldown = maxf(0.0, _cooldown - delta)
	# Idle: head out of the hole, swaying, mouth opening and closing (breathing).
	var out := 0.35 + sin(_t * 0.7) * 0.12
	if _lunge > 0.0:
		_lunge = maxf(0.0, _lunge - delta)
		var k := sin((1.0 - _lunge / 0.7) * PI)
		out += k * (REACH - 0.6)
		_jaw.rotation.x = 0.5 * k
	else:
		_jaw.rotation.x = (sin(_t * 2.2) * 0.5 + 0.5) * 0.25
	_eel.position = Vector3(sin(_t * 1.3) * 0.05, sin(_t * 0.9) * 0.04, 0.9 - out - 0.6)
	_eel.rotation.y = sin(_t * 1.1) * 0.25
	if _cooldown > 0.0:
		return
	var fwd := -global_transform.basis.z
	for d in BuildKit.divers_near(get_tree(), global_position, REACH + 0.4):
		var to: Vector3 = d.global_position - global_position
		if fwd.dot(to.normalized()) < 0.35:
			continue
		_lunge = 0.7
		_cooldown = 3.5
		d.take_damage(DAMAGE, fwd * 5.0, "msg_moray")
		break
