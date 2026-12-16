class_name Sentinel
extends Node3D
## A guardian statue of the lost city (Zone 5). Its head turns slowly from
## side to side and its single eye throws a pale beam into the water. A
## diver who stays in the beam for a moment is marked: the beam turns red
## and the statue strikes with a pulse that hurts and throws them back.
## Hide behind columns or wait until it looks away. Damage is applied by
## the owner of the diver (like every hazard).

const RANGE := 17.0
const HALF_ANGLE := 0.26  # radians (about 15 degrees)
const LOCK_TIME := 1.1
const COOLDOWN := 3.5
const DAMAGE := 22.0
const DECOY := 6.0

var sweep := 1.0     # radians either side of facing
var period := 9.0    # seconds for a full look left and right
var phase := 0.0
var height := 4.6     # eye height above the plinth's foot
var _t := 0.0
var _head: Node3D
var _beam: MeshInstance3D
var _beam_mat: ShaderMaterial
var _eye_light: OmniLight3D
var _lock := 0.0
var _cool := 0.0
var _flash := 0.0
var _decoy := 0.0     # seconds it stays fixed on a flare instead of divers
var _decoy_at := Vector3.ZERO
var _spotted := false
var _fooled: Array = []  # each flare fools it only once


func _ready() -> void:
	Logbook.tag(self, "sentinel")
	add_to_group("sentinel")
	_t = phase
	var stone := LostCity.stone_mat()
	var st := MeshLib.begin()
	var dark := Color(0.62, 0.64, 0.6)
	var pale := Color(0.82, 0.84, 0.78)
	# Plinth.
	MeshLib.rounded_box_into(st, Vector3(0, 0.6, 0), Vector3(1.3, 0.6, 1.3), 0.3, dark)
	MeshLib.box_into(st, Vector3(0, 1.28, 0), Vector3(1.1, 0.08, 1.1), pale)
	# A tall robed figure: a tapered loft from the hem to the shoulders.
	var robe: Array = []
	var rr: Array = []
	for i in 7:
		var t := i / 6.0
		robe.append(Vector3(0, 1.36 + t * 2.5, 0))
		rr.append(lerpf(0.8, 0.5, t) + sin(t * PI) * 0.08)
	MeshLib.tube_into(st, robe, rr, 12, dark, pale)
	# Shoulders and arms folded on a staff.
	MeshLib.sphere_into(st, Vector3(0, 3.85, 0), Vector3(0.75, 0.28, 0.45), pale, 10, 5)
	for sx: float in [-1.0, 1.0]:
		MeshLib.tube_into(st, [Vector3(sx * 0.62, 3.8, 0), Vector3(sx * 0.5, 3.0, 0.35), Vector3(sx * 0.12, 2.7, 0.5)],
				[0.17, 0.15, 0.13], 7, pale)
	MeshLib.tube_into(st, [Vector3(0, 1.4, 0.62), Vector3(0, 4.6, 0.55)], [0.07, 0.07], 6, dark)
	MeshLib.sphere_into(st, Vector3(0, 4.7, 0.55), Vector3(0.16, 0.2, 0.16), dark, 7, 4)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	mi.material_override = stone
	add_child(mi)
	# The head turns: a smooth mask with a single eye.
	_head = Node3D.new()
	_head.position = Vector3(0, height, 0)
	add_child(_head)
	var hs := MeshLib.begin()
	MeshLib.sphere_into(hs, Vector3(0, 0.1, 0), Vector3(0.36, 0.46, 0.38), pale, 12, 7)
	MeshLib.box_into(hs, Vector3(0, 0.55, -0.05), Vector3(0.42, 0.08, 0.32), dark)  # crown band
	MeshLib.tube_into(hs, [Vector3(0, -0.3, 0), Vector3(0, -0.6, 0)], [0.2, 0.24], 8, pale)
	var hm := MeshInstance3D.new()
	hm.mesh = MeshLib.finish(hs, true)
	hm.material_override = stone
	_head.add_child(hm)
	BuildKit.mesh(_head, BuildKit.low_poly_sphere(0.09, 8, 4), Vector3(0, 0.12, 0.35), BuildKit.mat(Color(0.5, 1.0, 0.95), 6.0))
	_eye_light = OmniLight3D.new()
	_eye_light.light_color = Color(0.5, 1.0, 0.95)
	_eye_light.light_energy = 0.8
	_eye_light.omni_range = 5.0
	_eye_light.position = Vector3(0, 0.12, 0.6)
	_head.add_child(_eye_light)
	# The beam: a faint cone along +Z of the head.
	var cone := CylinderMesh.new()
	cone.top_radius = 0.05
	cone.bottom_radius = tan(HALF_ANGLE) * RANGE
	cone.height = RANGE
	cone.radial_segments = 18
	cone.cap_top = false
	cone.cap_bottom = false
	_beam_mat = ShaderMaterial.new()
	_beam_mat.shader = preload("res://shaders/beam.gdshader")
	_beam = BuildKit.mesh(_head, cone, Vector3(0, 0.12, 0.35 + RANGE * 0.5), _beam_mat, Vector3(-PI / 2, 0, 0))
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Solid: the plinth and the figure (round, so nobody snags).
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.6, 1.3, 2.6)
	cs.shape = box
	cs.position = Vector3(0, 0.65, 0)
	body.add_child(cs)
	var cs2 := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.75
	cap.height = 4.0
	cs2.shape = cap
	cs2.position = Vector3(0, 3.2, 0)
	body.add_child(cs2)
	add_child(body)


