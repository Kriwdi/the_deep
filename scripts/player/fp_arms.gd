class_name FPArms
extends Node3D
## First-person arms, attached to the camera. Hands follow stroke paths and
## the elbows are solved with two-bone IK, so the arms always stay connected.
## The left wrist carries the torch and a dive computer that shows depth and
## oxygen (GDD 13: stats shown on the diver's gear).

const L_UPPER := 0.3
const L_FORE := 0.3

var suit_color := Color(0.2, 0.6, 1.0)
var swim := 0.0
var surface := 0.0
var walk := 0.0
var move := 0.0
var flashlight_on := false
var depth := 0.0
var oxygen := 100.0
var back := 0.0  # swimming backwards: palms push water forward
## The item in the right hand ("" = empty hand), and the one being used.
var held_kind := ""
var charge := -1.0  # 0..1 while winding up a throw (Diver.throw_power), -1 otherwise
var scooting := false  # the scooter's motor is running
var _shown_kind := ""
var _held: Node3D
var _draw := 0.0  # 0 = hand down out of view, 1 = item held up
var _use_kind := ""
var _use_t := 0.0
var _use_dur := 1.0
## How big each item looks in the hand.
const SCOOTER_AT := Vector3(0.0, -0.4, -0.78)
const HELD_SCALE := {"scooter": 1.0, "oxygen": 0.7, "battery": 0.7, "warmth": 0.8, "medkit": 0.5, "flare": 0.75,
		"cell": 0.6, "coin": 0.9, "pearl": 0.8, "relic": 0.45, "chemlight": 0.9, "stim": 0.9, "seeker": 0.85, "lootbag": 0.5}

var _ph := 0.0
var _stroke := 0.0  # same cycle as DiverRig.stroke_pose
var _stroke_on := 0.0
var _poke := 0.0
var _climb := -1.0  # climbing out onto a ledge: 0..1 over CLIMB_TIME, else < 0
const CLIMB_TIME := 0.9
var _upper: Array[MeshInstance3D] = []
var _fore: Array[MeshInstance3D] = []
var _hand: Array[Node3D] = []
var _hand_pos: Array[Vector3] = [Vector3(-0.2, -0.35, -0.4), Vector3(0.2, -0.35, -0.4)]
var _fingers: Array = [[], []]  # per hand: 4 x [proximal pivot, distal pivot]
var _thumb: Array = [null, null]  # per hand: [base pivot, tip pivot]
var _curl: Array[float] = [0.3, 0.3]
var _roll: Array[float] = [0.0, 0.0]
var _pitch: Array[float] = [0.0, 0.0]
var _point := 0.0  # index finger out (pressing, poking)
var _wake: Array[GPUParticles3D] = []
var _prev_hand: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _hand_vel: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## Hands hang on springs (slightly under-damped, slowed by the water): they
## lag behind a sudden move, overshoot a touch and settle.
const SPRING := 110.0
const SPRING_DAMP := 0.78  # share of critical damping
var _sway := Vector3.ZERO      # look-turn lag (camera space)
var _sway_vel := Vector3.ZERO
var _last_basis := Basis.IDENTITY
var _have_basis := false
## Reaching for something: the right hand goes out to it, closes round it
## and draws back. World point; `_reach_t` runs 0..1 over REACH_TIME.
var _reach_at := Vector3.ZERO
var _reach_t := -1.0
const REACH_TIME := 0.62
## Forward surge of the head with the stroke (read by the diver's camera).
var surge := 0.0
var _screen: Label3D
var _torch_glow: MeshInstance3D
var torch_tip: Node3D


