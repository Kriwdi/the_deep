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


static func box_into(st: SurfaceTool, c: Vector3, h: Vector3, col: Color, b: Basis = Basis.IDENTITY) -> void:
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
