class_name WorldBuilder
extends RefCounted
## Base of the alternative worlds (see Biome): each one gives its stage a
## look of its own (water, light, rock colour), its own set pieces, decor
## and hazards, while Zone builds the shared parts (terrain from the
## world's layout, caves, drop, tunnels, safe room, cells, loot, signs).

var z: Zone
var rng: RandomNumberGenerator


func _init(zone: Zone) -> void:
	z = zone
	rng = zone._rng


## Water, light and hazard mix; runs before the layout is generated.
func look() -> void:
	pass


## Terrain colour at a point.
func tint(p: Vector3) -> Color:
	var depth := clampf(-p.y / z.tint_depth, 0.0, 1.0)
	return Color(1.0, 0.98, 0.94).lerp(Color(0.6, 0.68, 0.8), depth)


## Water temperature (°C) at a depth.
func temperature(depth: float) -> float:
	return lerpf(10.0, 7.0, clampf(depth / 200.0, 0.0, 1.0))


func jelly_hue(r: RandomNumberGenerator) -> float:
	return r.randf_range(0.7, 0.78)


## Loot tables [wood, rust, rust share] (see Zone._scatter_loot).
func loot() -> Array:
	return [[["oxygen", 32], ["battery", 20], ["warmth", 18], ["flare", 12], ["medkit", 10], ["pearl", 8]],
			[["oxygen", 24], ["battery", 12], ["warmth", 12], ["flare", 8], ["medkit", 16], ["coin", 20], ["relic", 8]], 0.5]


func build_set_pieces() -> void:
	arrival_platform(Color(0.5, 0.5, 0.5))
	z._build_air_pocket()


func scatter_decor() -> void:
	z.scatter_rocks(false)


func hazards(_hz: Node3D) -> void:
	pass


## How many route scenes ZoneDetail places.
func scene_count() -> int:
	return 10


## Two colours of the glowing growth on the walls (ZoneDetail).
func wall_glow() -> Array:
	return [Color(0.2, 0.85, 0.8), Color(0.45, 0.6, 1.0)]


## A route scene for ZoneDetail (p on the floor, along the route, side ±1).
func detail_scene(_p: Vector3, _along: Vector3, _side: float) -> void:
	pass


# ---------------------------------------------------------------- helpers

## The team arrives on a weighted platform at the foot of a line from above,
## with a work lamp and the start pack.
func arrival_platform(lamp_col: Color, frame_col: Color = Color(0.45, 0.42, 0.38)) -> Vector3:
	var st: Dictionary = z.layout.basin("lagoon")
	var c: Vector2 = st.c
	var fl := z._floor(Vector3(c.x, 0, c.y))
	z.spawn_point = fl + Vector3(-1.6, 6.0, -0.8)
	var root := Node3D.new()
	root.name = "Arrival"
	root.position = fl
	z.add_child(root)
	var stl := MeshLib.begin()
	MeshLib.box_into(stl, Vector3(0, 0.12, 0), Vector3(2.4, 0.12, 2.4), frame_col)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			MeshLib.tube_into(stl, [Vector3(sx * 2.2, 0.2, sz * 2.2), Vector3(0, 3.6, 0)], [0.05, 0.04], 5, frame_col.darkened(0.2))
	var roof_y := z.roof_height(fl.x, fl.z)
	var top := (roof_y - fl.y) if roof_y < INF else 60.0
	MeshLib.tube_into(stl, [Vector3(0, 3.6, 0), Vector3(0.2, top, 0.3)], [0.035, 0.035], 4, Color(0.3, 0.3, 0.3))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(stl, false)
	mi.material_override = Wrecks.material()
	root.add_child(mi)
	BuildKit.box(root, Vector3(0, 0.12, 0), Vector3(4.8, 0.24, 4.8), frame_col)
	var lamp := OmniLight3D.new()
	lamp.light_color = lamp_col
	lamp.light_energy = 2.2
	lamp.omni_range = 16.0
	lamp.position = Vector3(1.8, 2.4, 1.8)
	root.add_child(lamp)
	BuildKit.mesh(root, BuildKit.low_poly_sphere(0.16), lamp.position, BuildKit.mat(lamp_col, 4.0))
	z.blocked.append(Vector3(fl.x, fl.z, 5.0))
	z.add_supply_crate(fl + Vector3(0.2, 0.24, -0.7), 0.0)
	return fl


## A mesh instance under the zone's decor.
func place(mesh: Mesh, mat: Material, p: Vector3, scl: float, tilt: float = 0.1, range_end: float = 80.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = p
	mi.rotation = Vector3(rng.randf_range(-tilt, tilt), rng.randf() * TAU, rng.randf_range(-tilt, tilt))
	mi.scale = Vector3.ONE * scl
	mi.visibility_range_end = range_end
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	z._decor.add_child(mi)
	return mi


## Fish schools of the given kinds over the first part of the route.
func schools(kinds: Array, p_max: float = 0.7) -> void:
	for i in kinds.size():
		var p3: Vector3 = z._random_floor_point(0.0, p_max, 0.6)
		var school := FishSchool.new()
		school.kind = kinds[i]
		school.count = 60 if kinds[i] == "sardine" else rng.randi_range(8, 14)
		school.seed_value = z.seed_value * 11 + i
		school.position = p3 + Vector3(0, rng.randf_range(3.0, 7.0), 0)
		school.radius = rng.randf_range(4, 8)
		school.speed = rng.randf_range(0.2, 0.4)
		z._decor.add_child(school)


## The shared clock (Dive.elapsed) so timed hazards agree between peers.
static func clock(tree: SceneTree) -> float:
	var dive := tree.get_first_node_in_group("dive")
	if dive and "elapsed" in dive:
		return float(dive.elapsed)
	return Time.get_ticks_msec() / 1000.0


static func local_diver(tree: SceneTree) -> Diver:
	for d in tree.get_nodes_in_group("divers"):
		if (d as Diver).is_local:
			return d
	return null
