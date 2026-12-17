extends Node
## Rendering cost of every world, seen by a diver along the route: draw calls,
## objects and primitives in view, and the frame time. Needs a window (run it
## under xvfb on a server); the frame time there is a software renderer's, so
## compare runs with each other, not with a real GPU.
##   xvfb-run -a godot --path . --resolution 1280x720 res://tests/render_test.tscn [-- <seed>] [w=<world> ...]

const POINTS := [0.2, 0.45, 0.7, 0.92]
const MEASURE := 12

var main: Node


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	_run()


func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var worlds: Array = []
	var seed := 325960
	for a: String in args:
		if a.begins_with("w="):
			worlds.append(a.substr(2))
		elif a.is_valid_int():
			seed = int(a)
	if worlds.is_empty():
		worlds = ["reef", "wrecks", "kelp", "mine", "ice", "lumen", "abyss", "rift", "lake", "city", "caldera", "temple"]
	await get_tree().process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	Net.start_solo()
	GameState.dive_seed = seed
	print("seed ", seed)
	print("world     draws  objects  prims_k  frame_ms")
	var tot := {"draws": 0.0, "objects": 0.0, "prims": 0.0, "ms": 0.0}
	for w: String in worlds:
		var zone_i := 1
		var route := Biome.CLASSIC.duplicate()
		for st: int in Biome.STAGES:
			if w in Biome.STAGES[st]:
				zone_i = st
				route[st] = w
				if st == 5:
					route[4] = Biome.lead_in(w)
		main._begin(main._new_data(seed, zone_i, route))
		for i in 10:
			await get_tree().process_frame
		var dv: Dive = main.dive
		var z: Zone = dv.zone
		var d: Diver = dv.local_diver
		dv.hud.visible = false
		if z.arrival_beacon and not z.arrival_beacon.on:
			z.arrival_beacon.switch_on(false)
			dv.atmosphere.murk = 0.0
		d.mode = Diver.Mode.SWIM
		var r := {"draws": 0.0, "objects": 0.0, "prims": 0.0, "ms": 0.0}
		for t: float in POINTS:
			var p := z.route_point(t) + Vector3(0, 1.0, 0)
			var ahead := z.route_point(minf(1.0, t + 0.02)) - p
			d.global_position = p
			d.velocity = Vector3.ZERO
			d.cam_yaw.rotation.y = atan2(-ahead.x, -ahead.z)
			d.cam_pitch.rotation.x = -0.1
			for i in 6:
				d.global_position = p
				await get_tree().process_frame
			var t0 := Time.get_ticks_usec()
			for i in MEASURE:
				d.global_position = p
				d.velocity = Vector3.ZERO
				await get_tree().process_frame
			r.ms += (Time.get_ticks_usec() - t0) / 1000.0 / MEASURE
			r.draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			r.objects += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
			r.prims += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0
		for k in r:
			r[k] /= POINTS.size()
			tot[k] += r[k] / worlds.size()
		print("%-9s %5d  %7d  %7d  %8.1f" % [w, r.draws, r.objects, r.prims, r.ms])
	print("%-9s %5d  %7d  %7d  %8.1f" % ["average", tot.draws, tot.objects, tot.prims, tot.ms])
	get_tree().quit()
