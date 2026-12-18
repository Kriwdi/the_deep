class_name AirStation
extends Node3D
## A moored air station on the floor: three tall cylinders on a bolted
## skid, a manifold across their valves, a regulator on a hose and a green
## strobe on a short mast so it can be found in the dark. A diver within
## REACH breathes from it and their tank refills (the rate depends on the
## difficulty, see Diver). Placed by Zone._build_air_stations where the way
## between two breaths of air is long (AirBudget).

const REACH := 2.6

var _strobe: OmniLight3D
var _lamp: MeshInstance3D
var _t := 0.0
var _hiss_t := 0.0
var users := 0  # divers breathing here this frame (set by Diver)


func _ready() -> void:
	add_to_group("air_station")
	Logbook.tag(self, "air_station")
	var body := StaticBody3D.new()
	add_child(body)
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.75
	cyl.height = 1.9
	var cs := CollisionShape3D.new()
	cs.shape = cyl
	cs.position = Vector3(0, 0.95, 0)
	body.add_child(cs)
	var mesh := MeshLib.cached("air_station", _build_mesh)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = SeaLife.reef_mat()
	add_child(mi)
	_lamp = MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.07
	sp.height = 0.14
	_lamp.mesh = sp
	var lm := StandardMaterial3D.new()
	lm.albedo_color = Color(0.4, 1.0, 0.55)
	lm.emission_enabled = true
	lm.emission = Color(0.4, 1.0, 0.55)
	lm.emission_energy_multiplier = 4.0
	_lamp.material_override = lm
	_lamp.position = Vector3(0, 2.35, 0)
	add_child(_lamp)
	_strobe = OmniLight3D.new()
	_strobe.light_color = Color(0.4, 1.0, 0.55)
	_strobe.omni_range = 9.0
	_strobe.light_energy = 0.0
	_strobe.position = Vector3(0, 2.4, 0)
	add_child(_strobe)


static func _build_mesh() -> Mesh:
	var st := MeshLib.begin()
	var steel := Color(0.36, 0.38, 0.4)
	var dark := Color(0.13, 0.14, 0.15)
	var yellow := Color(0.92, 0.7, 0.12)
	var white := Color(0.9, 0.9, 0.86)
	var green := Color(0.15, 0.55, 0.3)
	# The skid: a rounded slab with two runners.
	MeshLib.rounded_box_into(st, Vector3(0, 0.08, 0), Vector3(0.62, 0.08, 0.42), 0.05, steel)
	for sx in [-0.5, 0.5]:
		MeshLib.rounded_box_into(st, Vector3(sx, 0.04, 0), Vector3(0.08, 0.05, 0.5), 0.03, dark)
	# Three cylinders, lathe-turned, with white shoulders and a green band.
	for i in 3:
		var x := (i - 1) * 0.34
		MeshLib.tube_into(st, [Vector3(x, 0.16, 0.02), Vector3(x, 0.2, 0.02), Vector3(x, 0.26, 0.02), Vector3(x, 1.3, 0.02)],
				[0.0, 0.13, 0.15, 0.15], 18, yellow, yellow, false)
		MeshLib.tube_into(st, [Vector3(x, 1.3, 0.02), Vector3(x, 1.38, 0.02), Vector3(x, 1.47, 0.02), Vector3(x, 1.53, 0.02), Vector3(x, 1.57, 0.02)],
				[0.15, 0.145, 0.11, 0.06, 0.0], 18, white, white, false)
		MeshLib.tube_into(st, [Vector3(x, 1.12, 0.02), Vector3(x, 1.18, 0.02)], [0.153, 0.153], 18, green, green, false)
		# Valve on top.
		MeshLib.tube_into(st, [Vector3(x, 1.55, 0.02), Vector3(x, 1.66, 0.02)], [0.03, 0.03], 8, steel, steel, true)
	# Straps round the cylinders, the manifold across the valves.
	for y in [0.55, 1.05]:
		MeshLib.rounded_box_into(st, Vector3(0, y, 0.02), Vector3(0.52, 0.03, 0.17), 0.02, dark)
	MeshLib.tube_into(st, [Vector3(-0.42, 1.66, 0.02), Vector3(0.42, 1.66, 0.02)], [0.025, 0.025], 8, steel, steel, true)
	# Mast with the strobe housing.
	MeshLib.tube_into(st, [Vector3(0.0, 1.66, 0.02), Vector3(0.0, 2.28, 0.02)], [0.025, 0.02], 8, dark, dark, true)
	# Hose looping down the front to a regulator, and a gauge.
	MeshLib.tube_into(st, [Vector3(0.42, 1.66, 0.02), Vector3(0.55, 1.5, 0.2), Vector3(0.5, 1.1, 0.32),
			Vector3(0.36, 0.95, 0.36)], [0.022, 0.022, 0.022, 0.022], 8, dark, dark, true)
	MeshLib.sphere_into(st, Vector3(0.34, 0.92, 0.38), Vector3(0.06, 0.05, 0.05), dark)
	MeshLib.tube_into(st, [Vector3(-0.42, 1.66, 0.02), Vector3(-0.5, 1.6, 0.16)], [0.02, 0.02], 8, steel, steel, true)
	MeshLib.sphere_into(st, Vector3(-0.5, 1.6, 0.2), Vector3(0.06, 0.06, 0.03), white)
	return MeshLib.finish(st)


func _process(delta: float) -> void:
	_t += delta
	# A slow double blink, brighter while someone is breathing here.
	var b := fmod(_t, 2.4)
	# Soft pulses (rounded, not hard flashes): the lamp itself blinks bright,
	# the light it throws round the station only swells gently.
	var on := maxf(sin(clampf(b / 0.22, 0.0, 1.0) * PI), sin(clampf((b - 0.32) / 0.22, 0.0, 1.0) * PI))
	_strobe.light_energy = on * (1.2 if users > 0 else 0.7)
	(_lamp.material_override as StandardMaterial3D).emission_energy_multiplier = 0.6 + on * 4.0
	if users > 0:
		_hiss_t -= delta
		if _hiss_t <= 0.0:
			_hiss_t = 1.6
			Sfx.play_at("hiss", global_position + Vector3(0.34, 0.95, 0.38), -10.0, 0.8, 3.0, 25.0)
	users = 0
