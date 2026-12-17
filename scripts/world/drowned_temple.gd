class_name DrownedTemple
extends WorldBuilder
## Stage 5 after the Lake of the Dead: "The Drowned Temple". A temple cut
## into the rock under the lake, closed in like the mine (the roof follows
## the floor), its halls and corridors lined with columns and statues and
## set with old, still-working traps, all running on the shared clock:
## swinging blades, crushing blocks, dart walls, scalding grates, turning
## bars and glyph plates. A course of obstacles to the Core's sanctum.
##
##   The Porch          the start, before the great gate
##   Gallery of Blades  the narrow route (kelp): pendulums
##   The Great Stair    the wide route (terraces): crushers, grates, statues
##   Hall of Turning    the central basin: turning bars round the hall
##   The Reliquary      the ruins basin: an altar behind dart walls
##   Glyph Court        a dead end of glyph plates (garden)
##   Hall of Pillars    a dead end of moving pillars (hollow)
##   The Sanctum        through the tunnels: the Core

func look() -> void:
	z.use_day_cycle = false
	z.tint_depth = 330.0
	z.strain_free_depth = 160.0
	z.light_offset = 292.0
	z.ambient_light = 0.85
	z.ambient_tint = Color(0.7, 0.6, 0.4, 1.0)
	z.water_shallow = Color(0.14, 0.2, 0.18)
	z.water_deep = Color(0.04, 0.06, 0.055)
	z.fog_scale = 0.5
	z.jelly_mult = 0.15
	z.urchin_mult = 0.1
	z.moray_mult = 0.5


func roof(rf: RockRoof) -> void:
	rf.area = Rect2(ZoneLayout.X_MIN - Zone.BAND, ZoneLayout.Z_MIN - Zone.BAND,
			ZoneLayout.X_MAX - ZoneLayout.X_MIN + Zone.BAND * 2.0, ZoneLayout.Z_MAX - ZoneLayout.Z_MIN + Zone.BAND * 2.0)
	rf.follow = true
	rf.relief = 0.8
	rf.tip_chance = 0.0
	rf.color = Color(0.5, 0.48, 0.42)
	for pk in z.pockets:
		rf.lifts.append(Vector4(pk.global_position.x, pk.global_position.z,
				maxf(pk.half_size.x, pk.half_size.z) + 4.0, pk.global_position.y + pk.height + 2.5))


func tint(p: Vector3) -> Color:
	var stone := Color(0.43, 0.41, 0.36).lerp(Color(0.52, 0.49, 0.42), smoothstep(-0.5, 0.5, z._noise.get_noise_2d(p.x * 0.05, p.z * 0.05)))
	# Courses of masonry on the walls: a darker band every 1.2 m.
	var course := absf(fposmod(p.y, 1.2) - 0.6) / 0.6
	stone = stone.darkened(smoothstep(0.85, 1.0, course) * 0.18)
	var moss := smoothstep(0.55, 0.85, z._noise.get_noise_2d(p.x * 0.2 + 50.0, p.z * 0.2))
	return stone.lerp(Color(0.35, 0.45, 0.35), moss * 0.35)


func temperature(depth: float) -> float:
	return lerpf(9.0, 8.0, clampf((depth - 260.0) / 60.0, 0.0, 1.0))


func jelly_hue(r: RandomNumberGenerator) -> float:
	return r.randf_range(0.1, 0.15)


func loot() -> Array:
	# The traps hurt: medkits; the temple's treasures: relics and coins.
	return [[["oxygen", 34], ["battery", 16], ["warmth", 8], ["flare", 8], ["medkit", 26], ["pearl", 8]],
			[["oxygen", 22], ["battery", 10], ["warmth", 6], ["flare", 6], ["medkit", 22], ["coin", 22], ["relic", 12]], 0.6]


func wall_glow() -> Array:
	return [Color(0.4, 1.0, 0.85), Color(1.0, 0.8, 0.4)]


