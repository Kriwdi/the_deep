class_name Lobby
extends Zone
## The lobby (zone_index 0): a sunny bay on an island where the team gathers
## before a dive. A wooden pier runs from the beach into a shallow lagoon; on
## it stand the Dive Planner (difficulty, start zone, layout, launch), a
## ship's bell and a diving tower with a low and a high board. In the lagoon:
## a buoy ring course with a lap timer and shells hidden on the sand. Nobody
## can drown or freeze here. Everything comes from the seed, so every peer
## sees the same bay; scores (lap, splash height, shells) are per player.

const X_MIN := -64.0
const X_MAX := 64.0
const Z_MIN := -42.0
const Z_MAX := 92.0
const GRID := 2.5
const DECK_Y := 1.3
const PIER_X := 6.0
const PIER_W := 3.2
const PIER_Z0 := -16.0
const PIER_Z1 := 30.0
const TOWER_TOP := 8.3
const SHELLS := 8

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

var _ring_mats: Array[StandardMaterial3D] = []
var _air_t := 0.0
var _air_top := -INF
var _bell_swing := 0.0
var _flags: Array[Node3D] = []
var _t := 0.0


func _ready() -> void:
	zone_index = 0
	_rng.seed = seed_value
	_noise.seed = seed_value
	_noise.frequency = 0.05
	_far_noise.seed = seed_value + 7
	_far_noise.frequency = 0.012
	use_day_cycle = true
	strain_free_depth = 100.0
	_decor = Node3D.new()
	_decor.name = "Decor"
	add_child(_decor)
	spawn_point = Vector3(PIER_X + 3.5, ground_height(PIER_X + 3.5, -20.0) + 1.0, -20.0)
	spawn_yaw = PI  # facing the lagoon (+Z)
	_build_land()
	_build_sea()
	_build_walls()
	_build_pier()
	_build_tower()
	_build_planner()
	_build_bell()
	_build_rings()
	_build_shells()
	_build_beach()
	_build_life()


# ---------------------------------------------------------------- shape

## Beach and dunes to the north, the lagoon in the middle, a reef across its
## mouth to the south and an island arm on each side; past the play area the
## arms fall away into open sea and the dunes climb into green hills.
func ground_height(x: float, z: float) -> float:
	var n := _far_noise.get_noise_2d(x, z)
	var h: float
	if z <= -8.0:
		h = minf((-8.0 - z) * 0.16, 3.0) + smoothstep(-26.0, -40.0, z) * (1.0 + n * 1.2)
		h += smoothstep(-44.0, -90.0, z) * (14.0 + n * 10.0)
	else:
		h = -9.0 * smoothstep(-8.0, 22.0, z)
		h += 7.0 * exp(-pow((z - 62.0) / 6.0, 2.0)) * (0.8 + n * 0.4)  # the reef
		h -= 8.0 * smoothstep(66.0, 90.0, z)
	h += _noise.get_noise_2d(x * 0.6, z * 0.6) * 0.25
	# Island arms east and west of the bay.
	var ax := absf(x) + n * 6.0
	var arm := smoothstep(36.0, 54.0, ax)
	var arm_h := 1.4 + (ax - 50.0) * 0.12 + n * 2.0 + smoothstep(70.0, 95.0, ax) * 8.0
	h = lerpf(h, maxf(h, arm_h), arm)
	# Far away the land ends in the open sea.
	h = lerpf(h, -22.0, smoothstep(120.0, 150.0, absf(x)))
	h = lerpf(h, -24.0, smoothstep(100.0, 140.0, z))
	return h


func floor_height(x: float, z: float) -> float:
	return ground_height(x, z)


func water_temperature(_depth: float) -> float:
	return 27.0


func route_point(t: float) -> Vector3:
	return Vector3(PIER_X - 8.0, -3.0, lerpf(0.0, 50.0, t))


