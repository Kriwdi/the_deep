class_name GlyphTrap
extends Node3D
## An ancient trap of the lost city (Zone 5): a round plate set in the
## floor, carved with a ring of glyphs. It sleeps, then its glyphs fill with
## light for two seconds and it bursts: a ring of force throws everyone
## above it up and away. The cycle runs on the shared clock, so every peer
## sees the same plates fire; neighbours are staggered into waves.

const RADIUS := 2.4
const REACH := 4.5   # how high above the plate the burst still hits
const PERIOD := 6.0
const CHARGE := 2.0
const DAMAGE := 16.0

var offset := 0.0   # seconds into the cycle at time 0
var _mat: StandardMaterial3D
var _light: OmniLight3D
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _last_cycle := -1


func _ready() -> void:
	var st := MeshLib.begin()
	var stone := Color(0.7, 0.72, 0.68)
	# A low round plate with a raised rim.
	MeshLib.tube_into(st, [Vector3(0, -0.25, 0), Vector3(0, 0.12, 0)], [RADIUS + 0.25, RADIUS + 0.2], 24, stone)
	var pm := MeshInstance3D.new()
	pm.mesh = MeshLib.finish(st, true)
	pm.material_override = LostCity.stone_mat()
	add_child(pm)
	# The glyphs: short glowing strokes in two rings and a central eye.
	var gs := MeshLib.begin()
	var glow := Color(0.5, 1.0, 0.9)
	for ring in 2:
		var rad := RADIUS * (0.55 + ring * 0.33)
		var n := 10 + ring * 6
		for k in n:
			var a := TAU * (k + 0.5 * ring) / n
			var d := Vector3(cos(a), 0, sin(a))
			var tdir := Vector3(-d.z, 0, d.x)
			var c := d * rad + Vector3(0, 0.135, 0)
			var shape := (k * 7 + ring * 3) % 3
			if shape == 0:
				MeshLib.box_into(gs, c, Vector3(0.05, 0.012, 0.18), glow, Basis(Vector3.UP, a))
			elif shape == 1:
				MeshLib.box_into(gs, c, Vector3(0.16, 0.012, 0.04), glow, Basis(Vector3.UP, a))
				MeshLib.box_into(gs, c + tdir * 0.1, Vector3(0.04, 0.012, 0.12), glow, Basis(Vector3.UP, a))
			else:
				MeshLib.box_into(gs, c, Vector3(0.1, 0.012, 0.1), glow, Basis(Vector3.UP, a + 0.785))
	MeshLib.tube_into(gs, [Vector3(0, 0.13, 0), Vector3(0, 0.15, 0)], [0.35, 0.35], 16, glow)
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.albedo_color = Color(0.15, 0.3, 0.28)
	var gm := MeshInstance3D.new()
	gm.mesh = MeshLib.finish(gs, false)
	gm.material_override = _mat
	add_child(gm)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.5, 1.0, 0.9)
	_light.light_energy = 0.0
	_light.omni_range = 6.0
	_light.position = Vector3(0, 0.8, 0)
	add_child(_light)
	# The burst: a flat ring of light that rushes outwards.
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.0
	tm.rings = 32
	tm.ring_segments = 6
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_ring_mat.albedo_color = Color(0.6, 1.0, 0.95, 0.0)
	_ring = BuildKit.mesh(self, tm, Vector3(0, 0.4, 0), _ring_mat)
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Seconds into the cycle on the shared clock.
func cycle_time() -> float:
	return fposmod(_clock() + offset, PERIOD)


func _clock() -> float:
	var dive := get_tree().get_first_node_in_group("dive")
	if dive and "elapsed" in dive:
		return float(dive.elapsed)
	return Time.get_ticks_msec() / 1000.0


func _process(_delta: float) -> void:
	var t := cycle_time()
	var fire_at := PERIOD - 0.01
	var charge := clampf((t - (fire_at - CHARGE)) / CHARGE, 0.0, 1.0)
	var after := t  # time since the last burst (the burst is at the cycle's end)
	var burst := clampf(1.0 - after / 0.6, 0.0, 1.0)
	var lit := maxf(charge * charge, burst)
	_mat.albedo_color = Color(0.15, 0.3, 0.28).lerp(Color(0.85, 1.0, 0.97), lit)
	_light.light_energy = lit * 3.0
	_ring.scale = Vector3.ONE * (RADIUS * (0.4 + (1.0 - burst) * 1.6))
	_ring_mat.albedo_color.a = burst * 0.8
	var cyc := int(floor((_clock() + offset) / PERIOD))
	if cyc != _last_cycle:
		if _last_cycle >= 0:
			_burst()
		_last_cycle = cyc


func _burst() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_to(global_position) < 30.0:
		Sfx.play("hiss", 0.7, -6.0)
	for d in get_tree().get_nodes_in_group("divers"):
		var dv := d as Diver
		if dv == null or not dv.is_local or dv.dead:
			continue
		var l := to_local(dv.global_position)
		if Vector2(l.x, l.z).length() < RADIUS + 0.4 and l.y > -0.5 and l.y < REACH:
			var out := Vector3(l.x, 0, l.z).normalized() if Vector2(l.x, l.z).length() > 0.1 else Vector3.FORWARD
			dv.take_damage(DAMAGE, (global_transform.basis * out * 4.0) + Vector3.UP * 7.0, "msg_glyph")
