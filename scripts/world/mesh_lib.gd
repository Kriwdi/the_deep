class_name MeshLib
## Procedural mesh builders for organic, detailed shapes (all made in code,
## no imported assets). Every builder writes vertex colours so one material
## can show patterns (stripes, plates, moss, bands).

static var _cache: Dictionary = {}


static func cached(key: String, builder: Callable) -> Mesh:
	if not _cache.has(key):
		_cache[key] = builder.call()
	return _cache[key]


static func begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func finish(st: SurfaceTool, smooth: bool = true) -> ArrayMesh:
	if smooth:
		st.index()
	st.generate_normals()
	return st.commit()


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	st.set_color(ca)
	st.add_vertex(a)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_color(cc)
	st.add_vertex(c)


## Lofted body along the Z axis. sections: [z, y_offset, half_width, half_height].
## color_fn(t_along, angle, pos) -> Color. Ends are closed.
static func loft_into(st: SurfaceTool, sections: Array, segs: int, color_fn: Callable,
		xform: Transform3D = Transform3D.IDENTITY) -> void:
	var rings: Array = []
	var cols: Array = []
	var n := sections.size()
	for i in n:
		var s: Array = sections[i]
		var ring: Array[Vector3] = []
		var rc: Array[Color] = []
		for k in segs:
			var a := TAU * k / segs
			var p := Vector3(cos(a) * s[2], s[1] + sin(a) * s[3], s[0])
			ring.append(xform * p)
			rc.append(color_fn.call(float(i) / (n - 1), a, p))
		rings.append(ring)
		cols.append(rc)
	for i in n - 1:
		for k in segs:
			var k2 := (k + 1) % segs
			var a: Vector3 = rings[i][k]
			var b: Vector3 = rings[i][k2]
			var c: Vector3 = rings[i + 1][k]
			var d: Vector3 = rings[i + 1][k2]
			_tri(st, a, c, b, cols[i][k], cols[i + 1][k], cols[i][k2])
			_tri(st, b, c, d, cols[i][k2], cols[i + 1][k], cols[i + 1][k2])
	for end in [0, n - 1]:
		var s: Array = sections[end]
		var centre := xform * Vector3(0, s[1], s[0])
		var cc: Color = cols[end][0]
		for k in segs:
			var k2 := (k + 1) % segs
			if end == 0:
				_tri(st, centre, rings[end][k], rings[end][k2], cc, cols[end][k], cols[end][k2])
			else:
				_tri(st, centre, rings[end][k2], rings[end][k], cc, cols[end][k2], cols[end][k])


## Tube along a polyline with parallel-transport frames.
static func tube_into(st: SurfaceTool, pts: Array, radii: Array, segs: int, col_a: Color,
		col_b: Color = Color(-1, 0, 0), cap: bool = true) -> void:
	if col_b.r < 0.0:
		col_b = col_a
	var n := pts.size()
	if n < 2:
		return
	var tangent: Vector3 = (pts[1] - pts[0]).normalized()
	var normal := tangent.cross(Vector3.UP if absf(tangent.y) < 0.9 else Vector3.RIGHT).normalized()
	var rings: Array = []
	for i in n:
		var t: Vector3
		if i == 0:
			t = (pts[1] - pts[0]).normalized()
		elif i == n - 1:
			t = (pts[i] - pts[i - 1]).normalized()
		else:
			t = (pts[i + 1] - pts[i - 1]).normalized()
		normal = (normal - t * normal.dot(t)).normalized()
		var bin := t.cross(normal)
		var ring: Array[Vector3] = []
		for k in segs:
			var a := TAU * k / segs
			ring.append(pts[i] + (normal * cos(a) + bin * sin(a)) * float(radii[i]))
		rings.append(ring)
	for i in n - 1:
		var ca := col_a.lerp(col_b, float(i) / (n - 1))
		var cb := col_a.lerp(col_b, float(i + 1) / (n - 1))
		for k in segs:
			var k2 := (k + 1) % segs
			_tri(st, rings[i][k], rings[i][k2], rings[i + 1][k], ca, ca, cb)
			_tri(st, rings[i][k2], rings[i + 1][k2], rings[i + 1][k], ca, cb, cb)
	if cap:
		var tip: Vector3 = pts[n - 1] + (pts[n - 1] - pts[n - 2]).normalized() * float(radii[n - 1]) * 0.8
		for k in segs:
			_tri(st, rings[n - 1][k], rings[n - 1][(k + 1) % segs], tip, col_b, col_b, col_b)


