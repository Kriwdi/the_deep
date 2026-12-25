extends Node
## Automated smoke test. Run headless:
##   godot --headless --path . res://tests/smoke_test.tscn
## Exits with code 0 when every check passes.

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


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


## Solo starts in the lobby: check its activities, then launch the dive
## from the Dive Planner.
func _lobby() -> void:
	var lv: Dive = main.dive
	check(lv != null and lv.lobby and lv.zone is Lobby, "solo starts in the lobby")
	var lb := lv.zone as Lobby
	var me: Diver = lv.local_diver
	await wait(0.2)
	check(Sfx._music_name == "music_lobby", "the Dive Station plays its music")
	# Rebinding a key: the new key does the action, a clash gives way.
	var saved_binds: Dictionary = GameState.settings.get("binds", {}).duplicate()
	GameInput.set_bind("ping", KEY_P)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_P
	var old := InputEventKey.new()
	old.physical_keycode = KEY_Q
	check(InputMap.event_is_action(ev, "ping") and not InputMap.event_is_action(old, "ping"), "a rebound key does the action")
	GameInput.set_bind("map", KEY_P)
	check(GameInput.key_of("ping") == KEY_Q and InputMap.event_is_action(ev, "map"), "taking a used key gives the other action its default back")
	check(Hud.help_text().contains("\nP – "), "the help shows the rebound key")
	GameState.settings["binds"] = saved_binds
	GameInput.apply_binds()
	# Gamepad: the right stick turns the view, the shoulder buttons pick items.
	var yaw0: float = me.cam_yaw.rotation.y
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_RIGHT_X
	stick.axis_value = 1.0
	Input.parse_input_event(stick)
	await wait(0.3)
	stick.axis_value = 0.0
	Input.parse_input_event(stick)
	check(me.cam_yaw.rotation.y < yaw0 - 0.2, "the right stick turns the view (%.2f)" % (yaw0 - me.cam_yaw.rotation.y))
	var rb := InputEventJoypadButton.new()
	rb.button_index = JOY_BUTTON_RIGHT_SHOULDER
	rb.pressed = true
	check(InputMap.event_is_action(rb, "slot_next"), "RB is the next-item button")
	var sel0: int = me.selected_slot
	Input.parse_input_event(rb)
	await wait(0.1)
	rb.pressed = false
	Input.parse_input_event(rb)
	check(me.selected_slot == posmod(sel0 + 1, Diver.SLOTS), "RB moves to the next item slot")
	me.select_slot(sel0, false)
	me.cam_yaw.rotation.y = yaw0
	lv.hud._open_overlay("pause")
	get_tree().paused = true
	await wait(0.1)
	var dd := InputEventJoypadButton.new()
	dd.button_index = JOY_BUTTON_DPAD_DOWN
	dd.pressed = true
	Input.parse_input_event(dd)
	await get_tree().process_frame
	await get_tree().process_frame
	var fo := get_viewport().gui_get_focus_owner()
	check(fo is Button and fo.is_visible_in_tree(), "a gamepad in the pause menu gets a focused button")
	dd.pressed = false
	Input.parse_input_event(dd)
	lv.hud._close_pause()
	await wait(0.1)
	check(me != null and me.global_position.y > 0.5, "the team gathers on the beach")
	await wait(0.6)
	check(me.mode == Diver.Mode.LAND and me.is_on_floor(), "standing on the sand")
	check(lb.planner != null and lb.bell != null and lb.rings.size() == 7 and lb.shells.size() == Lobby.SHELLS,
			"lobby has the planner, the bell, the ring course and %d shells" % lb.shells.size())
	# Walk onto the pier: the deck carries a diver.
	me.global_position = Vector3(Lobby.PIER_X, Lobby.DECK_Y + 1.2, 0.0)
	me.velocity = Vector3.ZERO
	await wait(0.8)
	check(me.is_on_floor() and me.global_position.y > Lobby.DECK_Y and me.global_position.y < Lobby.DECK_Y + 1.5, "the pier deck holds a diver (%.2f)" % me.global_position.y)
	# The high board: jump off and the splash meter reads the height.
	var before := float(GameState.profile.get("lobby_splash", 0.0))
	me.global_position = Vector3(Lobby.PIER_X - Lobby.PIER_W * 0.5 - 1.5 - 3.2, Lobby.TOWER_TOP + 1.0, Lobby.PIER_Z1 + 2.0)
	me.velocity = Vector3.ZERO
	await wait(0.4)
	check(me.is_on_floor(), "the high board holds a diver (%.2f)" % me.global_position.y)
	me.global_position.x -= 3.0  # step off the end
	me.velocity = Vector3.ZERO
	var splashed: bool = await wait_for(func() -> bool: return lb.last_splash > 0.0, 5.0)
	check(splashed and lb.last_splash > 6.0, "jumping off the high board scores the splash (%.1f m)" % lb.last_splash)
	check(float(GameState.profile.get("lobby_splash", 0.0)) >= maxf(before, lb.last_splash) - 0.01, "the best splash is kept")
	# Swim the ring course (teleport through each ring in order).
	for i in lb.rings.size():
		var rg: Node3D = lb.rings[i]
		me.global_position = rg.global_position + rg.global_transform.basis.z * 1.2
		await wait(0.1)
		me.global_position = rg.global_position
		await wait(0.15)
	check(lb.last_lap > 0.0 and lb.ring_next == 0, "swimming through all rings in order finishes a lap (%.1f s)" % lb.last_lap)
	# Shells, the bell and nobody drowns.
	lb.collect_shell(lb.shells[0])
	check(lb.shells_found == 1 and not lb.shells[0].visible, "picking up a shell counts it")
	# A dive scooter from the deck: ride it through the pool.
	var sc: Pickup = null
	for c in lb.get_children():
		if c is Pickup and (c as Pickup).kind == "scooter":
			sc = c
	check(sc != null, "the lobby has dive scooters to try")
	lv.request_pickup(str(sc.name))
	await wait_for(func() -> bool: return me.item_count("scooter") == 1, 3.0)
	check(me.item_count("scooter") == 1, "a scooter can be picked up")
	for si in Diver.SLOTS:
		if me.inventory[si].kind == "scooter":
			me.select_slot(si, true)
	me.global_position = (lb.rings[0] as Node3D).global_position
	me.scoot_override = true
	await wait(0.8)
	var sv := me.velocity.length()
	check(me.scooting and sv > 5.0, "holding the scooter pulls the diver along (%.1f m/s)" % sv)
	me.scoot_override = false
	await wait(0.1)
	check(not me.scooting, "letting go stops the scooter")
	me.drop_slot(me.selected_slot)
	# Throwing: a tap tosses an item just ahead, holding the key throws it
	# farther; it flies first and can be taken once it has landed.
	me.add_item("oxygen")
	me.add_item("oxygen")
	for si in Diver.SLOTS:
		if me.inventory[si].kind == "oxygen":
			me.select_slot(si, true)
	var throws: Array[float] = []
	for charge: float in [0.05, 1.5]:
		var seen_nodes := {}
		for c in lv.zone.get_children():
			seen_nodes[c] = true
		me._begin_throw()
		me._charge_t = charge
		me._release_throw()
		await wait(0.3)
		var thrown: Pickup = null
		for c in lv.zone.get_children():
			if c is Pickup and not seen_nodes.has(c):
				thrown = c
		check(thrown != null, "a %s spawns the item" % ("toss" if charge < 0.1 else "throw"))
		if thrown:
			await wait(3.6)
			check(thrown.is_in_group("interactable"), "the thrown item can be taken once it has landed")
			throws.append(Vector2(thrown.global_position.x - me.global_position.x, thrown.global_position.z - me.global_position.z).length())
	if throws.size() == 2:
		check(throws[1] > throws[0] + 1.0, "holding the drop key throws farther (%.1f m vs %.1f m)" % [throws[1], throws[0]])
	me.oxygen = 5.0
	await wait(0.1)
	check(me.oxygen >= 99.0, "no drowning in the lobby")
	lb.ring_bell()
	await wait(0.1)
	check(lb._bell_swing > 0.5, "the bell swings when rung")
	lv.hud.open_planner()
	await wait(0.1)
	check(lv.hud._overlay_kind == "planner" and lv.hud._overlay_box.get_child_count() >= 6, "the Dive Planner opens")
	check(GameState.start_zone() == 1 and GameState.settings.route_picks.is_empty(), "the planner only sets the difficulty (start at the top, rolled route)")
	main.host_start_dive()
	var ok: bool = await wait_for(func() -> bool: return main.dive != null and main.dive != lv and not main.dive.lobby and main.dive.ready_done, 90.0)
	check(ok and main.dive.zone.zone_index == GameState.start_zone(), "the planner launches the dive in the start zone")
	await wait(1.0)
	check(Sfx._music_name == "music_z%d" % main.dive.zone.zone_index and Sfx._music[Sfx._music_on].stream != null,
			"the zone's music takes over from the lobby's (%s)" % Sfx._music_name)
	# Logbook: a creature right in front of the eyes gets written in once.
	var lb_saved = GameState.profile.get("logbook", "")
	GameState.profile["logbook"] = ""
	var me2: Diver = main.dive.local_diver
	var cr: Node3D = null
	for n in get_tree().get_nodes_in_group("creature"):
		if str(n.get_meta("log", "")) == "crab":
			cr = n
			break
	if cr:
		var was := cr.global_position
		cr.global_position = me2.camera.global_position - me2.camera.global_transform.basis.z * 2.5
		var got := Logbook.scan(me2)
		check("crab" in got and Logbook.scan(me2).is_empty(), "a creature seen up close goes in the logbook once")
		cr.global_position = was
	else:
		check(false, "the zone has creatures tagged for the logbook")
	GameState.profile["logbook"] = lb_saved
	# Halcyon slates: two per zone; reading one opens it and records it.
	var notes := get_tree().get_nodes_in_group("story_note")
	check(notes.size() == 2, "the zone has two Halcyon slates (%d)" % notes.size())
	if notes.size() > 0:
		var nt_saved = GameState.profile.get("notes", "")
		GameState.profile["notes"] = ""
		var sn := notes[0] as StoryNote
		var fl: float = main.dive.zone.floor_height(sn.global_position.x, sn.global_position.z)
		check(sn.global_position.y - fl > -0.1 and sn.global_position.y - fl < 4.0, "a slate lies on the floor or a rock")
		sn.interact(me2)
		await wait(0.1)
		check(main.dive.hud._overlay_kind == "note" and sn.note_id in Logbook.notes_found(), "reading a slate opens it and keeps it")
		main.dive.hud._close_pause()
		GameState.profile["notes"] = nt_saved


