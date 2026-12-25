class_name DiverParts
## Detailed procedural meshes for the diver (suit panels, BCD, tank, mask,
## gloves with fingers, fins). Everything is painted with vertex colours and
## cached per suit colour, so 6 divers share a handful of meshes.

const BLACK := Color(0.08, 0.085, 0.1)
const RUBBER := Color(0.16, 0.17, 0.19)
const STEEL := Color(0.62, 0.65, 0.68)
const TANK := Color(1.0, 0.78, 0.1)
const SKIN := Color(0.93, 0.74, 0.6)

## Limbs are lofted downwards (-Y). Loft "y offset" maps to +Z (back).
const DOWN := Basis(Vector3.RIGHT, PI / 2)
## Torso and tank are lofted upwards (+Y). Loft "y offset" maps to -Z (front).
const UP := Basis(Vector3.RIGHT, -PI / 2)


static func material() -> ShaderMaterial:
	# Scanned scuba suede (CC0): a fine neoprene nap on the suits.
	return SeaLife.textured_mat("scuba_suede", "", 0.22, 0.62, 0.5)


## Most of a real wetsuit is black neoprene; the diver's colour goes on
## the side, shoulder and limb panels (and the vest piping, hood crest).
static func _neo(suit: Color) -> Color:
	return Color(0.07, 0.075, 0.085).lerp(suit, 0.16)


static func _key(name: String, c: Color, extra: Variant = 0) -> String:
	return "diver|%s|%s|%s" % [name, c.to_html(), extra]


# ---------------------------------------------------------------- torso

static func torso(suit: Color) -> Mesh:
	return MeshLib.cached(_key("torso", suit), func() -> Mesh:
		var st := MeshLib.begin()
		var dark := suit  # colour panels
		var base := _neo(suit)  # charcoal neoprene, a hint of the colour
		var secs := [[-0.36, 0.0, 0.14, 0.11], [-0.3, 0.0, 0.2, 0.15], [-0.15, 0.0, 0.215, 0.16],
				[0.0, 0.0, 0.2, 0.15], [0.15, 0.01, 0.23, 0.16], [0.3, 0.01, 0.255, 0.165],
				[0.42, 0.0, 0.245, 0.15], [0.49, 0.0, 0.16, 0.115], [0.56, 0.0, 0.075, 0.07]]
		MeshLib.loft_into(st, secs, 20, func(t: float, a: float, _p: Vector3) -> Color:
			var c := base
			if absf(cos(a)) > 0.86:  # side panels
				c = dark
			if t > 0.66 and t < 0.76:  # chest and shoulder yoke in colour
				c = dark
			if t < 0.14:  # seat panel
				c = base.darkened(0.3)
			if t > 0.86:  # collar
				c = BLACK
			if sin(a) > 0.985 and t > 0.35:  # front zip
				c = BLACK
			return c, Transform3D(UP, Vector3.ZERO))
		return MeshLib.finish(st))


