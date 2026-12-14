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
const STEP := 1.25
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
var _pickup_count := 0


func _ready() -> void:
	_rng.seed = seed_value
	_noise.seed = seed_value
	_noise.frequency = 0.05
	_noise_path.seed = seed_value + 17
	_noise_path.frequency = 0.012
	_phase = _rng.randf() * TAU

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
	verts.resize(nx * nz)
	normals.resize(nx * nz)
	colors.resize(nx * nz)
	for iz in nz:
		for ix in nx:
			var k := iz * nx + ix
			var p := Vector3(-X_HALF + ix * STEP, hts[k], Z_START - iz * STEP)
			var hl := hts[iz * nx + maxi(ix - 1, 0)]
			var hr := hts[iz * nx + mini(ix + 1, nx - 1)]
			var hf := hts[maxi(iz - 1, 0) * nx + ix]
			var hb := hts[mini(iz + 1, nz - 1) * nx + ix]
			# z decreases with iz, so "forward" (iz-1) is +z.
			var n := Vector3(hl - hr, 2.0 * STEP, hb - hf).normalized()
			verts[k] = p
			normals[k] = n
			colors[k] = _terrain_tint(p)
	var idx := PackedInt32Array()
	var faces := PackedVector3Array()
	for iz in nz - 1:
		for ix in nx - 1:
			var a := iz * nx + ix
			var b := a + 1
			var c := a + nx
			var d := c + 1
			idx.append_array([a, d, b, a, c, d])
			faces.append_array([verts[a], verts[d], verts[b], verts[a], verts[c], verts[d]])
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


static var _terrain_mat: ShaderMaterial


## Scanned sand / gravel / rock / moss layers (shared by every zone).
static func terrain_material() -> ShaderMaterial:
	if _terrain_mat:
		return _terrain_mat
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/terrain.gdshader")
	for layer in [["sand", "coast_sand_01"], ["gravel", "coral_gravel"], ["rock", "rock_face_03"], ["moss", "mossy_rock"]]:
		m.set_shader_parameter(layer[0] + "_albedo", Assets.tex(layer[1], "diffuse"))
		m.set_shader_parameter(layer[0] + "_normal", Assets.tex(layer[1], "nor_gl"))
		m.set_shader_parameter(layer[0] + "_arm", Assets.tex(layer[1], "arm"))
	_terrain_mat = m
	return m


