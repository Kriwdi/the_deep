class_name DeadLake
extends WorldBuilder
## Stage 4, the third world: "Lake of the Dead". A valley that sank long
## ago: a drowned forest of pale dead trees, shores of bones, black grave
## silt that holds divers fast, cold green murk, and grave lights (wisps)
## that drift in loops and steal breath unless a torch is kept on them.
## In the middle lies the lake itself, a lake of heavy brine on the sea
## floor that nothing lives in. Stage 5 after it is the Drowned Temple.
##
##   The Landing      the start, among dead trees
##   Drowned Forest   the narrow route (kelp): trunks and grave silt
##   Bone Shore       the wide route (terraces): bone fields, wisps
##   The Lake         the central basin: the brine lake, a strongbox on its floor
##   Whale Fall       a great skeleton in the ruins basin
##   Stone Circle     standing stones round old divers' remains (garden)
##   The Gate Pit     down to the tunnels and the safe room

func look() -> void:
	z.use_day_cycle = false
	z.tint_depth = 260.0
	z.strain_free_depth = 160.0
	z.light_offset = 214.0
	z.ambient_light = 0.85
	z.ambient_tint = Color(0.4, 0.58, 0.5, 1.0)
	z.water_shallow = Color(0.15, 0.25, 0.21)
	z.water_deep = Color(0.05, 0.09, 0.08)
	z.fog_scale = 0.8
	z.jelly_mult = 0.3
	z.urchin_mult = 0.2
	z.moray_mult = 0.6


func tint(p: Vector3) -> Color:
	var mud := Color(0.3, 0.32, 0.28).lerp(Color(0.42, 0.42, 0.36), smoothstep(-0.4, 0.6, z._noise.get_noise_2d(p.x * 0.07, p.z * 0.07)))
	var bone := smoothstep(0.5, 0.85, z._noise.get_noise_2d(p.x * 0.35 + 70.0, p.z * 0.35))
	return mud.lerp(Color(0.78, 0.76, 0.66), bone * 0.45)


func temperature(depth: float) -> float:
	return lerpf(4.5, 3.0, clampf((depth - 200.0) / 60.0, 0.0, 1.0))


func jelly_hue(r: RandomNumberGenerator) -> float:
	return r.randf_range(0.38, 0.46)


func loot() -> Array:
	# Dark and cold: batteries, flares and warmth; oxygen for the wisps.
	return [[["oxygen", 34], ["battery", 24], ["warmth", 14], ["flare", 16], ["medkit", 10]],
			[["oxygen", 24], ["battery", 14], ["warmth", 10], ["flare", 8], ["medkit", 14], ["coin", 20], ["relic", 10]], 0.5]


func wall_glow() -> Array:
	return [Color(0.45, 0.9, 0.7), Color(0.75, 0.85, 0.6)]


func scene_count() -> int:
	return 11


# ---------------------------------------------------------------- set pieces

func build_set_pieces() -> void:
	var fl := arrival_platform(Color(0.85, 0.95, 0.85), Color(0.36, 0.38, 0.36))
	for k in 6:
		var a := TAU * k / 6.0 + rng.randf_range(-0.3, 0.3)
		dead_tree(z._floor(fl + Vector3(cos(a), 0, sin(a)) * rng.randf_range(9.0, 15.0)), rng.randf_range(6.0, 10.0))
	z._build_air_pocket()
	var pk: AirPocket = z.pockets[z.pockets.size() - 1]
	z.blocked.append(Vector3(pk.position.x, pk.position.z, 10.0))
	_the_lake()
	_whale_fall()
	_stone_circle()


