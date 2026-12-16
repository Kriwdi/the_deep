class_name BrineLake
extends Node3D
## The Lake of the Dead itself: a lake of heavy brine lying in a bowl on
## the sea floor, with a still, mirror-like surface and a shore of the
## dead (fish and bones). The brine holds no oxygen: a diver who dives in
## is pushed back up by its weight, burns and chokes. Something glints on
## its floor (a strongbox), so someone will try.

const DAMAGE := 5.0
const O2_DRAIN := 4.0
const LIFT := 9.0

var zone: Zone
var radius := 22.0
var surface_y := 0.0   # world height of the brine's surface
var _tick := 0.0


func _ready() -> void:
	Logbook.tag(self, "brine_lake")
	var surf := CylinderMesh.new()
	surf.top_radius = radius
	surf.bottom_radius = radius
	surf.height = 0.05
	surf.radial_segments = 48
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.06, 0.1, 0.1)
	m.metallic = 0.7
	m.roughness = 0.03
	m.emission_enabled = true
	m.emission = Color(0.12, 0.3, 0.26)
	m.emission_energy_multiplier = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = surf
	mi.material_override = m
	mi.position = Vector3(0, surface_y - global_position.y, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# Under the surface the brine is murky green; seen from inside, a dim
	# veil (a second, translucent disc a little lower).
	var veil := MeshInstance3D.new()
	var vm := CylinderMesh.new()
	vm.top_radius = radius
	vm.bottom_radius = radius * 0.6
	vm.height = 6.0
	vm.radial_segments = 32
	veil.mesh = vm
	var vmat := StandardMaterial3D.new()
	vmat.albedo_color = Color(0.1, 0.25, 0.2, 0.55)
	vmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	veil.material_override = vmat
	veil.position = Vector3(0, surface_y - global_position.y - 3.05, 0)
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(veil)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.45, 0.85, 0.7)
	glow.light_energy = 1.0
	glow.omni_range = radius + 6.0
	glow.shadow_enabled = false
	glow.position = Vector3(0, surface_y - global_position.y + 2.0, 0)
	add_child(glow)


func contains(p: Vector3) -> bool:
	if p.y > surface_y:
		return false
	return Vector2(p.x - global_position.x, p.z - global_position.z).length() < radius


func _process(delta: float) -> void:
	var d := WorldBuilder.local_diver(get_tree())
	if d == null or d.dead:
		return
	if not contains(d.global_position + Vector3(0, -0.3, 0)):
		return
	d.velocity.y += LIFT * delta
	d.oxygen = maxf(0.0, d.oxygen - O2_DRAIN * delta)
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.6
		d.take_damage(DAMAGE, Vector3(0, 1.5, 0), "msg_brine")
