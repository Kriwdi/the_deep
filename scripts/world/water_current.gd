class_name WaterCurrent
extends Node3D
## A box of moving water that pushes divers (GDD 8: strong currents).

var size := Vector3(12, 8, 30)
var force := Vector3(5, 0, 0)  # world-space acceleration
var streaks := 90
var _pm: ParticleProcessMaterial


func _ready() -> void:
	var p := GPUParticles3D.new()
	p.amount = streaks
	p.lifetime = 4.0
	p.visibility_aabb = AABB(-size, size * 2.0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = size * 0.5
	_pm = pm
	pm.direction = force.normalized()
	pm.spread = 4.0
	pm.initial_velocity_min = force.length() * 0.6
	pm.initial_velocity_max = force.length() * 1.0
	pm.gravity = Vector3.ZERO
	p.process_material = pm
	var streak := BoxMesh.new()
	streak.size = Vector3(0.03, 0.03, 0.6)
	p.draw_pass_1 = streak
	var m := BuildKit.mat(Color(0.85, 0.95, 1.0), 0.3, 0.35)
	streak.material = m
	# Streaks should point along the flow.
	pm.particle_flag_align_y = false
	add_child(p)
	p.rotation = Vector3.ZERO
	_orient.call_deferred()


## The box may be rotated after _ready; particle directions are local.
func _orient() -> void:
	if is_inside_tree():
		_pm.direction = (global_transform.basis.inverse() * force).normalized()


func contains(p: Vector3) -> bool:
	var l := to_local(p)
	return absf(l.x) <= size.x * 0.5 and absf(l.y) <= size.y * 0.5 and absf(l.z) <= size.z * 0.5
