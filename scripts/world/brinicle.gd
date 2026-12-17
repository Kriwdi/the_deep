class_name Brinicle
extends Node3D
## A brinicle (Frozen Trench): a hollow finger of ice growing down from the
## ice shelf around a sinking stream of super-cold brine. Where it reaches
## the floor the brine pools and freezes everything round it (a very cold
## patch in Zone.cold_spots). Brushing the column burns with cold: a little
## damage and a lot of lost warmth.

const TICK := 0.5
const DAMAGE := 5.0
const CHILL := 14.0

var zone: Zone
var top := 0.0       # y of the ice above
var bottom := 0.0    # y of the floor below
var seed_value := 0
var _tick := 0.0


func _ready() -> void:
	Logbook.tag(self, "brinicle")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var h := top - bottom
	var st := MeshLib.begin()
	var pts: Array = []
	var radii: Array = []
	var n := 10
	for i in n:
		var t := float(i) / (n - 1)
		pts.append(Vector3(sin(t * 5.0 + seed_value) * 0.25, h - h * t, cos(t * 4.0 + seed_value) * 0.25))
		radii.append(lerpf(1.6, 0.35, sqrt(t)) * rng.randf_range(0.85, 1.15))
	MeshLib.tube_into(st, pts, radii, 9, Color(0.5, 0.66, 0.82), Color(0.36, 0.55, 0.75), false)
	# The pool of frozen brine round its foot: a pale, glassy disc of ice
	# with a crust of frozen starfish.
	for k in 14:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.5, 3.5)
		MeshLib.puddle_into(st, Vector3(cos(a) * r, 0.0, sin(a) * r), rng.randf_range(0.4, 0.9) * 1.3, rng.randf_range(0.4, 0.9) * 1.3,
				0.07, Color(0.6, 0.72, 0.84), a * 7.0, Color(0.42, 0.56, 0.7))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.3
	m.metallic_specular = 0.5
	m.rim_enabled = true
	m.rim = 0.35
	m.emission_enabled = true
	m.emission = Color(0.25, 0.45, 0.7)
	m.emission_energy_multiplier = 0.25
	mi.material_override = m
	mi.visibility_range_end = 160.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.55, 0.8, 1.0)
	glow.light_energy = 0.5
	glow.omni_range = 6.0
	glow.shadow_enabled = false
	glow.position = Vector3(0, 1.0, 0)
	add_child(glow)
	if zone:
		zone.cold_spots.append({"c": global_position + Vector3(0, 1.5, 0), "r": 7.0, "temp": -6.0})


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = TICK
	for d in get_tree().get_nodes_in_group("divers"):
		var dv := d as Diver
		if dv.dead or not dv.is_local:
			continue
		var rel := dv.global_position - global_position
		if rel.y < -0.5 or rel.y > top - bottom:
			continue
		var t := clampf(rel.y / maxf(1.0, top - bottom), 0.0, 1.0)
		var r := lerpf(0.35, 1.6, sqrt(1.0 - t)) + 0.6
		if Vector2(rel.x, rel.z).length() < r:
			dv.warmth = maxf(0.0, dv.warmth - CHILL)
			dv.take_damage(DAMAGE, Vector3(rel.x, 0.3, rel.z).normalized() * 2.0, "msg_brinicle")
