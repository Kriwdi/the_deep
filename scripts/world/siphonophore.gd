class_name Siphonophore
extends Node3D
## A siphonophore: a colony strung out along one stem many metres long,
## a swimming bell at the top and clusters of glowing zooids below. It
## hangs in the black water of the abyss and sways slowly; the glow runs
## down the string in waves, and touching it does nothing (it is only
## alive, not a hazard).

var length := 10.0
var seed_value := 0

var _mat: ShaderMaterial
var _t := 0.0
var _mi: MeshInstance3D


func _ready() -> void:
	Logbook.tag(self, "siphonophore")
	var key := "siphon_%d_%d" % [int(length), seed_value % 4]
	_mi = MeshInstance3D.new()
	_mi.mesh = MeshLib.cached(key, _build.bind(float(int(length)), seed_value % 4))
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/siphon_glow.gdshader")
	_mat.set_shader_parameter("span", length)
	_mat.set_shader_parameter("phase", float(seed_value % 1000) * 0.01)
	_mi.material_override = _mat
	_mi.visibility_range_end = 120.0
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mi)
	_t = float(seed_value % 997) * 0.1


func _process(delta: float) -> void:
	_t += delta
	rotation = Vector3(sin(_t * 0.17) * 0.08, _t * 0.03, cos(_t * 0.13) * 0.08)
	position.y += sin(_t * 0.4) * 0.002


static func _build(len_m: float, variant: int) -> ArrayMesh:
	var st := MeshLib.begin()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7700 + variant * 13 + int(len_m)
	# Stem: a gentle S hanging down from the bell.
	var pts: Array = []
	var radii: Array = []
	var n := int(len_m * 2.0)
	for i in n + 1:
		var t := float(i) / n
		pts.append(Vector3(sin(t * 3.0 + variant) * 0.5 * t, -t * len_m, cos(t * 2.3 + variant) * 0.4 * t))
		radii.append(0.012)
	MeshLib.tube_into(st, pts, radii, 4, Color(0.9, 0.7, 0.9), Color(0.6, 0.4, 0.8), false)
	# Swimming bells at the top.
	for k in 4:
		var c := Vector3(sin(k * 1.7) * 0.06, 0.12 + k * 0.1, cos(k * 1.7) * 0.06)
		MeshLib.sphere_into(st, c, Vector3(0.07, 0.09, 0.07), Color(0.75, 0.85, 1.0), 7, 4)
	# Zooid clusters every 20–35 cm: a little glowing bulb and a few fronds.
	var d := 0.25
	while d < len_m:
		var t := d / len_m
		var i := int(t * n)
		var c: Vector3 = pts[mini(i, n)]
		var col := Color(0.95, 0.45, 0.85).lerp(Color(0.5, 0.75, 1.0), rng.randf())
		MeshLib.sphere_into(st, c, Vector3.ONE * rng.randf_range(0.03, 0.06), col, 5, 3)
		for f in 3:
			var a := rng.randf() * TAU
			var tip := c + Vector3(cos(a) * 0.12, -rng.randf_range(0.1, 0.35), sin(a) * 0.12)
			MeshLib.tube_into(st, [c, c.lerp(tip, 0.5) + Vector3(0, 0.03, 0), tip], [0.006, 0.005, 0.002], 3, col, col.darkened(0.3), false)
		d += rng.randf_range(0.2, 0.35)
	return MeshLib.finish(st, false)
