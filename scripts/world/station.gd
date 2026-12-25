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
const SPRING := 5.4   # the safe room's vault springs here (local y)


## size: inner chamber size; fy: dry floor height; floor_z1: pool edge (local z).
## The shelf scan is modelled in decimetres (11 x 21 x 5 units): this
## brings it to its real 1.1 x 2.1 x 0.5 m.
const SHELF_SCALE := 0.1


static func dress_safe_room(pk: Node3D, size: Vector3, fy: float, floor_z1: float) -> void:
	# Scanned surfaces (CC0) on the structure: concrete shell, steel floor.
	var concrete := Assets.surface("concrete_wall_008", 3.0, Color(0.85, 0.88, 0.9))
	for n in pk.find_children("*", "MeshInstance3D", true, false):
		var bm := (n as MeshInstance3D).mesh
		var bs := bm.get_aabb().size if bm and bm.resource_name == "rbox" else Vector3.ZERO
		if minf(bs.x, minf(bs.y, bs.z)) >= 1.1:
			(n as MeshInstance3D).material_override = concrete
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(size.x, floor_z1 + size.z * 0.5)
	var floor := MeshInstance3D.new()
	floor.mesh = floor_mesh
	floor.material_override = Assets.surface("anti_skid_tiles", 2.5, Color(0.85, 0.85, 0.85))
	floor.position = Vector3(0, fy + 0.003, (-size.z * 0.5 + floor_z1) * 0.5)
	pk.add_child(floor)
	_props(pk, size, fy, floor_z1)
	_habitat(pk, size, fy, floor_z1)
	var st := MeshLib.begin()  # smooth parts (pipes, tanks)
	var hd := MeshLib.begin()  # hard parts (panels, beams, crates)
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var bz := -hz + 0.06
	# Wall ribs and bands (back wall and both side walls).
	var x := -hx + 1.0
	while x < hx - 0.5:
		if absf(x) > 1.6:  # keep the hatch clear
			var top := Habitat.ceil_at(x, hx, SPRING, size.y) - 0.15
			MeshLib.box_into(hd, Vector3(x, (fy + top) * 0.5, bz + 0.08), Vector3(0.12, (top - fy) * 0.5, 0.1), DARK)
		x += 2.5
	for wx in [-hx + 0.06, hx - 0.06]:
		MeshLib.box_into(hd, Vector3(wx + signf(-wx) * 0.05, fy + 0.2, (-hz + floor_z1) * 0.5),
				Vector3(0.06, 0.2, (floor_z1 + hz) * 0.5), DARK)
		MeshLib.box_into(hd, Vector3(wx + signf(-wx) * 0.05, fy + 2.7, (-hz + floor_z1) * 0.5),
				Vector3(0.05, 0.08, (floor_z1 + hz) * 0.5), YELLOW.darkened(0.2))
	MeshLib.box_into(hd, Vector3(0, fy + 0.2, bz + 0.05), Vector3(hx, 0.2, 0.06), DARK)
	for sx in [-1.0, 1.0]:
		MeshLib.box_into(hd, Vector3(sx * (hx + 1.6) * 0.5, fy + 2.7, bz + 0.04), Vector3((hx - 1.6) * 0.5, 0.08, 0.05), YELLOW.darkened(0.2))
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
	mi.material_override = SeaLife.textured_mat("blue_metal_plate", "", 1.2, 0.5, 0.7)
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
			lamp.position = Vector3(lx, Habitat.ceil_at(lx, hx, SPRING, size.y) - 0.35, lz)
			lamp.scale = Vector3.ONE * 1.2
			pk.add_child(lamp)
	for px in [-hx + 0.25, hx - 0.25]:
		var pipes := Assets.model("modular_industrial_pipes_01")
		pipes.position = Vector3(px, fy + 1.2, -3.0)
		pipes.rotation.y = PI * 0.5 * signf(-px)
		pipes.scale = Vector3.ONE * 1.6
		pk.add_child(pipes)


