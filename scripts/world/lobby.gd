class_name Lobby
extends Zone
## The lobby (zone_index 0): the Dive Station, a closed hall where the team
## gathers before a dive. A tiled training pool fills half of it, with a deep
## well in one corner, a ring course, shells hidden on the bottom and a diving
## tower with a low and a high board. Around the pool: the Dive Planner
## (difficulty, start zone, launch), a ship's bell, the gear wall (lockers,
## tanks, suits), an aquarium, the records board, the last dive's depth chart,
## the trophy case and a chart table of the five zones. Nobody can drown or
## freeze here. Everything comes from the seed, so every peer sees the same
## hall; scores (lap, splash height, shells) are per player.

# The hall (inner walls) and the pool in it; the deck lies at DECK_Y.
const X_MIN := -30.0
const X_MAX := 22.0
const Z_MIN := -26.0
const Z_MAX := 40.0
const CEIL := 15.0
const CROWN := 24.0   # the vaulted roof springs from the walls at CEIL and peaks here
const POOL_X0 := -26.0
const POOL_X1 := 2.0
const POOL_Z0 := -4.0
const POOL_Z1 := 36.0
const POOL_FLOOR := -9.0
const WELL := Rect2(-24.0, 26.0, 8.0, 8.0)  # x, z, size: the deep well
const WELL_FLOOR := -20.0
const DECK_Y := 1.3
# The deck strip east of the pool (kept under the old names the tests use).
const PIER_X := 6.0
const PIER_W := 3.2
const PIER_Z0 := -16.0
const PIER_Z1 := 30.0
const TOWER_TOP := 8.3
const SHELLS := 8
const ENDINGS := ["a", "b"]

var planner: Node3D
var bell: Node3D
var rings: Array[Node3D] = []
var shells: Array[Node3D] = []
var shells_found := 0
var ring_next := 0  # the local diver's next ring
var lap_time := -1.0  # running lap (-1 = not started)
var last_lap := -1.0
var last_splash := 0.0
var bell_rings := 0
var records: Label3D
var log_cols: Array[Label3D] = []  # the logbook board's three columns
var log_title: Label3D
var notes_label: Label3D
var chart_view: SubViewport

var _ring_mats: Array[StandardMaterial3D] = []
var _air_t := 0.0
var _air_top := -INF
var _bell_swing := 0.0
var _t := 0.0
var _rec_t := 0.0
var _hall: StaticBody3D
var _ducks: Array[Node3D] = []
var _labels: Array = []  # [Label3D, key, args]: refreshed on a language change


func _ready() -> void:
	zone_index = 0
	indoor = true
	_rng.seed = seed_value
	_noise.seed = seed_value
	_noise.frequency = 0.05
	_far_noise.seed = seed_value + 7
	_far_noise.frequency = 0.012
	use_day_cycle = false
	ambient_light = 0.9
	water_shallow = Color(0.25, 0.62, 0.7)
	water_deep = Color(0.06, 0.3, 0.4)
	fog_scale = 0.3
	strain_free_depth = 100.0
	_decor = Node3D.new()
	_decor.name = "Decor"
	add_child(_decor)
	spawn_point = Vector3(PIER_X + 3.5, DECK_Y + 1.0, -20.0)
	spawn_yaw = PI  # facing the pool (+Z)
	_hall = StaticBody3D.new()
	_hall.name = "Hall"
	add_child(_hall)
	_build_hall()
	_build_pool()
	_build_lights()
	_build_tower()
	_build_planner()
	_build_bell()
	_build_rings()
	_build_shells()
	_build_gear_wall()
	_build_aquarium()
	_build_north_wall()
	_build_props()
	_build_lounge()
	_build_life()
	Loc.language_changed.connect(_refresh_labels)
	_refresh_labels()


# ---------------------------------------------------------------- shape

func in_pool(x: float, z: float) -> bool:
	return x > POOL_X0 and x < POOL_X1 and z > POOL_Z0 and z < POOL_Z1


func in_well(x: float, z: float) -> bool:
	return WELL.has_point(Vector2(x, z))


## The deck everywhere, the pool and its well below the water.
func ground_height(x: float, z: float) -> float:
	if in_well(x, z):
		return WELL_FLOOR
	if in_pool(x, z):
		return POOL_FLOOR
	return DECK_Y


func floor_height(x: float, z: float) -> float:
	return ground_height(x, z)


func roof_height(_x: float, _z: float) -> float:
	return CEIL


func water_temperature(_depth: float) -> float:
	return 27.0


func route_point(t: float) -> Vector3:
	return Vector3(lerpf(-6.0, -20.0, t), -3.0, lerpf(4.0, 30.0, t))


static func tex_mat(paint: String, col: Color, tile: float = 1.5, rough: float = 0.7, strength: float = 0.7) -> ShaderMaterial:
	var m := SeaLife.textured_mat(paint, "", tile, rough, strength).duplicate() as ShaderMaterial
	m.set_shader_parameter("albedo", col)
	return m


static func tile_mat(col: Color = Color(0.62, 0.84, 0.9), size: float = 0.25) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/pool_tile.gdshader")
	m.set_shader_parameter("tile_color", col)
	m.set_shader_parameter("tile_size", size)
	return m


## A box from corner a to corner b: drawn with the material and, unless
## told otherwise, solid.
func _block(a: Vector3, b: Vector3, m: Material, collide: bool = true, parent: Node3D = null, rounded: bool = true) -> MeshInstance3D:
	var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
	var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
	var sz := hi - lo
	var bm: Mesh
	if rounded:  # soft edges on furniture and fittings
		bm = MeshLib.rounded_box(sz, minf(sz.x, minf(sz.y, sz.z)) * 0.22 if minf(sz.x, minf(sz.y, sz.z)) < 0.4 else 0.09)
	else:  # structure that tiles edge to edge (decks, walls)
		bm = BoxMesh.new()
		(bm as BoxMesh).size = sz
	var mi := BuildKit.mesh(parent if parent else _hall, bm, (lo + hi) * 0.5, m)
	if collide:
		_box_shape(_hall, (lo + hi) * 0.5, hi - lo)
	return mi


