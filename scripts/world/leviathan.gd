class_name Leviathan
extends Node3D
## A giant shadow (Zone 4): something forty metres long that cruises the
## dark far above the divers, almost lost in the murk. It never attacks;
## it is there so nobody feels alone down here. It swims a slow loop
## around a centre and now and then sweeps lower and closer; then its wake
## rolls through the water below and shoves divers aside. It swims on the
## shared clock, so every peer sees it in the same place.

var centre := Vector3.ZERO
var radius := 70.0
var period := 150.0
var phase := 0.0
var length := 40.0
var _t := 0.0
var _call := 12.0  # seconds to its next call
var _body: MeshInstance3D
var _waked := -1
const WAKE_R := 22.0   # how far below / beside its path the wake reaches
const WAKE := 9.0      # m/s² at the heart of the wake


func _ready() -> void:
	add_to_group("predators")
	set_meta("scare_reach", 35.0)
	Logbook.tag(self, "leviathan")
	_body = MeshInstance3D.new()
	_body.mesh = MeshLib.cached("leviathan3", _build.bind(length))
	# Its own copy: the body curves into its endless circle.
	_body.material_override = SeaLife.creature_mat(0, {"length": length, "amp": 1.2, "speed": 0.7, "sheen": 0.14, "glow": 2.4, "skin": 4, "skin_scale": 0.3}).duplicate()
	(_body.material_override as ShaderMaterial).set_shader_parameter("bend", 0.12)
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_body)
	# A cold light under its head: when it passes over, the water and the
	# floor below turn blue for a moment.
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(0.35, 0.75, 1.0)
	lamp.light_energy = 1.4
	lamp.omni_range = length * 0.75
	lamp.omni_attenuation = 1.6
	lamp.position = Vector3(0, -length * 0.06, -length * 0.3)
	add_child(lamp)


static func _build(len: float) -> ArrayMesh:
	var st := MeshLib.begin()
	var dark := Color(0.02, 0.022, 0.025)
	var belly := Color(0.05, 0.055, 0.06)
	var secs := []
	var n := 18
	for i in n:
		var t := float(i) / (n - 1)
		var s := pow(sin(clampf(t * 1.08, 0.0, 1.0) * PI), 0.6) * (1.0 - 0.45 * t)
		secs.append([-len * 0.5 + t * len, 0.0, len * 0.06 * s + 0.05, len * 0.075 * s + 0.05])
	MeshLib.loft_into(st, secs, 14, func(_t: float, a: float, _p: Vector3) -> Color:
		return dark.lerp(belly, maxf(0.0, -sin(a))))
	# Rows of photophores along the flanks: the only part that shows.
	for i in 26:
		var t := 0.08 + i / 25.0 * 0.8
		var s := pow(sin(clampf(t * 1.08, 0.0, 1.0) * PI), 0.6) * (1.0 - 0.45 * t)
		for sx: float in [-1.0, 1.0]:
			var p := Vector3(sx * (len * 0.06 * s + 0.05) * 0.92, -len * 0.02 * s, -len * 0.5 + t * len)
			MeshLib.sphere_into(st, p, Vector3.ONE * len * 0.01, Color(0.45, 0.95, 1.0), 7, 4)
	# Pale eyes and a lure dangling from the brow.
	var hs := pow(sin(0.1 * 1.08 * PI), 0.6) * 0.955
	for sx: float in [-1.0, 1.0]:
		MeshLib.sphere_into(st, Vector3(sx * len * 0.06 * hs, len * 0.012, -len * 0.42), Vector3.ONE * len * 0.016, Color(0.8, 1.0, 1.0), 7, 4)
	var stalk: Array = [Vector3(0, len * 0.05, -len * 0.42), Vector3(0, len * 0.1, -len * 0.5), Vector3(0, len * 0.06, -len * 0.58)]
	MeshLib.tube_into(st, stalk, [len * 0.004, len * 0.003, len * 0.002], 5, dark)
	MeshLib.sphere_into(st, stalk[2] + Vector3(0, -len * 0.01, 0), Vector3.ONE * len * 0.018, Color(0.6, 1.0, 0.95), 7, 4)
	# Long pectoral fins and a split tail (as flat double-sided blades).
	var fs := MeshLib.begin()
	for sx: float in [-1.0, 1.0]:
		# (head at -Z, tail at +Z, as the creature shader expects)
		MeshLib.fin_into(fs, [Vector3(sx * len * 0.05, -len * 0.02, -len * 0.18), Vector3(sx * len * 0.3, -len * 0.06, -len * 0.06),
				Vector3(sx * len * 0.27, -len * 0.05, len * 0.02), Vector3(sx * len * 0.05, -len * 0.02, -len * 0.05)], dark)
		MeshLib.fin_into(fs, [Vector3(0, 0, len * 0.48), Vector3(sx * len * 0.16, len * 0.01, len * 0.62),
				Vector3(sx * len * 0.1, 0, len * 0.52)], dark)
	var mesh := MeshLib.finish(st, true)
	fs.generate_normals()
	fs.commit(mesh)
	return mesh


