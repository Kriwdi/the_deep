class_name Lighthouse
extends Node3D
## A small whitewashed lighthouse with red bands on a stone plinth: the
## landmark of the coast in Zone 1. The lantern turns slowly and lights up
## at dusk. Faces +Z toward the bay (door side).

const HEIGHT := 15.0
const R_BASE := 2.3
const R_TOP := 1.65

var _beam: Node3D
var _lamp: OmniLight3D
var _glass: StandardMaterial3D
var _beam_mat: ShaderMaterial


func _ready() -> void:
	var body := MeshInstance3D.new()
	body.mesh = MeshLib.cached("lighthouse_body", _build_body)
	body.material_override = SeaLife.textured_mat("concrete_wall_008", "", 0.9, 0.85, 0.55)
	body.visibility_range_end = 600.0
	add_child(body)
	var trim := MeshInstance3D.new()
	trim.mesh = MeshLib.cached("lighthouse_trim", _build_trim)
	trim.material_override = SeaLife.textured_mat("painted_metal_shutter", "", 1.0, 0.5, 0.45)
	trim.visibility_range_end = 400.0
	add_child(trim)
	# Lantern glass: warm, faintly glowing panes.
	var glass := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.05
	cyl.bottom_radius = 1.05
	cyl.height = 1.6
	cyl.radial_segments = 8
	cyl.cap_top = false
	cyl.cap_bottom = false
	glass.mesh = cyl
	_glass = StandardMaterial3D.new()
	_glass.albedo_color = Color(0.85, 0.9, 0.95, 0.35)
	_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass.roughness = 0.05
	_glass.metallic_specular = 1.0
	_glass.emission_enabled = true
	_glass.emission = Color(1.0, 0.82, 0.5)
	_glass.emission_energy_multiplier = 0.2
	_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.material_override = _glass
	glass.position = Vector3(0, HEIGHT + 1.25, 0)
	add_child(glass)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.85, 0.6)
	_lamp.omni_range = 24.0
	_lamp.light_energy = 0.0
	_lamp.shadow_enabled = false
	_lamp.position = Vector3(0, HEIGHT + 1.2, 0)
	add_child(_lamp)
	# The lens beam: two long faint cones that sweep around at night.
	_beam = Node3D.new()
	_beam.position = _lamp.position
	add_child(_beam)
	_beam_mat = ShaderMaterial.new()
	_beam_mat.shader = preload("res://shaders/beam.gdshader")
	var bm := _beam_mat
	for side in [1.0, -1.0]:
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.35
		cm.bottom_radius = 4.0
		cm.height = 60.0
		cm.radial_segments = 12
		cm.cap_top = false
		cm.cap_bottom = false
		cone.mesh = cm
		cone.material_override = bm
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cone.rotation.z = PI / 2 * side  # narrow end at the lamp
		cone.position = Vector3(30.0 * side, 0, 0)
		_beam.add_child(cone)
	# Round collision: the tower and its plinth.
	var sb := StaticBody3D.new()
	add_child(sb)
	for c in [[R_BASE + 0.1, HEIGHT, HEIGHT * 0.5], [3.3, 1.4, 0.5]]:
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = c[0]
		sh.height = c[1]
		cs.shape = sh
		cs.position.y = c[2]
		sb.add_child(cs)


func _process(delta: float) -> void:
	_beam.rotation.y += delta * 0.35
	var night := 1.0 - smoothstep(0.15, 0.6, Atmosphere.sky_light)
	_lamp.light_energy = night * 3.0
	_glass.emission_energy_multiplier = 0.2 + night * 5.0
	_beam_mat.set_shader_parameter("strength", night * 0.09)
	_beam.visible = night > 0.05


static func _radius(y: float) -> float:
	return lerpf(R_BASE, R_TOP, clampf(y / HEIGHT, 0.0, 1.0))


