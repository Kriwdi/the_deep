class_name Octopus
extends Node3D
## A reef octopus on the floor. It sits mottled like the rock round it,
## arms curling, and now and then crawls to a new spot, arms reaching ahead
## and hauling it along. A diver coming close startles it: it flushes dark
## red, squirts a cloud of ink and jets off backwards, mantle first, arms
## trailing together, then settles and fades back into the rock.
## Only cosmetic: each peer animates its own copy from the zone's layout.

const ARMS := 8
const SEGS := 7

var zone: Zone
var size := 1.0
var seed_value := 0
var _rng := RandomNumberGenerator.new()
var _arms: MeshInstance3D
var _mantle: Node3D
var _mat: StandardMaterial3D
var _t := 0.0
var _state := 0            # 0 resting, 1 crawling, 2 fleeing
var _goal := Vector3.ZERO
var _vel := Vector3.ZERO
var _alarm := 0.0          # 1 just startled (red flush), fades
var _next_move := 6.0
var _rest_col := Color(0.55, 0.42, 0.32)
var _phase: PackedFloat32Array = []
var _redraw := 0.0
var _camo := 0.0           # 0 its own colour .. 1 blended into the floor (resting)


func _ready() -> void:
	Bodies.add(self, 0.9)
	Logbook.tag(self, "octopus")
	add_to_group("skittish")
	_rng.seed = seed_value
	scale = Vector3.ONE * size
	_rest_col = Color(0.5, 0.4, 0.3).lerp(Color(0.62, 0.5, 0.36), _rng.randf())
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.roughness = 0.55
	_mat.albedo_color = _rest_col
	SeaLife.warty(_mat, 2.2, 7.0)
	_mantle = Node3D.new()
	add_child(_mantle)
	var st := MeshLib.begin()
	# Head and the soft bag of the mantle behind it, with two eyes.
	var skin := Color(1, 1, 1)
	MeshLib.sphere_into(st, Vector3(0, 0.16, 0), Vector3(0.13, 0.11, 0.13), skin, 12, 7)
	MeshLib.sphere_into(st, Vector3(0, 0.26, 0.16), Vector3(0.15, 0.13, 0.2), skin.darkened(0.08), 12, 7)
	for sx in [-1.0, 1.0]:
		MeshLib.sphere_into(st, Vector3(sx * 0.1, 0.22, -0.05), Vector3.ONE * 0.04, Color(0.9, 0.85, 0.6), 8, 5)
		MeshLib.sphere_into(st, Vector3(sx * 0.12, 0.225, -0.06), Vector3(0.012, 0.03, 0.02), Color(0.03, 0.03, 0.03), 6, 4)
	var head := MeshInstance3D.new()
	head.mesh = MeshLib.finish(st, true)
	head.material_override = _mat
	_mantle.add_child(head)
	_arms = MeshInstance3D.new()
	_arms.material_override = _mat
	add_child(_arms)
	for i in ARMS:
		_phase.append(_rng.randf() * TAU)
	_build_arms(0.0)
	_goal = position


## Rebuilds the eight arms for the current pose: `stream` 0 = spread and
## curling on the floor, 1 = trailing straight behind while it jets.
func _build_arms(stream: float) -> void:
	var st := MeshLib.begin()
	for i in ARMS:
		var a := TAU * (i + 0.5) / ARMS
		var out := Vector3(cos(a), 0, sin(a))
		var side := out.cross(Vector3.UP)
		var pts: Array = []
		var radii: Array = []
		var reach := 0.55 + 0.08 * sin(_phase[i])
		for k in SEGS:
			var u := float(k) / (SEGS - 1)
			# Resting: out across the floor, the tip curling over.
			var curl := sin(_t * 0.9 + _phase[i] + u * 3.0) * 0.5 * u
			var rest := out * reach * u + side * curl * reach * u + Vector3(0, 0.08 * (1.0 - u) + 0.05 * u * u * absf(sin(_t * 0.7 + _phase[i])), 0)
			# Jetting: gathered behind the head (-Z), the mantle leading (+Z).
			var trail := Vector3(out.x * 0.06 * (1.0 - u), 0.15, -0.12 - u * reach * 1.3) + side * sin(_t * 9.0 + u * 4.0 + i) * 0.04 * u
			pts.append(rest.lerp(trail, stream))
			radii.append(lerpf(0.045, 0.006, u))
		var col := Color(1, 1, 1).lerp(Color(1.0, 0.92, 0.85), 0.5)
		MeshLib.tube_into(st, pts, radii, 6, col, Color(1.0, 0.9, 0.82), true)
		# Pale suckers along the underside of the first half.
		for k in range(1, 4):
			var q: Vector3 = pts[k]
			MeshLib.sphere_into(st, q - Vector3(0, radii[k] * 0.7, 0), Vector3.ONE * radii[k] * 0.45, Color(1.0, 0.95, 0.9), 5, 3)
	_arms.mesh = MeshLib.finish(st, true)


