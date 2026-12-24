class_name LootCrate
extends Node3D
## A sunken container holding a few items. Four kinds, from common to rare:
##   wood      weathered wooden crate – everyday supplies
##   rust      rusty steel footlocker – more supplies, some coins
##   case      yellow waterproof diver's case – the good kit (medkits, batteries)
##   strongbox iron-bound captain's strongbox – valuables only (relics, coins, pearls)
## Divers open it with E. Every peer plays the same opening: the lock gives
## (hasp, latches or a padlock that falls off), the crate shudders, silt and
## trapped air burst from the seam, the lid swings up and settles, and the
## contents rise out of it one by one (the host spawns them as normal
## pickups when the lid is up, so everyone takes only what fits the bag).
## Contents are rolled from the zone seed. Closed crates leak a thin stream
## of air so they are easy to spot; a strongbox also glows faintly gold.

const WOOD := "wood"
const RUST := "rust"
const CASE := "case"
const STRONG := "strongbox"

const SIZES := {WOOD: Vector3(0.95, 0.58, 0.62), RUST: Vector3(1.05, 0.5, 0.56),
		CASE: Vector3(0.82, 0.36, 0.5), STRONG: Vector3(1.0, 0.52, 0.62)}
## Seconds for each phase of the opening: unlock, crack, swing.
const TIMING := {WOOD: [0.45, 0.35, 0.8], RUST: [0.6, 0.4, 0.9], CASE: [0.55, 0.3, 0.7], STRONG: [1.2, 0.5, 1.5]}
## How far the lid ends up open (radians).
const OPEN_ANGLE := {WOOD: 1.95, RUST: 1.9, CASE: 1.75, STRONG: 1.85}

var style := WOOD
var contents: Array = []  # item kinds
var opened := false
## Zone 4: a mimic looks like a strongbox but bites whoever opens it (its
## tells: no gold gleam, and the lid breathes).
var mimic := false
var _mimic_t := -1.0
var _idle_t := 0.0
var _breath := 4.0
var _body: Node3D
var _lid: Node3D
var _locks: Array[Node3D] = []
var _air: GPUParticles3D
var _glow: OmniLight3D
var _open_t := -1.0  # seconds into the opening animation (-1 = not opening)
var _phase := 0
var _drop_vel := Vector3.ZERO
var _lid_a := 0.0      # lid angle (opening, radians up) while the spring runs
var _lid_v := 0.0      # and its angular speed
var _spill: MeshInstance3D  # light pouring out of the open crate
var _spill_e := 0.0

## Colour of the light that spills out as the lid comes up.
const SPILL := {WOOD: Color(1.0, 0.78, 0.45), RUST: Color(0.55, 0.95, 0.85), CASE: Color(0.6, 0.9, 1.0), STRONG: Color(1.0, 0.8, 0.35)}
const SPILL_E := {WOOD: 0.35, RUST: 0.5, CASE: 0.6, STRONG: 1.3}


## When the host releases the contents: once the lid is well up.
static func release_time(s: String) -> float:
	var t: Array = TIMING.get(s, TIMING[WOOD])
	return float(t[0]) + float(t[1]) + float(t[2]) * 0.55


func _ready() -> void:
	add_to_group("interactable")
	var size: Vector3 = SIZES.get(style, SIZES[WOOD])
	var mat := _material()
	_body = Node3D.new()
	add_child(_body)
	var body := MeshInstance3D.new()
	body.mesh = MeshLib.cached("crate_body_" + style, func() -> ArrayMesh: return LootCrate.build_body(style, size))
	body.material_override = mat
	_body.add_child(body)
	_lid = Node3D.new()
	_lid.position = Vector3(0, size.y, -size.z * 0.5)  # hinge on the back edge
	_body.add_child(_lid)
	var lid := MeshInstance3D.new()
	lid.mesh = MeshLib.cached("crate_lid_" + style, func() -> ArrayMesh: return LootCrate.build_lid(style, size))
	lid.material_override = mat
	_lid.add_child(lid)
	_build_locks(size, mat)
	# A plain box collider: low and flat-topped, nothing to snag on.
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size + Vector3(0, 0.06 if style != STRONG else 0.16, 0)
	cs.shape = bs
	cs.position = Vector3(0, bs.size.y * 0.5, 0)
	sb.add_child(cs)
	add_child(sb)
	_air = _make_air(size)
	add_child(_air)
	# Light inside: gold for treasure, a faint cold gleam for the case.
	if mimic:
		_build_maw(size)
	if (style == STRONG and not mimic) or style == CASE:
		_glow = OmniLight3D.new()
		_glow.light_color = Color(1.0, 0.78, 0.35) if style == STRONG else Color(0.6, 0.9, 1.0)
		_glow.light_energy = 0.35 if style == STRONG else 0.0
		_glow.omni_range = 3.0
		_glow.shadow_enabled = false
		_glow.position = Vector3(0, size.y * 0.7, 0)
		add_child(_glow)
	if opened:
		_set_open_pose()


