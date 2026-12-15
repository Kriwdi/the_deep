class_name SiltCloud
extends Node3D
## Stirred-up silt in the caves (Zone 3): a diver who races along close to
## the floor kicks up clouds that hang in the still water for a while and
## blind whoever swims into them (Atmosphere adds `density_at` to its murk).
## Every peer stirs the clouds for every diver (sprinting is synced), so the
## whole team sees the same murk.

const LIFE := 12.0  # seconds a cloud hangs before it has settled
const RADIUS := 4.5
const MAX_PUFFS := 48

var _puffs: Array[Dictionary] = []  # {p: Vector3, t: float, s: float, node}
var _quad: QuadMesh
var _proc: ParticleProcessMaterial


func _ready() -> void:
	_quad = QuadMesh.new()
	_quad.size = Vector2(2.4, 2.4)
	var mm := ShaderMaterial.new()
	mm.shader = preload("res://shaders/murk.gdshader")
	mm.set_shader_parameter("tint", Color(0.36, 0.32, 0.26))
	_quad.material = mm
	_proc = ParticleProcessMaterial.new()
	_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	_proc.emission_sphere_radius = 0.8
	_proc.direction = Vector3(0, 1, 0)
	_proc.spread = 70.0
	_proc.initial_velocity_min = 0.3
	_proc.initial_velocity_max = 0.9
	_proc.damping_min = 0.5
	_proc.damping_max = 0.9
	_proc.gravity = Vector3(0, -0.02, 0)
	_proc.scale_min = 0.8
	_proc.scale_max = 1.8
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.0))
	ramp.add_point(0.1, Color(1, 1, 1, 0.7))
	ramp.add_point(0.6, Color(1, 1, 1, 0.45))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = ramp
	_proc.color_ramp = gt


## Kicks up a cloud at p (near the floor). Puffs close to a fresh one only
## thicken it instead of adding another particle system.
func stir(p: Vector3, strength: float = 1.0) -> void:
	for pf in _puffs:
		if pf.p.distance_to(p) < 1.5 and pf.t < 2.0:
			pf.s = minf(1.0, pf.s + strength * 0.25)
			return
	if _puffs.size() >= MAX_PUFFS:
		var old: Dictionary = _puffs.pop_front()
		if is_instance_valid(old.node):
			old.node.queue_free()
	var g := GPUParticles3D.new()
	g.amount = 10
	g.lifetime = LIFE
	g.one_shot = true
	g.explosiveness = 0.85
	g.local_coords = false
	g.process_material = _proc
	g.draw_pass_1 = _quad
	g.visibility_aabb = AABB(Vector3(-8, -4, -8), Vector3(16, 12, 16))
	g.position = p
	add_child(g)
	g.emitting = true
	_puffs.append({"p": p, "t": 0.0, "s": strength * 0.6, "node": g})


## How thick the silt is at p (0 = clear, 1 = can't see your hand).
func density_at(p: Vector3) -> float:
	var d := 0.0
	for pf in _puffs:
		var dist: float = p.distance_to(pf.p)
		if dist < RADIUS * 1.6:
			var fade := smoothstep(0.0, 0.8, pf.t) * (1.0 - smoothstep(LIFE * 0.4, LIFE, pf.t))
			d += pf.s * fade * (1.0 - smoothstep(RADIUS * 0.5, RADIUS * 1.6, dist))
	return clampf(d, 0.0, 1.0)


func _process(delta: float) -> void:
	for i in range(_puffs.size() - 1, -1, -1):
		var pf: Dictionary = _puffs[i]
		pf.t += delta
		pf.p.y += delta * 0.08  # clouds drift up a little
		if pf.t > LIFE + 1.0:
			if is_instance_valid(pf.node):
				pf.node.queue_free()
			_puffs.remove_at(i)
