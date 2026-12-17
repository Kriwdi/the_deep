class_name ZoneLayout
extends RefCounted
## The shape of a zone, generated from the dive seed: Zone 1 ("Coral Canyon")
## or Zone 2 ("Cargo Graveyard", see _define_z2). Both use the same roles
## (start basin, two routes, three side dead ends, a central basin, a deep
## drop, two tunnels and the final basin), so the generic builders in Zone
## work for every zone.
##
## The map is a network of flooded gorges and basins cut into rocky land that
## rises above the sea, so the cliffs are the natural map boundary: there is
## no way to swim over the top of the level or walk around it.
##
##   Lagoon (start) ─┬─ Kelp Gorge (narrow, winding) ── Kelp Hollow (dead end)
##                   └─ Reef Terraces (wide, stepped, air pocket) ── Coral Garden
##   both ── Wreck Basin (wreck, diving bell) ── Station Ruins (dead end)
##        └─ Sinkhole (spiral ledge, 30 → 56 m)
##             ├─ Long Tunnel (dark, air bell)        ─┐
##             └─ Short Tunnel (tight, strong current) ┴─ Deep Cenote (safe room)
##
## The floor height comes from a field stamped on a coarse grid: every path
## sample and basin writes how "open" each cell is and how deep its floor
## lies; outside the network the terrain rises into land and cliffs.

enum Style { PLAIN, KELP, TERRACE, BASIN }

const CELL := 2.5
const X_MIN := -215.0
const X_MAX := 215.0
const Z_MAX := 80.0
const Z_MIN := -735.0
## Every zone is drawn on the old 645 m plan and then stretched along its
## length by this much: longer gorges, tunnels and approaches between the
## set pieces (which follow the stretched layout).
const STRETCH := 1.32

var mirror := 1.0
var zone_index := 1
var paths: Array[Dictionary] = []    # {id, pts: Array[Vector4](x, z, depth, half width), wall, style, prog: Vector2}
var basins: Array[Dictionary] = []   # {id, c: Vector2, r, depth, wall, style, prog}
var sink := {}                       # {c: Vector2, r_top, r_in, r_out, r_bot, top, bottom}
var tunnels: Array[Dictionary] = []  # {id, pts: Array[Vector3], r, prog: Vector2}
var bell := {}                       # air bell on the long tunnel: {c: Vector3, r: Vector3}
var samples: Array[Dictionary] = []  # scatter points: {p: Vector2, depth, w, id, prog}
var route: Array[Vector3] = []       # main route through open water (tests, menu camera)
var dips: Array[Vector4] = []        # bowls pressed into the floor: (x, z, radius, depth)

var _rng := RandomNumberGenerator.new()
var _land := FastNoiseLite.new()
var _land2 := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _crag := FastNoiseLite.new()
var _nx := 0
var _nz := 0
var _open := PackedFloat32Array()
var _sw := PackedFloat32Array()
var _swd := PackedFloat32Array()
var _swc := PackedFloat32Array()  # weighted cave headroom (Zone 3)
var _style := PackedByteArray()


var biome := ""


func generate(seed_value: int, zone: int = 1, world: String = "") -> void:
	zone_index = zone
	biome = world
	_rng.seed = seed_value * 7919 + 13 + (zone - 1) * 104729
	_land.seed = seed_value + 101
	_land.frequency = 0.008
	_land.fractal_octaves = 4
	_land2.seed = seed_value + 202
	_land2.frequency = 0.02
	_detail.seed = seed_value + 303
	_detail.frequency = 0.06
	_detail.fractal_octaves = 3
	_crag.seed = seed_value + 404
	_crag.frequency = 0.09
	_crag.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	mirror = 1.0 if _rng.randf() < 0.5 else -1.0
	_nx = int((X_MAX - X_MIN) / CELL) + 2
	_nz = int((Z_MAX - Z_MIN) / CELL) + 2
	_open.resize(_nx * _nz)
	_sw.resize(_nx * _nz)
	_swd.resize(_nx * _nz)
	_swc.resize(_nx * _nz)
	_swc.fill(0.0)
	_style.resize(_nx * _nz)
	_open.fill(0.0)
	_sw.fill(0.0)
	_swd.fill(0.0)
	_style.fill(Style.PLAIN)
	if biome == "kelp":
		_define_kelp()
	elif biome == "ice":
		_define_ice()
	elif biome == "lumen":
		_define_lumen()
	elif biome == "rift":
		_define_rift()
	elif biome == "caldera":
		_define_caldera()
	elif biome == "lake":
		_define_lake()
	elif biome == "temple":
		_define_temple()
	elif zone_index == 2:
		_define_z2()
	elif zone_index == 3:
		_define_z3()
	elif zone_index == 4:
		_define_z4()
	elif zone_index == 5:
		_define_z5()
	else:
		_define()
	_side_branches()
	_stretch(STRETCH)
	for b in basins:
		_stamp_basin(b)
	for p in paths:
		_stamp_path(p)
	_open_tunnel_ends()


## Two extra dead ends in every zone ("side_0", "side_1" with their paths
## "side_path_0/1"): a gully off each of the two routes, out to a small
## basin with a reward at the end (see Zone._scatter_loot). Placed where
## they keep clear of the rest of the network.
func _side_branches() -> void:
	var made := 0
	for src_id in ["kelp", "terraces"]:
		var src := path(src_id)
		if src.is_empty():
			continue
		var pts: Array = src.pts
		var placed := false
		for idx in [4, 3, 5, 2]:
			if placed or idx >= pts.size():
				break
			var a: Vector4 = pts[idx]
			var out := signf(a.x) if absf(a.x) > 6.0 else (-mirror if src_id == "kelp" else mirror)
			for ang in [0.0, 0.3, -0.3, 0.6, -0.6, 0.9, -0.9]:
				var dir := Vector2(out, 0.0).rotated(ang)
				var start := Vector2(a.x, a.y)
				var end := start + dir * 66.0
				if absf(end.x) > X_MAX - 42.0:
					continue
				var mid := start + dir * 33.0 + Vector2(dir.y, -dir.x) * _rng.randf_range(-7.0, 7.0)
				if not _clear_of_network(mid, 16.0, start) or not _clear_of_network(end, 30.0, start):
					continue
				var t := float(idx) / float(pts.size() - 1)
				var prog: float = lerpf(src.prog.x, src.prog.y, t)
				var p := {"id": "side_path_%d" % made, "wall": 9.0, "style": Style.PLAIN, "prog": Vector2(prog, prog + 0.02), "pts": [
						Vector4(a.x, a.y, a.z, minf(a.w, 7.0)), Vector4(mid.x, mid.y, a.z + 1.5, 6.0),
						Vector4(end.x - dir.x * 11.0, end.y - dir.y * 11.0, a.z + 3.0, 6.5)]}
				var b := {"id": "side_%d" % made, "c": end, "r": 15.0, "depth": a.z + 4.0, "wall": 10.0, "style": Style.BASIN, "prog": prog + 0.02}
				if (zone_index == 3 and biome not in ["ice", "lumen"]) or biome == "temple":
					p["clear"] = 8.0
					b["clear"] = 12.0
				paths.append(p)
				basins.append(b)
				made += 1
				placed = true
				break


## True if p keeps `margin` metres clear of every basin, path and the
## sinkhole (segments touching `from`, the branch's own root, excepted).
func _clear_of_network(p: Vector2, margin: float, from: Vector2) -> bool:
	for b in basins:
		if p.distance_to(b.c) < float(b.r) + margin:
			return false
	if sink.has("c") and p.distance_to(sink.c) < float(sink.r_top) + margin:
		return false
	for pa in paths:
		var pts: Array = pa.pts
		for i in pts.size() - 1:
			var a: Vector4 = pts[i]
			var b: Vector4 = pts[i + 1]
			var a2 := Vector2(a.x, a.y)
			var b2 := Vector2(b.x, b.y)
			if a2.distance_to(from) < 1.0 or b2.distance_to(from) < 1.0:
				continue
			var q := Geometry2D.get_closest_point_to_segment(p, a2, b2)
			if p.distance_to(q) < maxf(a.w, b.w) + float(pa.wall) + margin:
				return false
	return true


