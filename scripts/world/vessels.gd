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
	# Moulded paint (a faint mottle, not ribbed shutter metal) and a teak deck.
	_body(root, mesh, SeaLife.textured_mat("painted_plaster_wall", "wood_floor_deck", 1.6, 0.42, 0.55), false)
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
	_boat_dressing(root)
	return root


## Deck dressing (no collision: the convex hull, wheelhouse and platform
## stay the only colliders): rub rails, the bow pulpit and anchor, cleats,
## fenders, dive benches, hung-up wetsuits, fins and masks, a coiled line, a
## cooler, the dinghy on the roof, the dive flag, navigation and work
## lights and the name on the transom.
static func _boat_dressing(root: Node3D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.cached("dive_boat_dressing", _build_dressing)
	mi.material_override = SeaLife.textured_mat("painted_plaster_wall", "", 2.5, 0.55, 0.35)
	root.add_child(mi)
	var soft := MeshInstance3D.new()  # fabric: suits, cushions, the dinghy
	soft.mesh = MeshLib.cached("dive_boat_soft", _build_soft)
	soft.material_override = SeaLife.textured_mat("denim_fabric", "", 0.6, 0.8, 0.3)
	root.add_child(soft)
	# Navigation lights (port red, starboard green), a white mast light and
	# a work light over the dive deck.
	for l: Array in [[Vector3(-1.13, 1.75, -1.75), Color(1.0, 0.15, 0.1)], [Vector3(1.13, 1.75, -1.75), Color(0.2, 1.0, 0.35)], [Vector3(0, 3.65, 0.4), Color(1.0, 0.95, 0.8)]]:
		BuildKit.mesh(root, BuildKit.low_poly_sphere(0.05), l[0], BuildKit.mat(l[1], 3.0))
	var work := SpotLight3D.new()
	work.position = Vector3(0, 2.15, 1.7)
	work.rotation = Vector3(-1.2, 0, 0)
	work.spot_range = 7.0
	work.spot_angle = 55.0
	work.light_energy = 0.6
	work.light_color = Color(1.0, 0.92, 0.8)
	root.add_child(work)
	# The dive flag: red with a white diagonal, flying from the mast.
	var flag := MeshInstance3D.new()
	flag.mesh = MeshLib.cached("dive_flag", func() -> ArrayMesh:
		var st := MeshLib.begin()
		var red := Color(0.85, 0.1, 0.08)
		var white := Color(0.97, 0.97, 0.95)
		var w := 0.5
		var h := 0.36
		var n := 6
		for i in n:
			var u0 := float(i) / n
			var u1 := float(i + 1) / n
			var z0 := sin(u0 * 3.0) * 0.04 * u0
			var z1 := sin(u1 * 3.0) * 0.04 * u1
			var a := Vector3(u0 * w, 0, z0)
			var b := Vector3(u1 * w, 0, z1)
			var c := Vector3(u0 * w, h, z0)
			var d := Vector3(u1 * w, h, z1)
			MeshLib._tri(st, a, b, c, red, red, red)
			MeshLib._tri(st, b, d, c, red, red, red)
		# The diagonal stripe, a hair in front of the cloth on both sides.
		for off in [0.004, -0.004]:
			var p0 := Vector3(0, h - 0.06, off)
			var p1 := Vector3(0.06, h, off)
			var p2 := Vector3(w, 0.06, off + sin(3.0) * 0.04)
			var p3 := Vector3(w - 0.06, 0, off + sin(3.0) * 0.04)
			MeshLib._tri(st, p0, p1, p2, white, white, white)
			MeshLib._tri(st, p0, p2, p3, white, white, white)
		return MeshLib.finish(st, false))
	var fm := StandardMaterial3D.new()
	fm.vertex_color_use_as_albedo = true
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	fm.roughness = 0.8
	flag.material_override = fm
	flag.position = Vector3(0.03, 3.05, 0.4)
	flag.rotation.y = PI * 0.5
	root.add_child(flag)
	var name_plate := Label3D.new()
	name_plate.text = "DEEP I"
	name_plate.font_size = 96
	name_plate.pixel_size = 0.004
	name_plate.modulate = Color(0.1, 0.2, 0.45)
	name_plate.outline_size = 0
	name_plate.position = Vector3(0, 0.35, 5.03)
	name_plate.double_sided = false
	root.add_child(name_plate)


static func _build_dressing() -> ArrayMesh:
	var st := MeshLib.begin()
	var secs := _boat_sections()
	var steel := Color(0.8, 0.82, 0.85)
	var navy := Color(0.12, 0.2, 0.38)
	var dark := Color(0.16, 0.17, 0.19)
	# Rub rails along the sheer, a hand's width under the deck edge.
	for sx in [-1.0, 1.0]:
		var pts := []
		var rad := []
		for sec in secs:
			pts.append(Vector3(sx * (sec[1] * 1.0 + 0.03), float(sec[3]) * 0.82, sec[0]))
			rad.append(0.05)
		MeshLib.tube_into(st, pts, rad, 6, navy)
	# Bow pulpit: a rail round the nose on short posts.
	var bow := []
	for k in 7:
		var a := lerpf(-1.0, 1.0, float(k) / 6.0)
		var z := -4.75 + absf(a) * 1.6
		var w := 0.92 * a
		bow.append(Vector3(w, 1.55, z))
		MeshLib.tube_into(st, [Vector3(w, 1.0, z), Vector3(w, 1.55, z)], [0.022, 0.022], 6, steel)
	MeshLib.tube_into(st, bow, bow.map(func(_p): return 0.026), 6, steel)
	# Anchor on the bow roller, chain into the locker.
	MeshLib.tube_into(st, [Vector3(0, 0.98, -4.9), Vector3(0, 0.98, -4.35)], [0.03, 0.03], 6, dark)
	MeshLib.tube_into(st, [Vector3(0, 1.0, -5.05), Vector3(0.12, 0.92, -5.12), Vector3(0.16, 0.8, -5.08)], [0.025, 0.022, 0.012], 5, dark)
	MeshLib.tube_into(st, [Vector3(0, 1.0, -5.05), Vector3(-0.12, 0.92, -5.12), Vector3(-0.16, 0.8, -5.08)], [0.025, 0.022, 0.012], 5, dark)
	for k in 6:
		MeshLib.sphere_into(st, Vector3(0, 0.97, -4.3 + k * 0.08), Vector3(0.025, 0.02, 0.035), Color(0.35, 0.35, 0.36), 6, 4)
	# Cleats on the gunwales.
	for c: Vector3 in [Vector3(-1.45, 0.98, -2.6), Vector3(1.45, 0.98, -2.6), Vector3(-1.6, 0.98, 4.6), Vector3(1.6, 0.98, 4.6)]:
		MeshLib.box_into(st, c, Vector3(0.025, 0.03, 0.12), steel)
		MeshLib.box_into(st, c + Vector3(0, -0.03, 0), Vector3(0.03, 0.02, 0.04), steel)
	# Dive benches down both sides of the aft deck: a seat box with tank
	# holders behind it.
	for b: Array in [[-1.25, 1.35, 2.75], [1.25, 1.55, 4.4]]:
		var x: float = b[0]
		var z0: float = b[1]
		var z1: float = b[2]
		MeshLib.rounded_box_into(st, Vector3(x, 0.96, (z0 + z1) * 0.5), Vector3(0.2, 0.21, (z1 - z0) * 0.5), 0.04, Color(0.86, 0.87, 0.88))
		var n := int((z1 - z0) / 0.45)
		for k in n:
			var z := z0 + 0.22 + k * 0.45
			var bx := x + signf(x) * 0.17
			# A tank standing in its holder: yellow or silver, valve on top.
			var tc := Color(1.0, 0.78, 0.12) if k % 2 == 0 else Color(0.72, 0.74, 0.78)
			MeshLib.tube_into(st, [Vector3(bx, 1.05, z), Vector3(bx, 1.12, z), Vector3(bx, 1.66, z), Vector3(bx, 1.74, z)], [0.0, 0.09, 0.09, 0.03], 12, tc)
			MeshLib.tube_into(st, [Vector3(bx, 1.74, z), Vector3(bx, 1.82, z)], [0.025, 0.025], 6, steel)
			MeshLib.tube_into(st, [Vector3(bx, 1.8, z), Vector3(bx - signf(x) * 0.07, 1.8, z)], [0.015, 0.02], 6, dark)
			MeshLib.box_into(st, Vector3(bx, 1.35, z), Vector3(0.1, 0.03, 0.1), dark)
	# Cooler box and a gear crate near the cabin door.
	MeshLib.rounded_box_into(st, Vector3(-0.75, 0.97, 1.45), Vector3(0.3, 0.2, 0.2), 0.04, Color(0.95, 0.95, 0.93))
	MeshLib.rounded_box_into(st, Vector3(-0.75, 1.18, 1.45), Vector3(0.31, 0.025, 0.21), 0.02, Color(0.15, 0.45, 0.75))
	# Cabin door at the back of the wheelhouse, with window and handle.
	MeshLib.box_into(st, Vector3(0.35, 1.45, 1.21), Vector3(0.34, 0.68, 0.015), Color(0.85, 0.86, 0.86))
	MeshLib.box_into(st, Vector3(0.35, 1.72, 1.225), Vector3(0.22, 0.2, 0.01), Color(0.12, 0.22, 0.32))
	MeshLib.box_into(st, Vector3(0.62, 1.4, 1.235), Vector3(0.012, 0.05, 0.015), steel)
	# Window frames round the side glass.
	for sx in [-1.0, 1.0]:
		for z in [-1.4, -0.4, 0.6]:
			MeshLib.box_into(st, Vector3(sx * 1.125, 1.55, z), Vector3(0.012, 0.31, 0.41), dark)
	# Roof gear: radar dome, a searchlight, a horn, and the dinghy cradle.
	MeshLib.sphere_into(st, Vector3(0, 2.42, -1.3), Vector3(0.28, 0.12, 0.28), Color(0.96, 0.96, 0.95), 12, 6)
	MeshLib.tube_into(st, [Vector3(0, 2.25, -1.3), Vector3(0, 2.33, -1.3)], [0.1, 0.1], 10, steel)
	MeshLib.tube_into(st, [Vector3(0.75, 2.25, -1.6), Vector3(0.75, 2.4, -1.6)], [0.03, 0.03], 6, steel)
	MeshLib.tube_into(st, [Vector3(0.75, 2.45, -1.75), Vector3(0.75, 2.45, -1.5)], [0.08, 0.1], 10, dark)
	MeshLib.tube_into(st, [Vector3(-0.7, 2.32, -1.6), Vector3(-0.7, 2.36, -1.85)], [0.03, 0.06], 8, steel)
	for z in [0.2, 1.2]:
		MeshLib.box_into(st, Vector3(0, 2.29, z), Vector3(0.6, 0.04, 0.05), dark)
	# Fins on the deck by the platform, and masks on the bench.
	for f: Array in [[Vector3(-0.6, 0.76, 4.55), 0.3], [Vector3(-0.35, 0.76, 4.6), 0.1], [Vector3(0.05, 0.76, 4.5), -0.2]]:
		var c: Vector3 = f[0]
		var b2 := Basis(Vector3.UP, float(f[1]))
		var pts2 := [c + b2 * Vector3(-0.07, 0, -0.18), c + b2 * Vector3(0.07, 0, -0.18), c + b2 * Vector3(0.11, 0, 0.32), c + b2 * Vector3(-0.11, 0, 0.32)]
		MeshLib.box_into(st, c + b2 * Vector3(0, 0.03, -0.12), Vector3(0.07, 0.03, 0.08), dark, b2)
		MeshLib.fin_into(st, pts2, Color(1.0, 0.82, 0.1), Color(0.95, 0.55, 0.05))
	for m: Vector3 in [Vector3(1.2, 1.2, 2.0), Vector3(1.25, 1.2, 3.1)]:
		MeshLib.box_into(st, m, Vector3(0.09, 0.04, 0.06), Color(0.1, 0.1, 0.12))
		MeshLib.box_into(st, m + Vector3(-0.0, 0.01, -0.065), Vector3(0.08, 0.03, 0.005), Color(0.35, 0.55, 0.7))
	# Coiled mooring line on the foredeck.
	for k in 4:
		var r := 0.22 - k * 0.035
		var pts3 := []
		for j in 17:
			var a2 := TAU * j / 16.0
			pts3.append(Vector3(0.55 + cos(a2) * r, 0.77 + k * 0.02, -3.2 + sin(a2) * r))
		MeshLib.tube_into(st, pts3, pts3.map(func(_p): return 0.022), 5, Color(0.85, 0.75, 0.5))
	# Fender lines over the rails.
	for sx in [-1.0, 1.0]:
		for z in [-2.0, 0.5, 3.0]:
			var w := 1.62 - absf(minf(z + 1.5, 0.0)) * 0.35
			MeshLib.tube_into(st, [Vector3(sx * w, 1.32, z), Vector3(sx * (w + 0.12), 1.0, z), Vector3(sx * (w + 0.14), 0.62, z)], [0.008, 0.008, 0.008], 4, Color(0.9, 0.9, 0.88))
	return MeshLib.finish(st, false)


static func _build_soft() -> ArrayMesh:
	var st := MeshLib.begin()
	# Fenders hanging against the hull.
	for sx in [-1.0, 1.0]:
		for z in [-2.0, 0.5, 3.0]:
			var w := 1.62 - absf(minf(z + 1.5, 0.0)) * 0.35
			var x: float = sx * (w + 0.16)
			MeshLib.tube_into(st, [Vector3(x, 0.05, z), Vector3(x, 0.12, z), Vector3(x, 0.55, z), Vector3(x, 0.62, z)], [0.0, 0.1, 0.1, 0.0], 12, Color(0.12, 0.25, 0.55))
	# Seat cushions.
	for b: Array in [[-1.25, 1.35, 2.75], [1.25, 1.55, 4.4]]:
		MeshLib.rounded_box_into(st, Vector3(b[0], 1.19, (b[1] + b[2]) * 0.5), Vector3(0.19, 0.03, (b[2] - b[1]) * 0.5 - 0.02), 0.025, Color(0.18, 0.32, 0.55))
	# Two wetsuits on hangers under the roof overhang behind the cabin.
	MeshLib.tube_into(st, [Vector3(-1.05, 2.05, 1.6), Vector3(1.05, 2.05, 1.6)], [0.008, 0.008], 4, Color(0.8, 0.8, 0.8))
	for x in [-0.75, -0.35]:
		var suit := Color(0.08, 0.08, 0.1)
		var accent := Color(0.2, 0.45, 0.85) if x < -0.5 else Color(0.85, 0.3, 0.15)
		MeshLib.tube_into(st, [Vector3(x, 2.02, 1.6), Vector3(x, 1.95, 1.6), Vector3(x, 1.6, 1.6), Vector3(x, 1.3, 1.6)], [0.03, 0.17, 0.15, 0.12], 10, accent, suit)
		for sx in [-1.0, 1.0]:
			MeshLib.tube_into(st, [Vector3(x + sx * 0.16, 1.93, 1.6), Vector3(x + sx * 0.2, 1.62, 1.62)], [0.045, 0.04], 6, suit)
		for sx in [-1.0, 1.0]:
			MeshLib.tube_into(st, [Vector3(x + sx * 0.06, 1.32, 1.6), Vector3(x + sx * 0.07, 0.98, 1.61)], [0.06, 0.05], 6, suit)
	# The dinghy on the roof: a grey tube loop round a dark floor.
	var ring := []
	for j in 21:
		var a := TAU * j / 20.0
		var rx := 0.5 + 0.08 * cos(a * 2.0)
		ring.append(Vector3(cos(a) * rx, 2.46, 0.7 + sin(a) * 0.85))
	MeshLib.tube_into(st, ring, ring.map(func(_p): return 0.12), 10, Color(0.9, 0.42, 0.14))
	# Outboard on the dinghy's transom.
	MeshLib.rounded_box_into(st, Vector3(0, 2.62, 1.62), Vector3(0.1, 0.12, 0.09), 0.04, Color(0.15, 0.15, 0.17))
	MeshLib.tube_into(st, [Vector3(0, 2.5, 1.65), Vector3(0, 2.35, 1.66)], [0.03, 0.025], 6, Color(0.15, 0.15, 0.17))
	MeshLib.rounded_box_into(st, Vector3(0, 2.38, 0.7), Vector3(0.42, 0.03, 0.75), 0.03, Color(0.2, 0.21, 0.23))
	MeshLib.box_into(st, Vector3(0, 2.62, 1.0), Vector3(0.42, 0.015, 0.08), Color(0.62, 0.45, 0.28))
	return MeshLib.finish(st)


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
	MeshLib.rounded_box_into(st, Vector3(0, 2.22, -0.2), Vector3(1.25, 0.06, 1.95), 0.05, Color(0.9, 0.9, 0.88))
	MeshLib.box_into(st, Vector3(0, 2.16, -0.2), Vector3(1.27, 0.035, 1.97), Color(0.1, 0.22, 0.45))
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
