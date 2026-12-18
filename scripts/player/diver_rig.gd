class_name DiverRig
extends Node3D
## Third-person diver body with procedural animation (swim kicks and strokes,
## treading water, walking). Seen by teammates, and by the player in third
## person. Origin = centre of the 1.8 m collision capsule; faces -Z.

var suit_color := Color(0.2, 0.6, 1.0)
var swim := 0.0    # 0..1 blend: lying horizontal and kicking
var surface := 0.0 # 0..1 blend: treading water
var walk := 0.0    # 0..1 blend: walking on land
var move := 0.0    # 0..1 how hard the diver moves
var dead := false
var flashlight_on := false
var back := 0.0   # 0..1 blend: swimming backwards (sculling, frog back-kick)
var fp := false   # first person: own head and arms hidden, body and fins shown
var sounds := true  # stroke swooshes and footsteps
var scooting := false  # towed by a dive scooter: arms out front, legs trailing
var gesture := 0.0  # seconds left on an arm signal (a callout): right arm up, waving
const THROW_TIME := 0.55
var throw_t := 0.0  # seconds left on a throw: the right arm swings back and over
var _scooter: Node3D
var _was_dead := false

var _ph := 0.0      # walking / treading cycle (radians)
var _kick := 0.0    # flutter kick (radians)
var _stroke := 0.0  # arm stroke cycle (0..1 per stroke)
var _stroke_on := 0.0  # 0 = arms resting along the body, 1 = stroking
var head: Node3D
var _body: Node3D
var _hips: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _ankles: Array[Node3D] = []
var _shoulders: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _wrists: Array[Node3D] = []
var _torch_glow: MeshInstance3D
var visor: MeshInstance3D
var _tank: MeshInstance3D
var _chest: Array[MeshInstance3D] = []


func _ready() -> void:
	var m := DiverParts.material()
	var c := suit_color
	_body = Node3D.new()
	add_child(_body)
	_chest.append(BuildKit.mesh(_body, DiverParts.torso(c), Vector3.ZERO, m))
	_chest.append(BuildKit.mesh(_body, DiverParts.vest(c), Vector3.ZERO, m))
	_tank = BuildKit.mesh(_body, DiverParts.tank(c), Vector3.ZERO, m)
	head = Node3D.new()
	head.position = Vector3(0, 0.66, 0)
	_body.add_child(head)
	BuildKit.mesh(head, DiverParts.head(c), Vector3.ZERO, m)
	var glass := SphereMesh.new()
	glass.radius = 0.12
	glass.height = 0.1
	glass.radial_segments = 18
	glass.rings = 8
	visor = BuildKit.mesh(head, glass, Vector3(0, 0.03, -0.235), BuildKit.smooth(Color(0.6, 0.9, 1.0), 0.15, 0.25),
			Vector3(PI / 2, 0, 0), Vector3(1.04, 1.0, 1.16))
	# Legs: hip -> knee -> ankle -> fin.
	for sx in [-0.12, 0.12]:
		var side := signf(sx)
		var hip := Node3D.new()
		hip.position = Vector3(sx, -0.27, 0)
		_body.add_child(hip)
		BuildKit.mesh(hip, DiverParts.thigh(c, side), Vector3.ZERO, m)
		var knee := Node3D.new()
		knee.position = Vector3(0, -0.4, 0)
		hip.add_child(knee)
		BuildKit.mesh(knee, DiverParts.shin(c), Vector3.ZERO, m)
		var ankle := Node3D.new()
		ankle.position = Vector3(0, -0.38, 0)
		knee.add_child(ankle)
		BuildKit.mesh(ankle, DiverParts.fin(c), Vector3.ZERO, m)
		_hips.append(hip)
		_knees.append(knee)
		_ankles.append(ankle)
	# Arms: shoulder -> elbow -> gloved hand. Torch and computer on the left.
	for sx in [-0.31, 0.31]:
		var side := signf(sx)
		var sh := Node3D.new()
		sh.position = Vector3(sx, 0.36, 0)
		_body.add_child(sh)
		BuildKit.mesh(sh, DiverParts.upper_arm(c, side), Vector3.ZERO, m)
		var el := Node3D.new()
		el.position = Vector3(0, -0.3, 0)
		sh.add_child(el)
		BuildKit.mesh(el, DiverParts.forearm(c, side, side < 0.0, false), Vector3.ZERO, m)
		var wr := Node3D.new()
		wr.position = Vector3(0, -0.29, 0)
		el.add_child(wr)
		BuildKit.mesh(wr, DiverParts.wrist_glove(c, side), Vector3.ZERO, m)
		_wrists.append(wr)
		if side < 0.0:
			BuildKit.mesh(el, DiverParts.torch(), Vector3(-0.075, -0.04, 0.0), m)
			_torch_glow = BuildKit.mesh(el, BuildKit.cylinder(0.034, 0.034, 0.01, 12), Vector3(-0.075, -0.265, 0),
					BuildKit.smooth(Color(1.0, 0.95, 0.75), 6.0))
			var comp := BoxMesh.new()
			comp.size = Vector3(0.075, 0.05, 0.02)
			BuildKit.mesh(el, comp, Vector3(0, -0.225, -0.058), BuildKit.smooth(Color(0.15, 0.16, 0.18)))
			var screen := BoxMesh.new()
			screen.size = Vector3(0.058, 0.036, 0.004)
			BuildKit.mesh(el, screen, Vector3(0, -0.225, -0.069), BuildKit.smooth(Color(0.25, 0.95, 0.75), 1.6))
		_shoulders.append(sh)
		_elbows.append(el)


