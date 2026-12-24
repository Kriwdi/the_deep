class_name Dive
extends Node3D
## One running dive: the zone, every diver (1–6), sky/water look, HUD and
## the host-authoritative rules (who gets which item, when the zone is
## complete, team wipe). Lives at /root/Main/Dive on every peer so that RPCs
## find it.

var data := {}  # seed, difficulty, time_of_day, elapsed, taken
var zone: Zone
var atmosphere: Atmosphere
var hud: Hud
var divers_root: Node3D
var local_diver: Diver
var elapsed := 0.0
var finished := false
var lobby := false  # the sunny bay where the team gathers (zone 0)
var wiped := false
var taken: Array = []
var cells_in := 0  # power cells installed in the safe-room hatch (team-wide)
var _spectate: Diver = null  # the teammate a fallen local diver's spirit follows
const LOG_EVERY := 2.0
var _log_next := 0.0
var _banked := false
var _reviving := false
var _remains_count := 0


## Built a step per frame behind the loading screen (Main._launch).
var staged := false
var ready_done := false
signal play_ready


func _ready() -> void:
	add_to_group("dive")
	GameState.dive_seed = int(data.get("seed", 1))
	GameState.session_difficulty = str(data.get("difficulty", "normal"))
	elapsed = float(data.get("elapsed", 0.0))
	taken = data.get("taken", []).duplicate()
	cells_in = int(data.get("cells_in", 0))

	var zi := clampi(int(data.get("zone", 1)), 0, Zone.LAST_ZONE)
	lobby = zi == 0
	zone = Lobby.new() if lobby else Zone.new()
	zone.name = "Zone"
	zone.seed_value = GameState.dive_seed
	zone.zone_index = zi
	GameState.route = data.get("route", {})
	zone.biome = Biome.of(zi, GameState.route) if zi > 0 else "lobby"
	if not lobby:
		zone.staged = staged
	add_child(zone)
	if not lobby and not zone.is_built:
		await zone.built
	if elapsed <= 0.0 and not lobby:  # the lobby keeps the last dive's log for its chart
		GameState.run_log = {"t": 0.0, "zones": [], "divers": {}}
	if not lobby:
		GameState.run_log.zones.append([elapsed, zone.zone_index, zone.biome])
	for k in GameState.run_log.divers:
		GameState.run_log.divers[k].last = null  # new zone, new coordinates
	_log_next = elapsed + 0.5
	for pname in taken:
		var p := zone.get_node_or_null(NodePath(pname))
		if p is LootCrate:
			(p as LootCrate).open(false)  # opened before we joined
		elif p:
			p.free()
	zone.exit_reached.connect(_on_exit_reached)

	atmosphere = Atmosphere.new()
	atmosphere.use_day_cycle = zone.use_day_cycle
	atmosphere.time_of_day = float(data.get("time_of_day", 0.3))
	add_child(atmosphere)

	divers_root = Node3D.new()
	divers_root.name = "Divers"
	add_child(divers_root)
	_sync_divers()
	Net.players_changed.connect(_sync_divers)
	if cells_in >= Zone.CELLS_NEEDED and zone.veil:
		zone.veil.lift(false)
	# The arrival stirs up silt that hides the zone until the team switches
	# on the buoy by the drop cage.
	if zone.arrival_beacon:
		if data.get("beacon_on", false):
			zone.arrival_beacon.switch_on(false)
		else:
			atmosphere.murk = 1.0
	if local_diver and not GameState.carry.is_empty():
		local_diver.apply_carry(GameState.carry)
		GameState.carry = {}

	hud = Hud.new()
	hud.dive = self
	hud.diver = local_diver
	hud.atmosphere = atmosphere
	add_child(hud)

	if not lobby:
		GameState.profile.dives += 1
		GameState.save_profile()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	ready_done = true
	play_ready.emit()


func snapshot() -> Dictionary:
	return {"seed": GameState.dive_seed, "difficulty": GameState.difficulty(),
			"time_of_day": atmosphere.time_of_day, "elapsed": elapsed, "taken": taken,
			"cells_in": cells_in, "zone": zone.zone_index, "route": GameState.route,
			"beacon_on": zone.arrival_beacon != null and zone.arrival_beacon.on}


# ---------------------------------------------------------------- divers