## Buoyancy vest with pockets, shoulder straps, inflator hose and weight belt.
static func vest(suit: Color) -> Mesh:
	return MeshLib.cached(_key("vest", suit), func() -> Mesh:
		var st := MeshLib.begin()
		var hd := MeshLib.begin()
		var secs := [[-0.02, 0.0, 0.225, 0.175], [0.02, 0.0, 0.235, 0.18], [0.15, 0.01, 0.255, 0.185],
				[0.28, 0.01, 0.275, 0.185], [0.36, 0.0, 0.27, 0.175], [0.4, 0.0, 0.25, 0.16]]
		MeshLib.loft_into(st, secs, 20, func(t: float, a: float, _p: Vector3) -> Color:
			if t < 0.15 or t > 0.9:
				return suit  # piping
			if sin(a) > 0.82:  # open front shows the suit
				return _neo(suit)
			return BLACK, Transform3D(UP, Vector3.ZERO))
		# Side pockets with flaps and buckles.
		for sx in [-1.0, 1.0]:
			MeshLib.box_into(hd, Vector3(sx * 0.255, 0.07, -0.04), Vector3(0.035, 0.07, 0.09), RUBBER)
			MeshLib.box_into(hd, Vector3(sx * 0.262, 0.13, -0.04), Vector3(0.033, 0.018, 0.095), suit.darkened(0.3))
			MeshLib.box_into(hd, Vector3(sx * 0.292, 0.1, -0.04), Vector3(0.006, 0.02, 0.025), STEEL)
			# Shoulder straps over the collar bone.
			var pts := [Vector3(sx * 0.13, 0.2, -0.17), Vector3(sx * 0.15, 0.36, -0.15),
					Vector3(sx * 0.16, 0.47, -0.04), Vector3(sx * 0.15, 0.46, 0.1), Vector3(sx * 0.13, 0.36, 0.17)]
			MeshLib.tube_into(st, pts, [0.025, 0.028, 0.028, 0.028, 0.025], 6, BLACK, BLACK, false)
			MeshLib.box_into(hd, Vector3(sx * 0.14, 0.31, -0.165), Vector3(0.022, 0.02, 0.012), STEEL)
		# Chest strap with buckle.
		MeshLib.box_into(hd, Vector3(0, 0.25, -0.18), Vector3(0.14, 0.012, 0.01), BLACK)
		MeshLib.box_into(hd, Vector3(0, 0.25, -0.188), Vector3(0.03, 0.022, 0.01), STEEL)
		# Inflator hose: left shoulder down to the chest, with the mouthpiece.
		var hose := [Vector3(-0.17, 0.46, -0.02), Vector3(-0.2, 0.46, -0.14), Vector3(-0.19, 0.36, -0.2),
				Vector3(-0.17, 0.22, -0.21), Vector3(-0.15, 0.14, -0.2)]
		MeshLib.tube_into(st, hose, [0.018, 0.018, 0.018, 0.018, 0.018], 6, RUBBER, RUBBER, false)
		MeshLib.box_into(hd, Vector3(-0.15, 0.1, -0.2), Vector3(0.022, 0.04, 0.022), RUBBER)
		MeshLib.sphere_into(st, Vector3(-0.15, 0.115, -0.226), Vector3(0.012, 0.012, 0.008), suit, 6, 3)
		# Weight belt with lead blocks and a steel buckle.
		MeshLib.loft_into(st, [[-0.2, 0.0, 0.222, 0.168], [-0.14, 0.0, 0.222, 0.168]], 20,
				func(_t: float, _a: float, _p: Vector3) -> Color: return BLACK, Transform3D(UP, Vector3.ZERO))
		MeshLib.box_into(hd, Vector3(0, -0.17, -0.172), Vector3(0.05, 0.035, 0.008), STEEL)
		for a in [0.9, 1.6, 2.3, -0.9, -1.6, -2.3]:
			var p := Vector3(sin(a) * 0.225, -0.17, -cos(a) * 0.172)
			MeshLib.box_into(hd, p, Vector3(0.035, 0.03, 0.018), Color(0.32, 0.33, 0.36), Basis(Vector3.UP, -a))
		return _done(st, hd))


