class_name Zone
extends Node3D
## Zone 1 – "Sunlit Shallows" (GDD section 4), prototype map "Coral Canyon".
## The whole map is generated from a seed: a descending canyon from a sunny
## shore down to a safe room ~60 m deep. Set pieces (air pocket, wreck,
## safe room) are hand-designed modules; positions, decoration, hazards and
## loot come from the seed, so a seed always reproduces the same layout.

signal exit_reached(diver: Node)

const SEA_LEVEL := 0.0
const Z_START := 40.0
const Z_END := -400.0
const X_HALF := 75.0
const STEP := 2.5
const CANYON_LEN := 380.0
const MAX_DEPTH := 62.0

var seed_value := 0
var day_factor := 1.0  # set by Atmosphere; affects water temperature
var use_day_cycle := true  # GDD: only Zone 1 has a day cycle
var spawn_point := Vector3.ZERO
var safe_room: AirPocket

var pockets: Array[AirPocket] = []
var currents: Array[WaterCurrent] = []

var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _noise_path := FastNoiseLite.new()
var _phase := 0.0
var _kelp_material: ShaderMaterial
var _pickup_count := 0


func _ready() -> void:
	_rng.seed = seed_value
	_noise.seed = seed_value
	_noise.frequency = 0.05
	_noise_path.seed = seed_value + 17
	_noise_path.frequency = 0.012
	_phase = _rng.randf() * TAU
	var kelp_shader := load("res://scripts/world/kelp.gdshader") as Shader
	_kelp_material = ShaderMaterial.new()
	_kelp_material.shader = kelp_shader

	_build_terrain()
	_build_sea_surface()
	_build_spawn_area()
	_build_air_pocket(-150.0)
	_build_wreck(-205.0)
	_build_safe_room()
	_build_currents()
	_scatter_decor()
	_scatter_hazards()
	_scatter_loot()
	_build_guide_lights()


# ---------------------------------------------------------------- queries

func water_level_at(p: Vector3) -> float:
	var pk := pocket_at(p)
	return pk.water_level if pk else SEA_LEVEL


func pocket_at(p: Vector3) -> AirPocket:
	for pk in pockets:
		if pk.contains(p):
			return pk
	return null


func current_at(p: Vector3) -> Vector3:
	var f := Vector3.ZERO
	for c in currents:
		if c.contains(p):
			f += c.force
	return f


## Water temperature in °C (GDD 5.4: the deeper, the colder; Zone 1 surface
## temperature follows the time of day).
func water_temperature(depth: float) -> float:
	var surface := lerpf(17.0, 23.0, day_factor) if use_day_cycle else 16.0
	return lerpf(surface, 8.0, clampf(depth / 60.0, 0.0, 1.0))


# ---------------------------------------------------------------- shape of the canyon

func path_t(z: float) -> float:
	return clampf(-z / CANYON_LEN, 0.0, 1.0)


func canyon_center(z: float) -> float:
	return sin(z * 0.011 + _phase) * 16.0 + _noise_path.get_noise_1d(z) * 8.0


func canyon_half_width(z: float) -> float:
	return 22.0 + _noise_path.get_noise_2d(z, 300.0) * 7.0


func base_depth(z: float) -> float:
	var t := path_t(z)
	var d := -4.0 - 50.0 * t
	d -= 4.0 * smoothstep(0.28, 0.31, t)
	d -= 4.0 * smoothstep(0.62, 0.66, t)
	return d


func floor_height(x: float, z: float) -> float:
	var b := base_depth(z)
	var dist := absf(x - canyon_center(z))
	var w := canyon_half_width(z)
	var wall := smoothstep(w, w + 14.0, dist)
	var h := b + _noise.get_noise_2d(x, z) * 1.6
	h += wall * (minf(34.0, -b + 3.0) + _noise.get_noise_2d(x * 0.5 + 300.0, z * 0.5) * 4.0)
	if z > 18.0:  # sunny shore behind the start
		h = lerpf(h, 2.5, smoothstep(18.0, 38.0, z))
	h = lerpf(h, b + 40.0, smoothstep(388.0, 398.0, -z))  # end wall
	return h


