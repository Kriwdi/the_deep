extends Node
## Flicker hunt: holds the camera still (or drifts it slowly) in a zone and
## lets Movie Maker record a frame sequence at a fixed frame rate, so the
## frames can be compared for pixels that blink. Run:
##   godot --path . --write-movie <dir>/f.png --fixed-fps 30 res://tests/flicker_test.tscn -- <variant> [drift] [zone]
## variant: base | nossil | nossao | novol | noglow | nofade | nofsr | low

var main: Node


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var variant := args[0] if args.size() > 0 else "base"
	var drift := args.size() > 1 and args[1] == "drift"
	var zone_n := int(args[2]) if args.size() > 2 else 1
	Loc.set_language("en")
	if variant == "low":
		GameState.settings["graphics"] = "low"
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	Net.start_solo()
	GameState.dive_seed = 325960  # same view every run, so variants compare
	main._begin(main._new_data(GameState.dive_seed, zone_n, Biome.CLASSIC))
	for i in 30:
		await get_tree().process_frame
	var dv: Dive = main.dive
	if dv.zone.arrival_beacon and not dv.zone.arrival_beacon.on:
		dv.zone.arrival_beacon.switch_on(false)
		dv.atmosphere.murk = 0.0
	dv.hud.visible = false
	var env: Environment = dv.atmosphere.env
	match variant:
		"nossil":
			env.ssil_enabled = false
		"nossao":
			env.ssao_enabled = false
		"novol":
			env.set_meta("allow_volumetric", false)
		"noglow":
			env.glow_enabled = false
		"nofsr":
			get_viewport().scaling_3d_scale = 1.0
			get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	if variant == "nofade":
		for n in dv.zone.find_children("*", "GeometryInstance3D", true, false):
			(n as GeometryInstance3D).visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	var d: Diver = dv.local_diver
	var z: Zone = dv.zone
	var p := z.route_point(0.06) + Vector3(0, 3.0, 0)
	var ahead := z.route_point(0.09)
	d.mode = Diver.Mode.SWIM
	d.global_position = p
	d.cam_yaw.rotation.y = atan2(-(ahead.x - p.x), -(ahead.z - p.z))
	d.cam_pitch.rotation.x = -0.12
	if args.size() > 3 and args[3] == "fish":
		var best: Node3D = null
		for n in get_tree().get_nodes_in_group("skittish"):
			if n is FishSchool and (best == null or (n as Node3D).global_position.distance_to(p) < best.global_position.distance_to(p)):
				best = n
		if best:
			(best as FishSchool).tame = true
			var c := best.global_position
			p = c + Vector3(9.0, 1.0, 0.0)
			ahead = c
			d.global_position = p
			d.cam_yaw.rotation.y = atan2(-(c.x - p.x), -(c.z - p.z))
			d.cam_pitch.rotation.x = -0.1
	var fwd := (ahead - p) * Vector3(1, 0, 1)
	fwd = fwd.normalized()
	for i in 150:
		if drift:
			p += fwd * 0.05
		d.global_position = p
		d.velocity = Vector3.ZERO
		await get_tree().process_frame
	get_tree().quit()
