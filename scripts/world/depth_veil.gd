class_name DepthVeil
extends Node3D
## The way down to the next zone: a shaft in the floor of the zone's final
## basin, under a steel grate, with a winch and a cable into the dark. A
## thick cloud of stirred-up silt hangs over it, so nobody can see where it
## leads. When the team powers the safe-room hatch, a sonar beacon on the
## winch fires: a deep ping and a ring of light sweep out through the water,
## the silt settles and the shaft lights up (Dive shows the next zone's
## title at the same moment).

signal lifted

const R := 4.6  # shaft radius

## The last zone has no way down: the Core of the lost city sleeps under
## the silt instead, a stone orb in a ring of lamps. Lifting the veil wakes
## it: it rises, glows and throws a column of light up into the dome.
var final := false
var is_lifted := false
var _core: Node3D
var _murk: GPUParticles3D
var _murk_mat: ShaderMaterial
var _lamps: Array[MeshInstance3D] = []
var _lamp_off: Material
var _lamp_on: Material
var _beacon: MeshInstance3D


func _ready() -> void:
	if final:
		_build_core()
		_build_murk()
		return
	var steel := Wrecks.material()
	# The void below the grate.
	var void_mat := StandardMaterial3D.new()
	void_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	void_mat.albedo_color = Color(0, 0, 0)
	var hole := CylinderMesh.new()
	hole.top_radius = R
	hole.bottom_radius = R
	hole.height = 0.02
	hole.radial_segments = 32
	BuildKit.mesh(self, hole, Vector3(0, 0.06, 0), void_mat)
	# Grate, rim, winch frame and cable (one mesh, no collision).
	var st := MeshLib.begin()
	var iron := Color(0.42, 0.36, 0.3)
	for k in 32:
		var a0 := TAU * k / 32.0
		var a1 := TAU * (k + 1) / 32.0
		MeshLib.tube_into(st, [Vector3(cos(a0) * R, 0.22, sin(a0) * R), Vector3(cos(a1) * R, 0.22, sin(a1) * R)],
				[0.16, 0.16], 6, iron, Color(-1, 0, 0), false)
	for i in range(-4, 5):
		var x := i * R / 4.6
		var h := sqrt(maxf(R * R - x * x, 0.0))
		MeshLib.tube_into(st, [Vector3(x, 0.2, -h), Vector3(x, 0.2, h)], [0.05, 0.05], 4, iron)
		MeshLib.tube_into(st, [Vector3(-h, 0.16, x), Vector3(h, 0.16, x)], [0.035, 0.035], 4, iron.darkened(0.2))
	for sx in [-1.0, 1.0]:
		MeshLib.tube_into(st, [Vector3(sx * (R + 0.6), 0.1, -1.2), Vector3(0, 5.6, 0)], [0.14, 0.12], 6, iron)
		MeshLib.tube_into(st, [Vector3(sx * (R + 0.6), 0.1, 1.2), Vector3(0, 5.6, 0)], [0.14, 0.12], 6, iron)
	MeshLib.sphere_into(st, Vector3(0, 5.6, 0), Vector3(0.5, 0.35, 0.5), iron, 10, 5)
	MeshLib.tube_into(st, [Vector3(0, 5.4, 0), Vector3(0, -2.0, 0)], [0.04, 0.04], 4, Color(0.25, 0.25, 0.25))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, false)
	mi.material_override = steel
	add_child(mi)
	# The grate is solid: the shaft is only for the cage.
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = R + 0.2
	cyl.height = 0.5
	cs.shape = cyl
	cs.position = Vector3(0, 0.1, 0)
	body.add_child(cs)
	add_child(body)
	# Ring lamps: dim red while the way is shut, bright cyan once open.
	_lamp_off = BuildKit.mat(Color(0.8, 0.15, 0.1), 1.2)
	_lamp_on = BuildKit.mat(Color(0.3, 0.95, 1.0), 5.0)
	for k in 12:
		var a := TAU * k / 12.0
		var lamp := BuildKit.mesh(self, BuildKit.low_poly_sphere(0.14, 6, 3), Vector3(cos(a) * (R + 0.15), 0.42, sin(a) * (R + 0.15)), _lamp_off)
		_lamps.append(lamp)
	_beacon = BuildKit.mesh(self, BuildKit.low_poly_sphere(0.28, 8, 4), Vector3(0, 6.05, 0), _lamp_off)
	_build_murk()


