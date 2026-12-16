class_name Habitat
## Rounded room shells, so no room reads as a box from inside: a barrel
## vault (straight walls up to the spring line, then an elliptic arch to the
## crown) running along local Z, closed at both ends by bulkheads that
## follow the same outline. The front bulkhead can leave a doorway open at
## the bottom (the way in from the water). Drawn double-sided with a
## triplanar material, with a matching trimesh collider (a smooth wall,
## nothing to snag on). Ribs follow the outline every few metres.


## The outline from the bottom of the left wall, over the arch, down to the
## bottom of the right wall (x, y).
static func outline(hx: float, bottom: float, spring: float, crown: float, arc_steps: int = 14) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.append(Vector2(-hx, bottom))
	var ry := maxf(0.1, crown - spring)
	for i in arc_steps + 1:
		var a := PI - PI * float(i) / arc_steps
		pts.append(Vector2(hx * cos(a), spring + ry * sin(a)))
	pts.append(Vector2(hx, bottom))
	return pts


## Height of the vault's inner surface over x (for hanging lamps and the like).
static func ceil_at(x: float, hx: float, spring: float, crown: float) -> float:
	var k := clampf(absf(x) / hx, 0.0, 1.0)
	return spring + (crown - spring) * sqrt(1.0 - k * k)


## Builds the shell under `parent`. `door` (x0, y0, width, height in the
## outline's plane) is cut out of the front (z1) bulkhead; pass a zero-size
## Rect2 for none. Returns the MeshInstance3D (named "Hull").
static func build(parent: Node3D, hx: float, z0: float, z1: float, bottom: float, spring: float, crown: float,
		mat: Material, door: Rect2 = Rect2(), rib_col: Color = Color(0.2, 0.3, 0.34), rib_every: float = 2.6,
		rib_from: float = -INF) -> MeshInstance3D:
	if rib_from == -INF:
		rib_from = bottom
	var o := outline(hx, bottom, spring, crown)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	# The barrel: one strip per outline segment, cut into lengths along Z so
	# lights shade it smoothly.
	var nz := maxi(1, int(ceil((z1 - z0) / 2.0)))
	for i in o.size() - 1:
		var a := o[i]
		var b := o[i + 1]
		var na := _inward(o, i)
		var nb := _inward(o, i + 1)
		for k in nz:
			var za := lerpf(z0, z1, float(k) / nz)
			var zb := lerpf(z0, z1, float(k + 1) / nz)
			var q := [Vector3(a.x, a.y, za), Vector3(b.x, b.y, za), Vector3(b.x, b.y, zb), Vector3(a.x, a.y, zb)]
			var n := [Vector3(na.x, na.y, 0), Vector3(nb.x, nb.y, 0), Vector3(nb.x, nb.y, 0), Vector3(na.x, na.y, 0)]
			# Front faces (clockwise in Godot) must look into the room, the
			# way the normals point, or the inside renders as a dark back face.
			var order := [0, 1, 2, 0, 2, 3]
			if ((q[1] as Vector3) - q[0]).cross((q[2] as Vector3) - q[0]).dot(n[0]) > 0.0:
				order = [0, 2, 1, 0, 3, 2]
			for idx in order:
				st.set_normal(n[idx])
				st.set_uv(Vector2(q[idx].z, q[idx].y) * 0.25)
				st.add_vertex(q[idx])
				faces.append(q[idx])
	# Bulkheads at both ends.
	_cap(st, faces, o, bottom, z0, 1.0, Rect2())
	_cap(st, faces, o, bottom, z1, -1.0, door)
	var mi := MeshInstance3D.new()
	mi.name = "Hull"
	mi.mesh = st.commit()
	var m := mat.duplicate() as Material
	if m is BaseMaterial3D:
		(m as BaseMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	parent.add_child(mi)
	var body := StaticBody3D.new()
	body.name = "HullBody"
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)
	# Ribs: frames round the outline, a little inside the skin.
	var rb := MeshLib.begin()
	var z := z0 + rib_every * 0.5
	while z < z1 - 0.3:
		var ring: Array = [Vector3(-hx + 0.12, rib_from, z)]
		var rr: Array = [0.11]
		for i in range(1, o.size() - 1):
			var p := o[i] + _inward(o, i) * 0.12
			ring.append(Vector3(p.x, p.y, z))
			rr.append(0.11)
		ring.append(Vector3(hx - 0.12, rib_from, z))
		rr.append(0.11)
		MeshLib.tube_into(rb, ring, rr, 6, rib_col, rib_col.lightened(0.15), false)
		z += rib_every
	var ribs := MeshInstance3D.new()
	ribs.name = "Ribs"
	ribs.mesh = MeshLib.finish(rb, true)
	ribs.material_override = SeaLife.textured_mat("metal_plate", "", 0.8, 0.4, 0.4)
	parent.add_child(ribs)
	return mi


## Inward normal (towards the room) at outline point i.
static func _inward(o: PackedVector2Array, i: int) -> Vector2:
	var a := o[maxi(0, i - 1)]
	var b := o[mini(o.size() - 1, i + 1)]
	var d := (b - a).normalized()
	return Vector2(d.y, -d.x)


## A flat bulkhead filling the outline at z (facing `dir` along Z), with an
## optional doorway cut out of its bottom edge.
static func _cap(st: SurfaceTool, faces: PackedVector3Array, o: PackedVector2Array, bottom: float, z: float, dir: float, door: Rect2) -> void:
	var poly := PackedVector2Array(o)
	if door.size.x > 0.0:
		var x0 := door.position.x
		var x1 := door.position.x + door.size.x
		var top := door.position.y + door.size.y
		poly.append(Vector2(x1, bottom))
		poly.append(Vector2(x1, top))
		poly.append(Vector2(x0, top))
		poly.append(Vector2(x0, bottom))
	var tri := Geometry2D.triangulate_polygon(poly)
	var nrm := Vector3(0, 0, dir)
	for t in range(0, tri.size() - 2, 3):
		var a := Vector3(poly[tri[t]].x, poly[tri[t]].y, z)
		var b := Vector3(poly[tri[t + 1]].x, poly[tri[t + 1]].y, z)
		var c := Vector3(poly[tri[t + 2]].x, poly[tri[t + 2]].y, z)
		if (b - a).cross(c - a).dot(nrm) > 0.0:  # clockwise towards the room
			var sw := tri[t + 1]
			tri[t + 1] = tri[t + 2]
			tri[t + 2] = sw
	for idx in tri:
		var p := poly[idx]
		var v := Vector3(p.x, p.y, z)
		st.set_normal(Vector3(0, 0, dir))
		st.set_uv(Vector2(p.x, p.y) * 0.25)
		st.add_vertex(v)
		faces.append(v)
