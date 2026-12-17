class_name FrozenTrench
extends WorldBuilder
## Stage 3, the other world: "Frozen Trench". A deep cleft under a polar
## ice shelf. The water is below freezing and clear as glass: the cold is
## the enemy (warmth drains almost twice as fast as in the mine), so the
## team hops between warm seeps and the warm air pocket. Brinicles hang
## from the ice and freeze whatever brushes them, great icicles drop on
## divers passing underneath.
##
##   Ice Hole         the start: light falls through the hole the team
##                    came down; the line hangs from it
##   Brinicle Gorge   narrow and deep (route "kelp"), hung with brinicles
##   Shelf Terraces   wide steps right under the ice (route "terraces"),
##                    icicles overhead
##   Drill Camp       the old research drill string in the central basin
##   Ice Cave         blocks of old ice fallen from the shelf (ruins)
##   The Drop         down to the tunnels and the safe room

const ICE_Y := -96.0


func look() -> void:
	z.use_day_cycle = false
	z.tint_depth = 200.0
	z.strain_free_depth = 126.0
	z.light_offset = 104.0  # pale light through the ice near the top
	z.ambient_light = 0.62
	z.water_shallow = Color(0.2, 0.42, 0.55)
	z.water_deep = Color(0.03, 0.08, 0.13)
	z.fog_scale = 0.42
	z.jelly_mult = 0.7
	z.urchin_mult = 0.4
	z.moray_mult = 0.35


func roof(rf: RockRoof) -> void:
	rf.area = Rect2(ZoneLayout.X_MIN - Zone.BAND, ZoneLayout.Z_MIN - Zone.BAND,
			ZoneLayout.X_MAX - ZoneLayout.X_MIN + Zone.BAND * 2.0, ZoneLayout.Z_MAX - ZoneLayout.Z_MIN + Zone.BAND * 2.0)
	rf.base_y = ICE_Y
	rf.relief = 3.0
	rf.color = Color(0.78, 0.87, 0.96)
	rf.tip_chance = 0.16
	rf.tip_len = Vector2(1.0, 3.5)


func tint(p: Vector3) -> Color:
	var depth := clampf((-p.y - 100.0) / 90.0, 0.0, 1.0)
	var c := Color(0.72, 0.76, 0.82).lerp(Color(0.5, 0.54, 0.62), depth)
	var frost := smoothstep(0.15, 0.6, z._noise.get_noise_2d(p.x * 0.25 + 40.0, p.z * 0.25))
	return c.lerp(Color(0.95, 0.97, 1.0), frost * 0.6)


func temperature(depth: float) -> float:
	return lerpf(0.5, -1.2, clampf((depth - 110.0) / 70.0, 0.0, 1.0))


func jelly_hue(r: RandomNumberGenerator) -> float:
	return r.randf_range(0.5, 0.56)  # ghostly cyan


func loot() -> Array:
	# The cold makes heat packs the thing to find.
	return [[["oxygen", 30], ["battery", 18], ["warmth", 34], ["flare", 10], ["medkit", 8]],
			[["oxygen", 22], ["battery", 12], ["warmth", 24], ["flare", 6], ["medkit", 14], ["coin", 16], ["relic", 6]], 0.5]


func wall_glow() -> Array:
	return [Color(0.55, 0.85, 1.0), Color(0.85, 0.95, 1.0)]


func scene_count() -> int:
	return 11


# ---------------------------------------------------------------- set pieces

func build_set_pieces() -> void:
	var fl := arrival_platform(Color(0.85, 0.92, 1.0), Color(0.55, 0.55, 0.6))
	_ice_hole(fl)
	z._build_air_pocket()
	var pk: AirPocket = z.pockets[z.pockets.size() - 1]
	pk.warm = true
	z.blocked.append(Vector3(pk.position.x, pk.position.z, 10.0))
	_drill_camp()
	_ice_cave()


## The hole in the shelf the team came down through: a bright disc in the
## ice with light falling from it.
func _ice_hole(fl: Vector3) -> void:
	var top := z.roof_height(fl.x, fl.z)
	if top == INF:
		return
	var disc := BuildKit.mesh(z, BuildKit.cylinder(3.2, 3.6, 0.6, 18), Vector3(fl.x + 0.2, top + 0.1, fl.z + 0.3),
			BuildKit.mat(Color(0.75, 0.9, 1.0), 2.5))
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sp := SpotLight3D.new()
	sp.light_color = Color(0.75, 0.88, 1.0)
	sp.light_energy = 3.0
	sp.spot_range = top - fl.y + 8.0
	sp.spot_angle = 24.0
	sp.position = Vector3(fl.x, top - 0.5, fl.z)
	sp.rotation.x = -PI * 0.5
	sp.shadow_enabled = false
	z.add_child(sp)


