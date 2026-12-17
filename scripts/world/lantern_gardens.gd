class_name LanternGardens
extends WorldBuilder
## Stage 3, the third world: "Lantern Gardens". A deep canyon under a rock
## overhang where nothing comes from above but everything glows: groves of
## lantern coral light the floor in slow waves, so the dark is never quite
## dark, and the light is the danger. Flash anemones brighten before they
## sting, glowfalls (stinging curtains of light) drift across the open
## water, and a whale that sank long ago lies in the central basin.
##
##   The Lamp Line    the start: the team comes down a line beside a ring
##                    of lanterns
##   Flash Channel    narrow (route "kelp"), lined with flash anemones
##   Garden Steps     wide terraces thick with lantern coral (route
##                    "terraces"), glowfalls drifting over them
##   Whale Fall       the skeleton of a great whale in the central basin,
##                    grown over with bone worms
##   Lantern Grove    a ring of tall lantern towers (ruins)
##   The Drop         down to the tunnels and the safe room

const ROOF_Y := -92.0

static var _lmat: ShaderMaterial


## The lantern coral shader, shared (its waves run in world space).
static func lantern_mat() -> ShaderMaterial:
	if _lmat == null:
		_lmat = ShaderMaterial.new()
		_lmat.shader = preload("res://shaders/lantern.gdshader")
	return _lmat


func look() -> void:
	z.use_day_cycle = false
	z.tint_depth = 200.0
	z.strain_free_depth = 126.0
	z.light_offset = 110.0
	z.ambient_light = 0.5
	z.water_shallow = Color(0.05, 0.3, 0.33)
	z.water_deep = Color(0.01, 0.05, 0.07)
	z.fog_scale = 0.62
	z.jelly_mult = 1.2
	z.urchin_mult = 0.5
	z.moray_mult = 0.6


func roof(rf: RockRoof) -> void:
	rf.area = Rect2(ZoneLayout.X_MIN - Zone.BAND, ZoneLayout.Z_MIN - Zone.BAND,
			ZoneLayout.X_MAX - ZoneLayout.X_MIN + Zone.BAND * 2.0, ZoneLayout.Z_MAX - ZoneLayout.Z_MIN + Zone.BAND * 2.0)
	rf.base_y = ROOF_Y
	rf.relief = 6.0
	rf.color = Color(0.32, 0.34, 0.38)
	rf.tip_chance = 0.12
	rf.tip_len = Vector2(1.5, 4.5)


func tint(p: Vector3) -> Color:
	var depth := clampf((-p.y - 110.0) / 70.0, 0.0, 1.0)
	var c := Color(0.5, 0.52, 0.56).lerp(Color(0.36, 0.38, 0.44), depth)
	var bloom := smoothstep(0.3, 0.75, z._noise.get_noise_2d(p.x * 0.18 + 90.0, p.z * 0.18))
	var lilac := smoothstep(0.4, 0.8, z._noise.get_noise_2d(p.x * 0.3 - 40.0, p.z * 0.3))
	return c.lerp(Color(0.42, 0.7, 0.66), bloom * 0.45).lerp(Color(0.62, 0.5, 0.72), lilac * 0.3)


func temperature(depth: float) -> float:
	return lerpf(5.5, 4.0, clampf((depth - 114.0) / 60.0, 0.0, 1.0))


func jelly_hue(r: RandomNumberGenerator) -> float:
	return r.randf_range(0.42, 0.5)  # sea green


func loot() -> Array:
	# Light everywhere, so flares matter less; the stings make medkits count.
	return [[["oxygen", 34], ["battery", 16], ["warmth", 16], ["flare", 8], ["medkit", 16], ["pearl", 10]],
			[["oxygen", 24], ["battery", 10], ["warmth", 12], ["flare", 4], ["medkit", 18], ["coin", 22], ["relic", 10]], 0.5]


func wall_glow() -> Array:
	return [Color(0.3, 1.0, 0.75), Color(0.7, 0.45, 1.0)]


func scene_count() -> int:
	return 11


# ---------------------------------------------------------------- meshes

const HUES := [Color(0.35, 1.0, 0.75), Color(0.45, 0.85, 1.0), Color(0.8, 0.55, 1.0), Color(1.0, 0.8, 0.4)]


