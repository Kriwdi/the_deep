class_name Zone
extends Node3D
## One zone of the dive (GDD section 4). Zone 1 – "Sunlit Shallows", map
## "Coral Canyon" – is built here; Zone 2 – "Twilight Wrecks", map "Cargo
## Graveyard" – shares the terrain, caves, safe room and scattering code and
## gets its own set pieces from TwilightWrecks.
## The whole map comes from the seed (see ZoneLayout for the shape): a
## network of flooded gorges and basins walled in by cliffs, a deep drop and
## real cave tunnels down to a final basin with the safe room. Set pieces are
## hand-designed modules; their placement, decoration, hazards, loot and the
## hiding places of the power cells come from the seed, so a seed always
## reproduces the same dive.

signal exit_reached(diver: Node)

const SEA_LEVEL := 0.0
const STEP := 1.25
const CHUNK := 40  # terrain cells per chunk side
const LAST_ZONE := 5  # the Lost City: the dive ends there
const CELLS_NEEDED := 3
const CELL_SPARES := 2  # extra cells hidden in the zone, so the team need not find every one
const DENSITY := 1.3  # scatter counts scale with the stretched layouts (ZoneLayout.STRETCH)
const BAND := 30.0  # detailed terrain continues this far past the map edge
const WALL := 26.0  # invisible walls this far past the edge
const FAR := 340.0  # distant hills reach this far past the edge

var seed_value := 0
var zone_index := 1
var biome := "reef"  # which world this stage is (Biome); set before _ready
## The builder of an alternative world (KelpForest, FrozenTrench, EmberRift,
## CalderaHeart): set pieces, decor, look, hazards. Null for the first five.
var world: RefCounted
var jelly_mult := 1.0   # worlds scale the shared hazards
var urchin_mult := 1.0
var moray_mult := 1.0
# Per-zone look and feel (set in _ready from zone_index).
var tint_depth := 62.0  # terrain colour reaches its deepest tone here
var strain_free_depth := 0.0  # pressure strain counts from this depth on
var light_offset := 0.0  # the underwater light fades as if this much shallower
var ambient_light := -1.0  # fixed light level without a day cycle (-1 = use the day)
var ambient_tint := Color(0, 0, 0, 0)  # colour of the deep ambient light (alpha 0 = the usual blue)
var water_shallow := Color(0.12, 0.62, 0.72)
var water_deep := Color(0.01, 0.04, 0.12)
var silt: SiltCloud  # Zone 3: silt kicked up near the floor
var fog_scale := 1.0  # underwater fog density multiplier (still cave water is clearer)
var cold_spots: Array[Dictionary] = []  # {c: Vector3, r: float, temp: float}
var boat_node: Node3D  # Zone 1's dive boat
var shore: Shore  # Zone 1's land above the sea
var blocked: Array[Vector3] = []  # (x, z, radius): set-piece footprints kept clear of scattered props
var day_factor := 1.0  # set by Atmosphere; affects water temperature
var use_day_cycle := true  # GDD: only Zone 1 has a day cycle
var indoor := false  # the lobby hall: lamps instead of the sun and the sky
var spawn_point := Vector3.ZERO
var spawn_yaw := 0.0  # which way divers face on arrival
var safe_room: AirPocket
var revive_station: ReviveStation
var exit_hatch: ExitHatch
var arrival_beacon: ArrivalBeacon  # deeper zones: clears the arrival silt
var roofs: Array[RockRoof] = []
var supply_crate: LootCrate  # the team's start pack (filled by the host)
var veil: DepthVeil  # the silted-over way down to the next zone
var layout := ZoneLayout.new()
var caves: Caves

var pockets: Array[AirPocket] = []
var currents: Array[WaterCurrent] = []
var cell_spots: Array[Vector3] = []  # where the power cells were hidden
var detail_spots: Array[Vector3] = []  # ZoneDetail's small scenes (for screenshots)

var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _pickup_count := 0
var _crate_count := 0
var _cell_candidates: Array[Vector3] = []
var _decor: Node3D
var _far_noise := FastNoiseLite.new()


## Staged build (launching from the lobby): the zone is built a step per
## frame so the loading screen stays alive; `built` fires at the end and
## `build_progress` / `build_stage` tell the screen how far it is. Without
## `staged` it is built at once inside _ready, as before.
signal built
var staged := false
var is_built := false
var build_progress := 0.0
var build_stage := ""


func _ready() -> void:
	if staged:
		process_mode = Node.PROCESS_MODE_DISABLED
	_build_all()


func _step(key: String, p: float) -> void:
	build_progress = p
	build_stage = key
	if staged:
		await get_tree().process_frame


func _build_all() -> void:
	_rng.seed = seed_value
	_noise.seed = seed_value
	_noise.frequency = 0.05
	if zone_index == 2:
		use_day_cycle = false
		tint_depth = 130.0
		strain_free_depth = 60.0
		light_offset = 40.0
		ambient_light = 0.55
		water_shallow = Color(0.07, 0.36, 0.52)
		water_deep = Color(0.01, 0.025, 0.08)
	elif zone_index == 3:
		use_day_cycle = false
		tint_depth = 200.0
		strain_free_depth = 126.0
		light_offset = 110.0
		ambient_light = 0.5
		water_shallow = Color(0.1, 0.4, 0.42)
		water_deep = Color(0.02, 0.06, 0.075)
		fog_scale = 0.55
	elif zone_index == 4:
		use_day_cycle = false
		tint_depth = 260.0
		strain_free_depth = 160.0  # GDD: pressure strain is a Zone 4 hazard
		light_offset = 165.0
		ambient_light = 0.45
		water_shallow = Color(0.06, 0.2, 0.36)
		water_deep = Color(0.015, 0.04, 0.08)
		fog_scale = 0.55
	elif zone_index == 5:
		use_day_cycle = false
		tint_depth = 330.0
		strain_free_depth = 160.0
		light_offset = 250.0
		ambient_light = 0.75
		water_shallow = Color(0.08, 0.3, 0.34)
		water_deep = Color(0.015, 0.05, 0.07)
		fog_scale = 0.5
	world = _make_world()
	if world:
		world.look()
	Zone.terrain_world = biome
	layout.generate(seed_value, zone_index, biome)
	caves = Caves.new(seed_value)
	for t in layout.tunnels:
		caves.add_tube(t.pts, t.r)
	caves.add_blob(layout.bell.c, layout.bell.r)
	_decor = Node3D.new()
	_decor.name = "Decor"
	add_child(_decor)

	_far_noise.seed = seed_value + 7
	_far_noise.frequency = 0.004
	_far_noise.fractal_octaves = 4
	await _step("terrain", 0.05)
	_build_terrain()
	await _step("caves", 0.3)
	if not closed_cave():
		_build_roofs()  # a closed cave's roof is lifted over its air pockets: built after them
	_build_backdrop()
	_build_caves()
	_build_sea_surface()
	await _step("set_pieces", 0.42)
	if world:
		world.build_set_pieces()
	elif zone_index == 2:
		var tw := TwilightWrecks.new(self)
		tw.build_set_pieces()
	elif zone_index == 3:
		CavernDepths.new(self).build_set_pieces()
	elif zone_index == 4:
		MidnightAbyss.new(self).build_set_pieces()
	elif zone_index == 5:
		LostCity.new(self).build_set_pieces()
	else:
		_build_spawn_area()
		_build_air_pocket()
		_build_wreck()
		_build_diving_bell()
		_build_ruins()
		_build_coral_garden()
		_build_kelp_hollow()
	await _step("tunnels", 0.55)
	_build_sinkhole()
	_build_tunnels()
	_build_air_bell()
	_build_safe_room()
	if closed_cave():
		_build_roofs()
	if biome == "mine":
		silt = SiltCloud.new()
		silt.name = "Silt"
		add_child(silt)
	_build_currents()
	await _step("decor", 0.65)
	if world:
		world.scatter_decor()
	elif zone_index == 2:
		TwilightWrecks.new(self).scatter_decor()
	elif zone_index == 3:
		CavernDepths.new(self).scatter_decor()
	elif zone_index == 4:
		MidnightAbyss.new(self).scatter_decor()
	elif zone_index == 5:
		LostCity.new(self).scatter_decor()
	else:
		_scatter_decor()
	await _step("detail", 0.75)
	ZoneDetail.new(self).build()
	await _step("life", 0.84)
	_add_wildlife()
	_build_side_camps()
	await _step("loot", 0.9)
	_scatter_hazards()
	_place_power_cells()
	_scatter_loot()
	_build_guide_lights()
	_build_signs()
	_refresh_signs()
	_build_arrival_beacon()
	_place_loot_bags()
	_build_air_stations()
	if zone_index == 1:
		await _step("shore", 0.95)
		shore = Shore.new(self)
		shore.build()
	Loc.language_changed.connect(_refresh_signs)
	ZoneCulling.apply(self)
	build_progress = 1.0
	is_built = true
	if staged:
		process_mode = Node.PROCESS_MODE_INHERIT
	built.emit()


func _make_world() -> RefCounted:
	match biome:
		"kelp":
			return KelpForest.new(self)
		"ice":
			return FrozenTrench.new(self)
		"lumen":
			return LanternGardens.new(self)
		"rift":
			return EmberRift.new(self)
		"caldera":
			return CalderaHeart.new(self)
		"lake":
			return DeadLake.new(self)
		"temple":
			return DrownedTemple.new(self)
	return null


## The mine and the temple are closed caves: the roof follows the floor at
## the layout's headroom.
func closed_cave() -> bool:
	return biome == "mine" or biome == "temple"


## Deep water has no surface: Zone 2 lies under a rock overhang, and Zone
## 1's Deep Cenote is a cavern only the tunnels lead into (no swimming up
## and walking over the land to the end).
func _build_roofs() -> void:
	var rf := RockRoof.new()
	rf.name = "Roof"
	rf.zone = self
	if world and world.has_method("roof"):
		world.roof(rf)
	elif zone_index == 3:
		# A closed cave: the roof follows the floor, low over the passages
		# and high over the caverns.
		rf.area = Rect2(ZoneLayout.X_MIN - BAND, ZoneLayout.Z_MIN - BAND,
				ZoneLayout.X_MAX - ZoneLayout.X_MIN + BAND * 2.0, ZoneLayout.Z_MAX - ZoneLayout.Z_MIN + BAND * 2.0)
		rf.follow = true
		rf.relief = 2.0
		rf.tip_chance = 0.12
		for pk in pockets:
			rf.lifts.append(Vector4(pk.global_position.x, pk.global_position.z,
					maxf(pk.half_size.x, pk.half_size.z) + 4.0, pk.global_position.y + pk.height + 2.5))
	elif zone_index == 2 or zone_index >= 4:
		# Zone 4: the trench lies far below an overhang of the wall; Zone 5:
		# the city lies under a dome of rock.
		rf.area = Rect2(ZoneLayout.X_MIN - BAND, ZoneLayout.Z_MIN - BAND,
				ZoneLayout.X_MAX - ZoneLayout.X_MIN + BAND * 2.0, ZoneLayout.Z_MAX - ZoneLayout.Z_MIN + BAND * 2.0)
		rf.base_y = -34.0 if zone_index == 2 else -150.0 if zone_index == 4 else -218.0
		rf.relief = 6.0 if zone_index == 2 else 10.0 if zone_index == 4 else 12.0
	else:
		var b := layout.basin("cenote")
		var rad: float = float(b.r) + float(b.wall) + 14.0
		rf.disc = Vector3(b.c.x, b.c.y, rad)
		rf.area = Rect2(b.c.x - rad, b.c.y - rad, rad * 2.0, rad * 2.0)
		rf.base_y = -15.0
		rf.relief = 3.0
	add_child(rf)
	roofs.append(rf)


## The rock roof over this spot, or INF where the water is open to the sky.
func roof_height(x: float, z: float) -> float:
	for rf in roofs:
		if rf.covers(x, z):
			return rf.height(x, z)
	return INF


# ---------------------------------------------------------------- queries

func water_level_at(p: Vector3) -> float:
	var pk := pocket_at(p)
	return pk.water_level if pk else SEA_LEVEL


func pocket_at(p: Vector3) -> AirPocket:
	for pk in pockets:
		if pk.contains(p):
			return pk
	return null


## The strongest current at p (overlapping boxes, e.g. at the bends of a
## tunnel, must not add up).
func current_at(p: Vector3) -> Vector3:
	var f := Vector3.ZERO
	for c in currents:
		if c.contains(p) and c.force.length_squared() > f.length_squared():
			f = c.force
	return f


## Water temperature in °C (GDD 5.4: the deeper, the colder; Zone 1 surface
## temperature follows the time of day).
func water_temperature(depth: float) -> float:
	if world:
		return world.temperature(depth)
	if zone_index == 2:
		return lerpf(10.0, 7.5, clampf((depth - 66.0) / 60.0, 0.0, 1.0))
	if zone_index == 3:
		return lerpf(7.0, 4.5, clampf((depth - 130.0) / 60.0, 0.0, 1.0))
	if zone_index == 4:
		return lerpf(4.0, 2.5, clampf((depth - 200.0) / 60.0, 0.0, 1.0))
	if zone_index == 5:
		return lerpf(3.5, 3.0, clampf((depth - 270.0) / 60.0, 0.0, 1.0))
	var surface := lerpf(17.0, 23.0, day_factor) if use_day_cycle else 16.0
	return lerpf(surface, 8.0, clampf(depth / 60.0, 0.0, 1.0))


## Water temperature at a point: the depth curve plus cold patches.
func water_temperature_at(p: Vector3) -> float:
	var t := water_temperature(maxf(0.0, SEA_LEVEL - p.y))
	for cs in cold_spots:
		var d: float = p.distance_to(cs.c)
		if d < float(cs.r):
			t = lerpf(float(cs.temp), t, smoothstep(float(cs.r) * 0.5, float(cs.r), d))
	return t


## Is p inside a cold patch (for the HUD warning)?
func in_cold_spot(p: Vector3) -> bool:
	for cs in cold_spots:
		if float(cs.temp) < 6.0 and p.distance_to(cs.c) < float(cs.r) * 0.8:
			return true
	return false


func floor_height(x: float, z: float) -> float:
	return layout.floor_height(x, z)


## A point in open water on the main route; 0 = lagoon, 1 = deep cenote.
func route_point(t: float) -> Vector3:
	return layout.route_point(t)


# ---------------------------------------------------------------- terrain

## How far (x, z) lies outside the playable rectangle (0 inside).
static func outside(x: float, z: float) -> float:
	var dx := maxf(ZoneLayout.X_MIN - x, x - ZoneLayout.X_MAX)
	var dz := maxf(ZoneLayout.Z_MIN - z, z - ZoneLayout.Z_MAX)
	return Vector2(maxf(dx, 0.0), maxf(dz, 0.0)).length()


