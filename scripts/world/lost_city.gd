class_name LostCity
extends RefCounted
## Zone 5 – "The Lost City" (GDD section 4), map "Drowned Plaza": a city of
## pale stone under a dome of rock, its streets still lit by glyph lamps.
##   Gate (arrival) – the old city gate behind the landing spot.
##   Aqueduct (narrow route) – broken arches along the passage.
##   Grand Avenue (wide route) – colonnades, glyph lamps and sentinel
##     statues whose eyes sweep the street (Sentinel).
##   Hall of Pillars (dead end) – pillars that sink and rise in a wave
##     (ShiftingPillar).
##   Glyph Garden (dead end) – floor plates that burst in waves (GlyphTrap).
##   Drowned Plaza (centre) – paving, a colonnade, an obelisk and the head
##     of a fallen colossus; the old diving bell.
##   Sunken Temple (side) – a stepped pyramid with a shrine on top.
##   Core Vault (end) – the Core under the silt; powering the vault door
##     wakes it (Zone.veil in its final form) and ends the dive.

var z: Zone
var rng: RandomNumberGenerator
var _cols: SurfaceTool
var _glyphs: SurfaceTool
var _body: StaticBody3D
## Decoration only (growths, rubble): its own stream, so the layout and the
## loot stay what the dive seed makes them.
var _deco: RandomNumberGenerator
var _reef: ShaderMaterial

const GLYPH := Color(0.45, 1.0, 0.9)


func _init(zone: Zone) -> void:
	z = zone
	rng = zone._rng
	_deco = RandomNumberGenerator.new()
	_deco.seed = zone.seed_value * 977 + 5


static func stone_mat() -> ShaderMaterial:
	return SeaLife.textured_mat("seaworn_sandstone_brick", "", 2.4, 0.85, 0.85)


static func paving_mat() -> ShaderMaterial:
	return SeaLife.textured_mat("large_sandstone_blocks", "", 3.5, 0.9, 0.85)


static func glow_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = GLYPH
	return m


func build_set_pieces() -> void:
	_cols = MeshLib.begin()
	_glyphs = MeshLib.begin()
	_body = StaticBody3D.new()
	_body.name = "CityStone"
	z.add_child(_body)
	_gate()
	_aqueduct()
	_avenue()
	z._build_air_pocket()
	var pk: AirPocket = z.pockets[z.pockets.size() - 1]
	z.blocked.append(Vector3(pk.position.x, pk.position.z, 10.0))
	_plaza()
	_temple()
	_hall_of_pillars()
	_glyph_garden()
	_core()
	_add_mesh(_cols, stone_mat(), 180.0, true)
	_add_mesh(_glyphs, glow_mat(), 140.0, false)


func _add_mesh(st: SurfaceTool, mat: Material, range_end: float = 0.0, smooth: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, smooth)
	mi.material_override = mat
	if range_end > 0.0:
		mi.visibility_range_end = range_end
	z._decor.add_child(mi)
	return mi


# ---------------------------------------------------------------- kit

func _box_col(c: Vector3, half: Vector3, yaw: float = 0.0) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = half * 2.0
	cs.shape = b
	cs.position = c
	cs.rotation.y = yaw
	_body.add_child(cs)


func _capsule_col(a: Vector3, b: Vector3, r: float) -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = r
	cap.height = a.distance_to(b) + r * 2.0
	cs.shape = cap
	cs.position = (a + b) * 0.5
	var up := (b - a).normalized()
	if absf(up.dot(Vector3.UP)) < 0.999:
		var side := up.cross(Vector3.UP).normalized()
		cs.basis = Basis(side, up, side.cross(up)).orthonormalized()
	_body.add_child(cs)


## A stone block with its own collider (yaw about its centre): rounded,
## weathered edges, its shade varied, with growths on top and fallen chips
## round its foot, so no block reads as a clean cube.
func _block(c: Vector3, half: Vector3, col: Color, yaw: float = 0.0, solid: bool = true) -> void:
	var r := clampf(minf(half.x, minf(half.y, half.z)) * 0.38, 0.08, 0.9)
	MeshLib.rounded_box_into(_cols, c, half, r, col * _deco.randf_range(0.86, 1.04), Basis(Vector3.UP, yaw))
	if solid:
		_box_col(c, half, yaw)
	_crust(c, half, yaw)


## Sponges and corals on a block's top, chips of stone at its foot.
func _crust(c: Vector3, half: Vector3, yaw: float) -> void:
	if _reef == null:
		_reef = SeaLife.reef_mat(0.4)
	var bs := Basis(Vector3.UP, yaw)
	var area := half.x * half.z
	var n := mini(int(area / 2.5) + (1 if _deco.randf() < 0.6 else 0), 7)
	for i in n:
		var lp := Vector3(_deco.randf_range(-0.8, 0.8) * half.x, half.y, _deco.randf_range(-0.8, 0.8) * half.z)
		_growth(c + bs * lp, minf(1.0, 0.45 + area * 0.05))
	var foot := c.y - half.y
	var fl := z.floor_height(c.x, c.z)
	if absf(foot - fl) > 2.0 and foot > fl:
		return  # floating (a lintel or a span): nothing to lie under it
	for i in _deco.randi_range(2, 4):
		var a := _deco.randf() * TAU
		var edge := Vector3(cos(a) * (half.x + 0.5), 0, sin(a) * (half.z + 0.5))
		var q := c + bs * edge
		var chip := Vector3(_deco.randf_range(0.18, 0.45), _deco.randf_range(0.12, 0.3), _deco.randf_range(0.2, 0.5))
		MeshLib.rounded_box_into(_cols, Vector3(q.x, z.floor_height(q.x, q.z) + chip.y * 0.6, q.z), chip,
				minf(chip.y, minf(chip.x, chip.z)) * 0.45, Color(0.503, 0.474, 0.414) * _deco.randf_range(0.8, 1.0),
				Basis(Vector3.UP, _deco.randf() * TAU) * Basis(Vector3.RIGHT, _deco.randf_range(-0.3, 0.3)))


