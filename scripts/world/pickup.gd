class_name Pickup
extends Node3D
## A loot item lying in the level. Interact with E to collect.

const DEFS := {
	"oxygen": {"color": Color(0.3, 0.9, 1.0), "key": "item_oxygen", "weight": 3.0},
	"battery": {"color": Color(1.0, 0.85, 0.15), "key": "item_battery", "weight": 1.0},
	"warmth": {"color": Color(1.0, 0.42, 0.18), "key": "item_warmth", "weight": 0.6, "drift": "hover"},
	"medkit": {"color": Color(0.95, 0.95, 0.95), "key": "item_medkit", "weight": 1.2, "drift": "hover"},
	"cell": {"color": Color(0.3, 0.95, 1.0), "key": "item_cell", "weight": 2.5},
	"flare": {"color": Color(1.0, 0.3, 0.2), "key": "item_flare", "weight": 0.6, "drift": "hover"},
	"pearl": {"color": Color(0.92, 0.92, 1.0), "key": "item_pearl", "money": 15, "weight": 0.3},
	"coin": {"color": Color(1.0, 0.8, 0.35), "key": "item_coin", "money": 25, "weight": 0.5},
	"relic": {"color": Color(1.0, 0.78, 0.25), "key": "item_relic", "money": 60, "stack": 1, "weight": 2.0},
	"scooter": {"color": Color(1.0, 0.62, 0.12), "key": "item_scooter", "stack": 1, "weight": 6.0, "drift": "hover"},
	"chemlight": {"color": Color(0.55, 1.0, 0.3), "key": "item_chemlight", "weight": 0.2, "drift": "hover"},
	"stim": {"color": Color(1.0, 0.35, 0.55), "key": "item_stim", "weight": 0.2},
	"seeker": {"color": Color(0.35, 0.8, 1.0), "key": "item_seeker", "weight": 1.0},
	# A sack for valuables: one waits on the boat and one in every safe
	# room; it holds what is found (Diver.bag) and travels down with its diver.
	"lootbag": {"color": Color(0.75, 0.6, 0.38), "key": "item_lootbag", "stack": 1, "weight": 0.8},
}
const BAG_CAP := 12  # valuables a loot bag holds


## What goes in a loot bag.
static func valuable(k: String) -> bool:
	return DEFS.has(k) and DEFS[k].has("money")


static func weight_of(k: String) -> float:
	return float(DEFS[k].get("weight", 1.0)) if DEFS.has(k) else 1.0


var kind := "oxygen"
var payload: Array = []  # a loot bag's contents
var _settling := false   # sinking / hovering / drifting after a drop
var _vel := Vector3.ZERO
var _rest_t := 0.0
var _fall := 0.0
var _hover_y := 0.0
var _t := 0.0
var _visual: Node3D
var _rise := Vector3.ZERO  # visual offset while rising out of a crate
var _spin := 0.8           # turn speed (fast while bursting out of a crate)
var _revealing := false
var _glow: OmniLight3D
var _glow_base := 0.8


func _ready() -> void:
	add_to_group("interactable")
	_t = randf() * 10.0
	_visual = build_visual(kind)
	add_child(_visual)
	# A soft glow keeps loot readable in murky water.
	var glow := OmniLight3D.new()
	_glow = glow
	_glow_base = 0.8 if kind != "cell" else 2.4
	glow.light_color = DEFS[kind].color
	glow.light_energy = _glow_base
	glow.omni_range = 2.2 if kind != "cell" else 7.0
	glow.shadow_enabled = false
	add_child(glow)
	if kind == "cell":
		# A faint column of light above a power cell: visible from afar in
		# the murk, so the hunt is about reaching it, not combing the floor.
		var beam := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = 0.22
		cm.height = 9.0
		cm.radial_segments = 8
		cm.cap_top = false
		cm.cap_bottom = false
		beam.mesh = cm
		var bm := StandardMaterial3D.new()
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bm.albedo_color = Color(0.2, 0.7, 0.8, 0.35)
		bm.cull_mode = BaseMaterial3D.CULL_DISABLED
		bm.disable_fog = true
		beam.material_override = bm
		beam.position = Vector3(0, 4.6, 0)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(beam)


