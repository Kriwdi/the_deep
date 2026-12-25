class_name DeepDressing
extends RefCounted
## Extra life and clutter for the three original deep zones, laid down last
## with an RNG of its own (so it never moves layout or loot):
## - Twilight Wrecks: plumose anemones and sponges grown over the shipping
##   containers, rust streaks and cargo spilled round them, fan corals and
##   barrel sponges on the open floor.
## - The mine: ore carts tipped over on the floor, rubble heaps and glowing
##   crystal veins set into the walls, chains hanging from the roof.
## - Midnight Abyss: sea pens, glass sponges, brittle stars and the long
##   glowing strings of siphonophores drifting in the black water.
## Nothing here collides; every piece is small decoration.

var z: Zone
var rng := RandomNumberGenerator.new()


func _init(zone: Zone) -> void:
	z = zone
	rng.seed = hash(zone.seed_value * 7919 + zone.zone_index * 31 + 11)


func build() -> void:
	if z.world:
		return
	match z.zone_index:
		2:
			_wrecks()
		3:
			_mine()
		4:
			_abyss()


func _add(st: SurfaceTool, mat: Material, range_end: float = 80.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, false)
	mi.material_override = mat
	mi.visibility_range_end = range_end
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	z._decor.add_child(mi)
	return mi


## A floor point anywhere along the routes, away from the main line's middle.
func _spot(spread: float = 0.9) -> Vector3:
	for attempt in 30:
		var s: Dictionary = z.layout.samples[rng.randi() % z.layout.samples.size()]
		var p: Vector2 = s.p
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * float(s.w) * spread
		var q := Vector3(p.x + cos(a) * r, 0, p.y + sin(a) * r)
		if not z.layout.is_open(q.x, q.z) or z.is_blocked(q.x, q.z):
			continue
		q.y = z.floor_height(q.x, q.z)
		if z.zone_index == 3 and z.roof_height(q.x, q.z) - q.y < 2.5:
			continue
		return q
	return Vector3.INF


# ---------------------------------------------------------------- growths

## A plumose anemone: a white column with a fluffy crown of short tentacles.
func _anemone(st: SurfaceTool, p: Vector3, up: Vector3, h: float, col: Color) -> void:
	var top := p + up * h
	MeshLib.tube_into(st, [p - up * 0.03, p + up * h * 0.5, top], [h * 0.22, h * 0.17, h * 0.2], 7, col.darkened(0.2), col)
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	var fwd := up.cross(side)
	for k in 9:
		var a := TAU * k / 9.0 + rng.randf() * 0.4
		var d := (side * cos(a) + fwd * sin(a)) * h * 0.38 + up * h * rng.randf_range(0.15, 0.4)
		MeshLib.sphere_into(st, top + d * 0.6, Vector3.ONE * h * 0.13, col.lightened(0.15), 5, 3)
	MeshLib.sphere_into(st, top + up * h * 0.12, Vector3(h * 0.26, h * 0.18, h * 0.26), col.lightened(0.25), 6, 3)


## A barrel or vase sponge: a flared tube with a dark mouth.
func _sponge(st: SurfaceTool, p: Vector3, h: float, col: Color) -> void:
	var lean := Vector3(rng.randf_range(-0.1, 0.1), 1.0, rng.randf_range(-0.1, 0.1)).normalized()
	var pts := [p - Vector3(0, 0.05, 0), p + lean * h * 0.35, p + lean * h * 0.75, p + lean * h]
	var w := h * rng.randf_range(0.3, 0.45)
	MeshLib.tube_into(st, pts, [w * 0.7, w, w * 1.05, w * 0.95], 9, col.darkened(0.25), col)
	MeshLib.sphere_into(st, p + lean * (h * 1.0), Vector3(w * 0.8, h * 0.06, w * 0.8), Color(0.05, 0.04, 0.04), 8, 2)


