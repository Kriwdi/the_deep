class_name Crab
extends Node3D
## Crab that scuttles sideways on the sea floor and runs from divers.

var variant := 0
var zone: Zone
var _home := Vector3.ZERO
var _t := 0.0
var _flee := Vector3.ZERO


func _ready() -> void:
	Logbook.tag(self, "crab")
	_home = position
	_t = variant * 1.7
	var mi := MeshInstance3D.new()
	mi.mesh = SeaLife.crab_mesh(variant)
	mi.material_override = SeaLife.reef_mat(0.2)
	add_child(mi)


func _process(delta: float) -> void:
	_t += delta
	var target := _home + basis.x * sin(_t * 0.6) * 1.2
	for d in BuildKit.divers_near(get_tree(), global_position, 3.0):
		_flee = (global_position - d.global_position) * Vector3(1, 0, 1)
		_flee = _flee.normalized() * 2.5
	_flee = _flee.lerp(Vector3.ZERO, 1.0 - exp(-0.3 * delta))
	target += _flee
	var p := position.lerp(target, 1.0 - exp(-2.0 * delta))
	if zone:
		p.y = zone.floor_height(p.x, p.z) + 0.02
	position = p
	rotation.z = sin(_t * 14.0) * 0.06 * clampf(_flee.length(), 0.2, 1.0)
