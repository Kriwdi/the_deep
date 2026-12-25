class_name EmberRift
extends WorldBuilder
## Stage 4, the other world: "Ember Rift". A spreading ridge far down under
## an overhang: black basalt, glowing cracks of magma, hot water. Warmth is
## no worry here; the fire is. Lava cracks scald the floor, geysers blast
## on a beat, and small volcanoes throw lava bombs over the routes.
## Stage 5 after it is the Caldera Heart.
##
##   Ash Rise         the start, on a basalt shelf
##   Lava Ledges      narrow, cracked and glowing (route "kelp")
##   Ash Terraces     wide steps of ash (route "terraces"), geysers
##   Magma Lake       the central basin: a glowing lake round a volcano
##   Obsidian Spires  black glass spikes (ruins)
##   The Vent         down to the tunnels and the safe room

func look() -> void:
	z.use_day_cycle = false
	z.tint_depth = 260.0
	z.strain_free_depth = 160.0
	z.light_offset = 200.0
	z.ambient_light = 0.95
	z.ambient_tint = Color(0.8, 0.42, 0.26, 1.0)
	z.water_shallow = Color(0.26, 0.14, 0.1)
	z.water_deep = Color(0.1, 0.05, 0.035)
	z.fog_scale = 0.6
	z.jelly_mult = 0.25
	z.urchin_mult = 0.3
	z.moray_mult = 0.4


func tint(p: Vector3) -> Color:
	var ash := smoothstep(0.2, 0.7, z._noise.get_noise_2d(p.x * 0.1 + 11.0, p.z * 0.1))
	var c := Color(0.32, 0.3, 0.3).lerp(Color(0.62, 0.58, 0.55), ash * 0.6)
	var sulphur := smoothstep(0.55, 0.85, z._noise.get_noise_2d(p.x * 0.3 - 40.0, p.z * 0.3))
	return c.lerp(Color(0.9, 0.75, 0.3), sulphur * 0.4)


func temperature(depth: float) -> float:
	return lerpf(14.0, 19.0, clampf((depth - 200.0) / 60.0, 0.0, 1.0))


func jelly_hue(r: RandomNumberGenerator) -> float:
	return r.randf_range(0.02, 0.06)


func loot() -> Array:
	# Burns call for medkits; warmth packs are nearly useless here.
	return [[["oxygen", 36], ["battery", 18], ["warmth", 4], ["flare", 10], ["medkit", 24]],
			[["oxygen", 24], ["battery", 12], ["warmth", 2], ["flare", 6], ["medkit", 24], ["coin", 20], ["relic", 10]], 0.55]


func wall_glow() -> Array:
	return [Color(1.0, 0.45, 0.12), Color(1.0, 0.75, 0.3)]


func scene_count() -> int:
	return 11


# ---------------------------------------------------------------- set pieces

func build_set_pieces() -> void:
	arrival_platform(Color(1.0, 0.8, 0.55), Color(0.4, 0.38, 0.36))
	z._build_air_pocket()
	var pk: AirPocket = z.pockets[z.pockets.size() - 1]
	z.blocked.append(Vector3(pk.position.x, pk.position.z, 10.0))
	_magma_lake()
	_obsidian_spires()