## A sea fan: flat branching lattice standing across the current.
func _fan(fins: SurfaceTool, p: Vector3, h: float, col: Color) -> void:
	var b := Basis(Vector3.UP, rng.randf() * TAU)
	var n := 7
	var prev: Array = []
	for i in n + 1:
		var a := lerpf(-1.1, 1.1, float(i) / n)
		prev.append(p + b * Vector3(sin(a) * h * 0.7, cos(a) * h, 0))
	for i in n:
		MeshLib.fin_into(fins, [p, prev[i], prev[i + 1]], col, col.darkened(0.4))


## A brittle star: a small disc with five long curling arms.
func _brittle_star(st: SurfaceTool, p: Vector3, s: float, col: Color) -> void:
	var c := p + Vector3(0, 0.03, 0)
	MeshLib.sphere_into(st, c, Vector3(0.06, 0.025, 0.06) * s, col, 6, 3)
	var a0 := rng.randf() * TAU
	for k in 5:
		var a := a0 + TAU * k / 5.0
		var curl := rng.randf_range(-0.8, 0.8)
		var pts: Array = []
		var radii: Array = []
		for i in 5:
			var t := float(i) / 4.0
			var aa := a + curl * t * t
			pts.append(c + Vector3(cos(aa), 0, sin(aa)) * (0.05 + t * 0.32) * s + Vector3(0, -0.015 * t, 0))
			radii.append(0.014 * s * (1.0 - t * 0.7))
		MeshLib.tube_into(st, pts, radii, 4, col, col.darkened(0.2))


# ---------------------------------------------------------------- Zone 2

func _wrecks() -> void:
	var growth := MeshLib.begin()
	var fins := MeshLib.begin()
	var cargo := MeshLib.begin()
	var count := 0
	# Life on the containers: anemone colonies on the roofs, sponges at the feet.
	for n in z.get_children():
		if not (n is Node3D and (n as Node3D).has_meta("container")):
			continue
		var ct := n as Node3D
		var h := Wrecks.C_SIZE * 0.5
		var up := ct.global_transform.basis.y.normalized()
		for i in rng.randi_range(3, 8):
			var lp := Vector3(rng.randf_range(-h.x + 0.3, h.x - 0.3), h.y + 0.02, rng.randf_range(-h.z + 0.25, h.z - 0.25))
			# Colonies cluster: pull towards one end.
			lp.x = lerpf(lp.x, -h.x * 0.6, 0.4)
			var white := Color(0.92, 0.88, 0.8) if rng.randf() < 0.7 else Color(0.95, 0.6, 0.42)
			_anemone(growth, ct.to_global(lp), up, rng.randf_range(0.18, 0.42), white)
		for i in rng.randi_range(1, 3):
			var sz := 1.0 if rng.randf() < 0.5 else -1.0
			var foot := ct.to_global(Vector3(rng.randf_range(-h.x, h.x), 0, sz * (h.z + rng.randf_range(0.3, 0.9))))
			foot.y = z.floor_height(foot.x, foot.z)
			_sponge(growth, foot, rng.randf_range(0.35, 0.8), [Color(0.75, 0.45, 0.22), Color(0.55, 0.5, 0.35), Color(0.6, 0.3, 0.32)][rng.randi() % 3])
		# Cargo spilled from it: drums and loose sacks.
		for i in rng.randi_range(1, 3):
			var a := rng.randf() * TAU
			var q := ct.global_position + Vector3(cos(a), 0, sin(a)) * rng.randf_range(3.0, 5.0)
			if z.is_blocked(q.x, q.z) and rng.randf() < 0.5:
				continue
			q.y = z.floor_height(q.x, q.z)
			_drum(cargo, q)
		count += 1
		if count % 6 == 0:
			_flush_wrecks(growth, fins, cargo)
			growth = MeshLib.begin()
			fins = MeshLib.begin()
			cargo = MeshLib.begin()
	_flush_wrecks(growth, fins, cargo)
	# Gardens on the open floor: fans, sponges and anemones in clumps.
	for g in int(26 * Zone.DENSITY):
		var c := _spot(0.85)
		if c == Vector3.INF:
			continue
		var gs := MeshLib.begin()
		var gf := MeshLib.begin()
		for i in rng.randi_range(4, 9):
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf()) * 2.2
			var q := c + Vector3(cos(a) * r, 0, sin(a) * r)
			q.y = z.floor_height(q.x, q.z)
			match rng.randi() % 4:
				0:
					_fan(gf, q, rng.randf_range(0.5, 1.2), [Color(0.75, 0.28, 0.2), Color(0.85, 0.6, 0.25), Color(0.6, 0.35, 0.6)][rng.randi() % 3])
				1:
					_sponge(gs, q, rng.randf_range(0.3, 0.9), Color(0.7, 0.48, 0.28).darkened(rng.randf() * 0.3))
				_:
					_anemone(gs, q, Vector3.UP, rng.randf_range(0.2, 0.5), Color(0.92, 0.88, 0.82))
		for i in rng.randi_range(2, 6):
			var q2 := c + Vector3(rng.randf_range(-2.5, 2.5), 0, rng.randf_range(-2.5, 2.5))
			q2.y = z.floor_height(q2.x, q2.z)
			_brittle_star(gs, q2, rng.randf_range(0.8, 1.4), Color(0.75, 0.55, 0.45))
		_add(gs, SeaLife.reef_mat(0.35), 70.0)
		_add(gf, SeaLife.reef_mat(0.2), 60.0)


