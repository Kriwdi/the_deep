extends Node
## Can a diver get stuck anywhere? A bot swims both routes and both cave
## tunnels, is pushed into walls at random spots, and is wedged on purpose
## to check that the unstuck logic frees it. Run headless:
##   godot --headless --path . res://tests/stuck_test.tscn [-- <seed> [wedge]] [z2..z5] [w=<world>]
## Exits with code 0 when every check passes.

var main: Node
var failures := 0
var d: Diver
var z: Zone
var unstuck_count := 0


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	_run()


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		failures += 1


func physics(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func keep_alive() -> void:
	d.oxygen = 100.0
	d.health = 100.0
	d.warmth = 100.0
	d.strain = 0.0


## Steers towards each waypoint in turn. Returns the index of the first
## waypoint it failed to reach in time (or -1 when all were reached).
func follow(points: Array, speed_time: float = 1.0) -> int:
	for i in points.size():
		var target: Vector3 = points[i]
		var dist0 := d.global_position.distance_to(target)
		var budget := int((dist0 / 1.2 + 4.0) * 60.0 * speed_time)
		var reached := false
		for f in budget:
			keep_alive()
			var to := target - d.global_position
			if to.length() < 2.5:
				reached = true
				break
			d.move_override = to.normalized()
			await get_tree().physics_frame
		if not reached:
			d.move_override = Vector3.ZERO
			print("    stuck near ", d.global_position, " heading to waypoint ", i, " ", target)
			_report_blockers()
			return i
	d.move_override = Vector3.ZERO
	return -1


## Lists what is touching the diver, to tell rocks, crates and terrain apart.
func _report_blockers() -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 1.6
	q.shape = s
	q.transform = Transform3D(Basis(), d.global_position)
	q.exclude = [d.get_rid()]
	for hit in d.get_world_3d().direct_space_state.intersect_shape(q, 12):
		var c: Object = hit.collider
		print("      touching ", c.get_path() if c is Node else c, (" at %s scale %s" % [(c as Node3D).global_position, (c as Node3D).scale]) if c is Node3D else "")
	print("      floor here ", z.floor_height(d.global_position.x, d.global_position.z), " roof ", z.roof_height(d.global_position.x, d.global_position.z))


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
	await physics(10)
	Engine.max_physics_steps_per_frame = 16
	Engine.time_scale = 4.0
	d = main.dive.local_diver
	z = main.dive.zone
	# The Kelp Forest's swell throws the bot off its line; this test is about
	# the level's shape, so calm the water.
	var swell := z.get_node_or_null("Hazards/Swell")
	if swell:
		swell.queue_free()
	d.message.connect(func(t: String) -> void:
		if t == Loc.t("msg_unstuck"):
			unstuck_count += 1)
	var lay := z.layout
	print("seed ", GameState.dive_seed)
	var only: String = args[1] if args.size() > 1 else ""  # "wedge": only the last check

	if only == "":
		# 1) Both routes from the lagoon to the wreck basin, then to the sinkhole floor.
		for id in ["terraces", "kelp"]:
			var pts: Array = []
			var lag: Vector2 = lay.basin("lagoon").c
			d.global_position = Vector3(lag.x, -3.0 if zone_i == 1 else z.floor_height(lag.x, lag.y) + 6.0, lag.y)
			d.velocity = Vector3.ZERO
			for s in lay.samples:
				if s.id == id:
					pts.append(Vector3(s.p.x, z.floor_height(s.p.x, s.p.y) + 3.0, s.p.y))
			var wb: Vector2 = lay.basin("wreck_basin").c
			pts.append(Vector3(wb.x, -20.0 if zone_i == 1 else z.floor_height(wb.x, wb.y) + 13.0, wb.y))
			for s in lay.samples:
				if s.id == "to_sink":
					pts.append(Vector3(s.p.x, z.floor_height(s.p.x, s.p.y) + 3.0, s.p.y))
			var sc: Vector2 = lay.sink.c
			pts.append(Vector3(sc.x, -float(lay.sink.top) - 10.0, sc.y))
			pts.append(Vector3(sc.x, -float(lay.sink.bottom) + 4.0, sc.y))
			unstuck_count = 0
			var failed := await follow(pts)
			check(failed < 0, "bot swims the %s route down to the sinkhole floor" % id)
			check(unstuck_count == 0, "no unstuck needed on the %s route (%d)" % [id, unstuck_count])

		# 2) Both tunnels, sinkhole -> cenote, along the cave line.
		for ti in z.caves.tubes.size():
			var tpts: PackedVector3Array = z.caves.tubes[ti].pts
			var wps: Array = []
			for i in range(0, tpts.size(), 4):
				wps.append(tpts[i] + Vector3.DOWN * 0.3)
			wps.append(tpts[tpts.size() - 1])
			d.global_position = tpts[0] + Vector3.DOWN * 0.3
			d.velocity = Vector3.ZERO
			unstuck_count = 0
			var failed := await follow(wps, 3.0)
			check(failed < 0, "bot swims through tunnel %d to the cenote" % ti)
			check(unstuck_count == 0, "no unstuck needed in tunnel %d (%d)" % [ti, unstuck_count])

		# 3) Push into walls and rocks at random spots, then swim away.
		var rng := RandomNumberGenerator.new()
		rng.seed = 99
		var free_ok := 0
		var tries := 30
		for k in tries:
			var s: Dictionary = lay.samples[rng.randi() % lay.samples.size()]
			var start := Vector3(s.p.x, z.floor_height(s.p.x, s.p.y) + rng.randf_range(0.8, 2.5), s.p.y)
			var a := rng.randf() * TAU
			var into := Vector3(cos(a), rng.randf_range(-0.6, 0.1), sin(a)).normalized()
			d.global_position = start
			d.velocity = Vector3.ZERO
			for f in 150:
				keep_alive()
				d.move_override = into
				await get_tree().physics_frame
			var p0 := d.global_position
			var away := (Vector3(s.p.x, -2.0, s.p.y) - p0).normalized()
			if zone_i >= 2:
				# Deep zone: back to the middle of the channel, not straight
				# up (that would be into a deck when pushed into a hull).
				away = (Vector3(s.p.x, z.floor_height(s.p.x, s.p.y) + 4.0, s.p.y) - p0)
				away = (Vector3(away.x, 0, away.z).normalized() * 2.0 + away.normalized()).normalized()
			for f in 200:
				keep_alive()
				d.move_override = (away + Vector3.UP * 0.3).normalized()
				await get_tree().physics_frame
			d.move_override = Vector3.ZERO
			if d.global_position.distance_to(p0) > 2.0:
				free_ok += 1
			else:
				print("    could not swim away from ", p0)
		check(free_ok == tries, "diver swims free after pushing into walls (%d/%d)" % [free_ok, tries])

	# 4) A diver wedged on purpose (closed box around it) is put back.
	var safe := z.route_point(0.1)
	d.global_position = safe
	for f in 200:
		keep_alive()
		d.move_override = Vector3(0.3, 0, -1).normalized()
		await get_tree().physics_frame
	var trap_at := d.global_position
	var trap := StaticBody3D.new()
	for face in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(3, 3, 3) - (face as Vector3).abs() * 2.8
		cs.shape = b
		cs.position = (face as Vector3) * Vector3(0.5, 1.05, 0.5)
		trap.add_child(cs)
	z.add_child(trap)
	trap.global_position = trap_at
	unstuck_count = 0
	for f in 60 * 7:
		keep_alive()
		d.move_override = Vector3.FORWARD
		await get_tree().physics_frame
		if unstuck_count > 0:
			break
	d.move_override = Vector3.ZERO
	if unstuck_count == 0 or d.global_position.distance_to(trap_at) <= 1.0:
		print("    wedge: unstuck %d, at %s, trap %s, mode %d, safe spots %d, escape %s" % [unstuck_count,
				d.global_position, trap_at, d.mode, d._safe_spots.size(), d.escape_direction()])
	check(unstuck_count > 0 and d.global_position.distance_to(trap_at) > 1.0, "a wedged diver is put back on a safe spot")
	trap.queue_free()

	Engine.time_scale = 1.0
	print("\n%d failure(s)" % failures)
	get_tree().quit(1 if failures > 0 else 0)