## The central basin: a lake of glowing magma crust round a volcano that
## throws bombs across the basin; a lost lander lies at the shore.
func _magma_lake() -> void:
	var b: Dictionary = z.layout.basin("wreck_basin")
	var c: Vector2 = b.c
	var tp: Vector4 = z.layout.path("to_sink").pts[0]
	var route := Vector2(tp.x - c.x, tp.y - c.y).normalized()
	var side := Vector2(-route.y, route.x) * (1.0 if rng.randf() < 0.5 else -1.0)
	var vc := z._floor(Vector3(c.x + side.x * 22.0, 0, c.y + side.y * 22.0))
	var cone := EmberCone.new()
	cone.zone = z
	cone.seed_value = z.seed_value + 101
	cone.period = 30.0
	cone.reach = 26.0
	cone.position = vc - Vector3(0, 0.5, 0)
	z.add_child(cone)
	z.blocked.append(Vector3(vc.x, vc.z, 9.0))
	# The lake: cracks radiating from the cone.
	for k in 5:
		var a := atan2(-side.y, -side.x) + rng.randf_range(-1.1, 1.1)
		var start := vc + Vector3(cos(a), 0, sin(a)) * 8.0
		_crack(start, Vector3(cos(a), 0, sin(a)), rng.randi_range(5, 8))
	# A lost lander at the edge, a crate under its legs.
	var p := z._floor(Vector3(c.x - side.x * 12.0, 0, c.y - side.y * 12.0))
	var root := Node3D.new()
	root.position = p
	root.rotation = Vector3(0.12, rng.randf() * TAU, -0.08)
	z.add_child(root)
	# A deep lander: a pressure sphere in a tubular cage on a skid ring,
	# thruster pods, a folded sample arm and a floodlight bar; scorched
	# underneath, one leg buckled where it came down hard.
	var st := MeshLib.begin()
	var hull := Color(0.86, 0.8, 0.7)
	var frame := Color(0.85, 0.48, 0.14)
	var steel := Color(0.45, 0.45, 0.43)
	MeshLib.sphere_into(st, Vector3(0, 2.2, 0), Vector3(1.4, 1.35, 1.4), hull, 16, 10)
	MeshLib.sphere_into(st, Vector3(0, 1.4, 0), Vector3(1.1, 0.5, 1.1), Color(0.2, 0.17, 0.15), 14, 5)
	# The hatch ring on top and the viewport.
	MeshLib.tube_into(st, [Vector3(0, 3.45, 0), Vector3(0, 3.7, 0)], [0.5, 0.5], 14, steel)
	MeshLib.tube_into(st, [Vector3(0, 2.35, 1.25), Vector3(0, 2.4, 1.48)], [0.42, 0.38], 14, steel)
	MeshLib.sphere_into(st, Vector3(0, 2.4, 1.48), Vector3(0.36, 0.36, 0.12), Color(0.1, 0.15, 0.2), 12, 5)
	# Cage: eight uprights between two rings.
	var lo := []
	var hi := []
	for k in 17:
		var a := TAU * k / 16.0
		lo.append(Vector3(cos(a) * 1.75, 1.05, sin(a) * 1.75))
		hi.append(Vector3(cos(a) * 1.55, 3.3, sin(a) * 1.55))
	MeshLib.tube_into(st, lo, lo.map(func(_q: Vector3) -> float: return 0.09), 6, frame, frame, false)
	MeshLib.tube_into(st, hi, hi.map(func(_q: Vector3) -> float: return 0.07), 6, frame, frame, false)
	for k in 8:
		var a := TAU * k / 8.0
		MeshLib.tube_into(st, [Vector3(cos(a) * 1.75, 1.05, sin(a) * 1.75), Vector3(cos(a) * 1.85, 2.2, sin(a) * 1.85), Vector3(cos(a) * 1.55, 3.3, sin(a) * 1.55)],
				[0.07, 0.07, 0.07], 6, frame)
	# Thruster pods on four sides.
	for k in 4:
		var a := TAU * k / 4.0 + PI / 4.0
		var o := Vector3(cos(a), 0, sin(a))
		MeshLib.tube_into(st, [o * 1.95 + Vector3(0, 2.9, 0), o * 1.95 + Vector3(0, 2.1, 0)], [0.24, 0.2], 10, hull.darkened(0.15))
		MeshLib.tube_into(st, [o * 1.95 + Vector3(0, 2.1, 0), o * 1.95 + Vector3(0, 1.9, 0)], [0.17, 0.22], 10, steel.darkened(0.4))
	# Legs with round feet; the fourth one buckled.
	for k in 4:
		var a2 := TAU * k / 4.0 + 0.4
		var top := Vector3(cos(a2) * 1.5, 1.1, sin(a2) * 1.5)
		var foot := Vector3(cos(a2) * 2.4, -0.1, sin(a2) * 2.4)
		var knee := (top + foot) * 0.5 + (Vector3(cos(a2), 0.6, sin(a2)) * 0.5 if k == 3 else Vector3.ZERO)
		MeshLib.tube_into(st, [top, knee, foot], [0.1, 0.085, 0.07], 7, steel)
		MeshLib.tube_into(st, [foot + Vector3(0, -0.02, 0), foot + Vector3(0, 0.1, 0)], [0.32, 0.26], 10, steel.darkened(0.2))
	# Floodlight bar and a folded sample arm with its basket.
	MeshLib.tube_into(st, [Vector3(-0.9, 3.55, 1.1), Vector3(0.9, 3.55, 1.1)], [0.06, 0.06], 6, steel)
	for x in [-0.7, 0.0, 0.7]:
		MeshLib.tube_into(st, [Vector3(x, 3.55, 1.1), Vector3(x, 3.5, 1.35)], [0.11, 0.13], 8, steel.darkened(0.3))
	MeshLib.tube_into(st, [Vector3(1.2, 1.4, 1.1), Vector3(1.6, 1.9, 1.6), Vector3(1.1, 1.3, 2.0)], [0.08, 0.07, 0.06], 7, frame.darkened(0.2))
	MeshLib.tube_into(st, [Vector3(0.6, 1.0, 1.9), Vector3(1.4, 1.0, 1.9)], [0.25, 0.25], 6, Color(0.3, 0.3, 0.28), Color(0.3, 0.3, 0.28), true)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	mi.material_override = SeaLife.textured_mat("painted_metal_shutter", "", 0.5, 0.45, 0.4, 0.55, 2.0)
	root.add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.7
	cs.shape = sph
	cs.position = Vector3(0, 2.2, 0)
	body.add_child(cs)
	root.add_child(body)
	var lamp := FlickerLight.new()
	lamp.light_color = Color(0.7, 0.9, 1.0)
	lamp.light_energy = 1.2
	lamp.omni_range = 8.0
	lamp.position = Vector3(0, 3.4, 1.7)
	root.add_child(lamp)
	z.blocked.append(Vector3(p.x, p.z, 5.0))
	var fwd := Vector3(side.x, 0, side.y)
	z._cell_candidates.append(z._floor(p - fwd * 3.5) + Vector3(0, 0.9, 0))
	z.add_crate(z._floor(p + Vector3(route.x, 0, route.y) * 3.5) + Vector3(0, -0.06, 0), LootCrate.CASE, ["medkit", "oxygen", "battery"])
	z.add_crate(z._floor(p - Vector3(route.x, 0, route.y) * 4.0) + Vector3(0, -0.06, 0), LootCrate.STRONG, ["relic", "coin", "medkit"])
	Logbook.tag(root, "lander")


