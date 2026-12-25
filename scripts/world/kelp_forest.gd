class_name KelpForest
extends WorldBuilder
## Stage 2, the other world: "Kelp Forest". A drowned valley under a rock
## shelf, grown over by giant kelp that reaches up to the roof. Green,
## dappled and alive (schools, crabs, urchin barrens), but restless: every
## few seconds a swell sweeps through (SurgeSwell) and throws divers into
## fire anemones (StingerPatch) or onto gas pods that burst (GasPod).
##
##   Kelp Gate        the start: an anchored platform at the forest edge
##   Surge Channel    narrow and fast (route "kelp"): the swell is strongest
##   Kelp Cathedral   wide valley (route "terraces"): the tallest kelp
##   Research Habitat a flooded seafloor lab in the central basin
##   Urchin Barrens   bare rock grazed clean, urchins and pods everywhere
##   The Drop         the sinkhole down to the tunnels and the safe room

const SWAY := {"amp": 0.07, "speed": 0.55, "height": 14.0, "sheen": 0.25}


func look() -> void:
	z.use_day_cycle = false
	z.tint_depth = 140.0
	z.strain_free_depth = 70.0
	z.light_offset = 62.0  # bright green water down to the cathedral, dark only near the drop
	z.ambient_light = 0.9
	z.water_shallow = Color(0.16, 0.5, 0.32)
	z.water_deep = Color(0.03, 0.12, 0.07)
	z.fog_scale = 0.75
	z.jelly_mult = 0.5
	z.urchin_mult = 1.6
	z.moray_mult = 0.5


func roof(rf: RockRoof) -> void:
	rf.area = Rect2(ZoneLayout.X_MIN - Zone.BAND, ZoneLayout.Z_MIN - Zone.BAND,
			ZoneLayout.X_MAX - ZoneLayout.X_MIN + Zone.BAND * 2.0, ZoneLayout.Z_MAX - ZoneLayout.Z_MIN + Zone.BAND * 2.0)
	rf.base_y = -26.0
	rf.relief = 5.0


func tint(p: Vector3) -> Color:
	var depth := clampf(-p.y / z.tint_depth, 0.0, 1.0)
	var c := Color(0.9, 0.86, 0.7).lerp(Color(0.5, 0.56, 0.48), depth)
	var n := z._noise.get_noise_2d(p.x * 0.6, p.z * 0.6)
	return c.lerp(Color(0.62, 0.7, 0.45), clampf(n * 1.5, 0.0, 0.45))


func temperature(depth: float) -> float:
	return lerpf(12.0, 9.0, clampf((depth - 50.0) / 80.0, 0.0, 1.0))


func jelly_hue(r: RandomNumberGenerator) -> float:
	return r.randf_range(0.08, 0.13)  # amber sea nettles


func loot() -> Array:
	# A green, living place: more food for the lungs (oxygen) and the medkits
	# the stings call for.
	return [[["oxygen", 36], ["battery", 18], ["warmth", 10], ["flare", 12], ["medkit", 16], ["pearl", 8]],
			[["oxygen", 24], ["battery", 12], ["warmth", 8], ["flare", 8], ["medkit", 20], ["coin", 20], ["relic", 8]], 0.45]


func wall_glow() -> Array:
	return [Color(0.55, 0.95, 0.35), Color(0.95, 0.75, 0.3)]


func scene_count() -> int:
	return 10


# ---------------------------------------------------------------- set pieces

func build_set_pieces() -> void:
	arrival_platform(Color(1.0, 0.88, 0.62), Color(0.5, 0.44, 0.32))
	z._build_air_pocket()
	var pk: AirPocket = z.pockets[z.pockets.size() - 1]
	z.blocked.append(Vector3(pk.position.x, pk.position.z, 10.0))
	_habitat()
	_urchin_barrens()
	_cathedral_shrine()


