class_name Remains
extends Node3D
## What is left where a diver died: a skeleton on the sea floor with the
## diver's tank, fins and mask beside it and tatters of the suit in the
## diver's colour. Stays for the rest of the dive. Decoration only (no
## collision), so it can never snag anyone.

const BONE := Color(0.84, 0.8, 0.68)

var suit_color := Color(0.2, 0.55, 1.0)
var display_name := ""


func _ready() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.cached("remains|" + suit_color.to_html(), func() -> ArrayMesh:
		return Remains.build_mesh(suit_color))
	mi.material_override = SeaLife.reef_mat(0.2)
	mi.visibility_range_end = 120.0
	add_child(mi)
	var tag := Label3D.new()
	tag.text = "✝ " + display_name
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position = Vector3(0, 0.7, 0)
	tag.font_size = 40
	tag.pixel_size = 0.004
	tag.modulate = suit_color.lightened(0.5)
	tag.modulate.a = 0.8
	tag.visibility_range_end = 14.0
	add_child(tag)


## Puts the remains on the ground below `pos` (sea floor or land), lying in a
## direction picked from `yaw`, tilted to the slope.
func settle(pos: Vector3, yaw: float, animate: bool = true) -> void:
	var start := pos
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.5, pos + Vector3.DOWN * 90.0)
	var skip: Array[RID] = []
	for d in get_tree().get_nodes_in_group("divers"):
		skip.append((d as CollisionObject3D).get_rid())
	q.exclude = skip
	var hit := space.intersect_ray(q)
	var up := Vector3.UP
	if not hit.is_empty():
		pos = hit.position
		up = (hit.normal as Vector3).lerp(Vector3.UP, 0.4).normalized()
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	fwd = (fwd - up * fwd.dot(up)).normalized()
	var right := up.cross(fwd).normalized()
	var target := Transform3D(Basis(right, up, fwd), pos + up * 0.02)
	if not animate:
		global_transform = target
		return
	# The body slumps over from upright and sinks to where it comes to rest,
	# a last breath bubbling up, then settles in a puff of silt.
	var from := Transform3D(target.basis.rotated(right, -1.25), start + Vector3(0, 0.25, 0))
	global_transform = from
	var drop := maxf(0.0, start.y - pos.y)
	var dur := clampf(0.7 + drop / 1.6, 0.7, 4.5)
	_breath()
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		var e := k * k * (3.0 - 2.0 * k)
		var t := from.interpolate_with(target, e)
		# A slow sway while it sinks.
		t.basis = t.basis.rotated(t.basis.z.normalized(), sin(k * PI * 2.0) * 0.18 * (1.0 - k))
		global_transform = t, 0.0, 1.0, dur)
	tw.tween_callback(_silt)


func _breath() -> void:
	var p := GPUParticles3D.new()
	p.amount = 30
	p.lifetime = 3.0
	p.one_shot = true
	p.explosiveness = 0.6
	p.position = Vector3(0, 0.3, -0.7)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 25.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.4
	pm.gravity = Vector3(0, 1.5, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.8
	p.process_material = pm
	p.draw_pass_1 = LootCrate._bubble_quad(0.07)
	p.top_level = true
	add_child(p)
	p.global_position = global_position + Vector3(0, 0.4, 0)
	p.emitting = true
	p.create_tween().tween_callback(p.queue_free).set_delay(4.0)


func _silt() -> void:
	var silt := GPUParticles3D.new()
	silt.amount = 9
	silt.lifetime = 3.5
	silt.one_shot = true
	silt.explosiveness = 0.85
	var sp := ParticleProcessMaterial.new()
	sp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	sp.emission_box_extents = Vector3(0.4, 0.05, 0.9)
	sp.direction = Vector3(0, 0.4, 0)
	sp.spread = 90.0
	sp.initial_velocity_min = 0.2
	sp.initial_velocity_max = 0.6
	sp.damping_min = 0.4
	sp.damping_max = 0.8
	sp.scale_min = 0.6
	sp.scale_max = 1.3
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.0))
	ramp.add_point(0.15, Color(1, 1, 1, 0.5))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = ramp
	sp.color_ramp = gt
	silt.process_material = sp
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	var mm := ShaderMaterial.new()
	mm.shader = preload("res://shaders/murk.gdshader")
	mm.set_shader_parameter("tint", Color(0.32, 0.3, 0.24))
	q.material = mm
	silt.draw_pass_1 = q
	add_child(silt)
	silt.emitting = true
	silt.create_tween().tween_callback(silt.queue_free).set_delay(4.5)


static func _bone(i: int) -> Color:
	return BONE.darkened(0.08 + 0.12 * fposmod(sin(float(i) * 12.9898) * 43758.5453, 1.0))


