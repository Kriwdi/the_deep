class_name SinkMud
extends Node3D
## Grave silt (Lake of the Dead): a patch of black, glossy ooze on the lake
## floor. A diver who swims low over it is sucked down and held: strokes
## barely move, stamina drains, and only swimming straight up breaks free.
## It does no harm by itself, but it holds you where the wisps drift.

const HOLD := 1.8      # how high over the floor it still grips
const PULL := 7.0
const DRAG := 3.0
const STAMINA := 9.0

var zone: Zone
var radius := 4.0
var seed_value := 0
var _msg := false


func _ready() -> void:
	Logbook.tag(self, "sink_mud")
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	var st := MeshLib.begin()
	for k in 18:
		var a := r.randf() * TAU
		var d := sqrt(r.randf()) * radius * 0.85
		var q := Vector3(cos(a) * d, 0, sin(a) * d)
		if zone:
			q.y = zone.floor_height(global_position.x + q.x, global_position.z + q.z) - global_position.y + 0.02
		MeshLib.sphere_into(st, q, Vector3(r.randf_range(0.8, 1.6), 0.07, r.randf_range(0.8, 1.6)), Color(0.04, 0.05, 0.05), 7, 3)
	for k in 6:
		var a2 := r.randf() * TAU
		var d2 := r.randf() * radius * 0.7
		var q2 := Vector3(cos(a2) * d2, 0, sin(a2) * d2)
		if zone:
			q2.y = zone.floor_height(global_position.x + q2.x, global_position.z + q2.z) - global_position.y + 0.06
		MeshLib.sphere_into(st, q2, Vector3(0.18, 0.1, 0.18), Color(0.12, 0.13, 0.11), 6, 3)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.05
	m.metallic_specular = 0.9
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 90.0
	add_child(mi)
	var bub := GPUParticles3D.new()
	bub.amount = 6
	bub.lifetime = 4.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(radius * 0.6, 0.05, radius * 0.6)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 10.0
	pm.initial_velocity_min = 0.3
	pm.initial_velocity_max = 0.7
	pm.gravity = Vector3.ZERO
	bub.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.08, 0.08)
	var bm := ShaderMaterial.new()
	bm.shader = preload("res://shaders/bubble.gdshader")
	qm.material = bm
	bub.draw_pass_1 = qm
	bub.visibility_aabb = AABB(Vector3(-radius, -1, -radius), Vector3(radius * 2.0, 6, radius * 2.0))
	add_child(bub)


func _process(delta: float) -> void:
	var d := WorldBuilder.local_diver(get_tree())
	if d == null or d.dead or not d.underwater:
		return
	var rel := d.global_position - global_position
	if Vector2(rel.x, rel.z).length() > radius:
		_msg = false
		return
	var fy := zone.floor_height(d.global_position.x, d.global_position.z) if zone else global_position.y
	if d.global_position.y - fy > HOLD:
		_msg = false
		return
	if not _msg:
		_msg = true
		d.message.emit(Loc.t("msg_mud"))
	# Down and held; swimming straight up still gets out.
	d.velocity.y -= PULL * delta * (0.4 if d.velocity.y > 1.5 else 1.0)
	var k := clampf(1.0 - DRAG * delta, 0.0, 1.0)
	d.velocity.x *= k
	d.velocity.z *= k
	d.stamina = maxf(0.0, d.stamina - STAMINA * delta)
