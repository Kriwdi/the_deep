class_name CrusherBlock
extends Node3D
## A temple trap: a block of stone hung in a shaft of the corridor ceiling.
## On the shared clock it trembles and sheds grit, then slams down to the
## floor, waits, and grinds back up. Under it when it lands: a crushing
## blow. It has no collider (it never pins anyone): while it is down it
## shoves divers out from under it. The node sits on the floor.

const DAMAGE := 40.0

var size := 3.0
var top := 8.0          # how high over the floor it rests
var period := 8.0
var offset := 0.0
var lever: TrapLever
var _block: Node3D
var _ring_mat: StandardMaterial3D
var _rumbled := -1
var _dust: GPUParticles3D
var _cool := 0.0
var _slammed := -1

const H := 2.4  # the block's height


func _ready() -> void:
	Logbook.tag(self, "crusher")
	_block = Node3D.new()
	add_child(_block)
	var st := MeshLib.begin()
	var stone := Color(0.45, 0.43, 0.39)
	var hs := size * 0.5
	MeshLib.rounded_box_into(st, Vector3(0, H * 0.5, 0), Vector3(hs, H * 0.5, hs), hs * 0.25, stone)
	MeshLib.box_into(st, Vector3(0, H * 0.55, 0), Vector3(hs + 0.06, 0.16, hs + 0.06), stone.darkened(0.2))
	# Iron teeth on the underside.
	for ix in 3:
		for iz in 3:
			var q := Vector3((ix - 1) * hs * 0.6, -0.12, (iz - 1) * hs * 0.6)
			MeshLib.box_into(st, q, Vector3(0.14, 0.14, 0.14), Color(0.3, 0.28, 0.26), Basis(Vector3.UP, 0.785))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	mi.material_override = LostCity.stone_mat()
	mi.visibility_range_end = 120.0
	_block.add_child(mi)
	# Chains from the block up into the shaft.
	var ch := MeshLib.begin()
	for sx: float in [-1.0, 1.0]:
		MeshLib.tube_into(ch, [Vector3(sx * hs * 0.6, H, 0), Vector3(sx * hs * 0.6, H + 30.0, 0)], [0.05, 0.05], 4, Color(0.25, 0.24, 0.22))
	var cm := MeshInstance3D.new()
	cm.mesh = MeshLib.finish(ch, false)
	cm.material_override = Wrecks.material()
	_block.add_child(cm)
	# A worn ring on the floor marks where it lands.
	var ring := MeshLib.begin()
	MeshLib.box_into(ring, Vector3(0, 0.04, 0), Vector3(hs + 0.3, 0.04, hs + 0.3), Color(0.35, 0.3, 0.25))
	var rm := MeshInstance3D.new()
	rm.mesh = MeshLib.finish(ring, false)
	rm.material_override = BuildKit.mat(Color(0.4, 0.33, 0.25))
	add_child(rm)
	# Glowing cracks at the edge of the ring: they light up while the block
	# trembles, so a diver looking ahead (not up) still sees the warning.
	var cr := MeshLib.begin()
	for s: float in [-1.0, 1.0]:
		MeshLib.box_into(cr, Vector3(s * (hs + 0.3), 0.09, 0), Vector3(0.05, 0.02, hs + 0.3), Color.WHITE)
		MeshLib.box_into(cr, Vector3(0, 0.09, s * (hs + 0.3)), Vector3(hs + 0.3, 0.02, 0.05), Color.WHITE)
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.albedo_color = Color(0.12, 0.08, 0.05)
	var crm := MeshInstance3D.new()
	crm.mesh = MeshLib.finish(cr, false)
	crm.material_override = _ring_mat
	add_child(crm)
	_dust = GPUParticles3D.new()
	_dust.amount = 40
	_dust.lifetime = 1.6
	_dust.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(hs, 0.1, hs)
	pm.direction = Vector3(0, -1, 0)
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 1.5
	pm.gravity = Vector3(0, -1.0, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.5
	_dust.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.06, 0.06)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.6, 0.55, 0.45)
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.material = dm
	_dust.draw_pass_1 = qm
	_dust.visibility_aabb = AABB(Vector3(-hs - 1, -top, -hs - 1), Vector3(size + 2, top + 2, size + 2))
	_block.add_child(_dust)


## Height of the block's underside over the floor at a time.
func bottom_at(t: float) -> float:
	var ph := fposmod(t + offset, period) / period
	if ph < 0.55:
		return top
	if ph < 0.72:
		return top + sin(ph * 300.0) * 0.04  # trembling
	if ph < 0.76:
		var k := (ph - 0.72) / 0.04
		return lerpf(top, 0.0, k * k)
	if ph < 0.86:
		return 0.0
	return lerpf(0.0, top, (ph - 0.86) / 0.14)


## Whether the block is coming down or lying on the floor (it slams in the
## landing window only; a diver who swam in after it landed is just shoved).
func landing(t: float) -> bool:
	var ph := fposmod(t + offset, period) / period
	return ph >= 0.73 and ph < 0.79


func _process(delta: float) -> void:
	var now := WorldBuilder.clock(get_tree())
	var t := lever.time(now) if lever else now
	var jam := lever != null and lever.jammed(now)
	var b := bottom_at(t)
	_block.position.y = b
	var ph := fposmod(t + offset, period) / period
	var warn := ph > 0.55 and ph < 0.76
	_dust.emitting = warn and not jam
	var pulse := 0.6 + 0.4 * sin(now * 14.0)
	_ring_mat.albedo_color = Color(1.0, 0.45, 0.15) * pulse if warn and not jam else Color(0.12, 0.08, 0.05)
	var cyc := int(floor((t + offset) / period))
	var d := WorldBuilder.local_diver(get_tree())
	var near := d != null and d.global_position.distance_to(global_position) < 40.0
	if ph > 0.55 and _rumbled != cyc and not jam:
		_rumbled = cyc
		if near:
			Sfx.play_at("rocks", global_position + Vector3(0, top + H, 0), -8.0, 1.4, 6.0, 30.0)
	if ph >= 0.76 and _slammed != cyc:
		_slammed = cyc
		if near:
			Sfx.play_at("rocks", global_position, 0.0, 0.7, 8.0, 60.0)
	_cool -= delta
	if d == null or d.dead:
		return
	var rel := global_transform.basis.inverse() * (d.global_position - global_position)
	var hs := size * 0.5 + 0.45
	if absf(rel.x) > hs or absf(rel.z) > hs or rel.y > b + 0.2 or rel.y < -1.0:
		return
	# Under the block while it is low: shove out to the nearest side.
	var out := Vector3(rel.x, 0, rel.z)
	if absf(rel.x) > absf(rel.z):
		out = Vector3(signf(rel.x), 0, 0)
	else:
		out = Vector3(0, 0, signf(rel.z) if rel.z != 0.0 else 1.0)
	out = global_transform.basis * out
	if b < 2.2:
		d.velocity += out * 28.0 * delta
		if _cool <= 0.0 and landing(t) and not jam:
			_cool = 1.5
			d.take_damage(DAMAGE, out * 6.0 + Vector3(0, -1, 0), "msg_crusher")
