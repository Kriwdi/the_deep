class_name LobbyConsole
extends Node3D
## The lobby's Dive Planner: a chart table on a rounded pedestal. Its slanted
## glass shows a live sonar chart (contours, grid, a sweeping beam and the
## dive site blinking), a brass rim frames it, a row of lit keys runs along
## the front lip, a red launch lever stands at its side and a gooseneck lamp
## leans over the chart. Using it opens the planner panel (difficulty and
## launch). The diver's side is +x.

const TILT := 0.42  # the desk top leans towards the diver

var _label: Label3D
var _keys: Array[MeshInstance3D] = []
var _screen_mat: ShaderMaterial
var _t := 0.0

const SCREEN_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled;
uniform float t = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 uv = UV;
	vec2 p = (uv - 0.5) * vec2(1.7, 1.0);
	float h = noise(uv * 4.0) * 0.6 + noise(uv * 9.0 + 3.0) * 0.3 + noise(uv * 19.0) * 0.1;
	float contour = smoothstep(0.06, 0.0, abs(fract(h * 9.0) - 0.5) - 0.42);
	vec3 col = mix(vec3(0.01, 0.06, 0.08), vec3(0.02, 0.16, 0.2), h);
	col += vec3(0.1, 0.55, 0.6) * contour * 0.45;
	vec2 g = abs(fract(uv * vec2(14.0, 8.0)) - 0.5);
	col += vec3(0.08, 0.3, 0.35) * smoothstep(0.47, 0.5, max(g.x, g.y)) * 0.6;
	// The sweep from the dive site.
	vec2 site = vec2(0.18, -0.08);
	vec2 d = p - site;
	float ang = atan(d.y, d.x);
	float sweep = fract((ang / 6.2832) - t * 0.25);
	col += vec3(0.2, 0.95, 0.85) * pow(1.0 - sweep, 10.0) * smoothstep(0.75, 0.0, length(d)) * 0.7;
	float ring = abs(fract(length(d) * 6.0 - t * 0.6) - 0.5);
	col += vec3(0.1, 0.6, 0.55) * smoothstep(0.03, 0.0, ring - 0.47) * smoothstep(0.7, 0.1, length(d)) * 0.5;
	float blink = 0.6 + 0.4 * sin(t * 5.0);
	col += vec3(1.0, 0.75, 0.25) * smoothstep(0.03, 0.0, length(d)) * 2.0 * blink;
	col += vec3(1.0, 0.75, 0.25) * smoothstep(0.004, 0.0, abs(length(d) - 0.05)) * blink;
	// Edge glow and a faint scan line.
	float edge = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
	col *= 0.75 + 0.25 * smoothstep(0.0, 0.08, edge);
	col += vec3(0.05, 0.2, 0.22) * smoothstep(0.004, 0.0, abs(fract(uv.y - t * 0.08) - 0.5) - 0.495);
	ALBEDO = col * 1.6;
}
"""


func _ready() -> void:
	add_to_group("interactable")
	# One convex block for the whole table: nothing on it to snag on.
	var body := StaticBody3D.new()
	add_child(body)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.95, 1.15, 1.45)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(0, 0.575, 0)
	body.add_child(cs)

	var tilt := Basis(Vector3.FORWARD, TILT)
	var top_c := Vector3(0.02, 1.0, 0)
	var mesh := MeshLib.cached("planner_console", func() -> Mesh:
		var st := MeshLib.begin()
		var steel := Color(0.32, 0.38, 0.42)
		var dark := Color(0.12, 0.14, 0.16)
		var brass := Color(0.78, 0.6, 0.28)
		# Foot, pedestal with a waist, and the desk top.
		MeshLib.rounded_box_into(st, Vector3(0, 0.06, 0), Vector3(0.48, 0.06, 0.7), 0.05, dark)
		MeshLib.rounded_box_into(st, Vector3(-0.04, 0.5, 0), Vector3(0.3, 0.42, 0.5), 0.12, steel)
		MeshLib.rounded_box_into(st, Vector3(-0.04, 0.5, 0), Vector3(0.32, 0.035, 0.52), 0.03, dark)
		MeshLib.rounded_box_into(st, top_c, Vector3(0.44, 0.06, 0.7), 0.05, steel, tilt)
		# Brass rim round the glass.
		for sz in [-0.56, 0.56]:
			MeshLib.rounded_box_into(st, top_c + tilt * Vector3(0, 0.07, sz), Vector3(0.36, 0.018, 0.022), 0.012, brass, tilt)
		for sx in [-0.34, 0.34]:
			MeshLib.rounded_box_into(st, top_c + tilt * Vector3(sx, 0.07, 0), Vector3(0.022, 0.018, 0.58), 0.012, brass, tilt)
		# The front lip under the keys, and vents down the pedestal's face.
		MeshLib.rounded_box_into(st, top_c + tilt * Vector3(0.46, -0.02, 0), Vector3(0.06, 0.05, 0.66), 0.03, dark, tilt)
		for i in 4:
			MeshLib.rounded_box_into(st, Vector3(0.27, 0.3 + i * 0.1, 0), Vector3(0.012, 0.018, 0.32), 0.008, dark)
		# The launch lever's housing on the right flank.
		MeshLib.rounded_box_into(st, Vector3(0.05, 0.78, 0.55), Vector3(0.1, 0.12, 0.05), 0.03, dark)
		# Gooseneck lamp: a post at the back corner bending over the chart.
		MeshLib.tube_into(st, [Vector3(-0.38, 1.12, -0.6), Vector3(-0.38, 1.5, -0.6), Vector3(-0.25, 1.68, -0.5), Vector3(-0.05, 1.68, -0.38)],
				[0.018, 0.016, 0.016, 0.016], 8, dark, dark, true)
		MeshLib.loft_into(st, [[0.0, 0.0, 0.02, 0.02], [0.05, 0.0, 0.05, 0.05], [0.1, 0.0, 0.065, 0.065]], 12,
				func(_t: float, _a: float, _p: Vector3) -> Color: return brass,
				Transform3D(Basis(Vector3.RIGHT, -PI * 0.5).rotated(Vector3.UP, 0.4), Vector3(-0.05, 1.69, -0.38)))
		return MeshLib.finish(st, false))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var paint := SeaLife.textured_mat("painted_metal_shutter", "", 1.5, 0.5, 0.5)
	mi.material_override = paint
	add_child(mi)

	# The chart glass.
	_screen_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SCREEN_SHADER
	_screen_mat.shader = sh
	var q := QuadMesh.new()
	q.size = Vector2(1.08, 0.64)
	var scr := MeshInstance3D.new()
	scr.mesh = q
	scr.material_override = _screen_mat
	scr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(scr)
	# Quad faces +z: lay it on the tilted top, long side along z.
	scr.basis = tilt * Basis(Vector3.RIGHT, -PI * 0.5) * Basis(Vector3.BACK, PI * 0.5)
	scr.position = top_c + tilt * Vector3(0, 0.066, 0)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.3, 0.9, 0.95)
	glow.light_energy = 0.5
	glow.omni_range = 1.6
	glow.position = top_c + tilt * Vector3(0, 0.3, 0)
	add_child(glow)

	# Lit keys along the front lip.
	var cols := [Color(1.0, 0.7, 0.2), Color(1.0, 0.7, 0.2), Color(0.3, 1.0, 0.5), Color(0.4, 0.85, 1.0), Color(1.0, 0.3, 0.25)]
	for i in cols.size():
		var km := StandardMaterial3D.new()
		km.albedo_color = (cols[i] as Color).darkened(0.4)
		km.emission_enabled = true
		km.emission = cols[i]
		km.emission_energy_multiplier = 1.2
		var key := BuildKit.mesh(self, BuildKit.cylinder(0.022, 0.026, 0.02, 12), top_c + tilt * Vector3(0.47, 0.035, -0.4 + i * 0.2), km)
		key.basis = tilt
		_keys.append(key)

	# The launch lever: a steel arm with a red ball, leaning back (ready).
	var lever := Node3D.new()
	lever.position = Vector3(0.05, 0.82, 0.6)
	lever.rotation.z = -0.35
	add_child(lever)
	BuildKit.mesh(lever, BuildKit.cylinder(0.016, 0.02, 0.42, 10), Vector3(0, 0.21, 0), BuildKit.smooth(Color(0.7, 0.72, 0.74)))
	var ball := SphereMesh.new()
	ball.radius = 0.045
	ball.height = 0.09
	BuildKit.mesh(lever, ball, Vector3(0, 0.44, 0), BuildKit.smooth(Color(0.85, 0.12, 0.1)))

	# The lamp's warm pool on the chart.
	var lamp := SpotLight3D.new()
	lamp.light_color = Color(1.0, 0.85, 0.6)
	lamp.light_energy = 1.4
	lamp.spot_range = 1.4
	lamp.spot_angle = 40.0
	lamp.position = Vector3(-0.05, 1.62, -0.36)
	lamp.rotation = Vector3(-PI * 0.5, 0, 0)
	add_child(lamp)
	var bulb := SphereMesh.new()
	bulb.radius = 0.03
	bulb.height = 0.06
	BuildKit.mesh(self, bulb, Vector3(-0.05, 1.63, -0.36), BuildKit.smooth(Color(1.0, 0.9, 0.7), 3.0))

	var lbl := Label3D.new()
	lbl.position = Vector3(0.6, 2.45, 0)
	lbl.rotation.y = PI * 0.5
	lbl.font_size = 48
	lbl.pixel_size = 0.0028
	lbl.outline_size = 10
	lbl.modulate = Color(1.0, 0.95, 0.8)
	add_child(lbl)
	_label = lbl
	_refresh()
	Loc.language_changed.connect(_refresh)


func _process(delta: float) -> void:
	_t += delta
	_screen_mat.set_shader_parameter("t", _t)
	# The keys pulse one after another, as if the chart were being worked.
	for i in _keys.size():
		var m := _keys[i].material_override as StandardMaterial3D
		m.emission_energy_multiplier = 0.6 + 1.4 * maxf(0.0, sin(_t * 1.7 - i * 0.9))


func _refresh() -> void:
	_label.text = Loc.t("planner_sign")


func get_prompt() -> String:
	return Loc.t("prompt_planner")


func interact(_diver: Node) -> void:
	var dive := get_tree().get_first_node_in_group("dive")
	if dive and dive.hud:
		dive.hud.open_planner()