func _ready() -> void:
	var m := DiverParts.material()
	var black := BuildKit.smooth(Color(0.09, 0.1, 0.12))
	var grey := BuildKit.smooth(Color(0.3, 0.32, 0.36))
	for i in 2:
		var side := float(i * 2 - 1)
		_upper.append(BuildKit.mesh(self, DiverParts.fp_segment(suit_color, L_UPPER, 0.052, 0.045, false), Vector3.ZERO, m))
		_fore.append(BuildKit.mesh(self, DiverParts.fp_segment(suit_color, L_FORE, 0.046, 0.036, true), Vector3.ZERO, m))
		var hand := Node3D.new()
		add_child(hand)
		_build_hand(hand, i, m)
		_hand.append(hand)
		var wake := _make_wake()
		add_child(wake)
		_wake.append(wake)
	# Left wrist: torch (on the outside) and dive computer (on top).
	var lh := _hand[0]
	BuildKit.mesh(lh, BuildKit.cylinder(0.024, 0.026, 0.11, 12), Vector3(-0.055, 0.07, 0), grey)
	BuildKit.mesh(lh, BuildKit.cylinder(0.03, 0.026, 0.04, 12), Vector3(-0.055, -0.005, 0), black)
	for by in [0.04, 0.1]:
		BuildKit.mesh(lh, BuildKit.cylinder(0.028, 0.028, 0.012, 12), Vector3(-0.055, by, 0), black)
	_torch_glow = BuildKit.mesh(lh, BuildKit.cylinder(0.025, 0.025, 0.008, 12), Vector3(-0.055, -0.027, 0),
			BuildKit.smooth(Color(1.0, 0.95, 0.75), 6.0))
	torch_tip = Node3D.new()
	torch_tip.position = Vector3(-0.055, -0.04, 0)
	lh.add_child(torch_tip)
	var comp := BoxMesh.new()
	comp.size = Vector3(0.075, 0.075, 0.02)
	BuildKit.mesh(lh, comp, Vector3(0, 0.08, 0.05), black)
	var glass := BoxMesh.new()
	glass.size = Vector3(0.062, 0.062, 0.004)
	BuildKit.mesh(lh, glass, Vector3(0, 0.08, 0.061), BuildKit.smooth(Color(0.03, 0.12, 0.1), 0.3))
	_screen = Label3D.new()
	_screen.pixel_size = 0.00045
	_screen.font_size = 32
	_screen.outline_size = 0
	_screen.modulate = Color(0.45, 1.0, 0.8)
	_screen.position = Vector3(0, 0.08, 0.064)
	_screen.rotation = Vector3(0, PI, PI)  # face the camera, upright
	lh.add_child(_screen)


## A glove with jointed fingers (camera-space hand: fingers along -Y,
## spread along X, palm towards -Z, back of the hand +Z), 1.45x life size
## like the old one-piece glove so it reads at arm's length.
func _build_hand(hand: Node3D, i: int, m: Material) -> void:
	var side := float(i * 2 - 1)
	var sc := 1.45
	var rubber := Color(0.13, 0.135, 0.15)
	var back := suit_color.darkened(0.6)
	var root := Node3D.new()
	root.scale = Vector3.ONE * sc
	hand.add_child(root)
	var palm := MeshLib.cached("fp|palm|%s" % suit_color.to_html(), func() -> Mesh:
		var st := MeshLib.begin()
		MeshLib.sphere_into(st, Vector3(0, -0.038, 0), Vector3(0.046, 0.05, 0.024), rubber, 12, 6)
		MeshLib.sphere_into(st, Vector3(0, -0.04, 0.014), Vector3(0.03, 0.034, 0.012), back, 16, 6)
		MeshLib.loft_into(st, [[-0.02, 0.0, 0.04, 0.034], [0.015, 0.0, 0.042, 0.036]], 12,
				func(_t: float, _a: float, _p: Vector3) -> Color: return suit_color.darkened(0.5), Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO))
		return MeshLib.finish(st))
	BuildKit.mesh(root, palm, Vector3.ZERO, m)
	var lens: Array = [0.05, 0.057, 0.053, 0.042]  # index .. little
	for f in 4:
		var x: float = side * (0.03 - f * 0.02)
		var l: float = lens[f]
		var prox := Node3D.new()
		prox.position = Vector3(x, -0.078, -0.004)
		root.add_child(prox)
		BuildKit.mesh(prox, _phalanx(l * 0.55, 0.0115), Vector3.ZERO, m)
		var dist := Node3D.new()
		dist.position = Vector3(0, -l * 0.55, 0)
		prox.add_child(dist)
		BuildKit.mesh(dist, _phalanx(l * 0.45, 0.0102), Vector3.ZERO, m)
		_fingers[i].append([prox, dist])
	var tb := Node3D.new()
	tb.position = Vector3(side * 0.04, -0.03, -0.014)
	tb.rotation = Vector3(0.3, 0, side * 0.6)
	root.add_child(tb)
	BuildKit.mesh(tb, _phalanx(0.03, 0.0125), Vector3.ZERO, m)
	var tt := Node3D.new()
	tt.position = Vector3(0, -0.03, 0)
	tb.add_child(tt)
	BuildKit.mesh(tt, _phalanx(0.026, 0.011), Vector3.ZERO, m)
	_thumb[i] = [tb, tt]