## Skeleton lying on its back, head towards -Z.
static func build_mesh(suit: Color) -> ArrayMesh:
	var st := MeshLib.begin()
	var n := 0
	# Skull: cranium, cheekbones, jaw; dark eye sockets and nose.
	MeshLib.sphere_into(st, Vector3(0, 0.11, -0.86), Vector3(0.085, 0.09, 0.105), _bone(n), 12, 8)
	MeshLib.sphere_into(st, Vector3(0, 0.08, -0.95), Vector3(0.06, 0.06, 0.05), _bone(n + 1), 10, 6)
	MeshLib.sphere_into(st, Vector3(0, 0.05, -0.99), Vector3(0.045, 0.03, 0.04), _bone(n + 2), 8, 5)
	for sx in [-1.0, 1.0]:
		MeshLib.sphere_into(st, Vector3(sx * 0.032, 0.155, -0.955), Vector3(0.024, 0.02, 0.022), Color(0.08, 0.07, 0.06), 8, 5)
	MeshLib.sphere_into(st, Vector3(0, 0.125, -0.99), Vector3(0.012, 0.012, 0.015), Color(0.08, 0.07, 0.06), 6, 4)
	# Spine with vertebrae.
	var spine: Array = []
	var sr: Array = []
	for i in 13:
		var z := lerpf(-0.76, 0.04, float(i) / 12.0)
		spine.append(Vector3(0, 0.05 + 0.012 * sin(float(i) * 0.6), z))
		sr.append(0.02)
		MeshLib.sphere_into(st, Vector3(0, 0.05, z), Vector3(0.03, 0.026, 0.022), _bone(i + 5), 6, 4)
	MeshLib.tube_into(st, spine, sr, 6, _bone(3))
	# Rib cage: arcs from the spine up and around, getting shorter lower down.
	for i in 9:
		var z := -0.64 + float(i) * 0.05
		var span := 1.0 - absf(float(i) - 2.5) * 0.08
		for sx in [-1.0, 1.0]:
			var pts := [Vector3(sx * 0.02, 0.05, z), Vector3(sx * 0.12 * span, 0.08, z + 0.015),
					Vector3(sx * 0.15 * span, 0.15, z + 0.035), Vector3(sx * 0.11 * span, 0.22, z + 0.05),
					Vector3(sx * 0.03, 0.245, z + 0.06)]
			if i >= 7:
				pts.resize(3)  # floating ribs
			MeshLib.tube_into(st, pts, [0.011, 0.011, 0.01, 0.009, 0.008].slice(0, pts.size()), 5, _bone(20 + i))
	MeshLib.box_into(st, Vector3(0, 0.25, -0.5), Vector3(0.022, 0.01, 0.13), _bone(40))
	# Collar bones, shoulder blades.
	for sx in [-1.0, 1.0]:
		MeshLib.tube_into(st, [Vector3(sx * 0.02, 0.2, -0.68), Vector3(sx * 0.1, 0.19, -0.7), Vector3(sx * 0.18, 0.13, -0.66)], [0.012, 0.012, 0.011], 5, _bone(41))
		MeshLib.sphere_into(st, Vector3(sx * 0.12, 0.04, -0.6), Vector3(0.07, 0.015, 0.08), _bone(42), 8, 4)
	# Pelvis.
	for sx in [-1.0, 1.0]:
		MeshLib.sphere_into(st, Vector3(sx * 0.08, 0.07, 0.08), Vector3(0.08, 0.04, 0.065), _bone(43), 10, 6)
	MeshLib.sphere_into(st, Vector3(0, 0.06, 0.13), Vector3(0.05, 0.03, 0.04), _bone(44), 8, 5)
	# Arms: one beside the body, one flung out.
	var arms := [[Vector3(0.19, 0.12, -0.65), Vector3(0.27, 0.05, -0.38), Vector3(0.3, 0.03, -0.1)],
			[Vector3(-0.19, 0.12, -0.65), Vector3(-0.42, 0.05, -0.72), Vector3(-0.62, 0.03, -0.86)]]
	for a: Array in arms:
		var p0: Vector3 = a[0]
		var p1: Vector3 = a[1]
		var p2: Vector3 = a[2]
		MeshLib.tube_into(st, [p0, p0.lerp(p1, 0.5), p1], [0.02, 0.016, 0.019], 6, _bone(45))
		MeshLib.sphere_into(st, p1, Vector3(0.022, 0.02, 0.022), _bone(46), 6, 4)
		var dir: Vector3 = (p2 - p1).normalized()
		var across := Vector3(-dir.z, 0, dir.x)
		for o: float in [-0.012, 0.012]:
			MeshLib.tube_into(st, [p1 + across * o, p2 + across * o], [0.011, 0.01], 5, _bone(47))
		for f in 4:
			var b: Vector3 = p2 + across * (float(f) - 1.5) * 0.017
			MeshLib.tube_into(st, [b, b + dir * 0.05 + across * (float(f) - 1.5) * 0.008, b + dir * 0.09 + Vector3(0, -0.01, 0)], [0.006, 0.005, 0.004], 4, _bone(48 + f))
	# Legs, slightly bent apart.
	for sx in [-1.0, 1.0]:
		var hip := Vector3(sx * 0.09, 0.06, 0.12)
		var knee := Vector3(sx * 0.14, 0.08, 0.55)
		var ankle := Vector3(sx * 0.17, 0.04, 0.95)
		MeshLib.tube_into(st, [hip, hip.lerp(knee, 0.5) + Vector3(0, 0.01, 0), knee], [0.026, 0.021, 0.024], 7, _bone(52))
		MeshLib.sphere_into(st, knee + Vector3(0, 0.02, 0), Vector3(0.028, 0.022, 0.026), _bone(53), 6, 4)
		MeshLib.tube_into(st, [knee, knee.lerp(ankle, 0.5), ankle], [0.02, 0.016, 0.018], 6, _bone(54))
	# Gear: the tank rolled to one side, valve and first stage.
	var metal := Color(0.55, 0.57, 0.58)
	var tank := [Vector3(-0.38, 0.1, -0.52), Vector3(-0.4, 0.1, -0.2), Vector3(-0.42, 0.1, 0.12)]
	MeshLib.tube_into(st, tank, [0.095, 0.095, 0.09], 12, suit.lerp(Color(0.9, 0.85, 0.2), 0.5).darkened(0.35), metal.darkened(0.3))
	MeshLib.tube_into(st, [Vector3(-0.38, 0.1, -0.52), Vector3(-0.375, 0.1, -0.62)], [0.025, 0.025], 6, metal)
	MeshLib.sphere_into(st, Vector3(-0.37, 0.12, -0.64), Vector3(0.035, 0.03, 0.03), metal.darkened(0.2), 6, 4)
	MeshLib.tube_into(st, [Vector3(-0.37, 0.12, -0.64), Vector3(-0.2, 0.08, -0.82), Vector3(-0.08, 0.06, -0.98)], [0.012, 0.012, 0.012], 5, Color(0.08, 0.08, 0.09))
	# Weight belt across the hips.
	MeshLib.box_into(st, Vector3(0, 0.045, 0.04), Vector3(0.2, 0.012, 0.03), Color(0.06, 0.06, 0.07))
	for bx in [-0.12, 0.12]:
		MeshLib.box_into(st, Vector3(bx, 0.06, 0.04), Vector3(0.035, 0.02, 0.04), Color(0.25, 0.26, 0.27))
	# Mask lying beside the skull.
	var mb := Basis(Vector3.UP, 0.6) * Basis(Vector3.RIGHT, -1.2)
	MeshLib.box_into(st, Vector3(0.24, 0.05, -0.96), Vector3(0.09, 0.05, 0.02), suit.darkened(0.3), mb)
	MeshLib.box_into(st, Vector3(0.24, 0.06, -0.955), Vector3(0.075, 0.04, 0.012), Color(0.15, 0.25, 0.3), mb)
	var mesh := MeshLib.finish(st)
	# Flat parts: fins and suit tatters, not smoothed.
	var fl := MeshLib.begin()
	var fin_col := suit.darkened(0.45)
	for sx in [-1.0, 1.0]:
		var a := Vector3(sx * 0.17, 0.03, 0.97)
		MeshLib.fin_into(fl, [a, a + Vector3(sx * 0.05, 0.01, -0.03), a + Vector3(sx * 0.13, 0.015, 0.5),
				a + Vector3(sx * 0.02, 0.02, 0.56), a + Vector3(-sx * 0.08, 0.015, 0.5), a + Vector3(-sx * 0.05, 0.01, -0.03)], fin_col, fin_col.darkened(0.3))
	var rag := suit.darkened(0.25)
	MeshLib.fin_into(fl, [Vector3(-0.15, 0.14, -0.56), Vector3(0.05, 0.27, -0.6), Vector3(0.17, 0.12, -0.5),
			Vector3(0.08, 0.2, -0.43), Vector3(-0.04, 0.23, -0.47)], rag, rag.darkened(0.3))
	MeshLib.fin_into(fl, [Vector3(0.08, 0.06, 0.2), Vector3(0.18, 0.09, 0.42), Vector3(0.12, 0.07, 0.5), Vector3(0.05, 0.05, 0.3)], rag, rag.darkened(0.4))
	MeshLib.fin_into(fl, [Vector3(-0.1, 0.08, 0.6), Vector3(-0.2, 0.09, 0.75), Vector3(-0.15, 0.05, 0.85), Vector3(-0.08, 0.06, 0.7)], rag, rag.darkened(0.4))
	fl.generate_normals()
	return fl.commit(mesh)