func _stretch(s: float) -> void:
	# Tunnel ends keep their exact offset from the sinkhole and the cenote,
	# which only move as a whole: a stretched offset would put a mouth into
	# the wall.
	var old_sink: Vector2 = sink.get("c", Vector2.ZERO)
	var fin := basin("cenote")
	var old_fin: Vector2 = fin.get("c", Vector2.ZERO)
	var ends: Array = []
	for t in tunnels:
		var tp: Array = t.pts
		# The first two and last two points: the mouth and the bend behind
		# it keep their shape, so the tube still meets the sinkhole wall
		# where its hole was cut.
		var keep := 2 if tp.size() >= 5 else 1
		var offs: Array = []
		for i in tp.size():
			var q: Vector3 = tp[i]
			if i < keep:
				offs.append([true, Vector2(q.x, q.z) - old_sink])
			elif i >= tp.size() - keep:
				offs.append([false, Vector2(q.x, q.z) - old_fin])
			else:
				offs.append(null)
		ends.append(offs)
	# Path points that open into a basin keep their offset from it, so every
	# junction stays as wide and as short as it was drawn.
	var anchors: Array = []  # per path: per point [basin, offset] or null
	for p in paths:
		var per: Array = []
		for v4 in p.pts:
			var v: Vector4 = v4
			var best = null
			var best_d := INF
			for b in basins:
				var dd := Vector2(v.x, v.y).distance_to(b.c)
				if dd < float(b.r) + 14.0 and dd < best_d:
					best_d = dd
					best = [b, Vector2(v.x, v.y) - b.c]
			per.append(best)
		anchors.append(per)
	for k in paths.size():
		var pts: Array = paths[k].pts
		for i in pts.size():
			var v: Vector4 = pts[i]
			v.y *= s
			pts[i] = v
	for b in basins:
		var c: Vector2 = b.c
		b.c = Vector2(c.x, c.y * s)
	if sink.has("c"):
		sink.c = Vector2(sink.c.x, sink.c.y * s)
	for k in paths.size():
		var pts: Array = paths[k].pts
		for i in pts.size():
			var an = anchors[k][i]
			if an != null:
				var v: Vector4 = pts[i]
				var q: Vector2 = an[0].c + an[1]
				pts[i] = Vector4(q.x, q.y, v.z, v.w)
	var new_sink: Vector2 = sink.get("c", Vector2.ZERO)
	var new_fin: Vector2 = fin.get("c", Vector2.ZERO)
	for k in tunnels.size():
		var tp: Array = tunnels[k].pts
		for i in tp.size():
			var q: Vector3 = tp[i]
			q.z *= s
			tp[i] = q
		for i in tp.size():
			var e = ends[k][i]
			if e != null:
				var q2: Vector3 = tp[i]
				var o: Vector2 = (new_sink if e[0] else new_fin) + e[1]
				tp[i] = Vector3(o.x, q2.y, o.y)
	if bell.has("c"):
		var bc: Vector3 = bell.c
		bc.z *= s
		bell.c = bc
	for i in route.size():
		route[i].z *= s


## Each tunnel end gets one more point, out into the basin and up, so the
## whole mouth opens into water above the floor. A mouth that dips under the
## floor would let divers swim out of the cave into the void under the map.
func _open_tunnel_ends() -> void:
	for t in tunnels:
		var pts: Array[Vector3] = t.pts
		var reach: float = float(t.r) * 1.55 + 1.2
		var a := _mouth_point(pts[1], pts[0], reach)
		var b := _mouth_point(pts[-2], pts[-1], reach)
		pts.push_front(a)
		pts.push_back(b)


## Goes on out of the tunnel until the mouth (its full flared ring) can sit
## above the floor without a steep climb; takes the gentlest spot found.
func _mouth_point(inner: Vector3, end: Vector3, reach: float) -> Vector3:
	var dir := Vector3(end.x - inner.x, 0.0, end.z - inner.z).normalized()
	var best := Vector3.ZERO
	var best_slope := INF
	for step in [4.5, 7.0, 9.5, 12.0, 15.0]:
		var q: Vector3 = end + dir * float(step)
		var fl := floor_height(q.x, q.z)
		for k in 8:
			var a := TAU * k / 8.0
			fl = maxf(fl, floor_height(q.x + cos(a) * reach, q.z + sin(a) * reach))
		q.y = maxf(end.y + 1.0, fl + reach)
		var slope: float = (q.y - end.y) / float(step)
		if slope < best_slope:
			best_slope = slope
			best = q
		if slope < 0.6:
			break
	return best


# ---------------------------------------------------------------- the map

func _v(x: float, z: float, depth: float, w: float, jit: float = 5.0) -> Vector4:
	return Vector4(mirror * x + _rng.randf_range(-jit, jit), z + _rng.randf_range(-jit, jit),
			depth + _rng.randf_range(-1.0, 1.0), w * _rng.randf_range(0.88, 1.12))


func _xz(x: float, z: float) -> Vector2:
	return Vector2(mirror * x, z)


func _define() -> void:
	basins.append({"id": "lagoon", "c": _xz(0, 6), "r": 36.0, "depth": 7.0, "wall": 16.0, "style": Style.BASIN, "prog": 0.0})
	paths.append({"id": "kelp", "wall": 9.0, "style": Style.KELP, "prog": Vector2(0.05, 0.38), "pts": [
			_v(-14, -20, 7.0, 8.0, 2.0), _v(-42, -55, 9.0, 7.0), _v(-70, -92, 12.0, 8.0), _v(-82, -138, 15.0, 6.5),
			_v(-64, -176, 19.0, 7.5), _v(-36, -204, 23.0, 9.0), _v(-18, -222, 26.0, 11.0, 2.0)]})
	paths.append({"id": "terraces", "wall": 13.0, "style": Style.TERRACE, "prog": Vector2(0.05, 0.38), "pts": [
			_v(16, -22, 8.0, 12.0, 2.0), _v(48, -60, 10.0, 15.0), _v(82, -98, 13.0, 16.0), _v(96, -145, 17.0, 14.0),
			_v(72, -190, 22.0, 14.0), _v(38, -214, 25.0, 12.0), _v(18, -226, 27.0, 12.0, 2.0)]})
	paths.append({"id": "hollow_path", "wall": 8.0, "style": Style.KELP, "prog": Vector2(0.22, 0.24), "pts": [
			_v(-70, -96, 12.0, 6.0, 1.0), _v(-104, -92, 12.0, 6.0), _v(-128, -74, 13.0, 7.0, 2.0)]})
	basins.append({"id": "kelp_hollow", "c": _xz(-134, -68), "r": 15.0, "depth": 14.0, "wall": 10.0, "style": Style.KELP, "prog": 0.24})
	paths.append({"id": "garden_path", "wall": 10.0, "style": Style.PLAIN, "prog": Vector2(0.25, 0.27), "pts": [
			_v(94, -140, 17.0, 8.0, 1.0), _v(130, -128, 15.0, 8.0), _v(150, -106, 15.0, 9.0, 2.0)]})
	basins.append({"id": "coral_garden", "c": _xz(154, -100), "r": 17.0, "depth": 15.0, "wall": 11.0, "style": Style.BASIN, "prog": 0.27})
	basins.append({"id": "wreck_basin", "c": _xz(0, -246), "r": 44.0, "depth": 28.0, "wall": 13.0, "style": Style.BASIN, "prog": 0.42})
	paths.append({"id": "ruins_path", "wall": 9.0, "style": Style.PLAIN, "prog": Vector2(0.45, 0.47), "pts": [
			_v(30, -268, 29.0, 8.0, 1.0), _v(66, -288, 32.0, 7.5), _v(96, -276, 34.0, 9.0, 2.0)]})
	basins.append({"id": "ruins", "c": _xz(102, -274), "r": 16.0, "depth": 35.0, "wall": 10.0, "style": Style.BASIN, "prog": 0.47})
	paths.append({"id": "to_sink", "wall": 12.0, "style": Style.PLAIN, "prog": Vector2(0.48, 0.52), "pts": [
			_v(-2, -280, 29.0, 14.0, 1.0), _v(-8, -300, 30.0, 14.0, 1.0)]})
	var sc := _xz(-10, -334)
	sink = {"c": sc, "r_top": 29.0, "r_out": 25.0, "r_in": 20.0, "r_bot": 11.0, "top": 30.0, "bottom": 56.0}
	basins.append({"id": "sink_rim", "c": sc, "r": 33.0, "depth": 30.0, "wall": 10.0, "style": Style.BASIN, "prog": 0.55})
	basins.append({"id": "cenote", "c": _xz(0, -492), "r": 36.0, "depth": 60.0, "wall": 9.0, "style": Style.BASIN, "prog": 0.92})
	var fc: Vector2 = basins[-1].c
	# Tunnels from the sinkhole floor to the deep cenote (world-space points).
	var long_pts: Array[Vector3] = [
		_p3(sc + _xz(-0.85, -0.5).normalized() * 8.0, -53.2),
		_p3(_jxz(-44, -352), -54.5), _p3(_jxz(-68, -382), -55.0), _p3(_jxz(-64, -420), -56.5),
		_p3(_jxz(-40, -452), -57.5), _p3(fc + _xz(-0.55, 0.84).normalized() * 30.0, -57.0)]
	tunnels.append({"id": "tunnel_long", "pts": long_pts, "r": 3.3, "prog": Vector2(0.66, 0.88)})
	var short_pts: Array[Vector3] = [
		_p3(sc + _xz(0.45, -0.9).normalized() * 8.0, -53.4),
		_p3(_jxz(6, -378), -55.0), _p3(_jxz(13, -414), -56.0), _p3(fc + _xz(0.2, 1.0).normalized() * 30.0, -57.2)]
	tunnels.append({"id": "tunnel_short", "pts": short_pts, "r": 2.5, "prog": Vector2(0.66, 0.8)})
	bell = {"c": long_pts[2] + Vector3(0, 4.5, 0), "r": Vector3(7.5, 6.5, 7.5)}
	# Main route through open water.
	route.clear()
	route.append(Vector3(basins[0].c.x, -3.0, basins[0].c.y))
	for v in path("terraces").pts:
		route.append(Vector3(v.x, -v.z + 4.0, v.y))
	var wb := basin("wreck_basin")
	route.append(Vector3(wb.c.x, -wb.depth + 6.0, wb.c.y))
	for v in path("to_sink").pts:
		route.append(Vector3(v.x, -v.z + 5.0, v.y))
	route.append(Vector3(sc.x, -40.0, sc.y))
	route.append(Vector3(sc.x, -50.0, sc.y))
	for v in short_pts:
		route.append(v)
	route.append(Vector3(fc.x, -50.0, fc.y))