## One finger bone: a rounded tube from the joint down along -Y.
static func _phalanx(l: float, r: float) -> Mesh:
	return MeshLib.cached("fp|phal|%.4f|%.4f" % [l, r], func() -> Mesh:
		var st := MeshLib.begin()
		var g := Color(0.13, 0.135, 0.15)
		MeshLib.tube_into(st, [Vector3(0, 0.004, 0), Vector3(0, -l * 0.5, 0), Vector3(0, -l, 0)], [r, r * 0.97, r * 0.9], 6, g, g, true)
		MeshLib.sphere_into(st, Vector3(0, 0.0, 0), Vector3(r, r, r) * 1.05, g, 6, 3)
		return MeshLib.finish(st))


## Small bubbles shed by a hand sweeping fast through the water.
func _make_wake() -> GPUParticles3D:
	var b := GPUParticles3D.new()
	b.amount = 16
	b.lifetime = 1.4
	b.randomness = 0.5
	b.emitting = false
	b.local_coords = false
	b.visibility_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 5, 4))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.06
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 70.0
	pm.initial_velocity_min = 0.05
	pm.initial_velocity_max = 0.25
	pm.gravity = Vector3(0, 1.2, 0)
	pm.damping_min = 1.0
	pm.damping_max = 2.0
	pm.scale_min = 0.3
	pm.scale_max = 1.0
	b.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.022, 0.022)
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/bubble.gdshader")
	q.material = sm
	b.draw_pass_1 = q
	return b


## Wrist roll and flex, finger curl for hand i this frame (targets).
func _hand_pose(i: int) -> Vector3:
	var side := float(i * 2 - 1)
	var p := _stroke
	# Breaststroke: palms turn out and tip down to catch the water, sweep
	# in under the chin, then come together flat for the shoot forward.
	var roll := 0.0
	var pitch := 0.0
	var curl := 0.18
	if p < 0.42:
		var k := sin(clampf(p / 0.42, 0.0, 1.0) * PI * 0.5)
		roll = -side * 0.85 * k
		pitch = 0.45 * k
		curl = 0.28
	elif p < 0.53:
		var k2 := (p - 0.42) / 0.11
		roll = lerpf(-side * 0.85, side * 0.7, smoothstep(0.0, 1.0, k2))
		pitch = lerpf(0.45, 0.3, k2)
		curl = 0.35
	elif p < 0.64:
		var k3 := (p - 0.53) / 0.11
		roll = lerpf(side * 0.7, side * 0.25, smoothstep(0.0, 1.0, k3))
		pitch = lerpf(0.3, 0.1, k3)
		curl = 0.12
	else:
		roll = side * 0.25 * (1.0 - (p - 0.64) / 0.36)
		pitch = 0.1
		curl = 0.15
	var swim_pose := Vector3(roll * _stroke_on, pitch * _stroke_on, lerpf(0.4, curl, _stroke_on))
	# Backwards: palms face forward and push.
	swim_pose = swim_pose.lerp(Vector3(-side * 0.3, -0.9, 0.2), back)
	# Sculling at the surface: palms rock side to side in a figure of eight.
	var scull := Vector3(side * 0.6 * sin(_ph * 1.3 + PI * i), 0.15 * cos(_ph * 2.6), 0.45)
	var walk_pose := Vector3(0.0, 0.2, 0.75 + 0.1 * sin(_ph * 0.7 + i))
	var pose := walk_pose.lerp(scull, surface).lerp(swim_pose, swim)
	if i == 0 and flashlight_on:
		pose = pose.lerp(Vector3(0.0, 0.1, 0.55), 0.85)
	if i == 1 and (_shown_kind != "" or held_kind != ""):
		pose = pose.lerp(Vector3(0.0, 0.25, 1.15), 0.9)  # a grip round the item
	if _shown_kind == "scooter":
		pose = Vector3(0.0, 0.15, 1.05)  # both fists round the handle bar
	if _use_kind != "" and i == 1:
		pose.z = 1.15
	return pose


static func _ik_elbow(s: Vector3, h: Vector3, pole: Vector3) -> Vector3:
	var d := h - s
	var dist := clampf(d.length(), 0.05, L_UPPER + L_FORE - 0.002)
	var dir := d.normalized()
	var ca := (L_UPPER * L_UPPER + dist * dist - L_FORE * L_FORE) / (2.0 * L_UPPER * dist)
	var along := L_UPPER * ca
	var perp := sqrt(maxf(0.0, L_UPPER * L_UPPER - along * along))
	var pp := (pole - dir * pole.dot(dir)).normalized()
	return s + dir * along + pp * perp