func scene_count() -> int:
	return 12


## The ceiling over a spot (before the roof exists): RockRoof.follow
## without its noise.
func ceil_at(x: float, zz: float) -> float:
	return -z.layout.carved_depth(x, zz) + z.layout.headroom(x, zz)


## Points along a path every `step` metres: [floor point, direction, half width].
func along(id: String, step: float, t0: float = 0.0, t1: float = 1.0) -> Array:
	var out: Array = []
	var pts: Array = z.layout.path(id).pts
	var total := 0.0
	for i in pts.size() - 1:
		total += Vector2(pts[i].x, pts[i].y).distance_to(Vector2(pts[i + 1].x, pts[i + 1].y))
	var s := total * t0 + step * 0.5
	while s < total * t1:
		var acc := 0.0
		for i in pts.size() - 1:
			var a: Vector4 = pts[i]
			var b: Vector4 = pts[i + 1]
			var seg := Vector2(a.x, a.y).distance_to(Vector2(b.x, b.y))
			if acc + seg >= s:
				var k := (s - acc) / seg
				var q := Vector3(lerpf(a.x, b.x, k), 0, lerpf(a.y, b.y, k))
				var dir := Vector3(b.x - a.x, 0, b.y - a.y).normalized()
				out.append([z._floor(q), dir, lerpf(a.w, b.w, k)])
				break
			acc += seg
		s += step
	return out


# ---------------------------------------------------------------- set pieces

func build_set_pieces() -> void:
	var fl := arrival_platform(Color(1.0, 0.85, 0.6), Color(0.45, 0.42, 0.36))
	z._build_air_pocket()
	var pk: AirPocket = z.pockets[z.pockets.size() - 1]
	z.blocked.append(Vector3(pk.position.x, pk.position.z, 10.0))
	_gate("terraces", 0.06)
	_gate("kelp", 0.08)
	_reliquary()
	_glyph_court()
	_pillar_hall()
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		_brazier(z._floor(fl + Vector3(cos(a), 0, sin(a)) * 11.0))


## A great gate over a route: two columns and a lintel.
func _gate(id: String, t: float) -> void:
	var pts: Array = along(id, 4.0, t, t + 0.05)
	if pts.is_empty():
		return
	var p: Vector3 = pts[0][0]
	var dir: Vector3 = pts[0][1]
	var w: float = pts[0][2]
	var side := dir.cross(Vector3.UP).normalized()
	var top := minf(ceil_at(p.x, p.z) - 1.5, p.y + 11.0)
	var root := Node3D.new()
	root.name = "Gate_" + id
	root.position = p
	z.add_child(root)
	for s: float in [-1.0, 1.0]:
		var q := z._floor(p + side * s * maxf(2.0, w - 1.0))
		if top - q.y < 3.0:
			continue
		column(root, q - p, top - q.y, 1.0)
	BuildKit.box(root, Vector3(0, top + 0.6 - p.y, 0), Vector3(1.6, 1.2, w * 2.0 + 3.4), Color(0.43, 0.40, 0.35),
			Vector3(0, atan2(side.x, side.z), 0), false)
	Logbook.tag(root, "temple_gate")
	_brazier(z._floor(p + side * (w - 1.2) + dir * 2.0))
	_brazier(z._floor(p - side * (w - 1.2) + dir * 2.0))
	z.blocked.append(Vector3(p.x, p.z, 4.0))


