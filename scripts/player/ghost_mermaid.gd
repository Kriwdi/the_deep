class_name GhostMermaid
extends Node3D
## A fallen diver's spirit, shown to the rest of the team as a translucent
## mermaid. It is tied to the living diver its owner is watching and floats
## where the owner's view comes from (opposite to where they look), facing
## the diver it follows. Built in code: lofted body and tail, hair strands,
## arms and a crescent fluke, drawn with shaders/ghost.gdshader.

var tint := Color(0.5, 0.9, 1.0)
var shown := false
var _mi: MeshInstance3D
var _mat: ShaderMaterial
var _light: OmniLight3D
var _motes: GPUParticles3D
var _fade := 0.0
var _prev := Vector3.ZERO
var _has_pos := false


func _ready() -> void:
	top_level = true
	_mi = MeshInstance3D.new()
	_mi.mesh = MeshLib.cached("ghost_mermaid", GhostMermaid.build_mesh)
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/ghost.gdshader")
	_mat.set_shader_parameter("tint", tint.lerp(Color(0.6, 0.95, 1.0), 0.45))
	_mat.set_shader_parameter("phase", randf() * TAU)
	_mi.material_override = _mat
	add_child(_mi)
	_light = OmniLight3D.new()
	_light.light_color = tint.lerp(Color(0.6, 0.95, 1.0), 0.6)
	_light.omni_range = 5.0
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	add_child(_light)
	_motes = _make_motes()
	add_child(_motes)
	visible = false


func _make_motes() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 24
	p.lifetime = 2.4
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.18, 0.1, 0.9)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.02
	pm.initial_velocity_max = 0.12
	pm.gravity = Vector3(0, 0.05, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	var fade := Curve.new()
	fade.add_point(Vector2(0, 0))
	fade.add_point(Vector2(0.3, 1))
	fade.add_point(Vector2(1, 0))
	var ct := CurveTexture.new()
	ct.curve = fade
	pm.scale_curve = ct
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.05)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.disable_fog = true
	m.albedo_color = tint.lerp(Color(0.75, 1.0, 1.0), 0.6)
	# Soft round dots, not squares.
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 32
	gt.height = 32
	m.albedo_texture = gt
	q.material = m
	p.draw_pass_1 = q
	return p


## Floats at `at`, facing `look` (the diver it follows), fading in and out.
func follow(at: Vector3, look: Vector3, delta: float) -> void:
	if not _has_pos or global_position.distance_to(at) > 8.0:
		global_position = at
		_prev = at
		_has_pos = true
	global_position = global_position.lerp(at, 1.0 - exp(-6.0 * delta))
	var to := look - global_position
	if to.length() > 0.3:
		var want := Basis.looking_at(to.normalized(), Vector3.UP)
		# Lean a little head-down like a swimmer instead of standing upright.
		want = want * Basis(Vector3.RIGHT, -0.12)
		global_basis = global_basis.orthonormalized().slerp(want, 1.0 - exp(-4.0 * delta))
	var spd := (global_position - _prev).length() / maxf(delta, 0.001)
	_prev = global_position
	_mat.set_shader_parameter("kick", clampf(spd / 3.0, 0.0, 1.5))


func _process(delta: float) -> void:
	_fade = move_toward(_fade, 1.0 if shown else 0.0, delta * 0.8)
	visible = _fade > 0.01
	if not shown and _fade <= 0.01:
		_has_pos = false
	_mat.set_shader_parameter("strength", _fade * (0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.002)))
	_light.light_energy = 0.7 * _fade
	_motes.emitting = _fade > 0.5