## Tank (behind the back, centred at the origin of the returned mesh),
## valve, first stage and the hoses to the mouth, octopus and gauge.
static func tank(suit: Color) -> Mesh:
	return MeshLib.cached(_key("tank", suit), func() -> Mesh:
		var st := MeshLib.begin()
		var hd := MeshLib.begin()
		var tz := 0.3
		var secs := [[-0.36, 0.0, 0.07, 0.07], [-0.345, 0.0, 0.12, 0.12], [-0.31, 0.0, 0.135, 0.135],
				[0.2, 0.0, 0.135, 0.135], [0.27, 0.0, 0.115, 0.115], [0.31, 0.0, 0.07, 0.07], [0.33, 0.0, 0.04, 0.04]]
		MeshLib.loft_into(st, secs, 18, func(_t: float, _a: float, p: Vector3) -> Color:
			var h := p.z
			if absf(h - 0.05) < 0.03 or absf(h + 0.2) < 0.03:
				return BLACK  # cam bands
			if absf(h - 0.15) < 0.02 and sin(_a) > 0.2:
				return Color(0.95, 0.95, 0.92)  # label strip
			return TANK, Transform3D(UP, Vector3(0, 0.18, tz)))
		# Valve and knob.
		MeshLib.tube_into(st, [Vector3(0, 0.5, tz), Vector3(0, 0.6, tz)], [0.03, 0.03], 8, STEEL, STEEL, true)
		MeshLib.tube_into(st, [Vector3(-0.07, 0.58, tz), Vector3(0.07, 0.58, tz)], [0.018, 0.018], 6, STEEL, STEEL, true)
		MeshLib.sphere_into(st, Vector3(0.09, 0.58, tz), Vector3(0.035, 0.035, 0.012), BLACK, 8, 4)
		MeshLib.sphere_into(st, Vector3(0, 0.63, tz - 0.02), Vector3(0.045, 0.035, 0.04), STEEL, 8, 4)
		# Primary hose over the right shoulder to the mouth.
		var prim := [Vector3(0.03, 0.64, tz - 0.04), Vector3(0.12, 0.7, tz - 0.1), Vector3(0.2, 0.66, 0.05),
				Vector3(0.18, 0.58, -0.12), Vector3(0.08, 0.54, -0.22)]
		MeshLib.tube_into(st, prim, [0.02, 0.02, 0.02, 0.02, 0.02], 6, BLACK, BLACK, false)
		# Octopus (spare regulator) on a yellow hose, clipped to the chest.
		var octo := [Vector3(0.05, 0.62, tz - 0.02), Vector3(0.23, 0.55, 0.12), Vector3(0.25, 0.34, -0.06),
				Vector3(0.14, 0.22, -0.21)]
		MeshLib.tube_into(st, octo, [0.017, 0.017, 0.017, 0.017], 6, TANK, TANK, false)
		MeshLib.sphere_into(st, Vector3(0.12, 0.19, -0.23), Vector3(0.045, 0.045, 0.03), TANK, 10, 5)
		MeshLib.sphere_into(st, Vector3(0.12, 0.19, -0.26), Vector3(0.028, 0.028, 0.01), RUBBER, 8, 3)
		# Pressure gauge console on the left hip.
		var spg := [Vector3(-0.04, 0.62, tz - 0.02), Vector3(-0.24, 0.5, 0.14), Vector3(-0.27, 0.15, 0.05),
				Vector3(-0.24, -0.02, -0.12)]
		MeshLib.tube_into(st, spg, [0.017, 0.017, 0.017, 0.017], 6, BLACK, BLACK, false)
		MeshLib.sphere_into(st, Vector3(-0.23, -0.05, -0.17), Vector3(0.05, 0.05, 0.022), RUBBER, 10, 4)
		MeshLib.sphere_into(st, Vector3(-0.23, -0.05, -0.19), Vector3(0.04, 0.04, 0.006), Color(0.92, 0.95, 0.9), 10, 3)
		MeshLib.box_into(hd, Vector3(-0.23, -0.04, -0.197), Vector3(0.003, 0.025, 0.002), Color(0.9, 0.15, 0.1),
				Basis(Vector3.BACK, 0.7))
		return _done(st, hd))


# ---------------------------------------------------------------- head