## Zone 2, "Cargo Graveyard": a trench 66–126 m deep where a whole fleet
## went down. Same roles as Zone 1, a different shape:
##
##   Drop cage (start) ─┬─ Hull Run (narrow, winding) ── Anchor Field (dead end)
##                      └─ Container Terraces (wide, stepped, air pocket) ── Cold Seep
##   both ── Freighter Graveyard (broken freighter, diving bell) ── Ferry Wreck (dead end)
##        └─ The Drop (spiral ledge, 94 → 120 m)
##             ├─ Long Tunnel (dark, air bell)            ─┐
##             └─ Old Pipeline (tight, current against you) ┴─ Graveyard Deep (safe room)
func _define_z2() -> void:
	basins.append({"id": "lagoon", "c": _xz(70, 10), "r": 30.0, "depth": 66.0, "wall": 14.0, "style": Style.BASIN, "prog": 0.0})
	paths.append({"id": "kelp", "wall": 8.0, "style": Style.KELP, "prog": Vector2(0.05, 0.38), "pts": [
			_v(46, -14, 67.0, 7.5, 2.0), _v(8, -46, 69.0, 7.0), _v(-40, -78, 72.0, 7.5), _v(-92, -112, 75.0, 6.5),
			_v(-112, -160, 78.0, 7.0), _v(-80, -204, 82.0, 8.0), _v(-30, -232, 86.0, 10.0, 2.0)]})
	paths.append({"id": "terraces", "wall": 12.0, "style": Style.TERRACE, "prog": Vector2(0.05, 0.38), "pts": [
			_v(82, -20, 67.0, 12.0, 2.0), _v(106, -64, 70.0, 15.0), _v(118, -112, 73.0, 16.0), _v(100, -160, 77.0, 15.0),
			_v(66, -200, 82.0, 14.0), _v(30, -224, 85.0, 12.0), _v(8, -236, 87.0, 12.0, 2.0)]})
	paths.append({"id": "hollow_path", "wall": 8.0, "style": Style.KELP, "prog": Vector2(0.22, 0.24), "pts": [
			_v(-92, -112, 75.0, 6.0, 1.0), _v(-128, -100, 76.0, 6.0), _v(-156, -78, 78.0, 7.0, 2.0)]})
	basins.append({"id": "kelp_hollow", "c": _xz(-162, -70), "r": 17.0, "depth": 80.0, "wall": 10.0, "style": Style.BASIN, "prog": 0.24})
	paths.append({"id": "garden_path", "wall": 10.0, "style": Style.PLAIN, "prog": Vector2(0.25, 0.27), "pts": [
			_v(118, -112, 73.0, 8.0, 1.0), _v(150, -128, 76.0, 8.0), _v(166, -156, 78.0, 9.0, 2.0)]})
	basins.append({"id": "coral_garden", "c": _xz(168, -164), "r": 18.0, "depth": 82.0, "wall": 11.0, "style": Style.BASIN, "prog": 0.27})
	basins.append({"id": "wreck_basin", "c": _xz(-8, -272), "r": 50.0, "depth": 92.0, "wall": 13.0, "style": Style.BASIN, "prog": 0.42})
	paths.append({"id": "ruins_path", "wall": 9.0, "style": Style.PLAIN, "prog": Vector2(0.45, 0.47), "pts": [
			_v(-44, -290, 93.0, 8.0, 1.0), _v(-84, -306, 95.0, 8.0), _v(-116, -296, 97.0, 9.0, 2.0)]})
	basins.append({"id": "ruins", "c": _xz(-128, -292), "r": 21.0, "depth": 99.0, "wall": 10.0, "style": Style.BASIN, "prog": 0.47})
	paths.append({"id": "to_sink", "wall": 12.0, "style": Style.PLAIN, "prog": Vector2(0.48, 0.52), "pts": [
			_v(14, -312, 93.0, 14.0, 1.0), _v(22, -328, 94.0, 14.0, 1.0)]})
	var sc := _xz(26, -362)
	sink = {"c": sc, "r_top": 29.0, "r_out": 25.0, "r_in": 20.0, "r_bot": 11.0, "top": 94.0, "bottom": 120.0}
	basins.append({"id": "sink_rim", "c": sc, "r": 33.0, "depth": 94.0, "wall": 10.0, "style": Style.BASIN, "prog": 0.55})
	basins.append({"id": "cenote", "c": _xz(10, -508), "r": 36.0, "depth": 124.0, "wall": 9.0, "style": Style.BASIN, "prog": 0.92})
	var fc: Vector2 = basins[-1].c
	var long_pts: Array[Vector3] = [
		_p3(sc + _xz(0.85, -0.5).normalized() * 8.0, -117.2),
		_p3(_jxz(66, -384), -118.5), _p3(_jxz(84, -416), -119.0), _p3(_jxz(74, -450), -120.5),
		_p3(_jxz(48, -478), -121.5), _p3(fc + _xz(0.55, 0.84).normalized() * 30.0, -121.0)]
	tunnels.append({"id": "tunnel_long", "pts": long_pts, "r": 3.3, "prog": Vector2(0.66, 0.88)})
	var short_pts: Array[Vector3] = [
		_p3(sc + _xz(-0.45, -0.9).normalized() * 8.0, -117.4),
		_p3(_jxz(14, -400), -119.0), _p3(_jxz(4, -438), -120.0), _p3(fc + _xz(-0.2, 1.0).normalized() * 30.0, -121.2)]
	tunnels.append({"id": "tunnel_short", "pts": short_pts, "r": 2.6, "prog": Vector2(0.66, 0.8)})
	bell = {"c": long_pts[2] + Vector3(0, 4.5, 0), "r": Vector3(7.5, 6.5, 7.5)}
	route.clear()
	var st: Dictionary = basins[0]
	route.append(Vector3(st.c.x, -60.0, st.c.y))
	for v in path("terraces").pts:
		route.append(Vector3(v.x, -v.z + 4.0, v.y))
	var wb := basin("wreck_basin")
	route.append(Vector3(wb.c.x, -wb.depth + 6.0, wb.c.y))
	for v in path("to_sink").pts:
		route.append(Vector3(v.x, -v.z + 5.0, v.y))
	route.append(Vector3(sc.x, -104.0, sc.y))
	route.append(Vector3(sc.x, -114.0, sc.y))
	for v in short_pts:
		route.append(v)
	route.append(Vector3(fc.x, -114.0, fc.y))


