class_name ReefShark
extends Node3D
## A grey reef shark patrolling a wide loop over its patch of the floor.
## It is curious, not hungry: when a diver comes within range it peels off
## its loop and circles the diver at a respectful distance for a while,
## sometimes making a closer pass, then loses interest and swims back to
## its patrol. It never bites (cosmetic; each peer animates it locally on
## the shared clock, curiosity follows the diver nearest to it).

const LEN := 2.1
const NOTICE := 16.0        # m: a diver this close draws it in
const CIRCLE_R := 6.5

var zone: Zone
var anchor := Vector3.ZERO
var span := 24.0
var period := 70.0
var phase := 0.0
var _mat: ShaderMaterial
var _beat := 0.0
var _heading := Vector3.FORWARD
var _roll := 0.0
var _bend := 0.0
var _interest := 0.0         # 0 patrolling .. 1 circling a diver
var _bored := 0.0            # seconds it will still circle
var _cooldown := 0.0         # seconds before it can be curious again
var _orbit := 0.0
var _target: Node3D
var _pos := Vector3.ZERO
var _swish_cd := 0.0


func _ready() -> void:
	Logbook.tag(self, "reef_shark")
	add_to_group("predators")
	set_meta("scare_reach", 9.0)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.cached("reef_shark", _build)
	_mat = SeaLife.creature_mat(0, {"length": LEN, "amp": 0.22, "speed": 2.0, "sheen": 0.25}).duplicate()
	mi.material_override = _mat
	mi.visibility_range_end = 120.0
	add_child(mi)
	anchor = position
	_pos = position


static func _build() -> ArrayMesh:
	var st := MeshLib.begin()
	var back := Color(0.36, 0.4, 0.44)
	var belly := Color(0.88, 0.88, 0.85)
	var secs := []
	var n := 18
	for i in n:
		var t := float(i) / (n - 1)
		# A pointed snout, a deep chest and a long, slim tail stock.
		var s := pow(sin(clampf(t * 1.15, 0.0, 1.0) * PI), 0.75) * (1.0 - 0.55 * t) + 0.015
		secs.append([-LEN * 0.5 + t * LEN * 0.82, -0.02 * t, 0.2 * s, 0.24 * s])
	MeshLib.loft_into(st, secs, 16, func(t: float, a: float, _p: Vector3) -> Color:
		var up := sin(a)
		var c := back.lerp(belly, smoothstep(0.05, -0.35, up))
		# Gill slits behind the head.
		if t > 0.2 and t < 0.27 and absf(up) < 0.4 and fposmod(t * 70.0, 1.0) < 0.3:
			c = c.darkened(0.5)
		if t < 0.05:
			c = c.darkened(0.2)
		return c)
	for sx in [-1.0, 1.0]:
		MeshLib.sphere_into(st, Vector3(sx * 0.1, 0.06, -LEN * 0.41), Vector3.ONE * 0.022, Color(0.05, 0.05, 0.05), 6, 4)
	var mesh := MeshLib.finish(st, true)
	# Fins (double sided, flat shaded): dorsal, pectorals, the tall upper
	# tail lobe and a small second dorsal; dark tips.
	var fs := MeshLib.begin()
	var fin := back.darkened(0.1)
	var tip := Color(0.12, 0.13, 0.15)
	MeshLib.fin_into(fs, [Vector3(0, 0.2, -0.25), Vector3(0, 0.62, 0.02), Vector3(0, 0.18, 0.15)], fin, tip)
	MeshLib.fin_into(fs, [Vector3(0, 0.1, 0.45), Vector3(0, 0.22, 0.55), Vector3(0, 0.08, 0.58)], fin, fin)
	var zt := -LEN * 0.5 + LEN * 0.82
	MeshLib.fin_into(fs, [Vector3(0, 0.0, zt - 0.05), Vector3(0, 0.55, zt + 0.42), Vector3(0, 0.05, zt + 0.12), Vector3(0, -0.28, zt + 0.3)], fin, tip)
	for sx in [-1.0, 1.0]:
		MeshLib.fin_into(fs, [Vector3(sx * 0.16, -0.1, -0.35), Vector3(sx * 0.62, -0.3, -0.05), Vector3(sx * 0.18, -0.12, -0.12)], fin, tip)
	fs.generate_normals()
	fs.commit(mesh)
	return mesh