# ---------------------------------------------------------------- terrain

func _build_terrain() -> void:
	var nx := int(X_HALF * 2.0 / STEP) + 1
	var nz := int((Z_START - Z_END) / STEP) + 1
	var hts := PackedFloat32Array()
	hts.resize(nx * nz)
	for iz in nz:
		for ix in nx:
			hts[iz * nx + ix] = floor_height(-X_HALF + ix * STEP, Z_START - iz * STEP)

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for iz in nz - 1:
		for ix in nx - 1:
			var x0 := -X_HALF + ix * STEP
			var z0 := Z_START - iz * STEP
			var p00 := Vector3(x0, hts[iz * nx + ix], z0)
			var p10 := Vector3(x0 + STEP, hts[iz * nx + ix + 1], z0)
			var p01 := Vector3(x0, hts[(iz + 1) * nx + ix], z0 - STEP)
			var p11 := Vector3(x0 + STEP, hts[(iz + 1) * nx + ix + 1], z0 - STEP)
			_tri(verts, normals, colors, p00, p11, p10)
			_tri(verts, normals, colors, p00, p01, p11)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/world.gdshader")
	m.set_shader_parameter("use_vertex_color", true)
	m.set_shader_parameter("detail", 1.0)
	m.set_shader_parameter("bump", 1.2)
	m.set_shader_parameter("ripples", 1.0)
	m.set_shader_parameter("roughness", 0.95)

	var body := StaticBody3D.new()
	body.name = "Terrain"
	add_child(body)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = m
	body.add_child(mi)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(verts)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)