static func _segment_basis(a: Vector3, b: Vector3, up_hint: Vector3) -> Basis:
	var y := (a - b).normalized()  # local +Y points back toward the joint above
	var x := up_hint.cross(y)
	if x.length() < 0.01:
		x = Vector3.RIGHT
	x = x.normalized()
	return Basis(x, y, x.cross(y).normalized() * -1.0).orthonormalized()


func poke() -> void:
	_poke = 0.35


## Reach out and take hold of something at the world point `at` (a crate
## lid, a lever, an item): the right hand opens, goes to it (no further
## than the arm allows), grips and pulls back.
func reach(at: Vector3) -> void:
	_reach_at = at
	_reach_t = 0.0


## Where the right palm is, in world space (items fly into it).
func grip_point() -> Vector3:
	return _hand[1].global_transform * Vector3(0, -0.02, -0.06)


func _reach_target(t: Vector3) -> Vector3:
	var local := to_local(_reach_at)
	var shoulder := Vector3(0.25, -0.38, 0.02)
	var off := local - shoulder
	# Keep it in front and within the arm's reach.
	off.z = minf(off.z, -0.25)
	off = off.limit_length(0.62)
	var grab := shoulder + off
	grab.x = clampf(grab.x, -0.1, 0.42)
	grab.y = clampf(grab.y, -0.5, -0.05)
	var r := _reach_t
	if r < 0.42:
		return t.lerp(grab, smoothstep(0.0, 1.0, r / 0.42))
	elif r < 0.58:
		# The grip: a small tug back as the fingers close.
		var k := (r - 0.42) / 0.16
		return grab + Vector3(0, -0.01, 0.025) * sin(k * PI * 0.5)
	var k2 := smoothstep(0.0, 1.0, (r - 0.58) / 0.42)
	return (grab + Vector3(0, -0.01, 0.025)).lerp(t, k2)


## Climbing out of the water: both palms slap down on the ledge ahead and
## press the body up over it.
func climb() -> void:
	_climb = 0.0


func play_use(kind: String, dur: float) -> void:
	_use_kind = kind
	_use_t = 0.0
	_use_dur = maxf(dur, 0.1)


const WIND := Vector3(0.36, -0.08, -0.42)  # right hand cocked back by the shoulder, still in view
const AIM := Vector3(-0.12, -0.18, -0.58)  # left hand out ahead, aiming


