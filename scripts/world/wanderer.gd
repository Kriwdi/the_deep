class_name Wanderer
extends Node3D
## A single creature gliding along a smooth closed loop around an anchor
## (big fish, turtle, manta). Motion is time based so all peers agree.

var kind := "parrot"   # fish kind, "turtle", "manta" or "lure" (deep fish with a glowing lure)
var span := Vector3(10, 2, 10)
var period := 60.0
var phase := 0.0
var _anchor := Vector3.ZERO
var _parts := {}
var _mat: ShaderMaterial      # own copy: the beat and bend are per creature
var _beat := 0.0              # tail / wing beat phase (radians)
var _rate := 5.0              # beat rate when cruising
var _scare := 0.0             # 1 just after a diver came too close
var _flee := Vector3.ZERO     # local dart away from that diver (cosmetic)
var _heading := Vector3.FORWARD
var _roll := 0.0
var _bend := 0.0
var _stroke := 0.0            # turtle flipper cycle
var _last := Vector3.ZERO
var _breathes := false        # a turtle under open sky goes up for air now and then


func _ready() -> void:
	Bodies.add(self, 0.85)
	Logbook.tag(self, kind)
	_anchor = position
	if kind != "lure":
		add_to_group("skittish")
	if kind == "turtle":
		var n := get_parent()
		while n and not (n is Zone):
			n = n.get_parent()
		var zn := n as Zone
		if zn and _anchor.y > -30.0:
			var gp := zn.to_global(Vector3.ZERO) + _anchor
			_breathes = zn.roof_height(gp.x, gp.z) >= Zone.SEA_LEVEL - 0.1
	match kind:
		"turtle":
			_build_turtle()
		"manta":
			var mi := MeshInstance3D.new()
			mi.mesh = SeaLife.manta_mesh()
			mi.material_override = _own(SeaLife.creature_mat(1, {"amp": 0.22, "speed": 1.6, "sheen": 0.3, "skin": 2, "skin_scale": 0.03}), 1.6)
			add_child(mi)
		"lure":
			_build_lure()
		_:
			var mi := MeshInstance3D.new()
			mi.mesh = SeaLife.fish_mesh(kind)
			var L: float = SeaLife.FISH[kind].len
			mi.material_override = _own(SeaLife.creature_mat(0, {"length": L, "amp": 0.3, "speed": 5.0, "sheen": 0.45, "skin": 1, "skin_scale": snappedf(L * 0.04, 0.001)}), 5.0)
			add_child(mi)
	_last = position


func _own(m: ShaderMaterial, rate: float) -> ShaderMaterial:
	_mat = m.duplicate()
	_rate = rate
	_beat = phase * 3.0
	return _mat


## A heavy-jawed deep fish with a stalk over its head that ends in a
## softly pulsing light: the only thing you see of it at first.
func _build_lure() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = SeaLife.fish_mesh("lure")
	mi.material_override = _own(SeaLife.creature_mat(0, {"length": 0.7, "amp": 0.18, "speed": 2.2, "sheen": 0.1, "skin": 3, "skin_scale": 0.02}), 2.2)
	add_child(mi)
	var stalk := MeshInstance3D.new()
	stalk.mesh = MeshLib.cached("lure_stalk", func() -> Mesh:
		var st := MeshLib.begin()
		var c := Color(0.12, 0.1, 0.12)
		MeshLib.tube_into(st, [Vector3(0, 0.17, -0.2), Vector3(0, 0.36, -0.3), Vector3(0, 0.38, -0.46), Vector3(0, 0.3, -0.56)],
				[0.012, 0.009, 0.007, 0.005], 6, c, c, true)
		return MeshLib.finish(st))
	stalk.material_override = SeaLife.reef_mat(0.2)
	add_child(stalk)
	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.035
	sm.height = 0.07
	bulb.mesh = sm
	bulb.material_override = BuildKit.smooth(Color(0.3, 1.0, 0.7), 1.8)
	bulb.position = Vector3(0, 0.29, -0.58)
	add_child(bulb)
	var light := OmniLight3D.new()
	light.light_color = Color(0.45, 1.0, 0.8)
	light.light_energy = 0.9
	light.omni_range = 4.5
	light.omni_attenuation = 1.4
	light.shadow_enabled = false
	bulb.add_child(light)
	_parts.bulb = bulb
	_parts.light = light


func _build_turtle() -> void:
	var mat := SeaLife.reef_mat(0.3)
	var shell := MeshInstance3D.new()
	shell.mesh = SeaLife.turtle_shell()
	shell.material_override = mat
	add_child(shell)
	var head := MeshInstance3D.new()
	head.mesh = SeaLife.turtle_part("head")
	head.material_override = mat
	head.position = Vector3(0, 0.02, -0.5)
	add_child(head)
	_parts.head = head
	for side in [-1.0, 1.0]:
		for front in [true, false]:
			var pivot := Node3D.new()
			pivot.position = Vector3(side * 0.38, -0.03, -0.28 if front else 0.4)
			pivot.scale = Vector3(side, 1, 1)
			add_child(pivot)
			var f := MeshInstance3D.new()
			f.mesh = SeaLife.turtle_part("front" if front else "back")
			f.material_override = mat
			f.rotation.y = -0.4 if front else 0.5
			pivot.add_child(f)
			_parts["%s%s" % [side, front]] = pivot


## Startled by a loud or bright event nearby (`SeaLife.disturb`).
func disturb(from: Vector3, strength: float) -> void:
	if kind == "lure" or _scare > 0.3:
		return
	_scare = 1.0
	_flee += (global_position - from).normalized() * (2.5 if kind == "turtle" else 4.0) * (0.5 + strength)