## The brine lake in its bowl (ZoneLayout.dips) in the central basin, the
## shore strewn with the dead, a strongbox on its floor.
func _the_lake() -> void:
	var b: Dictionary = z.layout.basin("wreck_basin")
	var c: Vector2 = b.c
	var ctr := z._floor(Vector3(c.x, 0, c.y))
	var rad := 22.0
	var lo := INF
	for k in 24:
		var a := TAU * k / 24.0
		lo = minf(lo, z.floor_height(c.x + cos(a) * rad, c.y + sin(a) * rad))
	var lake := BrineLake.new()
	lake.zone = z
	lake.radius = rad
	lake.surface_y = minf(lo - 0.3, ctr.y + 5.0)
	lake.position = ctr
	z.add_child(lake)
	z.blocked.append(Vector3(c.x, c.y, rad + 2.0))
	z.add_crate(ctr + Vector3(0, -0.06, 0), LootCrate.STRONG, ["relic", "relic", "coin"])
	# The dead along the shore: fish skeletons and bones.
	var st := MeshLib.begin()
	for i in int(110 * Zone.DENSITY):
		var a2 := rng.randf() * TAU
		var r := rng.randf_range(rad - 1.0, rad + 7.0)
		var q := z._floor(Vector3(c.x + cos(a2) * r, 0, c.y + sin(a2) * r))
		if q.y < lake.surface_y - 0.2:
			continue
		if rng.randf() < 0.55:
			_fish_bones(st, q, rng.randf() * TAU, rng.randf_range(0.3, 0.7))
		else:
			bone(st, q + Vector3(0, 0.05, 0), Vector3(rng.randf_range(-1, 1), 0.1, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.3, 0.9))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	mi.material_override = SeaLife.reef_mat(0.3)
	mi.visibility_range_end = 110.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	z._decor.add_child(mi)
	# Grave lights over the lake.
	for k in 4:
		var w := Wisp.new()
		w.home = Vector3(c.x, lake.surface_y + 3.0 + k, c.y)
		w.radius = rad * 0.7
		w.seed_value = z.seed_value * 13 + k
		z.add_child(w)


## A great whale skeleton in the ruins basin: skull, spine and ribs, with
## a crate in the rib cage.
func _whale_fall() -> void:
	var b: Dictionary = z.layout.basin("ruins")
	var c: Vector2 = b.c
	var ctr := z._floor(Vector3(c.x, 0, c.y))
	var root := Node3D.new()
	root.position = ctr
	root.rotation.y = rng.randf() * TAU
	z.add_child(root)
	var st := MeshLib.begin()
	var white := Color(0.82, 0.8, 0.7)
	var n := 26
	var spine: Array = []
	for i in n:
		var t := float(i) / (n - 1)
		spine.append(Vector3((t - 0.35) * 26.0, 1.2 + sin(t * PI) * 0.8 - t * 0.6, sin(t * 4.0) * 1.2))
	for i in n:
		var v: Vector3 = spine[i]
		var s := lerpf(0.55, 0.18, float(i) / n)
		MeshLib.sphere_into(st, v, Vector3(s * 0.8, s, s), white.darkened(rng.randf() * 0.15), 7, 4)
		# Ribs over the front half.
		if i > 1 and i < 12:
			for side: float in [-1.0, 1.0]:
				var len := 3.2 * sin(float(i) / 12.0 * PI) + 0.8
				var p0 := v + Vector3(0, 0.1, side * 0.4)
				var p1 := v + Vector3(0.2, -len * 0.25, side * len * 0.7)
				var p2 := v + Vector3(0.5, -1.2 - len * 0.2, side * len * 0.55)
				MeshLib.tube_into(st, [p0, p1, p2], [0.13, 0.11, 0.06], 5, white, white.darkened(0.2))
	# The skull and jaws at the front.
	var head: Vector3 = spine[0] + Vector3(-4.0, -0.4, 0)
	MeshLib.sphere_into(st, head, Vector3(3.2, 1.1, 1.6), white, 12, 6)
	for side: float in [-1.0, 1.0]:
		MeshLib.tube_into(st, [head + Vector3(1.5, -0.8, side * 1.2), head + Vector3(-1.5, -1.0, side * 1.4), head + Vector3(-4.0, -0.9, side * 0.6)],
				[0.22, 0.2, 0.12], 6, white)
	# Bone-eating worms: a red fuzz on the bones.
	for i in 60:
		var v2: Vector3 = spine[rng.randi() % n]
		MeshLib.sphere_into(st, v2 + Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0.2, 0.5), rng.randf_range(-0.4, 0.4)),
				Vector3(0.05, 0.12, 0.05), Color(0.85, 0.2, 0.2), 4, 2)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	mi.material_override = SeaLife.reef_mat(0.4)
	mi.visibility_range_end = 160.0
	root.add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 1.2
	cap.height = 6.0
	cs.shape = cap
	cs.rotation = Vector3(0, 0, PI * 0.5)
	cs.position = head
	body.add_child(cs)
	root.add_child(body)
	Logbook.tag(mi, "whale_fall")
	var inside := root.to_global(spine[6] + Vector3(0, -1.0, 0))
	z.add_crate(z._floor(inside) + Vector3(0, -0.06, 0), LootCrate.RUST, ["oxygen", "battery", "pearl"])
	z._cell_candidates.append(z._floor(root.to_global(spine[16] + Vector3(0, 0, 2.5))) + Vector3(0, 0.9, 0))
	z.blocked.append(Vector3(ctr.x, ctr.z, 14.0))


