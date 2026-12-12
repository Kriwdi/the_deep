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
var _sky_mat := ProceduralSkyMaterial.new()


func _ready() -> void:
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.05
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	sun.rotation = Vector3(deg_to_rad(-50), deg_to_rad(30), 0)
	add_child(sun)


func clock_text() -> String:
	var minutes := int(time_of_day * 24.0 * 60.0)
	return "%02d:%02d" % [minutes / 60, minutes % 60]


func update_for(cam_pos: Vector3, zone: Zone, delta: float) -> void:
	if use_day_cycle:
		time_of_day = fmod(time_of_day + delta / DAY_LENGTH, 1.0)
	var s := sin((time_of_day - 0.25) * TAU)  # 1 at noon, -1 at midnight
	day_factor = smoothstep(-0.15, 0.35, s) if use_day_cycle else 0.0
	zone.day_factor = day_factor

	var elev := maxf(s, 0.05) * 75.0
	sun.rotation = Vector3(-deg_to_rad(elev), deg_to_rad(30.0 + time_of_day * 120.0), 0)
	sun.light_color = Color(1.0, 0.6, 0.35).lerp(Color(1.0, 0.97, 0.9), smoothstep(0.0, 0.4, s))

	var day_sky := Color(0.25, 0.55, 0.95)
	var night_sky := Color(0.02, 0.03, 0.08)
	_sky_mat.sky_top_color = night_sky.lerp(day_sky, day_factor)
	var sunset := clampf(1.0 - absf(s - 0.1) * 4.0, 0.0, 1.0) * 0.5
	_sky_mat.sky_horizon_color = Color(0.05, 0.06, 0.12).lerp(Color(0.75, 0.85, 0.95), day_factor) \
			.lerp(Color(1.0, 0.6, 0.4), sunset)
	_sky_mat.ground_horizon_color = _sky_mat.sky_horizon_color
	_sky_mat.ground_bottom_color = Color(0.05, 0.2, 0.3) * (0.2 + day_factor)

	var light := 0.15 + 0.85 * day_factor
	var depth := maxf(0.0, Zone.SEA_LEVEL - cam_pos.y)
	var d01 := clampf(depth / 70.0, 0.0, 1.0)
	var pocket := zone.pocket_at(cam_pos)
	var under := cam_pos.y < zone.water_level_at(cam_pos)

	if under:
		var shallow := Color(0.12, 0.62, 0.72)
		var deep := Color(0.01, 0.04, 0.12)
		var fc := shallow.lerp(deep, pow(d01, 0.6)) * light
		fc.a = 1.0
		env.background_mode = Environment.BG_COLOR
		env.background_color = fc
		env.fog_light_color = fc
		env.fog_light_energy = 1.0
		env.fog_density = 0.03 + d01 * 0.045
		env.fog_sky_affect = 1.0
		env.ambient_light_color = Color(0.5, 0.85, 0.95).lerp(Color(0.12, 0.2, 0.4), d01)
		env.ambient_light_energy = light * (1.0 - d01 * 0.9) * 0.55 + 0.03
		sun.light_energy = day_factor * pow(1.0 - d01, 2.5) * 0.85
	elif pocket:
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.02, 0.03, 0.05)
		env.fog_density = 0.01
		env.fog_light_color = Color(0.05, 0.07, 0.1)
		env.ambient_light_color = Color(0.5, 0.55, 0.65)
		env.ambient_light_energy = 0.25
		sun.light_energy = 0.0
	else:
		env.background_mode = Environment.BG_SKY
		env.fog_density = 0.002
		env.fog_light_color = _sky_mat.sky_horizon_color
		env.fog_sky_affect = 0.0
		env.ambient_light_color = Color(0.7, 0.8, 0.9)
		env.ambient_light_energy = 0.12 + 0.4 * day_factor
		sun.light_energy = day_factor * 1.0