func _flush_wrecks(growth: SurfaceTool, fins: SurfaceTool, cargo: SurfaceTool) -> void:
	_add(growth, SeaLife.reef_mat(0.35), 80.0)
	_add(fins, SeaLife.reef_mat(0.2), 60.0)
	_add(cargo, SeaLife.textured_mat("painted_metal_shutter", "", 0.6, 0.65, 0.6, 0.75, 2.0), 70.0)


## An oil drum, upright, lying or crushed, with rust.
func _drum(st: SurfaceTool, p: Vector3) -> void:
	var paint: Color = [Color(0.55, 0.16, 0.1), Color(0.18, 0.3, 0.45), Color(0.5, 0.45, 0.2), Color(0.3, 0.33, 0.3)][rng.randi() % 4]
	var r := 0.29
	var hgt := 0.88
	var lying := rng.randf() < 0.6
	var b := Basis(Vector3.UP, rng.randf() * TAU)
	if lying:
		b = b * Basis(Vector3.RIGHT, PI * 0.5)
	var c := p + Vector3(0, r if lying else hgt * 0.5, 0) - Vector3(0, 0.06, 0)
	var ax := b.y
	var squash := 0.75 if rng.randf() < 0.3 else 1.0
	var e0 := c - ax * hgt * 0.5
	var e1 := c + ax * hgt * 0.5
	var pts := [e0 + ax * 0.002, e0, c - ax * hgt * 0.17, c + ax * hgt * 0.17, e1, e1 - ax * 0.002]
	MeshLib.tube_into(st, pts, [0.0, r, r * squash, r * squash, r, 0.0], 12, paint, paint.lerp(Color(0.4, 0.22, 0.1), 0.5), false)
	for s in [-0.17, 0.17]:
		MeshLib.tube_into(st, [c + ax * hgt * (s - 0.02), c + ax * hgt * (s + 0.02)], [r * squash + 0.02, r * squash + 0.02], 12, paint.darkened(0.3), paint.darkened(0.3), false)


# ---------------------------------------------------------------- Zone 3

