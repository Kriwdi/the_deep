class_name Station
## Set dressing that turns the safe room into a small research outpost:
## wall cladding, ceiling beams, pipes with valves, lamp housings, floor
## plates, hazard edges, ladders, crates, spare tanks and monitors.
## Built as one mesh; only the crates get collision.

const HULL := Color(0.42, 0.47, 0.52)
const DARK := Color(0.22, 0.25, 0.28)
const PIPE := Color(0.62, 0.32, 0.18)
const PIPE2 := Color(0.3, 0.55, 0.6)
const STEEL := Color(0.6, 0.63, 0.66)
const YELLOW := Color(1.0, 0.78, 0.1)


## size: inner chamber size; fy: dry floor height; floor_z1: pool edge (local z).
static func dress_safe_room(pk: Node3D, size: Vector3, fy: float, floor_z1: float) -> void:
	# Scanned surfaces (CC0) on the structure: concrete shell, steel floor.
	var concrete := Assets.surface("concrete_wall_008", 3.0, Color(0.85, 0.88, 0.9))
	for n in pk.find_children("*", "MeshInstance3D", true, false):
		var bm := (n as MeshInstance3D).mesh as BoxMesh
		if bm and minf(bm.size.x, minf(bm.size.y, bm.size.z)) >= 1.1:
			(n as MeshInstance3D).material_override = concrete
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(size.x, floor_z1 + size.z * 0.5)
	var floor := MeshInstance3D.new()
	floor.mesh = floor_mesh
	floor.material_override = Assets.surface("metal_plate", 2.0, Color(0.8, 0.8, 0.8))
	floor.position = Vector3(0, fy + 0.003, (-size.z * 0.5 + floor_z1) * 0.5)
	pk.add_child(floor)
	_props(pk, size, fy, floor_z1)
	var st := MeshLib.begin()  # smooth parts (pipes, tanks)
	var hd := MeshLib.begin()  # hard parts (panels, beams, crates)
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var bz := -hz + 0.06
	# Wall ribs and bands (back wall and both side walls).
	var x := -hx + 1.0
	while x < hx - 0.5:
		if absf(x) > 1.6:  # keep the hatch clear
			MeshLib.box_into(hd, Vector3(x, (fy + size.y) * 0.5, bz + 0.08), Vector3(0.12, (size.y - fy) * 0.5, 0.1), DARK)
		x += 2.5
	for wx in [-hx + 0.06, hx - 0.06]:
		var z := -hz + 1.5
		while z < floor_z1:
			MeshLib.box_into(hd, Vector3(wx + signf(-wx) * 0.08, (fy + size.y) * 0.5, z), Vector3(0.1, (size.y - fy) * 0.5, 0.12), DARK)
			z += 2.5
		MeshLib.box_into(hd, Vector3(wx + signf(-wx) * 0.05, fy + 0.2, (-hz + floor_z1) * 0.5),
				Vector3(0.06, 0.2, (floor_z1 + hz) * 0.5), DARK)
		MeshLib.box_into(hd, Vector3(wx + signf(-wx) * 0.05, fy + 2.7, (-hz + floor_z1) * 0.5),
				Vector3(0.05, 0.08, (floor_z1 + hz) * 0.5), YELLOW.darkened(0.2))
	MeshLib.box_into(hd, Vector3(0, fy + 0.2, bz + 0.05), Vector3(hx, 0.2, 0.06), DARK)
	for sx in [-1.0, 1.0]:
		MeshLib.box_into(hd, Vector3(sx * (hx + 1.6) * 0.5, fy + 2.7, bz + 0.04), Vector3((hx - 1.6) * 0.5, 0.08, 0.05), YELLOW.darkened(0.2))
	# Ceiling beams.
	var cz := -hz + 1.0
	while cz < hz:
		MeshLib.box_into(hd, Vector3(0, size.y - 0.2, cz), Vector3(hx, 0.2, 0.15), DARK)
		cz += 3.0
	for bx in [-hx * 0.5, hx * 0.5]:
		MeshLib.box_into(hd, Vector3(bx, size.y - 0.42, 0), Vector3(0.12, 0.05, hz), STEEL.darkened(0.3))
	# Floor plates with seams.
	var px := -hx + 2.0
	while px < hx:
		MeshLib.box_into(hd, Vector3(px, fy + 0.005, (-hz + floor_z1) * 0.5), Vector3(0.03, 0.01, (floor_z1 + hz) * 0.5), DARK)
		px += 2.0
	var pz := -hz + 2.0
	while pz < floor_z1:
		MeshLib.box_into(hd, Vector3(0, fy + 0.005, pz), Vector3(hx, 0.01, 0.03), DARK)
		pz += 2.0
	# Hazard stripes along the pool edge.
	var sx2 := -hx
	var k := 0
	while sx2 < hx - 0.01:
		MeshLib.box_into(hd, Vector3(sx2 + 0.25, fy + 0.012, floor_z1 - 0.2), Vector3(0.25, 0.012, 0.2),
				YELLOW if k % 2 == 0 else Color(0.08, 0.08, 0.08))
		sx2 += 0.5
		k += 1
	# Ladders down into the pool (visual only).
	for lx in [-4.0, 4.0]:
		for s in [-0.3, 0.3]:
			MeshLib.tube_into(st, [Vector3(lx + s, fy + 1.0, floor_z1 - 0.15), Vector3(lx + s, fy, floor_z1 + 0.05),
					Vector3(lx + s, fy - 3.5, floor_z1 + 0.05)], [0.04, 0.04, 0.04], 8, STEEL, STEEL, false)
		var ry := fy - 0.4
		while ry > fy - 3.4:
			MeshLib.tube_into(st, [Vector3(lx - 0.3, ry, floor_z1 + 0.05), Vector3(lx + 0.3, ry, floor_z1 + 0.05)],
					[0.03, 0.03], 6, STEEL, STEEL, false)
			ry -= 0.45
	# Pipes along the back wall with flanges and a valve wheel.
	for run in [[fy + 3.7, PIPE, 0.12], [fy + 4.1, PIPE2, 0.09]]:
		var y: float = run[0]
		var c: Color = run[1]
		var r: float = run[2]
		MeshLib.tube_into(st, [Vector3(-hx, y, bz + 0.35), Vector3(hx, y, bz + 0.35)], [r, r], 10, c, c, false)
		var fx := -hx + 1.5
		while fx < hx:
			MeshLib.tube_into(st, [Vector3(fx - 0.05, y, bz + 0.35), Vector3(fx + 0.05, y, bz + 0.35)],
					[r * 1.45, r * 1.45], 10, STEEL, STEEL, true)
			MeshLib.box_into(hd, Vector3(fx, y, bz + 0.15), Vector3(0.05, 0.04, 0.12), DARK)
			fx += 3.0
	# A vertical pipe down to the heater with a red valve wheel.
	MeshLib.tube_into(st, [Vector3(-hx + 0.6, fy + 3.7, bz + 0.35), Vector3(-hx + 0.6, fy + 1.4, bz + 0.35),
			Vector3(-hx + 1.2, fy + 1.0, bz + 0.6)], [0.12, 0.12, 0.12], 10, PIPE, PIPE, false)
	var wheel := []
	var wr := []
	for i in 17:
		var a := TAU * i / 16.0
		wheel.append(Vector3(-hx + 0.6 + cos(a) * 0.28, fy + 2.4 + sin(a) * 0.28, bz + 0.62))
		wr.append(0.035)
	MeshLib.tube_into(st, wheel, wr, 6, Color(0.85, 0.15, 0.1), Color(0.85, 0.15, 0.1), false)
	MeshLib.tube_into(st, [Vector3(-hx + 0.6, fy + 2.4, bz + 0.47), Vector3(-hx + 0.6, fy + 2.4, bz + 0.64)], [0.05, 0.05], 6, STEEL, STEEL, true)
	# Lamp housings around the ceiling lights.
	for lx in [-6.0, 6.0]:
		var lp := Vector3(lx, size.y - 1.0, -3.0)
		MeshLib.tube_into(st, [lp + Vector3(0, 1.0, 0), lp + Vector3(0, 0.35, 0)], [0.05, 0.05], 6, DARK, DARK, false)
		MeshLib.loft_into(st, [[0.0, 0.0, 0.12, 0.12], [0.12, 0.0, 0.4, 0.4], [0.18, 0.0, 0.42, 0.42]], 14,
				func(_t: float, _a: float, _p: Vector3) -> Color: return DARK,
				Transform3D(Basis(Vector3.RIGHT, PI / 2), lp + Vector3(0, 0.38, 0)))
		for i in 6:
			var a := TAU * i / 6.0
			MeshLib.tube_into(st, [lp + Vector3(cos(a) * 0.38, 0.2, sin(a) * 0.38), lp + Vector3(cos(a) * 0.22, -0.3, sin(a) * 0.22)],
					[0.015, 0.015], 4, STEEL, STEEL, false)
	# Spare tanks in a rack next to the oxygen station.
	for i in 4:
		var tp := Vector3(hx - 0.45, fy, -3.6 + i * 0.42)
		MeshLib.loft_into(st, [[0.0, 0.0, 0.1, 0.1], [0.05, 0.0, 0.16, 0.16], [1.1, 0.0, 0.16, 0.16], [1.25, 0.0, 0.1, 0.1], [1.32, 0.0, 0.05, 0.05]], 12,
				func(_t: float, _a: float, p: Vector3) -> Color: return Color(0.08, 0.08, 0.08) if absf(p.z - 0.8) < 0.05 else YELLOW,
				Transform3D(Basis(Vector3.RIGHT, -PI / 2), tp))
	MeshLib.box_into(hd, Vector3(hx - 0.45, fy + 0.9, -3.0), Vector3(0.22, 0.04, 1.0), DARK)
	MeshLib.box_into(hd, Vector3(hx - 0.45, fy + 0.3, -3.0), Vector3(0.22, 0.04, 1.0), DARK)
	var mesh := MeshLib.finish(st, true)
	hd.generate_normals()
	hd.commit(mesh)
	var mi := MeshInstance3D.new()
	mi.name = "StationDressing"
	mi.mesh = mesh
	mi.material_override = SeaLife.textured_mat("metal_plate", "", 1.5, 0.55)
	pk.add_child(mi)
	# Crates (solid) stacked in the corner.
	for c in [[Vector3(hx - 1.0, fy, 1.2), 0.5, 0.1], [Vector3(hx - 1.2, fy, 2.3), 0.45, -0.2],
			[Vector3(hx - 1.05, fy + 1.0, 1.3), 0.4, 0.35], [Vector3(-hx + 1.0, fy, 1.6), 0.5, 0.25]]:
		_crate(pk, c[0], c[1], c[2])
	# Wall monitors.
	for mx in [-5.5, 5.5]:
		var frame := BoxMesh.new()
		frame.size = Vector3(1.6, 1.0, 0.1)
		BuildKit.mesh(pk, frame, Vector3(mx, fy + 3.3, bz + 0.12), BuildKit.smooth(DARK))
		var screen := BoxMesh.new()
		screen.size = Vector3(1.45, 0.85, 0.02)
		BuildKit.mesh(pk, screen, Vector3(mx, fy + 3.3, bz + 0.18), BuildKit.smooth(Color(0.15, 0.6, 0.65), 1.2))


