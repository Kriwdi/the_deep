class_name CavernDepths
extends RefCounted
## Zone 3 – "Cavern Depths", map "Flooded Mine" (GDD section 4): a closed
## cave system under a rock roof that follows the floor. The shared parts
## (terrain, roof, caves, shaft, tunnels, air bell, safe room, currents,
## hazards, loot, signs) are built by Zone with the Zone 3 layout.
##
##   Lift landing     the team rides the old mine lift down to here
##   Mine Gallery     the timbered haulage way with rails (route 1, tight)
##   Crystal Rift     a wider natural fissure with glowing crystals (route 2)
##   Collapsed Shaft  dead end: caved-in timbers, an ore cart, rubble
##   Warm Springs     dead end: warm water, mineral chimneys, glowing mats
##   Crystal Grotto   the great cavern: giant crystals, the rescue bell
##   Bone Hall        a side cavern around the skeleton of a giant
##   The Shaft        the pit down to the tunnels and the safe room

const TIMBER := Color(0.48, 0.32, 0.18)
const IRON := Color(0.32, 0.3, 0.29)
const CRYSTAL_COLS := [Color(0.35, 0.95, 1.0), Color(0.65, 0.45, 1.0), Color(0.45, 1.0, 0.7)]

var z: Zone
var rng: RandomNumberGenerator


func _init(zone: Zone) -> void:
	z = zone
	rng = zone._rng


func build_set_pieces() -> void:
	_lift_landing()
	_crystal_grotto()
	z._build_air_pocket()
	var pk: AirPocket = z.pockets[z.pockets.size() - 1]
	z.blocked.append(Vector3(pk.position.x, pk.position.z, 10.0))
	_mine_gallery()
	_crystal_rift()
	_collapsed_shaft()
	_warm_springs()
	_bone_hall()


## Where the roof will be (the roof is built after the set pieces, so it
## can make room over the air pockets), with a safety margin.
func _ceil(x: float, zz: float) -> float:
	return -z.layout.carved_depth(x, zz) + z.layout.headroom(x, zz) - 2.0


static func timber_mat() -> Material:
	return SeaLife.textured_mat("rusty_metal_02", "rough_wood", 0.6, 0.75, 0.85, 0.6, 1.8)


func _add_mesh(st: SurfaceTool, mat: Material, range_end: float = 0.0, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	mi.material_override = mat
	if range_end > 0.0:
		mi.visibility_range_end = range_end
	(parent if parent else z._decor).add_child(mi)
	return mi


## A round, non-snagging collider (posts, bones, crystals).
func _solid_capsule(a: Vector3, b: Vector3, r: float) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = r
	cap.height = maxf(a.distance_to(b) + r * 2.0, r * 2.01)
	cs.shape = cap
	body.add_child(cs)
	z.add_child(body)
	var up := (b - a).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	body.global_transform = Transform3D(Basis(side, up, side.cross(up)).orthonormalized(), (a + b) * 0.5)


# ---------------------------------------------------------------- arrival

## The old mine lift: a timber-and-iron cage at the foot of its shaft, its
## cable running up into the roof, a caged lamp, and the start pack.
func _lift_landing() -> void:
	var st0: Dictionary = z.layout.basin("lagoon")
	var c: Vector2 = st0.c
	var fl := z._floor(Vector3(c.x, 0, c.y))
	z.spawn_point = fl + Vector3(-1.6, 5.0, -0.8)
	# Face the way on: between the two route mouths.
	var ka: Vector4 = z.layout.path("kelp").pts[0]
	var ta: Vector4 = z.layout.path("terraces").pts[0]
	var look := Vector2((ka.x + ta.x) * 0.5, (ka.y + ta.y) * 0.5) - Vector2(z.spawn_point.x, z.spawn_point.z)
	z.spawn_yaw = atan2(-look.x, -look.y)
	var root := Node3D.new()
	root.name = "MineLift"
	root.position = fl
	z.add_child(root)
	var st := MeshLib.begin()
	var hx := 1.6
	var hy := 3.0
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			MeshLib.box_into(st, Vector3(sx * hx, hy * 0.5, sz * hx), Vector3(0.09, hy * 0.5, 0.09), TIMBER)
	for y in [0.12, hy]:
		for k in 4:
			var b := Basis(Vector3.UP, PI * 0.5 * k)
			MeshLib.box_into(st, b * Vector3(hx, y, 0), Vector3(0.08, 0.07, hx), TIMBER, b)
	# Iron grille on three sides, the gate side open.
	for k in 3:
		var b2 := Basis(Vector3.UP, PI * 0.5 * k)
		for i in 7:
			var t := -hx + (i + 1) * hx * 2.0 / 8.0
			MeshLib.tube_into(st, [b2 * Vector3(t, 0.15, -hx), b2 * Vector3(t, hy, -hx)], [0.018, 0.018], 4, IRON)
		MeshLib.tube_into(st, [b2 * Vector3(-hx, hy * 0.55, -hx), b2 * Vector3(hx, hy * 0.55, -hx)], [0.02, 0.02], 4, IRON)
	# Floor planks.
	for i in 8:
		var x := -hx + 0.2 + i * (hx * 2.0 - 0.4) / 7.0
		MeshLib.box_into(st, Vector3(x, 0.2, 0), Vector3(0.19, 0.04, hx - 0.05), TIMBER.lightened(rng.randf_range(-0.1, 0.1)))
	# Hoist bow and the cable up into the shaft.
	MeshLib.tube_into(st, [Vector3(-hx, hy, 0), Vector3(-0.6, hy + 0.9, 0), Vector3(0.6, hy + 0.9, 0), Vector3(hx, hy, 0)],
			[0.06, 0.06, 0.06, 0.06], 5, IRON)
	var top := _ceil(fl.x, fl.z) + 2.0 - fl.y + 4.0
	MeshLib.tube_into(st, [Vector3(0, hy + 0.9, 0), Vector3(0, top, 0)], [0.035, 0.035], 4, Color(0.22, 0.22, 0.22))
	MeshLib.tube_into(st, [Vector3(0.9, 0, -2.6), Vector3(0.9, top, -2.6)], [0.025, 0.025], 4, Color(0.22, 0.22, 0.22))
	_add_mesh(st, timber_mat(), 0.0, root)
	var floor_body := BuildKit.box(root, Vector3(0, 0.12, 0), Vector3(hx * 2.0, 0.2, hx * 2.0), TIMBER)
	for mi in floor_body.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).visible = false  # the planks are the visible floor
	BuildKit.box(root, Vector3(0, hy, 0), Vector3(hx * 2.0, 0.12, hx * 2.0), TIMBER)
	var lamp := Assets.model("caged_hanging_light", Color(0.8, 0.75, 0.7))
	lamp.position = Vector3(hx - 0.35, hy - 0.45, hx - 0.35)
	root.add_child(lamp)
	var light := FlickerLight.new()
	light.light_color = Color(1.0, 0.72, 0.4)
	light.light_energy = 2.4
	light.omni_range = 16.0
	light.position = lamp.position + Vector3(0, -0.2, 0)
	root.add_child(light)
	BuildKit.mesh(root, BuildKit.low_poly_sphere(0.09), light.position, BuildKit.mat(Color(1.0, 0.75, 0.4), 4.0))
	z.blocked.append(Vector3(fl.x, fl.z, 5.0))
	z.add_supply_crate(fl + Vector3(0.2, 0.22, -0.7), 0.0)
	# The way on is marked by the miners' painted arrows on two posts.
	_mine_set(Vector3(c.x, 0, c.y) + Vector3(rng.randf_range(-6, 6), 0, -st0.r * 0.6), rng.randf() * TAU, 6.5)


