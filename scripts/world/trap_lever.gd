class_name TrapLever
extends Node3D
## A temple warden's lever: a bronze handle on a carved post at the mouth of
## a trapped passage. Pulling it jams the traps tied to it for a few
## seconds (their gears grind still), then it needs time to wind back.
## A diver can pull it for the others and come through last, alone.
## The host keeps the jams so every peer stops the same traps at the same
## moment: traps read `time(t)` instead of the shared clock, which stands
## still while a jam lasts and runs on afterwards without a jump.
## The node sits at the handle (interactables are found by position).

const JAM := 8.0
const WIND := 30.0       # from one pull to the next

var spans: Array = []    # [start, end] on the shared clock
var _handle: Node3D
var _glyph: StandardMaterial3D
var _light: OmniLight3D


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("trap_lever")
	Logbook.tag(self, "trap_lever")
	var st := MeshLib.begin()
	var stone := Color(0.62, 0.6, 0.54)
	MeshLib.box_into(st, Vector3(0, -0.55, -0.25), Vector3(0.35, 0.65, 0.2), stone)
	MeshLib.box_into(st, Vector3(0, 0.15, -0.25), Vector3(0.42, 0.08, 0.25), stone.darkened(0.2))
	MeshLib.box_into(st, Vector3(0, -1.15, -0.25), Vector3(0.5, 0.08, 0.35), stone.darkened(0.15))
	var post := MeshInstance3D.new()
	post.mesh = MeshLib.finish(st, false)
	post.material_override = LostCity.stone_mat()
	add_child(post)
	# A glyph on the post: lit while ready, dark while it winds back.
	var gs := MeshLib.begin()
	MeshLib.box_into(gs, Vector3(0, -0.45, -0.04), Vector3(0.14, 0.14, 0.01), Color.WHITE, Basis(Vector3(0, 0, 1), 0.785))
	MeshLib.box_into(gs, Vector3(0, -0.45, -0.035), Vector3(0.05, 0.22, 0.01), Color.WHITE)
	_glyph = StandardMaterial3D.new()
	_glyph.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var gm := MeshInstance3D.new()
	gm.mesh = MeshLib.finish(gs, false)
	gm.material_override = _glyph
	add_child(gm)
	_handle = Node3D.new()
	_handle.position = Vector3(0, -0.45, -0.05)
	add_child(_handle)
	var hs := MeshLib.begin()
	var bronze := Color(0.6, 0.46, 0.24)
	MeshLib.tube_into(hs, [Vector3.ZERO, Vector3(0, 0.75, 0.12)], [0.05, 0.04], 6, bronze)
	MeshLib.sphere_into(hs, Vector3(0, 0.8, 0.13), Vector3.ONE * 0.1, bronze.lightened(0.2), 6, 4)
	MeshLib.sphere_into(hs, Vector3.ZERO, Vector3.ONE * 0.09, bronze.darkened(0.3), 6, 4)
	var hm := MeshInstance3D.new()
	hm.mesh = MeshLib.finish(hs, false)
	hm.material_override = SeaLife.textured_mat("rusty_metal_02", "", 0.5, 0.35, 0.5)
	_handle.add_child(hm)
	_light = OmniLight3D.new()
	_light.omni_range = 4.0
	_light.position = Vector3(0, -0.3, 0.4)
	add_child(_light)


func _last() -> float:
	return -INF if spans.is_empty() else float(spans[-1][0])


## Seconds until the lever can be pulled again (0 = ready).
func wait_left(t: float) -> float:
	return maxf(0.0, _last() + WIND - t)


func jammed(t: float) -> bool:
	return not spans.is_empty() and t >= float(spans[-1][0]) and t < float(spans[-1][1])


## The traps' own time: the shared clock minus every second spent jammed.
func time(t: float) -> float:
	var s := t
	for sp in spans:
		s -= clampf(t - float(sp[0]), 0.0, float(sp[1]) - float(sp[0]))
	return s


## Called on every peer by the host's broadcast.
func apply_jam(start: float) -> void:
	if not spans.is_empty() and start < float(spans[-1][1]):
		return
	spans.append([start, start + JAM])
	Sfx.play_at("creak", global_position, 0.0, 0.5, 8.0, 50.0)
	Sfx.play_at("rocks", global_position, -6.0, 1.3, 8.0, 50.0)
	var d := WorldBuilder.local_diver(get_tree())
	if d and d.global_position.distance_to(global_position) < 60.0:
		d.message.emit(Loc.t("msg_lever_jam"))


func get_prompt() -> String:
	var t := WorldBuilder.clock(get_tree())
	var w := wait_left(t)
	if w > 0.0:
		return Loc.t("prompt_lever_wait", [int(ceil(w))])
	return Loc.t("prompt_lever")


func interact(_diver: Node) -> void:
	if wait_left(WorldBuilder.clock(get_tree())) > 0.0:
		return
	var dive := get_tree().get_first_node_in_group("dive")
	if dive and dive.has_method("request_jam"):
		dive.request_jam(self)
	else:
		apply_jam(WorldBuilder.clock(get_tree()))


func _process(_delta: float) -> void:
	var t := WorldBuilder.clock(get_tree())
	var w := wait_left(t)
	var j := jammed(t)
	# Pulled down while jammed, then it creeps back up as it winds.
	var k := 1.0 if j else clampf(w / (WIND - JAM), 0.0, 1.0)
	_handle.rotation.x = lerpf(-0.5, 1.1, k)
	var is_ready := w <= 0.0
	var c := Color(1.0, 0.75, 0.35) if is_ready else (Color(0.5, 0.9, 1.0) if j else Color(0.2, 0.15, 0.1))
	if j:
		c = c * (0.7 + 0.3 * sin(t * 8.0))
	_glyph.albedo_color = c
	_light.light_color = c
	_light.light_energy = 0.8 if is_ready else (1.2 if j else 0.0)