static func sphere_into(st: SurfaceTool, c: Vector3, r: Vector3, col: Color, segs: int = 8, rings: int = 5) -> void:
	for j in rings:
		var a0 := PI * j / rings - PI / 2
		var a1 := PI * (j + 1) / rings - PI / 2
		for k in segs:
			var b0 := TAU * k / segs
			var b1 := TAU * (k + 1) / segs
			var p00 := c + Vector3(cos(a0) * cos(b0), sin(a0), cos(a0) * sin(b0)) * r
			var p01 := c + Vector3(cos(a0) * cos(b1), sin(a0), cos(a0) * sin(b1)) * r
			var p10 := c + Vector3(cos(a1) * cos(b0), sin(a1), cos(a1) * sin(b0)) * r
			var p11 := c + Vector3(cos(a1) * cos(b1), sin(a1), cos(a1) * sin(b1)) * r
			_tri(st, p00, p11, p01, col, col, col)
			_tri(st, p00, p10, p11, col, col, col)


## Flat double-sided polygon (fan from the first point).
static func fin_into(st: SurfaceTool, pts: Array, col: Color, edge: Color = Color(-1, 0, 0)) -> void:
	if edge.r < 0.0:
		edge = col
	for i in range(1, pts.size() - 1):
		_tri(st, pts[0], pts[i], pts[i + 1], col, edge, edge)
		_tri(st, pts[0], pts[i + 1], pts[i], col, edge, edge)


## A low, irregular blob lying on the floor (a pool, a mat, a puddle of
## ice): a wavy outline instead of a polygon, domed to `h` in the middle.
## `seed` shapes the outline; `edge` tints the rim.
static func puddle_into(st: SurfaceTool, c: Vector3, rx: float, rz: float, h: float, col: Color, seed: float,
		edge: Color = Color(-1, 0, 0), segs: int = 24) -> void:
	if edge.r < 0.0:
		edge = col
	var outer: Array[Vector3] = []
	var inner: Array[Vector3] = []
	for k in segs:
		var a := TAU * k / segs
		var w := 1.0 + 0.18 * sin(a * 3.0 + seed) + 0.1 * sin(a * 5.0 + seed * 2.3) + 0.06 * sin(a * 9.0 + seed * 0.7)
		outer.append(c + Vector3(cos(a) * rx * w, 0.0, sin(a) * rz * w))
		inner.append(c + Vector3(cos(a) * rx * w * 0.6, h * 0.8, sin(a) * rz * w * 0.6))
	var top := c + Vector3(0, h, 0)
	for k in segs:
		var n := (k + 1) % segs
		_tri(st, top, inner[k], inner[n], col, col, col)
		_tri(st, inner[k], outer[k], outer[n], col, edge, edge)
		_tri(st, inner[k], outer[n], inner[n], col, edge, col)


