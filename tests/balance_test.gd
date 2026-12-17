extends Node
## Air budget of every world: how far a diver must swim along the route
## between two breaths (air pockets, open sky, air stations; see AirBudget),
## and how much oxygen the zone
## holds in its crates and pickups. Prints a table and fails a world whose
## longest stretch without air needs more than MAX_TANK of a tank on Normal at a
## realistic route speed, or which holds too little spare oxygen.
##   godot --headless --path . res://tests/balance_test.tscn [-- <seed>] [w=<world> ...]

const ROUTE_SPEED := 3.0   # m/s along the route (cruising, with turns and looking around)
## The longest stretch may take at most this much of a tank on Normal, so
## Extreme (x1.4) still fits in one.
const MAX_TANK := 70.0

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
	Net.start_solo()
	GameState.new_seed()
	if seed != 0:
		GameState.dive_seed = seed
	print("seed ", GameState.dive_seed)
	print("world     route  gap   gap_s  tank%  pockets  stations  o2_items  crates")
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
		for i in 8:
			await get_tree().physics_frame
		var z: Zone = main.dive.zone
		var r: Dictionary = measure(z)
		print("%-9s %5d  %4d  %5.0f  %4.0f%%  %7d  %8d  %8d  %6d" % [w, r.length, r.gap, r.gap_s, r.tank, r.pockets, r.stations, r.o2, r.crates])
		check(r.tank <= MAX_TANK, "%s: the longest stretch without air takes at most %d%% of a tank on Normal (%.0f%%)" % [w, MAX_TANK, r.tank])
		check(r.o2 >= 3, "%s: spare oxygen lies about the zone (%d)" % [w, r.o2])
		var ok := true
		for i in z.air_stations.size():
			var sp: Vector3 = (z.air_stations[i] as Node3D).global_position
			if sp.y > Zone.SEA_LEVEL - 2.0 or z.floor_height(sp.x, sp.z) > sp.y + 0.3:
				ok = false
			for j in i:
				if sp.distance_to((z.air_stations[j] as Node3D).global_position) < 20.0:
					ok = false
		check(ok, "%s: air stations stand on the sea floor in open water, apart" % w)
	print("%d failure(s)" % failures)
	get_tree().quit(1 if failures > 0 else 0)


static func measure(z: Zone) -> Dictionary:
	var gap := 0.0
	for sk: Dictionary in AirBudget.stretches(z):
		gap = maxf(gap, float(sk.length))
	var o2 := 0
	var crates := 0
	for n in z.find_children("*", "", true, false):
		if n is LootCrate and n.name != "Supply":
			crates += 1
			o2 += (n as LootCrate).contents.count("oxygen")
		elif n is Pickup and (n as Pickup).kind == "oxygen":
			o2 += 1
	var gap_s := gap / ROUTE_SPEED
	return {"length": int(AirBudget.route_length(z)), "gap": int(gap), "gap_s": gap_s,
			"tank": gap_s / (Diver.TANK_SECONDS / float(GameState.DIFFICULTY.normal.oxygen)) * 100.0,
			"pockets": z.pockets.size(), "stations": z.air_stations.size(), "o2": o2, "crates": crates}
