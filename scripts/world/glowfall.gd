class_name Glowfall
extends Node3D
## A glowfall (Lantern Gardens): a hanging curtain of luminous, stinging
## threads, the trailing veil of a colony too big to see in the dark above.
## It drifts slowly round its spot on the shared clock (WorldBuilder.clock),
## so every peer sees it in the same place. Swimming through it stings and
## numbs: some damage and a drain on stamina. Its light gives it away from
## far off; time the gap and go round.

const TICK := 0.5
const DAMAGE := 4.0
const STAMINA := 10.0

var width := 7.0
var height := 9.0
var radius := 6.0      # how far it wanders from its anchor
var period := 40.0     # seconds per loop
var phase := 0.0
var anchor := Vector3.ZERO
var color := Color(0.4, 1.0, 0.8)
var _tick := 0.0
var _veil: MeshInstance3D


func _ready() -> void:
	Logbook.tag(self, "glowfall")
	anchor = position
	var pm := PlaneMesh.new()
	pm.orientation = PlaneMesh.FACE_Z
	pm.size = Vector2(width, height)
	pm.subdivide_width = 18
	pm.subdivide_depth = 10
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/glowfall.gdshader")
	m.set_shader_parameter("color", color)
	_veil = MeshInstance3D.new()
	_veil.mesh = pm
	_veil.material_override = m
	_veil.position = Vector3(0, height * 0.5, 0)
	_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_veil.visibility_range_end = 180.0
	add_child(_veil)
	var glow := OmniLight3D.new()
	glow.light_color = color
	glow.light_energy = 0.9
	glow.omni_range = 9.0
	glow.shadow_enabled = false
	glow.position = Vector3(0, height * 0.4, 0)
	add_child(glow)
	_place()


func _place() -> void:
	var a := TAU * (WorldBuilder.clock(get_tree()) / period) + phase
	position = anchor + Vector3(sin(a) * radius, 0, cos(a * 0.7) * radius * 0.6)
	rotation.y = phase + sin(a * 0.5) * 0.6


func _process(delta: float) -> void:
	_place()
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = TICK
	for d in get_tree().get_nodes_in_group("divers"):
		var dv := d as Diver
		if dv.dead or not dv.is_local:
			continue
		var rel := global_transform.affine_inverse() * dv.global_position
		if absf(rel.z) < 0.9 and absf(rel.x) < width * 0.5 - 0.3 and rel.y > -0.5 and rel.y < height:
			dv.stamina = maxf(0.0, dv.stamina - STAMINA)
			dv.take_damage(DAMAGE, global_transform.basis.z * signf(rel.z + 0.001) * 2.5, "msg_glowfall")
