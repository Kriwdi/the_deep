class_name SeaLife
## Mesh and material builders for marine life and reef growth (GDD 8, 13).
## All shapes are procedural; patterns are painted with vertex colours.

static var _mats: Dictionary = {}

const FISH := {
	"reef": {"len": 0.22, "w": 0.045, "h": 0.075, "body": Color(0.88, 0.42, 0.12), "fin": Color(0.8, 0.4, 0.14), "pattern": "bands"},
	"tang": {"len": 0.3, "w": 0.035, "h": 0.12, "body": Color(0.16, 0.3, 0.72), "fin": Color(0.85, 0.72, 0.2), "pattern": "tang"},
	"yellow": {"len": 0.2, "w": 0.03, "h": 0.1, "body": Color(0.9, 0.78, 0.2), "fin": Color(0.85, 0.8, 0.5), "pattern": "plain"},
	"sardine": {"len": 0.18, "w": 0.024, "h": 0.034, "body": Color(0.82, 0.86, 0.92), "fin": Color(0.7, 0.75, 0.8), "pattern": "sardine"},
	"angel": {"len": 0.24, "w": 0.028, "h": 0.15, "body": Color(0.82, 0.74, 0.3), "fin": Color(0.22, 0.36, 0.7), "pattern": "angel"},
	"parrot": {"len": 0.55, "w": 0.09, "h": 0.14, "body": Color(0.2, 0.58, 0.5), "fin": Color(0.78, 0.48, 0.56), "pattern": "scales"},
	"cave": {"len": 0.14, "w": 0.02, "h": 0.034, "body": Color(0.86, 0.8, 0.78), "fin": Color(0.9, 0.84, 0.82), "pattern": "plain"},
	"lure": {"len": 0.7, "w": 0.17, "h": 0.2, "body": Color(0.09, 0.08, 0.1), "fin": Color(0.05, 0.045, 0.05), "pattern": "lure"},
	"grouper": {"len": 0.85, "w": 0.16, "h": 0.2, "body": Color(0.45, 0.33, 0.25), "fin": Color(0.35, 0.25, 0.2), "pattern": "spots"},
}


## Something loud or bright happened at `pos` (a crate bursting open, the
## arrival buoy's sonar sweep, a flare): every skittish animal within
## `radius` reacts as if a diver had come too close. Purely local (each
## peer sees the same events, so they all see the animals scatter).
static func disturb(tree: SceneTree, pos: Vector3, radius: float) -> void:
	if tree == null:
		return
	for n in tree.get_nodes_in_group("skittish"):
		var n3 := n as Node3D
		if n3 == null or not n3.is_inside_tree():
			continue
		var dist := n3.global_position.distance_to(pos)
		if dist < radius:
			n3.call("disturb", pos, 1.0 - dist / radius)


static func creature_mat(mode: int, params: Dictionary = {}) -> ShaderMaterial:
	var key := "%d|%s" % [mode, params]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/creature.gdshader")
	m.set_shader_parameter("mode", mode)
	for k in params:
		m.set_shader_parameter(k, params[k])
	_mats[key] = m
	return m


static var _wart_tex: NoiseTexture2D
static var _spot_tex: NoiseTexture2D


## Warty, bumpy skin on a StandardMaterial3D (octopus, squid): a cellular
## noise normal map, projected on all sides in the object's own space.
static func warty(m: StandardMaterial3D, strength: float = 1.0, uv_scale: float = 9.0) -> void:
	if _wart_tex == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_CELLULAR
		n.frequency = 0.06
		n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
		_wart_tex = NoiseTexture2D.new()
		_wart_tex.width = 256
		_wart_tex.height = 256
		_wart_tex.seamless = true
		_wart_tex.as_normal_map = true
		_wart_tex.bump_strength = 6.0
		_wart_tex.noise = n
	if _spot_tex == null:
		# Mottled spots in the skin colour (multiplied in, 0.7–1.05).
		var sn := FastNoiseLite.new()
		sn.noise_type = FastNoiseLite.TYPE_CELLULAR
		sn.frequency = 0.03
		sn.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.68, 0.64, 0.62))
		ramp.set_color(1, Color(1.05, 1.03, 1.0))
		_spot_tex = NoiseTexture2D.new()
		_spot_tex.width = 256
		_spot_tex.height = 256
		_spot_tex.seamless = true
		_spot_tex.color_ramp = ramp
		_spot_tex.noise = sn
	m.detail_enabled = true
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.detail_albedo = _spot_tex
	m.normal_enabled = true
	m.normal_texture = _wart_tex
	m.normal_scale = strength
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * uv_scale