## The Reliquary (ruins basin): an altar with a relic box, glyph plates
## round it, a dart wall across the way in.
func _reliquary() -> void:
	var b: Dictionary = z.layout.basin("ruins")
	var c: Vector2 = b.c
	var ctr := z._floor(Vector3(c.x, 0, c.y))
	var altar := BuildKit.box(z, ctr + Vector3(0, 0.6, 0), Vector3(3.0, 1.2, 1.8), Color(0.48, 0.45, 0.37))
	altar.rotation.y = rng.randf() * TAU
	BuildKit.box(altar, Vector3(0, 0.7, 0), Vector3(3.3, 0.2, 2.1), Color(0.5, 0.46, 0.38), Vector3.ZERO, false)
	z.add_crate(ctr + Vector3(0, 1.2, 0), LootCrate.STRONG, ["relic", "relic", "medkit"])
	for k in 3:
		var a := TAU * k / 3.0 + 0.5
		var g := GlyphTrap.new()
		g.offset = k * 2.0
		g.position = z._floor(ctr + Vector3(cos(a), 0, sin(a)) * 6.5) - Vector3(0, 0.05, 0)
		z.add_child(g)
	for k in 4:
		var a2 := TAU * k / 4.0
		statue(z._floor(ctr + Vector3(cos(a2), 0, sin(a2)) * (float(b.r) * 0.75)), atan2(-cos(a2), -sin(a2)))
	z._cell_candidates.append(z._floor(ctr + Vector3(2.5, 0, 2.5)) + Vector3(0, 0.9, 0))
	_brazier(z._floor(ctr + Vector3(-3.5, 0, 0)))
	_brazier(z._floor(ctr + Vector3(3.5, 0, 0)))
	z.blocked.append(Vector3(c.x, c.y, 9.0))
	var ways: Array = along("ruins_path", 6.0, 0.45, 0.6)
	if not ways.is_empty():
		_dart_wall(ways[0][0], ways[0][1], ways[0][2], 4.0)


## Glyph Court (garden basin): a grid of glyph plates firing in waves.
func _glyph_court() -> void:
	var b: Dictionary = z.layout.basin("coral_garden")
	var c: Vector2 = b.c
	var n := 0
	for ix in range(-2, 3):
		for iz in range(-2, 3):
			if (ix + iz) % 2 != 0:
				continue
			var q := z._floor(Vector3(c.x + ix * 5.5, 0, c.y + iz * 5.5))
			if Vector2(q.x - c.x, q.z - c.y).length() > float(b.r) * 0.8:
				continue
			var g := GlyphTrap.new()
			g.offset = (ix + 2) * 0.8 + (iz + 2) * 0.4
			g.position = q - Vector3(0, 0.05, 0)
			z.add_child(g)
			n += 1
	var ctr := z._floor(Vector3(c.x, 0, c.y))
	z.add_crate(ctr + Vector3(2.75, -0.06, 2.75), LootCrate.RUST, ["coin", "medkit", "pearl"])
	z._cell_candidates.append(z._floor(ctr + Vector3(-2.75, 0, -2.75)) + Vector3(0, 0.9, 0))
	z.blocked.append(Vector3(c.x, c.y, float(b.r)))


## Hall of Pillars (hollow basin): a block of pillars sinking and rising in
## a wave, a crate in the middle.
func _pillar_hall() -> void:
	var b: Dictionary = z.layout.basin("kelp_hollow")
	var c: Vector2 = b.c
	var ctr := z._floor(Vector3(c.x, 0, c.y))
	for ix in range(-2, 3):
		for iz in range(-2, 3):
			if ix == 0 and iz == 0:
				continue
			var q := z._floor(Vector3(c.x + ix * 3.6, 0, c.y + iz * 3.6))
			if Vector2(q.x - c.x, q.z - c.y).length() > float(b.r) * 0.75:
				continue
			var room := ceil_at(q.x, q.z) - q.y
			var sp := ShiftingPillar.new()
			sp.height = clampf(room - 2.5, 3.0, 7.0)
			sp.width = 1.8
			sp.period = 12.0
			sp.offset = (ix + iz + 4) * 1.4
			sp.position = q - Vector3(0, 0.3, 0)
			z.add_child(sp)
	z.add_crate(ctr + Vector3(0, -0.06, 0), LootCrate.STRONG, ["relic", "coin", "battery"])
	z.blocked.append(Vector3(c.x, c.y, float(b.r)))


# ---------------------------------------------------------------- pieces

