class_name Wanderer
extends Node3D
## A single creature gliding along a smooth closed loop around an anchor
## (big fish, turtle, manta). Motion is time based so all peers agree.

var kind := "parrot"   # fish kind, "turtle" or "manta"
var span := Vector3(10, 2, 10)
var period := 60.0
var phase := 0.0
var _anchor := Vector3.ZERO
var _parts := {}


func _ready() -> void:
	_anchor = position
	match kind:
		"turtle":
			_build_turtle()
		"manta":
			var mi := MeshInstance3D.new()
			mi.mesh = SeaLife.manta_mesh()
			mi.material_override = SeaLife.creature_mat(1, {"amp": 0.22, "speed": 1.6, "sheen": 0.3})
			add_child(mi)
		_:
			var mi := MeshInstance3D.new()
			mi.mesh = SeaLife.fish_mesh(kind)
			var L: float = SeaLife.FISH[kind].len
			mi.material_override = SeaLife.creature_mat(0, {"length": L, "amp": 0.3, "speed": 5.0, "sheen": 0.45})
			add_child(mi)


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
	if kind == "turtle":
		var s := Time.get_ticks_msec() * 0.001
		for key in _parts:
			if key == "head":
				_parts[key].rotation.y = sin(s * 0.5) * 0.2
				continue
			var front: bool = key.ends_with("true")
			_parts[key].rotation.z = sin(s * 1.4 + (0.0 if front else 1.2)) * (0.55 if front else 0.25)
			_parts[key].rotation.x = cos(s * 1.4) * 0.15