## Ground height everywhere: the level inside the map; outside it the land
## keeps going and climbs into hills and ridges, so the world has no edge.
func ground_height(x: float, z: float) -> float:
	var h := layout.floor_height(x, z)
	var d := outside(x, z)
	if d <= 0.0:
		return h
	var ridge := 1.0 - absf(_far_noise.get_noise_2d(x, z))
	# Just past the edge the land rears up into a steep coastal cliff, too
	# steep to walk, so the invisible walls behind it are never reached;
	# beyond it the hills roll on to the horizon.
	var cliff := smoothstep(6.0, 20.0, d + _far_noise.get_noise_2d(x * 3.1, z * 3.1) * 4.0) * (16.0 + ridge * 12.0)
	var rise := smoothstep(20.0, 240.0, d) * (18.0 + ridge * ridge * 60.0)
	if zone_index >= 4 or biome in ["ice", "lumen"]:
		return h + cliff + rise  # the abyss and the city: their "land" is the rock under the roof
	return maxf(h, 2.0 * smoothstep(0.0, 6.0, d)) + cliff + rise


func _build_terrain() -> void:
	var x0 := ZoneLayout.X_MIN - BAND
	var z0 := ZoneLayout.Z_MAX + BAND
	var nx := int((ZoneLayout.X_MAX + BAND - x0) / STEP) + 1
	var nz := int((z0 - (ZoneLayout.Z_MIN - BAND)) / STEP) + 1
	var hts := PackedFloat32Array()
	hts.resize(nx * nz)
	for iz in nz:
		for ix in nx:
			hts[iz * nx + ix] = ground_height(x0 + ix * STEP, z0 - iz * STEP)
	var root := Node3D.new()
	root.name = "Terrain"
	add_child(root)
	var mat := terrain_material()
	for cz in range(0, nz - 1, CHUNK):
		for cx in range(0, nx - 1, CHUNK):
			var ex := mini(cx + CHUNK, nx - 1)
			var ez := mini(cz + CHUNK, nz - 1)
			var verts := PackedVector3Array()
			var normals := PackedVector3Array()
			var colors := PackedColorArray()
			var inside := PackedByteArray()
			var w := ex - cx + 1
			var low := INF
			for iz in range(cz, ez + 1):
				for ix in range(cx, ex + 1):
					var k := iz * nx + ix
					var p := Vector3(x0 + ix * STEP, hts[k], z0 - iz * STEP)
					var hl := hts[iz * nx + maxi(ix - 1, 0)]
					var hr := hts[iz * nx + mini(ix + 1, nx - 1)]
					var hf := hts[maxi(iz - 1, 0) * nx + ix]
					var hb := hts[mini(iz + 1, nz - 1) * nx + ix]
					verts.append(p)
					normals.append(Vector3(hl - hr, 2.0 * STEP, hb - hf).normalized())
					colors.append(_terrain_tint(p))
					low = minf(low, p.y)
			var check_caves := low < caves.max_y
			var near := PackedByteArray()
			if check_caves:
				for v in verts:
					inside.append(1 if caves.inside(v) else 0)
					near.append(1 if caves.near(v, 2.5) else 0)
			var idx := PackedInt32Array()
			var faces := PackedVector3Array()
			for iz in ez - cz:
				for ix in ex - cx:
					var a := iz * w + ix
					var b := a + 1
					var c := a + w
					var d := c + 1
					if check_caves and (near[a] or near[b] or near[c] or near[d]):
						# Where a cave passes through the terrain, split the quad
						# finely (bilinear, so its edges still match the
						# neighbours) and drop the small pieces inside the cave.
						_refined_quad([a, b, c, d], verts, normals, colors, idx, faces)
						continue
					for tri in [[a, d, b], [a, c, d]]:
						if check_caves and inside[tri[0]] and inside[tri[1]] and inside[tri[2]]:
							continue
						idx.append_array(tri)
						faces.append_array([verts[tri[0]], verts[tri[1]], verts[tri[2]]])
			if idx.is_empty():
				continue
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = verts
			arrays[Mesh.ARRAY_NORMAL] = normals
			arrays[Mesh.ARRAY_COLOR] = colors
			arrays[Mesh.ARRAY_INDEX] = idx
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var body := StaticBody3D.new()
			root.add_child(body)
			var mi := MeshInstance3D.new()
			mi.mesh = am
			mi.material_override = mat
			body.add_child(mi)
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(faces)
			var cs := CollisionShape3D.new()
			cs.shape = shape
			body.add_child(cs)


const REFINE := 5


func _refined_quad(q: Array, verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray,
		idx: PackedInt32Array, faces: PackedVector3Array) -> void:
	var base := verts.size()
	var n1 := REFINE + 1
	var keep := PackedByteArray()
	for j in n1:
		var v := float(j) / REFINE
		for i in n1:
			var u := float(i) / REFINE
			var p: Vector3 = (verts[q[0]].lerp(verts[q[1]], u)).lerp(verts[q[2]].lerp(verts[q[3]], u), v)
			verts.append(p)
			normals.append(((normals[q[0]].lerp(normals[q[1]], u)).lerp(normals[q[2]].lerp(normals[q[3]], u), v)).normalized())
			colors.append((colors[q[0]].lerp(colors[q[1]], u)).lerp(colors[q[2]].lerp(colors[q[3]], u), v))
			keep.append(0 if caves.inside(p) else 1)
	for j in REFINE:
		for i in REFINE:
			var a := j * n1 + i
			var b := a + 1
			var c := a + n1
			var d := c + 1
			for tri in [[a, d, b], [a, c, d]]:
				if keep[tri[0]] or keep[tri[1]] or keep[tri[2]]:
					idx.append_array([base + tri[0], base + tri[1], base + tri[2]])
					faces.append_array([verts[base + tri[0]], verts[base + tri[1]], verts[base + tri[2]]])




## Scanned sand / gravel / rock / moss layers (shared by every zone).
## Which world the terrain material is for; set at the start of a zone
## build so static builders (roof, caves) get the same set.
static var terrain_world := "reef"
static var _terrain_mats := {}

## Every world has its own scanned ground: replacements for the reef's
## layers (sand, gravel, rock walls, moss), the sand brightening and a gain
## that evens the set out against the world's tint.
const TERRAIN_SETS := {
	"kelp": {"gravel": "shell_floor_01", "rock": "aerial_rocks_02", "gain": 1.05},
	"ice": {"sand": "snow_03", "gravel": "marble_cliff_05", "rock": "marble_cliff_05", "moss": "marble_cliff_05",
			"bright": Vector3(1.05, 1.05, 1.08), "gain": 1.0},
	"lumen": {"sand": "moon_dusted_02", "rock": "lichen_rock", "moss": "lichen_rock", "bright": Vector3(1.1, 1.1, 1.1), "gain": 1.3},
	"rift": {"sand": "moon_dusted_02", "gravel": "terrain_red_01", "rock": "dark_rock_02", "moss": "dark_rock_02",
			"bright": Vector3(0.9, 0.88, 0.86), "gain": 1.8},
	"caldera": {"sand": "terrain_red_01", "gravel": "moon_dusted_02", "rock": "dark_rock_02", "moss": "dark_rock_02",
			"bright": Vector3(1.0, 0.95, 0.9), "gain": 1.8},
	"lake": {"sand": "brown_mud_03", "gravel": "brown_mud_03", "rock": "lichen_rock", "moss": "lichen_rock",
			"bright": Vector3(1.1, 1.1, 1.05), "gain": 1.6},
	"temple": {"sand": "sandstone_cracks", "bright": Vector3(1.0, 1.0, 1.0), "gain": 1.0},
	"abyss": {"rock": "dark_rock_02", "moss": "dark_rock_02", "gain": 1.25},
}


static func terrain_material() -> ShaderMaterial:
	if _terrain_mats.has(terrain_world):
		return _terrain_mats[terrain_world]
	var set: Dictionary = TERRAIN_SETS.get(terrain_world, {})
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/terrain.gdshader")
	for layer in [["sand", "coast_sand_01"], ["gravel", "coral_gravel"], ["rock", "rock_face_03"], ["moss", "mossy_rock"], ["land", "aerial_grass_rock"]]:
		var tex: String = set.get(layer[0], layer[1])
		m.set_shader_parameter(layer[0] + "_albedo", Assets.tex(tex, "diffuse"))
		m.set_shader_parameter(layer[0] + "_normal", Assets.tex(tex, "nor_gl"))
		m.set_shader_parameter(layer[0] + "_arm", Assets.tex(tex, "arm"))
	for layer in [["turf", "coast_sand_rocks_02"], ["dirt", "dry_ground_rocks"], ["crag", "rock_boulder_dry"]]:
		m.set_shader_parameter(layer[0] + "_albedo", Assets.tex(layer[1], "diffuse"))
		m.set_shader_parameter(layer[0] + "_normal", Assets.tex(layer[1], "nor_gl"))
	if set.has("bright"):
		m.set_shader_parameter("sand_bright", set.bright)
	m.set_shader_parameter("world_gain", set.get("gain", 1.0))
	_terrain_mats[terrain_world] = m
	return m


## Vertex tint: neutral in the shallows, cooler and darker with depth,
## bleached and a little greener on the dry land.
func _terrain_tint(p: Vector3) -> Color:
	var depth := clampf(-p.y / tint_depth, 0.0, 1.0)
	var c := Color(1.0, 0.98, 0.94).lerp(Color(0.6, 0.68, 0.8), depth)
	if world:
		c = world.tint(p)
	elif zone_index == 2:
		# Grey silt with rust-brown sediment streaks.
		var streak := smoothstep(0.2, 0.7, _noise.get_noise_2d(p.x * 0.15, p.z * 0.15 + 40.0))
		c = Color(0.78, 0.8, 0.84).lerp(Color(0.86, 0.68, 0.55), streak * 0.5)
	elif zone_index == 5:
		# Pale limestone silt with green-grey streaks.
		var streak5 := smoothstep(0.25, 0.7, _noise.get_noise_2d(p.x * 0.1 + 11.0, p.z * 0.1))
		c = Color(0.86, 0.86, 0.8).lerp(Color(0.62, 0.72, 0.66), streak5 * 0.45)
	elif zone_index == 4:
		# Black basalt with sulphur-yellow and rust staining from the vents.
		var stain := smoothstep(0.3, 0.75, _noise.get_noise_2d(p.x * 0.12 + 30.0, p.z * 0.12))
		c = Color(0.48, 0.48, 0.5).lerp(Color(0.85, 0.72, 0.4), stain * 0.45)
	elif zone_index == 3:
		# Dark cave rock with ochre mineral bands and pale calcite.
		var band := smoothstep(0.25, 0.65, _noise.get_noise_3d(p.x * 0.08, p.y * 0.6, p.z * 0.08))
		var calc := smoothstep(0.45, 0.8, _noise.get_noise_2d(p.x * 0.3 + 70.0, p.z * 0.3))
		c = Color(0.62, 0.6, 0.6).lerp(Color(0.8, 0.6, 0.4), band * 0.55).lerp(Color(0.92, 0.92, 0.88), calc * 0.4)
	if p.y > 0.3:
		c = Color(1.1, 1.07, 1.0).lerp(Color(0.92, 1.0, 0.85), clampf(p.y / 15.0, 0.0, 1.0))
	var v := 0.94 + _noise.get_noise_2d(p.x * 0.7 + 90.0, p.z * 0.7) * 0.12
	return Color(c.r * v, c.g * v, c.b * v)


## Drops tube faces that stand clear above the ground: where a tunnel rises
## out of the floor its mouth opens into the water instead of ending in a
## floating pipe.
func _below_ground(faces: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0, faces.size(), 3):
		var above := true
		for k in 3:
			var v := faces[i + k]
			if v.y < ground_height(v.x, v.z) + 1.2:
				above = false
				break
		if not above:
			out.append(faces[i])
			out.append(faces[i + 1])
			out.append(faces[i + 2])
	return out


func _build_caves() -> void:
	var root := Node3D.new()
	root.name = "Caves"
	add_child(root)
	var tint := func(v: Vector3) -> Color: return _terrain_tint(v) * Color(0.85, 0.85, 0.85)
	for ti in caves.tubes.size():
		var tm: Material = terrain_material()
		var ttint := tint
		if zone_index == 2 and ti == 1:
			# Zone 2: the short tunnel is a broken old pipeline.
			tm = SeaLife.textured_mat("rusty_metal_02", "", 0.35, 0.55, 0.9, 0.6, 2.5)
			ttint = func(v: Vector3) -> Color:
				var n := _noise.get_noise_3dv(v * 0.6)
				return Color(0.55, 0.52, 0.5).lerp(Color(0.62, 0.42, 0.3), smoothstep(-0.2, 0.5, n))
		root.add_child(Caves.body_from_faces(_below_ground(caves.tube_faces(ti)), tm, ttint))
	for bi in caves.blobs.size():
		root.add_child(Caves.body_from_faces(caves.blob_faces(bi), terrain_material(), tint))
	# Boulders around the tunnel mouths hide the rims and read as cave portals.
	var rock_meshes := _rock_meshes()
	for t in layout.tunnels:
		var pts: Array = t.pts
		# pts[0] and pts[-1] are the mouth points out in open water; the
		# portal arch stands where the tunnel goes into the ground.
		for end in [[pts[1], pts[2]], [pts[-2], pts[-3]]]:
			var mouth: Vector3 = end[0]
			var inward: Vector3 = (end[1] - end[0]).normalized()
			var side := inward.cross(Vector3.UP).normalized()
			var r: float = t.r * 1.55
			for k in 7:
				var a := PI * (0.15 + 0.7 * k / 6.0)
				var off := side * cos(a) * r * 1.25 + Vector3.UP * sin(a) * r * 1.05
				_rock(rock_meshes, mouth + off - inward * 0.8, _rng.randf_range(2.2, 3.6), true)


