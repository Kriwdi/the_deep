class_name RockRoof
extends Node3D
## A rock ceiling over deep water, so a deep area has no surface to swim up
## to (and no land to walk across over the caves). It is only built where
## the terrain is lower than the roof, so it meets the canyon walls and
## seals the water in. Craggy and hung with short stalactites; solid from
## below. Zone 2 is roofed over entirely (the wrecks lie under a vast
## overhang of the continental shelf); in Zone 1 only the Deep Cenote is,
## so the tunnels are the only way in.

const STEP := 2.5
const CHUNK := 24  # cells per chunk side

var zone: Zone
## World-space area to cover (x, z, width, depth).
var area := Rect2()
## Optional disc mask (x, z, radius); zero radius = the whole area.
var disc := Vector3.ZERO
## Mean roof height and how much it varies.
var base_y := -30.0
var relief := 5.0
## Zone 3: the roof follows the carved floor at the layout's headroom
## instead of a fixed height (low passages, tall caverns).
var follow := false
## Spots where the roof is pushed up (x, z, radius, min height): air pockets.
var lifts: Array[Vector4] = []
## Share of cells that grow a stalactite.
var tip_chance := 0.05
var color := Color(0.42, 0.4, 0.38)
var tip_len := Vector2(0.8, 2.6)  # stalactite (or icicle) lengths

var _noise := FastNoiseLite.new()
var _crag := FastNoiseLite.new()


func height(x: float, z: float) -> float:
	var h: float
	if follow:
		var room := zone.layout.headroom(x, z)
		h = -zone.layout.carved_depth(x, z) + room + _noise.get_noise_2d(x, z) * relief * clampf(room / 10.0, 0.5, 2.0)
		h -= maxf(0.0, _crag.get_noise_2d(x, z)) * minf(4.0, room * 0.25)
		# Away from the passages the roof rests on the land (the temple's
		# land lies deep: no hollow between it and a roof up at the sea).
		h = minf(h, zone.layout.land_height(x, z) - 2.0)
	else:
		h = base_y + _noise.get_noise_2d(x, z) * relief
		h -= maxf(0.0, _crag.get_noise_2d(x, z)) * 4.0  # hanging ribs and knobs
	for l in lifts:
		var d := Vector2(x, z).distance_to(Vector2(l.x, l.y))
		if d < l.z * 1.6:
			h = maxf(h, lerpf(l.w, h, smoothstep(l.z, l.z * 1.6, d)))
	if disc.z > 0.0:
		# A dome: higher in the middle of the disc.
		var r := Vector2(x, z).distance_to(Vector2(disc.x, disc.y)) / disc.z
		h += (1.0 - clampf(r, 0.0, 1.0)) * relief * 1.2
	return h


func _near_lift(x: float, z: float) -> bool:
	for l in lifts:
		if Vector2(x, z).distance_to(Vector2(l.x, l.y)) < l.z * 1.7:
			return true
	return false


func covers(x: float, z: float) -> bool:
	return area.has_point(Vector2(x, z)) and _needed(x, z)


func _needed(x: float, z: float) -> bool:
	if disc.z > 0.0 and Vector2(x, z).distance_to(Vector2(disc.x, disc.y)) > disc.z:
		return false
	return zone.ground_height(x, z) < height(x, z) + 1.5


func _ready() -> void:
	_noise.seed = zone.seed_value + 911
	_noise.frequency = 0.012
	_noise.fractal_octaves = 4
	_crag.seed = zone.seed_value + 912
	_crag.frequency = 0.06
	_crag.fractal_octaves = 2
	var nx := int(area.size.x / STEP) + 1
	var nz := int(area.size.y / STEP) + 1
	# Which cells are needed (with a one-cell margin so it overlaps the walls).
	var need := PackedByteArray()
	need.resize(nx * nz)
	for iz in nz:
		for ix in nx:
			var x := area.position.x + ix * STEP
			var z := area.position.y + iz * STEP
			need[iz * nx + ix] = 1 if _needed(x, z) else 0
	var grow := need.duplicate()
	for iz in nz:
		for ix in nx:
			if need[iz * nx + ix] == 0:
				continue
			for dz in range(-2, 3):
				for dx in range(-2, 3):
					var jx := ix + dx
					var jz := iz + dz
					if jx >= 0 and jz >= 0 and jx < nx and jz < nz:
						grow[jz * nx + jx] = 1
	var mat := Zone.terrain_material()
	for cz in range(0, nz - 1, CHUNK):
		for cx in range(0, nx - 1, CHUNK):
			_chunk(cx, cz, mini(cx + CHUNK, nx - 1), mini(cz + CHUNK, nz - 1), nx, grow, mat)


func _chunk(x0: int, z0: int, x1: int, z1: int, nx: int, grow: PackedByteArray, mat: Material) -> void:
	var st := MeshLib.begin()
	var faces := PackedVector3Array()
	var any := false
	var col := color
	var rng := RandomNumberGenerator.new()
	rng.seed = zone.seed_value * 31 + x0 * 977 + z0
	var tips: Array = []
	for iz in range(z0, z1):
		for ix in range(x0, x1):
			if grow[iz * nx + ix] == 0:
				continue
			any = true
			var xa := area.position.x + ix * STEP
			var za := area.position.y + iz * STEP
			var p00 := Vector3(xa, height(xa, za), za)
			var p10 := Vector3(xa + STEP, height(xa + STEP, za), za)
			var p01 := Vector3(xa, height(xa, za + STEP), za + STEP)
			var p11 := Vector3(xa + STEP, height(xa + STEP, za + STEP), za + STEP)
			# Wound to face down.
			for tri in [[p00, p01, p10], [p10, p01, p11]]:
				for v in tri:
					var ref := base_y
					if follow:
						ref = -zone.layout.carved_depth(v.x, v.z) + zone.layout.headroom(v.x, v.z)
					st.set_color(col.darkened(clampf((v.y - ref) * 0.04, -0.2, 0.3)))
					st.add_vertex(v)
					faces.append(v)
			if rng.randf() < tip_chance and not _near_lift(xa, za):
				tips.append(Vector3(xa + rng.randf() * STEP, 0, za + rng.randf() * STEP))
	if not any:
		return
	# Stalactites: short, so they never close a passage.
	for t in tips:
		var top := Vector3(t.x, height(t.x, t.z) + 0.5, t.z)
		var len := rng.randf_range(tip_len.x, tip_len.y)
		if follow:
			len = minf(len, zone.layout.headroom(t.x, t.z) * 0.22)
		var r := len * rng.randf_range(0.18, 0.28)
		var pts: Array = [top, top + Vector3(rng.randf_range(-0.1, 0.1), -len * 0.5, 0), top + Vector3(rng.randf_range(-0.15, 0.15), -len, rng.randf_range(-0.1, 0.1))]
		MeshLib.tube_into(st, pts, [r, r * 0.55, 0.02], 6, col.darkened(0.1), col.lightened(0.1))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	mi.material_override = mat
	add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