## One deep-water growth: a glass sponge, a pale fan or a cup coral.
func _growth(p: Vector3, size: float) -> void:
	var mi := MeshInstance3D.new()
	var tones := [Color(0.92, 0.88, 0.78), Color(0.95, 0.62, 0.38), Color(0.85, 0.42, 0.4), Color(0.7, 0.8, 0.85)]
	var col: Color = tones[_deco.randi() % tones.size()]
	match _deco.randi() % 4:
		0, 1:
			mi.mesh = SeaLife.tube_sponge_mesh(_deco.randi() % 4, col)
			mi.scale = Vector3.ONE * size * _deco.randf_range(0.6, 1.0)
		2:
			mi.mesh = SeaLife.sea_fan_mesh(_deco.randi() % 4, col)
			mi.scale = Vector3.ONE * size * _deco.randf_range(0.5, 0.9)
		_:
			mi.mesh = SeaLife.brain_coral_mesh(_deco.randi() % 3, col)
			mi.scale = Vector3.ONE * size * _deco.randf_range(0.3, 0.5)
	mi.material_override = _reef
	mi.position = p - Vector3(0, 0.05, 0)
	mi.rotation.y = _deco.randf() * TAU
	mi.visibility_range_end = 70.0
	z._decor.add_child(mi)


## A fluted column of stacked drums; broken ones are short and have a drum
## lying beside them.
func _column(foot: Vector3, h: float, broken: bool) -> void:
	var pale := Color(0.592, 0.562, 0.496)
	var shade := Color(0.488, 0.466, 0.414)
	MeshLib.box_into(_cols, foot + Vector3(0, 0.1, 0), Vector3(0.95, 0.35, 0.95), shade)
	var top := h if not broken else rng.randf_range(1.8, h * 0.6)
	var n := maxi(2, int(top / 1.3))
	for i in n:
		var y0 := 0.45 + (top - 0.45) * i / n
		var y1 := 0.45 + (top - 0.45) * (i + 1) / n - 0.04
		var off := Vector3(rng.randf_range(-0.04, 0.04), 0, rng.randf_range(-0.04, 0.04))
		MeshLib.tube_into(_cols, [foot + off + Vector3(0, y0, 0), foot + off + Vector3(0, y1, 0)],
				[0.72 - 0.06 * y0 / h, 0.72 - 0.06 * y1 / h], 12, pale, shade)
	if not broken:
		MeshLib.box_into(_cols, foot + Vector3(0, h + 0.25, 0), Vector3(1.0, 0.25, 1.0), shade)
		MeshLib.box_into(_cols, foot + Vector3(0, h - 0.05, 0), Vector3(0.82, 0.1, 0.82), pale)
	_capsule_col(foot + Vector3(0, 0.6, 0), foot + Vector3(0, top - 0.4, 0), 0.8)
	if broken:
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var lie := z._floor(foot + d * 2.6) + Vector3(0, 0.55, 0)
		var tang := Vector3(-d.z, 0, d.x)
		MeshLib.tube_into(_cols, [lie - tang * 0.6, lie + tang * 0.6], [0.66, 0.66], 12, pale, shade)


## A glyph lamp: a stone post crowned by a glowing crystal, and its light.
func _lamp_post(p: Vector3) -> void:
	var shade := Color(0.474, 0.451, 0.407)
	MeshLib.box_into(_cols, p + Vector3(0, 0.9, 0), Vector3(0.3, 1.0, 0.3), shade)
	MeshLib.box_into(_cols, p + Vector3(0, 2.0, 0), Vector3(0.42, 0.1, 0.42), shade)
	MeshLib.sphere_into(_glyphs, p + Vector3(0, 2.45, 0), Vector3(0.22, 0.36, 0.22), GLYPH, 6, 4)
	var l := OmniLight3D.new()
	l.light_color = Color(0.5, 1.0, 0.9)
	l.light_energy = 1.6
	l.omni_range = 15.0
	l.position = p + Vector3(0, 2.8, 0)
	z._decor.add_child(l)


## A strip of glowing glyphs on a face (centre, along-direction, normal).
func _glyph_band(c: Vector3, along: Vector3, normal: Vector3, length: float) -> void:
	var n := int(length / 0.55)
	var up := normal.cross(along).normalized()
	for i in n:
		var p := c + along * (-length * 0.5 + (i + 0.5) * length / n) + normal * 0.03
		var b := Basis(along, up, normal)
		match (i * 5 + int(c.x)) % 4:
			0:
				MeshLib.box_into(_glyphs, p, Vector3(0.04, 0.2, 0.01), GLYPH, b)
			1:
				MeshLib.box_into(_glyphs, p, Vector3(0.15, 0.04, 0.01), GLYPH, b)
				MeshLib.box_into(_glyphs, p + up * 0.12, Vector3(0.04, 0.1, 0.01), GLYPH, b)
			2:
				MeshLib.box_into(_glyphs, p, Vector3(0.1, 0.1, 0.01), GLYPH, b * Basis(Vector3.BACK, 0.785))
			_:
				MeshLib.box_into(_glyphs, p + up * 0.1, Vector3(0.14, 0.03, 0.01), GLYPH, b)
				MeshLib.box_into(_glyphs, p - up * 0.1, Vector3(0.14, 0.03, 0.01), GLYPH, b)