# ---------------------------------------------------------------- mine gallery

## A timber set: two posts and a cap across the passage (round colliders
## on the posts only), sometimes with a lamp hanging from the cap.
func _mine_set(p: Vector3, yaw: float, half_w: float, lamp: bool = false) -> void:
	var across := Vector3(cos(yaw), 0, -sin(yaw))
	var a := p + across * half_w
	var b := p - across * half_w
	var fa := z.floor_height(a.x, a.z)
	var fb := z.floor_height(b.x, b.z)
	var cap_y := minf(_ceil(p.x, p.z) + 1.4, maxf(fa, fb) + 5.5)
	if cap_y - maxf(fa, fb) < 3.2:
		return  # too low here
	var st := MeshLib.begin()
	var lean := rng.randf_range(-0.12, 0.12)
	var ta := Vector3(a.x, cap_y, a.z) + across * lean
	var tb := Vector3(b.x, cap_y, b.z) - across * lean * 0.5
	MeshLib.tube_into(st, [Vector3(a.x, fa - 0.3, a.z), ta], [0.17, 0.15], 6, TIMBER, TIMBER.darkened(0.2))
	MeshLib.tube_into(st, [Vector3(b.x, fb - 0.3, b.z), tb], [0.17, 0.15], 6, TIMBER, TIMBER.darkened(0.2))
	var sag := Vector3(0, -rng.randf_range(0.0, 0.35), 0)
	MeshLib.tube_into(st, [ta + across * 0.4, (ta + tb) * 0.5 + sag, tb - across * 0.4], [0.16, 0.17, 0.16], 6, TIMBER.darkened(0.1))
	# Lagging boards over the cap.
	for k in 3:
		var q := ta.lerp(tb, 0.25 + k * 0.25) + sag * 0.7 + Vector3(0, 0.2, 0)
		MeshLib.box_into(st, q, Vector3(0.12, 0.03, 0.9), TIMBER.lightened(0.05), Basis(Vector3.UP, yaw))
	_add_mesh(st, timber_mat(), 90.0)
	_solid_capsule(Vector3(a.x, fa, a.z), ta, 0.17)
	_solid_capsule(Vector3(b.x, fb, b.z), tb, 0.17)
	if lamp:
		var lm := Assets.model("caged_hanging_light", Color(0.75, 0.7, 0.65))
		lm.position = (ta + tb) * 0.5 + sag + Vector3(0, -0.45, 0)
		z._decor.add_child(lm)
		var light := FlickerLight.new()
		light.light_color = Color(1.0, 0.7, 0.38)
		light.light_energy = 1.3
		light.omni_range = 11.0
		light.position = lm.position + Vector3(0, -0.25, 0)
		z._decor.add_child(light)
	z.blocked.append(Vector3(a.x, a.z, 1.2))
	z.blocked.append(Vector3(b.x, b.z, 1.2))


