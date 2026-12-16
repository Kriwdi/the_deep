class_name ShiftingPillar
extends AnimatableBody3D
## The shifting ruins (Zone 5): a square stone pillar that slowly sinks into
## the floor and rises again. A whole hall of them moves in a wave, opening
## and closing the ways through. It never crushes: it only rises into open
## water and pushes whatever stands on it gently upwards. Driven by the
## shared dive clock so every peer sees the same pillars.

var height := 7.0
var width := 1.8
var period := 14.0
var offset := 0.0
var _base := Vector3.ZERO


func _ready() -> void:
	_base = position
	sync_to_physics = true
	var st := MeshLib.begin()
	var stone := Color(0.562, 0.577, 0.546)
	var band := Color(0.468, 0.484, 0.452)
	var h := width * 0.5
	MeshLib.rounded_box_into(st, Vector3(0, height * 0.5, 0), Vector3(h, height * 0.5, h), h * 0.35, stone)
	MeshLib.box_into(st, Vector3(0, height - 0.25, 0), Vector3(h + 0.12, 0.25, h + 0.12), band)
	MeshLib.box_into(st, Vector3(0, height * 0.55, 0), Vector3(h + 0.04, 0.12, h + 0.04), band)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	mi.material_override = LostCity.stone_mat()
	add_child(mi)
	# A glowing glyph on each face, so the moving stone catches the eye.
	var gs := MeshLib.begin()
	for k in 4:
		var b := Basis(Vector3.UP, k * PI / 2)
		var c := b * Vector3(0, height * 0.75, h + 0.02)
		MeshLib.box_into(gs, c, Vector3(0.05, 0.4, 0.01), Color(1, 1, 1), b)
		MeshLib.box_into(gs, c + Vector3(0, 0.25, 0), Vector3(0.25, 0.04, 0.01), Color(1, 1, 1), b)
	var gm := MeshInstance3D.new()
	gm.mesh = MeshLib.finish(gs, false)
	gm.material_override = BuildKit.mat(Color(0.5, 1.0, 0.9), 3.0)
	add_child(gm)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width + 0.24, height, width + 0.24)
	cs.shape = box
	cs.position = Vector3(0, height * 0.5, 0)
	add_child(cs)
	_update()


func _physics_process(_delta: float) -> void:
	_update()


## How far the pillar is sunk (0 = fully up, height - 0.6 = nearly gone).
func sink_amount() -> float:
	var t := fposmod(_clock() + offset, period) / period
	var s := 0.5 - 0.5 * cos(t * TAU)  # 0 -> 1 -> 0
	return s * (height - 0.6)


func _update() -> void:
	position = _base - Vector3(0, sink_amount(), 0)


func _clock() -> float:
	var dive := get_tree().get_first_node_in_group("dive") if is_inside_tree() else null
	if dive and "elapsed" in dive:
		return float(dive.elapsed)
	return Time.get_ticks_msec() / 1000.0