## Keyframed right-hand path for using an item (camera space), and the left
## hand where both are needed. u runs 0..1 over the use.
func _use_target(i: int, u: float) -> Vector3:
	var side := float(i * 2 - 1)
	var rest := Vector3(side * 0.2, -0.3, -0.42)
	var keys: Array = []
	match _use_kind:
		"oxygen":
			# Bring the canister up to the regulator, purge, lower it.
			keys = [[0.0, rest], [0.35, Vector3(0.03, -0.14, -0.26)], [0.75, Vector3(0.02, -0.13, -0.25)], [1.0, rest]]
			if i == 0:
				keys = [[0.0, rest], [0.35, Vector3(-0.08, -0.22, -0.34)], [0.75, Vector3(-0.07, -0.22, -0.33)], [1.0, rest]]
		"battery":
			# Swap the torch pack: right hand meets the left wrist.
			keys = [[0.0, rest], [0.4, Vector3(-0.02, -0.24, -0.4)], [0.55, Vector3(-0.04, -0.25, -0.38)], [0.8, Vector3(-0.01, -0.24, -0.4)], [1.0, rest]]
			if i == 0:
				keys = [[0.0, rest], [0.35, Vector3(-0.1, -0.26, -0.42)], [0.85, Vector3(-0.1, -0.26, -0.42)], [1.0, rest]]
		"warmth":
			# Crack the heat pack and knead it against the chest.
			var shake := Vector3(sin(u * 40.0) * 0.02, cos(u * 33.0) * 0.015, 0)
			keys = [[0.0, rest], [0.3, Vector3(side * 0.05, -0.3, -0.33)], [0.8, Vector3(side * 0.05, -0.31, -0.32) + shake * side], [1.0, rest]]
		"medkit":
			# Press the pack against the left forearm.
			keys = [[0.0, rest], [0.4, Vector3(-0.08, -0.3, -0.36)], [0.85, Vector3(-0.07, -0.31, -0.35)], [1.0, rest]]
			if i == 0:
				keys = [[0.0, rest], [0.3, Vector3(-0.14, -0.33, -0.4)], [0.9, Vector3(-0.14, -0.33, -0.4)], [1.0, rest]]
		"flare":
			# Strike, wind back, throw.
			keys = [[0.0, rest], [0.25, Vector3(0.12, -0.2, -0.38)], [0.5, Vector3(0.32, -0.08, -0.12)], [0.62, Vector3(0.08, -0.06, -0.75)], [1.0, rest]]
			if i == 0:
				keys = [[0.0, rest], [0.2, Vector3(0.0, -0.22, -0.4)], [0.35, Vector3(-0.2, -0.3, -0.42)], [1.0, rest]]
		"chemlight":
			# Bend it (both hands), shake it lit, let it drop ahead.
			var shake2 := Vector3(sin(u * 55.0) * 0.025, cos(u * 47.0) * 0.02, 0)
			keys = [[0.0, rest], [0.25, Vector3(0.04, -0.24, -0.38)], [0.4, Vector3(0.04, -0.25, -0.37)],
					[0.7, Vector3(0.08, -0.2, -0.42) + shake2], [0.82, Vector3(0.12, -0.28, -0.6)], [1.0, rest]]
			if i == 0:
				keys = [[0.0, rest], [0.25, Vector3(-0.04, -0.24, -0.38)], [0.4, Vector3(-0.03, -0.25, -0.37)], [0.55, rest], [1.0, rest]]
		"stim":
			# Pull the cap, jab it into the thigh, hold, away.
			keys = [[0.0, rest], [0.3, Vector3(0.12, -0.36, -0.36)], [0.5, Vector3(0.1, -0.58, -0.22)], [0.8, Vector3(0.1, -0.6, -0.22)], [1.0, rest]]
			if i == 0:
				keys = [[0.0, rest], [0.2, Vector3(0.0, -0.3, -0.38)], [0.35, Vector3(-0.18, -0.32, -0.4)], [1.0, rest]]
		"throw":
			# From the wound-up pose: whip forward, let go, follow through.
			keys = [[0.0, WIND], [0.2, Vector3(0.05, -0.06, -0.82)], [0.45, Vector3(0.1, -0.3, -0.62)], [1.0, rest]]
			if i == 0:
				keys = [[0.0, AIM], [0.25, Vector3(-0.28, -0.34, -0.3)], [1.0, rest]]
		"toss":
			# A flick of the wrist: the item is let go just ahead.
			keys = [[0.0, rest], [0.35, Vector3(0.08, -0.26, -0.64)], [1.0, rest]]
			if i == 0:
				keys = [[0.0, rest], [1.0, rest]]
		"seeker":
			# Hold the sonar out in front, ping, read it, lower it.
			keys = [[0.0, rest], [0.35, Vector3(0.02, -0.12, -0.5)], [0.85, Vector3(0.02, -0.13, -0.5)], [1.0, rest]]
	if keys.is_empty():
		return rest
	for k in range(1, keys.size()):
		if u <= float(keys[k][0]):
			var a: Array = keys[k - 1]
			var b: Array = keys[k]
			var t := (u - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001)
			return (a[1] as Vector3).lerp(b[1], smoothstep(0.0, 1.0, t))
	return keys[keys.size() - 1][1]


func _update_held(delta: float) -> void:
	var want := held_kind
	# Put the old item away before the new one comes up.
	if _shown_kind != want:
		_draw = move_toward(_draw, 0.0, delta * 5.0)
		if _draw <= 0.0:
			if _held:
				_held.queue_free()
				_held = null
			_shown_kind = want
			if want != "":
				_held = Pickup.build_visual(want)
				_held.scale = Vector3.ONE * float(HELD_SCALE.get(want, 0.6))
				_held.position = Vector3(0.01, -0.06, -0.03)
				_held.rotation = Vector3(-0.3, 0.6, 0.15)
				if want == "scooter":
					# Held out in front with both hands, nose forward.
					_held.position = SCOOTER_AT
					_held.rotation = Vector3(0.08, 0, 0)
					add_child(_held)
				else:
					_hand[1].add_child(_held)
	elif want != "":
		_draw = move_toward(_draw, 1.0, delta * 3.5)
	if _held:
		# The item leaves the hand when it is used up (thrown, opened, ...).
		var let_go: float = {"flare": 0.6, "chemlight": 0.78, "throw": 0.18, "toss": 0.33}.get(_use_kind, 0.85)
		var gone := _use_kind != "" and _use_t / _use_dur > let_go
		_held.visible = not gone
		if _shown_kind == "scooter":
			_held.position = SCOOTER_AT + Vector3(0, -(1.0 - _draw) * 0.35, 0)
			for pn in ["Prop", "Prop2"]:
				var pr := _held.find_child(pn, true, false) as Node3D
				if pr:
					pr.rotation.z += delta * (45.0 if scooting else 0.0)