## Rails along the floor of a path (two thin bars on sleepers, no collision).
func _rails(pts: Array, from_i: int, to_i: int, off: float) -> void:
	var st := MeshLib.begin()
	for i in range(from_i, mini(to_i, pts.size() - 1)):
		var v: Vector4 = pts[i]
		var nx: Vector4 = pts[i + 1]
		var a := Vector3(v.x, 0, v.y)
		var b := Vector3(nx.x, 0, nx.y)
		var along := (b - a).normalized()
		var side := along.cross(Vector3.UP)
		var n := int(a.distance_to(b) / 1.2)
		var prev_l := Vector3.INF
		var prev_r := Vector3.INF
		for s in n + 1:
			var q := a.lerp(b, float(s) / n) + side * off
			if not z.layout.is_open(q.x, q.z):
				prev_l = Vector3.INF
				continue
			var fy := z.floor_height(q.x, q.z)
			if rng.randf() < 0.85:
				MeshLib.box_into(st, Vector3(q.x, fy + 0.04, q.z), Vector3(0.7, 0.05, 0.11), TIMBER.darkened(0.25),
						Basis(Vector3.UP, atan2(along.x, along.z)))
			var l := Vector3(q.x, fy + 0.12, q.z) + side * 0.45
			var r := Vector3(q.x, fy + 0.12, q.z) - side * 0.45
			if prev_l != Vector3.INF and absf(l.y - prev_l.y) < 0.8:
				MeshLib.tube_into(st, [prev_l, l], [0.035, 0.035], 4, IRON, IRON, false)
				MeshLib.tube_into(st, [prev_r, r], [0.035, 0.035], 4, IRON, IRON, false)
			prev_l = l
			prev_r = r
	_add_mesh(st, timber_mat(), 70.0)


## An ore cart (optionally tipped over), with a crate of supplies in it.
func _ore_cart(p: Vector3, yaw: float, tipped: bool, items: Array = []) -> void:
	var fl := z._floor(p)
	var root := Node3D.new()
	root.position = fl + Vector3(0, 0.0 if not tipped else 0.45, 0)
	root.rotation = Vector3(0, yaw, PI * 0.5 * 0.95 if tipped else rng.randf_range(-0.05, 0.05))
	z.add_child(root)
	var st := MeshLib.begin()
	var rust := Color(0.42, 0.3, 0.24)
	# Tapered tub.
	MeshLib.box_into(st, Vector3(0, 0.42, 0), Vector3(0.48, 0.05, 0.75), rust)
	for sx: float in [-1.0, 1.0]:
		MeshLib.box_into(st, Vector3(sx * 0.5, 0.78, 0), Vector3(0.04, 0.36, 0.78), rust.darkened(0.1), Basis(Vector3.FORWARD, sx * -0.12))
	for sz: float in [-1.0, 1.0]:
		MeshLib.box_into(st, Vector3(0, 0.78, sz * 0.78), Vector3(0.56, 0.36, 0.04), rust.darkened(0.15))
	# Wheels and axles.
	for sz: float in [-0.5, 0.5]:
		MeshLib.tube_into(st, [Vector3(-0.52, 0.2, sz), Vector3(0.52, 0.2, sz)], [0.04, 0.04], 5, IRON)
		for sx: float in [-0.45, 0.45]:
			MeshLib.tube_into(st, [Vector3(sx - 0.04, 0.2, sz), Vector3(sx + 0.04, 0.2, sz)], [0.19, 0.19], 10, IRON.darkened(0.2))
	# Ore heap.
	if not tipped:
		for i in 7:
			MeshLib.sphere_into(st, Vector3(rng.randf_range(-0.3, 0.3), 1.05, rng.randf_range(-0.5, 0.5)),
					Vector3.ONE * rng.randf_range(0.14, 0.24), Color(0.3, 0.28, 0.27), 5, 3)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, false)
	mi.material_override = SeaLife.textured_mat("rusty_metal_02", "", 0.5, 0.6, 0.9, 0.7, 1.8)
	mi.visibility_range_end = 90.0
	root.add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	var hp := PackedVector3Array()
	for sx: float in [-0.56, 0.56]:
		for sy: float in [0.05, 1.15]:
			for sz: float in [-0.82, 0.82]:
				hp.append(Vector3(sx, sy, sz))
	hull.points = hp
	cs.shape = hull
	body.add_child(cs)
	root.add_child(body)
	z.blocked.append(Vector3(fl.x, fl.z, 2.5))
	if not items.is_empty():
		z.add_crate(fl + Vector3(cos(yaw) * 1.6, -0.06, -sin(yaw) * 1.6), LootCrate.WOOD, items)