static func pbr(color: Color, rough: float, metal: float = 0.0, glow: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	elif rough > 0.08:
		_wear(m, metal)
	return m


## Real surface on the kit: a scanned micro-bump normal, roughness that
## varies with scuffs (scratched and spotted on metal, pitted on paint and
## rubber) and faint grime, projected on all sides in the item's own space
## so it moves with the item and never stretches.
static func _wear(m: StandardMaterial3D, metal: float) -> void:
	var src := "rusty_metal_02" if metal > 0.5 else "concrete_wall_008"
	m.uv1_triplanar = true
	m.uv1_triplanar_sharpness = 3.0
	m.uv1_scale = Vector3.ONE * (5.0 if metal > 0.5 else 3.5)
	m.normal_enabled = true
	m.normal_texture = Assets.tex(src, "nor_gl")
	m.normal_scale = 0.3 if metal > 0.5 else 0.45
	m.roughness_texture = Assets.tex(src, "arm")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.roughness = clampf(m.roughness * 1.25, 0.1, 1.0)
	m.ao_enabled = true
	m.ao_texture = Assets.tex(src, "arm")
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.ao_light_affect = 0.3
	m.detail_enabled = true
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.detail_albedo = Assets.tex("painted_plaster_wall", "diffuse")
	m.albedo_color = Color(m.albedo_color.r * 1.22, m.albedo_color.g * 1.22, m.albedo_color.b * 1.22, m.albedo_color.a)


static var _coin_mat: StandardMaterial3D
static var _sack_mat: StandardMaterial3D


## An old gold coin: a raised rim, a ring of beads and a wave crest with
## three stars struck in the middle, worn smooth in places. The relief is a
## normal map drawn once from a height field; the edge is reeded.
static func coin_material() -> StandardMaterial3D:
	if _coin_mat:
		return _coin_mat
	var n := 192
	var img := Image.create(n, n, false, Image.FORMAT_RF)
	var wear := FastNoiseLite.new()
	wear.seed = 7
	wear.frequency = 0.04
	for y in n:
		for x in n:
			var u := (x + 0.5) / n * 2.0 - 1.0
			var w := (y + 0.5) / n * 2.0 - 1.0
			var r := sqrt(u * u + w * w)
			var h := 0.0
			if r > 1.0:
				h = 0.5  # the edge band's corner of the texture (flat)
			else:
				h = smoothstep(0.84, 0.9, r)  # rim
				var ang := atan2(w, u)
				var bead := absf(r - 0.76) < 0.035 and cos(ang * 36.0) > 0.2
				if bead:
					h = maxf(h, 0.55)
				# Wave crest across the middle and three stars above it.
				var wave := w - 0.18 * sin(u * 5.5) + 0.05
				if absf(wave) < 0.07 and r < 0.66:
					h = maxf(h, 0.6)
				if absf(wave - 0.22) < 0.045 and r < 0.6:
					h = maxf(h, 0.45)
				for sx in [-0.28, 0.0, 0.28]:
					var du: float = u - sx
					var dw := w + 0.38
					var sr := sqrt(du * du + dw * dw)
					var sa := atan2(dw, du)
					if sr < 0.09 * (0.55 + 0.45 * cos(sa * 5.0)):
						h = maxf(h, 0.6)
				h -= (wear.get_noise_2d(x, y) * 0.5 + 0.5) * 0.12
			img.set_pixel(x, y, Color(h, 0, 0))
	img.convert(Image.FORMAT_RGBA8)
	img.bump_map_to_normal_map(6.0)
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.76, 0.33)
	m.metallic = 1.0
	m.roughness = 0.3
	m.normal_enabled = true
	m.normal_texture = ImageTexture.create_from_image(img)
	m.normal_scale = 1.2
	_coin_mat = m
	return m


## A coin disc with planar UVs on both faces (for the struck relief).
static func coin_mesh() -> Mesh:
	return MeshLib.cached("coin_struck", func() -> Mesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var r := 0.07
		var hh := 0.007
		var seg := 32
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var p0 := Vector2(cos(a0), sin(a0))
			var p1 := Vector2(cos(a1), sin(a1))
			for face in [1.0, -1.0]:
				var y: float = hh * face
				var pts := [Vector2.ZERO, p0, p1] if face < 0.0 else [Vector2.ZERO, p1, p0]
				for q: Vector2 in pts:
					st.set_normal(Vector3(0, face, 0))
					st.set_uv(Vector2(q.x * face * 0.5 + 0.5, q.y * 0.5 + 0.5))
					st.add_vertex(Vector3(q.x * r, y, q.y * r))
			# Reeded edge: the normals ripple round the rim.
			for q in [[p0, hh, a0], [p1, hh, a1], [p1, -hh, a1], [p0, hh, a0], [p1, -hh, a1], [p0, -hh, a0]]:
				var pq: Vector2 = q[0]
				var ripple := sin(float(q[2]) * 60.0) * 0.35
				var nn := Vector3(pq.x, 0, pq.y) + Vector3(-pq.y, 0, pq.x) * ripple
				st.set_normal(nn.normalized())
				st.set_uv(Vector2(0.995, 0.995))
				st.add_vertex(Vector3(pq.x * r, q[1], pq.y * r))
		st.generate_tangents()
		return st.commit())


## Coarse sacking for the loot bag: scanned hessian over the vertex colours.
static func sacking() -> StandardMaterial3D:
	if _sack_mat:
		return _sack_mat
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = Assets.tex("hessian_230", "diffuse")
	m.albedo_color = Color(1.5, 1.45, 1.4)
	m.normal_enabled = true
	m.normal_texture = Assets.tex("hessian_230", "nor_gl")
	m.normal_scale = 1.4
	m.roughness = 0.95
	m.uv1_triplanar = true
	m.uv1_triplanar_sharpness = 2.0
	m.uv1_scale = Vector3.ONE * 3.0
	_sack_mat = m
	return m


