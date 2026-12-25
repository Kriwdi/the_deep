class_name Moray
extends Node3D
## A moray eel in its lair, a crevice in the rock (GDD 4: Zone 1 hazards).
## It sits with its head out, opening and closing its mouth to breathe and
## turning to watch divers that come near; if one comes too close in front
## of it, it lunges with its jaws wide open and snaps back into the hole.
## Faces -Z (out of the wall), like look_at.

const REACH := 2.6
const DAMAGE := 14.0
const BODY_LEN := 2.1
const MOUTH_Y := -0.012  # the mouth line on the head (local)

var _eel: Node3D
var _head: Node3D
var _jaw: Node3D
var _t := 0.0
var _lunge := 0.0
var _cooldown := 0.0
var _coil := 0.0      # the wind-up before a strike: it draws back and hisses
const COIL := 0.5
var _watch := Vector2.ZERO  # head yaw / pitch toward a diver


func _ready() -> void:
	Logbook.tag(self, "moray")
	_t = float(hash(str(position)) % 1000) * 0.01
	_build_lair()
	_eel = Node3D.new()
	add_child(_eel)
	var body_mat := SeaLife.creature_mat(0, {"length": BODY_LEN, "amp": 0.05, "speed": 2.2, "sheen": 0.45, "skin": 4, "skin_scale": 0.03, "skin_bump": 0.6})
	var head_mat := SeaLife.creature_mat(0, {"length": BODY_LEN, "amp": 0.0, "sheen": 0.45, "skin": 4, "skin_scale": 0.03, "skin_bump": 0.6})
	var body := MeshInstance3D.new()
	body.mesh = MeshLib.cached("moray5_body", _build_body)
	body.material_override = body_mat
	_eel.add_child(body)
	_head = Node3D.new()
	_eel.add_child(_head)
	var head := MeshInstance3D.new()
	head.mesh = MeshLib.cached("moray5_head", _build_head)
	head.material_override = head_mat
	_head.add_child(head)
	_jaw = Node3D.new()
	_jaw.position = Vector3(0, MOUTH_Y, 0.02)  # hinge at the back of the mouth
	_head.add_child(_jaw)
	var jaw := MeshInstance3D.new()
	jaw.mesh = MeshLib.cached("moray5_jaw", _build_jaw)
	jaw.material_override = head_mat
	_jaw.add_child(jaw)


## A dark crevice ringed with rough, encrusted rocks.
func _build_lair() -> void:
	var cave := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.26
	cyl.bottom_radius = 0.2
	cyl.height = 1.6
	cyl.radial_segments = 14
	cyl.cap_top = false
	cave.mesh = cyl
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.015, 0.014, 0.012)
	dark.roughness = 1.0
	dark.cull_mode = BaseMaterial3D.CULL_FRONT  # seen from inside
	cave.material_override = dark
	cave.rotation.x = PI / 2
	cave.position = Vector3(0, 0, 1.0)  # mouth set back behind the rocks
	cave.scale = Vector3(1.25, 1, 0.95)
	add_child(cave)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(position))
	# Scanned mossy rocks frame the hole (the same scans as the reef), so the
	# lair reads as part of the seabed rather than a pile of grey blobs.
	var scans: Array = []
	for set_name in ["rock_moss_set_01", "rock_moss_set_02", "boulder_01"]:
		scans.append_array(Assets.meshes(set_name))
	for k in 9:
		var a := TAU * k / 9.0 + rng.randf_range(-0.2, 0.2)
		var size := rng.randf_range(0.75, 1.05) * (1.2 if sin(a) > 0.3 else 1.0)
		var r := 0.3 + size * 0.38
		var holder := Node3D.new()
		holder.position = Vector3(cos(a) * r * 1.15, sin(a) * r * 0.95, 0.3 + rng.randf_range(0.0, 0.25))
		holder.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
		add_child(holder)
		var mi := MeshInstance3D.new()
		if scans.is_empty():
			mi.mesh = MeshLib.rock(rng.randi() % 4, Color(0.3, 0.28, 0.24), Color(0.22, 0.3, 0.18))
			mi.material_override = SeaLife.textured_mat("rock_face_03", "", 1.2, 0.85)
			holder.scale = Vector3.ONE * size * 0.5
		else:
			var info: Dictionary = scans[rng.randi() % scans.size()]
			var aabb: AABB = info.aabb
			mi.mesh = info.mesh
			mi.position = -aabb.get_center()
			holder.scale = Vector3.ONE * size / maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
		mi.visibility_range_end = 60.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)
	# Small encrusting sponges on the rim.
	var st := MeshLib.begin()
	for k in 7:
		var a := rng.randf() * TAU
		var r2 := rng.randf_range(0.45, 0.6)
		var base := Vector3(cos(a) * r2 * 1.1, sin(a) * r2, 0.05)
		var c: Color = [Color(0.55, 0.25, 0.1), Color(0.45, 0.12, 0.16), Color(0.5, 0.42, 0.2)][k % 3]
		var s := rng.randf_range(0.04, 0.08)
		MeshLib.sphere_into(st, base, Vector3(s, s, s * 0.5), c, 7, 4)
	var deco := MeshInstance3D.new()
	deco.mesh = MeshLib.finish(st, true)
	deco.material_override = SeaLife.reef_mat(0.2)
	deco.visibility_range_end = 50.0
	add_child(deco)