## The narrow route: timber sets every few metres, rails on the floor,
## lamps at intervals, a cart now and then.
func _mine_gallery() -> void:
	var path: Dictionary = z.layout.path("kelp")
	var pts: Array = path.pts
	_rails(pts, 0, pts.size() - 1, rng.randf_range(-1.0, 1.0))
	var n := 0
	for i in pts.size() - 1:
		var v: Vector4 = pts[i]
		var nx: Vector4 = pts[i + 1]
		var a := Vector3(v.x, 0, v.y)
		var b := Vector3(nx.x, 0, nx.y)
		var along := (b - a).normalized()
		var yaw := atan2(along.x, along.z)
		var steps := int(a.distance_to(b) / 9.0)
		for s in steps:
			var p := a.lerp(b, (s + 0.5) / steps)
			var hw := minf(v.w, nx.w) * 0.78
			if z.is_blocked(p.x, p.z):
				continue
			_mine_set(p, yaw, hw, n % 3 == 1)
			n += 1
	# Two carts against the walls.
	for k in 2:
		var i := rng.randi_range(1, pts.size() - 3)
		var v: Vector4 = pts[i]
		var nx: Vector4 = pts[i + 1]
		var along := Vector3(nx.x - v.x, 0, nx.y - v.y).normalized()
		var p := Vector3(lerpf(v.x, nx.x, 0.5), 0, lerpf(v.y, nx.y, 0.5)) + along.cross(Vector3.UP) * v.w * 0.55 * (1.0 if k == 0 else -1.0)
		if z.layout.is_open(p.x, p.z) and not z.is_blocked(p.x, p.z):
			_ore_cart(p, atan2(along.x, along.z) + PI * 0.5, k == 1, ["battery", "oxygen"] if k == 0 else [])


# ---------------------------------------------------------------- crystals

static func crystal_mat(col: Color) -> Material:
	var key := "crystal|" + col.to_html()
	if SeaLife._mats.has(key):
		return SeaLife._mats[key]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.9, 0.95, 1.0)
	m.roughness = 0.12
	m.metallic = 0.25
	m.rim_enabled = true
	m.rim = 0.6
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 1.1
	SeaLife._mats[key] = m
	return m