func _build_core() -> void:
	_lamp_off = BuildKit.mat(Color(0.25, 0.5, 0.48), 0.6)
	_lamp_on = BuildKit.mat(Color(0.5, 1.0, 0.9), 6.0)
	# A low stone ring with lamps, and the cradle the orb sleeps in.
	var st := MeshLib.begin()
	var stone := Color(0.8, 0.8, 0.76)
	for k in 24:
		var a0 := TAU * k / 24.0
		var a1 := TAU * (k + 1) / 24.0
		MeshLib.tube_into(st, [Vector3(cos(a0) * R, 0.3, sin(a0) * R), Vector3(cos(a1) * R, 0.3, sin(a1) * R)],
				[0.45, 0.45], 8, stone, Color(-1, 0, 0), false)
	MeshLib.tube_into(st, [Vector3(0, -0.4, 0), Vector3(0, 0.9, 0)], [2.0, 1.6], 18, Color(0.7, 0.72, 0.68))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	mi.material_override = LostCity.stone_mat()
	add_child(mi)
	for k in 12:
		var a := TAU * k / 12.0
		var lamp := BuildKit.mesh(self, BuildKit.low_poly_sphere(0.16, 6, 3), Vector3(cos(a) * R, 0.8, sin(a) * R), _lamp_off)
		_lamps.append(lamp)
	_core = Node3D.new()
	_core.position = Vector3(0, 2.2, 0)
	add_child(_core)
	var cs := MeshLib.begin()
	MeshLib.sphere_into(cs, Vector3.ZERO, Vector3.ONE * 1.25, Color(0.75, 0.78, 0.74), 18, 12)
	var cm := MeshInstance3D.new()
	cm.mesh = MeshLib.finish(cs, true)
	cm.material_override = LostCity.stone_mat()
	_core.add_child(cm)
	# Glyph seams round the orb; dull until it wakes.
	_beacon = MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 1.22
	tor.outer_radius = 1.32
	tor.rings = 40
	_beacon.mesh = tor
	_beacon.material_override = _lamp_off
	_core.add_child(_beacon)
	var tor2 := MeshInstance3D.new()
	tor2.mesh = tor
	tor2.material_override = _lamp_off
	tor2.rotation = Vector3(PI / 2, 0, 0)
	_core.add_child(tor2)
	_lamps.append(tor2)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 2.1
	cyl.height = 1.6
	col.shape = cyl
	col.position = Vector3(0, 0.2, 0)
	body.add_child(col)
	var col2 := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.3
	col2.shape = sph
	col2.position = _core.position
	body.add_child(col2)
	add_child(body)


## The Core wakes: it lifts out of its cradle, spins slowly and lights a
## column of water up to the dome.
func _wake_core(animate: bool) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(0.5, 1.0, 0.9)
	l.light_energy = 4.0
	l.omni_range = 40.0
	_core.add_child(l)
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 2.5
	cyl.bottom_radius = 1.0
	cyl.height = 60.0
	cyl.cap_top = false
	cyl.cap_bottom = false
	beam.mesh = cyl
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.4, 1.0, 0.9, 0.12)
	beam.material_override = m
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = Vector3(0, 31.0, 0)
	_core.add_child(beam)
	if animate:
		var tw := create_tween()
		tw.tween_property(_core, "position:y", 4.5, 6.0).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	else:
		_core.position.y = 4.5


func _process(delta: float) -> void:
	if final and is_lifted and _core:
		_core.rotation.y += delta * 0.4


func _build_murk() -> void:
	_murk = GPUParticles3D.new()
	_murk.amount = 90
	_murk.lifetime = 16.0
	_murk.preprocess = 16.0
	_murk.local_coords = false
	_murk.position = Vector3(0, 4.5, 0)
	_murk.visibility_aabb = AABB(Vector3(-24, -10, -24), Vector3(48, 24, 48))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(10, 4, 10)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.05
	pm.initial_velocity_max = 0.25
	pm.gravity = Vector3.ZERO
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 8.0
	pm.scale_min = 6.0
	pm.scale_max = 11.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.add_point(0.2, Color(1, 1, 1, 1))
	ramp.add_point(0.8, Color(1, 1, 1, 1))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = ramp
	pm.color_ramp = gt
	pm.hue_variation_min = -0.02
	pm.hue_variation_max = 0.02
	_murk.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	_murk_mat = ShaderMaterial.new()
	_murk_mat.shader = preload("res://shaders/murk.gdshader")
	q.material = _murk_mat
	_murk.draw_pass_1 = q
	add_child(_murk)


## The sonar beacon fires and the silt settles. Without animation (a late
## joiner, or the hatch was already powered) it is simply clear.
func lift(animate: bool) -> void:
	if is_lifted:
		return
	is_lifted = true
	for l in _lamps:
		l.material_override = _lamp_on
	_beacon.material_override = _lamp_on
	if final:
		_wake_core(animate)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.4, 0.95, 1.0)
	glow.light_energy = 1.2
	glow.omni_range = 12.0
	glow.position = Vector3(0, 1.5, 0)
	add_child(glow)
	if not animate:
		_murk.emitting = false
		_murk.visible = false
		lifted.emit()
		return
	Sfx.play("sonar")
	# A ring of light sweeps out through the water.
	var pulse := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 48
	sm.rings = 24
	pulse.mesh = sm
	var pmat := ShaderMaterial.new()
	pmat.shader = preload("res://shaders/pulse.gdshader")
	pulse.material_override = pmat
	pulse.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pulse.position = Vector3(0, 6.0, 0)
	add_child(pulse)
	var flash := OmniLight3D.new()
	flash.light_color = Color(0.5, 0.95, 1.0)
	flash.light_energy = 6.0
	flash.omni_range = 45.0
	flash.position = Vector3(0, 6.0, 0)
	add_child(flash)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(pulse, "scale", Vector3.ONE * 70.0, 3.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_method(func(v: float) -> void: pmat.set_shader_parameter("strength", v), 1.0, 0.0, 3.2).set_ease(Tween.EASE_IN)
	tw.tween_property(flash, "light_energy", 0.0, 2.5)
	tw.tween_method(func(v: float) -> void: _murk_mat.set_shader_parameter("veil", v), 1.0, 0.0, 7.0).set_delay(0.4)
	tw.chain().tween_callback(func() -> void:
		pulse.queue_free()
		flash.queue_free()
		_murk.emitting = false
		_murk.visible = false
		lifted.emit())
