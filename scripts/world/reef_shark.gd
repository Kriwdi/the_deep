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
	Bodies.add(self, 0.8)
	Logbook.tag(self, "reef_shark")
	add_to_group("predators")
	set_meta("scare_reach", 9.0)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.cached("reef_shark", _build)
	_mat = SeaLife.creature_mat(0, {"length": LEN, "amp": 0.22, "speed": 2.0, "sheen": 0.14, "skin": 2, "skin_scale": 0.018}).duplicate()
	mi.material_override = _mat
	mi.visibility_range_end = 120.0
	add_child(mi)
	anchor = position
	_pos = position


const BODY := 0.86  # share of LEN taken by the body (the tail fin adds the rest)


## Half width, half height and centre height of the body at t (0 snout .. 1
## tail stock): a rounded, slightly flattened snout, the deepest girth just
## behind the gills, a long taper into a slim tail stock.
static func _girth(t: float) -> Vector3:
	var front := pow(clampf(t / 0.32, 0.0, 1.0), 0.72)
	var back := 1.0 - smoothstep(0.32, 1.0, t) * 0.86
	var g := maxf(0.035, front * back)
	var hh := 0.23 * g * (0.78 if t < 0.12 else 1.0)
	return Vector3(0.19 * g, hh, 0.012 - 0.03 * t + (0.0 if t > 0.15 else -0.015 * (1.0 - t / 0.15)))


static func _z(t: float) -> float:
	return -LEN * 0.5 + t * LEN * BODY


## A fin with some thickness: a fan from c round the outline, both faces
## pushed apart along n (thick at the root, thin at the edge), with the
## rim closed.
static func _fin(st: SurfaceTool, c: Vector3, outline: Array, roots: Array, n: Vector3, th: float, col: Color, tip: Color) -> void:
	var m := outline.size()
	var top: Array[Vector3] = []
	var bot: Array[Vector3] = []
	var cols: Array[Color] = []
	for k in m:
		var r: float = roots[k]
		var o := n * th * lerpf(0.15, 1.0, r)
		top.append(outline[k] + o)
		bot.append(outline[k] - o)
		cols.append(tip.lerp(col, r))
	var ct := c + n * th
	var cb := c - n * th
	for k in m - 1:
		MeshLib._tri(st, ct, top[k], top[k + 1], col, cols[k], cols[k + 1])
		MeshLib._tri(st, cb, bot[k + 1], bot[k], col, cols[k + 1], cols[k])
		MeshLib._tri(st, top[k], bot[k], top[k + 1], cols[k], cols[k], cols[k + 1])
		MeshLib._tri(st, top[k + 1], bot[k], bot[k + 1], cols[k + 1], cols[k], cols[k + 1])


