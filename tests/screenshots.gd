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
	Loc.set_language("en")
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	_run()


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func shot(name: String, n: int = 25) -> void:
	await frames(n)
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)


func place(d: Diver, pos: Vector3, yaw: float, pitch: float) -> void:
	d.global_position = pos
	d.velocity = Vector3.ZERO
	d.cam_yaw.rotation.y = yaw
	d.cam_pitch.rotation.x = pitch


## Holds the diver in place while the animation thinks it is swimming.
func hold(d: Diver, pos: Vector3, vel: Vector3, n: int) -> void:
	for i in n:
		d.global_position = pos
		d.velocity = vel
		await get_tree().physics_frame


func _run() -> void:
	await frames(10)
	await shot("00_menu", 40)
	main._start_solo()
	await frames(5)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	var z: Zone = dv.zone
	dv.hud._help.visible = false
	dv.atmosphere.time_of_day = 0.42
	await shot("01_start_surface")
	# A teammate (remote copy) swimming beside us.
	var mate := Diver.new()
	mate.name = "D2"
	mate.peer_id = 2
	mate.display_name = "Bubbles"
	mate.suit_color = Net.COLORS[1]
	mate.zone = z
	mate.set_multiplayer_authority(2)
	dv.divers_root.add_child(mate)
	var p := Vector3(z.canyon_center(-30), -6.0, -30)
	place(d, p, 0.5, -0.15)
	mate.mode = Diver.Mode.SWIM
	mate._net_pos = p + Vector3(-2.5, 0.6, -3.5)
	mate._net_vel = Vector3(-1.2, 0, -3.5)
	mate._net_body_yaw = atan2(1.2, 3.5)
	mate.global_position = mate._net_pos
	await hold(d, p, Vector3.ZERO, 40)
	await shot("02_shallows_teammate")
	# Close-ups of the diver model (front and side) with a free camera.
	var cam := Camera3D.new()
	cam.fov = 40.0
	dv.add_child(cam)
	mate._net_vel = Vector3.ZERO
	mate._net_pos = mate.global_position
	await hold(d, p, Vector3.ZERO, 10)
	var mp := mate.global_position
	for v in [["02b_diver_face", Vector3(0.25, 0.75, -1.1), 0.62], ["02c_diver_side", Vector3(2.4, 0.8, 0.4), 0.0]]:
		cam.global_position = mp + mate.rig.global_basis * v[1]
		cam.look_at(mp + mate.rig.global_basis * Vector3(0, v[2], 0))
		cam.current = true
		await hold(d, p, Vector3.ZERO, 6)
		mate._net_pos = mp
		await shot(v[0], 4)
	cam.current = false
	mate.queue_free()
	place(d, Vector3(z.canyon_center(-120), -16.0, -120), -0.4, -0.25)
	await shot("03_mid")
	var wreck := z.get_node("HarborWreck") as Node3D
	place(d, wreck.global_position + Vector3(8, 4, 8), PI * 0.25, -0.3)
	await shot("04_wreck")
	# First person: swimming stroke in the shallows.
	d.set_fps_view(true)
	var fp := Vector3(z.canyon_center(-60), -8.0, -60)
	place(d, fp, 0.0, -0.2)
	d.mode = Diver.Mode.SWIM
	await hold(d, fp, Vector3(0, 0, -4.0), 50)
	await shot("05_fps_stroke", 1)
	await hold(d, fp, Vector3(0, 0, -4.0), 28)
	await shot("06_fps_stroke2", 1)
	# First person in the dark with the torch and dive computer.
	var sr: AirPocket = z.safe_room
	var outside := sr.to_global(Vector3(0, 1.5, 22))
	place(d, outside, 0.0, -0.1)
	d.set_flashlight(true)
	await hold(d, outside, Vector3.ZERO, 40)
	await shot("07_fps_dark_torch", 1)
	d.set_fps_view(false)
	await hold(d, outside, Vector3.ZERO, 10)
	await shot("08_deep_flashlight")
	var pk: AirPocket = z.pockets[0]
	place(d, pk.to_global(Vector3(0, 6.5, -4)), pk.rotation.y + PI, -0.2)
	d.set_flashlight(false)
	await shot("09_air_pocket")
	place(d, sr.to_global(Vector3(0, 4.5, 4)), 0.0, -0.05)
	await shot("10_safe_room")
	Loc.set_language("hu")
	dv.atmosphere.time_of_day = 0.8
	place(d, Vector3(z.canyon_center(-10), -0.4, -10), PI, 0.1)
	await shot("11_evening_hu")
	dv.hud._open_overlay("pause")
	await shot("12_pause_hu")
	dv.hud._close_pause()
	var boat := z.get_node("DiveBoat") as Node3D
	var bcam := Camera3D.new()
	bcam.fov = 50.0
	dv.add_child(bcam)
	dv.atmosphere.time_of_day = 0.45
	bcam.global_position = boat.global_position + Vector3(9, 3.5, 7)
	bcam.look_at(boat.global_position + Vector3(0, 0.8, 0))
	bcam.current = true
	await shot("13_boat")
	bcam.global_position = wreck.global_position + wreck.global_basis * Vector3(4, 2, 9)
	bcam.look_at(wreck.global_position)
	await shot("14_wreck_close")
	Loc.set_language("en")
	get_tree().quit()