## Zone 3 – "Cavern Depths", map "Flooded Mine" (GDD section 4): the same
## roles as Zone 2 (start, two routes, two dead ends, a central cavern, a
## side cavern, the shaft down, two tunnels, the deep cavern with the safe
## room) but closed in by a rock roof that follows the floor ("clear" is
## the headroom), so the passages are low and tight and only the caverns
## open up.
func _define_z3() -> void:
	basins.append({"id": "lagoon", "c": _xz(-64, 6), "r": 22.0, "depth": 132.0, "wall": 10.0, "style": Style.BASIN, "prog": 0.0, "clear": 16.0})
	# Mine Gallery: the old haulage way, narrow and winding (route 1).
	paths.append({"id": "kelp", "wall": 6.0, "style": Style.PLAIN, "prog": Vector2(0.05, 0.38), "clear": 8.0, "pts": [
			_v(-76, -16, 133.0, 5.5, 1.5), _v(-104, -48, 135.0, 5.0), _v(-96, -90, 137.0, 5.5), _v(-128, -126, 140.0, 5.0),
			_v(-116, -170, 143.0, 5.5), _v(-74, -200, 147.0, 6.0), _v(-36, -232, 151.0, 8.0, 2.0)]})
	# Crystal Rift: a wider natural fissure with ledges (route 2).
	paths.append({"id": "terraces", "wall": 10.0, "style": Style.TERRACE, "prog": Vector2(0.05, 0.38), "clear": 13.0, "pts": [
			_v(-44, -14, 133.0, 10.0, 1.5), _v(-10, -56, 136.0, 12.0), _v(38, -96, 139.0, 13.0), _v(64, -142, 142.0, 13.0),
			_v(56, -186, 146.0, 14.0), _v(28, -214, 149.0, 12.0), _v(4, -234, 151.0, 11.0, 2.0)]})
	paths.append({"id": "hollow_path", "wall": 6.0, "style": Style.PLAIN, "prog": Vector2(0.22, 0.24), "clear": 7.0, "pts": [
			_v(-128, -126, 140.0, 4.5, 1.0), _v(-160, -112, 141.0, 4.5), _v(-182, -88, 143.0, 5.5, 2.0)]})
	basins.append({"id": "kelp_hollow", "c": _xz(-188, -78), "r": 15.0, "depth": 145.0, "wall": 8.0, "style": Style.BASIN, "prog": 0.24, "clear": 12.0})
	paths.append({"id": "garden_path", "wall": 8.0, "style": Style.PLAIN, "prog": Vector2(0.25, 0.27), "clear": 8.0, "pts": [
			_v(64, -142, 142.0, 6.0, 1.0), _v(104, -150, 144.0, 6.0), _v(134, -176, 146.0, 7.0, 2.0)]})
	basins.append({"id": "coral_garden", "c": _xz(140, -186), "r": 16.0, "depth": 148.0, "wall": 9.0, "style": Style.BASIN, "prog": 0.27, "clear": 13.0})
	basins.append({"id": "wreck_basin", "c": _xz(-14, -276), "r": 44.0, "depth": 156.0, "wall": 11.0, "style": Style.BASIN, "prog": 0.42, "clear": 26.0})
	paths.append({"id": "ruins_path", "wall": 7.0, "style": Style.PLAIN, "prog": Vector2(0.45, 0.47), "clear": 8.0, "pts": [
			_v(-46, -294, 157.0, 6.0, 1.0), _v(-86, -312, 159.0, 6.0), _v(-118, -304, 161.0, 7.0, 2.0)]})
	basins.append({"id": "ruins", "c": _xz(-130, -300), "r": 20.0, "depth": 163.0, "wall": 9.0, "style": Style.BASIN, "prog": 0.47, "clear": 16.0})
	paths.append({"id": "to_sink", "wall": 10.0, "style": Style.PLAIN, "prog": Vector2(0.48, 0.52), "clear": 11.0, "pts": [
			_v(12, -314, 157.0, 11.0, 1.0), _v(22, -330, 158.0, 11.0, 1.0)]})
	var sc := _xz(28, -364)
	sink = {"c": sc, "r_top": 27.0, "r_out": 23.0, "r_in": 18.0, "r_bot": 11.0, "top": 160.0, "bottom": 186.0}
	basins.append({"id": "sink_rim", "c": sc, "r": 31.0, "depth": 160.0, "wall": 9.0, "style": Style.BASIN, "prog": 0.55, "clear": 18.0})
	basins.append({"id": "cenote", "c": _xz(8, -510), "r": 34.0, "depth": 190.0, "wall": 8.0, "style": Style.BASIN, "prog": 0.92, "clear": 22.0})
	var fc: Vector2 = basins[-1].c
	var long_pts: Array[Vector3] = [
		_p3(sc + _xz(0.85, -0.5).normalized() * 8.0, -183.2),
		_p3(_jxz(70, -388), -184.5), _p3(_jxz(88, -420), -185.0), _p3(_jxz(76, -452), -186.5),
		_p3(_jxz(46, -480), -187.5), _p3(fc + _xz(0.55, 0.84).normalized() * 28.0, -187.0)]
	tunnels.append({"id": "tunnel_long", "pts": long_pts, "r": 3.1, "prog": Vector2(0.66, 0.88)})
	var short_pts: Array[Vector3] = [
		_p3(sc + _xz(-0.45, -0.9).normalized() * 8.0, -183.4),
		_p3(_jxz(12, -402), -185.0), _p3(_jxz(2, -440), -186.0), _p3(fc + _xz(-0.2, 1.0).normalized() * 28.0, -187.2)]
	tunnels.append({"id": "tunnel_short", "pts": short_pts, "r": 2.5, "prog": Vector2(0.66, 0.8)})
	bell = {"c": long_pts[2] + Vector3(0, 4.5, 0), "r": Vector3(7.0, 6.0, 7.0)}
	route.clear()
	var st: Dictionary = basins[0]
	route.append(Vector3(st.c.x, -st.depth + 6.0, st.c.y))
	for v in path("terraces").pts:
		route.append(Vector3(v.x, -v.z + 4.0, v.y))
	var wb := basin("wreck_basin")
	route.append(Vector3(wb.c.x, -wb.depth + 6.0, wb.c.y))
	for v in path("to_sink").pts:
		route.append(Vector3(v.x, -v.z + 4.0, v.y))
	route.append(Vector3(sc.x, -170.0, sc.y))
	route.append(Vector3(sc.x, -180.0, sc.y))
	for v in short_pts:
		route.append(v)
	route.append(Vector3(fc.x, -180.0, fc.y))


## Zone 4 – "Midnight Abyss" (GDD section 4): open, dark water at the foot
## of a trench wall under a far-off overhang. Same roles as the zones above:
## the Trench Wall (narrow ledges, route 1), the Vent Fields (wide, black
## smokers, route 2), the Black Reef and the Brine Pool (dead ends), the
## Abyssal Plain (central, the lost submersible), the Vent Mound (side), the
## Pit down to the tunnels and the deep basin with the safe room.
func _define_z4() -> void:
	basins.append({"id": "lagoon", "c": _xz(10, 8), "r": 26.0, "depth": 200.0, "wall": 14.0, "style": Style.BASIN, "prog": 0.0})
	paths.append({"id": "kelp", "wall": 9.0, "style": Style.PLAIN, "prog": Vector2(0.05, 0.38), "pts": [
			_v(-2, -4, 200.5, 8.0, 1.0), _v(-14, -20, 201.0, 7.5, 2.0), _v(-58, -44, 204.0, 6.5), _v(-110, -76, 207.0, 7.0), _v(-140, -124, 210.0, 6.5),
			_v(-128, -176, 214.0, 7.0), _v(-86, -214, 218.0, 8.0), _v(-36, -240, 222.0, 10.0, 2.0)]})
	paths.append({"id": "terraces", "wall": 14.0, "style": Style.PLAIN, "prog": Vector2(0.05, 0.38), "pts": [
			_v(28, -20, 201.0, 14.0, 2.0), _v(62, -62, 204.0, 17.0), _v(96, -110, 207.0, 18.0), _v(92, -160, 211.0, 17.0),
			_v(60, -202, 216.0, 15.0), _v(26, -226, 220.0, 13.0), _v(6, -240, 222.0, 12.0, 2.0)]})
	paths.append({"id": "hollow_path", "wall": 8.0, "style": Style.PLAIN, "prog": Vector2(0.22, 0.24), "pts": [
			_v(-140, -124, 210.0, 6.0, 1.0), _v(-170, -108, 211.0, 6.0), _v(-190, -84, 213.0, 7.0, 2.0)]})
	basins.append({"id": "kelp_hollow", "c": _xz(-194, -74), "r": 17.0, "depth": 215.0, "wall": 10.0, "style": Style.BASIN, "prog": 0.24})
	paths.append({"id": "garden_path", "wall": 10.0, "style": Style.PLAIN, "prog": Vector2(0.25, 0.27), "pts": [
			_v(96, -110, 207.0, 8.0, 1.0), _v(136, -122, 209.0, 8.0), _v(162, -150, 211.0, 9.0, 2.0)]})
	basins.append({"id": "coral_garden", "c": _xz(168, -160), "r": 18.0, "depth": 213.0, "wall": 11.0, "style": Style.BASIN, "prog": 0.27})
	basins.append({"id": "wreck_basin", "c": _xz(-14, -282), "r": 52.0, "depth": 228.0, "wall": 13.0, "style": Style.BASIN, "prog": 0.42})
	paths.append({"id": "ruins_path", "wall": 9.0, "style": Style.PLAIN, "prog": Vector2(0.45, 0.47), "pts": [
			_v(-52, -300, 228.0, 8.0, 1.0), _v(-92, -318, 230.0, 8.0), _v(-124, -308, 232.0, 9.0, 2.0)]})
	basins.append({"id": "ruins", "c": _xz(-136, -304), "r": 22.0, "depth": 234.0, "wall": 10.0, "style": Style.BASIN, "prog": 0.47})
	paths.append({"id": "to_sink", "wall": 12.0, "style": Style.PLAIN, "prog": Vector2(0.48, 0.52), "pts": [
			_v(14, -322, 228.0, 14.0, 1.0), _v(22, -338, 229.0, 14.0, 1.0)]})
	var sc := _xz(28, -372)
	sink = {"c": sc, "r_top": 29.0, "r_out": 25.0, "r_in": 20.0, "r_bot": 11.0, "top": 230.0, "bottom": 254.0}
	basins.append({"id": "sink_rim", "c": sc, "r": 33.0, "depth": 230.0, "wall": 10.0, "style": Style.BASIN, "prog": 0.55})
	basins.append({"id": "cenote", "c": _xz(10, -512), "r": 36.0, "depth": 258.0, "wall": 9.0, "style": Style.BASIN, "prog": 0.92})
	var fc: Vector2 = basins[-1].c
	var long_pts: Array[Vector3] = [
		_p3(sc + _xz(0.85, -0.5).normalized() * 8.0, -251.2),
		_p3(_jxz(68, -394), -252.5), _p3(_jxz(86, -424), -253.0), _p3(_jxz(74, -456), -254.5),
		_p3(_jxz(48, -482), -255.5), _p3(fc + _xz(0.55, 0.84).normalized() * 30.0, -255.0)]
	tunnels.append({"id": "tunnel_long", "pts": long_pts, "r": 3.3, "prog": Vector2(0.66, 0.88)})
	var short_pts: Array[Vector3] = [
		_p3(sc + _xz(-0.45, -0.9).normalized() * 8.0, -251.4),
		_p3(_jxz(14, -408), -253.0), _p3(_jxz(4, -442), -254.0), _p3(fc + _xz(-0.2, 1.0).normalized() * 30.0, -255.2)]
	tunnels.append({"id": "tunnel_short", "pts": short_pts, "r": 2.6, "prog": Vector2(0.66, 0.8)})
	bell = {"c": long_pts[2] + Vector3(0, 4.5, 0), "r": Vector3(7.5, 6.5, 7.5)}
	route.clear()
	var st: Dictionary = basins[0]
	route.append(Vector3(st.c.x, -st.depth + 8.0, st.c.y))
	for v in path("terraces").pts:
		route.append(Vector3(v.x, -v.z + 4.0, v.y))
	var wb := basin("wreck_basin")
	route.append(Vector3(wb.c.x, -wb.depth + 6.0, wb.c.y))
	for v in path("to_sink").pts:
		route.append(Vector3(v.x, -v.z + 5.0, v.y))
	route.append(Vector3(sc.x, -240.0, sc.y))
	route.append(Vector3(sc.x, -248.0, sc.y))
	for v in short_pts:
		route.append(v)
	route.append(Vector3(fc.x, -248.0, fc.y))