## The research drill string: a pipe from the ice down into the floor of
## the central basin, a frozen instrument cage, sample cores and a warm
## seep the camp was built over.
func _drill_camp() -> void:
	var b: Dictionary = z.layout.basin("wreck_basin")
	var c: Vector2 = b.c
	var tp: Vector4 = z.layout.path("to_sink").pts[0]
	var route := Vector2(tp.x - c.x, tp.y - c.y).normalized()
	var side := Vector2(-route.y, route.x) * (1.0 if rng.randf() < 0.5 else -1.0)
	var p := z._floor(Vector3(c.x + side.x * 15.0, 0, c.y + side.y * 15.0))
	var top := z.roof_height(p.x, p.z)
	if top == INF:
		top = ICE_Y
	var root := Node3D.new()
	root.name = "DrillCamp"
	root.position = p
	z.add_child(root)
	Logbook.tag(root, "drill_camp")
	var st := MeshLib.begin()
	var steel := Color(0.55, 0.55, 0.58)
	var orange := Color(0.9, 0.4, 0.1)
	MeshLib.tube_into(st, [Vector3(0, -1.0, 0), Vector3(0, top - p.y + 0.5, 0)], [0.22, 0.22], 10, steel, steel.darkened(0.2), false)
	for k in int((top - p.y) / 6.0):
		MeshLib.tube_into(st, [Vector3(0, 2.0 + k * 6.0, 0), Vector3(0, 2.4 + k * 6.0, 0)], [0.32, 0.32], 10, orange)
	# Instrument cage: a frame on four legs.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			MeshLib.tube_into(st, [Vector3(sx * 1.3 + 3.0, 0, sz * 1.0), Vector3(sx * 1.3 + 3.0, 2.2, sz * 1.0)], [0.06, 0.06], 5, orange)
	for y: float in [0.1, 1.1, 2.2]:
		MeshLib.box_into(st, Vector3(3.0, y, 0), Vector3(1.35, 0.04, 1.05), steel)
	# Sample cores laid out on the floor.
	for k in 6:
		var q := Vector3(-2.5 - k * 0.45, 0.15, 1.5)
		MeshLib.tube_into(st, [q, q + Vector3(0, 0, 2.2)], [0.12, 0.12], 7, Color(0.6, 0.58, 0.55).lerp(Color(0.85, 0.9, 0.95), k / 6.0))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	mi.material_override = Wrecks.material()
	root.add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.3
	cyl.height = top - p.y + 1.5
	cs.shape = cyl
	cs.position = Vector3(0, (top - p.y) * 0.5, 0)
	body.add_child(cs)
	root.add_child(body)
	var lamp := FlickerLight.new()
	lamp.light_color = Color(1.0, 0.75, 0.45)
	lamp.light_energy = 1.2
	lamp.omni_range = 9.0
	lamp.position = Vector3(3.0, 2.6, 0)
	root.add_child(lamp)
	z.blocked.append(Vector3(p.x, p.z, 7.0))
	var fwd := Vector3(side.x, 0, side.y)
	var along := Vector3(route.x, 0, route.y)
	z._cell_candidates.append(z._floor(p - fwd * 3.0 + along * 2.5) + Vector3(0, 0.9, 0))
	z.add_crate(z._floor(p + along * 4.0) + Vector3(0, -0.06, 0), LootCrate.CASE, ["warmth", "warmth", "battery"])
	z.add_crate(z._floor(p - fwd * 5.0 - along * 3.5) + Vector3(0, -0.06, 0), LootCrate.STRONG, ["relic", "coin", "warmth"])
	_warm_seep(z._floor(p + fwd * 5.0 - along * 2.0))


## Old ice: big blocks calved from the shelf lie in the ruins basin, with
## a crate frozen half into one of them.
func _ice_cave() -> void:
	var b: Dictionary = z.layout.basin("ruins")
	var c: Vector2 = b.c
	var ctr := z._floor(Vector3(c.x, 0, c.y))
	var rocks := z._rock_meshes()
	for k in 9:
		var a := TAU * k / 9.0 + rng.randf_range(-0.2, 0.2)
		var q := z._floor(ctr + Vector3(cos(a), 0, sin(a)) * rng.randf_range(9.0, 14.0))
		var r := z._rock(rocks, q - Vector3(0, 0.4, 0), rng.randf_range(2.2, 4.0), true, Color(1.25, 1.4, 1.6))
		r.scale.y *= rng.randf_range(1.0, 1.6)
	z.add_crate(ctr + Vector3(-1.2, -0.06, 1.0), LootCrate.RUST, ["warmth", "medkit", "pearl"])
	z._cell_candidates.append(z._floor(ctr + Vector3(3.0, 0, -2.0)) + Vector3(0, 0.9, 0))
	z.blocked.append(Vector3(ctr.x, ctr.z, 5.0))


