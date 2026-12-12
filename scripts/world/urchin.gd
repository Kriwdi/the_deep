class_name Urchin
extends Node3D
## Spiky sea urchin on the sea floor. Hurts on contact.

var _cooldown := 0.0


func _ready() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.cached("urchin", func() -> ArrayMesh:
		var st := MeshLib.begin()
		var body := Color(0.16, 0.06, 0.22)
		MeshLib.sphere_into(st, Vector3.ZERO, Vector3(0.24, 0.18, 0.24), body, 12, 7)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for i in 70:
			var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.1, 1), rng.randf_range(-1, 1)).normalized()
			var l := rng.randf_range(0.35, 0.6)
			MeshLib.tube_into(st, [dir * 0.2 * Vector3(1, 0.75, 1), dir * (0.2 + l)], [0.014, 0.002], 3, body, Color(0.5, 0.25, 0.6), false)
		return MeshLib.finish(st, true))
	mi.material_override = SeaLife.reef_mat(0.1)
	add_child(mi)


func _process(delta: float) -> void:
	_cooldown -= delta
	if _cooldown > 0.0:
		return
	for d in BuildKit.divers_near(get_tree(), global_position, 1.1):
		var push: Vector3 = (d.global_position - global_position).normalized() * 4.0
		d.take_damage(7.0, push, "msg_urchin")
		_cooldown = 1.0
