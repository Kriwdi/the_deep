class_name LootCrate
extends Node3D
## A sunken crate holding a few items: a weathered wooden crate or a rusty
## steel footlocker. Divers open it with E; the host pops the contents out
## above it as normal pickups (so everyone takes only what fits their bag).
## Contents are rolled from the zone seed. A thin stream of trapped air
## leaks from closed crates so they are easy to spot.

const WOOD := "wood"
const RUST := "rust"

var style := WOOD
var contents: Array = []  # item kinds
var opened := false
var _lid: Node3D
var _air: GPUParticles3D
var _open_t := -1.0


func _ready() -> void:
	add_to_group("interactable")
	var size := Vector3(0.95, 0.58, 0.62) if style == WOOD else Vector3(1.05, 0.5, 0.56)
	var body := MeshInstance3D.new()
	body.mesh = MeshLib.cached("crate_body_" + style, func() -> ArrayMesh: return LootCrate.build_body(style, size))
	body.material_override = _material()
	add_child(body)
	_lid = Node3D.new()
	_lid.position = Vector3(0, size.y, -size.z * 0.5)  # hinge on the back edge
	add_child(_lid)
	var lid := MeshInstance3D.new()
	lid.mesh = MeshLib.cached("crate_lid_" + style, func() -> ArrayMesh: return LootCrate.build_lid(style, size))
	lid.material_override = body.material_override
	_lid.add_child(lid)
	# A plain box collider: low and flat-topped, nothing to snag on.
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size + Vector3(0, 0.06, 0)
	cs.shape = bs
	cs.position = Vector3(0, size.y * 0.5, 0)
	sb.add_child(cs)
	add_child(sb)
	_air = _make_air(size)
	add_child(_air)
	if opened:
		_set_open_pose()


func _material() -> Material:
	if style == WOOD:
		return SeaLife.textured_mat("rusty_metal_02", "wood_floor_deck", 0.6, 0.8, 0.9)
	return SeaLife.textured_mat("rusty_metal_02", "", 0.7, 0.55, 1.0)


func _make_air(size: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 10
	p.lifetime = 4.0
	p.randomness = 0.5
	p.position = Vector3(size.x * 0.3, size.y + 0.05, size.z * 0.3)
	p.visibility_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 14, 4))
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 8.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 0.8
	pm.gravity = Vector3(0, 0.8, 0)
	pm.scale_min = 0.4
	pm.scale_max = 1.0
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.4
	pm.turbulence_influence_min = 0.03
	pm.turbulence_influence_max = 0.08
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.05)
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/bubble.gdshader")
	sm.set_shader_parameter("surface_y", 0.0)
	q.material = sm
	p.draw_pass_1 = q
	return p


func get_prompt() -> String:
	if opened:
		return ""
	return Loc.t("prompt_crate_" + style)


func interact(diver: Node) -> void:
	if opened:
		return
	var dive := get_tree().get_first_node_in_group("dive")
	if dive:
		dive.request_open_crate(name)


## Where the item with this index pops out: in a small arc above the crate.
func drop_point(i: int, n: int) -> Vector3:
	var u := (float(i) - (n - 1) * 0.5) * 0.45
	return global_transform * Vector3(u, 1.0 + 0.1 * (i % 2), 0.35)


## Called on every peer when the host opens the crate.
func open(animate: bool) -> void:
	if opened and _open_t >= 0.0:
		return
	opened = true
	remove_from_group("interactable")
	_air.emitting = false
	if animate:
		_open_t = 0.0
		Sfx.play("click", 0.6)
		Sfx.play("splash", 0.7, -8.0)
		_puff()
	else:
		_set_open_pose()


func _set_open_pose() -> void:
	_open_t = 1.0
	if _lid:
		_lid.rotation.x = -1.95
	if _air:
		_air.emitting = false
	remove_from_group("interactable")


## A burst of silt and air when the lid comes up.
func _puff() -> void:
	var p := GPUParticles3D.new()
	p.amount = 26
	p.lifetime = 2.2
	p.one_shot = true
	p.explosiveness = 0.9
	p.position = Vector3(0, 0.55, 0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.4, 0.05, 0.25)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 50.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.6
	pm.gravity = Vector3(0, 1.2, 0)
	pm.damping_min = 1.0
	pm.damping_max = 2.0
	pm.scale_min = 0.5
	pm.scale_max = 1.5
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.06, 0.06)
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/bubble.gdshader")
	sm.set_shader_parameter("surface_y", 0.0)
	q.material = sm
	p.draw_pass_1 = q
	add_child(p)
	p.emitting = true
	get_tree().create_timer(3.0).timeout.connect(p.queue_free)


