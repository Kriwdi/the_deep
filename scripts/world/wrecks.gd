class_name Wrecks
## Big steel wrecks for Zone 2, built from code: a freighter broken in two,
## a ferry on its side and shipping containers. Each wreck is two meshes:
## the shell (hull, deck, superstructure) collides through its real faces,
## so divers can swim in through the hatches and the torn ends; the details
## (rails, ribs, barnacles) never collide, so nothing small can snag.
## Colours are vertex colours on the scanned rusty-metal texture.

const PAINTS := [Color(0.62, 0.2, 0.16), Color(0.2, 0.3, 0.45), Color(0.22, 0.38, 0.3), Color(0.75, 0.48, 0.18),
		Color(0.55, 0.55, 0.52), Color(0.45, 0.22, 0.35)]


static func material() -> ShaderMaterial:
	return SeaLife.textured_mat("rusty_metal_02", "", 0.45, 0.6, 0.85, 0.9, 3.2)


static func _noise(seed_value: int, freq: float) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = freq
	return n


## Paint that has gone over to rust and silt with age.
static func _aged(p: Vector3, base: Color, n: FastNoiseLite) -> Color:
	var c := base.lerp(Color(0.48, 0.3, 0.2), smoothstep(-0.1, 0.55, n.get_noise_3dv(p)) * 0.75)
	return c.lerp(Color(0.6, 0.62, 0.58), smoothstep(0.35, 0.8, n.get_noise_3dv(p * 2.7 + Vector3(5, 5, 5))) * 0.5)


static func _body(root: Node3D, mesh: ArrayMesh, collide: bool) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material()
	mi.visibility_range_end = 220.0
	root.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(mesh.get_faces())
		cs.shape = shape
		body.add_child(cs)
		mi.add_child(body)


## Fills the wedge between a hull lying on the floor and the floor itself
## (a heeled hull meets the ground at a sharp angle a diver can be pressed
## into): convex pieces from every vertex of the hull's lower half straight
## down into the ground, in a few slices along its length. Taking the whole
## lower half matters: stopping short of the hull's widest line would leave
## a slot under its overhang. Call once the hull is placed in the zone.
## `pick` (local vertex -> bool) chooses the vertices to hang the skirt
## from instead of the lower half (for a hull lying on its side: only its
## bottom-lying plating, so the skirt stays outside it); `lift` first raises
## the hull until the ground no longer pokes into that plating.
static func ground_skirt(hull: Node3D, zone: Zone, slices: int = 6, pick: Callable = Callable(), lift: bool = false) -> void:
	var mesh: ArrayMesh = null
	for mi in hull.find_children("*", "MeshInstance3D", false, false):
		mesh = (mi as MeshInstance3D).mesh  # the shell comes first
		break
	if mesh == null:
		return
	var faces := mesh.get_faces()
	var box := mesh.get_aabb()
	var bins: Array = []
	for i in slices:
		bins.append(PackedVector3Array())
	if lift and pick.is_valid():
		var up := 0.0
		for v in faces:
			if pick.call(v):
				var g0 := hull.global_transform * v
				up = maxf(up, zone.floor_height(g0.x, g0.z) + 0.15 - g0.y)
		hull.global_position.y += up
	var xf := hull.global_transform
	var mid_y := (xf * box.get_center()).y + 0.3
	var seen := {}
	for v in faces:
		if seen.has(v):
			continue
		seen[v] = true
		var g := xf * v
		if pick.is_valid():
			if not pick.call(v):
				continue
		elif g.y > mid_y:
			continue
		var fl := zone.floor_height(g.x, g.z)
		var bi := clampi(int((v.z - box.position.z) / maxf(box.size.z, 0.01) * slices), 0, slices - 1)
		bins[bi].append(g)
		bins[bi].append(Vector3(g.x, fl - 0.6, g.z))
	var body := StaticBody3D.new()
	body.name = "GroundSkirt"
	zone.add_child(body)
	for pts: PackedVector3Array in bins:
		if pts.size() < 8:
			continue
		var shape := ConvexPolygonShape3D.new()
		shape.points = pts
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)


