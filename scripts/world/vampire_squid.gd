class_name VampireSquid
extends Node3D
## A small deep-sea squid hanging in the dark: a dark red body, two big
## ear-like fins rowing slowly, eight arms joined by a webbed cloak, blue
## eyes. Approach it (or shine a torch on it) and it turns itself inside
## out: the cloak sweeps up over the body, the spiny inside showing, the
## arm-tips flash and it puffs a cloud of glowing blue sparks to cover its
## escape, then drifts off and slowly unfurls again.
## Only cosmetic: each peer animates it locally.

var zone: Zone
var seed_value := 0
var _rng := RandomNumberGenerator.new()
var _anchor := Vector3.ZERO
var _fins: Array[Node3D] = []
var _cloak: MeshInstance3D
var _inside: MeshInstance3D
var _tips: StandardMaterial3D
var _light: OmniLight3D
var _t := 0.0
var _fright := 0.0          # 1 = fully cloaked
var _drift := Vector3.ZERO
var _calm := 0.0


func _ready() -> void:
	Bodies.add(self, 0.9)
	Logbook.tag(self, "vampire_squid")
	add_to_group("skittish")
	_rng.seed = seed_value
	_t = _rng.randf() * 10.0
	_anchor = position
	var mat := SeaLife.reef_mat(0.15)
	# Body (the mantle points up), head and eyes.
	var st := MeshLib.begin()
	var body := Color(0.2, 0.03, 0.045)
	var secs := []
	for i in 9:
		var u := float(i) / 8.0
		var r := 0.13 * pow(sin(clampf(u * 1.05, 0.02, 1.0) * PI), 0.6) + 0.004
		secs.append([u * 0.42, 0.0, r, r])
	MeshLib.loft_into(st, secs, 12, func(_u: float, _a: float, _p: Vector3) -> Color: return body,
			Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO))
	for sx in [-1.0, 1.0]:
		MeshLib.sphere_into(st, Vector3(sx * 0.1, 0.05, -0.06), Vector3.ONE * 0.04, Color(0.35, 0.65, 0.9), 8, 5)
	var bm := MeshInstance3D.new()
	bm.mesh = MeshLib.finish(st, true)
	bm.material_override = mat
	add_child(bm)
	# Two round fins near the top of the mantle, each on its own pivot.
	for sx in [-1.0, 1.0]:
		var pv := Node3D.new()
		pv.position = Vector3(sx * 0.1, 0.33, 0)
		add_child(pv)
		var fs := MeshLib.begin()
		var pts := [Vector3.ZERO]
		for k in 9:
			var a := PI * k / 8.0
			pts.append(Vector3(sx * (0.02 + sin(a) * 0.13), cos(a) * 0.08, 0))
		MeshLib.fin_into(fs, pts, body.lightened(0.1), body.darkened(0.2))
		var fm := MeshInstance3D.new()
		fs.generate_normals()
		fm.mesh = fs.commit()
		fm.material_override = mat
		pv.add_child(fm)
		_fins.append(pv)
	# The cloak: eight arms and the web between them, a cone opening
	# downwards; scaled shut and lifted when it flares.
	_cloak = MeshInstance3D.new()
	_cloak.mesh = _cloak_mesh(body.darkened(0.25), Color(0.08, 0.02, 0.03))
	_cloak.material_override = mat
	add_child(_cloak)
	# The pale, spiny inside of the cloak, shown when it is turned up.
	_inside = MeshInstance3D.new()
	_inside.mesh = _cloak_mesh(Color(0.55, 0.45, 0.45), Color(0.15, 0.1, 0.1))
	_inside.material_override = mat
	_inside.scale = Vector3(0.95, -0.95, 0.95)
	_inside.visible = false
	add_child(_inside)
	_tips = StandardMaterial3D.new()
	_tips.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tips.albedo_color = Color(0.2, 0.5, 1.0)
	for k in 8:
		var a := TAU * k / 8.0
		BuildKit.mesh(_cloak, BuildKit.low_poly_sphere(0.018), Vector3(cos(a) * 0.34, -0.36, sin(a) * 0.34), _tips)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.3, 0.55, 1.0)
	_light.light_energy = 0.0
	_light.omni_range = 4.0
	_light.shadow_enabled = false
	add_child(_light)