## Vertex tint: neutral in the shallows, cooler and darker with depth,
## bleached on the dry shore.
func _terrain_tint(p: Vector3) -> Color:
	var depth := clampf(-p.y / MAX_DEPTH, 0.0, 1.0)
	var c := Color(1.0, 0.98, 0.94).lerp(Color(0.62, 0.7, 0.82), depth)
	if p.y > 0.3:
		c = Color(1.12, 1.08, 1.0)
	var v := 0.94 + _noise.get_noise_2d(p.x * 0.7 + 90.0, p.z * 0.7) * 0.12
	return Color(c.r * v, c.g * v, c.b * v)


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
	var boat := Vessels.dive_boat()
	boat.position = Vector3(cx - 3.5, SEA_LEVEL + 0.1, z + 2.0)
	boat.rotation.y = 0.15
	add_child(boat)
	# Buoy marking the dive start.
	var buoy := Node3D.new()
	buoy.position = Vector3(cx + 6.0, SEA_LEVEL, z - 4.0)
	add_child(buoy)
	var buoy_model := Assets.model("ocean_buoy")
	buoy_model.scale = Vector3.ONE * 1.3
	buoy_model.position = Vector3(0, -0.15, 0)
	buoy.add_child(buoy_model)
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
	# Scanned rock texture on the shell (the safe room re-skins its own).
	var rock_surface := Assets.surface("rock_face_03", 5.0, col.lightened(0.4))
	for n in pk.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).material_override = rock_surface
	# Rough rocks on top so it reads as a natural dome from outside.
	for i in 6:
		var r := _rng.randf_range(1.5, 3.0)
		BuildKit.mesh(pk, BuildKit.low_poly_sphere(r, 6, 4),
				Vector3(_rng.randf_range(-size.x, size.x) * 0.4, size.y + t + r * 0.55, _rng.randf_range(-size.z, size.z) * 0.4),
				rock_surface)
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
	var yaw := _rng.randf_range(-0.5, 0.5) + (PI if _rng.randf() < 0.5 else 0.0)
	wreck.position = Vector3(x, floor_height(x, z) - 1.2, z)
	# Lies along the canyon, heeled over onto its side.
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
	# Cargo spilled around the hull: crates, barrels, cannons (GDD 4 side route).
	var debris := [["wooden_crate_01", 1.6], ["wooden_crate_01", 1.6], ["Barrel_01", 1.3], ["barrel_03", 1.3],
			["barrel_03", 1.3], ["cannon_01", 1.0], ["cannon_01", 1.0], ["old_military_crate", 1.0], ["treasure_chest", 1.0]]
	var spots: Array[Vector3] = []
	for k in debris.size():
		# Along the ship (local x) and off to either side (local z), never inside the hull.
		var side := 1.0 if k % 2 == 0 else -1.0
		var off := Vector3(_rng.randf_range(-9.0, 9.0), 0, side * _rng.randf_range(4.5, 9.0))
		var q := wreck.position + off.rotated(Vector3.UP, wreck.rotation.y)
		q.y = floor_height(q.x, q.z) - 0.05
		var prop := Assets.model(debris[k][0], Color(0.62, 0.66, 0.6))
		prop.position = q
		prop.rotation = Vector3(_rng.randf_range(-0.25, 0.25), _rng.randf() * TAU, _rng.randf_range(-0.25, 0.25))
		prop.scale = Vector3.ONE * float(debris[k][1])
		add_child(prop)
		spots.append(q)
	# Better loot by the wreck (side route, GDD 4).
	var loot := ["relic", "medkit", "battery", "pearl"]
	for k in loot.size():
		_add_pickup(spots[(k * 2 + 1) % spots.size()] + Vector3(0, 0.9, 0), loot[k])
	for i in 2:
		var school := FishSchool.new()
		school.kind = ["yellow", "sardine"][i]
		school.count = [18, 60][i]
		school.seed_value = seed_value + i
		school.position = wreck.position + Vector3(0, 6.0 + i * 3.0, 0)
		school.radius = 5.0 + i * 3.0
		add_child(school)
	var lurker := Wanderer.new()
	lurker.kind = "grouper"
	lurker.span = Vector3(5, 0.6, 3)
	lurker.period = 45.0
	lurker.phase = _rng.randf() * TAU
	lurker.position = wreck.position + Vector3(0, 2.5, 0)
	add_child(lurker)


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
	Station.dress_safe_room(pk, size, fy, -size.z * 0.5 + 11.0)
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
		decor.add_child(mi)
		return mi
	# Coral gardens in the sunlit part: clusters of mixed growth.
	for g in 34:
		var c0 := _random_floor_point(-0.04, 0.52, 0.9)
		if c0.y < -34.0 or c0.y > -1.2:
			continue
		for i in _rng.randi_range(4, 9):
			var a := _rng.randf() * TAU
			var r := _rng.randf_range(0.0, 3.5)
			var x := c0.x + cos(a) * r
			var z := c0.z + sin(a) * r
			var p := Vector3(x, floor_height(x, z) - 0.05, z)
			var col: Color = coral_colors[_rng.randi() % coral_colors.size()]
			match _rng.randi() % 7:
				0, 1:
					place.call(SeaLife.staghorn_mesh(_rng.randi() % 5, col), reef, p, _rng.randf_range(0.8, 1.6))
				2:
					place.call(SeaLife.brain_coral_mesh(_rng.randi() % 3, col.lerp(Color(0.8, 0.7, 0.4), 0.4)), reef, p, _rng.randf_range(0.4, 0.9))
				3:
					place.call(SeaLife.staghorn_mesh(_rng.randi() % 5, col), reef, p, _rng.randf_range(0.8, 1.4))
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
	# Seagrass meadows (multimesh, swaying).
	for m in 10:
		var c0 := _random_floor_point(-0.03, 0.4, 0.75)
		if c0.y > -1.0:
			continue
		var mmi := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = SeaLife.blade_mesh(0.7, 0.025, Color(0.35, 0.65, 0.3))
		mm.instance_count = 260
		for i in 260:
			var a := _rng.randf() * TAU
			var r := sqrt(_rng.randf()) * 5.0
			var x := c0.x + cos(a) * r
			var z := c0.z + sin(a) * r
			var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.6, 1.4))
			mm.set_instance_transform(i, Transform3D(b, Vector3(x, floor_height(x, z) - 0.05, z)))
		mmi.multimesh = mm
		mmi.material_override = SeaLife.creature_mat(2, {"amp": 0.25, "speed": 1.4, "height": 0.7, "sheen": 0.15})
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		decor.add_child(mmi)
	# Kelp forests.
	var kelp_mat := SeaLife.creature_mat(2, {"amp": 0.05, "speed": 0.7, "height": 9.0, "sheen": 0.2})
	for f in 7:
		var c0 := _random_floor_point(0.05, 0.55, 0.8)
		if c0.y < -30.0:
			continue
		for i in _rng.randi_range(8, 16):
			var x := c0.x + _rng.randf_range(-5, 5)
			var z := c0.z + _rng.randf_range(-5, 5)
			var h := minf(_rng.randf_range(5.0, 11.0), -floor_height(x, z) - 1.0)
			if h < 2.5:
				continue
			var k: MeshInstance3D = place.call(SeaLife.kelp_mesh(_rng.randi() % 4, snappedf(h, 1.0)), kelp_mat, Vector3(x, floor_height(x, z) - 0.1, z), 1.0, 0.05)
			k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Scanned rocks and boulders (CC0), sunk into the floor, with collision.
	var rock_meshes: Array = []
	for set_name in ["rock_moss_set_01", "rock_moss_set_02", "boulder_01", "namaqualand_boulder_02"]:
		rock_meshes.append_array(Assets.meshes(set_name))
	for i in 150:
		var p := _random_floor_point(-0.05, 1.0, 1.0)
		var info: Dictionary = rock_meshes[_rng.randi() % rock_meshes.size()]
		var aabb: AABB = info.aabb
		var target := _rng.randf_range(0.8, 3.2) * (1.6 if _rng.randf() < 0.15 else 1.0)
		var sc := target / maxf(aabb.size.x, aabb.size.z)
		var rock := StaticBody3D.new()
		rock.position = p
		rock.rotation = Vector3(_rng.randf_range(-0.15, 0.15), _rng.randf() * TAU, _rng.randf_range(-0.15, 0.15))
		decor.add_child(rock)
		var mi := MeshInstance3D.new()
		mi.mesh = info.mesh
		mi.scale = Vector3.ONE * sc
		mi.visibility_range_end = 120.0 if target > 2.0 else 70.0
		if target < 1.5:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Bottom centre of the mesh at the pivot, sunk a quarter into the sand.
		var c := aabb.get_center()
		mi.position = -Vector3(c.x, aabb.position.y + aabb.size.y * 0.25, c.z) * sc
		rock.add_child(mi)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = aabb.size * sc * Vector3(0.8, 0.75, 0.8)
		cs.shape = sh
		cs.position = Vector3(0, aabb.size.y * sc * 0.25, 0)
		rock.add_child(cs)
		# Starfish and anemones like rocks.
		if _rng.randf() < 0.3 and p.y > -40.0:
			var top := p + Vector3(_rng.randf_range(-0.2, 0.2) * target, aabb.size.y * sc * 0.7, _rng.randf_range(-0.2, 0.2) * target)
			place.call(SeaLife.starfish_mesh(_rng.randi() % 4), SeaLife.reef_mat(0.3), top, _rng.randf_range(0.8, 1.3), 0.3)
	# Pebbles: low-poly stones with the scanned rock texture (multimesh).
	var pebble_mat := SeaLife.textured_mat("rock_face_03", "", 0.25, 0.85)
	for v in 4:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = MeshLib.rock(v, Color(0.42, 0.4, 0.37), Color(0.36, 0.4, 0.33))
		mm.instance_count = 220
		for i in 220:
			var q := _random_floor_point(-0.04, 0.95, 0.95)
			var b := Basis.from_euler(Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf() * TAU, _rng.randf_range(-0.4, 0.4)))
			b = b.scaled(Vector3(1.0, _rng.randf_range(0.5, 0.9), 1.0) * _rng.randf_range(0.025, 0.09))
			mm.set_instance_transform(i, Transform3D(b, q))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = pebble_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		decor.add_child(mmi)
	# Conch shells (scanned, auto-LOD, only drawn up close).
	var shell_mesh: Mesh = Assets.meshes("lambis_shell")[0].mesh
	for i in 45:
		var q := _random_floor_point(-0.04, 0.7, 0.9)
		var sh_mi := MeshInstance3D.new()
		sh_mi.mesh = shell_mesh
		sh_mi.position = q
		sh_mi.rotation = Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf() * TAU, _rng.randf_range(-0.2, 0.2))
		sh_mi.scale = Vector3.ONE * _rng.randf_range(1.5, 2.5)
		sh_mi.visibility_range_end = 30.0
		sh_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		decor.add_child(sh_mi)
	# Starfish on the sand.
	for i in 40:
		var p := _random_floor_point(0.0, 0.7, 0.9)
		place.call(SeaLife.starfish_mesh(_rng.randi() % 4), SeaLife.reef_mat(0.3), p + Vector3(0, -0.01, 0), _rng.randf_range(0.8, 1.4), 0.05)
	# Crabs scuttling on the sand.
	for i in 18:
		var p := _random_floor_point(0.0, 0.6, 0.8)
		var crab := Crab.new()
		crab.variant = _rng.randi() % 3
		crab.zone = self
		crab.position = p
		crab.rotation.y = _rng.randf() * TAU
		decor.add_child(crab)
	# Bioluminescent plants deeper down (a hint of what is coming).
	for i in 110:
		var p := _random_floor_point(0.55, 1.0, 0.95)
		var c := Color(0.2, 0.9, 1.0) if _rng.randf() < 0.6 else Color(0.6, 0.4, 1.0)
		var hgt := _rng.randf_range(0.4, 1.2)
		BuildKit.mesh(decor, BuildKit.cylinder(0.02, 0.04, hgt, 4), p + Vector3(0, hgt * 0.5, 0), BuildKit.mat(c.darkened(0.5)))
		BuildKit.mesh(decor, BuildKit.low_poly_sphere(0.12, 5, 3), p + Vector3(0, hgt, 0), BuildKit.mat(c, 3.0))
	# Fish schools of different species.
	var kinds := ["reef", "tang", "yellow", "sardine", "angel", "sardine", "reef", "tang"]
	for i in kinds.size():
		var p := _random_floor_point(0.0, 0.62, 0.6)
		var school := FishSchool.new()
		school.kind = kinds[i]
		school.count = 70 if kinds[i] == "sardine" else _rng.randi_range(10, 24)
		school.seed_value = seed_value * 7 + i
		school.position = p + Vector3(0, _rng.randf_range(2.5, 6), 0)
		school.radius = _rng.randf_range(3, 8)
		school.speed = _rng.randf_range(0.25, 0.5)
		decor.add_child(school)
	# Big animals gliding through.
	var big := [["parrot", 0.15, Vector3(8, 1, 6), 70.0], ["parrot", 0.35, Vector3(6, 1, 8), 60.0],
			["turtle", 0.1, Vector3(14, 3, 10), 120.0], ["turtle", 0.4, Vector3(12, 2, 14), 140.0],
			["manta", 0.5, Vector3(16, 3, 18), 110.0], ["grouper", 0.75, Vector3(6, 1, 5), 80.0]]
	for b in big:
		var p := _random_floor_point(b[1], b[1] + 0.05, 0.3)
		var wd := Wanderer.new()
		wd.kind = b[0]
		wd.span = b[2]
		wd.period = b[3]
		wd.phase = _rng.randf() * TAU
		wd.position = p + Vector3(0, 4.0 if b[0] != "manta" else 9.0, 0)
		if b[0] == "manta":
			wd.position.y = minf(wd.position.y, -6.0)
		decor.add_child(wd)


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