## Distant hills all around the map (coarse, no collision), starting under
## the detailed band so no seam shows, plus invisible walls inside the band.
func _build_backdrop() -> void:
	var step := 12.0
	var x0 := ZoneLayout.X_MIN - FAR
	var z0 := ZoneLayout.Z_MAX + FAR
	var nx := int((ZoneLayout.X_MAX + FAR - x0) / step) + 1
	var nz := int((z0 - (ZoneLayout.Z_MIN - FAR)) / step) + 1
	var hts := PackedFloat32Array()
	var dist := PackedFloat32Array()
	hts.resize(nx * nz)
	dist.resize(nx * nz)
	for iz in nz:
		for ix in nx:
			var x := x0 + ix * step
			var z := z0 - iz * step
			var d := outside(x, z)
			dist[iz * nx + ix] = d
			# Tucked under the detailed band where they overlap.
			hts[iz * nx + ix] = ground_height(x, z) - 4.0 * (1.0 - smoothstep(BAND, BAND + 30.0, d))
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for iz in nz:
		for ix in nx:
			var k := iz * nx + ix
			var p := Vector3(x0 + ix * step, hts[k], z0 - iz * step)
			var hl := hts[iz * nx + maxi(ix - 1, 0)]
			var hr := hts[iz * nx + mini(ix + 1, nx - 1)]
			var hf := hts[maxi(iz - 1, 0) * nx + ix]
			var hb := hts[mini(iz + 1, nz - 1) * nx + ix]
			verts.append(p)
			normals.append(Vector3(hl - hr, 2.0 * step, hb - hf).normalized())
			colors.append(_terrain_tint(p))
	var idx := PackedInt32Array()
	for iz in nz - 1:
		for ix in nx - 1:
			var a := iz * nx + ix
			var b := a + 1
			var c := a + nx
			var dd := c + 1
			if maxf(maxf(dist[a], dist[b]), maxf(dist[c], dist[dd])) < BAND - 2.0:
				continue
			idx.append_array([a, dd, b, a, c, dd])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = "Backdrop"
	mi.mesh = am
	mi.material_override = terrain_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var walls := StaticBody3D.new()
	walls.name = "MapWalls"
	add_child(walls)
	for w in [[Vector3.RIGHT, ZoneLayout.X_MIN - WALL], [Vector3.LEFT, -(ZoneLayout.X_MAX + WALL)],
			[Vector3.BACK, ZoneLayout.Z_MIN - WALL], [Vector3.FORWARD, -(ZoneLayout.Z_MAX + WALL)]]:
		var cs := CollisionShape3D.new()
		var sh := WorldBoundaryShape3D.new()
		sh.plane = Plane(w[0], w[1])
		cs.shape = sh
		walls.add_child(cs)


# ---------------------------------------------------------------- sea surface, light

func _build_sea_surface() -> void:
	var pm := PlaneMesh.new()
	var sx := ZoneLayout.X_MAX - ZoneLayout.X_MIN + 120.0
	var sz := ZoneLayout.Z_MAX - ZoneLayout.Z_MIN + 120.0
	pm.size = Vector2(sx, sz)
	pm.subdivide_width = 140
	pm.subdivide_depth = 220
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/sea_surface.gdshader")
	BuildKit.mesh(self, pm, Vector3(0, SEA_LEVEL, (ZoneLayout.Z_MAX + ZoneLayout.Z_MIN) * 0.5), m).name = "SeaSurface"
	if zone_index != 1:
		return
	# Sun shafts hanging from the surface over open water.
	var shaft_mat := ShaderMaterial.new()
	shaft_mat.shader = preload("res://shaders/light_shaft.gdshader")
	var n := 0
	var tries := 0
	while n < 90 and tries < 600:
		tries += 1
		var s: Dictionary = layout.samples[_rng.randi() % layout.samples.size()]
		var p: Vector2 = s.p + Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * float(s.w)
		if not layout.is_open(p.x, p.y):
			continue
		var hgt := minf(SEA_LEVEL - floor_height(p.x, p.y), 40.0)
		if hgt < 3.0:
			continue
		n += 1
		var cm := CylinderMesh.new()
		cm.top_radius = _rng.randf_range(0.6, 1.6)
		cm.bottom_radius = cm.top_radius * 2.2
		cm.height = hgt
		cm.radial_segments = 10
		cm.rings = 1
		cm.cap_top = false
		cm.cap_bottom = false
		var sm := shaft_mat.duplicate() as ShaderMaterial
		sm.set_shader_parameter("phase", _rng.randf() * TAU)
		sm.set_shader_parameter("strength", _rng.randf_range(0.1, 0.22))
		var shaft := BuildKit.mesh(self, cm, Vector3(p.x, SEA_LEVEL - hgt * 0.5, p.y), sm, Vector3(0.18, 0, 0.12))
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ---------------------------------------------------------------- helpers

func _rock_meshes() -> Array:
	var out: Array = []
	for set_name in ["rock_moss_set_01", "rock_moss_set_02", "boulder_01", "namaqualand_boulder_02"]:
		out.append_array(Assets.meshes(set_name))
	return out


static var _hulls := {}


## A scanned rock, bottom-centre at p, sunk a quarter. Rocks big enough to
## matter collide with a simplified convex hull of the scan: round enough
## that a diver always slides off and never snags on a box corner. Small
## stones do not collide at all.
func _rock(meshes: Array, p: Vector3, size: float, collide: bool = true, tint: Color = Color.WHITE) -> Node3D:
	var info: Dictionary = meshes[_rng.randi() % meshes.size()]
	var aabb: AABB = info.aabb
	var mesh: Mesh = info.mesh
	var sc := size / maxf(aabb.size.x, aabb.size.z)
	collide = collide and size >= 1.2
	var rock: Node3D = StaticBody3D.new() if collide else Node3D.new()
	rock.position = p
	rock.rotation = Vector3(_rng.randf_range(-0.15, 0.15), _rng.randf() * TAU, _rng.randf_range(-0.15, 0.15))
	rock.scale = Vector3.ONE * sc
	_decor.add_child(rock)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.visibility_range_end = 140.0 if size > 2.0 else 70.0
	if size < 1.5:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if tint != Color.WHITE:
		var m := mesh.surface_get_material(0)
		if m is BaseMaterial3D:
			var m2 := (m as BaseMaterial3D).duplicate() as BaseMaterial3D
			m2.albedo_color *= tint
			mi.material_override = m2
	var c := aabb.get_center()
	var offset := -Vector3(c.x, aabb.position.y + aabb.size.y * 0.25, c.z)
	mi.position = offset
	rock.add_child(mi)
	if collide:
		var key := mesh.get_instance_id()
		if not _hulls.has(key):
			_hulls[key] = mesh.create_convex_shape(true, true)
		var cs := CollisionShape3D.new()
		cs.shape = _hulls[key]
		cs.position = offset
		rock.add_child(cs)
	return rock


## A random point on the floor of the open network, between the given
## progress values along the dive (0 = lagoon, 1 = cenote), optionally only
## in some areas. Never inside or right in front of a tunnel mouth.
func _random_floor_point(p_min: float, p_max: float, spread: float = 0.85, ids: Array = []) -> Vector3:
	for attempt in 40:
		var s: Dictionary = layout.samples[_rng.randi() % layout.samples.size()]
		if s.prog < p_min or s.prog > p_max:
			continue
		if not ids.is_empty() and not s.id in ids:
			continue
		var a := _rng.randf() * TAU
		var p: Vector2 = s.p + Vector2(cos(a), sin(a)) * float(s.w) * spread * sqrt(_rng.randf())
		if layout.field(p.x, p.y).x < 0.55:
			continue
		var q := Vector3(p.x, floor_height(p.x, p.y), p.y)
		if caves.tube_clearance(q) < 3.0:
			continue
		if is_blocked(q.x, q.z):
			continue
		return q
	var s0: Dictionary = layout.samples[0]
	return Vector3(s0.p.x, floor_height(s0.p.x, s0.p.y), s0.p.y)


## True near the centre line of the main route (both routes, the way to the
## sinkhole and across the wreck basin), where big obstacles do not belong.
func _on_main_line(p: Vector3) -> bool:
	var wb: Vector2 = layout.basin("wreck_basin").c
	if Vector2(p.x, p.z).distance_to(wb) < 14.0:
		return true
	for s in layout.samples:
		if s.id in ["kelp", "terraces", "to_sink"] and Vector2(p.x, p.z).distance_to(s.p) < float(s.w) * 0.4:
			return true
	return false


func is_blocked(x: float, z: float) -> bool:
	for b in blocked:
		if Vector2(x, z).distance_to(Vector2(b.x, b.y)) < b.z:
			return true
	return false


func _floor(p: Vector3) -> Vector3:
	return Vector3(p.x, floor_height(p.x, p.z), p.z)


## Walks from an open spot towards a wall and returns {pos, out} where the
## wall at height y begins (out = direction back into open water).
func _wall_spot(from: Vector3, dir: Vector3, y: float) -> Dictionary:
	var q := from
	for i in 60:
		var n := q + dir * 0.75
		if floor_height(n.x, n.z) > y + 0.4:
			return {"pos": Vector3(q.x, y, q.z), "out": -dir}
		q = n
	return {}


# ---------------------------------------------------------------- set pieces

func _build_spawn_area() -> void:
	var lag := layout.basin("lagoon")
	var c: Vector2 = lag.c
	spawn_point = Vector3(c.x + 3.0, SEA_LEVEL - 0.4, c.y + 6.0)
	# Dive boat the team jumps from (placeholder for the submarine lobby).
	var boat := Vessels.dive_boat()
	boat.position = Vector3(c.x - 3.5, SEA_LEVEL + 0.1, c.y + 8.0)
	boat.rotation.y = 0.15
	add_child(boat)
	boat_node = boat
	add_supply_crate(boat.to_global(Vector3(0.45, 0.76, 2.5)), boat.rotation.y + PI * 0.5)
	# Buoy marking the dive start.
	var buoy := Node3D.new()
	buoy.position = Vector3(c.x + 6.0, SEA_LEVEL, c.y + 2.0)
	add_child(buoy)
	var buoy_model := Assets.model("ocean_buoy")
	buoy_model.scale = Vector3.ONE * 1.3
	buoy_model.position = Vector3(0, -0.15, 0)
	buoy.add_child(buoy_model)
	var rope_len := SEA_LEVEL - floor_height(buoy.position.x, buoy.position.z)
	BuildKit.mesh(buoy, BuildKit.cylinder(0.03, 0.03, rope_len, 4), Vector3(0, -rope_len * 0.5, 0), BuildKit.mat(Color(0.9, 0.85, 0.6)))
	_add_pickup(_floor(Vector3(c.x + 1.0, 0, c.y - 6.0)) + Vector3(0, 0.6, 0), "flare")
	# Gulls overhead, a dolphin pod and two channel markers by the start.
	var life := SurfaceLife.new()
	life.name = "SurfaceLife"
	life.position = Vector3(c.x, SEA_LEVEL, c.y)
	life.span = 18.0
	add_child(life)
	life.setup(_rng, [{"pos": Vector3(-5.0, 0, -16.0)}, {"pos": Vector3(11.0, 0, -16.0)}])


## Builds a closed chamber whose interior keeps air above `water_off` metres.
## The entrance (in the +Z wall, local) is fully under water, as in a real
## air pocket. Returns the AirPocket that describes the interior.
func _chamber(pos2: Vector2, size: Vector3, yaw: float, water_off: float,
		gap_w: float, col: Color, ledge_col: Color, ledge_depth: float, spring: float = -1.0) -> AirPocket:
	var base := -INF
	for ix in range(-2, 3):
		for iz in range(-2, 3):
			var o := Vector3(ix * size.x * 0.25, 0.0, iz * size.z * 0.25).rotated(Vector3.UP, yaw)
			base = maxf(base, floor_height(pos2.x + o.x, pos2.y + o.z))
	var pk := AirPocket.new()
	pk.position = Vector3(pos2.x, base, pos2.y)
	pk.rotation.y = yaw
	pk.half_size = Vector3(size.x * 0.5, 0.0, size.z * 0.5)
	pk.height = size.y
	pk.water_level = base + water_off
	add_child(pk)
	pockets.append(pk)

	var t := 1.2
	var bottom := -7.0
	var h := size.y - bottom
	var mid := bottom + h * 0.5
	BuildKit.box(pk, Vector3(0, mid, -size.z * 0.5 - t * 0.5), Vector3(size.x + 2 * t, h, t), col)
	BuildKit.box(pk, Vector3(-size.x * 0.5 - t * 0.5, mid, 0), Vector3(t, h, size.z), col)
	BuildKit.box(pk, Vector3(size.x * 0.5 + t * 0.5, mid, 0), Vector3(t, h, size.z), col)
	BuildKit.box(pk, Vector3(0, size.y + t * 0.5, 0), Vector3(size.x + 2 * t, t, size.z + 2 * t), col)
	var gap_top := water_off - 1.2
	var side := (size.x + 2 * t - gap_w) * 0.5
	var fz := size.z * 0.5 + t * 0.5
	BuildKit.box(pk, Vector3(-(gap_w + side) * 0.5, mid, fz), Vector3(side, h, t), col)
	BuildKit.box(pk, Vector3((gap_w + side) * 0.5, mid, fz), Vector3(side, h, t), col)
	BuildKit.box(pk, Vector3(0, (gap_top + size.y) * 0.5, fz), Vector3(gap_w, size.y - gap_top, t), col)
	# Scanned rock texture on the shell (the safe room re-skins its own).
	var rock_surface := Assets.surface("rock_face_03", 5.0, col.lightened(0.4))
	for n in pk.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).material_override = rock_surface
	_encrust(pk, size, t, bottom, gap_w, gap_top)
	# Dry ledge at the back, its top just above the water line.
	var ledge_top := water_off + 0.2
	var ledge := BuildKit.box(pk, Vector3(0, (bottom + ledge_top) * 0.5, -size.z * 0.5 + ledge_depth * 0.5),
			Vector3(size.x, ledge_top - bottom, ledge_depth), ledge_col)
	for n in ledge.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).material_override = Assets.surface("rock_face_03", 3.0, ledge_col.lightened(0.3))
	# Inside, a rounded shell (a vaulted room, never a box): straight walls
	# to the spring line, an arch over, bulkheads at the ends, the way in
	# left open under the water.
	if spring < 0.0:
		spring = minf(water_off + 2.4, size.y * 0.55)
	var inset := 0.08
	Habitat.build(pk, size.x * 0.5 - inset, -size.z * 0.5 + inset, size.z * 0.5 - inset, bottom, spring, size.y - inset,
			Assets.surface("rock_face_03", 4.0, col.lightened(0.45)), Rect2(-gap_w * 0.5, bottom, gap_w, gap_top - bottom),
			col.darkened(0.2), 3.0, ledge_top)
	# Water surface inside the chamber.
	var wm := PlaneMesh.new()
	wm.size = Vector2(size.x, size.z)
	BuildKit.mesh(pk, wm, Vector3(0, water_off, 0), _pool_mat())
	return pk