## A flooded seafloor research habitat: a long pressure hull on legs with
## lit portholes, a moon pool hatch underneath and its gear spilled round.
func _habitat() -> void:
	var b: Dictionary = z.layout.basin("wreck_basin")
	var c: Vector2 = b.c
	var tp: Vector4 = z.layout.path("to_sink").pts[0]
	var route := Vector2(tp.x - c.x, tp.y - c.y).normalized()
	var side := Vector2(-route.y, route.x) * (1.0 if rng.randf() < 0.5 else -1.0)
	var p := z._floor(Vector3(c.x + side.x * 17.0, 0, c.y + side.y * 17.0))
	var root := Node3D.new()
	root.name = "Habitat"
	root.position = p
	root.rotation.y = atan2(route.x, route.y)
	z.add_child(root)
	Logbook.tag(root, "habitat")
	var st := MeshLib.begin()
	var hull := Color(0.82, 0.8, 0.7)
	var band := Color(0.85, 0.55, 0.15)
	var secs := []
	for i in 12:
		var t := i / 11.0
		var s := pow(sin(clampf(t, 0.03, 0.97) * PI), 0.25)
		secs.append([-6.0 + t * 12.0, 3.0, 1.9 * s, 1.9 * s])
	MeshLib.loft_into(st, secs, 18, func(_t: float, a: float, _p: Vector3) -> Color:
		return band if absf(sin(a)) < 0.18 else hull)
	# Legs and footpads.
	for sx: float in [-1.0, 1.0]:
		for zz: float in [-4.0, 0.0, 4.0]:
			MeshLib.tube_into(st, [Vector3(sx * 1.2, 1.6, zz), Vector3(sx * 2.3, -0.4, zz)], [0.12, 0.1], 6, Color(0.45, 0.42, 0.35))
			MeshLib.box_into(st, Vector3(sx * 2.3, -0.35, zz), Vector3(0.45, 0.08, 0.45), Color(0.4, 0.38, 0.32))
	# Hull frames every two metres, a pipe run along each flank and a
	# viewing dome at the bow (decoration: its own random stream).
	var deco := RandomNumberGenerator.new()
	deco.seed = z.seed_value * 31 + 7
	for i in 7:
		var zz := -5.0 + i * (10.0 / 6.0)
		var ring := []
		for k in 21:
			var a := TAU * k / 20.0
			ring.append(Vector3(cos(a) * 1.96, 3.0 + sin(a) * 1.96, zz))
		MeshLib.tube_into(st, ring, ring.map(func(_q: Vector3) -> float: return 0.07), 5, hull.darkened(0.3), hull.darkened(0.3), false)
	for sx: float in [-1.0, 1.0]:
		MeshLib.tube_into(st, [Vector3(sx * 1.75, 4.2, -5.0), Vector3(sx * 1.92, 3.9, 0.0), Vector3(sx * 1.75, 4.2, 5.0)], [0.08, 0.08, 0.08], 6, Color(0.5, 0.48, 0.42))
	MeshLib.sphere_into(st, Vector3(0, 3.0, -6.0), Vector3(1.05, 1.05, 0.55), Color(0.55, 0.75, 0.8), 14, 8)
	# Fouling: barnacle crusts and weed tufts on the upper hull.
	for k in 40:
		var a := deco.randf_range(0.15, PI - 0.15)
		var zz := deco.randf_range(-5.2, 5.2)
		var q := Vector3(cos(a) * 1.9, 3.0 + sin(a) * 1.9, zz)
		MeshLib.sphere_into(st, q, Vector3.ONE * deco.randf_range(0.05, 0.12), Color(0.55, 0.52, 0.45).darkened(deco.randf() * 0.3), 5, 3)
	# Conning tower with the entry hatch, and the moon pool trunk below.
	MeshLib.tube_into(st, [Vector3(0, 4.6, 2.5), Vector3(0, 5.8, 2.5)], [0.75, 0.75], 12, hull.darkened(0.1))
	MeshLib.tube_into(st, [Vector3(0, 1.2, -1.5), Vector3(0, 0.4, -1.5)], [0.7, 0.75], 12, hull.darkened(0.25))
	# Antenna mast and a float buoy line up into the kelp.
	MeshLib.tube_into(st, [Vector3(0.5, 5.8, 2.5), Vector3(0.6, 9.0, 2.6)], [0.05, 0.03], 4, Color(0.4, 0.4, 0.4))
	MeshLib.tube_into(st, [Vector3(-1.4, 4.4, -4.0), Vector3(-1.2, 16.0, -3.8)], [0.02, 0.02], 3, Color(0.3, 0.3, 0.25))
	MeshLib.sphere_into(st, Vector3(-1.2, 16.4, -3.8), Vector3.ONE * 0.45, band, 10, 6)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	mi.material_override = SeaLife.textured_mat("painted_metal_shutter", "", 0.5, 0.45, 0.4, 0.55, 2.0)
	root.add_child(mi)
	for k in 5:
		var w := MeshInstance3D.new()
		w.mesh = SeaLife.kelp_mesh(k % 4, deco.randf_range(2.5, 4.0))
		w.material_override = SeaLife.creature_mat(2, {"amp": 0.25, "speed": 0.8, "height": 3.0, "sheen": 0.15})
		w.position = Vector3(deco.randf_range(-1.2, 1.2), 4.8, deco.randf_range(-4.5, 4.5))
		w.visibility_range_end = 90.0
		root.add_child(w)
	# Portholes: little lit discs along both sides.
	var glass := BuildKit.mat(Color(1.0, 0.85, 0.55), 3.0)
	for sx: float in [-1.0, 1.0]:
		for i in 5:
			var zz := -4.0 + i * 2.0
			var g := BuildKit.mesh(root, BuildKit.cylinder(0.28, 0.28, 0.08, 10), Vector3(sx * 1.88, 3.2, zz), glass,
					Vector3(0, 0, PI * 0.5))
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 2:
		var lamp := FlickerLight.new()
		lamp.light_color = Color(1.0, 0.8, 0.5)
		lamp.light_energy = 1.3
		lamp.omni_range = 8.0
		lamp.position = Vector3(2.6 if i == 0 else -2.6, 3.2, -1.0 + i * 2.0)
		root.add_child(lamp)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 1.95
	cap.height = 12.0
	cs.shape = cap
	cs.position = Vector3(0, 3.0, 0)
	cs.rotation.x = PI * 0.5
	body.add_child(cs)
	root.add_child(body)
	z.blocked.append(Vector3(p.x, p.z, 9.0))
	var fwd := Vector3(side.x, 0, side.y)
	var along := Vector3(route.x, 0, route.y)
	z._cell_candidates.append(z._floor(p - fwd * 5.0 + along * 2.0) + Vector3(0, 0.9, 0))
	z.add_crate(z._floor(p - fwd * 3.6 - along * 3.0) + Vector3(0, -0.06, 0), LootCrate.CASE, ["medkit", "oxygen", "battery"])
	z.add_crate(z._floor(p + fwd * 4.0 + along * 5.0) + Vector3(0, -0.06, 0), LootCrate.STRONG, ["relic", "coin", "medkit"])
	# Spilled gear: sample racks and tanks lying round the legs.
	for k in 6:
		var a := rng.randf() * TAU
		var q := z._floor(p + Vector3(cos(a), 0, sin(a)) * rng.randf_range(4.0, 8.0))
		var m := Assets.model(["small_lpg_tank", "metal_tool_chest", "barrel_03"][k % 3], Color(0.7, 0.72, 0.65))
		m.position = q - Vector3(0, 0.06, 0)
		m.rotation = Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-1.4, 1.4))
		for n in m.find_children("*", "MeshInstance3D", true, false):
			(n as MeshInstance3D).visibility_range_end = 60.0
		z._decor.add_child(m)