## The item's 3D look, centred on the origin and about 0.4-0.6 m across.
## Used for loot in the level and for the inventory icons.
static func build_visual(k: String) -> Node3D:
	var v := Node3D.new()
	var c: Color = DEFS[k].color
	# Scanned models (CC0) where one fits.
	var models := {"battery": ["signal_flashlight", 2.6, -0.2],
			"medkit": ["medical_box", 1.0, -0.05], "relic": ["treasure_chest", 0.5, -0.15]}
	if models.has(k):
		var m: Array = models[k]
		var node := Assets.model(m[0])
		node.scale = Vector3.ONE * float(m[1])
		node.position.y = m[2]
		v.add_child(node)
		return v
	match k:
		"oxygen":
			# A pony bottle: a white-shouldered yellow cylinder turned on a
			# lathe, a green oxygen band, a chrome valve with a hand wheel.
			var tank := MeshLib.cached("o2_bottle", func() -> Mesh:
				var st := MeshLib.begin()
				var ys := [-0.21, -0.205, -0.19, -0.17, -0.165, -0.16, 0.0, 0.03, 0.036, 0.084, 0.09, 0.1, 0.13, 0.155, 0.17, 0.18]
				var rs := [0.0, 0.05, 0.075, 0.084, 0.0852, 0.085, 0.085, 0.085, 0.0855, 0.0855, 0.085, 0.085, 0.078, 0.055, 0.03, 0.026]
				var pts := []
				for y in ys:
					pts.append(Vector3(0, y, 0))
				MeshLib.tube_into(st, pts, rs, 20, Color.WHITE, Color.WHITE, false)
				var arr := MeshLib.finish(st, true).surface_get_arrays(0)
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var cs := PackedColorArray()
				cs.resize(vs.size())
				for vi in vs.size():
					var y: float = vs[vi].y
					var col := Color(0.92, 0.6, 0.04)
					if y > 0.12:
						col = Color(0.95, 0.95, 0.93)   # white shoulder
					elif y > 0.033 and y < 0.087:
						col = Color(0.1, 0.5, 0.24)     # oxygen band
					elif y < -0.168:
						col = Color(0.2, 0.2, 0.22)     # rubber boot
					cs[vi] = col
				arr[Mesh.ARRAY_COLOR] = cs
				var out := ArrayMesh.new()
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				return out)
			var paint := pbr(Color.WHITE, 0.38, 0.05)
			paint.vertex_color_use_as_albedo = true
			paint.albedo_color = Color(0.85, 0.85, 0.85)
			BuildKit.mesh(v, tank, Vector3.ZERO, paint)
			var chrome := pbr(Color(0.82, 0.84, 0.86), 0.15, 1.0)
			BuildKit.mesh(v, BuildKit.cylinder(0.022, 0.022, 0.07, 12), Vector3(0, 0.21, 0), chrome)
			BuildKit.mesh(v, BuildKit.cylinder(0.014, 0.014, 0.06, 10), Vector3(0.035, 0.22, 0), chrome, Vector3(0, 0, PI * 0.5))
			var wheel := TorusMesh.new()
			wheel.inner_radius = 0.025
			wheel.outer_radius = 0.036
			wheel.rings = 16
			wheel.ring_segments = 6
			BuildKit.mesh(v, wheel, Vector3(0, 0.255, 0), pbr(Color(0.1, 0.1, 0.12), 0.5))
		"scooter":
			# Dive scooter: a stubby torpedo with a caged propeller at the
			# back and a handle on top; the diver hangs on behind it.
			var body := MeshLib.cached("scooter_body", func() -> Mesh:
				var st := MeshLib.begin()
				var y := Color(1.0, 0.6, 0.1)
				var dk := Color(0.12, 0.12, 0.13)
				MeshLib.loft_into(st, [[-0.36, 0.0, 0.03, 0.03], [-0.33, 0.0, 0.1, 0.1], [-0.25, 0.0, 0.14, 0.14],
						[0.1, 0.0, 0.145, 0.145], [0.22, 0.0, 0.12, 0.12], [0.3, 0.0, 0.07, 0.07]], 18,
						func(t: float, a: float, _p: Vector3) -> Color:
							if t < 0.12:
								return Color(0.85, 0.9, 0.95)  # the lamp glass at the nose
							if absf(t - 0.55) < 0.04 or t > 0.85:
								return dk
							return y.darkened(0.15) if sin(a) < -0.6 else y)
				# Four stabiliser fins round the tail, a chrome lamp bezel and
				# a grip on each side of the handle.
				for fi in 4:
					var fa := TAU * fi / 4.0 + PI * 0.25
					var fd := Vector3(cos(fa), sin(fa), 0)
					MeshLib.fin_into(st, [fd * 0.11 + Vector3(0, 0, 0.16), fd * 0.165 + Vector3(0, 0, 0.25), fd * 0.165 + Vector3(0, 0, 0.29),
							fd * 0.08 + Vector3(0, 0, 0.28)], y.darkened(0.3), y.darkened(0.3))
				MeshLib.tube_into(st, [Vector3(0, 0, -0.335), Vector3(0, 0, -0.315)], [0.108, 0.108], 18, Color(0.85, 0.86, 0.88), Color(0.85, 0.86, 0.88), true)
				for gx in [-1.0, 1.0]:
					MeshLib.tube_into(st, [Vector3(gx * 0.04, 0.22, 0.12), Vector3(gx * 0.11, 0.22, 0.12)], [0.024, 0.024], 8, Color(0.05, 0.05, 0.05), Color(0.05, 0.05, 0.05), true)
				# Warning chevrons on the flanks.
				for cx in [-1.0, 1.0]:
					MeshLib.fin_into(st, [Vector3(cx * 0.147, 0.02, -0.05), Vector3(cx * 0.147, 0.06, 0.0), Vector3(cx * 0.147, 0.02, 0.05)], dk, dk)
				# Prop guard ring and the handle bar.
				MeshLib.tube_into(st, [Vector3(0, 0.0, 0.3), Vector3(0, 0.0, 0.38)], [0.17, 0.17], 18, dk, dk, true)
				MeshLib.tube_into(st, [Vector3(-0.12, 0.13, 0.05), Vector3(-0.12, 0.22, 0.12), Vector3(0.12, 0.22, 0.12), Vector3(0.12, 0.13, 0.05)],
						[0.018, 0.018, 0.018, 0.018], 8, dk, dk, true)
				return MeshLib.finish(st))
			var paint := pbr(Color(1, 1, 1), 0.35, 0.2)
			paint.vertex_color_use_as_albedo = true
			BuildKit.mesh(v, body, Vector3.ZERO, paint)
			var prop := BoxMesh.new()
			prop.size = Vector3(0.26, 0.03, 0.01)
			var pp := BuildKit.mesh(v, prop, Vector3(0, 0, 0.34), pbr(Color(0.2, 0.2, 0.22), 0.4, 0.6))
			pp.name = "Prop"
			pp.rotation.z = 0.6
			var p2 := BuildKit.mesh(v, prop, Vector3(0, 0, 0.341), pbr(Color(0.2, 0.2, 0.22), 0.4, 0.6), Vector3(0, 0, -0.9))
			p2.name = "Prop2"
		"warmth":
			# Foil heat pouch with crimped seams and a printed band.
			var foil := pbr(Color(0.95, 0.45, 0.16), 0.3, 0.75)
			var pouch := MeshLib.cached("heat_pouch", func() -> Mesh:
				var bm := BoxMesh.new()
				bm.size = Vector3(0.34, 0.24, 0.06)
				bm.subdivide_width = 6
				bm.subdivide_height = 4
				var st := SurfaceTool.new()
				st.create_from(bm, 0)
				var arr := st.commit_to_arrays()
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				for i in vs.size():
					var q := vs[i]
					var puff := (1.0 - pow(absf(q.x) / 0.17, 4.0)) * (1.0 - pow(absf(q.y) / 0.12, 4.0))
					vs[i] = Vector3(q.x, q.y, q.z * (0.25 + puff * 0.9))
				arr[Mesh.ARRAY_VERTEX] = vs
				var out := ArrayMesh.new()
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				st = SurfaceTool.new()
				st.create_from(out, 0)
				st.generate_normals()
				return st.commit())
			BuildKit.mesh(v, pouch, Vector3.ZERO, foil)
			for sy in [-0.125, 0.125]:
				var seam := BoxMesh.new()
				seam.size = Vector3(0.35, 0.02, 0.012)
				BuildKit.mesh(v, seam, Vector3(0, sy, 0), foil)
			var band := BoxMesh.new()
			band.size = Vector3(0.12, 0.245, 0.07)
			BuildKit.mesh(v, band, Vector3(0.06, 0, 0), pbr(Color(0.95, 0.92, 0.85), 0.6))
		"pearl":
			var shell := Assets.model("lambis_shell", Color(1.0, 0.92, 0.95))
			shell.scale = Vector3.ONE * 2.6
			shell.position.y = -0.12
			v.add_child(shell)
			var pm := pbr(Color(0.96, 0.93, 0.95), 0.12, 0.25, 0.15)
			pm.clearcoat_enabled = true
			pm.rim_enabled = true
			pm.rim = 0.6
			var sp := SphereMesh.new()
			sp.radius = 0.07
			sp.height = 0.14
			BuildKit.mesh(v, sp, Vector3(0.0, 0.08, 0.0), pm)
		"cell":
			# Sealed power cell: steel caps, glass body with a glowing core.
			var steel := pbr(Color(0.62, 0.65, 0.68), 0.35, 0.9)
			var tilt := Vector3(0, 0, 0.35)
			var up := Vector3(0, 1, 0).rotated(Vector3.BACK, 0.35)
			for e in [-1.0, 1.0]:
				BuildKit.mesh(v, BuildKit.cylinder(0.075, 0.075, 0.07, 16), up * e * 0.17, steel, tilt)
				BuildKit.mesh(v, BuildKit.cylinder(0.03, 0.03, 0.04, 10), up * e * 0.225, steel, tilt)
			var glass := pbr(Color(0.6, 0.85, 0.95), 0.05, 0.0)
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glass.albedo_color.a = 0.35
			BuildKit.mesh(v, BuildKit.cylinder(0.065, 0.065, 0.28, 16), Vector3.ZERO, glass, tilt)
			BuildKit.mesh(v, BuildKit.cylinder(0.035, 0.035, 0.27, 10), Vector3.ZERO, pbr(c, 0.3, 0.0, 4.0), tilt)
			for ci in 3:
				var a := TAU * ci / 3.0
				var rod := BuildKit.cylinder(0.008, 0.008, 0.28, 4)
				BuildKit.mesh(v, rod, Vector3(cos(a), 0, sin(a)).rotated(Vector3.BACK, 0.35) * 0.07, steel, tilt)
		"flare":
			# Marine hand flare: a red tube turned on a lathe, a white striker
			# cap with grip rings at one end, a yellow label band and a dark
			# fuse end at the other.
			var flare := MeshLib.cached("flare_body", func() -> Mesh:
				var st := MeshLib.begin()
				var red := Color(0.8, 0.09, 0.07)
				var cap := Color(0.93, 0.92, 0.88)
				var fuse := Color(0.12, 0.1, 0.09)
				var ys := [-0.19, -0.185, -0.17, 0.1, 0.105, 0.12, 0.13, 0.14, 0.15, 0.16, 0.18, 0.19]
				var rs := [0.0, 0.03, 0.038, 0.038, 0.044, 0.045, 0.042, 0.045, 0.042, 0.045, 0.044, 0.0]
				var pts := []
				for y in ys:
					pts.append(Vector3(0, y, 0))
				MeshLib.tube_into(st, pts, rs, 16, fuse, cap, false)
				# Recolour by height: fuse, red tube with a label, white cap.
				var arr := MeshLib.finish(st, true).surface_get_arrays(0)
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var cs := PackedColorArray()
				cs.resize(vs.size())
				for vi in vs.size():
					var y: float = vs[vi].y
					var col := red
					if y < -0.175:
						col = fuse
					elif y > 0.101:
						col = cap
					elif absf(y + 0.02) < 0.045:
						col = Color(0.98, 0.82, 0.15) if absf(y + 0.02) < 0.04 else Color(0.1, 0.1, 0.1)
					cs[vi] = col
				arr[Mesh.ARRAY_COLOR] = cs
				var out := ArrayMesh.new()
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				return out)
			var fm := pbr(Color.WHITE, 0.45)
			fm.vertex_color_use_as_albedo = true
			BuildKit.mesh(v, flare, Vector3.ZERO, fm, Vector3(0, 0, 1.1))
		"chemlight":
			# A light stick: a translucent tube with a glowing green core, a
			# black end cap and a hanging ring.
			var tube := pbr(Color(0.6, 1.0, 0.4), 0.15, 0.0, 1.6)
			tube.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			tube.albedo_color.a = 0.6
			BuildKit.mesh(v, BuildKit.cylinder(0.022, 0.022, 0.24, 12), Vector3.ZERO, tube, Vector3(0, 0, 1.0))
			BuildKit.mesh(v, BuildKit.cylinder(0.012, 0.012, 0.22, 8), Vector3.ZERO, pbr(Color(0.6, 1.0, 0.35), 0.4, 0.0, 5.0), Vector3(0, 0, 1.0))
			var tip := Vector3(0.12, 0, 0).rotated(Vector3.BACK, 1.0 - PI * 0.5)
			BuildKit.mesh(v, BuildKit.cylinder(0.025, 0.025, 0.035, 12), -tip, pbr(Color(0.08, 0.08, 0.09), 0.5), Vector3(0, 0, 1.0))
			var ring := TorusMesh.new()
			ring.inner_radius = 0.012
			ring.outer_radius = 0.02
			ring.rings = 10
			ring.ring_segments = 6
			BuildKit.mesh(v, ring, -tip * 1.25, pbr(Color(0.1, 0.1, 0.1), 0.5), Vector3(PI * 0.5, 0, 1.0))
		"stim":
			# An auto-injector: a white barrel with a window of pink fluid, an
			# orange safety cap at one end and a grey needle end at the other.
			var pen := MeshLib.cached("stim_pen", func() -> Mesh:
				var st := MeshLib.begin()
				var white := Color(0.92, 0.92, 0.9)
				var pink := Color(1.0, 0.35, 0.55)
				var orange := Color(1.0, 0.5, 0.1)
				var grey := Color(0.45, 0.47, 0.5)
				MeshLib.tube_into(st, [Vector3(0, -0.13, 0), Vector3(0, -0.12, 0), Vector3(0, -0.09, 0)], [0.0, 0.026, 0.026], 14, grey, grey, false)
				MeshLib.tube_into(st, [Vector3(0, -0.09, 0), Vector3(0, 0.0, 0)], [0.028, 0.028], 14, white, white, false)
				MeshLib.tube_into(st, [Vector3(0, 0.0, 0), Vector3(0, 0.05, 0)], [0.029, 0.029], 14, pink, pink, false)
				MeshLib.tube_into(st, [Vector3(0, 0.05, 0), Vector3(0, 0.09, 0)], [0.028, 0.028], 14, white, white, false)
				MeshLib.tube_into(st, [Vector3(0, 0.09, 0), Vector3(0, 0.13, 0), Vector3(0, 0.14, 0)], [0.031, 0.031, 0.0], 14, orange, orange, false)
				return MeshLib.finish(st))
			var pm := pbr(Color.WHITE, 0.35)
			pm.vertex_color_use_as_albedo = true
			BuildKit.mesh(v, pen, Vector3.ZERO, pm, Vector3(0, 0, 1.15))
		"lootbag":
			# A canvas sack: a round belly, a cinched neck with a rope tie
			# and a frilled mouth; a coin glints at the opening.
			var sack := MeshLib.cached("lootbag", func() -> Mesh:
				var st := MeshLib.begin()
				var canvas := Color(0.62, 0.5, 0.33)
				var dark := Color(0.42, 0.33, 0.22)
				var pts := []
				var radii := []
				var prof := [[-0.15, 0.0], [-0.14, 0.09], [-0.1, 0.15], [-0.03, 0.17], [0.04, 0.155], [0.09, 0.11], [0.12, 0.055], [0.135, 0.045], [0.15, 0.06], [0.175, 0.075], [0.19, 0.07]]
				for pr in prof:
					pts.append(Vector3(0, pr[0], 0))
					radii.append(pr[1])
				MeshLib.tube_into(st, pts, radii, 18, dark, canvas, false)
				MeshLib.tube_into(st, [Vector3(0.0, 0.128, 0.0), Vector3(0.0, 0.142, 0.0)], [0.054, 0.054], 14, Color(0.3, 0.22, 0.14))
				MeshLib.tube_into(st, [Vector3(0.05, 0.135, 0.02), Vector3(0.09, 0.08, 0.05), Vector3(0.1, 0.02, 0.07)], [0.009, 0.009, 0.007], 6, Color(0.3, 0.22, 0.14))
				return MeshLib.finish(st))
			BuildKit.mesh(v, sack, Vector3.ZERO, sacking())
			BuildKit.mesh(v, BuildKit.cylinder(0.035, 0.035, 0.008, 16), Vector3(0.015, 0.18, 0.0), pbr(Color(1.0, 0.76, 0.33), 0.28, 1.0), Vector3(0.4, 0, 0.9))
		"seeker":
			# A hand sonar: a dark puck with a glowing ring on its face and a
			# grip with a trigger underneath.
			var shell := pbr(Color(0.16, 0.18, 0.2), 0.45, 0.3)
			BuildKit.mesh(v, BuildKit.cylinder(0.1, 0.11, 0.05, 28), Vector3.ZERO, shell, Vector3(PI * 0.5, 0, 0))
			var ring := TorusMesh.new()
			ring.inner_radius = 0.06
			ring.outer_radius = 0.075
			ring.rings = 28
			ring.ring_segments = 6
			BuildKit.mesh(v, ring, Vector3(0, 0, 0.026), pbr(Color(0.35, 0.8, 1.0), 0.3, 0.0, 4.0), Vector3(PI * 0.5, 0, 0))
			BuildKit.mesh(v, BuildKit.cylinder(0.035, 0.035, 0.012, 16), Vector3(0, 0, 0.028), pbr(Color(0.2, 0.5, 0.7), 0.1, 0.0, 1.5), Vector3(PI * 0.5, 0, 0))
			BuildKit.mesh(v, BuildKit.cylinder(0.025, 0.028, 0.12, 10), Vector3(0, -0.1, -0.01), shell, Vector3(0.25, 0, 0))
			BuildKit.mesh(v, BuildKit.cylinder(0.008, 0.008, 0.04, 6), Vector3(0, -0.07, 0.03), pbr(Color(0.9, 0.5, 0.1), 0.4), Vector3(0.9, 0, 0))
			# Rubber bumper round the rim, a small screen on the back with a
			# sweep line, and a lanyard loop.
			var bump := TorusMesh.new()
			bump.inner_radius = 0.1
			bump.outer_radius = 0.118
			bump.rings = 28
			bump.ring_segments = 8
			BuildKit.mesh(v, bump, Vector3.ZERO, pbr(Color(0.06, 0.06, 0.07), 0.8), Vector3(PI * 0.5, 0, 0))
			var scr := BoxMesh.new()
			scr.size = Vector3(0.1, 0.07, 0.006)
			BuildKit.mesh(v, scr, Vector3(0, 0.01, -0.027), pbr(Color(0.1, 0.35, 0.3), 0.1, 0.0, 1.2))
			var sweep := BoxMesh.new()
			sweep.size = Vector3(0.045, 0.004, 0.004)
			BuildKit.mesh(v, sweep, Vector3(0.015, 0.02, -0.031), pbr(Color(0.5, 1.0, 0.8), 0.2, 0.0, 4.0), Vector3(0, 0, 0.6))
			var loop := TorusMesh.new()
			loop.inner_radius = 0.012
			loop.outer_radius = 0.02
			loop.rings = 10
			loop.ring_segments = 6
			BuildKit.mesh(v, loop, Vector3(0, -0.17, -0.03), pbr(Color(0.1, 0.1, 0.1), 0.5), Vector3(0, PI * 0.5, 0))
		"coin":
			var gold := coin_material()
			var coin := coin_mesh()
			var spots := [[Vector3(0, -0.04, 0), Vector3(0, 0, 0)], [Vector3(0.05, -0.025, 0.03), Vector3(0.2, 0, 0.1)],
					[Vector3(-0.05, -0.02, -0.02), Vector3(-0.15, 0, 0.3)], [Vector3(0.0, 0.03, 0.0), Vector3(1.2, 0.3, 0)]]
			for sp2 in spots:
				BuildKit.mesh(v, coin, sp2[0], gold, sp2[1])
		_:
			BuildKit.mesh(v, BuildKit.low_poly_sphere(0.25, 5, 3), Vector3.ZERO, BuildKit.mat(c, 1.0))
	return v