## Zone 5 – "The Lost City" (GDD section 4): a drowned city under a vast
## dome of rock. The Aqueduct (narrow, route 1), the Grand Avenue (wide,
## statues and sentinels, route 2), the Hall of Pillars and the Glyph Garden
## (dead ends with traps), the Drowned Plaza (central), the Sunken Temple
## (side), the Well down to the tunnels and the Core Vault.
func _define_z5() -> void:
	basins.append({"id": "lagoon", "c": _xz(-6, 10), "r": 24.0, "depth": 270.0, "wall": 14.0, "style": Style.BASIN, "prog": 0.0})
	paths.append({"id": "kelp", "wall": 9.0, "style": Style.PLAIN, "prog": Vector2(0.05, 0.38), "pts": [
			_v(-14, -2, 270.5, 8.0, 1.0), _v(-30, -26, 271.0, 7.5, 2.0), _v(-76, -50, 274.0, 7.0), _v(-122, -88, 277.0, 7.0),
			_v(-146, -138, 280.0, 6.5), _v(-120, -190, 284.0, 7.0), _v(-74, -226, 288.0, 8.0), _v(-30, -246, 292.0, 10.0, 2.0)]})
	paths.append({"id": "terraces", "wall": 14.0, "style": Style.PLAIN, "prog": Vector2(0.05, 0.38), "pts": [
			_v(14, -18, 271.0, 14.0, 2.0), _v(42, -64, 274.0, 16.0), _v(70, -112, 277.0, 17.0), _v(74, -164, 281.0, 17.0),
			_v(52, -206, 286.0, 15.0), _v(24, -232, 290.0, 13.0), _v(6, -246, 292.0, 12.0, 2.0)]})
	paths.append({"id": "hollow_path", "wall": 8.0, "style": Style.PLAIN, "prog": Vector2(0.22, 0.24), "pts": [
			_v(-146, -138, 280.0, 6.0, 1.0), _v(-176, -124, 281.0, 6.0), _v(-198, -100, 283.0, 7.0, 2.0)]})
	basins.append({"id": "kelp_hollow", "c": _xz(-204, -88), "r": 18.0, "depth": 285.0, "wall": 10.0, "style": Style.BASIN, "prog": 0.24})
	paths.append({"id": "garden_path", "wall": 10.0, "style": Style.PLAIN, "prog": Vector2(0.25, 0.27), "pts": [
			_v(70, -112, 277.0, 8.0, 1.0), _v(112, -126, 279.0, 8.0), _v(144, -150, 281.0, 9.0, 2.0)]})
	basins.append({"id": "coral_garden", "c": _xz(152, -162), "r": 19.0, "depth": 283.0, "wall": 11.0, "style": Style.BASIN, "prog": 0.27})
	basins.append({"id": "wreck_basin", "c": _xz(-14, -290), "r": 50.0, "depth": 296.0, "wall": 13.0, "style": Style.BASIN, "prog": 0.42})
	paths.append({"id": "ruins_path", "wall": 9.0, "style": Style.PLAIN, "prog": Vector2(0.45, 0.47), "pts": [
			_v(-52, -308, 296.0, 9.0, 1.0), _v(-92, -324, 298.0, 9.0), _v(-122, -314, 300.0, 10.0, 2.0)]})
	basins.append({"id": "ruins", "c": _xz(-138, -310), "r": 24.0, "depth": 302.0, "wall": 10.0, "style": Style.BASIN, "prog": 0.47})
	paths.append({"id": "to_sink", "wall": 12.0, "style": Style.PLAIN, "prog": Vector2(0.48, 0.52), "pts": [
			_v(14, -330, 296.0, 14.0, 1.0), _v(22, -346, 297.0, 14.0, 1.0)]})
	var sc := _xz(28, -380)
	sink = {"c": sc, "r_top": 29.0, "r_out": 25.0, "r_in": 20.0, "r_bot": 11.0, "top": 298.0, "bottom": 322.0}
	basins.append({"id": "sink_rim", "c": sc, "r": 33.0, "depth": 298.0, "wall": 10.0, "style": Style.BASIN, "prog": 0.55})
	basins.append({"id": "cenote", "c": _xz(10, -518), "r": 36.0, "depth": 326.0, "wall": 9.0, "style": Style.BASIN, "prog": 0.92})
	var fc: Vector2 = basins[-1].c
	var long_pts: Array[Vector3] = [
		_p3(sc + _xz(0.85, -0.5).normalized() * 8.0, -319.2),
		_p3(_jxz(68, -402), -320.5), _p3(_jxz(86, -432), -321.0), _p3(_jxz(74, -462), -322.5),
		_p3(_jxz(48, -488), -323.5), _p3(fc + _xz(0.55, 0.84).normalized() * 30.0, -323.0)]
	tunnels.append({"id": "tunnel_long", "pts": long_pts, "r": 3.3, "prog": Vector2(0.66, 0.88)})
	var short_pts: Array[Vector3] = [
		_p3(sc + _xz(-0.45, -0.9).normalized() * 8.0, -319.4),
		_p3(_jxz(14, -416), -321.0), _p3(_jxz(4, -448), -322.0), _p3(fc + _xz(-0.2, 1.0).normalized() * 30.0, -323.2)]
	tunnels.append({"id": "tunnel_short", "pts": short_pts, "r": 2.6, "prog": Vector2(0.66, 0.8)})
	bell = {"c": long_pts[2] + Vector3(0, 4.5, 0), "r": Vector3(7.5, 6.5, 7.5)}
	route.clear()
	var st: Dictionary = basins[0]
	route.append(Vector3(st.c.x, -st.depth + 8.0, st.c.y))
	for v in path("terraces").pts:
		route.append(Vector3(v.x, -v.z + 4.0, v.y))
	var wb := basin("wreck_basin")
	route.append(Vector3(wb.c.x, -wb.depth + 6.0, wb.c.y))
	for v in path("to_sink").pts:
		route.append(Vector3(v.x, -v.z + 5.0, v.y))
	route.append(Vector3(sc.x, -308.0, sc.y))
	route.append(Vector3(sc.x, -316.0, sc.y))
	for v in short_pts:
		route.append(v)
	route.append(Vector3(fc.x, -316.0, fc.y))