func _mine() -> void:
	# Ore carts tipped over, and the rubble they spilled.
	for i in int(10 * Zone.DENSITY):
		var p := _spot(0.6)
		if p == Vector3.INF:
			continue
		var st := MeshLib.begin()
		_cart(st, p)
		_add(st, CavernDepths.timber_mat(), 70.0)
	# Rubble heaps at the foot of the walls.
	var rocks := MeshLib.begin()
	var heaps := 0
	for i in int(34 * Zone.DENSITY):
		var p := _spot(1.0)
		if p == Vector3.INF:
			continue
		for k in rng.randi_range(6, 14):
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf()) * 1.2
			var q := p + Vector3(cos(a) * r, 0, sin(a) * r)
			q.y = z.floor_height(q.x, q.z) + (1.2 - r) * 0.12
			var s := rng.randf_range(0.08, 0.26) * (1.4 - r * 0.5)
			MeshLib.sphere_into(rocks, q, Vector3(s, s * 0.7, s * rng.randf_range(0.8, 1.2)), Color(0.32, 0.29, 0.26).lightened(rng.randf() * 0.15), 5, 3)
		heaps += 1
		if heaps % 8 == 0:
			_add(rocks, SeaLife.reef_mat(0.6), 60.0)
			rocks = MeshLib.begin()
	_add(rocks, SeaLife.reef_mat(0.6), 60.0)
	# Crystal veins in the walls: a few glowing shards where the wall is near.
	for i in int(22 * Zone.DENSITY):
		var p := _spot(0.4)
		if p == Vector3.INF:
			continue
		var dir := Vector3(cos(rng.randf() * TAU), 0, sin(rng.randf() * TAU))
		var w: Dictionary = z._wall_spot(p, dir, p.y + rng.randf_range(0.6, 2.2))
		if w.is_empty():
			continue
		var st := MeshLib.begin()
		var at: Vector3 = w.pos - (w.out as Vector3) * 0.15
		var tint: Color = [Color(0.35, 0.85, 1.0), Color(0.6, 1.0, 0.7), Color(0.95, 0.55, 1.0)][rng.randi() % 3]
		for k in rng.randi_range(4, 9):
			var base := at + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.4, 0.4), rng.randf_range(-0.5, 0.5))
			var out: Vector3 = ((w.out as Vector3) + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.3, 0.8), rng.randf_range(-0.6, 0.6))).normalized()
			var ln := rng.randf_range(0.18, 0.55)
			MeshLib.tube_into(st, [base, base + out * ln * 0.7, base + out * ln], [0.05 * ln / 0.3, 0.04 * ln / 0.3, 0.002], 6, tint.darkened(0.3), tint.lightened(0.3))
		_add(st, BuildKit.mat(tint, 1.4, 1.0, 0.1), 60.0)
		var ol := OmniLight3D.new()
		ol.light_color = tint
		ol.light_energy = 0.35
		ol.omni_range = 4.0
		ol.position = at + (w.out as Vector3) * 0.6
		ol.distance_fade_enabled = true
		ol.distance_fade_begin = 40.0
		z._decor.add_child(ol)
	# Chains hanging from the roof.
	for i in int(12 * Zone.DENSITY):
		var p := _spot(0.7)
		if p == Vector3.INF:
			continue
		var top := z.roof_height(p.x, p.z)
		if top - p.y < 3.0 or top > p.y + 20.0:
			continue
		var st := MeshLib.begin()
		var drop := minf(top - p.y - 1.2, rng.randf_range(1.5, 4.0))
		var links := int(drop / 0.12)
		for k in links:
			var q := Vector3(p.x, top - k * 0.12, p.z)
			var b := Basis(Vector3.UP, (PI * 0.5) * (k % 2))
			MeshLib.tube_into(st, [q + b * Vector3(0.04, 0, 0), q + b * Vector3(0.04, -0.13, 0)], [0.012, 0.012], 4, Color(0.32, 0.26, 0.2), Color(0.32, 0.26, 0.2))
			MeshLib.tube_into(st, [q + b * Vector3(-0.04, 0, 0), q + b * Vector3(-0.04, -0.13, 0)], [0.012, 0.012], 4, Color(0.32, 0.26, 0.2), Color(0.32, 0.26, 0.2))
		var hook := Vector3(p.x, top - links * 0.12, p.z)
		MeshLib.tube_into(st, [hook, hook - Vector3(0, 0.15, 0), hook + Vector3(0.1, -0.25, 0), hook + Vector3(0.14, -0.12, 0)], [0.025, 0.025, 0.022, 0.015], 5, Color(0.3, 0.24, 0.18), Color(0.3, 0.24, 0.18))
		_add(st, BuildKit.smooth(Color(0.32, 0.26, 0.2)), 50.0)