## Let go in the water: a heavy item sinks (slowed by the water) until it
## rests on something, a light one hovers where it is, bobbing; currents
## carry both along. Every peer runs the same steps from the same start, so
## they agree on where it ends up (it can be taken wherever it is).
func settle() -> void:
	_settling = true
	_vel = Vector3.ZERO
	_rest_t = 0.0
	_fall = 0.0
	_hover_y = global_position.y


func _settle_step(delta: float) -> void:
	var dv := get_tree().get_first_node_in_group("dive")
	var zone: Zone = dv.zone if dv else null
	var p := global_position
	var wet := zone == null or p.y < 0.0 or zone.roof_height(p.x, p.z) != INF
	if zone and zone.pocket_at(p):
		wet = false
	var hover := str(DEFS[kind].get("drift", "sink")) == "hover"
	var flow := zone.current_at(p) if zone else Vector3.ZERO
	var acc := Vector3.ZERO
	if not wet:
		acc.y -= 9.8
	elif hover:
		acc.y += (_hover_y - p.y) * 2.0 - _vel.y * 1.5  # holds its depth
		_hover_y += flow.y * delta * 0.5
	else:
		acc.y -= 2.2  # heavy: sinks, the water keeps it slow
	acc += flow * 1.4
	_vel += acc * delta
	_vel *= exp(-(1.6 if wet else 0.1) * delta)
	if wet and not hover:
		_vel.y = maxf(_vel.y, -1.4)
	var step := _vel * delta
	if step.length_squared() < 1e-8:
		_rest_t += delta
	else:
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(p, p + step + step.normalized() * 0.12)
		var ex: Array[RID] = []
		for d in get_tree().get_nodes_in_group("divers"):
			ex.append((d as CollisionObject3D).get_rid())
		q.exclude = ex
		var hit := space.intersect_ray(q)
		if hit:
			var n: Vector3 = hit.normal
			global_position = (hit.position as Vector3) + n * 0.12
			# Slide along what it hit; on a floor it comes to rest.
			_vel -= n * _vel.dot(n)
			_vel *= 0.5
			if n.y > 0.5 and flow.length() < 0.05:
				_rest_t += delta
		else:
			global_position = p + step
			_fall += maxf(0.0, -step.y)
			_rest_t = 0.0 if _vel.length() > 0.08 or flow.length() > 0.05 else _rest_t + delta
	# At rest (and out of any current) for a moment: done. A long fall with
	# nothing under it stops too (it never sinks out of the world).
	if (_rest_t > 1.2 and flow.length() < 0.05) or _fall > 80.0:
		_settling = false


