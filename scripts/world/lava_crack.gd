class_name LavaCrack
extends Node3D
## A crack in the floor of the volcanic worlds (Ember Rift, Caldera Heart)
## with molten rock glowing far down in it. The water over it shimmers and
## scalds: swim low over one and it burns and lifts you off. The water
## round it is warm (Zone.cold_spots). It breathes on the shared clock:
## it smoulders, brightens and hisses, then flares high for a moment.

const TICK := 0.5
const DAMAGE := 7.0
const REACH := 1.4      # sideways from the seam
const HEIGHT := 2.4     # above the floor while it smoulders
const FLARE_H := 5.5    # above the floor while it flares
const PERIOD := 10.0    # it breathes: smoulder, swell, flare
const SWELL := 1.6      # seconds of warning (brightening, hiss)
const FLARE := 2.4

var zone: Zone
var pts: Array = []     # floor points of the seam (local, y up from floor)
var seed_value := 0
var _tick := 0.0
var _gm: StandardMaterial3D
var _lights: Array[OmniLight3D] = []
var _hissed := -1


func _ready() -> void:
	Logbook.tag(self, "lava_crack")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	# The seam: a glowing strip sunk a little into the floor, with dark
	# crusted lips on both sides.
	var st := MeshLib.begin()
	var crust := MeshLib.begin()
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var side := (b - a).cross(Vector3.UP).normalized()
		var wa := 0.25 + 0.2 * sin(i * 1.7 + seed_value)
		var wb := 0.25 + 0.2 * sin((i + 1) * 1.7 + seed_value)
		var hot := Color(0.55, 0.1, 0.02)  # cooling lips: dull red
		var hotter := Color(1.0, 0.62, 0.18)  # the molten seam
		st.set_color(hot)
		st.add_vertex(a - side * wa + Vector3(0, 0.03, 0))
		st.set_color(hotter)
		st.add_vertex(b + Vector3(0, 0.03, 0))
		st.set_color(hot)
		st.add_vertex(b - side * wb + Vector3(0, 0.03, 0))
		st.set_color(hotter)
		st.add_vertex(a + Vector3(0, 0.03, 0))
		st.set_color(hot)
		st.add_vertex(b + side * wb + Vector3(0, 0.03, 0))
		st.set_color(hotter)
		st.add_vertex(b + Vector3(0, 0.03, 0))
		st.set_color(hot)
		st.add_vertex(a - side * wa + Vector3(0, 0.03, 0))
		st.set_color(hotter)
		st.add_vertex(a + Vector3(0, 0.03, 0))
		st.set_color(hot)
		st.add_vertex(b + Vector3(0, 0.03, 0))
		st.set_color(hotter)
		st.add_vertex(a + Vector3(0, 0.03, 0))
		st.set_color(hot)
		st.add_vertex(a + side * wa + Vector3(0, 0.03, 0))
		st.set_color(hot)
		st.add_vertex(b + side * wb + Vector3(0, 0.03, 0))
		for s: float in [-1.0, 1.0]:
			for k in 2:
				var q: Vector3 = a.lerp(b, rng.randf()) + side * s * (wa + 0.25)
				MeshLib.sphere_into(crust, q, Vector3(rng.randf_range(0.25, 0.5), rng.randf_range(0.1, 0.25), rng.randf_range(0.25, 0.5)),
						Color(0.12, 0.1, 0.1), 6, 3)
	var glow := MeshInstance3D.new()
	glow.mesh = st.commit()
	var gm := StandardMaterial3D.new()
	gm.vertex_color_use_as_albedo = true
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	gm.albedo_color = Color(1.0, 0.8, 0.7)
	glow.material_override = gm
	_gm = gm
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.visibility_range_end = 160.0
	add_child(glow)
	var cm := MeshInstance3D.new()
	cm.mesh = MeshLib.finish(crust, true)
	cm.material_override = SeaLife.reef_mat(0.3)
	cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cm.visibility_range_end = 90.0
	add_child(cm)
	# A couple of lights along it, and the shimmer of hot water.
	for i in range(0, pts.size(), 3):
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.45, 0.15)
		l.light_energy = 1.4
		l.omni_range = 7.0
		l.shadow_enabled = false
		l.position = (pts[i] as Vector3) + Vector3(0, 0.8, 0)
		add_child(l)
		_lights.append(l)
	var mid: Vector3 = pts[pts.size() / 2]
	var sh := GPUParticles3D.new()
	sh.amount = 30
	sh.lifetime = 3.0
	sh.position = mid
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	var ext: Vector3 = ((pts[pts.size() - 1] as Vector3) - (pts[0] as Vector3)).abs() * 0.5
	pm.emission_box_extents = Vector3(maxf(ext.x, 0.5), 0.1, maxf(ext.z, 0.5))
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 10.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.4
	sh.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.07, 0.07)
	var bm := ShaderMaterial.new()
	bm.shader = preload("res://shaders/bubble.gdshader")
	qm.material = bm
	sh.draw_pass_1 = qm
	sh.visibility_aabb = AABB(Vector3(-10, -1, -10), Vector3(20, 10, 20))
	add_child(sh)
	if zone:
		zone.cold_spots.append({"c": global_position + mid + Vector3(0, 1.0, 0), "r": 6.0, "temp": 28.0})


## Where in its breath the seam is: [0 smoulder / 1 swell / 2 flare, 0..1
## through that phase, cycle]. Runs on the shared clock.
func breath(t: float) -> Array:
	var off := float(posmod(seed_value, 997)) * 0.37
	var u := t + off
	var ph := fposmod(u, PERIOD)
	var cyc := int(floor(u / PERIOD))
	var f0 := PERIOD - FLARE
	var s0 := f0 - SWELL
	if ph >= f0:
		return [2, (ph - f0) / FLARE, cyc]
	if ph >= s0:
		return [1, (ph - s0) / SWELL, cyc]
	return [0, ph / s0, cyc]


func _process(delta: float) -> void:
	var t := WorldBuilder.clock(get_tree())
	var b := breath(t)
	var st: int = b[0]
	var k: float = b[1]
	var heat := 1.0
	if st == 1:
		heat = 1.0 + k * 0.35 + 0.08 * sin(t * 30.0)
	elif st == 2:
		heat = 1.5 - k * 0.5
	_gm.albedo_color = Color(1.0, 0.8, 0.7) * heat
	for l in _lights:
		l.light_energy = 1.4 * heat
	var d := WorldBuilder.local_diver(get_tree())
	if st == 1 and _hissed != int(b[2]):
		_hissed = int(b[2])
		if d and d.global_position.distance_to(global_position) < 30.0:
			Sfx.play_at("hiss", global_position + (pts[pts.size() / 2] as Vector3), -4.0, 0.6, 8.0, 40.0)
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = TICK
	if d == null or d.dead:
		return
	var flaring := st == 2
	var hgt := FLARE_H if flaring else HEIGHT
	var lp := to_local(d.global_position)
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var bb: Vector3 = pts[i + 1]
		var ab := bb - a
		var tt := clampf((lp - a).dot(ab) / maxf(0.01, ab.length_squared()), 0.0, 1.0)
		var c := a + ab * tt
		var rel := lp - c
		if rel.y > -0.5 and rel.y < hgt and Vector2(rel.x, rel.z).length() < REACH:
			d.take_damage(DAMAGE * (1.6 if flaring else 1.0), Vector3(0, 6.0 if flaring else 3.5, 0), "msg_lava")
			return