## A warm seep: shimmering water rising from a crack ringed with orange
## bacteria; the water round it is warm (Zone.cold_spots).
## Vertex-coloured, faintly glowing (the mats round the warm seep).
func _mat_glow() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.8
	m.emission_enabled = true
	m.emission = Color(0.9, 0.42, 0.12)
	m.emission_energy_multiplier = 0.45
	return m


func _warm_seep(p: Vector3) -> void:
	var root := Node3D.new()
	root.position = p
	z._decor.add_child(root)
	Logbook.tag(root, "warm_seep")
	var st := MeshLib.begin()
	for k in 18:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.3, 2.4)
		# Bacterial mats round the seep: soft, irregular, overlapping patches.
		MeshLib.puddle_into(st, Vector3(cos(a) * r, 0.0, sin(a) * r), rng.randf_range(0.3, 0.7) * 1.4, rng.randf_range(0.3, 0.7) * 1.4,
				0.035, Color(1.0, 0.55, 0.15).lerp(Color(1.0, 0.85, 0.5), rng.randf()), a * 5.0, Color(0.55, 0.3, 0.12))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	mi.material_override = _mat_glow()
	mi.visibility_range_end = 100.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.6, 0.25)
	glow.light_energy = 1.2
	glow.omni_range = 7.0
	glow.position = Vector3(0, 1.0, 0)
	glow.shadow_enabled = false
	root.add_child(glow)
	var bub := GPUParticles3D.new()
	bub.amount = 40
	bub.lifetime = 4.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.8
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 12.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.4
	pm.gravity = Vector3(0, 0.4, 0)
	bub.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.08, 0.08)
	var bm := ShaderMaterial.new()
	bm.shader = preload("res://shaders/bubble.gdshader")
	qm.material = bm
	bub.draw_pass_1 = qm
	bub.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 12, 6))
	root.add_child(bub)
	z.cold_spots.append({"c": p + Vector3(0, 1.5, 0), "r": 8.0, "temp": 34.0})
	z.blocked.append(Vector3(p.x, p.z, 3.0))


# ---------------------------------------------------------------- decor

func scatter_decor() -> void:
	z.scatter_rocks(true)
	var reef := SeaLife.reef_mat(0.4)
	# Glass sponges, pale soft corals and white anemones: the polar floor.
	var cols := [Color(0.92, 0.92, 0.88), Color(0.85, 0.8, 0.72), Color(0.95, 0.75, 0.7), Color(0.7, 0.8, 0.9)]
	for g in int(60 * Zone.DENSITY):
		var c0: Vector3 = z._random_floor_point(0.0, 1.0, 0.9)
		for i in rng.randi_range(3, 6):
			var a := rng.randf() * TAU
			var p: Vector3 = z._floor(c0 + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 3.0)) - Vector3(0, 0.05, 0)
			var col: Color = cols[rng.randi() % cols.size()]
			match rng.randi() % 3:
				0:
					place(SeaLife.tube_sponge_mesh(rng.randi() % 4, col), reef, p, rng.randf_range(0.8, 1.8), 0.1, 70.0)
				1:
					var fan := place(SeaLife.sea_fan_mesh(rng.randi() % 4, col), SeaLife.creature_mat(2, {"amp": 0.02, "speed": 0.6, "height": 1.2, "sheen": 0.2}), p, rng.randf_range(0.8, 1.4), 0.05, 70.0)
					fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_:
					place(SeaLife.anemone_mesh(rng.randi() % 3, Color(0.95, 0.95, 0.92)), SeaLife.creature_mat(2, {"amp": 0.1, "speed": 0.7, "height": 0.45, "sheen": 0.4, "glow": 0.3}), p, rng.randf_range(0.8, 1.3), 0.05, 60.0)
	# Ice blocks fallen from the shelf (the bigger ones solid).
	var rocks := z._rock_meshes()
	for i in int(40 * Zone.DENSITY):
		var p: Vector3 = z._random_floor_point(0.0, 1.0, 0.85)
		if z.is_blocked(p.x, p.z) or z._on_main_line(p):
			continue
		z._rock(rocks, p - Vector3(0, 0.3, 0), rng.randf_range(0.8, 2.6), true, Color(1.25, 1.4, 1.6))
	for i in int(50 * Zone.DENSITY):
		z._glow_plant(z._random_floor_point(0.0, 1.0, 0.95))
	schools(["cave", "cave", "cave"], 0.9)


