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


func _ready() -> void:
	Logbook.tag(self, kind)
	_anchor = position
	match kind:
		"turtle":
			_build_turtle()
		"manta":
			var mi := MeshInstance3D.new()
			mi.mesh = SeaLife.manta_mesh()
			mi.material_override = SeaLife.creature_mat(1, {"amp": 0.22, "speed": 1.6, "sheen": 0.3})
			add_child(mi)
		"lure":
			_build_lure()
		_:
			var mi := MeshInstance3D.new()
			mi.mesh = SeaLife.fish_mesh(kind)
			var L: float = SeaLife.FISH[kind].len
			mi.material_override = SeaLife.creature_mat(0, {"length": L, "amp": 0.3, "speed": 5.0, "sheen": 0.45})
			add_child(mi)


## A heavy-jawed deep fish with a stalk over its head that ends in a
## softly pulsing light: the only thing you see of it at first.
func _build_lure() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = SeaLife.fish_mesh("lure")
	mi.material_override = SeaLife.creature_mat(0, {"length": 0.7, "amp": 0.18, "speed": 2.2, "sheen": 0.1})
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


func _process(_delta: float) -> void:
	var t := fmod(Time.get_unix_time_from_system(), 100000.0) / period * TAU + phase
	var p := _anchor + Vector3(sin(t) * span.x, sin(t * 2.0) * span.y, sin(t) * cos(t) * span.z)
	var t2 := t + 0.02
	var ahead := _anchor + Vector3(sin(t2) * span.x, sin(t2 * 2.0) * span.y, sin(t2) * cos(t2) * span.z)
	position = p
	if ahead.distance_to(p) > 0.0001:
		look_at(global_position + (ahead - p), Vector3.UP)
	if kind == "lure":
		var s2 := Time.get_ticks_msec() * 0.001 + phase
		var pulse := 0.6 + 0.4 * sin(s2 * 1.7) * sin(s2 * 0.43 + 1.0)
		(_parts.light as OmniLight3D).light_energy = 0.9 * pulse
		(_parts.bulb as Node3D).position = Vector3(sin(s2 * 1.3) * 0.02, 0.29 + sin(s2 * 2.1) * 0.015, -0.58)
		(_parts.bulb as Node3D).scale = Vector3.ONE * (0.8 + 0.3 * pulse)
	if kind == "turtle":
		var s := Time.get_ticks_msec() * 0.001
		for key in _parts:
			if key == "head":
				_parts[key].rotation.y = sin(s * 0.5) * 0.2
				continue
			var front: bool = key.ends_with("true")
			_parts[key].rotation.z = sin(s * 1.4 + (0.0 if front else 1.2)) * (0.55 if front else 0.25)
			_parts[key].rotation.x = cos(s * 1.4) * 0.15
