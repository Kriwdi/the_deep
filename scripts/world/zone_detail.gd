class_name ZoneDetail
extends RefCounted
## Second detail layer for every zone, built after its set pieces and decor:
## rock outcrops set into the gorge walls, glowing growth on the walls of
## the dark zones (so their shapes read in the murk, not only in the torch
## beam), and small scenes along the routes that tell what lies here: an
## anchor and pots on the reef, broken masts among the wrecks, pit props
## and rails in the mine, tube worms and a whale's bones in the abyss,
## fallen columns and glyph stones in the city. Placement comes from the
## zone's seeded RNG; nothing here collides except the outcrops (convex
## scans, set into the wall).

var z: Zone
var rng: RandomNumberGenerator


func _init(zone: Zone) -> void:
	z = zone
	rng = zone._rng


func build() -> void:
	_outcrops()
	if z.zone_index >= 2:
		_wall_glow()
	if z.world:
		_scenes(int(z.world.scene_count()), z.world.detail_scene)
		_notes()
		return
	match z.zone_index:
		1:
			_scenes(9, _reef_scene)
		2:
			_scenes(9, _mast_scene)
		3:
			_scenes(14, _mine_scene)
		4:
			_scenes(10, _abyss_scene)
			_lurefish(int(7 * Zone.DENSITY))
		5:
			_scenes(12, _city_scene)
			_lurefish(int(4 * Zone.DENSITY))
	_notes()


## Two Halcyon slates per zone, one in each half of the route. They get an
## RNG of their own (from the seed) so adding them moves nothing else.
func _notes() -> void:
	if z.zone_index < 1 or z.zone_index > 5:
		return
	var saved := rng
	rng = RandomNumberGenerator.new()
	rng.seed = hash(z.seed_value * 7919 + z.zone_index * 31 + 5)
	for k in 2:
		var spot := {}
		for attempt in 6:
			spot = _route_spot(0.1 + k * 0.45, 0.48 + k * 0.45)
			if not spot.is_empty() and z.detail_spots.all(func(d: Vector3) -> bool: return d.distance_to(spot.pos) > 5.0):
				break
			if attempt < 5:
				spot = {}
		if spot.is_empty():
			push_warning("no place for Halcyon slate %d in zone %d" % [k + 1, z.zone_index])
			continue
		var n := StoryNote.new()
		n.note_id = "n%d_%d" % [z.zone_index, k + 1]
		n.position = (spot.pos as Vector3) + (spot.along as Vector3).cross(Vector3.UP) * rng.randf_range(-1.5, 1.5)
		n.position.y = z.floor_height(n.position.x, n.position.z) + 0.04
		n.rotation.y = rng.randf() * TAU
		z._decor.add_child(n)
	rng = saved


## Deep fish with glowing lures drifting low over the route: small lights
## moving in the dark, something to see before you see the fish.
func _lurefish(n: int) -> void:
	for i in n:
		var spot := _route_spot(0.05, 0.95)
		if spot.is_empty():
			continue
		var wd := Wanderer.new()
		wd.kind = "lure"
		wd.span = Vector3(rng.randf_range(3.0, 6.0), 0.6, rng.randf_range(3.0, 6.0))
		wd.period = rng.randf_range(60.0, 110.0)
		wd.phase = rng.randf() * TAU
		wd.scale = Vector3.ONE * rng.randf_range(0.9, 1.6)
		wd.position = (spot.pos as Vector3) + Vector3(0, rng.randf_range(1.6, 3.5), 0)
		z._decor.add_child(wd)
		z.detail_spots.append(wd.position)


# ---------------------------------------------------------------- helpers