## Hood, face with eyes, full-face mask frame and regulator (no glass).
static func head(suit: Color) -> Mesh:
	return MeshLib.cached(_key("head", suit), func() -> Mesh:
		var st := MeshLib.begin()
		var hd := MeshLib.begin()
		# Neoprene hood with a suit-coloured crest.
		var secs := [[-0.2, 0.01, 0.1, 0.1], [-0.15, 0.0, 0.14, 0.15], [-0.05, 0.0, 0.195, 0.2],
				[0.06, 0.0, 0.205, 0.205], [0.15, 0.0, 0.17, 0.17], [0.2, 0.0, 0.1, 0.1], [0.22, 0.0, 0.03, 0.03]]
		MeshLib.loft_into(st, secs, 20, func(t: float, a: float, _p: Vector3) -> Color:
			if absf(cos(a)) < 0.14 and t > 0.4:
				return suit.darkened(0.15)
			return BLACK, Transform3D(UP, Vector3.ZERO))
		# Face behind the glass: skin, eyes, brows.
		MeshLib.sphere_into(st, Vector3(0, 0.02, -0.12), Vector3(0.13, 0.13, 0.1), SKIN, 12, 6)
		for sx in [-1.0, 1.0]:
			MeshLib.sphere_into(st, Vector3(sx * 0.048, 0.04, -0.21), Vector3(0.026, 0.03, 0.012), Color(0.97, 0.97, 0.97), 8, 4)
			MeshLib.sphere_into(st, Vector3(sx * 0.046, 0.038, -0.222), Vector3(0.013, 0.016, 0.008), Color(0.06, 0.05, 0.05), 8, 4)
			MeshLib.box_into(hd, Vector3(sx * 0.05, 0.085, -0.205), Vector3(0.022, 0.006, 0.006), Color(0.3, 0.2, 0.12),
					Basis(Vector3.BACK, sx * -0.15))
		# Mask frame: rounded ring around the glass.
		var ring := []
		var radii := []
		for i in 25:
			var a := TAU * i / 24.0
			ring.append(Vector3(cos(a) * 0.125, 0.03 + sin(a) * 0.14, -0.215))
			radii.append(0.022)
		MeshLib.tube_into(st, ring, radii, 6, suit.darkened(0.25), suit.darkened(0.25), false)
		# Head strap and buckles.
		var strap := []
		var sr := []
		for i in 17:
			var a := lerpf(-0.6, PI + 0.6, i / 16.0)
			strap.append(Vector3(cos(a) * 0.2, 0.05, sin(a) * 0.2))
			sr.append(0.012)
		MeshLib.tube_into(st, strap, sr, 5, RUBBER, RUBBER, false)
		for sx in [-1.0, 1.0]:
			MeshLib.box_into(hd, Vector3(sx * 0.165, 0.05, -0.13), Vector3(0.012, 0.022, 0.02), STEEL)
		# Regulator second stage with purge button, below the glass.
		MeshLib.sphere_into(st, Vector3(0, -0.12, -0.225), Vector3(0.06, 0.05, 0.05), RUBBER, 10, 5)
		MeshLib.sphere_into(st, Vector3(0, -0.12, -0.27), Vector3(0.035, 0.035, 0.012), suit, 10, 4)
		for k in 3:
			MeshLib.box_into(hd, Vector3(0, -0.145 - k * 0.016, -0.23), Vector3(0.05 - k * 0.012, 0.004, 0.03), BLACK)
		return _done(st, hd))


# ---------------------------------------------------------------- limbs

## Smooth-shaded organic parts plus flat-shaded hard parts in one mesh.
static func _done(st: SurfaceTool, hd: SurfaceTool) -> ArrayMesh:
	var mesh := MeshLib.finish(st, true)
	hd.generate_normals()
	hd.commit(mesh)
	return mesh


static func _limb(st: SurfaceTool, secs: Array, segs: int, fn: Callable, origin: Vector3 = Vector3.ZERO) -> void:
	MeshLib.loft_into(st, secs, segs, fn, Transform3D(DOWN, origin))