# ---------------------------------------------------------------- hulls

## Cross-sections [z, half_width, keel_depth, freeboard] for a hull from z0
## to z1. bow: +1 = pointed bow at z1, -1 = rounded stern at z0, 0 = both
## (a whole ship).
static func _secs(z0: float, z1: float, w: float, k: float, f: float, bow: int, n: int) -> Array:
	var out := []
	for i in n:
		var t := float(i) / (n - 1)
		var z := lerpf(z0, z1, t)
		var hw := w
		var kd := k
		var fb := f
		if bow >= 0:
			var tb := smoothstep(z1 - 12.0, z1, z)
			hw *= 1.0 - pow(tb, 1.8) * 0.97
			kd *= 1.0 - tb * 0.25
			fb += tb * 1.6
		if bow <= 0:
			var ts := 1.0 - smoothstep(z0, z0 + 7.0, z)
			hw *= 1.0 - ts * 0.22
			kd *= 1.0 - ts * 0.45
		out.append([z, hw, kd, fb])
	return out


## Deck plating between the sections with open cargo hatches.
static func _deck_into(st: SurfaceTool, secs: Array, hatches: Array, col_fn: Callable) -> void:
	for j in secs.size() - 1:
		var a: Array = secs[j]
		var b: Array = secs[j + 1]
		var zm := (float(a[0]) + float(b[0])) * 0.5
		var open := false
		for h in hatches:
			if zm > float(h.x) and zm < float(h.y):
				open = true
		var wa: float = float(a[1]) * 1.0
		var wb: float = float(b[1]) * 1.0
		var edge := 1.7
		var strips := [[-1.0, -1.0 + edge / maxf(wa, 0.5)], [1.0 - edge / maxf(wa, 0.5), 1.0]]
		if not open:
			strips = [[-1.0, 1.0]]
		for s in strips:
			var u0: float = clampf(s[0], -1.0, 1.0)
			var u1: float = clampf(s[1], -1.0, 1.0)
			var p0 := Vector3(u0 * wa, a[3], a[0])
			var p1 := Vector3(u1 * wa, a[3], a[0])
			var p2 := Vector3(u0 * wb, b[3], b[0])
			var p3 := Vector3(u1 * wb, b[3], b[0])
			var c: Color = col_fn.call(p0)
			MeshLib._tri(st, p0, p2, p1, c, c, c)
			MeshLib._tri(st, p1, p2, p3, c, c, c)
		# Hatch coamings: low steel rims around each opening.
		if open:
			for sx in [-1.0, 1.0]:
				var x: float = sx * (wa - edge)
				MeshLib.box_into(st, Vector3(x, float(a[3]) + 0.4, zm), Vector3(0.12, 0.4, absf(float(b[0]) - float(a[0])) * 0.5 + 0.02),
						col_fn.call(Vector3(x, a[3], zm)))


## One half of a freighter broken amidships: bow (+1) or stern (-1) half,
## the torn end at z = 0. Returns a Node3D with the colliding shell and the
## detail mesh. `paint` is the hull colour.
static func freighter_half(bow: bool, paint: Color, seed_value: int) -> Node3D:
	var key := "freighter_%s_%d_%s" % ["bow" if bow else "stern", seed_value, paint.to_html()]
	var root := Node3D.new()
	root.name = "FreighterBow" if bow else "FreighterStern"
	var shell: ArrayMesh = MeshLib.cached(key, _build_freighter.bind(bow, paint, seed_value, true))
	var detail: ArrayMesh = MeshLib.cached(key + "_d", _build_freighter.bind(bow, paint, seed_value, false))
	_body(root, shell, true)
	_body(root, detail, false)
	return root


const F_W := 7.0  # half beam
const F_K := 6.0  # keel depth below the deck line origin
const F_F := 4.0  # freeboard (deck height)
const F_LEN := 34.0