## A clump of lantern coral: dark stalks, each ending in a glowing bulb
## (vertex alpha 1 marks what glows, see lantern.gdshader).
static func coral_mesh(variant: int, hue: int) -> Mesh:
	return MeshLib.cached("lantern_coral_%d_%d" % [variant, hue], func() -> Mesh:
		var r := RandomNumberGenerator.new()
		r.seed = 7100 + variant * 13 + hue
		var col: Color = HUES[hue]
		var stalk := Color(col.darkened(0.75), 0.0)
		var st := MeshLib.begin()
		var n := 3 + variant * 2
		for k in n:
			var a := r.randf() * TAU
			var d := r.randf_range(0.0, 0.25 + variant * 0.12)
			var h := r.randf_range(0.5, 1.3 + variant * 0.25)
			var b := Vector3(cos(a) * d, -0.05, sin(a) * d)
			var lean := Vector3(cos(a), 0, sin(a)) * h * 0.25
			var top := b + Vector3(0, h, 0) + lean
			MeshLib.tube_into(st, [b, b + Vector3(0, h * 0.55, 0) + lean * 0.4, top], [0.05, 0.035, 0.03], 5, stalk, Color(col.darkened(0.5), 0.2), false)
			var br := r.randf_range(0.09, 0.15)
			MeshLib.sphere_into(st, top + Vector3(0, br * 0.9, 0), Vector3(br, br * 1.5, br), Color(col, 1.0), 7, 4)
		return MeshLib.finish(st, true))


## A lantern tower: a tall twisted trunk hung with bulbs, crowned by a big
## lantern.
static func tower_mesh(variant: int, hue: int) -> Mesh:
	return MeshLib.cached("lantern_tower_%d_%d" % [variant, hue], func() -> Mesh:
		var r := RandomNumberGenerator.new()
		r.seed = 7300 + variant * 17 + hue
		var col: Color = HUES[hue]
		var st := MeshLib.begin()
		var h := 5.0 + variant * 1.6
		var pts: Array = []
		var radii: Array = []
		for i in 8:
			var t := i / 7.0
			pts.append(Vector3(sin(t * 4.0 + variant) * 0.35, t * h - 0.2, cos(t * 3.0 + variant) * 0.35))
			radii.append(lerpf(0.42, 0.14, t))
		MeshLib.tube_into(st, pts, radii, 8, Color(col.darkened(0.8), 0.0), Color(col.darkened(0.55), 0.15), false)
		for k in 9 + variant * 2:
			var t := r.randf_range(0.25, 0.92)
			var i := int(t * 7.0)
			var c: Vector3 = (pts[i] as Vector3).lerp(pts[mini(i + 1, 7)], t * 7.0 - i)
			var a := r.randf() * TAU
			var out := Vector3(cos(a), 0, sin(a))
			var tip := c + out * r.randf_range(0.4, 0.9) + Vector3(0, r.randf_range(0.1, 0.5), 0)
			MeshLib.tube_into(st, [c, tip], [0.06, 0.035], 5, Color(col.darkened(0.7), 0.0), Color(col.darkened(0.5), 0.2), false)
			var br := r.randf_range(0.12, 0.2)
			MeshLib.sphere_into(st, tip - Vector3(0, br, 0), Vector3(br, br * 1.6, br), Color(col, 1.0), 7, 4)
		var top: Vector3 = pts[7]
		MeshLib.sphere_into(st, top + Vector3(0, 0.45, 0), Vector3(0.42, 0.62, 0.42), Color(col.lerp(Color.WHITE, 0.25), 1.0), 9, 6)
		return MeshLib.finish(st, true))


# ---------------------------------------------------------------- set pieces

func build_set_pieces() -> void:
	var fl := arrival_platform(Color(0.5, 1.0, 0.85), Color(0.4, 0.42, 0.45))
	_lamp_ring(fl)
	z._build_air_pocket()
	var pk: AirPocket = z.pockets[z.pockets.size() - 1]
	z.blocked.append(Vector3(pk.position.x, pk.position.z, 10.0))
	_whale_fall()
	_lantern_grove()


## A ring of small lanterns round the arrival platform: the first sight.
func _lamp_ring(fl: Vector3) -> void:
	var mat := lantern_mat()
	for k in 8:
		var a := TAU * k / 8.0 + rng.randf_range(-0.2, 0.2)
		var p := z._floor(fl + Vector3(cos(a), 0, sin(a)) * rng.randf_range(6.5, 9.0))
		place(coral_mesh(rng.randi() % 3, k % 2), mat, p - Vector3(0, 0.05, 0), rng.randf_range(1.0, 1.4), 0.08, 90.0)