## A cluster of hexagonal crystals growing out of one spot, leaning out
## from the rock. Big clusters collide (capsules along the big crystals).
func _crystal_cluster(p: Vector3, size: float, col: Color, up: Vector3 = Vector3.UP, collide: bool = true) -> void:
	var st := MeshLib.begin()
	var count := rng.randi_range(5, 9)
	for i in count:
		var len := size * rng.randf_range(0.35, 1.0) * (1.0 if i > 0 else 1.25)
		var r := len * rng.randf_range(0.1, 0.16)
		var dir := (up + Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.1, 0.3), rng.randf_range(-0.7, 0.7)) * (0.0 if i == 0 else 1.0)).normalized()
		var base := p + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3)) * size * 0.4 - up * r
		var shade := col.lerp(Color.WHITE, rng.randf_range(0.2, 0.55))
		_prism_into(st, base, dir, len, r, shade)
		if collide and len > 1.6:
			_solid_capsule(base + dir * r, base + dir * (len - r), r * 0.8)
	var mi := _add_mesh(st, crystal_mat(col), 110.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	z.blocked.append(Vector3(p.x, p.z, size * 0.5 + 0.5))


## A six-sided crystal with a pointed tip (flat shaded).
func _prism_into(st: SurfaceTool, base: Vector3, dir: Vector3, len: float, r: float, col: Color) -> void:
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
	var bin := dir.cross(side)
	var body := len * 0.78
	var ring0: Array[Vector3] = []
	var ring1: Array[Vector3] = []
	for k in 6:
		var a := TAU * k / 6.0
		var o := (side * cos(a) + bin * sin(a)) * r
		ring0.append(base + o)
		ring1.append(base + dir * body + o * 0.92)
	var tip := base + dir * len
	var dark := col.darkened(0.35)
	for k in 6:
		var k2 := (k + 1) % 6
		MeshLib._tri(st, ring0[k], ring1[k], ring0[k2], dark, col, dark)
		MeshLib._tri(st, ring0[k2], ring1[k], ring1[k2], dark, col, col)
		MeshLib._tri(st, ring1[k], tip, ring1[k2], col, col.lightened(0.4), col)


## The great cavern: giant crystal clusters around the walls light it in
## cold colours; the old rescue bell stands to one side.
func _crystal_grotto() -> void:
	var b: Dictionary = z.layout.basin("wreck_basin")
	var c: Vector2 = b.c
	z._build_diving_bell(rng.randf() * TAU)
	var tp: Vector4 = z.layout.path("to_sink").pts[0]
	var route := Vector2(tp.x - c.x, tp.y - c.y).normalized()
	var lights := 0
	for k in 11:
		var a := TAU * k / 11.0 + rng.randf_range(-0.15, 0.15)
		var dir2 := Vector2(cos(a), sin(a))
		if dir2.dot(route) > 0.8:
			continue  # keep the way to the shaft clear
		var r: float = float(b.r) * rng.randf_range(0.62, 0.85)
		var p := z._floor(Vector3(c.x + dir2.x * r, 0, c.y + dir2.y * r))
		if z.is_blocked(p.x, p.z):
			continue
		var col: Color = CRYSTAL_COLS[k % CRYSTAL_COLS.size()]
		var size := rng.randf_range(2.5, 5.5)
		var lean := (Vector3(-dir2.x, 0, -dir2.y) * 0.5 + Vector3.UP).normalized()
		_crystal_cluster(p, size, col, lean)
		if lights < 4 and size > 3.5:
			var l := OmniLight3D.new()
			l.light_color = col
			l.light_energy = 1.6
			l.omni_range = 18.0
			l.position = p + Vector3(0, size * 0.6, 0) + Vector3(-dir2.x, 0, -dir2.y) * 2.0
			z._decor.add_child(l)
			lights += 1
	# A crystal pillar from floor to roof in the middle of one side.
	var pa := rng.randf() * TAU
	var pp := z._floor(Vector3(c.x + cos(pa) * b.r * 0.35, 0, c.y + sin(pa) * b.r * 0.35))
	if not z.is_blocked(pp.x, pp.z) and Vector2(cos(pa), sin(pa)).dot(route) < 0.6:
		var st := MeshLib.begin()
		var top := _ceil(pp.x, pp.z) + 2.5
		var h := top - pp.y + 0.5
		# A bundle of long crystals grown together, fanning out a little,
		# with clusters at the foot and short ones hanging from the roof.
		for k in 6:
			var a := TAU * k / 6.0 + rng.randf_range(-0.3, 0.3)
			var off := Vector3(cos(a), 0, sin(a)) * (0.0 if k == 0 else rng.randf_range(0.45, 0.8))
			var dir := (Vector3.UP + off * rng.randf_range(0.02, 0.06)).normalized()
			var len := h * (1.0 if k == 0 else rng.randf_range(0.45, 0.95))
			var r := 0.75 if k == 0 else rng.randf_range(0.3, 0.55)
			_prism_into(st, pp + off + Vector3(0, -0.5, 0), dir, len, r, Color(0.5, 0.92, 1.0).lerp(Color.WHITE, rng.randf_range(0.0, 0.3)))
		for k in 9:
			var a2 := rng.randf() * TAU
			var o2 := Vector3(cos(a2), 0, sin(a2))
			var foot := k < 6
			var base := (pp + o2 * rng.randf_range(0.9, 1.8) + Vector3(0, -0.3, 0)) if foot else (Vector3(pp.x, top - 0.5, pp.z) + o2 * rng.randf_range(0.8, 1.6))
			var dir2 := ((Vector3.UP if foot else Vector3.DOWN) + o2 * rng.randf_range(0.4, 0.9)).normalized()
			var len2 := rng.randf_range(0.8, 2.2)
			_prism_into(st, base, dir2, len2, len2 * 0.14, Color(0.45, 0.85, 1.0))
		_add_mesh(st, crystal_mat(Color(0.3, 0.85, 1.0)), 160.0)
		_solid_capsule(pp, Vector3(pp.x, top, pp.z), 1.0)
		z.blocked.append(Vector3(pp.x, pp.z, 3.0))
	var ctr := z._floor(Vector3(c.x, 0, c.y))
	z._cell_candidates.append(z._floor(ctr + Vector3(rng.randf_range(-10, 10), 0, rng.randf_range(-10, 10))) + Vector3(0, 0.9, 0))
	z.add_crate(z._floor(Vector3(c.x - route.y * 14.0, 0, c.y + route.x * 14.0)) + Vector3(0, -0.06, 0), LootCrate.CASE, ["medkit", "battery", "warmth"])
	z.add_crate(z._floor(Vector3(c.x + route.y * 16.0, 0, c.y - route.x * 16.0)) + Vector3(0, -0.06, 0), LootCrate.STRONG, ["relic", "coin", "coin"])
	# Pale cave fish around the crystals.
	for i in 2:
		var school := FishSchool.new()
		school.kind = "cave"
		school.count = 40
		school.seed_value = z.seed_value + 60 + i
		school.position = Vector3(c.x, -float(b.depth) + 6.0 + i * 3.0, c.y) + Vector3(route.x, 0, route.y).cross(Vector3.UP) * (i * 2 - 1) * 14.0
		school.radius = 6.0
		z._decor.add_child(school)


## The wide route: small crystal clusters on the ledges along the walls.
func _crystal_rift() -> void:
	var pts: Array = z.layout.path("terraces").pts
	for i in pts.size() - 1:
		var v: Vector4 = pts[i]
		var nx: Vector4 = pts[i + 1]
		var along := Vector3(nx.x - v.x, 0, nx.y - v.y).normalized()
		var side := along.cross(Vector3.UP)
		for k in 3:
			var t := rng.randf_range(0.1, 0.9)
			var sgn := 1.0 if rng.randf() < 0.5 else -1.0
			var p := Vector3(lerpf(v.x, nx.x, t), 0, lerpf(v.y, nx.y, t)) + side * v.w * rng.randf_range(0.75, 0.95) * sgn
			if z.is_blocked(p.x, p.z):
				continue
			var fl := z._floor(p)
			_crystal_cluster(fl, rng.randf_range(0.8, 1.8), CRYSTAL_COLS[rng.randi() % CRYSTAL_COLS.size()],
					(Vector3.UP - side * sgn * 0.6).normalized(), false)


# ---------------------------------------------------------------- dead ends

## Caved-in timbers, a tipped cart and a heap of rubble at the end of an
## old side shaft; the miners left their strongbox behind.
func _collapsed_shaft() -> void:
	var b: Dictionary = z.layout.basin("kelp_hollow")
	var c: Vector2 = b.c
	var ctr := z._floor(Vector3(c.x, 0, c.y))
	var st := MeshLib.begin()
	for i in 9:
		var a := rng.randf() * TAU
		var p := ctr + Vector3(cos(a), 0, sin(a)) * rng.randf_range(3.0, 9.0)
		p.y = z.floor_height(p.x, p.z)
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.0, 0.7), rng.randf_range(-1, 1)).normalized()
		var len := rng.randf_range(2.0, 3.6)
		MeshLib.tube_into(st, [p, p + d * len], [0.15, 0.14], 6, TIMBER.darkened(rng.randf_range(0.0, 0.3)))
	_add_mesh(st, timber_mat(), 80.0)
	# Rubble heap against the far wall (no collision: the floor is there).
	var rocks := z._rock_meshes()
	for i in 10:
		var a2 := rng.randf() * TAU
		var p2 := z._floor(ctr + Vector3(cos(a2), 0, sin(a2)) * rng.randf_range(6.0, 11.0))
		var mi := MeshInstance3D.new()
		mi.mesh = rocks[rng.randi() % rocks.size()].mesh
		mi.material_override = Zone.terrain_material()
		mi.position = p2 - Vector3(0, 0.3, 0)
		mi.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
		mi.scale = Vector3.ONE * rng.randf_range(0.4, 0.9)
		mi.visibility_range_end = 90.0
		z._decor.add_child(mi)
	_ore_cart(ctr + Vector3(2.5, 0, -1.5), rng.randf() * TAU, true)
	z.add_crate(ctr + Vector3(-1.5, -0.06, 1.0), LootCrate.STRONG, ["relic", "coin", "battery"])
	z._add_pickup(ctr + Vector3(0.5, 0.6, -2.5), "warmth")
	z._cell_candidates.append(z._floor(ctr + Vector3(rng.randf_range(-5, 5), 0, rng.randf_range(-5, 5))) + Vector3(0, 0.9, 0))


