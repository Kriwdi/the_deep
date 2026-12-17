class_name AirBudget
extends RefCounted
## How far a diver must swim along a zone's route between two breaths of
## air (air pockets, open sky with the climb to the surface, air stations).
## Zones place `AirStation`s in the middle of stretches that are too long;
## tests/balance_test.gd reports the result for every world.

const SAMPLES := 400
const DETOUR := 30.0        # air this far off the route is worth the swim
const MAX_STRETCH := 300.0  # m along the route: about half a tank on Normal at cruising pace


## Distance from p to the nearest breath of air.
static func air_dist(z: Zone, p: Vector3) -> float:
	var best := INF
	for pk in z.pockets:
		best = minf(best, 0.0 if pk.contains(p) else _to_pocket(pk, p))
	# Open sky only where nothing is overhead: no cave roof, and not a tunnel
	# bored through the rock (where the ground lies above the way).
	if z.roof_height(p.x, p.z) == INF and z.floor_height(p.x, p.z) < p.y:
		best = minf(best, maxf(0.0, Zone.SEA_LEVEL - p.y))
	for st in z.air_stations:
		best = minf(best, maxf(0.0, (st as Node3D).global_position.distance_to(p) - AirStation.REACH))
	return best


## How far p is from the pocket's open water (its footprint at the water line).
static func _to_pocket(pk: AirPocket, p: Vector3) -> float:
	var l := pk.to_local(p)
	var dx := maxf(0.0, absf(l.x) - pk.half_size.x)
	var dz := maxf(0.0, absf(l.z) - pk.half_size.z)
	var dy := maxf(0.0, pk.global_position.y - 10.0 - p.y) + maxf(0.0, p.y - (pk.global_position.y + pk.height))
	return Vector3(dx, dy, dz).length()


## The stretches between breaths along the route: [{t0, t1, length}], the
## length counting the detours out to the air at both ends.
static func stretches(z: Zone) -> Array:
	var pts: Array[Vector3] = []
	for i in SAMPLES + 1:
		pts.append(z.route_point(float(i) / SAMPLES))
	var ds: Array[float] = []
	for p in pts:
		ds.append(air_dist(z, p))
	var out: Array = []
	var run := 0.0
	var t0 := 0.0
	for i in pts.size():
		if i > 0:
			run += pts[i].distance_to(pts[i - 1])
		var dd: float = ds[i]
		var local_min := (i == 0 or dd <= ds[i - 1]) and (i == pts.size() - 1 or dd <= ds[i + 1])
		if dd <= DETOUR and local_min:
			if i > 0:
				out.append({"t0": t0, "t1": float(i) / SAMPLES, "length": run + dd})
			run = dd
			t0 = float(i) / SAMPLES
	if run > 0.0:
		out.append({"t0": t0, "t1": 1.0, "length": run})
	return out


static func route_length(z: Zone) -> float:
	var l := 0.0
	var prev := z.route_point(0.0)
	for i in range(1, SAMPLES + 1):
		var p := z.route_point(float(i) / SAMPLES)
		l += p.distance_to(prev)
		prev = p
	return l