## The ruins basin is an urchin barren: kelp grazed away, purple urchins
## carpeting the rock round a lost dive sled, and a crate among them.
func _urchin_barrens() -> void:
	var b: Dictionary = z.layout.basin("ruins")
	var c: Vector2 = b.c
	var ctr := z._floor(Vector3(c.x, 0, c.y))
	z.add_crate(ctr + Vector3(1.5, -0.06, -1.0), LootCrate.RUST, ["oxygen", "pearl", "battery"])
	z._cell_candidates.append(z._floor(ctr + Vector3(-3.0, 0, 2.5)) + Vector3(0, 0.9, 0))
	var hz := z.get_node_or_null("Hazards")
	var parent: Node = hz if hz else z
	for i in int(26 * Zone.DENSITY):
		var a := rng.randf() * TAU
		var r := rng.randf_range(3.5, float(b.r) * 0.8)
		var q := z._floor(ctr + Vector3(cos(a) * r, 0, sin(a) * r))
		if z.is_blocked(q.x, q.z):
			continue
		var u := Urchin.new()
		u.position = q + Vector3(0, 0.15, 0)
		parent.add_child(u)
	z.blocked.append(Vector3(ctr.x, ctr.z, 4.0))


## In the kelp hollow the tallest stalks ring an old stone marker: a shrine
## the first divers left, with offerings and a strong box.
func _cathedral_shrine() -> void:
	var b: Dictionary = z.layout.basin("kelp_hollow")
	var c: Vector2 = b.c
	var ctr := z._floor(Vector3(c.x, 0, c.y))
	var st := MeshLib.begin()
	MeshLib.box_into(st, Vector3(0, 1.1, 0), Vector3(0.45, 1.2, 0.3), Color(0.55, 0.56, 0.5), Basis(Vector3.UP, rng.randf()))
	MeshLib.box_into(st, Vector3(0, 0.1, 0), Vector3(1.1, 0.12, 1.1), Color(0.5, 0.5, 0.46))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, false)
	mi.material_override = BuildKit.mat(Color(1, 1, 1))
	mi.position = ctr
	z._decor.add_child(mi)
	var kelp_mat := SeaLife.creature_mat(2, SWAY)
	for k in 14:
		var a := TAU * k / 14.0
		var q := z._floor(ctr + Vector3(cos(a), 0, sin(a)) * rng.randf_range(6.0, 8.0))
		var h := _kelp_height(q, 26.0)
		if h > 3.0:
			place(SeaLife.kelp_mesh(k % 4, h), kelp_mat, q - Vector3(0, 0.1, 0), 1.0, 0.04, 140.0)
	z.add_crate(ctr + Vector3(2.0, -0.06, 1.2), LootCrate.STRONG, ["pearl", "coin", "flare"])
	z.blocked.append(Vector3(ctr.x, ctr.z, 3.0))