func _sync_divers() -> void:
	var ids := Net.players.keys()
	for d in divers_root.get_children():
		if not d.peer_id in ids:
			if hud:
				hud.show_message(Loc.t("msg_player_left", [d.display_name]))
			if d == _spectate:
				_spectate = null
			d.queue_free()
	for id in ids:
		if divers_root.has_node("D%d" % id):
			continue
		var d := Diver.new()
		d.name = "D%d" % id
		d.peer_id = id
		d.display_name = Net.name_of(id)
		d.suit_color = Net.color_of(id)
		d.zone = zone
		d.set_multiplayer_authority(id)
		divers_root.add_child(d)
		var slot: int = Net.players[id].get("color", 0)
		d.global_position = zone.spawn_point + Vector3(slot % 3 * 1.6, 0, slot / 3 * 1.6)
		d.cam_yaw.rotation.y = zone.spawn_yaw
		if d.is_local:
			local_diver = d
			d.died.connect(_on_local_died)
			d.revived.connect(_on_local_revived)
		elif hud:
			hud.show_message(Loc.t("msg_player_joined", [d.display_name]))


func divers() -> Array:
	if divers_root == null:
		return []
	return divers_root.get_children().filter(func(d: Node) -> bool: return not d.is_queued_for_deletion())


func view_diver() -> Diver:
	return _spectate if _spectate and is_instance_valid(_spectate) else local_diver


# ---------------------------------------------------------------- per frame

func _process(delta: float) -> void:
	if not ready_done:
		return  # still being built behind the loading screen
	if not finished:
		elapsed += delta
		if elapsed >= _log_next and not wiped and not lobby:
			_log_next = elapsed + LOG_EVERY
			sample_log()
	var cam := get_viewport().get_camera_3d()
	if cam:
		atmosphere.update_for(cam.global_position, zone, delta)
	Sfx.update(view_diver(), delta)
	Plants.update(get_tree(), delta)
	if local_diver and local_diver.dead and not wiped:
		if _spectate == null or not is_instance_valid(_spectate) or _spectate.dead:
			_next_spectate()
		local_diver.spectate_target = _spectate
	_check_wipe()


func _check_wipe() -> void:
	if wiped or finished or lobby:
		return
	var all := divers()
	if all.is_empty():
		return
	for d in all:
		if not d.dead:
			return
	sample_log()
	wiped = true
	_bank(false)
	hud.show_team_lost()


func _on_local_died(cause_key: String) -> void:
	_bank(false)
	hud.show_death(cause_key)


func _on_local_revived() -> void:
	_spectate = null
	local_diver.camera.current = true
	hud.hide_death()
	# Coming to in the pod: a flash of its light, the view lifting from the floor.
	hud.flash(Color(0.75, 1.0, 1.0, 0.9), 1.4)
	local_diver.cam_pitch.rotation.x = -0.9
	local_diver.create_tween().tween_property(local_diver.cam_pitch, "rotation:x", 0.0, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## The spirit's own orbit camera stays current; it just moves to the next
## living teammate.
func _next_spectate() -> void:
	var alive := divers().filter(func(d: Diver) -> bool: return not d.dead and d != local_diver)
	if alive.is_empty():
		_spectate = null
		return
	var i := alive.find(_spectate)
	_spectate = alive[(i + 1) % alive.size()]


func _unhandled_input(event: InputEvent) -> void:
	if not ready_done:
		return
	if local_diver and local_diver.dead and not wiped and event is InputEventMouseButton \
			and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_next_spectate()


## Coins are banked when the zone is completed; the deepest point always.
func _bank(completed: bool) -> void:
	var p := GameState.profile
	p.best_depth = maxf(float(p.best_depth), local_diver.max_depth)
	if completed and not _banked:
		_banked = true
		p.coins += local_diver.money
		p.zones_completed += 1
	GameState.save_profile()


# ---------------------------------------------------------------- death and recall

## A diver died here: every peer puts its remains on the floor below.
## A diver marks a spot for the whole team (PingMarker), one at a time each.
func send_ping(peer: int, pos: Vector3) -> void:
	_rpc_ping.rpc(peer, pos)


@rpc("any_peer", "call_local", "reliable")
func _rpc_ping(peer: int, pos: Vector3) -> void:
	var old := get_node_or_null("Ping%d" % peer)
	if old:
		old.name = "PingOld"
		old.queue_free()
	var m := PingMarker.new()
	m.name = "Ping%d" % peer
	m.suit_color = Net.color_of(peer)
	m.who = Net.name_of(peer)
	add_child(m)
	m.global_position = pos
	Sfx.play_at("sonar", pos, -14.0, 2.2, 30.0, 400.0)


## Quick callouts (hold V): a line in everyone's feed with the speaker's
## name, a radio chirp where the speaker is, an arm signal, and for "here"
## and "danger" a mark at the aimed spot. "help" and "air" also flag the
## speaker as in trouble for a while (TeamLayer shows it).
const CALLOUTS := ["follow", "here", "wait", "go", "help", "air", "danger", "thanks"]
var callouts_heard := 0  # tests


func send_callout(id: String) -> void:
	var me := local_diver
	if me == null or me.dead or not id in CALLOUTS:
		return
	var pos := me.global_position
	if id in ["here", "danger"]:
		var from := me.camera.global_position
		var dir := -me.camera.global_transform.basis.z
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * 90.0)
		q.exclude = [me.get_rid()]
		var hit := me.get_world_3d().direct_space_state.intersect_ray(q)
		pos = hit.position - dir * 0.3 if hit else from + dir * 25.0
	_rpc_callout.rpc(me.peer_id, id, pos)