## Hand target in camera space for arm i (0 left, 1 right).
func _target(i: int) -> Vector3:
	var side := float(i * 2 - 1)
	if _shown_kind == "scooter" and _held:
		# Both hands on the handle bar; a slight shake while the motor runs.
		var buzz := Vector3(sin(_ph * 31.0 + i), cos(_ph * 27.0), 0.0) * (0.004 if scooting else 0.0)
		return SCOOTER_AT + Vector3(side * 0.12, 0.19 - (1.0 - _draw) * 0.2, 0.13) + buzz
	var opp := PI * i
	# Breaststroke seen from the eyes: slow pull out to the sides, the hands
	# meet under the chin, shoot forward, then a long glide.
	var p := _stroke
	var reach := Vector3(side * 0.08, -0.14, -0.6)
	var wide := Vector3(side * 0.46, -0.2, -0.32)
	var tuck := Vector3(side * 0.08, -0.3, -0.27)
	var stroke: Vector3
	if p < 0.42:
		var k := smoothstep(0.0, 1.0, p / 0.42)
		# Bow the path outward and slightly down, like pressing water away.
		stroke = reach.lerp(wide, k) + Vector3(side * 0.05, -0.05, 0.0) * sin(k * PI)
	elif p < 0.64:
		var k := (p - 0.42) / 0.22
		if k < 0.45:
			stroke = wide.lerp(tuck, smoothstep(0.0, 1.0, k / 0.45))
		else:
			stroke = tuck.lerp(reach, smoothstep(0.0, 1.0, (k - 0.45) / 0.55))
	else:
		var g := (p - 0.64) / 0.36
		stroke = reach + Vector3(side * 0.012, 0.008, 0.0) * sin(g * PI)
	var glide := Vector3(side * (0.22 + sin(_ph + opp) * 0.03), -0.36, -0.42 + cos(_ph) * 0.02)
	var swim_t := glide.lerp(stroke, smoothstep(0.0, 1.0, _stroke_on))
	var scull := Vector3(side * (0.3 + sin(_ph * 1.3 + opp) * 0.09), -0.33, -0.38 + cos(_ph * 1.3) * 0.04)
	var walk_t := Vector3(side * 0.24, -0.5 + absf(sin(_ph + opp)) * 0.03, -0.3 + sin(_ph + opp) * 0.12 * move)
	# Backwards: both hands push forward and out, then sweep back in.
	var bp := fposmod(_ph * 0.45, 1.0)
	var push := Vector3(side * (0.16 + 0.18 * sin(bp * PI)), -0.3, -0.52 + 0.2 * smoothstep(0.0, 1.0, bp))
	swim_t = swim_t.lerp(push, back)
	var t := walk_t.lerp(scull, surface).lerp(swim_t, swim)
	if i == 0 and flashlight_on:
		var aim := Vector3(-0.17, -0.2, -0.5) + Vector3(sin(_ph * 0.7), cos(_ph * 0.9), 0) * 0.006
		t = t.lerp(aim, 0.85)
	if i == 1 and (_shown_kind != "" or held_kind != ""):
		# Holding something: the right arm stops stroking and carries it.
		var hold := Vector3(0.19, -0.27, -0.42) + Vector3(sin(_ph * 0.8), cos(_ph * 0.6), 0) * 0.008
		var down := Vector3(0.25, -0.62, -0.28)
		t = t.lerp(down.lerp(hold, smoothstep(0.0, 1.0, _draw)), 0.9)
	if charge >= 0.0 and _use_kind == "":
		# Winding up: the right hand draws back, trembling at full power;
		# the left reaches out ahead to aim.
		var c := smoothstep(0.0, 1.0, minf(1.0, charge * 1.4 + 0.15))
		var shake := Vector3(sin(_ph * 37.0), cos(_ph * 29.0), 0.0) * 0.006 * smoothstep(0.8, 1.0, charge)
		if i == 1:
			t = t.lerp(WIND + shake, c)
		else:
			t = t.lerp(AIM, c * 0.7)
	if _use_kind != "":
		var u := clampf(_use_t / _use_dur, 0.0, 1.0)
		var w := smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.9, 1.0, u))
		t = t.lerp(_use_target(i, u), 1.0 if i == 1 else w)
	if _climb >= 0.0:
		var side2 := float(i * 2 - 1)
		var reach2 := Vector3(side2 * 0.24, -0.08, -0.58)
		var press := Vector3(side2 * 0.3, -0.62, -0.3)
		var c: Vector3
		if _climb < 0.3:
			c = t.lerp(reach2, smoothstep(0.0, 1.0, _climb / 0.3))
		elif _climb < 0.75:
			c = reach2.lerp(press, smoothstep(0.0, 1.0, (_climb - 0.3) / 0.45))
		else:
			c = press.lerp(t, smoothstep(0.0, 1.0, (_climb - 0.75) / 0.25))
		t = c
	if i == 1 and _reach_t >= 0.0:
		t = _reach_target(t)
	if i == 1 and _poke > 0.0:
		var k2 := sin(_poke / 0.35 * PI)
		t = t.lerp(Vector3(0.08, -0.16, -0.62), k2)
	return t