func _process(delta: float) -> void:
	if _settling:
		_settle_step(delta)
	_t += delta
	_visual.rotation.y += delta * _spin
	var bob := 0.0 if _revealing else sin(_t * 2.0) * 0.08
	_visual.position = _rise + Vector3(0, bob, 0)


## Out of a crate: after `delay` the item bursts up out of the opening
## (fast, spinning), overshoots above its spot, hangs for a beat and sinks
## back into place while its spin winds down; a flash and a ring of sparks
## mark the moment it comes out.
func rise_from(from: Vector3, delay: float) -> void:
	_rise = from - global_position
	_visual.scale = Vector3.ONE * 0.05
	_visual.visible = false
	_revealing = true
	var start := _rise
	var peak := Vector3(0, 0.45, 0)
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func() -> void:
		_visual.visible = true
		_reveal_flash())
	tw.tween_method(func(k: float) -> void:
		# A quick arc out of the crate up past the rest spot...
		var e := 1.0 - pow(1.0 - k, 3.0)
		var arc := start.lerp(peak, e)
		arc.y += sin(k * PI) * 0.25
		_rise = arc
		_spin = lerpf(14.0, 4.0, k)
		var sc := 1.0 + 0.3 * sin(minf(k * 1.4, 1.0) * PI)
		_visual.scale = Vector3.ONE * lerpf(0.05, 1.0, minf(k * 1.8, 1.0)) * sc, 0.0, 1.0, 0.45)
	tw.tween_method(func(k: float) -> void:
		# ...then it settles: a soft sink with a small bob, the spin dying
		# away to the idle turn.
		var e := k * k * (3.0 - 2.0 * k)
		_rise = peak.lerp(Vector3.ZERO, e) + Vector3(0, sin(k * PI * 2.0) * 0.04 * (1.0 - k), 0)
		_spin = lerpf(4.0, 0.8, e)
		_visual.scale = Vector3.ONE, 0.0, 1.0, 0.9)
	tw.tween_callback(func() -> void:
		_revealing = false
		_spin = 0.8
		settle())