## A round, tall solid standing on `base`: for pots and plinths, so a diver
## slides round them and can never perch on a low edge.
func _round_solid(base: Vector3, r: float, h: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = h
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = base + Vector3(0, h * 0.5, 0)
	_hall.add_child(cs)


func _box_shape(body: StaticBody3D, c: Vector3, size: Vector3, basis: Basis = Basis.IDENTITY) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = Transform3D(basis, c)
	body.add_child(cs)


## A basis whose -Y is "down" across a slope from a to b (z axis along it).
static func _slope_basis(a: Vector3, b: Vector3) -> Basis:
	var zb := (b - a).normalized()
	var xb := Vector3.UP.cross(zb).normalized()
	if xb.length() < 0.5:
		xb = Vector3.RIGHT
	var yb := zb.cross(xb).normalized()
	return Basis(xb, yb, zb)


func _label(pos: Vector3, rot_y: float, key: String, args: Array, size: int, pixel: float, col: Color,
		width: float = 0.0, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label3D:
	var l := Label3D.new()
	l.position = pos
	l.rotation.y = rot_y
	l.font_size = size
	l.pixel_size = pixel
	l.modulate = col
	l.outline_size = 0
	l.horizontal_alignment = align
	if width > 0.0:
		l.width = width
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_decor.add_child(l)
	_labels.append([l, key, args])
	return l


func _refresh_labels() -> void:
	for e in _labels:
		var l: Label3D = e[0]
		if is_instance_valid(l) and String(e[1]) != "":
			var args: Array = (e[2] as Array).map(func(v): return Loc.t(String(v)) if v is StringName else v)
			l.text = Loc.t(e[1], args)
	_refresh_records()
	_refresh_chart()


# ---------------------------------------------------------------- the hall

func _build_hall() -> void:
	var tiles := tile_mat()
	# Scanned glazed floor tiles set on the diagonal (dry deck: no caustics).
	var floor_m := Assets.surface("interior_tiles", 1.8, Color(1.08, 1.08, 1.06))
	var wall_m := Assets.surface("painted_plaster_wall", 4.0, Color(0.95, 0.92, 0.86))
	var steel := tex_mat("metal_plate", Color(0.36, 0.4, 0.44), 1.2, 0.5, 0.6)
	var paint := Assets.surface("white_planks_clean", 1.6, Color(0.78, 0.62, 0.45))
	var coping := BuildKit.smooth(Color(0.9, 0.9, 0.86))
	var lo := -22.0
	var top := DECK_Y - 0.1
	# Deck slabs around the pool (their pool-facing sides are the pool walls).
	var decks := [[Vector2(POOL_X1, Z_MIN), Vector2(X_MAX, Z_MAX)], [Vector2(X_MIN, Z_MIN), Vector2(POOL_X1, POOL_Z0)],
			[Vector2(X_MIN, POOL_Z1), Vector2(POOL_X1, Z_MAX)], [Vector2(X_MIN, POOL_Z0), Vector2(POOL_X0, POOL_Z1)]]
	for dk in decks:
		var a: Vector2 = dk[0]
		var b: Vector2 = dk[1]
		_block(Vector3(a.x, lo, a.y), Vector3(b.x, top, b.y), tiles, false, null, false)
		_box_shape(_hall, Vector3((a.x + b.x) * 0.5, (lo + DECK_Y) * 0.5, (a.y + b.y) * 0.5), Vector3(b.x - a.x, DECK_Y - lo, b.y - a.y))
		_block(Vector3(a.x, top, a.y), Vector3(b.x, DECK_Y, b.y), floor_m, false, null, false)
	# Pool bottom around the well, and the well's own floor.
	var w := WELL
	var bottoms := [[Vector2(POOL_X0, POOL_Z0), Vector2(POOL_X1, w.position.y)],
			[Vector2(w.end.x, w.position.y), Vector2(POOL_X1, POOL_Z1)],
			[Vector2(POOL_X0, w.position.y), Vector2(w.position.x, POOL_Z1)],
			[Vector2(w.position.x, w.end.y), Vector2(w.end.x, POOL_Z1)]]
	for bt in bottoms:
		var a: Vector2 = bt[0]
		var b: Vector2 = bt[1]
		_block(Vector3(a.x, lo, a.y), Vector3(b.x, POOL_FLOOR, b.y), tiles, true, null, false)
	_block(Vector3(w.position.x, lo, w.position.y), Vector3(w.end.x, WELL_FLOOR, w.end.y), tile_mat(Color(0.3, 0.55, 0.7), 0.5), true, null, false)
	# Coping around the pool edge.
	var c0 := 0.5
	for spec in [[Vector3(POOL_X0 - c0, top - 0.05, POOL_Z0 - c0), Vector3(POOL_X1 + c0, DECK_Y + 0.03, POOL_Z0 + 0.1)],
			[Vector3(POOL_X0 - c0, top - 0.05, POOL_Z1 - 0.1), Vector3(POOL_X1 + c0, DECK_Y + 0.03, POOL_Z1 + c0)],
			[Vector3(POOL_X0 - c0, top - 0.05, POOL_Z0), Vector3(POOL_X0 + 0.1, DECK_Y + 0.03, POOL_Z1)],
			[Vector3(POOL_X1 - 0.1, top - 0.05, POOL_Z0), Vector3(POOL_X1 + c0, DECK_Y + 0.03, POOL_Z1)]]:
		_block(spec[0], spec[1], coping, false)
	# Lane lines on the bottom, a dark ring round the well.
	var lane := BuildKit.smooth(Color(0.08, 0.2, 0.4))
	for lx in [-20.0, -13.0, -6.0]:
		var z1 := POOL_Z1 - 2.5 if lx > w.end.x else w.position.y - 1.5
		_block(Vector3(lx - 0.15, POOL_FLOOR, POOL_Z0 + 2.5), Vector3(lx + 0.15, POOL_FLOOR + 0.02, z1), lane, false)
		_block(Vector3(lx - 0.6, POOL_FLOOR, z1 - 0.15), Vector3(lx + 0.6, POOL_FLOOR + 0.02, z1 + 0.15), lane, false)
	for spec in [[Vector3(w.position.x - 0.3, POOL_FLOOR, w.position.y - 0.3), Vector3(w.end.x + 0.3, POOL_FLOOR + 0.02, w.position.y)],
			[Vector3(w.end.x, POOL_FLOOR, w.position.y), Vector3(w.end.x + 0.3, POOL_FLOOR + 0.02, w.end.y + 0.3)],
			[Vector3(w.position.x - 0.3, POOL_FLOOR, w.end.y), Vector3(w.end.x, POOL_FLOOR + 0.02, w.end.y + 0.3)]]:
		_block(spec[0], spec[1], BuildKit.smooth(Color(0.9, 0.75, 0.15)), false)
	# Depth marks on the coping.
	for dm in [[Vector3(POOL_X1 + 0.25, DECK_Y + 0.04, 2.0), "9 m"], [Vector3(POOL_X1 + 0.25, DECK_Y + 0.04, 20.0), "9 m"],
			[Vector3(w.position.x + 4.0, DECK_Y + 0.04, POOL_Z1 + 0.25), "20 m"], [Vector3(-12.0, DECK_Y + 0.04, POOL_Z0 - 0.25), "9 m"]]:
		var l := _label(dm[0], 0.0, "", [], 64, 0.006, Color(0.1, 0.15, 0.25))
		l.text = dm[1]
		l.rotation = Vector3(-PI * 0.5, 0, 0)
	# Walls, a painted dado band, the ceiling.
	var hh := CEIL + 1.0
	for spec in [[Vector3(X_MIN - 1.0, lo, Z_MIN - 1.0), Vector3(X_MIN, hh, Z_MAX + 1.0)],
			[Vector3(X_MAX, lo, Z_MIN - 1.0), Vector3(X_MAX + 1.0, hh, Z_MAX + 1.0)],
			[Vector3(X_MIN, lo, Z_MIN - 1.0), Vector3(X_MAX, hh, Z_MIN)],
			[Vector3(X_MIN, lo, Z_MAX), Vector3(X_MAX, hh, Z_MAX + 1.0)]]:
		_block(spec[0], spec[1], wall_m, true, null, false)
	for spec in [[Vector3(X_MIN, DECK_Y, Z_MIN), Vector3(X_MIN + 0.07, DECK_Y + 1.4, Z_MAX)],
			[Vector3(X_MAX - 0.07, DECK_Y, Z_MIN), Vector3(X_MAX, DECK_Y + 1.4, Z_MAX)],
			[Vector3(X_MIN, DECK_Y, Z_MIN), Vector3(X_MAX, DECK_Y + 1.4, Z_MIN + 0.07)],
			[Vector3(X_MIN, DECK_Y, Z_MAX - 0.07), Vector3(X_MAX, DECK_Y + 1.4, Z_MAX)]]:
		_block(spec[0], spec[1], paint, false)
	# A teal trim along the top of the wood panelling.
	for spec in [[Vector3(X_MIN, DECK_Y + 1.4, Z_MIN), Vector3(X_MIN + 0.09, DECK_Y + 1.52, Z_MAX)],
			[Vector3(X_MAX - 0.09, DECK_Y + 1.4, Z_MIN), Vector3(X_MAX, DECK_Y + 1.52, Z_MAX)],
			[Vector3(X_MIN, DECK_Y + 1.4, Z_MIN), Vector3(X_MAX, DECK_Y + 1.52, Z_MIN + 0.09)],
			[Vector3(X_MIN, DECK_Y + 1.4, Z_MAX - 0.09), Vector3(X_MAX, DECK_Y + 1.52, Z_MAX)]]:
		_block(spec[0], spec[1], BuildKit.smooth(Color(0.12, 0.45, 0.5)), false)
	_build_vault()
	# Steel columns along the walls and roof trusses across the hall.
	var col_m := tex_mat("metal_plate", Color(0.3, 0.5, 0.56), 1.0, 0.5, 0.5)
	var z := Z_MIN + 4.0
	while z < Z_MAX - 2.0:
		for x in [X_MIN + 0.3, X_MAX - 0.3]:
			_block(Vector3(x - 0.3, DECK_Y, z - 0.3), Vector3(x + 0.3, CEIL, z + 0.3), col_m)
		z += 8.0
	# Portholes on the south and west walls: the open sea outside.
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.02, 0.12, 0.2)
	glass.emission_enabled = true
	glass.emission = Color(0.05, 0.32, 0.5)
	glass.emission_energy_multiplier = 1.3
	glass.roughness = 0.05
	var brass := BuildKit.smooth(Color(0.72, 0.56, 0.28))
	var holes: Array = []
	var x3 := X_MIN + 5.0
	while x3 < X_MAX - 3.0:
		holes.append([Vector3(x3, 5.6, Z_MAX - 0.05), 0.0])
		x3 += 6.0
	var z3 := POOL_Z0 + 2.0
	while z3 < Z_MAX - 3.0:
		holes.append([Vector3(X_MIN + 0.05, 5.6, z3), PI * 0.5])
		z3 += 6.0
	for h in holes:
		var holder := Node3D.new()
		holder.position = h[0]
		holder.rotation.y = h[1]
		_decor.add_child(holder)
		var disc := BuildKit.cylinder(0.85, 0.85, 0.08, 24)
		BuildKit.mesh(holder, disc, Vector3.ZERO, glass, Vector3(PI * 0.5, 0, 0))
		var tor := TorusMesh.new()
		tor.inner_radius = 0.85
		tor.outer_radius = 1.05
		tor.rings = 24
		tor.ring_segments = 8
		BuildKit.mesh(holder, tor, Vector3.ZERO, brass, Vector3(PI * 0.5, 0, 0))
		for i in 8:
			var a := TAU * i / 8.0
			BuildKit.mesh(holder, BuildKit.low_poly_sphere(0.05, 6, 3), Vector3(cos(a), sin(a), 0.06) * 0.95, brass)


## Height of the vaulted roof over x.
func vault_at(x: float) -> float:
	var cx := (X_MIN + X_MAX) * 0.5
	return Habitat.ceil_at(x - cx, (X_MAX - X_MIN) * 0.5, CEIL, CROWN)


## The roof: a timber barrel vault on glulam arches over the whole hall,
## with a glazed strip along the crown that looks up into the sea.
func _build_vault() -> void:
	var cx := (X_MIN + X_MAX) * 0.5
	var root := Node3D.new()
	root.name = "Vault"
	root.position = Vector3(cx, 0, 0)
	_decor.add_child(root)
	# Set a hand's width inside the walls, so the planks never fight the plaster.
	var hx := (X_MAX - X_MIN) * 0.5 - 0.12
	Habitat.build(root, hx, Z_MIN + 0.12, Z_MAX - 0.12, CEIL - 1.0, CEIL, CROWN,
			Assets.surface("white_planks_clean", 3.0, Color(0.92, 0.85, 0.74)), Rect2(), Color(0.45, 0.3, 0.18), 8.0, CEIL - 1.0)
	root.get_node("Ribs").queue_free()  # glulam arches instead (below)
	var arches := MeshLib.begin()
	var o := Habitat.outline(hx, CEIL - 1.0, CEIL, CROWN, 20)
	var z := Z_MIN + 4.0
	while z < Z_MAX - 1.0:
		var ring: Array = []
		var rr: Array = []
		for i in o.size():
			var p := o[i]
			var inward := Habitat._inward(o, i)
			ring.append(Vector3(p.x + inward.x * 0.35, maxf(p.y + inward.y * 0.35, CEIL - 3.0), z))
			rr.append(0.32)
		MeshLib.tube_into(arches, ring, rr, 8, Color(0.6, 0.4, 0.22), Color(0.66, 0.46, 0.26), false)
		z += 8.0
	var am := MeshInstance3D.new()
	am.mesh = MeshLib.finish(arches, true)
	am.material_override = tex_mat("white_planks_clean", Color(0.62, 0.42, 0.24), 1.0, 0.6, 0.4)
	root.add_child(am)
	# The glazed crown: the sea glowing above.
	var glass := MeshInstance3D.new()
	var gb := BoxMesh.new()
	gb.size = Vector3(4.0, 0.05, Z_MAX - Z_MIN - 4.0)
	glass.mesh = gb
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.05, 0.3, 0.42)
	gm.emission_enabled = true
	gm.emission = Color(0.12, 0.5, 0.65)
	gm.emission_energy_multiplier = 1.6
	glass.material_override = gm
	glass.position = Vector3(0, CROWN - 0.12, (Z_MIN + Z_MAX) * 0.5)
	root.add_child(glass)
	for k in 9:
		var mull := MeshInstance3D.new()
		var mb := BoxMesh.new()
		mb.size = Vector3(4.2, 0.12, 0.12)
		mull.mesh = mb
		mull.material_override = BuildKit.smooth(Color(0.2, 0.22, 0.24))
		mull.position = Vector3(0, CROWN - 0.16, Z_MIN + 2.0 + k * (Z_MAX - Z_MIN - 4.0) / 8.0)
		root.add_child(mull)
	var sky := DirectionalLight3D.new()
	sky.light_color = Color(0.6, 0.85, 1.0)
	sky.light_energy = 0.25
	sky.rotation = Vector3(-PI * 0.45, 0.3, 0)
	sky.shadow_enabled = false
	root.add_child(sky)