func _tri(verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray,
		a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.y < 0.0:
		n = -n
	var col := _terrain_color((a + b + c) / 3.0, n)
	for p in [a, b, c]:
		verts.append(p)
		normals.append(n)
		colors.append(col)


func _terrain_color(c: Vector3, n: Vector3) -> Color:
	var depth := clampf(-c.y / MAX_DEPTH, 0.0, 1.0)
	var sand := Color(0.86, 0.74, 0.5).lerp(Color(0.36, 0.42, 0.55), depth)
	var rock := Color(0.66, 0.52, 0.42).lerp(Color(0.24, 0.27, 0.36), depth)
	var col := sand.lerp(rock, 1.0 - smoothstep(0.6, 0.85, n.y))
	if c.y > 0.4:
		col = Color(0.98, 0.9, 0.66) if n.y > 0.8 else Color(0.72, 0.6, 0.48)
		if c.y > 1.8 and n.y > 0.85:
			col = Color(0.45, 0.72, 0.32)
	var patch := _noise.get_noise_2d(c.x * 2.0 + 50.0, c.z * 2.0)
	if depth < 0.45 and patch > 0.3 and c.y < 0.0:
		col = col.lerp(Color(1.0, 0.45, 0.55), 0.35)
	elif depth > 0.55 and patch > 0.4:
		col = col.lerp(Color(0.2, 0.5, 0.6), 0.3)
	return col * (0.93 + _rng.randf() * 0.1)


func _build_sea_surface() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(X_HALF * 2.0 + 200.0, Z_START - Z_END + 200.0)
	pm.subdivide_width = 120
	pm.subdivide_depth = 200
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/sea_surface.gdshader")
	BuildKit.mesh(self, pm, Vector3(0, SEA_LEVEL, (Z_START + Z_END) * 0.5), m).name = "SeaSurface"
	# Sun shafts hanging from the surface in the shallow half of the map.
	var shaft_mat := ShaderMaterial.new()
	shaft_mat.shader = preload("res://shaders/light_shaft.gdshader")
	for i in 46:
		var z := _rng.randf_range(25.0, -230.0)
		var x := canyon_center(z) + _rng.randf_range(-1.0, 1.0) * canyon_half_width(z)
		var hgt := minf(SEA_LEVEL - floor_height(x, z), 34.0)
		if hgt < 3.0:
			continue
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
		var shaft := BuildKit.mesh(self, cm, Vector3(x, SEA_LEVEL - hgt * 0.5, z), sm, Vector3(0.18, 0, 0.12))
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ---------------------------------------------------------------- set pieces

func _build_spawn_area() -> void:
	var z := 12.0
	var cx := canyon_center(z)
	spawn_point = Vector3(cx + 3.0, SEA_LEVEL - 0.4, z)
	# Dive boat the team jumps from (placeholder for the submarine lobby).
	var boat := Node3D.new()
	boat.name = "DiveBoat"
	boat.position = Vector3(cx - 2.5, SEA_LEVEL, z + 2.0)
	add_child(boat)
	BuildKit.box(boat, Vector3(0, 0.15, 0), Vector3(3.2, 0.8, 7.0), Color(0.95, 0.95, 0.92))
	BuildKit.box(boat, Vector3(0, 0.6, 0), Vector3(3.4, 0.2, 7.2), Color(0.95, 0.35, 0.2))
	BuildKit.box(boat, Vector3(0, 1.4, -1.0), Vector3(2.2, 1.4, 2.4), Color(0.2, 0.6, 0.85))
	BuildKit.box(boat, Vector3(0, 0.4, 3.9), Vector3(1.6, 0.6, 1.0), Color(0.95, 0.95, 0.92), Vector3(0, 0, 0))
	# Buoy marking the dive start.
	var buoy := Node3D.new()
	buoy.position = Vector3(cx + 6.0, SEA_LEVEL, z - 4.0)
	add_child(buoy)
	BuildKit.mesh(buoy, BuildKit.low_poly_sphere(0.6, 8, 4), Vector3(0, 0.1, 0), BuildKit.mat(Color(1.0, 0.5, 0.1), 0.3))
	BuildKit.mesh(buoy, BuildKit.cylinder(0.05, 0.05, 1.8, 5), Vector3(0, 1.2, 0), BuildKit.mat(Color(0.2, 0.2, 0.2)))
	var flag := BoxMesh.new()
	flag.size = Vector3(0.7, 0.45, 0.03)
	BuildKit.mesh(buoy, flag, Vector3(0.38, 1.8, 0), BuildKit.mat(Color(0.95, 0.15, 0.15)))
	var rope_len := SEA_LEVEL - floor_height(buoy.position.x, buoy.position.z)
	BuildKit.mesh(buoy, BuildKit.cylinder(0.03, 0.03, rope_len, 4), Vector3(0, -rope_len * 0.5, 0), BuildKit.mat(Color(0.9, 0.85, 0.6)))


## Builds a closed chamber whose interior keeps air above `water_off` metres.
## The entrance (in the +Z wall, local) is fully under water, as in a real
## air pocket. Returns the AirPocket that describes the interior.
func _chamber(pos2: Vector2, size: Vector3, yaw: float, water_off: float,
		gap_w: float, col: Color, ledge_col: Color, ledge_depth: float) -> AirPocket:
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
	# Rough rocks on top so it reads as a natural dome from outside.
	for i in 6:
		var r := _rng.randf_range(1.5, 3.0)
		BuildKit.mesh(pk, BuildKit.low_poly_sphere(r, 6, 4),
				Vector3(_rng.randf_range(-size.x, size.x) * 0.4, size.y + t + r * 0.55, _rng.randf_range(-size.z, size.z) * 0.4),
				BuildKit.mat(col.darkened(0.1)))
	# Dry ledge at the back, its top just above the water line.
	var ledge_top := water_off + 0.2
	BuildKit.box(pk, Vector3(0, (bottom + ledge_top) * 0.5, -size.z * 0.5 + ledge_depth * 0.5),
			Vector3(size.x, ledge_top - bottom, ledge_depth), ledge_col)
	# Water surface inside the chamber.
	var wm := PlaneMesh.new()
	wm.size = Vector2(size.x, size.z)
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.2, 0.55, 0.7, 0.6)
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	wmat.roughness = 0.1
	BuildKit.mesh(pk, wm, Vector3(0, water_off, 0), wmat)
	return pk


