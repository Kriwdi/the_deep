class_name Vessels
## Detailed boats built from code: the dive boat at the start and the
## sunken trawler wreck. Collision uses the real hull mesh, so divers can
## swim into the wreck through its holes.

## Hull from cross-sections [z, half_width, keel_depth, freeboard].
## holes(z, side, row) -> bool skips plank quads (for broken hulls).
static func hull_into(st: SurfaceTool, secs: Array, color_fn: Callable, holes: Callable = Callable()) -> void:
	var prof := [[0.0, -1.0], [0.45, -0.85], [0.8, -0.45], [0.97, 0.0], [1.0, 0.5], [1.02, 1.0]]
	var rows := prof.size()
	var rings := []
	for s in secs:
		var ring := []
		for side in [-1.0, 1.0]:
			for i in rows:
				var pr: Array = prof[i]
				var y: float = pr[1] * (s[2] if pr[1] < 0.0 else s[3])
				ring.append(Vector3(side * pr[0] * s[1], y, s[0]))
		rings.append(ring)
	for j in secs.size() - 1:
		for side in 2:
			for i in rows - 1:
				if holes.is_valid() and holes.call(secs[j][0], side, i):
					continue
				var a: Vector3 = rings[j][side * rows + i]
				var b: Vector3 = rings[j][side * rows + i + 1]
				var c: Vector3 = rings[j + 1][side * rows + i]
				var d: Vector3 = rings[j + 1][side * rows + i + 1]
				var ca: Color = color_fn.call(a)
				var cb: Color = color_fn.call(b)
				var cc: Color = color_fn.call(c)
				var cd: Color = color_fn.call(d)
				MeshLib._tri(st, a, c, b, ca, cc, cb)
				MeshLib._tri(st, b, c, d, cb, cc, cd)