@rpc("any_peer", "call_local", "reliable")
func _rpc_callout(peer: int, id: String, pos: Vector3) -> void:
	if not id in CALLOUTS:
		return
	callouts_heard += 1
	var who: Diver = null
	for d in divers():
		if d.peer_id == peer:
			who = d
	if who == null:
		return
	who.signal_arm()
	if id in ["help", "air"]:
		who.help_t = 20.0
	if hud:
		hud.show_message(Loc.t("callout_line", [who.display_name, Loc.t("callout_" + id)]))
	var at := who.global_position
	if who.is_local:
		Sfx.play("callout", 1.0, -8.0)
	else:
		Sfx.play_at("callout", at, -2.0, 1.0, 12.0, 400.0)
	if id in ["here", "danger"]:
		var old := get_node_or_null("Ping%d" % peer)
		if old:
			old.name = "PingOld"
			old.queue_free()
		var m := PingMarker.new()
		m.name = "Ping%d" % peer
		m.suit_color = Color(1.0, 0.25, 0.2) if id == "danger" else Net.color_of(peer)
		m.who = who.display_name + (" · " + Loc.t("callout_danger") if id == "danger" else "")
		add_child(m)
		m.global_position = pos


func announce_remains(peer: int, pos: Vector3, yaw: float) -> void:
	_rpc_remains.rpc(peer, pos, yaw)


@rpc("any_peer", "call_local", "reliable")
func _rpc_remains(peer: int, pos: Vector3, yaw: float) -> void:
	_remains_count += 1
	var r := Remains.new()
	r.name = "R%d_%d" % [peer, _remains_count]
	r.suit_color = Net.color_of(peer)
	r.display_name = Net.name_of(peer)
	zone.add_child(r)
	r.settle(pos, yaw)


## A living diver started a recall pod: after the charge, the host brings
## every fallen diver back inside it.
func request_revive(station: NodePath, by_name: String) -> void:
	_rpc_request_revive.rpc_id(1, station, by_name)


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_revive(station: NodePath, by_name: String) -> void:
	if not multiplayer.is_server() or _reviving:
		return
	var st := get_node_or_null(station) as ReviveStation
	if st == null:
		return
	_reviving = true
	_rpc_revive_fx.rpc(station)
	await get_tree().create_timer(ReviveStation.CHARGE_TIME, false).timeout
	_reviving = false
	if wiped or not is_instance_valid(st):
		return
	var i := 0
	for d in divers():
		if d.dead:
			d.net_revive.rpc_id(d.peer_id, by_name, st.spawn_point(i))
			_rpc_revived_note.rpc(d.display_name)
			i += 1


@rpc("authority", "call_local", "reliable")
func _rpc_revive_fx(station: NodePath) -> void:
	var st := get_node_or_null(station) as ReviveStation
	if st:
		st.play_charge()


@rpc("authority", "call_local", "reliable")
func _rpc_revived_note(who: String) -> void:
	if hud and local_diver and who != local_diver.display_name:
		hud.show_message(Loc.t("msg_revived_other", [who]))


# ---------------------------------------------------------------- host rules

func request_pickup(pname: String) -> void:
	_rpc_request_pickup.rpc_id(1, pname)


func _sender() -> int:
	var s := multiplayer.get_remote_sender_id()
	return s if s != 0 else multiplayer.get_unique_id()


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_pickup(pname: String) -> void:
	if not multiplayer.is_server():
		return
	var p := zone.get_node_or_null(NodePath(pname)) as Pickup
	if p == null or p.is_queued_for_deletion():
		return
	var kind := p.kind
	var payload := p.payload.duplicate()
	taken.append(pname)
	_rpc_remove_pickup.rpc(pname, _sender())
	_rpc_grant.rpc_id(_sender(), kind, payload)