## Swim-out ramps, ladders and underwater lights in the pool; the water.
func _build_pool() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(POOL_X1 - POOL_X0, POOL_Z1 - POOL_Z0)
	pm.subdivide_width = 56
	pm.subdivide_depth = 80
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/sea_surface.gdshader")
	m.set_shader_parameter("wave", 0.06)
	m.set_shader_parameter("shallow_color", Color(0.45, 0.85, 0.88))
	m.set_shader_parameter("deep_color", Color(0.18, 0.6, 0.75))
	m.set_shader_parameter("clarity", 0.02)
	BuildKit.mesh(self, pm, Vector3((POOL_X0 + POOL_X1) * 0.5, SEA_LEVEL, (POOL_Z0 + POOL_Z1) * 0.5), m).name = "SeaSurface"
	var steel := BuildKit.smooth(Color(0.82, 0.84, 0.86))
	var tread := tex_mat("metal_plate", Color(0.6, 0.64, 0.66), 0.8, 0.6, 0.7)
	# Ramps down from the north edge into the water: walk out of the pool.
	for rx in [-8.5, -20.0]:
		var a := Vector3(rx, DECK_Y, POOL_Z0)
		var b := Vector3(rx, -1.8, POOL_Z0 + 7.5)
		var bs := _slope_basis(a, b)
		var c := (a + b) * 0.5 - bs.y * 0.15
		var bm := BoxMesh.new()
		bm.size = Vector3(2.2, 0.3, a.distance_to(b))
		var mi := BuildKit.mesh(_hall, bm, c, tread)
		mi.basis = bs
		_box_shape(_hall, c, bm.size, bs)
		var st := MeshLib.begin()
		for sx in [-1.15, 1.15]:
			var r0 := a + Vector3(sx, 1.0, -0.6)
			var r1 := b + Vector3(sx, 1.0, 0)
			MeshLib.tube_into(st, [r0, r1], [0.035, 0.035], 6, Color.WHITE, Color.WHITE)
			for t in [0.0, 0.5, 1.0]:
				var p := a.lerp(b, t) + Vector3(sx, 0, 0)
				MeshLib.tube_into(st, [p, p + Vector3(0, 1.0, 0)], [0.03, 0.03], 6, Color.WHITE, Color.WHITE)
		var rm := MeshInstance3D.new()
		rm.mesh = MeshLib.finish(st, false)
		rm.material_override = steel
		_decor.add_child(rm)
	# Ladders at the far corners.
	for lp in [Vector3(POOL_X0 + 0.25, 0, POOL_Z1 - 3.0), Vector3(POOL_X1 - 0.25, 0, POOL_Z0 + 3.0)]:
		var st2 := MeshLib.begin()
		var inward := 1.0 if lp.x < 0.0 else -1.0
		for sz in [-0.3, 0.3]:
			var top := Vector3(lp.x - inward * 0.6, DECK_Y + 0.9, lp.z + sz)
			MeshLib.tube_into(st2, [Vector3(lp.x + inward * 0.12, -3.0, lp.z + sz), Vector3(lp.x + inward * 0.12, DECK_Y + 0.4, lp.z + sz), top],
					[0.03, 0.03, 0.03], 6, Color.WHITE, Color.WHITE)
		var ry := -2.6
		while ry < DECK_Y:
			MeshLib.tube_into(st2, [Vector3(lp.x + inward * 0.12, ry, lp.z - 0.3), Vector3(lp.x + inward * 0.12, ry, lp.z + 0.3)], [0.025, 0.025], 6, Color.WHITE, Color.WHITE)
			ry += 0.35
		var lm := MeshInstance3D.new()
		lm.mesh = MeshLib.finish(st2, false)
		lm.material_override = steel
		_decor.add_child(lm)
	# Underwater lamps in the long walls and the well.
	var lamp := BuildKit.mat(Color(0.8, 0.95, 1.0), 3.0)
	var spots: Array = []
	for lz in [4.0, 16.0, 28.0]:
		spots.append([Vector3(POOL_X0 + 0.04, -4.5, lz), PI * 0.5])
		spots.append([Vector3(POOL_X1 - 0.04, -4.5, lz), -PI * 0.5])
	spots.append([Vector3(WELL.position.x + 0.04, -15.0, WELL.get_center().y), PI * 0.5])
	spots.append([Vector3(WELL.end.x - 0.04, -15.0, WELL.get_center().y), -PI * 0.5])
	for sp in spots:
		var holder := Node3D.new()
		holder.position = sp[0]
		holder.rotation.y = sp[1]
		_decor.add_child(holder)
		BuildKit.mesh(holder, BuildKit.cylinder(0.28, 0.28, 0.06, 16), Vector3.ZERO, lamp, Vector3(PI * 0.5, 0, 0))
		var ol := OmniLight3D.new()
		ol.light_color = Color(0.65, 0.9, 1.0)
		ol.light_energy = 1.4
		ol.omni_range = 11.0
		ol.position = Vector3(0, 0, 0.6)
		ol.shadow_enabled = false
		holder.add_child(ol)
	# A practice wreck on the bottom: a cannon, barrels, rocks and a little
	# reef; a chest waits at the bottom of the well.
	var cannon := Assets.model("cannon_01")
	cannon.position = Vector3(-14.0, POOL_FLOOR, 20.0)
	cannon.rotation = Vector3(0, 0.7, 0.08)
	_decor.add_child(cannon)
	for bp in [Vector3(-11.5, POOL_FLOOR, 22.0), Vector3(-16.0, POOL_FLOOR, 17.5)]:
		var br := Assets.model("barrel_03")
		br.position = bp
		br.rotation = Vector3(PI * 0.5, _rng.randf() * TAU, 0)
		br.position.y += 0.3
		_decor.add_child(br)
	var chest := Assets.model("treasure_chest")
	chest.position = Vector3(WELL.get_center().x, WELL_FLOOR, WELL.get_center().y)
	chest.rotation.y = 0.5
	_decor.add_child(chest)
	var rocks := _rock_meshes()
	for i in 10:
		var p := Vector3(_rng.randf_range(POOL_X0 + 2.0, -8.0), POOL_FLOOR, _rng.randf_range(POOL_Z0 + 9.0, 24.0))
		_rock(rocks, p, _rng.randf_range(0.5, 1.1), false, Color(1.0, 0.97, 0.92))
	var reef := SeaLife.reef_mat(0.45)
	var cols := [Color(1.0, 0.45, 0.5), Color(1.0, 0.6, 0.2), Color(0.7, 0.45, 1.0), Color(1.0, 0.85, 0.3), Color(0.3, 0.8, 0.7)]
	for i in 18:
		var p := Vector3(_rng.randf_range(-22.0, -10.0), POOL_FLOOR, _rng.randf_range(8.0, 14.0))
		var mi := MeshInstance3D.new()
		var col: Color = cols[_rng.randi() % cols.size()]
		match i % 4:
			0:
				mi.mesh = SeaLife.brain_coral_mesh(_rng.randi() % 3, col)
				mi.scale = Vector3.ONE * _rng.randf_range(0.4, 0.7)
			1:
				mi.mesh = SeaLife.tube_sponge_mesh(_rng.randi() % 4, col)
			2:
				mi.mesh = SeaLife.sea_fan_mesh(_rng.randi() % 4, col)
			_:
				mi.mesh = SeaLife.staghorn_mesh(_rng.randi() % 5, col)
		mi.material_override = reef
		mi.position = p
		mi.rotation.y = _rng.randf() * TAU
		mi.visibility_range_end = 60.0
		_decor.add_child(mi)


## Hanging lamps under the roof and glowing panels between the trusses.
func _build_lights() -> void:
	var z := Z_MIN + 8.0
	var row := 0
	while z < Z_MAX - 2.0:
		for x in [-20.0, -6.0, 8.0, 17.0]:
			var lamp := Assets.model("caged_hanging_light")
			lamp.position = Vector3(x, CEIL - 0.6, z)
			lamp.scale = Vector3.ONE * 1.6
			_decor.add_child(lamp)
			var top := vault_at(x) 
			BuildKit.mesh(_decor, BuildKit.cylinder(0.015, 0.015, top - CEIL + 0.6, 4), Vector3(x, (top + CEIL - 0.6) * 0.5, z), BuildKit.smooth(Color(0.1, 0.1, 0.1)))
			var ol := OmniLight3D.new()
			ol.position = Vector3(x, CEIL - 1.6, z)
			ol.light_color = Color(1.0, 0.92, 0.8)
			ol.light_energy = 2.4
			ol.omni_range = 18.0
			ol.omni_attenuation = 0.8
			ol.shadow_enabled = row == 1 and x > 0.0
			_decor.add_child(ol)
		z += 16.0
		row += 1


# ---------------------------------------------------------------- the tower

func _post(st: SurfaceTool, top: Vector3, radius: float, col: Color, collide_body: StaticBody3D) -> void:
	var bottom := ground_height(top.x, top.z) - 0.05
	var length := top.y - bottom
	if length <= 0.2:
		return
	MeshLib.tube_into(st, [Vector3(top.x, bottom, top.z), top], [radius, radius * 0.92], 8, col, col.lightened(0.1))
	if collide_body:
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = length
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position = Vector3(top.x, bottom + length * 0.5, top.z)
		collide_body.add_child(cs)


