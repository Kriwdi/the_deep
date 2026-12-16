class_name ThermalVent
extends Node3D
## A black smoker (Zone 4): a mineral chimney belching scalding, black water.
## The plume above it burns divers who swim into it (owner-applied damage),
## but the water around it is warm (a warm patch in Zone.cold_spots).

const PLUME_R := 1.4
const PLUME_H := 9.0
const DAMAGE := 9.0
const TICK := 0.5

var height := 3.0
var zone: Zone
var seed_value := 0
var _tick := 0.0


func _ready() -> void:
	Logbook.tag(self, "vent")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := MeshLib.begin()
	var pts: Array = []
	var radii: Array = []
	var n := 7
	for i in n:
		var t := float(i) / (n - 1)
		pts.append(Vector3(sin(t * 4.0 + seed_value) * 0.15, -0.6 + (height + 0.6) * t, cos(t * 3.0 + seed_value) * 0.15))
		radii.append(lerpf(1.1, 0.35, t) * rng.randf_range(0.85, 1.15))
	MeshLib.tube_into(st, pts, radii, 9, Color(0.16, 0.14, 0.13), Color(0.55, 0.42, 0.22))
	# Knobbly growths and a crust of pale vent shrimp near the top.
	for k in 8:
		var t2 := rng.randf_range(0.1, 0.8)
		var a := rng.randf() * TAU
		var r: float = lerpf(1.1, 0.35, t2)
		MeshLib.sphere_into(st, Vector3(cos(a) * r, -0.6 + (height + 0.6) * t2, sin(a) * r),
				Vector3.ONE * rng.randf_range(0.2, 0.45), Color(0.2, 0.17, 0.15), 6, 4)
	for k in 30:
		var a2 := rng.randf() * TAU
		var y := height * rng.randf_range(0.55, 0.9)
		var r2: float = lerpf(1.1, 0.35, (y + 0.6) / (height + 0.6)) + 0.03
		MeshLib.sphere_into(st, Vector3(cos(a2) * r2, y, sin(a2) * r2), Vector3(0.05, 0.03, 0.08), Color(0.85, 0.8, 0.72), 4, 2)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	mi.material_override = SeaLife.reef_mat(0.3)
	mi.visibility_range_end = 120.0
	add_child(mi)
	# A glowing throat.
	BuildKit.mesh(self, BuildKit.cylinder(0.25, 0.25, 0.08, 8), Vector3(0, height + 0.02, 0), BuildKit.mat(Color(1.0, 0.45, 0.12), 3.0))
	# Glowing cracks: thin seams of hot mineral running up the chimney.
	var cr := MeshLib.begin()
	for k in 7:
		var a3 := rng.randf() * TAU
		var y0 := rng.randf_range(height * 0.15, height * 0.6)
		var y1 := minf(height * 0.95, y0 + rng.randf_range(0.8, 1.8))
		var seam: Array = []
		var sr: Array = []
		for j in 4:
			var yy := lerpf(y0, y1, j / 3.0)
			# Follow the chimney's own (jittered) radius at this height.
			var ft := clampf((yy + 0.6) / (height + 0.6), 0.0, 1.0) * (n - 1)
			var fi := mini(int(ft), n - 2)
			var rr: float = lerpf(float(radii[fi]), float(radii[fi + 1]), ft - fi) + 0.1
			var aa := a3 + sin(j * 1.7 + k) * 0.25
			seam.append(Vector3(cos(aa) * rr, yy, sin(aa) * rr))
			sr.append(0.035)
		MeshLib.tube_into(cr, seam, sr, 4, Color(1.0, 0.45, 0.1))
	var cmi := MeshInstance3D.new()
	cmi.mesh = MeshLib.finish(cr, true)
	cmi.material_override = BuildKit.mat(Color(1.0, 0.42, 0.1), 2.5)
	cmi.visibility_range_end = 90.0
	add_child(cmi)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.5, 0.2)
	glow.light_energy = 2.2
	glow.omni_range = 11.0
	glow.position = Vector3(0, height + 0.6, 0)
	add_child(glow)
	add_child(_plume())
	add_child(_embers())
	# The chimney is solid (round), the plume is not.
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.8
	cap.height = height + 1.0
	cs.shape = cap
	cs.position = Vector3(0, height * 0.5, 0)
	body.add_child(cs)
	add_child(body)


func _plume() -> GPUParticles3D:
	var g := GPUParticles3D.new()
	g.amount = 28
	g.lifetime = 5.0
	g.preprocess = 5.0
	g.position = Vector3(0, height, 0)
	g.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, PLUME_H + 4.0, 8))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.2
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 12.0
	pm.initial_velocity_min = 1.4
	pm.initial_velocity_max = 2.2
	pm.damping_min = 0.15
	pm.damping_max = 0.3
	pm.scale_min = 0.6
	pm.scale_max = 1.0
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.4))
	sc.add_point(Vector2(1, 2.4))
	var ct := CurveTexture.new()
	ct.curve = sc
	pm.scale_curve = ct
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.9))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = ramp
	pm.color_ramp = gt
	g.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(1.2, 1.2)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/murk.gdshader")
	m.set_shader_parameter("tint", Color(0.05, 0.045, 0.04))
	q.material = m
	g.draw_pass_1 = q
	return g


## Hot sparks of mineral rising in the plume: they show where it burns.
func _embers() -> GPUParticles3D:
	var g := GPUParticles3D.new()
	g.amount = 24
	g.lifetime = 3.0
	g.preprocess = 3.0
	g.position = Vector3(0, height, 0)
	g.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, PLUME_H + 2.0, 6))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.3
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 15.0
	pm.initial_velocity_min = 1.5
	pm.initial_velocity_max = 3.0
	pm.damping_min = 0.2
	pm.damping_max = 0.4
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.7, 0.3, 1.0))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.8, 0.15, 0.05, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = ramp
	pm.color_ramp = gt
	g.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.07)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1.0, 0.6, 0.25)
	q.material = m
	g.draw_pass_1 = q
	g.visibility_range_end = 60.0
	return g


## Is p inside the scalding plume?
func in_plume(p: Vector3) -> bool:
	var l := to_local(p)
	return l.y > height - 0.3 and l.y < height + PLUME_H and Vector2(l.x, l.z).length() < PLUME_R + (l.y - height) * 0.08


func _physics_process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = TICK
	for d in get_tree().get_nodes_in_group("divers"):
		var dv := d as Diver
		if dv and dv.is_local and not dv.dead and in_plume(dv.global_position):
			var out := Vector3(dv.global_position.x - global_position.x, 0, dv.global_position.z - global_position.z).normalized()
			dv.take_damage(DAMAGE, out * 3.0, "msg_vent")