## Paving laid over the floor along a path (width as a share of its w).
func _pave_path(id: String, share: float) -> void:
	var st := MeshLib.begin()
	var pts: Array[Dictionary] = []
	for s in z.layout.samples:
		if s.id == id:
			pts.append(s)
	var across := 6
	for i in pts.size() - 1:
		var a: Vector2 = pts[i].p
		var b: Vector2 = pts[i + 1].p
		var dir := (b - a).normalized()
		var perp := Vector2(-dir.y, dir.x)
		var wa: float = float(pts[i].w) * share
		var wb: float = float(pts[i + 1].w) * share
		for k in across:
			var u0 := -1.0 + 2.0 * k / across
			var u1 := -1.0 + 2.0 * (k + 1) / across
			var q := [a + perp * wa * u0, a + perp * wa * u1, b + perp * wb * u1, b + perp * wb * u0]
			var v: Array[Vector3] = []
			for p2: Vector2 in q:
				v.append(Vector3(p2.x, z.floor_height(p2.x, p2.y) + 0.35, p2.y))
			var c := Color(0.4, 0.38, 0.33) * rng.randf_range(0.9, 1.05)
			MeshLib._tri(st, v[0], v[2], v[1], c, c, c)
			MeshLib._tri(st, v[0], v[3], v[2], c, c, c)
	var mi := _add_mesh_st(st, paving_mat(), 120.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_mesh_st(st: SurfaceTool, mat: Material, range_end: float) -> MeshInstance3D:
	return _add_mesh(st, mat, range_end, true)


## Paving over the floor in a disc.
func _pave_disc(c: Vector2, r: float) -> void:
	var st := MeshLib.begin()
	var rings := int(r / 3.0)
	var segs := 36
	for i in rings:
		var r0 := r * i / rings
		var r1 := r * (i + 1) / rings
		for k in segs:
			var a0 := TAU * k / segs
			var a1 := TAU * (k + 1) / segs
			var q := [c + Vector2(cos(a0), sin(a0)) * r0, c + Vector2(cos(a0), sin(a0)) * r1,
					c + Vector2(cos(a1), sin(a1)) * r1, c + Vector2(cos(a1), sin(a1)) * r0]
			var v: Array[Vector3] = []
			for p2: Vector2 in q:
				v.append(Vector3(p2.x, z.floor_height(p2.x, p2.y) + 0.35, p2.y))
			var col := Color(0.41, 0.39, 0.34) if (i + k) % 7 != 0 else Color(0.33, 0.31, 0.28)
			MeshLib._tri(st, v[0], v[1], v[2], col, col, col)
			MeshLib._tri(st, v[0], v[2], v[3], col, col, col)
	var mi := _add_mesh(st, paving_mat(), 140.0, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Distance from p to the segment a-b (on the ground plane).
static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


# ---------------------------------------------------------------- gate

## The landing spot below the old city gate: two pylons and a lintel carved
## with glyphs behind the team, the start pack, and the first glyph lamps.
func _gate() -> void:
	var lag: Dictionary = z.layout.basin("lagoon")
	var c: Vector2 = lag.c
	var fl := z._floor(Vector3(c.x, 0, c.y))
	z.spawn_point = fl + Vector3(-2.5, 5.0, 2.0)
	var ka: Vector4 = z.layout.path("kelp").pts[1]
	var ta: Vector4 = z.layout.path("terraces").pts[1]
	var look := (Vector2((ka.x + ta.x) * 0.5, (ka.y + ta.y) * 0.5) - Vector2(z.spawn_point.x, z.spawn_point.z)).normalized()
	z.spawn_yaw = atan2(-look.x, -look.y)
	var back := -look
	var perp := Vector2(-back.y, back.x)
	var g := c + back * 13.0
	var gfl := INF
	for sx: float in [-1.0, 1.0]:
		var q := g + perp * sx * 7.0
		gfl = minf(gfl, z.floor_height(q.x, q.y))
	var yaw := atan2(perp.x, perp.y)
	for sx: float in [-1.0, 1.0]:
		var q := g + perp * sx * 7.0
		var base := Vector3(q.x, gfl - 1.0, q.y)
		_block(base + Vector3(0, 8.0, 0), Vector3(1.3, 8.5, 1.3), Color(0.555, 0.518, 0.459), yaw)
		_block(base + Vector3(0, 1.0, 0), Vector3(1.7, 1.3, 1.7), Color(0.474, 0.451, 0.407), yaw)
		var face := Vector3(look.x, 0, look.y)
		_glyph_band(base + Vector3(0, 9.0, 0) + face * 1.31, Vector3(0, 1, 0), face, 9.0)
	var lc := Vector3(g.x, gfl + 16.5, g.y)
	_block(lc, Vector3(9.4, 1.1, 1.6), Color(0.577, 0.54, 0.474), yaw)
	_glyph_band(lc + Vector3(look.x, 0, look.y) * 1.62, Vector3(perp.x, 0, perp.y), Vector3(look.x, 0, look.y), 15.0)
	z.blocked.append(Vector3(g.x, g.y, 11.0))
	z.add_supply_crate(z._floor(z.spawn_point + Vector3(look.x, 0, look.y) * 2.0 + Vector3(perp.x, 0, perp.y) * 2.5) + Vector3(0, 0.05, 0), z.spawn_yaw)
	_lamp_post(z._floor(Vector3(c.x, 0, c.y) + Vector3(perp.x, 0, perp.y) * 6.0))
	_lamp_post(z._floor(Vector3(c.x, 0, c.y) - Vector3(perp.x, 0, perp.y) * 6.0))
	z.blocked.append(Vector3(fl.x, fl.z, 5.0))


# ---------------------------------------------------------------- routes

## Broken arches of an aqueduct along the narrow route, and glyph lamps.
func _aqueduct() -> void:
	var pts: Array = z.layout.path("kelp").pts
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var last_deck := Vector3.INF
	for i in range(2, pts.size() - 1):
		var a: Vector4 = pts[i]
		var b: Vector4 = pts[i + 1]
		var dir := Vector2(b.x - a.x, b.y - a.y)
		var len := dir.length()
		dir /= len
		var perp := Vector2(-dir.y, dir.x) * side
		var n := maxi(1, int(len / 11.0))
		for k in n:
			var t := float(k) / n
			var q := Vector2(a.x, a.y).lerp(Vector2(b.x, b.y), t)
			var w: float = lerpf(a.w, b.w, t)
			var foot := q + perp * (w * 0.75 + 1.0)
			var fh := z.floor_height(foot.x, foot.y)
			var deck := fh + 11.0
			var yaw := atan2(dir.x, dir.y)
			_block(Vector3(foot.x, (fh - 1.0 + deck) * 0.5, foot.y), Vector3(0.9, (deck - fh + 1.0) * 0.5, 0.9), Color(0.555, 0.518, 0.459), yaw)
			var top := Vector3(foot.x, deck, foot.y)
			if last_deck != Vector3.INF and last_deck.distance_to(top) < 16.0:
				if rng.randf() < 0.75:
					var mid := (last_deck + top) * 0.5 + Vector3(0, 0.6, 0)
					var span := last_deck.distance_to(top)
					var sy := atan2(top.x - last_deck.x, top.z - last_deck.z)
					_block(mid, Vector3(1.1, 0.6, span * 0.5), Color(0.577, 0.54, 0.474), sy)
					# The arch under the span (decoration only).
					var arc: Array = []
					var rr: Array = []
					for j in 9:
						var u := j / 8.0
						var p3 := last_deck.lerp(top, u)
						p3.y = mid.y - 0.6 - 3.2 * (1.0 - sin(u * PI))
						arc.append(p3)
						rr.append(0.45)
					MeshLib.tube_into(_cols, arc, rr, 6, Color(0.533, 0.503, 0.444))
				else:
					# A fallen span: its blocks lie on the floor below.
					for j in 3:
						var u2 := (j + 0.5) / 3.0
						var lp := last_deck.lerp(top, u2)
						var fl2 := z._floor(lp + Vector3(perp.x, 0, perp.y) * rng.randf_range(-1.5, 2.0))
						MeshLib.box_into(_cols, fl2 + Vector3(0, 0.45, 0), Vector3(0.9, 0.5, rng.randf_range(1.2, 2.0)),
								Color(0.533, 0.503, 0.444), Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.2)))
			last_deck = top
			z.blocked.append(Vector3(foot.x, foot.y, 2.0))
	# Glyph lamps on the other side.
	_lamps_along("kelp", -side, 0.7, 26.0)


