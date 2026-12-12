extends Node
## Renders a set of screenshots for visual review (needs a display/GPU).
##   godot --path . res://tests/screenshots.tscn -- <output_dir>

var main: Node
var out_dir := "user://screens"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	GameState.dive_seed = 12345
	Loc.set_language("en")
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	_run()


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func shot(name: String) -> void:
	await frames(20)
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)


func place(pos: Vector3, yaw: float, pitch: float) -> void:
	var d: Diver = main.diver
	d.global_position = pos
	d.velocity = Vector3.ZERO
	d.cam_yaw.rotation.y = yaw
	d.cam_pitch.rotation.x = pitch


func _run() -> void:
	await frames(5)
	var d: Diver = main.diver
	var z: Zone = main.zone
	main.atmosphere.time_of_day = 0.42
	await shot("01_start_surface")
	place(Vector3(z.canyon_center(-30), -6.0, -30), 0.3, -0.15)
	await shot("02_shallows")
	place(Vector3(z.canyon_center(-120), -16.0, -120), -0.4, -0.25)
	await shot("03_mid")
	var wreck := z.get_node("HarborWreck") as Node3D
	place(wreck.global_position + Vector3(8, 4, 8), PI * 0.25, -0.3)
	await shot("04_wreck")
	var sr: AirPocket = z.safe_room
	var outside := sr.to_global(Vector3(0, 1.5, 22))
	place(outside, 0.0, -0.1)
	d.set_flashlight(true)
	await shot("05_deep_flashlight")
	var pk: AirPocket = z.pockets[0]
	place(pk.to_global(Vector3(0, 6.5, -4)), pk.rotation.y + PI, -0.2)
	d.set_flashlight(false)
	await shot("06_air_pocket")
	place(sr.to_global(Vector3(0, 4.5, 4)), 0.0, -0.05)
	await shot("07_safe_room")
	Loc.set_language("hu")
	main.atmosphere.time_of_day = 0.8
	place(Vector3(z.canyon_center(-10), -0.4, -10), PI, 0.1)
	await shot("08_evening_hu")
	main.hud._open_overlay("pause")
	await shot("09_pause_hu")
	Loc.set_language("en")
	get_tree().quit()
