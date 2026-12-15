class_name ReviveStation
extends Node3D
## The recall pod in every safe room: a glass chamber where fallen divers'
## spirits are called back into their bodies. Anyone alive can start it;
## every fallen teammate comes back inside the pod. The node sits 1 m above
## the floor so the prompt shows when a diver faces the glass.

const CHARGE_TIME := 3.0

var _glow: OmniLight3D
var _core: MeshInstance3D
var _core_mat: StandardMaterial3D
var _ring_mat: StandardMaterial3D
var _charge := 0.0
var _t := 0.0


func _ready() -> void:
	add_to_group("interactable")
	var steel := BuildKit.smooth(Color(0.42, 0.45, 0.48))
	var dark := BuildKit.smooth(Color(0.12, 0.13, 0.15))
	# Base and roof plates.
	BuildKit.mesh(self, BuildKit.cylinder(0.85, 0.95, 0.22, 24), Vector3(0, -0.89, 0), steel)
	BuildKit.mesh(self, BuildKit.cylinder(0.95, 0.85, 0.22, 24), Vector3(0, 1.31, 0), steel)
	BuildKit.mesh(self, BuildKit.cylinder(0.5, 0.6, 0.18, 16), Vector3(0, 1.5, 0), dark)
	# Frame posts and the glass tube.
	for i in 4:
		var a := TAU * (float(i) + 0.5) / 4.0
		BuildKit.mesh(self, BuildKit.cylinder(0.05, 0.05, 2.0, 8), Vector3(cos(a) * 0.8, 0.21, sin(a) * 0.8), dark)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.6, 0.85, 0.95, 0.16)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.metallic_specular = 1.0
	glass.rim_enabled = true
	glass.rim = 0.6
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	BuildKit.mesh(self, BuildKit.cylinder(0.78, 0.78, 2.0, 32), Vector3(0, 0.21, 0), glass)
	# Glowing rings top and bottom that pulse while charging.
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.albedo_color = Color(0.4, 0.95, 1.0)
	for y in [-0.76, 1.18]:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.72
		ring.outer_radius = 0.8
		ring.rings = 32
		ring.ring_segments = 8
		BuildKit.mesh(self, ring, Vector3(0, y, 0), _ring_mat)
	# The light column inside (faint at rest, bright when calling).
	_core_mat = StandardMaterial3D.new()
	_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_core_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_core_mat.disable_fog = true
	_core_mat.albedo_color = Color(0.3, 0.8, 1.0, 0.15)
	_core = BuildKit.mesh(self, BuildKit.cylinder(0.45, 0.45, 1.9, 24), Vector3(0, 0.21, 0), _core_mat)
	# Console with a screen and a big button in front.
	var console := Node3D.new()
	console.position = Vector3(0, -0.5, 1.05)
	add_child(console)
	BuildKit.mesh(console, BoxMesh.new(), Vector3(0, 0, 0), dark, Vector3(-0.35, 0, 0), Vector3(0.7, 0.9, 0.35))
	BuildKit.mesh(console, BoxMesh.new(), Vector3(0, 0.32, 0.12), BuildKit.mat(Color(0.2, 0.7, 0.8), 1.5),
			Vector3(-0.35, 0, 0), Vector3(0.5, 0.25, 0.02))
	BuildKit.mesh(console, BuildKit.cylinder(0.07, 0.08, 0.06, 12), Vector3(0, 0.12, 0.26), BuildKit.mat(Color(1.0, 0.3, 0.2), 1.2),
			Vector3(PI / 2 - 0.35, 0, 0))
	# Cables into the floor.
	for sx in [-0.5, 0.5]:
		BuildKit.mesh(self, BuildKit.cylinder(0.04, 0.04, 0.9, 6), Vector3(sx, -0.75, 0.75), dark, Vector3(PI / 2, 0, 0))
	# Round collider: nobody snags on it.
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.95
	cyl.height = 2.6
	cs.shape = cyl
	cs.position = Vector3(0, 0.3, 0)
	body.add_child(cs)
	add_child(body)
	_glow = OmniLight3D.new()
	_glow.light_color = Color(0.4, 0.9, 1.0)
	_glow.omni_range = 6.0
	_glow.light_energy = 0.6
	_glow.position = Vector3(0, 0.4, 0)
	add_child(_glow)
	var sign := Label3D.new()
	sign.position = Vector3(0, 1.72, 0.95)
	sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sign.font_size = 56
	sign.pixel_size = 0.004
	sign.modulate = Color(0.55, 0.95, 1.0)
	sign.set_meta("loc_key", "sign_revive")
	sign.add_to_group("loc_sign")
	add_child(sign)


## Where a recalled diver appears: in front of the console, one beside the
## other so several can come back at once.
func spawn_point(i: int) -> Vector3:
	var off := Vector3((float(i % 3) - 1.0) * 0.9, -0.1, 1.9 + float(i / 3) * 0.9)
	return global_transform * off


func _fallen() -> Array:
	return get_tree().get_nodes_in_group("divers").filter(func(d: Node) -> bool: return d.dead)


func get_prompt() -> String:
	if _charge > 0.0:
		return Loc.t("prompt_revive_busy")
	var n := _fallen().size()
	if n == 0:
		return Loc.t("prompt_revive_none")
	return Loc.t("prompt_revive_station", [n])


func interact(diver: Node) -> void:
	if _charge > 0.0:
		return
	if _fallen().is_empty():
		diver.message.emit(Loc.t("msg_revive_none"))
		return
	var dive := get_tree().get_first_node_in_group("dive")
	if dive:
		dive.request_revive(get_path(), diver.display_name)


## Plays the calling effect on every peer; the host revives at the end.
func play_charge() -> void:
	_charge = CHARGE_TIME
	Sfx.play("hatch")


func _process(delta: float) -> void:
	_t += delta
	var k := 0.0
	if _charge > 0.0:
		_charge = maxf(0.0, _charge - delta)
		k = 1.0 - _charge / CHARGE_TIME
		if _charge <= 0.0:
			Sfx.play("splash")
	var pulse := 0.5 + 0.5 * sin(_t * (2.0 + k * 14.0))
	_glow.light_energy = 0.6 + k * 4.0 + pulse * 0.3
	_core_mat.albedo_color.a = 0.12 + k * 0.6 + pulse * 0.05
	_core.rotation.y += delta * (0.3 + k * 6.0)
	_ring_mat.albedo_color = Color(0.4, 0.95, 1.0).lerp(Color(1, 1, 1), k * pulse)
