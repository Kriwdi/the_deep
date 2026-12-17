class_name Crab
extends Node3D
## Crab that scuttles sideways on the sea floor and runs from divers.

var variant := 0
var zone: Zone
var _home := Vector3.ZERO
var _t := 0.0
var _flee := Vector3.ZERO
var _body: MeshInstance3D
var _threat := 0.0   # rears up, claws high, when a diver comes close
var _yaw := 0.0


func _ready() -> void:
	Logbook.tag(self, "crab")
	add_to_group("skittish")
	_home = position
	_t = variant * 1.7
	var mi := MeshInstance3D.new()
	mi.mesh = SeaLife.crab_mesh(variant)
	mi.material_override = SeaLife.reef_mat(0.2)
	add_child(mi)
	_body = mi
	_yaw = rotation.y


## A loud or bright event nearby: it bolts straight away.
func disturb(from: Vector3, strength: float) -> void:
	var off := (global_position - from) * Vector3(1, 0, 1)
	_flee = off.normalized() * (1.5 + 1.5 * strength)


func _process(delta: float) -> void:
	_t += delta
	var target := _home + basis.x * sin(_t * 0.6) * 1.2
	var close := INF
	for d in BuildKit.divers_near(get_tree(), global_position, 3.0):
		var off: Vector3 = (global_position - d.global_position) * Vector3(1, 0, 1)
		close = minf(close, off.length())
		# A brief stand-off first: up on its legs, claws raised; then it bolts.
		if _threat < 1.0 and _flee.length() < 0.5:
			_threat = minf(1.0, _threat + delta * 3.0)
		else:
			_flee = off.normalized() * 2.5
	if close == INF:
		_threat = maxf(0.0, _threat - delta * 1.5)
	elif _flee.length() > 0.5:
		_threat = maxf(0.0, _threat - delta * 2.0)
	_flee = _flee.lerp(Vector3.ZERO, 1.0 - exp(-0.3 * delta))
	target += _flee
	var p := position.lerp(target, 1.0 - exp(-2.0 * delta))
	var step := (p - position) / maxf(delta, 0.001)
	if zone:
		p.y = zone.floor_height(p.x, p.z) + 0.02
	position = p
	# Crabs walk sideways: turn so the motion runs along the body's side.
	var flat := Vector2(step.x, step.z)
	if flat.length() > 0.4:
		var side := atan2(-flat.y, flat.x)
		var cand := [side, side + PI]
		var best: float = cand[0] if absf(angle_difference(_yaw, cand[0])) < absf(angle_difference(_yaw, cand[1])) else cand[1]
		_yaw = lerp_angle(_yaw, best, 1.0 - exp(-3.0 * delta))
	rotation.y = _yaw
	# A scuttling gait: quick bobbing and rocking that scales with speed.
	var pace := clampf(flat.length() / 2.0, 0.0, 1.0)
	_body.position.y = absf(sin(_t * 18.0)) * 0.015 * pace + _threat * 0.05
	_body.rotation.z = sin(_t * 18.0) * 0.08 * pace
	_body.rotation.x = _threat * 0.45 + sin(_t * 9.0) * 0.04 * _threat
