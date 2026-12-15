class_name LobbyBell
extends Node3D
## A ship's bell on a post at the end of the lobby pier; ringing it is heard
## by everyone.

var _bell: Node3D


func _ready() -> void:
	add_to_group("interactable")
	var wood := Color(0.5, 0.38, 0.28)
	var st := MeshLib.begin()
	MeshLib.tube_into(st, [Vector3(0, 0, 0), Vector3(0, 2.3, 0)], [0.1, 0.09], 8, wood, wood)
	MeshLib.box_into(st, Vector3(0.35, 2.25, 0), Vector3(0.4, 0.06, 0.06), wood)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, false)
	mi.material_override = Lobby.wood_mat()
	add_child(mi)
	var body := StaticBody3D.new()
	add_child(body)
	var shape := CylinderShape3D.new()
	shape.radius = 0.12
	shape.height = 2.3
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(0, 1.15, 0)
	body.add_child(cs)
	_bell = Node3D.new()
	_bell.position = Vector3(0.6, 2.18, 0)
	add_child(_bell)
	var bm := MeshLib.cached("ship_bell", func() -> ArrayMesh:
		var s := MeshLib.begin()
		var brass := Color(0.85, 0.62, 0.25)
		var pts := []
		var radii := []
		for i in 9:
			var t := float(i) / 8.0
			pts.append(Vector3(0, -t * 0.42, 0))
			radii.append(0.07 + 0.11 * t * t + (0.03 if i == 8 else 0.0))
		MeshLib.tube_into(s, pts, radii, 14, brass, brass.lightened(0.15))
		MeshLib.sphere_into(s, Vector3(0, -0.44, 0), Vector3(0.04, 0.04, 0.04), brass.darkened(0.3), 6, 4)
		return MeshLib.finish(s, true))
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.metallic = 0.85
	m.roughness = 0.3
	BuildKit.mesh(_bell, bm, Vector3.ZERO, m)
	BuildKit.mesh(_bell, BuildKit.cylinder(0.004, 0.004, 0.5, 4), Vector3(0, -0.6, 0), BuildKit.smooth(Color(0.9, 0.85, 0.7)))


func swing(angle: float) -> void:
	_bell.rotation.x = angle


func get_prompt() -> String:
	return Loc.t("prompt_bell")


func interact(_diver: Node) -> void:
	(get_parent() as Lobby).ring_bell()