## A stair ramp along the pool's east edge up to a platform 7 m above the
## deck, with a low board half way up and the high board at the top, both
## out over the pool.
func _build_tower() -> void:
	var body := StaticBody3D.new()
	body.name = "DivingTower"
	add_child(body)
	var st := MeshLib.begin()
	var deck := Color(0.55, 0.6, 0.62)
	var frame := Color(0.85, 0.35, 0.18)
	var x := PIER_X - PIER_W * 0.5 - 0.9  # ramp centre, beside the pool edge
	var z0 := 8.0
	var z1 := PIER_Z1
	var a := Vector3(x, DECK_Y, z0)
	var b := Vector3(x, TOWER_TOP, z1)
	var rb := _slope_basis(a, b)
	var rc := (a + b) * 0.5
	var rlen := a.distance_to(b)
	MeshLib.box_into(st, rc - rb.y * 0.1, Vector3(0.9, 0.1, rlen * 0.5), deck, rb)
	# Treads across the ramp.
	var n := int(rlen / 0.4)
	for i in n:
		var p := a.lerp(b, (i + 0.5) / n)
		MeshLib.box_into(st, p + rb.y * 0.02, Vector3(0.88, 0.025, 0.05), deck.darkened(0.3), rb)
	_box_shape(body, rc - rb.y * 0.12, Vector3(1.8, 0.3, rlen), rb)
	# The low end is boxed in down to the deck (a painted skirt, solid), so
	# nobody walks in under the ramp and wedges where it meets the floor.
	var clear_z := lerpf(z0, z1, minf(1.0, 2.3 / (TOWER_TOP - DECK_Y)))
	var clear_y := lerpf(DECK_Y, TOWER_TOP, (clear_z - z0) / (z1 - z0)) - 0.2
	var wedge := PackedVector3Array()
	for sx in [-0.92, 0.92]:
		wedge.append(Vector3(x + sx, DECK_Y, z0 - 0.1))
		wedge.append(Vector3(x + sx, DECK_Y, clear_z))
		wedge.append(Vector3(x + sx, clear_y, clear_z))
	var ws := ConvexPolygonShape3D.new()
	ws.points = wedge
	var wcs := CollisionShape3D.new()
	wcs.shape = ws
	body.add_child(wcs)
	var skirt := MeshLib.begin()
	for sx in [-0.9, 0.9]:
		MeshLib.fin_into(skirt, [Vector3(x + sx, DECK_Y, z0), Vector3(x + sx, DECK_Y, clear_z), Vector3(x + sx, clear_y, clear_z)],
				Color(0.2, 0.42, 0.46), Color(0.16, 0.36, 0.4))
	MeshLib.fin_into(skirt, [Vector3(x - 0.9, DECK_Y, clear_z), Vector3(x + 0.9, DECK_Y, clear_z), Vector3(x + 0.9, clear_y, clear_z), Vector3(x - 0.9, clear_y, clear_z)],
			Color(0.2, 0.42, 0.46))
	var sk := MeshInstance3D.new()
	sk.mesh = MeshLib.finish(skirt, false)
	sk.material_override = SeaLife.reef_mat(0.2)
	_decor.add_child(sk)
	# Handrails on both sides, posts down to the deck.
	for sx in [-0.85, 0.85]:
		for i in 9:
			var t := float(i) / 8.0
			var p := a.lerp(b, t) + Vector3(sx, 0, 0)
			MeshLib.tube_into(st, [p, p + Vector3(0, 1.0, 0)], [0.04, 0.04], 6, frame, frame)
			if i > 0 and i < 8 and sx < 0.0:
				_post(st, p - Vector3(0, 0.15, 0), 0.1, frame, body)
		MeshLib.tube_into(st, [a + Vector3(sx, 1.0, 0), b + Vector3(sx, 1.0, 0)], [0.035, 0.035], 6, frame, frame)
	# Top platform.
	var top := Vector3(x - 0.6, TOWER_TOP, z1 + 2.0)
	MeshLib.box_into(st, top, Vector3(1.5, 0.08, 2.0), deck)
	_box_shape(body, top - Vector3(0, 0.1, 0), Vector3(3.0, 0.32, 4.0))
	for c in [Vector3(-1.4, 0, -1.9), Vector3(1.4, 0, -1.9), Vector3(-1.4, 0, 1.9), Vector3(1.4, 0, 1.9)]:
		_post(st, top + c + Vector3(0, 0.05, 0), 0.15, frame, body)
	# Rails on three sides of the top; the board side is open.
	for side in [[Vector3(1.5, 0, 0), Vector3(0, 0, 2.0)], [Vector3(0, 0, 2.0), Vector3(1.5, 0, 0)], [Vector3(0, 0, -2.0), Vector3(1.5, 0, 0)]]:
		var ra: Vector3 = top + side[0] - side[1] + Vector3(0, 1.0, 0)
		var rbp: Vector3 = top + side[0] + side[1] + Vector3(0, 1.0, 0)
		if side[0].z < 0.0:
			ra.x += 1.6  # leave the ramp's landing open
		MeshLib.tube_into(st, [ra, rbp], [0.04, 0.04], 6, frame, frame)
		_box_shape(body, (ra + rbp) * 0.5, Vector3(maxf(absf(rbp.x - ra.x), 0.1), 0.12, maxf(absf(rbp.z - ra.z), 0.1)))
	# Boards: springy planks out over the pool (west).
	var board := Color(0.95, 0.92, 0.85)
	var high := top + Vector3(-1.5 - 2.0, 0.02, 0)
	MeshLib.box_into(st, high, Vector3(2.0, 0.06, 0.38), board)
	_box_shape(body, high, Vector3(4.0, 0.14, 0.76))
	var t_low := 0.45
	var low_y := DECK_Y + (TOWER_TOP - DECK_Y) * t_low
	var low := Vector3(x - 0.9 - 2.0, low_y + 0.02, z0 + (z1 - z0) * t_low)
	MeshLib.box_into(st, low, Vector3(2.0, 0.06, 0.38), board)
	_box_shape(body, low, Vector3(4.0, 0.14, 0.76))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, false)
	mi.material_override = tex_mat("metal_plate", Color.WHITE, 0.8, 0.5, 0.5)
	body.add_child(mi)
	var hl := _label(top + Vector3(-1.5, 1.9, -2.0), 0.0, "", [], 72, 0.008, Color(1, 0.9, 0.7))
	hl.text = "%d m" % int(round(TOWER_TOP - SEA_LEVEL))
	hl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y  # readable from every side, never mirrored


# ---------------------------------------------------------------- activities

## The Dive Planner: a console on the deck by the pool, with a hanging
## sign over it.
func _build_planner() -> void:
	var p := LobbyConsole.new()
	p.name = "Planner"
	p.position = Vector3(PIER_X + PIER_W * 0.5 - 0.45, DECK_Y, -10.0)
	p.rotation.y = PI
	add_child(p)
	planner = p
	# A low round dais under it: a dark disc in a yellow ring.
	var dc := Vector3(p.position.x - 0.3, DECK_Y, -10.0)
	BuildKit.mesh(_decor, BuildKit.cylinder(1.3, 1.34, 0.05, 40), dc + Vector3(0, 0.0, 0), BuildKit.smooth(Color(0.85, 0.7, 0.15)))
	BuildKit.mesh(_decor, BuildKit.cylinder(1.15, 1.15, 0.05, 40), dc + Vector3(0, 0.012, 0), BuildKit.smooth(Color(0.12, 0.16, 0.2)))


func _build_bell() -> void:
	var b := LobbyBell.new()
	b.name = "Bell"
	b.position = Vector3(PIER_X + 3.0, DECK_Y, PIER_Z1 + 1.0)
	add_child(b)
	bell = b


## Seven floating rings round the pool, some at the surface, some down
## near the bottom. Swim through them in order.
func _build_rings() -> void:
	var pts: Array[Vector3] = [Vector3(-4.5, -0.8, 4), Vector3(-15, -3.0, 1), Vector3(-22, -5.5, 7), Vector3(-22.5, -3.0, 17),
			Vector3(-14, -6.0, 25), Vector3(-11, -3.0, 15), Vector3(-8, -1.0, 8)]
	for i in pts.size():
		var prev: Vector3 = pts[i - 1] if i > 0 else pts[i] - (pts[1] - pts[0])
		var nxt: Vector3 = pts[i + 1] if i < pts.size() - 1 else pts[i] + (pts[i] - pts[i - 1])
		var dir := (nxt - prev).normalized()
		var ring := Node3D.new()
		ring.name = "Ring%d" % i
		ring.position = pts[i]
		add_child(ring)
		ring.look_at(pts[i] + dir, Vector3.UP if absf(dir.y) < 0.9 else Vector3.FORWARD)
		var tm := TorusMesh.new()
		tm.inner_radius = 1.45
		tm.outer_radius = 1.75
		tm.rings = 24
		tm.ring_segments = 10
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(1.0, 0.45, 0.1)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.45, 0.1)
		m.emission_energy_multiplier = 0.3
		m.roughness = 0.4
		BuildKit.mesh(ring, tm, Vector3.ZERO, m, Vector3(PI * 0.5, 0, 0))
		_ring_mats.append(m)
		var lbl := Label3D.new()
		lbl.text = str(i + 1)
		lbl.font_size = 96
		lbl.pixel_size = 0.006
		lbl.position = Vector3(0, 2.2, 0)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.modulate = Color(1, 0.95, 0.8)
		lbl.outline_size = 12
		ring.add_child(lbl)
		rings.append(ring)
		# Anchor line to the bottom.
		var fl := ground_height(pts[i].x, pts[i].z)
		var line_len := pts[i].y - 1.75 - fl
		if line_len > 0.3:
			BuildKit.mesh(self, BuildKit.cylinder(0.02, 0.02, line_len, 4), Vector3(pts[i].x, fl + line_len * 0.5, pts[i].z),
					BuildKit.mat(Color(0.9, 0.85, 0.6)))
	_paint_rings()


## Shells on the pool bottom; two of them lie at the bottom of the well.
func _build_shells() -> void:
	var placed := 0
	for attempt in 400:
		if placed >= SHELLS:
			break
		var p: Vector2
		if placed < 2:
			p = Vector2(_rng.randf_range(WELL.position.x + 1.0, WELL.end.x - 1.0), _rng.randf_range(WELL.position.y + 1.0, WELL.end.y - 1.0))
		else:
			p = Vector2(_rng.randf_range(POOL_X0 + 1.0, POOL_X1 - 1.0), _rng.randf_range(POOL_Z0 + 9.0, POOL_Z1 - 1.0))
			if in_well(p.x, p.y) or (p.x > -6.0 and p.y > 14.0):
				continue
		var s := LobbyShell.new()
		s.name = "Shell%d" % placed
		s.position = Vector3(p.x, ground_height(p.x, p.y) + 0.05, p.y)
		s.rotation.y = _rng.randf() * TAU
		add_child(s)
		shells.append(s)
		placed += 1


# ---------------------------------------------------------------- furnishing