## Warm water welling up through mineral chimneys: a warm patch where the
## cold eases (Zone.cold_spots with a high temperature), glowing mats and
## streams of bubbles.
func _warm_springs() -> void:
	var b: Dictionary = z.layout.basin("coral_garden")
	var c: Vector2 = b.c
	var ctr := z._floor(Vector3(c.x, 0, c.y))
	z.cold_spots.append({"c": ctr + Vector3(0, 3.0, 0), "r": 20.0, "temp": 22.0})
	var st := MeshLib.begin()
	var tw := TwilightWrecks.new(z)
	for k in 7:
		var a := rng.randf() * TAU
		var p := z._floor(ctr + Vector3(cos(a), 0, sin(a)) * rng.randf_range(2.0, 10.0)) - Vector3(0, 0.2, 0)
		var h := rng.randf_range(1.2, 3.4)
		var pts: Array = []
		var radii: Array = []
		for i in 5:
			var t := i / 4.0
			pts.append(p + Vector3(sin(t * 3.0 + k) * 0.12, h * t, cos(t * 2.0 + k) * 0.12))
			radii.append(lerpf(0.55, 0.16, t) * rng.randf_range(0.85, 1.15))
		MeshLib.tube_into(st, pts, radii, 7, Color(0.72, 0.6, 0.48), Color(0.95, 0.75, 0.45))
		z._decor.add_child(tw._seep_bubbles(p + Vector3(0, h, 0)))
		if k < 3:
			_solid_capsule(p, p + Vector3(0, h - 0.2, 0), radii[2])
	_add_mesh(st, SeaLife.reef_mat(0.3), 90.0)
	var mat_mesh := CylinderMesh.new()
	mat_mesh.height = 0.03
	mat_mesh.radial_segments = 14
	for i in 14:
		var a2 := rng.randf() * TAU
		var p2 := z._floor(ctr + Vector3(cos(a2), 0, sin(a2)) * sqrt(rng.randf()) * 13.0)
		var m := mat_mesh.duplicate() as CylinderMesh
		m.top_radius = rng.randf_range(0.7, 2.2)
		m.bottom_radius = m.top_radius
		var col := Color(1.0, 0.62, 0.2) if rng.randf() < 0.6 else Color(0.95, 0.9, 0.5)
		var mi := BuildKit.mesh(z._decor, m, p2 + Vector3(0, 0.02, 0), BuildKit.mat(col, 0.6))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.6, 0.3)
	glow.light_energy = 1.4
	glow.omni_range = 16.0
	glow.position = ctr + Vector3(0, 2.0, 0)
	z._decor.add_child(glow)
	z.add_crate(ctr + Vector3(2.0, -0.06, -1.0), LootCrate.STRONG, ["relic", "pearl", "coin"])
	z._add_pickup(ctr + Vector3(-1.5, 0.6, 1.5), "medkit")
	z._cell_candidates.append(z._floor(ctr + Vector3(rng.randf_range(-7, 7), 0, rng.randf_range(-7, 7))) + Vector3(0, 0.9, 0))


# ---------------------------------------------------------------- bone hall

static func bone_mat() -> Material:
	return SeaLife.reef_mat(0.15)