func _process(delta: float) -> void:
	_t = WorldBuilder.clock(get_tree()) + phase
	if _decoy > 0.0:
		# Staring at a burning flare: the head turns to it and holds.
		var lp := to_local(_decoy_at)
		var want := clampf(atan2(lp.x, lp.z), -sweep - 0.4, sweep + 0.4)
		_head.rotation.y = lerp_angle(_head.rotation.y, want, 1.0 - exp(-4.0 * delta))
	else:
		_head.rotation.y = lerp_angle(_head.rotation.y, sin(_t / period * TAU) * sweep, 1.0 - exp(-6.0 * delta))
	_cool = maxf(0.0, _cool - delta)
	_flash = maxf(0.0, _flash - delta * 2.0)
	var k := clampf(_lock / LOCK_TIME, 0.0, 1.0)
	var calm := Color(0.3, 0.8, 0.75, 0.07)
	var angry := Color(1.0, 0.25, 0.15, 0.2)
	var c := calm.lerp(angry, k).lerp(Color(1, 0.9, 0.8, 0.5), _flash)
	_beam_mat.set_shader_parameter("tint", Color(c.r, c.g, c.b))
	_beam_mat.set_shader_parameter("strength", c.a)
	_eye_light.light_color = Color(0.5, 1.0, 0.95).lerp(Color(1.0, 0.3, 0.2), maxf(k, _flash))
	_eye_light.light_energy = 0.8 + k * 1.5 + _flash * 6.0


func _physics_process(delta: float) -> void:
	var seen := false
	var eye := _head.global_transform * Vector3(0, 0.12, 0.35)
	var fwd := (_head.global_transform.basis * Vector3(0, 0, 1)).normalized()
	# A flare in its sight draws its gaze for a while: a way past it.
	_decoy = maxf(0.0, _decoy - delta)
	if _decoy <= 0.0:
		_fooled = _fooled.filter(func(o: Variant) -> bool: return is_instance_valid(o))
		for f in get_tree().get_nodes_in_group("flare"):
			var tf: Vector3 = (f as Node3D).global_position - eye
			if f in _fooled:
				continue
			if tf.length() < RANGE and fwd.angle_to(tf.normalized()) < HALF_ANGLE + 0.35:
				_fooled.append(f)
				_decoy = DECOY
				_decoy_at = (f as Node3D).global_position
				_lock = 0.0
				Sfx.play_at("sonar", eye, -6.0, 0.7, 10.0, 60.0)
				break
	if _decoy > 0.0:
		_spotted = false
		return
	for d in get_tree().get_nodes_in_group("divers"):
		var dv := d as Diver
		if dv == null or not dv.is_local or dv.dead:
			continue
		var to := dv.global_position + Vector3(0, 0.3, 0) - eye
		var dist := to.length()
		if dist > RANGE or dist < 0.5:
			continue
		if fwd.angle_to(to / dist) > HALF_ANGLE + 0.6 / dist:
			continue
		if not _clear(eye, dv):
			continue
		seen = true
		if not _spotted:
			_spotted = true
			Sfx.play("click", 1.8, -2.0)
		if _cool <= 0.0:
			_lock += delta
			if _lock >= LOCK_TIME:
				_strike(dv, to / dist)
	if not seen:
		_spotted = false
		_lock = maxf(0.0, _lock - delta * 1.5)


## Is the line from the eye to the diver free of stone?
func _clear(eye: Vector3, dv: Diver) -> bool:
	var q := PhysicsRayQueryParameters3D.create(eye, dv.global_position + Vector3(0, 0.3, 0))
	q.exclude = [dv.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _strike(dv: Diver, dir: Vector3) -> void:
	_lock = 0.0
	_cool = COOLDOWN
	_flash = 1.0
	Sfx.play("sonar", 1.6, -4.0)
	dv.take_damage(DAMAGE, (dir + Vector3.UP * 0.2).normalized() * 7.0, "msg_sentinel")