# ---------------------------------------------------------------- decor

func _kelp_height(q: Vector3, cap: float) -> float:
	var room := z.roof_height(q.x, q.z) - q.y - 2.5
	return snappedf(clampf(minf(cap, room), 0.0, 26.0), 2.0)


func scatter_decor() -> void:
	z.scatter_rocks(true)
	var reef := SeaLife.world_rock()
	# The forest: groves along the whole route, taller in the cathedral
	# valley, thinner in the surge channel and the barrens. Stalks are
	# batched into MultiMeshes per 64 m cell and stalk shape.
	var buckets := {}
	for g in int(150 * Zone.DENSITY):
		var c0: Vector3 = z._random_floor_point(0.0, 0.92, 0.85)
		var id := _nearest_id(c0)
		if id in ["ruins", "sink_rim", "cenote"]:
			continue
		var n := rng.randi_range(4, 8) if id == "kelp" else rng.randi_range(8, 16)
		var cap := 24.0 if id in ["terraces", "kelp_hollow"] else 16.0
		for i in n:
			var q := z._floor(c0 + Vector3(rng.randf_range(-5, 5), 0, rng.randf_range(-5, 5)))
			if z.is_blocked(q.x, q.z):
				continue
			var h := _kelp_height(q, rng.randf_range(cap * 0.45, cap))
			if h < 4.0:
				continue
			var key := "%d,%d|%d|%d" % [floori(q.x / 64.0), floori(q.z / 64.0), rng.randi() % 4, int(h)]
			if not buckets.has(key):
				buckets[key] = []
			var tr := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.0, rng.randf_range(0.9, 1.08), 1.0)),
					q - Vector3(0, 0.1, 0))
			buckets[key].append(tr)
	var kelp_mat := SeaLife.creature_mat(2, SWAY)
	for key: String in buckets:
		var parts := key.split("|")
		var list: Array = buckets[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = SeaLife.kelp_mesh(int(parts[1]), float(parts[2]))
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = kelp_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 150.0
		z._decor.add_child(mmi)
	# Understory: low brown algae, sponges and plain anemones.
	var cols := [Color(0.75, 0.6, 0.25), Color(0.55, 0.6, 0.2), Color(0.8, 0.4, 0.3), Color(0.45, 0.55, 0.35)]
	for g in int(70 * Zone.DENSITY):
		var c0: Vector3 = z._random_floor_point(0.0, 1.0, 0.9)
		for i in rng.randi_range(3, 6):
			var a := rng.randf() * TAU
			var p: Vector3 = z._floor(c0 + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 3.0)) - Vector3(0, 0.05, 0)
			var col: Color = cols[rng.randi() % cols.size()]
			if rng.randf() < 0.55:
				var bl := place(SeaLife.blade_mesh(rng.randf_range(0.6, 1.4), 0.12, col), SeaLife.creature_mat(2, {"amp": 0.2, "speed": 1.1, "height": 1.2, "sheen": 0.15, "widen": 0.05}), p, rng.randf_range(0.8, 1.4), 0.1, 60.0)
				bl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				place(SeaLife.tube_sponge_mesh(rng.randi() % 4, col), reef, p, rng.randf_range(0.6, 1.2), 0.1, 70.0)
	for i in int(90 * Zone.DENSITY):
		z._glow_plant(z._random_floor_point(0.0, 1.0, 0.95))
	# Life: schools in the canopy, a turtle and a few crabs.
	schools(["sardine", "reef", "sardine", "reef", "sardine"], 0.85)
	for i in 3:
		var w := Wanderer.new()
		w.kind = ["turtle", "grouper", "parrot"][i]
		w.position = z._random_floor_point(0.1, 0.8, 0.5) + Vector3(0, 6.0, 0)
		w.span = Vector3(14, 3, 14)
		w.period = rng.randf_range(50.0, 80.0)
		w.phase = rng.randf() * TAU
		z._decor.add_child(w)
	for i in int(14 * Zone.DENSITY):
		var cr := Crab.new()
		cr.variant = rng.randi() % 3
		cr.zone = z
		cr.position = z._random_floor_point(0.0, 1.0, 0.8)
		z._decor.add_child(cr)