func wait_for(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await wait(0.1)
		t += 0.1
	return cond.call()


func _run() -> void:
	await wait(0.5)
	check(main.menu != null and main.menu.visible, "main menu is shown at start")
	main._start_solo()
	await wait(1.0)
	await _lobby()
	var dv: Dive = main.dive
	var d: Diver = dv.local_diver
	var z: Zone = dv.zone
	check(d != null and d.is_local, "solo dive spawns the local diver")
	d.set_fps_view(true)
	await wait(0.2)
	check(d.arms.visible and d.rig.visible and not d.rig.head.visible, "first-person view shows the arms and own fins, hides the head")
	d.set_fps_view(false)
	check(d.mode == Diver.Mode.SURFACE and not d.underwater, "starts floating at the surface")
	check(z.pockets.size() == 4, "zone has an air pocket, a diving bell, an air bell and a safe room")
	check(z.cell_spots.size() == Zone.CELLS_NEEDED + Zone.CELL_SPARES, "power cells are hidden in the zone")
	# Natural boundaries: the land between the network rises above the sea.
	var lag: Vector2 = z.layout.basin("lagoon").c
	check(z.floor_height(lag.x, lag.y - 120.0) > 1.0 or z.layout.is_open(lag.x, lag.y - 120.0),
			"cliffs rise above the water outside the gorges")
	var edges_dry := true
	for ex in [ZoneLayout.X_MIN + 1.0, 0.0, ZoneLayout.X_MAX - 1.0]:
		for ez in [ZoneLayout.Z_MAX - 1.0, -250.0, ZoneLayout.Z_MIN + 1.0]:
			if (ex != 0.0 or ez != -250.0) and z.floor_height(ex, ez) < 0.5:
				edges_dry = false
				print("wet edge at ", ex, ", ", ez, ": ", z.floor_height(ex, ez))
	check(edges_dry, "the map edge is dry land everywhere")
	# Caves: the tunnel interior is open (no terrain across it), the walls are solid.
	var tun: Array = z.layout.tunnel("tunnel_long").pts
	var mid: Vector3 = tun[2]
	var space := z.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(tun[1], mid))
	check(hit.is_empty(), "the long tunnel is open from end to end inside")
	var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(mid, mid + Vector3.UP * 40.0))
	check(not up.is_empty(), "the tunnel has a rock ceiling")

	# Open water at ~20 m depth.
	var open_p := z.route_point(0.3)
	d.global_position = open_p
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

	# Rounded rooms and the life at the start.
	check(z.safe_room.get_node_or_null("Hull") != null and z.safe_room.get_node_or_null("HullBody") != null,
			"the safe room is a rounded shell with a smooth collider")
	var life := z.get_node_or_null("SurfaceLife") as SurfaceLife
	check(life != null and life._gulls.size() == SurfaceLife.GULLS and life._pod.size() == SurfaceLife.DOLPHINS,
			"gulls and a dolphin pod live over the lagoon")
	if life:
		var g0: Vector3 = (life._gulls[0].node as Node3D).global_position
		await wait(0.5)
		check((life._gulls[0].node as Node3D).global_position.distance_to(g0) > 0.1
				and (life._gulls[0].node as Node3D).global_position.y > 5.0, "the gulls circle above the water")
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
	var out := await wait_for(func() -> bool: return d.mode == Diver.Mode.LAND, 3.0)
	Input.action_release("move_forward")
	check(out, "climbed out of the water onto the safe-room floor")
	d.warmth = 40.0
	d.health = 50.0
	await wait(1.0)
	check(d.warmth > 45.0 and d.health > 52.0, "safe room warms and heals")

	# The start pack, sized for the team; the bag starts empty.
	check(z.supply_crate != null and z.supply_crate.name == "Supply", "a start pack waits at the start")
	check(Dive.supply_for(1, 1).count("oxygen") == 1 and Dive.supply_for(4, 1).count("oxygen") == 4
			and Dive.supply_for(6, 2).size() > Dive.supply_for(2, 2).size(), "the start pack grows with the team")

	# Loot crates: plenty of them; opening one pops its contents out.
	var crates := z.get_children().filter(func(n: Node) -> bool: return n is LootCrate and n != z.supply_crate)
	check(crates.size() >= 20, "supplies are in crates (%d)" % crates.size())
	var styles := {}
	for c in crates:
		styles[c.style] = int(styles.get(c.style, 0)) + 1
	check(styles.has(LootCrate.STRONG) and styles.has(LootCrate.CASE) and styles.has(LootCrate.WOOD), "several crate tiers %s" % str(styles))
	var crate: LootCrate = crates[0]
	var n_items := crate.contents.size()
	var drops_before := z.get_children().filter(func(n: Node) -> bool: return n is Pickup).size()
	d.global_position = crate.global_position + crate.global_basis * Vector3(0, 0.9, 1.4)
	d.cam_pitch.rotation.x = -0.5
	await wait(0.3)
	check(crate.get_prompt() != "", "a closed crate can be opened")
	crate.interact(d)
	await wait(0.3)
	check(crate.opened and z.get_children().filter(func(n: Node) -> bool: return n is Pickup).size() == drops_before,
			"the lid animates before the contents come out")
	await wait(LootCrate.release_time(crate.style) + 0.4)
	var drops_after := z.get_children().filter(func(n: Node) -> bool: return n is Pickup).size()
	check(crate.opened and drops_after == drops_before + n_items, "opening a crate pops out its %d items" % n_items)
	check(crate.get_prompt() == "" and not crate.is_in_group("interactable"), "an open crate is empty")
	await wait(2.5)
	check(crate._open_t == INF and absf(crate._lid.rotation.x + float(LootCrate.OPEN_ANGLE[crate.style])) < 0.05,
			"the lid springs open and comes to rest (%.2f)" % crate._lid.rotation.x)
	# Soft bodies: a diver inside a creature is pushed out of it.
	var sh := z.find_children("*", "ReefShark", true, false)
	var body_node: Node3D = sh[0] if not sh.is_empty() else null
	if body_node == null:
		for b in get_tree().get_nodes_in_group("bodies"):
			body_node = b
			break
	if body_node:
		var bp: Vector3 = body_node.global_position
		var push := Bodies.push_for(d, bp + Vector3(0.05, 0.05, 0.0), 1.0 / 60.0)
		check(push.length() > 0.01, "a diver swimming into a creature is pushed off it (%.3f)" % push.length())
	# Loot bag: valuables go in it, it weighs, it travels with the diver.
	var bags := z.get_children().filter(func(n: Node) -> bool: return n is Pickup and (n as Pickup).kind == "lootbag")
	check(bags.size() >= 2, "loot bags wait on the boat and in the safe room (%d)" % bags.size())
	var inv_keep := d.inventory.duplicate(true)
	for j in Diver.SLOTS:
		d.inventory[j] = {"kind": "", "n": 0}
	d.bag = []
	var bag_w0 := d.load_weight()
	d.receive_item("lootbag", ["coin", "pearl"])
	d.add_item("relic")
	check(d.has_bag() and d.bag.size() == 3 and d.item_count("relic") == 0, "valuables go into the loot bag (%d)" % d.bag.size())
	check(not d.can_take("lootbag"), "one loot bag per diver")
	check(d.load_weight() > bag_w0 + 2.5, "the bag and its contents weigh (%.1f)" % d.load_weight())
	var cs := d.carry_state()
	check((cs.bag as Array).size() == 3, "the bag goes down to the next zone with its diver")
	# A heavy load tires a diver: stamina falls faster while sprinting.
	for j in Diver.SLOTS:
		if d.inventory[j].kind == "":
			d.inventory[j] = {"kind": "oxygen", "n": 3}
	var laden := clampf(d.load_weight() / Diver.LOAD_FULL, 0.0, 1.5)
	check(laden > 1.0, "full slots and a bag make a heavy load (%.2f)" % laden)
	for j in Diver.SLOTS:
		d.inventory[j] = {"kind": "", "n": 0}
	d.bag = []
	for j in Diver.SLOTS:
		d.inventory[j] = inv_keep[j]
	check(z.get_children().filter(func(n: Node) -> bool: return n is LootCrate and (n as LootCrate).contents.filter(func(k: Variant) -> bool: return Pickup.valuable(str(k))).size() > Zone.MAX_VALUABLES).is_empty(),
			"no crate holds more than %d valuables" % Zone.MAX_VALUABLES)
	# v0.34: every vitals display has a name and draws without errors; the
	# boat carries its dressing; the shore has grass.
	var en_loc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://locale/en.json"))
	var hu_loc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://locale/hu.json"))
	check(Options.HUD_STYLES.all(func(h: String) -> bool: return en_loc.has("hud_style_" + h) and hu_loc.has("hud_style_" + h)),
			"%d vitals displays, each named in both languages" % Options.HUD_STYLES.size())
	var keep_style := Options.hud_style()
	for h: String in Options.HUD_STYLES:
		GameState.settings["hud_style"] = h
		await get_tree().process_frame
	GameState.settings["hud_style"] = keep_style
	check(Options.hud_style() == keep_style, "vitals display cycles back")
	if z.boat_node:
		check(z.boat_node.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D).size() >= 4, "the dive boat carries its dressing")
	# v0.35: schools wear scales; suits are neoprene with colour panels.
	var skin_schools := z.find_children("*", "FishSchool", true, false)
	if not skin_schools.is_empty():
		var sm := (skin_schools[0] as GeometryInstance3D).material_override as ShaderMaterial
		check(sm != null and int(sm.get_shader_parameter("skin")) == 1, "fish schools have scaled skin")
	check(DiverParts._neo(Color(1, 0.4, 0.1)).get_luminance() < 0.25, "wetsuits are mostly dark neoprene")
	# v0.36: wreck steel carries rust streaks; coins are struck.
	check(float(Wrecks.material().get_shader_parameter("streaks")) > 0.0, "wreck steel has rust streaks")
	check(Pickup.coin_material().normal_texture != null, "coins have a struck relief")
	# v0.37: stereo Ogg music and a sound bed for every world; per-world ground.
	for w in ["reef", "wrecks", "mine", "abyss", "city", "kelp", "ice", "lumen", "rift", "caldera", "lake", "temple"]:
		check(ResourceLoader.exists("res://assets/audio/bed_%s.ogg" % w), "sound bed for " + w)
	check(ResourceLoader.exists(Sfx.music_path("music_temple")), "music is Ogg")
	check(Zone.TERRAIN_SETS.has("ice") and Zone.TERRAIN_SETS.has("rift"), "worlds have their own ground")
	# A dropped heavy item sinks; a light one hovers.
	var sinker := Pickup.new()
	sinker.kind = "oxygen"
	z.add_child(sinker)
	var drop_at := d.global_position + Vector3(0, 2.5, 0)
	sinker.global_position = drop_at
	sinker.settle()
	var hoverer := Pickup.new()
	hoverer.kind = "flare"
	z.add_child(hoverer)
	hoverer.global_position = drop_at + Vector3(0.6, 0, 0)
	hoverer.settle()
	await wait(1.5)
	check(sinker.global_position.y < drop_at.y - 0.5, "a dropped tank sinks (%.2f m)" % (drop_at.y - sinker.global_position.y))
	check(absf(hoverer.global_position.y - drop_at.y) < 0.3, "a flare hovers where it was let go (%.2f m)" % (drop_at.y - hoverer.global_position.y))
	sinker.queue_free()
	hoverer.queue_free()
	# Plants give way: the local diver's position is fed to the sway shader.
	Plants.update(get_tree(), 0.5)
	var slot := get_tree().get_nodes_in_group("divers").find(d)
	check(slot >= 0 and Plants._pos[slot].distance_to(d.global_position) < 2.0 and Plants._r[slot] > 0.1, "plants bend away from the diver")

	# Pickup interaction (away from the crate's own drops).
	d.global_position += crate.global_basis * Vector3(0, 1.5, 4.0)
	d.velocity = Vector3.ZERO
	var pu := Pickup.new()
	pu.kind = "battery"
	pu.name = "TestPickup"
	z.add_child(pu)
	pu.global_position = d.global_position + Vector3(0, 0, -1.0)
	await wait(0.2)
	var before: int = d.item_count("battery")
	check(d.focus == pu, "pickup is focused when in reach")
	var outlined := pu.find_children("*", "MeshInstance3D", true, false).any(func(m: MeshInstance3D) -> bool: return m.material_overlay != null)
	if not outlined:
		print("    outline: focus %s outlined %s dist %.2f meshes %d" % [d.focus, d._outlined,
				pu.global_position.distance_to(d.global_position), pu.find_children("*", "MeshInstance3D", true, false).size()])
	check(outlined, "the item in reach is outlined")
	if d.focus:
		d.focus.interact(d)
	check(d.item_count("battery") == before + 1, "pickup goes into the inventory")
	d.battery = 10.0
	d.use_item("battery")
	check(d.battery == 100.0, "using a battery recharges the flashlight")

	# Inventory: 5 slots, stacks of 3 (relics do not stack).
	for i in Diver.SLOTS:
		d.inventory[i] = {"kind": "", "n": 0}
	for i in 4:
		d.add_item("oxygen")
	check(d.inventory[0].n == 3 and d.inventory[1].kind == "oxygen" and d.inventory[1].n == 1,
			"stackable items stack to three")
	d.add_item("relic")
	d.add_item("relic")
	check(d.inventory[2].kind == "relic" and d.inventory[3].kind == "relic", "relics take a slot each")
	d.add_item("medkit")
	check(not d.can_take("battery") and d.can_take("oxygen"), "a full bag only takes items that fit a stack")
	check(not d.add_item("battery"), "nothing is added to a full bag")
	# Number keys only take the item out; E uses it, after its animation.
	d.oxygen = 50.0
	d.select_slot(0, true)
	check(d.held and d.selected_slot == 0, "a number key takes the item out")
	d.begin_use(0)
	await wait(0.2)
	check(d.using == "oxygen" and d.item_count("oxygen") == 4, "using plays an animation before it takes effect")
	await wait(1.6)
	check(d.using == "" and d.item_count("oxygen") == 3 and d.oxygen > 90.0, "the item takes effect and is used up")
	d.select_slot(0, false)
	check(not d.held, "the same key puts it away")
	check(Pickup.new().get_prompt() == Loc.t("item_oxygen"), "aiming at an item shows only its name")
	var money_before := d.money
	d._bank_valuables()
	check(d.money == money_before + 120 and d.item_count("relic") == 0, "treasure is banked in a safe room")
	var tex: Texture2D = dv.hud._icons.icon("relic")
	check(tex != null, "inventory icons are rendered")

	# Sonar map: reveals only explored water.
	var dm: DiveMap = dv.hud._map
	check(dm != null, "the HUD has a sonar map")
	var vp_size := dm.get_viewport_rect().size
	check(dm.size.is_equal_approx(vp_size) and dm._rect.size.x > 0.0, "the sonar map fills the screen (%s of %s)" % [dm.size, vp_size])
	if dm:
		var before_px := dm._shown.get_pixelv(dm._to_px(z.route_point(0.75))).a
		d.global_position = z.route_point(0.75)
		dm._timer = 0.0
		dm.track(0.0)
		check(before_px < 0.5 and dm._shown.get_pixelv(dm._to_px(z.route_point(0.75))).a > 0.5,
				"the sonar map charts where a diver has been")
		d.global_position = z.safe_room.to_global(Vector3(0, 4.5, -4))
		await wait(0.3)

	# Localization.
	Loc.set_language("hu")
	check(Loc.t("bar_oxygen") == "Oxigén", "Hungarian text loads")
	Loc.set_language("en")
	check(Loc.t("bar_oxygen") == "Oxygen", "English text loads")

	# Exit hatch: locked until the power cells are installed.
	for i in Diver.SLOTS:
		d.inventory[i] = {"kind": "", "n": 0}
	z.exit_reached.emit(d)
	await wait(0.2)
	check(not dv.finished and dv.cells_in == 0, "the hatch stays shut without power")
	check(z.veil != null and not z.veil.is_lifted, "silt veils the way down")
	for i in Zone.CELLS_NEEDED:
		d.add_item("cell")
	check(d.item_count("cell") == Zone.CELLS_NEEDED and d.inventory[1].kind == "", "power cells stack in one slot")
	z.exit_reached.emit(d)
	await wait(0.2)
	check(dv.cells_in == Zone.CELLS_NEEDED and d.item_count("cell") == 0, "carried power cells are installed")
	check(z.veil.is_lifted, "powering the hatch clears the silt over the way down")
	await wait(3.6)
	var door: Node3D = z.exit_hatch.get_node("Door")
	check(door.rotation.y < -0.1, "the powered hatch spins its wheel and cracks open (%.2f)" % door.rotation.y)
	z.exit_reached.emit(d)
	await wait(0.2)
	check(dv.finished, "exit hatch completes the zone (whole team in the safe room)")
	check(z.exit_hatch.is_open(), "finishing the zone swings the hatch wide")
	get_tree().paused = false
	dv.finished = false
	dv.hud._close_pause()

	# Drowning.
	var died := [false]
	d.died.connect(func(_c: String) -> void: died[0] = true)
	d.global_position = open_p
	d.oxygen = 0.0
	d.health = 10.0
	await wait(2.0)
	check(died[0] and d.dead, "running out of oxygen drowns the diver")
	check(z.get_children().any(func(n: Node) -> bool: return n is Remains), "remains are left where the diver died")
	check(d.total_items() == 0, "the fallen diver's items scatter")
	check(not d.ghost.visible and not d.fps_view, "a fallen diver watches as a spirit (orbit camera)")
	var pod: ReviveStation = z.revive_station
	check(pod != null and z.safe_room.contains(pod.spawn_point(0)), "the safe room has a recall pod")
	d.net_revive("Test", pod.spawn_point(0))
	await wait(0.2)
	check(not d.dead and d.fps_view and d.oxygen >= 99.0, "the recall pod brings a diver back in first person")
	await wait(0.3)
	check(dv.wiped, "solo death counts as a team wipe")
	var tr: Dictionary = DepthGraph.tracks(GameState.run_log)[0] if not GameState.run_log.divers.is_empty() else {}
	check(not tr.is_empty() and tr.pts.size() >= 2 and tr.deaths.size() >= 1,
			"the run log has the diver's depth track and death (%d pts)" % (tr.pts.size() if tr else 0))
	var graphs := dv.hud._overlay_box.get_children().filter(func(c) -> bool: return c is DepthGraph)
	check(graphs.size() == 1, "the team-lost screen shows the depth graph")
	var texts: Array = dv.hud._overlay_box.get_children().filter(func(c) -> bool: return c is Button).map(func(c) -> String: return (c as Button).text)
	check(Loc.t("btn_new_lobby") in texts and not Loc.t("btn_retry") in texts and not Loc.t("btn_new_dive") in texts,
			"a lost team can only start over from the lobby")
	main.leave_to_menu()
	await wait(0.5)
	check(main.dive == null and main.menu.visible, "leaving returns to the main menu")

	# Zone 2: complete Zone 1 and go down with the bag.
	Net.start_solo()
	main._begin(main._new_data(4242, 1, Biome.CLASSIC))
	await wait(1.0)
	dv = main.dive
	d = dv.local_diver
	var eels := dv.zone.find_children("*", "Moray", true, false)
	if eels.size() >= 2:
		var e0: Moray = eels[0]
		var f0 := -e0.global_transform.basis.z
		d.health = 100.0
		d.global_position = e0.global_position + f0 * 1.6
		d.velocity = Vector3.ZERO
		await wait(0.2)
		var hp0 := d.health
		d.global_position = e0.global_position + f0 * 12.0 + Vector3(0, 4, 0)
		await wait(1.0)
		check(hp0 >= 100.0 and d.health >= 100.0 and e0._cooldown > 0.0, "a moray draws back before it strikes, and a quick diver gets away")
		var e1: Moray = eels[1]
		var f1 := -e1.global_transform.basis.z
		for i in 12:
			d.global_position = e1.global_position + f1 * 1.6
			d.velocity = Vector3.ZERO
			await wait(0.1)
		check(d.health < 100.0, "a moray bites a diver who stays (%.0f)" % d.health)
		d.health = 100.0
	for i in Diver.SLOTS:
		d.inventory[i] = {"kind": "", "n": 0}
	d.add_item("battery")
	d.add_item("cell")
	dv._rpc_zone_complete()
	await wait(0.2)
	check(dv.hud._overlay_kind == "complete", "the zone-complete screen opens")
	get_tree().paused = false
	main.host_next_zone()
	await wait(1.5)
	dv = main.dive
	d = dv.local_diver
	z = dv.zone
	check(z.zone_index == 2 and dv.data.get("zone") == 2, "the hatch leads down to Zone 2")
	check(d.item_count("battery") == 1 and d.item_count("cell") == 0, "the bag comes along (power cells stay behind)")
	check(d.underwater and d.global_position.y < -55.0, "Zone 2 starts deep under water at the drop cage")
	check(main._descent != null and is_instance_valid(main._descent), "going deeper plays the descent")
	var octos: Array = z.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is Octopus)
	var sharks: Array = z.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is ReefShark)
	check(octos.size() > 0 and sharks.size() > 0, "the wrecks have octopuses and reef sharks (%d, %d)" % [octos.size(), sharks.size()])
	if octos.size() > 0:
		var oc: Octopus = octos[0]
		var keep_at := d.global_position
		d.global_position = oc.global_position + Vector3(1.0, 0.6, 0)
		await wait(0.3)
		check(oc._state == 2, "an octopus inks and jets away from a diver")
		d.global_position = keep_at
	var schools: Array = z.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is FishSchool and not n.tame)
	if schools.size() > 0:
		var fs: FishSchool = schools[0]
		fs._alarm = 0.0
		SeaLife.disturb(get_tree(), fs.global_position + Vector3(2, 0, 0), 10.0)
		check(fs._alarm > 0.5 and fs._shy.length() > 1.0, "a loud event nearby startles a fish school")
	Sfx._threat = 0.0
	d.take_damage(1.0)
	check(Sfx._threat > 0.5, "getting hurt raises the tension layer")
	# Teammate features: callouts, handing over and treating.
	var heard: int = dv.callouts_heard
	dv.send_callout("help")
	check(dv.callouts_heard == heard + 1 and d.help_t > 0.0 and d.distress() == "help" and d.rig.gesture > 0.0,
			"a call for help is heard, flags the caller and raises an arm")
	check(CalloutWheel.slice_at(Vector2(0, -100)) == 0 and CalloutWheel.slice_at(Vector2(100, 0)) == 2
			and CalloutWheel.slice_at(Vector2(5, 5)) == -1, "the callout wheel picks the slice it points at")
	d.help_t = 0.0
	var flares_before := d.item_count("flare")
	d.net_gift("flare", "Tester")
	check(d.item_count("flare") == flares_before + 1 or d.total_items() >= Diver.SLOTS * 3, "a teammate's item lands in the bag")
	d.health = 40.0
	check(d.needs("medkit") and not d.needs("battery"), "a hurt diver needs a medkit")
	d.net_treat("medkit", "Tester")
	check(d.health >= 89.0, "a teammate's medkit heals (%.0f)" % d.health)
	# New kit: stim shot, hand sonar, light stick.
	d.add_item("stim")
	d.stamina = 10.0
	d.exhausted = true
	d.use_item("stim")
	check(d.stamina >= 99.0 and not d.exhausted and d.stim_t > 0.0, "a stim shot restores stamina")
	d.add_item("seeker")
	d.use_item("seeker")
	check(d.seek_t > 0.0 and d.item_count("seeker") == 0, "the hand sonar pings (%d contacts)" % d.seek_hits.size())
	d.add_item("chemlight")
	d.use_item("chemlight")
	await wait(0.3)
	check(z.find_children("*", "ChemLight", true, false).size() > 0, "a light stick drops and glows")
	# Air stations stand where the air is far apart; one refills the tank.
	if z.air_stations.size() > 0:
		var keep2 := d.global_position
		var st: Node3D = z.air_stations[0]
		d.global_position = st.global_position + Vector3(1.6, 1.0, 0)
		d.oxygen = 50.0
		await wait(1.0)
		check(d.oxygen > 52.0, "an air station refills the tank (%.0f)" % d.oxygen)
		d.global_position = keep2
	var stretch := 0.0
	for sk: Dictionary in AirBudget.stretches(z):
		stretch = maxf(stretch, float(sk.length))
	check(stretch <= 420.0, "no stretch of the way without air is too long (%.0f m, %d stations)" % [stretch, z.air_stations.size()])
	check(z.arrival_beacon != null and not z.arrival_beacon.on and dv.atmosphere.murk >= 0.99, "silt hides Zone 2 until the arrival buoy is on")
	check(z.arrival_beacon != null and z.arrival_beacon.global_position.distance_to(z.supply_crate.global_position) < 2.5, "the buoy stands by the supply case")
	check(z.arrival_beacon != null and z.arrival_beacon.get_prompt() != "", "the buoy can be switched on")
	if z.arrival_beacon:
		z.arrival_beacon.interact(d)
		await wait(4.0)
		check(z.arrival_beacon.on and dv.data.get("beacon_on", false) and dv.snapshot().get("beacon_on", false), "switching the buoy on is shared and kept for late joiners")
		check(dv.atmosphere.murk < 0.9, "the silt settles once the buoy is on (%.2f)" % dv.atmosphere.murk)
	check(not z.use_day_cycle and not dv.atmosphere.use_day_cycle, "Zone 2 has no day cycle")
	check(z.pockets.size() == 4, "Zone 2 has an air pocket, a diving bell, an air bell and a safe room")
	check(z.cell_spots.size() == Zone.CELLS_NEEDED + Zone.CELL_SPARES, "power cells are hidden in Zone 2")
	check(z.find_children("FreighterBow", "", true, false).size() == 1 and z.find_children("FreighterStern", "", true, false).size() == 1,
			"the broken freighter lies in the graveyard")
	check(z.find_children("Ferry", "", true, false).size() == 1, "the ferry wreck is there")
	var containers := z.find_children("*", "StaticBody3D", true, false).filter(func(n: Node) -> bool: return n.has_meta("container")).size()
	check(containers >= 12, "shipping containers lie along the terraces (%d)" % containers)
	var crates2 := z.find_children("*", "LootCrate", true, false).size()
	check(crates2 >= 25, "Zone 2 has loot crates (%d)" % crates2)
	var seep: Vector2 = z.layout.basin("coral_garden").c
	var sp := Vector3(seep.x, z.floor_height(seep.x, seep.y) + 2.0, seep.y)
	check(z.water_temperature_at(sp) < 4.0 and z.water_temperature_at(z.route_point(0.3)) > 7.0, "the cold seep is near freezing")
	var fc2: Vector2 = z.layout.basin("cenote").c
	check(z.floor_height(fc2.x, fc2.y) < -100.0, "Zone 2 goes below 100 m")
	d.global_position = z.route_point(0.3)
	d.strain = 0.0
	await wait(1.0)
	check(d.strain < 5.0, "no pressure strain right away at Zone 2 depths")
	dv._rpc_zone_complete()
	await wait(0.2)
	check(dv.hud._overlay_kind == "complete", "Zone 2 can be completed")
	get_tree().paused = false
	# Zone 3: down the hatch again.
	main.host_next_zone()
	await wait(1.5)
	dv = main.dive
	d = dv.local_diver
	z = dv.zone
	check(z.zone_index == 3 and dv.data.get("zone") == 3, "Zone 2's hatch leads down to Zone 3")
	check(d.underwater and d.global_position.y < -120.0, "Zone 3 starts deep in the mine at the lift")
	check(z.pockets.size() == 4, "Zone 3 has an air pocket, a rescue bell, an air bell and a safe room")
	check(z.cell_spots.size() == Zone.CELLS_NEEDED + Zone.CELL_SPARES, "power cells are hidden in Zone 3")
	check(z.find_children("MineLift", "", true, false).size() == 1, "the mine lift is at the start")
	var crates3 := z.find_children("*", "LootCrate", true, false).size()
	check(crates3 >= 25, "Zone 3 has loot crates (%d)" % crates3)
	# A closed cave: a roof everywhere over the route, low in the passages.
	var roofed := 0
	var low := 0
	for k in 20:
		var rp := z.route_point(k / 19.0 * 0.5)
		var rh := z.roof_height(rp.x, rp.z)
		if rh < INF:
			roofed += 1
			if rh - z.floor_height(rp.x, rp.z) < 30.0:
				low += 1
	check(roofed == 20 and low >= 15, "Zone 3 is roofed over, with low passages (%d/%d)" % [roofed, low])
	for pk3 in z.pockets:
		var top: float = pk3.global_position.y + pk3.height + 1.0
		if z.roof_height(pk3.global_position.x, pk3.global_position.z) < top:
			check(false, "the roof clears the air pocket %s" % pk3.name)
	var spring: Vector2 = z.layout.basin("coral_garden").c
	var wp := Vector3(spring.x, z.floor_height(spring.x, spring.y) + 2.0, spring.y)
	check(z.water_temperature_at(wp) > 15.0 and z.water_temperature_at(z.route_point(0.3)) < 7.0, "the warm springs are warm in the cold mine")
	check(z.silt != null, "Zone 3 has stirrable silt")
	var sp3 := z.route_point(0.2)
	d.global_position = Vector3(sp3.x, z.floor_height(sp3.x, sp3.z) + 1.0, sp3.z)
	d.sprinting = true
	await wait(1.2)
	d.sprinting = false
	check(z.silt.density_at(d.global_position) > 0.15, "racing along the floor stirs up silt (%.2f)" % z.silt.density_at(d.global_position))
	var fc3: Vector2 = z.layout.basin("cenote").c
	check(z.floor_height(fc3.x, fc3.y) < -180.0, "Zone 3 goes below 180 m")
	dv._rpc_zone_complete()
	await wait(0.2)
	check(dv.hud._overlay_kind == "complete", "Zone 3 can be completed")
	get_tree().paused = false
	# Zone 4: down once more.
	main.host_next_zone()
	await wait(1.5)
	dv = main.dive
	d = dv.local_diver
	z = dv.zone
	check(z.zone_index == 4 and dv.data.get("zone") == 4, "Zone 3's hatch leads down to Zone 4")
	check(z.find_children("*", "", true, false).any(func(n: Node) -> bool: return n is TorchSwarm), "small fish come to the torch in the abyss")
	check(d.underwater and d.global_position.y < -190.0, "Zone 4 starts in the abyss at the descent sphere")
	check(z.pockets.size() == 4, "Zone 4 has an air pocket, a diving bell, an air bell and a safe room")
	check(z.cell_spots.size() == Zone.CELLS_NEEDED + Zone.CELL_SPARES, "power cells are hidden in Zone 4")
	check(z.find_children("DescentSphere", "", true, false).size() == 1 and z.find_children("LostSub", "", true, false).size() == 1,
			"the descent sphere and the lost submersible are there")
	var vents := z.find_children("*", "ThermalVent", true, false)
	check(vents.size() >= 8, "black smokers stand in the vent fields (%d)" % vents.size())
	check(z.find_children("*", "Leviathan", true, false).size() >= 1, "something huge circles over the plain")
	var lev: Leviathan = z.find_children("*", "Leviathan", true, false)[0]
	var w0 := WorldBuilder.clock(get_tree()) / lev.period * TAU
	lev.phase = (PI / 2.0 - 0.5 * w0) / 1.5  # a low pass right now
	var shook := false
	for i in 10:
		var lp: Array = lev.pose(WorldBuilder.clock(get_tree()))
		d.global_position = (lp[0] as Vector3) + Vector3(0, -8.0, 0)
		d.velocity = Vector3.ZERO
		await wait(0.05)
		shook = shook or d.velocity.length() > 0.05
	check(shook, "the leviathan's wake shoves a diver on a low pass")
	var mimics := z.find_children("*", "LootCrate", true, false).filter(func(n: Node) -> bool: return n.mimic)
	check(mimics.size() >= 1, "some strongboxes are mimics (%d)" % mimics.size())
	var v0: ThermalVent = vents[0]
	d.health = 100.0
	d.global_position = v0.global_position + Vector3(0, v0.height + 2.0, 0)
	await wait(1.2)
	check(d.health < 100.0, "a vent plume scalds (%.0f)" % d.health)
	d.health = 100.0
	if not mimics.is_empty():
		var mc: LootCrate = mimics[0]
		d.global_position = mc.global_transform * Vector3(0, 0.8, 1.2)
		d.velocity = Vector3.ZERO
		dv.request_open_crate(mc.name)
		await wait(1.0)
		check(d.health < 100.0, "a mimic bites whoever opens it (%.0f)" % d.health)
		d.health = 100.0
	check(z.water_temperature_at(z.route_point(0.3)) < 4.5, "the abyss is near freezing")
	d.global_position = z.route_point(0.45)
	d.strain = 0.0
	await wait(2.0)
	check(d.strain > 0.0, "pressure strain builds in the abyss")
	dv._rpc_zone_complete()
	await wait(0.2)
	check(dv.hud._overlay_kind == "complete", "Zone 4 can be completed")
	get_tree().paused = false
	# Zone 5: the lost city, and the end of the dive.
	main.host_next_zone()
	await wait(1.5)
	dv = main.dive
	d = dv.local_diver
	z = dv.zone
	check(z.zone_index == 5 and dv.data.get("zone") == 5, "Zone 4's hatch leads down to Zone 5")
	check(d.underwater and d.global_position.y < -260.0, "Zone 5 starts in the lost city below the gate")
	check(z.pockets.size() == 4, "Zone 5 has an air pocket, a diving bell, an air bell and a safe room")
	check(z.cell_spots.size() == Zone.CELLS_NEEDED + Zone.CELL_SPARES, "power cells are hidden in Zone 5")
	var sentinels := z.find_children("*", "Sentinel", true, false)
	var traps := z.find_children("*", "GlyphTrap", true, false)
	var pillars := z.find_children("*", "ShiftingPillar", true, false)
	check(sentinels.size() >= 3, "sentinels watch the Grand Avenue (%d)" % sentinels.size())
	check(traps.size() >= 10, "glyph plates guard the garden and the temple (%d)" % traps.size())
	check(pillars.size() >= 10, "the Hall of Pillars moves (%d)" % pillars.size())
	check(z.veil != null and z.veil.final, "the Core sleeps under the silt in the vault")
	var sp0: ShiftingPillar = pillars[0]
	var py := sp0.global_position.y
	var moved := await wait_for(func() -> bool: return absf(sp0.global_position.y - py) > 0.05, 8.0)
	check(moved, "a shifting pillar sinks or rises")
	var sen: Sentinel = sentinels[0]
	sen.sweep = 0.0
	await wait(1.0)
	d.health = 100.0
	d.global_position = sen._head.global_transform * Vector3(0, -0.3, 6.0)
	d.velocity = Vector3.ZERO
	await wait(1.8)
	check(d.health < 100.0, "a sentinel strikes a diver in its gaze (%.0f)" % d.health)
	await wait(3.6)
	var sfl := Flare.new()
	z.add_child(sfl)
	sfl.global_position = sen._head.global_transform * Vector3(0, -0.3, 8.0)
	sfl.freeze = true
	await wait(0.2)
	d.health = 100.0
	for i in 15:
		d.global_position = sen._head.global_transform * Vector3(0, -0.3, 6.0)
		d.velocity = Vector3.ZERO
		await wait(0.1)
	check(d.health >= 100.0 and sen._decoy > 0.0, "a flare draws a sentinel's gaze (%.0f)" % d.health)
	sfl.queue_free()
	var gt: GlyphTrap = traps[traps.size() - 1]
	d.health = 100.0
	d.global_position = gt.global_position + Vector3(0.3, 1.2, 0.2)
	var burst := false
	for i in 40:
		await wait(0.2)
		d.global_position = gt.global_position + Vector3(0.3, 1.2, 0.2)
		if d.health < 100.0:
			burst = true
			break
	check(burst, "a glyph plate bursts under a diver")
	d.health = 100.0
	dv._rpc_set_cells(Zone.CELLS_NEEDED)
	await wait(0.5)
	check(z.veil.is_lifted, "powering the vault wakes the Core")
	dv._rpc_zone_complete()
	await wait(0.2)
	check(dv.hud._overlay_kind == "complete", "the dive ends at the Core")
	check(String(GameState.profile.get("endings", "")).contains(dv.ending_id()), "the ending is recorded (%s)" % GameState.profile.get("endings", ""))
	get_tree().paused = false
	main.leave_to_menu()
	await wait(0.5)

	await _worlds()
	print("\n%d failure(s)" % failures)
	get_tree().quit(1 if failures > 0 else 0)


