class_name MidnightAbyss
extends RefCounted
## Zone 4 – "Midnight Abyss" (GDD section 4): dark, tense open water at the
## foot of a trench wall. The shared parts are built by Zone with the
## Zone 4 layout; this adds:
##
##   Descent sphere   the team arrives in a steel sphere lowered on a cable
##   Trench Wall      narrow ledges along the wall (route 1)
##   Vent Fields      wide, dotted with black smokers that scald (route 2)
##   Black Reef       dead end: black coral trees
##   Brine Pool       dead end: a lake of brine on the sea floor
##   Abyssal Plain    the lost research submersible, the old diving bell;
##                    something huge circles overhead
##   Vent Mound       a mound of smokers in a side basin, warm water
##   The Pit          down to the tunnels and the safe room
## Strongboxes here may be mimics (Zone.add_crate).

var z: Zone
var rng: RandomNumberGenerator


func _init(zone: Zone) -> void:
	z = zone
	rng = zone._rng


func build_set_pieces() -> void:
	_descent_sphere()
	_lost_submersible()
	z._build_air_pocket()
	var pk: AirPocket = z.pockets[z.pockets.size() - 1]
	z.blocked.append(Vector3(pk.position.x, pk.position.z, 10.0))
	_vent_fields()
	_vent_mound()
	_black_reef()
	_brine_pool()


func _add_mesh(st: SurfaceTool, mat: Material, range_end: float = 0.0, parent: Node = null, smooth: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, smooth)
	mi.material_override = mat
	if range_end > 0.0:
		mi.visibility_range_end = range_end
	(parent if parent else z._decor).add_child(mi)
	return mi


func _vent(p: Vector3, h: float) -> ThermalVent:
	var v := ThermalVent.new()
	v.height = h
	v.zone = z
	v.seed_value = z.seed_value * 17 + z.get_child_count()
	v.position = z._floor(p) - Vector3(0, 0.2, 0)
	z.add_child(v)
	z.cold_spots.append({"c": v.position + Vector3(0, h, 0), "r": 9.0, "temp": 18.0})
	z.blocked.append(Vector3(p.x, p.z, 3.0))
	return v


# ---------------------------------------------------------------- arrival