func _build_air_pocket(z: float) -> void:
	var w := canyon_half_width(z)
	var side := 1.0 if _rng.randf() < 0.5 else -1.0
	var x := canyon_center(z) + side * (w - 11.0)
	# Entrance (+Z local) faces the canyon centre.
	var yaw := -PI * 0.5 * side
	var pk := _chamber(Vector2(x, z), Vector3(14, 11, 14), yaw, 5.0, 4.0,
			Color(0.45, 0.42, 0.42), Color(0.55, 0.5, 0.45), 6.0)
	pk.name = "AirPocket"
	pk.refill_rate = 6.0
	var ledge_y := 5.2
	for i in 5:
		var lp := Vector3(_rng.randf_range(-5, 5), ledge_y, _rng.randf_range(-6.5, -2.0))
		BuildKit.mesh(pk, BuildKit.cylinder(0.05, 0.08, 0.4, 5), lp + Vector3(0, 0.2, 0), BuildKit.mat(Color(0.8, 0.9, 0.8)))
		BuildKit.mesh(pk, BuildKit.low_poly_sphere(0.25, 6, 3), lp + Vector3(0, 0.45, 0), BuildKit.mat(Color(0.3, 1.0, 0.85), 2.5))
	var light := OmniLight3D.new()
	light.light_color = Color(0.5, 1.0, 0.9)
	light.light_energy = 1.4
	light.omni_range = 12.0
	light.position = Vector3(0, ledge_y + 2.0, -4.0)
	pk.add_child(light)
	_add_pickup(pk.to_global(Vector3(-3, ledge_y + 0.5, -5)), "relic")
	_add_pickup(pk.to_global(Vector3(3, ledge_y + 0.5, -5)), "oxygen")
	# A glowing marker outside the entrance so the pocket can be found.
	var mark := pk.to_global(Vector3(0, -0.5, 9.0))
	BuildKit.mesh(self, BuildKit.low_poly_sphere(0.3, 6, 3), Vector3(mark.x, floor_height(mark.x, mark.z) + 1.2, mark.z),
			BuildKit.mat(Color(0.3, 1.0, 0.85), 3.0))


func _build_wreck(z: float) -> void:
	var w := canyon_half_width(z)
	var x := canyon_center(z) + _rng.randf_range(-0.4, 0.4) * w
	var wreck := Node3D.new()
	wreck.name = "HarborWreck"
	wreck.position = Vector3(x, floor_height(x, z) + 0.8, z)
	wreck.rotation = Vector3(0, _rng.randf() * TAU, deg_to_rad(14))
	add_child(wreck)
	var hull := Color(0.55, 0.32, 0.22)
	var paint := Color(0.25, 0.5, 0.6)
	BuildKit.box(wreck, Vector3(0, 0, 0), Vector3(12, 0.4, 4.2), hull)
	BuildKit.box(wreck, Vector3(0, 1.3, 2.0), Vector3(12, 2.6, 0.3), paint)
	BuildKit.box(wreck, Vector3(0, 1.3, -2.0), Vector3(12, 2.6, 0.3), paint)
	BuildKit.box(wreck, Vector3(-6.0, 1.3, 0), Vector3(0.3, 2.6, 4.2), hull)
	BuildKit.box(wreck, Vector3(6.8, 1.3, 1.1), Vector3(2.0, 2.6, 0.3), paint, Vector3(0, deg_to_rad(40), 0))
	BuildKit.box(wreck, Vector3(6.8, 1.3, -1.1), Vector3(2.0, 2.6, 0.3), paint, Vector3(0, deg_to_rad(-40), 0))
	BuildKit.box(wreck, Vector3(-3.0, 2.7, 0), Vector3(5.0, 0.2, 4.2), hull)  # partial deck
	BuildKit.box(wreck, Vector3(-3.5, 3.8, 0), Vector3(2.5, 2.0, 2.6), Color(0.85, 0.85, 0.8))  # cabin
	BuildKit.mesh(wreck, BuildKit.cylinder(0.12, 0.15, 7.0, 6), Vector3(2.5, 1.0, 3.5),
			BuildKit.mat(hull), Vector3(deg_to_rad(80), 0, 0))
	_add_pickup(wreck.to_global(Vector3(1.5, 0.6, 0.5)), "relic")
	_add_pickup(wreck.to_global(Vector3(3.5, 0.6, -0.8)), "medkit")
	_add_pickup(wreck.to_global(Vector3(-1.0, 0.6, -1.0)), "battery")
	var school := FishSchool.new()
	school.position = wreck.position + Vector3(0, 4, 0)
	school.radius = 7.0
	school.color = Color(1.0, 0.85, 0.2)
	add_child(school)


