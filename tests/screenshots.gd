extends Node
## Renders a set of screenshots for visual review (needs a display/GPU).
##   godot --path . res://tests/screenshots.tscn -- <output_dir> [spirit]
## "spirit" renders only the death set: mermaid spirit, remains, recall pod.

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
	if args.size() > 1 and args[1] == "spirit":
		_run_spirit()
	elif args.size() > 1 and args[1] == "zone2":
		_run_zone2()
	elif args.size() > 1 and args[1] == "zone3":
		_run_zone3()
	elif args.size() > 1 and args[1] == "zone4":
		_run_zone4()
	elif args.size() > 1 and args[1] == "zone5":
		_run_zone5()
	elif args.size() > 1 and args[1] == "camps":
		_run_camps()
	elif args.size() > 1 and args[1] == "scooter":
		_run_scooter()
	elif args.size() > 1 and args[1] == "graph":
		_run_graph()
	elif args.size() > 1 and args[1] == "tow":
		_run_tow()
	elif args.size() > 1 and args[1] == "v29":
		_run_v29()
	elif args.size() > 1 and args[1] == "v31":
		_run_v31()
	elif args.size() > 1 and args[1] == "v32":
		_run_v32()
	elif args.size() > 1 and args[1] == "v33":
		_run_v33()
	elif args.size() > 1 and args[1] == "v34":
		_run_v34()
	elif args.size() > 1 and args[1] == "v28":
		_run_v28()
	elif args.size() > 1 and args[1] == "team":
		_run_team()
	elif args.size() > 1 and args[1] == "notes":
		_run_notes()
	elif args.size() > 1 and args[1] == "logbook":
		_run_logbook()
	elif args.size() > 1 and args[1] == "lure":
		_run_lure()
	elif args.size() > 1 and args[1] == "menu":
		_run_menu()
	elif args.size() > 1 and args[1] == "stroke":
		_run_stroke()
	elif args.size() > 1 and args[1] == "detail":
		_run_detail(args.slice(2))
	elif args.size() > 1 and args[1] == "route":
		_run_route(args.slice(2))
	elif args.size() > 1 and args[1] == "lobby":
		_run_lobby()
	elif args.size() > 1 and args[1] == "creatures":
		_run_creatures()
	elif args.size() > 1 and args[1] == "fp":
		_run_fp()
	elif args.size() > 1 and args[1] == "surface":
		_run_surface()
	elif args.size() > 1 and args[1] == "descent":
		await _run_descent()
	elif args.size() > 1 and args[1] == "hatch":
		_run_hatch()
	elif args.size() > 1 and args[1] == "bubbles":
		_run_bubbles()
	elif args.size() > 2 and args[1] == "v36":
		_run_v36(args[2])
	elif args.size() > 2 and args[1] == "world":
		_run_world(args[2])
	else:
		_run()


## Review shots skip the arrival silt (the `descent` mode shows it).
func _clear_murk(dv: Dive) -> void:
	if dv.zone.arrival_beacon and not dv.zone.arrival_beacon.on:
		dv.zone.arrival_beacon.switch_on(false)
		dv.atmosphere.murk = 0.0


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
	main._start_solo(false)
	await frames(5)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	var z: Zone = dv.zone
	_clear_murk(dv)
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
	var p := z.route_point(0.08)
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
	place(d, z.route_point(0.22), -0.4, -0.25)
	await shot("03_mid")
	var wreck := z.get_node("HarborWreck") as Node3D
	place(d, wreck.global_position + Vector3(8, 4, 8), PI * 0.25, -0.3)
	await shot("04_wreck")
	# First person: swimming stroke in the shallows.
	d.set_fps_view(true)
	var fp := z.route_point(0.12)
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
	place(d, z.spawn_point, PI, 0.1)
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
	bcam.current = false
	# New areas of the bigger map.
	var lay: ZoneLayout = z.layout
	var kv: Vector4 = lay.path("kelp").pts[3]
	var kn: Vector4 = lay.path("kelp").pts[4]
	var kp := Vector3(kv.x, -kv.z + 4.0, kv.y)
	place(d, kp, atan2(-(kn.x - kv.x), -(kn.y - kv.y)), -0.15)
	await shot("15_kelp_gorge")
	var sk: Dictionary = lay.sink
	var rim := Vector3(sk.c.x, -27.0, sk.c.y + float(sk.r_top) + 3.0)
	place(d, rim, 0.0, -0.75)
	d.set_flashlight(true)
	await shot("16_sinkhole")
	d.set_fps_view(true)
	var tp: Array = lay.tunnel("tunnel_long").pts
	var tpos: Vector3 = tp[1]
	var tdir: Vector3 = (tp[2] - tp[1]).normalized()
	place(d, tpos, atan2(-tdir.x, -tdir.z), -0.05)
	d.mode = Diver.Mode.SWIM
	await hold(d, tpos, tdir * 3.0, 30)
	await shot("17_tunnel_fps", 1)
	var bell_c: Vector3 = lay.bell.c
	place(d, bell_c + Vector3(0, 0.2, 0), 0.0, -0.2)
	d.set_fps_view(false)
	await shot("18_air_bell")
	var ce: Vector2 = lay.basin("cenote").c
	place(d, Vector3(ce.x, -48.0, ce.y + 10.0), 0.0, -0.3)
	await shot("19_cenote_safe_room")
	d.set_flashlight(false)
	var ru: Vector2 = lay.basin("ruins").c
	place(d, Vector3(ru.x + 9.0, -29.0, ru.y + 9.0), PI * 0.25, -0.35)
	await shot("20_ruins")
	var db := z.get_node("DivingBell") as Node3D
	place(d, db.global_position + Vector3(5, 1.0, 5), PI * 0.25, -0.15)
	await shot("21_diving_bell")
	# Aerial views: the cliffs that wall the gorges in.
	bcam.current = true
	var lag: Vector2 = lay.basin("lagoon").c
	bcam.global_position = Vector3(lag.x, 70.0, lag.y + 60.0)
	bcam.look_at(Vector3(lag.x, -10.0, lag.y - 160.0))
	await shot("22_aerial_gorges")
	bcam.global_position = Vector3(lag.x + 40.0, 6.0, lag.y - 20.0)
	bcam.look_at(Vector3(lag.x - 20.0, 2.0, lag.y - 80.0))
	await shot("23_cliffs_surface")
	bcam.current = false
	# Sonar map after a trip down the main route.
	var dm: DiveMap = dv.hud._map
	for i in 60:
		d.global_position = z.route_point(i / 60.0)
		dm._timer = 0.0
		dm.track(0.0)
	place(d, z.route_point(0.45), 0.3, -0.2)
	dm.visible = true
	await shot("24_sonar_map", 6)
	dm.visible = false
	Loc.set_language("en")
	get_tree().quit()


## Close-ups of the hazards (moray idle and lunging, jellyfish, urchin) and the
## ambient creatures (octopus, reef shark, vampire squid, siphonophore).
func _run_creatures() -> void:
	await frames(10)
	main._start_solo(false)
	await frames(5)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	var z: Zone = dv.zone
	_clear_murk(dv)
	dv.hud.visible = false
	var lag: Vector2 = z.layout.basin("lagoon").c
	var base := z._floor(Vector3(lag.x, 0, lag.y)) + Vector3(0, 2.0, 0)
	d.global_position = base + Vector3(40, 30, 40)
	d.process_mode = Node.PROCESS_MODE_DISABLED
	d.visible = false
	var cam := Camera3D.new()
	cam.near = 0.02
	z.add_child(cam)
	cam.current = true
	var lamp := OmniLight3D.new()
	lamp.omni_range = 8.0
	lamp.light_energy = 1.6
	cam.add_child(lamp)
	lamp.position = Vector3(0.6, 0.8, 0)
	var eel := Moray.new()
	z.add_child(eel)
	eel.global_position = base
	eel.look_at(base + Vector3(0, 0, -1), Vector3.UP)
	cam.global_position = base + Vector3(0.9, 0.25, -1.6)
	cam.look_at(base + Vector3(0, 0, -0.4))
	await shot("80_moray", 12)
	cam.global_position = base + Vector3(0.35, 0.08, -0.85)
	cam.look_at(base + Vector3(0, 0.02, -0.55))
	await shot("81_moray_head", 6)
	eel._lunge = 0.8
	eel._cooldown = 99.0
	cam.global_position = base + Vector3(1.6, 0.4, -2.2)
	cam.look_at(base + Vector3(0, 0, -1.4))
	await frames(4)
	await shot("82_moray_lunge", 1)
	eel.queue_free()
	var j := Jellyfish.new()
	j.hue = 0.8
	z.add_child(j)
	j._base = base
	cam.global_position = base + Vector3(0, 0.0, 2.2)
	cam.look_at(base + Vector3(0, -0.3, 0))
	await frames(2)
	j.set_process(false)
	j.position = base
	await shot("83_jellyfish", 10)
	j.queue_free()
	var u := Urchin.new()
	z.add_child(u)
	u.global_position = z._floor(base)
	cam.global_position = u.global_position + Vector3(0.9, 0.6, 0.9)
	cam.look_at(u.global_position + Vector3(0, 0.15, 0))
	await shot("84_urchin", 10)
	u.queue_free()
	# The v0.25 creatures: octopus resting and inking, reef shark, vampire
	# squid calm and flared, a siphonophore string.
	var oc := Octopus.new()
	oc.zone = z
	oc.seed_value = 5
	z.add_child(oc)
	oc.global_position = z._floor(base)
	await frames(6)
	oc.set_process(false)
	cam.global_position = oc.global_position + Vector3(1.2, 0.7, 1.2)
	cam.look_at(oc.global_position + Vector3(0, 0.15, 0))
	await shot("84b_octopus", 6)
	oc.set_process(true)
	oc._flee(oc.global_position + Vector3(1, 0, 0))
	await frames(10)
	cam.look_at(oc.global_position + Vector3(0, 0.15, 0))
	await shot("84c_octopus_ink", 2)
	oc.queue_free()
	var sh := ReefShark.new()
	sh.zone = z
	z.add_child(sh)
	sh.global_position = base + Vector3(0, 2.0, 0)
	await frames(4)
	sh.set_process(false)
	sh.global_position = base + Vector3(0, 2.0, 0)
	sh.rotation = Vector3(0, 0.4, 0)
	cam.global_position = base + Vector3(3.2, 2.3, 1.6)
	cam.look_at(base + Vector3(0, 2.0, 0))
	await shot("84d_reef_shark", 6)
	sh.queue_free()
	var vs := VampireSquid.new()
	vs.zone = z
	z.add_child(vs)
	vs.global_position = base + Vector3(0, 1.0, 0)
	vs._anchor = vs.position
	await frames(4)
	vs.set_process(false)
	cam.global_position = vs.global_position + Vector3(0.7, 0.2, 0.7)
	cam.look_at(vs.global_position)
	lamp.light_energy = 0.6
	await shot("84e_vampire_squid", 6)
	vs.set_process(true)
	vs._flare(Vector3(0.05, 0, 0.05))
	await frames(30)
	vs.set_process(false)
	cam.global_position = vs.global_position + Vector3(0.7, 0.2, 0.7)
	cam.look_at(vs.global_position)
	await shot("84f_vampire_squid_flare", 2)
	vs.queue_free()
	var sp := Siphonophore.new()
	sp.length = 8.0
	z.add_child(sp)
	sp.global_position = base + Vector3(0, 6.0, 0)
	cam.global_position = base + Vector3(0, 3.0, 4.5)
	cam.look_at(base + Vector3(0, 3.0, 0))
	lamp.light_energy = 0.2
	await shot("84g_siphonophore", 6)
	sp.queue_free()
	lamp.light_energy = 1.6
	# Every fish kind side by side, seen from the side.
	var row := Node3D.new()
	z.add_child(row)
	row.global_position = base + Vector3(0, 0.5, 0)
	var x := 0.0
	for kind in SeaLife.FISH:
		var f: Dictionary = SeaLife.FISH[kind]
		var fm := MeshInstance3D.new()
		fm.mesh = SeaLife.fish_mesh(kind)
		fm.material_override = SeaLife.creature_mat(0, {"length": float(f.len), "amp": 0.2, "speed": 6.0, "sheen": 0.55, "skin": 1, "skin_scale": snappedf(float(f.len) * 0.045, 0.001)})
		var s := 0.5 / float(f.len)  # all shown at the same size
		fm.scale = Vector3.ONE * s
		fm.rotation.y = PI / 2
		fm.position = Vector3(x, 0, 0)
		row.add_child(fm)
		x += 0.6
	cam.global_position = row.global_position + Vector3(x * 0.5 - 0.3, 0.15, 2.4)
	cam.look_at(row.global_position + Vector3(x * 0.5 - 0.3, 0, 0))
	await shot("85_fish", 10)
	# A current: streaks and silt drifting across the view.
	var currents := z.find_children("*", "WaterCurrent", true, false)
	if currents.size() > 0:
		var wc: WaterCurrent = currents[0]
		var flow := wc.force.normalized()
		var across := flow.cross(Vector3.UP).normalized()
		cam.global_position = wc.global_position
		cam.look_at(wc.global_position + across * 5.0 + flow * 2.0)
		await shot("86_current", 40)
	get_tree().quit()