func _build_land() -> void:
	var x0 := -160.0
	var z0 := -150.0
	var nx := int(320.0 / GRID) + 1
	var nz := int(300.0 / GRID) + 1
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	verts.resize(nx * nz)
	normals.resize(nx * nz)
	colors.resize(nx * nz)
	for iz in nz:
		for ix in nx:
			var x := x0 + ix * GRID
			var z := z0 + iz * GRID
			var p := Vector3(x, ground_height(x, z), z)
			var i := iz * nx + ix
			verts[i] = p
			var gx := ground_height(x + 0.7, z) - ground_height(x - 0.7, z)
			var gz := ground_height(x, z + 0.7) - ground_height(x, z - 0.7)
			normals[i] = Vector3(-gx, 1.4, -gz).normalized()
			colors[i] = _terrain_tint(p)
	var idx := PackedInt32Array()
	var faces := PackedVector3Array()
	for iz in nz - 1:
		for ix in nx - 1:
			var a := iz * nx + ix
			var b := a + 1
			var c := a + nx
			var d := c + 1
			idx.append_array([a, b, d, a, d, c])
			# Collision only near the play area.
			var cx := x0 + ix * GRID
			var cz := z0 + iz * GRID
			if cx > X_MIN - 12.0 and cx < X_MAX + 12.0 and cz > Z_MIN - 12.0 and cz < Z_MAX + 12.0:
				faces.append_array([verts[a], verts[b], verts[d], verts[a], verts[d], verts[c]])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var body := StaticBody3D.new()
	body.name = "Terrain"
	add_child(body)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = terrain_material()
	body.add_child(mi)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)


func _build_sea() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(900, 900)
	pm.subdivide_width = 180
	pm.subdivide_depth = 180
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/sea_surface.gdshader")
	BuildKit.mesh(self, pm, Vector3(0, SEA_LEVEL, 20.0), m).name = "SeaSurface"
	# Sun shafts in the lagoon.
	var shaft_mat := ShaderMaterial.new()
	shaft_mat.shader = preload("res://shaders/light_shaft.gdshader")
	for i in 40:
		var p := Vector2(_rng.randf_range(-34.0, 34.0), _rng.randf_range(4.0, 70.0))
		var hgt := minf(SEA_LEVEL - ground_height(p.x, p.y), 14.0)
		if hgt < 2.5:
			continue
		var cm := BuildKit.cylinder(_rng.randf_range(0.6, 1.4), 1.0, hgt, 10)
		cm.bottom_radius = cm.top_radius * 2.0
		cm.cap_top = false
		cm.cap_bottom = false
		var sm := shaft_mat.duplicate() as ShaderMaterial
		sm.set_shader_parameter("phase", _rng.randf() * TAU)
		sm.set_shader_parameter("strength", _rng.randf_range(0.1, 0.2))
		var shaft := BuildKit.mesh(self, cm, Vector3(p.x, SEA_LEVEL - hgt * 0.5, p.y), sm, Vector3(0.15, 0, 0.1))
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_walls() -> void:
	var walls := StaticBody3D.new()
	walls.name = "MapWalls"
	add_child(walls)
	var cx := (X_MIN + X_MAX) * 0.5
	var cz := (Z_MIN + Z_MAX) * 0.5
	var w := X_MAX - X_MIN
	var d := Z_MAX - Z_MIN
	for spec in [[Vector3(X_MIN - 1.0, 0, cz), Vector3(2, 120, d + 4)], [Vector3(X_MAX + 1.0, 0, cz), Vector3(2, 120, d + 4)],
			[Vector3(cx, 0, Z_MIN - 1.0), Vector3(w + 4, 120, 2)], [Vector3(cx, 0, Z_MAX + 1.0), Vector3(w + 4, 120, 2)]]:
		var shape := BoxShape3D.new()
		shape.size = spec[1]
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position = spec[0]
		walls.add_child(cs)


# ---------------------------------------------------------------- pier and tower

static func wood_mat() -> Material:
	return SeaLife.textured_mat("wood_floor_deck", "", 1.0, 0.75, 0.9)