func set_head_visible(on: bool) -> void:
	_body.visible = on


## First person: the camera sits in the head, so the head and the rig's own
## arms (FPArms draws those) are hidden; looking down shows the chest, legs
## and the big fins.
func set_fp(on: bool) -> void:
	fp = on
	head.visible = not on
	# The chest, vest and tank sit right under the eyes and would fill the
	# view as blocks; looking down shows the legs and fins instead.
	_tank.visible = not on
	for c in _chest:
		c.visible = not on
	for sh in _shoulders:
		sh.visible = not on
	# Our own body would shade the hands and whatever they hold.
	for g in find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if on \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## Where the eyes are, in world space (the camera goes here in first person).
func eye_position() -> Vector3:
	return head.global_transform * Vector3(0, 0.04, -0.12)


## Breaststroke arm pose for stroke phase p (0..1): a slow pull, a quick
## recovery that shoots the hands forward, then a long glide. Returns
## (shoulder pitch, shoulder spread, elbow bend).
static func stroke_pose(p: float) -> Vector3:
	if p < 0.42:  # out-sweep and pull, elbows high
		var k := smoothstep(0.0, 1.0, p / 0.42)
		return Vector3(lerpf(2.9, 1.45, k), lerpf(0.12, 0.95, k), lerpf(0.05, 1.25, sin(k * PI * 0.5)))
	if p < 0.64:  # hands come together under the chest, then extend
		var k := (p - 0.42) / 0.22
		var e := 1.25 * (1.0 - smoothstep(0.35, 1.0, k))
		return Vector3(lerpf(1.45, 2.9, smoothstep(0.0, 1.0, k)), lerpf(0.95, 0.12, smoothstep(0.0, 0.6, k)), e)
	var g := (p - 0.64) / 0.36  # glide, arms stretched forward
	return Vector3(2.9 - sin(g * PI) * 0.05, 0.12 + sin(g * PI) * 0.04, 0.05)


## Wrist (flex, twist) for the stroke: palms turn out and back to catch the
## water in the pull, in during the insweep, and lie flat in the glide.
static func wrist_pose(p: float, side: float, on: float, back_w: float) -> Vector3:
	var flex := 0.0
	var twist := 0.0
	if p < 0.42:
		var k := sin(clampf(p / 0.42, 0.0, 1.0) * PI * 0.5)
		flex = 0.35 * k
		twist = side * 1.0 * k
	elif p < 0.64:
		var k2 := smoothstep(0.0, 1.0, (p - 0.42) / 0.22)
		flex = lerpf(0.35, -0.1, k2)
		twist = lerpf(side * 1.0, -side * 0.2, k2)
	else:
		twist = -side * 0.2 * (1.0 - (p - 0.64) / 0.36)
	var swim_w := Vector3(flex, twist, 0.0) * on
	return swim_w.lerp(Vector3(-0.6, side * 0.4, 0.0), back_w * on)