## Teeth along the rims and a dark gullet, hidden while the lid is shut.
func _build_maw(s: Vector3) -> void:
	var st := MeshLib.begin()
	var tooth := Color(0.82, 0.8, 0.7)
	var n := 9
	for i in n:
		var x := lerpf(-s.x * 0.42, s.x * 0.42, float(i) / (n - 1))
		var h := 0.09 + 0.05 * float(i % 2)
		MeshLib.tube_into(st, [Vector3(x, s.y - 0.02, s.z * 0.44), Vector3(x, s.y + h, s.z * 0.46)], [0.03, 0.004], 5, tooth)
	MeshLib.sphere_into(st, Vector3(0, s.y * 0.55, 0), Vector3(s.x * 0.4, s.y * 0.35, s.z * 0.38), Color(0.25, 0.04, 0.05), 10, 5)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	mi.material_override = SeaLife.reef_mat(0.4)
	_body.add_child(mi)
	var st2 := MeshLib.begin()
	for i in n:
		var x := lerpf(-s.x * 0.4, s.x * 0.4, float(i) / (n - 1)) + 0.03
		var h := 0.1 + 0.05 * float((i + 1) % 2)
		# Lid space: hinge at the back edge, the front edge at +Z.
		MeshLib.tube_into(st2, [Vector3(x, 0.0, s.z * 0.92), Vector3(x, -h, s.z * 0.9)], [0.03, 0.004], 5, tooth)
	var mi2 := MeshInstance3D.new()
	mi2.mesh = MeshLib.finish(st2, true)
	mi2.material_override = SeaLife.reef_mat(0.4)
	_lid.add_child(mi2)


func _material() -> Material:
	match style:
		WOOD:
			return SeaLife.textured_mat("rusty_metal_02", "wood_floor_deck", 0.6, 0.8, 0.9)
		STRONG:
			return SeaLife.textured_mat("rusty_metal_02", "wood_floor_deck", 0.5, 0.55, 0.85)
		CASE:
			return SeaLife.textured_mat("painted_metal_shutter", "", 0.4, 0.35, 0.35)
	return SeaLife.textured_mat("rusty_metal_02", "", 0.7, 0.55, 1.0)


## The parts that give way first: a hasp (wood), a latch (rust), two side
## latches (case) or a heavy padlock (strongbox). Each pivots at its top.
func _build_locks(s: Vector3, mat: Material) -> void:
	var hz := s.z * 0.5
	var spots: Array = []
	match style:
		CASE:
			spots = [Vector3(-s.x * 0.3, s.y - 0.02, hz + 0.02), Vector3(s.x * 0.3, s.y - 0.02, hz + 0.02)]
		_:
			spots = [Vector3(0, s.y - 0.01, hz + 0.02)]
	for p in spots:
		var pivot := Node3D.new()
		pivot.position = p
		_body.add_child(pivot)
		var mi := MeshInstance3D.new()
		mi.mesh = MeshLib.cached("crate_lock_" + style, func() -> ArrayMesh: return LootCrate.build_lock(style))
		mi.material_override = mat
		pivot.add_child(mi)
		_locks.append(pivot)


func _make_air(size: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 10
	p.lifetime = 4.0
	p.randomness = 0.5
	p.position = Vector3(size.x * 0.3, size.y + 0.05, size.z * 0.3)
	p.visibility_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 14, 4))
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 8.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 0.8
	pm.gravity = Vector3(0, 0.8, 0)
	pm.scale_min = 0.4
	pm.scale_max = 1.0
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.4
	pm.turbulence_influence_min = 0.03
	pm.turbulence_influence_max = 0.08
	p.process_material = pm
	p.draw_pass_1 = _bubble_quad(0.05)
	return p


