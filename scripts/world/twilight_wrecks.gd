class_name TwilightWrecks
extends RefCounted
## Zone 2 – "Twilight Wrecks", map "Cargo Graveyard" (GDD section 4): the
## set pieces and decoration that differ from Zone 1. The shared parts
## (terrain, caves, drop, tunnels, air bell, safe room, currents, hazards,
## loot, signs) are built by Zone with the Zone 2 layout.
##
##   Drop cage        the team arrives here, at the foot of a cable from above
##   Hull Run         narrow, winding gorge (route 1)
##   Container Terraces  wide steps strewn with shipping containers (route 2)
##   Anchor Field     dead end: giant anchors and chains
##   Cold Seep        dead end: near-freezing water, tube worms, methane
##   Freighter Graveyard  a freighter broken in two, a diving bell
##   Ferry Wreck      dead end: a ferry lying on its side, a way in from above
##   The Drop         the trench down to the tunnels and the safe room

var z: Zone
var rng: RandomNumberGenerator


func _init(zone: Zone) -> void:
	z = zone
	rng = zone._rng


func build_set_pieces() -> void:
	_arrival()
	_freighter_graveyard()
	z._build_air_pocket()
	var pk: AirPocket = z.pockets[z.pockets.size() - 1]
	z.blocked.append(Vector3(pk.position.x, pk.position.z, 10.0))
	_container_terraces()
	_ferry_wreck()
	_anchor_field()
	_cold_seep()


# ---------------------------------------------------------------- arrival

## The drop cage the team rode down in, resting at the foot of its cable
## with a work lamp, and the spawn point just above it.
func _arrival() -> void:
	var st: Dictionary = z.layout.basin("lagoon")
	var c: Vector2 = st.c
	var fl := z._floor(Vector3(c.x, 0, c.y))
	z.spawn_point = fl + Vector3(-1.6, 6.0, -0.8)
	var root := Node3D.new()
	root.name = "DropCage"
	root.position = fl
	z.add_child(root)
	var steel := Wrecks.material()
	var st2 := MeshLib.begin()
	var frame := Color(0.55, 0.42, 0.3)
	var hx := 1.7
	var hy := 3.4
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			MeshLib.tube_into(st2, [Vector3(sx * hx, 0, sz * hx), Vector3(sx * hx, hy, sz * hx)], [0.07, 0.07], 6, frame)
	for y in [0.15, hy * 0.5, hy]:
		for k in 4:
			var a := Vector3(hx, y, hx).rotated(Vector3.UP, PI * 0.5 * k)
			var b := Vector3(hx, y, -hx).rotated(Vector3.UP, PI * 0.5 * k)
			MeshLib.tube_into(st2, [a, b], [0.05, 0.05], 5, frame)
	# Mesh walls on three sides (the fourth is the open gate).
	for k in 3:
		for i in 9:
			var t := -hx + i * hx * 0.25
			var a2 := Vector3(t, 0.15, -hx).rotated(Vector3.UP, PI * 0.5 * k)
			var b2 := Vector3(t, hy, -hx).rotated(Vector3.UP, PI * 0.5 * k)
			MeshLib.tube_into(st2, [a2, b2], [0.015, 0.015], 3, frame.darkened(0.2))
	# Hoist frame and the cable going up into the dark.
	MeshLib.tube_into(st2, [Vector3(-hx, hy, 0), Vector3(0, hy + 1.2, 0), Vector3(hx, hy, 0)], [0.06, 0.06, 0.06], 5, frame)
	# The cable runs up to a sheave block bolted into the overhang above.
	var roof_y := z.roof_height(fl.x, fl.z)
	var top := (roof_y - fl.y) if roof_y < INF else hy + 60.0
	MeshLib.tube_into(st2, [Vector3(0, hy + 1.2, 0), Vector3(0.3, top - 0.6, 0.4)], [0.04, 0.04], 4, Color(0.3, 0.3, 0.3))
	MeshLib.tube_into(st2, [Vector3(0.3, top - 0.9, 0.0), Vector3(0.3, top - 0.9, 0.8)], [0.35, 0.35], 12, frame.darkened(0.3))
	MeshLib.box_into(st2, Vector3(0.3, top - 0.2, 0.4), Vector3(0.6, 0.5, 0.6), frame.darkened(0.4))
	for sx in [-1.0, 1.0]:
		MeshLib.box_into(st2, Vector3(0.3 + sx * 0.45, top - 0.7, 0.4), Vector3(0.06, 0.5, 0.45), frame.darkened(0.2))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st2, false)
	mi.material_override = steel
	root.add_child(mi)
	# Floor and roof plates collide (the bars do not).
	BuildKit.box(root, Vector3(0, 0.08, 0), Vector3(hx * 2.0, 0.16, hx * 2.0), Color(0.4, 0.35, 0.3))
	BuildKit.box(root, Vector3(0, hy, 0), Vector3(hx * 2.0, 0.1, hx * 2.0), Color(0.4, 0.35, 0.3))
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.72, 0.4)
	lamp.light_energy = 2.2
	lamp.omni_range = 16.0
	lamp.position = Vector3(hx - 0.3, hy - 0.4, hx - 0.3)
	root.add_child(lamp)
	BuildKit.mesh(root, BuildKit.low_poly_sphere(0.16), lamp.position, BuildKit.mat(Color(1.0, 0.75, 0.4), 4.0))
	z.blocked.append(Vector3(fl.x, fl.z, 5.0))
	# The start pack rode down in the cage.
	z.add_supply_crate(fl + Vector3(0.2, 0.16, -0.7), 0.0)