## Lockers, a tank rack, wetsuits on hooks and benches along the east wall.
func _build_gear_wall() -> void:
	var st := MeshLib.begin()
	var x := X_MAX - 0.05
	# Lockers.
	var lz := Z_MIN + 3.0
	var cols := [Color(0.25, 0.45, 0.6), Color(0.3, 0.55, 0.62), Color(0.85, 0.45, 0.2)]
	var i := 0
	while lz < -2.0:
		var c := Vector3(x - 0.28, DECK_Y + 1.05, lz + 0.32)
		var col: Color = cols[0] if i % 7 != 3 else cols[2]
		if i % 2 == 1 and i % 7 != 3:
			col = cols[1]
		MeshLib.box_into(st, c, Vector3(0.27, 1.05, 0.31), col.darkened(0.25))
		MeshLib.box_into(st, c + Vector3(-0.28, 0.02, 0), Vector3(0.02, 1.0, 0.29), col)
		MeshLib.box_into(st, c + Vector3(-0.31, 0.0, 0.2), Vector3(0.02, 0.09, 0.03), Color(0.8, 0.8, 0.82))
		for v in 3:
			MeshLib.box_into(st, c + Vector3(-0.305, 0.75 - v * 0.08, 0), Vector3(0.01, 0.015, 0.18), col.darkened(0.6))
		MeshLib.box_into(st, c + Vector3(-0.305, -0.7, 0), Vector3(0.01, 0.07, 0.12), Color(0.95, 0.95, 0.9))
		lz += 0.64
		i += 1
	_box_shape(_hall, Vector3(x - 0.28, DECK_Y + 1.05, (Z_MIN + 3.0 + lz) * 0.5), Vector3(0.56, 2.1, lz - Z_MIN - 3.0))
	# Tank rack: two shelves of tanks.
	var rz0 := 0.5
	var rz1 := 9.5
	for sy in [DECK_Y + 0.05, DECK_Y + 1.15]:
		MeshLib.box_into(st, Vector3(x - 0.45, sy, (rz0 + rz1) * 0.5), Vector3(0.45, 0.03, (rz1 - rz0) * 0.5), Color(0.4, 0.42, 0.45))
		var tz := rz0 + 0.35
		while tz < rz1 - 0.2:
			var base := Vector3(x - 0.45, sy + 0.03, tz)
			var tc: Color = [Color(0.95, 0.75, 0.1), Color(0.8, 0.82, 0.84), Color(0.2, 0.6, 0.35)][_rng.randi() % 3]
			MeshLib.tube_into(st, [base, base + Vector3(0, 0.62, 0), base + Vector3(0, 0.72, 0)], [0.16, 0.16, 0.08], 10, tc, tc)
			MeshLib.tube_into(st, [base + Vector3(0, 0.72, 0), base + Vector3(0, 0.84, 0)], [0.04, 0.04], 6, Color(0.15, 0.15, 0.15), Color(0.15, 0.15, 0.15))
			MeshLib.box_into(st, base + Vector3(-0.06, 0.82, 0), Vector3(0.05, 0.03, 0.03), Color(0.15, 0.15, 0.15))
			tz += 0.4
	for pz in [rz0, rz1]:
		MeshLib.box_into(st, Vector3(x - 0.45, DECK_Y + 1.0, pz), Vector3(0.45, 1.0, 0.04), Color(0.4, 0.42, 0.45))
	_box_shape(_hall, Vector3(x - 0.45, DECK_Y + 1.0, (rz0 + rz1) * 0.5), Vector3(0.9, 2.0, rz1 - rz0))
	# Wetsuits on hooks.
	MeshLib.box_into(st, Vector3(x - 0.1, DECK_Y + 2.3, 15.5), Vector3(0.06, 0.04, 4.6), Color(0.6, 0.6, 0.62))
	var accents := [Color(0.95, 0.4, 0.15), Color(0.2, 0.65, 0.95), Color(0.95, 0.85, 0.2), Color(0.3, 0.85, 0.5)]
	for k in 8:
		var hz := 11.5 + k * 1.1
		var sh := Vector3(x - 0.25, DECK_Y + 2.05, hz)
		var suit := Color(0.07, 0.08, 0.1)
		var acc: Color = accents[k % accents.size()]
		MeshLib.tube_into(st, [sh + Vector3(0, 0.22, 0), sh, sh + Vector3(0, -0.75, 0)], [0.04, 0.2, 0.17], 8, suit, suit)
		for side in [-0.24, 0.24]:
			MeshLib.tube_into(st, [sh + Vector3(0, -0.02, side * 0.8), sh + Vector3(0, -0.6, side * 1.15)], [0.07, 0.055], 6, suit, suit)
			MeshLib.tube_into(st, [sh + Vector3(0, -0.75, side * 0.4), sh + Vector3(0, -1.6, side * 0.45)], [0.085, 0.06], 6, suit, suit)
		MeshLib.box_into(st, sh + Vector3(-0.19, -0.25, 0), Vector3(0.02, 0.04, 0.17), acc)
	# Benches in front of the wall, fins and masks on them.
	for bz in [[-18.0, -6.0], [2.0, 9.0], [11.0, 20.0]]:
		var c := Vector3(X_MAX - 2.4, DECK_Y + 0.45, (bz[0] + bz[1]) * 0.5)
		var half: float = (bz[1] - bz[0]) * 0.5
		MeshLib.box_into(st, c, Vector3(0.22, 0.04, half), Color(0.6, 0.45, 0.3))
		for lzz in [bz[0] + 0.3, bz[1] - 0.3]:
			MeshLib.box_into(st, Vector3(c.x, DECK_Y + 0.21, lzz), Vector3(0.18, 0.21, 0.03), Color(0.3, 0.32, 0.34))
		_box_shape(_hall, c - Vector3(0, 0.22, 0), Vector3(0.44, 0.5, half * 2.0))
		for f in 3:
			var fz: float = float(bz[0]) + 1.0 + _rng.randf() * (half * 2.0 - 2.0)
			var fc: Color = accents[_rng.randi() % accents.size()]
			for s2 in [-0.09, 0.09]:
				MeshLib.box_into(st, Vector3(c.x + s2, c.y + 0.05, fz), Vector3(0.08, 0.012, 0.32), fc, Basis(Vector3.UP, _rng.randf_range(-0.2, 0.2)))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, false)
	mi.material_override = tex_mat("blue_metal_plate", Color.WHITE, 0.9, 0.45, 0.6)
	_decor.add_child(mi)
	_label(Vector3(X_MAX - 0.08, DECK_Y + 3.0, -10.0), -PI * 0.5, "lobby_sign_gear", [], 110, 0.008, Color(0.95, 0.85, 0.6))


## A long aquarium set into the west wall of the hall's north end, with
## sand, rocks, reef growth, kelp and a few small schools of fish.
func _build_aquarium() -> void:
	var x0 := X_MIN
	var x1 := X_MIN + 2.9
	var z0 := Z_MIN + 2.0
	var z1 := POOL_Z0 - 2.0
	var y0 := DECK_Y + 0.8
	var y1 := DECK_Y + 4.3
	var dark := tex_mat("metal_plate", Color(0.2, 0.22, 0.25), 1.0, 0.5, 0.5)
	_block(Vector3(x0, DECK_Y, z0), Vector3(x1 + 0.1, y0, z1), dark)  # cabinet
	_block(Vector3(x0, y1, z0), Vector3(x1 + 0.1, y1 + 0.4, z1), dark)  # cap
	for zz in [z0, z1]:
		_block(Vector3(x0, y0, zz - 0.15), Vector3(x1 + 0.1, y1, zz + 0.15), dark)
	_box_shape(_hall, Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0 + 0.1, y1 - y0, z1 - z0))
	var back := StandardMaterial3D.new()
	back.albedo_color = Color(0.05, 0.25, 0.4)
	back.emission_enabled = true
	back.emission = Color(0.05, 0.3, 0.5)
	back.emission_energy_multiplier = 0.8
	_block(Vector3(x0 + 0.02, y0, z0), Vector3(x0 + 0.08, y1, z1), back, false, _decor)
	_block(Vector3(x0, y0, z0), Vector3(x1, y0 + 0.25, z1), tex_mat("coast_sand_01", Color(1.0, 0.95, 0.85), 1.0, 0.9, 0.8), false, _decor)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.55, 0.85, 0.95, 0.12)
	glass.roughness = 0.02
	glass.metallic_specular = 0.9
	var qm := QuadMesh.new()
	qm.size = Vector2(z1 - z0, y1 - y0)
	BuildKit.mesh(_decor, qm, Vector3(x1, (y0 + y1) * 0.5, (z0 + z1) * 0.5), glass, Vector3(0, PI * 0.5, 0))
	var ol := OmniLight3D.new()
	ol.position = Vector3((x0 + x1) * 0.5, y1 - 0.3, (z0 + z1) * 0.5)
	ol.light_color = Color(0.5, 0.85, 1.0)
	ol.light_energy = 2.0
	ol.omni_range = 9.0
	_decor.add_child(ol)
	# Inside: rocks, reef and kelp on the sand.
	var rocks := _rock_meshes()
	var reef := SeaLife.reef_mat(0.45)
	var cols := [Color(1.0, 0.45, 0.5), Color(1.0, 0.6, 0.2), Color(0.7, 0.45, 1.0), Color(1.0, 0.85, 0.3), Color(0.3, 0.8, 0.7)]
	var zz2 := z0 + 1.0
	while zz2 < z1 - 0.8:
		var p := Vector3(_rng.randf_range(x0 + 0.5, x1 - 0.9), y0 + 0.2, zz2)
		var kind := _rng.randi() % 5
		if kind == 0:
			_rock(rocks, p, _rng.randf_range(0.6, 1.0), false)
		else:
			var mi := MeshInstance3D.new()
			var col: Color = cols[_rng.randi() % cols.size()]
			match kind:
				1:
					mi.mesh = SeaLife.staghorn_mesh(_rng.randi() % 5, col)
					mi.scale = Vector3.ONE * 0.6
				2:
					mi.mesh = SeaLife.brain_coral_mesh(_rng.randi() % 3, col)
					mi.scale = Vector3.ONE * 0.35
				3:
					mi.mesh = SeaLife.sea_fan_mesh(_rng.randi() % 4, col)
					mi.scale = Vector3.ONE * 0.7
				_:
					mi.mesh = SeaLife.kelp_mesh(_rng.randi() % 4, 3.0)
					mi.scale = Vector3.ONE * 0.9
			mi.material_override = reef if kind != 4 else SeaLife.creature_mat(2, {"amp": 0.05, "speed": 0.7, "height": 3.0, "sheen": 0.2})
			mi.position = p
			mi.rotation.y = _rng.randf() * TAU
			_decor.add_child(mi)
		zz2 += _rng.randf_range(0.6, 1.3)
	var kinds := ["yellow", "tang", "reef", "angel"]
	for k in kinds.size():
		var school := FishSchool.new()
		school.kind = kinds[k]
		school.count = 7
		school.seed_value = seed_value * 5 + k
		school.position = Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5 + 0.2, lerpf(z0 + 3.0, z1 - 3.0, float(k) / (kinds.size() - 1)))
		school.radius = 0.9
		school.speed = 0.2
		_decor.add_child(school)