static func thigh(suit: Color, side: float) -> Mesh:
	return MeshLib.cached(_key("thigh", suit, side), func() -> Mesh:
		var st := MeshLib.begin()
		var hd := MeshLib.begin()
		var dark := suit  # colour panels
		var base := _neo(suit)  # charcoal neoprene, a hint of the colour
		_limb(st, [[-0.04, 0.0, 0.09, 0.09], [0.02, 0.0, 0.11, 0.115], [0.14, 0.0, 0.112, 0.115],
				[0.3, 0.0, 0.088, 0.093], [0.42, 0.0, 0.074, 0.078]], 14,
				func(t: float, a: float, _p: Vector3) -> Color:
					var ca := cos(a) * side
					if ca > 0.8:
						return dark  # outer stretch panel
					if absf(ca - 0.8) < 0.07 or absf(cos(a + 0.4)) < 0.05:
						return suit.darkened(0.6)  # stitched seams
					if t > 0.82 and sin(a) < -0.3:
						return base.lightened(0.08)  # knee flex zone
					return base)
		# Thigh pocket on the outer left leg.
		if side < 0.0:
			MeshLib.box_into(hd, Vector3(-0.112, -0.16, 0.0), Vector3(0.012, 0.07, 0.05), dark)
			MeshLib.box_into(hd, Vector3(-0.118, -0.105, 0.0), Vector3(0.01, 0.014, 0.052), BLACK)
		if side > 0.0:  # dive knife strapped to the outer right thigh
			var kp := Vector3(0.105, -0.24, 0.0)
			MeshLib.box_into(hd, kp, Vector3(0.012, 0.08, 0.025), BLACK)
			MeshLib.box_into(hd, kp + Vector3(0.002, 0.1, 0), Vector3(0.014, 0.03, 0.02), Color(1.0, 0.5, 0.1))
			for dy in [-0.06, 0.04]:
				_limb(st, [[dy - 0.012, 0.0, 0.096, 0.1], [dy + 0.012, 0.0, 0.096, 0.1]], 14,
						func(_t: float, _a: float, _p: Vector3) -> Color: return BLACK, Vector3(0, -0.24, 0))
		return _done(st, hd))


static func shin(suit: Color) -> Mesh:
	return MeshLib.cached(_key("shin", suit), func() -> Mesh:
		var st := MeshLib.begin()
		var dark := suit  # colour panels
		var base := _neo(suit)  # charcoal neoprene, a hint of the colour
		_limb(st, [[-0.05, 0.0, 0.075, 0.075], [0.0, 0.0, 0.085, 0.09], [0.07, 0.015, 0.086, 0.1],
				[0.22, 0.01, 0.07, 0.08], [0.34, 0.0, 0.056, 0.06], [0.38, 0.0, 0.052, 0.055]], 14,
				func(t: float, a: float, _p: Vector3) -> Color:
					if t < 0.3 and sin(a) < -0.5:
						if absf(sin(a) + 0.82) < 0.05 or absf(t - 0.15) < 0.02:
							return Color(0.06, 0.06, 0.07)  # pad seam / tread
						return Color(0.12, 0.12, 0.14)  # knee pad
					if absf(cos(a)) < 0.06:
						return suit.darkened(0.6)  # side seam
					if t > 0.85:
						return dark
					return base)
		return MeshLib.finish(st))


## Bootie, foot pocket and a split-free blade fin with side rails.
static func fin(suit: Color) -> Mesh:
	return MeshLib.cached(_key("fin", suit), func() -> Mesh:
		var st := MeshLib.begin()
		var hd := MeshLib.begin()
		var blade := suit.darkened(0.2)
		var tip := Color(1.0, 0.85, 0.2)
		# Bootie (heel at +Z, toes at -Z).
		MeshLib.loft_into(st, [[-0.07, 0.0, 0.055, 0.06], [-0.02, -0.01, 0.065, 0.065], [0.08, -0.03, 0.065, 0.045],
				[0.17, -0.035, 0.06, 0.035], [0.21, -0.035, 0.04, 0.025]], 12,
				func(_t: float, _a: float, _p: Vector3) -> Color: return BLACK,
				Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 0.02)))
		# Foot pocket.
		MeshLib.loft_into(st, [[0.04, -0.04, 0.075, 0.045], [0.22, -0.05, 0.072, 0.035], [0.3, -0.055, 0.05, 0.022]], 12,
				func(_t: float, _a: float, _p: Vector3) -> Color: return RUBBER,
				Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 0.02)))
		# Blade (double sided) with a colour gradient to the tip.
		var y := -0.075
		var outline := [Vector3(0, y, -0.2), Vector3(-0.08, y, -0.22), Vector3(-0.13, y, -0.42),
				Vector3(-0.165, y - 0.01, -0.7), Vector3(-0.12, y - 0.012, -0.78), Vector3(-0.05, y - 0.012, -0.75),
				Vector3(0, y - 0.012, -0.72), Vector3(0.05, y - 0.012, -0.75), Vector3(0.12, y - 0.012, -0.78),
				Vector3(0.165, y - 0.01, -0.7), Vector3(0.13, y, -0.42), Vector3(0.08, y, -0.22)]
		MeshLib.fin_into(hd, outline, blade, tip)
		# Side rails and a centre rib.
		for sx in [-1.0, 1.0]:
			MeshLib.tube_into(st, [Vector3(sx * 0.075, y + 0.005, -0.2), Vector3(sx * 0.13, y + 0.004, -0.42),
					Vector3(sx * 0.163, y - 0.006, -0.7)], [0.016, 0.013, 0.009], 6, RUBBER, blade, true)
		MeshLib.tube_into(st, [Vector3(0, y + 0.004, -0.25), Vector3(0, y - 0.004, -0.6)], [0.008, 0.005], 5, RUBBER, blade, true)
		return _done(st, hd))