## Covers a chamber's outside with big scanned rocks, so from the water it
## reads as a rock mound with a dark opening, not a box. The opening and a
## margin around it stay clear.
func _encrust(pk: Node3D, size: Vector3, t: float, bottom: float, gap_w: float, gap_top: float) -> void:
	var meshes := _rock_meshes()
	var h := size.y - bottom
	var mid := bottom + h * 0.5
	# [centre, outward normal, u axis * half extent, v axis * half extent]
	var faces := [
		[Vector3(0, mid, -size.z * 0.5 - t), Vector3.BACK * -1.0, Vector3(size.x * 0.5 + t, 0, 0), Vector3(0, h * 0.5, 0)],
		[Vector3(-size.x * 0.5 - t, mid, 0), Vector3.LEFT, Vector3(0, 0, size.z * 0.5 + t), Vector3(0, h * 0.5, 0)],
		[Vector3(size.x * 0.5 + t, mid, 0), Vector3.RIGHT, Vector3(0, 0, size.z * 0.5 + t), Vector3(0, h * 0.5, 0)],
		[Vector3(0, size.y + t, 0), Vector3.UP, Vector3(size.x * 0.5 + t, 0, 0), Vector3(0, 0, size.z * 0.5 + t)],
		[Vector3(0, mid, size.z * 0.5 + t), Vector3.BACK, Vector3(size.x * 0.5 + t, 0, 0), Vector3(0, h * 0.5, 0)],
	]
	for fi in faces.size():
		var f: Array = faces[fi]
		var u: Vector3 = f[2]
		var v: Vector3 = f[3]
		var nu := maxi(1, int(ceil(u.length() * 2.0 / 3.6)))
		var nv := maxi(1, int(ceil(v.length() * 2.0 / 3.6)))
		for iu in nu + 1:
			for iv in nv + 1:
				var lu := lerpf(-1.0, 1.0, float(iu) / nu) + _rng.randf_range(-0.12, 0.12)
				var lv := lerpf(-1.0, 1.0, float(iv) / nv) + _rng.randf_range(-0.12, 0.12)
				# Pushed out by about half its size so it never pokes inside.
				var size_r := _rng.randf_range(2.8, 4.0)
				var lp: Vector3 = f[0] + u * lu + v * lv + (f[1] as Vector3) * size_r * 0.42
				if fi == 4 and absf(lp.x) < gap_w * 0.5 + 2.2 and lp.y < gap_top + 2.0:
					continue  # keep the way in open
				var p: Vector3 = pk.to_global(lp)
				if p.y + size_r * 0.5 < floor_height(p.x, p.z) - 0.5:
					continue  # buried anyway
				_rock(meshes, p - Vector3(0, size_r * 0.35, 0), size_r, false, Color(0.85, 0.85, 0.82))


func _pool_mat() -> StandardMaterial3D:
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.2, 0.55, 0.7, 0.6)
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	wmat.roughness = 0.1
	return wmat


func _glow_marker(p: Vector3, col: Color) -> void:
	BuildKit.mesh(self, BuildKit.low_poly_sphere(0.3, 6, 3), p, BuildKit.mat(col, 3.0))


## The end of each side gully (ZoneLayout._side_branches): a lost diver's
## camp around the reward crate: a beacon on a stake, a guide line back to
## the route, scattered gear and a few fish. Small props have no collision.
func _build_side_camps() -> void:
	var gear := ["metal_tool_chest", "old_military_crate", "small_lpg_tank", "signal_flashlight", "barrel_03"]
	for b in layout.basins:
		if not str(b.id).begins_with("side_"):
			continue
		var c: Vector2 = b.c
		var base := _floor(Vector3(c.x, 0, c.y))
		blocked.append(Vector3(c.x, c.y, 5.0))
		_cell_candidates.append(_floor(Vector3(c.x - 1.5, 0, c.y - 1.0)) + Vector3(0, 0.9, 0))
		var col := Color(1.0, 0.75, 0.3) if zone_index <= 2 else Color(0.35, 1.0, 0.75)
		# Beacon stake with a slow-blinking lamp.
		var stake := base + Vector3(2.5, 0, 1.5)
		stake.y = floor_height(stake.x, stake.z)
		BuildKit.mesh(_decor, BuildKit.cylinder(0.05, 0.07, 2.2, 6), stake + Vector3(0, 1.1, 0), BuildKit.smooth(Color(0.55, 0.5, 0.42)))
		_glow_marker(stake + Vector3(0, 2.3, 0), col)
		var lamp := OmniLight3D.new()
		lamp.light_color = col
		lamp.light_energy = 1.6
		lamp.omni_range = 11.0
		lamp.position = stake + Vector3(0, 2.4, 0)
		lamp.shadow_enabled = false
		_decor.add_child(lamp)
		# A guide line along the gully floor, back towards the route.
		var sp: Array = layout.path("side_path_" + str(b.id).substr(5)).get("pts", [])
		if sp.size() >= 2:
			var prev := stake + Vector3(0, 1.6, 0)
			for i in range(sp.size() - 1, -1, -1):
				var v: Vector4 = sp[i]
				var q := _floor(Vector3(v.x, 0, v.y)) + Vector3(0, 0.25, 0)
				var seg := q - prev
				var l := seg.length()
				if l > 0.5:
					var line := BuildKit.mesh(_decor, BuildKit.cylinder(0.015, 0.015, l, 4), (q + prev) * 0.5, BuildKit.mat(Color(0.95, 0.9, 0.7)))
					line.look_at(q, Vector3.UP if absf(seg.normalized().y) < 0.95 else Vector3.FORWARD)
					line.rotate_object_local(Vector3.RIGHT, PI * 0.5)
					line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				prev = q
		for i in 4:
			var a := _rng.randf() * TAU
			var gp := base + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(2.5, 5.0)
			gp.y = floor_height(gp.x, gp.z)
			var m := Assets.model(gear[_rng.randi() % gear.size()], Color(0.75, 0.78, 0.8))
			m.position = gp
			m.rotation = Vector3(_rng.randf_range(-0.25, 0.25), _rng.randf() * TAU, _rng.randf_range(-0.3, 0.3))
			_decor.add_child(m)
		var school := FishSchool.new()
		school.kind = "sardine" if zone_index <= 2 else "reef"
		school.count = 26
		school.seed_value = seed_value + int(c.x * 13.0)
		school.position = base + Vector3(0, 4.0, 0)
		school.radius = 4.0
		_decor.add_child(school)


## The air pocket on the Reef Terraces, set into the gorge wall.
func _build_air_pocket() -> void:
	var path := layout.path("terraces")
	var v: Vector4 = path.pts[4]
	var c := Vector3(v.x, 0, v.y)
	var nxt: Vector4 = path.pts[5]
	var along := Vector3(nxt.x - v.x, 0, nxt.y - v.y).normalized()
	var out := along.cross(Vector3.UP) * (1.0 if _rng.randf() < 0.5 else -1.0)
	# Stand it on the gorge floor beside the route, as far towards the wall
	# as the ground stays level enough under its footprint.
	var centre := c
	var off: float = v.w - 2.0
	while off > 8.5:
		centre = c + out * off
		var lo := INF
		var hi := -INF
		for ix in range(-2, 3):
			for iz in range(-2, 3):
				var fh := floor_height(centre.x + ix * 4.0, centre.z + iz * 4.0)
				lo = minf(lo, fh)
				hi = maxf(hi, fh)
		if hi - lo < 6.5 and hi < -14.0 - strain_free_depth:
			break
		off -= 1.0
	var yaw := atan2(-out.x, -out.z)
	var shell := Color(0.45, 0.42, 0.42) if zone_index == 1 else Color(0.4, 0.4, 0.44)
	var pk := _chamber(Vector2(centre.x, centre.z), Vector3(11, 10, 11), yaw, 5.0, 4.0,
			shell, Color(0.55, 0.5, 0.45), 4.5)
	pk.name = "AirPocket"
	pk.refill_rate = 6.0
	var ledge_y := 5.2
	for i in 5:
		var lp := Vector3(_rng.randf_range(-4, 4), ledge_y, _rng.randf_range(-5.0, -2.0))
		BuildKit.mesh(pk, BuildKit.cylinder(0.05, 0.08, 0.4, 5), lp + Vector3(0, 0.2, 0), BuildKit.mat(Color(0.8, 0.9, 0.8)))
		BuildKit.mesh(pk, BuildKit.low_poly_sphere(0.25, 6, 3), lp + Vector3(0, 0.45, 0), BuildKit.mat(Color(0.3, 1.0, 0.85), 2.5))
	var light := OmniLight3D.new()
	light.light_color = Color(0.5, 1.0, 0.9)
	light.light_energy = 1.4
	light.omni_range = 12.0
	light.position = Vector3(0, ledge_y + 2.0, -4.0)
	pk.add_child(light)
	_add_pickup(pk.to_global(Vector3(-2.5, ledge_y + 0.5, -4)), "coin")
	_add_pickup(pk.to_global(Vector3(2.5, ledge_y + 0.5, -4)), "oxygen")
	var mark := pk.to_global(Vector3(0, 0, 8.5))
	_glow_marker(_floor(mark) + Vector3(0, 1.2, 0), Color(0.3, 1.0, 0.85))


func _build_wreck() -> void:
	var b := layout.basin("wreck_basin")
	var c: Vector2 = b.c
	var off := Vector2(_rng.randf_range(-12, 12), _rng.randf_range(-8, 8))
	var x := c.x + off.x
	var z := c.y + off.y
	var wreck := Node3D.new()
	wreck.name = "HarborWreck"
	var yaw := _rng.randf_range(-0.6, 0.6) + (PI if _rng.randf() < 0.5 else 0.0)
	wreck.position = Vector3(x, floor_height(x, z) - 1.2, z)
	# Heeled over onto its side on the basin floor.
	wreck.rotation = Vector3(0, PI * 0.5 + yaw, 0)
	add_child(wreck)
	var hulk := Node3D.new()
	hulk.rotation = Vector3(deg_to_rad(38), 0, deg_to_rad(3))
	hulk.scale = Vector3.ONE * 0.62
	wreck.add_child(hulk)
	var ship := Assets.model("dutch_ship_large_01", Color(0.5, 0.56, 0.5))
	ship.position = Vector3(-3.3, 0, 0)  # model origin is off-centre
	hulk.add_child(ship)
	for mi in ship.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).ends_with("sails"):
			mi.visible = false
		elif String(mi.name).ends_with("hull"):
			var body := StaticBody3D.new()
			mi.add_child(body)
			var cs := CollisionShape3D.new()
			cs.shape = (mi as MeshInstance3D).mesh.create_trimesh_shape()
			body.add_child(cs)
	# Cargo spilled around the hull: crates, barrels, cannons.
	var debris := [["wooden_crate_01", 1.6], ["wooden_crate_01", 1.6], ["Barrel_01", 1.3], ["barrel_03", 1.3],
			["barrel_03", 1.3], ["cannon_01", 1.0], ["cannon_01", 1.0], ["old_military_crate", 1.0], ["treasure_chest", 1.0]]
	var spots: Array[Vector3] = []
	for k in debris.size():
		var side := 1.0 if k % 2 == 0 else -1.0
		var o := Vector3(_rng.randf_range(-9.0, 9.0), 0, side * _rng.randf_range(4.5, 9.0))
		var q := _floor(wreck.position + o.rotated(Vector3.UP, wreck.rotation.y)) - Vector3(0, 0.05, 0)
		var prop := Assets.model(debris[k][0], Color(0.62, 0.66, 0.6))
		prop.position = q
		prop.rotation = Vector3(_rng.randf_range(-0.25, 0.25), _rng.randf() * TAU, _rng.randf_range(-0.25, 0.25))
		prop.scale = Vector3.ONE * float(debris[k][1])
		add_child(prop)
		spots.append(q)
	var loot := ["relic", "medkit", "battery", "coin"]
	for k in loot.size():
		_add_pickup(spots[(k * 2 + 1) % spots.size()] + Vector3(0, 0.9, 0), loot[k])
	_cell_candidates.append(spots[8] + Vector3(0, 1.4, 0))
	for i in 2:
		var school := FishSchool.new()
		school.kind = ["yellow", "sardine"][i]
		school.count = [18, 60][i]
		school.seed_value = seed_value + i
		school.position = wreck.position + Vector3(0, 6.0 + i * 3.0, 0)
		school.radius = 5.0 + i * 3.0
		_decor.add_child(school)
	var lurker := Wanderer.new()
	lurker.kind = "grouper"
	lurker.span = Vector3(5, 0.6, 3)
	lurker.period = 45.0
	lurker.phase = _rng.randf() * TAU
	lurker.position = wreck.position + Vector3(0, 2.5, 0)
	_decor.add_child(lurker)


## An old diving bell resting on its frame in the Wreck Basin. Air is
## trapped inside it: swim in from below to breathe (slow refill).
func _build_diving_bell(ang: float = -1.0) -> void:
	var b := layout.basin("wreck_basin")
	var c: Vector2 = b.c
	if ang < 0.0:
		ang = _rng.randf() * TAU
	var p := _floor(Vector3(c.x + cos(ang) * b.r * 0.55, 0, c.y + sin(ang) * b.r * 0.55))
	var rim := p.y + 2.3
	var root := Node3D.new()
	root.name = "DivingBell"
	root.position = Vector3(p.x, rim, p.z)
	add_child(root)
	var bronze := Assets.surface("metal_plate", 1.0, Color(0.5, 0.68, 0.56))
	bronze.metallic = 0.7
	var shell := CylinderMesh.new()
	shell.top_radius = 1.45
	shell.bottom_radius = 1.9
	shell.height = 3.0
	shell.radial_segments = 28
	shell.cap_bottom = false
	var mi := BuildKit.mesh(root, shell, Vector3(0, 1.5, 0), bronze)
	var body := StaticBody3D.new()
	root.add_child(body)
	var cs := CollisionShape3D.new()
	var tri := ConcavePolygonShape3D.new()
	tri.backface_collision = true
	tri.set_faces(shell.get_faces())
	cs.shape = tri
	cs.position = Vector3(0, 1.5, 0)
	body.add_child(cs)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# Riveted bands, lifting eye and portholes.
	for by in [0.2, 1.5, 2.8]:
		var band := TorusMesh.new()
		var rr := lerpf(1.9, 1.45, by / 3.0)
		band.inner_radius = rr - 0.02
		band.outer_radius = rr + 0.06
		band.rings = 28
		BuildKit.mesh(root, band, Vector3(0, by, 0), bronze)
	var eye := TorusMesh.new()
	eye.inner_radius = 0.18
	eye.outer_radius = 0.3
	BuildKit.mesh(root, eye, Vector3(0, 3.25, 0), bronze, Vector3(PI / 2, 0, 0))
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		var port := BuildKit.cylinder(0.22, 0.22, 0.1, 16)
		var pos := Vector3(cos(a) * 1.62, 1.8, sin(a) * 1.62)
		BuildKit.mesh(root, port, pos, BuildKit.smooth(Color(1.0, 0.85, 0.55), 2.5), Vector3(0, -a, PI / 2))
	# Frame legs.
	for k in 4:
		var a2 := TAU * k / 4.0
		var leg := BuildKit.cylinder(0.09, 0.09, 2.6, 8)
		BuildKit.mesh(root, leg, Vector3(cos(a2) * 1.95, -1.1, sin(a2) * 1.95), bronze, Vector3(sin(a2) * 0.12, 0, -cos(a2) * 0.12))
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.8, 0.5)
	lamp.light_energy = 1.2
	lamp.omni_range = 7.0
	lamp.position = Vector3(0, 2.4, 0)
	root.add_child(lamp)
	var pk := AirPocket.new()
	pk.name = "BellAir"
	pk.position = root.position
	pk.half_size = Vector3(1.4, 0, 1.4)
	pk.height = 3.0
	pk.water_level = rim + 1.45
	pk.refill_rate = 3.0
	add_child(pk)
	pockets.append(pk)
	var wm := CylinderMesh.new()
	wm.top_radius = 1.65
	wm.bottom_radius = 1.65
	wm.height = 0.01
	wm.radial_segments = 24
	BuildKit.mesh(root, wm, Vector3(0, 1.45, 0), _pool_mat())