static func _bubble_quad(size: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/bubble.gdshader")
	sm.set_shader_parameter("surface_y", 0.0)
	q.material = sm
	return q


func get_prompt() -> String:
	if opened:
		return ""
	return Loc.t("prompt_crate_" + style)


func interact(diver: Node) -> void:
	if opened:
		return
	var dive := get_tree().get_first_node_in_group("dive")
	if dive:
		dive.request_open_crate(name)


## Where the item with this index ends up: in a small arc above the crate.
func drop_point(i: int, n: int) -> Vector3:
	var u := (float(i) - (n - 1) * 0.5) * 0.45
	return global_transform * Vector3(u, 1.0 + 0.1 * (i % 2), 0.35)


## Where the items rise from: inside the crate.
func inside_point() -> Vector3:
	var s: Vector3 = SIZES.get(style, SIZES[WOOD])
	return global_transform * Vector3(0, s.y * 0.6, 0)


## Called on every peer when the host opens the crate.
func open(animate: bool) -> void:
	if opened and _open_t >= 0.0:
		return
	opened = true
	remove_from_group("interactable")
	if mimic:
		if animate:
			_mimic_t = 0.0
			Sfx.play("hiss", 0.5, -2.0)
		else:
			_lid.rotation.x = -0.9
		return
	if animate:
		_open_t = 0.0
		_phase = 0
		Sfx.play_at("crate", global_position, 0.0, 0.7 if style == STRONG else 1.0, 5.0)
		SeaLife.disturb(get_tree(), global_position, 10.0)
	else:
		_set_open_pose()


func _set_open_pose() -> void:
	_open_t = INF
	if _lid:
		_lid.rotation.x = -float(OPEN_ANGLE.get(style, 1.9))
	for l in _locks:
		if style == STRONG:
			l.visible = false
		else:
			l.rotation.x = -1.6
	if _air:
		_air.emitting = false
	if _glow:
		_glow.light_energy = 0.0
	remove_from_group("interactable")


func _process(delta: float) -> void:
	if mimic:
		_mimic_process(delta)
		return
	if _open_t < 0.0 or _open_t == INF:
		return
	_open_t += delta
	var tm: Array = TIMING.get(style, TIMING[WOOD])
	var t_unlock: float = tm[0]
	var t_crack: float = tm[1]
	var t_swing: float = tm[2]
	var angle: float = OPEN_ANGLE.get(style, 1.9)
	var t := _open_t
	if t < t_unlock:
		# 1) The lock gives way; the crate shudders against the silt.
		var u := t / t_unlock
		# Pressure builds (the crate squats a touch and trembles harder),
		# then the lock lets go.
		var shake := (0.4 + u * 0.8) * 0.01 * (2.0 if style == STRONG else 1.0)
		_body.position = Vector3(sin(t * 61.0) * shake, absf(sin(t * 37.0)) * shake, cos(t * 53.0) * shake)
		var sq := smoothstep(0.2, 0.95, u) * 0.035
		_body.scale = Vector3(1.0 + sq * 0.5, 1.0 - sq, 1.0 + sq * 0.5)
		for l in _locks:
			if style == STRONG:
				# The padlock rattles, then the shackle pops.
				l.rotation.z = sin(t * 40.0) * 0.25 * (1.0 - u)
			else:
				l.rotation.x = -1.6 * smoothstep(0.3, 1.0, u)
		return
	if _phase == 0:
		_phase = 1
		_body.position = Vector3.ZERO
		_body.scale = Vector3.ONE
		Sfx.play("click", 0.7 if style == STRONG else 1.0, -2.0)
		if style == STRONG and not _locks.is_empty():
			_drop_vel = Vector3(0.3, 0.6, 0.5)
	if style == STRONG and not _locks.is_empty():
		var lk := _locks[0]
		if lk.visible:
			_drop_vel.y -= 4.0 * delta
			lk.position += _drop_vel * delta
			lk.rotation.x += delta * 4.0
			if lk.position.y < 0.05:
				lk.visible = false
	if t < t_unlock + t_crack:
		# 2) The lid cracks open; trapped air and silt burst from the seam.
		var u2 := (t - t_unlock) / t_crack
		_lid.rotation.x = -0.12 * smoothstep(0.0, 1.0, u2) - sin(u2 * PI * 6.0) * 0.015
		if _phase == 1:
			_phase = 2
			Sfx.play("hiss", 0.8, -6.0)
			_puff(false)
		return
	if _phase == 2:
		_phase = 3
		Sfx.play("splash", 0.6 if style == STRONG else 0.8, -8.0)
		_puff(true)
		if _air:
			_air.emitting = false
		# The trapped air throws the lid up: a kick, then a damped spring
		# (slowed by the water) carries it past its rest and back.
		_lid_a = 0.12
		_lid_v = angle * (3.6 if style != STRONG else 2.6)
		_make_spill()
	# 3) The lid swings up, hits its stop, bounces and settles.
	var u3 := clampf((t - t_unlock - t_crack) / t_swing, 0.0, 1.0)
	var stiff := 26.0 if style != STRONG else 18.0
	var damp := 5.5
	var steps := maxi(1, int(ceil(delta / 0.008)))
	var h := delta / steps
	for k in steps:
		_lid_v += ((angle - _lid_a) * stiff - _lid_v * damp) * h
		_lid_a += _lid_v * h
		var stop := angle + 0.22
		if _lid_a > stop:
			# Against the hinge stop (or the strap): a knock and a rebound.
			_lid_a = stop
			if _lid_v > 1.0:
				Sfx.play_at("click", global_position, -10.0, 0.6, 3.0, 20.0)
				_body.position.y = -0.012
			_lid_v = -absf(_lid_v) * 0.35
	_lid.rotation.x = -_lid_a
	_body.position = _body.position.lerp(Vector3.ZERO, 1.0 - exp(-14.0 * delta))
	# Light pours out as it opens, then dims to a gleam.
	var bloom := sin(minf(u3 * 1.6, 1.0) * PI * 0.5) * (1.0 - smoothstep(0.45, 1.0, u3) * 0.75)
	if _glow:
		var peak := 2.6 if style == STRONG else 1.2
		_glow.light_energy = peak * bloom
	_set_spill(bloom)
	if u3 >= 1.0 and absf(_lid_v) < 0.05 and absf(_lid_a - angle) < 0.02:
		_lid.rotation.x = -angle
		_open_t = INF
		_body.position = Vector3.ZERO
		var tw := create_tween().set_parallel(true)
		if _glow:
			tw.tween_property(_glow, "light_energy", 0.0, 4.0)
		tw.tween_method(_set_spill, bloom, 0.0, 3.0)


## A soft cone of light rising out of the opened crate (additive, not lit,
## fogged so it never glares from afar).
func _make_spill() -> void:
	if _spill:
		return
	var s: Vector3 = SIZES.get(style, SIZES[WOOD])
	var cm := CylinderMesh.new()
	cm.top_radius = maxf(s.x, s.z) * 0.55
	cm.bottom_radius = minf(s.x, s.z) * 0.38
	cm.height = 1.6
	cm.radial_segments = 16
	cm.cap_top = false
	cm.cap_bottom = false
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/crate_spill.gdshader")
	m.set_shader_parameter("color", SPILL.get(style, Color.WHITE))
	cm.material = m
	_spill = MeshInstance3D.new()
	_spill.mesh = cm
	_spill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spill.position = Vector3(0, s.y * 0.75 + 0.8, 0)
	add_child(_spill)


func _set_spill(e: float) -> void:
	_spill_e = e
	if _spill == null:
		return
	var m := (_spill.mesh as CylinderMesh).material as ShaderMaterial
	m.set_shader_parameter("energy", e * float(SPILL_E.get(style, 0.5)) * 0.55)
	_spill.visible = e > 0.01
	_spill.scale = Vector3(1.0, 0.6 + e * 0.4, 1.0)


## The mimic: the lid breathes while shut; opened, it gapes, chomps three
## times (the first one bites anyone in front of it) and stays agape.
func _mimic_process(delta: float) -> void:
	_idle_t += delta
	if _mimic_t < 0.0:
		_lid.rotation.x = -0.03 - 0.035 * (0.5 + 0.5 * sin(_idle_t * 1.4))
		# Now and then it breathes out a thin stream of bubbles from the
		# seam: the one tell a careful diver can spot.
		_breath -= delta
		if _breath <= 0.0:
			_breath = randf_range(5.0, 9.0)
			var cam := get_viewport().get_camera_3d()
			if cam and cam.global_position.distance_to(global_position) < 18.0:
				_puff(false)
		return
	_mimic_t += delta
	var t := _mimic_t
	var gape := 1.25
	if t < 0.18:
		_lid.rotation.x = -gape * (t / 0.18)
	elif t < 1.6:
		var c := (t - 0.18) / 1.42 * 3.0  # three chomps
		_lid.rotation.x = -gape * absf(cos(c * PI)) * (1.0 - (t - 0.18) / 1.42 * 0.3)
		_body.position = Vector3(sin(t * 50.0), 0.4 * absf(sin(t * 33.0)), cos(t * 44.0)) * 0.03
		if t - delta < 0.3 and t >= 0.3:
			_bite()
	else:
		_body.position = Vector3.ZERO
		_lid.rotation.x = lerpf(_lid.rotation.x, -0.9, delta * 3.0)


func _bite() -> void:
	Sfx.play("click", 0.4, 2.0)
	_puff(true)
	var front := global_transform.basis * Vector3(0, 0, 1)
	for d in get_tree().get_nodes_in_group("divers"):
		var dv := d as Diver
		if dv == null or not dv.is_local or dv.dead:
			continue
		var to := dv.global_position - global_position
		if to.length() < 2.6:
			dv.take_damage(30.0, (to.normalized() + front * 0.5 + Vector3.UP * 0.3).normalized() * 6.0, "msg_mimic")


## Silt and air bursting out: a thin puff from the seam, then a big one when
## the lid swings up.
func _puff(big: bool) -> void:
	var s: Vector3 = SIZES.get(style, SIZES[WOOD])
	var p := GPUParticles3D.new()
	p.amount = 26 if big else 12
	p.lifetime = 2.2
	p.one_shot = true
	p.explosiveness = 0.9
	p.position = Vector3(0, s.y, 0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(s.x * 0.42, 0.04, s.z * 0.4)
	pm.direction = Vector3(0, 1, 0.3)
	pm.spread = 50.0 if big else 70.0
	pm.initial_velocity_min = 0.6 if big else 0.3
	pm.initial_velocity_max = 1.6 if big else 0.8
	pm.gravity = Vector3(0, 1.2, 0)
	pm.damping_min = 1.0
	pm.damping_max = 2.0
	pm.scale_min = 0.5
	pm.scale_max = 1.5
	p.process_material = pm
	p.draw_pass_1 = _bubble_quad(0.06)
	add_child(p)
	p.emitting = true
	# Silt: a few dark, slow, soft puffs that hang in the water.
	var silt := GPUParticles3D.new()
	silt.amount = 10 if big else 5
	silt.lifetime = 3.5
	silt.one_shot = true
	silt.explosiveness = 0.8
	silt.position = Vector3(0, s.y * 0.8, 0)
	var sp := ParticleProcessMaterial.new()
	sp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	sp.emission_box_extents = Vector3(s.x * 0.5, 0.05, s.z * 0.5)
	sp.direction = Vector3(0, 0.4, 0)
	sp.spread = 90.0
	sp.initial_velocity_min = 0.2
	sp.initial_velocity_max = 0.5
	sp.damping_min = 0.4
	sp.damping_max = 0.8
	sp.scale_min = 0.6
	sp.scale_max = 1.2
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.0))
	ramp.add_point(0.15, Color(1, 1, 1, 0.55))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = ramp
	sp.color_ramp = gt
	silt.process_material = sp
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	var mm := ShaderMaterial.new()
	mm.shader = preload("res://shaders/murk.gdshader")
	mm.set_shader_parameter("tint", Color(0.32, 0.3, 0.24))
	q.material = mm
	silt.draw_pass_1 = q
	add_child(silt)
	silt.emitting = true
	if big:
		# A ring of silt rolling out over the floor round the crate.
		var ring := GPUParticles3D.new()
		ring.amount = 16
		ring.lifetime = 3.0
		ring.one_shot = true
		ring.explosiveness = 0.95
		ring.position = Vector3(0, 0.1, 0)
		var rp := ParticleProcessMaterial.new()
		rp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		rp.emission_ring_axis = Vector3.UP
		rp.emission_ring_radius = maxf(s.x, s.z) * 0.55
		rp.emission_ring_inner_radius = maxf(s.x, s.z) * 0.45
		rp.emission_ring_height = 0.05
		rp.radial_velocity_min = 0.6
		rp.radial_velocity_max = 1.1
		rp.direction = Vector3(0, 0.15, 0)
		rp.spread = 10.0
		rp.initial_velocity_min = 0.0
		rp.initial_velocity_max = 0.1
		rp.damping_min = 0.6
		rp.damping_max = 0.9
		rp.scale_min = 0.6
		rp.scale_max = 1.1
		rp.color_ramp = gt
		ring.process_material = rp
		ring.draw_pass_1 = q
		add_child(ring)
		ring.emitting = true
		ring.create_tween().tween_callback(ring.queue_free).set_delay(4.0)
	# Tweens on the effects themselves: they die with them if the zone is left.
	p.create_tween().tween_callback(p.queue_free).set_delay(4.0)
	silt.create_tween().tween_callback(silt.queue_free).set_delay(4.0)


