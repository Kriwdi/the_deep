class_name SurfaceLife
extends Node3D
## Life around Zone 1's start: gulls circling over the lagoon, a pod of
## dolphins that arcs out of the water now and then, and two channel marker
## buoys rocking on the swell. Motion runs on the shared dive clock so every
## peer sees the animals in the same place.

const GULLS := 6
const DOLPHINS := 3

var span := 26.0          # radius of the dolphins' loop around the anchor
var _gulls: Array = []    # [{node, wing_l, wing_r, r, h, speed, phase}]
var _pod: Array = []      # [{node, offset, phase}]
var _buoys: Array = []    # [{node, phase, base}]
var _pod_root: Node3D


## `rng` is the zone's seeded RNG, so the flock and buoys match on all peers.
func setup(rng: RandomNumberGenerator, buoy_spots: Array) -> void:
	for i in GULLS:
		var g := Node3D.new()
		add_child(g)
		var body := MeshInstance3D.new()
		body.mesh = gull_mesh("body")
		body.material_override = SeaLife.creature_mat(1, {"amp": 0.0, "sheen": 0.15})
		g.add_child(body)
		var wings := []
		for side in [-1.0, 1.0]:
			var pivot := Node3D.new()
			pivot.position = Vector3(side * 0.05, 0.03, -0.02)
			pivot.scale = Vector3(side, 1, 1)
			g.add_child(pivot)
			var w := MeshInstance3D.new()
			w.mesh = gull_mesh("wing")
			w.material_override = body.material_override
			pivot.add_child(w)
			wings.append(pivot)
		if i == 0:
			Logbook.tag(g, "gull")
		_gulls.append({"node": g, "wl": wings[0], "wr": wings[1], "r": rng.randf_range(9.0, 26.0),
				"h": rng.randf_range(7.0, 16.0), "speed": rng.randf_range(0.12, 0.22) * (1.0 if rng.randf() < 0.7 else -1.0),
				"phase": rng.randf() * TAU, "flap": rng.randf() * TAU, "cx": rng.randf_range(-8.0, 8.0), "cz": rng.randf_range(-8.0, 8.0)})
	_pod_root = Node3D.new()
	add_child(_pod_root)
	for i in DOLPHINS:
		var d := MeshInstance3D.new()
		d.mesh = dolphin_mesh()
		d.material_override = SeaLife.creature_mat(0, {"length": 2.1, "amp": 0.12, "speed": 3.0, "sheen": 0.6, "skin": 2, "skin_scale": 0.04, "skin_bump": 0.4})
		d.scale = Vector3.ONE * rng.randf_range(0.85, 1.05)
		_pod_root.add_child(d)
		if i == 0:
			Logbook.tag(d, "dolphin")
		_pod.append({"node": d, "offset": Vector3(rng.randf_range(-2.0, 2.0), 0, -i * 2.6 + rng.randf_range(-0.6, 0.6)),
				"phase": i * 0.45 + rng.randf() * 0.2})
	for s in buoy_spots:
		var b := Node3D.new()
		b.position = s.pos
		add_child(b)
		var m := Assets.model("lateral_sea_marker")
		if m:
			m.scale = Vector3.ONE * 1.1
			m.position = Vector3(0, -0.5, 0)
			b.add_child(m)
		_buoys.append({"node": b, "phase": rng.randf() * TAU, "base": s.pos})


func _process(_delta: float) -> void:
	var t := WorldBuilder.clock(get_tree())
	for g in _gulls:
		var a: float = g.phase + t * g.speed
		var r: float = g.r * (1.0 + 0.12 * sin(t * 0.21 + g.phase))
		var p := Vector3(g.cx + cos(a) * r, g.h + sin(t * 0.37 + g.phase) * 1.5, g.cz + sin(a) * r)
		var tangent := Vector3(-sin(a), 0, cos(a)) * signf(g.speed)
		var n: Node3D = g.node
		n.position = p
		n.basis = Basis.looking_at(tangent, Vector3.UP).rotated(tangent.normalized(), -0.35 * signf(g.speed))
		# Mostly gliding, with a burst of wingbeats every few seconds.
		var burst := smoothstep(0.55, 0.8, sin(t * 0.6 + g.flap))
		var flap := sin(t * 11.0 + g.flap) * 0.6 * burst + 0.12
		(g.wl as Node3D).rotation.z = flap
		(g.wr as Node3D).rotation.z = flap
	# Dolphin pod: a slow loop around the anchor; each animal rolls up through
	# the surface on its own beat of the swim cycle.
	var la := t * 0.09
	var centre := Vector3(cos(la) * span, 0, sin(la * 1.3) * span * 0.6)
	var dir := Vector3(-sin(la) * span, 0, cos(la * 1.3) * 1.3 * span * 0.6).normalized()
	var side := dir.cross(Vector3.UP)
	for d in _pod:
		var cyc: float = fposmod(t * 0.16 + d.phase, 1.0)
		# 0..0.25: surfacing arc, then a long glide at 2-3 m.
		var y := -2.4 + sin(t * 0.5 + d.phase * 3.0) * 0.4
		var pitch := 0.0
		if cyc < 0.25:
			var k := cyc / 0.25
			y = -2.4 + sin(k * PI) * 3.4
			pitch = cos(k * PI) * 0.75
		var off: Vector3 = d.offset
		var pos := centre + side * off.x + dir * off.z + Vector3(0, y, 0)
		var node: Node3D = d.node
		node.position = pos
		node.basis = Basis.looking_at(dir, Vector3.UP).rotated(side.normalized(), pitch)
	for b in _buoys:
		var n2: Node3D = b.node
		var ph: float = b.phase
		n2.position = b.base + Vector3(0, sin(t * 0.9 + ph) * 0.18, 0)
		n2.rotation = Vector3(sin(t * 0.7 + ph) * 0.09, ph, cos(t * 0.8 + ph * 1.3) * 0.09)