func _process(delta: float) -> void:
	var clock := WorldBuilder.clock(get_tree()) + phase * period / TAU
	var a := clock / period * TAU
	var patrol := anchor + Vector3(sin(a) * span, sin(a * 3.0) * 1.5, sin(a) * cos(a) * span * 0.8)
	_cooldown = maxf(0.0, _cooldown - delta)
	# Curiosity: the nearest diver within range, unless it got bored lately.
	if _bored <= 0.0 and _cooldown <= 0.0:
		var best: Node3D = null
		var bd := NOTICE
		for d in get_tree().get_nodes_in_group("divers"):
			if d.dead:
				continue
			var dist: float = d.global_position.distance_to(_pos)
			if dist < bd:
				bd = dist
				best = d
		if best:
			_target = best
			_bored = 14.0 + fmod(phase * 7.0, 8.0)
			_orbit = atan2(_pos.z - best.global_position.z, _pos.x - best.global_position.x)
	if _bored > 0.0:
		_bored -= delta
		if _bored <= 0.0 or _target == null or not is_instance_valid(_target):
			_bored = 0.0
			_cooldown = 25.0
	_interest = move_toward(_interest, 1.0 if _bored > 0.0 else 0.0, delta * 0.35)
	var goal := patrol
	if _interest > 0.0 and _target and is_instance_valid(_target):
		_orbit += delta * 0.32
		# Every so often a closer, curious pass.
		var r := CIRCLE_R - 2.5 * maxf(0.0, sin(_orbit * 0.7))
		var c: Vector3 = _target.global_position
		var circle := c + Vector3(cos(_orbit) * r, 0.6 + sin(_orbit * 1.3) * 0.8, sin(_orbit) * r)
		goal = patrol.lerp(circle, smoothstep(0.0, 1.0, _interest))
	# Swim towards the goal at a cruising speed: smooth, with momentum.
	var to := goal - _pos
	var speed := clampf(to.length() * 0.8, 1.2, 3.2)
	var v := to.normalized() * speed if to.length() > 0.05 else _heading * 1.2
	var h := v.normalized()
	var turn := _heading.cross(h).y
	_heading = _heading.slerp(h, 1.0 - exp(-1.6 * delta)).normalized()
	_pos += _heading * speed * delta
	if zone:
		# Never into the floor or the rock roof.
		var fl := zone.floor_height(_pos.x, _pos.z) + 1.5
		var rf := minf(zone.roof_height(_pos.x, _pos.z), Zone.SEA_LEVEL) - 1.5
		_pos.y = clampf(_pos.y, fl, maxf(fl, rf))
	global_position = _pos
	if absf(_heading.y) < 0.97:
		look_at(_pos + _heading, Vector3.UP)
		_roll = lerpf(_roll, clampf(-turn * 1.6, -0.5, 0.5), 1.0 - exp(-2.0 * delta))
		rotate_object_local(Vector3.FORWARD, _roll)
	_bend = lerpf(_bend, clampf(-turn * 1.2, -0.4, 0.4), 1.0 - exp(-3.0 * delta))
	_beat = fmod(_beat + delta * (1.4 + speed * 0.6), TAU)
	_mat.set_shader_parameter("clock", _beat)
	_mat.set_shader_parameter("bend", _bend)
	# A close pass is heard as a pressure swish; a shark circling you is
	# a danger the music answers, even though it never bites.
	_swish_cd = maxf(0.0, _swish_cd - delta)
	var ld := WorldBuilder.local_diver(get_tree())
	if ld and not ld.dead:
		var dist := ld.global_position.distance_to(_pos)
		if dist < 4.5 and _swish_cd <= 0.0:
			Sfx.play_at("swish", _pos, -2.0, randf_range(0.85, 1.05), 4.0, 25.0)
			_swish_cd = 7.0
		if _target == ld and _interest > 0.3:
			Sfx.alert(0.3 * _interest)