## The whale fall: the skeleton of a great whale lying on the floor of the
## central basin, ribs arching up, the skull at one end, grown over with
## red bone worms and pale bacterial mats.
func _whale_fall() -> void:
	var b: Dictionary = z.layout.basin("wreck_basin")
	var c: Vector2 = b.c
	var tp: Vector4 = z.layout.path("to_sink").pts[0]
	var route := Vector2(tp.x - c.x, tp.y - c.y).normalized()
	var side := Vector2(-route.y, route.x) * (1.0 if rng.randf() < 0.5 else -1.0)
	var p := z._floor(Vector3(c.x + side.x * 17.0, 0, c.y + side.y * 17.0))
	var root := Node3D.new()
	root.name = "WhaleFall"
	root.position = p
	z.add_child(root)
	Logbook.tag(root, "whale_fall")
	var along := Vector3(route.x, 0, route.y)
	var across := Vector3(side.x, 0, side.y)
	var bone := Color(0.86, 0.84, 0.76)
	var st := MeshLib.begin()
	var mats := MeshLib.begin()
	var body := StaticBody3D.new()
	root.add_child(body)
	var spine: Array = []
	var n := 22
	for i in n:
		var t := float(i) / (n - 1)
		var q := along * (t - 0.5) * 24.0 + across * sin(t * 2.6) * 1.6
		q.y = z.floor_height(p.x + q.x, p.z + q.z) - p.y + 0.35 - t * 0.15
		spine.append(q)
	for i in n:
		var q: Vector3 = spine[i]
		var t := float(i) / (n - 1)
		var r := lerpf(0.5, 0.18, t)
		MeshLib.sphere_into(st, q, Vector3(r, r * 0.8, r * 1.1), bone.darkened(0.05 * (i % 2)), 7, 4)
		MeshLib.fin_into(st, [q + Vector3(0, r * 0.6, 0), q + Vector3(0, r * 2.2, 0), q + Vector3(0, r * 0.6, 0) + along * r * 0.9], bone.darkened(0.1))
		# Ribs: arcs on either side over the front half of the body.
		if i >= 3 and i <= 11:
			# Each rib bows out and up from the spine and curves back down
			# to the floor: together a long cage.
			var span := sin((i - 3) / 8.0 * PI) * 2.4 + 1.2
			for s: float in [-1.0, 1.0]:
				var o := across * s
				var rib: Array = []
				var rr: Array = []
				for k in 8:
					var a := k / 7.0 * PI * 0.92
					rib.append(q + o * (span * 0.5 - cos(a) * span * 0.5 + sin(a) * 0.3) + Vector3(0, sin(a) * span * 0.85, 0) + along * (k / 7.0) * 0.5)
					rr.append(lerpf(0.17, 0.07, k / 7.0))
				MeshLib.tube_into(st, rib, rr, 7, bone, bone.darkened(0.12))
		if i % 4 == 1:
			var cs := CollisionShape3D.new()
			var sp := SphereShape3D.new()
			sp.radius = r * 1.1
			cs.shape = sp
			cs.position = q
			body.add_child(cs)
	# The skull: a long, flattened dome with the jaw bones splayed out.
	var head: Vector3 = (spine[0] as Vector3) - along * 2.6
	head.y = z.floor_height(p.x + head.x, p.z + head.z) - p.y + 0.55
	MeshLib.sphere_into(st, head, Vector3(1.7, 0.75, 1.7), bone, 12, 6)
	for s: float in [-1.0, 1.0]:
		var j0 := head + across * s * 1.0 - Vector3(0, 0.3, 0)
		var j3 := head - along * 4.2 + across * s * 1.6
		j3.y = z.floor_height(p.x + j3.x, p.z + j3.z) - p.y + 0.15
		MeshLib.tube_into(st, [j0, j0.lerp(j3, 0.5) + across * s * 0.5 + Vector3(0, 0.15, 0), j3], [0.22, 0.18, 0.1], 7, bone, bone.darkened(0.1))
	var hc := CollisionShape3D.new()
	var hs := SphereShape3D.new()
	hs.radius = 1.4
	hc.shape = hs
	hc.position = head - Vector3(0, 0.4, 0)
	body.add_child(hc)
	# Bone worms: red plumes on the bones; bacterial mats round the body.
	for k in 70:
		var q: Vector3 = spine[rng.randi() % n]
		var w := q + Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0.1, 0.35), rng.randf_range(-0.4, 0.4))
		MeshLib.tube_into(mats, [w, w + Vector3(rng.randf_range(-0.05, 0.05), 0.16, rng.randf_range(-0.05, 0.05))], [0.025, 0.04], 4,
				Color(0.85, 0.2, 0.15, 0.6), Color(1.0, 0.45, 0.35, 1.0))
	for k in 16:
		var q: Vector3 = (spine[rng.randi() % n] as Vector3) + across * rng.randf_range(-3.5, 3.5)
		q.y = z.floor_height(p.x + q.x, p.z + q.z) - p.y + 0.02
		var a := rng.randf() * TAU
		MeshLib.puddle_into(mats, q, rng.randf_range(0.6, 1.4), rng.randf_range(0.5, 1.1), 0.03,
				Color(0.85, 0.9, 0.8, 0.5).lerp(Color(1.0, 0.95, 0.7, 0.5), rng.randf()), a * 3.0, Color(0.5, 0.55, 0.45, 0.0))
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, true)
	mi.material_override = SeaLife.reef_mat(0.2)
	mi.visibility_range_end = 220.0
	root.add_child(mi)
	var wi := MeshInstance3D.new()
	wi.mesh = MeshLib.finish(mats, true)
	var wm := lantern_mat().duplicate() as ShaderMaterial
	wm.set_shader_parameter("glow", 0.6)
	wi.material_override = wm
	wi.visibility_range_end = 120.0
	wi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(wi)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.55, 1.0, 0.85)
	glow.light_energy = 1.6
	glow.omni_range = 18.0
	glow.position = Vector3(0, 5.0, 0)
	glow.shadow_enabled = false
	root.add_child(glow)
	var skull_glow := OmniLight3D.new()
	skull_glow.light_color = Color(0.75, 0.9, 1.0)
	skull_glow.light_energy = 1.1
	skull_glow.omni_range = 9.0
	skull_glow.position = head + Vector3(0, 3.0, 0) - along * 1.5
	skull_glow.shadow_enabled = false
	root.add_child(skull_glow)
	z.blocked.append(Vector3(p.x, p.z, 15.0))
	z._cell_candidates.append(z._floor(p + along * 2.0 + across * 3.6) + Vector3(0, 0.9, 0))
	z.add_crate(z._floor(p - along * 4.0 - across * 4.5) + Vector3(0, -0.06, 0), LootCrate.CASE, ["medkit", "oxygen", "battery"])
	z.add_crate(z._floor(p + along * 9.0 - across * 3.5) + Vector3(0, -0.06, 0), LootCrate.STRONG, ["relic", "coin", "pearl"])