func _reveal_flash() -> void:
	var c: Color = DEFS[kind].color
	Sfx.play_at("shimmer", global_position + _rise, -10.0, randf_range(1.2, 1.5), 3.0, 18.0)
	if _glow:
		var tw := _glow.create_tween()
		_glow.light_energy = 3.5 if kind != "cell" else 6.0
		tw.tween_property(_glow, "light_energy", _glow_base, 0.8).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	# A ring of sparks thrown out round the item.
	var p := GPUParticles3D.new()
	p.amount = 18
	p.lifetime = 0.9
	p.one_shot = true
	p.explosiveness = 1.0
	p.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.08
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.4
	pm.damping_min = 2.0
	pm.damping_max = 3.0
	pm.gravity = Vector3(0, 0.3, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = ramp
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.035)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = c.lightened(0.4)
	m.disable_fog = true
	q.material = m
	p.draw_pass_1 = q
	p.position = _rise
	add_child(p)
	p.emitting = true
	p.create_tween().tween_callback(p.queue_free).set_delay(1.5)


## Thrown: the look flies along the path (world points, evenly spaced in
## time) from the hand to where it lands, tumbling, with a few bubbles; it
## can only be taken once it is there.
func fly_along(path: PackedVector3Array, dur: float) -> void:
	if path.size() < 2:
		return
	remove_from_group("interactable")
	_rise = path[0] - global_position
	var n := path.size() - 1
	var trail := GPUParticles3D.new()
	trail.amount = 24
	trail.lifetime = 1.2
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 30.0
	pm.initial_velocity_min = 0.2
	pm.initial_velocity_max = 0.5
	pm.gravity = Vector3(0, 0.6, 0)
	pm.scale_min = 0.4
	pm.scale_max = 1.0
	trail.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.05, 0.05)
	var bm := ShaderMaterial.new()
	bm.shader = preload("res://shaders/bubble.gdshader")
	qm.material = bm
	trail.draw_pass_1 = qm
	trail.local_coords = false
	trail.visibility_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 40, 40))
	_visual.add_child(trail)
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		var f := k * n
		var i := mini(int(f), n - 1)
		var at := path[i].lerp(path[i + 1], f - i)
		_rise = at - global_position
		_visual.rotation.x = k * TAU * 1.5
		trail.emitting = k < 0.85, 0.0, 1.0, dur)
	tw.tween_callback(func() -> void:
		_rise = Vector3.ZERO
		_visual.rotation.x = 0.0
		trail.emitting = false
		add_to_group("interactable")
		settle())