## A box with chamfered edges and corners (never a raw cube): the bevel is a
## fifth of the smallest half extent, at most 0.25 m. Finished smooth, the
## chamfers shade as rounded edges.
static func box_into(st: SurfaceTool, c: Vector3, h: Vector3, col: Color, b: Basis = Basis.IDENTITY) -> void:
	var e := minf(minf(h.x, minf(h.y, h.z)) * 0.2, 0.25)
	if e < 0.004:
		_raw_box_into(st, c, h, col, b)
		return
	var hi := h - Vector3(e, e, e)
	# vtx(axis, s): on the face of `axis`, at the corner of signs s.
	var vtx := func(axis: int, s: Vector3) -> Vector3:
		var q := Vector3(s.x * hi.x, s.y * hi.y, s.z * hi.z)
		q[axis] = s[axis] * h[axis]
		return q
	var poly := func(pts: Array, out: Vector3) -> void:
		var a: Vector3 = pts[0]
		if ((pts[1] as Vector3) - a).cross((pts[2] as Vector3) - a).dot(out) > 0.0:
			pts.reverse()
		for i in range(1, pts.size() - 1):
			_tri(st, c + b * pts[0], c + b * pts[i], c + b * pts[i + 1], col, col, col)
	var signs := [-1.0, 1.0]
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for sa in signs:
			# Face.
			# Face: an inner panel and a flat border ring, so the smoothed
			# chamfer normals only tint the border, never the whole face.
			var outer := []
			var inner := []
			for k in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var s := Vector3.ZERO
				s[axis] = sa
				s[u] = k[0]
				s[v] = k[1]
				var q: Vector3 = vtx.call(axis, s)
				outer.append(q)
				q[u] = k[0] * maxf(hi[u] - e, 0.0)
				q[v] = k[1] * maxf(hi[v] - e, 0.0)
				inner.append(q)
			var out := Vector3.ZERO
			out[axis] = sa
			poly.call(inner.duplicate(), out)
			for k in 4:
				var k2 := (k + 1) % 4
				poly.call([outer[k], outer[k2], inner[k2], inner[k]], out)
		# Edge strips running along `axis`, between the faces of u and v.
		for su in signs:
			for sv in signs:
				var s0 := Vector3.ZERO
				s0[axis] = -1.0
				s0[u] = su
				s0[v] = sv
				var s1 := s0
				s1[axis] = 1.0
				var out := Vector3.ZERO
				out[u] = su
				out[v] = sv
				poly.call([vtx.call(u, s0), vtx.call(u, s1), vtx.call(v, s1), vtx.call(v, s0)], out)
	# Corner triangles.
	for sx in signs:
		for sy in signs:
			for sz in signs:
				var s := Vector3(sx, sy, sz)
				poly.call([vtx.call(0, s), vtx.call(1, s), vtx.call(2, s)], s)


static func _raw_box_into(st: SurfaceTool, c: Vector3, h: Vector3, col: Color, b: Basis = Basis.IDENTITY) -> void:
	var v := []
	for i in 8:
		v.append(c + b * Vector3(h.x * (1 if i & 1 else -1), h.y * (1 if i & 2 else -1), h.z * (1 if i & 4 else -1)))
	for f in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		_tri(st, v[f[0]], v[f[1]], v[f[2]], col, col, col)
		_tri(st, v[f[0]], v[f[2]], v[f[3]], col, col, col)


## Faceted, noise-displaced rock with moss on top and dark crevices.
static func rock(variant: int, base: Color, moss: Color) -> ArrayMesh:
	return cached("rock%d|%s|%s" % [variant, base.to_html(), moss.to_html()], func() -> ArrayMesh:
		var noise := FastNoiseLite.new()
		noise.seed = variant * 31 + 7
		noise.frequency = 1.4
		var sm := SphereMesh.new()
		sm.radial_segments = 14
		sm.rings = 9
		var arr := sm.get_mesh_arrays()
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var squash := 0.55 + 0.35 * fposmod(variant * 0.37, 1.0)
		for i in verts.size():
			var p := verts[i].normalized()
			var d := 1.0 + noise.get_noise_3dv(p) * 0.35 + noise.get_noise_3dv(p * 3.0) * 0.1
			verts[i] = Vector3(p.x * d, p.y * d * squash, p.z * d) * 2.0
		var st := begin()
		for t in range(0, idx.size(), 3):
			var a := verts[idx[t]]
			var b := verts[idx[t + 1]]
			var c := verts[idx[t + 2]]
			var nrm := (b - a).cross(c - a).normalized()
			if nrm.dot(a + b + c) < 0.0:
				nrm = -nrm
			var cen := (a + b + c) / 3.0
			var col := base * (0.85 + 0.25 * noise.get_noise_3dv(cen * 0.7))
			col = col.lerp(moss, smoothstep(0.55, 0.9, nrm.y) * (0.5 + 0.5 * noise.get_noise_3dv(cen * 2.0 + Vector3(5, 5, 5))))
			if cen.y < -0.2:
				col = col.darkened(0.25)
			_tri(st, a, b, c, col, col, col)
		return finish(st, false))


