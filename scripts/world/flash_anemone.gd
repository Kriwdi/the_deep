class_name FlashAnemone
extends Node3D
## A flash anemone (Lantern Gardens): a big luminous anemone that warms up
## when a diver comes close (its crown brightens over about a second and a
## half, a fair warning) and then fires a blinding sting at everyone still
## within reach. Back off while it glows and nothing happens. After a
## sting it needs a while to recharge.
## Every peer runs the same rules on the synced diver positions, so the
## anemone glows for everyone; only the stung diver's owner applies the
## damage.

const WAKE := 4.6        # m: a diver this close starts the charge
const REACH := 3.4       # m: the sting reaches this far
const CHARGE_TIME := 1.4
const COOLDOWN := 6.0
const DAMAGE := 9.0
const STAMINA := 25.0

var seed_value := 0
var hue := 0.45
var _charge := 0.0
var _cool := 0.0
var _flash := 0.0
var _mat: ShaderMaterial
var _light: OmniLight3D
var _crown: Node3D
var _t := 0.0
var _size := 1.0


func _ready() -> void:
	Logbook.tag(self, "flash_anemone")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var col := Color.from_hsv(hue, 0.7, 1.0)
	var mesh := MeshLib.cached("flash_anemone_%d" % int(hue * 10.0), func() -> Mesh: return _build(col))
	_crown = Node3D.new()
	add_child(_crown)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	_mat = (LanternGardens.lantern_mat() as ShaderMaterial).duplicate()
	_mat.set_shader_parameter("glow", 0.9)
	mi.material_override = _mat
	mi.visibility_range_end = 90.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.rotation.y = rng.randf() * TAU
	_size = rng.randf_range(0.9, 1.25)
	_crown.scale = Vector3.ONE * _size
	_crown.add_child(mi)
	_light = OmniLight3D.new()
	_light.light_color = col
	_light.light_energy = 0.4
	_light.omni_range = 5.0
	_light.shadow_enabled = false
	_light.position = Vector3(0, 1.0, 0)
	add_child(_light)


## Stalk column, a fleshy disc and a crown of fat glowing tentacles.
static func _build(col: Color) -> Mesh:
	var st := MeshLib.begin()
	var base := Color(col.darkened(0.6), 0.0)
	MeshLib.tube_into(st, [Vector3(0, -0.1, 0), Vector3(0, 0.5, 0), Vector3(0, 0.85, 0)], [0.32, 0.26, 0.38], 10, base, Color(col.darkened(0.4), 0.2), false)
	MeshLib.sphere_into(st, Vector3(0, 0.88, 0), Vector3(0.42, 0.1, 0.42), Color(col.darkened(0.2), 0.6), 10, 3)
	for ring in 2:
		var n := 11 if ring == 0 else 7
		var r0 := 0.36 if ring == 0 else 0.18
		for k in n:
			var a := TAU * (k + ring * 0.5) / n
			var d := Vector3(cos(a), 0, sin(a))
			var p0 := Vector3(0, 0.9, 0) + d * r0
			var l := 0.55 if ring == 0 else 0.4
			MeshLib.tube_into(st, [p0, p0 + d * l * 0.45 + Vector3(0, l * 0.5, 0), p0 + d * l * 0.9 + Vector3(0, l * 0.75, 0)],
					[0.07, 0.055, 0.03], 5, Color(col.lerp(Color.WHITE, 0.2), 0.8), Color(col.lerp(Color.WHITE, 0.6), 1.0))
	return MeshLib.finish(st, true)


func _process(delta: float) -> void:
	_t += delta
	if _t < 0.1:
		return
	var dt := _t
	_t = 0.0
	var near := 99.0
	for d in get_tree().get_nodes_in_group("divers"):
		var dv := d as Diver
		if dv.dead:
			continue
		near = minf(near, dv.global_position.distance_to(global_position + Vector3(0, 0.8, 0)))
	_cool = maxf(0.0, _cool - dt)
	if _cool <= 0.0 and near < WAKE:
		_charge = minf(1.0, _charge + dt / CHARGE_TIME)
	else:
		_charge = maxf(0.0, _charge - dt / 1.2)
	if _charge >= 1.0:
		_sting()
	_flash = maxf(0.0, _flash - dt * 2.5)
	var glow := 0.9 + _charge * _charge * 5.0 + _flash * 12.0
	_mat.set_shader_parameter("glow", glow)
	_light.light_energy = 0.4 + _charge * _charge * 2.0 + _flash * 6.0
	_light.omni_range = 5.0 + _flash * 5.0
	# The crown draws in as it charges, then snaps open.
	var s := 1.0 - _charge * 0.18 + _flash * 0.12
	_crown.scale = Vector3(s, 1.0 + _charge * 0.08, s) * _size


func _sting() -> void:
	_charge = 0.0
	_cool = COOLDOWN
	_flash = 1.0
	Sfx.play_at("zap", global_position + Vector3(0, 1.0, 0), -4.0, 1.4, 5.0, 40.0)
	SeaLife.disturb(get_tree(), global_position, 10.0)
	for d in get_tree().get_nodes_in_group("divers"):
		var dv := d as Diver
		if dv.dead or not dv.is_local:
			continue
		var rel := dv.global_position - (global_position + Vector3(0, 0.8, 0))
		if rel.length() < REACH:
			dv.stamina = maxf(0.0, dv.stamina - STAMINA)
			dv.take_damage(DAMAGE, rel.normalized() * 3.0, "msg_flash_anemone")