static func _crate(parent: Node3D, base: Vector3, half: float, yaw: float) -> void:
	var body := StaticBody3D.new()
	body.position = base + Vector3(0, half, 0)
	body.rotation.y = yaw
	parent.add_child(body)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.cached("station_crate", func() -> Mesh:
		var hd := MeshLib.begin()
		var wood := Color(0.6, 0.44, 0.27)
		MeshLib.box_into(hd, Vector3.ZERO, Vector3.ONE * 0.94, wood)
		for ax in 3:
			for s in [-1.0, 1.0]:
				for e in [-1.0, 1.0]:
					var p := Vector3.ZERO
					var h := Vector3.ONE * 0.08
					p[ax] = 0.0
					p[(ax + 1) % 3] = s * 0.94
					p[(ax + 2) % 3] = e * 0.94
					h[ax] = 1.0
					MeshLib.box_into(hd, p, h, wood.darkened(0.35))
		MeshLib.box_into(hd, Vector3(0, 0, -0.95), Vector3(0.35, 0.2, 0.02), Color(0.9, 0.9, 0.85))
		hd.generate_normals()
		return hd.commit())
	mi.material_override = SeaLife.reef_mat(0.4)
	mi.scale = Vector3.ONE * half
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3.ONE * half * 2.0
	cs.shape = sh
	body.add_child(cs)


