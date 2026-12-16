class_name Urchin
extends Node3D
## Spiky sea urchin on the sea floor. Hurts on contact.

var _cooldown := 0.0


func _ready() -> void:
	Logbook.tag(self, "urchin")
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.cached("urchin2", _build)
	# Spines sway a little in the swell (creature shader, upward sway).
	mi.material_override = SeaLife.creature_mat(2, {"amp": 0.04, "speed": 1.1, "height": 0.7, "sheen": 0.5})
	mi.rotation.y = float(hash(str(position)) % 628) * 0.01
	add_child(mi)


## A long-spined urchin: a ridged dark test with tube feet, and about 150
## banded spines spread evenly over it (longest around the equator).
static func _build() -> ArrayMesh:
	var st := MeshLib.begin()
	var body := Color(0.12, 0.04, 0.16)
	MeshLib.sphere_into(st, Vector3(0, 0.12, 0), Vector3(0.22, 0.15, 0.22), body, 16, 9)
	# Five pale ambulacral bands from the top.
	for k in 5:
		var a := TAU * k / 5.0
		var pts: Array = []
		for i in 6:
			var e := float(i) / 5.0 * 1.3
			pts.append(Vector3(cos(a) * sin(e) * 0.225, 0.12 + cos(e) * 0.155, sin(a) * sin(e) * 0.225))
		MeshLib.tube_into(st, pts, [0.012, 0.014, 0.014, 0.014, 0.012, 0.01], 4, Color(0.38, 0.3, 0.42))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var n := 150
	for i in n:
		# Fibonacci sphere, upper part only.
		var y := 1.0 - float(i) / float(n - 1) * 1.15
		var r := sqrt(maxf(0.0, 1.0 - y * y))
		var th := float(i) * 2.39996
		var dir := Vector3(cos(th) * r, y, sin(th) * r).normalized()
		var root := Vector3(0, 0.12, 0) + dir * Vector3(0.21, 0.14, 0.21)
		var l := lerpf(0.25, 0.6, 1.0 - absf(y)) * rng.randf_range(0.8, 1.15)
		var bend := Vector3(rng.randf_range(-0.04, 0.04), 0, rng.randf_range(-0.04, 0.04))
		var mid := root + dir * l * 0.5 + bend
		var tip := root + dir * l + bend * 2.0
		var band := Color(0.22, 0.08, 0.28) if i % 3 else Color(0.5, 0.42, 0.55)
		MeshLib.tube_into(st, [root, mid, tip], [0.012, 0.007, 0.0015], 4, band, Color(0.75, 0.6, 0.85), false)
	# Tube feet around the base.
	for i in 24:
		var a := TAU * i / 24.0
		var b := Vector3(cos(a) * 0.2, 0.02, sin(a) * 0.2)
		MeshLib.sphere_into(st, b, Vector3(0.012, 0.016, 0.012), Color(0.75, 0.55, 0.7), 4, 3)
	return MeshLib.finish(st, true)


func _process(delta: float) -> void:
	_cooldown -= delta
	if _cooldown > 0.0:
		return
	for d in BuildKit.divers_near(get_tree(), global_position, 1.1):
		var push: Vector3 = (d.global_position - global_position).normalized() * 4.0
		d.take_damage(7.0, push, "msg_urchin")
		_cooldown = 1.0
