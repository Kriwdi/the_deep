class_name Shore
extends RefCounted
## The world above the sea in Zone 1: the land around the bay.
## Scanned cliffs line the coast at the map edge (where the ground rears up
## into the border cliff), weathered boulders sit at the waterline, scrub,
## ferns and quiver trees grow on the dry flats, driftwood lies on the
## beaches, and a lighthouse stands on the headland nearest the boat.
## Everything uses the zone's seeded RNG, so every peer sees the same coast.

var zone: Zone
var root: Node3D
var cliffs: Array[Node3D] = []
var plants: Array[Node3D] = []


func _init(z: Zone) -> void:
	zone = z


func build() -> void:
	root = Node3D.new()
	root.name = "Shore"
	zone.add_child(root)
	_edge_cliffs()
	_waterline_rocks()
	_vegetation()
	_driftwood()
	_lighthouse()
	_grass()


# ---------------------------------------------------------------- helpers

func _h(x: float, z: float) -> float:
	return zone.ground_height(x, z)


func _slope(x: float, z: float) -> float:
	var e := 1.5
	var gx := (_h(x + e, z) - _h(x - e, z)) / (2.0 * e)
	var gz := (_h(x, z + e) - _h(x, z - e)) / (2.0 * e)
	return Vector2(gx, gz).length()


## Random point in the detailed terrain (the map plus its band).
func _any_point() -> Vector2:
	var r := zone._rng
	return Vector2(r.randf_range(ZoneLayout.X_MIN - Zone.BAND + 3.0, ZoneLayout.X_MAX + Zone.BAND - 3.0),
			r.randf_range(ZoneLayout.Z_MIN - Zone.BAND + 3.0, ZoneLayout.Z_MAX + Zone.BAND - 3.0))


## Places a scanned mesh, bottom-centre at p, `size` metres across.
func _place(info: Dictionary, p: Vector3, size: float, yaw: float, sink: float, range_end: float, shadows: bool = true, foliage: bool = false) -> Node3D:
	var aabb: AABB = info.aabb
	var holder := Node3D.new()
	holder.position = p
	holder.rotation.y = yaw
	holder.scale = Vector3.ONE * size / maxf(aabb.size.x, aabb.size.z)
	root.add_child(holder)
	var mi := MeshInstance3D.new()
	mi.mesh = info.mesh
	var c := aabb.get_center()
	mi.position = -Vector3(c.x, aabb.position.y + aabb.size.y * sink, c.z)
	mi.visibility_range_end = range_end
	mi.visibility_range_end_margin = range_end * 0.1
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)
	if foliage:
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src is BaseMaterial3D:
				mi.set_surface_override_material(i, _leaf_mat(src as BaseMaterial3D))
	return holder


static var _leaf_mats := {}


## Leaves are thin double-sided cards: their scanned normal maps turn them
## black from behind, so leaves get flat normals and light shining through.
static func _leaf_mat(src: BaseMaterial3D) -> BaseMaterial3D:
	var key := src.get_instance_id()
	if not _leaf_mats.has(key):
		var m := src.duplicate() as BaseMaterial3D
		if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			m.normal_enabled = false
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.backlight_enabled = true
			m.backlight = Color(0.32, 0.36, 0.2)
			m.albedo_color = Color(1.12, 1.12, 1.05)
			m.roughness = 0.85
		_leaf_mats[key] = m
	return _leaf_mats[key]


func _pick(meshes: Array) -> Dictionary:
	return meshes[zone._rng.randi() % meshes.size()]


# ---------------------------------------------------------------- parts

## Big scanned cliff faces along the coast, set into the border cliff so it
## reads as real rock rather than a smooth bank. Only where the coast is
## near the water (inland edges are hidden behind the hills anyway).
func _edge_cliffs() -> void:
	var meshes := Assets.meshes("namaqualand_cliff_01")
	var r := zone._rng
	var x0 := ZoneLayout.X_MIN
	var x1 := ZoneLayout.X_MAX
	var z0 := ZoneLayout.Z_MIN
	var z1 := ZoneLayout.Z_MAX
	var per := 2.0 * ((x1 - x0) + (z1 - z0))
	var s := 0.0
	while s < per:
		s += r.randf_range(26.0, 40.0)
		var u := s
		var p: Vector2
		var inward: Vector2
		if u < x1 - x0:
			p = Vector2(x0 + u, z1)
			inward = Vector2(0, -1)
		elif u < (x1 - x0) + (z1 - z0):
			p = Vector2(x1, z1 - (u - (x1 - x0)))
			inward = Vector2(-1, 0)
		elif u < 2.0 * (x1 - x0) + (z1 - z0):
			p = Vector2(x1 - (u - (x1 - x0) - (z1 - z0)), z0)
			inward = Vector2(0, 1)
		else:
			p = Vector2(x0, z0 + (u - 2.0 * (x1 - x0) - (z1 - z0)))
			inward = Vector2(1, 0)
		if _h(p.x, p.y) > 6.0:
			continue  # inland: the hills hide the edge
		var q := p - inward * r.randf_range(9.0, 13.0)
		var y := _h(q.x, q.y) - r.randf_range(4.0, 7.0)
		var yaw := atan2(inward.x, inward.y) + r.randf_range(-0.35, 0.35)
		cliffs.append(_place(_pick(meshes), Vector3(q.x, y, q.y), r.randf_range(18.0, 26.0), yaw, 0.1, 320.0))