## Stage 2, the Kelp Forest: mirrored against the wrecks (start in the west,
## the drop in the west, the far dead end in the east). The wide route is a
## kelp-filled valley, the narrow one a rocky surge channel; a huge clearing
## (the "cathedral") is the central basin.
func _define_kelp() -> void:
	basins.append({"id": "lagoon", "c": _xz(-70, 8), "r": 30.0, "depth": 64.0, "wall": 14.0, "style": Style.BASIN, "prog": 0.0})
	# Surge Channel: narrow, rocky, swell-swept (route 1).
	paths.append({"id": "kelp", "wall": 7.0, "style": Style.PLAIN, "prog": Vector2(0.05, 0.38), "pts": [
			_v(-58, -2, 64.5, 7.5, 2.0), _v(-36, -22, 65.5, 6.5), _v(-4, -44, 67.0, 6.0), _v(48, -70, 70.0, 6.5), _v(98, -108, 73.0, 6.0),
			_v(118, -158, 77.0, 6.5), _v(84, -206, 81.0, 7.0), _v(30, -236, 85.0, 9.0, 2.0)]})
	# Kelp Valley: wide and gently stepped, thick with kelp (route 2).
	paths.append({"id": "terraces", "wall": 13.0, "style": Style.KELP, "prog": Vector2(0.05, 0.38), "pts": [
			_v(-78, -8, 64.5, 13.0, 2.0), _v(-108, -44, 66.5, 15.0), _v(-130, -84, 69.0, 16.0), _v(-136, -114, 71.0, 17.0), _v(-118, -164, 75.0, 16.0),
			_v(-82, -204, 80.0, 15.0), _v(-40, -230, 84.0, 13.0), _v(-12, -244, 86.0, 12.0, 2.0)]})
	paths.append({"id": "hollow_path", "wall": 8.0, "style": Style.PLAIN, "prog": Vector2(0.22, 0.24), "pts": [
			_v(98, -108, 73.0, 6.0, 1.0), _v(136, -96, 74.0, 6.0), _v(166, -78, 76.0, 7.0, 2.0)]})
	basins.append({"id": "kelp_hollow", "c": _xz(174, -70), "r": 17.0, "depth": 78.0, "wall": 10.0, "style": Style.BASIN, "prog": 0.24})
	paths.append({"id": "garden_path", "wall": 10.0, "style": Style.KELP, "prog": Vector2(0.25, 0.27), "pts": [
			_v(-136, -114, 71.0, 8.0, 1.0), _v(-166, -132, 73.0, 8.0), _v(-180, -160, 75.0, 9.0, 2.0)]})
	basins.append({"id": "coral_garden", "c": _xz(-184, -170), "r": 18.0, "depth": 77.0, "wall": 11.0, "style": Style.BASIN, "prog": 0.27})
	basins.append({"id": "wreck_basin", "c": _xz(10, -286), "r": 56.0, "depth": 92.0, "wall": 13.0, "style": Style.BASIN, "prog": 0.42})
	paths.append({"id": "ruins_path", "wall": 9.0, "style": Style.PLAIN, "prog": Vector2(0.45, 0.47), "pts": [
			_v(56, -300, 93.0, 8.0, 1.0), _v(96, -318, 95.0, 8.0), _v(128, -306, 97.0, 9.0, 2.0)]})
	basins.append({"id": "ruins", "c": _xz(142, -302), "r": 21.0, "depth": 99.0, "wall": 10.0, "style": Style.BASIN, "prog": 0.47})
	paths.append({"id": "to_sink", "wall": 12.0, "style": Style.PLAIN, "prog": Vector2(0.48, 0.52), "pts": [
			_v(-2, -312, 92.5, 14.0, 1.0), _v(-18, -334, 93.5, 14.0, 1.0), _v(-30, -352, 94.0, 14.0, 1.0)]})
	var sc := _xz(-36, -380)
	sink = {"c": sc, "r_top": 29.0, "r_out": 25.0, "r_in": 20.0, "r_bot": 11.0, "top": 94.0, "bottom": 120.0}
	basins.append({"id": "sink_rim", "c": sc, "r": 33.0, "depth": 94.0, "wall": 10.0, "style": Style.BASIN, "prog": 0.55})
	basins.append({"id": "cenote", "c": _xz(-14, -516), "r": 36.0, "depth": 124.0, "wall": 9.0, "style": Style.BASIN, "prog": 0.92})
	var fc: Vector2 = basins[-1].c
	var long_pts: Array[Vector3] = [
		_p3(sc + _xz(-0.85, -0.5).normalized() * 8.0, -117.2),
		_p3(_jxz(-76, -402), -118.5), _p3(_jxz(-94, -434), -119.0), _p3(_jxz(-84, -466), -120.5),
		_p3(_jxz(-56, -490), -121.5), _p3(fc + _xz(-0.55, 0.84).normalized() * 30.0, -121.0)]
	tunnels.append({"id": "tunnel_long", "pts": long_pts, "r": 3.3, "prog": Vector2(0.66, 0.88)})
	var short_pts: Array[Vector3] = [
		_p3(sc + _xz(0.45, -0.9).normalized() * 8.0, -117.4),
		_p3(_jxz(-22, -418), -119.0), _p3(_jxz(-10, -450), -120.0), _p3(fc + _xz(0.2, 1.0).normalized() * 30.0, -121.2)]
	tunnels.append({"id": "tunnel_short", "pts": short_pts, "r": 2.6, "prog": Vector2(0.66, 0.8)})
	bell = {"c": long_pts[2] + Vector3(0, 4.5, 0), "r": Vector3(7.5, 6.5, 7.5)}
	_route_through(sc, short_pts, fc, -104.0, -114.0, -55.0)


## Frozen Trench: a deep trench under a flat ice shelf (the roof, see
## FrozenTrench.roof). Mirrored from the mine, open instead of closed in,
## and much taller: the floor falls from 112 m to 180 m while the ice stays
## at about 96 m, so the walls rise high into the dark. Route 1 is a narrow
## gorge hung with brinicles, route 2 wide shelf terraces under the ice.
func _define_ice() -> void:
	basins.append({"id": "lagoon", "c": _xz(60, 8), "r": 26.0, "depth": 112.0, "wall": 12.0, "style": Style.BASIN, "prog": 0.0})
	paths.append({"id": "kelp", "wall": 8.0, "style": Style.PLAIN, "prog": Vector2(0.05, 0.38), "pts": [
			_v(78, -16, 113.0, 6.0, 1.5), _v(108, -52, 118.0, 5.5), _v(96, -96, 124.0, 5.0), _v(126, -134, 128.0, 5.5),
			_v(110, -176, 132.0, 6.0), _v(68, -206, 136.0, 6.5), _v(32, -232, 140.0, 8.0, 2.0)]})
	paths.append({"id": "terraces", "wall": 12.0, "style": Style.TERRACE, "prog": Vector2(0.05, 0.38), "pts": [
			_v(40, -14, 113.0, 11.0, 1.5), _v(6, -54, 115.0, 13.0), _v(-34, -90, 118.0, 14.0), _v(-56, -136, 121.0, 14.0),
			_v(-46, -182, 126.0, 14.0), _v(-18, -214, 132.0, 12.0), _v(6, -236, 138.0, 11.0, 2.0)]})
	paths.append({"id": "hollow_path", "wall": 7.0, "style": Style.PLAIN, "prog": Vector2(0.22, 0.24), "pts": [
			_v(126, -134, 128.0, 4.5, 1.0), _v(158, -120, 130.0, 4.5), _v(180, -96, 131.0, 5.5, 2.0)]})
	basins.append({"id": "kelp_hollow", "c": _xz(186, -86), "r": 15.0, "depth": 132.0, "wall": 9.0, "style": Style.BASIN, "prog": 0.24})
	paths.append({"id": "garden_path", "wall": 9.0, "style": Style.PLAIN, "prog": Vector2(0.25, 0.27), "pts": [
			_v(-56, -136, 121.0, 7.0, 1.0), _v(-98, -146, 122.0, 7.0), _v(-130, -170, 124.0, 8.0, 2.0)]})
	basins.append({"id": "coral_garden", "c": _xz(-138, -180), "r": 17.0, "depth": 125.0, "wall": 10.0, "style": Style.BASIN, "prog": 0.27})
	basins.append({"id": "wreck_basin", "c": _xz(16, -280), "r": 48.0, "depth": 144.0, "wall": 12.0, "style": Style.BASIN, "prog": 0.42})
	paths.append({"id": "ruins_path", "wall": 8.0, "style": Style.PLAIN, "prog": Vector2(0.45, 0.47), "pts": [
			_v(48, -296, 145.0, 7.0, 1.0), _v(88, -314, 147.0, 7.0), _v(120, -306, 149.0, 8.0, 2.0)]})
	basins.append({"id": "ruins", "c": _xz(132, -302), "r": 20.0, "depth": 150.0, "wall": 9.0, "style": Style.BASIN, "prog": 0.47})
	paths.append({"id": "to_sink", "wall": 10.0, "style": Style.PLAIN, "prog": Vector2(0.48, 0.52), "pts": [
			_v(-12, -318, 145.0, 11.0, 1.0), _v(-22, -332, 146.0, 11.0, 1.0)]})
	var sc := _xz(-30, -366)
	sink = {"c": sc, "r_top": 27.0, "r_out": 23.0, "r_in": 18.0, "r_bot": 11.0, "top": 148.0, "bottom": 176.0}
	basins.append({"id": "sink_rim", "c": sc, "r": 31.0, "depth": 148.0, "wall": 9.0, "style": Style.BASIN, "prog": 0.55})
	basins.append({"id": "cenote", "c": _xz(-8, -512), "r": 34.0, "depth": 180.0, "wall": 8.0, "style": Style.BASIN, "prog": 0.92})
	var fc: Vector2 = basins[-1].c
	var long_pts: Array[Vector3] = [
		_p3(sc + _xz(-0.85, -0.5).normalized() * 8.0, -173.2),
		_p3(_jxz(-70, -388), -174.5), _p3(_jxz(-88, -420), -175.0), _p3(_jxz(-76, -452), -176.5),
		_p3(_jxz(-46, -480), -177.5), _p3(fc + _xz(-0.55, 0.84).normalized() * 28.0, -177.0)]
	tunnels.append({"id": "tunnel_long", "pts": long_pts, "r": 3.1, "prog": Vector2(0.66, 0.88)})
	var short_pts: Array[Vector3] = [
		_p3(sc + _xz(0.45, -0.9).normalized() * 8.0, -173.4),
		_p3(_jxz(-12, -402), -175.0), _p3(_jxz(-2, -440), -176.0), _p3(fc + _xz(0.2, 1.0).normalized() * 28.0, -177.2)]
	tunnels.append({"id": "tunnel_short", "pts": short_pts, "r": 2.5, "prog": Vector2(0.66, 0.8)})
	bell = {"c": long_pts[2] + Vector3(0, 4.5, 0), "r": Vector3(7.0, 6.0, 7.0)}
	_route_through(sc, short_pts, fc, -158.0, -170.0, -104.0)