## Planks across a deck: one box per plank with small gaps between them.
static func _planks(st: SurfaceTool, c: Vector3, half: Vector3, along_z: bool, col: Color, rng: RandomNumberGenerator,
		basis: Basis = Basis.IDENTITY) -> void:
	var length := (half.z if along_z else half.x) * 2.0
	var n := maxi(1, int(length / 0.32))
	var step := length / n
	for i in n:
		var t := -length * 0.5 + (i + 0.5) * step
		var off := Vector3(0, 0, t) if along_z else Vector3(t, 0, 0)
		var h := Vector3(half.x, half.y, step * 0.44) if along_z else Vector3(step * 0.44, half.y, half.z)
		var shade := col * rng.randf_range(0.82, 1.08)
		shade.a = 1.0
		MeshLib.box_into(st, c + basis * off, h, shade, basis)


func _post(st: SurfaceTool, top: Vector3, radius: float, col: Color, collide_body: StaticBody3D) -> void:
	var bottom := ground_height(top.x, top.z) - 0.6
	var length := top.y - bottom
	if length <= 0.2:
		return
	MeshLib.tube_into(st, [Vector3(top.x, bottom, top.z), top], [radius, radius * 0.92], 8, col, col.lightened(0.1))
	if collide_body and bottom < SEA_LEVEL:
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = length
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position = Vector3(top.x, bottom + length * 0.5, top.z)
		collide_body.add_child(cs)


func _box_shape(body: StaticBody3D, c: Vector3, size: Vector3, basis: Basis = Basis.IDENTITY) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = Transform3D(basis, c)
	body.add_child(cs)