## World shader with vertex colours: reef growth gets caustics and detail.
static func reef_mat(detail: float = 0.5) -> ShaderMaterial:
	if detail >= 0.3:
		return textured_mat("mossy_rock", "", 0.8, 0.8)
	var key := "reef|%s" % detail
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/world.gdshader")
	m.set_shader_parameter("use_vertex_color", true)
	m.set_shader_parameter("detail", detail)
	m.set_shader_parameter("bump", detail)
	m.set_shader_parameter("roughness", 0.75)
	_mats[key] = m
	return m


## Rocks and outcrops in the world being built: the reef's mossy rock, or
## the world's own wall texture from Zone.TERRAIN_SETS (basalt in the rift,
## grey-blue cliff in the trench...).
static func world_rock() -> ShaderMaterial:
	var set: Dictionary = Zone.TERRAIN_SETS.get(Zone.terrain_world, {})
	return textured_mat(set.get("rock", "mossy_rock"), "", 0.8, 0.8, minf(0.8 * float(set.get("gain", 1.0)), 1.0))


## World shader with vertex colours plus scanned texture detail.
static func textured_mat(paint: String, wood: String = "", tile: float = 1.5, roughness: float = 0.6, strength: float = 0.8,
		rust: float = 0.0, rust_tile: float = 2.5) -> ShaderMaterial:
	var key := "tex|%s|%s|%s|%s|%s|%s|%s" % [paint, wood, tile, roughness, strength, rust, rust_tile]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/world.gdshader")
	m.set_shader_parameter("use_vertex_color", true)
	m.set_shader_parameter("detail", 0.0)
	m.set_shader_parameter("bump", 0.0)
	m.set_shader_parameter("roughness", roughness)
	m.set_shader_parameter("use_tex", true)
	m.set_shader_parameter("tex_a", Assets.tex(paint, "diffuse"))
	m.set_shader_parameter("tex_n", Assets.tex(paint, "nor_gl"))
	m.set_shader_parameter("tex_tile", tile)
	m.set_shader_parameter("tex_strength", strength)
	if rust > 0.0:
		m.set_shader_parameter("streaks", rust)
		m.set_shader_parameter("streak_tile", rust_tile)
		m.set_shader_parameter("streak_a", Assets.tex("rusty_painted_metal", "diffuse"))
	if wood != "":
		m.set_shader_parameter("wood_by_color", true)
		m.set_shader_parameter("wood_a", Assets.tex(wood, "diffuse"))
		m.set_shader_parameter("wood_n", Assets.tex(wood, "nor_gl"))
	_mats[key] = m
	return m


# ---------------------------------------------------------------- fish

static func _fish_profile(t: float) -> float:
	return pow(sin(PI * pow(clampf(t, 0.0, 1.0), 0.75)), 0.85) * 0.94 + 0.06