# ---------------------------------------------------------------- meshes

static func _plank_col(i: int, base: Color) -> Color:
	var v := fposmod(sin(float(i) * 78.233) * 43758.5453, 1.0)
	return base.darkened(0.05 + v * 0.22)


## The open-topped body: wooden planks with corner posts and iron straps, or
## a ribbed steel footlocker with handles and a latch plate.
static func build_body(style: String, s: Vector3) -> ArrayMesh:
	if style == CASE:
		return _case_body(s)
	if style == STRONG:
		return _strong_body(s)
	var st := MeshLib.begin()
	var hx := s.x * 0.5
	var hz := s.z * 0.5
	var t := 0.035
	if style == WOOD:
		var wood := Color(0.62, 0.42, 0.26)
		var iron := Color(0.33, 0.3, 0.28)
		var rows := 4
		var ph := s.y / rows
		var i := 0
		for r in rows:
			var y := ph * (r + 0.5)
			# Long sides (front/back) and short sides, a small gap between planks.
			for sz in [-1.0, 1.0]:
				MeshLib.box_into(st, Vector3(0, y, sz * (hz - t * 0.5)), Vector3(hx - 0.02, ph * 0.45, t * 0.5), _plank_col(i, wood))
				i += 1
			for sx in [-1.0, 1.0]:
				MeshLib.box_into(st, Vector3(sx * (hx - t * 0.5), y, 0), Vector3(t * 0.5, ph * 0.45, hz - 0.02), _plank_col(i, wood))
				i += 1
		MeshLib.box_into(st, Vector3(0, 0.02, 0), Vector3(hx - 0.01, 0.02, hz - 0.01), wood.darkened(0.35))
		# Corner posts.
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				MeshLib.box_into(st, Vector3(sx * (hx - 0.03), s.y * 0.5, sz * (hz - 0.03)), Vector3(0.045, s.y * 0.5, 0.045), _plank_col(i, wood).darkened(0.1))
				i += 1
		# Iron straps around the body, rust-dark.
		for sx in [-0.62, 0.62]:
			for sz in [-1.0, 1.0]:
				MeshLib.box_into(st, Vector3(sx * hx, s.y * 0.5, sz * (hz + 0.004)), Vector3(0.03, s.y * 0.5 + 0.005, 0.006), iron)
			MeshLib.box_into(st, Vector3(sx * hx, 0.004, 0), Vector3(0.03, 0.006, hz), iron)
		# Rope handles on the short sides.
		for sx in [-1.0, 1.0]:
			var pts: Array = []
			for k in 7:
				var a := PI * float(k) / 6.0
				pts.append(Vector3(sx * (hx + 0.02 + sin(a) * 0.05), s.y * 0.62 - sin(a) * 0.06, cos(a) * 0.12))
			MeshLib.tube_into(st, pts, [0.014, 0.014, 0.014, 0.014, 0.014, 0.014, 0.014], 5, Color(0.55, 0.5, 0.38), Color(0.55, 0.5, 0.38), false)
	else:
		var steel := Color(0.42, 0.4, 0.37)
		var dark := Color(0.22, 0.21, 0.2)
		for sz in [-1.0, 1.0]:
			MeshLib.box_into(st, Vector3(0, s.y * 0.5, sz * (hz - t * 0.5)), Vector3(hx, s.y * 0.5, t * 0.5), steel)
		for sx in [-1.0, 1.0]:
			MeshLib.box_into(st, Vector3(sx * (hx - t * 0.5), s.y * 0.5, 0), Vector3(t * 0.5, s.y * 0.5, hz), steel.darkened(0.08))
		MeshLib.box_into(st, Vector3(0, 0.02, 0), Vector3(hx, 0.02, hz), dark)
		# Pressed ribs on the long sides, a rim band and feet.
		for k in 5:
			var x := lerpf(-hx + 0.14, hx - 0.14, float(k) / 4.0)
			for sz in [-1.0, 1.0]:
				MeshLib.box_into(st, Vector3(x, s.y * 0.48, sz * (hz + 0.008)), Vector3(0.025, s.y * 0.34, 0.012), steel.lightened(0.06))
		for sz in [-1.0, 1.0]:
			MeshLib.box_into(st, Vector3(0, s.y - 0.03, sz * (hz + 0.01)), Vector3(hx + 0.01, 0.03, 0.014), dark)
			MeshLib.box_into(st, Vector3(0, 0.035, sz * (hz + 0.01)), Vector3(hx + 0.01, 0.03, 0.014), dark)
		for sx in [-1.0, 1.0]:
			MeshLib.box_into(st, Vector3(sx * (hx + 0.01), s.y - 0.03, 0), Vector3(0.014, 0.03, hz + 0.01), dark)
			# Side handles (fold-down bars).
			MeshLib.box_into(st, Vector3(sx * (hx + 0.035), s.y * 0.66, 0), Vector3(0.012, 0.012, 0.11), dark)
			for hzs in [-0.1, 0.1]:
				MeshLib.box_into(st, Vector3(sx * (hx + 0.02), s.y * 0.66, hzs), Vector3(0.02, 0.012, 0.012), dark)
		# Latch plate on the front.
		MeshLib.box_into(st, Vector3(0, s.y - 0.09, hz + 0.02), Vector3(0.07, 0.06, 0.01), Color(0.5, 0.42, 0.3))
	return MeshLib.finish(st, false)