## A carved column with a base and capital, collider as a box.
func column(parent: Node, p: Vector3, h: float, r: float) -> void:
	if h < 1.5:
		return
	var st := MeshLib.begin()
	var stone := Color(0.48, 0.45, 0.39)
	# A turned column: a moulded round base, a tapering shaft with
	# flutes, a flared capital under a soft-edged abacus.
	var dk := stone.darkened(0.15)
	MeshLib.tube_into(st, [Vector3(0, 0.0, 0), Vector3(0, 0.18, 0), Vector3(0, 0.34, 0), Vector3(0, 0.5, 0), Vector3(0, 0.62, 0)],
			[r + 0.32, r + 0.34, r + 0.2, r + 0.12, r], 16, dk, stone)
	MeshLib.tube_into(st, [Vector3(0, 0.6, 0), Vector3(0, h * 0.5, 0), Vector3(0, h - 0.75, 0)], [r, r * 0.97, r * 0.88], 16, stone)
	for k in 10:
		var a := TAU * k / 10.0
		MeshLib.tube_into(st, [Vector3(cos(a) * r * 0.93, 0.75, sin(a) * r * 0.93), Vector3(cos(a) * r * 0.84, h - 0.85, sin(a) * r * 0.84)],
				[0.05, 0.045], 5, stone.darkened(0.12))
	MeshLib.tube_into(st, [Vector3(0, h - 0.8, 0), Vector3(0, h - 0.6, 0), Vector3(0, h - 0.45, 0)], [r * 0.88, r + 0.1, r + 0.28], 16, stone, dk)
	MeshLib.rounded_box_into(st, Vector3(0, h - 0.25, 0), Vector3(r + 0.36, 0.22, r + 0.36), 0.1, stone.darkened(0.1))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	mi.material_override = LostCity.stone_mat()
	mi.position = p - Vector3(0, 0.4, 0)
	mi.visibility_range_end = 160.0
	parent.add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = r + 0.1
	cyl.height = h
	cs.shape = cyl
	cs.position = Vector3(0, h * 0.5, 0)
	body.add_child(cs)
	body.position = p - Vector3(0, 0.4, 0)
	parent.add_child(body)


## A stone guardian on a plinth, facing `yaw`.
func statue(p: Vector3, yaw: float) -> void:
	var root := Node3D.new()
	root.position = p - Vector3(0, 0.3, 0)
	root.rotation.y = yaw
	z.add_child(root)
	var st := MeshLib.begin()
	var stone := Color(0.45, 0.43, 0.37).lerp(Color(0.45, 0.55, 0.45), rng.randf() * 0.4)
	MeshLib.box_into(st, Vector3(0, 0.6, 0), Vector3(0.9, 0.6, 0.9), stone.darkened(0.2))
	MeshLib.tube_into(st, [Vector3(0, 1.2, 0), Vector3(0, 2.6, 0), Vector3(0, 3.6, 0)], [0.55, 0.6, 0.45], 9, stone)
	MeshLib.sphere_into(st, Vector3(0, 4.05, 0), Vector3(0.34, 0.4, 0.36), stone, 9, 6)
	# A mask-like face and a crest.
	MeshLib.box_into(st, Vector3(0, 4.05, 0.33), Vector3(0.22, 0.26, 0.04), stone.lightened(0.1))
	MeshLib.box_into(st, Vector3(0, 4.5, 0), Vector3(0.05, 0.18, 0.3), stone.darkened(0.1))
	# Arms crossed on the chest, holding a staff.
	for s: float in [-1.0, 1.0]:
		MeshLib.tube_into(st, [Vector3(s * 0.6, 3.4, 0), Vector3(s * 0.65, 2.8, 0.2), Vector3(-s * 0.1, 2.9, 0.5)], [0.16, 0.14, 0.12], 6, stone)
	MeshLib.tube_into(st, [Vector3(0.1, 1.2, 0.55), Vector3(0.1, 4.6, 0.55)], [0.06, 0.05], 5, Color(0.45, 0.38, 0.25))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, false)
	mi.material_override = LostCity.stone_mat()
	mi.visibility_range_end = 140.0
	root.add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 4.4, 1.8)
	cs.shape = box
	cs.position = Vector3(0, 2.2, 0)
	body.add_child(cs)
	root.add_child(body)
	z.blocked.append(Vector3(p.x, p.z, 1.8))