## A random point on a route's floor (paths only), with the direction the
## route runs there and its half width.
func _route_spot(p_min: float, p_max: float) -> Dictionary:
	for attempt in 40:
		var s: Dictionary = z.layout.samples[rng.randi() % z.layout.samples.size()]
		if s.prog < p_min or s.prog > p_max or str(s.id).begins_with("side") and rng.randf() < 0.5:
			continue
		var p: Vector2 = s.p
		var q := Vector3(p.x, z.floor_height(p.x, p.y), p.y)
		if z.is_blocked(q.x, q.z) or z.caves.tube_clearance(q) < 5.0:
			continue
		# The local direction: towards the nearest other sample of the same id.
		var along := Vector2.ZERO
		var best := INF
		for o in z.layout.samples:
			if o.id != s.id:
				continue
			var d: float = (o.p as Vector2).distance_to(p)
			if d > 0.5 and d < best:
				best = d
				along = ((o.p as Vector2) - p).normalized()
		if along == Vector2.ZERO:
			along = Vector2(0, -1)
		return {"pos": q, "along": Vector3(along.x, 0, along.y), "w": float(s.w), "id": s.id}
	return {}


## The foot of the wall to one side of a route spot, if it is near.
func _wall_from(spot: Dictionary, side: float, y_above: float) -> Dictionary:
	var dir: Vector3 = spot.along.cross(Vector3.UP) * side
	var start: Vector3 = spot.pos
	return z._wall_spot(start, dir, start.y + y_above)


func _add(st: SurfaceTool, mat: Material, range_end: float = 90.0, shadows: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, false)
	mi.material_override = mat
	mi.visibility_range_end = range_end
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	z._decor.add_child(mi)
	return mi


func _scenes(n: int, builder: Callable) -> void:
	var made := 0
	for attempt in n * 4:
		if made >= int(n * Zone.DENSITY):
			break
		var spot := _route_spot(0.06, 0.9)
		if spot.is_empty():
			continue
		# Off the middle of the route, towards one wall.
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var off: Vector3 = spot.along.cross(Vector3.UP) * side * float(spot.w) * rng.randf_range(0.35, 0.6)
		var p: Vector3 = z._floor(spot.pos + off)
		if z.is_blocked(p.x, p.z) or z.caves.tube_clearance(p) < 4.0:
			continue
		builder.call(p, spot.along, side)
		z.detail_spots.append(p)
		z.blocked.append(Vector3(p.x, p.z, 3.0))
		made += 1


# ---------------------------------------------------------------- walls

## Big scanned rocks set into the foot of the gorge walls, so the walls are
## broken up by ledges and buttresses instead of one smooth slope.
func _outcrops() -> void:
	var rocks := z._rock_meshes()
	var tint: Color = [Color(1, 1, 1), Color(1.0, 0.98, 0.94), Color(0.8, 0.8, 0.82), Color(0.85, 0.72, 0.6),
			Color(0.42, 0.42, 0.46), Color(0.95, 0.94, 0.86)][clampi(z.zone_index, 0, 5)]
	var placed := 0
	for attempt in int(140 * Zone.DENSITY):
		if placed >= int(70 * Zone.DENSITY):
			break
		var spot := _route_spot(0.0, 1.0)
		if spot.is_empty():
			continue
		var ws := _wall_from(spot, 1.0 if rng.randf() < 0.5 else -1.0, rng.randf_range(0.0, 2.5))
		if ws.is_empty():
			continue
		# Only real walls at the edge of the route, never a slope in its middle.
		var wp: Vector3 = ws.pos
		var sp: Vector3 = spot.pos
		if Vector2(wp.x - sp.x, wp.z - sp.z).length() < float(spot.w) * 0.8 or z._on_main_line(wp):
			continue
		if Vector2(wp.x - z.spawn_point.x, wp.z - z.spawn_point.z).length() < 25.0:
			continue
		var size := minf(rng.randf_range(2.2, 5.0), float(spot.w) * 0.6)
		if size < 1.4:
			continue
		var out: Vector3 = ws.out
		var p: Vector3 = ws.pos - out * size * 0.3
		p.y = z.floor_height(p.x, p.z) - size * 0.15
		if z.is_blocked(p.x, p.z) or z.caves.tube_clearance(p) < size + 2.0 or p.y + size > z.roof_height(p.x, p.z) - 1.0:
			continue
		var r := z._rock(rocks, p, size, true, tint)
		r.scale.y *= rng.randf_range(0.8, 1.4)
		placed += 1


