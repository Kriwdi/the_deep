extends Node
## Can a diver get caught on a ship: the dive boat, the harbour wreck, or
## (z2) the Twilight Wrecks' hulls? A bot swims
## at each of them from every side and at several heights, presses into the
## hull for a while, then tries to swim back out. Every approach must get
## away again without the unstuck rescue. Run headless:
##   godot --headless --path . res://tests/ship_test.tscn [-- <seed>] [z2]
## (z2: the freighter halves and the ferry of the Twilight Wrecks)
## Exits with code 0 when every check passes.

var main: Node
var failures := 0
var d: Diver
var z: Zone
var unstuck_count := 0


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
	d.oxygen = 100.0
	d.health = 100.0
	d.warmth = 100.0
	d.strain = 0.0


## The world-space box round every collider under a node.
func _bounds(n: Node) -> AABB:
	var box := AABB()
	var first := true
	for cs in n.find_children("*", "CollisionShape3D", true, false):
		var sh: Shape3D = (cs as CollisionShape3D).shape
		var local := AABB()
		if sh is ConcavePolygonShape3D:
			var f: PackedVector3Array = (sh as ConcavePolygonShape3D).get_faces()
			local = AABB(f[0], Vector3.ZERO)
			for v in f:
				local = local.expand(v)
		elif sh is ConvexPolygonShape3D:
			var pts: PackedVector3Array = (sh as ConvexPolygonShape3D).points
			local = AABB(pts[0], Vector3.ZERO)
			for v in pts:
				local = local.expand(v)
		else:
			continue
		var g: AABB = (cs as Node3D).global_transform * local
		box = g if first else box.merge(g)
		first = false
	return box


## Lists the colliders round a spot where the diver had to be rescued.
func _report(at: Vector3) -> void:
	print("      stuck spot ", at)
	var q := PhysicsShapeQueryParameters3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 1.2
	q.shape = sp
	q.transform = Transform3D(Basis(), at)
	q.exclude = [d.get_rid()]
	for hit in d.get_world_3d().direct_space_state.intersect_shape(q, 12):
		var c: Object = hit.collider
		print("        touching ", c.get_path() if c is Node else c,
				(" (local %s)" % (c as Node3D).get_parent().to_local(at)) if c is Node3D and (c as Node3D).get_parent() is MeshInstance3D else "")
	print("        floor ", z.floor_height(at.x, at.z), " roof ", z.roof_height(at.x, at.z))


## Swims at `target` from `start` for `t_in` seconds, then straight back out.
## Returns how far it got back from the deepest point it reached.
func _approach(start: Vector3, target: Vector3, swim: bool) -> float:
	d.global_position = start
	d.velocity = Vector3.ZERO
	d.mode = Diver.Mode.SWIM if swim else Diver.Mode.SURFACE
	await physics(2)
	var into := (target - start)
	if not swim:
		into.y = 0.0
	into = into.normalized()
	for f in 240:
		keep_alive()
		d.move_override = into
		await get_tree().physics_frame
	var deepest := d.global_position
	for f in 300:
		keep_alive()
		d.move_override = -into
		await get_tree().physics_frame
	d.move_override = Vector3.ZERO
	return d.global_position.distance_to(deepest)


func _probe(label: String, node: Node3D, heights: Array, surface_y: float) -> void:
	var box := _bounds(node)
	var c := box.get_center()
	var r := maxf(box.size.x, box.size.z) * 0.5 + 4.0
	print("%s: bounds %s" % [label, box])
	var bad := 0
	var tried := 0
	unstuck_count = 0
	for h: float in heights:
		for k in 16:
			var a := TAU * k / 16.0
			var y := c.y + h
			var swim := true
			if surface_y > -INF and y > surface_y - 0.6:
				y = surface_y - 0.4
				swim = false
			var start := Vector3(c.x + cos(a) * r, y, c.z + sin(a) * r)
			if z.floor_height(start.x, start.z) > start.y - 0.8:
				continue
			tried += 1
			var before := unstuck_count
			var back := await _approach(start, Vector3(c.x, y, c.z), swim)
			if unstuck_count > before:
				print("    rescued (from angle %d, height %.1f, start %s), now at %s" % [k, h, start, d.global_position])
			if back < 2.0:
				bad += 1
				print("    caught at ", d.global_position, " (from angle %d, height %.1f, got back %.2f m)" % [k, h, back])
	check(tried >= 6, "%s: approached from %d sides" % [label, tried])
	check(bad == 0, "%s: never caught on the hull (%d of %d)" % [label, bad, tried])
	check(unstuck_count == 0, "%s: no unstuck rescue needed (%d)" % [label, unstuck_count])


func _run() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var z2 := args.has("z2")
	args.erase("z2")
	await get_tree().process_frame
	Net.start_solo()
	GameState.new_seed()
	if args.size() > 0:
		GameState.dive_seed = int(args[0])
	main._begin(main._new_data(GameState.dive_seed, 2 if z2 else 1, Biome.CLASSIC))
	await physics(10)
	Engine.max_physics_steps_per_frame = 16
	Engine.time_scale = 4.0
	d = main.dive.local_diver
	z = main.dive.zone
	d.message.connect(func(t: String) -> void:
		if t == Loc.t("msg_unstuck"):
			unstuck_count += 1
			_report(d.get_meta("stuck_from", d.global_position)))
	print("seed ", GameState.dive_seed)
	if z2:
		# The Twilight Wrecks: both freighter halves and the ferry.
		for nm in ["FreighterBow", "FreighterStern", "Ferry"]:
			var hull := z.find_child(nm, true, false) as Node3D
			check(hull != null, "%s is in Zone 2" % nm)
			if hull:
				await _probe(nm, hull, [-3.0, 0.0, 3.0], -INF)
	else:
		await _probe("dive boat", z.boat_node, [-0.2, -1.0, -2.2], Zone.SEA_LEVEL)
		var wreck: Node3D = z.get_node("HarborWreck")
		await _probe("harbour wreck", wreck, [-2.0, 0.0, 2.0, 4.0], -INF)
	print("%d failure(s)" % failures)
	get_tree().quit(1 if failures > 0 else 0)