## The Lantern Grove: a ring of tall lantern towers round an old research
## light, with a crate left at its foot.
func _lantern_grove() -> void:
	var b: Dictionary = z.layout.basin("ruins")
	var c: Vector2 = b.c
	var ctr := z._floor(Vector3(c.x, 0, c.y))
	var root := Node3D.new()
	root.name = "LanternGrove"
	root.position = ctr
	z.add_child(root)
	Logbook.tag(root, "lantern_grove")
	var mat := lantern_mat()
	var body := StaticBody3D.new()
	root.add_child(body)
	for k in 7:
		var a := TAU * k / 7.0 + rng.randf_range(-0.15, 0.15)
		var q := z._floor(ctr + Vector3(cos(a), 0, sin(a)) * rng.randf_range(9.0, 12.0))
		var v := rng.randi() % 3
		var mi := MeshInstance3D.new()
		mi.mesh = tower_mesh(v, k % 3)
		mi.material_override = mat
		mi.position = q - ctr
		mi.rotation.y = rng.randf() * TAU
		mi.visibility_range_end = 260.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.45
		cyl.height = 5.0 + v * 1.6
		cs.shape = cyl
		cs.position = q - ctr + Vector3(0, cyl.height * 0.5, 0)
		body.add_child(cs)
	for k in 2:
		var l := OmniLight3D.new()
		l.light_color = HUES[k]
		l.light_energy = 1.3
		l.omni_range = 14.0
		l.position = Vector3(cos(k * PI) * 6.0, 6.0, sin(k * PI) * 6.0)
		l.shadow_enabled = false
		root.add_child(l)
	z.add_crate(ctr + Vector3(-1.0, -0.06, 1.2), LootCrate.RUST, ["medkit", "battery", "pearl"])
	z._cell_candidates.append(z._floor(ctr + Vector3(2.5, 0, -2.0)) + Vector3(0, 0.9, 0))
	z.blocked.append(Vector3(ctr.x, ctr.z, 13.0))