static func fish_mesh(kind: String) -> ArrayMesh:
	return MeshLib.cached("fish3_" + kind, func() -> ArrayMesh:
		var f: Dictionary = FISH[kind]
		var L: float = f.len
		var body_len := L * 0.78
		var body: Color = f.body
		var fin: Color = f.fin
		var pattern: String = f.pattern
		var sections := []
		var n := 16
		for i in n:
			var t := float(i) / (n - 1)
			var s := _fish_profile(t)
			sections.append([-L * 0.5 + t * body_len, 0.0, f.w * s, f.h * s])
		var color_fn := func(t: float, a: float, p: Vector3) -> Color:
			var up := sin(a)
			var c := body
			match pattern:
				"bands":
					for bt in [0.22, 0.5, 0.78]:
						var d := absf(t - bt + sin(a * 2.0) * 0.015)
						c = c.lerp(Color(0.05, 0.05, 0.05), smoothstep(0.085, 0.07, d))
						c = c.lerp(Color(0.98, 0.98, 0.95), smoothstep(0.065, 0.05, d))
				"tang":
					if up > 0.2 and absf(t - 0.5) < 0.3 and up < 0.75:
						c = Color(0.03, 0.05, 0.15)
					if t > 0.9:
						c = fin
				"sardine":
					c = Color(0.2, 0.35, 0.55).lerp(body, smoothstep(0.4, -0.1, up))
					if absf(up - 0.25) < 0.06:
						c = Color(0.95, 0.97, 1.0)
				"angel":
					if fposmod(t * 6.0, 1.0) < 0.22:
						c = Color(0.15, 0.3, 0.85)
				"scales":
					var k := sin(t * 40.0) * sin(a * 9.0)
					c = body.lerp(Color(0.95, 0.5, 0.75), 0.25 + 0.25 * k)
				"spots":
					if sin(t * 37.0 + a * 3.0) * sin(a * 11.0) > 0.55:
						c = Color(0.85, 0.75, 0.55)
				"lure":
					# Near-black skin with a row of pale needle teeth at the jaw.
					if t < 0.09 and absf(up) < 0.25 and fposmod(a * 9.0, 1.0) < 0.35:
						c = Color(0.85, 0.82, 0.75)
					elif sin(t * 23.0) * sin(a * 7.0) > 0.7:
						c = Color(0.16, 0.14, 0.17)
			# Countershading: a darker back and a pale belly, blended softly.
			if pattern != "sardine" and pattern != "lure":
				c = c.lerp(c.darkened(0.35), smoothstep(0.45, 0.95, up) * 0.8)
				c = c.lerp(Color(0.95, 0.93, 0.88), smoothstep(-0.25, -0.75, up) * 0.5)
			# Gill cover edge and a dark mouth at the snout.
			c = c.lerp(c.darkened(0.4), smoothstep(0.03, 0.0, absf(t - 0.2)) * 0.8)
			if t < 0.04:
				c = c.darkened(0.45)
			return c
		var st := MeshLib.begin()
		MeshLib.loft_into(st, sections, 14, color_fn)
		# Eyes.
		var et := 0.12
		var ez: float = -L * 0.5 + et * body_len
		var ew: float = f.w * _fish_profile(et) * 0.8
		var eh: float = f.h * _fish_profile(et) * 0.25
		var er := maxf(L * 0.035, 0.008)
		for sx in [-1.0, 1.0]:
			MeshLib.sphere_into(st, Vector3(sx * ew, eh, ez), Vector3.ONE * er, Color(0.85, 0.65, 0.2), 8, 5)
			MeshLib.sphere_into(st, Vector3(sx * (ew + er * 0.45), eh, ez - er * 0.1), Vector3.ONE * er * 0.62, Color(0.01, 0.01, 0.01), 7, 4)
		var mesh := MeshLib.finish(st, true)
		# Fins: a separate flat-shaded surface (double sided). Alpha 0 in
		# their vertex colour tells the creature shader to leave the scale
		# relief off them.
		fin.a = 0.0
		var fs := MeshLib.begin()
		var zt: float = -L * 0.5 + body_len
		var th: float = f.h * 1.1
		MeshLib.fin_into(fs, [Vector3(0, 0, zt - L * 0.03), Vector3(0, th, zt + L * 0.24), Vector3(0, 0, zt + L * 0.14), Vector3(0, -th, zt + L * 0.24)], fin, fin.darkened(0.2))
		var dh: float = f.h * (1.6 if pattern == "angel" else 0.6)
		MeshLib.fin_into(fs, [Vector3(0, f.h * 0.8, -L * 0.15), Vector3(0, f.h + dh, L * 0.05), Vector3(0, f.h * 0.5, L * 0.22)], fin, fin.lightened(0.2))
		if pattern == "angel":
			MeshLib.fin_into(fs, [Vector3(0, -f.h * 0.8, -L * 0.05), Vector3(0, -f.h - dh, L * 0.1), Vector3(0, -f.h * 0.5, L * 0.22)], fin, fin.lightened(0.2))
		for sx in [-1.0, 1.0]:
			MeshLib.fin_into(fs, [Vector3(sx * f.w * 0.9, -f.h * 0.2, -L * 0.22), Vector3(sx * f.w * 2.2, -f.h * 0.5, -L * 0.1), Vector3(sx * f.w * 1.2, -f.h * 0.4, -L * 0.02)], fin, fin)
		fs.generate_normals()
		fs.commit(mesh)
		return mesh)


# ---------------------------------------------------------------- big animals