## Glowing growth on the walls of the dark zones: clusters of small lights
## (bacterial mats, glow worms, luminous sponges) a few metres up the walls,
## some with a faint light of their own that picks the rock out of the dark.
func _wall_glow() -> void:
	var palette: Array = [[Color(0.2, 0.85, 0.8), Color(0.45, 0.6, 1.0)], [Color(0.3, 1.0, 0.85), Color(0.6, 0.95, 1.0)],
			[Color(0.35, 0.45, 1.0), Color(0.75, 0.35, 1.0)], [Color(0.95, 0.85, 0.45), Color(0.4, 1.0, 0.7)]][z.zone_index - 2]
	if z.world:
		palette = z.world.wall_glow()
	var mms: Array[MultiMesh] = []
	var xforms: Array = [[], []]
	var lights := 0
	for k in int(70 * Zone.DENSITY):
		var spot := _route_spot(0.0, 1.0)
		if spot.is_empty():
			continue
		var h := rng.randf_range(1.5, 7.0)
		var ws := _wall_from(spot, 1.0 if rng.randf() < 0.5 else -1.0, h)
		if ws.is_empty():
			continue
		var c: Vector3 = ws.pos
		if c.y > z.roof_height(c.x, c.z) - 0.5:
			continue
		var out: Vector3 = ws.out
		var tangent := out.cross(Vector3.UP).normalized()
		var ci := rng.randi() % 2
		for i in rng.randi_range(10, 22):
			var q := c + tangent * rng.randf_range(-2.5, 2.5) + Vector3(0, rng.randf_range(-1.6, 1.6), 0)
			# Onto the rock: step out of the wall until the floor is below.
			var fl := z.floor_height(q.x, q.z)
			var tries := 0
			while fl > q.y and tries < 8:
				q += out * 0.3
				fl = z.floor_height(q.x, q.z)
				tries += 1
			var s := rng.randf_range(0.04, 0.12)
			var b := Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, 0)).scaled(Vector3(s, s * 0.5, s))
			xforms[ci].append(Transform3D(b, q))
		if lights < 22 and k % 3 == 0:
			var ol := OmniLight3D.new()
			ol.position = c + out * 1.2
			ol.light_color = palette[ci]
			ol.light_energy = 0.7
			ol.omni_range = 7.0
			ol.shadow_enabled = false
			ol.distance_fade_enabled = true
			ol.distance_fade_begin = 50.0
			ol.distance_fade_length = 15.0
			z._decor.add_child(ol)
			lights += 1
	for ci in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = BuildKit.low_poly_sphere(1.0, 6, 3)
		mm.instance_count = xforms[ci].size()
		for i in xforms[ci].size():
			mm.set_instance_transform(i, xforms[ci][i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = BuildKit.mat(palette[ci], 3.5)
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		z._decor.add_child(mmi)
		mms.append(mm)


# ---------------------------------------------------------------- scenes

## Zone 1: a lost anchor with its chain, or a pair of old fish traps.
func _reef_scene(p: Vector3, along: Vector3, side: float) -> void:
	var rust := SeaLife.textured_mat("rusty_metal_02", "", 0.6, 0.7, 0.8, 0.6, 2.0)
	var st := MeshLib.begin()
	var yaw := rng.randf() * TAU
	var b := Basis(Vector3.UP, yaw)
	if rng.randf() < 0.55:
		# Anchor lying on its side: shank, crown arms, stock, ring, chain.
		var col := Color(0.55, 0.42, 0.32)
		var base := p + Vector3(0, 0.12, 0)
		var a0 := base + b * Vector3(0, 0, -1.4)
		var a1 := base + b * Vector3(0, 0, 1.3)
		MeshLib.tube_into(st, [a0, a1], [0.09, 0.08], 8, col, col)
		for s in [-1.0, 1.0]:
			MeshLib.tube_into(st, [a0, a0 + b * Vector3(s * 0.7, 0.05, 0.35), a0 + b * Vector3(s * 1.0, 0.1, 0.85)], [0.08, 0.07, 0.03], 8, col, col)
		MeshLib.tube_into(st, [a1 + b * Vector3(-0.9, 0.05, 0), a1 + b * Vector3(0.9, 0.05, 0)], [0.06, 0.06], 8, col, col)
		var ring := a1 + b * Vector3(0, 0.05, 0.25)
		MeshLib.tube_into(st, [ring + b * Vector3(-0.15, 0, 0), ring + b * Vector3(0, 0, 0.18), ring + b * Vector3(0.15, 0, 0)], [0.03, 0.03, 0.03], 6, col, col)
		var q := ring + b * Vector3(0, 0, 0.2)
		var dir := b * Vector3(0, 0, 1)
		for i in 26:
			dir = (dir + Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35))).normalized()
			var nq := q + dir * 0.18
			nq.y = z.floor_height(nq.x, nq.z) + 0.05
			var mid := (q + nq) * 0.5
			var lb := Basis.looking_at(nq - q + Vector3(0, 0.0001, 0), Vector3.UP).rotated((nq - q).normalized(), PI * 0.5 * (i % 2))
			MeshLib.box_into(st, mid, Vector3(0.05, 0.015, 0.1), col.darkened(0.15), lb)
			q = nq
	else:
		# Two crushed wire fish traps.
		var col2 := Color(0.5, 0.45, 0.38)
		for k in 2:
			var c := p + b * Vector3(k * 1.3 - 0.6, 0, rng.randf_range(-0.4, 0.4))
			c.y = z.floor_height(c.x, c.z)
			var tb := Basis(Vector3.UP, yaw + rng.randf_range(-0.6, 0.6)).rotated(Vector3.FORWARD, rng.randf_range(-0.15, 0.15))
			for i in 6:
				var ang := PI * i / 5.0
				var r := Vector3(cos(ang) * 0.4, sin(ang) * 0.35 + 0.02, 0)
				MeshLib.tube_into(st, [c + tb * (r + Vector3(0, 0, -0.55)), c + tb * (r + Vector3(0, 0, 0.55))], [0.012, 0.012], 4, col2, col2)
			for zz in [-0.55, 0.0, 0.55]:
				var pts: Array = []
				var radii: Array = []
				for i in 7:
					var ang2 := PI * i / 6.0
					pts.append(c + tb * Vector3(cos(ang2) * 0.4, sin(ang2) * 0.35 + 0.02, zz))
					radii.append(0.014)
				MeshLib.tube_into(st, pts, radii, 4, col2, col2)
	_add(st, rust)