## Mottled green-brown skin with pale yellow freckles.
static func _skin(z: float, a: float) -> Color:
	var base := Color(0.028, 0.026, 0.014)
	var mid := Color(0.065, 0.055, 0.025)
	var spot := Color(0.3, 0.26, 0.11)
	var belly := Color(0.09, 0.085, 0.05)
	# Dark reticulated skin: a coarse marbling plus fine pale freckles.
	var m := sin(a * 3.0 + z * 13.0) * sin(z * 19.0 - a * 2.0)
	var n := sin(a * 9.0 + z * 61.0) * sin(z * 83.0 - a * 7.0) + 0.6 * sin(a * 15.0 + z * 117.0)
	var c := base.lerp(mid, smoothstep(-0.2, 0.6, m))
	c = c.lerp(spot, smoothstep(0.75, 1.1, n) * 0.85)
	return c.lerp(belly, smoothstep(0.0, -0.9, sin(a)) * 0.5)


## Cross-section (half width, half height) along the body; z from the back
## of the head (0) into the hole. Morays are tall and thin, like a ribbon.
static func _section(z: float) -> Vector2:
	var k := clampf(z / BODY_LEN, 0.0, 1.0)
	var w := lerpf(0.085, 0.05, k) * (1.0 - smoothstep(0.85, 1.0, k) * 0.9)
	var h := lerpf(0.125, 0.09, k) * (1.0 - smoothstep(0.85, 1.0, k) * 0.75)
	return Vector2(w, h)


static func _build_body() -> ArrayMesh:
	var st := MeshLib.begin()
	var secs: Array = []
	for i in 16:
		var z := -0.02 + BODY_LEN * float(i) / 15.0
		var s := _section(z)
		secs.append([z, 0.0, s.x, s.y])
	MeshLib.loft_into(st, secs, 14, func(t: float, a: float, p: Vector3) -> Color: return _skin(p.z, a))
	var mesh := MeshLib.finish(st, true)
	# One continuous dorsal fin from the neck to the tail, and the anal fin
	# below; double-sided, in their own unsmoothed surface.
	var fs := MeshLib.begin()
	var fc := Color(0.035, 0.03, 0.018)
	var fe := Color(0.09, 0.08, 0.045)
	for i in 24:
		var z0 := 0.05 + i * 0.085
		var z1 := z0 + 0.085
		var h0 := _section(z0).y
		var h1 := _section(z1).y
		var fh0 := 0.045 * (1.0 - smoothstep(1.6, 2.1, z0)) * smoothstep(0.0, 0.25, z0)
		var fh1 := 0.045 * (1.0 - smoothstep(1.6, 2.1, z1)) * smoothstep(0.0, 0.25, z1)
		for sgn in [1.0, -1.0]:
			if sgn < 0.0 and z0 < 0.8:
				continue
			var k: float = 1.0 if sgn > 0.0 else 0.7
			var a := Vector3(0, sgn * (h0 - 0.01), z0)
			var b := Vector3(0, sgn * (h0 + fh0 * k), z0)
			var c := Vector3(0, sgn * (h1 + fh1 * k), z1)
			var d := Vector3(0, sgn * (h1 - 0.01), z1)
			for face in [[a, b, c, d], [a, d, c, b]]:
				MeshLib._tri(fs, face[0], face[1], face[2], fc, fe, fe)
				MeshLib._tri(fs, face[0], face[2], face[3], fc, fe, fc)
	return _commit_fins(fs, mesh)