func _process(delta: float) -> void:
	if _open_t < 0.0 or _open_t >= 1.0:
		return
	_open_t = minf(1.0, _open_t + delta / 0.7)
	# Swings up past vertical and settles back against its hinge.
	var t := _open_t
	var ease_t := 1.0 - pow(1.0 - t, 3.0)
	_lid.rotation.x = -1.95 * ease_t - sin(t * PI) * 0.15


# ---------------------------------------------------------------- meshes

static func _plank_col(i: int, base: Color) -> Color:
	var v := fposmod(sin(float(i) * 78.233) * 43758.5453, 1.0)
	return base.darkened(0.05 + v * 0.22)


## The open-topped body: wooden planks with corner posts and iron straps, or
## a ribbed steel footlocker with handles and a latch plate.
static func build_body(style: String, s: Vector3) -> ArrayMesh:
	var st := MeshLib.begin()
	var hx := s.x * 0.5
	var hz := s.z * 0.5
	var t := 0.035
	if style == WOOD:
		var wood := Color(0.62, 0.42, 0.26)
		var iron := Color(0.33, 0.3, 0.28)
		var rows := 4
		var ph := s.y / rows
		var i := 0
		for r in rows:
			var y := ph * (r + 0.5)
			# Long sides (front/back) and short sides, a small gap between planks.
			for sz in [-1.0, 1.0]:
				MeshLib.box_into(st, Vector3(0, y, sz * (hz - t * 0.5)), Vector3(hx - 0.02, ph * 0.45, t * 0.5), _plank_col(i, wood))
				i += 1
			for sx in [-1.0, 1.0]:
				MeshLib.box_into(st, Vector3(sx * (hx - t * 0.5), y, 0), Vector3(t * 0.5, ph * 0.45, hz - 0.02), _plank_col(i, wood))
				i += 1
		MeshLib.box_into(st, Vector3(0, 0.02, 0), Vector3(hx - 0.01, 0.02, hz - 0.01), wood.darkened(0.35))
		# Corner posts.
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				MeshLib.box_into(st, Vector3(sx * (hx - 0.03), s.y * 0.5, sz * (hz - 0.03)), Vector3(0.045, s.y * 0.5, 0.045), _plank_col(i, wood).darkened(0.1))
				i += 1
		# Iron straps around the body, rust-dark.
		for sx in [-0.62, 0.62]:
			for sz in [-1.0, 1.0]:
				MeshLib.box_into(st, Vector3(sx * hx, s.y * 0.5, sz * (hz + 0.004)), Vector3(0.03, s.y * 0.5 + 0.005, 0.006), iron)
			MeshLib.box_into(st, Vector3(sx * hx, 0.004, 0), Vector3(0.03, 0.006, hz), iron)
		# Rope handles on the short sides.
		for sx in [-1.0, 1.0]:
			var pts: Array = []
			for k in 7:
				var a := PI * float(k) / 6.0
				pts.append(Vector3(sx * (hx + 0.02 + sin(a) * 0.05), s.y * 0.62 - sin(a) * 0.06, cos(a) * 0.12))
			MeshLib.tube_into(st, pts, [0.014, 0.014, 0.014, 0.014, 0.014, 0.014, 0.014], 5, Color(0.55, 0.5, 0.38), Color(0.55, 0.5, 0.38), false)
	else:
		var steel := Color(0.42, 0.4, 0.37)
		var dark := Color(0.22, 0.21, 0.2)
		for sz in [-1.0, 1.0]:
			MeshLib.box_into(st, Vector3(0, s.y * 0.5, sz * (hz - t * 0.5)), Vector3(hx, s.y * 0.5, t * 0.5), steel)
		for sx in [-1.0, 1.0]:
			MeshLib.box_into(st, Vector3(sx * (hx - t * 0.5), s.y * 0.5, 0), Vector3(t * 0.5, s.y * 0.5, hz), steel.darkened(0.08))
		MeshLib.box_into(st, Vector3(0, 0.02, 0), Vector3(hx, 0.02, hz), dark)
		# Pressed ribs on the long sides, a rim band and feet.
		for k in 5:
			var x := lerpf(-hx + 0.14, hx - 0.14, float(k) / 4.0)
			for sz in [-1.0, 1.0]:
				MeshLib.box_into(st, Vector3(x, s.y * 0.48, sz * (hz + 0.008)), Vector3(0.025, s.y * 0.34, 0.012), steel.lightened(0.06))
		for sz in [-1.0, 1.0]:
			MeshLib.box_into(st, Vector3(0, s.y - 0.03, sz * (hz + 0.01)), Vector3(hx + 0.01, 0.03, 0.014), dark)
			MeshLib.box_into(st, Vector3(0, 0.035, sz * (hz + 0.01)), Vector3(hx + 0.01, 0.03, 0.014), dark)
		for sx in [-1.0, 1.0]:
			MeshLib.box_into(st, Vector3(sx * (hx + 0.01), s.y - 0.03, 0), Vector3(0.014, 0.03, hz + 0.01), dark)
			# Side handles (fold-down bars).
			MeshLib.box_into(st, Vector3(sx * (hx + 0.035), s.y * 0.66, 0), Vector3(0.012, 0.012, 0.11), dark)
			for hzs in [-0.1, 0.1]:
				MeshLib.box_into(st, Vector3(sx * (hx + 0.02), s.y * 0.66, hzs), Vector3(0.02, 0.012, 0.012), dark)
		# Latch plate on the front.
		MeshLib.box_into(st, Vector3(0, s.y - 0.09, hz + 0.02), Vector3(0.07, 0.06, 0.01), Color(0.5, 0.42, 0.3))
	return MeshLib.finish(st, false)