## A box with rounded edges and corners (radius `r`), so blocks catch the
## light on their edges instead of reading as raw cubes. Normals are exact;
## UVs are a box projection in metres. Cached per size.
static func rounded_box(size: Vector3, r: float, segs: int = 3) -> ArrayMesh:
	var h := size * 0.5
	r = clampf(r, 0.0005, minf(h.x, minf(h.y, h.z)) * 0.95)
	var key := "rbox_%.3f_%.3f_%.3f_%.3f_%d" % [size.x, size.y, size.z, r, segs]
	return cached(key, func() -> ArrayMesh:
		var inner := h - Vector3.ONE * r
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Sample values along one axis: the rounded run at each end, flat between.
		var axis_vals := func(ha: float, ia: float) -> Array:
			var v := []
			for k in segs:
				v.append(-(ia + (ha - ia) * (1.0 - float(k) / segs)))
			v.append(-ia)
			v.append(ia)
			for k in segs:
				v.append(ia + (ha - ia) * float(k + 1) / segs)
			return v
		var vals := [axis_vals.call(h.x, inner.x), axis_vals.call(h.y, inner.y), axis_vals.call(h.z, inner.z)]
		for axis in 3:
			for sgn in [-1.0, 1.0]:
				var ua := (axis + 1) % 3
				var va := (axis + 2) % 3
				var us: Array = vals[ua]
				var vs: Array = vals[va]
				var grid := []
				for i in us.size():
					var row := []
					for j in vs.size():
						var q := Vector3.ZERO
						q[axis] = h[axis] * sgn
						q[ua] = us[i]
						q[va] = vs[j]
						var c := q.clamp(-inner, inner)
						var d := q - c
						var n := d.normalized() if d.length() > 0.00001 else Vector3.ZERO
						if n == Vector3.ZERO:
							n[axis] = sgn
						row.append([c + n * r, n])
					grid.append(row)
				var face_n := Vector3.ZERO
				face_n[axis] = sgn
				for i in us.size() - 1:
					for j in vs.size() - 1:
						var quad := [grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]]
						for tri in [[0, 1, 2], [0, 2, 3]]:
							var a: Array = quad[tri[0]]
							var b: Array = quad[tri[1]]
							var cc: Array = quad[tri[2]]
							var order := [a, b, cc]
							# Godot draws clockwise faces as the front.
							if ((b[0] as Vector3) - a[0]).cross((cc[0] as Vector3) - a[0]).dot(face_n) > 0.0:
								order = [a, cc, b]
							for vtx in order:
								var p: Vector3 = vtx[0]
								var nn: Vector3 = vtx[1]
								st.set_normal(nn)
								var an := nn.abs()
								if an.x >= an.y and an.x >= an.z:
									st.set_uv(Vector2(p.z, -p.y))
								elif an.y >= an.z:
									st.set_uv(Vector2(p.x, p.z))
								else:
									st.set_uv(Vector2(p.x, -p.y))
								st.add_vertex(p)
		st.generate_tangents()
		var out := st.commit()
		out.resource_name = "rbox"
		return out)


## A rounded box added to `st` (vertex-coloured), for props built in one mesh.
static func rounded_box_into(st: SurfaceTool, c: Vector3, h: Vector3, r: float, col: Color, b: Basis = Basis.IDENTITY) -> void:
	var src := rounded_box(h * 2.0, r)
	var vs: PackedVector3Array = src.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for i in range(0, vs.size() - 2, 3):
		_tri(st, c + b * vs[i], c + b * vs[i + 1], c + b * vs[i + 2], col, col, col)