static func _commit_fins(fs: SurfaceTool, mesh: ArrayMesh) -> ArrayMesh:
	fs.generate_normals()
	return fs.commit(mesh)


## Upper head: blunt snout, eyes, nostril tubes, and the dark roof of the
## mouth with a row of teeth (the lower half is the jaw).
static func _build_head() -> ArrayMesh:
	var st := MeshLib.begin()
	var secs: Array = []
	var prof := [[-0.32, 0.01, 0.01], [-0.3, 0.032, 0.035], [-0.24, 0.048, 0.058], [-0.15, 0.064, 0.085], [-0.05, 0.078, 0.112], [0.02, 0.085, 0.124], [0.06, 0.086, 0.125]]
	for s in prof:
		secs.append([s[0], 0.0, s[1], s[2]])
	var rings: Array = []
	# Loft by hand so the underside is a flat palate at the mouth line.
	for s in secs:
		var ring: Array = []
		for k in 14:
			var a := TAU * k / 14.0
			var y := maxf(sin(a) * float(s[3]), MOUTH_Y)
			ring.append(Vector3(cos(a) * float(s[2]), y, float(s[0])))
		rings.append(ring)
	_skin_rings(st, rings, Color(0.1, 0.075, 0.07), MOUTH_Y)
	# Eyes: small, high and forward, with a gold ring.
	for sx in [-1.0, 1.0]:
		MeshLib.sphere_into(st, Vector3(sx * 0.056, 0.05, -0.18), Vector3(0.008, 0.013, 0.013), Color(0.6, 0.5, 0.2), 8, 5)
		MeshLib.sphere_into(st, Vector3(sx * 0.062, 0.051, -0.181), Vector3(0.004, 0.008, 0.008), Color(0.01, 0.01, 0.01), 6, 4)
		MeshLib.tube_into(st, [Vector3(sx * 0.016, 0.02, -0.29), Vector3(sx * 0.02, 0.032, -0.318)], [0.004, 0.003], 5, Color(0.12, 0.11, 0.06))
	# Upper teeth along the palate edge, pointing down and back.
	for i in 7:
		var z := -0.29 + i * 0.035
		var hw := lerpf(0.024, 0.07, float(i) / 6.0)
		var tl := 0.016 if i < 2 else 0.01
		for sx in [-1.0, 1.0]:
			var b := Vector3(sx * hw * 0.8, MOUTH_Y + 0.003, z)
			MeshLib.tube_into(st, [b, b + Vector3(0, -tl, 0.004)], [0.003, 0.0006], 4, Color(0.82, 0.8, 0.7))
	return MeshLib.finish(st, true)


## Lower jaw, hinged at the back of the mouth (origin), with its own teeth.
static func _build_jaw() -> ArrayMesh:
	var st := MeshLib.begin()
	var prof := [[-0.31, 0.02, 0.014], [-0.25, 0.04, 0.03], [-0.15, 0.062, 0.05], [-0.02, 0.08, 0.075]]
	var rings: Array = []
	for s in prof:
		var ring: Array = []
		for k in 14:
			var a := TAU * k / 14.0
			var y := minf(sin(a) * float(s[2]), 0.0)
			ring.append(Vector3(cos(a) * float(s[1]), y, float(s[0]) - 0.02))
		rings.append(ring)
	_skin_rings(st, rings, Color(0.09, 0.068, 0.062), 0.0)
	for i in 6:
		var z := -0.29 + i * 0.04
		var hw := lerpf(0.018, 0.06, float(i) / 5.0)
		for sx in [-1.0, 1.0]:
			var b := Vector3(sx * hw * 0.8, -0.002, z)
			MeshLib.tube_into(st, [b, b + Vector3(0, 0.011, 0.003)], [0.003, 0.0006], 4, Color(0.82, 0.8, 0.7))
	return MeshLib.finish(st, true)


