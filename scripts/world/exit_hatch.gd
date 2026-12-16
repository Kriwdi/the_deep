class_name ExitHatch
extends Node3D
## The hatch in a safe room that leads to the next zone: a round pressure
## door on a hinge, its locking wheel, and three cell sockets around it.
## Installing cells slides each one into its socket with a flash; the last
## one spins the wheel and cracks the door open on a lit airlock, and
## finishing the zone swings it wide (`set_cells`, `open_wide`).

signal used(diver: Node)

const R := 0.9
const SOCKETS := 3

var _door: Node3D
var _wheel: Node3D
var _cells: Array[Node3D] = []
var _lamps: Array[MeshInstance3D] = []
var _status: MeshInstance3D
var _glow: OmniLight3D
var _shown := -1
var _opened := false

static var _lit_mat: Material
static var _off_mat: Material


func _ready() -> void:
	add_to_group("interactable")
	process_mode = Node.PROCESS_MODE_ALWAYS  # keeps swinging behind the zone-complete panel
	if _lit_mat == null:
		_lit_mat = BuildKit.mat(Color(0.45, 1.0, 0.85), 1.6)
		_off_mat = BuildKit.smooth(Color(0.25, 0.08, 0.06), 0.6)
	var steel := BuildKit.smooth(Color(0.42, 0.47, 0.5))
	var dark := BuildKit.smooth(Color(0.08, 0.1, 0.11))
	var brass := BuildKit.smooth(Color(1.0, 0.72, 0.22))
	# The frame: a heavy ring round a dark, lit airlock throat.
	var rim := TorusMesh.new()
	rim.inner_radius = R - 0.04
	rim.outer_radius = R + 0.2
	rim.rings = 28
	rim.ring_segments = 10
	BuildKit.mesh(self, rim, Vector3(0, 0, 0.02), steel, Vector3(PI / 2, 0, 0))
	# (in front of the wall plating: the leaf covers it while shut)
	BuildKit.mesh(self, BuildKit.cylinder(R, R, 0.02, 24), Vector3(0, 0, 0.0), dark, Vector3(PI / 2, 0, 0))
	var throat := BuildKit.mesh(self, BuildKit.cylinder(R * 0.82, R * 0.82, 0.01, 24), Vector3(0, 0, 0.015),
			BuildKit.mat(Color(0.3, 0.85, 1.0), 1.2), Vector3(PI / 2, 0, 0))
	throat.name = "Throat"
	for k in 8:
		var a := TAU * k / 8.0
		BuildKit.mesh(self, BuildKit.low_poly_sphere(0.05, 6, 3), Vector3(cos(a), sin(a), 0.0) * (R + 0.08) + Vector3(0, 0, 0.12), steel)
	_glow = OmniLight3D.new()
	_glow.light_color = Color(0.45, 0.9, 1.0)
	_glow.light_energy = 0.0
	_glow.omni_range = 6.0
	_glow.position = Vector3(0, 0, 0.6)
	add_child(_glow)
	# The door, hinged on its left edge.
	_door = Node3D.new()
	_door.name = "Door"
	_door.position = Vector3(-R, 0, 0.1)
	add_child(_door)
	var leaf := Node3D.new()
	leaf.position = Vector3(R, 0, 0)
	_door.add_child(leaf)
	BuildKit.mesh(leaf, BuildKit.cylinder(R, R, 0.16, 24), Vector3.ZERO, steel, Vector3(PI / 2, 0, 0))
	BuildKit.mesh(leaf, BuildKit.cylinder(R * 0.55, R * 0.7, 0.08, 20), Vector3(0, 0, 0.1), steel, Vector3(PI / 2, 0, 0))
	for sy: float in [-0.55, 0.55]:
		BuildKit.mesh(_door, BuildKit.cylinder(0.08, 0.08, 0.3, 10), Vector3(0, sy, 0), dark)
	# The locking wheel with its spokes.
	_wheel = Node3D.new()
	_wheel.position = Vector3(0, 0, 0.2)
	leaf.add_child(_wheel)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.36
	ring.outer_radius = 0.44
	ring.rings = 20
	ring.ring_segments = 8
	BuildKit.mesh(_wheel, ring, Vector3(0, 0, 0.05), brass, Vector3(PI / 2, 0, 0))
	BuildKit.mesh(_wheel, BuildKit.cylinder(0.08, 0.1, 0.12, 10), Vector3(0, 0, 0.02), brass, Vector3(PI / 2, 0, 0))
	for k in 3:
		var spoke := BuildKit.mesh(_wheel, BuildKit.cylinder(0.025, 0.025, 0.8, 6), Vector3(0, 0, 0.05), brass)
		spoke.rotation.z = PI * k / 3.0
	# Cell sockets in an arc beside the door, each with a lamp.
	for i in SOCKETS:
		var a := lerpf(0.62, -0.62, float(i) / (SOCKETS - 1))  # beside the door, clear of the sign above
		var c := Vector3(cos(a), sin(a), 0) * (R + 0.55)
		BuildKit.mesh(self, BuildKit.cylinder(0.14, 0.17, 0.5, 12), c, steel, Vector3(PI / 2, 0, 0))
		BuildKit.mesh(self, BuildKit.cylinder(0.1, 0.1, 0.02, 12), c + Vector3(0, 0, 0.18), dark, Vector3(PI / 2, 0, 0))
		var cell := Node3D.new()
		cell.position = c + Vector3(0, 0, 0.6)
		cell.visible = false
		add_child(cell)
		BuildKit.mesh(cell, BuildKit.cylinder(0.085, 0.085, 0.34, 10), Vector3.ZERO, _lit_mat, Vector3(PI / 2, 0, 0))
		BuildKit.mesh(cell, BuildKit.cylinder(0.095, 0.095, 0.06, 10), Vector3(0, 0, 0.17), steel, Vector3(PI / 2, 0, 0))
		_cells.append(cell)
		var lamp := BuildKit.mesh(self, BuildKit.low_poly_sphere(0.05, 6, 3), c * 1.18 + Vector3(0, 0, 0.12), _off_mat) as MeshInstance3D
		_lamps.append(lamp)
	_status = BuildKit.mesh(self, BuildKit.low_poly_sphere(0.09, 8, 4), Vector3(0, -R - 0.3, 0.12), _off_mat) as MeshInstance3D