# ---------------------------------------------------------------- freighter

## A freighter broken amidships: two halves on the basin floor with a gap
## between the torn ends, spilled containers around them, a work lamp in
## the stern hold and the old diving bell to one side.
func _freighter_graveyard() -> void:
	var b: Dictionary = z.layout.basin("wreck_basin")
	var c: Vector2 = b.c
	# The ship lies across the route, so the way through is the gap between
	# the torn halves.
	var tp: Vector4 = z.layout.path("to_sink").pts[0]
	var route := Vector3(tp.x - c.x, 0, tp.y - c.y).normalized()
	var across := route.cross(Vector3.UP)
	var yaw := atan2(across.x, across.z) + rng.randf_range(-0.2, 0.2) + (PI if rng.randf() < 0.5 else 0.0)
	var axis := Vector3(sin(yaw), 0, cos(yaw))  # bow direction (+Z local)
	var side := axis.cross(Vector3.UP)
	var paint: Color = Wrecks.PAINTS[rng.randi() % 3]
	var halves: Array[Node3D] = []
	for bow in [true, false]:
		var h := Wrecks.freighter_half(bow, paint, z.seed_value)
		var along := 7.5 if bow else -7.5
		var p := Vector3(c.x, 0, c.y) + axis * along + side * rng.randf_range(-1.0, 1.0)
		var fl := minf(z.floor_height(p.x, p.z), z.floor_height(p.x + axis.x * along * 4.0, p.z + axis.z * along * 4.0))
		h.position = Vector3(p.x, fl + Wrecks.F_K * 0.75, p.z)
		h.rotation = Vector3(rng.randf_range(-0.05, 0.05) * (1.0 if bow else -1.0), yaw + rng.randf_range(-0.08, 0.08),
				rng.randf_range(0.12, 0.24) * (1.0 if rng.randf() < 0.5 else -1.0))
		z.add_child(h)
		halves.append(h)
		Wrecks.ground_skirt(h, z)
		for k in 5:
			var q := h.to_global(Vector3(0, 0, (4.0 + k * 7.0) * (1.0 if bow else -1.0)))
			z.blocked.append(Vector3(q.x, q.z, 10.0))
	var bow_half := halves[0]
	var stern := halves[1]
	# Work lamp left burning in the stern hold, and what was being salvaged.
	var lamp := FlickerLight.new()
	lamp.light_color = Color(1.0, 0.8, 0.5)
	lamp.light_energy = 2.0
	lamp.omni_range = 14.0
	lamp.position = Vector3(0, -2.0, -10.0)
	stern.add_child(lamp)
	z._cell_candidates.append(stern.to_global(Vector3(0.8, -4.2, -15.0)))
	z.add_crate(stern.to_global(Vector3(-2.0, -4.6, -7.0)), LootCrate.CASE, ["medkit", "battery", "coin"])
	z.add_crate(bow_half.to_global(Vector3(1.5, -4.6, 9.0)), LootCrate.STRONG, ["relic", "coin", "coin"])
	z._add_pickup(bow_half.to_global(Vector3(-1.0, -3.8, 16.0)), "coin")
	# Containers that slid off the deck, between and around the halves.
	for k in 9:
		# Off the route: beside the halves, never in the gap.
		var along2 := rng.randf_range(16.0, 38.0) * (1.0 if k % 2 == 0 else -1.0)
		var off := rng.randf_range(9.0, 18.0) * (1.0 if rng.randf() < 0.5 else -1.0)
		var p2 := Vector3(c.x, 0, c.y) + axis * along2 + side * off
		_container(p2, yaw + rng.randf_range(-1.2, 1.2), k == 3, rng.randf() < 0.25)
	# The diving bell stands off to one side of the wreck.
	# (50° off the route line: clear of both the route and the hull.)
	var bell_ang := atan2(side.z, side.x) + (0.0 if rng.randf() < 0.5 else PI) + 0.87 * (1.0 if rng.randf() < 0.5 else -1.0)
	z._build_diving_bell(fposmod(bell_ang, TAU))
	# Silvery schools circle the wreck.
	for i in 3:
		var school := FishSchool.new()
		school.kind = "sardine"
		school.count = 60
		school.seed_value = z.seed_value + 40 + i
		school.position = Vector3(c.x, -float(b.depth) + 12.0 + i * 4.0, c.y) + axis * (i - 1) * 18.0
		school.radius = 7.0 + i * 2.0
		z._decor.add_child(school)


