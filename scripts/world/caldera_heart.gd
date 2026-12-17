class_name CalderaHeart
extends EmberRift
## Stage 5 after the Ember Rift: "Caldera Heart". Inside the drowned
## volcano the way goes UP: from the magma-lit caldera floor at 340 m the
## team climbs the walls (ledges or ash slopes) to the vent, drops into it
## and climbs the steep tunnels to the Heart chamber at 270 m, where the
## Core sleeps under the silt (the last zone: DepthVeil.final).
##
##   Caldera Floor    the start, beside a magma pool
##   Chimney Ledges   narrow, steep, cracked (route "kelp")
##   Ash Slopes       wide and steep (route "terraces"), geysers
##   Old Fixed Line   an expedition's line pinned up the ledges
##   The Shelf        the central basin half-way up: two volcanoes
##   The Vent         down a little, then the tunnels climb to the Heart

func look() -> void:
	z.use_day_cycle = false
	z.tint_depth = 330.0
	z.strain_free_depth = 160.0
	z.light_offset = 300.0
	z.ambient_light = 0.95
	z.ambient_tint = Color(0.85, 0.55, 0.38, 1.0)
	z.water_shallow = Color(0.27, 0.15, 0.1)   # ash-brown, not pure red
	z.water_deep = Color(0.1, 0.055, 0.04)
	z.fog_scale = 0.55
	z.jelly_mult = 0.2
	z.urchin_mult = 0.2
	z.moray_mult = 0.3


func temperature(depth: float) -> float:
	# Hotter the higher you climb towards the heart.
	return lerpf(26.0, 17.0, clampf((depth - 270.0) / 70.0, 0.0, 1.0))


func tint(p: Vector3) -> Color:
	var c := super.tint(p)
	var heat := smoothstep(0.5, 0.85, z._noise.get_noise_2d(p.x * 0.18 + 90.0, p.z * 0.18))
	return c.lerp(Color(0.75, 0.38, 0.2), heat * 0.5)


func wall_glow() -> Array:
	return [Color(1.0, 0.55, 0.15), Color(1.0, 0.3, 0.1)]


func build_set_pieces() -> void:
	var fl := arrival_platform(Color(1.0, 0.75, 0.45), Color(0.4, 0.38, 0.36))
	_magma_pool(fl)
	z._build_air_pocket()
	var pk: AirPocket = z.pockets[z.pockets.size() - 1]
	z.blocked.append(Vector3(pk.position.x, pk.position.z, 10.0))
	_fixed_line()
	_shelf()
	_obsidian_spires()


## A pool of magma crust on the caldera floor near the start: cracks
## spreading from a glowing heart, keeping clear of the platform.
func _magma_pool(fl: Vector3) -> void:
	var a0 := rng.randf() * TAU
	var pc := z._floor(Vector3(fl.x + cos(a0) * 20.0, 0, fl.z + sin(a0) * 20.0))
	for k in 6:
		var a := TAU * k / 6.0 + rng.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), 0, sin(a))
		var s := pc + d * 2.0
		if Vector2(s.x - fl.x, s.z - fl.z).length() < 12.0:
			continue
		_crack(s, d, rng.randi_range(4, 7))
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.5, 0.15)
	glow.light_energy = 3.0
	glow.omni_range = 22.0
	glow.shadow_enabled = false
	glow.position = pc + Vector3(0, 3.0, 0)
	z.add_child(glow)
	z.blocked.append(Vector3(pc.x, pc.z, 8.0))