## The skeleton of a giant sea creature lying in a side cavern: a long
## spine, arched ribs to swim between, a great skull. Only the skull and
## the spine collide (round shapes).
func _bone_hall() -> void:
	var b: Dictionary = z.layout.basin("ruins")
	var c: Vector2 = b.c
	var yaw := rng.randf() * TAU
	var axis := Vector3(sin(yaw), 0, cos(yaw))
	var side := axis.cross(Vector3.UP)
	var bone := Color(0.7, 0.66, 0.56)
	var st := MeshLib.begin()
	var spine: Array = []
	var radii: Array = []
	var n := 22
	for i in n:
		var t := float(i) / (n - 1)
		var p := Vector3(c.x, 0, c.y) + axis * lerpf(-15.0, 13.0, t) + side * sin(t * 3.0) * 2.0
		p.y = z.floor_height(p.x, p.z) + lerpf(0.6, 1.6, sin(t * PI))
		spine.append(p)
		radii.append(lerpf(0.22, 0.42, sin(t * PI)))
	# Vertebrae: discs along the spine with spines on top.
	for i in n:
		var p: Vector3 = spine[i]
		var r: float = radii[i]
		var tan: Vector3 = (spine[mini(i + 1, n - 1)] - spine[maxi(i - 1, 0)]).normalized()
		MeshLib.tube_into(st, [p - tan * 0.35, p + tan * 0.35], [r, r], 8, bone.darkened(0.05), bone)
		MeshLib.tube_into(st, [p + Vector3(0, r * 0.8, 0), p + Vector3(0, r + 0.6, 0) - tan * 0.2], [r * 0.3, 0.04], 5, bone)
	# Ribs: arcs over the middle of the spine, open at the top so the
	# cage can be swum through.
	for i in range(5, 16, 2):
		var p: Vector3 = spine[i]
		var span := lerpf(2.5, 4.2, sin(float(i) / (n - 1) * PI))
		for s: float in [-1.0, 1.0]:
			var pts: Array = []
			var rr: Array = []
			for k in 7:
				var a := float(k) / 6.0 * PI * 0.62
				var q := p + side * s * sin(a) * span + Vector3(0, cos(a) * span * 0.95 - span * 0.1, 0) - axis * a * 0.3
				q.y = maxf(q.y, z.floor_height(q.x, q.z) - 0.2)
				pts.append(q)
				rr.append(lerpf(0.16, 0.07, float(k) / 6.0))
			MeshLib.tube_into(st, pts, rr, 6, bone, bone.darkened(0.2))
	# The skull at the front of the spine.
	var head: Vector3 = spine[n - 1] + axis * 2.6
	head.y = z.floor_height(head.x, head.z) + 1.3
	var hb := Basis(Vector3.UP, yaw)
	# Long skull: broad braincase tapering into a snout, with deep sockets,
	# a brow ridge and the lower jaw lying slightly open.
	var dark := Color(0.06, 0.055, 0.05)
	MeshLib.loft_into(st, [[-2.0, 0.0, 0.5, 0.45], [-1.6, 0.15, 1.3, 1.05], [-0.6, 0.2, 1.6, 1.2], [0.5, 0.05, 1.25, 0.85],
			[1.6, -0.1, 0.85, 0.55], [2.7, -0.2, 0.5, 0.35], [3.3, -0.25, 0.22, 0.16]], 16,
			func(t: float, a: float, _p: Vector3) -> Color:
				var bc := bone.darkened(0.25 * maxf(0.0, -sin(a)))
				if absf(sin(a * 7.0 + t * 9.0)) > 0.97:
					return bc.darkened(0.35)  # sutures and cracks
				return bc,
			Transform3D(hb, head))
	for s: float in [-1.0, 1.0]:
		MeshLib.sphere_into(st, head + hb * Vector3(s * 1.15, 0.35, 0.2), Vector3(0.45, 0.4, 0.5), dark, 8, 5)
		MeshLib.tube_into(st, [head + hb * Vector3(s * 1.3, 0.75, -0.5), head + hb * Vector3(s * 1.0, 0.7, 0.8)], [0.2, 0.12], 6, bone)
		MeshLib.tube_into(st, [head + hb * Vector3(s * 1.2, -0.7, -1.2), head + hb * Vector3(s * 0.9, -1.05, 0.8),
				head + hb * Vector3(s * 0.35, -0.95, 3.0)], [0.26, 0.2, 0.1], 7, bone, bone.darkened(0.2))
		for k in 6:
			var tp := head + hb * Vector3(s * lerpf(0.7, 0.3, k / 5.0), -0.45, lerpf(0.9, 2.9, k / 5.0))
			MeshLib.tube_into(st, [tp, tp + hb * Vector3(0, -0.35, 0.05)], [0.07, 0.01], 4, Color(0.78, 0.74, 0.62))
	MeshLib.sphere_into(st, head + hb * Vector3(0, -0.1, 3.1), Vector3(0.12, 0.08, 0.1), dark, 6, 3)
	_add_mesh(st, bone_mat(), 140.0)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.5
	cs.shape = sph
	body.add_child(cs)
	body.position = head
	z.add_child(body)
	for i in range(0, n - 1, 3):
		_solid_capsule(spine[i], spine[mini(i + 3, n - 1)], minf(radii[i], radii[mini(i + 3, n - 1)]))
	for i in n:
		if i % 4 == 0:
			z.blocked.append(Vector3(spine[i].x, spine[i].z, 4.0))
	z.blocked.append(Vector3(head.x, head.z, 4.0))
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(0.55, 0.85, 1.0)
	lamp.light_energy = 0.9
	lamp.omni_range = 14.0
	lamp.position = spine[n / 2] + Vector3(0, 4.0, 0)
	z._decor.add_child(lamp)
	var ctr: Vector3 = spine[n / 2]
	z._cell_candidates.append(z._floor(ctr + side * 2.0) + Vector3(0, 0.9, 0))
	z.add_crate(z._floor(ctr - side * 6.0) + Vector3(0, -0.06, 0), LootCrate.RUST, ["medkit", "coin", "warmth"])
	z._add_pickup(head + hb * Vector3(0, -0.4, 3.4), "relic")