## A ring of standing stones in the garden basin; old divers' helmets lie
## in the middle round a crate, lanterns long dead.
func _stone_circle() -> void:
	var b: Dictionary = z.layout.basin("coral_garden")
	var c: Vector2 = b.c
	var ctr := z._floor(Vector3(c.x, 0, c.y))
	var stones := Node3D.new()
	stones.name = "StoneCircle"
	stones.position = ctr
	z.add_child(stones)
	var r := minf(9.0, float(b.r) * 0.6)
	var menhirs: Array = z._rock_meshes()
	for k in 9:
		var a := TAU * k / 9.0
		var q := z._floor(Vector3(c.x + cos(a) * r, 0, c.y + sin(a) * r))
		var h := rng.randf_range(2.6, 4.2)
		# A weathered menhir: a scanned boulder stood on end, a round
		# collider so nobody snags on it.
		var info: Dictionary = menhirs[k % menhirs.size()]
		var aabb: AABB = info.aabb
		var st := StaticBody3D.new()
		st.position = q - ctr + Vector3(0, -0.4, 0)
		st.rotation = Vector3(rng.randf_range(-0.08, 0.08), -a, rng.randf_range(-0.08, 0.08))
		stones.add_child(st)
		var mi := MeshInstance3D.new()
		mi.mesh = info.mesh
		var sz := aabb.size
		# Stand the scan's longest flat axis up.
		mi.scale = Vector3(1.3 / sz.x, h / sz.y, 0.8 / sz.z)
		mi.position = -Vector3(aabb.get_center().x * mi.scale.x, aabb.position.y * mi.scale.y, aabb.get_center().z * mi.scale.z)
		mi.visibility_range_end = 140.0
		st.add_child(mi)
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.5
		cap.height = h
		cs.shape = cap
		cs.position = Vector3(0, h * 0.5, 0)
		st.add_child(cs)
	Logbook.tag(stones, "stone_circle")
	var hs := MeshLib.begin()
	for k in 5:
		var a2 := rng.randf() * TAU
		var q2 := z._floor(Vector3(c.x + cos(a2) * 3.0, 0, c.y + sin(a2) * 3.0)) - ctr
		_helmet(hs, q2 + Vector3(0, 0.25, 0), rng.randf() * TAU)
		bone(hs, q2 + Vector3(0.5, 0.05, 0.2), Vector3(1, 0, 0.4).normalized(), 0.6)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(hs, true)
	mi.material_override = SeaLife.reef_mat(0.6)
	mi.position = ctr
	mi.visibility_range_end = 90.0
	z._decor.add_child(mi)
	z.add_crate(ctr + Vector3(0, -0.06, 0), LootCrate.STRONG, ["medkit", "battery", "relic"])
	z._cell_candidates.append(z._floor(ctr + Vector3(1.8, 0, -2.2)) + Vector3(0, 0.9, 0))
	var lamp := FlickerLight.new()
	lamp.light_color = Color(0.6, 1.0, 0.8)
	lamp.light_energy = 0.8
	lamp.omni_range = 9.0
	lamp.position = ctr + Vector3(0, 2.0, 0)
	z.add_child(lamp)
	z.blocked.append(Vector3(c.x, c.y, r + 2.0))


# ---------------------------------------------------------------- pieces

