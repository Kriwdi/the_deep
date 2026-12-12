extends Node3D
## Entry point for a dive. Builds the zone, the diver, sky and HUD.
## (Later: the submarine lobby will launch this, and Zones 2-5 will follow.)

var zone: Zone
var diver: Diver
var atmosphere: Atmosphere
var hud: Hud
var elapsed := 0.0
var finished := false


func _ready() -> void:
	zone = Zone.new()
	zone.name = "Zone"
	zone.seed_value = GameState.dive_seed
	add_child(zone)

	atmosphere = Atmosphere.new()
	atmosphere.use_day_cycle = zone.use_day_cycle
	add_child(atmosphere)

	diver = Diver.new()
	diver.name = "Diver"
	diver.zone = zone
	add_child(diver)
	diver.global_position = zone.spawn_point
	diver.cam_yaw.rotation.y = 0.0  # look down the canyon (-Z)

	hud = Hud.new()
	hud.diver = diver
	hud.atmosphere = atmosphere
	hud.elapsed_func = func() -> float: return elapsed
	add_child(hud)
	hud.retry_requested.connect(_restart.bind(false))
	hud.new_dive_requested.connect(_restart.bind(true))
	zone.exit_reached.connect(_on_exit_reached)

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	if not finished:
		elapsed += delta
	var cam := get_viewport().get_camera_3d()
	if cam:
		atmosphere.update_for(cam.global_position, zone, delta)


func _on_exit_reached(_d: Node) -> void:
	if finished:
		return
	finished = true
	hud.show_zone_complete()


func _restart(new_layout: bool) -> void:
	if new_layout:
		GameState.new_seed()
	get_tree().paused = false
	get_tree().reload_current_scene()