func _lamps_along(id: String, side: float, share: float, every: float) -> void:
	var run := 0.0
	var prev := Vector2.INF
	var flip := 1.0
	for s in z.layout.samples:
		if s.id != id:
			continue
		var p: Vector2 = s.p
		if prev != Vector2.INF:
			run += p.distance_to(prev)
			if run >= every:
				run = 0.0
				var dir := (p - prev).normalized()
				var perp := Vector2(-dir.y, dir.x) * side * flip
				if side == 0.0:
					perp = Vector2(-dir.y, dir.x) * flip
					flip = -flip
				var q := p + perp * float(s.w) * share
				var fp := z._floor(Vector3(q.x, 0, q.y))
				if not z.is_blocked(fp.x, fp.z):
					_lamp_post(fp)
					z.blocked.append(Vector3(fp.x, fp.z, 1.5))
		prev = p


## The Grand Avenue: paving, colonnades on both sides, glyph lamps and
## three sentinels watching the street.
func _avenue() -> void:
	_pave_path("terraces", 0.7)
	var run := 0.0
	var prev := Vector2.INF
	for s in z.layout.samples:
		if s.id != "terraces":
			continue
		var p: Vector2 = s.p
		if prev != Vector2.INF:
			run += p.distance_to(prev)
			if run >= 15.0:
				run = 0.0
				var dir := (p - prev).normalized()
				var perp := Vector2(-dir.y, dir.x)
				for sx: float in [-1.0, 1.0]:
					var q := p + perp * sx * float(s.w) * 0.72
					var fp := z._floor(Vector3(q.x, 0, q.y))
					_column(fp, rng.randf_range(7.0, 9.0), rng.randf() < 0.3)
					z.blocked.append(Vector3(fp.x, fp.z, 2.5))
		prev = p
	_lamps_along("terraces", 0.0, 0.55, 30.0)
	var pts: Array = z.layout.path("terraces").pts
	for i in [1, 2, 3]:
		var v: Vector4 = pts[i]
		var nx: Vector4 = pts[i + 1]
		var dir2 := Vector2(nx.x - v.x, nx.y - v.y).normalized()
		var perp2 := Vector2(-dir2.y, dir2.x) * (1.0 if i % 2 == 0 else -1.0)
		var q2 := Vector2(v.x, v.y) + perp2 * v.w * 0.42
		var sen := Sentinel.new()
		sen.position = z._floor(Vector3(q2.x, 0, q2.y)) + Vector3(0, -0.2, 0)
		# Facing across the street, sweeping up and down it.
		sen.rotation.y = atan2(-perp2.x, -perp2.y)
		sen.phase = rng.randf() * 9.0
		sen.sweep = 1.1
		z.add_child(sen)
		z.blocked.append(Vector3(sen.position.x, sen.position.z, 3.0))


# ---------------------------------------------------------------- plaza