## Weathered boulders half in the water where the land meets the sea.
func _waterline_rocks() -> void:
	var boulders: Array = Assets.meshes("namaqualand_boulder_04") + Assets.meshes("namaqualand_boulder_02")
	var r := zone._rng
	var placed := 0
	for attempt in 1400:
		if placed >= 70:
			break
		var p := _any_point()
		var h := _h(p.x, p.y)
		if h < -1.2 or h > 0.8:
			continue
		if zone.is_blocked(p.x, p.y):
			continue
		placed += 1
		var size := r.randf_range(1.6, 4.2)
		var rock := _place(_pick(boulders), Vector3(p.x, h, p.y), size, r.randf() * TAU, 0.3, 200.0, size > 2.5)
		rock.rotation.x = r.randf_range(-0.2, 0.2)
		if size >= 2.0:
			zone.blocked.append(Vector3(p.x, p.y, size * 0.5))


## Scrub on the dry land: bushes in clumps, ferns in the hollows, and a few
## quiver trees on the high ground.
func _vegetation() -> void:
	var shrubs := Assets.meshes("shrub_02")
	var rooibos := Assets.meshes("wild_rooibos_bush")
	var ferns := Assets.meshes("fern_02")
	var trees := Assets.meshes("quiver_tree_02")
	var r := zone._rng
	var clumps := 0
	for attempt in 3000:
		if clumps >= 170:
			break
		var c := _any_point()
		var h := _h(c.x, c.y)
		if h < 1.4 or _slope(c.x, c.y) > 0.55:
			continue
		clumps += 1
		var n := r.randi_range(2, 6)
		for i in n:
			var p := c + Vector2(r.randf_range(-4.0, 4.0), r.randf_range(-4.0, 4.0))
			var hp := _h(p.x, p.y)
			if hp < 1.1 or _slope(p.x, p.y) > 0.7:
				continue
			var k := r.randf()
			if k < 0.45:
				plants.append(_place(_pick(rooibos), Vector3(p.x, hp, p.y), r.randf_range(1.8, 3.4), r.randf() * TAU, 0.05, 140.0, false, true))
			elif k < 0.8:
				plants.append(_place(_pick(shrubs), Vector3(p.x, hp, p.y), r.randf_range(2.4, 4.2), r.randf() * TAU, 0.05, 180.0, false, true))
			else:
				plants.append(_place(_pick(ferns), Vector3(p.x, hp, p.y), r.randf_range(0.9, 1.6), r.randf() * TAU, 0.05, 70.0, false, true))
		if h > 3.0 and r.randf() < 0.4:
			var t := _place(_pick(trees), Vector3(c.x, h, c.y), r.randf_range(2.4, 3.6), r.randf() * TAU, 0.02, 260.0, true, true)
			t.rotation.z = r.randf_range(-0.06, 0.06)


## Bleached driftwood trunks lying on the beaches.
func _driftwood() -> void:
	var trunks := Assets.meshes("dead_tree_trunk_02")
	var r := zone._rng
	var placed := 0
	for attempt in 900:
		if placed >= 14:
			break
		var p := _any_point()
		var h := _h(p.x, p.y)
		if h < 0.15 or h > 1.6 or _slope(p.x, p.y) > 0.3:
			continue
		placed += 1
		var log := _place(_pick(trunks), Vector3(p.x, h, p.y), r.randf_range(3.0, 5.5), r.randf() * TAU, 0.3, 150.0)
		log.rotation.z = r.randf_range(-0.08, 0.08)


## A lighthouse on the land nearest the boat: the landmark of the surface.
func _lighthouse() -> void:
	if zone.boat_node == null:
		return
	var boat := zone.boat_node.position
	var r := zone._rng
	var best := Vector2.INF
	var best_d := INF
	for attempt in 2500:
		var p := _any_point()
		var h := _h(p.x, p.y)
		if h < 3.0 or h > 16.0 or _slope(p.x, p.y) > 0.35:
			continue
		var d := p.distance_to(Vector2(boat.x, boat.z))
		if d < 30.0:
			continue
		if d < best_d:
			best_d = d
			best = p
	if best == Vector2.INF:
		return
	var base := Vector3(best.x, _h(best.x, best.y) - 0.6, best.y)
	var lh := Lighthouse.new()
	lh.position = base
	lh.rotation.y = atan2(boat.x - base.x, boat.z - base.z)
	root.add_child(lh)
	zone.blocked.append(Vector3(best.x, best.y, 4.0))