## The second world of every stage builds, plays its own music and its own
## hazards work; the Caldera Heart climbs.
func _worlds() -> void:
	var r1 := Biome.roll(777)
	check(Biome.roll(777) == r1 and Biome.of(2, r1) in Biome.STAGES[2], "the route is rolled from the seed (%s)" % r1)
	check(Biome.roll(777, {"3": "ice"})[3] == "ice" and Biome.of(5, {4: "rift"}) == "caldera", "the host's picks fix a stage; the caldera follows the rift")
	check(Biome.of(5, {4: "lake"}) == "temple" and Biome.of(5, {4: "abyss"}) == "city", "the temple follows the lake, the city the abyss")
	for w in ["kelp", "ice", "rift", "caldera", "lake", "temple"]:
		var st := Biome.stage_of(w)
		var route := {2: "kelp", 3: "ice", 4: Biome.lead_in(w) if st == 5 else ("lake" if w == "lake" else "rift")}
		Net.start_solo()
		main._begin(main._new_data(5151, st, route))
		await wait(1.0)
		var dv: Dive = main.dive
		var d: Diver = dv.local_diver
		var z: Zone = dv.zone
		check(z.biome == w and z.world != null and z.zone_index == st, "stage %d builds the %s world" % [st, w])
		check(Sfx._music_name == "music_" + w, "the %s has its own music (%s)" % [w, Sfx._music_name])
		d.health = 100.0
		match w:
			"kelp":
				check(z.get_node_or_null("Hazards/Swell") != null, "the swell sweeps the kelp forest")
				var pods := z.find_children("*", "GasPod", true, false)
				check(pods.size() > 5 and z.find_children("*", "StingerPatch", true, false).size() > 5, "gas pods and fire anemones grow there")
				var gp: GasPod = pods[0]
				d.global_position = gp.global_position + Vector3(1.2, 1.0, 0)
				d.velocity = Vector3.ZERO
				await wait(1.6)
				check(d.health < 100.0, "a gas pod bursts next to a diver (%.0f)" % d.health)
				check(SurgeSwell.from_key(Vector3(1, 0, 0)) == "w" and SurgeSwell.from_key(Vector3(0, 0, 1)) == "n", "the swell says where it comes from")
				# A chain: a pod with a ready neighbour, set off with the diver far away.
				var pair: Array = []
				for a in pods:
					for b in pods:
						if a != b and (a as GasPod).is_ready() and (b as GasPod).is_ready() and (a as Node3D).global_position.distance_to((b as Node3D).global_position) < GasPod.BLAST * 0.8:
							pair = [a, b]
							break
					if not pair.is_empty():
						break
				d.global_position = z.route_point(0.95) + Vector3(0, 3, 0)
				if not pair.is_empty():
					(pair[0] as GasPod).ignite()
					await wait(2.5)
					check(not (pair[1] as GasPod).is_ready(), "a bursting pod sets off its neighbour")
				var lone: GasPod = null
				for pp in pods:
					if (pp as GasPod).is_ready() and (pp as Node3D).global_position.distance_to(d.global_position) > 20.0:
						lone = pp
						break
				if lone:
					var fl := Flare.new()
					z.add_child(fl)
					fl.global_position = lone.global_position + Vector3(0.6, 1.0, 0)
					await wait(1.5)
					check(not lone.is_ready(), "a flare sets off a gas pod from a distance")
					fl.queue_free()
			"ice":
				check(z.water_temperature_at(z.route_point(0.4)) < 1.0, "the trench is below freezing")
				var brs := z.find_children("*", "Brinicle", true, false)
				check(brs.size() > 3 and z.find_children("*", "IcicleFall", true, false).size() > 5, "brinicles and icicles hang from the ice")
				var br: Brinicle = brs[0]
				d.warmth = 100.0
				for i in 6:
					d.global_position = br.global_position + Vector3(0.9, 2.0, 0)
					d.velocity = Vector3.ZERO
					await wait(0.15)
				check(d.warmth < 90.0 and d.health < 100.0, "a brinicle freezes a diver (warmth %.0f)" % d.warmth)
				var ics := z.find_children("*", "IcicleFall", true, false)
				var ipair: Array = []
				for a in ics:
					for b in ics:
						if a != b and (a as IcicleFall).is_hanging() and (b as IcicleFall).is_hanging() and (a as Node3D).global_position.distance_to((b as Node3D).global_position) < IcicleFall.CHAIN_R * 0.8:
							ipair = [a, b]
							break
					if not ipair.is_empty():
						break
				check(not ipair.is_empty(), "icicles hang in clusters")
				if not ipair.is_empty():
					d.global_position = z.route_point(0.95) + Vector3(0, 3, 0)
					(ipair[0] as IcicleFall).crack()
					await wait(0.3)
					check((ipair[0] as IcicleFall)._ring.visible, "a cracking icicle marks where it will land")
					await wait(5.0)
					check(not (ipair[1] as IcicleFall).is_hanging(), "a shattering icicle shakes its neighbour loose")
				var seep: Dictionary = {}
				for cs in z.cold_spots:
					if float(cs.temp) > 30.0:
						seep = cs
				check(not seep.is_empty(), "warm seeps in the trench")
				if not seep.is_empty():
					d.warmth = 40.0
					for i in 8:
						d.global_position = seep.c
						d.velocity = Vector3.ZERO
						await wait(0.15)
					check(d.warmth > 45.0, "a warm seep warms a diver up (%.0f)" % d.warmth)
			"rift":
				var gs := z.find_children("*", "Geyser", true, false)
				check(gs.size() > 2 and z.find_children("*", "LavaCrack", true, false).size() > 5 and z.find_children("*", "EmberCone", true, false).size() >= 2,
						"geysers, lava cracks and volcanoes in the rift")
				var g: Geyser = gs[0]
				g.phase = g.period - fposmod(WorldBuilder.clock(get_tree()), g.period) - 2.0
				for i in 5:
					d.global_position = g.global_position + Vector3(0, 4.0, 0)
					d.velocity = Vector3.ZERO
					await wait(0.12)
				check(d.health < 100.0, "a geyser blast burns a diver (%.0f)" % d.health)
				var lc: LavaCrack = z.find_children("*", "LavaCrack", true, false)[0]
				var seen := {}
				for i in 11:
					seen[int(lc.breath(i * 1.0)[0])] = true
				check(seen.size() == 3, "a lava seam smoulders, swells and flares")
				var ec: EmberCone = z.find_children("*", "EmberCone", true, false)[0]
				var fire_at := ec.period - EmberCone.FLIGHT - 0.6
				ec._cycle_done = -999
				ec.phase = fire_at - 0.5 - fposmod(WorldBuilder.clock(get_tree()), ec.period)
				await wait(0.3)
				var lit := 0
				for mk in ec._marks:
					lit += 1 if mk.visible else 0
				check(lit == EmberCone.BOMBS, "a volcano marks where its bombs will land (%d)" % lit)
			"caldera":
				var lay := z.layout
				check(lay.basin("cenote").depth < lay.basin("wreck_basin").depth and lay.basin("wreck_basin").depth < lay.basin("lagoon").depth,
						"the caldera climbs (%.0f > %.0f > %.0f m)" % [lay.basin("lagoon").depth, lay.basin("wreck_basin").depth, lay.basin("cenote").depth])
				check(z.veil != null and z.veil.final, "the Core sleeps at the top of the caldera")
			"lake":
				var lakes := z.find_children("*", "BrineLake", true, false)
				check(lakes.size() == 1 and z.find_children("*", "Wisp", true, false).size() > 8 and z.find_children("*", "SinkMud", true, false).size() > 4,
						"the brine lake, wisps and grave silt")
				var lk: BrineLake = lakes[0]
				check(z.floor_height(lk.global_position.x, lk.global_position.z) < lk.surface_y - 1.5, "the brine lies in a bowl (%.1f m deep)" % (lk.surface_y - z.floor_height(lk.global_position.x, lk.global_position.z)))
				for i in 6:
					d.global_position = Vector3(lk.global_position.x + 3.0, lk.surface_y - 1.0, lk.global_position.z)
					d.velocity = Vector3.ZERO
					await wait(0.15)
				check(d.health < 100.0, "the brine burns a diver (%.0f)" % d.health)
				var ws: Wisp = z.find_children("*", "Wisp", true, false)[0]
				d.health = 100.0
				d.set_flashlight(false)
				for i in 4:
					d.global_position = ws.global_position + Vector3(0, -0.4, 0)
					d.velocity = Vector3.ZERO
					await wait(0.1)
				check(d.health < 100.0, "a wisp hurts a diver in the dark (%.0f)" % d.health)
				d.health = 100.0
				var wfl := Flare.new()
				z.add_child(wfl)
				for i in 6:
					wfl.global_position = ws.global_position + Vector3(0, 1.0, 0)
					d.global_position = ws.global_position + Vector3(0, -0.4, 0)
					d.velocity = Vector3.ZERO
					await wait(0.1)
				check(d.health >= 100.0, "a flare keeps the wisps off (%.0f)" % d.health)
				wfl.queue_free()
			"temple":
				check(z.find_children("*", "PendulumBlade", true, false).size() >= 4 and z.find_children("*", "CrusherBlock", true, false).size() >= 2
						and z.find_children("*", "DartWall", true, false).size() >= 2 and z.find_children("*", "SpinBar", true, false).size() == 2,
						"blades, crushers, dart walls and turning bars in the temple")
				check(z.roof_height(z.route_point(0.3).x, z.route_point(0.3).z) < z.route_point(0.3).y + 30.0, "the temple is closed in")
				check(z.veil != null and z.veil.final, "the Core sleeps in the temple's sanctum")
				var pb: PendulumBlade = z.find_children("*", "PendulumBlade", true, false)[0]
				for i in 30:
					var e: Array = pb.edge()
					d.global_position = (e[0] as Vector3).lerp(e[1], 0.5) - Vector3(0, 0.4, 0)
					d.velocity = Vector3.ZERO
					await wait(0.05)
					if d.health < 100.0:
						break
				check(d.health < 100.0, "a pendulum cuts a diver (%.0f)" % d.health)
				var levers := z.find_children("*", "TrapLever", true, false)
				var tied := true
				for b in z.find_children("*", "PendulumBlade", true, false):
					tied = tied and (b as PendulumBlade).lever != null
				for sbar in z.find_children("*", "SpinBar", true, false):
					tied = tied and (sbar as SpinBar).lever != null
				check(levers.size() >= 4 and tied, "warden's levers tie the blades and bars (%d levers)" % levers.size())
				var dw: DartWall = z.find_children("*", "DartWall", true, false)[0]
				var gaps := {}
				for vi in 8:
					gaps[dw.gap_row(vi)] = true
				var g0 := dw.gap_row(3)
				check(gaps.size() >= 3 and not dw.row_hits(DartWall.ROWS[g0], g0) and dw.row_hits(DartWall.ROWS[g0], (g0 + 1) % 4),
						"each dart volley leaves a different row silent (%d gaps)" % gaps.size())
				var plv := pb.lever
				plv.interact(d)
				await wait(0.3)
				var t0 := WorldBuilder.clock(main.get_tree())
				var a0 := pb.get_child(0).rotation.z as float
				await wait(0.5)
				var a1 := pb.get_child(0).rotation.z as float
				check(plv.jammed(WorldBuilder.clock(main.get_tree())) and absf(a1 - a0) < 0.001 and plv.wait_left(t0) > 10.0,
						"a lever jams its blades (%.3f -> %.3f)" % [a0, a1])
				d.health = 100.0
				for i in 10:
					var e2: Array = pb.edge()
					d.global_position = (e2[0] as Vector3).lerp(e2[1], 0.5) - Vector3(0, 0.4, 0)
					d.velocity = Vector3.ZERO
					await wait(0.05)
				check(d.health >= 100.0, "a jammed blade does not cut (%.0f)" % d.health)
				plv.interact(d)
				await wait(0.2)
				check(plv.spans.size() == 1, "a winding lever cannot be pulled again")
		main.leave_to_menu()
		await wait(0.5)
