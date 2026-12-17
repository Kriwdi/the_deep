extends Node
## Cost of every world: nodes, lights, shadow casters, meshes without a
## visibility range, and the average CPU time of a frame (scripts, physics,
## no rendering: wall clock, as Performance.TIME_PROCESS is not reliable after
## a zone change) with a diver moving along the route, plus the worst frame.
## Prints a table; fails a world whose average goes over BUDGET_MS.
##   godot --headless --path . res://tests/perf_test.tscn [-- <seed>] [w=<world> ...]

const FRAMES := 240
const BUDGET_MS := 8.0

var main: Node
var failures := 0


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	_run()


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		failures += 1


func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var worlds: Array = []
	var seed := 0
	for a: String in args:
		if a.begins_with("w="):
			worlds.append(a.substr(2))
		elif a.is_valid_int():
			seed = int(a)
	if worlds.is_empty():
		worlds = ["reef", "wrecks", "kelp", "mine", "ice", "lumen", "abyss", "rift", "lake", "city", "caldera", "temple"]
	await get_tree().process_frame
	# Headless sleeps this long every frame (nothing to draw): measure work only.
	OS.low_processor_usage_mode_sleep_usec = 0
	Engine.max_fps = 0
	Net.start_solo()
	GameState.new_seed()
	if seed != 0:
		GameState.dive_seed = seed
	print("seed ", GameState.dive_seed)
	print("world     nodes  meshes  norange  lights  shadowl  procs  avg_ms  worst_ms  bodies")
	for w: String in worlds:
		var zone_i := 1
		var route := Biome.CLASSIC.duplicate()
		for st: int in Biome.STAGES:
			if w in Biome.STAGES[st]:
				zone_i = st
				route[st] = w
				if st == 5:
					route[4] = Biome.lead_in(w)
		main._begin(main._new_data(GameState.dive_seed, zone_i, route))
		for i in 10:
			await get_tree().physics_frame
		var dv: Dive = main.dive
		var z: Zone = dv.zone
		var d: Diver = dv.local_diver
		var c := _count(dv)
		var worst := 0.0
		var t_all := Time.get_ticks_usec()
		for f in FRAMES:
			var p := z.route_point(0.1 + 0.8 * float(f) / FRAMES)
			d.global_position = p
			d.velocity = Vector3.ZERO
			var t0 := Time.get_ticks_usec()
			await get_tree().process_frame
			worst = maxf(worst, (Time.get_ticks_usec() - t0) / 1000.0)
		var avg := (Time.get_ticks_usec() - t_all) / 1000.0 / FRAMES
		print("%-9s %5d  %6d  %7d  %6d  %7d  %5d  %6.2f  %8.2f  %6d" % [w, c.nodes, c.meshes, c.norange, c.lights, c.shadow, c.procs, avg, worst, c.bodies])
		check(avg <= BUDGET_MS, "%s: %.2f ms CPU a frame on average (budget %.1f)" % [w, avg, BUDGET_MS])
	print("%d failure(s)" % failures)
	get_tree().quit(1 if failures > 0 else 0)


static func _count(root: Node) -> Dictionary:
	var c := {"nodes": 0, "meshes": 0, "norange": 0, "lights": 0, "shadow": 0, "procs": 0, "bodies": 0}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		c.nodes += 1
		if n is GeometryInstance3D:
			c.meshes += 1
			if (n as GeometryInstance3D).visibility_range_end <= 0.0:
				c.norange += 1
		if n is Light3D and not n is DirectionalLight3D:
			c.lights += 1
			if (n as Light3D).shadow_enabled:
				c.shadow += 1
		if n is CollisionObject3D:
			c.bodies += 1
		if n.is_processing() or n.is_physics_processing():
			c.procs += 1
		for ch in n.get_children():
			stack.append(ch)
	return c