## A steel descent sphere on its skids, hatch open, a floodlight pointing
## the way on, the cable running up into the dark.
func _descent_sphere() -> void:
	var st0: Dictionary = z.layout.basin("lagoon")
	var c: Vector2 = st0.c
	var fl := z._floor(Vector3(c.x, 0, c.y))
	z.spawn_point = fl + Vector3(-2.5, 5.0, 2.0)
	var ka: Vector4 = z.layout.path("kelp").pts[0]
	var ta: Vector4 = z.layout.path("terraces").pts[0]
	var look := Vector2((ka.x + ta.x) * 0.5, (ka.y + ta.y) * 0.5) - Vector2(z.spawn_point.x, z.spawn_point.z)
	z.spawn_yaw = atan2(-look.x, -look.y)
	var root := Node3D.new()
	root.name = "DescentSphere"
	root.position = fl
	root.rotation.y = z.spawn_yaw
	z.add_child(root)
	var st := MeshLib.begin()
	var paint := Color(0.85, 0.45, 0.12)
	var steel := Color(0.35, 0.36, 0.38)
	var ctr := Vector3(0, 2.3, 0)
	MeshLib.sphere_into(st, ctr, Vector3.ONE * 1.6, paint, 18, 10)
	# Bolted equator band, portholes and the open hatch on top.
	MeshLib.tube_into(st, [ctr + Vector3(0, -0.06, 0), ctr + Vector3(0, 0.06, 0)], [1.66, 1.66], 24, steel, steel, false)
	for k in 5:
		var a := TAU * k / 5.0 + 0.3
		var d := Vector3(cos(a), 0.25, sin(a)).normalized()
		MeshLib.tube_into(st, [ctr + d * 1.5, ctr + d * 1.68], [0.26, 0.24], 12, steel)
		MeshLib.sphere_into(st, ctr + d * 1.69, Vector3(0.18, 0.18, 0.18), Color(0.25, 0.4, 0.45), 8, 4)
	MeshLib.tube_into(st, [ctr + Vector3(0, 1.4, 0), ctr + Vector3(0, 1.75, 0)], [0.5, 0.5], 14, steel)
	MeshLib.tube_into(st, [ctr + Vector3(0.0, 1.78, -0.5), ctr + Vector3(0.0, 2.25, -0.75)], [0.5, 0.5], 14, steel)
	# Skids and the lifting eye with its cable.
	for sx: float in [-1.0, 1.0]:
		MeshLib.tube_into(st, [Vector3(sx * 1.0, 0.15, -1.6), Vector3(sx * 1.0, 0.15, 1.6)], [0.09, 0.09], 6, steel)
		for sz: float in [-0.9, 0.9]:
			MeshLib.tube_into(st, [Vector3(sx * 1.0, 0.15, sz), ctr + Vector3(sx * 0.7, -1.1, sz * 0.6)], [0.07, 0.07], 6, steel)
	var top := 60.0
	var rf := z.roof_height(fl.x, fl.z)
	if rf < INF:
		top = rf - fl.y + 2.0
	MeshLib.tube_into(st, [ctr + Vector3(0.6, 1.5, 0.4), Vector3(0.6, top, 0.4)], [0.04, 0.04], 4, Color(0.2, 0.2, 0.2))
	_add_mesh(st, SeaLife.textured_mat("painted_metal_shutter", "", 0.5, 0.4, 0.4, 0.55, 2.2), 0.0, root)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.6
	cs.shape = sph
	cs.position = ctr
	body.add_child(cs)
	root.add_child(body)
	var lamp := SpotLight3D.new()
	lamp.light_color = Color(1.0, 0.92, 0.75)
	lamp.light_energy = 6.0
	lamp.spot_range = 35.0
	lamp.spot_angle = 22.0
	lamp.position = ctr + Vector3(0, 0.4, -1.7)
	lamp.rotation.x = -0.12
	root.add_child(lamp)
	BuildKit.mesh(root, BuildKit.low_poly_sphere(0.14), lamp.position, BuildKit.mat(Color(1.0, 0.95, 0.8), 5.0))
	# Work light over the landing spot.
	var work := OmniLight3D.new()
	work.light_color = Color(1.0, 0.85, 0.6)
	work.light_energy = 1.4
	work.omni_range = 16.0
	work.position = ctr + Vector3(0, 3.5, 0)
	root.add_child(work)
	# The expedition's guide beacons lead off towards both routes.
	for id in ["kelp", "terraces"]:
		var to: Vector4 = z.layout.path(id).pts[1]
		var from := Vector2(fl.x, fl.z)
		var dir := Vector2(to.x, to.y) - from
		for k in 3:
			var q := from + dir * (0.3 + 0.3 * k)
			_beacon(z._floor(Vector3(q.x, 0, q.y)))
	z.blocked.append(Vector3(fl.x, fl.z, 5.0))
	z.add_supply_crate(root.to_global(Vector3(1.9, 0.0, -0.8)) + Vector3(0, 0.05, 0), z.spawn_yaw)


## A marker beacon on a short tripod: a green lamp in the dark.
func _beacon(p: Vector3) -> void:
	var st := MeshLib.begin()
	var steel := Color(0.3, 0.31, 0.33)
	for k in 3:
		var a := TAU * k / 3.0
		MeshLib.tube_into(st, [p + Vector3(cos(a) * 0.45, -0.05, sin(a) * 0.45), p + Vector3(0, 1.1, 0)], [0.03, 0.03], 4, steel)
	MeshLib.tube_into(st, [p + Vector3(0, 1.05, 0), p + Vector3(0, 1.3, 0)], [0.08, 0.08], 8, Color(0.85, 0.45, 0.12))
	_add_mesh(st, SeaLife.reef_mat(0.1), 80.0)
	BuildKit.mesh(z._decor, BuildKit.low_poly_sphere(0.09), p + Vector3(0, 1.38, 0), BuildKit.mat(Color(0.4, 1.0, 0.6), 6.0))
	var l := OmniLight3D.new()
	l.light_color = Color(0.4, 1.0, 0.6)
	l.light_energy = 0.9
	l.omni_range = 7.0
	l.position = p + Vector3(0, 1.6, 0)
	z._decor.add_child(l)


# ---------------------------------------------------------------- plain