func _build_safe_room() -> void:
	var z := -372.0
	var x := canyon_center(z)
	var size := Vector3(20, 8, 16)
	var pk := _chamber(Vector2(x, z), size, 0.0, 3.0, 5.0,
			Color(0.32, 0.38, 0.45), Color(0.5, 0.48, 0.42), 11.0)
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
	BuildKit.box(pk, Vector3(-7.5, fy + 0.6, -6.5), Vector3(1.6, 1.2, 1.0), Color(0.8, 0.3, 0.15))
	BuildKit.mesh(pk, BuildKit.cylinder(0.5, 0.5, 0.1, 10), Vector3(-7.5, fy + 0.8, -5.95),
			BuildKit.mat(Color(1.0, 0.45, 0.1), 4.0), Vector3(PI / 2, 0, 0))
	# Oxygen refill station.
	BuildKit.box(pk, Vector3(7.5, fy + 1.0, -6.8), Vector3(1.4, 2.0, 0.8), Color(0.85, 0.9, 0.95))
	BuildKit.mesh(pk, BuildKit.cylinder(0.3, 0.3, 1.6, 10), Vector3(7.5, fy + 1.0, -6.3),
			BuildKit.mat(Color(0.3, 0.9, 1.0), 2.0))
	# Benches and a storage shelf.
	BuildKit.box(pk, Vector3(-2.5, fy + 0.25, -2.0), Vector3(3.0, 0.5, 0.8), Color(0.6, 0.42, 0.28))
	BuildKit.box(pk, Vector3(2.5, fy + 0.25, -2.0), Vector3(3.0, 0.5, 0.8), Color(0.6, 0.42, 0.28))
	BuildKit.box(pk, Vector3(-4.0, fy + 1.0, -7.4), Vector3(3.0, 2.0, 0.6), Color(0.45, 0.35, 0.3))
	# Checkpoint pedestal (GDD 3: checkpoint item, not yet implemented).
	BuildKit.box(pk, Vector3(3.5, fy + 0.5, -5.5), Vector3(0.8, 1.0, 0.8), Color(0.4, 0.4, 0.5))
	BuildKit.mesh(pk, BuildKit.low_poly_sphere(0.25, 6, 3), Vector3(3.5, fy + 1.3, -5.5), BuildKit.mat(Color(0.6, 0.4, 1.0), 2.0))
	var cp := Label3D.new()
	cp.name = "CheckpointLabel"
	cp.position = Vector3(3.5, fy + 1.9, -5.5)
	cp.font_size = 40
	cp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	cp.set_meta("loc_key", "sign_checkpoint")
	pk.add_child(cp)
	var sign := Label3D.new()
	sign.name = "SafeRoomSign"
	sign.position = Vector3(0, size.y - 1.6, -size.z * 0.5 + 0.05)
	sign.font_size = 120
	sign.modulate = Color(1.0, 0.85, 0.4)
	sign.set_meta("loc_key", "sign_safe_room")
	pk.add_child(sign)
	_refresh_signs()
	Loc.language_changed.connect(_refresh_signs)
	# Exit hatch to the next zone.
	var hatch := ExitHatch.new()
	hatch.position = Vector3(0, fy + 1.3, -size.z * 0.5 + 0.12)
	pk.add_child(hatch)
	hatch.used.connect(func(d: Node) -> void: exit_reached.emit(d))
	# Glowing beacons lead to the underwater entrance.
	for i in 3:
		var bp := pk.to_global(Vector3((i - 1) * 2.0, 0.0, size.z * 0.5 + 4.0 + i * 3.0))
		BuildKit.mesh(self, BuildKit.low_poly_sphere(0.35), Vector3(bp.x, floor_height(bp.x, bp.z) + 1.0, bp.z),
				BuildKit.mat(Color(1.0, 0.75, 0.3), 3.0))


