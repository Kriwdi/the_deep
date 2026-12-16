class_name FishSchool
extends MultiMeshInstance3D
## A school of fish circling an area; it bends away from nearby divers.

var count := 22
var radius := 6.0
var speed := 0.35
var kind := "reef"
var seed_value := 0
var _t := 0.0
var _offsets: Array[Vector3] = []
var _scatter := Vector3.ZERO


func _ready() -> void:
	Logbook.tag(self, {"sardine": "sardine", "cave": "cave_fish"}.get(kind, "reef_fish"))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_t = rng.randf() * 10.0
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = SeaLife.fish_mesh(kind)
	mm.instance_count = count
	multimesh = mm
	var L: float = SeaLife.FISH[kind].len
	material_override = SeaLife.creature_mat(0, {"length": L, "amp": 0.35, "speed": 9.0, "use_custom": true, "sheen": 0.55})
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in count:
		_offsets.append(Vector3(rng.randf_range(-1.4, 1.4), rng.randf_range(-1.0, 1.0), rng.randf_range(-1.5, 1.5)))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), 0, 0))


func _process(delta: float) -> void:
	_t += delta * speed
	# Flee from divers: push the whole school away from the nearest one.
	var push := Vector3.ZERO
	for d in BuildKit.divers_near(get_tree(), global_position, radius + 5.0):
		var away: Vector3 = global_position - d.global_position
		push += away.normalized() * (radius + 5.0 - away.length())
	_scatter = _scatter.lerp(push.limit_length(6.0), 1.0 - exp(-2.0 * delta))
	var sc := 1.0 + _scatter.length() * 0.08
	for i in count:
		var o := _offsets[i]
		var ang := _t + o.z * 0.12
		var r := radius + o.x
		var p := Vector3(cos(ang) * r, o.y + sin(_t * 2.0 + o.x) * 0.4, sin(ang) * r) * Vector3(sc, 1, sc) + _scatter
		var tangent := Vector3(-sin(ang), sin(_t * 2.0 + o.x) * 0.1, cos(ang)).normalized()
		multimesh.set_instance_transform(i, Transform3D(Basis.looking_at(tangent, Vector3.UP), p))