## A gull: white body with a grey mantle, yellow bill, and long narrow wings
## with black tips (a wing is the right one; the pivot mirrors it).
static func gull_mesh(part: String) -> ArrayMesh:
	return MeshLib.cached("gull_" + part, func() -> ArrayMesh:
		var st := MeshLib.begin()
		if part == "body":
			var secs := []
			for i in 10:
				var k := float(i) / 9.0
				var r := sin(PI * pow(k, 0.7)) * 0.075 + 0.01
				secs.append([-0.22 + k * 0.48, 0.0, r * 0.9, r])
			MeshLib.loft_into(st, secs, 10, func(k: float, a: float, _p: Vector3) -> Color:
				return Color(0.62, 0.66, 0.7) if sin(a) > 0.35 and k > 0.25 else Color(0.95, 0.95, 0.93))
			MeshLib.sphere_into(st, Vector3(0, 0.035, -0.24), Vector3(0.05, 0.05, 0.06), Color(0.96, 0.96, 0.95), 8, 5)
			MeshLib.tube_into(st, [Vector3(0, 0.03, -0.29), Vector3(0, 0.022, -0.35)], [0.012, 0.004], 5,
					Color(0.95, 0.78, 0.2), Color(0.85, 0.3, 0.15))
			for sx in [-1.0, 1.0]:
				MeshLib.sphere_into(st, Vector3(sx * 0.035, 0.05, -0.27), Vector3.ONE * 0.008, Color(0.05, 0.05, 0.05), 5, 3)
			var mesh := MeshLib.finish(st)
			var fs := MeshLib.begin()
			MeshLib.fin_into(fs, [Vector3(0, 0.0, 0.22), Vector3(-0.07, 0.0, 0.34), Vector3(0.07, 0.0, 0.34)],
					Color(0.95, 0.95, 0.93), Color(0.2, 0.2, 0.2))
			fs.generate_normals()
			fs.commit(mesh)
			return mesh
		var grey := Color(0.6, 0.64, 0.68)
		var tip := Color(0.08, 0.08, 0.09)
		MeshLib.fin_into(st, [Vector3(0, 0, -0.06), Vector3(0.32, 0.03, -0.1), Vector3(0.62, 0.0, -0.02),
				Vector3(0.7, -0.01, 0.06), Vector3(0.3, 0.0, 0.08), Vector3(0, 0, 0.08)], grey, grey)
		MeshLib.fin_into(st, [Vector3(0.6, 0.0, -0.02), Vector3(0.78, -0.02, 0.05), Vector3(0.7, -0.01, 0.07)], tip, tip)
		st.generate_normals()
		return st.commit())


## A bottlenose dolphin, about 2.1 m: grey back, pale belly, beak, dorsal
## fin, flippers and flukes. Built along -Z like the fish meshes.
static func dolphin_mesh() -> ArrayMesh:
	return MeshLib.cached("dolphin", func() -> ArrayMesh:
		var L := 2.1
		var secs := []
		var n := 18
		for i in n:
			var k := float(i) / (n - 1)
			var r: float
			if k < 0.08:
				r = lerpf(0.035, 0.06, k / 0.08)          # beak
			elif k < 0.16:
				r = lerpf(0.06, 0.2, (k - 0.08) / 0.08)   # melon
			else:
				r = 0.24 * pow(sin(PI * clampf((k - 0.06) / 0.96, 0.0, 1.0) * 0.92 + 0.08), 1.1) + 0.02
			secs.append([-L * 0.5 + k * L * 0.9, 0.0 if k > 0.08 else -0.03, r * 0.92, r])
		var st := MeshLib.begin()
		MeshLib.loft_into(st, secs, 14, func(k: float, a: float, _p: Vector3) -> Color:
			var up := sin(a)
			var back := Color(0.36, 0.4, 0.46)
			var c := back.lerp(Color(0.82, 0.84, 0.86), smoothstep(0.05, -0.45, up + sin(k * 9.0) * 0.08))
			if k < 0.08:
				c = c.darkened(0.15)
			return c)
		for sx in [-1.0, 1.0]:
			MeshLib.sphere_into(st, Vector3(sx * 0.14, 0.02, -L * 0.5 + 0.3), Vector3.ONE * 0.018, Color(0.03, 0.03, 0.04), 6, 4)
		var mesh := MeshLib.finish(st)
		var fs := MeshLib.begin()
		var fin := Color(0.32, 0.36, 0.42)
		MeshLib.fin_into(fs, [Vector3(0, 0.2, -0.1), Vector3(0, 0.5, 0.15), Vector3(0, 0.42, 0.2), Vector3(0, 0.2, 0.28)], fin, fin.darkened(0.2))
		var tz := -L * 0.5 + L * 0.9
		for sx in [-1.0, 1.0]:
			MeshLib.fin_into(fs, [Vector3(sx * 0.16, -0.1, -0.42), Vector3(sx * 0.46, -0.24, -0.2), Vector3(sx * 0.38, -0.22, -0.12), Vector3(sx * 0.16, -0.12, -0.26)], fin, fin)
			MeshLib.fin_into(fs, [Vector3(0, 0, tz - 0.06), Vector3(sx * 0.36, 0.0, tz + 0.2), Vector3(sx * 0.3, 0.0, tz + 0.26), Vector3(0, 0, tz + 0.1)], fin, fin.darkened(0.25))
		fs.generate_normals()
		fs.commit(mesh)
		return mesh)