static func turtle_shell() -> ArrayMesh:
	return MeshLib.cached("turtle_shell", func() -> ArrayMesh:
		var st := MeshLib.begin()
		var sections := []
		for i in 9:
			var t := float(i) / 8.0
			var s := sin(PI * (0.08 + t * 0.84))
			sections.append([-0.55 + t * 1.1, 0.0, 0.48 * s, 0.22 * s])
		MeshLib.loft_into(st, sections, 16, func(t: float, a: float, p: Vector3) -> Color:
			if sin(a) < -0.1:
				return Color(0.85, 0.78, 0.55)  # plastron
			var cell := sin(p.x * 14.0) * sin(p.z * 12.0 + p.x * 4.0)
			var c := Color(0.35, 0.28, 0.14).lerp(Color(0.55, 0.45, 0.22), 0.5 + 0.5 * cell)
			return c.darkened(0.3) if absf(cell) < 0.12 else c)
		return MeshLib.finish(st, true))


static func turtle_part(which: String) -> ArrayMesh:
	return MeshLib.cached("turtle_" + which, func() -> ArrayMesh:
		var st := MeshLib.begin()
		var skin := Color(0.4, 0.5, 0.35)
		if which == "head":
			MeshLib.loft_into(st, [[0.0, 0.0, 0.07, 0.06], [-0.12, 0.01, 0.09, 0.075], [-0.24, 0.02, 0.085, 0.07], [-0.3, 0.0, 0.04, 0.04]], 10,
					func(t: float, a: float, p: Vector3) -> Color:
						return skin.lerp(Color(0.85, 0.82, 0.6), 0.5) if sin(a) < 0.0 else skin.darkened(0.1 * sin(p.z * 60.0)))
			for sx in [-1.0, 1.0]:
				MeshLib.sphere_into(st, Vector3(sx * 0.07, 0.04, -0.2), Vector3.ONE * 0.018, Color(0.05, 0.05, 0.05), 6, 4)
		else:
			var big := which == "front"
			var l := 0.55 if big else 0.25
			MeshLib.loft_into(st, [[0.0, 0.0, 0.06, 0.03], [l * 0.4, 0.0, 0.11 if big else 0.08, 0.025], [l, 0.0, 0.02, 0.01]], 8,
					func(t: float, a: float, p: Vector3) -> Color: return skin.lerp(Color(0.25, 0.3, 0.2), 0.5 + 0.5 * sin(p.z * 40.0)),
					Transform3D(Basis(Vector3.UP, PI / 2), Vector3.ZERO))
		return MeshLib.finish(st, true))


static func manta_mesh() -> ArrayMesh:
	return MeshLib.cached("manta", func() -> ArrayMesh:
		var st := MeshLib.begin()
		var sections := []
		for i in 13:
			var t := float(i) / 12.0
			var span := sin(PI * pow(t, 0.8)) * 1.9 * (1.0 - t * 0.35)
			sections.append([-0.9 + t * 1.6, 0.0, maxf(span, 0.05), 0.12 * sin(PI * t) + 0.01])
		MeshLib.loft_into(st, sections, 14, func(t: float, a: float, p: Vector3) -> Color:
			if sin(a) < 0.0:
				return Color(0.92, 0.92, 0.9).lerp(Color(0.2, 0.2, 0.25), smoothstep(1.5, 1.9, absf(p.x)))
			return Color(0.12, 0.14, 0.18).lerp(Color(0.35, 0.38, 0.42), smoothstep(0.3, 0.7, t) * smoothstep(0.6, 0.0, absf(p.x)) * 0.6))
		for sx in [-1.0, 1.0]:
			MeshLib.tube_into(st, [Vector3(sx * 0.25, 0, -0.85), Vector3(sx * 0.28, -0.05, -1.15), Vector3(sx * 0.22, -0.12, -1.3)],
					[0.07, 0.05, 0.02], 6, Color(0.12, 0.14, 0.18))
		MeshLib.tube_into(st, [Vector3(0, 0, 0.65), Vector3(0, 0.02, 1.3), Vector3(0, 0.03, 1.9)], [0.04, 0.02, 0.006], 5, Color(0.12, 0.14, 0.18))
		return MeshLib.finish(st, true))