@rpc("authority", "call_local", "reliable")
func _rpc_remove_pickup(pname: String, taker: int = 0) -> void:
	var p := zone.get_node_or_null(NodePath(pname)) as Pickup
	if p:
		# Every peer sees the item lift and fly into the hands that took it.
		var who := divers_root.get_node_or_null("D%d" % taker) as Node3D
		if who:
			p.fly_to(who)
		p.queue_free()
	if not pname in taken:
		taken.append(pname)


## Opening a crate: the host marks it open everywhere and pops its contents
## out above it as pickups.
## The start pack: a little for everyone, scaled to the team (1–6 divers).
static func supply_for(n: int, zone_i: int) -> Array:
	n = clampi(n, 1, 6)
	var items: Array = []
	for i in n:
		items.append("oxygen")
	for i in (n + 1) / 2:
		items.append("battery" if zone_i >= 2 else "flare")
	if zone_i >= 2:
		for i in (n + 1) / 2:
			items.append("warmth")
	if n >= 3:
		items.append("medkit")
	if zone_i >= 3:
		items.append("chemlight")  # the dark zones: something to mark the way
	# Difficulty: an easier dive packs spare air and a medkit, extreme one
	# oxygen fewer (never none).
	var extra := int(GameState.diff().get("supply", 0))
	if extra > 0:
		for i in extra:
			items.append("oxygen")
		items.append("medkit")
	elif extra < 0 and items.count("oxygen") > 1:
		items.erase("oxygen")
	return items


## A temple lever: the host stamps the jam with its clock so every peer
## stops the same traps for the same seconds.
## Any diver can switch on the arrival buoy; the host broadcasts it once.
func request_beacon() -> void:
	_rpc_request_beacon.rpc_id(1)


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_beacon() -> void:
	if not multiplayer.is_server() or zone.arrival_beacon == null or zone.arrival_beacon.on:
		return
	var who := Net.name_of(_sender())
	_rpc_beacon_on.rpc(who)


@rpc("authority", "call_local", "reliable")
func _rpc_beacon_on(who: String) -> void:
	if zone.arrival_beacon == null or zone.arrival_beacon.on:
		return
	zone.arrival_beacon.switch_on(true)
	data["beacon_on"] = true
	create_tween().tween_property(atmosphere, "murk", 0.0, 6.5).set_delay(2.2).set_trans(Tween.TRANS_SINE)
	if hud:
		hud.show_message(Loc.t("msg_beacon_on", [who]))


func request_jam(lever: Node) -> void:
	_rpc_request_jam.rpc_id(1, str(zone.get_path_to(lever)))


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_jam(path: String) -> void:
	if not multiplayer.is_server():
		return
	var lv := zone.get_node_or_null(NodePath(path)) as TrapLever
	if lv == null or lv.wait_left(elapsed) > 0.0:
		return
	_rpc_jam.rpc(path, elapsed)


@rpc("authority", "call_local", "reliable")
func _rpc_jam(path: String, start: float) -> void:
	var lv := zone.get_node_or_null(NodePath(path)) as TrapLever
	if lv:
		lv.apply_jam(start)


func request_open_crate(cname: String) -> void:
	_rpc_request_open_crate.rpc_id(1, cname)


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_open_crate(cname: String) -> void:
	if not multiplayer.is_server():
		return
	var c := zone.get_node_or_null(NodePath(cname)) as LootCrate
	if c == null or c.opened:
		return
	if c == zone.supply_crate:
		c.contents = supply_for(Net.players.size(), zone.zone_index)
	taken.append(cname)
	_rpc_crate_opened.rpc(cname)
	# The contents come out once the lid is up (see LootCrate.release_time).
	var items := c.contents.duplicate()
	await get_tree().create_timer(LootCrate.release_time(c.style)).timeout
	if not is_instance_valid(c):
		return
	var n := items.size()
	for i in n:
		_drop_count += 1
		_rpc_spawn_crate_item.rpc("D%d" % _drop_count, str(items[i]), c.inside_point(), c.drop_point(i, n), 0.18 * i)


@rpc("authority", "call_local", "reliable")
func _rpc_crate_opened(cname: String) -> void:
	var c := zone.get_node_or_null(NodePath(cname)) as LootCrate
	if c:
		c.open(true)
	if not cname in taken:
		taken.append(cname)


