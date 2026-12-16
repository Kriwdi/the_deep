class_name SpinBar
extends Node3D
## A temple trap: a stone post in a hall with two bronze bars turning round
## it, one low and one high, in opposite directions. Their speed runs on
## the shared clock. A bar sweeps whoever it meets aside and bruises them;
## the way through is between the bars, or quickly behind one.

const DAMAGE := 16.0
const LOW := 1.3
const HIGH := 3.6

var length := 7.0
var speed := 0.7         # radians per second
var offset := 0.0
var lever: TrapLever
var _low: Node3D
var _high: Node3D
var _cool := 0.0


func _ready() -> void:
	Logbook.tag(self, "spinner")
	var st := MeshLib.begin()
	var stone := Color(0.6, 0.58, 0.52)
	MeshLib.tube_into(st, [Vector3(0, -0.3, 0), Vector3(0, HIGH + 1.0, 0)], [0.55, 0.5], 10, stone)
	MeshLib.tube_into(st, [Vector3(0, HIGH + 1.0, 0), Vector3(0, HIGH + 1.3, 0)], [0.7, 0.4], 10, stone.darkened(0.2))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, false)
	mi.material_override = LostCity.stone_mat()
	add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.55
	cyl.height = HIGH + 1.6
	cs.shape = cyl
	cs.position = Vector3(0, (HIGH + 1.6) * 0.5 - 0.3, 0)
	body.add_child(cs)
	add_child(body)
	_low = _bar(LOW)
	_high = _bar(HIGH)


func _bar(y: float) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(0, y, 0)
	add_child(n)
	var st := MeshLib.begin()
	var bronze := Color(0.55, 0.42, 0.22)
	MeshLib.tube_into(st, [Vector3(-length, 0, 0), Vector3(length, 0, 0)], [0.14, 0.14], 6, bronze)
	for s: float in [-1.0, 1.0]:
		MeshLib.sphere_into(st, Vector3(s * length, 0, 0), Vector3.ONE * 0.26, bronze.darkened(0.2), 6, 4)
		for k in 4:
			MeshLib.box_into(st, Vector3(s * length * (0.3 + k * 0.18), 0, 0), Vector3(0.04, 0.3, 0.04), bronze.lightened(0.2))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, false)
	mi.material_override = SeaLife.textured_mat("rusty_metal_02", "", 0.5, 0.35, 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 120.0
	n.add_child(mi)
	return n


func _process(delta: float) -> void:
	var now := WorldBuilder.clock(get_tree())
	var t := (lever.time(now) if lever else now) + offset
	_low.rotation.y = t * speed
	_high.rotation.y = -t * speed * 1.3 + 0.9
	_cool -= delta
	var d := WorldBuilder.local_diver(get_tree())
	if d == null or d.dead or _cool > 0.0 or (lever and lever.jammed(now)):
		return
	var rel := d.global_position + Vector3(0, 0.4, 0) - global_position
	var r := Vector2(rel.x, rel.z).length()
	if r > length + 0.6 or r < 0.5:
		return
	for bar in [[_low, LOW, speed], [_high, HIGH, -speed * 1.3]]:
		if absf(rel.y - float(bar[1])) > 0.75:
			continue
		var a: float = (bar[0] as Node3D).global_rotation.y
		var dir := Vector3(cos(a), 0, -sin(a))
		var along := dir.dot(Vector3(rel.x, 0, rel.z))
		var off := (Vector3(rel.x, 0, rel.z) - dir * along).length()
		if off > 0.7:
			continue
		_cool = 1.0
		var tang := Vector3(0, 1, 0).cross(Vector3(rel.x, 0, rel.z).normalized()) * signf(float(bar[2]))
		d.take_damage(DAMAGE, tang * 7.0, "msg_spinner")
		return