## Spikes of black volcanic glass in the ruins basin, with a crate.
func _obsidian_spires() -> void:
	var b: Dictionary = z.layout.basin("ruins")
	var c: Vector2 = b.c
	var ctr := z._floor(Vector3(c.x, 0, c.y))
	var st := MeshLib.begin()
	for k in 14:
		var a := rng.randf() * TAU
		var r := rng.randf_range(5.0, float(b.r) * 0.85)
		var q := z._floor(ctr + Vector3(cos(a) * r, 0, sin(a) * r)) - ctr
		var h := rng.randf_range(3.0, 8.0)
		var lean := Vector3(rng.randf_range(-0.4, 0.4), 1.0, rng.randf_range(-0.4, 0.4)).normalized()
		MeshLib.tube_into(st, [q - Vector3(0, 0.5, 0), q + lean * h * 0.6, q + lean * h], [h * 0.14, h * 0.08, 0.02], 5, Color(0.05, 0.05, 0.07), Color(0.2, 0.12, 0.2))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, false)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.05
	m.metallic_specular = 1.0
	m.rim_enabled = true
	m.rim = 0.4
	mi.material_override = m
	mi.position = ctr
	mi.visibility_range_end = 140.0
	z._decor.add_child(mi)
	z.add_crate(ctr + Vector3(1.4, -0.06, -0.8), LootCrate.RUST, ["medkit", "pearl", "oxygen"])
	z._cell_candidates.append(z._floor(ctr + Vector3(-2.5, 0, 2.0)) + Vector3(0, 0.9, 0))
	z.blocked.append(Vector3(ctr.x, ctr.z, 4.0))


## A lava crack from `start` wandering along `dir` for n steps of ~1.8 m.
func _crack(start: Vector3, dir: Vector3, n: int) -> LavaCrack:
	var pts: Array = []
	var base := z._floor(start)
	var q := start
	var dv := dir
	for i in n:
		pts.append(z._floor(q) - base)
		dv = dv.rotated(Vector3.UP, rng.randf_range(-0.5, 0.5))
		q += dv * 1.8
	var lc := LavaCrack.new()
	lc.zone = z
	lc.pts = pts
	lc.seed_value = rng.randi()
	lc.position = base
	var hz := z.get_node_or_null("Hazards")
	(hz if hz else z._decor).add_child(lc)
	return lc


# ---------------------------------------------------------------- decor

## A cluster of hexagonal basalt columns.
func basalt_columns(p: Vector3, n: int, hmax: float) -> void:
	var st := MeshLib.begin()
	for k in n:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 2.4
		var q := Vector3(cos(a) * r, 0, sin(a) * r)
		q.y = z.floor_height(p.x + q.x, p.z + q.z) - p.y - 0.4
		var h := rng.randf_range(0.6, hmax) * (1.0 - r / 3.5)
		var col := Color(0.16, 0.15, 0.15).lerp(Color(0.3, 0.28, 0.27), rng.randf())
		MeshLib.tube_into(st, [q, q + Vector3(0, h, 0)], [0.42, 0.42], 6, col.darkened(0.2), col, true)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, false)
	mi.material_override = SeaLife.world_rock()
	mi.position = p
	mi.visibility_range_end = 120.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	z._decor.add_child(mi)


