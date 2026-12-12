extends Node
## Automated smoke test. Run headless:
##   godot --headless --path . res://tests/smoke_test.tscn
## Exits with code 0 when every check passes.

var main: Node
var failures := 0


func _ready() -> void:
	GameState.dive_seed = 12345
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	_run()


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		failures += 1


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _run() -> void:
	await wait(1.0)
	var d: Diver = main.diver
	var z: Zone = main.zone
	check(d.mode == Diver.Mode.SURFACE and not d.underwater, "starts floating at the surface")
	check(z.pockets.size() == 2, "zone has an air pocket and a safe room")

	# Open water at ~20 m depth.
	var oz := -180.0
	d.global_position = Vector3(z.canyon_center(oz), -20.0, oz)
	d.velocity = Vector3.ZERO
	await wait(2.0)
	check(d.underwater and d.mode == Diver.Mode.SWIM, "underwater swimming at depth")
	check(d.oxygen < 100.0, "oxygen drains underwater (%.1f)" % d.oxygen)
	check(z.water_temperature(d.depth()) < 23.0, "water is colder at depth")

	# Swim up input.
	var y0 := d.global_position.y
	Input.action_press("swim_up")
	await wait(1.0)
	Input.action_release("swim_up")
	check(d.global_position.y > y0 + 1.0, "swim_up moves the diver up")

	# Air pocket ledge.
	var pk: AirPocket = z.pockets[0]
	d.oxygen = 50.0
	d.global_position = pk.to_global(Vector3(0, 7.0, -5.0))
	d.velocity = Vector3.ZERO
	await wait(2.0)
	check(not d.underwater and d.mode == Diver.Mode.LAND, "standing on the air-pocket ledge, mask off")
	check(d.oxygen > 55.0, "air pocket refills oxygen (%.1f)" % d.oxygen)

	# Climb out of the safe-room pool onto its floor.
	var sr: AirPocket = z.safe_room
	d.global_position = sr.to_global(Vector3(0, 3.0 - Diver.SURFACE_HOLD, 6.0))
	d.velocity = Vector3.ZERO
	d.cam_yaw.rotation.y = 0.0
	await wait(1.0)
	check(d.mode == Diver.Mode.SURFACE, "floating in the safe-room pool")
	Input.action_press("move_forward")
	await wait(1.0)
	Input.action_press("swim_up")
	await wait(0.2)
	Input.action_release("swim_up")
	await wait(1.5)
	Input.action_release("move_forward")
	check(d.mode == Diver.Mode.LAND, "climbed out of the water onto the safe-room floor")
	d.warmth = 40.0
	d.health = 50.0
	await wait(1.0)
	check(d.warmth > 45.0 and d.health > 52.0, "safe room warms and heals")

	# Pickup interaction.
	var pu := Pickup.new()
	pu.kind = "battery"
	z.add_child(pu)
	pu.global_position = d.global_position + Vector3(0, 0, -1.0)
	await wait(0.2)
	var before: int = d.inventory.battery
	check(d.focus == pu, "pickup is focused when in reach")
	if d.focus:
		d.focus.interact(d)
	check(d.inventory.battery == before + 1, "pickup goes into the inventory")
	d.battery = 10.0
	d.use_item("battery")
	check(d.battery == 100.0, "using a battery recharges the flashlight")

	# Localization.
	Loc.set_language("hu")
	check(Loc.t("bar_oxygen") == "Oxigén", "Hungarian text loads")
	Loc.set_language("en")
	check(Loc.t("bar_oxygen") == "Oxygen", "English text loads")

	# Exit hatch -> zone complete.
	z.exit_reached.emit(d)
	await wait(0.2)
	check(main.finished, "exit hatch completes the zone")
	get_tree().paused = false

	# Drowning.
	var died := [false]
	d.died.connect(func(_c: String) -> void: died[0] = true)
	d.global_position = Vector3(z.canyon_center(oz), -20.0, oz)
	d.oxygen = 0.0
	d.health = 10.0
	await wait(2.0)
	check(died[0] and d.dead, "running out of oxygen drowns the diver")

	print("\n%d failure(s)" % failures)
	get_tree().quit(1 if failures > 0 else 0)