## Dropped items become normal pickups; the host names them so every peer
## agrees on which node is which.
func request_drop(kind: String, pos: Vector3, payload: Array = []) -> void:
	_rpc_request_drop.rpc_id(1, kind, pos, payload)


## A loot bag's contents, checked by the host: valuables only, at most a bag.
static func clean_payload(kind: String, payload: Array) -> Array:
	var out: Array = []
	if kind != "lootbag":
		return out
	for k in payload:
		if Pickup.valuable(str(k)) and out.size() < Pickup.BAG_CAP:
			out.append(str(k))
	return out


var _drop_count := 0


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_drop(kind: String, pos: Vector3, payload: Array = []) -> void:
	if not multiplayer.is_server() or not Pickup.DEFS.has(kind):
		return
	_drop_count += 1
	_rpc_spawn_drop.rpc("D%d" % _drop_count, kind, pos, clean_payload(kind, payload))


@rpc("authority", "call_local", "reliable")
func _rpc_spawn_drop(pname: String, kind: String, pos: Vector3, payload: Array = []) -> void:
	if zone.has_node(NodePath(pname)):
		return
	var pu := Pickup.new()
	pu.kind = kind
	pu.name = pname
	pu.payload = payload
	zone.add_child(pu)
	pu.global_position = pos
	pu.settle()


## A thrown item: the thrower works out its flight (Diver._throw_path) and
## every peer plays it along the same points; it can be taken where it
## lands.
func request_throw(kind: String, path: PackedVector3Array, dur: float, payload: Array = []) -> void:
	_rpc_request_throw.rpc_id(1, kind, path, dur, payload)


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_throw(kind: String, path: PackedVector3Array, dur: float, payload: Array = []) -> void:
	if not multiplayer.is_server() or not Pickup.DEFS.has(kind) or path.size() < 2 or path.size() > 200:
		return
	_drop_count += 1
	_rpc_spawn_throw.rpc("D%d" % _drop_count, kind, path, clampf(dur, 0.1, 4.0), _sender(), clean_payload(kind, payload))


@rpc("authority", "call_local", "reliable")
func _rpc_spawn_throw(pname: String, kind: String, path: PackedVector3Array, dur: float, peer: int, payload: Array = []) -> void:
	if zone.has_node(NodePath(pname)):
		return
	var pu := Pickup.new()
	pu.kind = kind
	pu.name = pname
	pu.payload = payload
	zone.add_child(pu)
	pu.global_position = path[path.size() - 1]
	pu.fly_along(path, dur)
	for d in get_tree().get_nodes_in_group("divers"):
		var dv := d as Diver
		if dv.peer_id == peer and not dv.is_local:
			dv.rig.throw_t = DiverRig.THROW_TIME


@rpc("authority", "call_local", "reliable")
func _rpc_spawn_crate_item(pname: String, kind: String, from: Vector3, pos: Vector3, delay: float) -> void:
	if zone.has_node(NodePath(pname)):
		return
	var pu := Pickup.new()
	pu.kind = kind
	pu.name = pname
	zone.add_child(pu)
	pu.global_position = pos
	pu.rise_from(from, delay)


func request_flare(pos: Vector3, vel: Vector3) -> void:
	_rpc_flare.rpc(pos, vel)


@rpc("any_peer", "call_local", "reliable")
func _rpc_flare(pos: Vector3, vel: Vector3) -> void:
	var f := Flare.new()
	zone.add_child(f)
	f.global_position = pos
	f.linear_velocity = vel
	SeaLife.disturb(get_tree(), pos + vel * 0.5, 14.0)


## A light stick dropped by a diver: it sinks to the floor and glows there
## in the diver's colour for the rest of the zone (every peer keeps its own).
func request_chemlight(pos: Vector3, peer: int) -> void:
	_rpc_chemlight.rpc(pos, peer)


@rpc("any_peer", "call_local", "reliable")
func _rpc_chemlight(pos: Vector3, peer: int) -> void:
	var c := ChemLight.new()
	c.tint = Net.color_of(peer).lerp(Color(0.55, 1.0, 0.3), 0.5)
	zone.add_child(c)
	c.global_position = pos
	c.settle()


@rpc("authority", "call_local", "reliable")
func _rpc_grant(kind: String, payload: Array = []) -> void:
	if local_diver:
		local_diver.receive_item(kind, payload)