## A cast concrete wall that has broken up: a jagged top, a missing chunk,
## exposed rebar and rubble at its foot. Built along local X, standing on
## `pos` (bottom centre). Each strip collides as its own box.
func _broken_wall(parent: Node3D, pos: Vector3, length: float, height: float, thick: float,
		rot: Vector3, concrete: Material, rust: Material) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation = rot
	parent.add_child(root)
	var st := MeshLib.begin()
	var rebar := MeshLib.begin()
	var n := int(length / 0.55)
	var w := length / n
	var hole_at := _rng.randi_range(1, n - 3)
	var body := StaticBody3D.new()
	root.add_child(body)
	var col := Color(0.8, 0.82, 0.8)
	for i in n:
		var x := -length * 0.5 + (i + 0.5) * w
		var edge := minf(i, n - 1 - i)
		var h := height * clampf(_rng.randf_range(0.55, 1.0) + edge * 0.08, 0.3, 1.0)
		if i == hole_at or i == hole_at + 1:
			# A blown-out window: a low sill and a bit of lintel.
			var sill := height * 0.35
			MeshLib.box_into(st, Vector3(x, sill * 0.5, 0), Vector3(w * 0.5, sill * 0.5, thick * 0.5), col.darkened(0.05))
			MeshLib.box_into(st, Vector3(x, h - 0.25, 0), Vector3(w * 0.5, 0.25, thick * 0.5), col)
			for k in 2:
				var rx := x + (k - 0.5) * w * 0.5
				MeshLib.tube_into(rebar, [Vector3(rx, sill, 0.1), Vector3(rx + 0.05, h - 0.5, 0.12), Vector3(rx + 0.25, h - 0.9, 0.3)],
						[0.018, 0.016, 0.014], 4, Color(0.4, 0.24, 0.14))
			_wall_strip(body, Vector3(x, sill * 0.5, 0), Vector3(w, sill, thick))
			continue
		# A ragged top: the strip leans a little and chips at the corner.
		MeshLib.box_into(st, Vector3(x, h * 0.5, 0), Vector3(w * 0.5, h * 0.5, thick * 0.5), col.darkened(_rng.randf() * 0.08))
		MeshLib.box_into(st, Vector3(x + _rng.randf_range(-0.1, 0.1), h + 0.08, _rng.randf_range(-0.1, 0.1)),
				Vector3(w * 0.32, 0.12, thick * 0.35), col.darkened(0.1), Basis(Vector3(0, 0, 1), _rng.randf_range(-0.4, 0.4)))
		if _rng.randf() < 0.5:
			var rx2 := x + _rng.randf_range(-0.15, 0.15)
			MeshLib.tube_into(rebar, [Vector3(rx2, h - 0.2, 0.0), Vector3(rx2, h + 0.35, 0.02), Vector3(rx2 + _rng.randf_range(-0.3, 0.3), h + 0.6, 0.2)],
					[0.018, 0.016, 0.012], 4, Color(0.4, 0.24, 0.14))
		_wall_strip(body, Vector3(x, h * 0.5, 0), Vector3(w, h, thick))
	# Rubble at the foot (no collision: small).
	for k in int(length * 1.5):
		var rp := Vector3(_rng.randf_range(-length * 0.5, length * 0.5), 0.12, _rng.randf_range(0.5, 1.5) * (1.0 if _rng.randf() < 0.5 else -1.0))
		var rs := _rng.randf_range(0.12, 0.3)
		MeshLib.box_into(st, rp, Vector3(rs, rs * 0.6, rs * 0.8), col.darkened(0.15),
				Basis.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU)))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, false)
	mi.material_override = concrete
	root.add_child(mi)
	var mr := MeshInstance3D.new()
	mr.mesh = MeshLib.finish(rebar, true)
	mr.material_override = rust
	root.add_child(mr)


func _wall_strip(body: StaticBody3D, c: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = c
	body.add_child(cs)


## Ruins of an older research station in a side basin off the wreck.
func _build_ruins() -> void:
	var b := layout.basin("ruins")
	var c: Vector2 = b.c
	var root := Node3D.new()
	root.name = "StationRuins"
	root.position = _floor(Vector3(c.x, 0, c.y))
	root.rotation.y = _rng.randf() * TAU
	add_child(root)
	var concrete := Assets.surface("concrete_wall_008", 3.0, Color(0.62, 0.68, 0.66))
	var rust := Assets.surface("rusty_metal_02", 2.0, Color(0.7, 0.7, 0.7))
	var plate := Assets.surface("metal_plate", 2.0, Color(0.6, 0.66, 0.64))
	var place_box := func(pos: Vector3, size: Vector3, rot: Vector3, m: Material) -> void:
		var bx := BuildKit.box(root, pos, size, Color.WHITE, rot)
		for n in bx.find_children("*", "MeshInstance3D", true, false):
			(n as MeshInstance3D).material_override = m
	# Broken foundation slab and walls of a collapsed module.
	place_box.call(Vector3(0, -0.2, 0), Vector3(14, 1.0, 9), Vector3(0.03, 0, -0.02), concrete)
	_broken_wall(root, Vector3(-6.5, 0.0, 0), 9.0, 4.5, 0.8, Vector3(0, PI * 0.5, 0.08), concrete, rust)
	_broken_wall(root, Vector3(0, 0.0, -4.2), 9.0, 3.6, 0.8, Vector3(0.12, 0, 0), concrete, rust)
	_broken_wall(root, Vector3(4.5, 0.2, 3.8), 4.0, 2.0, 0.6, Vector3(-0.5, 0.3, 0.1), concrete, rust)
	place_box.call(Vector3(2.0, 4.2, -1.0), Vector3(7, 0.4, 5), Vector3(0.35, 0.1, 0.25), plate)  # fallen roof
	# Rusted frame and a toppled mast.
	for fx in [-3.0, 0.5, 4.0]:
		place_box.call(Vector3(fx, 2.8, 2.5), Vector3(0.3, 5.6, 0.3), Vector3(0, 0, _rng.randf_range(-0.2, 0.2)), rust)
	place_box.call(Vector3(0.5, 5.5, 2.5), Vector3(7.8, 0.3, 0.3), Vector3(0, 0, 0.06), rust)
	place_box.call(Vector3(8.5, 0.6, -2.5), Vector3(0.4, 0.4, 11), Vector3(0.05, 0.6, 1.2), rust)
	var props := [["portable_generator", Vector3(-3, 0.3, -2.5), 1.0], ["metal_tool_chest", Vector3(-4.5, 0.3, 1.5), 1.0],
			["old_military_crate", Vector3(2.5, 0.3, -2.8), 1.0], ["wooden_crate_01", Vector3(5.5, 0.3, 0.5), 1.4],
			["barrel_03", Vector3(-1.0, 0.3, 3.0), 1.2], ["vintage_radio_transceiver", Vector3(-4.8, 1.5, -2.8), 1.0],
			["small_lpg_tank", Vector3(3.8, 0.3, -1.5), 1.0], ["modular_industrial_pipes_01", Vector3(-6.0, 0.3, -3.5), 0.6]]
	for pr in props:
		var m := Assets.model(pr[0], Color(0.6, 0.66, 0.62))
		m.position = pr[1]
		m.rotation.y = _rng.randf() * TAU
		m.rotation.z = _rng.randf_range(-0.15, 0.15)
		m.scale = Vector3.ONE * float(pr[2])
		root.add_child(m)
	# A caged work light still flickers on the last battery.
	var lamp := Assets.model("caged_hanging_light")
	lamp.position = Vector3(-6.0, 3.2, 1.0)
	root.add_child(lamp)
	var fl := FlickerLight.new()
	fl.light_color = Color(1.0, 0.82, 0.55)
	fl.light_energy = 1.6
	fl.omni_range = 9.0
	fl.position = Vector3(-5.6, 3.0, 1.0)
	root.add_child(fl)
	_cell_candidates.append(root.to_global(Vector3(-2.0, 1.0, -2.0)))
	_add_pickup(root.to_global(Vector3(3.0, 1.0, 1.0)), "battery")
	_add_pickup(root.to_global(Vector3(-4.5, 1.2, 1.5)), "medkit")


## A lush coral garden at the end of a side path off the terraces.
func _build_coral_garden() -> void:
	var b := layout.basin("coral_garden")
	var c: Vector2 = b.c
	var ctr := _floor(Vector3(c.x, 0, c.y))
	# A giant table of brain corals around a sandy clearing with a
	# captain's strongbox.
	add_crate(ctr + Vector3(0, -0.06, 0), LootCrate.STRONG, ["relic", "coin", "pearl"])
	_add_pickup(ctr + Vector3(2.0, 0.7, 1.0), "pearl")
	_cell_candidates.append(_floor(ctr + Vector3(_rng.randf_range(-8, 8), 0, _rng.randf_range(-8, 8))) + Vector3(0, 0.9, 0))


func _build_kelp_hollow() -> void:
	var b := layout.basin("kelp_hollow")
	var c: Vector2 = b.c
	var ctr := _floor(Vector3(c.x, 0, c.y))
	var anchor := Assets.model("old_military_crate", Color(0.55, 0.62, 0.55))
	anchor.position = ctr + Vector3(1.5, 0, -1)
	anchor.rotation.y = _rng.randf() * TAU
	add_child(anchor)
	_add_pickup(ctr + Vector3(-1.5, 0.8, 1.0), "pearl")
	_cell_candidates.append(_floor(ctr + Vector3(_rng.randf_range(-6, 6), 0, _rng.randf_range(-6, 6))) + Vector3(0, 0.9, 0))


## The sinkhole: glowing plants on the spiral ledge, a column of jellyfish
## and a weak shaft of light from above.
func _build_sinkhole() -> void:
	var s := layout.sink
	var sc: Vector2 = s.c
	for i in 26:
		var a := TAU * i / 26.0 + _rng.randf_range(-0.1, 0.1)
		var r := lerpf(float(s.r_in), float(s.r_out), _rng.randf_range(0.2, 0.8))
		var p := _floor(Vector3(sc.x + cos(a) * r, 0, sc.y + sin(a) * r))
		_glow_plant(p)
	for i in 12:
		var j := Jellyfish.new()
		j.phase = _rng.randf() * 100.0
		j.drift = _rng.randf_range(1.0, 2.5)
		j.hue = _rng.randf_range(0.5, 0.62)
		j.position = Vector3(sc.x + _rng.randf_range(-6, 6), _rng.randf_range(-float(s.bottom) + 6.0, -float(s.top) - 4.0), sc.y + _rng.randf_range(-6, 6))
		_decor.add_child(j)
	_add_pickup(_floor(Vector3(sc.x + 3, 0, sc.y - 2)) + Vector3(0, 0.7, 0), "oxygen")
	_add_pickup(_floor(Vector3(sc.x - 3, 0, sc.y + 2)) + Vector3(0, 0.7, 0), "flare")


func _glow_plant(p: Vector3) -> void:
	var c := Color(0.2, 0.9, 1.0) if _rng.randf() < 0.6 else Color(0.6, 0.4, 1.0)
	var hgt := _rng.randf_range(0.4, 1.2)
	BuildKit.mesh(_decor, BuildKit.cylinder(0.02, 0.04, hgt, 4), p + Vector3(0, hgt * 0.5, 0), BuildKit.mat(c.darkened(0.5)))
	BuildKit.mesh(_decor, BuildKit.low_poly_sphere(0.12, 5, 3), p + Vector3(0, hgt, 0), BuildKit.mat(c, 3.0))


## Cave lines with arrows that point out (towards the cenote), glow worms
## on the ceilings, and a strong current in the short tunnel.
func _build_tunnels() -> void:
	var line_mat := BuildKit.smooth(Color(0.95, 0.92, 0.75))
	var arrow_mat := BuildKit.smooth(Color(1.0, 0.85, 0.3), 2.5)
	var worm_mat := BuildKit.mat(Color(0.35, 0.95, 1.0), 4.0)
	for ti in caves.tubes.size():
		var t := caves.tubes[ti]
		var pts: PackedVector3Array = t.pts
		var rs: PackedFloat32Array = t.r
		var st := MeshLib.begin()
		var line_pts: Array = []
		var radii: Array = []
		for i in range(0, pts.size(), 2):
			var tan := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
			var side := tan.cross(Vector3.UP).normalized()
			line_pts.append(pts[i] - Vector3.UP * rs[i] * 0.42 + side * rs[i] * 0.3)
			radii.append(0.012)
		MeshLib.tube_into(st, line_pts, radii, 4, Color.WHITE, Color.WHITE, false)
		var mi := MeshInstance3D.new()
		mi.mesh = MeshLib.finish(st, true)
		mi.material_override = line_mat
		_decor.add_child(mi)
		for i in range(6, line_pts.size() - 2, 5):
			var a: Vector3 = line_pts[i]
			var dir: Vector3 = (line_pts[i + 1] - a).normalized()
			var cone := BuildKit.cylinder(0.0, 0.07, 0.2, 6)
			var arrow := BuildKit.mesh(_decor, cone, a, arrow_mat)
			arrow.look_at(a + dir, Vector3.UP)
			arrow.rotate_object_local(Vector3.RIGHT, -PI / 2)
		for i in range(3, pts.size() - 3, 2):
			if _rng.randf() < 0.55:
				var tan2 := (pts[i + 1] - pts[i - 1]).normalized()
				var side2 := tan2.cross(Vector3.UP).normalized()
				var a2 := _rng.randf_range(0.35, PI - 0.35)
				var d := side2 * cos(a2) * 1.05 + Vector3.UP * sin(a2) * 0.9
				BuildKit.mesh(_decor, BuildKit.low_poly_sphere(_rng.randf_range(0.03, 0.07), 4, 2),
						pts[i] + d * rs[i] * 0.66, worm_mat)
	# Short tunnel: the water rushes back towards the sinkhole.
	var short := caves.tubes[1]
	var sp: PackedVector3Array = short.pts
	var srs: PackedFloat32Array = short.r
	for i in range(6, sp.size() - 6, 6):
		var a3 := sp[i]
		var b3 := sp[mini(i + 6, sp.size() - 1)]
		var cur := WaterCurrent.new()
		cur.streaks = 14
		cur.size = Vector3(srs[i] * 2.6, srs[i] * 2.4, a3.distance_to(b3) + 0.6)
		cur.force = (a3 - b3).normalized() * 7.0
		cur.position = (a3 + b3) * 0.5
		cur.name = "TunnelCurrent"
		add_child(cur)
		cur.look_at(b3, Vector3.UP)
		currents.append(cur)
	# A few supplies left along the long tunnel.
	var lp: PackedVector3Array = caves.tubes[0].pts
	var lrs: PackedFloat32Array = caves.tubes[0].r
	for k in [0.2, 0.75]:
		var i2 := int(lp.size() * k)
		_add_pickup(lp[i2] - Vector3.UP * lrs[i2] * 0.3, "oxygen")


## A dome of trapped air above the long tunnel, with a dry rock shelf.
func _build_air_bell() -> void:
	var c: Vector3 = layout.bell.c
	var r: Vector3 = layout.bell.r
	var pk := AirPocket.new()
	pk.name = "AirBell"
	pk.position = c - Vector3(0, 5.0, 0)
	pk.half_size = Vector3(r.x * 0.72, 0, r.z * 0.72)
	pk.height = r.y + 5.0
	pk.water_level = c.y + 1.2
	pk.refill_rate = 5.0
	add_child(pk)
	pockets.append(pk)
	var shelf_dir := Vector3(1, 0, 0).rotated(Vector3.UP, _rng.randf() * TAU)
	var top := pk.water_level + 0.25
	# A rock shelf to climb out on: a few boulders, flat side up, instead of
	# a block.
	var shelf_c := Vector3(c.x, top - 1.6, c.z) + shelf_dir * 4.3
	var meshes := _rock_meshes()
	for k in 4:
		var off := Vector3(_rng.randf_range(-1.2, 1.2), 0, _rng.randf_range(-1.2, 1.2))
		_rock(meshes, shelf_c + off + Vector3(0, -1.0, 0), _rng.randf_range(2.6, 3.4), true, Color(0.8, 0.78, 0.74))
	var shelf_top := BuildKit.box(self, shelf_c + Vector3(0, 1.45, 0), Vector3(3.2, 0.3, 3.2), Color(0.5, 0.48, 0.45),
			Vector3(0, atan2(shelf_dir.x, shelf_dir.z), 0))
	for n in shelf_top.find_children("*", "MeshInstance3D", true, false):
		n.visible = false  # walkable top only; the boulders are what you see
	var wm := PlaneMesh.new()
	wm.size = Vector2(r.x * 1.8, r.z * 1.8)
	BuildKit.mesh(self, wm, Vector3(c.x, pk.water_level, c.z), _pool_mat())
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.4, 1.0, 0.85)
	glow.light_energy = 1.2
	glow.omni_range = 10.0
	glow.position = Vector3(c.x, top + 1.5, c.z) + shelf_dir * 3.5
	add_child(glow)
	for i in 6:
		var lp := Vector3(c.x, top, c.z) + shelf_dir * 4.3 + Vector3(_rng.randf_range(-1.4, 1.4), 0, _rng.randf_range(-1.4, 1.4))
		BuildKit.mesh(self, BuildKit.low_poly_sphere(0.14, 5, 3), lp + Vector3(0, 0.12, 0), BuildKit.mat(Color(0.3, 1.0, 0.85), 2.5))
	_add_pickup(Vector3(c.x, top + 0.5, c.z) + shelf_dir * 3.6 + shelf_dir.cross(Vector3.UP) * 0.8, "warmth")
	_cell_candidates.append(Vector3(c.x, top + 0.5, c.z) + shelf_dir * 4.6 - shelf_dir.cross(Vector3.UP) * 0.8)


