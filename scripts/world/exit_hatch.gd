class_name ExitHatch
extends Node3D
## The hatch in a safe room that leads to the next zone.

signal used(diver: Node)


func _ready() -> void:
	add_to_group("interactable")
	BuildKit.mesh(self, BuildKit.cylinder(0.9, 0.9, 0.2, 12), Vector3.ZERO,
			BuildKit.mat(Color(0.35, 0.4, 0.45)), Vector3(PI / 2, 0, 0))
	var wheel := TorusMesh.new()
	wheel.inner_radius = 0.35
	wheel.outer_radius = 0.45
	BuildKit.mesh(self, wheel, Vector3(0, 0, 0.15), BuildKit.mat(Color(1.0, 0.75, 0.2), 0.6), Vector3(PI / 2, 0, 0))


func get_prompt() -> String:
	var dive := get_tree().get_first_node_in_group("dive")
	if dive and dive.cells_in < Zone.CELLS_NEEDED:
		return Loc.t("prompt_hatch_power", [dive.cells_in, Zone.CELLS_NEEDED])
	return Loc.t("prompt_exit")


func interact(diver: Node) -> void:
	used.emit(diver)