## Dry grass tufts, a few wild flowers and pebbles over the land: swaying
## multimesh patches (bent aside by divers like the seagrass), each only
## drawn up close. Their own RNG, so they never move layout or loot.
func _grass() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = zone.seed_value * 31 + 5
	var x0 := ZoneLayout.X_MIN - Zone.BAND + 3.0
	var x1 := ZoneLayout.X_MAX + Zone.BAND - 3.0
	var z0 := ZoneLayout.Z_MIN - Zone.BAND + 3.0
	var z1 := ZoneLayout.Z_MAX + Zone.BAND - 3.0
	var kinds := [
		[SeaLife.blade_mesh(0.55, 0.03, Color(0.4, 0.37, 0.2)), 520, {"amp": 0.18, "speed": 1.1, "height": 0.55, "sheen": 0.0, "widen": 0.06}, 70.0],
		[SeaLife.blade_mesh(0.35, 0.035, Color(0.2, 0.3, 0.12)), 420, {"amp": 0.12, "speed": 1.3, "height": 0.35, "sheen": 0.0, "widen": 0.06}, 55.0],
		[_flower_mesh(), 60, {"amp": 0.12, "speed": 1.0, "height": 0.45, "sheen": 0.05}, 45.0],
	]
	var patches := 0
	for attempt in 2600:
		if patches >= int(140 * Zone.DENSITY):
			break
		var c := Vector2(r.randf_range(x0, x1), r.randf_range(z0, z1))
		var h := _h(c.x, c.y)
		if h < 1.3 or _slope(c.x, c.y) > 0.6:
			continue
		patches += 1
		var cx := c.x
		var cz := c.y
		for kd: Array in kinds:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = kd[0]
			var want := int(kd[1] * Zone.DENSITY * r.randf_range(0.5, 1.0))
			var xf: Array[Transform3D] = []
			for i in want:
				var a := r.randf() * TAU
				var rad := sqrt(r.randf()) * 7.0
				var x := cx + cos(a) * rad
				var z := cz + sin(a) * rad
				var y := _h(x, z)
				if y < 1.0 or _slope(x, z) > 0.75:
					continue
				var bs := Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.6, 1.5))
				xf.append(Transform3D(bs, Vector3(x, y - 0.04, z)))
			if xf.is_empty():
				continue
			mm.instance_count = xf.size()
			for i in xf.size():
				mm.set_instance_transform(i, xf[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = SeaLife.creature_mat(2, kd[2])
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = kd[3]
			mmi.set_meta("keep_range", true)
			root.add_child(mmi)
	# Pebbles and small stones on the beaches and the dry flats.
	var stones := MultiMesh.new()
	stones.transform_format = MultiMesh.TRANSFORM_3D
	stones.use_colors = true
	stones.mesh = BuildKit.low_poly_sphere(0.5)
	var sx: Array[Transform3D] = []
	var sc: Array[Color] = []
	for i in int(2600 * Zone.DENSITY):
		var p := Vector2(r.randf_range(x0, x1), r.randf_range(z0, z1))
		var y := _h(p.x, p.y)
		if y < 0.1 or y > 9.0:
			continue
		var s := r.randf_range(0.06, 0.28) * (1.6 if y < 1.2 else 1.0)
		var b := Basis(Vector3(r.randf(), r.randf(), r.randf()).normalized(), r.randf() * TAU).scaled(Vector3(s, s * r.randf_range(0.45, 0.8), s * r.randf_range(0.8, 1.2)))
		sx.append(Transform3D(b, Vector3(p.x, y - s * 0.12, p.y)))
		var v := r.randf_range(0.55, 0.9)
		sc.append(Color(v, v * 0.96, v * 0.9))
	stones.instance_count = sx.size()
	for i in sx.size():
		stones.set_instance_transform(i, sx[i])
		stones.set_instance_color(i, sc[i])
	var smi := MultiMeshInstance3D.new()
	smi.multimesh = stones
	var sm := SeaLife.textured_mat("rock_boulder_dry", "", 0.8, 0.85, 0.9)
	smi.material_override = sm
	smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smi.visibility_range_end = 60.0
	root.add_child(smi)


## A wild flower: a thin stem with a small yellow or white head.
static func _flower_mesh() -> ArrayMesh:
	return MeshLib.cached("shore_flower", func() -> ArrayMesh:
		var st := MeshLib.begin()
		for k in 3:
			var a := TAU * k / 3.0
			var top := Vector3(cos(a) * 0.08, 0.38 + k * 0.05, sin(a) * 0.08)
			MeshLib.tube_into(st, [Vector3(cos(a) * 0.02, 0, sin(a) * 0.02), top], [0.006, 0.004], 4, Color(0.35, 0.48, 0.22))
			var head := Color(1.0, 0.85, 0.2) if k != 1 else Color(0.96, 0.95, 0.9)
			MeshLib.sphere_into(st, top, Vector3(0.035, 0.015, 0.035), head, 6, 3)
			MeshLib.sphere_into(st, top + Vector3(0, 0.01, 0), Vector3(0.012, 0.01, 0.012), Color(0.85, 0.55, 0.1), 5, 3)
		return MeshLib.finish(st))