## A shipping container on the floor (optionally with a second one stacked
## on top). Open ones have their doors gone and a crate inside.
func _container(p: Vector3, yaw: float, open: bool, stacked: bool) -> void:
	var fl := z._floor(p)
	var paint: Color = Wrecks.PAINTS[rng.randi() % Wrecks.PAINTS.size()]
	var ct := Wrecks.container(paint, open)
	ct.position = fl + Vector3(0, Wrecks.C_SIZE.y * 0.5 - 0.35, 0)
	ct.rotation = Vector3(rng.randf_range(-0.06, 0.06), yaw, rng.randf_range(-0.08, 0.08))
	z.add_child(ct)
	z.blocked.append(Vector3(fl.x, fl.z, 4.5))
	if open:
		z.add_crate(ct.to_global(Vector3(-1.4, -0.95, 0)), LootCrate.WOOD, ["oxygen", "battery", "flare"])
	elif stacked:
		var top := Wrecks.container(Wrecks.PAINTS[rng.randi() % Wrecks.PAINTS.size()], false)
		top.position = ct.to_global(Vector3(rng.randf_range(-0.6, 0.6), Wrecks.C_SIZE.y, 0))
		top.rotation = ct.rotation + Vector3(0, rng.randf_range(-0.25, 0.25), 0)
		z.add_child(top)


# ---------------------------------------------------------------- containers

## The wide route: shipping containers lie along the terrace steps, out of
## the middle of the channel so the way down stays open.
func _container_terraces() -> void:
	var path: Dictionary = z.layout.path("terraces")
	var pts: Array = path.pts
	var n := 0
	for i in range(1, pts.size() - 1):
		var v: Vector4 = pts[i]
		var nx: Vector4 = pts[i + 1]
		var along := Vector3(nx.x - v.x, 0, nx.y - v.y).normalized()
		var side := along.cross(Vector3.UP)
		for k in 3:
			var t := rng.randf_range(0.1, 0.9)
			var base := Vector3(lerpf(v.x, nx.x, t), 0, lerpf(v.y, nx.y, t))
			var off := v.w * rng.randf_range(0.5, 0.75) * (1.0 if rng.randf() < 0.5 else -1.0)
			var p := base + side * off
			if not z.layout.is_open(p.x, p.z) or z.is_blocked(p.x, p.z):
				continue
			var yaw := atan2(along.x, along.z) + rng.randf_range(-0.5, 0.5) + (PI * 0.5 if rng.randf() < 0.7 else 0.0)
			_container(p, yaw, n == 4 or n == 10, rng.randf() < 0.3)
			n += 1