# ---------------------------------------------------------------- decor

func scatter_decor() -> void:
	z.scatter_rocks(false)
	var mat := lantern_mat()
	# Lantern coral everywhere, thickest on the garden steps.
	for g in int(80 * Zone.DENSITY):
		var ids := ["terraces", "garden_path", "coral_garden", "wreck_basin"] if g % 2 else []
		var c0: Vector3 = z._random_floor_point(0.0, 1.0, 0.9, ids)
		var hue := rng.randi() % HUES.size()
		for i in rng.randi_range(2, 5):
			var a := rng.randf() * TAU
			var p: Vector3 = z._floor(c0 + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 2.6)) - Vector3(0, 0.05, 0)
			place(coral_mesh(rng.randi() % 3, hue if rng.randf() < 0.75 else rng.randi() % HUES.size()), mat, p, rng.randf_range(0.8, 1.6), 0.12, 90.0)
	# Single towers here and there, seen from far off.
	for i in int(14 * Zone.DENSITY):
		var p: Vector3 = z._random_floor_point(0.03, 0.95, 0.9)
		if z.is_blocked(p.x, p.z) or z._on_main_line(p):
			continue
		var top := z.roof_height(p.x, p.z)
		if top != INF and top - p.y < 12.0:
			continue
		place(tower_mesh(rng.randi() % 3, rng.randi() % HUES.size()), mat, p - Vector3(0, 0.1, 0), rng.randf_range(0.8, 1.1), 0.05, 240.0)
	# Pale sponges and soft fans between them.
	var reef := SeaLife.reef_mat(0.4)
	for g in int(36 * Zone.DENSITY):
		var p: Vector3 = z._random_floor_point(0.0, 1.0, 0.9)
		if rng.randf() < 0.5:
			place(SeaLife.tube_sponge_mesh(rng.randi() % 4, Color(0.6, 0.62, 0.7)), reef, p - Vector3(0, 0.05, 0), rng.randf_range(0.8, 1.5), 0.1, 70.0)
		else:
			var fan := place(SeaLife.sea_fan_mesh(rng.randi() % 4, Color(0.55, 0.4, 0.7)), SeaLife.creature_mat(2, {"amp": 0.03, "speed": 0.5, "height": 1.2, "sheen": 0.3, "glow": 0.25}), p - Vector3(0, 0.05, 0), rng.randf_range(0.8, 1.3), 0.05, 70.0)
			fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in int(40 * Zone.DENSITY):
		z._glow_plant(z._random_floor_point(0.0, 1.0, 0.95))
	schools(["cave", "cave", "cave", "cave"], 0.9)


# ---------------------------------------------------------------- hazards

func hazards(hz: Node3D) -> void:
	# Flash anemones: beside the routes, crowding the narrow channel.
	var made := 0
	for attempt in 200:
		if made >= int(22 * Zone.DENSITY):
			break
		var ids := ["kelp", "hollow_path", "ruins_path", "to_sink"] if attempt % 3 else []
		var p: Vector3 = z._random_floor_point(0.04, 0.98, 0.75, ids)
		if Vector2(p.x - z.spawn_point.x, p.z - z.spawn_point.z).length() < 16.0:
			continue
		if z.is_blocked(p.x, p.z) or z._on_main_line(p):
			continue
		var fa := FlashAnemone.new()
		fa.seed_value = z.seed_value * 3 + attempt
		fa.hue = [0.45, 0.52, 0.78][attempt % 3]
		fa.position = p - Vector3(0, 0.08, 0)
		hz.add_child(fa)
		z.blocked.append(Vector3(p.x, p.z, 2.5))
		made += 1
	# Glowfalls drifting over the open water: the garden steps and basins.
	made = 0
	for attempt in 120:
		if made >= int(9 * Zone.DENSITY):
			break
		var ids := ["terraces", "wreck_basin", "coral_garden", "cenote", "sink_rim"] if attempt % 4 else []
		var p: Vector3 = z._random_floor_point(0.05, 0.95, 0.6, ids)
		if Vector2(p.x - z.spawn_point.x, p.z - z.spawn_point.z).length() < 24.0:
			continue
		var top := z.roof_height(p.x, p.z)
		var h := rng.randf_range(7.0, 11.0)
		var lift := rng.randf_range(0.6, 2.5)
		if top != INF and top - p.y < h + lift + 3.0:
			continue
		var gf := Glowfall.new()
		gf.width = rng.randf_range(5.5, 8.5)
		gf.height = h
		gf.radius = rng.randf_range(4.0, 8.0)
		gf.period = rng.randf_range(32.0, 50.0)
		gf.phase = rng.randf() * TAU
		gf.color = [Color(0.4, 1.0, 0.8), Color(0.55, 0.8, 1.0), Color(0.75, 0.55, 1.0)][attempt % 3]
		gf.position = p + Vector3(0, lift, 0)
		hz.add_child(gf)
		made += 1