## Lid built around its hinge (origin on the back top edge, opening upwards).
static func build_lid(style: String, s: Vector3) -> ArrayMesh:
	if style == CASE:
		return _case_lid(s)
	if style == STRONG:
		return _strong_lid(s)
	var st := MeshLib.begin()
	var hx := s.x * 0.5
	var z0 := s.z * 0.5  # lid centre from the hinge
	if style == WOOD:
		var wood := Color(0.6, 0.4, 0.25)
		var n := 5
		for k in n:
			var z := (float(k) + 0.5) / n * s.z
			MeshLib.box_into(st, Vector3(0, 0.025, z), Vector3(hx + 0.01, 0.025, s.z / n * 0.46), _plank_col(40 + k, wood))
		for sx in [-0.62, 0.62]:
			MeshLib.box_into(st, Vector3(sx * hx, 0.054, z0), Vector3(0.03, 0.006, z0 + 0.01), Color(0.33, 0.3, 0.28))
		MeshLib.box_into(st, Vector3(0, 0.054, z0), Vector3(hx - 0.05, 0.006, 0.03), Color(0.33, 0.3, 0.28))
	else:
		var steel := Color(0.4, 0.38, 0.35)
		MeshLib.box_into(st, Vector3(0, 0.03, z0), Vector3(hx + 0.015, 0.03, z0 + 0.015), steel)
		MeshLib.box_into(st, Vector3(0, 0.065, z0), Vector3(hx - 0.06, 0.008, z0 - 0.06), steel.lightened(0.05))
		for k in 3:
			var x := lerpf(-hx + 0.2, hx - 0.2, float(k) / 2.0)
			MeshLib.box_into(st, Vector3(x, 0.075, z0), Vector3(0.02, 0.008, z0 - 0.05), steel.darkened(0.15))
		for sx in [-0.7, 0.7]:
			MeshLib.tube_into(st, [Vector3(sx * hx - 0.06, 0.0, -0.01), Vector3(sx * hx + 0.06, 0.0, -0.01)], [0.018, 0.018], 6, Color(0.25, 0.23, 0.21))
	return MeshLib.finish(st, false)