# ---------------------------------------------------------------- safe-room fittings

## Collision-only box (the mesh is drawn separately).
static func solid(parent: Node3D, pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	body.position = pos
	parent.add_child(body)


static func _fit_mat() -> Material:
	return SeaLife.textured_mat("painted_metal_shutter", "", 0.8, 0.45, 0.5)


## Oil-filled radiator heater with a glowing element behind a guard.
static func heater(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	parent.add_child(root)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.cached("st_heater", func() -> ArrayMesh:
		var hd := MeshLib.begin()
		var red := Color(0.72, 0.24, 0.12)
		for k in 9:
			var x := -0.64 + k * 0.16
			MeshLib.box_into(hd, Vector3(x, 0.62, 0), Vector3(0.055, 0.5, 0.2), red.darkened(0.05 * (k % 2)))
		MeshLib.box_into(hd, Vector3(0, 0.08, 0), Vector3(0.76, 0.05, 0.26), DARK)
		MeshLib.box_into(hd, Vector3(0, 1.15, 0), Vector3(0.76, 0.04, 0.24), red.darkened(0.2))
		for sx in [-0.6, 0.6]:
			MeshLib.box_into(hd, Vector3(sx, 0.03, 0), Vector3(0.05, 0.03, 0.34), DARK)
		# Control box with two knobs and a pilot light housing.
		MeshLib.box_into(hd, Vector3(0.82, 0.9, 0), Vector3(0.1, 0.18, 0.16), Color(0.85, 0.85, 0.82))
		for ky in [0.98, 0.84]:
			MeshLib.box_into(hd, Vector3(0.82, ky, 0.18), Vector3(0.03, 0.03, 0.02), DARK)
		# Guard bars in front of the element.
		for k in 7:
			MeshLib.box_into(hd, Vector3(-0.5 + k * 0.166, 0.62, 0.27), Vector3(0.008, 0.36, 0.008), Color(0.7, 0.7, 0.72))
		return MeshLib.finish(hd, false))
	mi.material_override = _fit_mat()
	root.add_child(mi)
	var glow := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(1.0, 0.6, 0.02)
	glow.mesh = gm
	glow.position = Vector3(0, 0.62, 0.23)
	glow.material_override = BuildKit.mat(Color(1.0, 0.45, 0.1), 4.0)
	root.add_child(glow)
	solid(root, Vector3(0, 0.6, 0), Vector3(1.7, 1.2, 0.6))


## Wall-mounted oxygen filling panel: three tanks in a rack, a manifold
## with valves and a big gauge, and a lit status tube.
static func o2_station(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	parent.add_child(root)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.cached("st_o2", func() -> ArrayMesh:
		var st := MeshLib.begin()
		var white := Color(0.86, 0.9, 0.92)
		MeshLib.box_into(st, Vector3(0, 1.1, -0.05), Vector3(0.75, 1.05, 0.04), white)
		for k in 3:
			var x := -0.42 + k * 0.42
			MeshLib.tube_into(st, [Vector3(x, 0.08, 0.16), Vector3(x, 1.35, 0.16)], [0.15, 0.15], 16, Color(0.95, 0.85, 0.2), Color(0.95, 0.85, 0.2))
			MeshLib.sphere_into(st, Vector3(x, 1.38, 0.16), Vector3(0.15, 0.09, 0.15), Color(0.95, 0.85, 0.2), 14, 5)
			MeshLib.tube_into(st, [Vector3(x, 1.45, 0.16), Vector3(x, 1.58, 0.16)], [0.04, 0.035], 8, Color(0.6, 0.6, 0.62))
			# Hose from the valve to the manifold.
			MeshLib.tube_into(st, [Vector3(x, 1.58, 0.16), Vector3(x, 1.75, 0.12), Vector3(x * 0.6, 1.82, 0.02)], [0.014, 0.014, 0.014], 5, Color(0.12, 0.12, 0.14))
			# Rack straps.
			for sy in [0.45, 1.05]:
				MeshLib.tube_into(st, [Vector3(x - 0.16, sy, 0.0), Vector3(x - 0.16, sy, 0.17), Vector3(x + 0.16, sy, 0.17), Vector3(x + 0.16, sy, 0.0)],
						[0.012, 0.012, 0.012, 0.012], 4, DARK)
		MeshLib.tube_into(st, [Vector3(-0.6, 1.82, 0.0), Vector3(0.6, 1.82, 0.0)], [0.035, 0.035], 8, Color(0.6, 0.6, 0.62))
		# Gauge and valve wheel.
		MeshLib.tube_into(st, [Vector3(0.52, 1.55, -0.01), Vector3(0.52, 1.55, 0.05)], [0.11, 0.11], 18, Color(0.15, 0.15, 0.16))
		MeshLib.tube_into(st, [Vector3(0.52, 1.55, 0.05), Vector3(0.52, 1.55, 0.06)], [0.095, 0.095], 18, Color(0.95, 0.95, 0.92))
		var wheel: Array = []
		var rad: Array = []
		for k in 13:
			var a := TAU * k / 12.0
			wheel.append(Vector3(-0.52 + cos(a) * 0.09, 1.55 + sin(a) * 0.09, 0.06))
			rad.append(0.012)
		MeshLib.tube_into(st, wheel, rad, 5, Color(0.8, 0.15, 0.1), Color(0.8, 0.15, 0.1), false)
		MeshLib.box_into(st, Vector3(0, 0.03, 0.1), Vector3(0.72, 0.03, 0.22), DARK)
		return MeshLib.finish(st, true))
	mi.material_override = _fit_mat()
	root.add_child(mi)
	BuildKit.mesh(root, BuildKit.cylinder(0.04, 0.04, 1.0, 10), Vector3(0.7, 1.1, 0.02), BuildKit.mat(Color(0.3, 0.9, 1.0), 2.5))
	solid(root, Vector3(0, 0.9, 0.1), Vector3(1.5, 1.8, 0.5))


## A sturdy workbench: wooden top, steel frame, a shelf underneath.
static func workbench(parent: Node3D, pos: Vector3, yaw: float, length: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	parent.add_child(root)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.cached("st_bench_%s" % length, func() -> ArrayMesh:
		var hd := MeshLib.begin()
		var hl := length * 0.5
		for k in 4:
			var z := -0.3 + k * 0.2
			var c := Color(0.55, 0.38, 0.24).darkened(0.04 * (k % 3))
			MeshLib.box_into(hd, Vector3(0, 0.48, z), Vector3(hl, 0.025, 0.095), c)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				MeshLib.box_into(hd, Vector3(sx * (hl - 0.06), 0.23, sz * 0.32), Vector3(0.03, 0.23, 0.03), DARK)
			MeshLib.box_into(hd, Vector3(sx * (hl - 0.06), 0.43, 0), Vector3(0.025, 0.025, 0.34), DARK)
		MeshLib.box_into(hd, Vector3(0, 0.12, 0), Vector3(hl - 0.08, 0.015, 0.3), Color(0.42, 0.42, 0.44))
		for sz in [-0.32, 0.32]:
			MeshLib.box_into(hd, Vector3(0, 0.43, sz), Vector3(hl - 0.04, 0.025, 0.025), DARK)
		return MeshLib.finish(hd, false))
	mi.material_override = SeaLife.textured_mat("rusty_metal_02", "wood_floor_deck", 0.8, 0.6, 0.6)
	root.add_child(mi)
	solid(root, Vector3(0, 0.25, 0), Vector3(length, 0.5, 0.8))


# ---------------------------------------------------------------- the lived-in habitat

## The safe room as a home: the vault painted cream with teal ribs and a
## light strip along the crown, a hydroponic garden on the wall under a
## grow lamp, plants by the hatch, a bench facing the pool, a desk with a
## monitor, life jackets on hooks, an extinguisher, a wet-floor sign and a
## rubber duck bobbing in the pool.
static func _habitat(pk: Node3D, size: Vector3, fy: float, floor_z1: float) -> void:
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var bz := -hz
	var hull := pk.get_node_or_null("Hull") as MeshInstance3D
	if hull:
		# Painted steel panels with seams and rivet lines (scanned, brightened
		# to a pale sea-blue: the old diamond plate read as a dark grid).
		var paint := Assets.surface("blue_metal_plate", 2.2, Color(1.75, 1.8, 1.7)).duplicate() as StandardMaterial3D
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		hull.material_override = paint
	var ribs := pk.get_node_or_null("Ribs") as MeshInstance3D
	if ribs:
		ribs.material_override = BuildKit.smooth(Color(0.16, 0.42, 0.46))
	# A light strip along the crown.
	var strip := MeshLib.begin()
	MeshLib.tube_into(strip, [Vector3(0, size.y - 0.22, -hz + 0.3), Vector3(0, size.y - 0.22, hz - 0.3)], [0.07, 0.07], 8, Color.WHITE, Color.WHITE, false)
	var sm := MeshInstance3D.new()
	sm.mesh = MeshLib.finish(strip, false)
	sm.material_override = BuildKit.mat(Color(1.0, 0.93, 0.8), 3.0)
	sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pk.add_child(sm)
	# Hydroponic garden on the left wall: a steel rack, three trays of
	# greens, a pink grow lamp over each.
	var g := MeshLib.begin()
	var leaf := MeshLib.begin()
	var gx := -hx + 0.45
	var gz0 := -5.8
	var gz1 := -3.4
	for sz: float in [gz0, gz1]:
		MeshLib.tube_into(g, [Vector3(gx, fy, sz), Vector3(gx, fy + 2.4, sz)], [0.035, 0.035], 6, STEEL, STEEL, true)
		MeshLib.tube_into(g, [Vector3(gx + 0.35, fy, sz), Vector3(gx + 0.35, fy + 2.4, sz)], [0.035, 0.035], 6, STEEL, STEEL, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7341
	for k in 3:
		var ty := fy + 0.45 + k * 0.75
		MeshLib.box_into(g, Vector3(gx + 0.18, ty, (gz0 + gz1) * 0.5), Vector3(0.24, 0.06, (gz1 - gz0) * 0.5), Color(0.92, 0.92, 0.9))
		MeshLib.box_into(g, Vector3(gx + 0.18, ty + 0.6, (gz0 + gz1) * 0.5), Vector3(0.05, 0.025, (gz1 - gz0) * 0.5 - 0.1), Color(1, 1, 1))
		var z := gz0 + 0.15
		while z < gz1 - 0.1:
			var c := Color(0.25, 0.6, 0.2).lerp(Color(0.5, 0.75, 0.25), rng.randf())
			var base := Vector3(gx + 0.18 + rng.randf_range(-0.08, 0.08), ty + 0.06, z)
			for l in 5:
				var a := TAU * l / 5.0 + rng.randf()
				var tip := base + Vector3(cos(a) * 0.12, 0.14 + rng.randf() * 0.08, sin(a) * 0.12)
				MeshLib.sphere_into(leaf, base.lerp(tip, 0.6), Vector3(0.07, 0.03, 0.07), c, 5, 3)
			z += 0.2
	var gm := MeshInstance3D.new()
	gm.mesh = MeshLib.finish(g, false)
	gm.material_override = SeaLife.textured_mat("blue_metal_plate", "", 0.9, 0.4, 0.5)
	pk.add_child(gm)
	var lm := MeshInstance3D.new()
	lm.mesh = MeshLib.finish(leaf, true)
	lm.material_override = SeaLife.reef_mat(0.2)
	pk.add_child(lm)
	for k in 3:
		var lamp := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.08, 0.03, gz1 - gz0 - 0.25)
		lamp.mesh = bm
		lamp.material_override = BuildKit.mat(Color(1.0, 0.45, 0.85), 3.5)
		lamp.position = Vector3(gx + 0.18, fy + 0.45 + k * 0.75 + 0.57, (gz0 + gz1) * 0.5)
		pk.add_child(lamp)
	var grow := OmniLight3D.new()
	grow.light_color = Color(1.0, 0.5, 0.85)
	grow.light_energy = 1.2
	grow.omni_range = 3.5
	grow.position = Vector3(gx + 0.8, fy + 1.4, (gz0 + gz1) * 0.5)
	pk.add_child(grow)
	solid(pk, Vector3(gx + 0.18, fy + 1.2, (gz0 + gz1) * 0.5), Vector3(0.5, 2.4, gz1 - gz0 + 0.1))
	# Scanned furnishings (CC0).
	var items := [
		["calathea_orbifolia_01", Vector3(-2.5, fy, bz + 0.6), 0.4, 1.6],
		["calathea_orbifolia_01", Vector3(2.5, fy, bz + 0.6), 2.0, 1.5],
		["potted_plant_04", Vector3(hx - 0.8, fy, floor_z1 - 0.9), 0.0, 1.2],
		["potted_plant_04", Vector3(-hx + 0.8, fy, -7.0), 1.0, 1.1],
		["korean_fire_extinguisher_01", Vector3(1.3, fy, bz + 0.35), 0.0, 1.0],
		["painted_wooden_bench", Vector3(-5.5, fy, floor_z1 - 1.3), PI, 1.0],
		["metal_office_desk", Vector3(5.2, fy, -5.2), 0.0, 1.0],
		["Television_01", Vector3(5.2, fy + 0.76, -5.45), 0.0, 0.8],
		["WetFloorSign_01", Vector3(2.6, fy, floor_z1 - 0.7), 0.5, 1.0],
	]
	for it in items:
		var m := Assets.model(it[0])
		m.position = it[1]
		m.rotation.y = it[2]
		m.scale = Vector3.ONE * float(it[3])
		pk.add_child(m)
		if it[0] == "calathea_orbifolia_01":
			m.position.y += planter(pk, it[1], 0.3)
	solid(pk, Vector3(5.2, fy + 0.38, -5.2), Vector3(1.5, 0.76, 0.75))
	# Life jackets on hooks on the right wall, by the recall pod.
	for k in 2:
		var lj := Assets.model("life_jacket")
		lj.position = Vector3(hx - 0.25, fy + 1.3, -3.6 + k * 0.7)
		lj.rotation.y = -PI * 0.5
		pk.add_child(lj)
	# A rubber duck bobbing in the pool.
	var duck := Assets.model("rubber_duck_toy")
	duck.position = Vector3(-2.0, fy - 0.17, floor_z1 + 2.5)
	duck.rotation.y = 0.8
	duck.scale = Vector3.ONE * 2.0
	pk.add_child(duck)


## A glazed ceramic planter (lathe-turned, with a soil disc) for plants that
## come without a pot. Returns the height of the soil above `pos`.
static func planter(parent: Node3D, pos: Vector3, r: float = 0.32, col: Color = Color(0.86, 0.84, 0.8)) -> float:
	var h := r * 1.3
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.cached("planter_%.2f_%s" % [r, col.to_html()], func() -> Mesh:
		var st := MeshLib.begin()
		MeshLib.tube_into(st, [Vector3(0, 0, 0), Vector3(0, 0.04, 0), Vector3(0, h * 0.5, 0), Vector3(0, h - 0.04, 0), Vector3(0, h, 0)],
				[r * 0.62, r * 0.7, r * 0.92, r, r * 1.06], 18, col.darkened(0.25), col, true)
		MeshLib.tube_into(st, [Vector3(0, h - 0.06, 0), Vector3(0, h - 0.05, 0)], [r * 0.95, r * 0.95], 18,
				Color(0.2, 0.14, 0.1), Color(0.2, 0.14, 0.1), true)
		return MeshLib.finish(st))
	mi.material_override = SeaLife.reef_mat(0.1)
	mi.position = pos
	parent.add_child(mi)
	return h - 0.05
