class_name TorchSwarm
extends Node3D
## Small pale fish of the dark zones that gather in a diver's torch beam
## (they feed on the plankton the light draws in). With the torch on they
## drift in a few metres ahead of the mask and swirl there, lagging behind
## when the diver turns; switch it off and they scatter back into the dark.
## Local only: each player sees their own swarm.

var _school: FishSchool
var _goal := Vector3.ZERO
var _lit := 0.0          # 0 gone into the dark .. 1 gathered in the beam
var _home := Vector3.ZERO


func _ready() -> void:
	_school = FishSchool.new()
	_school.kind = "cave"
	_school.count = 16
	_school.radius = 0.9
	_school.speed = 0.6
	_school.tame = true
	_school.seed_value = 4242
	add_child(_school)
	_school.visible = false


func _process(delta: float) -> void:
	var ld := WorldBuilder.local_diver(get_tree())
	var want := ld != null and not ld.dead and ld.underwater and ld.flashlight_on \
			and ld.current_pocket == null and ld.cam_pitch != null
	if want:
		var fwd := -ld.cam_pitch.global_transform.basis.z
		_goal = ld.cam_pitch.global_position + fwd * 3.2 + Vector3(0, -0.2, 0)
		if not _school.visible:
			# They come in from the dark ahead, not out of thin air.
			_school.global_position = _goal + fwd * 9.0
			_school.visible = true
		_home = _goal
	_lit = move_toward(_lit, 1.0 if want else 0.0, delta * (0.12 if want else 0.5))
	if not _school.visible:
		return
	var target := _goal if want else _home + (_school.global_position - _home).normalized() * 12.0
	# Lagging pursuit: slower when far (cautious), so they trail a turn.
	var k := 1.0 - exp(-(0.5 + 0.6 * _lit) * delta)
	_school.global_position = _school.global_position.lerp(target, k)
	_school.scale = Vector3.ONE * lerpf(0.4, 1.0, _lit)
	if _lit <= 0.0 and not want:
		_school.visible = false