## Lantern Gardens: the kelp plan mirrored and sunk 50 m into a canyon
## under a rock overhang (LanternGardens.roof): 114 m at the start, 174 m
## at the far basin. Route 1 is the narrow channel the flash anemones
## line, route 2 the wide terraced gardens of lantern coral.
func _define_lumen() -> void:
	_define_kelp()
	_mirror_x()
	_shift(50.0)


## Ember Rift: the abyss trench mirrored (EmberRift puts in the lava).
func _define_rift() -> void:
	_define_z4()
	_mirror_x()
	# A shallower vent: the tunnels leave it higher up its wall.
	sink.bottom = 251.0
	for t in tunnels:
		var tp: Array[Vector3] = t.pts
		for i in tp.size():
			tp[i].y += 2.5 * (1.0 - float(i) / (tp.size() - 1))


## Caldera Heart: inside the volcano the way goes UP. The team arrives on
## the caldera floor at 340 m and climbs both routes to the central basin
## (300 m); the vent drops a little, then the tunnels climb steeply to the
## Heart chamber at 270 m, high under the dome.
func _define_caldera() -> void:
	_define_z5()
	_mirror_x()
	basin("lagoon").depth = 340.0
	for id in ["kelp", "terraces"]:
		var pts: Array = path(id).pts
		for i in pts.size():
			var v: Vector4 = pts[i]
			v.z = lerpf(339.0, 304.0, float(i) / (pts.size() - 1))
			pts[i] = v
	_set_depths("hollow_path", 319.0, 316.0)
	basin("kelp_hollow").depth = 315.0
	_set_depths("garden_path", 327.0, 324.0)
	basin("coral_garden").depth = 323.0
	basin("wreck_basin").depth = 300.0
	_set_depths("ruins_path", 300.0, 296.0)
	basin("ruins").depth = 295.0
	_set_depths("to_sink", 300.0, 299.0)
	sink.top = 298.0
	sink.bottom = 316.0
	basin("sink_rim").depth = 298.0
	basin("cenote").depth = 270.0
	var fc: Vector2 = basin("cenote").c
	for t in tunnels:
		var pts: Array[Vector3] = t.pts
		for i in pts.size():
			pts[i].y = lerpf(-313.0, -266.5, pow(float(i) / (pts.size() - 1), 0.85))
	bell = {"c": tunnel("tunnel_long").pts[2] + Vector3(0, 4.5, 0), "r": bell.r}
	_route_through(sink.c, tunnel("tunnel_short").pts, fc, -306.0, -312.0, -332.0, -262.0)


## Lake of the Dead (stage 4): the city's plan, 70 m shallower, so it is
## not the abyss's trench again. The central basin holds a lake of brine
## in a bowl pressed into its floor (dips), the shores are bone fields.
func _define_lake() -> void:
	_define_z5()
	_shift(-70.0)
	var wb := basin("wreck_basin")
	dips.append(Vector4(wb.c.x, wb.c.y, 30.0, 7.0))


## Drowned Temple (stage 5 after the lake): the mine's closed plan, mirrored
## and laid 130 m deeper; the roof follows the floor (temple halls and
## corridors), a little taller than the mine's.
func _define_temple() -> void:
	_define_z3()
	_mirror_x()
	_shift(130.0)
	for b in basins:
		b["clear"] = float(b.get("clear", 12.0)) * 1.2
	for p in paths:
		p["clear"] = float(p.get("clear", 8.0)) * 1.2


## Moves the whole plan dy metres deeper (negative: shallower).
func _shift(dy: float) -> void:
	for b in basins:
		b.depth = float(b.depth) + dy
	for p in paths:
		var pts: Array = p.pts
		for i in pts.size():
			var v: Vector4 = pts[i]
			v.z += dy
			pts[i] = v
	sink.top = float(sink.top) + dy
	sink.bottom = float(sink.bottom) + dy
	for t in tunnels:
		var tp: Array[Vector3] = t.pts
		for i in tp.size():
			tp[i].y -= dy
	bell.c = (bell.c as Vector3) - Vector3(0, dy, 0)
	for i in route.size():
		route[i].y -= dy


func _set_depths(id: String, d0: float, d1: float) -> void:
	var pts: Array = path(id).pts
	for i in pts.size():
		var v: Vector4 = pts[i]
		v.z = lerpf(d0, d1, float(i) / maxf(1.0, pts.size() - 1))
		pts[i] = v


## Mirrors the plan east-west (x -> -x), so a world built on another
## world's plan does not feel the same.
func _mirror_x() -> void:
	mirror = -mirror  # the sinkhole's ledge and the side gullies follow it
	for b in basins:
		b.c = Vector2(-b.c.x, b.c.y)
	for p in paths:
		var pts: Array = p.pts
		for i in pts.size():
			var v: Vector4 = pts[i]
			pts[i] = Vector4(-v.x, v.y, v.z, v.w)
	sink.c = Vector2(-sink.c.x, sink.c.y)
	for t in tunnels:
		var tp: Array[Vector3] = t.pts
		for i in tp.size():
			tp[i].x = -tp[i].x
	bell.c = Vector3(-bell.c.x, bell.c.y, bell.c.z)
	for i in route.size():
		route[i].x = -route[i].x


## The tests' route: start basin, the wide route, the central basin, the
## approach, down the drop and through the short tunnel to the end.
func _route_through(sc: Vector2, short_pts: Array[Vector3], fc: Vector2, sink_y0: float, sink_y1: float, start_y: float, end_y: float = NAN) -> void:
	route.clear()
	var st: Dictionary = basins[0]
	route.append(Vector3(st.c.x, start_y, st.c.y))
	for v in path("terraces").pts:
		route.append(Vector3(v.x, -v.z + 4.0, v.y))
	var wb := basin("wreck_basin")
	route.append(Vector3(wb.c.x, -wb.depth + 6.0, wb.c.y))
	for v in path("to_sink").pts:
		route.append(Vector3(v.x, -v.z + 5.0, v.y))
	route.append(Vector3(sc.x, sink_y0, sc.y))
	route.append(Vector3(sc.x, sink_y1, sc.y))
	for v in short_pts:
		route.append(v)
	route.append(Vector3(fc.x, sink_y1 if is_nan(end_y) else end_y, fc.y))


func basin(id: String) -> Dictionary:
	for b in basins:
		if b.id == id:
			return b
	return {}


func path(id: String) -> Dictionary:
	for p in paths:
		if p.id == id:
			return p
	return {}


func tunnel(id: String) -> Dictionary:
	for t in tunnels:
		if t.id == id:
			return t
	return {}


func _jxz(x: float, z: float) -> Vector2:
	return Vector2(mirror * x + _rng.randf_range(-6.0, 6.0), z + _rng.randf_range(-5.0, 5.0))


func _p3(v: Vector2, y: float) -> Vector3:
	return Vector3(v.x, y, v.y)


## A point on the main route, 0 = lagoon, 1 = deep cenote.
func route_point(t: float) -> Vector3:
	var total := 0.0
	for i in route.size() - 1:
		total += route[i].distance_to(route[i + 1])
	var want := clampf(t, 0.0, 1.0) * total
	for i in route.size() - 1:
		var l := route[i].distance_to(route[i + 1])
		if want <= l:
			return route[i].lerp(route[i + 1], want / maxf(l, 0.001))
		want -= l
	return route[-1]


# ---------------------------------------------------------------- stamping

func _cell(x: float, z: float) -> Vector2i:
	return Vector2i(int(floor((x - X_MIN) / CELL)), int(floor((Z_MAX - z) / CELL)))


func _cell_pos(ix: int, iz: int) -> Vector2:
	return Vector2(X_MIN + ix * CELL, Z_MAX - iz * CELL)


func _write(i: int, a: float, depth: float, style: int, clear: float = 0.0) -> void:
	if a <= 0.0:
		return
	var w := a * a * a * a + 0.0001
	_sw[i] += w
	_swd[i] += w * depth
	_swc[i] += w * clear
	if a > _open[i]:
		_open[i] = a
		_style[i] = style