static func _cloak_mesh(col: Color, rim: Color) -> ArrayMesh:
	var st := MeshLib.begin()
	for k in 8:
		var a := TAU * k / 8.0
		var tip := Vector3(cos(a) * 0.34, -0.36, sin(a) * 0.34)
		MeshLib.tube_into(st, [Vector3(cos(a) * 0.05, -0.02, sin(a) * 0.05), Vector3(cos(a) * 0.2, -0.2, sin(a) * 0.2), tip],
				[0.022, 0.016, 0.006], 5, col)
	var ws := MeshLib.begin()
	for k in 8:
		var a0 := TAU * k / 8.0
		var a1 := TAU * (k + 1) / 8.0
		var am := (a0 + a1) * 0.5
		# The web sags a little between two arms.
		MeshLib.fin_into(ws, [Vector3(0, 0, 0), Vector3(cos(a0) * 0.3, -0.31, sin(a0) * 0.3),
				Vector3(cos(am) * 0.22, -0.24, sin(am) * 0.22), Vector3(cos(a1) * 0.3, -0.31, sin(a1) * 0.3)], col, rim)
	var m := MeshLib.finish(st, true)
	ws.generate_normals()
	ws.commit(m)
	return m


func _process(delta: float) -> void:
	_t += delta
	var ld := WorldBuilder.local_diver(get_tree())
	if ld and not ld.dead and _calm <= 0.0:
		var to: Vector3 = global_position - ld.global_position
		var lit := false
		if ld.flashlight_on and ld.cam_pitch:
			lit = to.length() < 9.0 and (-ld.cam_pitch.global_transform.basis.z).dot(to.normalized()) > 0.93
		if to.length() < 3.5 or lit:
			_flare(to)
	_calm = maxf(0.0, _calm - delta)
	var target := 1.0 if _calm > 6.0 else 0.0
	_fright = move_toward(_fright, target, delta * (3.0 if target > _fright else 0.25))
	# Drift: a slow hover round its spot, or away after a fright.
	_drift = _drift.lerp(Vector3.ZERO, 1.0 - exp(-0.4 * delta))
	_anchor += _drift * delta
	position = _anchor + Vector3(sin(_t * 0.21) * 0.8, sin(_t * 0.37) * 0.4, cos(_t * 0.17) * 0.8)
	rotation.y += delta * 0.1
	rotation.x = sin(_t * 0.3) * 0.15
	# Fins row slowly (faster when it flees).
	var row := sin(_t * (2.0 + 4.0 * _fright)) * (0.5 + 0.3 * _fright)
	_fins[0].rotation.z = row
	_fins[1].rotation.z = -row
	# The cloak: gently opening and closing; turned up over the body when
	# frightened (the inside shows).
	var breathe := 0.9 + 0.1 * sin(_t * 1.1)
	var f := smoothstep(0.0, 1.0, _fright)
	_cloak.scale = Vector3(breathe * (1.0 - 0.45 * f), 1.0 - 1.9 * f, breathe * (1.0 - 0.45 * f))
	_inside.visible = f > 0.4
	_inside.scale = Vector3(0.5, 0.95, 0.5) * clampf((f - 0.4) / 0.6, 0.01, 1.0)
	var flash := f * (0.5 + 0.5 * sin(_t * 14.0))
	_tips.albedo_color = Color(0.15, 0.35, 0.7).lerp(Color(0.5, 0.85, 1.0), flash)
	_light.light_energy = flash * 1.5


## A sudden light or noise: it turns its cloak inside out.
func disturb(from: Vector3, strength: float) -> void:
	if _calm <= 0.0 and strength > 0.2:
		_flare(global_position - from)


func _flare(away: Vector3) -> void:
	_calm = 9.0
	_drift = away.normalized() * 2.2
	_sparks()
	Sfx.play_at("shimmer", global_position, -6.0, 1.0, 4.0, 30.0)


## A cloud of glowing blue sparks left behind as a decoy.
func _sparks() -> void:
	var p := GPUParticles3D.new()
	p.amount = 60
	p.lifetime = 4.0
	p.one_shot = true
	p.explosiveness = 0.8
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.3
	pm.spread = 180.0
	pm.initial_velocity_min = 0.1
	pm.initial_velocity_max = 0.5
	pm.damping_min = 0.3
	pm.damping_max = 0.6
	pm.gravity = Vector3.ZERO
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.6, 0.9, 1.0, 1.0))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.2, 0.4, 1.0, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = ramp
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.12, 0.12)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/soft_glow.gdshader")
	m.set_shader_parameter("tint", Color(0.4, 0.75, 1.0))
	q.material = m
	p.draw_pass_1 = q
	p.top_level = true
	add_child(p)
	p.global_position = global_position
	p.emitting = true
	p.create_tween().tween_callback(p.queue_free).set_delay(5.0)