## An ore cart on its side: a tapering tub on a frame with four wheels.
func _cart(st: SurfaceTool, p: Vector3) -> void:
	var b := Basis(Vector3.UP, rng.randf() * TAU)
	var tipped := rng.randf() < 0.55
	if tipped:
		b = b * Basis(Vector3.FORWARD, PI * 0.5 * (1.0 if rng.randf() < 0.5 else -1.0))
	var iron := Color(0.36, 0.27, 0.2)
	var c := p + Vector3(0, 0.55 if tipped else 0.65, 0)
	var tf := Transform3D(b, c)
	# Tub: four side plates leaning outwards and a floor.
	MeshLib.box_into(st, tf * Vector3(0, -0.28, 0), Vector3(0.5, 0.03, 0.34), iron.darkened(0.2), b)
	for s in [-1.0, 1.0]:
		MeshLib.box_into(st, tf * Vector3(0, 0.02, s * 0.4), Vector3(0.62, 0.3, 0.025), iron, b * Basis(Vector3.RIGHT, s * 0.22))
		MeshLib.box_into(st, tf * Vector3(s * 0.6, 0.02, 0), Vector3(0.025, 0.3, 0.42), iron.darkened(0.1), b * Basis(Vector3.FORWARD, -s * 0.2))
	# Rim.
	for s in [-1.0, 1.0]:
		MeshLib.tube_into(st, [tf * Vector3(-0.68, 0.33, s * 0.47), tf * Vector3(0.68, 0.33, s * 0.47)], [0.025, 0.025], 5, iron.lightened(0.1), iron)
	# Axles and wheels.
	for sx in [-0.35, 0.35]:
		MeshLib.tube_into(st, [tf * Vector3(sx, -0.42, -0.42), tf * Vector3(sx, -0.42, 0.42)], [0.03, 0.03], 5, iron.darkened(0.3), iron.darkened(0.3))
		for sz in [-0.4, 0.4]:
			var wc := tf * Vector3(sx, -0.42, sz)
			var ring: Array = []
			var radii: Array = []
			for k in 13:
				var a := TAU * k / 12.0
				ring.append(wc + b * Vector3(cos(a) * 0.16, sin(a) * 0.16, 0))
				radii.append(0.03)
			MeshLib.tube_into(st, ring, radii, 4, iron.darkened(0.25), iron.darkened(0.25))
			MeshLib.sphere_into(st, wc, Vector3(0.05, 0.05, 0.04), iron, 5, 3)
	# Spilled ore.
	var spill := p + b.z * 0.0 + Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))
	for k in rng.randi_range(5, 10):
		var q := spill + Vector3(rng.randf_range(-0.7, 0.7), 0, rng.randf_range(-0.7, 0.7))
		q.y = z.floor_height(q.x, q.z) + 0.03
		var s := rng.randf_range(0.06, 0.15)
		MeshLib.sphere_into(st, q, Vector3(s, s * 0.7, s), Color(0.25, 0.22, 0.2).lerp(Color(0.6, 0.45, 0.2), rng.randf() * 0.4), 5, 3)


# ---------------------------------------------------------------- Zone 4