static func upper_arm(suit: Color, side: float) -> Mesh:
	return MeshLib.cached(_key("uarm", suit, side), func() -> Mesh:
		var st := MeshLib.begin()
		var dark := suit  # colour panels
		var base := _neo(suit)  # charcoal neoprene, a hint of the colour
		_limb(st, [[-0.06, 0.0, 0.07, 0.07], [0.0, 0.0, 0.088, 0.088], [0.08, 0.0, 0.082, 0.08],
				[0.24, 0.0, 0.068, 0.066], [0.31, 0.0, 0.062, 0.06]], 14,
				func(_t: float, a: float, _p: Vector3) -> Color:
					if cos(a) * side > 0.8:
						return dark
					return base)
		return MeshLib.finish(st))


static func forearm(suit: Color, side: float, gear: bool, hand := true) -> Mesh:
	return MeshLib.cached(_key("farm", suit, "%s%s%s" % [side, gear, hand]), func() -> Mesh:
		var st := MeshLib.begin()
		var dark := suit  # colour panels
		var base := _neo(suit)  # charcoal neoprene, a hint of the colour
		_limb(st, [[-0.04, 0.0, 0.058, 0.058], [0.02, 0.0, 0.064, 0.062], [0.1, 0.0, 0.064, 0.058],
				[0.22, 0.0, 0.05, 0.046], [0.27, 0.0, 0.046, 0.042]], 14,
				func(t: float, a: float, _p: Vector3) -> Color:
					if t > 0.8:
						return dark  # cuff seal
					if cos(a) * side > 0.8:
						return dark
					return base)
		if hand:
			glove_into(st, Vector3(0, -0.29, 0), side, suit)
		if gear:  # dive computer strap on the wrist
			_limb(st, [[0.21, 0.0, 0.054, 0.05], [0.235, 0.0, 0.052, 0.048]], 12,
					func(_t: float, _a: float, _p: Vector3) -> Color: return BLACK)
		return MeshLib.finish(st))


## Glove: palm, four curled fingers and a thumb. Palm faces the body (-side X).
static func glove_into(st: SurfaceTool, at: Vector3, side: float, suit: Color, xf: Transform3D = Transform3D.IDENTITY) -> void:
	var g := Color(0.13, 0.135, 0.15)
	var back := suit.darkened(0.3)
	MeshLib.sphere_into(st, xf * (at + Vector3(0, -0.035, 0)), (xf.basis * Vector3(0.028, 0.05, 0.048)).abs(), g, 10, 6)
	MeshLib.sphere_into(st, xf * (at + Vector3(side * 0.022, -0.035, 0)), (xf.basis * Vector3(0.01, 0.022, 0.026)).abs(), back, 8, 4)
	for f in 4:
		var z := -0.03 + f * 0.02
		var l: float = [0.055, 0.062, 0.058, 0.046][f]
		var base := at + Vector3(0, -0.075, z)
		var pts := [base, base + Vector3(-side * 0.008, -l * 0.55, 0), base + Vector3(-side * 0.025, -l, 0)]
		var tp := []
		for p in pts:
			tp.append(xf * p)
		MeshLib.tube_into(st, tp, [0.012, 0.011, 0.0095], 6, g, g, true)
	var tb := at + Vector3(-side * 0.012, -0.03, -0.045)
	var tpts := [xf * tb, xf * (tb + Vector3(-side * 0.012, -0.025, -0.02)), xf * (tb + Vector3(-side * 0.02, -0.05, -0.018))]
	MeshLib.tube_into(st, tpts, [0.013, 0.012, 0.01], 6, g, g, true)