## First person: own body and fins looking down, swimming backwards, an
## item in hand and being used, the aim outline, the start pack on the boat
## and the Zone 1 cenote roof.
func _run_fp() -> void:
	await frames(10)
	main._start_solo(false)
	await frames(5)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	var z: Zone = dv.zone
	_clear_murk(dv)
	dv.hud._help.visible = false
	# The start pack on the boat's deck.
	var sc: LootCrate = z.supply_crate
	var sp := sc.global_position + Vector3(1.8, 1.6, 1.8)
	var to := sc.global_position - sp
	place(d, sp, atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
	d.mode = Diver.Mode.LAND
	await hold(d, sp, Vector3.ZERO, 30)
	await shot("70_start_pack", 1)
	var bp := z.route_point(0.12)
	d.mode = Diver.Mode.SWIM
	d.set_flashlight(true)
	place(d, bp, 0.3, -1.3)
	await hold(d, bp, Vector3.ZERO, 60)
	await shot("71_look_down_idle", 1)
	var side_cam := Camera3D.new()
	z.add_child(side_cam)
	var side_view := func(name: String) -> void:
		var r: Vector3 = d.cam_yaw.global_transform.basis.x
		side_cam.global_position = d.camera.global_position + r * 2.2 + Vector3(0, 0.3, 0)
		side_cam.look_at(d.camera.global_position + Vector3(0, -0.6, 0))
		side_cam.current = true
		await shot(name, 1)
		d.camera.current = true
	await side_view.call("71s_side_idle")
	var fwd := -d.cam_yaw.global_transform.basis.z
	place(d, bp, 0.3, -1.0)
	await hold(d, bp, fwd * 2.5, 70)
	await shot("72_look_down_swim", 1)
	await side_view.call("72s_side_swim")
	place(d, bp, 0.3, -1.2)
	await hold(d, bp, -fwd * 1.8, 70)
	await shot("73_swim_backwards", 1)
	place(d, bp, 0.3, -0.1)
	await hold(d, bp, -fwd * 1.8, 30)
	await shot("74_swim_backwards_ahead", 1)
	# An item in hand, then used.
	d.add_item("oxygen")
	d.add_item("flare")
	d.select_slot(0, true)
	place(d, bp, 0.3, -0.15)
	await hold(d, bp, Vector3.ZERO, 40)
	await shot("75_holding_oxygen", 1)
	d.oxygen = 40.0
	d.begin_use(0)
	await hold(d, bp, Vector3.ZERO, 8)
	await shot("76_using_oxygen", 1)
	await hold(d, bp, Vector3.ZERO, 40)
	d.select_slot(1, true)
	await hold(d, bp, Vector3.ZERO, 30)
	await shot("77_holding_flare", 1)
	# The aim outline on a pickup in reach.
	var pu := Pickup.new()
	pu.kind = "battery"
	z.add_child(pu)
	pu.global_position = bp + fwd * 1.3 + Vector3.DOWN * 0.3
	place(d, bp, 0.3, -0.25)
	await hold(d, bp, Vector3.ZERO, 30)
	await shot("78_outline", 1)
	# Under the cenote roof.
	var cb: Dictionary = z.layout.basin("cenote")
	var cp := Vector3(cb.c.x, -20.0, cb.c.y)
	place(d, cp, 0.0, 0.9)
	await hold(d, cp, Vector3.ZERO, 40)
	await shot("79_cenote_roof", 1)
	get_tree().quit()


## Quick check of the first-person breathing bubbles.
## Above the sea: the water surface from the boat and from the air, the
## coast (cliffs, scrub, lighthouse), the map edge, and the surface seen
## from below (Snell's window).
func _run_surface() -> void:
	await frames(10)
	main._start_solo(false)
	await frames(5)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	var z: Zone = dv.zone
	_clear_murk(dv)
	dv.hud.visible = false
	d.process_mode = Node.PROCESS_MODE_DISABLED
	d.visible = false
	var cam := Camera3D.new()
	cam.far = 1500.0
	z.add_child(cam)
	cam.current = true
	var boat: Vector3 = z.boat_node.position
	var lh: Node3D = null
	for n in z.find_children("*", "Lighthouse", true, false):
		lh = n
	cam.global_position = boat + Vector3(-2.0, 3.2, 6.0)
	if lh:
		cam.look_at(lh.global_position + Vector3(0, 6, 0))
	else:
		cam.look_at(boat + Vector3(0, 0, -40))
	await shot("90_from_boat", 30)
	cam.global_position = boat + Vector3(0, 1.4, 0) + Vector3(5, 0, 3)
	cam.look_at(boat + Vector3(40, -2.0, -30))
	await shot("91_water_close", 10)
	cam.global_position = boat + Vector3(-40, 45, 70)
	cam.look_at(boat + Vector3(30, 0, -60))
	await shot("92_aerial_coast", 10)
	if lh:
		var lp := lh.global_position
		cam.global_position = lp + Vector3(18, 9, 22)
		cam.look_at(lp + Vector3(0, 8, 0))
		await shot("93_lighthouse", 10)
	# The map edge: the coast rears up into cliffs.
	var sh: Shore = z.shore
	print("shore: ", sh.cliffs.size(), " cliffs, ", sh.plants.size(), " plants")
	if sh.cliffs.size() > 0:
		var cl: Vector3 = sh.cliffs[sh.cliffs.size() / 2].global_position
		var mid := Vector3(0, 0, (ZoneLayout.Z_MIN + ZoneLayout.Z_MAX) * 0.5)
		var inward := (mid - Vector3(cl.x, 0, cl.z)).normalized()
		cam.global_position = Vector3(cl.x, 0, cl.z) + inward * 60.0 + Vector3(0, 12, 0)
		cam.look_at(cl + Vector3(0, 8, 0))
		await shot("94_edge_cliff", 10)
	if sh.plants.size() > 0:
		var pl: Vector3 = sh.plants[0].global_position
		cam.global_position = pl + Vector3(6, 2.5, 6)
		cam.look_at(pl + Vector3(0, 0.8, 0))
		await shot("98_scrub", 10)
	cam.global_position = Vector3(0, 60, ZoneLayout.Z_MAX - 80)
	cam.look_at(Vector3(0, 0, ZoneLayout.Z_MAX - 300))
	await shot("95_aerial_bay", 10)
	# Under the surface, looking up.
	cam.global_position = boat + Vector3(6, -3.0, -4)
	cam.rotation = Vector3(1.1, 0.4, 0)
	await shot("96_snell_window", 10)
	dv.atmosphere.time_of_day = 0.8
	cam.global_position = boat + Vector3(-2.0, 3.2, 6.0)
	if lh:
		cam.look_at(lh.global_position + Vector3(0, 6, 0))
	await shot("97_dusk", 30)
	get_tree().quit()


func _run_bubbles() -> void:
	await frames(10)
	main._start_solo(false)
	await frames(5)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	dv.hud._help.visible = false
	var bp := dv.zone.route_point(0.3)
	place(d, bp, 0.4, 0.05)
	d.mode = Diver.Mode.SWIM
	await hold(d, bp, Vector3.ZERO, 30)
	for k in 3:
		await hold(d, bp, Vector3.ZERO, 20)
		var fb: GPUParticles3D = d._fp_bubbles[0]
		print("emit ", fb.emitting, " vis ", fb.is_visible_in_tree(), " pos ", fb.global_position, " cam ", get_viewport().get_camera_3d().global_position, " layers ", fb.layers, " mask ", get_viewport().get_camera_3d().cull_mask, " breath ", Sfx.breath_time())
		await shot("bub_%d" % k, 1)
	# Under the software renderer the audio clock races ahead of the frames,
	# so hold an exhale on purpose for the picture.
	d.set_process(false)
	for fb in d._fp_bubbles:
		fb.emitting = true
	await hold(d, bp, Vector3.ZERO, 50)
	await shot("bub_forced", 1)
	get_tree().quit()


## Zone 2: arrival with its title card, the set pieces from above, the
## silt veil lifting and the four crate tiers opening.
## Zone 3: the lift, first-person views in the mine gallery and the rift,
## and overviews of the set pieces from under the roof.
func _run_zone3() -> void:
	await frames(10)
	GameState.settings["start_zone"] = 3
	GameState.settings["route_picks"] = {"3": "mine"}
	main._start_solo(false)
	GameState.settings["start_zone"] = 1
	GameState.settings["route_picks"] = {}
	await frames(5)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	var z: Zone = dv.zone
	_clear_murk(dv)
	dv.hud._help.visible = false
	var lay: ZoneLayout = z.layout
	var sp := d.global_position
	place(d, sp, z.spawn_yaw, -0.15)
	d.mode = Diver.Mode.SWIM
	await hold(d, sp, Vector3.ZERO, 120)
	await shot("90_z3_arrival", 1)
	for e in [["kelp", "91_z3_gallery_fp"], ["terraces", "92_z3_rift_fp"]]:
		var pts: Array = lay.path(e[0]).pts
		var a: Vector4 = pts[2]
		var b: Vector4 = pts[3]
		var p := Vector3(a.x, z.floor_height(a.x, a.y) + 2.0, a.y)
		var yaw := atan2(-(b.x - a.x), -(b.y - a.y))
		place(d, p, yaw, -0.1)
		d.set_flashlight(true)
		await hold(d, p, Vector3.ZERO, 60)
		await shot(e[1], 1)
		if e[0] == "kelp":
			for k in 4:
				var q := p + Vector3(-sin(yaw), 0, -cos(yaw)) * (2.0 + k * 2.5)
				if z.silt: z.silt.stir(Vector3(q.x, z.floor_height(q.x, q.z) + 0.6, q.z), 1.0)
			await hold(d, p, Vector3.ZERO, 90)
			await shot("91b_z3_silt", 1)
	var cam := Camera3D.new()
	cam.far = 400.0
	z.add_child(cam)
	cam.current = true
	var cl := OmniLight3D.new()
	cl.omni_range = 40.0
	cl.light_energy = 2.0
	cl.omni_attenuation = 0.6
	cam.add_child(cl)
	var views := [["lagoon", "93_z3_lift", 8.0, 12.0], ["wreck_basin", "94_z3_grotto", 18.0, 30.0],
			["ruins", "95_z3_bone_hall", 7.0, 11.0], ["coral_garden", "96_z3_springs", 8.0, 14.0],
			["kelp_hollow", "97_z3_collapsed", 8.0, 12.0], ["sink_rim", "98_z3_shaft", 12.0, 20.0]]
	for v in views:
		var c: Vector2 = lay.basin(v[0]).c
		var fy := z.floor_height(c.x, c.y)
		var cp := Vector3(c.x + v[3] * 0.6, 0, c.y + v[3])
		cp.y = minf(z.floor_height(cp.x, cp.z) + v[2], z.roof_height(cp.x, cp.z) - 2.0)
		cam.global_position = cp
		cam.look_at(Vector3(c.x, fy + 1.0, c.y))
		await shot(v[1], 8)
	cam.current = false
	get_tree().quit()


## Zone 4: arrival, the vent fields in first person, a mimic biting, the
## set pieces from a free camera and the giant shadow overhead.
func _run_zone4() -> void:
	await frames(10)
	GameState.settings["start_zone"] = 4
	GameState.settings["route_picks"] = {"4": "abyss"}
	main._start_solo(false)
	GameState.settings["start_zone"] = 1
	GameState.settings["route_picks"] = {}
	await frames(5)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	var z: Zone = dv.zone
	_clear_murk(dv)
	dv.hud._help.visible = false
	var lay: ZoneLayout = z.layout
	var sp := d.global_position
	place(d, sp, z.spawn_yaw, -0.15)
	d.mode = Diver.Mode.SWIM
	d.set_flashlight(true)
	await hold(d, sp, Vector3.ZERO, 120)
	await shot("A0_z4_arrival", 1)
	await hold(d, sp, Vector3.ZERO, 240)
	await shot("A0b_z4_beacons", 1)
	var vents := z.find_children("*", "ThermalVent", true, false)
	if not vents.is_empty():
		var v: ThermalVent = vents[0]
		var p := v.global_position + Vector3(6.0, v.height * 0.6, 6.0)
		place(d, p, atan2(-(v.global_position.x - p.x), -(v.global_position.z - p.z)), 0.05)
		await hold(d, p, Vector3.ZERO, 60)
		await shot("A1_z4_vent_fp", 1)
	var mimics := z.find_children("*", "LootCrate", true, false).filter(func(n: Node) -> bool: return n.mimic)
	if mimics.is_empty():
		# This seed rolled none: put one beside the landing spot.
		var fake := LootCrate.new()
		fake.style = LootCrate.STRONG
		fake.mimic = true
		fake.contents = ["pearl"]
		fake.position = z._floor(sp + Vector3(6.0, 0, 0)) + Vector3(0, -0.06, 0)
		z.add_child(fake)
		mimics = [fake]
	if not mimics.is_empty():
		var mc: LootCrate = mimics[0]
		var mp := mc.global_transform * Vector3(0, 1.2, 2.6)
		place(d, mp, atan2(-(mc.global_position.x - mp.x), -(mc.global_position.z - mp.z)), -0.35)
		await hold(d, mp, Vector3.ZERO, 30)
		await shot("A2_z4_mimic_shut", 1)
		mc.open(true)
		await hold(d, mp, Vector3.ZERO, 14)
		await shot("A3_z4_mimic_bite", 1)
	var cam := Camera3D.new()
	cam.far = 500.0
	z.add_child(cam)
	cam.current = true
	var cl := OmniLight3D.new()
	cl.omni_range = 45.0
	cl.light_energy = 2.2
	cl.omni_attenuation = 0.6
	cam.add_child(cl)
	var views := [["wreck_basin", "A4_z4_plain", 14.0, 26.0], ["ruins", "A5_z4_vent_mound", 10.0, 18.0],
			["kelp_hollow", "A6_z4_black_reef", 8.0, 12.0], ["coral_garden", "A7_z4_brine_pool", 9.0, 14.0]]
	for vw in views:
		var c: Vector2 = lay.basin(vw[0]).c
		var fy := z.floor_height(c.x, c.y)
		cam.global_position = Vector3(c.x + vw[3] * 0.6, fy + vw[2], c.y + vw[3])
		cam.look_at(Vector3(c.x, fy + 1.0, c.y))
		await shot(vw[1], 8)
	# Look up at the giant shadow.
	var lv: Leviathan = z.find_children("*", "Leviathan", true, false)[0]
	cam.global_position = lv.centre + Vector3(0, -30.0, 0)
	cl.light_energy = 0.0
	await frames(2)
	cam.look_at(lv.global_position)
	await shot("A8_z4_shadow", 4)
	# And close, as it sweeps past.
	lv.set_process(false)
	var head := lv.global_transform * Vector3(0, 0, -lv.length * 0.3)
	cam.global_position = lv.global_transform * Vector3(lv.length * 0.55, -lv.length * 0.2, -lv.length * 0.1)
	cam.look_at(head)
	await shot("A9_z4_leviathan_close", 4)
	cam.current = false
	get_tree().quit()


func _run_zone5() -> void:
	await frames(10)
	GameState.settings["start_zone"] = 5
	GameState.settings["route_picks"] = {"2": "wrecks", "3": "mine", "4": "abyss"}  # the Lost City
	main._start_solo(false)
	GameState.settings["start_zone"] = 1
	GameState.settings.erase("route_picks")
	await frames(5)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	var z: Zone = dv.zone
	_clear_murk(dv)
	dv.hud._help.visible = false
	var lay: ZoneLayout = z.layout
	var sp := d.global_position
	place(d, sp, z.spawn_yaw, -0.1)
	d.mode = Diver.Mode.SWIM
	d.set_flashlight(true)
	await hold(d, sp, Vector3.ZERO, 120)
	await shot("B0_z5_arrival", 1)
	await hold(d, sp, Vector3.ZERO, 240)
	await shot("B1_z5_gate_view", 1)
	# On the Grand Avenue, facing a sentinel.
	var sen: Sentinel = z.find_children("*", "Sentinel", true, false)[0]
	var ep := sen.global_transform * Vector3(-5.0, 3.0, 9.0)
	place(d, ep, atan2(-(sen.global_position.x - ep.x), -(sen.global_position.z - ep.z)), -0.05)
	await hold(d, ep, Vector3.ZERO, 50)
	await shot("B2_z5_sentinel_fp", 1)
	var cam := Camera3D.new()
	cam.far = 500.0
	z.add_child(cam)
	cam.current = true
	var cl := OmniLight3D.new()
	cl.omni_range = 45.0
	cl.light_energy = 1.2
	cl.omni_attenuation = 0.6
	cam.add_child(cl)
	var views := [["wreck_basin", "B3_z5_plaza", 16.0, 34.0], ["ruins", "B4_z5_temple", 13.0, 15.0],
			["kelp_hollow", "B5_z5_hall_of_pillars", 10.0, 16.0], ["coral_garden", "B6_z5_glyph_garden", 11.0, 15.0]]
	for vw in views:
		var c: Vector2 = lay.basin(vw[0]).c
		var fy := z.floor_height(c.x, c.y)
		cam.global_position = Vector3(c.x + vw[3] * 0.6, fy + vw[2], c.y + vw[3])
		cam.look_at(Vector3(c.x, fy + 2.0, c.y))
		await shot(vw[1], 8)
	# Along the avenue.
	var tp: Array = lay.path("terraces").pts
	var a0: Vector4 = tp[1]
	var a1: Vector4 = tp[3]
	cam.global_position = Vector3(a0.x, z.floor_height(a0.x, a0.y) + 6.0, a0.y)
	cam.look_at(Vector3(a1.x, z.floor_height(a1.x, a1.y) + 3.0, a1.y))
	await shot("B7_z5_avenue", 8)
	# The aqueduct.
	var kp: Array = lay.path("kelp").pts
	var k0: Vector4 = kp[3]
	var k1: Vector4 = kp[4]
	cam.global_position = Vector3(k0.x, z.floor_height(k0.x, k0.y) + 4.0, k0.y)
	cam.look_at(Vector3(k1.x, z.floor_height(k1.x, k1.y) + 6.0, k1.y))
	await shot("B8_z5_aqueduct", 8)
	# The Core asleep, then awake.
	var vc := z.veil.global_position
	cam.global_position = vc + Vector3(10.0, 7.0, 12.0)
	cam.look_at(vc + Vector3(0, 2.0, 0))
	await shot("B9_z5_core_asleep", 8)
	z.veil.lift(false)
	await frames(4)
	cam.global_position = vc + Vector3(14.0, 9.0, 16.0)
	cam.look_at(vc + Vector3(0, 5.0, 0))
	await shot("BA_z5_core_awake", 8)
	cam.current = false
	dv._rpc_zone_complete()
	await shot("BB_z5_ending", 10)
	get_tree().paused = false
	get_tree().quit()


func _run_zone2() -> void:
	await frames(10)
	GameState.settings["start_zone"] = 2
	GameState.settings["route_picks"] = {"2": "wrecks"}
	main._start_solo(false)
	GameState.settings["start_zone"] = 1
	GameState.settings["route_picks"] = {}
	await frames(5)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	var z: Zone = dv.zone
	_clear_murk(dv)
	dv.hud._help.visible = false
	var lay: ZoneLayout = z.layout
	var sp := d.global_position
	place(d, sp, 0.6, -0.15)
	d.mode = Diver.Mode.SWIM
	await hold(d, sp, Vector3.ZERO, 40)
	await shot("40_z2_arrival", 1)
	await hold(d, sp, Vector3.ZERO, 80)
	await shot("41_z2_arrival_title", 1)
	var cam := Camera3D.new()
	cam.far = 400.0
	z.add_child(cam)
	cam.current = true
	var views := [["wreck_basin", "42_z2_freighter", 26.0, 30.0], ["terraces", "43_z2_containers", 18.0, 22.0],
			["ruins", "44_z2_ferry", 16.0, 26.0], ["coral_garden", "45_z2_cold_seep", 10.0, 16.0],
			["kelp_hollow", "46_z2_anchor_field", 12.0, 18.0]]
	# Review lamp: the free camera has no flashlight.
	var cl := OmniLight3D.new()
	cl.omni_range = 45.0
	cl.light_energy = 2.5
	cl.omni_attenuation = 0.6
	cam.add_child(cl)
	for v in views:
		var c := Vector2.ZERO
		if v[0] == "terraces":
			var tps: Array = lay.path("terraces").pts
			var tv: Vector4 = tps[tps.size() / 2]
			c = Vector2(tv.x, tv.y)
		else:
			c = lay.basin(v[0]).c
		var fy := z.floor_height(c.x, c.y)
		cam.global_position = Vector3(c.x + v[3] * 0.6, fy + v[2], c.y + v[3])
		cam.look_at(Vector3(c.x, fy + 1.0, c.y))
		await shot(v[1], 8)
	# The way down under its silt, then the beacon firing.
	var vp := z.veil.global_position
	var vb: Dictionary = lay.basin("cenote")
	var back := (Vector3(vb.c.x, vp.y, vb.c.y) - vp).normalized()
	if back.length() < 0.5:
		back = Vector3(0, 0, -1)
	cam.global_position = vp - back * 0.0 + Vector3(0, 9.0, 0) + Vector3(back.z, 0, -back.x) * 18.0
	cam.look_at(vp + Vector3.UP * 2.0)
	await shot("47_z2_veil", 10)
	dv._rpc_set_cells(Zone.CELLS_NEEDED)
	await shot("48_z2_veil_ping", 12)
	await shot("49_z2_veil_open", 160)
	cam.current = false
	await shot("50_z2_veil_title", 1)
	cam.current = true
	# One of each crate tier: shut, then opening.
	var by_style := {}
	for c in z.find_children("*", "LootCrate", true, false):
		if not by_style.has(c.style):
			by_style[c.style] = c
	var i := 0
	for s in [LootCrate.WOOD, LootCrate.RUST, LootCrate.CASE, LootCrate.STRONG]:
		var crate: LootCrate = by_style.get(s)
		if crate == null:
			continue
		var cp := crate.global_position
		cam.global_position = cp + crate.global_basis.z * 1.6 + crate.global_basis.x * 0.7 + Vector3.UP * 1.5
		cam.look_at(cp + Vector3.UP * 0.3)
		# A lamp so the deep zone's crates can be seen in the picture.
		var lamp := OmniLight3D.new()
		lamp.omni_range = 6.0
		lamp.light_energy = 2.0
		z.add_child(lamp)
		lamp.global_position = cam.global_position + Vector3.UP * 0.5
		await shot("5%d_crate_%s" % [1 + i * 2, s], 8)
		crate.open(true)
		await shot("5%d_crate_%s_opening" % [2 + i * 2, s], 25)
		await frames(120)
		await shot("6%d_crate_%s_open" % [i, s], 1)
		lamp.queue_free()
		i += 1
	get_tree().quit()


func lag3(lay: ZoneLayout) -> Vector3:
	var c: Vector2 = lay.basin("lagoon").c
	return Vector3(c.x, 0.0, c.y)


## The safe room's exit hatch: two cells in, then the third spins it open,
## then it swings wide; the diver climbing out onto the ledge.
func _run_hatch() -> void:
	await frames(10)
	main._start_solo(false)
	await frames(5)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	var z: Zone = dv.zone
	_clear_murk(dv)
	dv.hud._help.visible = false
	var hatch: ExitHatch = z.exit_hatch
	var fwd := hatch.global_transform.basis.z
	var at := hatch.global_position + fwd * 2.6 + Vector3(0.5, 0.2, 0)
	var tp := hatch.global_position - (at + Vector3.UP * 0.6)
	place(d, at, atan2(-tp.x, -tp.z), atan2(tp.y, Vector2(tp.x, tp.z).length()))
	d.mode = Diver.Mode.LAND
	await hold(d, at, Vector3.ZERO, 20)
	hatch.set_cells(2)
	await hold(d, at, Vector3.ZERO, 40)
	await shot("H0_hatch_two_cells", 1)
	hatch.set_cells(3)
	await hold(d, at, Vector3.ZERO, 120)
	await shot("H1_hatch_powered", 1)
	hatch.open_wide()
	await hold(d, at, Vector3.ZERO, 90)
	await shot("H2_hatch_open", 1)
	get_tree().quit()


func _run_descent() -> void:
	await frames(10)
	GameState.settings["route_picks"] = {"2": "wrecks", "3": "mine", "4": "abyss"}
	main._start_solo(false)
	await frames(5)
	main.dive.hud._help.visible = false
	main.host_next_zone()
	var tr: DescentTransition = main._descent
	while tr._phase == 0 and tr._t < 0.45:
		await frames(1)
	await shot("T0_descent_fade", 1)
	while tr._phase < 1 or (tr._phase == 1 and tr._t < 1.4):
		await frames(1)
	await shot("T1_descent_fall", 1)
	while is_instance_valid(tr) and (tr._phase < 2 or tr._t < 0.4):
		await frames(1)
	await shot("T2_descent_arrive", 1)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	var z: Zone = dv.zone
	dv.hud._help.visible = false
	var bc: ArrivalBeacon = z.arrival_beacon
	var at := bc.global_position + Vector3(2.6, 1.4, 2.2)
	var tp := bc.global_position + Vector3(0, 1.4, 0) - at
	place(d, at, atan2(-tp.x, -tp.z), atan2(tp.y, Vector2(tp.x, tp.z).length()))
	await hold(d, at, Vector3.ZERO, 120)
	await shot("T3_murk_buoy_waiting", 1)
	var high := bc.global_position + Vector3(5.0, 7.0, 5.0)
	var tph := bc.global_position + Vector3(-6.0, 0.0, -6.0) - high
	place(d, high, atan2(-tph.x, -tph.z), atan2(tph.y, Vector2(tph.x, tph.z).length()))
	bc.interact(d)
	await hold(d, high, Vector3.ZERO, 150)
	await shot("T4_buoy_ping", 1)
	while dv.atmosphere.murk > 0.05:
		await frames(1)
	var back := at + Vector3(4.0, 2.5, 4.0)
	var tp2 := bc.global_position + Vector3(0, 3.0, 0) - back
	place(d, back, atan2(-tp2.x, -tp2.z), atan2(tp2.y, Vector2(tp2.x, tp2.z).length()))
	await hold(d, back, Vector3.ZERO, 60)
	await shot("T5_silt_settled", 1)
	GameState.settings.erase("route_picks")
	get_tree().quit()


func _run_spirit() -> void:
	await frames(10)
	main._start_solo(false)
	await frames(5)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	var z: Zone = dv.zone
	_clear_murk(dv)
	dv.hud._help.visible = false
	dv.atmosphere.time_of_day = 0.42
	# A fallen teammate (remote copy) whose spirit follows us.
	var mate := Diver.new()
	mate.name = "D2"
	mate.peer_id = 2
	mate.display_name = "Bubbles"
	mate.suit_color = Net.COLORS[1]
	mate.zone = z
	mate.set_multiplayer_authority(2)
	dv.divers_root.add_child(mate)
	var p := z.route_point(0.1)
	place(d, p, 0.0, 0.0)
	d.mode = Diver.Mode.SWIM
	mate._net_has = true
	mate.dead = true
	mate._shape.disabled = true
	mate.rig.visible = false
	mate._net_pos = p
	mate._net_vel = Vector3.ZERO
	mate.global_position = p
	mate.cam_yaw.rotation.y = PI + 0.5  # the spirit looks at us from the front left
	mate.cam_pitch.rotation.x = -0.15
	await hold(d, p, Vector3.ZERO, 60)
	var g := mate.ghost.global_position
	var to := g - (d.global_position + Vector3.UP * 0.6)
	place(d, p, atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
	await hold(d, p, Vector3.ZERO, 20)
	await shot("25_spirit_fps", 1)
	var cam := Camera3D.new()
	cam.fov = 45.0
	dv.add_child(cam)
	cam.global_position = g + mate.ghost.global_basis * Vector3(2.2, 0.5, 0.4)
	cam.look_at(g)
	cam.current = true
	await hold(d, p, Vector3.ZERO, 10)
	await shot("26_spirit_close", 1)
	# Remains on the floor of the gorge.
	var fp := z.route_point(0.16)
	var space := d.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(fp, fp + Vector3.DOWN * 60.0)
	q.exclude = [d.get_rid()]
	var hit := space.intersect_ray(q)
	var floor_p: Vector3 = hit.position if not hit.is_empty() else fp
	dv._rpc_remains(2, floor_p + Vector3.UP * 0.5, 0.7)
	await frames(2)
	cam.global_position = floor_p + Vector3(1.6, 1.4, 1.2)
	cam.look_at(floor_p + Vector3(0, 0.1, 0))
	await hold(d, p, Vector3.ZERO, 10)
	await shot("27_remains", 1)
	cam.current = false
	# The recall pod in the safe room, calling.
	var sr: AirPocket = z.safe_room
	var pod: ReviveStation = z.revive_station
	var at := sr.to_global(Vector3(2.2, 4.8, 0.5))
	var tp := pod.global_position - (at + Vector3.UP * 0.6)
	place(d, at, atan2(-tp.x, -tp.z), atan2(tp.y, Vector2(tp.x, tp.z).length()))
	d.mode = Diver.Mode.LAND
	await hold(d, at, Vector3.ZERO, 30)
	await shot("28_recall_pod", 1)
	pod.play_charge()
	await hold(d, at, Vector3.ZERO, 3)
	await shot("29_recall_pod_calling", 1)
	# The map has no edge: hills all around, and the sonar map.
	var lay: ZoneLayout = z.layout
	var lag: Vector2 = lay.basin("lagoon").c
	cam.global_position = Vector3(lag.x, 70.0, lag.y + 60.0)
	cam.look_at(Vector3(lag.x, -10.0, lag.y - 160.0))
	cam.current = true
	await shot("30_aerial_hills", 6)
	cam.global_position = Vector3(lag.x + 30.0, 4.0, lag.y + 20.0)
	cam.look_at(Vector3(lag.x + 160.0, 10.0, lag.y + 90.0))
	await shot("31_edge_hills", 6)
	# A loot crate, shut and then opened.
	var crates := z.find_children("*", "LootCrate", true, false)
	var crate: LootCrate = null
	for c in crates:
		if crate == null or c.global_position.distance_to(lag3(lay)) < crate.global_position.distance_to(lag3(lay)):
			crate = c
	if crate:
		var cp := crate.global_position
		var side := crate.global_basis.z
		cam.global_position = cp + side * 1.5 + crate.global_basis.x * 0.6 + Vector3.UP * 1.9
		cam.look_at(cp + Vector3.UP * 0.25)
		await shot("33_crate", 8)
		crate.open(true)
		await shot("34_crate_open", 70)
	# The sinkhole tunnel mouths.
	var tp0: PackedVector3Array = z.caves.tubes[0].pts
	var mouth := tp0[0]
	cam.global_position = Vector3(lay.sink.c.x, mouth.y + 9.0, lay.sink.c.y) + (Vector3(lay.sink.c.x, 0, lay.sink.c.y) - Vector3(mouth.x, 0, mouth.z)).normalized() * 6.0
	cam.look_at(mouth + Vector3.DOWN * 2.0)
	await shot("35_tunnel_mouth", 6)
	cam.current = false
	# First person, breathing out: the HUD and the bubbles.
	var bp := z.route_point(0.3)
	place(d, bp, 0.4, 0.05)
	d.mode = Diver.Mode.SWIM
	await hold(d, bp, Vector3.ZERO, 30)
	# The software renderer's frames lag the audio clock that times the
	# breaths, so hold one exhale on purpose for the picture.
	d.set_process(false)
	for fb in d._fp_bubbles:
		fb.emitting = true
	await hold(d, bp, Vector3.ZERO, 50)
	await shot("36_hud_bubbles", 1)
	d.set_process(true)
	var dm: DiveMap = dv.hud._map
	for i in 60:
		d.global_position = z.route_point(i / 60.0)
		dm._timer = 0.0
		dm.track(0.0)
	place(d, z.route_point(0.45), 0.3, -0.2)
	dm.visible = true
	await shot("32_sonar_map", 6)
	get_tree().quit()


## The lobby bay, its activities, the Dive Planner and the run statistics.
func _run_lobby() -> void:
	await frames(10)
	# A made-up run of three divers: for the hall chart and the stats screen.
	var run := {"t": 1260.0, "zones": [[0.0, 1], [430.0, 2], [905.0, 3]], "divers": {}}
	var cols := [Color(0.2, 0.55, 1.0), Color(1.0, 0.45, 0.15), Color(0.3, 0.85, 0.4)]
	var names := ["Bence", "Réka", "Tomi"]
	for k in 3:
		var pts: Array = []
		var deaths: Array = []
		var maxd := 0.0
		var t := 0.0
		var end_t: float = [1260.0, 1100.0, 760.0][k]
		while t <= end_t:
			var base := 0.0
			if t < 430.0:
				base = 30.0 * t / 430.0
			elif t < 905.0:
				base = 32.0 + 50.0 * (t - 430.0) / 475.0
			else:
				base = 85.0 + 40.0 * (t - 905.0) / 355.0
			var dep := maxf(0.0, base + sin(t * 0.03 + k) * 6.0 + k * 3.0)
			pts.append(Vector2(t, dep))
			maxd = maxf(maxd, dep)
			t += 6.0
		if k > 0:
			deaths.append(Vector2(end_t, pts[-1].y))
		run.divers[str(k)] = {"name": names[k], "color": cols[k], "pts": pts, "max": maxd, "deaths": deaths,
				"swum": 1800.0 - k * 300.0, "last": null, "down": k > 0}
	GameState.run_log = run
	main._start_solo()
	await frames(5)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	var lb := dv.zone as Lobby
	dv.hud._help.visible = false
	await frames(60)
	await shot("L0_lobby_arrival", 1)
	var cam := Camera3D.new()
	cam.far = 900.0
	lb.add_child(cam)
	cam.current = true
	for vw in [["L1_lobby_hall", Vector3(19, 12, 37), Vector3(-10, 0, -6)],
			["L2_lobby_pool", Vector3(-2, 5, -22), Vector3(-10, 0, 20)],
			["L3_lobby_north_wall", Vector3(1, 4.5, -7), Vector3(-1, 4, -26)],
			["L4_lobby_tower", Vector3(-14, 4, 14), Vector3(3, 5, 27)],
			["L5_lobby_rings", Vector3(-2, -2, 0), Vector3(-16, -4, 14)],
			["L6_lobby_well", Vector3(-14, -6, 22), Vector3(-20, -18, 30)],
			["L7_lobby_aquarium", Vector3(-21, 3.5, -12), Vector3(-29, 3, -15)],
			["L8_lobby_gear", Vector3(11, 3.5, -1), Vector3(22, 2, 5)],
			["LC_lobby_lounge", Vector3(7, 4.5, 9), Vector3(15, 1.5, 17)],
			["LD_lobby_vault", Vector3(10, 3, -22), Vector3(-6, 18, 20)],
			["LE_lobby_whale", Vector3(11, 3.5, -14), Vector3(16, 2.5, -19)]]:
		cam.global_position = vw[1]
		cam.look_at(vw[2])
		await frames(40)
		await shot(vw[0], 1)
	cam.current = false
	d.camera.current = true
	# On the high board, looking down.
	var top := Vector3(Lobby.PIER_X - Lobby.PIER_W * 0.5 - 1.5 - 2.6, Lobby.TOWER_TOP + 1.0, Lobby.PIER_Z1 + 2.0)
	place(d, top, PI * 0.5, -0.6)
	await frames(60)
	await shot("L9_lobby_high_board", 1)
	dv.hud.open_planner()
	await shot("LB_lobby_planner_panel", 20)
	dv.hud._close_pause()
	dv.hud._death_cause = "death_drown"
	dv.hud._open_overlay("lost")
	await shot("LA_run_stats", 30)
	get_tree().quit()


## The lost divers' camps at the end of the side gullies, in Zones 1 and 4.
func _run_camps() -> void:
	await frames(10)
	for zi in [1, 4]:
		GameState.settings["start_zone"] = zi
		main._start_solo(false)
		GameState.settings["start_zone"] = 1
		await frames(5)
		var dv: Dive = main.dive
		var d: Diver = dv.local_diver
		var z: Zone = dv.zone
		_clear_murk(dv)
		dv.hud._help.visible = false
		var b: Dictionary = z.layout.basin("side_0")
		var c: Vector2 = b.c
		var fl := z.floor_height(c.x, c.y)
		var eye := Vector3(c.x - 7.0, fl + 4.0, c.y + 7.0)
		place(d, eye, atan2(-(c.x - eye.x), -(c.y - eye.z)), -0.3)
		d.mode = Diver.Mode.SWIM
		d.set_flashlight(zi > 1)
		await hold(d, eye, Vector3.ZERO, 90)
		await shot("C%d_side_camp" % zi, 1)
	get_tree().quit()


## Along the main route of each zone (detail review): four views per zone,
## looking ahead from just above the floor. Optional zone numbers after the
## mode pick the zones.
func _run_route(zones: Array) -> void:
	await frames(10)
	var list: Array = [1, 2, 3, 4, 5]
	if not zones.is_empty():
		list = zones.map(func(a): return int(a))
	for zi in list:
		GameState.settings["start_zone"] = zi
		main._start_solo(false)
		GameState.settings["start_zone"] = 1
		await frames(5)
		var dv: Dive = main.dive
		var d: Diver = dv.local_diver
		var z: Zone = dv.zone
		_clear_murk(dv)
		dv.hud._help.visible = false
		d.mode = Diver.Mode.SWIM
		d.set_flashlight(zi > 1)
		var k := 0
		for t in [0.12, 0.3, 0.62, 0.8]:
			var a: Vector3 = z.route_point(t)
			var b: Vector3 = z.route_point(t + 0.03)
			var eye := Vector3(a.x, z.floor_height(a.x, a.z) + 3.0, a.z)
			eye.y = minf(eye.y, z.roof_height(a.x, a.z) - 1.5)
			place(d, eye, atan2(-(b.x - a.x), -(b.z - a.z)), -0.12)
			await hold(d, eye, Vector3.ZERO, 60)
			await shot("R%d_%d" % [zi, k], 1)
			k += 1
	get_tree().quit()


## ZoneDetail's scenes and wall growth: two scenes per zone, seen from a
## few metres away with the torch on.
func _run_detail(zones: Array) -> void:
	await frames(10)
	var list: Array = [1, 2, 3, 4, 5]
	if not zones.is_empty():
		list = zones.map(func(a): return int(a))
	for zi in list:
		GameState.settings["start_zone"] = zi
		main._start_solo(false)
		GameState.settings["start_zone"] = 1
		await frames(5)
		var dv: Dive = main.dive
		var d: Diver = dv.local_diver
		var z: Zone = dv.zone
		_clear_murk(dv)
		dv.hud._help.visible = false
		d.mode = Diver.Mode.SWIM
		d.set_flashlight(zi > 1)
		for k in mini(3, z.detail_spots.size()):
			var c: Vector3 = z.detail_spots[k * 3 % z.detail_spots.size()]
			var eye := Vector3(c.x + 4.5, 0, c.z + 4.5)
			eye.y = minf(z.floor_height(eye.x, eye.z) + 3.0, z.roof_height(eye.x, eye.z) - 1.2)
			eye.y = maxf(eye.y, c.y + 1.5)
			place(d, eye, atan2(-(c.x - eye.x), -(c.z - eye.z)), -0.35)
			await hold(d, eye, Vector3.ZERO, 70)
			await shot("D%d_%d" % [zi, k], 1)
	get_tree().quit()


## The first-person stroke, frame by frame: hands, fingers and wake.
func _run_stroke() -> void:
	await frames(10)
	main._start_solo(false)
	await frames(5)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	var z: Zone = dv.zone
	_clear_murk(dv)
	dv.hud._help.visible = false
	var bp := z.route_point(0.1)
	bp.y = z.floor_height(bp.x, bp.z) + 4.0
	d.mode = Diver.Mode.SWIM
	place(d, bp, 0.3, -0.25)
	var fwd := -d.cam_yaw.global_transform.basis.z
	await hold(d, bp, fwd * 2.8, 90)
	for k in 10:
		await hold(d, bp, fwd * 2.8, 9)
		await shot("S%02d_stroke" % k, 1)
	# Torch on: the left hand holds the light steady.
	d.set_flashlight(true)
	await hold(d, bp, fwd * 2.8, 60)
	await shot("S10_torch", 1)
	d.set_flashlight(false)
	# Pointing at something (interaction poke) and holding an item.
	d.arms.poke()
	await hold(d, bp, Vector3.ZERO, 8)
	await shot("S11_point", 1)
	d.add_item("flare")
	d.select_slot(0, true)
	await hold(d, bp, Vector3.ZERO, 60)
	await shot("S12_hold", 1)
	# Third person: the stroke with turning wrists, as teammates see it.
	d.set_fps_view(false)
	for k in 3:
		await hold(d, bp, fwd * 2.8, 14)
		await shot("S%02d_third" % (13 + k), 1)
	get_tree().quit()


func _run_menu() -> void:
	await frames(20)
	await shot("M0_menu", 1)
	main.menu._buttons.options.pressed.emit()
	await frames(3)
	await shot("M1_options", 1)
	Loc.set_language("hu")
	await frames(3)
	await shot("M2_options_hu", 1)
	Loc.set_language("en")
	main._start_solo(false)
	await frames(30)
	var dv: Dive = main.dive
	dv.hud._open_overlay("pause")
	await frames(3)
	await shot("M3_pause", 1)
	dv.hud._open_overlay("options")
	await frames(3)
	await shot("M4_pause_options", 1)
	dv.hud._open_controls()
	await frames(3)
	await shot("M4b_controls", 1)
	dv.hud._keybind.closed.emit()
	await frames(2)
	dv.hud._close_pause()
	var d: Diver = dv.local_diver
	# A hit from the left: the left edge flushes red and the view jolts.
	d.take_damage(10.0, d.camera.global_transform.basis.x * 5.0, "msg_moray")
	await shot("M5_hit_left", 2)
	GameState.profile["tips"] = ""
	dv.hud._show_tip("tip_crate")
	await shot("M6_tip", 30)
	place(d, d.global_position, PI * 0.9, -0.05)
	await frames(3)
	d._ping()
	await frames(1)
	await shot("M7_ping", 2)
	place(d, d.global_position, PI * 0.4, -0.05)
	await shot("M8_ping_edge", 2)
	get_tree().quit()


## Zone 4's lurefish up close, in the dark and in torchlight.
## A made-up run of three divers through four zones, for the end chart.
func _fake_run() -> Dictionary:
	var run := {"t": 1500.0, "zones": [[0.0, 1, "reef"], [380.0, 2, "kelp"], [800.0, 3, "ice"], [1250.0, 4, "rift"]], "divers": {}}
	var who := [["Kriwdi", Net.COLORS[0], 0.0], ["Bubbles", Net.COLORS[1], 7.0], ["Marlin", Net.COLORS[2], -5.0]]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for w in who:
		var pts: Array = []
		var deaths: Array = []
		var revives: Array = []
		var down := false
		var t := 0.0
		var dep := 0.0
		while t <= 1500.0:
			var base: float = 0.0
			if t < 380.0:
				base = t / 380.0 * 55.0
			elif t < 800.0:
				base = 66.0 + (t - 380.0) / 420.0 * 58.0
			elif t < 1250.0:
				base = 130.0 + (t - 800.0) / 450.0 * 60.0
			else:
				base = 200.0 + (t - 1250.0) / 250.0 * 45.0
			dep = maxf(0.0, base + float(w[2]) + sin(t * 0.03 + float(w[2])) * 6.0 + rng.randf_range(-1.5, 1.5))
			var dead_now: bool = (w[0] == "Bubbles" and t > 900.0 and t < 1010.0) or (w[0] == "Bubbles" and t > 1380.0) \
					or (w[0] == "Marlin" and t > 520.0 and t < 600.0)
			if dead_now and not down:
				deaths.append(Vector2(t, dep))
			if not dead_now:
				if down:
					revives.append(Vector2(t, dep))
				pts.append(Vector2(t, dep))
			down = dead_now
			t += 5.0
		var mx := 0.0
		for p in pts:
			mx = maxf(mx, p.y)
		run.divers[w[0]] = {"name": w[0], "color": w[1], "pts": pts, "max": mx, "deaths": deaths,
				"revives": revives, "swum": 2400.0, "last": null, "down": down}
	return run


func _run_graph() -> void:
	await frames(10)
	main._start_solo(false)
	await frames(40)
	var dv: Dive = main.dive
	dv.hud._help.visible = false
	get_tree().paused = true  # no more live samples into the made-up log
	GameState.run_log = _fake_run()
	dv.hud._death_cause = "death_generic"
	dv.hud.show_team_lost()
	await shot("G0_start", 10)
	await shot("G1_drawn", 60)
	get_tree().quit()


func _run_tow() -> void:
	await frames(10)
	main._start_solo(false)
	await frames(40)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	var z := dv.zone
	dv.hud._help.visible = false
	var mate := Diver.new()
	mate.name = "D2"
	mate.peer_id = 2
	mate.display_name = "Bubbles"
	mate.suit_color = Net.COLORS[1]
	mate.zone = z
	mate.set_multiplayer_authority(2)
	dv.divers_root.add_child(mate)
	var p := z.route_point(0.12) + Vector3(0, 3.0, 0)
	d.mode = Diver.Mode.SWIM
	mate.mode = Diver.Mode.SWIM
	# Looking back over the shoulder at the teammate on the line.
	place(d, p, 0.0, -0.25)
	mate._net_pos = p + Vector3(0.6, -0.4, 3.0)
	mate._net_vel = Vector3(0, 0, -2.0)
	mate._net_body_yaw = 0.0
	mate.global_position = mate._net_pos
	d.towing = mate
	d.cam_yaw.rotation.y = PI
	await hold(d, p, Vector3(0, 0, -2.0), 30)
	await shot("T0_towing_fp", 1)
	d.set_fps_view(false)
	d.cam_yaw.rotation.y = PI * 0.5
	await hold(d, p, Vector3(0, 0, -2.0), 20)
	await shot("T1_towing_third", 1)
	get_tree().quit()


## v0.28: the controls card, the planner console and its panel, the loading
## screen, an air station, the new kit and the hand sonar's contacts.
func _run_v28() -> void:
	await frames(10)
	main._start_solo()
	await frames(60)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	var lb := dv.zone as Lobby
	dv.hud._help.visible = true
	dv.hud._help_timer = 0.0
	await shot("V0_help_card", 30)
	dv.hud._help.visible = false
	var cam := Camera3D.new()
	lb.add_child(cam)
	cam.current = true
	var pc: Node3D = lb.planner
	cam.global_position = pc.to_global(Vector3(2.0, 2.0, 1.2))
	cam.look_at(pc.to_global(Vector3(0, 1.0, 0)))
	await frames(40)
	await shot("V1_planner_console", 1)
	cam.global_position = pc.to_global(Vector3(1.1, 1.7, 0.0))
	cam.look_at(pc.to_global(Vector3(0, 1.0, 0)))
	await frames(20)
	await shot("V2_planner_screen", 1)
	cam.current = false
	d.camera.current = true
	dv.hud.open_planner()
	await shot("V3_planner_panel", 20)
	dv.hud._close_pause()
	main.host_start_dive()
	while main.dive == null or main.dive.lobby or main.dive.zone == null or main.dive.zone.build_progress < 0.4:
		await frames(1)
	await shot("V4_loading", 1)
	while main.dive == null or not main.dive.ready_done:
		await frames(5)
	await frames(10)
	await shot("V5_loading_ready", 1)
	await frames(90)
	dv = main.dive
	d = dv.local_diver
	var z := dv.zone
	dv.hud._help.visible = false
	_clear_murk(dv)
	if z.air_stations.size() > 0:
		var st: Node3D = z.air_stations[0]
		d.mode = Diver.Mode.SWIM
		var at := st.global_position + Vector3(3.0, 1.6, 3.0)
		place(d, at, 0.0, 0.0)
		d.cam_yaw.look_at(st.global_position + Vector3(0, 1.0, 0))
		d.cam_yaw.rotation.x = 0.0
		d.cam_yaw.rotation.z = 0.0
		d.set_flashlight(true)
		await hold(d, at, Vector3.ZERO, 60)
		await shot("V6_air_station", 1)
	for k in ["chemlight", "stim", "seeker"]:
		d.add_item(k)
	d.select_slot(2, true)
	d.seek()
	await hold(d, d.global_position, Vector3.ZERO, 40)
	await shot("V7_new_kit_and_sonar", 1)
	get_tree().quit()


## Teammate features: a teammate low on air (red ring), one behind (edge
## arrow), a callout in the feed, the callout wheel, a teammate waving.
func _run_team() -> void:
	await frames(10)
	main._start_solo(false)
	await frames(40)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	var z := dv.zone
	dv.hud._help.visible = false
	var mates: Array[Diver] = []
	for i in 2:
		var mate := Diver.new()
		mate.name = "D%d" % (i + 2)
		mate.peer_id = i + 2
		mate.display_name = ["Bubbles", "Reef"][i]
		mate.suit_color = Net.COLORS[i + 1]
		mate.zone = z
		mate.set_multiplayer_authority(i + 2)
		dv.divers_root.add_child(mate)
		mate.mode = Diver.Mode.SWIM
		mate.underwater = true
		mates.append(mate)
	var p := z.route_point(0.12) + Vector3(0, 3.0, 0)
	d.mode = Diver.Mode.SWIM
	place(d, p, 0.0, -0.1)
	var fwd := -d.cam_yaw.global_transform.basis.z
	var right := d.cam_yaw.global_transform.basis.x
	mates[0]._net_pos = p + fwd * 7.0 + right * 1.5
	mates[0].oxygen = 14.0
	mates[1]._net_pos = p - fwd * 20.0 + right * 6.0
	mates[1].oxygen = 70.0
	mates[1].health = 80.0
	for m in mates:
		m._net_vel = Vector3.ZERO
		m.global_position = m._net_pos
	dv._rpc_callout(2, "air", mates[0].global_position)
	await hold(d, p, Vector3.ZERO, 30)
	await shot("M0_team_trouble", 1)
	var w: CalloutWheel = dv.hud._wheel
	w.open = true
	w.visible = true
	w._open_t = 1.0
	w._aim = Vector2(0, -1).rotated(TAU / 8.0 * 4.0) * 120.0
	await hold(d, p, Vector3.ZERO, 6)
	await shot("M1_callout_wheel", 1)
	w._close(false)
	d.set_fps_view(false)
	d.cam_yaw.rotation.y += 0.2
	dv._rpc_callout(3, "follow", mates[1].global_position)
	mates[1]._net_pos = p + fwd * 4.0 - right * 1.0
	mates[1].global_position = mates[1]._net_pos
	await hold(d, p, Vector3.ZERO, 8)
	await shot("M2_teammate_waves", 1)
	get_tree().quit()


## v0.29: the cleaner HUD (dive computer rings and icon gauges, the icon
## strip with the team) and the graphics options.
## v0.31: the new reef shark from three sides, and a throw (winding up,
## the item in flight, where it landed).
func _look(d: Diver, eye: Vector3, at: Vector3) -> void:
	var dir := at - eye
	place(d, eye, atan2(-dir.x, -dir.z), atan2(dir.y, Vector2(dir.x, dir.z).length()))


func _run_v34() -> void:
	await frames(10)
	main._start_solo(false)
	await frames(40)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	var z := dv.zone
	dv.hud._help.visible = false
	var boat := z.boat_node
	d.mode = Diver.Mode.LAND
	# The spawn: standing on the dive deck, looking forward.
	var eye := boat.to_global(Vector3(0.6, 2.4, 4.3))
	_look(d, eye, boat.to_global(Vector3(-0.3, 1.4, -1.0)))
	await hold(d, eye, Vector3.ZERO, 40)
	await shot("S0_deck_spawn", 1)
	eye = boat.to_global(Vector3(-0.9, 2.3, -3.6))
	_look(d, eye, boat.to_global(Vector3(0.2, 1.0, 3.5)))
	await hold(d, eye, Vector3.ZERO, 20)
	await shot("S1_deck_aft", 1)
	# The boat from the water.
	d.mode = Diver.Mode.SWIM
	eye = boat.to_global(Vector3(7.5, 1.6, 7.0))
	_look(d, eye, boat.to_global(Vector3(0, 1.2, 0)))
	await hold(d, eye, Vector3.ZERO, 30)
	await shot("S2_boat_outside", 1)
	# The shore up close: a dry rise near the boat.
	var bp := boat.global_position
	var best := Vector3.INF
	for i in 4000:
		var a := i * 2.399
		var rr := 20.0 + i * 0.05
		var x := bp.x + cos(a) * rr
		var zz := bp.z + sin(a) * rr
		var h := z.ground_height(x, zz)
		if h > 2.5 and h < 7.0:
			best = Vector3(x, h, zz)
			break
	if best != Vector3.INF:
		d.mode = Diver.Mode.LAND
		var e2 := best + Vector3(0, 1.7, 0)
		var away := Vector3(best.x - bp.x, 0, best.z - bp.z).normalized()
		_look(d, e2, e2 + away * 10.0 + Vector3(0, -1.6, 0))
		await hold(d, e2, Vector3.ZERO, 30)
		await shot("S3_shore_close", 1)
		_look(d, e2, Vector3(bp.x, 0.5, bp.z))
		await hold(d, e2, Vector3.ZERO, 20)
		await shot("S4_shore_to_bay", 1)
	# Kit laid out in the air in front of the camera (lit by the sun).
	d.mode = Diver.Mode.LAND
	eye = boat.to_global(Vector3(0.0, 2.2, 3.0))
	_look(d, eye, boat.to_global(Vector3(0.0, 2.0, 1.6)))
	var kinds := ["oxygen", "medkit", "flare", "scooter", "warmth", "torch", "cell", "lootbag"]
	var shelf := Node3D.new()
	z.add_child(shelf)
	for k in kinds.size():
		if not Pickup.DEFS.has(kinds[k]):
			continue
		var v := Pickup.build_visual(kinds[k])
		shelf.add_child(v)
		v.global_position = boat.to_global(Vector3(-0.75 + (k % 4) * 0.5, 2.35 - (k / 4) * 0.42, 1.8))
		v.scale = Vector3.ONE * 0.55
		v.rotation = Vector3(0.3, 0.6 + k, 0)
	await hold(d, eye, Vector3.ZERO, 20)
	await shot("S5_kit", 1)
	shelf.queue_free()
	# Plain painted props with the scanned grime: the safe room.
	var bags := z.get_children().filter(func(n: Node) -> bool: return n is Pickup and (n as Pickup).kind == "lootbag")
	if bags.size() > 1:
		var sp: Vector3 = (bags[1] as Node3D).global_position
		var e3 := sp + Vector3(2.6, 1.3, 2.2)
		_look(d, e3, sp + Vector3(-1.0, 0.3, -1.0))
		await hold(d, e3, Vector3.ZERO, 40)
		await shot("S6_safe_room", 1)
	# Every vitals display, with the diver a bit worn and loaded.
	var p := z.route_point(0.08) + Vector3(0, 2.5, 0)
	var ahead := z.route_point(0.11)
	d.mode = Diver.Mode.SWIM
	_look(d, p, ahead + Vector3(0, 1.5, 0))
	for k in 4:
		d.add_item("oxygen")
	for style: String in Options.HUD_STYLES:
		GameState.settings["hud_style"] = style
		d.oxygen = 58.0
		d.health = 41.0
		d.stamina = 63.0
		d.warmth = 60.0
		await hold(d, p, Vector3(0, -0.6, 0), 30)
		d.oxygen = 58.0
		d.health = 41.0
		d.stamina = 63.0
		await shot("H_" + style, 1)
	GameState.settings["hud_style"] = "dial"
	get_tree().quit()


func _run_v33() -> void:
	await frames(10)
	main._start_solo(false)
	await frames(40)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	var z := dv.zone
	dv.hud._help.visible = false
	_clear_murk(dv)
	var bags := z.get_children().filter(func(n: Node) -> bool: return n is Pickup and (n as Pickup).kind == "lootbag")
	# The bag on the boat, beside the start pack.
	var boat_bag: Pickup = bags[0]
	var bp := boat_bag.global_position
	var eye := bp + Vector3(1.6, 0.9, 1.2)
	d.mode = Diver.Mode.LAND
	place(d, eye, atan2(-(bp.x - eye.x), -(bp.z - eye.z)), -0.45)
	await hold(d, eye, Vector3.ZERO, 30)
	await shot("B0_boat_bag", 1)
	# Holding a bag with loot in it (the slot shows how full it is).
	var p := z.route_point(0.08) + Vector3(0, 2.5, 0)
	var ahead := z.route_point(0.11)
	var yaw := atan2(-(ahead.x - p.x), -(ahead.z - p.z))
	d.mode = Diver.Mode.SWIM
	place(d, p, yaw, -0.25)
	d.receive_item("lootbag", ["coin", "coin", "pearl", "relic", "coin"])
	for k in 3:
		d.add_item("oxygen")
	d.select_slot(0, true)
	await hold(d, p, Vector3.ZERO, 40)
	await shot("B1_bag_in_hand", 1)
	# Let go: a tank sinks, a flare hovers.
	d.inventory[1] = {"kind": "flare", "n": 1}
	d.select_slot(1, true)
	await hold(d, p, Vector3.ZERO, 20)
	d._drop("flare", [])
	d.inventory[1] = {"kind": "oxygen", "n": 3}
	d.select_slot(1, true)
	await hold(d, p, Vector3.ZERO, 6)
	d.drop_slot(1)
	await hold(d, p, Vector3.ZERO, 12)
	place(d, p, yaw, -0.6)
	await hold(d, p, Vector3.ZERO, 60)
	await shot("B2_flare_hovers_tank_sinks", 1)
	# The bag in the safe room.
	if bags.size() > 1:
		var sb: Pickup = bags[1]
		var sp := sb.global_position
		var e2 := sp + Vector3(2.2, 1.2, 1.8)
		d.mode = Diver.Mode.LAND
		place(d, e2, atan2(-(sp.x - e2.x), -(sp.z - e2.z)), -0.35)
		await hold(d, e2, Vector3.ZERO, 40)
		await shot("B3_safe_room_bag", 1)
	get_tree().quit()


func _run_v32() -> void:
	await frames(10)
	main._start_solo(false)
	await frames(40)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	var z := dv.zone
	dv.hud._help.visible = false
	_clear_murk(dv)
	# A strong box bursting open in front of the diver, reached for by hand.
	var p := z.route_point(0.08)
	p.y = z.floor_height(p.x, p.z)
	var ahead := z.route_point(0.11)
	var fwd := Vector3(ahead.x - p.x, 0, ahead.z - p.z).normalized()
	var cpos := p + fwd * 1.5
	cpos.y = z.floor_height(cpos.x, cpos.z)
	var crate := z.add_crate(cpos, LootCrate.STRONG, ["oxygen", "medkit", "flare"])
	crate.look_at(cpos - fwd, Vector3.UP)
	var eye := p + Vector3(0, 1.2, 0)
	var yaw := atan2(-fwd.x, -fwd.z)
	d.mode = Diver.Mode.SWIM
	place(d, eye, yaw, -0.55)
	await hold(d, eye, Vector3.ZERO, 40)
	d.arms.reach(crate.global_position + Vector3.UP * 0.45)
	crate.interact(d)
	await hold(d, eye, Vector3.ZERO, 9)
	await shot("C0_reach", 1)
	var tm: Array = LootCrate.TIMING[LootCrate.STRONG]
	await hold(d, eye, Vector3.ZERO, int((float(tm[0]) + float(tm[1])) * 60.0) - 9 + 8)
	await shot("C1_lid_kick", 1)
	await hold(d, eye, Vector3.ZERO, int(float(tm[2]) * 0.55 * 60.0) + 20)
	await shot("C2_items_burst", 1)
	await hold(d, eye, Vector3.ZERO, 70)
	await shot("C3_settled", 1)
	# A teammate swimming through kelp: the fronds bend away from them.
	var mate := Diver.new()
	mate.name = "D2"
	mate.peer_id = 2
	mate.display_name = "Reef"
	mate.suit_color = Net.COLORS[1]
	mate.zone = z
	mate.set_multiplayer_authority(2)
	dv.divers_root.add_child(mate)
	mate.mode = Diver.Mode.SWIM
	mate.underwater = true
	var kp := z.route_point(0.2)
	kp.y = z.floor_height(kp.x, kp.z)
	var kelp_mat := SeaLife.creature_mat(2, {"amp": 0.05, "speed": 0.7, "height": 6.0, "sheen": 0.2})
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 40:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 3.2
		var q := kp + Vector3(cos(a) * r, 0, sin(a) * r)
		q.y = z.floor_height(q.x, q.z) - 0.1
		var k := MeshInstance3D.new()
		k.mesh = SeaLife.kelp_mesh(i % 4, 6.0)
		k.material_override = kelp_mat
		z.add_child(k)
		k.global_position = q
		k.rotation.y = rng.randf() * TAU
	mate.global_position = kp + Vector3(0, 1.6, 0)
	d.visible = false
	d.process_mode = Node.PROCESS_MODE_DISABLED
	var cam := Camera3D.new()
	z.add_child(cam)
	cam.current = true
	cam.global_position = kp + Vector3(6.5, 2.6, 2.0)
	cam.look_at(kp + Vector3(0, 1.8, 0))
	for i in 60:
		mate.global_position = kp + Vector3(0, 1.6, 0)
		mate.velocity = Vector3.ZERO
		await get_tree().process_frame
	await shot("K0_kelp_gives_way", 1)
	mate.global_position = kp + Vector3(0, 30, 0)
	for i in 70:
		mate.global_position = kp + Vector3(0, 30, 0)
		await get_tree().process_frame
	await shot("K1_kelp_at_rest", 1)
	get_tree().quit()


func _run_v31() -> void:
	await frames(10)
	main._start_solo(false)
	await frames(40)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	var z := dv.zone
	dv.hud._help.visible = false
	_clear_murk(dv)
	var p := z.route_point(0.08) + Vector3(0, 2.5, 0)
	var ahead := z.route_point(0.11)
	var yaw := atan2(-(ahead.x - p.x), -(ahead.z - p.z))
	d.mode = Diver.Mode.SWIM
	place(d, p, yaw, -0.15)
	await hold(d, p, Vector3.ZERO, 30)
	for k in 3:
		d.add_item("oxygen")
	d.select_slot(0, true)
	await hold(d, p, Vector3.ZERO, 20)
	d._begin_throw()
	await hold(d, p, Vector3.ZERO, 50)
	d._charge_t = 1.4
	await hold(d, p, Vector3.ZERO, 6)
	await shot("T0_wind_up", 1)
	d._release_throw()
	await hold(d, p, Vector3.ZERO, 5)
	await shot("T1_throw", 1)
	await hold(d, p, Vector3.ZERO, 14)
	await shot("T2_flight", 1)
	await hold(d, p, Vector3.ZERO, 90)
	await shot("T3_landed", 1)
	# The shark.
	var base := p + Vector3(0, 1.0, 0)
	var sh := ReefShark.new()
	sh.zone = z
	z.add_child(sh)
	await frames(4)
	sh.set_process(false)
	sh.global_position = base
	sh.rotation = Vector3(0, 0.4, 0)
	d.visible = false
	d.process_mode = Node.PROCESS_MODE_DISABLED
	var cam := Camera3D.new()
	cam.near = 0.02
	z.add_child(cam)
	cam.current = true
	for v: Array in [["S0_shark_side", Vector3(3.4, 0.4, 1.2)], ["S1_shark_front", Vector3(-1.2, 0.5, -3.0)], ["S2_shark_below", Vector3(1.0, -2.0, 1.6)], ["S3_shark_above", Vector3(1.4, 1.6, 0.8)]]:
		cam.global_position = base + (v[1] as Vector3)
		cam.look_at(base)
		await shot(v[0], 6)
	get_tree().quit()


func _run_v29() -> void:
	await frames(10)
	main._start_solo(false)
	await frames(40)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	var z := dv.zone
	dv.hud._help.visible = false
	_clear_murk(dv)
	var mates: Array[Diver] = []
	for i in 2:
		var mate := Diver.new()
		mate.name = "D%d" % (i + 2)
		mate.peer_id = i + 2
		mate.display_name = ["Bubbles", "Reef"][i]
		mate.suit_color = Net.COLORS[i + 1]
		mate.zone = z
		mate.set_multiplayer_authority(i + 2)
		dv.divers_root.add_child(mate)
		mate.mode = Diver.Mode.SWIM
		mate.underwater = true
		mates.append(mate)
	var p := z.route_point(0.3) + Vector3(0, 2.0, 0)
	d.mode = Diver.Mode.SWIM
	place(d, p, 0.0, -0.05)
	mates[0].oxygen = 14.0
	mates[1].health = 62.0
	for m in mates:
		m._net_pos = p + Vector3(randf_range(-30, 30), 0, randf_range(-30, 30))
		m._net_vel = Vector3.ZERO
		m.global_position = m._net_pos
	d.oxygen = 72.0
	d.health = 85.0
	d.stamina = 55.0
	dv.cells_in = 1
	d.money = 140
	await hold(d, p, Vector3.ZERO, 40)
	await shot("W0_hud_calm", 1)
	d.warmth = 48.0
	d.strain = 35.0
	d.set_flashlight(true)
	d.battery = 64.0
	d.oxygen = 21.0
	await hold(d, p, Vector3.ZERO, 40)
	await shot("W1_hud_trouble", 1)
	dv.hud._open_overlay("options")
	await frames(20)
	await shot("W2_graphics_options", 1)
	get_tree().quit()


func _run_notes() -> void:
	await frames(10)
	for zi in [1, 4]:
		GameState.settings["start_zone"] = zi
		main._start_solo(false)
		GameState.settings["start_zone"] = 1
		await frames(5)
		var dv: Dive = main.dive
		var d: Diver = dv.local_diver
		dv.hud._help.visible = false
		d.mode = Diver.Mode.SWIM
		d.set_flashlight(zi == 4)
		await frames(40)  # the spawn on the boat and the slates' settling
		d.mode = Diver.Mode.SWIM
		var sn: StoryNote = get_tree().get_nodes_in_group("story_note")[0]
		var f := sn.global_position
		print("slate at ", f, " floor ", dv.zone.floor_height(f.x, f.z))
		var eye := f + Vector3(1.0, 1.3, 1.0)
		place(d, eye, atan2(-(f.x - eye.x), -(f.z - eye.z)), -0.75)
		await hold(d, eye, Vector3.ZERO, 10)
		await shot("N%d_slate" % zi, 1)
		sn.interact(d)
		await shot("N%d_read" % zi, 2)
		dv.hud._close_pause()
	get_tree().quit()


func _run_lure() -> void:
	await frames(10)
	GameState.settings["start_zone"] = 4
	main._start_solo(false)
	GameState.settings["start_zone"] = 1
	await frames(5)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	dv.hud._help.visible = false
	d.mode = Diver.Mode.SWIM
	var fish: Array = dv.zone.find_children("*", "Wanderer", true, false).filter(func(w): return w.kind == "lure")
	print("lurefish: ", fish.size())
	for k in mini(2, fish.size()):
		var w: Wanderer = fish[k]
		for torch in [false, true]:
			d.set_flashlight(torch)
			var f := w.global_position
			var eye := f + Vector3(2.2, 0.5, 2.2)
			place(d, eye, atan2(-(f.x - eye.x), -(f.z - eye.z)), -0.2)
			await hold(d, eye, Vector3.ZERO, 3)
			await shot("F%d_%s" % [k, "torch" if torch else "dark"], 1)
	# Glowing plankton stirred up by a diver swimming through the dark.
	d.set_flashlight(false)
	var w0: Wanderer = fish[0]
	var bp := w0.global_position + Vector3(0, 1.0, 0)
	place(d, bp, 0.0, -0.1)
	var fwd := -d.cam_yaw.global_transform.basis.z
	await hold(d, bp, fwd * 3.0, 20)
	await shot("F9_plankton_fp", 1)
	d.set_fps_view(false)
	await hold(d, bp, fwd * 3.0, 20)
	await shot("F9_plankton_third", 1)
	get_tree().quit()


## The dive scooter: on the lobby deck, held, ridden in first and third person.
func _run_logbook() -> void:
	await frames(10)
	var saved = GameState.profile.get("logbook", "")
	GameState.profile["logbook"] = "reef_fish,sardine,crab,urchin,jelly,moray,turtle"
	main._start_solo(true)
	await frames(10)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	var lb := dv.zone as Lobby
	dv.hud._help.visible = false
	lb._refresh_records()
	var eye := Vector3(Lobby.X_MAX - 7.5, Lobby.DECK_Y + 1.7, 5.1)
	place(d, eye, -PI * 0.5, 0.22)
	await frames(200)  # let the title card fade
	await hold(d, eye, Vector3.ZERO, 20)
	await shot("L0_board", 1)
	dv.hud.show_message(Loc.t("msg_logbook", [Loc.t("log_manta")]))
	await shot("L1_message", 1)
	GameState.profile["logbook"] = saved


func _run_scooter() -> void:
	await frames(10)
	main._start_solo(true)
	await frames(10)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	var lb := dv.zone as Lobby
	dv.hud._help.visible = false
	var sc: Pickup = null
	for c in lb.get_children():
		if c is Pickup and (c as Pickup).kind == "scooter":
			sc = c
	var eye := sc.global_position + Vector3(-2.0, 1.2, -1.6)
	place(d, eye, atan2(-(sc.global_position.x - eye.x), -(sc.global_position.z - eye.z)), -0.35)
	await shot("K0_deck", 10)
	dv.request_pickup(str(sc.name))
	await frames(10)
	for si in Diver.SLOTS:
		if d.inventory[si].kind == "scooter":
			d.select_slot(si, true)
	var bp := (lb.rings[2] as Node3D).global_position
	place(d, bp, 0.0, -0.1)
	await hold(d, bp, Vector3.ZERO, 30)
	await shot("K1_held", 1)
	d.scoot_override = true
	for k in 30:
		d.global_position = bp
		await get_tree().physics_frame
	await shot("K2_riding_fp", 1)
	d.set_fps_view(false)
	for k in 20:
		d.global_position = bp
		await get_tree().physics_frame
	await shot("K3_riding_third", 1)
	var side_cam := Camera3D.new()
	dv.add_child(side_cam)
	var fw := -d.rig.global_transform.basis.z
	fw.y = 0.0
	fw = fw.normalized()
	side_cam.global_position = d.global_position + fw.cross(Vector3.UP) * 3.2 + fw * 0.6 + Vector3(0, 0.5, 0)
	side_cam.look_at(d.global_position, Vector3.UP)
	side_cam.current = true
	for k in 10:
		d.global_position = bp
		await get_tree().physics_frame
	await shot("K4_riding_side", 1)
	get_tree().quit()


## One of the alternative worlds (Biome): "world kelp|ice|rift|caldera".
## The arrival title, first-person views along the route and a close look at
## each of its set pieces and hazards.
func _run_world(w: String) -> void:
	await frames(10)
	var stage := Biome.stage_of(w)
	GameState.settings["start_zone"] = stage
	var picks := {str(stage): w}
	if stage == 5:
		picks["4"] = Biome.lead_in(w)
	GameState.settings["route_picks"] = picks
	main._start_solo(false)
	GameState.settings["start_zone"] = 1
	GameState.settings["route_picks"] = {}
	await frames(5)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	var z: Zone = dv.zone
	_clear_murk(dv)
	dv.hud._help.visible = false
	var sp := d.global_position
	place(d, sp, z.spawn_yaw, -0.1)
	d.mode = Diver.Mode.SWIM
	d.set_flashlight(true)
	await hold(d, sp, Vector3.ZERO, 70)
	await shot("W0_%s_title" % w, 1)
	await hold(d, sp, Vector3.ZERO, 260)
	await shot("W1_%s_arrival" % w, 1)
	for k in 3:
		var t: float = [0.12, 0.3, 0.45][k]
		var p := z.route_point(t)
		var ahead := z.route_point(t + 0.03)
		place(d, p, atan2(-(ahead.x - p.x), -(ahead.z - p.z)), -0.08)
		await hold(d, p, Vector3.ZERO, 50)
		await shot("W2_%s_route_%d" % [w, k], 1)
	var cam := Camera3D.new()
	cam.far = 500.0
	z.add_child(cam)
	cam.current = true
	var entries: Dictionary = {
		"kelp": [["habitat", 16.0, 6.0], ["stinger", 4.0, 2.0], ["gas_pod", 3.0, 1.2]],
		"ice": [["drill_camp", 14.0, 5.0], ["brinicle", 9.0, 6.0], ["icicle", 6.0, -3.0], ["warm_seep", 5.0, 2.5]],
		"lumen": [["whale_fall", 20.0, 8.0], ["lantern_grove", 22.0, 6.0], ["flash_anemone", 3.5, 1.2], ["glowfall", 12.0, 3.0]],
		"rift": [["ember_cone", 26.0, 10.0], ["lander", 9.0, 3.0], ["lava_crack", 6.0, 3.0], ["geyser", 7.0, 3.0]],
		"caldera": [["ember_cone", 26.0, 10.0], ["fixed_line", 12.0, 5.0], ["lava_crack", 6.0, 3.0], ["rockfall", 8.0, -2.0]],
		"lake": [["brine_lake", 28.0, 9.0], ["whale_fall", 18.0, 7.0], ["wisp", 5.0, 1.0], ["stone_circle", 14.0, 5.0], ["sink_mud", 7.0, 3.0]],
		"temple": [["temple_gate", 14.0, 3.0], ["pendulum", 9.0, -4.0], ["crusher", 8.0, 3.5], ["dart_wall", 6.0, 2.5], ["spinner", 11.0, 3.0], ["scald_grate", 5.0, 3.0], ["trap_lever", 2.6, 0.4]],
	}
	for e: Array in entries.get(w, []):
		var target: Node3D = null
		for n in get_tree().get_nodes_in_group("creature"):
			if n.get_meta("log", "") == e[0] and n is Node3D:
				target = n
				break
		if target == null:
			print("no ", e[0])
			continue
		var c := target.global_position
		if target is MeshInstance3D and (target as MeshInstance3D).mesh:
			c = target.global_transform * (target as MeshInstance3D).mesh.get_aabb().get_center()
		var dist: float = e[1]
		var best := c + Vector3(dist, e[2], 0)
		for k in 8:
			var a := TAU * k / 8.0
			var q := c + Vector3(cos(a) * dist, e[2], sin(a) * dist)
			if q.y > z.floor_height(q.x, q.z) + 1.5 and q.y < z.roof_height(q.x, q.z) - 1.0:
				best = q
				break
		cam.global_position = best
		cam.look_at(c + Vector3(0, 0.5, 0), Vector3.UP)
		d.global_position = best + Vector3(0, -1.5, 0)
		# Fire the timed hazards so the shot shows them working.
		if target is Geyser:
			(target as Geyser).phase = (target as Geyser).period - fposmod(WorldBuilder.clock(get_tree()), (target as Geyser).period) - 1.2
		if target is EmberCone:
			var ec := target as EmberCone
			ec.phase = ec.period - fposmod(WorldBuilder.clock(get_tree()), ec.period) - EmberCone.FLIGHT * 0.5 - 0.6
		var now := WorldBuilder.clock(get_tree())
		if target is CrusherBlock:
			var cbk := target as CrusherBlock
			cbk.offset = cbk.period * 0.64 - 0.67 - fposmod(now, cbk.period)
		if target is DartWall:
			var dwl := target as DartWall
			dwl.offset = dwl.period * 0.5 - 0.45 - 0.67 - fposmod(now, dwl.period)
		if target is FlashAnemone:
			(target as FlashAnemone)._cool = 99.0
			(target as FlashAnemone)._charge = 0.85
		await frames(38)
		if target is FlashAnemone:
			(target as FlashAnemone)._charge = 0.9
		await frames(2)
		await shot("W3_%s_%s" % [w, e[0]], 1)
	get_tree().quit()


## v0.36 review: the items in daylight on the boat, or close-ups of the
## textured structures of a classic zone (stage 2-5), lit by a work lamp.
func _run_v36(what: String) -> void:
	await frames(10)
	if what != "items":
		var stage := int(what)
		GameState.settings["start_zone"] = stage
		GameState.settings["route_picks"] = {str(stage): Biome.CLASSIC.get(stage, "city")}
	main._start_solo(false)
	GameState.settings["start_zone"] = 1
	GameState.settings["route_picks"] = {}
	await frames(40)
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	var z := dv.zone
	_clear_murk(dv)
	dv.hud._help.visible = false
	var cam := Camera3D.new()
	cam.far = 400.0
	cam.fov = 50.0
	z.add_child(cam)
	cam.current = true
	if what == "items":
		var boat := z.boat_node
		d.global_position = boat.to_global(Vector3(0, 2, -3))
		# A clean backdrop: in the air off the side of the boat, looking out
		# to sea, the items floating in two rows in front of the lens.
		cam.global_position = boat.to_global(Vector3(9.0, 3.0, 0.0))
		cam.look_at(boat.to_global(Vector3(30.0, 2.0, 0.0)), Vector3.UP)
		var cb := cam.global_transform.basis
		var kinds := Pickup.DEFS.keys()
		var shelf := Node3D.new()
		z.add_child(shelf)
		for k in kinds.size():
			var v := Pickup.build_visual(kinds[k])
			shelf.add_child(v)
			var row := k / 7
			v.global_position = cam.global_position + cb * Vector3(-1.05 + (k % 7) * 0.35, 0.2 - row * 0.42, -2.3)
			v.scale = Vector3.ONE * 0.6
			v.rotation = Vector3(0.35, 0.5 + k * 0.7, 0.1)
		await frames(30)
		await shot("I0_all_items", 1)
		var home := cam.global_transform
		for k in ["coin", "lootbag", "scooter", "seeker", "oxygen", "cell"]:
			var v: Node3D = shelf.get_child(kinds.find(k))
			cam.global_transform = home
			cam.global_position = v.global_position + cb * Vector3(0.0, 0.08, 0.5 if k != "coin" else 0.22)
			await frames(8)
			await shot("I1_" + k, 1)
		get_tree().quit()
		return
	d.set_flashlight(true)
	var lamp := OmniLight3D.new()
	lamp.omni_range = 30.0
	lamp.light_energy = 1.4
	lamp.position = Vector3(1.5, 1.0, 0)
	cam.add_child(lamp)
	var picks := []
	for n in z.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var sm := mi.material_override as ShaderMaterial
		if sm == null or not sm.get_shader_parameter("use_tex"):
			continue
		var stv: Variant = sm.get_shader_parameter("streaks")
		if stv == null or float(stv) <= 0.0:
			continue
		# Single objects (containers, rigs, wreck halves), not merged sets.
		if mi.mesh.get_aabb().size.length() > 60.0:
			continue
		picks.append(mi)
	print("textured structures: ", picks.size())
	# Biggest first: hulls and rigs before scraps.
	picks.sort_custom(func(a: MeshInstance3D, b: MeshInstance3D) -> bool:
		return a.mesh.get_aabb().size.length() > b.mesh.get_aabb().size.length())
	var shots := 0
	var seen := {}
	for i in picks.size():
		var mi: MeshInstance3D = picks[i]
		if seen.has(mi.mesh):
			continue
		seen[mi.mesh] = true
		var bb := mi.global_transform * mi.mesh.get_aabb()
		var c := bb.get_center()
		var r := clampf(bb.size.length() * 0.5, 4.0, 18.0)
		var best := Vector3.INF
		for rr: float in [r, r * 0.6, 4.0, 2.5]:
			for hy: float in [rr * 0.25, 1.0, 0.0]:
				for k in 12:
					var a := TAU * k / 12.0
					var q := c + Vector3(cos(a) * rr, hy, sin(a) * rr)
					if q.y > z.floor_height(q.x, q.z) + 0.6 and q.y < z.roof_height(q.x, q.z) - 0.6:
						best = q
						break
				if best != Vector3.INF:
					break
			if best != Vector3.INF:
				break
		if best == Vector3.INF:
			continue
		cam.global_position = best
		cam.look_at(c, Vector3.UP)
		d.global_position = best + Vector3(0, -1.5, 0)
		await frames(12)
		await shot("Z%s_%d" % [what, shots], 1)
		shots += 1
		if shots >= 6:
			break
	get_tree().quit()