func _build_pier() -> void:
	var body := StaticBody3D.new()
	body.name = "Pier"
	add_child(body)
	var st := MeshLib.begin()
	var plank := Color(0.78, 0.62, 0.45)
	var beam := Color(0.5, 0.38, 0.28)
	# The walkway, from the dunes to the T-head.
	var walk_len := PIER_Z1 - PIER_Z0
	var mid := Vector3(PIER_X, DECK_Y, (PIER_Z0 + PIER_Z1) * 0.5)
	_planks(st, mid, Vector3(PIER_W * 0.5, 0.06, walk_len * 0.5), false, plank, _rng)
	_box_shape(body, mid - Vector3(0, 0.1, 0), Vector3(PIER_W, 0.32, walk_len))
	# T-head.
	var head := Vector3(PIER_X, DECK_Y, PIER_Z1 + 3.0)
	_planks(st, head, Vector3(5.5, 0.06, 3.0), true, plank, _rng)
	_box_shape(body, head - Vector3(0, 0.1, 0), Vector3(11.0, 0.32, 6.0))
	# Stringers and posts.
	for sx in [-1.0, 1.0]:
		MeshLib.box_into(st, Vector3(PIER_X + sx * (PIER_W * 0.5 - 0.1), DECK_Y - 0.18, mid.z), Vector3(0.08, 0.12, walk_len * 0.5), beam)
	var z := PIER_Z0 + 1.0
	while z < PIER_Z1:
		for sx in [-1.0, 1.0]:
			_post(st, Vector3(PIER_X + sx * (PIER_W * 0.5 + 0.08), DECK_Y + 0.05, z), 0.14, beam, body)
		MeshLib.box_into(st, Vector3(PIER_X, DECK_Y - 0.2, z), Vector3(PIER_W * 0.5 + 0.2, 0.1, 0.1), beam)
		z += 4.0
	for hx in [-5.3, -1.8, 1.8, 5.3]:
		for hz in [0.3, 5.7]:
			_post(st, Vector3(PIER_X + hx, DECK_Y + 0.05, PIER_Z1 + hz), 0.16, beam, body)
	# Bollards and a low rope rail on the T-head's front edge.
	for hx in [-4.8, 4.8]:
		MeshLib.tube_into(st, [Vector3(PIER_X + hx, DECK_Y, PIER_Z1 + 5.6), Vector3(PIER_X + hx, DECK_Y + 0.55, PIER_Z1 + 5.6)],
				[0.13, 0.15], 8, beam.darkened(0.2), beam)
	# Swim-in ramp off the east side of the T-head: walk out of the water.
	var ramp_len := 7.0
	var drop := DECK_Y + 1.6
	var ang := asin(drop / ramp_len)
	var rb := Basis(Vector3.FORWARD, ang)  # tilts down towards +X
	var rc := Vector3(PIER_X + 5.5 + cos(ang) * ramp_len * 0.5, DECK_Y - drop * 0.5, PIER_Z1 + 3.0)
	_planks(st, rc, Vector3(ramp_len * 0.5, 0.05, 1.0), false, plank, _rng, rb)
	_box_shape(body, rc - rb.y * 0.12, Vector3(ramp_len, 0.3, 2.0), rb)
	# The dive boat moored along the west side.
	var boat := Vessels.dive_boat()
	boat.position = Vector3(PIER_X - 5.2, SEA_LEVEL + 0.1, -2.0)
	boat.rotation.y = 0.04
	add_child(boat)
	boat_node = boat
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, false)
	mi.material_override = wood_mat()
	body.add_child(mi)
	# Lifebuoys and gear on the pier.
	for spot in [[Vector3(PIER_X + 1.75, DECK_Y + 0.6, 4.0), PI * 0.5], [Vector3(PIER_X - 1.75, DECK_Y + 0.6, -6.0), -PI * 0.5]]:
		var lb := Assets.model("lifebuoy")
		lb.position = spot[0]
		lb.rotation = Vector3(0, spot[1], 0)
		lb.scale = Vector3.ONE * 0.9
		_decor.add_child(lb)
	for spot in [Vector3(PIER_X + 1.0, DECK_Y, 33.2), Vector3(PIER_X + 1.6, DECK_Y, 34.0)]:
		var b := Assets.model("barrel_03" if spot.x < PIER_X + 1.3 else "Barrel_01")
		b.position = spot
		b.scale = Vector3.ONE * 0.8
		_decor.add_child(b)
	var crate := Assets.model("wooden_crate_01")
	crate.position = Vector3(PIER_X - 1.0, DECK_Y, -13.0)
	crate.rotation.y = 0.3
	_decor.add_child(crate)
	for p in [Vector3(-26.0, 0, 60.0), Vector3(-8.0, 0, 64.0), Vector3(12.0, 0, 63.0), Vector3(30.0, 0, 60.0)]:
		var buoy := Assets.model("ocean_buoy")
		buoy.position = p + Vector3(0, -0.15, 0)
		buoy.scale = Vector3.ONE * 1.3
		_decor.add_child(buoy)


