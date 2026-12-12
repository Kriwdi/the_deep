class_name Urchin
extends Node3D
## Spiky sea urchin on the sea floor. Hurts on contact.

var _cooldown := 0.0


func _ready() -> void:
	var dark := BuildKit.mat(Color(0.18, 0.08, 0.25))
	BuildKit.mesh(self, BuildKit.low_poly_sphere(0.28, 6, 4), Vector3.ZERO, dark)
	for i in 14:
		var dir := Vector3(randf_range(-1, 1), randf_range(-0.2, 1), randf_range(-1, 1)).normalized()
		var spike := BuildKit.mesh(self, BuildKit.cylinder(0.0, 0.03, 0.6, 3), dir * 0.4, dark)
		var helper := Vector3.FORWARD if absf(dir.z) < 0.9 else Vector3.RIGHT
		var x := dir.cross(helper).normalized()
		spike.basis = Basis(x, dir, x.cross(dir))


func _process(delta: float) -> void:
	_cooldown -= delta
	if _cooldown > 0.0:
		return
	for d in BuildKit.divers_near(get_tree(), global_position, 1.1):
		var push: Vector3 = (d.global_position - global_position).normalized() * 4.0
		d.take_damage(7.0, push, "msg_urchin")
		_cooldown = 1.0