func _stamp_basin(b: Dictionary) -> void:
	var c: Vector2 = b.c
	var r: float = b.r
	var wall: float = b.wall
	var reach := r * 1.2 + wall
	var lo := _cell(c.x - reach, c.y + reach)
	var hi := _cell(c.x + reach, c.y - reach)
	for iz in range(maxi(lo.y, 0), mini(hi.y + 1, _nz)):
		for ix in range(maxi(lo.x, 0), mini(hi.x + 1, _nx)):
			var p := _cell_pos(ix, iz)
			var d := p.distance_to(c)
			var ang := atan2(p.y - c.y, p.x - c.x)
			var re := r * (1.0 + 0.16 * _land2.get_noise_2d(cos(ang) * 40.0 + c.x, sin(ang) * 40.0 + c.y))
			var a := 1.0 - clampf((d - re) / wall, 0.0, 1.0)
			var bowl := 1.0 - clampf(d / r, 0.0, 1.0)
			# A bowl: the rim is shallower (in the deep caves by at most 6 m,
			# or the rims would rise into walls between the passages).
			var rise: float = b.depth * 0.2 if zone_index < 3 else minf(b.depth * 0.2, 6.0)
			var depth: float = b.depth - rise * (1.0 - bowl * bowl)
			_write(iz * _nx + ix, a, depth, b.style, float(b.get("clear", 0.0)))
	var n := int(PI * r * r / 45.0)
	for k in n:
		var ang2 := _rng.randf() * TAU
		var rr := sqrt(_rng.randf()) * r * 0.8
		samples.append({"p": c + Vector2(cos(ang2), sin(ang2)) * rr, "depth": b.depth, "w": 3.0, "id": b.id, "prog": b.prog})


func _stamp_path(path: Dictionary) -> void:
	var pts: Array = path.pts
	var wall: float = path.wall
	var dense: Array[Vector4] = []
	for i in pts.size() - 1:
		var p0: Vector4 = pts[maxi(i - 1, 0)]
		var p1: Vector4 = pts[i]
		var p2: Vector4 = pts[i + 1]
		var p3: Vector4 = pts[mini(i + 2, pts.size() - 1)]
		var seg := Vector2(p1.x, p1.y).distance_to(Vector2(p2.x, p2.y))
		var steps := maxi(2, int(seg / 1.5))
		for s in steps:
			var t := float(s) / steps
			var xz := _catmull(Vector2(p0.x, p0.y), Vector2(p1.x, p1.y), Vector2(p2.x, p2.y), Vector2(p3.x, p3.y), t)
			var k := smoothstep(0.0, 1.0, t)
			dense.append(Vector4(xz.x, xz.y, lerpf(p1.z, p2.z, k), lerpf(p1.w, p2.w, k)))
	dense.append(pts[-1])
	var prog: Vector2 = path.prog
	for j in dense.size():
		var v: Vector4 = dense[j]
		# Narrow and widen the passage with noise so walls are not parallel.
		var w := v.w * (1.0 + 0.25 * _land2.get_noise_2d(v.x * 2.0, v.y * 2.0))
		var reach := w + wall
		var lo := _cell(v.x - reach, v.y + reach)
		var hi := _cell(v.x + reach, v.y - reach)
		var c := Vector2(v.x, v.y)
		for iz in range(maxi(lo.y, 0), mini(hi.y + 1, _nz)):
			for ix in range(maxi(lo.x, 0), mini(hi.x + 1, _nx)):
				var d := _cell_pos(ix, iz).distance_to(c)
				if d > reach:
					continue
				_write(iz * _nx + ix, 1.0 - clampf((d - w) / wall, 0.0, 1.0), v.z, path.style, float(path.get("clear", 0.0)))
		if j % 3 == 0:
			samples.append({"p": c, "depth": v.z, "w": w, "id": path.id,
					"prog": lerpf(prog.x, prog.y, float(j) / dense.size())})


static func _catmull(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


# ---------------------------------------------------------------- queries

## Bilinear lookup of the stamped field: Vector3(openness 0..1, floor depth, style).
func field(x: float, z: float) -> Vector3:
	var fx := clampf((x - X_MIN) / CELL, 0.0, _nx - 1.001)
	var fz := clampf((Z_MAX - z) / CELL, 0.0, _nz - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var i00 := iz * _nx + ix
	var i10 := i00 + 1
	var i01 := i00 + _nx
	var i11 := i01 + 1
	var o := lerpf(lerpf(_open[i00], _open[i10], tx), lerpf(_open[i01], _open[i11], tx), tz)
	var d := lerpf(lerpf(_dep(i00), _dep(i10), tx), lerpf(_dep(i01), _dep(i11), tx), tz)
	var st := _style[(iz + int(tz + 0.5)) * _nx + ix + int(tx + 0.5)]
	return Vector3(o, d, st)


## Cave headroom (Zone 3): how far the roof stays above the carved floor
## depth here, blended between the passages and caverns like the depth.
func headroom(x: float, z: float) -> float:
	var fx := clampf((x - X_MIN) / CELL, 0.0, _nx - 1.001)
	var fz := clampf((Z_MAX - z) / CELL, 0.0, _nz - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var i00 := iz * _nx + ix
	var i01 := i00 + _nx
	return lerpf(lerpf(_clr(i00), _clr(i00 + 1), tx), lerpf(_clr(i01), _clr(i01 + 1), tx), tz)


## The carved floor depth (without the wall and terrace shaping).
func carved_depth(x: float, z: float) -> float:
	return field(x, z).y


func _clr(i: int) -> float:
	return _swc[i] / _sw[i] if _sw[i] > 0.0 else 0.0


func _dep(i: int) -> float:
	return _swd[i] / _sw[i] if _sw[i] > 0.0 else 0.0


func land_height(x: float, z: float) -> float:
	var h := 7.0 + _land.get_noise_2d(x, z) * 7.0 + maxf(0.0, _land2.get_noise_2d(x * 0.5, z * 0.5)) * 12.0
	if zone_index == 4:
		# The abyss: the walls only rise to the overhang far above (230 m
		# walls up to the surface make the collision slivers leak).
		return maxf(h, 3.5) - 130.0
	if zone_index == 5:
		return maxf(h, 3.5) - 195.0  # the city's dome of rock
	if biome == "ice":
		return maxf(h, 3.5) - 85.0  # the trench walls end in the ice shelf
	if biome == "lumen":
		return maxf(h, 3.5) - 82.0  # the canyon walls end in the rock overhead
	return maxf(h, 3.5)


func floor_height(x: float, z: float) -> float:
	var f := field(x, z)
	var n := _detail.get_noise_2d(x, z)
	var flo := -f.y + n * 1.2
	if int(f.z) == Style.TERRACE:
		# Reef terraces: wide steps with short, steep risers.
		var s := 3.0
		var q := flo / s
		flo = (floor(q) + smoothstep(0.7, 1.0, q - floor(q))) * s + n * 0.4
	var u := clampf(1.0 - f.x + _land2.get_noise_2d(x * 3.0, z * 3.0) * 0.12, 0.0, 1.0)
	var prof := smoothstep(0.0, 1.0, u)
	var h := lerpf(flo, land_height(x, z), prof)
	# Craggy, ledged walls.
	h += _crag.get_noise_2d(x, z) * 5.0 * u * (1.0 - u) * 4.0 * (1.0 - absf(prof - 0.5))
	# Sunny beach on the north side of the lagoon (Zone 1 only).
	var lag: Dictionary = basins[0]
	var dz: float = z - lag.c.y
	if zone_index == 1 and dz > 0.0 and f.x > 0.3:
		h = lerpf(h, 1.4 + n * 0.3, smoothstep(lag.r * 0.4, lag.r * 0.95, dz) * smoothstep(0.3, 0.8, f.x))
	for dp in dips:
		var dd := Vector2(x, z).distance_to(Vector2(dp.x, dp.y))
		if dd < dp.z:
			h -= dp.w * smoothstep(dp.z, dp.z * 0.45, dd)
	# The sinkhole with its spiral ledge.
	var sc: Vector2 = sink.c
	var r := Vector2(x, z).distance_to(sc)
	if r < sink.r_top:
		h = minf(h, _sink_height(x, z, r) + n * 0.6)
	return h


func _sink_height(x: float, z: float, r: float) -> float:
	var sc: Vector2 = sink.c
	var top: float = sink.top
	var bottom: float = sink.bottom
	# The ledge winds down once around the pit, from just under the rim to
	# near the bottom.
	var ang := fposmod(atan2(z - sc.y, x - sc.x) * mirror / TAU + 0.15, 1.0)
	var ledge := -(top + 3.0) - (bottom - top - 7.0) * ang
	if r < sink.r_in:
		return lerpf(-bottom, ledge, smoothstep(sink.r_bot, sink.r_in, r))
	if r < sink.r_out:
		return ledge
	return lerpf(ledge, -top, smoothstep(sink.r_out, sink.r_top, r))


## Is this spot open water (inside the gorge network) rather than land?
func is_open(x: float, z: float) -> bool:
	return field(x, z).x > 0.6