func scatter_decor() -> void:
	z.scatter_rocks(false)
	for i in int(30 * Zone.DENSITY):
		var p: Vector3 = z._random_floor_point(0.0, 1.0, 0.9)
		if z.is_blocked(p.x, p.z) or z._on_main_line(p):
			continue
		basalt_columns(p, rng.randi_range(6, 14), 3.5)
	# Pale vent life: tube worm tufts and shrimp swarms near the heat.
	var reef := SeaLife.world_rock()
	for g in int(40 * Zone.DENSITY):
		var c0: Vector3 = z._random_floor_point(0.0, 1.0, 0.8)
		for i in rng.randi_range(3, 7):
			var a := rng.randf() * TAU
			var p: Vector3 = z._floor(c0 + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 2.0)) - Vector3(0, 0.05, 0)
			place(SeaLife.tube_sponge_mesh(rng.randi() % 4, Color(0.9, 0.85, 0.8).lerp(Color(0.9, 0.3, 0.2), rng.randf() * 0.5)), reef, p, rng.randf_range(0.5, 1.0), 0.1, 60.0)
	for i in int(40 * Zone.DENSITY):
		z._glow_plant(z._random_floor_point(0.0, 1.0, 0.95))
	schools(["cave", "cave"], 0.8)


# ---------------------------------------------------------------- hazards

func hazards(hz: Node3D) -> void:
	# Lava cracks across the floor, thickest on the ledges.
	var made := 0
	for attempt in 200:
		if made >= int(26 * Zone.DENSITY):
			break
		var ids := ["kelp", "kelp", "hollow_path", "to_sink", "sink_rim"] if attempt % 3 else []
		var p: Vector3 = z._random_floor_point(0.05, 0.95, 0.7, ids)
		if z.is_blocked(p.x, p.z) or Vector2(p.x - z.spawn_point.x, p.z - z.spawn_point.z).length() < 16.0:
			continue
		var a := rng.randf() * TAU
		_crack(p, Vector3(cos(a), 0, sin(a)), rng.randi_range(4, 8))
		z.blocked.append(Vector3(p.x, p.z, 4.0))
		made += 1
	# Geysers on the terraces.
	made = 0
	for attempt in 120:
		if made >= int(12 * Zone.DENSITY):
			break
		var ids := ["terraces", "garden_path", "wreck_basin"] if attempt % 3 else []
		var p: Vector3 = z._random_floor_point(0.06, 0.6, 0.7, ids)
		if z.is_blocked(p.x, p.z) or z._on_main_line(p) or Vector2(p.x - z.spawn_point.x, p.z - z.spawn_point.z).length() < 18.0:
			continue
		var g := Geyser.new()
		g.period = rng.randf_range(11.0, 18.0)
		g.phase = rng.randf() * 20.0
		g.position = p - Vector3(0, 0.3, 0)
		hz.add_child(g)
		z.blocked.append(Vector3(p.x, p.z, 3.0))
		made += 1
	# Two more volcanoes along the routes.
	made = 0
	for attempt in 60:
		if made >= 2:
			break
		var p: Vector3 = z._random_floor_point(0.15 + made * 0.2, 0.3 + made * 0.2, 0.5)
		if z.is_blocked(p.x, p.z) or z._on_main_line(p):
			continue
		var cone := EmberCone.new()
		cone.zone = z
		cone.seed_value = z.seed_value + 7 + attempt
		cone.period = rng.randf_range(26.0, 36.0)
		cone.phase = rng.randf() * 30.0
		cone.reach = 20.0
		cone.position = p - Vector3(0, 0.6, 0)
		hz.add_child(cone)
		z.blocked.append(Vector3(p.x, p.z, 9.0))
		made += 1


# ---------------------------------------------------------------- route scenes

func detail_scene(p: Vector3, along: Vector3, _side: float) -> void:
	if rng.randf() < 0.55:
		basalt_columns(p, rng.randi_range(8, 16), 4.5)
	else:
		_crack(p, along.rotated(Vector3.UP, rng.randf_range(-1.0, 1.0)), rng.randi_range(3, 5))
		basalt_columns(p + along.cross(Vector3.UP) * 3.0, rng.randi_range(4, 7), 2.5)