## The north wall: the station's name, the records board, the last dive's
## depth chart, the trophy case and the chart table in front of them.
func _build_north_wall() -> void:
	var zw := Z_MIN + 0.06
	_label(Vector3(4.0, 11.5, zw), 0.0, "lobby_sign", [], 220, 0.012, Color(0.95, 0.9, 0.78))
	var frame := tex_mat("metal_plate", Color(0.3, 0.32, 0.35), 1.0, 0.5, 0.5)
	var board := BuildKit.smooth(Color(0.04, 0.08, 0.1))
	# Records board.
	_block(Vector3(10.0, DECK_Y + 1.4, Z_MIN), Vector3(19.0, DECK_Y + 6.2, Z_MIN + 0.12), frame, false, _decor)
	_block(Vector3(10.2, DECK_Y + 1.6, Z_MIN + 0.12), Vector3(18.8, DECK_Y + 6.0, Z_MIN + 0.14), board, false, _decor)
	_label(Vector3(14.5, DECK_Y + 5.5, Z_MIN + 0.16), 0.0, "lobby_records", [], 90, 0.008, Color(1.0, 0.8, 0.35))
	records = _label(Vector3(10.6, DECK_Y + 5.0, Z_MIN + 0.16), 0.0, "", [], 56, 0.008, Color(0.85, 0.95, 1.0), 0.0, HORIZONTAL_ALIGNMENT_LEFT)
	records.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	records.line_spacing = 6.0
	# The logbook board on the east wall, above the tank racks.
	var lx := X_MAX - 0.6  # on the face of the wall columns
	_block(Vector3(lx - 0.12, DECK_Y + 2.2, 0.6), Vector3(lx, DECK_Y + 6.9, 9.6), frame, false, _decor)
	_block(Vector3(lx - 0.14, DECK_Y + 2.35, 0.8), Vector3(lx - 0.12, DECK_Y + 6.7, 9.4), board, false, _decor)
	log_title = _label(Vector3(lx - 0.16, DECK_Y + 6.25, 5.1), -PI * 0.5, "", [], 80, 0.008, Color(1.0, 0.8, 0.35))
	notes_label = _label(Vector3(lx - 0.16, DECK_Y + 2.5, 5.1), -PI * 0.5, "", [], 40, 0.008, Color(1.0, 0.8, 0.35))
	for k in 3:
		var lc := _label(Vector3(lx - 0.16, DECK_Y + 5.95, 1.1 + k * 2.85), -PI * 0.5, "", [], 20, 0.008,
				Color(0.85, 0.95, 1.0), 0.0, HORIZONTAL_ALIGNMENT_LEFT)
		lc.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		lc.line_spacing = 0.0
		log_cols.append(lc)
	# The last dive's depth chart on a big screen.
	_block(Vector3(-10.5, DECK_Y + 1.2, Z_MIN), Vector3(2.5, DECK_Y + 7.6, Z_MIN + 0.14), frame, false, _decor)
	chart_view = SubViewport.new()
	chart_view.size = Vector2i(1280, 600)
	chart_view.transparent_bg = false
	chart_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(chart_view)
	var screen := StandardMaterial3D.new()
	screen.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	screen.albedo_texture = chart_view.get_texture()
	var qm := QuadMesh.new()
	qm.size = Vector2(12.4, 5.8)
	BuildKit.mesh(_decor, qm, Vector3(-4.0, DECK_Y + 4.4, Z_MIN + 0.16), screen)
	# Trophy case: one pedestal per ending.
	var cx := -20.0
	_block(Vector3(cx - 3.2, DECK_Y, Z_MIN), Vector3(cx + 3.2, DECK_Y + 0.9, Z_MIN + 1.4), frame)
	_label(Vector3(cx, DECK_Y + 4.6, Z_MIN + 0.1), 0.0, "lobby_trophies", [], 80, 0.008, Color(1.0, 0.8, 0.35))
	var seen := String(GameState.profile.get("endings", "")).split(",", false)
	for k in ENDINGS.size():
		var px := cx - 1.4 + k * 2.8
		var base := Vector3(px, DECK_Y + 0.9, Z_MIN + 0.7)
		BuildKit.mesh(_decor, BuildKit.cylinder(0.35, 0.42, 0.9, 12), base + Vector3(0, 0.45, 0), BuildKit.smooth(Color(0.85, 0.83, 0.78)))
		var got: bool = ENDINGS[k] in seen
		var orb_col := Color(1.0, 0.75, 0.3) if k == 0 else Color(0.5, 0.8, 1.0)
		var orb := BuildKit.mesh(_decor, BuildKit.low_poly_sphere(0.28, 12, 8), base + Vector3(0, 1.25, 0),
				BuildKit.mat(orb_col, 3.0) if got else BuildKit.smooth(Color(0.25, 0.25, 0.27)))
		orb.name = "Trophy_%s" % ENDINGS[k]
		if got:
			var gl := OmniLight3D.new()
			gl.position = base + Vector3(0, 1.3, 0.3)
			gl.light_color = orb_col
			gl.light_energy = 1.2
			gl.omni_range = 3.0
			_decor.add_child(gl)
	_label(Vector3(cx, DECK_Y + 3.6, Z_MIN + 0.1), 0.0, "ending_seen", [seen.size(), ENDINGS.size()], 56, 0.008, Color(0.9, 0.9, 0.85))
	# Glass hood over the case.
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.8, 0.9, 1.0, 0.1)
	glass.roughness = 0.02
	_block(Vector3(cx - 3.2, DECK_Y + 0.9, Z_MIN + 1.38), Vector3(cx + 3.2, DECK_Y + 2.9, Z_MIN + 1.4), glass, false, _decor)
	_box_shape(_hall, Vector3(cx, DECK_Y + 1.9, Z_MIN + 0.7), Vector3(6.4, 2.0, 1.4))
	# The chart table: the five zones and their depths, engraved.
	var tc := Vector3(-11.0, DECK_Y, -15.0)
	var wood := Lobby.wood_mat()
	# An oval top on two turned pedestals, the chart laid on it like a map.
	var top := BuildKit.mesh(_decor, BuildKit.cylinder(1.0, 1.0, 0.1, 40), tc + Vector3(0, 0.9, 0), wood)
	top.scale = Vector3(2.75, 1.0, 1.65)
	var rim := BuildKit.mesh(_decor, BuildKit.cylinder(1.0, 0.97, 0.06, 40), tc + Vector3(0, 0.82, 0), BuildKit.smooth(Color(0.25, 0.17, 0.1)))
	rim.scale = Vector3(2.78, 1.0, 1.68)
	for px in [-1.3, 1.3]:
		var ped := MeshInstance3D.new()
		ped.mesh = MeshLib.cached("chart_pedestal", func() -> Mesh:
			var pst := MeshLib.begin()
			var dk := Color(0.3, 0.2, 0.12)
			MeshLib.tube_into(pst, [Vector3(0, 0, 0), Vector3(0, 0.08, 0), Vector3(0, 0.3, 0), Vector3(0, 0.55, 0), Vector3(0, 0.8, 0), Vector3(0, 0.86, 0)],
					[0.42, 0.3, 0.12, 0.16, 0.1, 0.3], 14, dk, dk.lightened(0.15), true)
			return MeshLib.finish(pst))
		ped.material_override = SeaLife.reef_mat(0.15)
		ped.position = tc + Vector3(px, 0, 0)
		_decor.add_child(ped)
	_box_shape(_hall, tc + Vector3(0, 0.47, 0), Vector3(4.6, 0.94, 2.6))
	var paper := BuildKit.smooth(Color(0.9, 0.86, 0.74))
	var sheet := BuildKit.mesh(_decor, BuildKit.cylinder(1.0, 1.0, 0.02, 40), tc + Vector3(0, 0.96, 0), paper)
	sheet.scale = Vector3(2.5, 1.0, 1.45)
	var title := _label(tc + Vector3(0, 0.98, -0.95), 0.0, "lobby_chart", [], 64, 0.006, Color(0.15, 0.12, 0.1))
	title.rotation = Vector3(-PI * 0.5, 0, 0)
	for zi in range(1, 6):
		var l := _label(tc + Vector3(-2.0, 0.98, -0.6 + (zi - 1) * 0.42), 0.0, "lobby_chart_row",
				[zi, StringName("zone_short_%d" % zi), StringName("zone_depths_%d" % zi)], 40, 0.006, Color(0.2, 0.15, 0.1), 0.0, HORIZONTAL_ALIGNMENT_LEFT)
		l.rotation = Vector3(-PI * 0.5, 0, 0)
	# Benches round the table.
	for bz in [-17.4, -12.6]:
		_block(tc + Vector3(-2.2, 0.0, bz - tc.z - 0.25), tc + Vector3(2.2, 0.45, bz - tc.z + 0.25), wood)


static func wood_mat() -> Material:
	return SeaLife.textured_mat("wood_floor_deck", "", 1.0, 0.75, 0.9)


func _refresh_records() -> void:
	if records == null:
		return
	var p := GameState.profile
	var lap := float(p.get("lobby_lap", 0.0))
	var sp := float(p.get("lobby_splash", 0.0))
	var lines: Array[String] = []
	lines.append(Loc.t("rec_depth", [int(float(p.get("best_depth", 0.0)))]))
	lines.append(Loc.t("rec_dives", [int(p.get("dives", 0))]))
	lines.append(Loc.t("rec_zones", [int(p.get("zones_completed", 0))]))
	lines.append(Loc.t("rec_lap", ["%.1f s" % lap if lap > 0.0 else "–"]))
	lines.append(Loc.t("rec_splash", ["%.1f m" % sp if sp > 0.0 else "–"]))
	lines.append(Loc.t("rec_shells", [int(p.get("lobby_shell_hunts", 0))]))
	var t := "\n".join(lines)
	if records.text != t:
		records.text = t
	# Logbook: names of what has been seen, question marks for the rest.
	if log_title:
		var f := Logbook.found()
		var keys := Logbook.ENTRIES.keys()
		log_title.text = Loc.t("lobby_logbook", [f.size(), keys.size()])
		notes_label.text = Loc.t("lobby_notes", [Logbook.notes_found().size(), StoryNote.IDS.size()])
		var half := ceili(keys.size() / 3.0)
		for k in 3:
			var col_lines: Array[String] = []
			for i in range(k * half, mini(keys.size(), (k + 1) * half)):
				var e: String = keys[i]
				col_lines.append(("•  " + Loc.t("log_" + e)) if e in f else "•  " + Loc.t("log_unknown"))
			var ct := "\n".join(col_lines)
			if log_cols[k].text != ct:
				log_cols[k].text = ct