static func crab_mesh(variant: int) -> ArrayMesh:
	return MeshLib.cached("crab%d" % variant, func() -> ArrayMesh:
		var shell: Color = [Color(0.85, 0.25, 0.12), Color(0.95, 0.55, 0.15), Color(0.45, 0.3, 0.6)][variant % 3]
		var st := MeshLib.begin()
		MeshLib.sphere_into(st, Vector3(0, 0.06, 0), Vector3(0.16, 0.06, 0.12), shell, 12, 6)
		for sx in [-1.0, 1.0]:
			for i in 3:
				var z := -0.05 + i * 0.05
				MeshLib.tube_into(st, [Vector3(sx * 0.12, 0.05, z), Vector3(sx * 0.24, 0.1, z + 0.02), Vector3(sx * 0.3, 0.0, z + 0.04)],
						[0.018, 0.014, 0.008], 5, shell.darkened(0.15))
			MeshLib.tube_into(st, [Vector3(sx * 0.1, 0.06, -0.09), Vector3(sx * 0.18, 0.09, -0.18), Vector3(sx * 0.14, 0.08, -0.26)],
					[0.022, 0.02, 0.02], 5, shell)
			MeshLib.sphere_into(st, Vector3(sx * 0.13, 0.08, -0.29), Vector3(0.045, 0.03, 0.05), shell.lightened(0.15), 8, 5)
			MeshLib.tube_into(st, [Vector3(sx * 0.04, 0.09, -0.1), Vector3(sx * 0.05, 0.15, -0.12)], [0.008, 0.008], 4, shell)
			MeshLib.sphere_into(st, Vector3(sx * 0.05, 0.16, -0.12), Vector3.ONE * 0.016, Color(0.05, 0.05, 0.05), 5, 3)
		return MeshLib.finish(st, true))


static func starfish_mesh(variant: int) -> ArrayMesh:
	return MeshLib.cached("star%d" % variant, func() -> ArrayMesh:
		var col: Color = [Color(1.0, 0.45, 0.15), Color(0.6, 0.25, 0.75), Color(0.9, 0.15, 0.2), Color(0.25, 0.45, 0.9)][variant % 4]
		var st := MeshLib.begin()
		for i in 5:
			var a := TAU * i / 5.0 + variant
			var d := Vector3(cos(a), 0, sin(a))
			var bend := Vector3(-d.z, 0, d.x) * 0.04 * sin(variant + i)
			MeshLib.tube_into(st, [Vector3(0, 0.03, 0), d * 0.12 + Vector3(0, 0.03, 0) + bend, d * 0.24 + Vector3(0, 0.015, 0) + bend * 2.0],
					[0.055, 0.04, 0.012], 7, col, col.lightened(0.25))
			for k in 3:
				MeshLib.sphere_into(st, d * (0.06 + k * 0.06) + Vector3(0, 0.07 - k * 0.012, 0) + bend * k * 0.6, Vector3.ONE * 0.012, col.lightened(0.45), 5, 3)
		var m := MeshLib.finish(st, true)
		return m)


## Sea anemone: column and a crown of tentacles (sway shader, glowing tips).
static func anemone_mesh(variant: int, col: Color = Color(-1, 0, 0)) -> ArrayMesh:
	return MeshLib.cached("anem%d%s" % [variant, "" if col.r < 0.0 else str(col)], func() -> ArrayMesh:
		var base: Color = [Color(0.95, 0.4, 0.6), Color(0.6, 0.35, 0.95), Color(0.3, 0.85, 0.7)][variant % 3] if col.r < 0.0 else col
		var st := MeshLib.begin()
		MeshLib.tube_into(st, [Vector3(0, 0, 0), Vector3(0, 0.12, 0), Vector3(0, 0.2, 0)], [0.12, 0.1, 0.13], 12, base.darkened(0.4), base.darkened(0.2), false)
		for i in 34:
			var a := TAU * i / 34.0 + (i % 2) * 0.1
			var r := 0.07 + (i % 3) * 0.025
			var d := Vector3(cos(a), 0, sin(a))
			var l := 0.22 + (i % 4) * 0.04
			MeshLib.tube_into(st, [Vector3(0, 0.2, 0) + d * r, Vector3(0, 0.2 + l * 0.6, 0) + d * (r + l * 0.35), Vector3(0, 0.2 + l, 0) + d * (r + l * 0.7)],
					[0.018, 0.013, 0.007], 5, base, base.lightened(0.5))
		return MeshLib.finish(st, true))


# ---------------------------------------------------------------- reef growth

