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
var _beats: PackedFloat32Array = []   # per fish tail beat (cycles)
var _rates: PackedFloat32Array = []
var _jit: Array[Vector3] = []          # per fish dart when the school startles
var _alarm := 0.0
var _shy := Vector3.ZERO               # push away from a disturbance, fading
var tame := false                      # followers of a torch: no fleeing from divers


func _ready() -> void:
	Logbook.tag(self, {"sardine": "sardine", "cave": "cave_fish"}.get(kind, "reef_fish"))
	if not tame:
		add_to_group("skittish")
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
	material_override = SeaLife.creature_mat(0, {"length": L, "amp": 0.35, "speed": 9.0, "use_custom": true, "custom_beat": true, "sheen": 0.55, "skin": 1, "skin_scale": snappedf(L * 0.045, 0.001)})
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in count:
		_offsets.append(Vector3(rng.randf_range(-1.4, 1.4), rng.randf_range(-1.0, 1.0), rng.randf_range(-1.5, 1.5)))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), 0, 0))
		_beats.append(rng.randf())
		_rates.append(rng.randf_range(1.1, 1.7))
		_jit.append(Vector3.ZERO)


func _startle() -> void:
	_alarm = 1.0
	for i in count:
		_jit[i] = Vector3(randf_range(-1, 1), randf_range(-0.5, 0.5), randf_range(-1, 1)) * 1.6
	if count >= 15:
		Sfx.play_at("flutter", global_position, -8.0 + minf(count, 60) * 0.08, randf_range(0.9, 1.15), 6.0, 40.0)


## A crate bursting, a flare, a sonar sweep: the school darts away from it.
func disturb(from: Vector3, strength: float) -> void:
	var away := global_position - from
	away.y *= 0.3
	_shy += away.normalized() * 6.0 * strength
	if _alarm < 0.2:
		_startle()


func _process(delta: float) -> void:
	# Flee from divers: push the whole school away from the nearest one; a
	# sudden approach startles it (every fish darts its own way, tails
	# beating fast, then they close up again).
	var push := Vector3.ZERO
	var nearest := INF
	if not tame:
		for d in BuildKit.divers_near(get_tree(), global_position, radius + 5.0):
			var away: Vector3 = global_position - d.global_position
			push += away.normalized() * (radius + 5.0 - away.length())
			nearest = minf(nearest, away.length())
		# Predators passing by part the school much further out.
		for pr in get_tree().get_nodes_in_group("predators"):
			var reach := radius + float(pr.get_meta("scare_reach", 9.0))
			var away2: Vector3 = global_position - (pr as Node3D).global_position
			if away2.length() < reach:
				push += away2.normalized() * (reach - away2.length()) * 1.4
				if away2.length() < reach * 0.6:
					nearest = minf(nearest, 0.0)
	push += _shy
	_shy = _shy.lerp(Vector3.ZERO, 1.0 - exp(-0.4 * delta))
	if nearest < radius + 1.5 and _alarm < 0.2:
		_startle()
	_alarm = maxf(0.0, _alarm - delta * 0.6)
	var dash := 1.0 + 2.5 * _alarm
	_t += delta * speed * (1.0 + 0.8 * _alarm)
	_scatter = _scatter.lerp(push.limit_length(6.0), 1.0 - exp(-2.0 * delta))
	var sc := 1.0 + _scatter.length() * 0.08
	for i in count:
		var o := _offsets[i]
		var ang := _t + o.z * 0.12
		var r := radius + o.x
		_jit[i] = _jit[i].lerp(Vector3.ZERO, 1.0 - exp(-0.8 * delta))
		var wob := sin(_t * 2.0 + o.x)
		var p := Vector3(cos(ang) * r, o.y + wob * 0.4, sin(ang) * r) * Vector3(sc, 1, sc) + _scatter + _jit[i]
		var tangent := Vector3(-sin(ang), wob * 0.1, cos(ang)).normalized()
		# Circling means a steady turn: bank in towards the centre and curve
		# the body; each fish beats its tail at its own rate.
		var b := Basis.looking_at(tangent, Vector3.UP)
		b = b.rotated(tangent, 0.25 + 0.1 * sin(_t * 1.3 + o.y * 3.0))
		multimesh.set_instance_transform(i, Transform3D(b, p))
		_beats[i] = fmod(_beats[i] + delta * _rates[i] * dash * speed * 4.0, 1.0)
		var cd := multimesh.get_instance_custom_data(i)
		cd.b = _beats[i]
		cd.a = 0.25 / maxf(r, 1.0) * 6.0
		multimesh.set_instance_custom_data(i, cd)