## The hatch needs power first: divers install the cells they carry.
func _on_exit_reached(d: Node) -> void:
	if d != local_diver or finished:
		return
	if cells_in < Zone.CELLS_NEEDED:
		var n := local_diver.item_count("cell")
		if n <= 0:
			hud.show_message(Loc.t("msg_hatch_locked", [cells_in, Zone.CELLS_NEEDED]))
			return
		for i in n:
			local_diver.remove_item("cell")
		_rpc_add_cells.rpc_id(1, n)
		return
	_rpc_request_exit.rpc_id(1)


@rpc("any_peer", "call_local", "reliable")
func _rpc_add_cells(n: int) -> void:
	if not multiplayer.is_server():
		return
	_rpc_set_cells.rpc(mini(cells_in + n, Zone.CELLS_NEEDED))


@rpc("authority", "call_local", "reliable")
func _rpc_set_cells(n: int) -> void:
	var was := cells_in
	cells_in = n
	Sfx.play("hatch" if n >= Zone.CELLS_NEEDED else "click")
	if n >= Zone.CELLS_NEEDED and was < Zone.CELLS_NEEDED and zone.veil and not zone.veil.is_lifted:
		zone.veil.lift(true)
		if hud and zone.zone_index >= Zone.LAST_ZONE:
			hud.show_title(Loc.t("core_wakes"), Loc.t("core_title"), Loc.t("core_sub"), 1.2)
		elif hud:
			var nz := zone.zone_index + 1
			var nb := Biome.of(nz, GameState.route)
			hud.show_title(Loc.t("veil_open"), Biome.title(nb), Biome.depths(nb), 1.2)
	if hud:
		hud.show_message(Loc.t("msg_hatch_ready") if n >= Zone.CELLS_NEEDED else Loc.t("msg_cells_in", [n, Zone.CELLS_NEEDED]))
	zone._refresh_signs()


@rpc("any_peer", "call_local", "reliable")
func _rpc_request_exit() -> void:
	if not multiplayer.is_server() or finished:
		return
	var alive := 0
	var inside := 0
	for d in divers():
		if d.dead:
			continue
		alive += 1
		if zone.safe_room.contains(d.global_position):
			inside += 1
	if inside >= alive:
		_rpc_zone_complete.rpc()
	else:
		_rpc_exit_denied.rpc_id(_sender(), inside, alive)


@rpc("authority", "call_local", "reliable")
func _rpc_exit_denied(inside: int, alive: int) -> void:
	hud.show_message(Loc.t("msg_wait_team", [inside, alive]))


@rpc("authority", "call_local", "reliable")
func _rpc_zone_complete() -> void:
	if finished:
		return
	sample_log()
	finished = true
	Sfx.play("hatch")
	if zone.exit_hatch:
		zone.exit_hatch.open_wide()
	_bank(true)
	if zone.zone_index >= Zone.LAST_ZONE:
		GameState.record_ending(ending_id())
	hud.show_zone_complete()


## Records every diver's depth now (each peer keeps its own log from the
## replicated positions, so nothing extra goes over the network).
func sample_log() -> void:
	var run: Dictionary = GameState.run_log
	run.t = elapsed
	for d in divers():
		var key := str(d.peer_id)
		if not run.divers.has(key):
			run.divers[key] = {"name": d.display_name, "color": d.suit_color, "pts": [], "max": 0.0,
					"deaths": [], "swum": 0.0, "last": null, "down": false}
		var tr: Dictionary = run.divers[key]
		tr.name = d.display_name
		tr.color = d.suit_color
		if d.dead:
			if not tr.down:
				tr.down = true
				var at: float = tr.pts[-1].y if not tr.pts.is_empty() else d.depth()
				tr.deaths.append(Vector2(elapsed, at))
			continue
		var dep: float = d.depth()
		if tr.down:
			# Back from a recall pod: the line starts again here.
			if not tr.has("revives"):
				tr.revives = []
			tr.revives.append(Vector2(elapsed, dep))
		tr.down = false
		tr.pts.append(Vector2(elapsed, dep))
		tr.max = maxf(float(tr.max), dep)
		var p: Vector3 = d.global_position
		if tr.last != null:
			tr.swum += minf(p.distance_to(tr.last), 40.0)
		tr.last = p


## Which ending the team reached: "a" if every diver made it to the Core,
## "b" if someone was lost on the way.
func ending_id() -> String:
	for d in divers():
		if d.dead:
			return "b"
	return "a"