## A ramp from the pier deck up to a platform 7 m above it, with a low board
## half way up and the high board at the top, both over deep water.
func _build_tower() -> void:
	var body := StaticBody3D.new()
	body.name = "DivingTower"
	add_child(body)
	var st := MeshLib.begin()
	var plank := Color(0.85, 0.7, 0.5)
	var beam := Color(0.48, 0.36, 0.26)
	var x := PIER_X - PIER_W * 0.5 - 0.9  # ramp centre, alongside the pier
	var z0 := 8.0
	var z1 := PIER_Z1
	var rise := TOWER_TOP - DECK_Y
	var run := z1 - z0
	var ang := atan2(rise, run)
	var rb := Basis(Vector3.RIGHT, ang)  # rises towards +Z
	var rlen := sqrt(rise * rise + run * run)
	var rc := Vector3(x, DECK_Y + rise * 0.5, (z0 + z1) * 0.5)
	_planks(st, rc, Vector3(0.9, 0.05, rlen * 0.5), true, plank, _rng, rb)
	_box_shape(body, rc - rb.y * 0.12, Vector3(1.8, 0.3, rlen), rb)
	# Handrail on the water side (the pier side stays open).
	for i in 9:
		var t := float(i) / 8.0
		var p := Vector3(x - 0.85, DECK_Y + rise * t, z0 + run * t)
		MeshLib.tube_into(st, [p, p + Vector3(0, 1.0, 0)], [0.04, 0.04], 6, beam, beam)
		if i < 8:
			_post(st, p - Vector3(0, 0.15, 0), 0.1, beam, body)
	MeshLib.tube_into(st, [Vector3(x - 0.85, DECK_Y + 1.0, z0), Vector3(x - 0.85, TOWER_TOP + 1.0, z1)], [0.035, 0.035], 6, beam, beam)
	# Top platform.
	var top := Vector3(x - 0.6, TOWER_TOP, z1 + 2.0)
	_planks(st, top, Vector3(1.5, 0.06, 2.0), false, plank, _rng)
	_box_shape(body, top - Vector3(0, 0.1, 0), Vector3(3.0, 0.32, 4.0))
	for c in [Vector3(-1.4, 0, -1.9), Vector3(1.4, 0, -1.9), Vector3(-1.4, 0, 1.9), Vector3(1.4, 0, 1.9)]:
		_post(st, top + c + Vector3(0, 0.05, 0), 0.15, beam, body)
	# Rails on three sides of the top; the board side is open.
	for side in [[Vector3(1.5, 0, 0), Vector3(0, 0, 2.0)], [Vector3(0, 0, 2.0), Vector3(1.5, 0, 0)], [Vector3(0, 0, -2.0), Vector3(1.5, 0, 0)]]:
		var a: Vector3 = top + side[0] - side[1] + Vector3(0, 1.0, 0)
		var b: Vector3 = top + side[0] + side[1] + Vector3(0, 1.0, 0)
		if side[0].z < 0.0:
			a.x += 1.6  # leave the ramp's landing open
		MeshLib.tube_into(st, [a, b], [0.04, 0.04], 6, beam, beam)
		_box_shape(body, (a + b) * 0.5, Vector3(maxf(absf(b.x - a.x), 0.1), 0.12, maxf(absf(b.z - a.z), 0.1)))
	# Boards: springy-looking planks out over the lagoon (west).
	var high := top + Vector3(-1.5 - 2.0, 0.02, 0)
	MeshLib.box_into(st, high, Vector3(2.0, 0.06, 0.38), Color(0.92, 0.88, 0.8))
	_box_shape(body, high, Vector3(4.0, 0.14, 0.76))
	var t_low := 0.45
	var low_y := DECK_Y + rise * t_low
	var low := Vector3(x - 0.9 - 2.0, low_y + 0.02, z0 + run * t_low)
	MeshLib.box_into(st, low, Vector3(2.0, 0.06, 0.38), Color(0.92, 0.88, 0.8))
	_box_shape(body, low, Vector3(4.0, 0.14, 0.76))
	_post(st, low + Vector3(1.6, -0.1, 0), 0.1, beam, body)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, false)
	mi.material_override = wood_mat()
	body.add_child(mi)
	# Pennants on the top.
	for c in [Vector3(1.4, 0, -1.9), Vector3(1.4, 0, 1.9)]:
		_flag(top + c, Color(1.0, 0.45, 0.15) if c.z < 0 else Color(0.2, 0.7, 1.0))


func _flag(base: Vector3, col: Color) -> void:
	var pole := Node3D.new()
	pole.position = base
	_decor.add_child(pole)
	BuildKit.mesh(pole, BuildKit.cylinder(0.035, 0.045, 3.0, 6), Vector3(0, 1.5, 0), BuildKit.smooth(Color(0.85, 0.85, 0.82)))
	var cloth := Node3D.new()
	cloth.position = Vector3(0, 2.65, 0)
	pole.add_child(cloth)
	var qm := QuadMesh.new()
	qm.size = Vector2(1.1, 0.6)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.9
	BuildKit.mesh(cloth, qm, Vector3(0.58, 0, 0), m)
	_flags.append(cloth)


# ---------------------------------------------------------------- activities

