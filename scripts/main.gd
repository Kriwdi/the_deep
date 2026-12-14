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
	show_menu()


func show_menu(status_key: String = "") -> void:
	_clear_dive()
	Sfx.stop_all()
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


func _new_data(seed_value: int) -> Dictionary:
	return {"seed": seed_value, "difficulty": GameState.settings.get("difficulty", "normal"),
			"time_of_day": 0.3, "elapsed": 0.0, "taken": [], "cells_in": 0}


func _start_solo() -> void:
	Net.my_name = menu.player_name()
	Net.start_solo()
	GameState.new_seed()
	_begin(_new_data(GameState.dive_seed))


func _start_host() -> void:
	Net.my_name = menu.player_name()
	var err := Net.host()
	if err != OK:
		menu.set_status(Loc.t("err_host", [Net.PORT]))
		return
	GameState.new_seed()
	_begin(_new_data(GameState.dive_seed))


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


## Host: restart for everyone (same layout or a new seed).
func host_restart(new_layout: bool) -> void:
	if not multiplayer.is_server():
		return
	var s := GameState.dive_seed
	if new_layout:
		GameState.new_seed()
		s = GameState.dive_seed
	_rpc_start_dive.rpc(_new_data(s))


@rpc("authority", "call_local", "reliable")
func _rpc_start_dive(d: Dictionary) -> void:
	_begin(d)


func _begin(d: Dictionary) -> void:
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