# ---------------------------------------------------------------- route scenes

## A lantern ring round an old bone, a toppled survey light, or a cairn
## grown over with lantern coral.
func detail_scene(p: Vector3, along: Vector3, _side: float) -> void:
	var mat := lantern_mat()
	match rng.randi() % 3:
		0:
			var st := MeshLib.begin()
			var bone := Color(0.85, 0.83, 0.75)
			MeshLib.tube_into(st, [Vector3(0, 0.15, 0) - along * 1.4, Vector3(0, 0.3, 0), Vector3(0, 0.15, 0) + along * 1.4], [0.16, 0.1, 0.16], 7, bone)
			MeshLib.sphere_into(st, along * 1.5 + Vector3(0, 0.15, 0), Vector3(0.24, 0.2, 0.24), bone, 7, 4)
			MeshLib.sphere_into(st, -along * 1.5 + Vector3(0, 0.15, 0), Vector3(0.24, 0.2, 0.24), bone, 7, 4)
			var mi := MeshInstance3D.new()
			mi.mesh = MeshLib.finish(st, true)
			mi.material_override = SeaLife.reef_mat(0.2)
			mi.position = p
			mi.visibility_range_end = 80.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			z._decor.add_child(mi)
			var hue := rng.randi() % HUES.size()
			for k in 5:
				var a := TAU * k / 5.0 + rng.randf()
				place(coral_mesh(rng.randi() % 2, hue), mat, z._floor(p + Vector3(cos(a), 0, sin(a)) * 2.6), rng.randf_range(0.8, 1.2), 0.1, 80.0)
		1:
			var st := MeshLib.begin()
			var steel := Color(0.45, 0.46, 0.48)
			var side := along.cross(Vector3.UP)
			MeshLib.tube_into(st, [Vector3(0, 0.15, 0), side * 3.0 + Vector3(0, 0.35, 0)], [0.08, 0.06], 6, steel, steel.darkened(0.3))
			MeshLib.tube_into(st, [Vector3(0, 0.1, 0) - side * 0.4, Vector3(0, 0.1, 0) + side * 0.4], [0.05, 0.05], 5, steel)
			MeshLib.sphere_into(st, side * 3.2 + Vector3(0, 0.4, 0), Vector3(0.28, 0.24, 0.28), Color(0.3, 0.32, 0.3), 8, 4)
			var mi := MeshInstance3D.new()
			mi.mesh = MeshLib.finish(st, true)
			mi.material_override = Wrecks.material()
			mi.position = p
			mi.visibility_range_end = 80.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			z._decor.add_child(mi)
			for k in 3:
				place(coral_mesh(0, 3), mat, z._floor(p + side * rng.randf_range(0.5, 3.0) + along * rng.randf_range(-0.6, 0.6)), 0.8, 0.1, 80.0)
		_:
			var rocks := z._rock_meshes()
			z._rock(rocks, p - Vector3(0, 0.2, 0), rng.randf_range(1.0, 1.4), true)
			var hue := rng.randi() % HUES.size()
			for k in 6:
				var a := TAU * k / 6.0 + rng.randf()
				place(coral_mesh(rng.randi() % 3, hue), mat, z._floor(p + Vector3(cos(a), 0, sin(a)) * rng.randf_range(1.2, 2.4)), rng.randf_range(0.9, 1.3), 0.15, 80.0)