## Lock parts, hanging from their pivot down the front face.
static func build_lock(style: String) -> ArrayMesh:
	var st := MeshLib.begin()
	match style:
		WOOD:
			var iron := Color(0.33, 0.3, 0.28)
			MeshLib.box_into(st, Vector3(0, -0.06, 0), Vector3(0.035, 0.06, 0.008), iron)
			MeshLib.tube_into(st, [Vector3(-0.025, -0.1, 0.012), Vector3(0, -0.125, 0.02), Vector3(0.025, -0.1, 0.012)], [0.008, 0.008, 0.008], 4, iron)
		RUST:
			MeshLib.box_into(st, Vector3(0, -0.05, 0), Vector3(0.055, 0.05, 0.012), Color(0.5, 0.42, 0.3))
			MeshLib.box_into(st, Vector3(0, -0.085, 0.014), Vector3(0.02, 0.012, 0.01), Color(0.3, 0.27, 0.24))
		CASE:
			MeshLib.box_into(st, Vector3(0, -0.045, 0.004), Vector3(0.045, 0.045, 0.014), Color(0.08, 0.08, 0.09))
			MeshLib.box_into(st, Vector3(0, -0.08, 0.02), Vector3(0.03, 0.008, 0.008), Color(0.55, 0.55, 0.58))
		STRONG:
			var arc: Array = []
			var rad: Array = []
			for k in 9:
				var a := PI * float(k) / 8.0
				arc.append(Vector3(cos(a) * 0.045, -0.07 + sin(a) * 0.06, 0.02))
				rad.append(0.011)
			MeshLib.tube_into(st, arc, rad, 5, Color(0.55, 0.55, 0.55))
			MeshLib.box_into(st, Vector3(0, -0.13, 0.02), Vector3(0.07, 0.065, 0.03), Color(0.62, 0.48, 0.2))
			MeshLib.box_into(st, Vector3(0, -0.14, 0.052), Vector3(0.012, 0.022, 0.004), Color(0.05, 0.05, 0.05))
	return MeshLib.finish(st, false)


