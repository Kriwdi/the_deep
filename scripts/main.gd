extends Node3D
## App entry (/root/Main): shows the main menu, starts dives for everyone
## (the host decides the seed) and returns to the menu when a session ends.

var menu: MainMenu
var dive: Dive


func _ready() -> void:
	Net.joined.connect(func() -> void:
		if menu:
			menu.set_status(Loc.t("status_joined")))
	Net.join_failed.connect(_on_session_lost)
	Net.session_ended.connect(_on_session_lost)
	Net.player_joined.connect(_on_player_joined)
	Options.apply()
	show_menu()


func show_menu(status_key: String = "") -> void:
	_clear_dive()
	Sfx.stop_all()
	Sfx.set_music("music_lobby")
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if menu == null:
		menu = MainMenu.new()
		menu.name = "Menu"
		menu.solo_pressed.connect(_start_solo)
		menu.host_pressed.connect(_start_host)
		menu.join_pressed.connect(_join)
		add_child(menu)
	menu.visible = true
	menu.refresh()
	if status_key != "":
		menu.set_status(Loc.t(status_key))


func _clear_dive() -> void:
	if dive:
		remove_child(dive)
		dive.queue_free()
		dive = null


func _new_data(seed_value: int, zone: int = 1, route: Dictionary = {}) -> Dictionary:
	# A new run rolls its worlds from the seed (and the host's picks); going
	# deeper keeps the run's route.
	if route.is_empty():
		route = Biome.roll(seed_value, GameState.settings.get("route_picks", {}))
	return {"seed": seed_value, "difficulty": GameState.settings.get("difficulty", "normal"),
			"time_of_day": 0.43 if zone == 0 else 0.3, "elapsed": 0.0, "taken": [], "cells_in": 0, "zone": zone,
			"route": route}


## Solo and hosting start in the lobby (zone 0); `to_lobby = false` starts
## the dive straight away (tests).
func _start_solo(to_lobby: bool = true) -> void:
	Net.my_name = menu.player_name()
	Net.start_solo()
	GameState.new_seed()
	_begin(_new_data(GameState.dive_seed, 0 if to_lobby else GameState.start_zone()))


func _start_host(to_lobby: bool = true) -> void:
	Net.my_name = menu.player_name()
	var err := Net.host()
	if err != OK:
		menu.set_status(Loc.t("err_host", [Net.PORT]))
		return
	GameState.new_seed()
	_begin(_new_data(GameState.dive_seed, 0 if to_lobby else GameState.start_zone()))


## Host: launch the dive from the lobby's Dive Planner (its difficulty,
## start zone and layout) for everyone.
func host_start_dive(new_layout: bool = true) -> void:
	if not multiplayer.is_server():
		return
	if new_layout:
		GameState.new_seed()
	_rpc_start_dive.rpc(_new_data(GameState.dive_seed, GameState.start_zone()))


## Host: everyone back to the lobby.
func host_to_lobby() -> void:
	if not multiplayer.is_server():
		return
	_rpc_start_dive.rpc(_new_data(GameState.dive_seed, 0))


func _join(address: String) -> void:
	Net.my_name = menu.player_name()
	if Net.join(address) != OK:
		menu.set_status(Loc.t("err_connect"))
		return
	menu.set_status(Loc.t("status_connecting", [address]))


func _on_session_lost(reason_key: String) -> void:
	show_menu(reason_key)


## Host: a new player joined mid-dive -> send them the running dive.
func _on_player_joined(id: int) -> void:
	if dive:
		_rpc_start_dive.rpc_id(id, dive.snapshot())


## Host: restart for everyone (same layout or a new seed). A wipe sends the
## team back to the zone the dive started in (GDD 3: no checkpoints yet).
func host_restart(new_layout: bool) -> void:
	if not multiplayer.is_server():
		return
	var s := GameState.dive_seed
	if new_layout:
		GameState.new_seed()
		s = GameState.dive_seed
	_rpc_start_dive.rpc(_new_data(s, GameState.start_zone()))


## Host: the hatch is open and everyone is through: on to the next zone.
func host_next_zone() -> void:
	if not multiplayer.is_server() or dive == null:
		return
	var d := _new_data(GameState.dive_seed, dive.zone.zone_index + 1, GameState.route)
	d.elapsed = dive.elapsed
	_rpc_start_dive.rpc(d)


@rpc("authority", "call_local", "reliable")
func _rpc_start_dive(d: Dictionary) -> void:
	# Going one zone deeper plays the way down; the new zone is built while
	# the screen is dark.
	if dive and not dive.lobby and dive.zone and int(d.get("zone", 1)) == dive.zone.zone_index + 1:
		_descend(d)
		return
	_begin(d)


var _descent: DescentTransition


func _descend(d: Dictionary) -> void:
	if _descent and is_instance_valid(_descent):
		_descent.queue_free()
	var nb := Biome.of(int(d.zone), d.get("route", {}))
	_descent = DescentTransition.new()
	_descent.from_depth = -dive.local_diver.global_position.y if dive.local_diver else 0.0
	_descent.to_depth = _descent.from_depth + 60.0
	_descent.caption = "%s · %s" % [Biome.title(nb), Biome.depths(nb)]
	_descent.covered.connect(func() -> void:
		_begin(d)
		if dive and dive.zone:
			_descent.to_depth = -dive.zone.spawn_point.y)
	add_child(_descent)


func _begin(d: Dictionary) -> void:
	# Going deeper keeps the bag; anything else starts with a fresh one.
	GameState.carry = {}
	if dive and dive.local_diver and not dive.local_diver.dead and not dive.lobby and int(d.get("zone", 1)) == dive.zone.zone_index + 1:
		GameState.carry = dive.local_diver.carry_state()
	_clear_dive()
	get_tree().paused = false
	if menu:
		menu.visible = false
	dive = Dive.new()
	dive.name = "Dive"
	dive.data = d
	add_child(dive)


func leave_to_menu() -> void:
	Net.leave()
	show_menu()