## Zone 2: a broken mast with its yard and a tangle of rigging.
func _mast_scene(p: Vector3, along: Vector3, side: float) -> void:
	var st := MeshLib.begin()
	var wood := Color(0.42, 0.33, 0.25)
	var yaw := rng.randf() * TAU
	var b := Basis(Vector3.UP, yaw)
	var span_len := rng.randf_range(7.0, 11.0)
	var a := p + Vector3(0, 0.25, 0)
	var e := p + b * Vector3(0, 0, span_len)
	e.y = z.floor_height(e.x, e.z) + 0.2
	a.y = maxf(a.y, z.floor_height(a.x, a.z) + 0.3)
	MeshLib.tube_into(st, [a, a.lerp(e, 0.5) + Vector3(0, 0.15, 0), e], [0.24, 0.21, 0.17], 10, wood, wood.darkened(0.2))
	# Splintered stump end.
	for i in 6:
		var ang := TAU * i / 6.0
		var sp := a + b * Vector3(cos(ang) * 0.18, sin(ang) * 0.18, -0.1)
		MeshLib.tube_into(st, [sp, sp + b * Vector3(cos(ang) * 0.05, sin(ang) * 0.05, -rng.randf_range(0.2, 0.6))], [0.06, 0.01], 4, wood.lightened(0.1), wood)
	# The yard across it, half buried.
	var yc := a.lerp(e, 0.6)
	var yb := Basis(Vector3.UP, yaw + PI * 0.5 + rng.randf_range(-0.3, 0.3))
	var y0 := yc + yb * Vector3(0, 0, -3.0)
	var y1 := yc + yb * Vector3(0, 0, 3.0)
	y0.y = z.floor_height(y0.x, y0.z) + 0.05
	y1.y = z.floor_height(y1.x, y1.z) + 0.1
	MeshLib.tube_into(st, [y0, yc + Vector3(0, 0.25, 0), y1], [0.1, 0.13, 0.1], 8, wood, wood)
	# Rigging: sagging lines to the floor.
	var rope := Color(0.5, 0.45, 0.35)
	for i in 5:
		var from := a.lerp(e, rng.randf_range(0.2, 0.9)) + Vector3(0, 0.2, 0)
		var to := from + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3))
		to.y = z.floor_height(to.x, to.z) + 0.03
		var midp := (from + to) * 0.5 + Vector3(0, 0.4, 0)
		MeshLib.tube_into(st, [from, midp, to], [0.025, 0.025, 0.025], 4, rope, rope)
	_add(st, SeaLife.textured_mat("wood_floor_deck", "", 0.8, 0.8, 0.8), 110.0, true)
	if rng.randf() < 0.5:
		var lamp := Assets.model("caged_hanging_light")
		lamp.position = z._floor(e + b * Vector3(1.2, 0, -0.8)) + Vector3(0, 0.15, 0)
		lamp.rotation = Vector3(PI * 0.5, rng.randf() * TAU, 0)
		z._decor.add_child(lamp)