## A pale dead tree: a trunk, a few bare limbs; big ones get a round
## collider on the trunk.
func dead_tree(p: Vector3, h: float) -> void:
	var st := MeshLib.begin()
	var bark := Color(0.4, 0.38, 0.34).lerp(Color(0.6, 0.57, 0.5), rng.randf())
	var lean := Vector3(rng.randf_range(-0.15, 0.15), 1.0, rng.randf_range(-0.15, 0.15)).normalized()
	var r0 := h * 0.05
	# A gnarled trunk: it wanders a little as it rises, flares into its
	# roots, swells at old knots and ends in a broken, splintered top.
	var ws := p.x * 0.37 + p.z * 0.61
	var tp: Array = [Vector3(0, -0.6, 0)]
	var tr: Array = [r0 * 1.9]
	for i in 8:
		var u := float(i + 1) / 8.0
		var wob := Vector3(sin(ws + u * 7.0), 0, cos(ws * 1.3 + u * 5.0)) * r0 * 0.9 * sin(u * PI)
		tp.append(lean * h * u + wob)
		var knot := 1.0 + 0.18 * maxf(0.0, sin(ws * 2.0 + u * 17.0))
		tr.append(lerpf(r0 * 1.25, r0 * 0.3, pow(u, 0.9)) * knot * (1.6 if i == 0 else 1.0))
	MeshLib.tube_into(st, tp, tr, 11, bark.darkened(0.35), bark.lightened(0.08))
	var top: Vector3 = tp[tp.size() - 1]
	for k in 3:
		var sa := ws + k * 2.1
		MeshLib.tube_into(st, [top - lean * 0.1, top + Vector3(cos(sa) * 0.05, 0.25 + k * 0.08, sin(sa) * 0.05)], [r0 * 0.2, 0.005], 4, bark.lightened(0.15))
	for k in rng.randi_range(3, 6):
		var t := rng.randf_range(0.4, 0.9)
		var o := lean * h * t
		var a := rng.randf() * TAU
		var dir := Vector3(cos(a), rng.randf_range(0.2, 0.9), sin(a)).normalized()
		var l := h * rng.randf_range(0.2, 0.4) * (1.1 - t)
		var tip := o + dir * l
		MeshLib.tube_into(st, [o, o.lerp(tip, 0.5) + Vector3(0, 0.2, 0), tip], [r0 * 0.5, r0 * 0.3, 0.03], 5, bark)
		if rng.randf() < 0.6:
			var d2 := (dir + Vector3(rng.randf_range(-0.6, 0.6), 0.3, rng.randf_range(-0.6, 0.6))).normalized()
			MeshLib.tube_into(st, [tip, tip + d2 * l * 0.5], [0.04, 0.015], 4, bark)
	# Roots spreading over the mud.
	for k in 4:
		var a3 := TAU * k / 4.0 + rng.randf()
		var d3 := Vector3(cos(a3), 0, sin(a3))
		var e := d3 * h * 0.18
		e.y = z.floor_height(p.x + e.x, p.z + e.z) - p.y
		MeshLib.tube_into(st, [Vector3(0, 0.2, 0), d3 * h * 0.08 + Vector3(0, 0.05, 0), e], [r0 * 0.6, r0 * 0.35, 0.03], 5, bark.darkened(0.2))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	mi.material_override = SeaLife.textured_mat("rock_face_03", "", 0.6, 0.85, 0.55)
	mi.position = p
	mi.visibility_range_end = 150.0
	z._decor.add_child(mi)
	# Only trunks off the middle of the way get a collider: a diver may
	# brush through a tree in a passage, but never snags on one.
	if h > 5.0 and z.layout.field(p.x, p.z).x < 0.8:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = maxf(0.3, r0 * 1.1)
		cap.height = h * 0.55
		cs.shape = cap
		cs.position = lean * h * 0.27
		cs.transform.basis = Basis(Quaternion(Vector3.UP, lean))
		body.add_child(cs)
		body.position = p
		z.add_child(body)


## One bone: a shaft with knobbed ends.
func bone(st: SurfaceTool, p: Vector3, dir: Vector3, len: float) -> void:
	var a := p - dir * len * 0.5
	var b := p + dir * len * 0.5
	var col := Color(0.82, 0.8, 0.7).darkened(rng.randf() * 0.2)
	MeshLib.tube_into(st, [a, b], [len * 0.06, len * 0.06], 5, col)
	for e in [a, b]:
		MeshLib.sphere_into(st, e, Vector3.ONE * len * 0.11, col, 5, 3)


func _fish_bones(st: SurfaceTool, p: Vector3, yaw: float, s: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var col := Color(0.85, 0.84, 0.76)
	MeshLib.tube_into(st, [p + b * Vector3(-s, 0.04, 0), p + b * Vector3(s, 0.04, 0)], [0.015, 0.01], 4, col)
	MeshLib.sphere_into(st, p + b * Vector3(s * 1.1, 0.06, 0), Vector3(s * 0.25, s * 0.16, s * 0.12), col, 6, 3)
	for k in 6:
		var x := lerpf(-s * 0.7, s * 0.7, k / 5.0)
		for side: float in [-1.0, 1.0]:
			MeshLib.tube_into(st, [p + b * Vector3(x, 0.04, 0), p + b * Vector3(x - s * 0.1, 0.03, side * s * 0.3)], [0.008, 0.005], 3, col)


func _helmet(st: SurfaceTool, p: Vector3, yaw: float) -> void:
	var brass := Color(0.55, 0.42, 0.2).lerp(Color(0.35, 0.4, 0.3), rng.randf() * 0.6)
	MeshLib.sphere_into(st, p, Vector3(0.3, 0.3, 0.3), brass, 10, 6)
	MeshLib.tube_into(st, [p - Vector3(0, 0.3, 0), p - Vector3(0, 0.2, 0)], [0.32, 0.3], 10, brass.darkened(0.2))
	var f := Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.27)
	MeshLib.sphere_into(st, p + f, Vector3(0.14, 0.14, 0.05), Color(0.05, 0.08, 0.08), 8, 4)


