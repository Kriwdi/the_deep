class_name Flare
extends RigidBody3D
## A lit marine flare. Thrown from the inventory, it sinks slowly and lights
## up a dark cave or marks a route for the team for a minute and a half.
## Cosmetic, so every peer simulates its own copy.

const BURN := 90.0

var _t := 0.0
var _light: OmniLight3D
var _smoke: GPUParticles3D


func _ready() -> void:
	add_to_group("flare")
	gravity_scale = 0.35
	linear_damp = 2.2
	angular_damp = 1.5
	collision_layer = 0  # never blocks divers
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.04
	cap.height = 0.3
	cs.shape = cap
	cs.rotation.z = PI / 2
	add_child(cs)
	var body := BuildKit.cylinder(0.035, 0.035, 0.26, 12)
	BuildKit.mesh(self, body, Vector3.ZERO, Pickup.pbr(Color(0.75, 0.08, 0.06), 0.5), Vector3(0, 0, PI / 2))
	BuildKit.mesh(self, BuildKit.cylinder(0.037, 0.037, 0.03, 12), Vector3(-0.1, 0, 0),
			Pickup.pbr(Color(0.9, 0.9, 0.85), 0.6), Vector3(0, 0, PI / 2))
	BuildKit.mesh(self, BuildKit.cylinder(0.025, 0.03, 0.03, 10), Vector3(0.145, 0, 0),
			Pickup.pbr(Color(1.0, 0.35, 0.25), 0.5, 0.0, 8.0), Vector3(0, 0, PI / 2))
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.28, 0.18)
	_light.light_energy = 3.0
	_light.omni_range = 16.0
	_light.omni_attenuation = 1.3
	_light.shadow_enabled = false
	_light.position = Vector3(0.2, 0, 0)
	add_child(_light)
	_smoke = GPUParticles3D.new()
	_smoke.amount = 24
	_smoke.lifetime = 2.5
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 20.0
	pm.initial_velocity_min = 0.2
	pm.initial_velocity_max = 0.5
	pm.gravity = Vector3(0, 1.5, 0)
	pm.damping_min = 1.0
	pm.damping_max = 2.0
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	_smoke.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.05)
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/bubble.gdshader")
	sm.set_shader_parameter("tint", Color(1.0, 0.6, 0.5))
	q.material = sm
	_smoke.draw_pass_1 = q
	_smoke.position = Vector3(0.16, 0, 0)
	add_child(_smoke)


func _process(delta: float) -> void:
	_t += delta
	var fade := clampf((BURN - _t) / 8.0, 0.0, 1.0)
	_light.light_energy = (2.6 + sin(_t * 23.0) * 0.3 + sin(_t * 7.3) * 0.4) * fade
	_smoke.emitting = fade > 0.2
	if _t > BURN + 3.0:
		queue_free()