static func _build_freighter(bow: bool, paint: Color, seed_value: int, shell_part: bool) -> ArrayMesh:
	var n := _noise(seed_value, 0.12)
	var tear := _noise(seed_value + 3, 0.35)
	var st := MeshLib.begin()
	var z0 := 0.0 if bow else -F_LEN
	var z1 := F_LEN if bow else 0.0
	var secs := _secs(z0, z1, F_W, F_K, F_F, 1 if bow else -1, 30)
	var col := func(p: Vector3) -> Color:
		var base := paint if p.y > -1.6 else Color(0.5, 0.2, 0.15)  # antifouling below the waterline
		if absf(p.y + 1.6) < 0.15:
			base = Color(0.85, 0.82, 0.75)
		return _aged(p, base, n)
	# Torn plates at the break: quads near z = 0 go missing raggedly.
	var holes := func(z: float, side: int, row: int) -> bool:
		var d := absf(z)
		if d > 3.5:
			return false
		return tear.get_noise_2d(row * 3.0 + side * 17.0, z * 2.0) > -0.6 + d * 0.32
	if shell_part:
		Vessels.hull_into(st, secs, col, holes)
		var hatches := [Vector2(3.5, 10.0), Vector2(13.0, 19.5)] if bow else [Vector2(-10.5, -4.0), Vector2(-19.0, -13.0)]
		var deck_secs := secs.filter(func(s: Array) -> bool: return absf(float(s[0])) > 1.6)
		_deck_into(st, deck_secs, hatches, func(p: Vector3) -> Color: return _aged(p, Color(0.42, 0.4, 0.36), n))
		if not bow:
			# Transom plate and the bridge block with its windows.
			var last: Array = secs[0]
			MeshLib.box_into(st, Vector3(0, (float(last[3]) - float(last[2])) * 0.5, z0 + 0.1),
					Vector3(float(last[1]) * 0.98, (float(last[3]) + float(last[2])) * 0.5, 0.12), col.call(Vector3(0, 0, z0)))
			var white := Color(0.78, 0.78, 0.74)
			MeshLib.box_into(st, Vector3(0, F_F + 3.5, -27.0), Vector3(5.2, 3.5, 2.6), _aged(Vector3(0, 6, -27), white, n))
			MeshLib.box_into(st, Vector3(0, F_F + 8.2, -27.0), Vector3(6.4, 1.2, 2.4), _aged(Vector3(0, 9, -27), white, n))
			# Funnel.
			MeshLib.tube_into(st, [Vector3(0, F_F, -30.0), Vector3(0, F_F + 7.5, -30.6)], [1.3, 1.1], 12,
					_aged(Vector3(0, 8, -30), Color(0.15, 0.15, 0.16), n), Color(0.6, 0.3, 0.12))
		else:
			# Forecastle deck over the bow.
			var fsecs := secs.filter(func(s: Array) -> bool: return float(s[0]) > F_LEN - 9.0)
			_deck_into(st, fsecs, [], func(p: Vector3) -> Color: return _aged(p, Color(0.42, 0.4, 0.36), n))
		return MeshLib.finish(st, false)
	# ---- details (no collision)
	var rail := Color(0.5, 0.45, 0.4)
	for sx in [-1.0, 1.0]:
		var pts := []
		for s in secs:
			if absf(float(s[0])) > 2.5:
				pts.append(Vector3(sx * float(s[1]) * 0.98, float(s[3]) + 1.0, s[0]))
		for i in range(0, pts.size(), 2):
			MeshLib.tube_into(st, [pts[i] - Vector3(0, 1.0, 0), pts[i]], [0.04, 0.04], 4, rail)
		MeshLib.tube_into(st, pts, pts.map(func(_p): return 0.045), 4, rail)
	# Exposed frames at the break.
	for k in 4:
		var z := (0.6 + k * 0.9) * (1.0 if bow else -1.0)
		var s: Array = secs[0] if bow else secs[secs.size() - 1]
		var rib := []
		for a in 11:
			var ang := PI * float(a) / 10.0
			rib.append(Vector3(-cos(ang) * float(s[1]) * 0.96, -sin(ang) * float(s[2]) * 0.92 + 0.2, z))
		rib.append(Vector3(float(s[1]) * 0.96, float(s[3]) - 0.2, z))
		rib.push_front(Vector3(-float(s[1]) * 0.96, float(s[3]) - 0.2, z))
		MeshLib.tube_into(st, rib, rib.map(func(_p): return 0.12), 5, Color(0.45, 0.28, 0.2))
	# Bridge windows, ladders and the mast.
	if not bow:
		for wx in range(-4, 5):
			MeshLib.box_into(st, Vector3(wx * 1.25, F_F + 8.3, -24.55), Vector3(0.5, 0.45, 0.05), Color(0.04, 0.06, 0.08))
		MeshLib.tube_into(st, [Vector3(0, F_F + 9.4, -27), Vector3(0, F_F + 14.0, -27.4)], [0.15, 0.1], 6, rail)
		MeshLib.tube_into(st, [Vector3(-1.6, F_F + 12.5, -27.3), Vector3(1.6, F_F + 12.5, -27.3)], [0.07, 0.07], 5, rail)
	else:
		MeshLib.tube_into(st, [Vector3(0, F_F + 1.6, 22.0), Vector3(0, F_F + 10.0, 21.6)], [0.22, 0.14], 7, rail)
		MeshLib.tube_into(st, [Vector3(-3.0, F_F + 7.5, 21.7), Vector3(3.0, F_F + 7.5, 21.7)], [0.1, 0.1], 5, rail)
		# Anchor in its hawse pipe.
		var ap := Vector3(F_W * 0.32, 1.4, F_LEN - 4.0)
		MeshLib.tube_into(st, [ap, ap + Vector3(0.3, -2.2, -0.2)], [0.15, 0.12], 6, Color(0.25, 0.22, 0.2))
	# Barnacles and growth along the hull.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for k in 140:
		var s: Array = secs[rng.randi() % secs.size()]
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var y := rng.randf_range(-float(s[2]) * 0.8, float(s[3]) * 0.8)
		var c := Vector3(side * float(s[1]) * 1.0, y, s[0])
		MeshLib.sphere_into(st, c, Vector3.ONE * rng.randf_range(0.06, 0.16), Color(0.78, 0.76, 0.68), 5, 3)
	return MeshLib.finish(st, false)


