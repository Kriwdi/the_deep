class_name Bodies
extends RefCounted
## Soft bodies for creatures: a diver swimming into a shark, a turtle or an
## octopus bumps off it instead of passing through. Each body is a short
## chain of spheres along the creature's longest axis, measured from its
## meshes the first time it is needed. The push is a velocity nudge, never a
## collider, so nothing can snag or trap a diver. A skittish animal that is
## bumped darts away (`disturb`). Other divers push softly too.

const DIVER_R := 0.42
const PUSH := 40.0


## Mark `node` as having a body (`scale_r` thins or fattens the spheres).
static func add(node: Node3D, scale_r: float = 1.0) -> void:
	node.add_to_group("bodies")
	node.set_meta("body_scale", scale_r)


## Spheres in the node's local space: [Vector4(x, y, z, r), ...].
static func _shape(node: Node3D) -> Array:
	if node.has_meta("body_pts"):
		return node.get_meta("body_pts")
	var box := AABB()
	var first := true
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.visible:
			continue
		var tr := node.global_transform.affine_inverse() * m.global_transform
		var b := tr * m.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var pts: Array = []
	if not first:
		var sz := box.size
		var axis := 0
		if sz.y > sz[axis]:
			axis = 1
		if sz.z > sz[axis]:
			axis = 2
		var others := [sz.x, sz.y, sz.z]
		others.remove_at(axis)
		var r: float = (float(others[0]) + float(others[1])) * 0.25 * float(node.get_meta("body_scale", 1.0))
		r = maxf(r, 0.08)
		var n := clampi(int(ceil(sz[axis] / maxf(r * 1.5, 0.05))), 1, 6)
		var c := box.get_center()
		for i in n:
			var p := c
			p[axis] = box.position[axis] + sz[axis] * (float(i) + 0.5) / n
			pts.append(Vector4(p.x, p.y, p.z, r))
	node.set_meta("body_pts", pts)
	return pts


## The velocity change that keeps a diver at `pos` out of every body (and
## other divers) this frame. Called by the local diver before it moves.
static func push_for(diver: Node3D, pos: Vector3, delta: float) -> Vector3:
	var dv := Vector3.ZERO
	var tree := diver.get_tree()
	for b in tree.get_nodes_in_group("bodies"):
		var node := b as Node3D
		if node == null or not node.is_visible_in_tree():
			continue
		var gt := node.global_transform
		if gt.origin.distance_squared_to(pos) > 100.0:
			continue
		var sc := gt.basis.get_scale()
		var s := maxf(sc.x, maxf(sc.y, sc.z))
		var hit := false
		for p4: Vector4 in _shape(node):
			var c := gt * Vector3(p4.x, p4.y, p4.z)
			var r := p4.w * s + DIVER_R
			var off := pos - c
			var d := off.length()
			if d < r:
				var dir := off / d if d > 0.001 else Vector3.UP
				dv += dir * (r - d) * PUSH * delta
				hit = true
		if hit and node.has_method("disturb") and not node.get_meta("bumped", false):
			node.set_meta("bumped", true)
			node.disturb(pos, 0.6)
			node.get_tree().create_timer(1.5).timeout.connect(func() -> void:
				if is_instance_valid(node):
					node.set_meta("bumped", false))
	for o in tree.get_nodes_in_group("divers"):
		var other := o as Node3D
		if other == diver or not other.visible or (other as Diver).dead:
			continue
		var off2 := pos - other.global_position
		var d2 := off2.length()
		var rr := DIVER_R * 2.0
		if d2 < rr:
			var dir2 := off2 / d2 if d2 > 0.001 else Vector3.RIGHT
			dv += dir2 * (rr - d2) * PUSH * 0.6 * delta
	return dv.limit_length(1.5)