func _refresh_signs() -> void:
	if safe_room == null:
		return
	for n in safe_room.get_children():
		if n is Label3D and n.has_meta("loc_key"):
			n.text = Loc.t(n.get_meta("loc_key"))


func _build_currents() -> void:
	for t in [0.42, 0.78]:
		var z: float = -CANYON_LEN * t
		var cur := WaterCurrent.new()
		var w := canyon_half_width(z)
		cur.size = Vector3(w * 2.0 + 10.0, 10.0, 22.0)
		var dirx := 1.0 if _rng.randf() < 0.5 else -1.0
		cur.force = Vector3(dirx * 5.0, 0.0, 0.0)
		cur.position = Vector3(canyon_center(z), base_depth(z) + 5.0, z)
		cur.name = "Current"
		add_child(cur)
		currents.append(cur)


# ---------------------------------------------------------------- scattering

func _random_floor_point(t_min: float, t_max: float, spread: float = 0.85) -> Vector3:
	var z := -CANYON_LEN * _rng.randf_range(t_min, t_max)
	var x := canyon_center(z) + _rng.randf_range(-spread, spread) * canyon_half_width(z)
	return Vector3(x, floor_height(x, z), z)


func _scatter_decor() -> void:
	var decor := Node3D.new()
	decor.name = "Decor"
	add_child(decor)
	var coral_colors := [Color(1.0, 0.45, 0.55), Color(1.0, 0.6, 0.2), Color(0.7, 0.4, 1.0),
			Color(1.0, 0.9, 0.3), Color(0.3, 0.85, 0.75)]
	# Coral gardens in the shallow part.
	for i in 140:
		var p := _random_floor_point(-0.05, 0.5, 0.95)
		if p.y < -32.0 or p.y > -1.5:
			continue
		var c: Color = coral_colors[_rng.randi() % coral_colors.size()]
		var kind := _rng.randi() % 3
		match kind:
			0:  # branching coral
				for j in _rng.randi_range(3, 6):
					var hgt := _rng.randf_range(0.6, 1.6)
					BuildKit.mesh(decor, BuildKit.cylinder(0.06, 0.12, hgt, 5),
							p + Vector3(_rng.randf_range(-0.5, 0.5), hgt * 0.5, _rng.randf_range(-0.5, 0.5)),
							BuildKit.mat(c, 0.15), Vector3(_rng.randf_range(-0.4, 0.4), 0, _rng.randf_range(-0.4, 0.4)))
			1:  # brain coral
				BuildKit.mesh(decor, BuildKit.low_poly_sphere(_rng.randf_range(0.5, 1.1), 8, 4), p, BuildKit.mat(c, 0.1),
						Vector3.ZERO, Vector3(1, 0.6, 1))
			_:  # table coral
				var r := _rng.randf_range(0.7, 1.5)
				BuildKit.mesh(decor, BuildKit.cylinder(0.1, 0.18, 0.8, 5), p + Vector3(0, 0.4, 0), BuildKit.mat(c.darkened(0.2)))
				BuildKit.mesh(decor, BuildKit.cylinder(r, r * 0.8, 0.15, 9), p + Vector3(0, 0.85, 0), BuildKit.mat(c, 0.15))
	# Kelp forests.
	var kelp_mesh := BoxMesh.new()
	kelp_mesh.size = Vector3(0.35, 6.0, 0.05)
	kelp_mesh.subdivide_height = 8
	for i in 160:
		var p := _random_floor_point(0.05, 0.55, 0.9)
		if p.y < -30.0:
			continue
		var s := _rng.randf_range(0.6, 1.5)
		var k := BuildKit.mesh(decor, kelp_mesh, p + Vector3(0, 3.0 * s, 0), _kelp_material,
				Vector3(0, _rng.randf() * TAU, 0), Vector3(1, s, 1))
		k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Rocks everywhere.
	for i in 120:
		var p := _random_floor_point(-0.05, 1.0, 1.0)
		var r := _rng.randf_range(0.6, 2.6)
		var depth := clampf(-p.y / MAX_DEPTH, 0.0, 1.0)
		var col := Color(0.6, 0.55, 0.5).lerp(Color(0.25, 0.28, 0.35), depth)
		var rock := StaticBody3D.new()
		rock.position = p
		decor.add_child(rock)
		BuildKit.mesh(rock, BuildKit.low_poly_sphere(r, 6, 4), Vector3.ZERO, BuildKit.mat(col),
				Vector3(_rng.randf(), _rng.randf(), _rng.randf()), Vector3(1, _rng.randf_range(0.5, 0.9), 1))
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = r * 0.7
		cs.shape = sh
		rock.add_child(cs)
	# Bioluminescent plants deeper down (a hint of what is coming).
	for i in 90:
		var p := _random_floor_point(0.55, 1.0, 0.95)
		var c := Color(0.2, 0.9, 1.0) if _rng.randf() < 0.6 else Color(0.6, 0.4, 1.0)
		var hgt := _rng.randf_range(0.4, 1.2)
		BuildKit.mesh(decor, BuildKit.cylinder(0.02, 0.04, hgt, 4), p + Vector3(0, hgt * 0.5, 0), BuildKit.mat(c.darkened(0.5)))
		BuildKit.mesh(decor, BuildKit.low_poly_sphere(0.12, 5, 3), p + Vector3(0, hgt, 0), BuildKit.mat(c, 3.0))
	# Fish schools.
	for i in 6:
		var p := _random_floor_point(0.0, 0.6, 0.6)
		var school := FishSchool.new()
		school.position = p + Vector3(0, _rng.randf_range(3, 7), 0)
		school.radius = _rng.randf_range(4, 9)
		school.speed = _rng.randf_range(0.25, 0.5)
		school.color = Color.from_hsv(_rng.randf(), 0.7, 1.0)
		decor.add_child(school)