## Wrist torch body (left forearm).
static func torch() -> Mesh:
	return MeshLib.cached("diver|torch", func() -> Mesh:
		var st := MeshLib.begin()
		MeshLib.loft_into(st, [[0.0, 0.0, 0.03, 0.03], [0.02, 0.0, 0.034, 0.034], [0.16, 0.0, 0.034, 0.034],
				[0.18, 0.0, 0.042, 0.042], [0.22, 0.0, 0.042, 0.042]], 12,
				func(t: float, _a: float, _p: Vector3) -> Color:
					if t > 0.7:
						return BLACK
					return Color(0.3, 0.32, 0.36), Transform3D(DOWN, Vector3.ZERO))
		for dy in [0.05, 0.13]:
			MeshLib.loft_into(st, [[dy - 0.01, 0.0, 0.037, 0.037], [dy + 0.01, 0.0, 0.037, 0.037]], 12,
					func(_t: float, _a: float, _p: Vector3) -> Color: return RUBBER, Transform3D(DOWN, Vector3.ZERO))
		return MeshLib.finish(st))


## Stand-alone glove mesh (first-person hands). Palm faces -Z, back +Z.
## A glove on its own, wrist at the origin, for rigs that turn the hand.
static func wrist_glove(suit: Color, side: float) -> Mesh:
	return MeshLib.cached(_key("wglove", suit, side), func() -> Mesh:
		var st := MeshLib.begin()
		glove_into(st, Vector3.ZERO, side, suit)
		return MeshLib.finish(st))


static func glove(suit: Color, side: float) -> Mesh:
	return MeshLib.cached(_key("glove", suit, side), func() -> Mesh:
		var st := MeshLib.begin()
		var xf := Transform3D(Basis(Vector3.UP, side * -PI / 2), Vector3.ZERO)
		glove_into(st, Vector3.ZERO, side, suit, xf)
		MeshLib.loft_into(st, [[-0.02, 0.0, 0.04, 0.04], [0.015, 0.0, 0.042, 0.042]], 12,
				func(_t: float, _a: float, _p: Vector3) -> Color: return suit.darkened(0.5), Transform3D(DOWN, Vector3.ZERO))
		return MeshLib.finish(st))


## First-person arm segment centred on its middle, +Y toward the joint above.
static func fp_segment(suit: Color, length: float, r0: float, r1: float, cuff: bool) -> Mesh:
	return MeshLib.cached(_key("fpseg", suit, "%s%s" % [length, cuff]), func() -> Mesh:
		var st := MeshLib.begin()
		var dark := suit  # colour panels
		var base := _neo(suit)  # charcoal neoprene, a hint of the colour
		var h := length * 0.5
		var secs := [[-0.04, 0.0, r0 * 0.8, r0 * 0.8], [0.0, 0.0, r0, r0], [length * 0.35, 0.0, lerpf(r0, r1, 0.3) * 1.04, lerpf(r0, r1, 0.3)],
				[length, 0.0, r1, r1], [length + 0.03, 0.0, r1 * 0.9, r1 * 0.9]]
		MeshLib.loft_into(st, secs, 16, func(t: float, a: float, _p: Vector3) -> Color:
			if cuff and t > 0.82:
				return dark
			if absf(cos(a)) > 0.85:
				return dark  # side seam panels
			return base, Transform3D(DOWN, Vector3(0, h, 0)))
		return MeshLib.finish(st))
