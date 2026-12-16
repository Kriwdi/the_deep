class_name Geyser
extends Node3D
## A volcanic geyser vent: a chimney of crusted rock that, on the shared
## clock, rumbles and bubbles for a moment, then blasts a column of
## scalding water straight up. Caught in it, a diver is thrown upward and
## burnt. Timed: watch the bubbles and cross between blasts.

const R := 1.6
const H := 16.0
const WARN := 2.2
const BLAST := 3.0
const DAMAGE := 6.0
const LIFT := 16.0

var period := 14.0
var phase := 0.0
var grate := false  # the temple's scalding grate: a stone grille in the floor
var _tick := 0.0
var _warn_fx: GPUParticles3D
var _jet_fx: GPUParticles3D
var _light: OmniLight3D
var _rumbled := -1


func _ready() -> void:
	if grate:
		_build_grate()
	else:
		_build_vent()
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.55, 0.2)
	_light.light_energy = 0.4
	_light.omni_range = 8.0
	_light.shadow_enabled = false
	_light.position = Vector3(0, 2.0, 0)
	add_child(_light)
	_warn_fx = _bubbles(16, 0.6, 1.6, 0.06, 3.0)
	_jet_fx = _bubbles(160, 8.0, 14.0, 0.16, 1.4)
	if grate:
		_warn_fx.position.y = 0.2
		_jet_fx.position.y = 0.2


## A square grille of stone bars over a glowing pit, flush with the floor.
func _build_grate() -> void:
	Logbook.tag(self, "scald_grate")
	var st := MeshLib.begin()
	var stone := Color(0.55, 0.52, 0.46)
	for k in 4:
		var b := Basis(Vector3.UP, k * PI * 0.5)
		MeshLib.box_into(st, b * Vector3(0, 0.0, 1.5), Vector3(1.75, 0.2, 0.25), stone, b)
	for k in 5:
		MeshLib.box_into(st, Vector3(-1.0 + k * 0.5, 0.02, 0), Vector3(0.07, 0.12, 1.3), stone.darkened(0.25))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, false)
	mi.material_override = LostCity.stone_mat()
	mi.visibility_range_end = 120.0
	add_child(mi)
	var glow := BoxMesh.new()
	glow.size = Vector3(2.6, 0.04, 2.6)
	BuildKit.mesh(self, glow, Vector3(0, -0.12, 0), BuildKit.mat(Color(1.0, 0.45, 0.15), 2.5))


func _build_vent() -> void:
	Logbook.tag(self, "geyser")
	var st := MeshLib.begin()
	var pts := [Vector3(0, -0.4, 0), Vector3(0.1, 0.6, 0), Vector3(0, 1.3, 0.05)]
	MeshLib.tube_into(st, pts, [1.4, 0.9, 0.6], 10, Color(0.15, 0.13, 0.12), Color(0.45, 0.32, 0.2), false)
	for k in 8:
		var a := TAU * k / 8.0
		MeshLib.sphere_into(st, Vector3(cos(a) * 1.3, 0.1, sin(a) * 1.3), Vector3(0.45, 0.3, 0.45), Color(0.18, 0.15, 0.13), 6, 3)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	mi.material_override = SeaLife.reef_mat(0.3)
	mi.visibility_range_end = 130.0
	add_child(mi)
	BuildKit.mesh(self, BuildKit.cylinder(0.5, 0.5, 0.06, 10), Vector3(0, 1.32, 0), BuildKit.mat(Color(1.0, 0.5, 0.15), 3.5))
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.0
	cyl.height = 1.6
	cs.shape = cyl
	cs.position = Vector3(0, 0.4, 0)
	body.add_child(cs)
	add_child(body)


func _bubbles(n: int, v0: float, v1: float, size: float, life: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.emitting = false
	p.position = Vector3(0, 1.4, 0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.4
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 8.0
	pm.initial_velocity_min = v0
	pm.initial_velocity_max = v1
	pm.damping_min = 0.5
	pm.damping_max = 1.5
	pm.scale_min = 0.6
	pm.scale_max = 1.6
	p.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	var bm := ShaderMaterial.new()
	bm.shader = preload("res://shaders/bubble.gdshader")
	qm.material = bm
	p.draw_pass_1 = qm
	p.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, H + 4.0, 8))
	add_child(p)
	return p


## Seconds into the cycle (same on every peer).
func _cycle() -> Array:
	var t := WorldBuilder.clock(get_tree()) + phase
	return [fposmod(t, period), int(floor(t / period))]


func _process(delta: float) -> void:
	var c := _cycle()
	var ph: float = c[0]
	var warn := ph > period - BLAST - WARN and ph < period - BLAST
	var blast := ph >= period - BLAST
	_warn_fx.emitting = warn
	_jet_fx.emitting = blast
	_light.light_energy = 2.6 if blast else (1.0 if warn else 0.4)
	if warn and _rumbled != int(c[1]):
		_rumbled = int(c[1])
		Sfx.play_at("hiss", global_position, 0.0, 0.5, 10.0, 90.0)
	if not blast:
		return
	_tick -= delta
	var d := WorldBuilder.local_diver(get_tree())
	if d == null or d.dead:
		return
	var rel := d.global_position - global_position
	var rr := 1.7 if grate else R
	if rel.y < 0.0 or rel.y > H or Vector2(rel.x, rel.z).length() > rr + rel.y * 0.08:
		return
	d.velocity.y += LIFT * delta
	d.shake = maxf(d.shake, 0.25)
	if _tick <= 0.0:
		_tick = 0.5
		d.take_damage(DAMAGE, Vector3(rel.x, 2.0, rel.z).normalized() * 3.0, "msg_geyser")