## The lost research submersible on its side, its manipulator arm reaching
## into the silt, the old diving bell off to one side; something huge
## circles over the plain.
func _lost_submersible() -> void:
	var b: Dictionary = z.layout.basin("wreck_basin")
	var c: Vector2 = b.c
	var tp: Vector4 = z.layout.path("to_sink").pts[0]
	var route := Vector2(tp.x - c.x, tp.y - c.y).normalized()
	var side := Vector2(-route.y, route.x) * (1.0 if rng.randf() < 0.5 else -1.0)
	var p := z._floor(Vector3(c.x + side.x * 16.0, 0, c.y + side.y * 16.0))
	var root := Node3D.new()
	root.name = "LostSub"
	root.position = p + Vector3(0, 1.0, 0)
	root.rotation = Vector3(0.05, rng.randf() * TAU, 1.2)
	z.add_child(root)
	var st := MeshLib.begin()
	var white := Color(0.85, 0.85, 0.82)
	var orange := Color(0.9, 0.45, 0.1)
	var secs := []
	for i in 10:
		var t := i / 9.0
		var s := sqrt(sin(clampf(t, 0.02, 0.98) * PI))
		secs.append([-3.2 + t * 6.4, 0.0, 1.25 * s, 1.35 * s])
	MeshLib.loft_into(st, secs, 16, func(_t: float, a: float, _p: Vector3) -> Color:
		return orange if sin(a) > 0.55 else white)
	MeshLib.sphere_into(st, Vector3(0, -0.2, -3.0), Vector3(0.75, 0.75, 0.5), Color(0.1, 0.16, 0.2), 10, 6)
	MeshLib.box_into(st, Vector3(0, 1.45, 0.4), Vector3(0.35, 0.3, 1.1), orange)
	MeshLib.tube_into(st, [Vector3(0.6, -0.9, -2.6), Vector3(1.2, -1.4, -3.6), Vector3(1.0, -2.2, -4.4)], [0.12, 0.1, 0.08], 6, Color(0.4, 0.4, 0.42))
	for sx: float in [-1.0, 1.0]:
		MeshLib.tube_into(st, [Vector3(sx * 0.9, -1.4, -2.4), Vector3(sx * 0.9, -1.4, 2.4)], [0.1, 0.1], 6, Color(0.3, 0.3, 0.32))
	MeshLib.tube_into(st, [Vector3(0, 0, 3.1), Vector3(0, 0, 3.7)], [0.45, 0.3], 10, Color(0.3, 0.3, 0.32))
	_add_mesh(st, SeaLife.textured_mat("painted_metal_shutter", "", 0.5, 0.4, 0.45, 0.55, 2.2), 0.0, root)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 1.3
	cap.height = 6.8
	cs.shape = cap
	cs.rotation.x = PI * 0.5
	body.add_child(cs)
	root.add_child(body)
	var lamp := FlickerLight.new()
	lamp.light_color = Color(0.7, 0.9, 1.0)
	lamp.light_energy = 1.4
	lamp.omni_range = 9.0
	lamp.position = Vector3(0, -0.2, -3.6)
	root.add_child(lamp)
	z.blocked.append(Vector3(p.x, p.z, 7.0))
	z._cell_candidates.append(z._floor(p + Vector3(route.x, 0, route.y) * 4.0) + Vector3(0, 0.9, 0))
	z.add_crate(z._floor(p - Vector3(route.x, 0, route.y) * 4.5) + Vector3(0, -0.06, 0), LootCrate.CASE, ["medkit", "battery", "oxygen"])
	z.add_crate(z._floor(Vector3(c.x - side.x * 18.0, 0, c.y - side.y * 18.0)) + Vector3(0, -0.06, 0), LootCrate.STRONG, ["relic", "coin", "coin"])
	var bell_ang := atan2(-side.y, -side.x) + 0.6
	z._build_diving_bell(fposmod(bell_ang, TAU))
	for i in 2:
		var lv := Leviathan.new()
		lv.centre = Vector3(c.x, -float(b.depth) + 38.0 + i * 10.0, c.y) + Vector3(route.x, 0, route.y) * (i * 60.0 - 40.0)
		lv.radius = 70.0 + i * 25.0
		lv.period = 160.0 + i * 50.0
		lv.phase = rng.randf() * TAU
		lv.length = 40.0 if i == 0 else 28.0
		z._decor.add_child(lv)


# ---------------------------------------------------------------- vents