func _pose_fingers(i: int) -> void:
	var side := float(i * 2 - 1)
	var c := _curl[i]
	for f in 4:
		var fp: Array = _fingers[i][f]
		var fc := c * (1.0 + f * 0.08) + sin(_ph * 0.9 + f * 0.7 + i) * 0.04
		if i == 1 and f == 0:
			fc = lerpf(fc, -0.05, _point)  # the index finger points
		elif i == 1:
			fc = lerpf(fc, 1.3, _point)
		var spread := (1.5 - f) * 0.07 * (1.0 - clampf(c, 0.0, 1.0)) * side
		(fp[0] as Node3D).rotation = Vector3(fc * 0.95, 0, spread)
		(fp[1] as Node3D).rotation = Vector3(fc * 1.15, 0, 0)
	var tp: Array = _thumb[i]
	(tp[0] as Node3D).rotation = Vector3(0.3 + c * 0.5, 0, side * (0.6 - c * 0.45))
	(tp[1] as Node3D).rotation = Vector3(c * 0.7, 0, 0)


func _process(delta: float) -> void:
	_ph += delta * (1.2 + move * (2.0 if walk < 0.5 else 7.0))
	_stroke_on = move_toward(_stroke_on, 1.0 if move > 0.15 else 0.0, delta * 1.5)
	if _stroke_on > 0.0:
		_stroke = fposmod(_stroke + delta * (0.3 + move * 0.3), 1.0)
	elif _stroke > 0.64:
		_stroke = 0.64
	_poke = maxf(0.0, _poke - delta)
	if _reach_t >= 0.0:
		_reach_t += delta / REACH_TIME
		if _reach_t >= 1.0:
			_reach_t = -1.0
	# Turning the head: the hands trail behind the look and swing back.
	var gb := get_parent_node_3d().global_transform.basis if get_parent_node_3d() else Basis.IDENTITY
	if _have_basis and delta > 0.0:
		var rel := gb.inverse() * _last_basis  # the old view in the new one
		var yaw_d := atan2(rel.z.x, rel.z.z)
		var pitch_d := asin(clampf(-rel.z.y, -1.0, 1.0))
		_sway_vel += Vector3(clampf(yaw_d, -0.2, 0.2) * 0.9, clampf(pitch_d, -0.2, 0.2) * -0.7, 0.0) / maxf(delta, 0.004) * 0.06
	_last_basis = gb
	_have_basis = true
	var sk := 60.0
	_sway_vel += (-_sway * sk - _sway_vel * 2.0 * sqrt(sk) * 0.7) * delta
	_sway += _sway_vel * delta
	_sway = _sway.limit_length(0.08)
	if _climb >= 0.0:
		_climb += delta / CLIMB_TIME
		if _climb >= 1.0:
			_climb = -1.0
	if _use_kind != "":
		_use_t += delta
		if _use_t >= _use_dur:
			_use_kind = ""
	_update_held(delta)
	_torch_glow.visible = flashlight_on
	_screen.text = "%5.1f m\nO2 %3d%%" % [depth, int(round(oxygen))]
	_screen.modulate = Color(1.0, 0.35, 0.3) if oxygen < 25.0 else Color(0.45, 1.0, 0.8)
	# The stroke moves the shoulders: back while pulling, reaching forward
	# on the shoot, and the head surges forward with it.
	var pull_w := 0.0
	var reach_w := 0.0
	if _stroke < 0.42:
		pull_w = sin(_stroke / 0.42 * PI)
	elif _stroke < 0.64:
		reach_w = sin((_stroke - 0.42) / 0.22 * PI)
	pull_w *= _stroke_on * swim * (1.0 - back)
	reach_w *= _stroke_on * swim * (1.0 - back)
	surge = lerpf(surge, reach_w * 0.035 - pull_w * 0.012, 1.0 - exp(-6.0 * delta))
	_point = move_toward(_point, 1.0 if _poke > 0.0 else 0.0, delta * 8.0)
	for i in 2:
		var side := float(i * 2 - 1)
		var target := _target(i) + _sway * (1.0 if i == 1 or not flashlight_on else 0.6)
		# Spring towards the pose: weight and follow-through, sub-stepped so
		# it stays stable at low frame rates.
		var n := maxi(1, int(ceil(delta / 0.01)))
		var hstep := delta / n
		var stiff := SPRING * (1.6 if _reach_t >= 0.0 and i == 1 else 1.0)
		for k in n:
			var acc := (target - _hand_pos[i]) * stiff - _hand_vel[i] * 2.0 * sqrt(stiff) * SPRING_DAMP
			_hand_vel[i] += acc * hstep
			_hand_pos[i] += _hand_vel[i] * hstep
		if _hand_pos[i].distance_to(target) > 0.6:
			_hand_pos[i] = target  # a pose jump (teleport, mode change)
			_hand_vel[i] = Vector3.ZERO
		var torch_hold := 1.0 if i == 0 and flashlight_on else 0.0
		var stroking := 1.0 - torch_hold
		var s := Vector3(side * 0.25, -0.38 + 0.02 * pull_w * stroking, 0.02 + (0.03 * pull_w - 0.06 * reach_w) * stroking)
		var h := _hand_pos[i]
		# High elbows while pulling: the forearm catches the water.
		var pole := Vector3(side * 1.0, -1.0, 0.3).lerp(Vector3(side * 1.0, 0.35, 0.15), pull_w * stroking)
		var e := _ik_elbow(s, h, pole)
		_upper[i].transform = Transform3D(_segment_basis(s, e, Vector3.UP), (s + e) * 0.5)
		_fore[i].transform = Transform3D(_segment_basis(e, h, Vector3.UP), (e + h) * 0.5)
		# Hand continues the forearm; palm faces inward/down, back of the left
		# hand (with the computer) faces the eyes.
		var pose := _hand_pose(i)
		var kk := 1.0 - exp(-10.0 * delta)
		_roll[i] = lerpf(_roll[i], pose.x, kk)
		_pitch[i] = lerpf(_pitch[i], pose.y, kk)
		var want_curl := 0.02 if _climb >= 0.0 else pose.z
		if i == 1 and _reach_t >= 0.0:
			# Open wide on the way out, close hard on the grip, relax back.
			if _reach_t < 0.42:
				want_curl = lerpf(want_curl, -0.15, smoothstep(0.0, 0.25, _reach_t))
			elif _reach_t < 0.75:
				want_curl = 1.1
			else:
				want_curl = lerpf(1.1, want_curl, smoothstep(0.75, 1.0, _reach_t))
			kk = 1.0 - exp(-22.0 * delta)
		_curl[i] = lerpf(_curl[i], want_curl, kk)
		if _climb >= 0.0:
			_pitch[i] = lerpf(_pitch[i], -1.2 if _climb < 0.75 else pose.y, kk)
		var hb := _segment_basis(e, h, Vector3.UP)
		hb = hb.rotated(hb.y, side * 0.4 + _roll[i])
		hb = hb.rotated(hb.x, _pitch[i])
		_hand[i].transform = Transform3D(hb, h)
		_pose_fingers(i)
		# Wake bubbles from a hand sweeping fast under water.
		var spd := (h - _prev_hand[i]).length() / maxf(delta, 0.001)
		_prev_hand[i] = h
		_wake[i].global_position = _hand[i].global_position
		_wake[i].emitting = swim > 0.5 and depth > 0.8 and spd > 0.55