# ---------------------------------------------------------------- hazards

func hazards(hz: Node3D) -> void:
	# Brinicles: hanging into the gorge most of all.
	var made := 0
	for attempt in 160:
		if made >= int(18 * Zone.DENSITY):
			break
		var ids := ["kelp", "hollow_path", "ruins_path"] if attempt % 3 else []
		var p: Vector3 = z._random_floor_point(0.05, 0.98, 0.7, ids)
		if z.is_blocked(p.x, p.z) or z._on_main_line(p):
			continue
		var top := z.roof_height(p.x, p.z)
		if top == INF or top - p.y < 5.0:
			continue
		var br := Brinicle.new()
		br.zone = z
		br.top = top + 0.5
		br.bottom = p.y
		br.seed_value = z.seed_value * 3 + attempt
		br.position = p
		hz.add_child(br)
		z.blocked.append(Vector3(p.x, p.z, 3.5))
		made += 1
	# Great icicles over the routes, thickest over the shelf terraces.
	made = 0
	for attempt in 220:
		if made >= int(46 * Zone.DENSITY):
			break
		var ids := ["terraces", "lagoon", "to_sink", "garden_path", "wreck_basin"] if attempt % 3 else []
		var p: Vector3 = z._random_floor_point(0.04, 0.6, 0.6, ids)
		if Vector2(p.x - z.spawn_point.x, p.z - z.spawn_point.z).length() < 14.0:
			continue
		var top := z.roof_height(p.x, p.z)
		if top == INF or top - p.y < 6.0:
			continue
		var ic := IcicleFall.new()
		ic.length = rng.randf_range(2.2, 4.2)
		ic.floor_y = p.y
		ic.seed_value = z.seed_value * 5 + attempt
		ic.position = Vector3(p.x, top + 0.3, p.z)
		hz.add_child(ic)
		made += 1
	# Warm seeps along the way: the places to thaw out.
	made = 0
	for attempt in 80:
		if made >= 7:
			break
		var p: Vector3 = z._random_floor_point(0.08 + made * 0.11, 0.2 + made * 0.11, 0.6)
		if z.is_blocked(p.x, p.z):
			continue
		_warm_seep(p)
		made += 1


# ---------------------------------------------------------------- route scenes

## Survey stakes with frozen flags, a lost sled, or a ring of ice blocks.
func detail_scene(p: Vector3, along: Vector3, _side: float) -> void:
	var st := MeshLib.begin()
	var orange := Color(0.95, 0.4, 0.1)
	match rng.randi() % 3:
		0:
			for k in 4:
				var q := p + along * (k * 2.5) + Vector3(0, 0, 0)
				q.y = z.floor_height(q.x, q.z)
				MeshLib.tube_into(st, [q - p, q - p + Vector3(0, 1.6, 0)], [0.03, 0.03], 4, Color(0.3, 0.3, 0.3))
				MeshLib.fin_into(st, [q - p + Vector3(0, 1.55, 0), q - p + Vector3(0.45, 1.45, 0), q - p + Vector3(0, 1.25, 0)], orange)
		1:
			var side := along.cross(Vector3.UP)
			for s: float in [-1.0, 1.0]:
				MeshLib.tube_into(st, [side * s * 0.5 - along * 1.2 + Vector3(0, 0.1, 0), side * s * 0.5 + along * 1.2 + Vector3(0, 0.1, 0), side * s * 0.5 + along * 1.5 + Vector3(0, 0.5, 0)], [0.04, 0.04, 0.04], 5, Color(0.4, 0.4, 0.42))
			MeshLib.box_into(st, Vector3(0, 0.45, 0), Vector3(0.45, 0.3, 1.0), orange, Basis.looking_at(along, Vector3.UP))
		_:
			var rocks := z._rock_meshes()
			for k in 6:
				var a := TAU * k / 6.0 + rng.randf()
				z._rock(rocks, z._floor(p + Vector3(cos(a), 0, sin(a)) * 2.5), rng.randf_range(0.6, 1.1), false, Color(1.25, 1.4, 1.6))
			_warm_seep(p)
			return
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, false)
	mi.material_override = Wrecks.material()
	mi.position = p
	mi.visibility_range_end = 80.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	z._decor.add_child(mi)