## Zone 3: pit props (timber frames) along the passage, a length of track
## with its sleepers, sometimes a dead lamp on a frame.
func _mine_scene(p: Vector3, along: Vector3, side: float) -> void:
	var st := MeshLib.begin()
	var timber := CavernDepths.TIMBER
	var across := along.cross(Vector3.UP).normalized()
	var roof := z.roof_height(p.x, p.z)
	if rng.randf() < 0.6:
		# A frame: two legs against the walls and a cap beam under the roof.
		var c: Vector3 = p - across * side * 2.0
		var half := 2.4
		var legs: Array[Vector3] = []
		for s in [-1.0, 1.0]:
			var f: Vector3 = c + across * s * half
			f.y = z.floor_height(f.x, f.z)
			legs.append(f)
		var top := minf(roof - 0.4, maxf(legs[0].y, legs[1].y) + 3.6)
		if top < maxf(legs[0].y, legs[1].y) + 1.8:
			return
		for f in legs:
			MeshLib.tube_into(st, [f - Vector3(0, 0.2, 0), Vector3(f.x, top, f.z)], [0.15, 0.13], 6, timber, timber.darkened(0.2))
		MeshLib.tube_into(st, [Vector3(legs[0].x, top, legs[0].z) - across * 0.3, Vector3(legs[1].x, top, legs[1].z) + across * 0.3], [0.16, 0.16], 6, timber.darkened(0.1), timber)
		# Wedges and a lamp hook.
		MeshLib.box_into(st, (Vector3(legs[0].x, top, legs[0].z) + Vector3(legs[1].x, top, legs[1].z)) * 0.5 + Vector3(0, 0.22, 0),
				Vector3(0.5, 0.05, 0.15), timber.lightened(0.1), Basis.looking_at(across, Vector3.UP))
		if rng.randf() < 0.4:
			var lamp := Assets.model("caged_hanging_light")
			lamp.position = (Vector3(legs[0].x, top, legs[0].z) + Vector3(legs[1].x, top, legs[1].z)) * 0.5 - Vector3(0, 0.5, 0)
			z._decor.add_child(lamp)
	else:
		# Track: two rails on sleepers, running with the passage, one rail bent.
		var rail := Color(0.35, 0.28, 0.22)
		var span_len := rng.randf_range(5.0, 9.0)
		var a: Vector3 = p - along * span_len * 0.5
		var n := int(span_len / 0.7)
		for i in n + 1:
			var q := a + along * (i * 0.7)
			q.y = z.floor_height(q.x, q.z) + 0.05
			MeshLib.box_into(st, q, Vector3(0.7, 0.06, 0.12), timber.darkened(rng.randf_range(0.0, 0.35)), Basis.looking_at(along, Vector3.UP))
		for s in [-0.35, 0.35]:
			var pts: Array = []
			var radii: Array = []
			for i in 6:
				var q2: Vector3 = a + along * (span_len * i / 5.0) + across * s
				q2.y = z.floor_height(q2.x, q2.z) + 0.14
				if s > 0.0 and i == 5:
					q2 += Vector3(0, 0.5, 0) + across * 0.4
				pts.append(q2)
				radii.append(0.04)
			MeshLib.tube_into(st, pts, radii, 5, rail, rail)
	_add(st, CavernDepths.timber_mat(), 80.0, true)