## A bowl on a stand with a cold green-gold flame (an orb of light).
func _brazier(p: Vector3) -> void:
	var st := MeshLib.begin()
	var bronze := Color(0.5, 0.4, 0.22)
	MeshLib.tube_into(st, [Vector3(0, 0, 0), Vector3(0, 1.1, 0)], [0.12, 0.09], 6, bronze.darkened(0.3))
	MeshLib.tube_into(st, [Vector3(0, 1.05, 0), Vector3(0, 1.35, 0)], [0.2, 0.45], 10, bronze)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, false)
	mi.material_override = Wrecks.material()
	mi.position = p
	mi.visibility_range_end = 100.0
	z._decor.add_child(mi)
	BuildKit.mesh(z._decor, BuildKit.low_poly_sphere(0.3), p + Vector3(0, 1.5, 0), BuildKit.mat(Color(0.6, 1.0, 0.75), 3.0))
	var l := FlickerLight.new()
	l.light_color = Color(0.7, 1.0, 0.75)
	l.light_energy = 1.1
	l.omni_range = 9.0
	l.shadow_enabled = false
	l.position = p + Vector3(0, 1.8, 0)
	z.add_child(l)


## Fallen masonry: a few squared blocks lying askew round p (decoration,
## in world space).
func rubble(st: SurfaceTool, p: Vector3, n: int) -> void:
	for k in n:
		var q := Vector3(rng.randf_range(-2.0, 2.0), 0, rng.randf_range(-2.0, 2.0))
		q.y = z.floor_height(p.x + q.x, p.z + q.z) - p.y + 0.15
		var s := Vector3(rng.randf_range(0.3, 0.7), rng.randf_range(0.2, 0.4), rng.randf_range(0.3, 0.6))
		MeshLib.box_into(st, p + q, s, Color(0.45, 0.42, 0.36).darkened(rng.randf() * 0.2),
				Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))))


# ---------------------------------------------------------------- decor

func scatter_decor() -> void:
	# Columns lining both routes, every ~22 m, with the odd one fallen.
	for id in ["kelp", "terraces", "to_sink"]:
		for e in along(id, 22.0, 0.15, 0.95):
			var p: Vector3 = e[0]
			var dir: Vector3 = e[1]
			var w: float = e[2]
			var side := dir.cross(Vector3.UP).normalized()
			for s: float in [-1.0, 1.0]:
				var q := z._floor(p + side * s * (w + 0.4))
				if z.is_blocked(q.x, q.z):
					continue
				var room := ceil_at(q.x, q.z) - q.y
				if room < 4.0:
					continue
				column(z._decor, q, minf(room + 1.0, 14.0), 0.7)
				z.blocked.append(Vector3(q.x, q.z, 1.6))
	# Statues along the Great Stair.
	for e2 in along("terraces", 34.0, 0.2, 0.9):
		var p2: Vector3 = e2[0]
		var side2: Vector3 = (e2[1] as Vector3).cross(Vector3.UP).normalized()
		var s2 := 1.0 if rng.randf() < 0.5 else -1.0
		var q2 := z._floor(p2 + side2 * s2 * (float(e2[2]) - 1.2))
		if not z.is_blocked(q2.x, q2.z):
			statue(q2, atan2(-side2.x * s2, -side2.z * s2))
	var st := MeshLib.begin()
	for i in int(80 * Zone.DENSITY):
		var r: Vector3 = z._random_floor_point(0.0, 1.0, 0.95)
		if z.is_blocked(r.x, r.z):
			continue
		rubble(st, r, rng.randi_range(2, 5))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, false)
	mi.material_override = LostCity.stone_mat()
	mi.visibility_range_end = 70.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	z._decor.add_child(mi)
	for i in int(50 * Zone.DENSITY):
		z._glow_plant(z._random_floor_point(0.0, 1.0, 0.95))
	schools(["cave"], 0.7)