func _vent_fields() -> void:
	var pts: Array = z.layout.path("terraces").pts
	for i in range(1, pts.size() - 1):
		var v: Vector4 = pts[i]
		var nx: Vector4 = pts[i + 1]
		var along := Vector3(nx.x - v.x, 0, nx.y - v.y).normalized()
		var side := along.cross(Vector3.UP)
		for k in 2:
			var t := rng.randf_range(0.15, 0.85)
			var p := Vector3(lerpf(v.x, nx.x, t), 0, lerpf(v.y, nx.y, t)) + side * v.w * rng.randf_range(0.45, 0.75) * (1.0 if k == 0 else -1.0)
			if not z.layout.is_open(p.x, p.z) or z.is_blocked(p.x, p.z):
				continue
			_vent(p, rng.randf_range(2.0, 4.5))


func _vent_mound() -> void:
	var b: Dictionary = z.layout.basin("ruins")
	var c: Vector2 = b.c
	var ctr := z._floor(Vector3(c.x, 0, c.y))
	_vent(ctr, 6.0)
	for k in 4:
		var a := TAU * k / 4.0 + rng.randf_range(-0.3, 0.3)
		_vent(ctr + Vector3(cos(a), 0, sin(a)) * rng.randf_range(7.0, 11.0), rng.randf_range(2.5, 4.5))
	# Pale tube worms and vent crabs crowd the warm water.
	var st := MeshLib.begin()
	for i in 40:
		var a2 := rng.randf() * TAU
		var q := ctr + Vector3(cos(a2), 0, sin(a2)) * rng.randf_range(2.0, 14.0)
		q.y = z.floor_height(q.x, q.z) - 0.05
		var h := rng.randf_range(0.4, 1.3)
		MeshLib.tube_into(st, [q, q + Vector3(0, h, 0)], [0.04, 0.035], 5, Color(0.88, 0.86, 0.8))
		MeshLib.sphere_into(st, q + Vector3(0, h + 0.05, 0), Vector3(0.07, 0.1, 0.07), Color(0.85, 0.1, 0.1), 6, 3)
	_add_mesh(st, SeaLife.reef_mat(0.2), 80.0)
	var a3 := rng.randf() * TAU
	z.add_crate(z._floor(ctr + Vector3(cos(a3), 0, sin(a3)) * 15.0) + Vector3(0, -0.06, 0), LootCrate.STRONG, ["relic", "coin", "pearl"])
	z._cell_candidates.append(z._floor(ctr + Vector3(cos(a3 + 2.0), 0, sin(a3 + 2.0)) * 13.0) + Vector3(0, 0.9, 0))


# ---------------------------------------------------------------- dead ends

## Black coral trees: crooked black branches with pale polyps.
func _black_reef() -> void:
	var b: Dictionary = z.layout.basin("kelp_hollow")
	var c: Vector2 = b.c
	var ctr := z._floor(Vector3(c.x, 0, c.y))
	var st := MeshLib.begin()
	for k in 14:
		var a := rng.randf() * TAU
		var p := z._floor(ctr + Vector3(cos(a), 0, sin(a)) * rng.randf_range(3.0, 14.0)) - Vector3(0, 0.1, 0)
		_coral_branch(st, p, Vector3.UP, rng.randf_range(1.4, 2.6), 0.11, 0)
	var mi := _add_mesh(st, SeaLife.creature_mat(2, {"amp": 0.015, "speed": 0.4, "height": 3.0, "sheen": 0.25}), 100.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	z.add_crate(ctr + Vector3(1.0, -0.06, -1.5), LootCrate.STRONG, ["relic", "pearl", "coin"])
	z._add_pickup(ctr + Vector3(-1.5, 0.6, 1.5), "battery")
	z._cell_candidates.append(z._floor(ctr + Vector3(rng.randf_range(-8, 8), 0, rng.randf_range(-8, 8))) + Vector3(0, 0.9, 0))


func _coral_branch(st: SurfaceTool, p: Vector3, dir: Vector3, len: float, r: float, depth: int) -> void:
	var bend := Vector3(rng.randf_range(-0.5, 0.5), 0.0, rng.randf_range(-0.5, 0.5))
	var mid := p + (dir + bend * 0.5).normalized() * len * 0.5
	var end := mid + (dir + bend).normalized() * len * 0.5
	MeshLib.tube_into(st, [p, mid, end], [r, r * 0.8, r * 0.55], 5, Color(0.05, 0.05, 0.05), Color(0.12, 0.1, 0.09))
	for i in 3:
		MeshLib.sphere_into(st, p.lerp(end, rng.randf_range(0.3, 1.0)) + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * r,
				Vector3.ONE * 0.035, Color(0.95, 0.92, 0.85), 4, 2)
	if depth < 3:
		for k in 2:
			var nd := (dir + Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(0.1, 0.6), rng.randf_range(-0.9, 0.9))).normalized()
			_coral_branch(st, end, nd, len * rng.randf_range(0.55, 0.75), r * 0.6, depth + 1)


