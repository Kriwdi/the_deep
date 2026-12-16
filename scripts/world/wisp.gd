class_name Wisp
extends Node3D
## A grave light of the Lake of the Dead: a pale, cold glow drifting in slow
## loops round the place it haunts (its path runs on the shared clock, so
## every peer sees it in the same place). Touched, it chills and steals
## breath. It shies from torchlight: a diver whose lit torch faces it is
## left alone, so keep the beam on them and they cannot hurt you.

const TOUCH := 1.5
const DAMAGE := 6.0
const O2_DRAIN := 6.0
const CHILL := 8.0

var home := Vector3.ZERO
var radius := 6.0
var seed_value := 0
var _speed := 0.2
var _ph := Vector3.ZERO
var _cool := 0.0
var _light: OmniLight3D
var _core: MeshInstance3D
var _mat: StandardMaterial3D


func _ready() -> void:
	Logbook.tag(self, "wisp")
	add_to_group("wisp")
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	_speed = r.randf_range(0.12, 0.24)
	_ph = Vector3(r.randf() * TAU, r.randf() * TAU, r.randf() * TAU)
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat.albedo_color = Color(0.55, 0.95, 0.8, 0.85)
	_mat.disable_fog = true
	_core = MeshInstance3D.new()
	_core.mesh = BuildKit.low_poly_sphere(0.22)
	_core.material_override = _mat
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_core)
	var halo := MeshInstance3D.new()
	halo.mesh = BuildKit.low_poly_sphere(0.6)
	var hm := _mat.duplicate() as StandardMaterial3D
	hm.albedo_color = Color(0.3, 0.7, 0.6, 0.18)
	halo.material_override = hm
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.6, 1.0, 0.85)
	_light.light_energy = 0.8
	_light.omni_range = 5.0
	_light.shadow_enabled = false
	add_child(_light)
	position = _pos_at(0.0)


## Where the wisp is at a time on the shared clock.
func _pos_at(t: float) -> Vector3:
	var a := t * _speed
	return home + Vector3(sin(a + _ph.x) * radius, sin(a * 1.7 + _ph.y) * 1.6, sin(a * 1.3 + _ph.z) * radius * 0.8)


func _process(delta: float) -> void:
	var t := WorldBuilder.clock(get_tree())
	position = _pos_at(t)
	var flick := 0.8 + 0.2 * sin(t * 7.0 + _ph.x) * sin(t * 3.1 + _ph.y)
	_light.light_energy = 0.8 * flick
	_core.scale = Vector3.ONE * (0.9 + 0.2 * flick)
	_cool -= delta
	var d := WorldBuilder.local_diver(get_tree())
	if d == null or d.dead:
		return
	var rel := global_position - d.global_position
	var dist := rel.length()
	var held := lit_by(d) or near_flare()
	_mat.albedo_color.a = 0.35 if held and dist < 14.0 else 0.85
	if dist > TOUCH or _cool > 0.0 or held:
		return
	_cool = 1.6
	d.oxygen = maxf(0.0, d.oxygen - O2_DRAIN)
	d.warmth = maxf(0.0, d.warmth - CHILL)
	d.take_damage(DAMAGE, -rel.normalized() * 2.0, "msg_wisp")


## A burning flare keeps the grave lights off everyone round it.
func near_flare() -> bool:
	for f in get_tree().get_nodes_in_group("flare"):
		if (f as Node3D).global_position.distance_to(global_position) < 9.0:
			return true
	return false


## True while the diver's lit torch faces this wisp.
func lit_by(d: Diver) -> bool:
	if not d.flashlight_on or d.camera == null:
		return false
	var rel := global_position - d.camera.global_position
	if rel.length() > 16.0:
		return false
	return (-d.camera.global_transform.basis.z).dot(rel.normalized()) > 0.85