func _process(delta: float) -> void:
	_t += delta
	var cam := get_viewport().get_camera_3d()
	var near_cam := cam != null and cam.global_position.distance_to(global_position) < 35.0
	var ld := WorldBuilder.local_diver(get_tree())
	if ld and not ld.dead and _state != 2 and ld.global_position.distance_to(global_position) < 3.2 * size:
		_flee(ld.global_position)
	match _state:
		0:
			_next_move -= delta
			if _next_move <= 0.0:
				var a := _rng.randf() * TAU
				_goal = _ground(position + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(1.5, 3.5))
				_state = 1
		1:
			var to := _goal - position
			to.y = 0.0
			if to.length() < 0.15:
				_state = 0
				_next_move = _rng.randf_range(6.0, 14.0)
			else:
				# Hauls itself along in pulls, not at a steady glide.
				var pull := 0.25 + 0.75 * maxf(0.0, sin(_t * 2.4))
				position += to.normalized() * 0.35 * pull * delta * size
				position.y = _ground(position).y
				rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-3.0 * delta))
		2:
			position += _vel * delta
			_vel = _vel.lerp(Vector3.ZERO, 1.0 - exp(-1.2 * delta))
			var g := _ground(position)
			if position.y < g.y:
				position.y = g.y
			if _vel.length() < 0.3:
				_vel = Vector3.ZERO
				position.y = lerpf(position.y, g.y, 1.0 - exp(-2.0 * delta))
				if absf(position.y - g.y) < 0.05:
					_state = 0
					_next_move = _rng.randf_range(10.0, 20.0)
	_alarm = maxf(0.0, _alarm - delta * 0.2)
	# Colour: resting, it slowly fades into the rock and silt round it, with
	# waves of shade running over the skin; moving shows its own colour, and
	# alarm flushes it dark red.
	_camo = move_toward(_camo, 1.0 if _state == 0 else 0.0, delta * (0.08 if _state == 0 else 0.8))
	var mottle := 0.88 + 0.12 * sin(_t * 0.9 + seed_value) * sin(_t * 0.37)
	var ground := Color(0.33, 0.3, 0.26) * mottle
	_mat.albedo_color = _rest_col.lerp(ground, _camo * 0.75).lerp(Color(0.55, 0.08, 0.06), _alarm)
	var stream := 1.0 if _state == 2 and _vel.length() > 0.8 else 0.0
	# The mantle lifts and breathes; jetting, it leads and squeezes.
	_mantle.position.y = 0.02 * sin(_t * 1.6) + (0.05 if _state == 2 else 0.0)
	_mantle.scale = Vector3(1.0 - 0.15 * stream * (0.5 + 0.5 * sin(_t * 9.0)), 1.0, 1.0 + 0.1 * stream)
	_redraw -= delta
	if near_cam and _redraw <= 0.0:
		_redraw = 0.05
		_build_arms(lerpf(0.0, 1.0, stream))


## A loud or bright event nearby: it inks and jets away like from a diver.
func disturb(from: Vector3, strength: float) -> void:
	if _state != 2 and strength > 0.25:
		_flee(from)


func _flee(from: Vector3) -> void:
	_state = 2
	_alarm = 1.0
	var away := global_position - from
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
	_vel = away * 5.5 * size + Vector3(0, 1.2, 0)
	rotation.y = atan2(away.x, away.z)  # +Z (the mantle) leads away; the arms trail
	_ink()
	Sfx.play_at("squirt", global_position, -4.0, 1.0 / size, 5.0, 30.0)


## A dark cloud of ink left where it was, drifting and spreading.
func _ink() -> void:
	var p := GPUParticles3D.new()
	p.amount = 14
	p.lifetime = 5.0
	p.one_shot = true
	p.explosiveness = 0.9
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.25
	pm.direction = Vector3(0, 0.3, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.2
	pm.initial_velocity_max = 0.7
	pm.damping_min = 0.5
	pm.damping_max = 1.0
	pm.scale_min = 0.8
	pm.scale_max = 2.2
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.0))
	ramp.add_point(0.1, Color(1, 1, 1, 0.85))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = ramp
	pm.color_ramp = gt
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.4))
	sc.add_point(Vector2(1, 1.6))
	var ct := CurveTexture.new()
	ct.curve = sc
	pm.scale_curve = ct
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	var mm := ShaderMaterial.new()
	mm.shader = preload("res://shaders/murk.gdshader")
	mm.set_shader_parameter("tint", Color(0.04, 0.03, 0.05))
	q.material = mm
	p.draw_pass_1 = q
	p.top_level = true
	add_child(p)
	p.global_position = global_position + Vector3(0, 0.25, 0)
	p.emitting = true
	p.create_tween().tween_callback(p.queue_free).set_delay(6.0)


func _ground(p: Vector3) -> Vector3:
	if zone:
		return Vector3(p.x, zone.floor_height(p.x, p.z), p.z)
	return p