## Joins rings into a closed skin; the flat (mouth) side is painted `inside`.
static func _skin_rings(st: SurfaceTool, rings: Array, inside: Color, flat_y: float) -> void:
	var n := rings.size()
	var segs: int = rings[0].size()
	var col := func(p: Vector3) -> Color:
		return inside if absf(p.y - flat_y) < 0.0005 and absf(p.x) < 0.07 else _skin(p.z + 0.4, atan2(p.y, p.x))
	for i in n - 1:
		for k in segs:
			var k2 := (k + 1) % segs
			var a: Vector3 = rings[i][k]
			var b: Vector3 = rings[i][k2]
			var c: Vector3 = rings[i + 1][k]
			var d: Vector3 = rings[i + 1][k2]
			MeshLib._tri(st, a, c, b, col.call(a), col.call(c), col.call(b))
			MeshLib._tri(st, b, c, d, col.call(b), col.call(c), col.call(d))
	var tip: Array = rings[0]
	var ctr := Vector3.ZERO
	for p in tip:
		ctr += p
	ctr /= tip.size()
	for k in segs:
		var k2 := (k + 1) % segs
		MeshLib._tri(st, ctr, tip[k], tip[k2], col.call(ctr), col.call(tip[k]), col.call(tip[k2]))


func _process(delta: float) -> void:
	_t += delta
	_cooldown = maxf(0.0, _cooldown - delta)
	var fwd := -global_transform.basis.z
	# Watch the nearest diver in front.
	var target := Vector2.ZERO
	var near: Node3D = null
	for d in BuildKit.divers_near(get_tree(), global_position, 6.0):
		var to: Vector3 = d.global_position - global_position
		if fwd.dot(to.normalized()) > 0.1:
			near = d
			var lt := global_transform.basis.inverse() * to
			target = Vector2(clampf(atan2(-lt.x, -lt.z), -0.6, 0.6), clampf(atan2(lt.y, Vector2(lt.x, lt.z).length()), -0.4, 0.4))
			break
	_watch = _watch.lerp(target, 1.0 - exp(-3.0 * delta))
	# Idle: the head well out, swaying; the mouth opens and closes (breathing).
	var out := 0.42 + sin(_t * 0.6) * 0.08 + (0.1 if near else 0.0)
	var gape := (sin(_t * 2.0) * 0.5 + 0.5) * 0.35
	if _coil > 0.0:
		# Drawn back into the hole, jaws wide, trembling: the tell.
		var c := 1.0 - _coil / COIL
		out -= 0.3 * smoothstep(0.0, 0.5, c)
		gape = lerpf(gape, 0.8, smoothstep(0.0, 0.4, c))
		out += sin(_t * 60.0) * 0.015
	if _lunge > 0.0:
		_lunge = maxf(0.0, _lunge - delta)
		var u := 1.0 - _lunge / 0.8
		# Shoot out fast, hold a moment with the jaws wide, slide back.
		var k := smoothstep(0.0, 0.25, u) * (1.0 - smoothstep(0.45, 1.0, u))
		out += k * (REACH - 0.7)
		gape = lerpf(gape, 1.1, smoothstep(0.0, 0.2, u) * (1.0 - smoothstep(0.35, 0.6, u)))
	_jaw.rotation.x = -gape
	_head.rotation.x = gape * 0.25  # the head tips up a little as it gapes
	_eel.position = Vector3(sin(_t * 1.1) * 0.04, sin(_t * 0.8) * 0.03, -out + 0.35)
	_eel.rotation.y = sin(_t * 0.9) * 0.15 + _watch.x
	_eel.rotation.x = _watch.y
	if _coil > 0.0:
		_coil -= delta
		if _coil <= 0.0:
			_strike(fwd)
		return
	if _cooldown > 0.0:
		return
	for d in BuildKit.divers_near(get_tree(), global_position, REACH + 0.4):
		var to: Vector3 = d.global_position - global_position
		if fwd.dot(to.normalized()) < 0.35:
			continue
		_coil = COIL
		Sfx.play_at("hiss", global_position, -2.0, 1.4, 5.0, 25.0)
		break


## The lunge itself: it bites whoever is still in front of the hole.
func _strike(fwd: Vector3) -> void:
	_lunge = 0.8
	_cooldown = 3.0
	Sfx.play_at("snap", global_position, 2.0, 1.0, 6.0)
	var ld := WorldBuilder.local_diver(get_tree())
	if ld and ld.global_position.distance_to(global_position) < 8.0:
		Sfx.alert(0.8)
	for d in BuildKit.divers_near(get_tree(), global_position, REACH + 0.2):
		var to: Vector3 = d.global_position - global_position
		if fwd.dot(to.normalized()) < 0.35:
			continue
		d.take_damage(DAMAGE, fwd * 5.0, "msg_moray")
