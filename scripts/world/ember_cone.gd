class_name EmberCone
extends Node3D
## A small underwater volcano (Ember Rift, Caldera Heart): a cone of black
## rock with a glowing throat. On the shared clock it rumbles, then spits a
## volley of glowing lava bombs that arc out and crash down round it. Each
## bomb's landing spot comes from the seed and the cycle, so every peer
## sees the same volley; each peer only hurts its own diver.

const WARN := 3.0
const FLIGHT := 2.4
const BOMBS := 7
const HIT_R := 2.6
const DAMAGE := 26.0

var zone: Zone
var period := 32.0
var phase := 0.0
var reach := 24.0
var seed_value := 0
var _bombs: Array[MeshInstance3D] = []
var _targets: Array[Vector3] = []
var _cycle_done := -1
var _rumbled := -1
var _landed: Array[bool] = []
var _throat: OmniLight3D
var _marks: Array[MeshInstance3D] = []
var _mark_mat: StandardMaterial3D
const MARK_LEAD := 1.2  # seconds before the volley the landing spots glow


func _ready() -> void:
	Logbook.tag(self, "ember_cone")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := MeshLib.begin()
	var pts: Array = []
	var radii: Array = []
	for i in 6:
		var t := i / 5.0
		pts.append(Vector3(0, -1.0 + t * 6.0, 0))
		radii.append(lerpf(7.5, 1.6, pow(t, 0.7)))
	MeshLib.tube_into(st, pts, radii, 14, Color(0.1, 0.09, 0.09), Color(0.28, 0.16, 0.1), false)
	for k in 16:
		var a := rng.randf() * TAU
		var t2 := rng.randf_range(0.1, 0.8)
		var r: float = lerpf(7.5, 1.6, pow(t2, 0.7))
		MeshLib.sphere_into(st, Vector3(cos(a) * r, -1.0 + t2 * 6.0, sin(a) * r), Vector3.ONE * rng.randf_range(0.5, 1.2), Color(0.12, 0.1, 0.1), 6, 4)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	mi.material_override = SeaLife.reef_mat(0.35)
	mi.visibility_range_end = 220.0
	add_child(mi)
	BuildKit.mesh(self, BuildKit.cylinder(1.4, 1.4, 0.1, 12), Vector3(0, 4.95, 0), BuildKit.mat(Color(1.0, 0.45, 0.1), 4.0))
	_throat = OmniLight3D.new()
	_throat.light_color = Color(1.0, 0.45, 0.15)
	_throat.light_energy = 1.5
	_throat.omni_range = 14.0
	_throat.shadow_enabled = false
	_throat.position = Vector3(0, 6.0, 0)
	add_child(_throat)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 4.2
	cyl.height = 5.0
	cs.shape = cyl
	cs.position = Vector3(0, 1.2, 0)
	body.add_child(cs)
	add_child(body)
	var bm := BuildKit.mat(Color(1.0, 0.5, 0.15), 4.0)
	for i in BOMBS:
		var b := MeshInstance3D.new()
		b.mesh = BuildKit.low_poly_sphere(0.45, 7, 4)
		b.material_override = bm
		b.visible = false
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(b)
		_bombs.append(b)
		_targets.append(Vector3.ZERO)
		_landed.append(true)
	# Landing marks: a glowing ring on the floor under each bomb's arc, lit
	# just before the volley and growing until it lands, so a diver who
	# watches the floor can get out of the way.
	_mark_mat = StandardMaterial3D.new()
	_mark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mark_mat.no_depth_test = false
	_mark_mat.albedo_color = Color(1.0, 0.35, 0.08, 0.7)
	var tm := TorusMesh.new()
	tm.inner_radius = HIT_R - 0.25
	tm.outer_radius = HIT_R
	tm.rings = 24
	tm.ring_segments = 4
	for i in BOMBS:
		var mk := MeshInstance3D.new()
		mk.mesh = tm
		mk.material_override = _mark_mat
		mk.visible = false
		mk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mk.top_level = true
		add_child(mk)
		_marks.append(mk)


func _clock() -> Array:
	var t := WorldBuilder.clock(get_tree()) + phase
	return [fposmod(t, period), int(floor(t / period))]


func _aim(cyc: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash(seed_value * 7919 + cyc)
	for i in BOMBS:
		var a := r.randf() * TAU
		var d := r.randf_range(6.0, reach)
		var q := global_position + Vector3(cos(a) * d, 0, sin(a) * d)
		if zone:
			q.y = zone.floor_height(q.x, q.z)
		_targets[i] = q
		_landed[i] = false


func _process(_delta: float) -> void:
	var c := _clock()
	var ph: float = c[0]
	var cyc: int = c[1]
	var fire_at := period - FLIGHT - 0.6
	if ph > fire_at - WARN and ph < fire_at:
		_throat.light_energy = 1.5 + (ph - fire_at + WARN) * 1.2
		if _rumbled != cyc:
			_rumbled = cyc
			Sfx.play_at("rocks", global_position, 4.0, 0.45, 24.0, 220.0)
	else:
		_throat.light_energy = 1.5
	if ph >= fire_at - MARK_LEAD and _cycle_done != cyc:
		_cycle_done = cyc
		_aim(cyc)
	for i in BOMBS:
		var lit := ph >= fire_at - MARK_LEAD and _cycle_done == cyc and not _landed[i]
		_marks[i].visible = lit
		if lit:
			var k0 := clampf((ph - fire_at + MARK_LEAD) / (MARK_LEAD + FLIGHT), 0.0, 1.0)
			_marks[i].global_position = _targets[i] + Vector3(0, 0.15, 0)
			_marks[i].scale = Vector3.ONE * lerpf(0.4, 1.0, k0)
	_mark_mat.albedo_color.a = 0.45 + 0.35 * absf(sin(ph * 9.0))
	if ph < fire_at:
		for b in _bombs:
			b.visible = false
		return
	var start := global_position + Vector3(0, 5.2, 0)
	for i in BOMBS:
		var k := clampf((ph - fire_at - i * 0.08) / FLIGHT, 0.0, 1.0)
		var b := _bombs[i]
		if k <= 0.0 or _landed[i]:
			b.visible = false
			continue
		var tgt := _targets[i]
		var p := start.lerp(tgt, k)
		p.y += sin(k * PI) * (8.0 + start.distance_to(tgt) * 0.35)
		b.visible = true
		b.global_position = p
		b.rotation = Vector3(k * 9.0, k * 7.0, 0)
		if k >= 1.0:
			_landed[i] = true
			b.visible = false
			Sfx.play_at("rocks", tgt, 0.0, 1.4, 10.0, 90.0)
			var d := WorldBuilder.local_diver(get_tree())
			if d and not d.dead and d.global_position.distance_to(tgt) < HIT_R + 1.0:
				d.take_damage(DAMAGE, (d.global_position - tgt + Vector3(0, 1.5, 0)).normalized() * 7.0, "msg_bomb")
		else:
			# A bomb in flight burns whoever it passes through.
			var d2 := WorldBuilder.local_diver(get_tree())
			if d2 and not d2.dead and d2.global_position.distance_to(p) < 1.1:
				_landed[i] = true
				b.visible = false
				d2.take_damage(DAMAGE * 0.7, (d2.global_position - p).normalized() * 6.0, "msg_bomb")
