class_name FishSchool
extends MultiMeshInstance3D
## A school of small fish circling an area. Pure ambience.

var count := 22
var radius := 6.0
var speed := 0.35
var color := Color(1.0, 0.55, 0.15)
var _t := 0.0
var _offsets: Array[Vector3] = []


func _ready() -> void:
	_t = randf() * 10.0
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var pm := PrismMesh.new()
	pm.size = Vector3(0.16, 0.45, 0.07)
	mm.mesh = pm
	mm.instance_count = count
	multimesh = mm
	material_override = BuildKit.mat(color, 0.25)
	for i in count:
		_offsets.append(Vector3(randf_range(-1.4, 1.4), randf_range(-1.0, 1.0), randf_range(-1.5, 1.5)))


func _process(delta: float) -> void:
	_t += delta * speed
	for i in count:
		var o := _offsets[i]
		var ang := _t + o.z * 0.12
		var p := Vector3(cos(ang) * (radius + o.x), o.y + sin(_t * 2.0 + o.x) * 0.4, sin(ang) * (radius + o.x))
		var tangent := Vector3(-sin(ang), 0.0, cos(ang))
		var b := Basis.looking_at(tangent, Vector3.UP) * Basis(Vector3.RIGHT, -PI / 2)
		multimesh.set_instance_transform(i, Transform3D(b, p))