## Draws GameState.run_log (the last dive) into the screen's viewport.
func _refresh_chart() -> void:
	if chart_view == null:
		return
	for c in chart_view.get_children():
		c.queue_free()
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.06, 0.09)
	bg.position = Vector2.ZERO
	bg.size = Vector2(chart_view.size)
	chart_view.add_child(bg)
	var title := Label.new()
	title.text = Loc.t("lobby_last_dive")
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color(1.0, 0.8, 0.35))
	title.position = Vector2(28, 14)
	chart_view.add_child(title)
	var run: Dictionary = GameState.run_log
	if DepthGraph.tracks(run).is_empty():
		var none := Label.new()
		none.text = Loc.t("lobby_no_dive")
		none.add_theme_font_size_override("font_size", 34)
		none.add_theme_color_override("font_color", Color(0.75, 0.85, 0.9))
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none.position = Vector2(140, 250)
		none.size = Vector2(1000, 120)
		chart_view.add_child(none)
	else:
		var g := DepthGraph.new(run)
		g.animate = false  # the screen renders once
		g.position = Vector2(20, 80)
		g.size = Vector2(1240, 500)
		g.add_theme_font_size_override("font_size", 24)
		chart_view.add_child(g)
	chart_view.render_target_update_mode = SubViewport.UPDATE_ONCE


## Crates, barrels, shelves and a generator in the corners; pipes along
## the south wall.
func _build_props() -> void:
	# Two dive scooters on the deck by the pool to try out.
	for sz in [-17.5, -15.8]:
		_add_pickup(Vector3(PIER_X + 5.0, DECK_Y + 0.45, sz), "scooter")
	var spots := [["steel_frame_shelves_01", Vector3(20.6, DECK_Y, 30.0), -PI * 0.5], ["steel_frame_shelves_01", Vector3(20.6, DECK_Y, 26.0), -PI * 0.5],
			["portable_generator", Vector3(17.0, DECK_Y, 38.6), 0.3], ["metal_tool_chest", Vector3(13.5, DECK_Y, 39.2), PI],
			["wooden_crate_01", Vector3(20.5, DECK_Y, 37.8), 0.2], ["old_military_crate", Vector3(19.0, DECK_Y, 38.8), -0.1],
			["Barrel_01", Vector3(-28.8, DECK_Y, 38.8), 0.0], ["barrel_03", Vector3(-27.6, DECK_Y, 39.0), 0.0],
			["small_lpg_tank", Vector3(-26.4, DECK_Y, 39.1), 0.0], ["lifebuoy", Vector3(4.5, DECK_Y + 1.4, Z_MAX - 0.15), 0.0],
			["lifebuoy", Vector3(-12.0, DECK_Y + 1.4, Z_MAX - 0.15), 0.0], ["medical_box", Vector3(X_MAX - 0.2, DECK_Y + 1.6, 24.0), -PI * 0.5],
			["vintage_radio_transceiver", Vector3(PIER_X + 2.2, DECK_Y + 0.9, -9.0), PI], ["wooden_crate_01", Vector3(-28.5, DECK_Y, -2.0), 0.4]]
	for s in spots:
		var m := Assets.model(s[0])
		m.position = s[1]
		m.rotation.y = s[2]
		if s[0] == "steel_frame_shelves_01":
			m.scale = Vector3.ONE * Station.SHELF_SCALE
		_decor.add_child(m)
	# Small things on the shelves.
	for k in 6:
		var it := Assets.model(["signal_flashlight", "medical_box", "small_lpg_tank"][k % 3])
		it.position = Vector3(20.6, DECK_Y + 0.4 + (k % 3) * 0.45, 30.0 + (k / 3) * -4.0 + _rng.randf_range(-0.4, 0.4))
		it.rotation.y = _rng.randf() * TAU
		it.scale = Vector3.ONE * 0.8
		_decor.add_child(it)
	_box_shape(_hall, Vector3(20.6, DECK_Y + 1.0, 28.0), Vector3(1.0, 2.0, 5.5))
	_box_shape(_hall, Vector3(18.0, DECK_Y + 0.5, 38.6), Vector3(7.0, 1.0, 2.6))
	# Pipes along the south wall, under the portholes.
	var st := MeshLib.begin()
	for k in 3:
		var y := DECK_Y + 2.4 + k * 0.32
		var pc: Color = [Color(0.7, 0.25, 0.15), Color(0.85, 0.85, 0.82), Color(0.2, 0.5, 0.35)][k]
		MeshLib.tube_into(st, [Vector3(X_MIN + 0.6, y, Z_MAX - 0.3 - k * 0.05), Vector3(X_MAX - 0.6, y, Z_MAX - 0.3 - k * 0.05)], [0.1, 0.1], 10, pc, pc)
		var px := X_MIN + 3.0
		while px < X_MAX - 1.0:
			MeshLib.tube_into(st, [Vector3(px, y, Z_MAX - 0.42 - k * 0.05), Vector3(px + 0.18, y, Z_MAX - 0.42 - k * 0.05)], [0.13, 0.13], 10, pc.darkened(0.3), pc.darkened(0.3))
			px += 5.0
	var pm := MeshInstance3D.new()
	pm.mesh = MeshLib.finish(st, false)
	pm.material_override = tex_mat("metal_plate", Color.WHITE, 0.6, 0.35, 0.3)
	_decor.add_child(pm)


## The living side of the station: a lounge on a rug with sofas, armchairs,
## a coffee table and a television, plants everywhere, benches by the pool,
## a bronze whale on a round plinth, life jackets on hooks, ducks in the
## pool and a wet-floor sign by the edge (CC0 scans).
func _build_lounge() -> void:
	var cx := 14.5
	var cz := 16.0
	# The rug: a soft oval in station colours, not a slab.
	var rug := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.02
	cm.radial_segments = 48
	rug.mesh = cm
	rug.scale = Vector3(4.2, 1.0, 3.4)
	rug.position = Vector3(cx, DECK_Y + 0.012, cz)
	rug.material_override = Assets.surface("denim_fabric", 1.2, Color(0.25, 0.48, 0.55))
	_decor.add_child(rug)
	# A parquet floor under the lounge, a step warmer than the tiled hall.
	var parquet := MeshInstance3D.new()
	var pq_mesh := PlaneMesh.new()
	pq_mesh.size = Vector2(11.0, 9.0)
	parquet.mesh = pq_mesh
	parquet.position = Vector3(cx, DECK_Y + 0.006, cz)
	parquet.material_override = Assets.surface("herringbone_parquet", 1.4, Color(1.0, 0.95, 0.9))
	_decor.add_child(parquet)
	var rim := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.96
	tm.outer_radius = 1.0
	tm.rings = 48
	tm.ring_segments = 4
	rim.mesh = tm
	rim.scale = Vector3(4.2, 0.4, 3.4)
	rim.position = Vector3(cx, DECK_Y + 0.02, cz)
	rim.material_override = BuildKit.smooth(Color(0.9, 0.75, 0.4))
	_decor.add_child(rim)
	var items := [
		["Sofa_01", Vector3(cx, DECK_Y, cz - 2.6), 0.0, 1.1],
		["Sofa_01", Vector3(cx, DECK_Y, cz + 2.6), PI, 1.1],
		["ArmChair_01", Vector3(cx - 3.2, DECK_Y, cz), PI * 0.5, 1.1],
		["CoffeeTable_01", Vector3(cx, DECK_Y, cz), 0.0, 1.2],
		["WoodenTable_01", Vector3(X_MAX - 0.9, DECK_Y, cz), -PI * 0.5, 1.0],
		["Television_01", Vector3(X_MAX - 0.9, DECK_Y + 0.78, cz), -PI * 0.5, 1.4],
		["potted_plant_04", Vector3(cx + 3.4, DECK_Y, cz - 2.8), 0.0, 1.6],
		["potted_plant_04", Vector3(cx + 3.4, DECK_Y, cz + 2.8), 1.2, 1.5],
		["calathea_orbifolia_01", Vector3(cx - 3.6, DECK_Y, cz - 2.6), 0.5, 2.0],
		["calathea_orbifolia_01", Vector3(cx - 3.6, DECK_Y, cz + 2.6), 2.5, 1.9],
		["calathea_orbifolia_01", Vector3(X_MAX - 1.0, DECK_Y, Z_MIN + 1.0), 0.0, 2.2],
		["calathea_orbifolia_01", Vector3(PIER_X + 6.5, DECK_Y, Z_MIN + 1.0), 1.0, 2.0],
		["potted_plant_04", Vector3(X_MIN + 4.0, DECK_Y, Z_MIN + 1.0), 0.4, 1.6],
		["potted_plant_04", Vector3(X_MIN + 1.0, DECK_Y, Z_MAX - 1.2), 0.0, 1.6],
		["calathea_orbifolia_01", Vector3(-4.0, DECK_Y, Z_MAX - 1.2), 0.3, 2.2],
		["painted_wooden_bench", Vector3(POOL_X1 + 1.6, DECK_Y, -1.0), PI * 0.5, 1.0],
		["painted_wooden_bench", Vector3(POOL_X1 + 1.6, DECK_Y, 3.5), PI * 0.5, 1.0],
		["painted_wooden_bench", Vector3(-12.0, DECK_Y, POOL_Z0 - 1.6), 0.0, 1.0],
		["WetFloorSign_01", Vector3(POOL_X1 + 0.9, DECK_Y, -3.0), 0.6, 1.0],
		["korean_fire_extinguisher_01", Vector3(X_MAX - 0.35, DECK_Y, -0.5), -PI * 0.5, 1.0],
		["korean_fire_extinguisher_01", Vector3(X_MIN + 0.35, DECK_Y, POOL_Z0 - 3.0), PI * 0.5, 1.0],
	]
	for it in items:
		var m := Assets.model(it[0])
		m.position = it[1]
		m.rotation.y = it[2]
		m.scale = Vector3.ONE * float(it[3])
		_decor.add_child(m)
		if it[0] == "calathea_orbifolia_01":
			m.position.y += Station.planter(_decor, it[1], 0.36, Color(0.2, 0.42, 0.46))
			_round_solid(it[1], 0.42, 1.6)
	# Sofas, armchair and tables are solid (low boxes, nothing to snag on).
	_box_shape(_hall, Vector3(cx, DECK_Y + 0.4, cz - 2.6), Vector3(2.2, 0.8, 0.95))
	_box_shape(_hall, Vector3(cx, DECK_Y + 0.4, cz + 2.6), Vector3(2.2, 0.8, 0.95))
	_box_shape(_hall, Vector3(cx - 3.2, DECK_Y + 0.4, cz), Vector3(0.95, 0.8, 0.95))
	_box_shape(_hall, Vector3(X_MAX - 0.9, DECK_Y + 0.4, cz), Vector3(0.9, 0.8, 1.6))
	# A floor lamp by the armchair, warm.
	var lamp := MeshLib.begin()
	var lp := Vector3(cx - 3.4, DECK_Y, cz + 1.2)
	MeshLib.tube_into(lamp, [lp, lp + Vector3(0, 1.6, 0)], [0.025, 0.025], 6, Color(0.2, 0.2, 0.2), Color(0.2, 0.2, 0.2), true)
	MeshLib.tube_into(lamp, [lp + Vector3(0, 0.01, 0), lp + Vector3(0, 0.04, 0)], [0.2, 0.2], 12, Color(0.2, 0.2, 0.2), Color(0.2, 0.2, 0.2), true)
	var lm := MeshInstance3D.new()
	lm.mesh = MeshLib.finish(lamp, true)
	lm.material_override = BuildKit.smooth(Color(0.2, 0.2, 0.2))
	_decor.add_child(lm)
	var shade := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.16
	sm.bottom_radius = 0.28
	sm.height = 0.32
	shade.mesh = sm
	shade.material_override = BuildKit.mat(Color(1.0, 0.85, 0.6), 1.5)
	shade.position = lp + Vector3(0, 1.7, 0)
	_decor.add_child(shade)
	var warm := OmniLight3D.new()
	warm.light_color = Color(1.0, 0.75, 0.45)
	warm.light_energy = 1.6
	warm.omni_range = 7.0
	warm.position = lp + Vector3(0, 1.5, 0)
	_decor.add_child(warm)
	# The bronze whale on a round plinth near the way in.
	var plinth := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.9
	pm.bottom_radius = 1.05
	pm.height = 1.0
	pm.radial_segments = 32
	plinth.mesh = pm
	plinth.position = Vector3(16.0, DECK_Y + 0.5, -19.0)
	plinth.material_override = tex_mat("white_planks_clean", Color(0.35, 0.26, 0.2), 1.0, 0.6, 0.4)
	_decor.add_child(plinth)
	var pb := StaticBody3D.new()
	var pcs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.05
	cyl.height = 3.2  # up over the whale: nobody perches on the plinth's rim
	pcs.shape = cyl
	pb.add_child(pcs)
	pb.position = plinth.position + Vector3(0, 1.1, 0)
	add_child(pb)
	var whale := Assets.model("bronze_whale_statue")
	whale.position = Vector3(16.0, DECK_Y + 1.0, -19.0)
	whale.rotation.y = -0.6
	whale.scale = Vector3.ONE * 2.2
	_decor.add_child(whale)
	var spot := SpotLight3D.new()
	spot.position = Vector3(16.0, DECK_Y + 5.0, -17.0)
	spot.rotation = Vector3(-1.2, 0, 0)
	spot.light_color = Color(1.0, 0.88, 0.7)
	spot.light_energy = 3.0
	spot.spot_range = 8.0
	spot.spot_angle = 22.0
	_decor.add_child(spot)
	# Life jackets on hooks along the north wall.
	for k in 3:
		var lj := Assets.model("life_jacket")
		lj.position = Vector3(19.6 + k * 0.6, DECK_Y + 1.7, Z_MIN + 0.2)
		_decor.add_child(lj)
	# Rubber ducks bobbing in the pool (they drift with the clock).
	for k in 5:
		var duck := Assets.model("rubber_duck_toy")
		duck.name = "Duck%d" % k
		duck.position = Vector3(_rng.randf_range(POOL_X0 + 2.0, POOL_X1 - 2.0), SEA_LEVEL - 0.02, _rng.randf_range(POOL_Z0 + 2.0, POOL_Z1 - 10.0))
		duck.rotation.y = _rng.randf() * TAU
		duck.scale = Vector3.ONE * 2.5
		_decor.add_child(duck)
		_ducks.append(duck)


