class_name Outline
extends RefCounted
## Puts a thin glowing outline on every mesh of a node (as a material
## overlay, so shared materials are untouched) and takes it off again.

static var _mat: ShaderMaterial


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://shaders/outline.gdshader")
	return _mat


static func set_on(node: Variant, on: bool) -> void:
	if node == null or not is_instance_valid(node) or not node is Node:
		return
	for mi in node.find_children("*", "GeometryInstance3D", true, false):
		if mi is Label3D or mi is GPUParticles3D:
			continue
		(mi as GeometryInstance3D).material_overlay = material() if on else null