# ---------------------------------------------------------------- hazards

func _dart_wall(p: Vector3, dir: Vector3, w: float, period: float, lever: TrapLever = null) -> DartWall:
	var dw := DartWall.new()
	dw.width = w * 2.0 + 0.6
	dw.period = period
	dw.offset = rng.randf() * period
	dw.salt = rng.randi() % 97
	dw.lever = lever
	dw.position = p
	dw.rotation.y = atan2(-dir.x, -dir.z)
	var hz := z.get_node_or_null("Hazards")
	(hz if hz else z).add_child(dw)
	z.blocked.append(Vector3(p.x, p.z, 3.0))
	return dw


## A warden's lever by the wall of a passage, `back` metres before `p`
## (against the way in), facing into the passage.
func _lever(hz: Node3D, p: Vector3, dir: Vector3, w: float, back: float) -> TrapLever:
	var side := dir.cross(Vector3.UP).normalized()
	var s := 1.0 if rng.randf() < 0.5 else -1.0
	var q := p - dir * back + side * s * maxf(1.0, w - 1.4)
	q = z._floor(q)
	var lv := TrapLever.new()
	lv.position = q + Vector3(0, 1.2, 0)
	lv.rotation.y = atan2(-side.x * s, -side.z * s)
	hz.add_child(lv)
	return lv