# ---- waterproof case: yellow shell, black bumpers, ribs and handles

const CASE_YELLOW := Color(0.95, 0.72, 0.12)
const CASE_BLACK := Color(0.1, 0.1, 0.11)


static func _case_body(s: Vector3) -> ArrayMesh:
	var st := MeshLib.begin()
	var hx := s.x * 0.5
	var hz := s.z * 0.5
	var h := s.y
	MeshLib.box_into(st, Vector3(0, h * 0.5, 0), Vector3(hx, h * 0.5, hz), CASE_YELLOW)
	# Dark foam tray, seen when open.
	MeshLib.box_into(st, Vector3(0, h + 0.002, 0), Vector3(hx - 0.04, 0.004, hz - 0.04), Color(0.13, 0.13, 0.14))
	for k in 4:
		var x := lerpf(-hx + 0.12, hx - 0.12, float(k) / 3.0)
		for sz in [-1.0, 1.0]:
			MeshLib.box_into(st, Vector3(x, h * 0.45, sz * (hz + 0.01)), Vector3(0.025, h * 0.35, 0.012), CASE_YELLOW.darkened(0.12))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			MeshLib.box_into(st, Vector3(sx * (hx - 0.02), h * 0.5, sz * (hz - 0.02)), Vector3(0.035, h * 0.5 + 0.005, 0.035), CASE_BLACK)
		var hp: Array = [Vector3(sx * (hx + 0.01), h * 0.62, -0.08), Vector3(sx * (hx + 0.05), h * 0.62, -0.05),
				Vector3(sx * (hx + 0.05), h * 0.62, 0.05), Vector3(sx * (hx + 0.01), h * 0.62, 0.08)]
		MeshLib.tube_into(st, hp, [0.014, 0.014, 0.014, 0.014], 5, CASE_BLACK)
	MeshLib.box_into(st, Vector3(0, h - 0.012, 0), Vector3(hx + 0.008, 0.012, hz + 0.008), CASE_BLACK)
	# Pressure valve on the front.
	MeshLib.tube_into(st, [Vector3(0, h * 0.45, hz), Vector3(0, h * 0.45, hz + 0.03)], [0.03, 0.03], 10, Color(0.5, 0.5, 0.52))
	return MeshLib.finish(st, false)


static func _case_lid(s: Vector3) -> ArrayMesh:
	var st := MeshLib.begin()
	var hx := s.x * 0.5
	var z0 := s.z * 0.5
	MeshLib.box_into(st, Vector3(0, 0.05, z0), Vector3(hx, 0.05, z0), CASE_YELLOW)
	MeshLib.box_into(st, Vector3(0, 0.106, z0), Vector3(hx - 0.06, 0.008, z0 - 0.06), CASE_YELLOW.darkened(0.08))
	for k in 3:
		var x := lerpf(-hx + 0.16, hx - 0.16, float(k) / 2.0)
		MeshLib.box_into(st, Vector3(x, 0.112, z0), Vector3(0.02, 0.008, z0 - 0.05), CASE_YELLOW.darkened(0.15))
	var hp: Array = [Vector3(-0.12, 0.1, z0 + 0.05), Vector3(-0.1, 0.15, z0 + 0.05), Vector3(0.1, 0.15, z0 + 0.05), Vector3(0.12, 0.1, z0 + 0.05)]
	MeshLib.tube_into(st, hp, [0.016, 0.016, 0.016, 0.016], 6, CASE_BLACK)
	MeshLib.box_into(st, Vector3(hx * 0.5, 0.122, z0 - 0.06), Vector3(0.08, 0.003, 0.05), Color(0.9, 0.9, 0.88))
	for sx in [-0.6, 0.6]:
		MeshLib.tube_into(st, [Vector3(sx * hx - 0.05, 0.0, -0.01), Vector3(sx * hx + 0.05, 0.0, -0.01)], [0.016, 0.016], 6, CASE_BLACK)
	return MeshLib.finish(st, false)


# ---- captain's strongbox: dark planks, iron straps, a barrel-top lid

const BOX_WOOD := Color(0.45, 0.27, 0.17)
const BOX_IRON := Color(0.2, 0.2, 0.21)
const BOX_GOLD := Color(0.75, 0.58, 0.25)