# ---------------------------------------------------------------- ferry

## A ferry lying on its starboard side, its torn port side facing up. It is
## solid (lying on its side, its open hull left slots against the ground a
## diver could be wedged in); what was salvaged lies on the upturned side.
func _ferry_wreck() -> void:
	var b: Dictionary = z.layout.basin("ruins")
	var c: Vector2 = b.c
	var f := Wrecks.ferry(z.seed_value)
	var fl := z._floor(Vector3(c.x, 0, c.y))
	f.position = fl + Vector3(0, 3.6, 0)
	f.rotation = Vector3(0, rng.randf() * TAU, -1.35)
	z.add_child(f)
	# Lift it clear of the slope it rests on and close the gap under the
	# side it lies on.
	Wrecks.ground_skirt(f, z, 6, func(v: Vector3) -> bool: return v.x > 3.0, true)
	for k in 3:
		var q := f.to_global(Vector3(0, 0, -12.0 + k * 12.0))
		z.blocked.append(Vector3(q.x, q.z, 9.0))
	var lamp := FlickerLight.new()
	lamp.light_color = Color(0.7, 0.9, 1.0)
	lamp.light_energy = 1.6
	lamp.omni_range = 10.0
	lamp.position = Vector3(-5.6, 0.5, 2.0)
	f.add_child(lamp)
	var buoy := Assets.model("lifebuoy", Color(0.8, 0.75, 0.7))
	buoy.position = Vector3(-4.9, 1.5, -6.0)
	buoy.rotation = Vector3(0.3, 0, PI * 0.5)
	f.add_child(buoy)
	z._cell_candidates.append(f.to_global(Vector3(-5.6, -0.4, 4.5)))
	z.add_crate(f.to_global(Vector3(-5.3, 0.2, -3.5)), LootCrate.RUST, ["medkit", "coin", "warmth"])
	z._add_pickup(f.to_global(Vector3(-5.4, 0.5, 9.0)), "relic")


# ---------------------------------------------------------------- anchor field

## Giant anchors lost by the fleet, lying in a side basin with their chains.
func _anchor_field() -> void:
	var b: Dictionary = z.layout.basin("kelp_hollow")
	var c: Vector2 = b.c
	var chain_pts: Array[Vector3] = []
	for k in 3:
		var a := TAU * k / 3.0 + rng.randf() * 0.6
		var p := z._floor(Vector3(c.x + cos(a) * 7.0, 0, c.y + sin(a) * 7.0))
		var an := Wrecks.anchor(z.seed_value + k)
		an.position = p + Vector3(0, 0.45, 0)
		an.rotation = Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, PI * 0.5 * 0.92)
		z.add_child(an)
		chain_pts.append(an.to_global(Vector3(0, 6.3, 0)))
		z.blocked.append(Vector3(p.x, p.z, 5.5))
	# Chains running from each anchor ring off into the silt.
	var st := MeshLib.begin()
	var iron := Color(0.25, 0.22, 0.2)
	for k in chain_pts.size():
		var a2: Vector3 = chain_pts[k]
		var dir := Vector3(a2.x - c.x, 0, a2.z - c.y).normalized()
		var b2 := a2 + dir * 14.0
		for i in 40:
			var t := float(i) / 39.0
			var q := a2.lerp(b2, t)
			q.y = z.floor_height(q.x, q.z) + 0.25 + (1.0 - t) * 0.4
			var bs := Basis(Vector3.UP, atan2(dir.x, dir.z))
			MeshLib.sphere_into(st, q, bs * (Vector3(0.12, 0.08, 0.2) if i % 2 == 0 else Vector3(0.08, 0.2, 0.12)), iron, 6, 3)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	mi.material_override = Wrecks.material()
	mi.visibility_range_end = 120.0
	z._decor.add_child(mi)
	var ctr := z._floor(Vector3(c.x, 0, c.y))
	z.add_crate(ctr + Vector3(0, -0.06, 0), LootCrate.STRONG, ["relic", "coin", "pearl"])
	z._cell_candidates.append(z._floor(ctr + Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6))) + Vector3(0, 0.9, 0))