## Shows `n` installed cells. The first call only sets the state; later
## ones animate each new cell in, and the last one unlocks the door.
func set_cells(n: int) -> void:
	n = clampi(n, 0, SOCKETS)
	var first := _shown < 0
	var from := maxi(_shown, 0)
	_shown = n
	for i in SOCKETS:
		_lamps[i].material_override = _lit_mat if i < n else _off_mat
	if first:
		for i in n:
			(_cells[i] as Node3D).visible = true
			_cells[i].position.z = 0.18
		if n >= SOCKETS:
			_set_unlocked(false)
		return
	for i in range(from, n):
		var cell: Node3D = _cells[i]
		cell.visible = true
		cell.position.z = 0.75
		cell.scale = Vector3.ONE * 0.6
		var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.25 * (i - from))
		tw.tween_property(cell, "scale", Vector3.ONE, 0.15)
		tw.tween_property(cell, "position:z", 0.18, 0.45)
		tw.tween_callback(_flash.bind(i))
	if n >= SOCKETS:
		var tw2 := create_tween()
		tw2.tween_interval(0.25 * (n - from) + 0.5)
		tw2.tween_callback(_set_unlocked.bind(true))


func _flash(i: int) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(0.45, 1.0, 0.85)
	l.light_energy = 3.0
	l.omni_range = 2.5
	l.position = _cells[i].position + Vector3(0, 0, 0.2)
	add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.6)
	tw.tween_callback(l.queue_free)
	var bump := create_tween()
	bump.tween_property(_lamps[i], "scale", Vector3.ONE * 1.8, 0.08)
	bump.tween_property(_lamps[i], "scale", Vector3.ONE, 0.3)


## Powered: the wheel spins free and the door cracks open on the lit airlock.
func _set_unlocked(animate: bool) -> void:
	_status.material_override = _lit_mat
	if not animate:
		_wheel.rotation.z = -TAU * 2.0
		_door.rotation.y = -0.22
		_glow.light_energy = 1.2
		return
	var tw := create_tween()
	tw.tween_property(_wheel, "rotation:z", -TAU * 2.0, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_door, "position:z", 0.16, 0.12)
	tw.tween_property(_door, "position:z", 0.1, 0.12)
	tw.parallel().tween_property(_door, "rotation:y", -0.22, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_glow, "light_energy", 1.2, 0.9)


## The way on: the door swings wide and the airlock light floods the room.
func open_wide() -> void:
	if _opened:
		return
	_opened = true
	if _shown < SOCKETS:
		_wheel.rotation.z = -TAU * 2.0
	var tw := create_tween().set_parallel()
	tw.tween_property(_door, "rotation:y", -1.75, 1.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_glow, "light_energy", 3.0, 1.0)
	tw.tween_property(_glow, "omni_range", 10.0, 1.0)


func is_open() -> bool:
	return _opened


func get_prompt() -> String:
	var dive := get_tree().get_first_node_in_group("dive")
	if dive and dive.cells_in < Zone.CELLS_NEEDED:
		return Loc.t("prompt_hatch_power", [dive.cells_in, Zone.CELLS_NEEDED])
	return Loc.t("prompt_exit")


func interact(diver: Node) -> void:
	used.emit(diver)