func _abyss() -> void:
	# Meadows of sea pens and glass sponges, with brittle stars between them.
	for g in int(24 * Zone.DENSITY):
		var c := _spot(0.85)
		if c == Vector3.INF:
			continue
		var st := MeshLib.begin()
		var fins := MeshLib.begin()
		var glass := MeshLib.begin()
		for i in rng.randi_range(6, 14):
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf()) * 3.0
			var q := c + Vector3(cos(a) * r, 0, sin(a) * r)
			q.y = z.floor_height(q.x, q.z)
			if rng.randf() < 0.6:
				_sea_pen(st, fins, q, rng.randf_range(0.4, 1.1))
			else:
				_glass_sponge(glass, q, rng.randf_range(0.4, 1.0))
		for i in rng.randi_range(4, 10):
			var q2 := c + Vector3(rng.randf_range(-3.0, 3.0), 0, rng.randf_range(-3.0, 3.0))
			q2.y = z.floor_height(q2.x, q2.z)
			_brittle_star(st, q2, rng.randf_range(0.8, 1.6), Color(0.85, 0.45, 0.4))
		_add(st, SeaLife.reef_mat(0.3), 60.0)
		_add(fins, BuildKit.mat(Color(1.0, 0.55, 0.35), 0.5, 1.0, 0.1), 60.0)
		_add(glass, BuildKit.mat(Color(0.75, 0.9, 1.0), 0.35, 0.55, 0.0), 60.0)
	# Siphonophores: long strings of glowing bells hanging in the dark.
	for i in int(9 * Zone.DENSITY):
		var p := _spot(0.6)
		if p == Vector3.INF:
			continue
		var top := minf(z.roof_height(p.x, p.z) - 3.0, p.y + 22.0)
		if top < p.y + 8.0:
			continue
		var h := Siphonophore.new()
		h.length = rng.randf_range(6.0, 14.0)
		h.seed_value = rng.randi()
		h.position = Vector3(p.x, rng.randf_range(p.y + 6.0, top), p.z)
		z._decor.add_child(h)


## A sea pen: a stalk with a feather of polyp leaves glowing faintly orange.
func _sea_pen(st: SurfaceTool, fins: SurfaceTool, p: Vector3, h: float) -> void:
	var lean := Vector3(rng.randf_range(-0.15, 0.15), 1.0, rng.randf_range(-0.15, 0.15)).normalized()
	var top := p + lean * h
	MeshLib.tube_into(st, [p - Vector3(0, 0.05, 0), p + lean * h * 0.5, top], [0.025, 0.02, 0.012], 5, Color(0.6, 0.3, 0.2), Color(0.85, 0.5, 0.3))
	var side := lean.cross(Vector3.FORWARD).normalized()
	var n := 7
	for k in n:
		var t := 0.35 + 0.6 * k / float(n - 1)
		var q := p + lean * h * t
		var leaf := h * 0.16 * sin(PI * (0.15 + 0.85 * (1.0 - t)) + 0.3)
		for s in [-1.0, 1.0]:
			var tip: Vector3 = q + side * s * leaf + lean * leaf * 0.6
			MeshLib.fin_into(fins, [q, q + lean * h * 0.07, tip], Color(1.0, 0.6, 0.35), Color(1.0, 0.85, 0.6))


## A glass sponge: a pale translucent vase with lattice rings.
func _glass_sponge(st: SurfaceTool, p: Vector3, h: float) -> void:
	var w := h * 0.25
	var pts := [p - Vector3(0, 0.05, 0), p + Vector3(0, h * 0.3, 0), p + Vector3(0, h * 0.7, 0), p + Vector3(0, h, 0)]
	MeshLib.tube_into(st, pts, [w * 0.5, w * 0.9, w * 1.05, w * 1.15], 10, Color(0.8, 0.9, 1.0), Color(0.95, 1.0, 1.0))
	for k in 4:
		var y := h * (0.25 + 0.22 * k)
		var rr := w * (0.8 + 0.1 * k) + 0.02
		MeshLib.tube_into(st, [p + Vector3(0, y - 0.012, 0), p + Vector3(0, y + 0.012, 0)], [rr, rr], 10, Color(1, 1, 1), Color(1, 1, 1))
