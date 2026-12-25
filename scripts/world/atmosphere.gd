class_name Atmosphere
extends Node
## Sky, sun, day cycle and the underwater look (GDD 4 day cycle, 5.7 light,
## 13 visual direction). Darkness grows with depth; in Zone 1 the time of
## day also changes brightness and surface temperature.

const DAY_LENGTH := 1440.0  # seconds for a full 24 h cycle (24 real minutes)

var use_day_cycle := true
var time_of_day := 0.3  # 0..1, 0.5 = noon
var day_factor := 1.0
var env := Environment.new()
var sun := DirectionalLight3D.new()
var _sky_mat := PanoramaSkyMaterial.new()
var horizon := Color(0.75, 0.85, 0.95)
var _snow: GPUParticles3D
## Stirred-up silt on arrival in a new zone: thick murk that settles (1 → 0).
var murk := 0.0
const MAX_FAR := 600.0
static var sky_light := 1.0  # the sun's share of the light (0 at night), for props


func _ready() -> void:
	# Photographed sky (CC0 HDRI, Poly Haven).
	_sky_mat.panorama = load("res://assets/ph/hdri/kloofendal_48d_partly_cloudy_puresky.hdr")
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.1
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_strength = 1.0
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.08
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	sun.rotation = Vector3(deg_to_rad(-50), deg_to_rad(30), 0)
	add_child(sun)
	_build_snow()
	apply_quality()


func apply_quality() -> void:
	var q := Options.quality()
	var lvl := Options.QUALITY.find(q)   # 0 low .. 3 ultra
	env.ssao_enabled = lvl >= 1
	env.ssao_radius = 1.0
	env.ssao_intensity = 1.3
	env.ssao_detail = 0.3   # the fine detail term blinks most on small movers
	# Screen-space indirect light only on Ultra, at full resolution: the
	# half-resolution pass made thin, moving things (fish, fronds) shimmer
	# with light and dark halos from one frame to the next.
	env.ssil_enabled = lvl >= 3
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.8
	env.ssr_enabled = false
	env.glow_enabled = lvl >= 1
	env.volumetric_fog_enabled = false
	env.set_meta("allow_volumetric", lvl >= 2)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = [DirectionalLight3D.SHADOW_ORTHOGONAL, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
			DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS][lvl]
	sun.directional_shadow_max_distance = [50.0, 70.0, 100.0, 140.0][lvl]
	# Blend the cascades and bias the shadow off the surfaces: no acne
	# crawling over swaying fronds and banking fish, no seam where a
	# cascade changes.
	sun.directional_shadow_blend_splits = lvl >= 1
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 2.0
	sun.directional_shadow_fade_start = 0.75
	# Screen-space effects at half resolution below Ultra; softer shadows above Low.
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM if lvl < 3 else RenderingServer.ENV_SSAO_QUALITY_HIGH,
			lvl < 3, 0.5, 2, 50, 300)
	RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_HIGH, false, 0.5, 4, 50, 300)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD if lvl == 0 else
			(RenderingServer.SHADOW_QUALITY_SOFT_LOW if lvl < 3 else RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM))
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD if lvl == 0 else
			(RenderingServer.SHADOW_QUALITY_SOFT_LOW if lvl < 3 else RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM))
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096, 4096][lvl], true)
	var vp := get_viewport()
	if vp:
		vp.positional_shadow_atlas_size = [1024, 2048, 4096, 4096][lvl]
	if _snow:
		_snow.amount = [150, 300, 500, 700][lvl]


## Floating particles around the camera (marine snow) – sells the depth.
func _build_snow() -> void:
	_snow = GPUParticles3D.new()
	_snow.amount = 500
	_snow.lifetime = 10.0
	_snow.preprocess = 10.0
	_snow.local_coords = false
	_snow.visibility_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(16, 10, 16)
	pm.direction = Vector3(0.3, -1, 0.1)
	pm.spread = 60.0
	pm.initial_velocity_min = 0.03
	pm.initial_velocity_max = 0.15
	pm.gravity = Vector3(0, -0.02, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.3
	pm.turbulence_noise_scale = 4.0
	pm.scale_min = 0.4
	pm.scale_max = 1.4
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.add_point(0.15, Color(1, 1, 1, 1))
	ramp.add_point(0.85, Color(1, 1, 1, 1))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = ramp
	pm.color_ramp = gt
	_snow.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.05)
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/marine_snow.gdshader")
	q.material = sm
	_snow.draw_pass_1 = q
	add_child(_snow)


func clock_text() -> String:
	var minutes := int(time_of_day * 24.0 * 60.0)
	return "%02d:%02d" % [minutes / 60, minutes % 60]


var clear_density := 0.03
var _far_cam: Camera3D