func _build_safe_room() -> void:
	var b := layout.basin("cenote")
	var c: Vector2 = b.c
	var x := c.x
	var z: float = c.y - b.r + 10.0
	var size := Vector3(20, 8, 16)
	var pk := _chamber(Vector2(x, z), size, 0.0, 3.0, 5.0,
			Color(0.32, 0.38, 0.45), Color(0.5, 0.48, 0.42), 11.0, Station.SPRING)
	pk.name = "SafeRoom"
	pk.safe = true
	pk.warm = true
	pk.refill_rate = 40.0
	safe_room = pk
	var fy := 3.2
	# Warm lights and a heater.
	for lx in [-6.0, 6.0]:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.75, 0.45)
		l.light_energy = 2.0
		l.omni_range = 14.0
		l.position = Vector3(lx, size.y - 1.0, -3.0)
		pk.add_child(l)
		BuildKit.mesh(pk, BuildKit.low_poly_sphere(0.25), l.position, BuildKit.mat(Color(1.0, 0.8, 0.5), 4.0))
	Station.heater(pk, Vector3(-7.5, fy, -6.9), 0.0)
	# Oxygen filling panel on the back wall.
	Station.o2_station(pk, Vector3(7.5, fy, -7.65), 0.0)
	# Workbenches and a storage shelf.
	Station.workbench(pk, Vector3(-2.5, fy, -2.0), 0.0, 3.0)
	Station.workbench(pk, Vector3(2.5, fy, -2.0), 0.0, 3.0)
	var shelves := Assets.model("steel_frame_shelves_01")
	shelves.position = Vector3(-3.6, fy, -7.45)
	shelves.scale = Vector3.ONE * Station.SHELF_SCALE
	pk.add_child(shelves)
	Station.solid(pk, Vector3(-3.6, fy + 1.0, -7.45), Vector3(1.8, 2.0, 0.5))
	Station.dress_safe_room(pk, size, fy, -size.z * 0.5 + 11.0)
	var sign := Label3D.new()
	sign.name = "SafeRoomSign"
	sign.position = Vector3(0, size.y - 1.6, -size.z * 0.5 + 0.05)
	sign.font_size = 120
	sign.modulate = Color(1.0, 0.85, 0.4)
	sign.set_meta("loc_key", "sign_safe_room")
	sign.add_to_group("loc_sign")
	pk.add_child(sign)
	# Exit hatch to the next zone; it needs power (CELLS_NEEDED power cells).
	var hatch := ExitHatch.new()
	hatch.position = Vector3(0, fy + 1.3, -size.z * 0.5 + 0.12)
	pk.add_child(hatch)
	hatch.used.connect(func(d: Node) -> void: exit_reached.emit(d))
	exit_hatch = hatch
	var power := Label3D.new()
	power.name = "HatchPower"
	power.position = Vector3(0, fy + 2.75, -size.z * 0.5 + 0.1)
	power.font_size = 44
	power.modulate = Color(0.5, 0.95, 1.0)
	power.set_meta("loc_key", "sign_hatch_power")
	power.add_to_group("loc_sign")
	pk.add_child(power)
	# Recall pod: fallen teammates come back here (one in every safe room).
	var pod := ReviveStation.new()
	pod.name = "RecallPod"
	pod.position = Vector3(7.6, fy + 1.0, -1.5)
	pod.rotation.y = -PI / 2
	pk.add_child(pod)
	revive_station = pod
	# Glowing beacons lead to the underwater entrance.
	for i in 3:
		var bp := pk.to_global(Vector3((i - 1) * 2.0, 0.0, size.z * 0.5 + 4.0 + i * 3.0))
		_glow_marker(_floor(bp) + Vector3(0, 1.0, 0), Color(1.0, 0.75, 0.3))
	# The way down: a shaft under a cloud of silt in the middle of the
	# basin. Powering the hatch clears it (Dive._rpc_set_cells).
	veil = DepthVeil.new()
	veil.final = zone_index == LAST_ZONE  # the Core sleeps under the last zone's silt
	veil.name = "DepthVeil"
	veil.position = _floor(Vector3(c.x, 0, c.y + 6.0)) + Vector3(0, -0.1, 0)
	add_child(veil)
	blocked.append(Vector3(c.x, c.y + 6.0, DepthVeil.R + 2.0))
	# A niche in the cenote wall: one more hiding place.
	var a := _rng.randf_range(0.3, 1.2) * (1.0 if _rng.randf() < 0.5 else -1.0)
	var dir := Vector3(sin(a), 0, cos(a))
	var spot := _wall_spot(Vector3(c.x, 0, c.y), dir, -b.depth + 3.0)
	if not spot.is_empty():
		_cell_candidates.append(spot.pos + spot.out * 1.2)
	# Deep-water glow.
	for i in 40:
		var q := _random_floor_point(0.9, 1.0, 0.95, ["cenote"])
		_glow_plant(q)


func _refresh_signs() -> void:
	for n in get_tree().get_nodes_in_group("loc_sign") if is_inside_tree() else []:
		if not is_ancestor_of(n):
			continue
		var key: String = n.get_meta("loc_key")
		if key == "sign_hatch_power":
			var dive := get_tree().get_first_node_in_group("dive")
			var have: int = dive.cells_in if dive else 0
			n.text = Loc.t("sign_hatch_ready") if have >= CELLS_NEEDED else Loc.t(key, [have, CELLS_NEEDED])
			if exit_hatch:
				exit_hatch.set_cells(have)
		else:
			n.text = Loc.t(key)


func _build_currents() -> void:
	# Cross-currents sweeping over the reef terraces and the kelp gorge.
	for id in ["terraces", "kelp"]:
		var path := layout.path(id)
		var i := 2 + _rng.randi() % 2
		var v: Vector4 = path.pts[i]
		var nxt: Vector4 = path.pts[i + 1]
		var along := Vector3(nxt.x - v.x, 0, nxt.y - v.y).normalized()
		var cur := WaterCurrent.new()
		cur.size = Vector3(v.w * 2.0 + 14.0, 9.0, 20.0)
		var dirx := 1.0 if _rng.randf() < 0.5 else -1.0
		cur.force = along.cross(Vector3.UP) * dirx * 5.0
		cur.position = Vector3(v.x, -v.z + 5.0, v.y)
		cur.name = "Current"
		add_child(cur)
		cur.look_at(cur.position + along, Vector3.UP)
		currents.append(cur)


# ---------------------------------------------------------------- scattering