# ---------------------------------------------------------------- cold seep

## Near-freezing water seeping out of the floor: pale bacterial mats, tube
## worm clusters, mussel beds and streams of methane bubbles. Divers get
## cold fast here (a cold patch, see Zone.water_temperature_at).
func _cold_seep() -> void:
	var b: Dictionary = z.layout.basin("coral_garden")
	var c: Vector2 = b.c
	var ctr := z._floor(Vector3(c.x, 0, c.y))
	z.cold_spots.append({"c": ctr + Vector3(0, 3.0, 0), "r": 24.0, "temp": 1.5})
	# Bacterial mats: irregular patches draped over the floor (white and
	# orange), a little thicker in the middle.
	var mats := [MeshLib.begin(), MeshLib.begin()]
	for i in 16:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 14.0
		var p := z._floor(ctr + Vector3(cos(a) * r, 0, sin(a) * r))
		var rad := rng.randf_range(0.8, 2.6)
		var which := 0 if rng.randf() < 0.7 else 1
		_drape(mats[which], p, rad, float(i) * 1.7 + a, Color(0.72, 0.72, 0.66) if which == 0 else Color(0.72, 0.42, 0.16))
	for k in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = MeshLib.finish(mats[k], true)
		mi.material_override = SeaLife.reef_mat(0.25)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 110.0
		z._decor.add_child(mi)
	var st := MeshLib.begin()
	for k in 12:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 13.0
		var cc := z._floor(ctr + Vector3(cos(a) * r, 0, sin(a) * r))
		for i in rng.randi_range(8, 16):
			var p := cc + Vector3(rng.randf_range(-0.7, 0.7), 0, rng.randf_range(-0.7, 0.7))
			p.y = z.floor_height(p.x, p.z) - 0.05
			var h := rng.randf_range(0.5, 1.6)
			var lean := Vector3(rng.randf_range(-0.15, 0.15), 1.0, rng.randf_range(-0.15, 0.15)).normalized()
			MeshLib.tube_into(st, [p, p + lean * h], [0.035, 0.03], 5, Color(0.9, 0.88, 0.82))
			MeshLib.sphere_into(st, p + lean * (h + 0.06), Vector3(0.07, 0.09, 0.07), Color(0.85, 0.12, 0.12), 6, 3)
		for i in 20:
			var q := cc + Vector3(rng.randf_range(-1.4, 1.4), 0, rng.randf_range(-1.4, 1.4))
			q.y = z.floor_height(q.x, q.z) + 0.03
			MeshLib.sphere_into(st, q, Vector3(0.09, 0.04, 0.05), Color(0.12, 0.12, 0.16), 5, 3)
	var worms := MeshInstance3D.new()
	worms.mesh = MeshLib.finish(st, true)
	worms.material_override = SeaLife.reef_mat(0.3)
	worms.visibility_range_end = 90.0
	z._decor.add_child(worms)
	for i in 5:
		var a := rng.randf() * TAU
		var p := z._floor(ctr + Vector3(cos(a), 0, sin(a)) * rng.randf_range(2.0, 11.0))
		z._decor.add_child(_seep_bubbles(p))
	z.add_crate(ctr + Vector3(2.0, -0.06, -1.0), LootCrate.STRONG, ["relic", "pearl", "coin"])
	z._add_pickup(ctr + Vector3(-1.5, 0.6, 1.5), "pearl")
	z._add_pickup(ctr + Vector3(0.0, 0.6, 3.0), "warmth")
	z._cell_candidates.append(z._floor(ctr + Vector3(rng.randf_range(-8, 8), 0, rng.randf_range(-8, 8))) + Vector3(0, 0.9, 0))