# ---------------------------------------------------------------- decoration

## Cave life and mine debris instead of reefs and wrecks.
func scatter_decor() -> void:
	var d := z._decor
	z.scatter_rocks(false)
	# Stalagmites: short cones on the floor (decor, no collision).
	var st := MeshLib.begin()
	var stone := Color(0.7, 0.66, 0.6)
	for i in int(260 * Zone.DENSITY):
		var p: Vector3 = z._random_floor_point(0.0, 1.0, 0.95)
		if z.is_blocked(p.x, p.z):
			continue
		var room := z.roof_height(p.x, p.z) - p.y
		var h := minf(rng.randf_range(0.4, 2.2), room * 0.2)
		if h < 0.3:
			continue
		var r := h * rng.randf_range(0.22, 0.32)
		MeshLib.tube_into(st, [p - Vector3(0, 0.2, 0), p + Vector3(rng.randf_range(-0.08, 0.08), h * 0.55, 0),
				p + Vector3(0, h, rng.randf_range(-0.08, 0.08))], [r, r * 0.55, 0.03], 6, stone.darkened(0.15), stone.lightened(0.1))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	mi.material_override = Zone.terrain_material()
	mi.visibility_range_end = 70.0
	d.add_child(mi)
	# Glow worms: colonies of luminous beads on sticky threads hanging from
	# the roof of the passages, like a starry sky in the dark.
	var threads := MeshLib.begin()
	var beads := MeshLib.begin()
	var thread_col := Color(0.55, 0.7, 0.75)
	for g in 70:
		var s: Dictionary = z.layout.samples[rng.randi() % z.layout.samples.size()]
		var c0 := Vector2(s.p) + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * float(s.w) * 0.7
		for i in rng.randi_range(8, 18):
			var x: float = c0.x + rng.randf_range(-2.5, 2.5)
			var zz: float = c0.y + rng.randf_range(-2.5, 2.5)
			var rh := z.roof_height(x, zz)
			if rh == INF or rh - z.floor_height(x, zz) < 3.5:
				continue
			var top := Vector3(x, rh + 0.3, zz)
			var len := rng.randf_range(0.25, 1.1)
			MeshLib.tube_into(threads, [top, top + Vector3(0, -len, 0)], [0.006, 0.004], 3, thread_col, thread_col, false)
			MeshLib.sphere_into(beads, top + Vector3(0, -len, 0), Vector3.ONE * 0.035, Color.WHITE, 4, 2)
	var tm := _add_mesh(threads, BuildKit.smooth(thread_col, 0.4), 45.0)
	tm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bm := _add_mesh(beads, BuildKit.mat(Color(0.4, 0.95, 1.0), 5.0), 70.0)
	bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Glowing cave fungus and worm threads instead of glow plants.
	for i in int(150 * Zone.DENSITY):
		z._glow_plant(z._random_floor_point(0.0, 1.0, 0.98))
	# Mine debris (small, no collision).
	var junk := [["barrel_03", 1.1], ["Barrel_01", 1.1], ["wooden_crate_01", 1.3], ["old_military_crate", 1.0],
			["metal_tool_chest", 1.0], ["portable_generator", 0.9], ["small_lpg_tank", 1.0]]
	for i in 40:
		var j: Array = junk[rng.randi() % junk.size()]
		var p: Vector3 = z._random_floor_point(0.0, 1.0, 0.85)
		if z.is_blocked(p.x, p.z):
			continue
		var m := Assets.model(j[0], Color(0.5, 0.5, 0.48))
		m.position = p - Vector3(0, 0.08, 0)
		m.rotation = Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5))
		m.scale = Vector3.ONE * float(j[1])
		for n in m.find_children("*", "MeshInstance3D", true, false):
			(n as MeshInstance3D).visibility_range_end = 60.0
		d.add_child(m)
	# A few more timber sets on the way to the shaft.
	var tp: Array = z.layout.path("to_sink").pts
	var v0: Vector4 = tp[0]
	var v1: Vector4 = tp[1]
	var al := Vector3(v1.x - v0.x, 0, v1.y - v0.y).normalized()
	_mine_set(Vector3(lerpf(v0.x, v1.x, 0.5), 0, lerpf(v0.y, v1.y, 0.5)), atan2(al.x, al.z), v0.w * 0.8, true)
	# Pale cave crabs and cave fish.
	for i in 10:
		var crab := Crab.new()
		crab.variant = 2
		crab.zone = z
		crab.position = z._random_floor_point(0.0, 1.0, 0.8)
		crab.rotation.y = rng.randf() * TAU
		d.add_child(crab)
	for i in 6:
		var p3: Vector3 = z._random_floor_point(0.0, 1.0, 0.5)
		var school := FishSchool.new()
		school.kind = "cave"
		school.count = rng.randi_range(14, 26)
		school.seed_value = z.seed_value * 13 + i
		school.position = p3 + Vector3(0, minf(3.0, (z.roof_height(p3.x, p3.z) - p3.y) * 0.4), 0)
		school.radius = rng.randf_range(2.5, 5.0)
		school.speed = rng.randf_range(0.15, 0.3)
		d.add_child(school)