func _nearest_id(p: Vector3) -> String:
	var best := ""
	var bd := INF
	for s in z.layout.samples:
		var d := Vector2(p.x, p.z).distance_squared_to(s.p)
		if d < bd:
			bd = d
			best = s.id
	return best


# ---------------------------------------------------------------- hazards

func hazards(hz: Node3D) -> void:
	var sw := SurgeSwell.new()
	sw.name = "Swell"
	sw.zone = z
	hz.add_child(sw)
	# Fire anemones: along the edges of the routes, thick in the surge
	# channel where the swell throws you about.
	var made := 0
	for attempt in 200:
		if made >= int(34 * Zone.DENSITY):
			break
		var p: Vector3 = z._random_floor_point(0.04, 0.95, 0.85, ["kelp", "kelp", "to_sink", "terraces", "hollow_path", "garden_path"] if attempt % 3 else [])
		if z.is_blocked(p.x, p.z) or Vector2(p.x - z.spawn_point.x, p.z - z.spawn_point.z).length() < 18.0:
			continue
		var sp := StingerPatch.new()
		sp.radius = rng.randf_range(1.3, 2.4)
		sp.seed_value = z.seed_value * 13 + attempt
		sp.position = p
		hz.add_child(sp)
		z.blocked.append(Vector3(p.x, p.z, sp.radius + 0.5))
		made += 1
	# Gas pods: in clusters on the floor, most of all in the barrens and on
	# the way to the drop.
	made = 0
	for attempt in 200:
		if made >= int(40 * Zone.DENSITY):
			break
		var ids := ["ruins", "ruins_path", "to_sink", "sink_rim", "garden_path"] if attempt % 2 else []
		var p: Vector3 = z._random_floor_point(0.08, 1.0, 0.8, ids)
		if z.is_blocked(p.x, p.z) or Vector2(p.x - z.spawn_point.x, p.z - z.spawn_point.z).length() < 22.0:
			continue
		for k in rng.randi_range(1, 3):
			var q := z._floor(p + Vector3(rng.randf_range(-2.5, 2.5), 0, rng.randf_range(-2.5, 2.5)))
			var gp := GasPod.new()
			gp.seed_value = z.seed_value + attempt * 7 + k
			gp.position = q - Vector3(0, 0.05, 0)
			gp.rotation.y = rng.randf() * TAU
			hz.add_child(gp)
			made += 1
		z.blocked.append(Vector3(p.x, p.z, 3.0))