## Zone 4: a field of tube worms round a seep, or the bones of a whale.
func _abyss_scene(p: Vector3, along: Vector3, side: float) -> void:
	if rng.randf() < 0.55:
		var st := MeshLib.begin()
		var fins := MeshLib.begin()
		for i in rng.randi_range(14, 26):
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf()) * 1.6
			var b0 := p + Vector3(cos(a) * r, 0, sin(a) * r)
			b0.y = z.floor_height(b0.x, b0.z) - 0.05
			var h := rng.randf_range(0.6, 1.8) * (1.2 - r * 0.3)
			var lean := Vector3(rng.randf_range(-0.15, 0.15), 0, rng.randf_range(-0.15, 0.15))
			var tip := b0 + Vector3(0, h, 0) + lean * h
			MeshLib.tube_into(st, [b0, b0.lerp(tip, 0.5) + lean * 0.1, tip], [0.05, 0.045, 0.04], 6, Color(0.9, 0.88, 0.82), Color(0.95, 0.93, 0.88))
			MeshLib.sphere_into(fins, tip + Vector3(0, 0.08, 0), Vector3(0.07, 0.12, 0.07), Color(0.95, 0.15, 0.12), 6, 3)
		_add(st, BuildKit.smooth(Color(1, 1, 1)), 70.0)
		_add(fins, BuildKit.mat(Color(1.0, 0.25, 0.2), 0.6), 70.0)
		var ol := OmniLight3D.new()
		ol.position = p + Vector3(0, 1.5, 0)
		ol.light_color = Color(0.9, 0.5, 0.35)
		ol.light_energy = 0.5
		ol.omni_range = 5.0
		z._decor.add_child(ol)
	else:
		# Whale fall: spine, ribs arching up, a skull at one end.
		var st2 := MeshLib.begin()
		var bone := Color(0.86, 0.84, 0.76)
		var yaw := rng.randf() * TAU
		var b := Basis(Vector3.UP, yaw)
		var span_len := rng.randf_range(9.0, 13.0)
		var prev := Vector3.ZERO
		for i in 16:
			var t := float(i) / 15.0
			var q := p + b * Vector3(0, 0, (t - 0.5) * span_len)
			q.y = z.floor_height(q.x, q.z) + 0.18
			MeshLib.sphere_into(st2, q, Vector3(0.2, 0.16, 0.14) * (1.2 - absf(t - 0.4)), bone, 6, 3)
			if i > 0:
				MeshLib.tube_into(st2, [prev, q], [0.07, 0.07], 5, bone, bone)
			if t > 0.15 and t < 0.65 and i % 2 == 0:
				for s in [-1.0, 1.0]:
					var arc: Array = []
					var radii: Array = []
					var span := 1.6 * (1.0 - absf(t - 0.4) * 1.5)
					for k in 6:
						var u := float(k) / 5.0
						arc.append(q + b * Vector3(s * span * sin(u * PI * 0.55), span * 1.1 * sin(u * PI) * 0.8, 0) + Vector3(0, -u * u * 0.3, 0))
						radii.append(0.06 * (1.0 - u * 0.5))
					MeshLib.tube_into(st2, arc, radii, 5, bone, bone.darkened(0.1))
			prev = q
		var head := p + b * Vector3(0, 0.3, span_len * 0.5 + 1.2)
		head.y = z.floor_height(head.x, head.z) + 0.35
		MeshLib.sphere_into(st2, head, Vector3(0.9, 0.4, 1.4), bone, 10, 5)
		for s in [-1.0, 1.0]:
			MeshLib.tube_into(st2, [head + b * Vector3(s * 0.5, -0.2, 0.6), head + b * Vector3(s * 0.6, -0.25, 2.6), head + b * Vector3(s * 0.4, -0.3, 3.8)],
					[0.12, 0.1, 0.06], 6, bone, bone)
		_add(st2, BuildKit.smooth(Color(1, 1, 1)), 110.0, true)