## A soft-edged patch with a wavy outline laid over the floor.
func _drape(st: SurfaceTool, c: Vector3, rad: float, seed: float, col: Color) -> void:
	var segs := 22
	var centre := Vector3(c.x, z.floor_height(c.x, c.z) + 0.06, c.z)
	var ring: Array[Vector3] = []
	var mid: Array[Vector3] = []
	for k in segs:
		var th := TAU * k / segs
		var rr := rad * (1.0 + 0.22 * sin(th * 3.0 + seed) + 0.12 * sin(th * 5.0 + seed * 1.7))
		var q := c + Vector3(cos(th) * rr, 0, sin(th) * rr)
		ring.append(Vector3(q.x, z.floor_height(q.x, q.z) + 0.02, q.z))
		var m := c + Vector3(cos(th) * rr * 0.55, 0, sin(th) * rr * 0.55)
		mid.append(Vector3(m.x, z.floor_height(m.x, m.z) + 0.05, m.z))
	# Thick in the middle, fading into the silt at the rim.
	var cm := col.darkened(0.15)
	var ce := col.lerp(Color(0.24, 0.21, 0.17), 0.75)
	for k in segs:
		var k2 := (k + 1) % segs
		MeshLib._tri(st, centre, mid[k], mid[k2], col, cm, cm)
		MeshLib._tri(st, mid[k], ring[k], ring[k2], cm, ce, ce)
		MeshLib._tri(st, mid[k], ring[k2], mid[k2], cm, ce, cm)


func _seep_bubbles(p: Vector3) -> GPUParticles3D:
	var b := GPUParticles3D.new()
	b.amount = 40
	b.lifetime = 6.0
	b.preprocess = 6.0
	b.position = p
	b.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 30, 6))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.15
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 8.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.2
	pm.gravity = Vector3(0, 1.0, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.6
	b.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.07)
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/bubble.gdshader")
	sm.set_shader_parameter("surface_y", 0.0)
	q.material = sm
	b.draw_pass_1 = q
	return b


# ---------------------------------------------------------------- decoration