## Lid built around its hinge (origin on the back top edge, opening upwards).
static func build_lid(style: String, s: Vector3) -> ArrayMesh:
	var st := MeshLib.begin()
	var hx := s.x * 0.5
	var z0 := s.z * 0.5  # lid centre from the hinge
	if style == WOOD:
		var wood := Color(0.6, 0.4, 0.25)
		var n := 5
		for k in n:
			var z := (float(k) + 0.5) / n * s.z
			MeshLib.box_into(st, Vector3(0, 0.025, z), Vector3(hx + 0.01, 0.025, s.z / n * 0.46), _plank_col(40 + k, wood))
		for sx in [-0.62, 0.62]:
			MeshLib.box_into(st, Vector3(sx * hx, 0.054, z0), Vector3(0.03, 0.006, z0 + 0.01), Color(0.33, 0.3, 0.28))
		MeshLib.box_into(st, Vector3(0, 0.054, z0), Vector3(hx - 0.05, 0.006, 0.03), Color(0.33, 0.3, 0.28))
		# Hasp on the front edge.
		MeshLib.box_into(st, Vector3(0, -0.04, s.z + 0.01), Vector3(0.04, 0.06, 0.008), Color(0.35, 0.3, 0.26))
	else:
		var steel := Color(0.4, 0.38, 0.35)
		MeshLib.box_into(st, Vector3(0, 0.03, z0), Vector3(hx + 0.015, 0.03, z0 + 0.015), steel)
		MeshLib.box_into(st, Vector3(0, 0.065, z0), Vector3(hx - 0.06, 0.008, z0 - 0.06), steel.lightened(0.05))
		for k in 3:
			var x := lerpf(-hx + 0.2, hx - 0.2, float(k) / 2.0)
			MeshLib.box_into(st, Vector3(x, 0.075, z0), Vector3(0.02, 0.008, z0 - 0.05), steel.darkened(0.15))
		MeshLib.box_into(st, Vector3(0, -0.02, s.z + 0.02), Vector3(0.05, 0.05, 0.01), Color(0.5, 0.42, 0.3))
		for sx in [-0.7, 0.7]:
			MeshLib.tube_into(st, [Vector3(sx * hx - 0.06, 0.0, -0.01), Vector3(sx * hx + 0.06, 0.0, -0.01)], [0.018, 0.018], 6, Color(0.25, 0.23, 0.21))
	return MeshLib.finish(st, false)