static func staghorn_mesh(variant: int, col: Color) -> ArrayMesh:
	return MeshLib.cached("stag%d|%s" % [variant, col.to_html()], func() -> ArrayMesh:
		var rng := RandomNumberGenerator.new()
		rng.seed = variant * 977 + 3
		var st := MeshLib.begin()
		var stack := [[Vector3.ZERO, Vector3.UP, 0.09, 0]]
		while not stack.is_empty():
			var b: Array = stack.pop_back()
			var p: Vector3 = b[0]
			var dir: Vector3 = b[1]
			var r: float = b[2]
			var depth: int = b[3]
			var seg := 0.28 - depth * 0.05
			var pts := [p]
			var radii := [r]
			for k in 3:
				dir = (dir + Vector3(rng.randf_range(-0.3, 0.3), 0.15, rng.randf_range(-0.3, 0.3))).normalized()
				p += dir * seg
				pts.append(p)
				radii.append(r * (1.0 - (k + 1) * 0.18))
			var tip_col := col.lightened(0.35) if depth >= 2 else col
			MeshLib.tube_into(st, pts, radii, 6, col.darkened(0.15 * (2 - depth)), tip_col, depth >= 2)
			if depth < 2:
				for c in rng.randi_range(2, 3):
					var nd := (dir + Vector3(rng.randf_range(-0.9, 0.9), 0.3, rng.randf_range(-0.9, 0.9))).normalized()
					stack.append([pts[rng.randi_range(1, 3)], nd, radii[2], depth + 1])
		return MeshLib.finish(st, true))


static func brain_coral_mesh(variant: int, col: Color) -> ArrayMesh:
	return MeshLib.cached("brain%d|%s" % [variant, col.to_html()], func() -> ArrayMesh:
		var noise := FastNoiseLite.new()
		noise.seed = variant
		noise.frequency = 2.2
		var st := MeshLib.begin()
		var rings := 12
		var segs := 24
		var grid := []
		for j in rings + 1:
			var row := []
			var lat := PI * 0.5 * float(j) / rings
			for k in segs:
				var lon := TAU * k / segs
				var dir := Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon))
				var groove := sin(noise.get_noise_3dv(dir) * 18.0)
				var rr := 1.0 + groove * 0.035
				row.append([dir * rr * Vector3(1, 0.7, 1), col.darkened(0.35) if groove < -0.3 else col.lightened(0.12 * groove)])
			grid.append(row)
		for j in rings:
			for k in segs:
				var k2 := (k + 1) % segs
				var a: Array = grid[j][k]
				var b: Array = grid[j][k2]
				var c: Array = grid[j + 1][k]
				var d: Array = grid[j + 1][k2]
				MeshLib._tri(st, a[0], c[0], b[0], a[1], c[1], b[1])
				MeshLib._tri(st, b[0], c[0], d[0], b[1], c[1], d[1])
		return MeshLib.finish(st, true))


static func table_coral_mesh(col: Color) -> ArrayMesh:
	return MeshLib.cached("table|" + col.to_html(), func() -> ArrayMesh:
		var st := MeshLib.begin()
		MeshLib.tube_into(st, [Vector3.ZERO, Vector3(0, 0.35, 0), Vector3(0.05, 0.6, 0)], [0.14, 0.1, 0.12], 8, col.darkened(0.3), col.darkened(0.1), false)
		var sections := [[0.55, 0.0, 0.15, 0.15], [0.62, 0.0, 0.9, 0.9], [0.66, 0.0, 1.0, 1.0], [0.7, 0.0, 0.95, 0.95], [0.72, 0.0, 0.2, 0.2]]
		MeshLib.loft_into(st, sections, 22, func(t: float, a: float, p: Vector3) -> Color:
			return col.lightened(0.2 * sin(a * 11.0)) if t > 0.3 else col.darkened(0.1),
			Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO))
		return MeshLib.finish(st, true))


static func sea_fan_mesh(variant: int, col: Color) -> ArrayMesh:
	return MeshLib.cached("fan%d|%s" % [variant, col.to_html()], func() -> ArrayMesh:
		var rng := RandomNumberGenerator.new()
		rng.seed = variant * 131
		var st := MeshLib.begin()
		var stack := [[Vector3.ZERO, Vector3.UP, 0.03, 0]]
		while not stack.is_empty():
			var b: Array = stack.pop_back()
			var p: Vector3 = b[0]
			var dir: Vector3 = b[1]
			var depth: int = b[3]
			var end: Vector3 = p + dir * (0.35 - depth * 0.05)
			MeshLib.tube_into(st, [p, end], [b[2], b[2] * 0.7], 4, col.darkened(0.2), col, false)
			if depth < 4:
				for s in [-1.0, 1.0]:
					var nd := dir.rotated(Vector3.FORWARD, s * rng.randf_range(0.25, 0.6))
					stack.append([end, nd, b[2] * 0.72, depth + 1])
		return MeshLib.finish(st, true))