## The Dive Planner: a console under an awning at the beach end of the pier.
func _build_planner() -> void:
	var p := LobbyConsole.new()
	p.name = "Planner"
	p.position = Vector3(PIER_X + PIER_W * 0.5 - 0.45, DECK_Y, -10.0)
	p.rotation.y = PI  # screen towards the deck
	add_child(p)
	planner = p
	# Awning over it.
	var st := MeshLib.begin()
	var wood := Color(0.5, 0.38, 0.28)
	for c in [Vector3(-1.4, 0, -1.6), Vector3(-1.4, 0, 1.6), Vector3(0.6, 0, -1.6), Vector3(0.6, 0, 1.6)]:
		var b: Vector3 = p.position + c + Vector3(0, -0.05, 0)
		MeshLib.tube_into(st, [b, b + Vector3(0, 2.7, 0)], [0.07, 0.07], 6, wood, wood)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, false)
	mi.material_override = wood_mat()
	_decor.add_child(mi)
	var canvas := BuildKit.box(_decor, p.position + Vector3(-0.4, 2.75, 0), Vector3(2.4, 0.06, 3.6), Color(0.95, 0.55, 0.2), Vector3(0, 0, 0.12), false)
	canvas.get_child(0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_flag(p.position + Vector3(0.6, 2.7, 1.6), Color(1.0, 0.85, 0.2))


func _build_bell() -> void:
	var b := LobbyBell.new()
	b.name = "Bell"
	b.position = Vector3(PIER_X + 3.0, DECK_Y, PIER_Z1 + 1.0)
	add_child(b)
	bell = b


## Seven floating rings across the lagoon east of the pier, some at the
## surface, some a few metres down. Swim through them in order.
func _build_rings() -> void:
	var pts: Array[Vector3] = [Vector3(15, -0.4, 27), Vector3(23, -2.6, 29), Vector3(29, -3.6, 21), Vector3(27, -2.0, 12),
			Vector3(19, -3.6, 7), Vector3(12, -1.6, 11), Vector3(13, -0.4, 19)]
	for i in pts.size():  # keep every ring clear of the sand
		pts[i].y = minf(maxf(pts[i].y, ground_height(pts[i].x, pts[i].z) + 2.3), -0.3)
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
		# Anchor line to the floor.
		var fl := ground_height(pts[i].x, pts[i].z)
		var line_len := pts[i].y - 1.75 - fl
		if line_len > 0.3:
			BuildKit.mesh(self, BuildKit.cylinder(0.02, 0.02, line_len, 4), Vector3(pts[i].x, fl + line_len * 0.5, pts[i].z),
					BuildKit.mat(Color(0.9, 0.85, 0.6)))
	_paint_rings()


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


func _build_shells() -> void:
	var placed := 0
	for attempt in 400:
		if placed >= SHELLS:
			break
		var p := Vector2(_rng.randf_range(-32.0, 32.0), _rng.randf_range(4.0, 56.0))
		if absf(p.x - PIER_X) < 5.0 or absf(p.x - (PIER_X - 5.2)) < 3.0 and p.y < 6.0:
			continue
		var h := ground_height(p.x, p.y)
		if h > -1.5:
			continue
		var s := LobbyShell.new()
		s.name = "Shell%d" % placed
		s.position = Vector3(p.x, h + 0.05, p.y)
		s.rotation.y = _rng.randf() * TAU
		add_child(s)
		shells.append(s)
		placed += 1


## Beach life: parasols and loungers, a fire ring, driftwood, plants on the
## dunes and rocks along the arms.
func _build_beach() -> void:
	var shore := Shore.new(self)
	shore.root = _decor
	var shrubs := Assets.meshes("shrub_02")
	var rooibos := Assets.meshes("wild_rooibos_bush")
	var ferns := Assets.meshes("fern_02")
	var trees := Assets.meshes("quiver_tree_02")
	var trunks := Assets.meshes("dead_tree_trunk_02")
	for i in 120:
		var p := Vector2(_rng.randf_range(-110.0, 110.0), _rng.randf_range(-120.0, 90.0))
		var h := ground_height(p.x, p.y)
		if h < 1.6 or (absf(p.x - PIER_X) < 8.0 and p.y > -30.0):
			continue
		var k := _rng.randf()
		if k < 0.12 and h > 2.4:
			shore._place(trees[_rng.randi() % trees.size()], Vector3(p.x, h, p.y), _rng.randf_range(2.6, 3.8), _rng.randf() * TAU, 0.02, 260.0, true, true)
		elif k < 0.5:
			shore._place(rooibos[_rng.randi() % rooibos.size()], Vector3(p.x, h, p.y), _rng.randf_range(1.8, 3.2), _rng.randf() * TAU, 0.05, 160.0, false, true)
		elif k < 0.85:
			shore._place(shrubs[_rng.randi() % shrubs.size()], Vector3(p.x, h, p.y), _rng.randf_range(2.4, 4.0), _rng.randf() * TAU, 0.05, 180.0, false, true)
		else:
			shore._place(ferns[_rng.randi() % ferns.size()], Vector3(p.x, h, p.y), _rng.randf_range(1.0, 1.6), _rng.randf() * TAU, 0.05, 80.0, false, true)
	for i in 6:
		var p := Vector2(_rng.randf_range(-30.0, 30.0), _rng.randf_range(-22.0, -10.0))
		if absf(p.x - PIER_X) < 6.0:
			continue
		var h := ground_height(p.x, p.y)
		var trunk := shore._place(trunks[_rng.randi() % trunks.size()], Vector3(p.x, h, p.y), _rng.randf_range(3.0, 5.0), _rng.randf() * TAU, 0.3, 150.0)
		trunk.rotation.z = _rng.randf_range(-0.08, 0.08)
	# Rocks along the arms' shores and the reef.
	var rocks := _rock_meshes()
	for i in 70:
		var side := -1.0 if i % 2 == 0 else 1.0
		var x := side * _rng.randf_range(36.0, 60.0)
		var z := _rng.randf_range(-20.0, 88.0)
		var h := ground_height(x, z)
		if h < -6.0 or h > 3.0:
			continue
		_rock(rocks, Vector3(x, h, z), _rng.randf_range(1.0, 4.5), true, Color(1.0, 0.97, 0.9))
	# Parasols and loungers on the beach.
	var cols := [Color(0.95, 0.3, 0.25), Color(0.2, 0.6, 0.95), Color(1.0, 0.8, 0.2), Color(0.3, 0.8, 0.5)]
	var spots := [Vector2(-6.0, -15.0), Vector2(-14.0, -17.0), Vector2(16.0, -16.0), Vector2(24.0, -18.0)]
	for i in spots.size():
		var p: Vector2 = spots[i]
		var base := Vector3(p.x, ground_height(p.x, p.y), p.y)
		_parasol(base, cols[i])
		for sx in [-1.0, 1.0]:
			_lounger(base + Vector3(sx * 0.9, 0, 1.2), cols[(i + 1) % cols.size()])
	# Fire ring with logs to sit on.
	var fc := Vector3(-18.0, 0, -24.0)
	fc.y = ground_height(fc.x, fc.z)
	for i in 9:
		var a := TAU * i / 9.0
		var sp := fc + Vector3(cos(a), 0, sin(a)) * 1.1
		BuildKit.mesh(_decor, BuildKit.low_poly_sphere(0.28, 6, 4), Vector3(sp.x, ground_height(sp.x, sp.z) + 0.08, sp.z), BuildKit.mat(Color(0.5, 0.48, 0.46)))
	for i in 3:
		var a := TAU * i / 3.0 + 0.4
		var lp := fc + Vector3(cos(a), 0, sin(a)) * 3.0
		var lg := BuildKit.box(_decor, Vector3(lp.x, ground_height(lp.x, lp.z) + 0.22, lp.z), Vector3(2.0, 0.42, 0.42), Color(0.55, 0.42, 0.3), Vector3(0, a + PI * 0.5, 0))
		lg.name = "Seat%d" % i
	var radio := Assets.model("vintage_radio_transceiver")
	radio.position = fc + Vector3(2.0, 0.45, -1.7)
	radio.position.y = ground_height(radio.position.x, radio.position.z) + 0.42
	_decor.add_child(radio)
	var chest := Assets.model("treasure_chest")
	chest.position = Vector3(PIER_X + 3.2, ground_height(PIER_X + 3.2, -24.0), -24.0)
	chest.rotation.y = -0.4
	_decor.add_child(chest)


func _parasol(base: Vector3, col: Color) -> void:
	var n := Node3D.new()
	n.position = base
	_decor.add_child(n)
	BuildKit.mesh(n, BuildKit.cylinder(0.035, 0.035, 2.4, 6), Vector3(0, 1.2, 0), BuildKit.smooth(Color(0.9, 0.9, 0.88)))
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 1.5
	cm.height = 0.45
	cm.radial_segments = 12
	cm.rings = 1
	cm.cap_bottom = false
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.85
	BuildKit.mesh(n, cm, Vector3(0, 2.35, 0), m)


func _lounger(base: Vector3, col: Color) -> void:
	var y := ground_height(base.x, base.z)
	var frame := Color(0.92, 0.92, 0.9)
	BuildKit.box(_decor, Vector3(base.x, y + 0.3, base.z), Vector3(0.62, 0.08, 1.4), col, Vector3.ZERO, false)
	BuildKit.box(_decor, Vector3(base.x, y + 0.55, base.z - 0.85), Vector3(0.62, 0.08, 0.7), col, Vector3(0.9, 0, 0), false)
	for c in [Vector3(-0.27, 0, -0.6), Vector3(0.27, 0, -0.6), Vector3(-0.27, 0, 0.6), Vector3(0.27, 0, 0.6)]:
		BuildKit.box(_decor, Vector3(base.x, y + 0.13, base.z) + c, Vector3(0.05, 0.26, 0.05), frame, Vector3.ZERO, false)


func _build_life() -> void:
	var kinds := ["yellow", "reef", "sardine", "reef", "yellow"]
	for i in kinds.size():
		var school := FishSchool.new()
		school.kind = kinds[i]
		school.count = 60 if kinds[i] == "sardine" else _rng.randi_range(12, 22)
		school.seed_value = seed_value * 3 + i
		var p := Vector2(_rng.randf_range(-28.0, 28.0), _rng.randf_range(12.0, 55.0))
		var h := ground_height(p.x, p.y)
		school.position = Vector3(p.x, minf(h + _rng.randf_range(2.0, 4.0), -1.5), p.y)
		school.radius = _rng.randf_range(3.0, 6.0)
		school.speed = _rng.randf_range(0.25, 0.45)
		_decor.add_child(school)
	for i in 8:
		var p := Vector2(_rng.randf_range(-30.0, 30.0), _rng.randf_range(-12.0, -6.0))
		var crab := Crab.new()
		crab.variant = _rng.randi() % 3
		crab.zone = self
		crab.position = Vector3(p.x, ground_height(p.x, p.y), p.y)
		crab.rotation.y = _rng.randf() * TAU
		_decor.add_child(crab)


# ---------------------------------------------------------------- per frame

func _process(delta: float) -> void:
	_t += delta
	for i in _flags.size():
		_flags[i].rotation.y = sin(_t * 1.7 + i) * 0.35
	if bell:
		_bell_swing = maxf(0.0, _bell_swing - delta * 0.6)
		(bell as LobbyBell).swing(sin(_t * 9.0) * 0.5 * _bell_swing)
	var dive := get_parent() as Dive
	if dive == null:
		return
	if dive.atmosphere:
		dive.atmosphere.time_of_day = 0.43  # always a sunny late morning
	var d := dive.local_diver
	if d == null or d.dead:
		return
	# Nobody drowns, freezes or gets the bends in the lobby.
	d.oxygen = 100.0
	d.health = 100.0
	d.warmth = 100.0
	d.strain = 0.0
	d.battery = 100.0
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
	var out: Array[String] = [Loc.t("lobby_hint")]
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
