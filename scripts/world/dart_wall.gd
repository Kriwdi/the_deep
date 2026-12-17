class_name DartWall
extends Node3D
## A temple trap: carved plates face each other across a corridor, their
## mouths set in rows. On the shared clock the mouths glow, click, and a
## volley of bone darts flies across the corridor; a moment later the other
## side answers. Each dart that strikes stings. The node sits on the floor
## at the corridor's middle; local X runs across it. Each volley leaves one
## row of mouths silent (it stays dark while the others glow): that height is
## the way through.

const ROWS := [0.9, 2.0, 3.1, 4.2]
const SPEED := 16.0
const DAMAGE := 9.0
const WARN := 0.9

var width := 10.0       # wall to wall
var period := 5.0
var offset := 0.0
var salt := 0           # varies the gap pattern between walls
var lever: TrapLever
var _darts: Array[MeshInstance3D] = []
var _mouth_mats := {}   # Vector2i(side, row) -> material
var _cool := 0.0
var _clicked := -1


func _ready() -> void:
	Logbook.tag(self, "dart_wall")
	var st := MeshLib.begin()
	var stone := Color(0.43, 0.42, 0.37)
	var hw := width * 0.5
	for s: float in [-1.0, 1.0]:
		var x := s * (hw + 0.2)
		MeshLib.rounded_box_into(st, Vector3(x, 2.6, 0), Vector3(0.35, 2.6, 1.4), 0.12, stone)
		MeshLib.rounded_box_into(st, Vector3(x, 5.3, 0), Vector3(0.45, 0.2, 1.6), 0.1, stone.darkened(0.2))
		MeshLib.rounded_box_into(st, Vector3(x, 0.15, 0), Vector3(0.45, 0.15, 1.55), 0.1, stone.darkened(0.15))
		# Each dart mouth sits in a carved, lipped ring on the inner face.
		var fx := s * (hw - 0.15)
		for r in ROWS.size():
			for zz in [-0.6, 0.0, 0.6]:
				var ring := []
				for k in 13:
					var a := TAU * k / 12.0
					ring.append(Vector3(fx, ROWS[r] + sin(a) * 0.17, zz + cos(a) * 0.17))
				MeshLib.tube_into(st, ring, ring.map(func(_q: Vector3) -> float: return 0.04), 5, stone.lightened(0.08), stone.lightened(0.08), false)
		# A worn band of glyph-like grooves between the rows.
		for gy in [0.4, 1.45, 2.55, 3.65, 4.75]:
			MeshLib.tube_into(st, [Vector3(fx, gy, -1.2), Vector3(fx, gy, 1.2)], [0.025, 0.025], 4, stone.darkened(0.3))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	mi.material_override = LostCity.stone_mat()
	mi.visibility_range_end = 120.0
	add_child(mi)
	for s: int in [-1, 1]:
		for r in ROWS.size():
			var ms := MeshLib.begin()
			for z in [-0.6, 0.0, 0.6]:
				MeshLib.box_into(ms, Vector3(s * (hw - 0.17), ROWS[r], z), Vector3(0.03, 0.12, 0.12), Color(1, 1, 1))
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = Color(0.15, 0.1, 0.05)
			var mm := MeshInstance3D.new()
			mm.mesh = MeshLib.finish(ms, false)
			mm.material_override = mat
			add_child(mm)
			_mouth_mats[Vector2i(s, r)] = mat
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


## The volley number at a time (two per period: even ones fire from -X).
func volley_index(t: float) -> int:
	return int(floor((t + offset) / (period * 0.5)))


static func side_of(volley: int) -> int:
	return -1 if posmod(volley, 2) == 0 else 1


## The row that stays silent in a volley.
func gap_row(volley: int) -> int:
	return posmod(volley * 7 + salt * 3 + (volley / 3) * 5, ROWS.size())


## Which side fires (-1 / +1), how far the volley has flown and its gap row,
## or [0, 0, -1] between volleys.
func _volley(t: float) -> Array:
	var vi := volley_index(t)
	var into := (t + offset) - vi * period * 0.5
	if into < width / SPEED:
		return [float(side_of(vi)), into * SPEED, gap_row(vi)]
	return [0.0, 0.0, -1]


## Whether a diver this high over the floor would be struck by a volley.
func row_hits(y: float, gap: int) -> bool:
	for r in ROWS.size():
		if r != gap and absf(y - float(ROWS[r])) < 0.75:
			return true
	return false


func _process(delta: float) -> void:
	var now := WorldBuilder.clock(get_tree())
	var jam := lever != null and lever.jammed(now)
	var t := lever.time(now) if lever else now
	var v := _volley(t)
	var side: float = v[0] if not jam else 0.0
	# The mouths of the side about to fire glow, all but the silent row.
	var nv := volley_index(t) + 1
	var into := (t + offset) - (nv - 1) * period * 0.5
	var warn := into > period * 0.5 - WARN and not jam
	for key: Vector2i in _mouth_mats:
		var lit := warn and key.x == side_of(nv) and key.y != gap_row(nv)
		(_mouth_mats[key] as StandardMaterial3D).albedo_color = Color(1.0, 0.75, 0.3) if lit else Color(0.15, 0.1, 0.05)
	var hw := width * 0.5
	var i := 0
	for r in ROWS.size():
		for z in [-0.6, 0.0, 0.6]:
			var dm := _darts[i]
			i += 1
			dm.visible = side != 0.0 and r != int(v[2])
			if dm.visible:
				dm.position = Vector3(side * (hw - 0.2) - side * float(v[1]), ROWS[r], z)
				dm.rotation.y = 0.0 if side < 0.0 else PI
	var cyc := volley_index(t)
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
	if absf(rel.z) > 1.1 or not row_hits(rel.y, int(v[2])):
		return
	if absf(rel.x - front) > 0.9:
		return
	_cool = 0.7
	d.take_damage(DAMAGE, global_transform.basis * Vector3(-side, 0, 0) * 3.0, "msg_dart")