func _plaza() -> void:
	var b: Dictionary = z.layout.basin("wreck_basin")
	var c: Vector2 = b.c
	var r: float = b.r
	_pave_disc(c, r * 0.72)
	# Where the routes cross the plaza (kept clear).
	var lanes: Array = []
	for id in ["kelp", "terraces"]:
		var pts: Array = z.layout.path(id).pts
		var e: Vector4 = pts[pts.size() - 1]
		lanes.append([Vector2(e.x, e.y), c])
	var ts: Vector4 = z.layout.path("to_sink").pts[0]
	lanes.append([c, Vector2(ts.x, ts.y)])
	var route := (Vector2(ts.x, ts.y) - c).normalized()
	var side := Vector2(-route.y, route.x)
	# A colonnade around the plaza with gaps for the streets.
	var n := 18
	for k in n:
		var a := TAU * k / n
		var q := c + Vector2(cos(a), sin(a)) * r * 0.62
		var clear := true
		for ln in lanes:
			if _seg_dist(q, ln[0], ln[1]) < 9.0:
				clear = false
		if not clear:
			continue
		var fp := z._floor(Vector3(q.x, 0, q.y))
		_column(fp, 10.0, rng.randf() < 0.35)
		z.blocked.append(Vector3(fp.x, fp.z, 2.5))
	# The obelisk on one side of the plaza.
	var oc := c + side * 17.0
	var ofl := z._floor(Vector3(oc.x, 0, oc.y))
	var lo := ofl.y - 1.0
	var h := 0.0
	var steps := [[1.9, 2.0], [1.6, 4.5], [1.45, 4.5], [1.3, 4.0], [1.15, 3.5]]
	for stp in steps:
		var hw: float = stp[0]
		var hh: float = stp[1]
		MeshLib.rounded_box_into(_cols, Vector3(oc.x, lo + h + hh * 0.5, oc.y), Vector3(hw, hh * 0.5, hw), 0.35, Color(0.592, 0.555, 0.488))
		h += hh
	MeshLib.tube_into(_cols, [Vector3(oc.x, lo + h, oc.y), Vector3(oc.x, lo + h + 2.4, oc.y)], [1.55, 0.02], 4, Color(0.9, 0.85, 0.6))
	_box_col(Vector3(oc.x, lo + h * 0.5, oc.y), Vector3(1.9, h * 0.5, 1.9))
	for f in 4:
		var nrm := Vector3(cos(f * PI / 2), 0, sin(f * PI / 2))
		_glyph_band(Vector3(oc.x, lo + 9.0, oc.y) + nrm * 1.46, Vector3(0, 1, 0), nrm, 8.0)
	var ol := OmniLight3D.new()
	ol.light_color = Color(0.5, 1.0, 0.9)
	ol.light_energy = 2.0
	ol.omni_range = 18.0
	ol.position = Vector3(oc.x, lo + h + 3.0, oc.y)
	z._decor.add_child(ol)
	z.blocked.append(Vector3(oc.x, oc.y, 5.0))
	# The head of a fallen colossus, on its side in the paving.
	var hc := c - side * 20.0 + route * 6.0
	_colossus_head(z._floor(Vector3(hc.x, 0, hc.y)), atan2(route.x, route.y) + 0.6)
	z.blocked.append(Vector3(hc.x, hc.y, 7.0))
	z._cell_candidates.append(z._floor(Vector3(hc.x, 0, hc.y) + Vector3(route.x, 0, route.y) * 6.0) + Vector3(0, 0.9, 0))
	z.add_crate(z._floor(Vector3(oc.x, 0, oc.y) + Vector3(route.x, 0, route.y) * 4.5) + Vector3(0, -0.06, 0), LootCrate.CASE, ["medkit", "battery", "oxygen"])
	z.add_crate(z._floor(Vector3(c.x, 0, c.y) - Vector3(route.x, 0, route.y) * 24.0 + Vector3(side.x, 0, side.y) * 8.0) + Vector3(0, -0.06, 0), LootCrate.STRONG, ["relic", "coin", "coin"])
	var bell_ang := atan2(-side.y, -side.x) - 0.9
	z._build_diving_bell(fposmod(bell_ang, TAU))


func _colossus_head(p: Vector3, yaw: float) -> void:
	var root := Node3D.new()
	root.position = p + Vector3(0, 2.6, 0)
	root.rotation = Vector3(0, yaw, 1.35)
	z._decor.add_child(root)
	var st := MeshLib.begin()
	var pale := Color(0.592, 0.555, 0.488)
	var shade := Color(0.488, 0.503, 0.474)
	var dark := Color(0.2, 0.22, 0.22)
	# Head and jaw.
	MeshLib.sphere_into(st, Vector3(0, 0.6, 0), Vector3(3.0, 3.6, 3.2), pale, 18, 12)
	MeshLib.sphere_into(st, Vector3(0, -1.9, 0.6), Vector3(2.2, 1.6, 2.4), pale, 14, 8)
	# Brow, nose, lips and the eye sockets.
	MeshLib.box_into(st, Vector3(0, 1.0, 2.95), Vector3(2.1, 0.35, 0.4), shade)
	MeshLib.tube_into(st, [Vector3(0, 0.8, 3.0), Vector3(0, -0.6, 3.55)], [0.35, 0.6], 8, pale)
	MeshLib.sphere_into(st, Vector3(0, -1.45, 2.8), Vector3(1.0, 0.22, 0.4), shade, 10, 4)
	MeshLib.sphere_into(st, Vector3(0, -1.85, 2.75), Vector3(0.85, 0.18, 0.35), shade, 10, 4)
	for sx: float in [-1.0, 1.0]:
		MeshLib.sphere_into(st, Vector3(sx * 1.05, 0.45, 2.75), Vector3(0.7, 0.42, 0.4), dark, 10, 5)
		MeshLib.sphere_into(st, Vector3(sx * 3.05, 0.0, 0.0), Vector3(0.35, 1.2, 0.7), shade, 8, 5)  # ears
	# A crown of stone rays, some broken.
	for k in 9:
		var a := -1.2 + k * 0.3
		var d := Vector3(sin(a), cos(a) * 0.4 + 0.9, -0.2).normalized()
		var len := 2.2 if k % 3 != 1 else 0.9
		MeshLib.tube_into(st, [Vector3(0, 2.6, -0.3) + d * 1.2, Vector3(0, 2.6, -0.3) + d * (1.2 + len)], [0.4, 0.12], 6, shade)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	mi.material_override = stone_mat()
	mi.visibility_range_end = 200.0
	root.add_child(mi)
	# The eyes still glow, faintly.
	for sx: float in [-1.0, 1.0]:
		BuildKit.mesh(root, BuildKit.low_poly_sphere(0.18, 8, 4), Vector3(sx * 1.05, 0.45, 3.05), BuildKit.mat(GLYPH, 3.0))
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 3.4
	cs.shape = sph
	cs.position = Vector3(0, 0.2, 0.3)
	body.add_child(cs)
	root.add_child(body)


# ---------------------------------------------------------------- temple