func _scatter_decor() -> void:
	var decor := _decor
	var reef := SeaLife.reef_mat(0.45)
	var coral_colors := [Color(1.0, 0.42, 0.52), Color(1.0, 0.58, 0.2), Color(0.68, 0.4, 1.0),
			Color(1.0, 0.85, 0.3), Color(0.3, 0.82, 0.72), Color(0.95, 0.3, 0.3)]
	var place := func(mesh: Mesh, mat: Material, p: Vector3, scl: float, tilt: float = 0.15) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = p
		mi.rotation = Vector3(_rng.randf_range(-tilt, tilt), _rng.randf() * TAU, _rng.randf_range(-tilt, tilt))
		mi.scale = Vector3.ONE * scl
		mi.visibility_range_end = 90.0
		decor.add_child(mi)
		return mi
	var coral_cluster := func(c0: Vector3, n: int, radius: float) -> void:
		for i in n:
			var a := _rng.randf() * TAU
			var r := _rng.randf_range(0.0, radius)
			var p := _floor(c0 + Vector3(cos(a) * r, 0, sin(a) * r)) - Vector3(0, 0.05, 0)
			var col: Color = coral_colors[_rng.randi() % coral_colors.size()]
			match _rng.randi() % 7:
				0, 1, 3:
					place.call(SeaLife.staghorn_mesh(_rng.randi() % 5, col), reef, p, _rng.randf_range(0.8, 1.6))
				2:
					place.call(SeaLife.brain_coral_mesh(_rng.randi() % 3, col.lerp(Color(0.8, 0.7, 0.4), 0.4)), reef, p, _rng.randf_range(0.4, 0.9))
				4:
					var fan: MeshInstance3D = place.call(SeaLife.sea_fan_mesh(_rng.randi() % 4, col.darkened(0.1)),
							SeaLife.creature_mat(2, {"amp": 0.04, "speed": 1.2, "height": 1.2, "sheen": 0.1}), p, _rng.randf_range(0.9, 1.6), 0.05)
					fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				5:
					place.call(SeaLife.tube_sponge_mesh(_rng.randi() % 4, col.lerp(Color(0.9, 0.5, 0.2), 0.5)), reef, p, _rng.randf_range(0.8, 1.5), 0.1)
				_:
					var an: MeshInstance3D = place.call(SeaLife.anemone_mesh(_rng.randi() % 3),
							SeaLife.creature_mat(2, {"amp": 0.18, "speed": 1.6, "height": 0.45, "sheen": 0.3, "glow": 0.25}), p, _rng.randf_range(0.8, 1.4), 0.05)
					an.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Coral gardens in the sunlit part, densest on the terraces and in the garden.
	for g in 70:
		var c0 := _random_floor_point(0.0, 0.47, 0.9)
		if c0.y < -34.0 or c0.y > -1.2:
			continue
		coral_cluster.call(c0, _rng.randi_range(4, 9), 3.5)
	var garden: Vector2 = layout.basin("coral_garden").c
	for g in 14:
		var gp := _floor(Vector3(garden.x + _rng.randf_range(-12, 12), 0, garden.y + _rng.randf_range(-12, 12)))
		coral_cluster.call(gp, _rng.randi_range(6, 10), 3.0)
	# The lagoon reef: a ring of coral heads round the start, so the first
	# look under the water is already full of colour and fish.
	var lag: Vector2 = layout.basin("lagoon").c
	for g in 12:
		var a := TAU * g / 12.0 + _rng.randf_range(-0.2, 0.2)
		var r := _rng.randf_range(9.0, 24.0)
		var lp := _floor(Vector3(lag.x + cos(a) * r, 0, lag.y + sin(a) * r))
		if lp.y < -1.4 and Vector2(lp.x - spawn_point.x, lp.z - spawn_point.z).length() > 4.0:
			coral_cluster.call(lp, _rng.randi_range(6, 11), 3.2)
	var lagoon_kinds := ["yellow", "tang", "angel", "reef", "sardine"]
	for i in lagoon_kinds.size():
		var a := TAU * i / lagoon_kinds.size() + 0.4
		var sp := _floor(Vector3(lag.x + cos(a) * 14.0, 0, lag.y + sin(a) * 14.0))
		var school := FishSchool.new()
		school.kind = lagoon_kinds[i]
		school.count = 50 if school.kind == "sardine" else _rng.randi_range(12, 20)
		school.seed_value = seed_value * 11 + i
		school.position = Vector3(sp.x, minf(sp.y + 2.2, -1.6), sp.z)
		school.radius = _rng.randf_range(2.5, 5.0)
		school.speed = _rng.randf_range(0.3, 0.5)
		decor.add_child(school)
	for i in 2:
		var tw := Wanderer.new()
		tw.kind = "turtle" if i == 0 else "parrot"
		tw.span = Vector3(12, 1, 9)
		tw.period = 90.0 + i * 25.0
		tw.phase = _rng.randf() * TAU
		tw.position = Vector3(lag.x, -3.5, lag.y)
		decor.add_child(tw)
	# Seagrass meadows (multimesh, swaying).
	for m in 16:
		var c0 := _random_floor_point(0.0, 0.4, 0.75)
		if c0.y > -1.0:
			continue
		var mmi := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = SeaLife.blade_mesh(0.7, 0.04, Color(0.35, 0.65, 0.3))
		mm.instance_count = int(260 * Zone.DENSITY)
		for i in mm.instance_count:
			var a := _rng.randf() * TAU
			var r := sqrt(_rng.randf()) * 5.0
			var x := c0.x + cos(a) * r
			var z := c0.z + sin(a) * r
			var bs := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.6, 1.4))
			mm.set_instance_transform(i, Transform3D(bs, Vector3(x, floor_height(x, z) - 0.05, z)))
		mmi.multimesh = mm
		mmi.material_override = SeaLife.creature_mat(2, {"amp": 0.25, "speed": 1.4, "height": 0.7, "sheen": 0.15, "widen": 0.09})
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 60.0
		decor.add_child(mmi)
	# Kelp forests: thick in the kelp gorge and the hollow, a few elsewhere.
	var kelp_mat := SeaLife.creature_mat(2, {"amp": 0.05, "speed": 0.7, "height": 9.0, "sheen": 0.2})
	for f in 30:
		var ids := ["kelp", "hollow_path", "kelp_hollow"] if f < 22 else []
		var c0 := _random_floor_point(0.0, 0.47, 0.7, ids)
		if c0.y < -32.0:
			continue
		for i in _rng.randi_range(8, 16):
			var x := c0.x + _rng.randf_range(-5, 5)
			var z := c0.z + _rng.randf_range(-5, 5)
			var fh := floor_height(x, z)
			var h := minf(_rng.randf_range(5.0, 13.0), -fh - 1.0)
			if h < 2.5:
				continue
			var k: MeshInstance3D = place.call(SeaLife.kelp_mesh(_rng.randi() % 4, snappedf(h, 1.0)), kelp_mat, Vector3(x, fh - 0.1, z), 1.0, 0.05)
			k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			k.visibility_range_end = 110.0
	scatter_rocks(true)
	# Conch shells (scanned, auto-LOD, only drawn up close).
	var shell_mesh: Mesh = Assets.meshes("lambis_shell")[0].mesh
	for i in int(80 * Zone.DENSITY):
		var q := _random_floor_point(0.0, 0.6, 0.9)
		var sh_mi := MeshInstance3D.new()
		sh_mi.mesh = shell_mesh
		sh_mi.position = q
		sh_mi.rotation = Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf() * TAU, _rng.randf_range(-0.2, 0.2))
		sh_mi.scale = Vector3.ONE * _rng.randf_range(1.5, 2.5)
		sh_mi.visibility_range_end = 30.0
		sh_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		decor.add_child(sh_mi)
	for i in int(70 * Zone.DENSITY):
		var p := _random_floor_point(0.0, 0.6, 0.9)
		place.call(SeaLife.starfish_mesh(_rng.randi() % 4), SeaLife.reef_mat(0.3), p + Vector3(0, -0.01, 0), _rng.randf_range(0.8, 1.4), 0.05)
	for i in 30:
		var p := _random_floor_point(0.0, 0.5, 0.8)
		var crab := Crab.new()
		crab.variant = _rng.randi() % 3
		crab.zone = self
		crab.position = p
		crab.rotation.y = _rng.randf() * TAU
		decor.add_child(crab)
	# Bioluminescent plants deeper down.
	for i in int(90 * Zone.DENSITY):
		_glow_plant(_random_floor_point(0.42, 0.6, 0.95))
	# Fish schools of different species.
	var kinds := ["reef", "tang", "yellow", "sardine", "angel", "sardine", "reef", "tang", "angel", "yellow", "reef", "sardine"]
	for i in kinds.size():
		var p := _random_floor_point(0.0, 0.5, 0.6)
		var school := FishSchool.new()
		school.kind = kinds[i]
		school.count = 70 if kinds[i] == "sardine" else _rng.randi_range(10, 24)
		school.seed_value = seed_value * 7 + i
		school.position = p + Vector3(0, _rng.randf_range(2.5, 6), 0)
		school.radius = _rng.randf_range(3, 8)
		school.speed = _rng.randf_range(0.25, 0.5)
		decor.add_child(school)
	# Big animals gliding through.
	var big := [["parrot", 0.1, Vector3(8, 1, 6), 70.0], ["parrot", 0.3, Vector3(6, 1, 8), 60.0],
			["turtle", 0.08, Vector3(14, 3, 10), 120.0], ["turtle", 0.33, Vector3(12, 2, 14), 140.0],
			["manta", 0.42, Vector3(16, 3, 18), 110.0], ["grouper", 0.47, Vector3(6, 1, 5), 80.0],
			["grouper", 0.92, Vector3(8, 2, 8), 90.0]]
	for bg in big:
		var p := _random_floor_point(bg[1] - 0.04, bg[1] + 0.04, 0.3)
		var wd := Wanderer.new()
		wd.kind = bg[0]
		wd.span = bg[2]
		wd.period = bg[3]
		wd.phase = _rng.randf() * TAU
		wd.position = p + Vector3(0, 4.0 if bg[0] != "manta" else 9.0, 0)
		if bg[0] == "manta":
			wd.position.y = minf(wd.position.y, -6.0)
		decor.add_child(wd)


## Octopuses, curious reef sharks and vampire squid, by world. They come
## from their own random stream (swapped in for the zone's), so adding
## them never moves the layout or the loot.
func _add_wildlife() -> void:
	if zone_index < 1:
		return
	var keep := _rng
	_rng = RandomNumberGenerator.new()
	_rng.seed = seed_value * 7919 + zone_index * 31 + 3
	var octo: int = {"reef": 6, "kelp": 5, "wrecks": 4}.get(biome, 0)
	var sharks: int = {"reef": 1, "kelp": 2, "wrecks": 3}.get(biome, 0)
	var squid: int = {"abyss": 6, "lake": 4, "city": 4, "ice": 3, "lumen": 3, "rift": 3}.get(biome, 0)
	for i in int(ceil(octo * Zone.DENSITY)):
		var p := _random_floor_point(0.02, 1.0, 0.8)
		if p.y > -3.0:
			continue
		var o := Octopus.new()
		o.zone = self
		o.seed_value = _rng.randi()
		o.size = _rng.randf_range(0.8, 1.3)
		o.position = p
		o.rotation.y = _rng.randf() * TAU
		_decor.add_child(o)
	for i in sharks:
		var p := _random_floor_point(0.1 + 0.8 * i / maxf(1.0, sharks), 0.2 + 0.8 * i / maxf(1.0, sharks), 0.4)
		var sh := ReefShark.new()
		sh.zone = self
		sh.position = p + Vector3(0, 6.0, 0)
		sh.span = _rng.randf_range(16.0, 28.0)
		sh.period = _rng.randf_range(60.0, 90.0)
		sh.phase = _rng.randf() * TAU
		_decor.add_child(sh)
	for i in int(ceil(squid * Zone.DENSITY)):
		var p := _random_floor_point(0.05, 1.0, 0.6)
		var top := minf(roof_height(p.x, p.z) - 2.0, p.y + 12.0)
		if top < p.y + 3.0:
			continue
		var vs := VampireSquid.new()
		vs.zone = self
		vs.seed_value = _rng.randi()
		vs.position = Vector3(p.x, _rng.randf_range(p.y + 3.0, top), p.z)
		_decor.add_child(vs)
	_rng = keep
	DeepDressing.new(self).build()
	# The dark zones: small fish come to a diver's torch.
	if biome in ["mine", "abyss", "city", "lake", "temple", "ice", "lumen"]:
		_decor.add_child(TorchSwarm.new())


## Scanned rocks and boulders (CC0) with collision, and pebbles (every zone).
func scatter_rocks(starfish: bool) -> void:
	var rock_meshes := _rock_meshes()
	for i in int(280 * Zone.DENSITY):
		var p := _random_floor_point(0.0, 1.0, 0.95)
		var target := _rng.randf_range(0.8, 3.2) * (1.7 if _rng.randf() < 0.15 else 1.0)
		if _on_main_line(p) or Vector2(p.x - spawn_point.x, p.z - spawn_point.z).length() < 18.0:
			target = minf(target, 1.2)  # keep the middle of the main route and the start clear
		var rock := _rock(rock_meshes, p, target, true)
		if starfish and _rng.randf() < 0.3 and p.y > -40.0:
			var top := p + Vector3(0, target * 0.45, 0)
			var sf := MeshInstance3D.new()
			sf.mesh = SeaLife.starfish_mesh(_rng.randi() % 4)
			sf.material_override = SeaLife.reef_mat(0.3)
			sf.position = top
			sf.rotation = Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf() * TAU, _rng.randf_range(-0.3, 0.3))
			sf.scale = Vector3.ONE * _rng.randf_range(0.8, 1.3)
			sf.visibility_range_end = 90.0
			_decor.add_child(sf)
		rock.name = "Rock%d" % i
	# Pebbles: low-poly stones with the scanned rock texture (multimesh).
	var pebble_mat := SeaLife.textured_mat("rock_face_03", "", 0.25, 0.85)
	for v in 4:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = MeshLib.rock(v, Color(0.42, 0.4, 0.37), Color(0.36, 0.4, 0.33))
		mm.instance_count = int(400 * Zone.DENSITY)
		for i in mm.instance_count:
			var q := _random_floor_point(0.0, 1.0, 0.95)
			var bs := Basis.from_euler(Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf() * TAU, _rng.randf_range(-0.4, 0.4)))
			bs = bs.scaled(Vector3(1.0, _rng.randf_range(0.5, 0.9), 1.0) * _rng.randf_range(0.025, 0.09))
			mm.set_instance_transform(i, Transform3D(bs, q))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = pebble_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_decor.add_child(mmi)


## Jellyfish, urchins and moray eels. Zone 2 has fewer jellyfish (deep
## violet ones), fewer urchins and twice the eels in the wrecks and walls.
func _scatter_hazards() -> void:
	var hz := Node3D.new()
	hz.name = "Hazards"
	add_child(hz)
	var z2 := zone_index >= 2
	var z3 := biome == "mine"
	for i in int((14 if z3 else 26 if z2 else 40) * jelly_mult):
		var p := _random_floor_point(0.05, 1.0, 0.8)
		var j := Jellyfish.new()
		j.phase = _rng.randf() * 100.0
		j.drift = _rng.randf_range(1.0, 3.0)
		j.hue = _rng.randf_range(0.7, 0.78) if z2 else _rng.randf_range(0.8, 0.95)
		j.position = p + Vector3(0, _rng.randf_range(3.0, 9.0), 0)
		j.position.y = minf(j.position.y, minf(-1.5, roof_height(j.position.x, j.position.z) - 2.5))
		if z3:
			j.hue = _rng.randf_range(0.42, 0.52)  # pale green cave jellies
		elif biome == "abyss":
			j.hue = _rng.randf_range(0.97, 1.0)  # deep red, nearly invisible
		elif biome == "city":
			j.hue = _rng.randf_range(0.47, 0.52)  # glyph-cyan
		elif world:
			j.hue = world.jelly_hue(_rng)
		hz.add_child(j)
	for i in int((30 if z2 else 55) * urchin_mult):
		var ids := ["kelp_hollow", "hollow_path"] if i < 12 else []
		var p := _random_floor_point(0.05, 1.0, 0.9, ids)
		var u := Urchin.new()
		u.position = p + Vector3(0, 0.15, 0)
		hz.add_child(u)
	# Moray eels hide in holes in the gorge and basin walls.
	var placed := 0
	for attempt in 160:
		if placed >= int((38 if z3 else 10 if zone_index == 5 else 30 if z2 else 16) * DENSITY * moray_mult):
			break
		var p := _random_floor_point(0.1, 1.0, 0.2)
		var a := _rng.randf() * TAU
		var spot := _wall_spot(p, Vector3(cos(a), 0, sin(a)), p.y + _rng.randf_range(1.0, 2.5))
		if spot.is_empty():
			continue
		var eel := Moray.new()
		eel.position = spot.pos
		hz.add_child(eel)
		eel.look_at(spot.pos + spot.out, Vector3.UP)
		placed += 1
	if world:
		world.hazards(hz)


func _add_pickup(pos: Vector3, kind: String) -> Pickup:
	var pu := Pickup.new()
	pu.kind = kind
	pu.name = "P%d" % _pickup_count
	_pickup_count += 1
	pu.position = pos
	add_child(pu)
	return pu


## Three of the candidate spots (wreck, ruins, garden, hollow, air bell,
## cenote niche) hide a power cell; the rest get a treasure instead.
func _place_power_cells() -> void:
	var spots := _cell_candidates.duplicate()
	# Too few landmarks for the spares: a few more along the routes.
	var tries := 0
	while spots.size() < CELLS_NEEDED + CELL_SPARES + 2 and tries < 30:
		tries += 1
		var q := _random_floor_point(0.12, 0.6, 0.5)
		if not is_blocked(q.x, q.z):
			spots.append(q + Vector3(0, 0.9, 0))
	for i in range(spots.size() - 1, 0, -1):
		var j := _rng.randi() % (i + 1)
		var tmp: Vector3 = spots[i]
		spots[i] = spots[j]
		spots[j] = tmp
	for i in spots.size():
		if i < CELLS_NEEDED + CELL_SPARES:
			_add_pickup(spots[i], "cell")
			cell_spots.append(spots[i])
		else:
			_add_pickup(spots[i], "relic" if i % 2 == 0 else "coin")