static func _body(parent: Node3D, mesh: ArrayMesh, mat: Material, collide: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = mesh.create_trimesh_shape()
		body.add_child(cs)
		mi.add_child(body)
	return mi


# ---------------------------------------------------------------- dive boat

static func dive_boat() -> Node3D:
	var root := Node3D.new()
	root.name = "DiveBoat"
	var mesh: ArrayMesh = MeshLib.cached("dive_boat", _build_boat)
	_body(root, mesh, SeaLife.textured_mat("painted_metal_shutter", "wood_floor_deck", 1.2, 0.5), false)
	_boat_collision(root)
	var glass := MeshInstance3D.new()
	glass.mesh = MeshLib.cached("dive_boat_glass", func() -> ArrayMesh:
		var st := MeshLib.begin()
		var g := Color(0.15, 0.3, 0.45)
		for sx in [-1.0, 1.0]:
			for z in [-1.4, -0.4, 0.6]:
				MeshLib.box_into(st, Vector3(sx * 1.13, 1.55, z), Vector3(0.02, 0.28, 0.38), g)
		MeshLib.box_into(st, Vector3(0, 1.6, -2.03), Vector3(0.9, 0.3, 0.02), g, Basis(Vector3.RIGHT, -0.25))
		return MeshLib.finish(st, false))
	var gm := StandardMaterial3D.new()
	gm.vertex_color_use_as_albedo = true
	gm.metallic = 0.6
	gm.roughness = 0.05
	glass.material_override = gm
	root.add_child(glass)
	return root


## A few smooth convex pieces instead of the full mesh: the rails, ladder,
## tanks and mast had gaps a diver could wedge into, so only the hull (flat
## at deck height), the wheelhouse and the dive platform collide.
static func _boat_collision(root: Node3D) -> void:
	var body := StaticBody3D.new()
	body.name = "BoatBody"
	root.add_child(body)
	var hull_pts := PackedVector3Array()
	for sec in _boat_sections():
		for side in [-1.0, 1.0]:
			hull_pts.append(Vector3(side * sec[1] * 0.97, 0.75, sec[0]))
			hull_pts.append(Vector3(side * sec[1] * 0.8, -0.45 * sec[2], sec[0]))
			hull_pts.append(Vector3(side * sec[1] * 0.45, -0.85 * sec[2], sec[0]))
		hull_pts.append(Vector3(0, -sec[2], sec[0]))
	var parts := [hull_pts]
	# Wheelhouse with its roof, as one rounded block.
	parts.append(MeshLib.rounded_box(Vector3(2.5, 1.55, 3.9), 0.3).get_faces())
	# Dive platform at the stern.
	parts.append(MeshLib.rounded_box(Vector3(2.4, 0.12, 0.7), 0.05).get_faces())
	var offsets := [Vector3.ZERO, Vector3(0, 1.5, -0.2), Vector3(0, 0.0, 5.3)]
	for k in parts.size():
		var shape := ConvexPolygonShape3D.new()
		shape.points = parts[k]
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position = offsets[k]
		body.add_child(cs)


static func _boat_sections() -> Array:
	var secs := []
	for i in 12:
		var t := float(i) / 11.0
		var z := -5.0 + t * 10.0
		var w := 1.7 * pow(sin(PI * 0.5 * clampf(t * 1.6, 0.0, 1.0)), 0.7) + 0.02
		secs.append([z, w, 0.9 * (0.6 + 0.4 * minf(t * 2.0, 1.0)), 0.75 + 0.35 * pow(1.0 - t, 3.0)])
	return secs


static func _build_boat() -> ArrayMesh:
	var st := MeshLib.begin()
	var secs := _boat_sections()
	hull_into(st, secs, func(p: Vector3) -> Color:
		if p.y < -0.25:
			return Color(0.7, 0.12, 0.1)  # antifouling
		if p.y < -0.05:
			return Color(0.1, 0.25, 0.6)  # waterline stripe
		return Color(0.95, 0.95, 0.92))
	# Transom.
	var last: Array = secs[secs.size() - 1]
	MeshLib.box_into(st, Vector3(0, -0.05, last[0]), Vector3(last[1] * 0.98, 0.8, 0.04), Color(0.95, 0.95, 0.92))
	# Teak deck with planks.
	for i in 14:
		var x := -1.55 + i * 0.24
		var shade := 0.9 + 0.1 * sin(i * 2.7)
		MeshLib.box_into(st, Vector3(x, 0.72, 0.6), Vector3(0.11, 0.03, 4.3 - absf(x) * 0.6), Color(0.62, 0.44, 0.26) * shade)
	# Cabin, roof and roof rail.
	var white := Color(0.96, 0.96, 0.94)
	# Rounded wheelhouse (soft corners like a moulded hull), a lipped roof.
	MeshLib.rounded_box_into(st, Vector3(0, 1.45, -0.4), Vector3(1.1, 0.72, 1.6), 0.28, white)
	MeshLib.rounded_box_into(st, Vector3(0, 2.22, -0.2), Vector3(1.25, 0.06, 1.95), 0.05, Color(0.2, 0.45, 0.75))
	for sx in [-1.0, 1.0]:
		for z in [-1.9, -0.2, 1.5]:
			MeshLib.tube_into(st, [Vector3(sx * 1.1, 2.28, z), Vector3(sx * 1.1, 2.6, z)], [0.025, 0.025], 6, Color(0.8, 0.82, 0.85))
		MeshLib.tube_into(st, [Vector3(sx * 1.1, 2.6, -1.9), Vector3(sx * 1.1, 2.6, 1.5)], [0.025, 0.025], 6, Color(0.8, 0.82, 0.85))
	# Antenna mast, radar and light.
	MeshLib.tube_into(st, [Vector3(0, 2.28, 0.4), Vector3(0, 3.6, 0.4)], [0.04, 0.03], 6, Color(0.85, 0.85, 0.85))
	MeshLib.box_into(st, Vector3(0, 3.2, 0.4), Vector3(0.45, 0.04, 0.08), Color(0.2, 0.2, 0.22))
	MeshLib.sphere_into(st, Vector3(0, 3.65, 0.4), Vector3.ONE * 0.07, Color(1.0, 0.9, 0.5))
	# Side rails along the deck.
	for sx in [-1.0, 1.0]:
		var pts := []
		for k in 6:
			var z := -3.6 + k * 1.5
			var w := 1.62 - absf(minf(z + 1.5, 0.0)) * 0.35
			MeshLib.tube_into(st, [Vector3(sx * w, 0.75, z), Vector3(sx * w, 1.35, z)], [0.025, 0.025], 6, Color(0.8, 0.82, 0.85))
			pts.append(Vector3(sx * w, 1.35, z))
		MeshLib.tube_into(st, pts, pts.map(func(_p): return 0.03), 6, Color(0.8, 0.82, 0.85))
	# Stern dive platform and ladder.
	MeshLib.box_into(st, Vector3(0, 0.0, 5.3), Vector3(1.2, 0.05, 0.35), Color(0.6, 0.6, 0.62))
	for sx in [-0.3, 0.3]:
		MeshLib.tube_into(st, [Vector3(sx, 0.05, 5.55), Vector3(sx, -1.4, 5.7)], [0.025, 0.025], 6, Color(0.8, 0.82, 0.85))
	for k in 4:
		MeshLib.tube_into(st, [Vector3(-0.3, -0.25 - k * 0.32, 5.58 + k * 0.03), Vector3(0.3, -0.25 - k * 0.32, 5.58 + k * 0.03)], [0.02, 0.02], 5, Color(0.8, 0.82, 0.85))
	# Tank rack with yellow tanks.
	for k in 5:
		var tp := Vector3(-1.2 + k * 0.32, 0.75, 3.2)
		MeshLib.tube_into(st, [tp, tp + Vector3(0, 0.62, 0)], [0.12, 0.12], 10, Color(1.0, 0.8, 0.12))
		MeshLib.tube_into(st, [tp + Vector3(0, 0.62, 0), tp + Vector3(0, 0.72, 0)], [0.04, 0.03], 6, Color(0.6, 0.6, 0.62))
	MeshLib.box_into(st, Vector3(-0.56, 1.0, 3.2), Vector3(0.85, 0.04, 0.16), Color(0.3, 0.3, 0.32))
	# Life ring on the cabin wall.
	for k in 16:
		var a0 := TAU * k / 16.0
		var a1 := TAU * (k + 1) / 16.0
		var col := Color(0.95, 0.2, 0.1) if (k / 4) % 2 == 0 else Color(0.98, 0.98, 0.98)
		MeshLib.tube_into(st, [Vector3(1.14, 1.45 + sin(a0) * 0.28, 0.95 + cos(a0) * 0.28), Vector3(1.14, 1.45 + sin(a1) * 0.28, 0.95 + cos(a1) * 0.28)],
				[0.07, 0.07], 6, col, col, false)
	return MeshLib.finish(st, false)


# ---------------------------------------------------------------- wreck

static func wreck(seed_value: int) -> Node3D:
	var root := Node3D.new()
	root.name = "HarborWreck"
	var mesh: ArrayMesh = MeshLib.cached("wreck%d" % seed_value, _build_wreck.bind(seed_value))
	_body(root, mesh, SeaLife.reef_mat(0.7), true)
	return root


static func _build_wreck(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.45
	var st := MeshLib.begin()
	var grow := func(p: Vector3, base: Color) -> Color:
		var n := noise.get_noise_3dv(p)
		var c := base.lerp(Color(0.32, 0.42, 0.2), smoothstep(0.0, 0.5, n))  # algae
		return c.lerp(Color(0.5, 0.35, 0.22), smoothstep(0.2, 0.6, noise.get_noise_3dv(p * 2.3 + Vector3(9, 9, 9))) * 0.6)  # rust
	var secs := []
	for i in 14:
		var t := float(i) / 13.0
		var z := -7.0 + t * 14.0
		var w := 2.3 * pow(sin(PI * 0.5 * clampf(t * 1.8, 0.0, 1.0)), 0.6) + 0.02
		secs.append([z, w, 1.4, 1.3 + 0.5 * pow(1.0 - t, 2.0)])
	# A torn stern: planks missing in the aft third, ragged on the starboard side.
	var holes := func(z: float, side: int, row: int) -> bool:
		if z > 2.0 and row >= 2 and (side == 1 or row >= 4):
			return noise.get_noise_2d(z * 3.0, row * 5.0 + side * 11.0) > -0.25
		return z > -1.0 and side == 1 and row == 3 and absf(z - 0.5) < 1.2
	hull_into(st, secs, func(p: Vector3) -> Color:
		var base := Color(0.2, 0.32, 0.38) if p.y > -0.3 else Color(0.42, 0.2, 0.14)
		if absf(p.y + 0.3) < 0.08:
			base = Color(0.85, 0.85, 0.8)
		return grow.call(p, base), holes)
	# Exposed ribs over the torn stern.
	for k in 7:
		var z := 1.6 + k * 0.75
		var s: Array = secs[clampi(int((z + 7.0) / 14.0 * 13.0), 0, 13)]
		var pts := []
		for a in 9:
			var ang := PI * float(a) / 8.0
			pts.append(Vector3(-cos(ang) * s[1] * 0.97, -sin(ang) * s[2] * 0.95 + 0.0, z))
		pts.reverse()
		var rib := [pts[0] + Vector3(0, s[3] * 1.8, 0)] + pts + [pts[pts.size() - 1] + Vector3(0, s[3] * 1.2, 0)]
		MeshLib.tube_into(st, rib, rib.map(func(_p): return 0.07), 5, Color(0.35, 0.25, 0.18), Color(0.3, 0.35, 0.2))
	# Deck planks on the fore half, some missing.
	for i in 16:
		var x := -1.9 + i * 0.25
		if rng.randf() < 0.18:
			continue
		var len := rng.randf_range(2.5, 4.5)
		MeshLib.box_into(st, Vector3(x, 1.25, -2.5 + rng.randf_range(-0.4, 0.4)), Vector3(0.11, 0.04, len), grow.call(Vector3(x, 1.2, 0), Color(0.45, 0.33, 0.22)))
	# Wheelhouse: a broken frame.
	var wood := Color(0.42, 0.3, 0.2)
	for c in [Vector3(-1.0, 0, -4.0), Vector3(1.0, 0, -4.0), Vector3(-1.0, 0, -2.2), Vector3(1.0, 0, -2.2)]:
		MeshLib.box_into(st, c + Vector3(0, 2.2, 0), Vector3(0.08, 1.0, 0.08), grow.call(c, wood))
	MeshLib.box_into(st, Vector3(0, 2.3, -4.0), Vector3(1.0, 0.9, 0.05), grow.call(Vector3(0, 2, -4), Color(0.75, 0.75, 0.7)))
	MeshLib.box_into(st, Vector3(-1.0, 2.0, -3.1), Vector3(0.05, 0.7, 0.85), grow.call(Vector3(-1, 2, -3), Color(0.75, 0.75, 0.7)))
	MeshLib.box_into(st, Vector3(0.3, 3.25, -3.3), Vector3(1.1, 0.05, 0.9), grow.call(Vector3(0, 3, -3), wood), Basis(Vector3.FORWARD, 0.35))
	# Portholes along the hull.
	for sx in [-1.0, 1.0]:
		for z in [-5.0, -3.8, -2.6, -1.4]:
			var s: Array = secs[clampi(int((z + 7.0) / 14.0 * 13.0), 0, 13)]
			var c := Vector3(sx * s[1] * 1.0, 0.45, z)
			for k in 10:
				var a0 := TAU * k / 10.0
				var a1 := TAU * (k + 1) / 10.0
				MeshLib.tube_into(st, [c + Vector3(0, sin(a0), cos(a0)) * 0.2, c + Vector3(0, sin(a1), cos(a1)) * 0.2], [0.04, 0.04], 5,
						Color(0.6, 0.45, 0.2), Color(0.6, 0.45, 0.2), false)
			MeshLib.box_into(st, c, Vector3(0.02, 0.17, 0.17), Color(0.05, 0.08, 0.1))
	# Fallen mast with a crossbeam and loose rigging.
	MeshLib.tube_into(st, [Vector3(0, 1.3, -1.0), Vector3(2.5, 3.5, 2.5), Vector3(4.6, 5.2, 5.6)], [0.16, 0.13, 0.1], 8, grow.call(Vector3(0, 1, 0), wood), wood)
	MeshLib.tube_into(st, [Vector3(1.0, 3.6, 1.2), Vector3(3.6, 3.0, 2.2)], [0.07, 0.06], 6, wood)
	for k in 3:
		var a := Vector3(2.5 + k * 0.6, 3.6 + k * 0.5, 2.5 + k * 0.9)
		MeshLib.tube_into(st, [a, a + Vector3(-1.5, -1.8, 0.4), a + Vector3(-2.0, -3.4, 1.2)], [0.015, 0.015, 0.015], 4, Color(0.5, 0.45, 0.3))
	# Crates and barrels spilled around the stern.
	for k in 7:
		var p := Vector3(rng.randf_range(-3.5, 3.5), -1.0 + rng.randf_range(0.0, 0.6), rng.randf_range(3.0, 9.0))
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3)))
		if k % 2 == 0:
			var crate: Color = grow.call(p, Color(0.55, 0.4, 0.25))
			MeshLib.box_into(st, p, Vector3(0.4, 0.35, 0.4), crate, b)
			for sl in [-0.2, 0.2]:
				MeshLib.box_into(st, p + b * Vector3(0, sl, 0), Vector3(0.42, 0.04, 0.42), crate.darkened(0.25), b)
		else:
			var bc: Color = grow.call(p, [Color(0.25, 0.4, 0.55), Color(0.6, 0.25, 0.15)][k % 4 / 2])
			MeshLib.loft_into(st, [[-0.45, 0.0, 0.28, 0.28], [-0.35, 0.0, 0.3, 0.3], [0.0, 0.0, 0.33, 0.33], [0.35, 0.0, 0.3, 0.3], [0.45, 0.0, 0.28, 0.28]], 12,
					func(t: float, _a: float, _p: Vector3) -> Color: return bc.darkened(0.3) if absf(t - 0.25) < 0.06 or absf(t - 0.75) < 0.06 else bc,
					Transform3D(b, p))
	# Anchor with a chain leading to the bow.
	var ap := Vector3(-3.6, -1.2, -9.0)
	var iron := Color(0.3, 0.27, 0.25)
	MeshLib.tube_into(st, [ap, ap + Vector3(0.0, 1.4, 0.3)], [0.07, 0.06], 6, iron)
	MeshLib.tube_into(st, [ap + Vector3(-0.7, 0.35, 0), ap + Vector3(-0.4, 0.05, 0), ap, ap + Vector3(0.4, 0.05, 0), ap + Vector3(0.7, 0.35, 0)],
			[0.07, 0.07, 0.07, 0.07, 0.04], 6, iron)
	var chain_a := ap + Vector3(0, 1.4, 0.3)
	var chain_b := Vector3(-1.0, 0.8, -6.6)
	for k in 26:
		var t := float(k) / 25.0
		var p := chain_a.lerp(chain_b, t) + Vector3(0, -sin(t * PI) * 0.8, 0)
		MeshLib.sphere_into(st, p, Vector3(0.06, 0.04, 0.09) if k % 2 == 0 else Vector3(0.04, 0.09, 0.06), iron, 6, 3)
	# Barnacle clusters.
	for k in 60:
		var t := rng.randf()
		var s: Array = secs[int(t * 12.0)]
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var y := rng.randf_range(-1.2, 0.8)
		var c := Vector3(side * s[1] * 0.98, y, s[0])
		MeshLib.sphere_into(st, c, Vector3(0.05, 0.05, 0.05) * rng.randf_range(0.8, 1.6), Color(0.8, 0.78, 0.7), 5, 3)
	return MeshLib.finish(st, false)