## A stepped pyramid in the side basin: four tiers, a dark doorway, and a
## shrine on top that holds the temple's treasure; burst plates guard its
## foot.
func _temple() -> void:
	var b: Dictionary = z.layout.basin("ruins")
	var c: Vector2 = b.c
	var ent: Vector4 = z.layout.path("ruins_path").pts[1]
	var face := (Vector2(ent.x, ent.y) - c).normalized()
	var yaw := atan2(face.x, face.y)
	var bs := Basis(Vector3.UP, yaw)
	var lo := INF
	var hi := -INF
	for ix in range(-2, 3):
		for iz in range(-2, 3):
			var fh := z.floor_height(c.x + ix * 4.5, c.y + iz * 4.5)
			lo = minf(lo, fh)
			hi = maxf(hi, fh)
	var y := lo - 1.5
	var tiers := [[9.0, hi - lo + 3.5], [7.0, 2.6], [5.0, 2.6], [3.4, 2.4]]
	var shade := Color(0.533, 0.503, 0.444)
	var pale := Color(0.592, 0.555, 0.488)
	for i in tiers.size():
		var hw: float = tiers[i][0]
		var hh: float = tiers[i][1]
		var cc := Vector3(c.x, y + hh * 0.5, c.y)
		_block(cc, Vector3(hw, hh * 0.5, hw), pale if i % 2 == 0 else shade, yaw)
		# A worn cornice along the tier's top edge.
		MeshLib.rounded_box_into(_cols, cc + Vector3(0, hh * 0.5 - 0.2, 0), Vector3(hw + 0.18, 0.2, hw + 0.18), 0.14,
				shade.darkened(0.25), bs)
		# Growths along the ledge the next tier leaves free.
		if i + 1 < tiers.size():
			var inner: float = tiers[i + 1][0]
			for g in 10:
				var side := g % 4
				var along := _deco.randf_range(-hw * 0.85, hw * 0.85)
				var depth := _deco.randf_range(inner + 0.4, hw - 0.3)
				var lp := Vector3(along, 0, depth) if side < 2 else Vector3(depth, 0, along)
				if side % 2 == 1:
					lp = -lp
				_growth(cc + Vector3(0, hh * 0.5, 0) + bs * lp, 0.8)
		var nrm := bs * Vector3(0, 0, 1)
		_glyph_band(cc + Vector3(0, hh * 0.5 - 0.35, 0) + nrm * (hw + 0.01), bs * Vector3(1, 0, 0), nrm, hw * 1.6)
		y += hh
	# A dark doorway in the first tier, facing the way in.
	var door := Vector3(c.x, lo + 1.6, c.y) + bs * Vector3(0, 0, 9.02)
	MeshLib.box_into(_cols, door, Vector3(1.4, 1.8, 0.05), Color(0.05, 0.06, 0.06), bs)
	MeshLib.box_into(_cols, door + Vector3(0, 2.05, 0) + bs * Vector3(0, 0, 0.15), Vector3(1.9, 0.3, 0.2), shade, bs)
	# The shrine on top: four pillars and a roof slab.
	var top := y
	for k in 4:
		var off := bs * Vector3((1.0 if k % 2 == 0 else -1.0) * 2.4, 0, (1.0 if k < 2 else -1.0) * 2.4)
		var fp := Vector3(c.x, top, c.y) + off
		MeshLib.tube_into(_cols, [fp, fp + Vector3(0, 3.2, 0)], [0.42, 0.36], 10, pale)
		_capsule_col(fp + Vector3(0, 0.45, 0), fp + Vector3(0, 2.8, 0), 0.45)
	_block(Vector3(c.x, top + 3.5, c.y), Vector3(3.2, 0.3, 3.2), shade, yaw)
	MeshLib.tube_into(_cols, [Vector3(c.x, top + 3.8, c.y), Vector3(c.x, top + 5.0, c.y)], [2.4, 0.1], 4, pale)
	var sl := OmniLight3D.new()
	sl.light_color = Color(0.5, 1.0, 0.9)
	sl.light_energy = 1.6
	sl.omni_range = 12.0
	sl.position = Vector3(c.x, top + 2.5, c.y)
	z._decor.add_child(sl)
	MeshLib.sphere_into(_glyphs, Vector3(c.x, top + 3.0, c.y), Vector3(0.3, 0.3, 0.3), GLYPH, 8, 5)
	z.add_crate(Vector3(c.x, top - 0.06, c.y) + bs * Vector3(0.9, 0, 0.6), LootCrate.STRONG, ["relic", "coin", "coin"])
	z._cell_candidates.append(Vector3(c.x, top + 0.9, c.y) + bs * Vector3(-1.0, 0, -0.8))
	z.blocked.append(Vector3(c.x, c.y, 14.0))
	# Burst plates on the way to the door.
	for k in 3:
		var tp := Vector3(c.x, 0, c.y) + bs * Vector3((k - 1) * 5.4, 0, 13.0)
		_trap(z._floor(tp), k * 1.5)


func _trap(p: Vector3, offset: float) -> void:
	var t := GlyphTrap.new()
	t.position = p + Vector3(0, -0.02, 0)
	t.offset = offset
	z.add_child(t)
	z.blocked.append(Vector3(p.x, p.z, GlyphTrap.RADIUS + 0.8))


# ---------------------------------------------------------------- dead ends

## A hall of square pillars that sink and rise in a slow wave around a
## treasure.
func _hall_of_pillars() -> void:
	var b: Dictionary = z.layout.basin("kelp_hollow")
	var c: Vector2 = b.c
	var ctr := z._floor(Vector3(c.x, 0, c.y))
	for ring in 2:
		var n := 6 if ring == 0 else 10
		var rad: float = b.r * (0.32 if ring == 0 else 0.62)
		for k in n:
			var a := TAU * k / n + ring * 0.3
			var q := Vector3(c.x + cos(a) * rad, 0, c.y + sin(a) * rad)
			var p := ShiftingPillar.new()
			p.height = 7.5
			p.position = z._floor(q) + Vector3(0, -0.4, 0)
			p.rotation.y = a
			p.offset = (a / TAU + ring * 0.5) * 14.0
			z.add_child(p)
	z.blocked.append(Vector3(c.x, c.y, float(b.r)))
	z.add_crate(ctr + Vector3(0, -0.06, 0), LootCrate.RUST, ["medkit", "warmth", "coin"])
	z._cell_candidates.append(ctr + Vector3(1.6, 0.9, 0.0))
	MeshLib.sphere_into(_glyphs, ctr + Vector3(0, 4.0, 0), Vector3(0.25, 0.25, 0.25), GLYPH, 8, 5)
	var l := OmniLight3D.new()
	l.light_color = Color(0.5, 1.0, 0.9)
	l.light_energy = 1.4
	l.omni_range = 14.0
	l.position = ctr + Vector3(0, 4.2, 0)
	z._decor.add_child(l)


