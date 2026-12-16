class_name PingMarker
extends Node3D
## A spot a diver marked for the team (Q): a glowing point in the world;
## the HUD (`PingLayer`) draws who marked it and how far it is, also when
## it is behind rock or off screen. Fades after a while.

const LIFE := 9.0

var suit_color := Color(0.4, 0.9, 1.0)
var who := ""
var _t := 0.0
var _dot: MeshInstance3D


func _ready() -> void:
	add_to_group("ping")
	_dot = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	_dot.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.no_depth_test = true
	m.disable_fog = true
	m.albedo_color = suit_color.lightened(0.3)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.render_priority = 100  # over the water surface and other see-through things
	_dot.material_override = m
	_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_dot)


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFE:
		queue_free()
		return
	var cam := get_viewport().get_camera_3d()
	var dist := cam.global_position.distance_to(global_position) if cam else 0.0
	var a := alpha()
	# A pulse on arrival, then a slow breathing glow.
	var pulse := 1.0 + maxf(0.0, 1.0 - _t * 2.0) * 1.5 + 0.15 * sin(_t * 5.0)
	_dot.scale = Vector3.ONE * pulse * (0.6 + dist * 0.02)
	(_dot.material_override as StandardMaterial3D).albedo_color.a = a


func alpha() -> float:
	return clampf((LIFE - _t) / 1.5, 0.0, 1.0)


func age() -> float:
	return _t
