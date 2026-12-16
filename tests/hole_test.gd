extends Node
## Looks for holes in the world: from points all over the open water and
## inside the caves it casts rays downwards and sideways. Every such ray must
## hit something (sea floor, cave wall, land); a ray that hits nothing has
## found a gap a diver could swim through into empty water.
##   godot --headless --path . res://tests/hole_test.tscn [-- <seed>] [z2..z5] [w=<world>]

var main: Node
var leaks: Array[Vector3] = []


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	_run()


func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	# "z2" / "z3" anywhere in the arguments tests that zone instead of zone 1.
	var zone_i := 2 if args.has("z2") else 3 if args.has("z3") else 4 if args.has("z4") else 5 if args.has("z5") else 1
	for zf in ["z2", "z3", "z4", "z5"]:
		args.erase(zf)
	# "w=kelp" etc. forces that world on its stage (and the stage itself).
	var route := {}
	for a: String in args.duplicate():
		if a.begins_with("w="):
			var w := a.substr(2)
			for st: int in Biome.STAGES:
				if w in Biome.STAGES[st]:
					zone_i = st
					route[st] = w
					if st == 5:
						route[4] = "rift" if w == "caldera" else "abyss"
			args.erase(a)
	await get_tree().process_frame
	Net.start_solo()
	GameState.new_seed()
	if args.size() > 0:
		GameState.dive_seed = int(args[0])
	main._begin(main._new_data(GameState.dive_seed, zone_i, route if not route.is_empty() else Biome.CLASSIC))
	for i in 5:
		await get_tree().physics_frame
	var z: Zone = main.dive.zone
	var space := z.get_world_3d().direct_space_state
	var skip: Array[RID] = []
	for d in get_tree().get_nodes_in_group("divers"):
		skip.append(d.get_rid())
	var dirs: Array[Vector3] = []
	for k in 12:
		var a := TAU * k / 12.0
		dirs.append(Vector3(cos(a), 0.0, sin(a)))
		dirs.append(Vector3(cos(a), -0.6, sin(a)).normalized())
		dirs.append(Vector3(cos(a), -2.5, sin(a)).normalized())
	dirs.append(Vector3.DOWN)
	var origins: Array[Vector3] = []
	# Open water on a grid.
	var x := ZoneLayout.X_MIN + 3.0
	while x < ZoneLayout.X_MAX:
		var zz := ZoneLayout.Z_MIN + 3.0
		while zz < ZoneLayout.Z_MAX:
			# The real collision surface (the mesh can differ from
			# floor_height on steep crags).
			var top := minf(80.0, z.roof_height(x, zz) - 0.5)
			if (z.zone_index >= 4 or z.biome == "ice") and (top > 0.0 or z.ground_height(x, zz) > top - 1.0):
				# Zone 4's rock under the overhang lies under the sea: the
				# water above it is outside the sealed abyss. Where the land
				# reaches the roof there is no water column at all.
				zz += 5.0
				continue
			var qv := PhysicsRayQueryParameters3D.create(Vector3(x, top, zz), Vector3(x, -400.0 if z.zone_index >= 3 else -160.0, zz))
			qv.exclude = skip
			var hv := space.intersect_ray(qv)
			if hv.is_empty() and top < 79.0:
				# Under a roof, nothing below means the query started inside
				# the rock: where the floor mesh pinches up to the roof
				# there is no water column.
				zz += 5.0
				continue
			var fl: float = hv.position.y if not hv.is_empty() else z.floor_height(x, zz)
			var y := fl + 1.5
			while y < minf(-1.0, top - 1.0):
				origins.append(Vector3(x, y, zz))
				y += 7.0
			zz += 5.0
		x += 5.0
	# Inside the caves (tubes and blobs).
	for t in z.caves.tubes:
		var pts: PackedVector3Array = t.pts
		for i in pts.size():
			origins.append(pts[i])
	for b in z.caves.blobs:
		origins.append(b.c)
	var misses := 0
	var info: Array[String] = []
	# Under a rock roof nothing may get out upwards either.
	var up_dirs: Array[Vector3] = [Vector3.UP]
	for k in 8:
		var a := TAU * k / 8.0
		up_dirs.append(Vector3(cos(a), 1.2, sin(a)).normalized())
	for o in origins:
		var all_dirs := dirs.duplicate()
		if z.roof_height(o.x, o.z) < INF:
			all_dirs.append_array(up_dirs)
		for dv in all_dirs:
			var q := PhysicsRayQueryParameters3D.create(o, o + dv * 600.0)
			q.exclude = skip
			q.hit_back_faces = true
			var hit := space.intersect_ray(q)
			if hit.is_empty() and _escapes(space, skip, o, dv):
				misses += 1
				if _add_leak(o + dv * 4.0):
					info.append("from %s dir %s inside_cave %s floor %.1f" % [o, dv, z.caves.inside(o), z.floor_height(o.x, o.z)])
	print("seed ", GameState.dive_seed, ": ", origins.size(), " points, ", misses, " rays escaped")
	for i in leaks.size():
		print("    leak near ", leaks[i], "  (", _where(z, leaks[i]), ")  ", info[i])
	print("\n%d failure(s)" % (1 if leaks.size() > 0 else 0))
	get_tree().quit(1 if leaks.size() > 0 else 0)


## A real hole lets nearby parallel rays through too; a single ray that
## slips along a triangle edge does not count.
func _escapes(space: PhysicsDirectSpaceState3D, skip: Array[RID], o: Vector3, dv: Vector3) -> bool:
	var side := dv.cross(Vector3.UP if absf(dv.y) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(dv).normalized()
	for off in [side * 0.25, -side * 0.25, up * 0.25, -up * 0.25]:
		var q := PhysicsRayQueryParameters3D.create(o + off, o + off + dv * 600.0)
		q.exclude = skip
		q.hit_back_faces = true
		if not space.intersect_ray(q).is_empty():
			return false
	return true


func _add_leak(p: Vector3) -> bool:
	for l in leaks:
		if l.distance_to(p) < 12.0:
			return false
	leaks.append(p)
	return true


func _where(z: Zone, p: Vector3) -> String:
	var best := ""
	var bd := INF
	for s in z.layout.samples:
		var d: float = (s.p as Vector2).distance_to(Vector2(p.x, p.z))
		if d < bd:
			bd = d
			best = s.id
	return "%s, %.0f m away" % [best, bd]