static func tube_sponge_mesh(variant: int, col: Color) -> ArrayMesh:
	return MeshLib.cached("sponge%d|%s" % [variant, col.to_html()], func() -> ArrayMesh:
		var rng := RandomNumberGenerator.new()
		rng.seed = variant * 71
		var st := MeshLib.begin()
		for i in rng.randi_range(3, 6):
			var base := Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
			var h := rng.randf_range(0.4, 1.1)
			var lean := Vector3(rng.randf_range(-0.15, 0.15), 0, rng.randf_range(-0.15, 0.15))
			var r := rng.randf_range(0.07, 0.12)
			MeshLib.tube_into(st, [base, base + Vector3(0, h * 0.5, 0) + lean * 0.5, base + Vector3(0, h, 0) + lean], [r, r * 1.05, r * 1.15], 10,
					col.darkened(0.25), col, false)
			# Dark opening on top.
			var top: Vector3 = base + Vector3(0, h * 0.97, 0) + lean
			MeshLib.loft_into(st, [[0.0, 0.0, r * 1.0, r * 1.0], [0.001, 0.0, 0.001, 0.001]], 10,
					func(_t: float, _a: float, _p: Vector3) -> Color: return col.darkened(0.7),
					Transform3D(Basis(Vector3.RIGHT, -PI / 2), top))
		return MeshLib.finish(st, true))


static func blade_mesh(h: float, w: float, col: Color) -> ArrayMesh:
	return MeshLib.cached("blade%s|%s|%s" % [h, w, col.to_html()], func() -> ArrayMesh:
		var st := MeshLib.begin()
		var n := 6
		for i in n:
			var t0 := float(i) / n
			var t1 := float(i + 1) / n
			var w0 := w * (1.0 - t0 * 0.8)
			var w1 := w * (1.0 - t1 * 0.8)
			var c0 := col.darkened(0.3).lerp(col.lightened(0.15), t0)
			var c1 := col.darkened(0.3).lerp(col.lightened(0.15), t1)
			# Two crossed, slightly curled planes: a blade never turns fully
			# edge-on to the eye (a sliver that blinks in and out).
			var b0 := t0 * t0 * h * 0.12
			var b1 := t1 * t1 * h * 0.12
			MeshLib._tri(st, Vector3(-w0, t0 * h, b0), Vector3(w0, t0 * h, b0), Vector3(-w1, t1 * h, b1), c0, c0, c1)
			MeshLib._tri(st, Vector3(w0, t0 * h, b0), Vector3(w1, t1 * h, b1), Vector3(-w1, t1 * h, b1), c0, c1, c1)
			MeshLib._tri(st, Vector3(b0, t0 * h, -w0), Vector3(b0, t0 * h, w0), Vector3(b1, t1 * h, -w1), c0, c0, c1)
			MeshLib._tri(st, Vector3(b0, t0 * h, w0), Vector3(b1, t1 * h, w1), Vector3(b1, t1 * h, -w1), c0, c1, c1)
		st.generate_normals()
		return st.commit())


## Giant kelp: a stipe with gas bladders and long blades along it.
static func kelp_mesh(variant: int, h: float) -> ArrayMesh:
	return MeshLib.cached("kelp3_%d|%s" % [variant, h], func() -> ArrayMesh:
		var rng := RandomNumberGenerator.new()
		rng.seed = variant * 53
		var st := MeshLib.begin()
		var stipe := Color(0.45, 0.4, 0.15)
		var leaf := Color(0.62, 0.5, 0.17)
		var pts := []
		var radii := []
		for i in 9:
			var t := float(i) / 8.0
			pts.append(Vector3(sin(t * 3.0 + variant) * 0.25, t * h, cos(t * 2.0 + variant) * 0.2))
			radii.append(0.04 * (1.0 - t * 0.6))
		MeshLib.tube_into(st, pts, radii, 5, stipe.darkened(0.3), stipe)
		var bs := MeshLib.begin()
		# Golden-brown blades all along the stipe, each on a small gas float:
		# long, tapering, rippled at the edges, lifting and then drooping.
		var n := int(h * 3.2)
		for i in n:
			var t := rng.randf_range(0.08, 0.96) if i < n - 4 else rng.randf_range(0.93, 1.0)
			var p := Vector3(sin(t * 3.0 + variant) * 0.25, t * h, cos(t * 2.0 + variant) * 0.2)
			var a := rng.randf() * TAU
			var d := Vector3(cos(a), 0.0, sin(a))
			var up := Vector3(cos(a) * 0.35, 1.0, sin(a) * 0.35).normalized()
			MeshLib.sphere_into(st, p + d * 0.05 + Vector3(0, 0.02, 0), Vector3(0.03, 0.045, 0.03), Color(0.62, 0.5, 0.18), 6, 4)
			var len := rng.randf_range(0.9, 1.6) * (1.4 if t > 0.92 else 1.0)
			var w := rng.randf_range(0.055, 0.085)
			var lc := leaf.lerp(Color(0.5, 0.38, 0.12), rng.randf())
			var lift := rng.randf_range(0.3, 0.6)
			var segs := 7
			var prev_c := p + d * 0.08
			var prev_l := prev_c
			var prev_r := prev_c
			for k in segs:
				var u := float(k + 1) / segs
				# Streams up along the stipe, the tip curling out a little.
				var c := p + d * 0.06 + up * len * u + d * (u * u * 0.25 + lift * 0.1 * sin(u * PI))
				var along := (c - prev_c).normalized()
				var side := along.cross(d).normalized()
				var wu := w * sin(minf(u * 1.15, 1.0) * PI) * (1.0 - u * 0.3) + 0.004
				var ripple := d * 0.03 * sin(u * 23.0 + i)
				var l := c + side * wu + ripple
				var r := c - side * wu - ripple
				var col_a := lc.darkened(0.15 - u * 0.1)
				MeshLib.fin_into(bs, [prev_l, l, r, prev_r], col_a, lc.lightened(0.08 * u))
				prev_c = c
				prev_l = l
				prev_r = r
		var m := MeshLib.finish(st, true)
		bs.generate_normals()
		bs.commit(m)
		return m)