## A garden of burst plates in two rings around an altar with a strongbox;
## the rings fire in turn, so there is a way in for a careful diver.
func _glyph_garden() -> void:
	var b: Dictionary = z.layout.basin("coral_garden")
	var c: Vector2 = b.c
	var ctr := z._floor(Vector3(c.x, 0, c.y))
	for ring in 2:
		var n := 5 if ring == 0 else 9
		var rad := 5.6 if ring == 0 else 11.2
		for k in n:
			var a := TAU * k / n + ring * 0.35
			var q := Vector3(c.x + cos(a) * rad, 0, c.y + sin(a) * rad)
			_trap(z._floor(q), ring * 3.0 + k * 0.15)
	_block(ctr + Vector3(0, 0.2, 0), Vector3(1.3, 0.6, 1.0), Color(0.533, 0.503, 0.444))
	z.add_crate(ctr + Vector3(0, 0.74, 0), LootCrate.STRONG, ["relic", "pearl", "coin"])
	z._cell_candidates.append(ctr + Vector3(0, 0.9, 1.8))
	z.blocked.append(Vector3(c.x, c.y, float(b.r)))


# ---------------------------------------------------------------- core

## The Core Vault: four monoliths ring the silted pit where the Core sleeps
## (the veil above it is built in its final form by Zone._build_safe_room).
func _core() -> void:
	var b: Dictionary = z.layout.basin("cenote")
	var c: Vector2 = b.c + Vector2(0, 6.0)
	for k in 4:
		var a := TAU * k / 4.0 + PI / 4.0
		var q := c + Vector2(cos(a), sin(a)) * (DepthVeil.R + 3.4)
		var fp := z._floor(Vector3(q.x, 0, q.y))
		var yaw := -a + PI / 2
		_block(fp + Vector3(0, 2.4, 0), Vector3(0.8, 3.4, 0.6), Color(0.577, 0.54, 0.474), yaw)
		var nrm := Vector3(-cos(a), 0, -sin(a))
		_glyph_band(fp + Vector3(0, 3.0, 0) + nrm * 0.62, Vector3(0, 1, 0), nrm, 4.5)
	# Glyph lines run in from the basin's edge towards the pit.
	for k in 6:
		var a2 := TAU * k / 6.0
		var d := Vector2(cos(a2), sin(a2))
		for j in 8:
			var q2 := c + d * (DepthVeil.R + 1.5 + j * 1.6)
			var fp2 := z._floor(Vector3(q2.x, 0, q2.y))
			MeshLib.box_into(_glyphs, fp2 + Vector3(0, 0.16, 0), Vector3(0.12, 0.03, 0.5), GLYPH, Basis(Vector3.UP, atan2(d.x, d.y)))


# ---------------------------------------------------------------- decor

func scatter_decor() -> void:
	var d := z._decor
	_facades()  # (no boulders: they would sit on the paving)
	var st := MeshLib.begin()
	var gl := MeshLib.begin()
	# Rubble, urns and fallen statues' pieces.
	for i in int(140 * Zone.DENSITY):
		var p: Vector3 = z._random_floor_point(0.0, 1.0, 0.95)
		if z.is_blocked(p.x, p.z):
			continue
		var r := rng.randf()
		if r < 0.55:
			var h := Vector3(rng.randf_range(0.3, 0.8), rng.randf_range(0.2, 0.5), rng.randf_range(0.3, 0.9))
			MeshLib.box_into(st, p + Vector3(0, h.y * 0.7, 0), h, Color(0.555, 0.518, 0.459) * rng.randf_range(0.85, 1.0),
					Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.25, 0.25)))
		elif r < 0.8:
			var hu := rng.randf_range(0.6, 1.0)
			var tilt := Vector3(rng.randf_range(-0.3, 0.3), 1.0, rng.randf_range(-0.3, 0.3)).normalized()
			MeshLib.tube_into(st, [p, p + tilt * hu * 0.5, p + tilt * hu, p + tilt * hu * 1.2],
					[0.14, 0.3, 0.16, 0.12], 9, Color(0.72, 0.5, 0.36), Color(0.6, 0.42, 0.3))
		else:
			var gh := rng.randf_range(0.3, 0.6)
			MeshLib.box_into(st, p + Vector3(0, gh, 0), Vector3(0.35, gh, 0.25), Color(0.518, 0.496, 0.444), Basis(Vector3.UP, rng.randf() * TAU))
			MeshLib.box_into(gl, p + Vector3(0, gh * 1.4, 0) + Basis(Vector3.UP, 0.0) * Vector3(0, 0, 0.26), Vector3(0.08, 0.12, 0.01), GLYPH)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	mi.material_override = stone_mat()
	mi.visibility_range_end = 90.0
	d.add_child(mi)
	var gm := MeshInstance3D.new()
	gm.mesh = MeshLib.finish(gl, false)
	gm.material_override = glow_mat()
	gm.visibility_range_end = 90.0
	d.add_child(gm)
	for i in int(90 * Zone.DENSITY):
		z._glow_plant(z._random_floor_point(0.0, 1.0, 0.95))
	for i in 6:
		var crab := Crab.new()
		crab.variant = 2
		crab.zone = z
		crab.position = z._random_floor_point(0.0, 1.0, 0.8)
		crab.rotation.y = rng.randf() * TAU
		d.add_child(crab)
	for i in 4:
		var p3: Vector3 = z._random_floor_point(0.0, 1.0, 0.5)
		var school := FishSchool.new()
		school.kind = "cave"
		school.count = rng.randi_range(12, 20)
		school.seed_value = z.seed_value * 23 + i
		school.position = p3 + Vector3(0, 4.0, 0)
		school.radius = rng.randf_range(3.5, 6.0)
		school.speed = rng.randf_range(0.15, 0.3)
		d.add_child(school)


