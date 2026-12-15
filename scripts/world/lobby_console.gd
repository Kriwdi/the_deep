class_name LobbyConsole
extends Node3D
## The lobby's Dive Planner: a weathered console with a glowing chart screen.
## Using it opens the planner panel (difficulty, start zone, layout, launch).


func _ready() -> void:
	add_to_group("interactable")
	var body := StaticBody3D.new()
	add_child(body)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.9, 1.1, 1.3)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(0, 0.55, 0)
	body.add_child(cs)
	var st := MeshLib.begin()
	var steel := Color(0.36, 0.42, 0.46)
	var dark := Color(0.16, 0.18, 0.2)
	MeshLib.box_into(st, Vector3(0, 0.45, 0), Vector3(0.42, 0.45, 0.62), steel)
	MeshLib.box_into(st, Vector3(0.05, 1.0, 0), Vector3(0.36, 0.08, 0.6), dark, Basis(Vector3.FORWARD, 0.5))
	MeshLib.box_into(st, Vector3(0, 0.08, 0), Vector3(0.47, 0.08, 0.67), dark)
	for z in [-0.4, -0.2, 0.0, 0.2, 0.4]:
		MeshLib.box_into(st, Vector3(0.36, 1.06, z), Vector3(0.03, 0.03, 0.06), Color(1.0, 0.75, 0.2) if z != 0.0 else Color(0.3, 1.0, 0.5))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, false)
	mi.material_override = SeaLife.textured_mat("painted_metal_shutter", "", 1.5, 0.5, 0.5)
	add_child(mi)
	var screen := BoxMesh.new()
	screen.size = Vector3(0.6, 0.01, 1.05)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.05, 0.25, 0.3)
	sm.emission_enabled = true
	sm.emission = Color(0.2, 0.85, 0.95)
	sm.emission_energy_multiplier = 0.9
	var tilt := Basis(Vector3.FORWARD, 0.5)
	var sc := BuildKit.mesh(self, screen, Vector3(0.05, 1.0, 0) + tilt.y * 0.085, sm)
	sc.basis = tilt
	var lbl := Label3D.new()
	lbl.position = Vector3(0.6, 2.45, 0)
	lbl.rotation.y = PI * 0.5
	lbl.font_size = 48
	lbl.pixel_size = 0.0028
	lbl.outline_size = 10
	lbl.modulate = Color(1.0, 0.95, 0.8)
	add_child(lbl)
	_label = lbl
	_refresh()
	Loc.language_changed.connect(_refresh)


var _label: Label3D


func _refresh() -> void:
	_label.text = Loc.t("planner_sign")


func get_prompt() -> String:
	return Loc.t("prompt_planner")


func interact(_diver: Node) -> void:
	var dive := get_tree().get_first_node_in_group("dive")
	if dive and dive.hud:
		dive.hud.open_planner()
