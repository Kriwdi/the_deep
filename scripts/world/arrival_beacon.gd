class_name ArrivalBeacon
extends Node3D
## The arrival buoy by the drop cage of every deeper zone. The team comes
## down into a cloud of stirred-up silt that hides the whole zone; switching
## the buoy on sends a sonar sweep out over the floor, lets its float rise
## on its line as a marker and settles the silt (Dive clears the murk on
## every peer). The host keeps the switch (`Dive.request_beacon`) so late
## joiners arrive with it already on.
## The node sits at the base of the mast.

signal switched_on

var on := false
var _float: Node3D
var _line: MeshInstance3D
var _lamp_mat: StandardMaterial3D
var _lamp: OmniLight3D
var _ring_mat: StandardMaterial3D
var _t := 0.0
var _ping_t := 0.0


func _ready() -> void:
	add_to_group("interactable")
	Logbook.tag(self, "arrival_buoy")
	var steel := SeaLife.textured_mat("rusty_metal_02", "", 0.5, 0.35, 0.5)
	# A weighted base: a squat ballast dome on three short feet.
	var st := MeshLib.begin()
	var dark := Color(0.28, 0.3, 0.3)
	MeshLib.sphere_into(st, Vector3(0, 0.16, 0), Vector3(0.55, 0.26, 0.55), dark, 12, 6)
	for i in 3:
		var a := TAU * i / 3.0
		var o := Vector3(cos(a), 0, sin(a))
		MeshLib.tube_into(st, [o * 0.35 + Vector3(0, 0.18, 0), o * 0.7 + Vector3(0, 0.02, 0)], [0.05, 0.06], 6, dark.darkened(0.2))
		MeshLib.sphere_into(st, o * 0.72 + Vector3(0, 0.03, 0), Vector3(0.1, 0.05, 0.1), dark.darkened(0.3), 6, 3)
	# The mast, the transducer drum and the cable reel.
	MeshLib.tube_into(st, [Vector3(0, 0.3, 0), Vector3(0, 1.25, 0)], [0.07, 0.05], 8, Color(0.62, 0.6, 0.55))
	MeshLib.tube_into(st, [Vector3(0, 0.42, 0), Vector3(0, 0.62, 0)], [0.2, 0.2], 14, Color(0.85, 0.66, 0.2))
	MeshLib.tube_into(st, [Vector3(-0.14, 0.95, 0), Vector3(0.14, 0.95, 0)], [0.13, 0.13], 12, Color(0.3, 0.32, 0.34))
	MeshLib.sphere_into(st, Vector3(0, 1.27, 0), Vector3.ONE * 0.08, Color(0.5, 0.5, 0.48), 8, 4)
	var base := MeshInstance3D.new()
	base.mesh = MeshLib.finish(st, true)
	base.material_override = steel
	add_child(base)
	# The glowing transducer band: pulses with every ping.
	var ring := TorusMesh.new()
	ring.inner_radius = 0.19
	ring.outer_radius = 0.25
	ring.rings = 20
	ring.ring_segments = 6
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.albedo_color = Color(0.25, 0.12, 0.08)
	BuildKit.mesh(self, ring, Vector3(0, 0.52, 0), _ring_mat)
	# The float: an orange buoy with a lamp, held down on the mast top until
	# it is switched on, then it rises on its line.
	_float = Node3D.new()
	_float.position = Vector3(0, 1.45, 0)
	add_child(_float)
	var fs := MeshLib.begin()
	MeshLib.sphere_into(fs, Vector3.ZERO, Vector3(0.24, 0.2, 0.24), Color(0.95, 0.42, 0.12), 12, 7)
	MeshLib.tube_into(fs, [Vector3(0, -0.02, 0), Vector3(0, 0.02, 0)], [0.26, 0.26], 14, Color(0.92, 0.9, 0.84))
	MeshLib.tube_into(fs, [Vector3(0, 0.15, 0), Vector3(0, 0.3, 0)], [0.04, 0.03], 6, Color(0.4, 0.4, 0.4))
	var fm := MeshInstance3D.new()
	fm.mesh = MeshLib.finish(fs, true)
	fm.material_override = SeaLife.reef_mat(0.2)
	_float.add_child(fm)
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lamp_mat.albedo_color = Color(1.0, 0.2, 0.15)
	BuildKit.mesh(_float, BuildKit.low_poly_sphere(0.06), Vector3(0, 0.33, 0), _lamp_mat)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.25, 0.15)
	_lamp.omni_range = 9.0
	_lamp.position = Vector3(0, 0.4, 0)
	_float.add_child(_lamp)
	# The float's line (a thin cylinder stretched from the mast top).
	var cm := CylinderMesh.new()
	cm.top_radius = 0.008
	cm.bottom_radius = 0.008
	cm.height = 1.0
	cm.radial_segments = 4
	_line = MeshInstance3D.new()
	_line.mesh = cm
	_line.material_override = BuildKit.smooth(Color(0.85, 0.85, 0.8))
	_line.visible = false
	add_child(_line)
	# Round and solid, so divers bump off it instead of snagging.
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.5
	cap.height = 1.5
	cs.shape = cap
	cs.position = Vector3(0, 0.75, 0)
	body.add_child(cs)
	add_child(body)


