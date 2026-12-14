class_name Caves
extends RefCounted
## Real 3D caves that a heightfield cannot express: tunnels (noisy tubes
## along a spline, flared at the mouths) and chambers (noisy ellipsoids).
## Their walls are seen from the inside and collide from both sides.
##
## Where caves meet each other or the terrain, the other surface's triangles
## that lie fully inside a cave's guaranteed-open core are removed, so the
## passages join up without walls across them and without gaps.

const NOISE_AMP := 0.2
const FLATTEN := 0.85   # the floor is pressed flatter, never below this
const SEGS := 22
const RING_STEP := 1.1

var tubes: Array[Dictionary] = []  # {pts: PackedVector3Array, r: PackedFloat32Array, aabb: AABB}
var blobs: Array[Dictionary] = []  # {c: Vector3, r: Vector3}
var max_y := -INF
var _noise := FastNoiseLite.new()


func _init(seed_value: int) -> void:
	_noise.seed = seed_value + 909
	_noise.frequency = 0.16
	_noise.fractal_octaves = 3


## ctrl: world-space control points; the tube is smoothed through them.
func add_tube(ctrl: Array[Vector3], radius: float, flare: float = 1.55) -> void:
	var pts := PackedVector3Array()
	for i in ctrl.size() - 1:
		var p0: Vector3 = ctrl[maxi(i - 1, 0)]
		var p1: Vector3 = ctrl[i]
		var p2: Vector3 = ctrl[i + 1]
		var p3: Vector3 = ctrl[mini(i + 2, ctrl.size() - 1)]
		var steps := maxi(2, int(p1.distance_to(p2) / RING_STEP))
		for s in steps:
			pts.append(_catmull(p0, p1, p2, p3, float(s) / steps))
	pts.append(ctrl[-1])
	var length := 0.0
	var along := PackedFloat32Array()
	for i in pts.size():
		if i > 0:
			length += pts[i].distance_to(pts[i - 1])
		along.append(length)
	var radii := PackedFloat32Array()
	var box := AABB(pts[0], Vector3.ZERO)
	for i in pts.size():
		var m := minf(along[i], length - along[i])
		var r := radius * (1.0 + (flare - 1.0) * (1.0 - smoothstep(0.0, 5.0, m)))
		radii.append(r)
		box = box.expand(pts[i] + Vector3.ONE * r * 1.3).expand(pts[i] - Vector3.ONE * r * 1.3)
	tubes.append({"pts": pts, "r": radii, "aabb": box})
	max_y = maxf(max_y, box.end.y)


func add_blob(c: Vector3, r: Vector3) -> void:
	blobs.append({"c": c, "r": r})
	max_y = maxf(max_y, c.y + r.y * 1.3)


static func _catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


# ---------------------------------------------------------------- queries

const BLOB_CORE := (1.0 - NOISE_AMP) * 0.96
# Tube cross-section (see tube_faces): 1.12 r wide, 0.95 r up, and the floor
# pressed up to about 0.64 r; times the smallest noise scale.
const CORE_SIDE := 1.12 * (1.0 - NOISE_AMP) * 0.95
const CORE_UP := 0.95 * (1.0 - NOISE_AMP) * 0.95
const CORE_DOWN := 0.6 * (1.0 - NOISE_AMP) * 0.95


## True inside the open core of any cave (except the one being skipped).
func inside(p: Vector3, skip_tube: int = -1, skip_blob: int = -1) -> bool:
	if p.y > max_y:
		return false
	for bi in blobs.size():
		if bi == skip_blob:
			continue
		var b := blobs[bi]
		if ((p - b.c) / b.r).length() < BLOB_CORE:
			return true
	for ti in tubes.size():
		if ti == skip_tube:
			continue
		var t := tubes[ti]
		if not (t.aabb as AABB).has_point(p):
			continue
		var pts: PackedVector3Array = t.pts
		var rs: PackedFloat32Array = t.r
		for i in pts.size() - 1:
			var a := pts[i]
			var ab := pts[i + 1] - a
			var k := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
			if (i == 0 and k <= 0.0) or (i == pts.size() - 2 and k >= 1.0):
				continue  # beyond the open ends
			var o := p - (a + ab * k)
			var r := lerpf(rs[i], rs[i + 1], k)
			var v := o.y / (r * (CORE_UP if o.y > 0.0 else CORE_DOWN))
			var h := sqrt(maxf(0.0, o.length_squared() - o.y * o.y)) / (r * CORE_SIDE)
			if h * h + v * v < 1.0:
				return true
	return false