## Deep-water life and debris instead of Zone 1's coral and kelp.
func scatter_decor() -> void:
	var d := z._decor
	z.scatter_rocks(false)
	var reef := SeaLife.reef_mat(0.4)
	var place := func(mesh: Mesh, mat: Material, p: Vector3, scl: float, tilt: float = 0.1) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = p
		mi.rotation = Vector3(rng.randf_range(-tilt, tilt), rng.randf() * TAU, rng.randf_range(-tilt, tilt))
		mi.scale = Vector3.ONE * scl
		mi.visibility_range_end = 80.0
		d.add_child(mi)
		return mi
	# Deep reef: sponges, sea fans and glowing anemones in muted colours.
	var cols := [Color(0.85, 0.55, 0.25), Color(0.7, 0.2, 0.25), Color(0.55, 0.3, 0.6), Color(0.85, 0.8, 0.6), Color(0.3, 0.55, 0.6)]
	for g in 55:
		var c0: Vector3 = z._random_floor_point(0.0, 1.0, 0.9)
		for i in rng.randi_range(3, 7):
			var a := rng.randf() * TAU
			var p: Vector3 = z._floor(c0 + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 3.0)) - Vector3(0, 0.05, 0)
			var col: Color = cols[rng.randi() % cols.size()]
			match rng.randi() % 4:
				0, 1:
					place.call(SeaLife.tube_sponge_mesh(rng.randi() % 4, col), reef, p, rng.randf_range(0.8, 1.6))
				2:
					var fan: MeshInstance3D = place.call(SeaLife.sea_fan_mesh(rng.randi() % 4, col.darkened(0.2)),
							SeaLife.creature_mat(2, {"amp": 0.03, "speed": 0.9, "height": 1.2, "sheen": 0.1}), p, rng.randf_range(1.0, 1.8), 0.05)
					fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_:
					var an: MeshInstance3D = place.call(SeaLife.anemone_mesh(rng.randi() % 3),
							SeaLife.creature_mat(2, {"amp": 0.16, "speed": 1.2, "height": 0.45, "sheen": 0.3, "glow": 0.8}), p, rng.randf_range(0.8, 1.3), 0.05)
					an.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in int(160 * Zone.DENSITY):
		z._glow_plant(z._random_floor_point(0.0, 1.0, 0.95))
	# Debris from the sunken fleet (small, no collision).
	var junk := [["barrel_03", 1.2], ["Barrel_01", 1.2], ["wooden_crate_01", 1.4], ["old_military_crate", 1.0],
			["small_lpg_tank", 1.0], ["lifebuoy", 1.0], ["metal_tool_chest", 1.0]]
	for i in int(55 * Zone.DENSITY):
		var j: Array = junk[rng.randi() % junk.size()]
		var p: Vector3 = z._random_floor_point(0.0, 1.0, 0.85)
		var m := Assets.model(j[0], Color(0.55, 0.58, 0.55))
		m.position = p - Vector3(0, 0.08, 0)
		m.rotation = Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5))
		m.scale = Vector3.ONE * float(j[1])
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).visibility_range_end = 60.0
		d.add_child(m)
	# A few lone containers along the narrow route and the way to the drop,
	# lying lengthwise against the gorge walls so the middle stays open.
	for i in 6:
		var path: Dictionary = z.layout.path("kelp" if i < 3 else "to_sink")
		var pts: Array = path.pts
		var k := rng.randi_range(0, pts.size() - 2)
		var v: Vector4 = pts[k]
		var nx: Vector4 = pts[k + 1]
		if v.w < 8.0:
			continue
		var along := Vector3(nx.x - v.x, 0, nx.y - v.y).normalized()
		var t := rng.randf_range(0.2, 0.8)
		var off := v.w * rng.randf_range(0.65, 0.8) * (1.0 if rng.randf() < 0.5 else -1.0)
		var p2 := Vector3(lerpf(v.x, nx.x, t), 0, lerpf(v.y, nx.y, t)) + along.cross(Vector3.UP) * off
		if not z.layout.is_open(p2.x, p2.z) or z.is_blocked(p2.x, p2.z):
			continue
		_container(p2, atan2(along.x, along.z) + PI * 0.5 + rng.randf_range(-0.15, 0.15), false, false)
	for i in 12:
		var crab := Crab.new()
		crab.variant = rng.randi() % 3
		crab.zone = z
		crab.position = z._random_floor_point(0.0, 0.6, 0.8)
		crab.rotation.y = rng.randf() * TAU
		d.add_child(crab)
	var kinds := ["sardine", "angel", "sardine", "tang", "sardine"]
	for i in kinds.size():
		var p3: Vector3 = z._random_floor_point(0.0, 0.6, 0.6)
		var school := FishSchool.new()
		school.kind = kinds[i]
		school.count = 60 if kinds[i] == "sardine" else rng.randi_range(8, 14)
		school.seed_value = z.seed_value * 11 + i
		school.position = p3 + Vector3(0, rng.randf_range(3.0, 7.0), 0)
		school.radius = rng.randf_range(4, 8)
		school.speed = rng.randf_range(0.2, 0.4)
		d.add_child(school)
	var big := [["grouper", 0.1, Vector3(6, 1, 5), 80.0], ["grouper", 0.42, Vector3(8, 2, 6), 90.0],
			["manta", 0.3, Vector3(16, 3, 18), 120.0], ["grouper", 0.92, Vector3(8, 2, 8), 90.0]]
	for bg in big:
		var p4: Vector3 = z._random_floor_point(float(bg[1]) - 0.05, float(bg[1]) + 0.05, 0.3)
		var wd := Wanderer.new()
		wd.kind = bg[0]
		wd.span = bg[2]
		wd.period = bg[3]
		wd.phase = rng.randf() * TAU
		wd.position = p4 + Vector3(0, 4.0 if bg[0] != "manta" else 10.0, 0)
		d.add_child(wd)
