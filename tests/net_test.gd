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
	ok = await wait_for(func() -> bool: return main.dive.zone.get_node_or_null("P0") == null, 15.0)
	check(ok, "client's pickup request removed the item on the host")
	var remote: Diver = null
	for d in main.dive.divers():
		if not d.is_local:
			remote = d
	ok = await wait_for(func() -> bool: return remote.global_position.y < -9.0, 10.0)
	check(ok, "client movement is synced to the host")
	check(remote.display_name == "Client", "client name is known")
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
	var seed_first: int = GameState.dive_seed
	var me: Diver = main.dive.local_diver
	check(me.display_name == "Client" and me.is_local, "own diver is local")
	me.global_position = Vector3(main.dive.zone.canyon_center(-100.0), -12.0, -100.0)
	var coins_before: int = me.money + me.inventory.values().reduce(func(a, b): return a + b, 0)
	main.dive.request_pickup("P0")
	ok = await wait_for(func() -> bool: return me.money + me.inventory.values().reduce(func(a, b): return a + b, 0) > coins_before, 10.0)
	check(ok, "host granted the picked-up item")
	ok = await wait_for(func() -> bool: return GameState.dive_seed != seed_first, 20.0)
	check(ok, "client follows the host's new dive")
	await wait(1.0)
	main.leave_to_menu()