func get_prompt() -> String:
	return "" if on else Loc.t("prompt_beacon")


func interact(_diver: Node) -> void:
	if on:
		return
	var dive := get_tree().get_first_node_in_group("dive")
	if dive and dive.has_method("request_beacon"):
		dive.request_beacon()
	else:
		switch_on(true)


## Called on every peer by the host's broadcast (`animate` false for late
## joiners, who just find it on).
func switch_on(animate: bool) -> void:
	if on:
		return
	on = true
	_lamp_mat.albedo_color = Color(0.6, 1.0, 1.0)
	_lamp.light_color = Color(0.5, 0.95, 1.0)
	_lamp.light_energy = 1.6
	_line.visible = true
	var top := Vector3(0, 4.6, 0)
	if not animate:
		_float.position = top
		_ring_mat.albedo_color = Color(0.3, 0.9, 1.0)
		switched_on.emit()
		return
	Sfx.play_at("click", global_position, 0.0, 0.8, 6.0, 30.0)
	Sfx.play_at("hiss", global_position, -6.0, 1.4, 6.0, 30.0)
	var tw := create_tween()
	tw.tween_property(_float, "position", top, 2.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_ring_mat, "albedo_color", Color(0.3, 0.9, 1.0), 1.2)
	tw.tween_callback(func() -> void: _ping(true))
	switched_on.emit()


func _ping(big: bool) -> void:
	Sfx.play_at("sonar", global_position, 0.0 if big else -10.0, 1.0, 12.0 if big else 6.0, 160.0 if big else 50.0)
	SeaLife.disturb(get_tree(), global_position, 30.0 if big else 12.0)
	# A ring of light sweeping out over the floor.
	var sm := PlaneMesh.new()
	sm.size = Vector2(2.0, 2.0)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/sonar_pulse.gdshader")
	m.set_shader_parameter("strength", 0.9 if big else 0.35)
	var shell := MeshInstance3D.new()
	shell.mesh = sm
	shell.material_override = m
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.position = Vector3(0, 0.15, 0)
	shell.scale = Vector3.ONE * 0.3
	add_child(shell)
	var reach := 70.0 if big else 14.0
	var dur := 3.2 if big else 1.6
	var tw := shell.create_tween()
	tw.tween_property(shell, "scale", Vector3(reach, 1.0, reach), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(v: float) -> void: m.set_shader_parameter("strength", v), 0.9 if big else 0.35, 0.0, dur)
	tw.tween_callback(shell.queue_free)
	var ring_tw := create_tween()
	ring_tw.tween_property(_ring_mat, "albedo_color", Color(0.9, 1.0, 1.0), 0.08)
	ring_tw.tween_property(_ring_mat, "albedo_color", Color(0.3, 0.9, 1.0), 0.8)


func _process(delta: float) -> void:
	_t += delta
	if not on:
		# Blinks red in the silt: something to swim towards.
		var b := 1.0 if fmod(_t, 1.4) < 0.25 else 0.0
		_lamp.light_energy = 2.2 * b
		_lamp_mat.albedo_color = Color(1.0, 0.2, 0.15) * (0.25 + 0.75 * b)
		_ring_mat.albedo_color = Color(0.25, 0.12, 0.08)
		return
	# Switched on: the float sways on its line and pings now and then.
	_float.position.x = sin(_t * 0.7) * 0.15
	_float.position.z = cos(_t * 0.55) * 0.12
	var a := Vector3(0, 1.3, 0)
	var b2 := _float.position
	_line.position = (a + b2) * 0.5
	var dir := b2 - a
	_line.scale = Vector3(1, dir.length(), 1)
	if dir.length() > 0.01:
		_line.basis = Basis(Quaternion(Vector3.UP, dir.normalized())).scaled(Vector3(1, dir.length(), 1))
	_ping_t += delta
	if _ping_t > 9.0:
		_ping_t = 0.0
		_ping(false)