func update_for(cam_pos: Vector3, zone: Zone, delta: float) -> void:
	if use_day_cycle:
		time_of_day = fmod(time_of_day + delta / DAY_LENGTH, 1.0)
	var s := sin((time_of_day - 0.25) * TAU)  # 1 at noon, -1 at midnight
	day_factor = smoothstep(-0.15, 0.35, s) if use_day_cycle else 0.0
	zone.day_factor = day_factor

	var elev := maxf(s, 0.05) * 75.0
	sun.rotation = Vector3(-deg_to_rad(elev), deg_to_rad(30.0 + time_of_day * 120.0), 0)
	sun.light_color = Color(1.0, 0.6, 0.35).lerp(Color(1.0, 0.97, 0.9), smoothstep(0.0, 0.4, s))

	var sunset := clampf(1.0 - absf(s - 0.1) * 4.0, 0.0, 1.0) * 0.5
	horizon = Color(0.05, 0.06, 0.12).lerp(Color(0.75, 0.85, 0.95), day_factor).lerp(Color(1.0, 0.6, 0.4), sunset)
	# Only touch the sky when its brightness really changes: every change
	# re-filters the radiance map.
	var sky_e := snappedf(0.04 + 0.96 * day_factor, 0.05)
	if not is_equal_approx(sky_e, _sky_mat.energy_multiplier):
		_sky_mat.energy_multiplier = sky_e
	var light := 0.15 + 0.85 * day_factor
	if zone.ambient_light >= 0.0:
		light = zone.ambient_light
	var depth := maxf(0.0, Zone.SEA_LEVEL - cam_pos.y - zone.light_offset)
	var d01 := clampf(depth / 70.0, 0.0, 1.0)
	var pocket := zone.pocket_at(cam_pos)
	var under := cam_pos.y < zone.water_level_at(cam_pos)
	RenderingServer.global_shader_parameter_set("day_light", light)
	RenderingServer.global_shader_parameter_set("caustic_strength", 0.9 if zone.indoor else day_factor * 1.3)
	sky_light = day_factor
	_snow.global_position = cam_pos
	_snow.visible = under
	env.volumetric_fog_enabled = under and bool(env.get_meta("allow_volumetric", true))
	env.fog_aerial_perspective = 0.0
	env.tonemap_exposure = 1.1

	if under:
		var shallow := zone.water_shallow
		var deep := zone.water_deep
		var fc := shallow.lerp(deep, pow(d01, 0.6)) * light
		fc.a = 1.0
		env.background_mode = Environment.BG_COLOR
		env.background_color = fc
		env.fog_light_color = fc
		env.fog_light_energy = 1.0
		var silt := zone.silt.density_at(cam_pos) if zone.silt else 0.0
		clear_density = (0.03 + d01 * 0.045) * zone.fog_scale
		env.fog_density = clear_density + maxf(murk, silt) * 0.12
		env.fog_sky_affect = 1.0
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		var deep_amb := Color(0.12, 0.2, 0.4)
		if zone.ambient_tint.a > 0.0:
			deep_amb = zone.ambient_tint
		env.ambient_light_color = Color(0.5, 0.85, 0.95).lerp(deep_amb, maxf(d01, zone.ambient_tint.a))
		env.ambient_light_energy = light * (1.0 - d01 * 0.85) * 0.7 + 0.05
		sun.light_energy = day_factor * pow(1.0 - d01, 2.5) * 0.85
		env.volumetric_fog_density = (0.012 + d01 * 0.02) * zone.fog_scale
		env.volumetric_fog_albedo = fc.lightened(0.3)
		env.volumetric_fog_emission = Color(0, 0, 0)
		env.volumetric_fog_anisotropy = 0.6
		env.volumetric_fog_length = 40.0
		env.volumetric_fog_detail_spread = 1.5
		env.volumetric_fog_sky_affect = 0.0
		sun.light_volumetric_fog_energy = 0.4
	elif zone.indoor:
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.05, 0.06, 0.07)
		env.fog_density = 0.003
		env.fog_light_color = Color(0.2, 0.22, 0.25)
		env.fog_sky_affect = 0.0
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.78, 0.8, 0.86)
		env.ambient_light_energy = 0.45
		sun.light_energy = 0.0
	elif pocket:
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.02, 0.03, 0.05)
		env.fog_density = 0.01
		env.fog_light_color = Color(0.05, 0.07, 0.1)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.5, 0.55, 0.65)
		env.ambient_light_energy = 0.25
		sun.light_energy = 0.0
	else:
		env.background_mode = Environment.BG_SKY
		# Thin haze that takes the sky's own colour (aerial perspective), so
		# far hills fade into the horizon instead of glowing white over it.
		env.fog_density = 0.0011
		env.fog_light_color = horizon
		env.fog_aerial_perspective = 0.9
		env.tonemap_exposure = 0.88  # bright sun and sky: keep the land from bleaching
		env.fog_sky_affect = 0.0
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_sky_contribution = 1.0
		env.ambient_light_energy = 0.3 + 0.7 * day_factor
		sun.light_energy = day_factor * 1.6
	# Nothing the fog hides is drawn: the far plane sits where the clear
	# water's fog is solid (99.9 %; silt and murk only thicken it, they do
	# not pull the plane in, or far things would blink as the silt swirls).
	# It widens at once and closes in slowly. The sun casts no shadows once
	# too dim to see (with a gap, so they never flick on and off).
	if sun.light_energy > 0.05:
		sun.shadow_enabled = true
	elif sun.light_energy < 0.02:
		sun.shadow_enabled = false
	var cam := get_viewport().get_camera_3d()
	if cam:
		var want := far_for(clear_density if under else env.fog_density)
		if cam != _far_cam or want > cam.far:
			cam.far = want
		else:
			cam.far = lerpf(cam.far, want, 1.0 - exp(-0.8 * delta))
		_far_cam = cam


## The camera's far plane for an exponential fog of this density.
static func far_for(density: float) -> float:
	return clampf(6.9 / maxf(density, 0.0001), 90.0, MAX_FAR)