## Zone 5: a fallen column in drums, or a standing stone with glowing glyphs.
func _city_scene(p: Vector3, along: Vector3, side: float) -> void:
	var stone := SeaLife.textured_mat("large_sandstone_blocks", "", 1.4, 0.85, 0.8)
	var st := MeshLib.begin()
	var col := Color(0.86, 0.84, 0.76)
	var yaw := rng.randf() * TAU
	var b := Basis(Vector3.UP, yaw)
	if rng.randf() < 0.6:
		var r := rng.randf_range(0.45, 0.7)
		var q := p
		for i in rng.randi_range(3, 5):
			var dl := r * rng.randf_range(1.6, 2.2)
			var d := b * Vector3(rng.randf_range(-0.2, 0.2), 0, 1).normalized()
			var c0 := q + Vector3(0, r * 0.9, 0)
			var c1 := c0 + d * dl
			c0.y = z.floor_height(c0.x, c0.z) + r * 0.9
			c1.y = z.floor_height(c1.x, c1.z) + r * 0.9
			MeshLib.tube_into(st, [c0, c1], [r, r], 14, col.darkened(rng.randf_range(0.0, 0.12)), col)
			q = c1 + d * 0.25 + b * Vector3(rng.randf_range(-0.3, 0.3), 0, 0)
		# The capital, tipped beside the drums.
		var cap := z._floor(q + b * Vector3(0.6, 0, 0.6)) + Vector3(0, r * 0.5, 0)
		MeshLib.box_into(st, cap, Vector3(r * 1.5, r * 0.5, r * 1.5), col.lightened(0.05), Basis(Vector3.UP, yaw + 0.4).rotated(Vector3.RIGHT, 0.25))
		_add(st, stone, 110.0, true)
	else:
		var h := rng.randf_range(2.2, 3.2)
		var c := p + Vector3(0, h * 0.5 - 0.2, 0)
		var tb := b.rotated(b.x, rng.randf_range(-0.12, 0.12))
		MeshLib.box_into(st, c, Vector3(0.6, h * 0.5, 0.25), col.darkened(0.1), tb)
		MeshLib.box_into(st, c + tb * Vector3(0, h * 0.5 + 0.08, 0), Vector3(0.7, 0.1, 0.3), col, tb)
		_add(st, stone, 110.0, true)
		var gl := MeshLib.begin()
		var glow := Color(0.35, 1.0, 0.8)
		for gi in 5:
			var gy := h * 0.35 - gi * 0.38
			var gx := rng.randf_range(-0.25, 0.25)
			for face in [-1.0, 1.0]:
				var gc := c + tb * Vector3(gx, gy, 0.26 * face)
				MeshLib.box_into(gl, gc, Vector3(rng.randf_range(0.08, 0.2), 0.03, 0.01), glow, tb)
				MeshLib.box_into(gl, gc + tb * Vector3(0, 0.08, 0), Vector3(0.03, rng.randf_range(0.04, 0.1), 0.01), glow, tb)
		_add(gl, BuildKit.mat(glow, 3.0), 90.0)
		var ol := OmniLight3D.new()
		ol.position = c + Vector3(0, 0.5, 0)
		ol.light_color = glow
		ol.light_energy = 0.5
		ol.omni_range = 5.0
		z._decor.add_child(ol)
