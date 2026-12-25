class_name BuildKit
## Small helpers to assemble greybox / low-poly geometry from code.

static var _mat_cache: Dictionary = {}
static var _world_shader: Shader = preload("res://shaders/world.gdshader")


## Opaque surfaces use the shared world shader (surface detail, bump,
## caustics); glowing or see-through ones use a StandardMaterial3D.
static func mat(color: Color, emission: float = 0.0, alpha: float = 1.0, detail: float = 0.6) -> Material:
	var key := "%s|%s|%s|%s" % [color.to_html(), emission, alpha, detail]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var out: Material
	if emission <= 0.0 and alpha >= 1.0:
		var sm := ShaderMaterial.new()
		sm.shader = _world_shader
		sm.set_shader_parameter("albedo", color)
		sm.set_shader_parameter("detail", detail)
		sm.set_shader_parameter("bump", detail)
		sm.set_shader_parameter("grime", 0.35 + detail * 0.5)
		sm.set_shader_parameter("grime_a", Assets.tex("concrete_wall_008", "diffuse"))
		sm.set_shader_parameter("grime_n", Assets.tex("concrete_wall_008", "nor_gl"))
		sm.set_shader_parameter("grime_r", Assets.tex("concrete_wall_008", "arm"))
		out = sm
	else:
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.6
		if emission > 0.0:
			m.emission_enabled = true
			m.emission = color
			m.emission_energy_multiplier = emission
		if alpha < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color.a = alpha
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		out = m
	_mat_cache[key] = out
	return out


## Low-detail variant for suits, gear and other smooth objects.
static func smooth(color: Color, emission: float = 0.0, alpha: float = 1.0) -> Material:
	return mat(color, emission, alpha, 0.12)


static func mesh(parent: Node, m: Mesh, pos: Vector3, material: Material,
		rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


## A solid box with collision. Returns the StaticBody3D.
static func box(parent: Node, pos: Vector3, size: Vector3, color: Color,
		rot: Vector3 = Vector3.ZERO, collide: bool = true) -> Node3D:
	var root: Node3D
	if collide:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		body.add_child(cs)
		root = body
	else:
		root = Node3D.new()
	root.position = pos
	root.rotation = rot
	parent.add_child(root)
	# Rounded edges: nothing in the world should read as a raw cube.
	var m := minf(size.x, minf(size.y, size.z))
	mesh(root, MeshLib.rounded_box(size, m * 0.22 if m < 0.6 else minf(0.14 + m * 0.03, 0.35)), Vector3.ZERO, mat(color))
	return root


static func low_poly_sphere(radius: float, segments: int = 7, rings: int = 4) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = segments
	s.rings = rings
	return s


static func cylinder(top: float, bottom: float, height: float, segments: int = 8) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	c.radial_segments = segments
	c.rings = 1
	return c


## Nodes in group "divers" (works for 1-6 players).
static func divers_near(tree: SceneTree, pos: Vector3, radius: float) -> Array:
	var out: Array = []
	for d in tree.get_nodes_in_group("divers"):
		if d.dead:
			continue
		if d.global_position.distance_to(pos) <= radius:
			out.append(d)
	return out