## Supplies sit in sunken crates (wooden crates and rusty steel lockers)
## instead of lying loose on the floor: a few at every landmark, more along
## the routes. Steel lockers hold more and better things. Only pearls (in
## their shells) still lie in the open.
func _scatter_loot() -> void:
	var wood_table := [["oxygen", 36], ["battery", 16], ["warmth", 16], ["flare", 12], ["medkit", 6], ["pearl", 14]]
	var rust_table := [["oxygen", 26], ["battery", 10], ["warmth", 10], ["flare", 8], ["medkit", 16], ["coin", 18], ["pearl", 8]]
	var case_table := [["medkit", 30], ["battery", 26], ["oxygen", 22], ["flare", 10], ["warmth", 12]]
	var strong_table := [["relic", 30], ["coin", 45], ["pearl", 25]]
	var rust_share := 0.4
	if zone_index == 2:
		# Darker and colder: more batteries, heat packs and flares; the
		# wrecks hold more steel lockers and more coins.
		wood_table = [["oxygen", 32], ["battery", 22], ["warmth", 22], ["flare", 14], ["medkit", 6], ["pearl", 8]]
		rust_table = [["oxygen", 24], ["battery", 14], ["warmth", 14], ["flare", 8], ["medkit", 14], ["coin", 20], ["relic", 6]]
		rust_share = 0.6
	elif zone_index == 5:
		# The city: treasure, and the kit to survive its traps.
		wood_table = [["oxygen", 34], ["battery", 18], ["warmth", 12], ["flare", 8], ["medkit", 18], ["pearl", 10]]
		rust_table = [["oxygen", 24], ["battery", 10], ["warmth", 8], ["medkit", 22], ["coin", 22], ["relic", 14]]
		rust_share = 0.55
	elif zone_index == 4:
		# The abyss: little to go round, so oxygen and medkits matter most;
		# strongboxes may be mimics (add_crate).
		wood_table = [["oxygen", 38], ["battery", 22], ["warmth", 18], ["flare", 10], ["medkit", 12]]
		rust_table = [["oxygen", 28], ["battery", 14], ["warmth", 12], ["medkit", 20], ["coin", 18], ["relic", 8]]
		rust_share = 0.5
	elif zone_index == 3:
		# The mine: miners' lockers with batteries and medkits; the cold
		# makes heat packs precious; ore and relics in the strong boxes.
		wood_table = [["oxygen", 32], ["battery", 24], ["warmth", 24], ["flare", 12], ["medkit", 8]]
		rust_table = [["oxygen", 24], ["battery", 16], ["warmth", 16], ["flare", 6], ["medkit", 16], ["coin", 16], ["relic", 6]]
		rust_share = 0.55
	if world:
		var t: Array = world.loot()
		wood_table = t[0]
		rust_table = t[1]
		rust_share = t[2]
	# Now and then a locker holds a dive scooter.
	rust_table.append(["scooter", 3])
	# The newer kit: light sticks everywhere, stims and hand sonars in the
	# lockers and divers' cases (more of the sticks where it is dark).
	wood_table.append(["chemlight", 10 if zone_index >= 3 else 6])
	rust_table.append(["stim", 6])
	rust_table.append(["seeker", 4])
	case_table.append(["stim", 12])
	case_table.append(["seeker", 10])
	case_table.append(["chemlight", 8])
	var spots: Array = []  # [ids, count]
	for e in [[["wreck_basin"], 3], [["ruins"], 3], [["coral_garden"], 2], [["kelp_hollow"], 2],
			[["lagoon"], 1], [["sink_rim"], 2], [["cenote"], 2], [["kelp"], 3], [["terraces"], 3],
			[["garden_path", "hollow_path", "ruins_path", "to_sink"], 4],
			[["side_path_0", "side_path_1"], 2], [["side_0", "side_1"], 2]]:
		spots.append(e)
	var placed: Array[Vector3] = []
	for e in spots:
		for k in int(e[1]):
			var p := Vector3.ZERO
			for attempt in 8:
				p = _random_floor_point(0.0, 1.0, 0.75, e[0])
				var ok := true
				for q in placed:
					if q.distance_to(p) < 8.0:
						ok = false
						break
				if ok:
					break
			placed.append(p)
			# Rarer tiers hold better things: a diver's case has the good
			# kit, a captain's strongbox only valuables.
			var tier := _rng.randf()
			var style := LootCrate.WOOD
			var table := wood_table
			var n := 2
			if tier < 0.06:
				style = LootCrate.STRONG
				table = strong_table
				n = 3
			elif tier < 0.2 or (_cases == 0 and placed.size() >= 6):
				_cases += 1
				style = LootCrate.CASE
				table = case_table
				n = 3
			elif _rng.randf() < rust_share:
				style = LootCrate.RUST
				table = rust_table
				n = 3
			n += 1 if _rng.randf() < float(GameState.diff().get("loot", 0.2)) else 0
			var items: Array = []
			for i in n:
				items.append(_roll(table))
			add_crate(p + Vector3(0, -0.06, 0), style, items)
	for i in 8:
		var p := _random_floor_point(0.02, 1.0, 0.8)
		_add_pickup(p + Vector3(0, 0.5, 0), "pearl")
	# The reward at the end of each side gully: a case or a strongbox.
	for b in layout.basins:
		if not str(b.id).begins_with("side_"):
			continue
		var c: Vector2 = b.c
		var p := _floor(Vector3(c.x + _rng.randf_range(-3.0, 3.0), 0, c.y + _rng.randf_range(-3.0, 3.0)))
		var strong := _rng.randf() < 0.4
		var items: Array = []
		for i in (3 if strong else 4):
			items.append(_roll(strong_table if strong else case_table))
		add_crate(p + Vector3(0, -0.06, 0), LootCrate.STRONG if strong else LootCrate.CASE, items)


## Air stations where the way between two breaths is long (AirBudget): one
## in the middle of each stretch over MAX_STRETCH, two for the very long
## ones. Built from the route alone (no RNG), so nothing else moves.
var air_stations: Array[Node3D] = []


func _build_air_stations() -> void:
	var total := AirBudget.route_length(self)
	var tried: Array[float] = []
	for pass_i in 3:
		var longest: Dictionary = {}
		for sk: Dictionary in AirBudget.stretches(self):
			if float(sk.t0) in tried:
				continue
			if float(sk.length) > AirBudget.MAX_STRETCH and (longest.is_empty() or float(sk.length) > float(longest.length)):
				longest = sk
		if longest.is_empty():
			return
		tried.append(float(longest.t0))
		var spot := _station_spot(float(longest.t0), float(longest.t1), total)
		if spot.is_empty():
			continue
		var st := AirStation.new()
		st.name = "AirStation%d" % air_stations.size()
		st.position = spot.pos
		st.rotation.y = spot.yaw
		add_child(st)
		air_stations.append(st)


## Where a station goes for the stretch t0..t1: on the floor beside the way,
## in open water (not in a tunnel or on top of the rock it runs through),
## as near the middle of the stretch as the ground allows. {} if nowhere.
func _station_spot(t0: float, t1: float, total: float) -> Dictionary:
	var steps := 40
	var order: Array[float] = []
	for i in steps + 1:
		order.append(lerpf(t0, t1, 0.15 + 0.7 * float(i) / steps))
	var mid := (t0 + t1) * 0.5
	order.sort_custom(func(a: float, b: float) -> bool: return absf(a - mid) < absf(b - mid))
	for tm in order:
		var p := route_point(tm)
		if floor_height(p.x, p.z) > p.y - 1.0:
			continue
		var ahead := route_point(minf(1.0, tm + 4.0 / maxf(total, 1.0))) - p
		ahead.y = 0.0
		var side := Vector3(-ahead.z, 0, ahead.x).normalized() if ahead.length() > 0.01 else Vector3.RIGHT
		for s: Vector3 in [side, -side]:
			var at := p + s * 3.5
			var fh := floor_height(at.x, at.z)
			if fh > p.y - 1.5 or fh < p.y - 14.0 or roof_height(at.x, at.z) < p.y + 1.0:
				continue
			return {"pos": Vector3(at.x, fh - 0.05, at.z), "yaw": atan2(s.x, s.z)}
	return {}


## Loot bags: one on the dive boat beside the start pack, one in every
## safe room (by the shelves). A bag a diver carries goes down with them.
func _place_loot_bags() -> void:
	if zone_index < 1:
		return
	if boat_node and zone_index == 1:
		_add_pickup(boat_node.to_global(Vector3(0.45, 1.05, 1.45)), "lootbag")
	if safe_room:
		_add_pickup(safe_room.to_global(Vector3(-5.6, 3.55, -6.6)), "lootbag")


## The arrival buoy stands on the drop cage beside the supply case.
func _build_arrival_beacon() -> void:
	if zone_index <= 1 or supply_crate == null:
		return
	var c := supply_crate
	var off := Basis(Vector3.UP, c.rotation.y) * Vector3(-1.25, 0, 0.55)
	arrival_beacon = ArrivalBeacon.new()
	arrival_beacon.name = "ArrivalBeacon"
	arrival_beacon.position = c.position + off + Vector3(0, -0.04, 0)
	arrival_beacon.rotation.y = c.rotation.y
	add_child(arrival_beacon)


## The start pack: a diver's case by the start point. The host decides what
## is in it when it is opened (enough for the team, see Dive.supply_for).
func add_supply_crate(p: Vector3, yaw: float) -> void:
	var c := LootCrate.new()
	c.name = "Supply"
	c.style = LootCrate.CASE
	c.position = p
	c.rotation.y = yaw
	add_child(c)
	supply_crate = c


## A loot crate of `style` (see LootCrate) holding `items`.
var _cases := 0  # scattered divers' cases so far (every dive gets at least one)


const MAX_VALUABLES := 2


func add_crate(p: Vector3, style: String, items: Array) -> LootCrate:
	var c := LootCrate.new()
	c.name = "C%d" % _crate_count
	_crate_count += 1
	c.style = style
	# No crate gives more than MAX_VALUABLES valuables (the rest of a
	# rolled strong box stays shut away); supplies are not capped.
	var worth := 0
	for it in items:
		if Pickup.valuable(str(it)):
			worth += 1
			if worth > MAX_VALUABLES:
				continue
		c.contents.append(it)
	c.position = p
	c.rotation = Vector3(_rng.randf_range(-0.08, 0.08), _rng.randf() * TAU, _rng.randf_range(-0.1, 0.1))
	if biome == "abyss" and style == LootCrate.STRONG and _rng.randf() < 0.4:
		# A mimic: it bites, and swallowed only a pearl.
		c.mimic = true
		c.contents = ["pearl"]
	add_child(c)
	return c


func _roll(table: Array) -> String:
	var total := 0
	for e in table:
		total += int(e[1])
	var roll := _rng.randi() % total
	for e in table:
		roll -= int(e[1])
		if roll < 0:
			return e[0]
	return "oxygen"


## Beacons left by earlier expeditions along both gorges and down to the
## sinkhole, and around its spiral ledge.
func _build_guide_lights() -> void:
	var post_mat := BuildKit.mat(Color(0.3, 0.3, 0.3))
	var lamp_mat := BuildKit.mat(Color(1.0, 0.95, 0.4), 4.0)
	var beacon := func(p: Vector3) -> void:
		BuildKit.mesh(self, BuildKit.cylinder(0.04, 0.06, 1.6, 5), p + Vector3(0, 0.8, 0), post_mat)
		BuildKit.mesh(self, BuildKit.low_poly_sphere(0.16, 6, 3), p + Vector3(0, 1.7, 0), lamp_mat)
	for s in layout.samples:
		if s.id in ["kelp", "terraces", "to_sink"] and _rng.randf() < 0.12:
			beacon.call(_floor(Vector3(s.p.x, 0, s.p.y)))
	var sk := layout.sink
	for i in 10:
		var a := TAU * i / 10.0
		var r := (float(sk.r_in) + float(sk.r_out)) * 0.5
		beacon.call(_floor(Vector3(sk.c.x + cos(a) * r, 0, sk.c.y + sin(a) * r)))


## Sign text key for a place: "sign_<id>" in Zone 1, "sign2_<id>" in Zone 2.
func _sk(id: String) -> String:
	return Biome.sign_prefix(biome) + id


## Wooden signposts at the junctions (localised, see _refresh_signs).
func _build_signs() -> void:
	var lag: Vector2 = layout.basin("lagoon").c
	for id in ["kelp", "terraces"]:
		var v: Vector4 = layout.path(id).pts[0]
		_sign(Vector3(v.x, 0, v.y), Vector3(lag.x, 0, lag.y), _sk(id))
	var hp: Vector4 = layout.path("hollow_path").pts[0]
	_sign(Vector3(hp.x, 0, hp.y) + Vector3(0, 0, 3), Vector3(hp.x, 0, hp.y + 20), _sk("hollow"))
	var gp: Vector4 = layout.path("garden_path").pts[0]
	_sign(Vector3(gp.x, 0, gp.y) + Vector3(0, 0, 3), Vector3(gp.x, 0, gp.y + 20), _sk("garden"))
	var wb: Vector2 = layout.basin("wreck_basin").c
	var rp: Vector4 = layout.path("ruins_path").pts[0]
	_sign(Vector3(rp.x, 0, rp.y), Vector3(wb.x, 0, wb.y), _sk("ruins"))
	var tp: Vector4 = layout.path("to_sink").pts[0]
	_sign(Vector3(tp.x, 0, tp.y) + Vector3(4, 0, 0), Vector3(wb.x, 0, wb.y), _sk("sinkhole"))
	var sc: Vector2 = layout.sink.c
	for t in layout.tunnels:
		var m: Vector3 = t.pts[0]
		var towards := Vector3(sc.x, 0, sc.y)
		var at := Vector3(m.x, 0, m.z).lerp(towards, 0.35)
		_sign(at, towards, _sk(t.id))


func _sign(at: Vector3, face: Vector3, key: String) -> void:
	var p := _floor(at)
	var root := Node3D.new()
	root.position = p
	add_child(root)
	var to := face - p
	root.rotation.y = atan2(to.x, to.z)
	var wood := Assets.surface("wood_floor_deck", 1.0, Color(0.8, 0.75, 0.65))
	var post := BoxMesh.new()
	post.size = Vector3(0.14, 2.4, 0.14)
	BuildKit.mesh(root, post, Vector3(0, 1.2, 0), wood)
	var board := BoxMesh.new()
	board.size = Vector3(1.9, 0.55, 0.06)
	BuildKit.mesh(root, board, Vector3(0, 2.1, 0.08), wood, Vector3(0, 0, _rng.randf_range(-0.06, 0.06)))
	var label := Label3D.new()
	label.position = Vector3(0, 2.1, 0.12)
	label.font_size = 40
	label.pixel_size = 0.004
	label.outline_size = 6
	label.modulate = Color(1.0, 0.95, 0.85)
	label.width = 440.0
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.set_meta("loc_key", key)
	label.add_to_group("loc_sign")
	root.add_child(label)