## The round top of an opening, in the plane of `bs` (x, y), facing its z.
static func _half_disc(st: SurfaceTool, c: Vector3, bs: Basis, rx: float, ry: float, col: Color) -> void:
	for k in 10:
		var a0 := PI * k / 10.0
		var a1 := PI * (k + 1) / 10.0
		var p0 := c + bs * Vector3(cos(a0) * rx, sin(a0) * ry, 0)
		var p1 := c + bs * Vector3(cos(a1) * rx, sin(a1) * ry, 0)
		MeshLib._tri(st, c, p1, p0, col, col, col)
		MeshLib._tri(st, c, p0, p1, col, col, col)


## House fronts carved into the canyon walls: doorways, windows and the
## odd glyph over a door, so the walls read as streets.
func _facades() -> void:
	var st := MeshLib.begin()
	var gl := MeshLib.begin()
	var made := 0
	for attempt in 160:
		if made >= 46:
			break
		var p: Vector3 = z._random_floor_point(0.0, 1.0, 0.3)
		var a := rng.randf() * TAU
		var spot := z._wall_spot(p, Vector3(cos(a), 0, sin(a)), p.y + 0.5)
		if spot.is_empty():
			continue
		var out: Vector3 = spot.out
		var base: Vector3 = spot.pos
		if z.is_blocked(base.x, base.z):
			continue
		# Only on a real wall, not on the gentle rim of a basin.
		var behind := base - out * 3.0
		if z.floor_height(behind.x, behind.z) < base.y + 4.0:
			continue
		var w := rng.randf_range(3.0, 5.0)
		var h := rng.randf_range(3.5, 7.0)
		var bs := Basis(out.cross(Vector3.UP).normalized(), Vector3.UP, out)
		var face := base + Vector3(0, h - 0.8, 0) - out * 0.6
		var stone_col := Color(0.555, 0.518, 0.459) * rng.randf_range(0.85, 1.0)
		var trim := Color(0.474, 0.451, 0.407)
		MeshLib.rounded_box_into(st, face, Vector3(w, h, 0.9), 0.35, stone_col, bs)
		# A ruined skyline: the top course broken into blocks of uneven height.
		var nb := 3 + _deco.randi() % 3
		for k in nb:
			var bw := w / nb
			var bh := _deco.randf_range(0.15, 0.9)
			if _deco.randf() < 0.25:
				continue  # fallen
			MeshLib.rounded_box_into(st, face + bs * Vector3(-w + bw * (2 * k + 1), h + bh, 0.05), Vector3(bw * 0.96, bh, 0.85), 0.18,
					stone_col * _deco.randf_range(0.85, 1.0), bs)
		# Pilasters at the corners and a sill course.
		for sx: float in [-1.0, 1.0]:
			MeshLib.rounded_box_into(st, face + bs * Vector3(sx * (w - 0.25), -0.1, 0.22), Vector3(0.32, h - 0.05, 0.85), 0.12, trim, bs)
		MeshLib.rounded_box_into(st, base + bs * Vector3(0, 2.75, 0.32), Vector3(w - 0.4, 0.12, 0.1), 0.05, trim, bs)
		var dark := Color(0.04, 0.05, 0.05)
		var door := base + Vector3(0, 1.1, 0) + out * 0.32
		# An arched doorway in a moulded frame.
		MeshLib.box_into(st, door, Vector3(0.75, 1.3, 0.02), dark, bs)
		_half_disc(st, door + bs * Vector3(0, 1.3, 0.02), bs, 0.75, 0.55, dark)
		for sx: float in [-1.0, 1.0]:
			MeshLib.rounded_box_into(st, door + bs * Vector3(sx * 0.88, 0.0, 0.04), Vector3(0.13, 1.35, 0.1), 0.05, trim, bs)
		var arch: Array = []
		var rr: Array = []
		for j in 9:
			var ang := PI * j / 8.0
			arch.append(door + bs * Vector3(cos(ang) * 0.88, 1.3 + sin(ang) * 0.68, 0.06))
			rr.append(0.12)
		MeshLib.tube_into(st, arch, rr, 6, trim)
		for k in rng.randi_range(1, 3):
			var wx := rng.randf_range(-w + 0.8, w - 0.8)
			var wy := rng.randf_range(3.0, h * 1.6)
			var wc := base + bs * Vector3(wx, wy, 0.33)
			MeshLib.box_into(st, wc, Vector3(0.45, 0.55, 0.02), dark, bs)
			_half_disc(st, wc + bs * Vector3(0, 0.55, 0.02), bs, 0.45, 0.3, dark)
			MeshLib.rounded_box_into(st, wc + bs * Vector3(0, -0.62, 0.08), Vector3(0.6, 0.08, 0.14), 0.04, trim, bs)
		if rng.randf() < 0.4:
			MeshLib.box_into(gl, door + Vector3(0, 1.7, 0) + out * 0.02, Vector3(0.3, 0.06, 0.01), GLYPH, bs)
			MeshLib.box_into(gl, door + Vector3(0, 1.95, 0) + out * 0.02, Vector3(0.06, 0.18, 0.01), GLYPH, bs)
		made += 1
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, false)
	mi.material_override = stone_mat()
	mi.visibility_range_end = 150.0
	z._decor.add_child(mi)
	var gm := MeshInstance3D.new()
	gm.mesh = MeshLib.finish(gl, false)
	gm.material_override = glow_mat()
	gm.visibility_range_end = 150.0
	z._decor.add_child(gm)