static func _build() -> ArrayMesh:
	var st := MeshLib.begin()
	# Darker than it looks: shallow water lights it up a lot.
	var back := Color(0.14, 0.16, 0.19)
	var flank := Color(0.26, 0.28, 0.31)
	var belly := Color(0.6, 0.6, 0.58)
	var secs := []
	var n := 28
	for i in n:
		var t := float(i) / (n - 1)
		var g := _girth(t)
		secs.append([_z(t), g.z, g.x, g.y])
	MeshLib.loft_into(st, secs, 18, func(t: float, a: float, _p: Vector3) -> Color:
		var up := sin(a)
		# Countershading: a dark back, a crisp line along the flank, a pale belly.
		var c := back.lerp(flank, smoothstep(0.6, 0.0, up)).lerp(belly, smoothstep(-0.1, -0.32, up))
		# Five gill slits behind the head.
		if t > 0.19 and t < 0.29 and up > -0.45 and up < 0.25 and fposmod((t - 0.19) * 50.0, 1.0) < 0.28:
			c = c.darkened(0.55)
		# The mouth: a dark crescent under the snout.
		if t > 0.075 and t < 0.095 and up < -0.55:
			c = Color(0.12, 0.1, 0.1)
		if t < 0.04:
			c = c.darkened(0.15)
		return c)
	for sx: float in [-1.0, 1.0]:
		var ge := _girth(0.1)
		var eye := Vector3(sx * ge.x * 0.82, ge.z + ge.y * 0.3, _z(0.1))
		MeshLib.sphere_into(st, eye, Vector3(0.026, 0.024, 0.03), Color(0.03, 0.03, 0.04), 7, 4)
		MeshLib.sphere_into(st, eye + Vector3(sx * 0.008, 0.006, -0.006), Vector3.ONE * 0.007, Color(0.6, 0.6, 0.55), 4, 3)
	var mesh := MeshLib.finish(st, true)
	# Fins with thickness (flat shaded): dark-edged dorsal, second dorsal,
	# swept pectorals, pelvics, anal fin and the tall, notched tail.
	var fs := MeshLib.begin()
	var fin := back.lerp(flank, 0.3)
	var tip := Color(0.05, 0.05, 0.06)
	var X := Vector3.RIGHT
	var g1 := _girth(0.33)
	var g2 := _girth(0.48)
	var top1 := g1.z + g1.y
	var top2 := g2.z + g2.y
	_fin(fs, Vector3(0, top1 + 0.06, _z(0.4)), [
			Vector3(0, top1 - 0.03, _z(0.31)), Vector3(0, top1 + 0.2, _z(0.35)), Vector3(0, top1 + 0.44, _z(0.42)),
			Vector3(0, top1 + 0.38, _z(0.46)), Vector3(0, top2 + 0.12, _z(0.47)), Vector3(0, top2 - 0.03, _z(0.5))],
			[1.0, 0.5, 0.0, 0.0, 0.4, 1.0], X, 0.022, fin, tip)
	var g3 := _girth(0.75)
	var t3 := g3.z + g3.y
	_fin(fs, Vector3(0, t3 + 0.03, _z(0.76)), [
			Vector3(0, t3 - 0.02, _z(0.72)), Vector3(0, t3 + 0.11, _z(0.76)), Vector3(0, t3 + 0.07, _z(0.8)), Vector3(0, t3 - 0.02, _z(0.8))],
			[1.0, 0.0, 0.0, 1.0], X, 0.01, fin, tip)
	var b3 := g3.z - g3.y
	_fin(fs, Vector3(0, b3 - 0.03, _z(0.78)), [
			Vector3(0, b3 + 0.02, _z(0.74)), Vector3(0, b3 - 0.09, _z(0.79)), Vector3(0, b3 - 0.05, _z(0.82)), Vector3(0, b3 + 0.02, _z(0.82))],
			[1.0, 0.0, 0.0, 1.0], X, 0.01, fin, tip)
	# The tail: a long upper lobe, a notch and a shorter lower lobe.
	var ze := _z(1.0)
	var gt := _girth(0.97)
	_fin(fs, Vector3(0, gt.z + 0.03, ze + 0.06), [
			Vector3(0, gt.z + gt.y, _z(0.93)), Vector3(0, gt.z + 0.22, ze + 0.12), Vector3(0, gt.z + 0.5, ze + 0.4),
			Vector3(0, gt.z + 0.44, ze + 0.43), Vector3(0, gt.z + 0.08, ze + 0.16), Vector3(0, gt.z - 0.02, ze + 0.17),
			Vector3(0, gt.z - 0.26, ze + 0.27), Vector3(0, gt.z - 0.24, ze + 0.2), Vector3(0, gt.z - gt.y, _z(0.95))],
			[1.0, 0.5, 0.0, 0.0, 0.3, 0.3, 0.0, 0.0, 1.0], X, 0.016, fin, tip)
	for sx: float in [-1.0, 1.0]:
		# Pectorals: long, swept back and angled down from under the gills.
		var gp := _girth(0.3)
		var rz := gp.z - gp.y * 0.55
		var nrm := Vector3(sx * 0.35, 1.0, 0.0).normalized()
		_fin(fs, Vector3(sx * gp.x * 1.1, rz - 0.02, _z(0.33)), [
				Vector3(sx * gp.x * 0.85, rz, _z(0.27)), Vector3(sx * (gp.x + 0.22), rz - 0.08, _z(0.31)),
				Vector3(sx * (gp.x + 0.46), rz - 0.2, _z(0.42)), Vector3(sx * (gp.x + 0.4), rz - 0.17, _z(0.44)),
				Vector3(sx * gp.x * 0.85, rz + 0.01, _z(0.38))],
				[1.0, 0.4, 0.0, 0.0, 1.0], nrm, 0.018, fin, tip)
		# Pelvic fins: small, near the vent.
		var gv := _girth(0.6)
		var vz := gv.z - gv.y * 0.7
		_fin(fs, Vector3(sx * gv.x * 0.9, vz - 0.02, _z(0.61)), [
				Vector3(sx * gv.x * 0.6, vz, _z(0.58)), Vector3(sx * (gv.x + 0.12), vz - 0.08, _z(0.64)),
				Vector3(sx * (gv.x + 0.06), vz - 0.07, _z(0.66)), Vector3(sx * gv.x * 0.6, vz, _z(0.64))],
				[1.0, 0.0, 0.0, 1.0], Vector3(sx * 0.5, 1.0, 0.0).normalized(), 0.01, fin, tip)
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
