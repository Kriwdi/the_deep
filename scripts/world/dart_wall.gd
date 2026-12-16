class_name DartWall
extends Node3D
## A temple trap: carved plates face each other across a corridor, their
## mouths set in rows. On the shared clock the mouths glow, click, and a
## volley of bone darts flies across the corridor; a moment later the other
## side answers. Each dart that strikes stings. The node sits on the floor
## at the corridor's middle; local X runs across it.

const ROWS := [0.9, 2.0, 3.1, 4.2]
const SPEED := 16.0
const DAMAGE := 9.0
const WARN := 0.9

var width := 10.0       # wall to wall
var period := 5.0
var offset := 0.0
var _darts: Array[MeshInstance3D] = []
var _mouth_mat: StandardMaterial3D
var _cool := 0.0
var _clicked := -1


func _ready() -> void:
	Logbook.tag(self, "dart_wall")
	var st := MeshLib.begin()
	var stone := Color(0.6, 0.58, 0.52)
	var hw := width * 0.5
	for s: float in [-1.0, 1.0]:
		MeshLib.box_into(st, Vector3(s * (hw + 0.2), 2.6, 0), Vector3(0.35, 2.6, 1.4), stone)
		MeshLib.box_into(st, Vector3(s * (hw + 0.2), 5.3, 0), Vector3(0.45, 0.2, 1.6), stone.darkened(0.2))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, false)
	mi.material_override = LostCity.stone_mat()
	mi.visibility_range_end = 120.0
	add_child(mi)
	var ms := MeshLib.begin()
	for s: float in [-1.0, 1.0]:
		for y in ROWS:
			for z in [-0.6, 0.0, 0.6]:
				MeshLib.box_into(ms, Vector3(s * (hw - 0.17), y, z), Vector3(0.03, 0.12, 0.12), Color(1, 1, 1))
	_mouth_mat = StandardMaterial3D.new()
	_mouth_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mouth_mat.albedo_color = Color(0.15, 0.1, 0.05)
	var mm := MeshInstance3D.new()
	mm.mesh = MeshLib.finish(ms, false)
	mm.material_override = _mouth_mat
	add_child(mm)
	var dmesh := MeshLib.begin()
	MeshLib.tube_into(dmesh, [Vector3(-0.3, 0, 0), Vector3(0.3, 0, 0)], [0.025, 0.005], 4, Color(0.85, 0.82, 0.7))
	var dart := MeshLib.finish(dmesh, false)
	var dmat := SeaLife.reef_mat(0.3)
	for i in ROWS.size() * 3:
		var dm := MeshInstance3D.new()
		dm.mesh = dart
		dm.material_override = dmat
		dm.visible = false
		dm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(dm)
		_darts.append(dm)


## Which side fires (-1 / +1) and how far the volley has flown, or [0, 0].
func _volley(t: float) -> Array:
	var ph := fposmod(t + offset, period)
	var fly := width / SPEED
	var half := period * 0.5
	for k in 2:
		var start := k * half
		if ph >= start and ph < start + fly:
			return [-1.0 if k == 0 else 1.0, (ph - start) * SPEED]
	return [0.0, 0.0]


func _warning(t: float) -> bool:
	var ph := fposmod(t + offset, period)
	var half := period * 0.5
	return ph > period - WARN or (ph > half - WARN and ph < half)


func _process(delta: float) -> void:
	var t := WorldBuilder.clock(get_tree())
	var v := _volley(t)
	var side: float = v[0]
	_mouth_mat.albedo_color = Color(1.0, 0.75, 0.3) if _warning(t) else Color(0.15, 0.1, 0.05)
	var hw := width * 0.5
	var i := 0
	for y in ROWS:
		for z in [-0.6, 0.0, 0.6]:
			var dm := _darts[i]
			i += 1
			dm.visible = side != 0.0
			if side != 0.0:
				dm.position = Vector3(side * (hw - 0.2) - side * float(v[1]), y, z)
				dm.rotation.y = 0.0 if side < 0.0 else PI
	var cyc := int(floor((t + offset) / (period * 0.5)))
	var d := WorldBuilder.local_diver(get_tree())
	if side != 0.0 and _clicked != cyc:
		_clicked = cyc
		if d != null and d.global_position.distance_to(global_position) < 30.0:
			Sfx.play_at("click", global_position, -2.0, 0.7, 5.0, 30.0)
	_cool -= delta
	if side == 0.0 or d == null or d.dead or _cool > 0.0:
		return
	var rel := global_transform.basis.inverse() * (d.global_position + Vector3(0, 0.4, 0) - global_position)
	var front: float = side * (hw - 0.2) - side * float(v[1])
	if absf(rel.z) > 1.1 or rel.y < 0.3 or rel.y > 4.8:
		return
	if absf(rel.x - front) > 0.9:
		return
	_cool = 0.7
	d.take_damage(DAMAGE, global_transform.basis * Vector3(-side, 0, 0) * 3.0, "msg_dart")