func _build_life() -> void:
	for spec in [["yellow", Vector3(-15.0, -5.0, 12.0), 4.0], ["reef", Vector3(-9.0, -6.0, 24.0), 3.0], ["sardine", Vector3(-20.0, -13.0, 30.0), 2.5]]:
		var school := FishSchool.new()
		school.kind = spec[0]
		school.count = 30 if spec[0] == "sardine" else 14
		school.seed_value = seed_value * 3 + int(spec[1].x)
		school.position = spec[1]
		school.radius = spec[2]
		school.speed = 0.3
		_decor.add_child(school)


# ---------------------------------------------------------------- rings

func _paint_rings() -> void:
	for i in _ring_mats.size():
		var m := _ring_mats[i]
		var col := Color(1.0, 0.45, 0.1)
		var e := 0.3
		if i == ring_next:
			col = Color(0.3, 1.0, 0.45)
			e = 1.6
		elif i < ring_next and lap_time >= 0.0:
			col = Color(0.5, 0.55, 0.6)
			e = 0.05
		m.albedo_color = col
		m.emission = col
		m.emission_energy_multiplier = e


# ---------------------------------------------------------------- per frame

func _process(delta: float) -> void:
	_t += delta
	if bell:
		_bell_swing = maxf(0.0, _bell_swing - delta * 0.6)
		(bell as LobbyBell).swing(sin(_t * 9.0) * 0.5 * _bell_swing)
	for i in _ducks.size():
		var dk := _ducks[i]
		dk.position.y = SEA_LEVEL - 0.02 + sin(_t * 1.7 + i) * 0.03
		dk.rotation.z = sin(_t * 1.3 + i * 2.0) * 0.08
		dk.rotation.y += sin(_t * 0.2 + i) * 0.002
	var dive := get_parent() as Dive
	if dive == null:
		return
	var d := dive.local_diver
	if d == null or d.dead:
		return
	# Nobody drowns, freezes or gets the bends in the lobby.
	d.oxygen = 100.0
	d.health = 100.0
	d.warmth = 100.0
	d.strain = 0.0
	d.battery = 100.0
	_rec_t -= delta
	if _rec_t <= 0.0:
		_rec_t = 1.0
		_refresh_records()
	_track_rings(d, delta)
	_track_splash(d, delta)


func _track_rings(d: Diver, delta: float) -> void:
	if lap_time >= 0.0:
		lap_time += delta
		if lap_time > 300.0:  # gave up
			lap_time = -1.0
			ring_next = 0
			_paint_rings()
	if rings.is_empty():
		return
	var r := rings[ring_next]
	var rel := d.global_position - r.global_position
	var n := -r.global_transform.basis.z
	if absf(rel.dot(n)) < 0.9 and (rel - n * rel.dot(n)).length() < 1.5:
		Sfx.play("pickup", 1.0 + ring_next * 0.06)
		if ring_next == 0:
			lap_time = 0.0
			d.message.emit(Loc.t("msg_lap_start", [rings.size()]))
		elif ring_next == rings.size() - 1:
			last_lap = lap_time
			var best := float(GameState.profile.get("lobby_lap", 0.0))
			if best <= 0.0 or lap_time < best:
				GameState.profile["lobby_lap"] = lap_time
				GameState.save_profile()
				d.message.emit(Loc.t("msg_lap_best", [lap_time]))
			else:
				d.message.emit(Loc.t("msg_lap", [lap_time, best]))
			Sfx.play("coin")
			lap_time = -1.0
			ring_next = 0
			_paint_rings()
			return
		ring_next += 1
		_paint_rings()


## Splash meter: how high a diver fell from before hitting the water.
func _track_splash(d: Diver, delta: float) -> void:
	if d.mode == Diver.Mode.LAND:
		if d.is_on_floor():
			_air_t = 0.0
			_air_top = -INF
		else:
			_air_t += delta
			_air_top = maxf(_air_top, d.global_position.y)
		return
	if _air_t > 0.4 and _air_top - Diver.BODY_HALF - SEA_LEVEL > 2.0:
		var hgt := _air_top - Diver.BODY_HALF - SEA_LEVEL
		last_splash = hgt
		Sfx.play("splash", 0.9, 4.0)
		var best := float(GameState.profile.get("lobby_splash", 0.0))
		if hgt > best:
			GameState.profile["lobby_splash"] = hgt
			GameState.save_profile()
			d.message.emit(Loc.t("msg_splash_best", [hgt]))
		else:
			d.message.emit(Loc.t("msg_splash", [hgt]))
	_air_t = 0.0
	_air_top = -INF


func collect_shell(s: Node3D) -> void:
	if not s.visible:
		return
	s.visible = false
	s.remove_from_group("interactable")
	shells_found += 1
	Sfx.play("pickup")
	var dive := get_parent() as Dive
	if dive and dive.local_diver:
		if shells_found >= SHELLS:
			var n := int(GameState.profile.get("lobby_shell_hunts", 0)) + 1
			GameState.profile["lobby_shell_hunts"] = n
			GameState.save_profile()
			dive.local_diver.message.emit(Loc.t("msg_shells_all", [n]))
			Sfx.play("coin")
		else:
			dive.local_diver.message.emit(Loc.t("msg_shell", [shells_found, SHELLS]))


func ring_bell() -> void:
	_rpc_bell.rpc()


@rpc("any_peer", "call_local", "reliable")
func _rpc_bell() -> void:
	_bell_swing = 1.0
	bell_rings += 1
	var cam := get_viewport().get_camera_3d()
	var far := cam.global_position.distance_to(bell.global_position) if cam and bell else 0.0
	Sfx.play("bell", 1.0, -clampf(far * 0.25, 0.0, 18.0))


## Lines for the HUD's info panel.
func hud_lines() -> Array[String]:
	var out: Array[String] = []
	out.append(Loc.t("lobby_shells", [shells_found, SHELLS]))
	if lap_time >= 0.0:
		out.append(Loc.t("lobby_lap_running", [ring_next, rings.size(), lap_time]))
	var best := float(GameState.profile.get("lobby_lap", 0.0))
	if best > 0.0:
		out.append(Loc.t("lobby_lap_best", [best]))
	var sp := float(GameState.profile.get("lobby_splash", 0.0))
	if sp > 0.0:
		out.append(Loc.t("lobby_splash_best", [sp]))
	return out