## Scanned props (CC0): generator, radio, tool chest, gas tanks, lamps, pipes.
static func _props(pk: Node3D, size: Vector3, fy: float, floor_z1: float) -> void:
	var hx := size.x * 0.5
	var bz := -size.z * 0.5
	var items := [
		["portable_generator", Vector3(-5.6, fy, bz + 0.6), 0.2, 1.3],
		["metal_tool_chest", Vector3(-hx + 0.6, fy, -1.0), PI * 0.5, 1.2],
		["vintage_radio_transceiver", Vector3(2.5, fy + 0.5, -2.0), PI, 1.0],
		["small_lpg_tank", Vector3(6.2, fy, bz + 0.5), 0.0, 1.0],
		["small_lpg_tank", Vector3(5.6, fy, bz + 0.55), 0.6, 1.0],
		["wooden_crate_01", Vector3(-2.5, fy + 0.5, -2.0), 0.3, 1.0],
		["old_military_crate", Vector3(-hx + 1.4, fy, 1.6), 1.2, 1.0],
		["Barrel_01", Vector3(hx - 0.7, fy, -5.0), 0.0, 1.2],
		["barrel_03", Vector3(hx - 1.4, fy, -5.4), 0.5, 1.2],
		["medical_box", Vector3(-2.0, fy + 0.5, -2.1), -0.2, 1.0],
	]
	for it in items:
		var m := Assets.model(it[0])
		m.position = it[1]
		m.rotation.y = it[2]
		m.scale = Vector3.ONE * float(it[3])
		pk.add_child(m)
	for lx in [-6.0, 0.0, 6.0]:
		for lz in [-5.0, 0.5]:
			var lamp := Assets.model("caged_hanging_light")
			lamp.position = Vector3(lx, size.y - 0.3, lz)
			lamp.scale = Vector3.ONE * 1.2
			pk.add_child(lamp)
	for px in [-hx + 0.25, hx - 0.25]:
		var pipes := Assets.model("modular_industrial_pipes_01")
		pipes.position = Vector3(px, fy + 2.6, -3.0)
		pipes.rotation.y = PI * 0.5 * signf(-px)
		pipes.scale = Vector3.ONE * 1.6
		pk.add_child(pipes)