## Teammates see the scooter in front of a diver who rides one.
## Called back at a recall pod: the body forms out of the pod's light.
func _materialize() -> void:
	scale = Vector3(0.3, 0.05, 0.3)
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector3.ONE, 0.7)
	var l := OmniLight3D.new()
	l.light_color = Color(0.5, 1.0, 1.0)
	l.light_energy = 4.0
	l.omni_range = 4.0
	l.position = Vector3(0, 1.0, 0)
	add_child(l)
	var lt := l.create_tween()
	lt.tween_property(l, "light_energy", 0.0, 1.2)
	lt.tween_callback(l.queue_free)


func _show_scooter(on: bool) -> void:
	if on and _scooter == null:
		_scooter = Pickup.build_visual("scooter")
		_scooter.position = Vector3(0, 1.3, 0.05)
		_scooter.rotation = Vector3(PI / 2, 0, 0)
		_body.add_child(_scooter)
	if _scooter:
		_scooter.visible = on and not fp
		var pr := _scooter.find_child("Prop", true, false) as Node3D
		if pr and on:
			pr.rotation.z += get_process_delta_time() * 45.0


func _process(delta: float) -> void:
	if _was_dead and not dead:
		_materialize()
	_was_dead = dead
	var rate := 1.2 + move * 2.0
	if walk > 0.5:
		rate = 1.5 + move * 7.0
	_ph += delta * rate
	_kick += delta * (1.8 + move * 3.0)
	# One stroke takes about 2.6 s when cruising and 1.7 s at full sprint.
	_stroke_on = move_toward(_stroke_on, 1.0 if move > 0.15 else 0.0, delta * 1.5)
	var prev_stroke := _stroke
	var prev_step := floori((_ph - delta * rate) / PI)
	if _stroke_on > 0.0:
		_stroke = fposmod(_stroke + delta * (0.3 + move * 0.3), 1.0)
	elif _stroke > 0.64:
		_stroke = 0.64  # restart from a glide pose when the diver moves again
	if sounds and not dead and is_inside_tree():
		# The pull starts: a swoosh of water. On deck: footsteps.
		if _stroke < prev_stroke and _stroke_on > 0.6 and swim > 0.6 and surface < 0.4:
			Sfx.play_at("stroke", global_position, -4.0, 0.9 + move * 0.2, 3.0, 30.0)
		var step := floori(_ph / PI)
		if step != prev_step and walk > 0.6 and move > 0.2:
			Sfx.play_at("step", global_position + Vector3(0, -0.8, 0), -6.0, randf_range(0.85, 1.1), 3.0, 25.0)
	if _torch_glow:
		_torch_glow.visible = flashlight_on
	gesture = maxf(0.0, gesture - delta)
	throw_t = maxf(0.0, throw_t - delta)

	if dead:
		for i in 2:
			_hips[i].rotation = _hips[i].rotation.lerp(Vector3(0.2, 0, (i * 2 - 1) * 0.15), delta)
			_knees[i].rotation = _knees[i].rotation.lerp(Vector3(-0.4, 0, 0), delta)
			_shoulders[i].rotation = _shoulders[i].rotation.lerp(Vector3(0.4, 0, (i * 2 - 1) * -0.7), delta)
			_elbows[i].rotation = _elbows[i].rotation.lerp(Vector3(0.5, 0, 0), delta)
			_wrists[i].rotation = _wrists[i].rotation.lerp(Vector3(0.5, 0, 0), delta)
		return

	var pose := stroke_pose(_stroke)
	if scooting:
		pose = Vector3(2.75, 0.18, 0.35)  # arms forward on the handle bar
	_show_scooter(scooting)
	for i in 2:
		var side := float(i * 2 - 1)  # -1 left, +1 right
		var opp := PI * i
		# --- Swimming: slow flutter kick from the hip, breaststroke arms.
		var kick := sin(_kick + opp)
		var amp := (0.14 + move * 0.24) * (0.25 if scooting else 1.0)
		var s_hip := Vector3(kick * amp, 0, side * 0.04)
		var s_knee := Vector3(-maxf(0.0, sin(_kick + opp + 0.9)) * (0.22 + move * 0.35), 0, 0)
		var s_ankle := Vector3(-1.35 + sin(_kick + opp + 1.6) * 0.18, 0, 0)
		# Backwards: a slow frog back-kick (knees out, fins pushing forward).
		var bk := sin(_kick * 0.7)
		s_hip = s_hip.lerp(Vector3(0.55 + bk * 0.25, 0, side * (0.25 + bk * 0.12)), back)
		s_knee = s_knee.lerp(Vector3(-0.9 - bk * 0.35, 0, 0), back)
		s_ankle = s_ankle.lerp(Vector3(-0.5 + bk * 0.3, 0, 0), back)
		# Resting: arms along the body with a gentle scull.
		var rest := Vector3(0.15 + sin(_ph * 0.8) * 0.08, side * (0.25 + sin(_ph * 0.9 + opp) * 0.06), 0.3)
		var a := rest.lerp(pose, smoothstep(0.0, 1.0, _stroke_on))
		var sh_x := a.x
		var sh_z := side * absf(a.y)
		var el_x := a.z
		var s_sh := Vector3(sh_x, 0, sh_z)
		var s_el := Vector3(el_x, 0, 0)
		# --- Treading water at the surface.
		var t_hip := Vector3(0.6 + sin(_ph * 1.2 + opp) * 0.35, 0, side * 0.12)
		var t_knee := Vector3(-0.9 - sin(_ph * 1.2 + opp + 1.0) * 0.4, 0, 0)
		var t_ankle := Vector3(-0.6, 0, 0)
		var t_sh := Vector3(0.5, 0, side * (0.9 + sin(_ph * 1.4) * 0.25))
		var t_el := Vector3(0.6, 0, 0)
		# --- Walking (with fins on, a bit silly on purpose).
		var w := sin(_ph + opp) * (0.15 + move * 0.45)
		var w_hip := Vector3(w, 0, side * 0.03)
		var w_knee := Vector3(-maxf(0.0, -sin(_ph + opp)) * 0.7 * move, 0, 0)
		var w_ankle := Vector3(0.0, 0, 0)
		var w_sh := Vector3(-w * 0.8, 0, side * 0.12)
		var w_el := Vector3(0.25, 0, 0)

		var hip := w_hip.lerp(t_hip, surface).lerp(s_hip, swim)
		var knee := w_knee.lerp(t_knee, surface).lerp(s_knee, swim)
		var ankle := w_ankle.lerp(t_ankle, surface).lerp(s_ankle, swim)
		var shv := w_sh.lerp(t_sh, surface).lerp(s_sh, swim)
		var elv := w_el.lerp(t_el, surface).lerp(s_el, swim)
		if flashlight_on and i == 0 and swim < 0.5:
			shv = Vector3(1.2, 0, -0.15)
			elv = Vector3(0.3, 0, 0)
		if gesture > 0.0 and i == 1:
			# A signal: the right arm raised and swung from side to side.
			var g := smoothstep(0.0, 0.25, gesture) * smoothstep(0.0, 0.25, 1.6 - gesture)
			shv = shv.lerp(Vector3(2.55, 0, side * (0.45 + sin(gesture * 11.0) * 0.3)), g)
			elv = elv.lerp(Vector3(0.35 + sin(gesture * 11.0 + 0.8) * 0.2, 0, 0), g)
		if throw_t > 0.0 and i == 1:
			# A throw: the arm cocks back over the shoulder and whips forward.
			var u := 1.0 - throw_t / THROW_TIME
			var g2 := sin(clampf(u, 0.0, 1.0) * PI)
			var fwd := smoothstep(0.15, 0.45, u)
			shv = shv.lerp(Vector3(lerpf(2.9, 1.3, fwd), 0, side * 0.2), minf(1.0, g2 * 1.6))
			elv = elv.lerp(Vector3(lerpf(1.6, 0.1, fwd), 0, 0), minf(1.0, g2 * 1.6))
		var k := 1.0 - exp(-9.0 * delta)
		_hips[i].rotation = _hips[i].rotation.lerp(hip, k)
		_knees[i].rotation = _knees[i].rotation.lerp(knee, k)
		_ankles[i].rotation = _ankles[i].rotation.lerp(ankle, k)
		_shoulders[i].rotation = _shoulders[i].rotation.lerp(shv, k)
		_elbows[i].rotation = _elbows[i].rotation.lerp(elv, k)
		_wrists[i].rotation = _wrists[i].rotation.lerp(wrist_pose(_stroke, side, _stroke_on * swim, back), k)
	# Body bob.
	_body.position.y = sin(_ph * 2.0) * 0.02 * (walk * move + surface)