# ---------------------------------------------------------------- decor

func scatter_decor() -> void:
	z.scatter_rocks(false)
	# The drowned forest: thickest on the narrow route and round the start.
	var made := 0
	for attempt in 400:
		if made >= int(70 * Zone.DENSITY):
			break
		var ids := ["kelp", "lagoon", "hollow_path"] if attempt % 3 else []
		var p: Vector3 = z._random_floor_point(0.0, 1.0, 0.9, ids)
		if z.is_blocked(p.x, p.z) or z._on_main_line(p):
			continue
		dead_tree(p, rng.randf_range(4.0, 11.0))
		z.blocked.append(Vector3(p.x, p.z, 2.0))
		made += 1
	if made > 0:
		Logbook.tag(z._decor.get_child(z._decor.get_child_count() - 1), "drowned_forest")
	# Bone fields on the wide route.
	var st := MeshLib.begin()
	for i in int(260 * Zone.DENSITY):
		var ids2 := ["terraces", "wreck_basin", "ruins_path"] if i % 3 else []
		var q: Vector3 = z._random_floor_point(0.0, 1.0, 0.9, ids2)
		if rng.randf() < 0.4:
			_fish_bones(st, q, rng.randf() * TAU, rng.randf_range(0.3, 0.8))
		else:
			bone(st, q + Vector3(0, 0.05, 0), Vector3(rng.randf_range(-1, 1), rng.randf_range(0.0, 0.3), rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.3, 1.2))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	mi.material_override = SeaLife.reef_mat(0.3)
	mi.visibility_range_end = 80.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	z._decor.add_child(mi)
	for i in int(60 * Zone.DENSITY):
		z._glow_plant(z._random_floor_point(0.0, 1.0, 0.95))
	schools(["cave"], 0.6)


# ---------------------------------------------------------------- hazards

func hazards(hz: Node3D) -> void:
	# Grave silt, thickest in the drowned forest.
	var made := 0
	for attempt in 200:
		if made >= int(16 * Zone.DENSITY):
			break
		var ids := ["kelp", "hollow_path", "to_sink", "garden_path"] if attempt % 3 else []
		var p: Vector3 = z._random_floor_point(0.05, 0.95, 0.6, ids)
		if z.is_blocked(p.x, p.z) or Vector2(p.x - z.spawn_point.x, p.z - z.spawn_point.z).length() < 16.0:
			continue
		var m := SinkMud.new()
		m.zone = z
		m.radius = rng.randf_range(3.0, 5.5)
		m.seed_value = z.seed_value * 3 + attempt
		m.position = p
		hz.add_child(m)
		z.blocked.append(Vector3(p.x, p.z, m.radius))
		made += 1
	# Grave lights drifting over the routes.
	made = 0
	for attempt in 200:
		if made >= int(22 * Zone.DENSITY):
			break
		var p2: Vector3 = z._random_floor_point(0.04, 1.0, 0.7)
		if Vector2(p2.x - z.spawn_point.x, p2.z - z.spawn_point.z).length() < 22.0:
			continue
		var w := Wisp.new()
		w.home = p2 + Vector3(0, rng.randf_range(2.0, 4.5), 0)
		w.radius = rng.randf_range(3.0, 7.0)
		w.seed_value = z.seed_value * 17 + attempt
		hz.add_child(w)
		made += 1


# ---------------------------------------------------------------- route scenes

func detail_scene(p: Vector3, along: Vector3, side: float) -> void:
	if rng.randf() < 0.5:
		dead_tree(p, rng.randf_range(6.0, 12.0))
		dead_tree(z._floor(p + along * 4.0 + along.cross(Vector3.UP) * side * 2.5), rng.randf_range(3.0, 6.0))
	else:
		var st := MeshLib.begin()
		for k in 10:
			var q := z._floor(p + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3))) - p
			bone(st, q + Vector3(0, 0.05, 0), Vector3(rng.randf_range(-1, 1), 0.2, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.4, 1.4))
		_helmet(st, Vector3(0, z.floor_height(p.x, p.z) - p.y + 0.25, 0), rng.randf() * TAU)
		var mi := MeshInstance3D.new()
		mi.mesh = MeshLib.finish(st, true)
		mi.material_override = SeaLife.reef_mat(0.4)
		mi.position = p
		mi.visibility_range_end = 70.0
		z._decor.add_child(mi)