## Plinth, tapered tower with red bands, the gallery deck and the dome.
static func _build_body() -> ArrayMesh:
	var st := MeshLib.begin()
	var stone := Color(0.62, 0.6, 0.55)
	var white := Color(0.95, 0.94, 0.9)
	var red := Color(0.62, 0.1, 0.08)
	# Stone plinth with a chamfered top.
	MeshLib.tube_into(st, [Vector3(0, -1.0, 0), Vector3(0, 0.75, 0), Vector3(0, 1.0, 0)], [3.4, 3.3, 3.0], 20, stone.darkened(0.15), stone)
	# Tower in bands: white, red, white, red, white.
	var bands := [[1.0, 4.0, white], [4.0, 6.0, red], [6.0, 10.0, white], [10.0, 12.0, red], [12.0, HEIGHT, white]]
	for b in bands:
		var y0: float = b[0]
		var y1: float = b[1]
		MeshLib.tube_into(st, [Vector3(0, y0, 0), Vector3(0, y1, 0)], [_radius(y0), _radius(y1)], 24, b[2], b[2], false)
	# Corbelled gallery deck.
	MeshLib.tube_into(st, [Vector3(0, HEIGHT - 0.4, 0), Vector3(0, HEIGHT, 0), Vector3(0, HEIGHT + 0.3, 0)], [R_TOP + 0.05, R_TOP + 0.9, R_TOP + 0.95], 24, white.darkened(0.1), white)
	# Lantern base wall and dome with a ventilator ball.
	var dark := Color(0.12, 0.13, 0.12)
	MeshLib.tube_into(st, [Vector3(0, HEIGHT + 0.3, 0), Vector3(0, HEIGHT + 0.45, 0)], [1.15, 1.15], 16, dark)
	MeshLib.tube_into(st, [Vector3(0, HEIGHT + 2.05, 0), Vector3(0, HEIGHT + 2.2, 0), Vector3(0, HEIGHT + 2.75, 0), Vector3(0, HEIGHT + 3.05, 0)], [1.25, 1.2, 0.75, 0.12], 16, red.darkened(0.2), red)
	MeshLib.sphere_into(st, Vector3(0, HEIGHT + 3.2, 0), Vector3(0.18, 0.18, 0.18), dark, 8, 6)
	return MeshLib.finish(st, true)


## Door, windows, gallery railing, lantern mullions, lightning rod.
static func _build_trim() -> ArrayMesh:
	var st := MeshLib.begin()
	var dark := Color(0.1, 0.11, 0.1)
	var green := Color(0.12, 0.28, 0.2)
	# Door facing +Z with a little porch roof.
	var dz := _radius(1.0)
	MeshLib.box_into(st, Vector3(0, 2.15, dz - 0.05), Vector3(0.55, 1.1, 0.12), green)
	MeshLib.box_into(st, Vector3(0, 3.4, dz + 0.15), Vector3(0.8, 0.07, 0.35), dark)
	# Windows spiralling up with the stair.
	for i in 5:
		var y := 4.6 + i * 2.1
		var a := PI * 0.5 + i * 1.9
		var rr := _radius(y)
		var d := Vector3(sin(a), 0, cos(a))
		var b := Basis.looking_at(-d, Vector3.UP)
		MeshLib.box_into(st, Vector3(0, y, 0) + d * (rr - 0.04), Vector3(0.3, 0.45, 0.1), dark, b)
		MeshLib.box_into(st, Vector3(0, y - 0.5, 0) + d * (rr + 0.02), Vector3(0.38, 0.05, 0.08), Color(0.85, 0.84, 0.8), b)
	# Gallery railing: posts and two rails.
	var gr := R_TOP + 0.85
	var posts := 20
	for i in posts:
		var a := TAU * i / posts
		var p := Vector3(cos(a) * gr, HEIGHT + 0.3, sin(a) * gr)
		MeshLib.tube_into(st, [p, p + Vector3(0, 1.0, 0)], [0.035, 0.035], 5, dark)
	for hgt in [0.55, 1.0]:
		var ring := []
		var radii := []
		for i in posts + 1:
			var a := TAU * i / posts
			ring.append(Vector3(cos(a) * gr, HEIGHT + 0.3 + hgt, sin(a) * gr))
			radii.append(0.03)
		MeshLib.tube_into(st, ring, radii, 5, dark, dark, false)
	# Lantern mullions.
	for i in 8:
		var a := TAU * i / 8.0 + PI / 8.0
		var p := Vector3(cos(a) * 1.08, HEIGHT + 0.45, sin(a) * 1.08)
		MeshLib.tube_into(st, [p, p + Vector3(0, 1.62, 0)], [0.04, 0.04], 4, dark)
	MeshLib.tube_into(st, [Vector3(0, HEIGHT + 3.3, 0), Vector3(0, HEIGHT + 4.4, 0)], [0.025, 0.01], 4, dark)
	return MeshLib.finish(st, true)
