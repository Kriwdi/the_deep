extends Node
## Two-process network test on localhost. Start the host first:
##   godot --headless --path . res://tests/net_test.tscn -- host &
##   godot --headless --path . res://tests/net_test.tscn -- client
## Each exits with code 0 when its checks pass.

var main: Node
var failures := 0
var role := "host"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	role = args[0] if args.size() > 0 else "host"
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	_run()


func check(cond: bool, what: String) -> void:
	print("[%s] %s  %s" % [role, "PASS" if cond else "FAIL", what])
	if not cond:
		failures += 1


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func wait_for(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await wait(0.1)
		t += 0.1
	return false


func _run() -> void:
	await wait(0.5)
	if role == "host":
		await _host()
	else:
		await _client()
	print("[%s] %d failure(s)" % [role, failures])
	get_tree().quit(1 if failures > 0 else 0)


func _host() -> void:
	main.menu._name_edit.text = "Host"
	main._start_host()
	await wait(0.5)
	check(Net.is_online() and Net.is_host(), "hosting")
	var ok: bool = await wait_for(func() -> bool: return main.dive and main.dive.divers().size() == 2, 25.0)
	check(ok, "client diver appears on the host")
	check(main.dive.lobby, "hosting starts in the lobby")
	await wait(1.0)
	(main.dive.zone as Lobby).ring_bell()
	await wait(1.5)
	main.host_start_dive()
	ok = await wait_for(func() -> bool: return main.dive and not main.dive.lobby and main.dive.divers().size() == 2, 25.0)
	check(ok, "the Dive Planner takes both divers into the dive")
	ok = await wait_for(func() -> bool: return main.dive.zone.get_node_or_null("P0") == null, 15.0)
	check(ok, "client's pickup request removed the item on the host")
	ok = await wait_for(func() -> bool: return main.dive.get_children().any(func(n: Node) -> bool: return n is PingMarker and n.who == "Client"), 8.0)
	check(ok, "the client's mark (Q) shows on the host")
	ok = await wait_for(func() -> bool: return main.dive.local_diver.tows_received > 0, 8.0)
	check(ok, "the client's tow line reaches the host's diver")
	ok = await wait_for(func() -> bool: return main.dive.local_diver.gifts_received > 0 and main.dive.local_diver.item_count("flare") > 0, 8.0)
	check(ok, "the client hands the host a flare")
	ok = await wait_for(func() -> bool: return main.dive.callouts_heard > 0, 8.0)
	var caller: Diver = null
	for d in main.dive.divers():
		if not d.is_local:
			caller = d
	check(ok and caller != null and caller.distress() != "", "the client's call for help reaches the host and flags them")
	var crate := main.dive.zone.get_node("C1") as LootCrate
	ok = await wait_for(func() -> bool: return crate.opened and main.dive.zone.has_node("D1"), 15.0)
	check(ok and main.dive.zone.has_node("D1"), "client opened a crate: open on the host, contents popped out")
	var remote: Diver = null
	for d in main.dive.divers():
		if not d.is_local:
			remote = d
	ok = await wait_for(func() -> bool: return remote.global_position.y < -9.0, 10.0)
	check(ok, "client movement is synced to the host")
	check(remote.display_name == "Client", "client name is known")
	# The client drowns: remains, a mermaid spirit tied to the host, then the
	# host calls it back at the recall pod.
	var me: Diver = main.dive.local_diver
	ok = await wait_for(func() -> bool: return remote.dead, 20.0)
	check(ok, "client's death is synced to the host")
	ok = await wait_for(func() -> bool: return main.dive.zone.get_children().any(func(n: Node) -> bool: return n is Remains), 5.0)
	check(ok, "remains appear where the client died")
	ok = await wait_for(func() -> bool: return remote.ghost.visible and remote.global_position.distance_to(me.global_position) < 1.5, 8.0)
	check(ok, "the fallen client is a mermaid spirit tied to the host")
	var gd := remote.ghost.global_position.distance_to(me.global_position)
	check(gd > 1.0 and gd < 6.0, "the mermaid floats near the host (%.1f m)" % gd)
	var pod: ReviveStation = main.dive.zone.revive_station
	me.global_position = pod.spawn_point(1)
	pod.interact(me)
	ok = await wait_for(func() -> bool: return not remote.dead, 10.0)
	check(ok, "the recall pod brings the client back")
	await wait(0.5)
	check(remote.global_position.distance_to(pod.spawn_point(0)) < 3.0 and not remote.ghost.shown, "client is back at the pod, spirit gone")
	await wait(1.0)
	var old_seed: int = GameState.dive_seed
	main.host_restart(true)
	await wait(1.0)
	check(GameState.dive_seed != old_seed, "host restart starts a new layout")
	await wait(3.0)


func _client() -> void:
	main.menu._name_edit.text = "Client"
	var ok: bool = false
	for attempt in 10:
		main._join("127.0.0.1")
		ok = await wait_for(func() -> bool: return main.dive != null, 4.0)
		if ok:
			break
	check(ok, "joined the host's dive")
	ok = await wait_for(func() -> bool: return main.dive.divers().size() == 2, 10.0)
	check(ok, "host diver is visible on the client")
	check(main.dive.lobby, "the client joins the host in the lobby")
	var lb := main.dive.zone as Lobby
	ok = await wait_for(func() -> bool: return lb != null and is_instance_valid(lb) and lb.bell_rings > 0, 10.0)
	check(ok, "the host's bell is heard on the client")
	ok = await wait_for(func() -> bool: return main.dive and not main.dive.lobby and main.dive.divers().size() == 2, 30.0)
	check(ok, "the host's launch takes the client into the dive")
	await wait(0.5)
	var seed_first: int = GameState.dive_seed
	var me: Diver = main.dive.local_diver
	check(me.display_name == "Client" and me.is_local, "own diver is local")
	me._ping()
	var host_d: Diver = null
	for d in main.dive.divers():
		if d != me:
			host_d = d
	me.start_tow(host_d)
	check(me.towing == host_d, "the client clips a tow line onto the host")
	# Hand the host a flare, then call for help.
	me.add_item("flare")
	for i in Diver.SLOTS:
		if me.inventory[i].kind == "flare":
			me.select_slot(i, true)
	host_d.interact(me)
	check(me.item_count("flare") == 0, "the handed-over flare leaves the client's bag")
	main.dive.send_callout("help")
	me.global_position = main.dive.zone.route_point(0.3)
	var coins_before: int = me.money + me.total_items()
	main.dive.request_pickup("P0")
	main.dive.request_open_crate("C1")
	ok = await wait_for(func() -> bool: return me.money + me.total_items() > coins_before, 10.0)
	check(ok, "host granted the picked-up item")
	var crate := main.dive.zone.get_node("C1") as LootCrate
	ok = await wait_for(func() -> bool: return crate.opened and main.dive.zone.has_node("D1"), 10.0)
	check(ok, "the crate opens for the client too, with its contents")
	await wait(3.0)
	me.oxygen = 0.0
	me.health = 5.0
	ok = await wait_for(func() -> bool: return me.dead, 10.0)
	check(ok, "client drowns")
	check(me.total_items() == 0, "the fallen diver's items scatter around the remains")
	ok = await wait_for(func() -> bool: return me.spectate_target != null and not me.spectate_target.is_local, 5.0)
	check(ok, "the spirit follows the living host")
	check(not me.ghost.visible and me.camera.current, "own mermaid is hidden, orbit camera is used")
	ok = await wait_for(func() -> bool: return not me.dead, 25.0)
	check(ok, "called back at the recall pod")
	check(me.fps_view and me.arms.visible and me.rig.fp and not me.rig.head.visible, "back in first person")
	ok = await wait_for(func() -> bool: return GameState.dive_seed != seed_first, 20.0)
	check(ok, "client follows the host's new dive")
	await wait(1.0)
	main.leave_to_menu()