## Jellyfish: bell (y >= 0), frilly oral arms and tentacles (y < 0).
## Vertex alpha marks the inner pattern for the jelly shader.
static func jelly_mesh(variant: int) -> ArrayMesh:
	return MeshLib.cached("jelly2_%d" % variant, func() -> ArrayMesh:
		var st := MeshLib.begin()
		var sections := []
		# Bell: a flattened dome that flares into a thin, scalloped margin.
		for i in 13:
			var t := float(i) / 12.0
			var r := 0.5 * pow(sin((1.0 - t) * PI * 0.5 + 0.05), 0.7) + 0.001
			var y := 0.32 * pow(t, 0.8) - 0.05 * (1.0 - smoothstep(0.0, 0.25, t))
			sections.append([y, 0.0, r, r])
		MeshLib.loft_into(st, sections, 32, func(t: float, a: float, _p: Vector3) -> Color:
			# Four horseshoe gonads around the crown and fine radial canals.
			var g := smoothstep(0.55, 0.8, cos(a * 4.0)) * smoothstep(0.35, 0.5, t) * (1.0 - smoothstep(0.7, 0.85, t))
			var canal := smoothstep(0.93, 1.0, cos(a * 16.0 + PI)) * (1.0 - t) * 0.6
			var margin := smoothstep(0.12, 0.0, t) * 0.3
			return Color(1, 1, 1, clampf(g + canal + margin, 0.0, 1.0)),
			Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3.ZERO))
		# Four long, ruffled oral arms.
		for i in 4:
			var a := TAU * i / 4.0 + 0.4
			var d := Vector3(cos(a), 0, sin(a))
			var side := d.cross(Vector3.UP)
			var pts := []
			var radii := []
			for k in 12:
				var t := float(k) / 11.0
				pts.append(d * (0.05 + 0.06 * sin(t * 4.0)) + side * 0.04 * sin(t * 9.0 + i) + Vector3(0, -0.04 - t * 1.25, 0))
				radii.append(0.055 * (1.0 - t * 0.75) * (1.0 + 0.45 * absf(sin(t * 26.0 + i))))
			MeshLib.tube_into(st, pts, radii, 7, Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.2))
		# Fine marginal tentacles hanging from the scallops.
		for i in 28:
			var a := TAU * i / 28.0
			var d := Vector3(cos(a), 0, sin(a))
			var l := 1.4 + 0.7 * sin(i * 2.3 + variant)
			var pts2 := []
			for k in 6:
				var t := float(k) / 5.0
				pts2.append(d * (0.49 - t * 0.08) + Vector3(0, -0.04 - l * t, 0) + d.cross(Vector3.UP) * 0.03 * sin(t * 6.0 + i))
			MeshLib.tube_into(st, pts2, [0.006, 0.005, 0.004, 0.003, 0.002, 0.001], 3, Color(1, 1, 1, 0.45), Color(1, 1, 1, 0.0), false)
		return MeshLib.finish(st, true))