## A whole ferry, to lie on its side: a long cut in the hull (row 2-3 on the
## port side) and the open deck let divers in. White with a blue band.
static func ferry(seed_value: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Ferry"
	var shell: ArrayMesh = MeshLib.cached("ferry_%d" % seed_value, _build_ferry.bind(seed_value, true))
	var detail: ArrayMesh = MeshLib.cached("ferry_%d_d" % seed_value, _build_ferry.bind(seed_value, false))
	# Lying on its side, the open hull and the deck house formed slots
	# between themselves and the ground; it collides as one smooth lump.
	_body(root, shell, false)
	_body(root, detail, false)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := ConvexPolygonShape3D.new()
	shape.points = shell.get_faces()
	cs.shape = shape
	body.add_child(cs)
	root.add_child(body)
	return root


static func _build_ferry(seed_value: int, shell_part: bool) -> ArrayMesh:
	var n := _noise(seed_value + 11, 0.14)
	var st := MeshLib.begin()
	var secs := _secs(-15.0, 15.0, 4.6, 3.0, 2.6, 0, 22)
	var col := func(p: Vector3) -> Color:
		var base := Color(0.85, 0.85, 0.82)
		if p.y < -1.0:
			base = Color(0.18, 0.25, 0.4)
		elif absf(p.y - 0.6) < 0.25:
			base = Color(0.2, 0.4, 0.7)
		return _aged(p, base, n)
	var holes := func(z: float, side: int, row: int) -> bool:
		return side == 0 and (row == 2 or row == 3) and absf(z + 1.0) < 6.5
	if shell_part:
		Vessels.hull_into(st, secs, col, holes)
		_deck_into(st, secs, [Vector2(-7.5, 7.5)], func(p: Vector3) -> Color: return _aged(p, Color(0.5, 0.45, 0.4), n))
		# Passenger deck house, open at both ends.
		var dh := 3.6
		var wall := func(c: Vector3, h: Vector3) -> void:
			MeshLib.box_into(st, c, h, _aged(c, Color(0.88, 0.88, 0.85), n))
		wall.call(Vector3(-3.4, 2.6 + dh * 0.5, 0), Vector3(0.1, dh * 0.5, 8.0))
		wall.call(Vector3(3.4, 2.6 + dh * 0.5, 0), Vector3(0.1, dh * 0.5, 8.0))
		wall.call(Vector3(0, 2.6 + dh + 0.1, 0), Vector3(3.5, 0.12, 8.2))
		return MeshLib.finish(st, false)
	# Windows on the deck house and benches inside (details).
	for sx in [-1.0, 1.0]:
		for k in 6:
			MeshLib.box_into(st, Vector3(sx * 3.52, 4.6, -6.0 + k * 2.4), Vector3(0.04, 0.5, 0.8), Color(0.04, 0.07, 0.1))
	for k in 5:
		MeshLib.box_into(st, Vector3(0, 3.0, -6.0 + k * 3.0), Vector3(2.6, 0.12, 0.35), Color(0.5, 0.25, 0.2))
	var rail := Color(0.8, 0.8, 0.78)
	for sx in [-1.0, 1.0]:
		var pts := []
		for s in secs:
			pts.append(Vector3(sx * float(s[1]) * 0.98, float(s[3]) + 0.9, s[0]))
		MeshLib.tube_into(st, pts, pts.map(func(_p): return 0.035), 4, rail)
	return MeshLib.finish(st, false)


# ---------------------------------------------------------------- containers

const C_SIZE := Vector3(6.06, 2.59, 2.44)


## A shipping container (6 m) with corrugated walls, painted `paint`.
## open: the doors are gone and it can be entered.
static func container(paint: Color, open: bool) -> StaticBody3D:
	var key := "container_%s_%s" % [paint.to_html(), open]
	var mesh: ArrayMesh = MeshLib.cached(key, _build_container.bind(paint, open))
	var body := StaticBody3D.new()
	body.name = "Container"
	body.set_meta("container", true)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = SeaLife.textured_mat("painted_metal_shutter", "", 0.9, 0.6, 0.75, 0.8, 2.0)
	mi.visibility_range_end = 160.0
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	if open:
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(mesh.get_faces())
		cs.shape = shape
	else:
		var box := BoxShape3D.new()
		box.size = C_SIZE
		cs.shape = box
	body.add_child(cs)
	return body


static func _build_container(paint: Color, open: bool) -> ArrayMesh:
	var n := _noise(int(paint.r * 1000.0 + paint.b * 77.0), 0.5)
	var st := MeshLib.begin()
	var h := C_SIZE * 0.5
	var c := func(p: Vector3) -> Color: return _aged(p, paint, n)
	# Corrugated long walls: ridges every 0.28 m.
	for sz in [-1.0, 1.0]:
		var x := -h.x + 0.05
		var k := 0
		while x < h.x - 0.05:
			var depth := 0.03 if k % 2 == 0 else 0.0
			MeshLib.box_into(st, Vector3(x + 0.07, 0, sz * (h.z - 0.03 + depth)), Vector3(0.07, h.y - 0.08, 0.03), c.call(Vector3(x, 0, sz)))
			x += 0.14
			k += 1
	# Roof, floor, front wall.
	MeshLib.box_into(st, Vector3(0, h.y - 0.04, 0), Vector3(h.x, 0.04, h.z), c.call(Vector3(0, 1, 0)))
	MeshLib.box_into(st, Vector3(0, -h.y + 0.04, 0), Vector3(h.x, 0.04, h.z), c.call(Vector3(0, -1, 0)).darkened(0.3))
	MeshLib.box_into(st, Vector3(-h.x + 0.04, 0, 0), Vector3(0.04, h.y, h.z), c.call(Vector3(-1, 0, 0)))
	# Corner posts and rails.
	var frame := paint.darkened(0.35)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			MeshLib.box_into(st, Vector3(sx * (h.x - 0.08), 0, sz * (h.z - 0.08)), Vector3(0.09, h.y, 0.09), frame)
		for sy in [-1.0, 1.0]:
			MeshLib.box_into(st, Vector3(sx * (h.x - 0.08), sy * (h.y - 0.08), 0), Vector3(0.09, 0.09, h.z), frame)
	for sy in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			MeshLib.box_into(st, Vector3(0, sy * (h.y - 0.08), sz * (h.z - 0.08)), Vector3(h.x, 0.09, 0.09), frame)
	if not open:
		# Doors with locking bars.
		MeshLib.box_into(st, Vector3(h.x - 0.04, 0, 0), Vector3(0.04, h.y - 0.1, h.z - 0.1), c.call(Vector3(1, 0, 0)))
		for bz in [-0.85, -0.3, 0.3, 0.85]:
			MeshLib.box_into(st, Vector3(h.x + 0.02, 0, bz), Vector3(0.025, h.y - 0.2, 0.025), Color(0.4, 0.38, 0.35))
	return MeshLib.finish(st, false)


# ---------------------------------------------------------------- anchors

## A giant stockless anchor lying on the seabed (about 6 m), with collision
## only on its shank (a capsule) so nothing can wedge a diver.
static func anchor(seed_value: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Anchor"
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.cached("anchor", _build_anchor)
	mi.material_override = material()
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.5
	cap.height = 6.0
	cs.shape = cap
	cs.position = Vector3(0, 3.0, 0)
	body.add_child(cs)
	return body


static func _build_anchor() -> ArrayMesh:
	var n := _noise(41, 0.6)
	var st := MeshLib.begin()
	var iron := func(p: Vector3) -> Color: return _aged(p, Color(0.22, 0.2, 0.19), n)
	MeshLib.tube_into(st, [Vector3(0, 0.6, 0), Vector3(0, 5.6, 0)], [0.42, 0.34], 10, iron.call(Vector3(0, 2, 0)))
	# Ring.
	for k in 16:
		var a0 := TAU * k / 16.0
		var a1 := TAU * (k + 1) / 16.0
		MeshLib.tube_into(st, [Vector3(0, 6.3 + sin(a0) * 0.7, cos(a0) * 0.7), Vector3(0, 6.3 + sin(a1) * 0.7, cos(a1) * 0.7)],
				[0.14, 0.14], 6, iron.call(Vector3(0, 6, 0)), Color(-1, 0, 0), false)
	# Crown and the two arms with flukes.
	MeshLib.sphere_into(st, Vector3(0, 0.6, 0), Vector3(1.0, 0.55, 0.6), iron.call(Vector3(0, 0, 0)), 10, 5)
	for sx in [-1.0, 1.0]:
		var arm := [Vector3(sx * 0.6, 0.6, 0), Vector3(sx * 1.6, 0.9, 0), Vector3(sx * 2.3, 1.8, 0), Vector3(sx * 2.5, 2.8, 0)]
		MeshLib.tube_into(st, arm, [0.35, 0.32, 0.28, 0.18], 8, iron.call(arm[2]))
		MeshLib.box_into(st, Vector3(sx * 2.2, 2.3, 0), Vector3(0.6, 0.7, 0.12), iron.call(Vector3(sx * 2, 2, 0)),
				Basis(Vector3.FORWARD, sx * 0.5))
	return MeshLib.finish(st, true)