## A lake of brine on the sea floor: a still, mirror-like surface with a
## shore of mussels; whatever sinks into it lies there for ever.
func _brine_pool() -> void:
	var b: Dictionary = z.layout.basin("coral_garden")
	var c: Vector2 = b.c
	var ctr := z._floor(Vector3(c.x, 0, c.y))
	var lo := INF
	for k in 12:
		var a := TAU * k / 12.0
		lo = minf(lo, z.floor_height(c.x + cos(a) * 7.0, c.y + sin(a) * 7.0))
	var surf := CylinderMesh.new()
	surf.top_radius = 9.0
	surf.bottom_radius = 9.0
	surf.height = 0.04
	surf.radial_segments = 32
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.05, 0.12, 0.14)
	m.metallic = 0.6
	m.roughness = 0.04
	m.emission_enabled = true
	m.emission = Color(0.05, 0.2, 0.22)
	m.emission_energy_multiplier = 0.4
	var mi := BuildKit.mesh(z._decor, surf, Vector3(c.x, lo + 0.35, c.y), m)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var st := MeshLib.begin()
	for i in int(160 * Zone.DENSITY):
		var a2 := rng.randf() * TAU
		var r := rng.randf_range(8.6, 10.2)
		var q := Vector3(c.x + cos(a2) * r, 0, c.y + sin(a2) * r)
		q.y = maxf(z.floor_height(q.x, q.z), lo + 0.3)
		MeshLib.sphere_into(st, q, Vector3(0.12, 0.05, 0.07), Color(0.1, 0.1, 0.13), 5, 3)
	_add_mesh(st, SeaLife.reef_mat(0.2), 80.0)
	z.add_crate(ctr + Vector3(0, -0.06, 11.0), LootCrate.RUST, ["medkit", "warmth", "coin"])
	z._cell_candidates.append(Vector3(c.x + 2.0, lo + 1.2, c.y - 1.5))


# ---------------------------------------------------------------- decoration

func scatter_decor() -> void:
	var d := z._decor
	z.scatter_rocks(false)
	for i in int(180 * Zone.DENSITY):
		z._glow_plant(z._random_floor_point(0.0, 1.0, 0.95))
	# Glass sponges and sea pens on the plain and along the trench.
	var st := MeshLib.begin()
	for i in int(120 * Zone.DENSITY):
		var p: Vector3 = z._random_floor_point(0.0, 1.0, 0.9)
		if z.is_blocked(p.x, p.z):
			continue
		if rng.randf() < 0.5:
			var h := rng.randf_range(0.5, 1.4)
			MeshLib.tube_into(st, [p - Vector3(0, 0.1, 0), p + Vector3(0, h * 0.5, 0), p + Vector3(0, h, 0)],
					[0.08, 0.16, 0.2], 7, Color(0.75, 0.78, 0.72), Color(0.9, 0.92, 0.86))
		else:
			var h2 := rng.randf_range(0.4, 0.9)
			MeshLib.tube_into(st, [p, p + Vector3(0, h2, 0)], [0.02, 0.015], 4, Color(0.6, 0.3, 0.25))
			MeshLib.sphere_into(st, p + Vector3(0, h2 * 0.8, 0), Vector3(0.07, h2 * 0.3, 0.03), Color(0.85, 0.35, 0.3), 5, 3)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	mi.material_override = SeaLife.reef_mat(0.2)
	mi.visibility_range_end = 70.0
	d.add_child(mi)
	for i in 8:
		var crab := Crab.new()
		crab.variant = 2
		crab.zone = z
		crab.position = z._random_floor_point(0.0, 1.0, 0.8)
		crab.rotation.y = rng.randf() * TAU
		d.add_child(crab)
	for i in 3:
		var p3: Vector3 = z._random_floor_point(0.0, 1.0, 0.5)
		var school := FishSchool.new()
		school.kind = "cave"
		school.count = rng.randi_range(10, 18)
		school.seed_value = z.seed_value * 19 + i
		school.position = p3 + Vector3(0, 3.0, 0)
		school.radius = rng.randf_range(3.0, 5.0)
		school.speed = rng.randf_range(0.15, 0.3)
		d.add_child(school)
