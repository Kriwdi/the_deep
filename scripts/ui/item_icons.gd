class_name ItemIcons
extends Node
## Renders each item's 3D model once into a small transparent texture for
## the inventory bar, so the icons always match what lies in the level.

const SIZE := 128

var _cache := {}


func icon(kind: String) -> Texture2D:
	if _cache.has(kind):
		return _cache[kind]
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.62, 0.7)
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation = Vector3(-0.8, 0.6, 0)
	key.light_energy = 1.6
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation = Vector3(-0.3, PI + 0.4, 0)
	rim.light_energy = 0.9
	rim.light_color = Color(0.6, 0.85, 1.0)
	vp.add_child(rim)
	var item := Pickup.build_visual(kind)
	item.rotation = Vector3(0.35, -0.65, 0)
	vp.add_child(item)
	var box := _bounds(item)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(box.size.x, maxf(box.size.y, box.size.z)) * 1.2
	cam.position = box.get_center() + Vector3(0, 0, 4)
	vp.add_child(cam)
	cam.current = true
	_cache[kind] = vp.get_texture()
	return _cache[kind]


static func _bounds(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is VisualInstance3D and not n is Light3D:
			var b: AABB = (n as VisualInstance3D).global_transform * (n as VisualInstance3D).get_aabb()
			out = b if first else out.merge(b)
			first = false
	return out if not first else AABB(Vector3(-0.25, -0.25, -0.25), Vector3(0.5, 0.5, 0.5))