## Mermaid in a swimming pose: head towards -Z, belly down (-Y). COLOR.a is
## how much a vertex follows the tail kick, COLOR.r marks hair.
static func build_mesh() -> ArrayMesh:
	var st := MeshLib.begin()
	var bend := func(_t: float, _a: float, p: Vector3) -> Color:
		return Color(0, 0, 0, clampf(p.z / 1.4, 0.0, 1.0))
	# Body from the neck to the tail: shoulders, chest, waist, hips, then a
	# long tapering tail.
	MeshLib.loft_into(st, [
		[-0.76, 0.03, 0.045, 0.045],
		[-0.70, 0.02, 0.07, 0.06],
		[-0.62, 0.0, 0.19, 0.085],
		[-0.50, 0.0, 0.18, 0.105],
		[-0.38, -0.01, 0.15, 0.10],
		[-0.20, 0.0, 0.115, 0.08],
		[-0.05, 0.0, 0.13, 0.085],
		[0.08, 0.0, 0.15, 0.095],
		[0.30, 0.0, 0.135, 0.09],
		[0.55, 0.0, 0.11, 0.075],
		[0.80, 0.0, 0.08, 0.055],
		[1.02, 0.0, 0.055, 0.04],
		[1.20, 0.0, 0.035, 0.028],
		[1.30, 0.0, 0.02, 0.018],
	], 14, bend)
	# Head, chin and ears of hair around it.
	MeshLib.sphere_into(st, Vector3(0, 0.05, -0.88), Vector3(0.085, 0.095, 0.105), Color(0, 0, 0, 0), 12, 8)
	MeshLib.sphere_into(st, Vector3(0, -0.01, -0.95), Vector3(0.05, 0.045, 0.05), Color(0, 0, 0, 0), 8, 5)
	# Arms: reaching slightly forward, as if gliding after the diver.
	for sx in [-1.0, 1.0]:
		var sh := Vector3(sx * 0.18, 0.0, -0.64)
		var el := Vector3(sx * 0.30, -0.07, -0.78)
		var wr := Vector3(sx * 0.24, -0.1, -1.02)
		MeshLib.tube_into(st, [sh, sh.lerp(el, 0.5), el], [0.045, 0.04, 0.034], 8, Color(0, 0, 0, 0), Color(0, 0, 0, 0), false)
		MeshLib.tube_into(st, [el, el.lerp(wr, 0.5), wr], [0.034, 0.03, 0.026], 8, Color(0, 0, 0, 0))
		MeshLib.sphere_into(st, wr + Vector3(0, -0.005, -0.05), Vector3(0.035, 0.015, 0.06), Color(0, 0, 0, 0), 8, 4)
	# Hair: long strands streaming back over the shoulders.
	for i in 9:
		var u := (float(i) / 8.0 - 0.5) * 2.0
		var root := Vector3(u * 0.07, 0.1 - absf(u) * 0.03, -0.9 + absf(u) * 0.02)
		var pts: Array = []
		var radii: Array = []
		for k in 7:
			var f := float(k) / 6.0
			pts.append(root + Vector3(u * (0.05 + f * 0.18), 0.02 * sin(f * PI) - f * 0.04, f * (0.55 + 0.1 * absf(u))))
			radii.append(lerpf(0.024, 0.006, f))
		MeshLib.tube_into(st, pts, radii, 5, Color(1, 0, 0, 0))
	var mesh := MeshLib.finish(st)
	# Fins in their own non-indexed surface so smoothing keeps them flat.
	var fins := MeshLib.begin()
	var tip := func(p: Vector3) -> Color:
		return Color(0, 0, 0, clampf(p.z / 1.4, 0.0, 1.0))
	var fluke := [Vector3(0, 0, 1.24), Vector3(0.42, 0, 1.66), Vector3(0.3, 0, 1.6),
			Vector3(0.16, 0, 1.52), Vector3(0, 0, 1.47), Vector3(-0.16, 0, 1.52),
			Vector3(-0.3, 0, 1.6), Vector3(-0.42, 0, 1.66)]
	for i in range(1, fluke.size() - 1):
		var a: Vector3 = fluke[0]
		var b: Vector3 = fluke[i]
		var c: Vector3 = fluke[i + 1]
		MeshLib._tri(fins, a, b, c, tip.call(a), tip.call(b), tip.call(c))
		MeshLib._tri(fins, a, c, b, tip.call(a), tip.call(c), tip.call(b))
	for sx in [-1.0, 1.0]:
		var hf := [Vector3(sx * 0.12, 0, 0.12), Vector3(sx * 0.32, -0.02, 0.42), Vector3(sx * 0.2, -0.01, 0.46), Vector3(sx * 0.11, 0, 0.36)]
		for i in range(1, hf.size() - 1):
			var a: Vector3 = hf[0]
			var b: Vector3 = hf[i]
			var c: Vector3 = hf[i + 1]
			MeshLib._tri(fins, a, b, c, tip.call(a), tip.call(b), tip.call(c))
			MeshLib._tri(fins, a, c, b, tip.call(a), tip.call(c), tip.call(b))
	fins.generate_normals()
	return fins.commit(mesh)
