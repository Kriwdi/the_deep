class_name GasPod
extends Node3D
## A gas blister on the Kelp Forest floor: a translucent pod full of trapped
## gas, pulsing slowly. A diver who comes close sets it off: it swells and
## hisses for a moment, then bursts in a cloud of bubbles that hurts and
## throws everyone nearby. It grows back after a while. Every peer watches
## every diver, so the burst happens everywhere at about the same time;
## each peer only hurts its own diver. A burst sets off the pods next to it
## (a chain through a cluster), and a lit flare thrown close sets one off
## from a safe distance: a way to clear a path for the team.

const TRIGGER := 2.6
const FUSE := 0.9
const BLAST := 4.8
const DAMAGE := 30.0
const REGROW := 45.0

var seed_value := 0
var _bulb: MeshInstance3D
var _mat: ShaderMaterial
var _light: OmniLight3D
var _fuse := -1.0
var _gone := 0.0
var _t := 0.0
var _burst_fx: GPUParticles3D


func _ready() -> void:
	Logbook.tag(self, "gas_pod")
	add_to_group("gas_pod")
	_t = float(seed_value % 100) * 0.1
	# Rooted stalk and leathery base.
	var st := MeshLib.begin()
	MeshLib.tube_into(st, [Vector3(0, -0.1, 0), Vector3(0.05, 0.25, 0), Vector3(0, 0.45, 0.04)], [0.22, 0.12, 0.1], 7, Color(0.3, 0.25, 0.12), Color(0.45, 0.4, 0.18))
	for k in 5:
		var a := TAU * k / 5.0
		MeshLib.tube_into(st, [Vector3(0, 0.02, 0), Vector3(cos(a) * 0.4, 0.0, sin(a) * 0.4)], [0.06, 0.02], 4, Color(0.3, 0.25, 0.12))
	var base := MeshInstance3D.new()
	base.mesh = MeshLib.finish(st, true)
	base.material_override = SeaLife.reef_mat(0.3)
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(base)
	_bulb = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.45
	sm.height = 0.8
	_bulb.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.75, 0.85, 0.35, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color(0.55, 0.75, 0.2)
	m.emission_energy_multiplier = 0.4
	m.roughness = 0.15
	m.rim_enabled = true
	m.rim = 0.6
	_bulb.material_override = m
	_bulb.position = Vector3(0, 0.82, 0.04)
	_bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bulb)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.7, 0.9, 0.3)
	_light.light_energy = 0.3
	_light.omni_range = 3.0
	_light.shadow_enabled = false
	_light.position = _bulb.position
	add_child(_light)
	_burst_fx = _make_burst()
	add_child(_burst_fx)


func _make_burst() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 90
	p.lifetime = 2.2
	p.one_shot = true
	p.explosiveness = 0.95
	p.emitting = false
	p.position = Vector3(0, 0.8, 0)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 80.0
	pm.initial_velocity_min = 2.0
	pm.initial_velocity_max = 6.0
	pm.gravity = Vector3(0, 2.5, 0)
	pm.damping_min = 1.5
	pm.damping_max = 3.0
	pm.scale_min = 0.4
	pm.scale_max = 1.3
	p.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.18, 0.18)
	var bm := ShaderMaterial.new()
	bm.shader = preload("res://shaders/bubble.gdshader")
	qm.material = bm
	p.draw_pass_1 = qm
	p.visibility_aabb = AABB(Vector3(-6, -2, -6), Vector3(12, 14, 12))
	return p


func _process(delta: float) -> void:
	_t += delta
	if _gone > 0.0:
		_gone -= delta
		var g := clampf(1.0 - _gone / REGROW, 0.0, 1.0)
		_bulb.visible = g > 0.15
		_bulb.scale = Vector3.ONE * maxf(0.05, g)
		_light.light_energy = 0.3 * g
		return
	if _fuse < 0.0:
		var pulse := 1.0 + sin(_t * 1.7) * 0.06
		_bulb.scale = Vector3(pulse, pulse * 1.05, pulse)
		for d in BuildKit.divers_near(get_tree(), global_position + Vector3(0, 0.8, 0), TRIGGER):
			ignite()
			return
		for f in get_tree().get_nodes_in_group("flare"):
			if (f as Node3D).global_position.distance_to(global_position + Vector3(0, 0.8, 0)) < TRIGGER * 0.8:
				ignite()
				return
		return
	_fuse -= delta
	var k := 1.0 - _fuse / FUSE
	var sw := 1.0 + k * 0.55 + sin(_t * 40.0) * 0.05 * k
	_bulb.scale = Vector3(sw, sw * 1.1, sw)
	_light.light_energy = 0.3 + k * 2.5
	if _fuse <= 0.0:
		_burst()


func is_ready() -> bool:
	return _gone <= 0.0 and _fuse < 0.0


## Light the fuse (a diver close by, a flare, or a neighbour bursting).
func ignite(fuse: float = FUSE) -> void:
	if not is_ready():
		return
	_fuse = fuse
	Sfx.play_at("hiss", global_position, -2.0, 0.7, 6.0, 40.0)


func _burst() -> void:
	_fuse = -1.0
	_gone = REGROW
	_bulb.visible = false
	_burst_fx.restart()
	_burst_fx.emitting = true
	Sfx.play_at("rocks", global_position, 2.0, 1.6, 10.0, 90.0)
	var c := global_position + Vector3(0, 0.8, 0)
	for n in get_tree().get_nodes_in_group("gas_pod"):
		var o := n as GasPod
		var dd := o.global_position.distance_to(global_position)
		if o != self and dd < BLAST * 0.9:
			o.ignite(0.35 + dd * 0.08)
	for d in BuildKit.divers_near(get_tree(), c, BLAST):
		var to: Vector3 = d.global_position - c
		var f := 1.0 - clampf(to.length() / BLAST, 0.0, 1.0)
		d.take_damage(DAMAGE * (0.35 + 0.65 * f), (to.normalized() + Vector3(0, 0.6, 0)).normalized() * (4.0 + 7.0 * f), "msg_gas_pod")