static func _strong_body(s: Vector3) -> ArrayMesh:
	var st := MeshLib.begin()
	var hx := s.x * 0.5
	var hz := s.z * 0.5
	var t := 0.04
	var rows := 3
	var ph := s.y / rows
	var i := 0
	for r in rows:
		var y := ph * (r + 0.5)
		for sz in [-1.0, 1.0]:
			MeshLib.box_into(st, Vector3(0, y, sz * (hz - t * 0.5)), Vector3(hx - 0.02, ph * 0.47, t * 0.5), _plank_col(i, BOX_WOOD))
			i += 1
		for sx in [-1.0, 1.0]:
			MeshLib.box_into(st, Vector3(sx * (hx - t * 0.5), y, 0), Vector3(t * 0.5, ph * 0.47, hz - 0.02), _plank_col(i, BOX_WOOD))
			i += 1
	MeshLib.box_into(st, Vector3(0, 0.03, 0), Vector3(hx - 0.01, 0.03, hz - 0.01), BOX_WOOD.darkened(0.4))
	# Red velvet lining and a heap of coins glimpsed inside.
	MeshLib.box_into(st, Vector3(0, s.y * 0.35, 0), Vector3(hx - 0.05, 0.01, hz - 0.05), Color(0.35, 0.05, 0.08))
	for k in 14:
		var a := float(k) * 2.4
		var rr := 0.05 + 0.025 * float(k % 5)
		MeshLib.box_into(st, Vector3(cos(a) * rr * 2.0, s.y * 0.37 + 0.008 * float(k % 3), sin(a) * rr), Vector3(0.025, 0.004, 0.025), BOX_GOLD,
				Basis(Vector3.UP, a))
	for sx in [-0.6, 0.0, 0.6]:
		for sz in [-1.0, 1.0]:
			MeshLib.box_into(st, Vector3(sx * hx, s.y * 0.5, sz * (hz + 0.006)), Vector3(0.035, s.y * 0.5 + 0.006, 0.007), BOX_IRON)
		MeshLib.box_into(st, Vector3(sx * hx, 0.005, 0), Vector3(0.035, 0.007, hz + 0.006), BOX_IRON)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			MeshLib.box_into(st, Vector3(sx * (hx - 0.03), s.y * 0.5, sz * (hz - 0.03)), Vector3(0.05, s.y * 0.5 + 0.01, 0.05), BOX_IRON)
			MeshLib.box_into(st, Vector3(sx * (hx - 0.03), s.y - 0.03, sz * (hz - 0.03)), Vector3(0.056, 0.03, 0.056), BOX_GOLD)
		# Heavy ring handles.
		var ring: Array = []
		var rad: Array = []
		for k in 13:
			var a := TAU * float(k) / 12.0
			ring.append(Vector3(sx * (hx + 0.03), s.y * 0.55 + sin(a) * 0.07, cos(a) * 0.07))
			rad.append(0.012)
		MeshLib.tube_into(st, ring, rad, 5, BOX_IRON, BOX_IRON, false)
	MeshLib.box_into(st, Vector3(0, s.y - 0.06, hz + 0.012), Vector3(0.09, 0.07, 0.01), BOX_IRON)
	return MeshLib.finish(st, false)


static func _strong_lid(s: Vector3) -> ArrayMesh:
	var st := MeshLib.begin()
	var hx := s.x * 0.5
	var z0 := s.z * 0.5
	var arch := 0.16
	var n := 7
	for k in n:
		var a := PI * (float(k) + 0.5) / n
		var z := z0 - cos(a) * z0
		var y := sin(a) * arch
		var dz := z0 * sin(a)
		var dy := arch * cos(a)
		var seg := Vector2(dz, dy).length() * PI / n
		var b := Basis(Vector3.RIGHT, atan2(-dy, dz))
		MeshLib.box_into(st, Vector3(0, y, z), Vector3(hx + 0.01, 0.022, seg * 0.52), _plank_col(60 + k, BOX_WOOD), b)
	# Flat end caps so the arch is closed at the sides.
	for sx in [-1.0, 1.0]:
		for k in 4:
			var zz := s.z * (float(k) + 0.5) / 4.0
			var hh := sqrt(maxf(0.0, 1.0 - pow((zz - z0) / z0, 2.0))) * arch
			MeshLib.box_into(st, Vector3(sx * (hx - 0.01), hh * 0.5, zz), Vector3(0.015, hh * 0.5, s.z / 8.0), _plank_col(80 + k, BOX_WOOD).darkened(0.1))
	for sx in [-0.6, 0.0, 0.6]:
		var pts: Array = []
		var rad: Array = []
		for k in 13:
			var a := PI * float(k) / 12.0
			pts.append(Vector3(sx * hx, sin(a) * (arch + 0.026), z0 - cos(a) * (z0 + 0.008)))
			rad.append(0.02)
		MeshLib.tube_into(st, pts, rad, 4, BOX_IRON)
	MeshLib.box_into(st, Vector3(0, 0.0, s.z + 0.005), Vector3(hx + 0.012, 0.02, 0.01), BOX_IRON)
	MeshLib.box_into(st, Vector3(0, -0.04, s.z + 0.014), Vector3(0.05, 0.045, 0.008), BOX_GOLD)
	return MeshLib.finish(st, false)