func hazards(hz: Node3D) -> void:
	# Gallery of Blades: pendulums across the narrow route, in runs of three
	# with a warden's lever before each run; deeper in they swing faster.
	var blades: Array = along("kelp", 19.0, 0.12, 0.95)
	var lv: TrapLever = null
	var run := 0
	for i in blades.size():
		var e: Array = blades[i]
		var p: Vector3 = e[0]
		if z.is_blocked(p.x, p.z):
			continue
		var room := ceil_at(p.x, p.z) - p.y
		if room < 6.0:
			continue
		var heat := float(i) / maxf(1.0, blades.size() - 1.0)
		if run % 3 == 0:
			lv = _lever(hz, p, e[1], e[2], 6.0)
		run += 1
		var pv := PendulumBlade.new()
		pv.length = room - 3.6
		pv.amp = rng.randf_range(0.8, 1.0) + 0.15 * heat
		pv.brisk = 1.0 + 0.3 * heat
		pv.phase = rng.randf() * TAU
		pv.lever = lv
		pv.position = p + Vector3(0, room - 2.0, 0)
		pv.rotation.y = atan2(-(e[1] as Vector3).x, -(e[1] as Vector3).z)
		hz.add_child(pv)
		z.blocked.append(Vector3(p.x, p.z, 3.0))
	# The Great Stair: crushers and scalding grates, alternating; the
	# crushers fall more often further down, each pair with a lever.
	var steps: Array = along("terraces", 16.0, 0.1, 0.95)
	var k := 0
	var crushers := 0
	var clv: TrapLever = null
	for j in steps.size():
		var e2: Array = steps[j]
		var p2: Vector3 = e2[0]
		var side: Vector3 = (e2[1] as Vector3).cross(Vector3.UP).normalized()
		var off := side * rng.randf_range(-0.4, 0.4) * float(e2[2])
		var q := z._floor(p2 + off)
		k += 1
		if z.is_blocked(q.x, q.z):
			continue
		var heat2 := float(j) / maxf(1.0, steps.size() - 1.0)
		if k % 2 == 0:
			var room2 := ceil_at(q.x, q.z) - q.y
			if room2 < 6.5:
				continue
			if crushers % 2 == 0:
				clv = _lever(hz, p2, e2[1], e2[2], 7.0)
			crushers += 1
			var cb := CrusherBlock.new()
			cb.size = rng.randf_range(2.6, 3.6)
			cb.top = minf(room2 - 2.9, 9.0)
			cb.period = rng.randf_range(7.5, 9.0) - 2.0 * heat2
			cb.offset = rng.randf() * 9.0
			cb.lever = clv
			cb.position = q
			cb.rotation.y = atan2(-(e2[1] as Vector3).x, -(e2[1] as Vector3).z)
			hz.add_child(cb)
		else:
			var g := Geyser.new()
			g.grate = true
			g.period = rng.randf_range(7.0, 11.0) - 2.0 * heat2
			g.phase = rng.randf() * 10.0
			g.position = q + Vector3(0, 0.05, 0)
			hz.add_child(g)
		z.blocked.append(Vector3(q.x, q.z, 3.0))
	# Hall of Turning (central basin): two turning bars, off the middle,
	# and one lever between them that stops both.
	var wb: Dictionary = z.layout.basin("wreck_basin")
	var wc: Vector2 = wb.c
	var slv := TrapLever.new()
	var sp := z._floor(Vector3(wc.x, 0, wc.y + float(wb.r) * 0.55))
	slv.position = sp + Vector3(0, 1.2, 0)
	slv.rotation.y = PI
	hz.add_child(slv)
	for s3: float in [-1.0, 1.0]:
		var q3 := z._floor(Vector3(wc.x + s3 * float(wb.r) * 0.42, 0, wc.y + rng.randf_range(-6.0, 6.0)))
		var sb := SpinBar.new()
		sb.length = minf(8.0, float(wb.r) * 0.35)
		sb.speed = rng.randf_range(0.55, 0.8)
		sb.offset = rng.randf() * 10.0
		sb.lever = slv
		sb.position = q3
		hz.add_child(sb)
		z.blocked.append(Vector3(q3.x, q3.z, sb.length + 1.0))
	# Dart walls across the approach and the side ways, each with a lever.
	for id in ["to_sink", "garden_path", "hollow_path"]:
		var ways: Array = along(id, 8.0, 0.35, 0.65)
		if ways.is_empty():
			continue
		var w0: Array = ways[ways.size() / 2]
		if not z.is_blocked((w0[0] as Vector3).x, (w0[0] as Vector3).z):
			var dlv := _lever(hz, w0[0], w0[1], w0[2], 8.0)
			_dart_wall(w0[0], w0[1], w0[2], rng.randf_range(4.0, 5.5), dlv)


# ---------------------------------------------------------------- route scenes

func detail_scene(p: Vector3, along_dir: Vector3, side: float) -> void:
	var r := rng.randf()
	if r < 0.4:
		var local := MeshLib.begin()
		for k in rng.randi_range(4, 8):
			var q := Vector3(rng.randf_range(-2.5, 2.5), 0, rng.randf_range(-2.5, 2.5))
			q.y = z.floor_height(p.x + q.x, p.z + q.z) - p.y + 0.2
			MeshLib.box_into(local, q, Vector3(rng.randf_range(0.3, 0.8), rng.randf_range(0.2, 0.5), rng.randf_range(0.3, 0.7)),
					Color(0.45, 0.42, 0.36).darkened(rng.randf() * 0.2), Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3))))
		var mi := MeshInstance3D.new()
		mi.mesh = MeshLib.finish(local, false)
		mi.material_override = LostCity.stone_mat()
		mi.position = p
		mi.visibility_range_end = 80.0
		z._decor.add_child(mi)
	elif r < 0.7:
		statue(z._floor(p + along_dir.cross(Vector3.UP) * side * 1.5), atan2(along_dir.x, along_dir.z))
	else:
		var room := ceil_at(p.x, p.z) - p.y
		if room > 5.0:
			column(z._decor, p, minf(room + 1.0, 12.0), 0.6)
		_brazier(z._floor(p + along_dir * 2.5))