func _process(delta: float) -> void:
	var t := fmod(Time.get_unix_time_from_system(), 100000.0) / period * TAU + phase
	var p := _anchor + Vector3(sin(t) * span.x, sin(t * 2.0) * span.y, sin(t) * cos(t) * span.z)
	# Startle: a diver coming close makes it dart away with a burst of
	# beats, then it drifts back onto its loop (a local flourish only).
	var ld := WorldBuilder.local_diver(get_tree())
	var reach := 2.2 if kind == "turtle" else 3.5
	if ld and not ld.dead and kind != "lure":
		var away := global_position - ld.global_position
		if away.length() < reach and _scare < 0.3:
			_scare = 1.0
			_flee += away.normalized() * (2.5 if kind == "turtle" else 4.0)
	_scare = maxf(0.0, _scare - delta * 0.5)
	_flee = _flee.lerp(Vector3.ZERO, 1.0 - exp(-0.35 * delta))
	if _breathes:
		# Every couple of minutes it climbs to the surface for a breath,
		# lingers a moment with its head out, and glides back down.
		var w := fmod(Time.get_unix_time_from_system() + phase * 40.0, 150.0) / 150.0
		if w < 0.2:
			var up := smoothstep(0.0, 1.0, sin(PI * w / 0.2))
			p.y = lerpf(p.y, Zone.SEA_LEVEL - 0.35, up)
			if up > 0.97 and fmod(w * 150.0, 30.0) < get_process_delta_time() * 1.5:
				Sfx.play_at("gasp", global_position, -10.0, 0.6, 4.0, 30.0)
	position = p + _flee
	# Face where it is going; bank and curve the body into turns.
	var v := (position - _last) / maxf(delta, 0.001)
	_last = position
	if v.length() > 0.02:
		var h := v.normalized()
		var turn := _heading.cross(h).y / maxf(delta, 0.001)  # + turning left
		_heading = _heading.slerp(h, 1.0 - exp(-5.0 * delta)).normalized()
		_roll = lerpf(_roll, clampf(-turn * 0.35, -0.6, 0.6), 1.0 - exp(-3.0 * delta))
		_bend = lerpf(_bend, clampf(-turn * 0.25, -0.6, 0.6), 1.0 - exp(-4.0 * delta))
	if absf(_heading.y) < 0.98:
		look_at(global_position + _heading, Vector3.UP)
		rotate_object_local(Vector3.FORWARD, _roll)
	if _mat:
		_beat = fmod(_beat + delta * _rate * (1.0 + 2.2 * _scare), TAU)
		_mat.set_shader_parameter("clock", _beat)
		_mat.set_shader_parameter("bend", _bend)
	if kind == "lure":
		var s2 := Time.get_ticks_msec() * 0.001 + phase
		var pulse := 0.6 + 0.4 * sin(s2 * 1.7) * sin(s2 * 0.43 + 1.0)
		(_parts.light as OmniLight3D).light_energy = 0.9 * pulse
		(_parts.bulb as Node3D).position = Vector3(sin(s2 * 1.3) * 0.02, 0.29 + sin(s2 * 2.1) * 0.015, -0.58)
		(_parts.bulb as Node3D).scale = Vector3.ONE * (0.8 + 0.3 * pulse)
	if kind == "turtle":
		_turtle(delta, ld)


## Sea turtle swimming: both front flippers sweep down and back together in
## a strong stroke, then come forward slowly; after a few strokes it glides
## with the flippers held back. The rear flippers steer. The head turns
## towards a diver close by.
func _turtle(delta: float, ld: Node3D) -> void:
	var s := Time.get_unix_time_from_system() + phase * 10.0
	var gliding := fmod(s, 11.0) > 7.0 and _scare <= 0.0
	_stroke += delta * (0.0 if gliding else 0.9 * (1.0 + 1.5 * _scare))
	var c := fmod(_stroke, 1.0)
	# 0..0.35 power stroke (fast), 0.35..1 recovery (slow).
	var sweep := (sin(c / 0.35 * PI * 0.5) if c < 0.35 else cos((c - 0.35) / 0.65 * PI * 0.5))
	var target_glide := 0.9 if gliding else 0.0
	for key in _parts:
		if key == "head":
			var look := 0.0
			if ld and ld.global_position.distance_to(global_position) < 6.0:
				var to := to_local(ld.global_position)
				look = clampf(atan2(-to.x, -to.z), -0.7, 0.7)
			_parts[key].rotation.y = lerpf(_parts[key].rotation.y, look + sin(s * 0.5) * 0.1, 1.0 - exp(-2.0 * delta))
			continue
		var front: bool = key.ends_with("true")
		var n: Node3D = _parts[key]
		if front:
			var down := lerpf(0.6 - sweep * 1.3, -0.5, target_glide)
			n.rotation.z = lerpf(n.rotation.z, down, 1.0 - exp(-10.0 * delta))
			n.rotation.y = lerpf(n.rotation.y, (sweep - 0.5) * 0.6 + target_glide * 0.5, 1.0 - exp(-8.0 * delta))
		else:
			n.rotation.z = lerpf(n.rotation.z, sin(s * 0.8) * 0.15 - _roll * 0.6, 1.0 - exp(-4.0 * delta))
			n.rotation.x = lerpf(n.rotation.x, _bend * 0.5, 1.0 - exp(-4.0 * delta))
