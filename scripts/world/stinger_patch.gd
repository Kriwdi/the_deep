class_name StingerPatch
extends Node3D
## A patch of fire anemones (Kelp Forest): orange, softly glowing, their
## tentacles burn whoever brushes through them.

const TICK := 0.5
const DAMAGE := 6.0

var radius := 1.8
var seed_value := 0
var _tick := 0.0


func _ready() -> void:
	Logbook.tag(self, "stinger")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var mat := SeaLife.creature_mat(2, {"amp": 0.2, "speed": 1.6, "height": 0.45, "sheen": 0.35, "glow": 0.55})
	for i in int(radius * 5.0):
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * radius
		var mi := MeshInstance3D.new()
		mi.mesh = SeaLife.anemone_mesh(rng.randi() % 3, [Color(1.0, 0.25, 0.05), Color(0.95, 0.4, 0.05)][rng.randi() % 2])
		mi.material_override = mat
		mi.position = Vector3(cos(a) * r, -0.05, sin(a) * r)
		mi.rotation.y = rng.randf() * TAU
		mi.scale = Vector3.ONE * rng.randf_range(1.4, 2.4)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 70.0
		add_child(mi)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.5, 0.2)
	glow.light_energy = 0.6
	glow.omni_range = radius + 2.5
	glow.position = Vector3(0, 0.6, 0)
	glow.shadow_enabled = false
	add_child(glow)


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = TICK
	for d in BuildKit.divers_near(get_tree(), global_position + Vector3(0, 0.4, 0), radius + 0.5):
		var out: Vector3 = d.global_position - global_position
		out.y = 1.0
		d.take_damage(DAMAGE, out.normalized() * 2.0, "msg_sting")
