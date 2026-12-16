class_name StoryNote
extends Node3D
## A dive slate left behind by the lost Halcyon team: two in every zone,
## lying on the floor along the route. Reading one opens it on the HUD and
## writes it into the profile (each player keeps their own). A small blink
## on its clip helps it to be found, also in the dark zones.

const IDS := ["n1_1", "n1_2", "n2_1", "n2_2", "n3_1", "n3_2", "n4_1", "n4_2", "n5_1", "n5_2"]

var note_id := "n1_1"
var _blink: OmniLight3D
var _lamp: MeshInstance3D
var _t := 0.0


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("story_note")
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.cached("story_note", _build)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.55
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# The clip's little lamp.
	_lamp = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.025
	sm.height = 0.05
	_lamp.mesh = sm
	_lamp.material_override = BuildKit.smooth(Color(1.0, 0.75, 0.3), 3.0)
	_lamp.position = Vector3(0.0, 0.05, -0.15)
	add_child(_lamp)
	_blink = OmniLight3D.new()
	_blink.light_color = Color(1.0, 0.8, 0.45)
	_blink.omni_range = 2.6
	_blink.shadow_enabled = false
	_blink.position = Vector3(0, 0.3, 0)
	add_child(_blink)
	_t = float(hash(note_id) % 100) * 0.05


## Once the world's colliders exist: if a rock sits where the slate was
## dropped, rest it on the rock's top instead of inside it.
func _physics_process(_delta: float) -> void:
	set_physics_process(false)
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 4.0, 0), global_position - Vector3(0, 0.3, 0))
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and (hit.normal as Vector3).y > 0.5 and (hit.position as Vector3).y > global_position.y + 0.05:
		global_position.y = (hit.position as Vector3).y + 0.03


func _process(delta: float) -> void:
	_t += delta
	var k := pow(maxf(0.0, sin(_t * 1.6)), 14.0)
	_blink.light_energy = 0.15 + 1.6 * k
	_lamp.visible = k > 0.05 or fmod(_t, 2.0) < 1.0


static func _build() -> Mesh:
	var st := MeshLib.begin()
	var slate := Color(0.85, 0.75, 0.25)
	var dark := Color(0.12, 0.12, 0.13)
	# The slate, its rim and a clip at the top.
	MeshLib.box_into(st, Vector3(0, 0.012, 0), Vector3(0.17, 0.012, 0.22), slate)
	MeshLib.box_into(st, Vector3(0, 0.03, -0.17), Vector3(0.07, 0.012, 0.03), dark)
	# Pencilled lines.
	for i in 7:
		var w := 0.12 - (0.05 if i == 6 else 0.0) - (i % 3) * 0.012
		MeshLib.box_into(st, Vector3(-0.13 + w, 0.0255, -0.1 + i * 0.04), Vector3(w, 0.0015, 0.004), Color(0.25, 0.25, 0.3))
	# The pencil on its cord.
	MeshLib.tube_into(st, [Vector3(0.21, 0.015, -0.12), Vector3(0.24, 0.015, 0.1)], [0.009, 0.009], 6, Color(0.9, 0.5, 0.15), Color(0.9, 0.5, 0.15))
	MeshLib.tube_into(st, [Vector3(0.21, 0.015, -0.12), Vector3(0.2, 0.012, -0.2), Vector3(0.07, 0.03, -0.18)], [0.003, 0.003, 0.003], 4, dark, dark)
	return MeshLib.finish(st, false)


func get_prompt() -> String:
	return Loc.t("prompt_note")


func interact(diver: Node) -> void:
	var d := diver as Diver
	if d == null or not d.is_local:
		return
	Logbook.record_note(note_id)
	Sfx.play("pickup", 0.8, -8.0)
	var dv := d.get_parent()
	while dv and not dv is Dive:
		dv = dv.get_parent()
	if dv and (dv as Dive).hud:
		(dv as Dive).hud.open_note(note_id)