## Where it is at a time on the shared clock, and how deep its dip is.
func pose(t: float) -> Array:
	var a := phase + t / period * TAU
	var dip := pow(maxf(0.0, sin(a * 0.5 + phase)), 6.0)
	var r := radius * (1.0 - 0.45 * dip)
	var p := centre + Vector3(cos(a) * r, -dip * 18.0 + sin(a * 2.0) * 3.0, sin(a) * r)
	return [p, dip]


func _process(delta: float) -> void:
	_t = WorldBuilder.clock(get_tree())
	var a := phase + _t / period * TAU
	# Every few loops it sweeps lower and closer, then rises away.
	var dip := pow(maxf(0.0, sin(a * 0.5 + phase)), 6.0)
	var r := radius * (1.0 - 0.45 * dip)
	var p := centre + Vector3(cos(a) * r, -dip * 18.0 + sin(a * 2.0) * 3.0, sin(a) * r)
	var ahead := centre + Vector3(cos(a + 0.05) * r, -dip * 18.0 + sin((a + 0.05) * 2.0) * 3.0, sin(a + 0.05) * r)
	global_position = p
	if p.distance_to(ahead) > 0.01:
		look_at(ahead, Vector3.UP)  # the head is at -Z
		# Banked into the turn, deeper as it sweeps low and tight.
		rotate_object_local(Vector3.FORWARD, 0.12 + dip * 0.25)
	_body.rotation.y = sin(_t * 0.6) * 0.06
	_wake(delta, p, ahead, dip)
	# Its call carries a long way, louder as it sweeps closer.
	_call -= delta
	if _call <= 0.0:
		_call = 18.0 + fmod(phase * 37.0 + _t, 14.0)
		Sfx.play_at("growl", global_position, 4.0 + dip * 6.0, 0.8, 40.0, 500.0)


## Low passes stir a wake: divers close under or beside its path are pushed
## along its course and down, and the view shudders. No harm, just fear.
func _wake(delta: float, p: Vector3, ahead: Vector3, dip: float) -> void:
	if dip < 0.25:
		return
	var d := WorldBuilder.local_diver(get_tree())
	if d == null or d.dead:
		return
	var dist := d.global_position.distance_to(p)
	if dist > WAKE_R:
		return
	var along := (ahead - p).normalized()
	var k := (1.0 - dist / WAKE_R) * dip
	d.velocity += (along + Vector3(0, -0.35, 0)).normalized() * WAKE * k * delta
	d.shake = maxf(d.shake, 0.25 * k)
	Sfx.alert(0.4 + 0.6 * k)
	var pass_id := int(floor((phase + _t / period * TAU) / TAU))
	if _waked != pass_id and k > 0.2:
		_waked = pass_id
		d.message.emit(Loc.t("msg_leviathan_wake"))
		Sfx.play_at("growl", p, 8.0, 0.6, 30.0, 300.0)