# ---------------------------------------------------------------- route scenes

## A holdfast tangle: a fallen giant kelp, its root ball torn up, with
## lost gear caught in it, or a ring of rocks with a lone tall stalk.
func detail_scene(p: Vector3, along: Vector3, _side: float) -> void:
	var st := MeshLib.begin()
	var brown := Color(0.42, 0.34, 0.16)
	if rng.randf() < 0.6:
		var dir := along.rotated(Vector3.UP, rng.randf_range(-0.8, 0.8))
		var pts := []
		var radii := []
		for i in 8:
			var t := i / 7.0
			var q := p + dir * t * rng.randf_range(7.0, 9.0) + Vector3(0, 0.25 + sin(t * 5.0) * 0.15, 0)
			q.y = maxf(q.y, z.floor_height(q.x, q.z) + 0.15)
			pts.append(q - p)
			radii.append(0.09 * (1.0 - t * 0.5))
		MeshLib.tube_into(st, pts, radii, 5, brown.darkened(0.3), brown)
		for k in 10:
			var a := TAU * k / 10.0
			MeshLib.tube_into(st, [Vector3(0, 0.35, 0), Vector3(cos(a) * 0.7, rng.randf_range(0.0, 0.5), sin(a) * 0.7)], [0.08, 0.03], 4, brown.darkened(0.4))
		var mi := MeshInstance3D.new()
		mi.mesh = MeshLib.finish(st, true)
		mi.material_override = SeaLife.world_rock()
		mi.position = p
		mi.visibility_range_end = 90.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		z._decor.add_child(mi)
		if rng.randf() < 0.5:
			var m := Assets.model(["lifebuoy", "barrel_03", "old_military_crate"][rng.randi() % 3], Color(0.65, 0.7, 0.6))
			m.position = p + dir * 3.0 + Vector3(0, 0.2, 0)
			m.position.y = z.floor_height(m.position.x, m.position.z)
			m.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))
			for n in m.find_children("*", "MeshInstance3D", true, false):
				(n as MeshInstance3D).visibility_range_end = 60.0
			z._decor.add_child(m)
	else:
		var rocks := z._rock_meshes()
		for k in 5:
			var a := TAU * k / 5.0 + rng.randf()
			z._rock(rocks, z._floor(p + Vector3(cos(a), 0, sin(a)) * 2.2), rng.randf_range(0.5, 0.9), false, Color(0.85, 0.82, 0.7))
		var h := _kelp_height(p, 24.0)
		if h > 4.0:
			place(SeaLife.kelp_mesh(rng.randi() % 4, h), SeaLife.creature_mat(2, SWAY), p, 1.0, 0.03, 140.0)
		if rng.randf() < 0.4:
			var sp := StingerPatch.new()
			sp.radius = 1.2
			sp.seed_value = z.seed_value + int(p.x * 13.0)
			sp.position = z._floor(p + along * 3.0)
			z._decor.add_child(sp)
