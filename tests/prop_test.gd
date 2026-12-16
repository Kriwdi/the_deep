extends Node
## Can a diver snag on furniture? Walks a diver into every solid prop of the
## Dive Station lobby and of Zone 1's safe room from eight sides, then makes
## it walk back out. Every prop must let it go without the unstuck rescue.
##   godot --headless --path . res://tests/prop_test.tscn [-- <seed>]
## Exits with code 0 when every check passes.

var main: Node
var failures := 0
var d: Diver
var unstuck_count := 0
var probing := ""  # what the probe is walking into (for the report)
var trail: Array[Vector3] = []  # the diver's last positions (for the report)


func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	_run()


func check(cond: bool, what: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + what)
	if not cond:
		failures += 1


func physics(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func keep_alive() -> void:
	if d and (trail.is_empty() or trail[-1].distance_to(d.global_position) > 0.05):
		trail.append(d.global_position)
		if trail.size() > 60:
			trail.pop_front()
	d.oxygen = 100.0
	d.health = 100.0
	d.warmth = 100.0
	d.strain = 0.0


## World-space bounds of a collision shape (boxes, hulls, round shapes).
func shape_aabb(cs: CollisionShape3D) -> AABB:
	var s := cs.shape
	var a := AABB()
	if s is BoxShape3D:
		a = AABB(-(s as BoxShape3D).size * 0.5, (s as BoxShape3D).size)
	elif s is ConvexPolygonShape3D:
		var pts := (s as ConvexPolygonShape3D).points
		if pts.is_empty():
			return AABB()
		a = AABB(pts[0], Vector3.ZERO)
		for p in pts:
			a = a.expand(p)
	elif s is CylinderShape3D:
		var c := s as CylinderShape3D
		a = AABB(Vector3(-c.radius, -c.height * 0.5, -c.radius), Vector3(c.radius * 2, c.height, c.radius * 2))
	elif s is CapsuleShape3D:
		var c := s as CapsuleShape3D
		a = AABB(Vector3(-c.radius, -c.height * 0.5, -c.radius), Vector3(c.radius * 2, c.height, c.radius * 2))
	elif s is SphereShape3D:
		var r := (s as SphereShape3D).radius
		a = AABB(-Vector3.ONE * r, Vector3.ONE * r * 2)
	else:
		return AABB()
	return cs.global_transform * a


## The props to try: solid shapes below `root`, small enough to be furniture.
func props_under(root: Node, skip_names: Array = []) -> Array:
	var out := []
	for cs in root.find_children("*", "CollisionShape3D", true, false):
		var body := cs.get_parent()
		if not (body is StaticBody3D) or body.name in skip_names:
			continue
		if (cs as CollisionShape3D).disabled:
			continue
		var a := shape_aabb(cs)
		if a.size == Vector3.ZERO:
			continue
		var big := maxf(a.size.x, a.size.z)
		if big > 7.0 or big < 0.15:
			continue  # walls, decks and floors; or a pebble
		out.append([cs, a])
	return out


## Walks into the prop from 8 sides and back out again. Returns the number
## of sides it stayed caught on.
func probe(a: AABB, floor_y: float, ok_at: Callable) -> int:
	var c := a.get_center()
	var caught := 0
	for k in 8:
		var ang := TAU * k / 8.0
		var dir := Vector3(cos(ang), 0, sin(ang))
		var reach := absf(dir.x) * a.size.x * 0.5 + absf(dir.z) * a.size.z * 0.5 + 1.4
		var start := Vector3(c.x, floor_y + 1.0, c.z) + dir * reach
		if not ok_at.call(start):
			continue
		probing = probing.split(" side")[0] + " side %d from %s" % [k, start]
		d.global_position = start
		d.velocity = Vector3.ZERO
		await physics(2)
		if OS.has_environment("PROP_DEBUG"):
			print("    dbg start ", start, " now ", d.global_position, " local ", d.is_local, " ", d.get_path(), " dead ", d.dead)
		if d.test_move(d.global_transform, dir * 0.9):
			continue  # no room to walk back out on this side (another prop, a wall)
		for f in 80:
			keep_alive()
			d.move_override = -dir
			await get_tree().physics_frame
		var p0 := d.global_position
		for f in 110:
			keep_alive()
			d.move_override = dir
			await get_tree().physics_frame
		d.move_override = Vector3.ZERO
		var moved := Vector2(d.global_position.x - p0.x, d.global_position.z - p0.z).length()
		if moved < 0.8:
			caught += 1
			print("    caught at ", p0, " side ", k, " moved ", snappedf(moved, 0.01), " from ", start, " unstuck so far ", unstuck_count)
	return caught


func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	await get_tree().process_frame
	Engine.max_physics_steps_per_frame = 16
	Engine.time_scale = 4.0

	# 1) The lobby.
	main._start_solo(true)
	for i in 600:
		await get_tree().process_frame
		if main.dive and main.dive.lobby and main.dive.local_diver:
			break
	await physics(10)
	d = main.dive.local_diver
	d.message.connect(func(t: String) -> void:
		if t == Loc.t("msg_unstuck"):
			print("    unstuck fired near ", d.global_position, " mode ", d.mode, " while probing ", probing)
			print("      trail ", trail.slice(maxi(0, trail.size() - 8)))
			unstuck_count += 1)
	var lb := main.dive.zone as Lobby
	var lobby_props := props_under(lb)
	var bad := 0
	unstuck_count = 0
	var only := OS.get_environment("PROP_FILTER")
	for pr in lobby_props:
		var a: AABB = pr[1]
		if only != "" and not str((pr[0] as Node).get_parent().get_path()).contains(only):
			continue
		var in_hall := func(p: Vector3) -> bool:
			return p.x > Lobby.X_MIN + 0.6 and p.x < Lobby.X_MAX - 0.6 and p.z > Lobby.Z_MIN + 0.6 and p.z < Lobby.Z_MAX - 0.6 \
					and not lb.in_pool(p.x, p.z)
		if a.position.y > Lobby.DECK_Y + 1.6 or a.end.y < Lobby.DECK_Y + 0.05:
			continue  # overhead or flush with the deck
		probing = "%s %s" % [(pr[0] as Node).get_parent().name, a]
		var n: int = await probe(a, Lobby.DECK_Y, in_hall)
		if n > 0:
			bad += 1
			print("  lobby prop ", (pr[0] as Node).get_parent().get_path(), " ", a, " caught on %d side(s)" % n)
	check(bad == 0, "no lobby prop holds a diver (%d props)" % lobby_props.size())
	check(unstuck_count == 0, "no unstuck needed in the lobby (%d)" % unstuck_count)

	if OS.has_environment("PROP_LOBBY_ONLY"):
		get_tree().quit(1 if failures > 0 else 0)
		return
	# 2) Zone 1's safe room.
	GameState.new_seed()
	if args.size() > 0:
		GameState.dive_seed = int(args[0])
	main._begin(main._new_data(GameState.dive_seed, 1, Biome.CLASSIC))
	await physics(10)
	d = main.dive.local_diver
	d.message.connect(func(t: String) -> void:
		if t == Loc.t("msg_unstuck"):
			print("    unstuck fired near ", d.global_position, " mode ", d.mode, " while probing ", probing)
			print("      trail ", trail.slice(maxi(0, trail.size() - 8)))
			unstuck_count += 1)
	var z: Zone = main.dive.zone
	var pk: AirPocket = z.safe_room
	var fy := pk.water_level - pk.global_position.y + 0.2  # the dry floor (local)
	var room_props := props_under(pk, ["HullBody"])
	bad = 0
	unstuck_count = 0
	for pr in room_props:
		var a: AABB = pr[1]
		var floor_y := pk.global_position.y + fy
		if a.position.y > floor_y + 1.6 or a.end.y < floor_y + 0.05:
			continue
		var in_room := func(p: Vector3) -> bool:
			var l := pk.to_local(p)
			return absf(l.x) < pk.half_size.x - 0.7 and absf(l.z) < pk.half_size.z - 0.7
		var n: int = await probe(a, floor_y, in_room)
		if n > 0:
			bad += 1
			print("  safe room prop ", (pr[0] as Node).get_parent().get_path(), " ", a, " caught on %d side(s)" % n)
	check(bad == 0, "no safe room prop holds a diver (%d props)" % room_props.size())
	check(unstuck_count == 0, "no unstuck needed in the safe room (%d)" % unstuck_count)

	Engine.time_scale = 1.0
	print("\n%d failure(s)" % failures)
	get_tree().quit(1 if failures > 0 else 0)
