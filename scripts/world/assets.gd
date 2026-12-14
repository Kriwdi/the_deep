class_name Assets
## Access to the CC0 assets in assets/ph (downloaded by tools/fetch_assets.py,
## credited in assets/ph/CREDITS.json and docs/ASSET_LICENSES.md).

const ROOT := "res://assets/ph"

static var _scenes: Dictionary = {}
static var _meshes: Dictionary = {}
static var _mats: Dictionary = {}


static func scene(name: String) -> PackedScene:
	if not _scenes.has(name):
		_scenes[name] = load("%s/models/%s/%s.gltf" % [ROOT, name, name])
	return _scenes[name]


## A fresh instance of a model. Optional tint darkens/colours every material
## (used to make things look old and sunken).
static func model(name: String, tint: Color = Color.WHITE) -> Node3D:
	var n := scene(name).instantiate() as Node3D
	if tint != Color.WHITE:
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			_tint(mi as MeshInstance3D, tint)
	return n


static func _tint(mi: MeshInstance3D, tint: Color) -> void:
	for i in mi.mesh.get_surface_count():
		var key := "%s|%d|%s" % [mi.mesh.resource_path + str(mi.mesh.get_instance_id()), i, tint.to_html()]
		if not _mats.has(key):
			var src := mi.mesh.surface_get_material(i)
			if src is BaseMaterial3D:
				var m := (src as BaseMaterial3D).duplicate() as BaseMaterial3D
				m.albedo_color = m.albedo_color * tint
				_mats[key] = m
			else:
				_mats[key] = src
		mi.set_surface_override_material(i, _mats[key])


## The individual meshes of a model (e.g. the rocks of a rock set), each with
## its local transform baked out. Returns [{mesh, aabb}].
static func meshes(name: String) -> Array:
	if not _meshes.has(name):
		var out := []
		var root := scene(name).instantiate() as Node3D
		for n in root.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			out.append({"mesh": mi.mesh, "aabb": mi.mesh.get_aabb()})
		root.free()
		_meshes[name] = out
	return _meshes[name]


static func tex(name: String, kind: String) -> Texture2D:
	return load("%s/textures/%s/%s_%s.jpg" % [ROOT, name, name, kind])


## Tiling PBR material from one of the downloaded texture sets.
static func surface(name: String, tile: float = 1.0, tint: Color = Color.WHITE, triplanar: bool = true) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s" % [name, tile, tint.to_html(), triplanar]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex(name, "diffuse")
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = tex(name, "nor_gl")
	m.ao_enabled = true
	m.ao_texture = tex(name, "arm")
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness_texture = tex(name, "arm")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.metallic_texture = tex(name, "arm")
	m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	m.metallic = 1.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if triplanar:
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE / tile
	else:
		m.uv1_scale = Vector3.ONE * tile
	_mats[key] = m
	return m