## Collected: the look leaves the pickup (which is freed at once, so nobody
## else can take it), lifts, spins and shrinks into the taker's hands.
func fly_to(taker: Node3D) -> void:
	var host := get_parent()
	if host == null or _visual == null:
		return
	Outline.set_on(self, false)
	var ghost := Node3D.new()
	host.add_child(ghost)
	ghost.global_transform = _visual.global_transform
	_visual.reparent(ghost, true)
	_visual.transform = Transform3D.IDENTITY
	var from := ghost.global_position
	var spin0 := ghost.rotation.y
	var tw := ghost.create_tween()
	tw.tween_method(func(k: float) -> void:
		if not is_instance_valid(taker):
			return
		var to := taker.global_position + Vector3.UP * 0.35
		# Into the reaching hand when it is the local diver's own.
		var arms: FPArms = taker.get("arms") if taker is Diver else null
		if arms and arms.visible:
			to = arms.grip_point()
		var lift := sin(k * PI) * 0.45  # an arc up and over into the hands
		ghost.global_position = from.lerp(to, k * k * (3.0 - 2.0 * k)) + Vector3.UP * lift
		ghost.rotation.y = spin0 + k * TAU * 1.5
		var sc := 1.0 + 0.25 * sin(minf(k * 3.0, 1.0) * PI) - 0.85 * smoothstep(0.45, 1.0, k)
		ghost.scale = Vector3.ONE * maxf(0.05, sc), 0.0, 1.0, 0.45)
	tw.tween_callback(ghost.queue_free)


func get_prompt() -> String:
	if kind == "lootbag" and not payload.is_empty():
		return Loc.t("prompt_pickup", ["%s (%d)" % [Loc.t(DEFS[kind].key), payload.size()]])
	return Loc.t("prompt_pickup", [Loc.t(DEFS[kind].key)])


## The host decides who gets an item, so two divers cannot both take it.
func interact(diver: Node) -> void:
	if diver is Diver and not diver.can_take(kind):
		diver.message.emit(Loc.t("msg_inv_full"))
		return
	var dive := get_tree().get_first_node_in_group("dive")
	if dive:
		dive.request_pickup(name)