## Distance from p to the nearest tunnel axis minus its radius (< 0 inside).
func tube_clearance(p: Vector3) -> float:
	var best := INF
	for t in tubes:
		var pts: PackedVector3Array = t.pts
		var rs: PackedFloat32Array = t.r
		for i in pts.size() - 1:
			var a := pts[i]
			var ab := pts[i + 1] - a
			var k := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
			best = minf(best, p.distance_to(a + ab * k) - lerpf(rs[i], rs[i + 1], k))
	return best


## Removes triangles whose three corners all lie inside a cave core.
## faces: flat triangle list. Returns the kept triangles.
func cut(faces: PackedVector3Array, skip_tube: int = -1, skip_blob: int = -1) -> PackedVector3Array:
	var out := PackedVector3Array()
	var cache := {}
	for i in range(0, faces.size(), 3):
		var all_in := true
		for k in 3:
			var v := faces[i + k]
			if not cache.has(v):
				cache[v] = inside(v, skip_tube, skip_blob)
			if not cache[v]:
				all_in = false
				break
		if not all_in:
			out.append(faces[i])
			out.append(faces[i + 1])
			out.append(faces[i + 2])
	return out


# ---------------------------------------------------------------- meshes

func _radius_scale(p: Vector3) -> float:
	return 1.0 + NOISE_AMP * clampf(_noise.get_noise_3dv(p) * 1.6, -1.0, 1.0)


func tube_faces(ti: int) -> PackedVector3Array:
	var t := tubes[ti]
	var pts: PackedVector3Array = t.pts
	var rs: PackedFloat32Array = t.r
	var rings: Array[PackedVector3Array] = []
	for i in pts.size():
		var tan := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := tan.cross(Vector3.UP).normalized()
		if side.length() < 0.1:
			side = Vector3.RIGHT
		var up := side.cross(tan).normalized()
		var ring := PackedVector3Array()
		for j in SEGS:
			var a := TAU * j / SEGS
			var cs := cos(a)
			var sn := sin(a)
			var dir := side * cs * 1.12 + up * sn * 0.95
			if sn < -0.45:
				dir = side * cs * 1.12 + up * lerpf(sn, -0.45, 0.6) * 0.95
			var base := pts[i] + dir * rs[i]
			ring.append(pts[i] + dir * rs[i] * _radius_scale(base))
		rings.append(ring)
	var faces := PackedVector3Array()
	for i in rings.size() - 1:
		for j in SEGS:
			var j2 := (j + 1) % SEGS
			var a := rings[i][j]
			var b := rings[i][j2]
			var c := rings[i + 1][j]
			var d := rings[i + 1][j2]
			faces.append_array([a, c, b, b, c, d])
	return cut(faces, ti, -1)


func blob_faces(bi: int) -> PackedVector3Array:
	var b := blobs[bi]
	var c: Vector3 = b.c
	var r: Vector3 = b.r
	var lat := 16
	var lon := 28
	var grid: Array[PackedVector3Array] = []
	for i in lat + 1:
		var th := PI * i / lat
		var row := PackedVector3Array()
		for j in lon:
			var ph := TAU * j / lon
			var dir := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			var base := c + dir * r
			var sc := _radius_scale(base)
			if dir.y < -0.5:
				sc = minf(sc, lerpf(1.0, FLATTEN, smoothstep(-0.5, -1.0, dir.y)))
			row.append(c + dir * r * sc)
		grid.append(row)
	var faces := PackedVector3Array()
	for i in lat:
		for j in lon:
			var j2 := (j + 1) % lon
			faces.append_array([grid[i][j], grid[i][j2], grid[i + 1][j], grid[i][j2], grid[i + 1][j2], grid[i + 1][j]])
	return cut(faces, -1, bi)


## A renderable, colliding body from a flat triangle list.
static func body_from_faces(faces: PackedVector3Array, material: Material, tint: Callable) -> StaticBody3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in faces:
		st.set_color(tint.call(v))
		st.add_vertex(v)
	st.index()
	st.generate_normals()
	var body := StaticBody3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = material
	body.add_child(mi)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	return body
