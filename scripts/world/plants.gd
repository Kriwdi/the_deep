class_name Plants
extends RefCounted
## Plants give way to divers: every frame the divers' positions go to the
## shader globals push0..push5 (creature.gdshader, sway mode; the lantern
## coral too), and kelp, sea grass, fans and anemones bend away from them.
## The centres trail the divers a little and the push swells and settles,
## so fronds spring back after someone has passed instead of snapping.

const RADIUS := 1.45
const SLOTS := 6

static var _pos: Array[Vector3] = []
static var _r: Array[float] = []


static func update(tree: SceneTree, delta: float) -> void:
	if _pos.size() != SLOTS:
		_pos.resize(SLOTS)
		_r.resize(SLOTS)
		for i in SLOTS:
			_pos[i] = Vector3(0, -10000, 0)
			_r[i] = 0.0
	var divers := tree.get_nodes_in_group("divers")
	var k := 1.0 - exp(-7.0 * delta)
	for i in SLOTS:
		var want_r := 0.0
		if i < divers.size():
			var dv := divers[i] as Diver
			if not dv.dead and dv.visible:
				var at := dv.global_position + Vector3(0, 0.2, 0)
				if _r[i] <= 0.01 or _pos[i].distance_to(at) > 6.0:
					_pos[i] = at
				else:
					_pos[i] = _pos[i].lerp(at, k)
				want_r = RADIUS + minf(dv.velocity.length() * 0.12, 0.5)
		_r[i] = lerpf(_r[i], want_r, 1.0 - exp(-4.0 * delta))
		var p := _pos[i]
		RenderingServer.global_shader_parameter_set("push%d" % i, Vector4(p.x, p.y, p.z, _r[i] if _r[i] > 0.02 else 0.0))