## An old expedition's fixed line, pinned up the chimney ledges: pitons,
## a sagging rope and the odd abandoned tank on a ledge.
func _fixed_line() -> void:
	var pts: Array = z.layout.path("kelp").pts
	var st := MeshLib.begin()
	var rope := Color(0.85, 0.55, 0.15)
	var prev := Vector3.INF
	for i in pts.size():
		var v: Vector4 = pts[i]
		var side := Vector2(0, 1)
		if i < pts.size() - 1:
			var nx: Vector4 = pts[i + 1]
			side = Vector2(-(nx.y - v.y), nx.x - v.x).normalized()
		var q := Vector3(v.x + side.x * v.w * 0.55, 0, v.y + side.y * v.w * 0.55)
		q.y = z.floor_height(q.x, q.z) + 1.2
		MeshLib.tube_into(st, [q - Vector3(0, 1.3, 0), q + Vector3(0, 0.15, 0)], [0.05, 0.05], 5, Color(0.5, 0.5, 0.52))
		if prev != Vector3.INF:
			var mid := (prev + q) * 0.5 - Vector3(0, 0.8, 0)
			MeshLib.tube_into(st, [prev, prev.lerp(mid, 0.6), mid, q.lerp(mid, 0.6), q], [0.025, 0.025, 0.025, 0.025, 0.025], 4, rope)
		prev = q
	var mi := MeshInstance3D.new()
	mi.mesh = MeshLib.finish(st, false)
	mi.material_override = Wrecks.material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 220.0
	z._decor.add_child(mi)
	Logbook.tag(mi, "fixed_line")
	var mid_v: Vector4 = pts[pts.size() / 2]
	z.add_crate(z._floor(Vector3(mid_v.x, 0, mid_v.y)) + Vector3(0, -0.06, 0), LootCrate.CASE, ["oxygen", "medkit", "battery"])


## The shelf half-way up (central basin): two volcanoes throw bombs across
## it, a ring of basalt columns, the lost team's camp.
func _shelf() -> void:
	var b: Dictionary = z.layout.basin("wreck_basin")
	var c: Vector2 = b.c
	var tp: Vector4 = z.layout.path("to_sink").pts[0]
	var route := Vector2(tp.x - c.x, tp.y - c.y).normalized()
	var side := Vector2(-route.y, route.x)
	for s: float in [-1.0, 1.0]:
		var vc := z._floor(Vector3(c.x + side.x * s * 24.0, 0, c.y + side.y * s * 24.0))
		var cone := EmberCone.new()
		cone.zone = z
		cone.seed_value = z.seed_value + (61 if s < 0 else 67)
		cone.period = 28.0 if s < 0 else 34.0
		cone.phase = 0.0 if s < 0 else 13.0
		cone.reach = 24.0
		cone.position = vc - Vector3(0, 0.5, 0)
		z.add_child(cone)
		z.blocked.append(Vector3(vc.x, vc.z, 9.0))
	var camp := z._floor(Vector3(c.x - route.x * 10.0, 0, c.y - route.y * 10.0))
	basalt_columns(camp + Vector3(side.x, 0, side.y) * 6.0, 12, 4.0)
	z.add_crate(camp + Vector3(0, -0.06, 0), LootCrate.STRONG, ["relic", "medkit", "coin"])
	z._cell_candidates.append(z._floor(camp + Vector3(-side.x, 0, -side.y) * 3.0) + Vector3(0, 0.9, 0))
	var lamp := FlickerLight.new()
	lamp.light_color = Color(0.8, 0.9, 1.0)
	lamp.light_energy = 1.0
	lamp.omni_range = 8.0
	lamp.position = camp + Vector3(0, 1.5, 0)
	z.add_child(lamp)
	z.blocked.append(Vector3(camp.x, camp.z, 4.0))


func hazards(hz: Node3D) -> void:
	super.hazards(hz)
	# Loose spikes of basalt on the steep chimney walls: they break off over
	# divers climbing past.
	var made := 0
	for attempt in 160:
		if made >= int(20 * Zone.DENSITY):
			break
		var p: Vector3 = z._random_floor_point(0.05, 0.4, 0.3, ["kelp", "terraces"])
		var a := rng.randf() * TAU
		var spot := z._wall_spot(p, Vector3(cos(a), 0, sin(a)), p.y + rng.randf_range(10.0, 18.0))
		if spot.is_empty():
			continue
		var q: Vector3 = (spot.pos as Vector3) + (spot.out as Vector3) * 1.4
		var fy := z.floor_height(q.x, q.z)
		if q.y - fy < 5.0:
			continue
		var ic := IcicleFall.new()
		ic.rock = true
		ic.length = rng.randf_range(1.6, 3.0)
		ic.floor_y = fy
		ic.seed_value = z.seed_value * 9 + attempt
		ic.position = q
		hz.add_child(ic)
		made += 1
