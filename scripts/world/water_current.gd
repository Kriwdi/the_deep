class_name WaterCurrent
extends Node3D
## A box of moving water that pushes divers (GDD 8: strong currents).
## Its look: long soft streaks that follow the flow and wander with
## turbulence, plus fine silt and plankton swept along with it.

var size := Vector3(12, 8, 30)
var force := Vector3(5, 0, 0)  # world-space acceleration
var streaks := 90
var _pm: ParticleProcessMaterial


var _silt_pm: ParticleProcessMaterial


func _ready() -> void:
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.2, Color(1, 1, 1, 1))
	fade.add_point(0.75, Color(1, 1, 1, 1))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	# Streaks: quads stretched along their velocity, facing the camera
	# around that axis.
	_pm = _flow_material(ramp, 4.0, 0.8, 1.15)
	_pm.particle_flag_align_y = true
	_pm.turbulence_enabled = true
	_pm.turbulence_noise_strength = 0.6
	_pm.turbulence_noise_scale = 6.0
	_pm.turbulence_noise_speed_random = 0.3
	_pm.turbulence_influence_min = 0.02
	_pm.turbulence_influence_max = 0.06
	var quad := QuadMesh.new()
	quad.size = Vector2(0.05, 1.6)
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/current_streak.gdshader")
	sm.render_priority = 1
	quad.material = sm
	var p := _particles(streaks, 4.0, _pm, quad)
	(quad.material as ShaderMaterial).set_shader_parameter("strength", 0.45)
	p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	# Silt and plankton carried along: many tiny specks.
	_silt_pm = _flow_material(ramp, 3.0, 0.5, 1.0)
	_silt_pm.scale_min = 0.6
	_silt_pm.scale_max = 1.4
	_silt_pm.turbulence_enabled = true
	_silt_pm.turbulence_noise_strength = 1.2
	_silt_pm.turbulence_noise_scale = 3.0
	_silt_pm.turbulence_influence_min = 0.05
	_silt_pm.turbulence_influence_max = 0.12
	var speck := QuadMesh.new()
	speck.size = Vector2(0.03, 0.03)
	var spm := StandardMaterial3D.new()
	spm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	spm.vertex_color_use_as_albedo = true
	spm.albedo_color = Color(0.85, 0.9, 0.8, 0.55)
	speck.material = spm
	_particles(int(streaks * 2.5), 3.0, _silt_pm, speck)
	_orient.call_deferred()


func _flow_material(ramp: Texture2D, life: float, v_min: float, v_max: float) -> ParticleProcessMaterial:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = size * 0.5
	pm.direction = force.normalized()
	pm.spread = 3.0
	pm.initial_velocity_min = force.length() * v_min
	pm.initial_velocity_max = force.length() * v_max
	pm.gravity = Vector3.ZERO
	pm.color_ramp = ramp
	return pm


func _particles(amount: int, life: float, pm: ParticleProcessMaterial, mesh: Mesh) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.visibility_aabb = AABB(-size, size * 2.0)
	p.process_material = pm
	p.draw_pass_1 = mesh
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


## The box may be rotated after _ready; particle directions are local.
func _orient() -> void:
	if is_inside_tree():
		var dir := (global_transform.basis.inverse() * force).normalized()
		_pm.direction = dir
		_silt_pm.direction = dir


func contains(p: Vector3) -> bool:
	var l := to_local(p)
	return absf(l.x) <= size.x * 0.5 and absf(l.y) <= size.y * 0.5 and absf(l.z) <= size.z * 0.5
