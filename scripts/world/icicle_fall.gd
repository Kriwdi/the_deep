class_name IcicleFall
extends Node3D
## A great icicle hanging from the ice shelf (Frozen Trench). When a diver
## passes underneath, it cracks (a snap and a shiver, a moment to get out of
## the way) and drops to the floor, hurting whoever it hits. It shatters
## there and a new one grows back after a while. Every peer runs it from
## the positions of every diver, so they all see it fall at about the same
## time; each peer only hurts its own diver.

const TRIGGER := 3.5    # horizontal reach of the trigger
const CRACK := 1.0      # seconds of warning
const GRAVITY := 11.0
const HIT_R := 1.6
const DAMAGE := 30.0
const REGROW := 50.0

var length := 3.0
var floor_y := 0.0      # y of the floor below (global)
var seed_value := 0
var rock := false       # a loose basalt spike instead (Caldera Heart)

var _ice: MeshInstance3D
var _state := 0         # 0 hanging, 1 cracking, 2 falling, 3 gone
var _t := 0.0
var _v := 0.0
var _hit: Array = []
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _chain := 0         # how many falls set this one off (a shatter shakes
                        # its neighbours loose, but only twice down the line)

const CHAIN_R := 6.0


func _ready() -> void:
	Logbook.tag(self, "rockfall" if rock else "icicle")
	var c0 := Color(0.16, 0.13, 0.12) if rock else Color(0.9, 0.96, 1.0)
	var c1 := Color(0.55, 0.25, 0.1) if rock else Color(0.7, 0.85, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := MeshLib.begin()
	var pts: Array = []
	var radii: Array = []
	for i in 8:
		var t := i / 7.0
		pts.append(Vector3(sin(t * 3.0 + seed_value) * 0.08, -length * t, cos(t * 2.0) * 0.08))
		# Drip rings: the icicle thickens a little where each layer froze.
		radii.append(lerpf(length * 0.22, 0.015, pow(t, 0.8)) * (1.0 + 0.12 * sin(t * 19.0 + seed_value)))
	MeshLib.tube_into(st, pts, radii, 12, c0, c1)
	# A cluster of thinner icicles round it, and a frosted cap where it hangs.
	for k in 9:
		var a := rng.randf() * TAU
		var l2 := length * rng.randf_range(0.15, 0.55)
		var d := length * rng.randf_range(0.1, 0.24)
		var b := Vector3(cos(a) * d, -0.05, sin(a) * d)
		var lean := Vector3(cos(a), 0, sin(a)) * l2 * 0.06
		MeshLib.tube_into(st, [b, b + Vector3(0, -l2 * 0.5, 0) + lean * 0.5, b + Vector3(0, -l2, 0) + lean],
				[length * rng.randf_range(0.04, 0.08), length * 0.025, 0.006], 7, c0.lerp(c1, 0.3), c1)
	MeshLib.sphere_into(st, Vector3(0, 0.02, 0), Vector3(length * 0.32, length * 0.08, length * 0.32), c0.lightened(0.2), 12, 4)
	_ice = MeshInstance3D.new()
	_ice.mesh = MeshLib.finish(st, true)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.06
	m.rim_enabled = true
	m.rim = 0.7
	m.emission_enabled = true
	m.emission = Color(1.0, 0.35, 0.1) if rock else Color(0.3, 0.5, 0.75)
	m.emission_energy_multiplier = 0.25 if rock else 0.12
	if not rock:
		m.clearcoat_enabled = true
		m.clearcoat = 0.8
	if rock:
		m.roughness = 0.8
	_ice.material_override = m
	_ice.visibility_range_end = 140.0
	_ice.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ice)
	add_to_group("icicle_fall")
	# A ring of frost (or embers) on the floor below, lit while it cracks and
	# falls: where it will land.
	var tm := TorusMesh.new()
	tm.inner_radius = HIT_R - 0.2
	tm.outer_radius = HIT_R
	tm.rings = 20
	tm.ring_segments = 4
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_ring_mat.albedo_color = Color(1.0, 0.4, 0.1, 0.7) if rock else Color(0.6, 0.85, 1.0, 0.7)
	_ring = MeshInstance3D.new()
	_ring.mesh = tm
	_ring.material_override = _ring_mat
	_ring.top_level = true
	_ring.visible = false
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)


## Start the crack (a diver below, or a neighbour shattering).
func crack(delay: float = 0.0, chain: int = 0) -> void:
	if _state != 0:
		return
	_state = 1
	_t = CRACK + delay
	_chain = chain
	_ring.global_position = Vector3(global_position.x, floor_y + 0.12, global_position.z)
	_ring.visible = true
	Sfx.play_at("snap", global_position, 2.0, 0.6, 12.0, 90.0)


func is_hanging() -> bool:
	return _state == 0


func _process(delta: float) -> void:
	match _state:
		0:
			for d in get_tree().get_nodes_in_group("divers"):
				var dv := d as Diver
				if dv.dead:
					continue
				var rel := dv.global_position - global_position
				if rel.y < 0.0 and rel.y > maxf(floor_y - global_position.y - 2.0, -26.0) and Vector2(rel.x, rel.z).length() < TRIGGER:
					crack()
					break
		1:
			_t -= delta
			_ring_mat.albedo_color.a = 0.4 + 0.4 * absf(sin(_t * 10.0))
			_ice.position = Vector3(sin(_t * 70.0) * 0.04, 0, cos(_t * 63.0) * 0.04)
			if _t <= 0.0:
				_state = 2
				_v = 0.0
				_hit.clear()
				Sfx.play_at("creak", global_position, 0.0, 1.6, 10.0, 80.0)
		2:
			_v += GRAVITY * delta
			_ice.position.y -= _v * delta
			var tip := global_position + _ice.position - Vector3(0, length, 0)
			for d in BuildKit.divers_near(get_tree(), tip + Vector3(0, length * 0.4, 0), HIT_R + length * 0.4):
				if d in _hit:
					continue
				_hit.append(d)
				d.take_damage(DAMAGE, Vector3(d.global_position.x - tip.x, -1.0, d.global_position.z - tip.z).normalized() * 6.0, "msg_rockfall" if rock else "msg_icicle")
			if tip.y <= floor_y:
				_state = 3
				_t = REGROW
				_ice.visible = false
				_ring.visible = false
				Sfx.play_at("rocks", tip, 0.0, 1.8, 10.0, 90.0)
				if _chain < 2:
					for n in get_tree().get_nodes_in_group("icicle_fall"):
						var o := n as IcicleFall
						if o != self and o.is_hanging() and o.global_position.distance_to(global_position) < CHAIN_R:
							o.crack(0.4 + 0.3 * o.global_position.distance_to(global_position) / CHAIN_R, _chain + 1)
		3:
			_t -= delta
			if _t <= 0.0:
				_state = 0
				_ice.position = Vector3.ZERO
				_ice.scale = Vector3.ONE
				_ice.visible = true