func _scatter_hazards() -> void:
	var hz := Node3D.new()
	hz.name = "Hazards"
	add_child(hz)
	for i in 22:
		var p := _random_floor_point(0.08, 0.9, 0.8)
		var j := Jellyfish.new()
		j.phase = _rng.randf() * 100.0
		j.drift = _rng.randf_range(1.0, 3.0)
		j.hue = _rng.randf_range(0.8, 0.95)
		j.position = p + Vector3(0, _rng.randf_range(3.0, 9.0), 0)
		hz.add_child(j)
	for i in 30:
		var p := _random_floor_point(0.05, 0.95, 0.9)
		var u := Urchin.new()
		u.position = p + Vector3(0, 0.15, 0)
		hz.add_child(u)


func _add_pickup(pos: Vector3, kind: String) -> Pickup:
	var pu := Pickup.new()
	pu.kind = kind
	pu.name = "P%d" % _pickup_count
	_pickup_count += 1
	pu.position = pos
	add_child(pu)
	return pu


func _scatter_loot() -> void:
	var table := [["oxygen", 30], ["battery", 18], ["warmth", 16], ["medkit", 8], ["pearl", 28]]
	var total := 0
	for e in table:
		total += e[1]
	for i in 34:
		var p := _random_floor_point(0.03, 0.97, 0.8)
		var roll := _rng.randi() % total
		var kind := "oxygen"
		for e in table:
			roll -= e[1]
			if roll < 0:
				kind = e[0]
				break
		_add_pickup(p + Vector3(0, 0.5, 0), kind)


func _build_guide_lights() -> void:
	# A line of small beacons left by earlier expeditions, marking the main route.
	var z := -20.0
	while z > -360.0:
		var x := canyon_center(z)
		var y := floor_height(x, z)
		BuildKit.mesh(self, BuildKit.cylinder(0.04, 0.06, 1.6, 5), Vector3(x, y + 0.8, z), BuildKit.mat(Color(0.3, 0.3, 0.3)))
		BuildKit.mesh(self, BuildKit.low_poly_sphere(0.16, 6, 3), Vector3(x, y + 1.7, z), BuildKit.mat(Color(1.0, 0.95, 0.4), 4.0))
		z -= 30.0
