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

var _ph := 0.0
var _body: Node3D
var _hips: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _ankles: Array[Node3D] = []
var _shoulders: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _torch_glow: MeshInstance3D
var visor: MeshInstance3D


func _ready() -> void:
	var suit := BuildKit.smooth(suit_color)
	var suit_dark := BuildKit.smooth(suit_color.darkened(0.35))
	var black := BuildKit.smooth(Color(0.09, 0.1, 0.12))
	var grey := BuildKit.smooth(Color(0.45, 0.47, 0.5))
	var skin := BuildKit.smooth(Color(0.93, 0.76, 0.6))
	var yellow := BuildKit.smooth(Color(1.0, 0.8, 0.12))

	_body = Node3D.new()
	add_child(_body)
	# Torso, vest (BCD) and weight belt.
	var torso := CapsuleMesh.new()
	torso.radius = 0.26
	torso.height = 0.85
	BuildKit.mesh(_body, torso, Vector3(0, 0.08, 0), suit, Vector3.ZERO, Vector3(1.15, 1, 0.85))
	var vest := BoxMesh.new()
	vest.size = Vector3(0.6, 0.42, 0.44)
	BuildKit.mesh(_body, vest, Vector3(0, 0.2, 0), black)
	for sx in [-0.16, 0.16]:
		var strap := BoxMesh.new()
		strap.size = Vector3(0.07, 0.44, 0.46)
		BuildKit.mesh(_body, strap, Vector3(sx, 0.2, 0), suit_dark)
	var belt := TorusMesh.new()
	belt.inner_radius = 0.25
	belt.outer_radius = 0.31
	BuildKit.mesh(_body, belt, Vector3(0, -0.17, 0), black, Vector3.ZERO, Vector3(1.05, 1, 0.85))
	var buckle := BoxMesh.new()
	buckle.size = Vector3(0.1, 0.07, 0.03)
	BuildKit.mesh(_body, buckle, Vector3(0, -0.17, -0.27), grey)
	# Tank with valve and bands.
	BuildKit.mesh(_body, BuildKit.cylinder(0.14, 0.14, 0.66, 12), Vector3(0, 0.18, 0.3), yellow)
	BuildKit.mesh(_body, BuildKit.low_poly_sphere(0.14, 12, 4), Vector3(0, 0.51, 0.3), yellow, Vector3.ZERO, Vector3(1, 0.5, 1))
	BuildKit.mesh(_body, BuildKit.cylinder(0.04, 0.05, 0.1, 6), Vector3(0, 0.6, 0.3), grey)
	for by in [0.05, 0.32]:
		BuildKit.mesh(_body, BuildKit.cylinder(0.148, 0.148, 0.04, 12), Vector3(0, by, 0.3), black)
	# Head: hood, face, full-face mask with frame, regulator, hose.
	var head := Node3D.new()
	head.position = Vector3(0, 0.66, 0)
	_body.add_child(head)
	BuildKit.mesh(head, BuildKit.low_poly_sphere(0.21, 14, 7), Vector3.ZERO, black)
	BuildKit.mesh(head, BuildKit.low_poly_sphere(0.17, 12, 6), Vector3(0, -0.01, -0.07), skin, Vector3.ZERO, Vector3(1, 1, 0.9))
	var frame := TorusMesh.new()
	frame.inner_radius = 0.11
	frame.outer_radius = 0.145
	frame.rings = 12
	BuildKit.mesh(head, frame, Vector3(0, 0.03, -0.18), suit_dark, Vector3(PI / 2, 0, 0), Vector3(1.15, 1, 0.8))
	var glass := SphereMesh.new()
	glass.radius = 0.12
	glass.height = 0.1
	glass.radial_segments = 14
	glass.rings = 4
	visor = BuildKit.mesh(head, glass, Vector3(0, 0.03, -0.19), BuildKit.smooth(Color(0.35, 0.85, 1.0), 0.5, 0.7),
			Vector3(PI / 2, 0, 0), Vector3(1.15, 1, 0.8))
	BuildKit.mesh(head, BuildKit.cylinder(0.045, 0.05, 0.08, 8), Vector3(0, -0.12, -0.19), grey, Vector3(PI / 2, 0, 0))
	var hose := BuildKit.mesh(head, BuildKit.cylinder(0.022, 0.022, 0.42, 6), Vector3(0.12, -0.12, 0.1), black)
	hose.rotation = Vector3(deg_to_rad(-60), 0, deg_to_rad(20))
	# Legs: hip -> knee -> ankle -> fin.
	for sx in [-0.12, 0.12]:
		var hip := Node3D.new()
		hip.position = Vector3(sx, -0.27, 0)
		_body.add_child(hip)
		var thigh := CapsuleMesh.new()
		thigh.radius = 0.1
		thigh.height = 0.46
		BuildKit.mesh(hip, thigh, Vector3(0, -0.2, 0), suit)
		var knee := Node3D.new()
		knee.position = Vector3(0, -0.4, 0)
		hip.add_child(knee)
		var shin := CapsuleMesh.new()
		shin.radius = 0.085
		shin.height = 0.42
		BuildKit.mesh(knee, shin, Vector3(0, -0.19, 0), suit_dark)
		var ankle := Node3D.new()
		ankle.position = Vector3(0, -0.38, 0)
		knee.add_child(ankle)
		var boot := BoxMesh.new()
		boot.size = Vector3(0.13, 0.1, 0.24)
		BuildKit.mesh(ankle, boot, Vector3(0, -0.03, -0.06), black)
		var fin := BoxMesh.new()
		fin.size = Vector3(0.22, 0.025, 0.5)
		BuildKit.mesh(ankle, fin, Vector3(0, -0.06, -0.38), suit_dark, Vector3.ZERO, Vector3(1, 1, 1))
		var fin_tip := BoxMesh.new()
		fin_tip.size = Vector3(0.28, 0.02, 0.14)
		BuildKit.mesh(ankle, fin_tip, Vector3(0, -0.06, -0.66), BuildKit.smooth(Color(1.0, 0.85, 0.2)))
		_hips.append(hip)
		_knees.append(knee)
		_ankles.append(ankle)
	# Arms: shoulder -> elbow -> glove. Torch and dive computer on the left wrist.
	for sx in [-0.33, 0.33]:
		var sh := Node3D.new()
		sh.position = Vector3(sx, 0.36, 0)
		_body.add_child(sh)
		var upper := CapsuleMesh.new()
		upper.radius = 0.078
		upper.height = 0.34
		BuildKit.mesh(sh, upper, Vector3(0, -0.14, 0), suit)
		var el := Node3D.new()
		el.position = Vector3(0, -0.3, 0)
		sh.add_child(el)
		var fore := CapsuleMesh.new()
		fore.radius = 0.068
		fore.height = 0.32
		BuildKit.mesh(el, fore, Vector3(0, -0.13, 0), suit_dark)
		BuildKit.mesh(el, BuildKit.low_poly_sphere(0.075, 8, 4), Vector3(0, -0.31, 0), black, Vector3.ZERO, Vector3(0.8, 1.1, 0.55))
		if sx < 0.0:
			BuildKit.mesh(el, BuildKit.cylinder(0.04, 0.04, 0.2, 8), Vector3(-0.07, -0.17, 0), grey)
			_torch_glow = BuildKit.mesh(el, BuildKit.cylinder(0.035, 0.035, 0.01, 8), Vector3(-0.07, -0.275, 0),
					BuildKit.smooth(Color(1.0, 0.95, 0.75), 6.0))
			var comp := BoxMesh.new()
			comp.size = Vector3(0.09, 0.03, 0.09)
			BuildKit.mesh(el, comp, Vector3(0, -0.2, -0.065), BuildKit.smooth(Color(0.2, 0.9, 0.7), 1.5))
		_shoulders.append(sh)
		_elbows.append(el)


func set_head_visible(on: bool) -> void:
	_body.visible = on


func _process(delta: float) -> void:
	var rate := 2.0 + move * 5.0
	if walk > 0.5:
		rate = 1.5 + move * 9.0
	_ph += delta * rate
	if _torch_glow:
		_torch_glow.visible = flashlight_on

	if dead:
		for i in 2:
			_hips[i].rotation = _hips[i].rotation.lerp(Vector3(0.2, 0, (i * 2 - 1) * 0.15), delta)
			_knees[i].rotation = _knees[i].rotation.lerp(Vector3(-0.4, 0, 0), delta)
			_shoulders[i].rotation = _shoulders[i].rotation.lerp(Vector3(0.4, 0, (i * 2 - 1) * -0.7), delta)
			_elbows[i].rotation = _elbows[i].rotation.lerp(Vector3(0.5, 0, 0), delta)
		return

	for i in 2:
		var side := float(i * 2 - 1)  # -1 left, +1 right
		var opp := PI * i
		# --- Swimming: flutter kick and breaststroke.
		var kick := sin(_ph * 1.6 + opp)
		var amp := 0.18 + move * 0.3
		var s_hip := Vector3(kick * amp, 0, side * 0.04)
		var s_knee := Vector3(-maxf(0.0, sin(_ph * 1.6 + opp + 0.9)) * (0.25 + move * 0.4), 0, 0)
		var s_ankle := Vector3(-1.35 + kick * 0.2, 0, 0)
		var sh_x: float
		var sh_z: float
		var el_x: float
		var p := fposmod(_ph * 0.5, 1.0)
		if move < 0.15:  # gliding: arms along the body, small sculling
			sh_x = 0.15 + sin(_ph) * 0.1
			sh_z = side * (0.25 + sin(_ph * 1.3) * 0.08)
			el_x = 0.3
		elif p < 0.3:  # reach forward
			sh_x = 2.9
			sh_z = side * 0.12
			el_x = 0.05
		elif p < 0.65:  # out-sweep and pull
			var k := (p - 0.3) / 0.35
			sh_x = lerpf(2.9, 1.4, k)
			sh_z = side * lerpf(0.12, 1.0, k)
			el_x = lerpf(0.05, 1.3, k)
		else:  # recover: hands together under the chest, then shoot forward
			var k := (p - 0.65) / 0.35
			sh_x = lerpf(1.4, 2.9, k)
			sh_z = side * lerpf(1.0, 0.12, k)
			el_x = lerpf(1.3, 0.05, smoothstep(0.3, 1.0, k))
		var s_sh := Vector3(sh_x, 0, sh_z)
		var s_el := Vector3(el_x, 0, 0)
		# --- Treading water at the surface.
		var t_hip := Vector3(0.6 + sin(_ph * 1.2 + opp) * 0.35, 0, side * 0.12)
		var t_knee := Vector3(-0.9 - sin(_ph * 1.2 + opp + 1.0) * 0.4, 0, 0)
		var t_ankle := Vector3(-0.6, 0, 0)
		var t_sh := Vector3(0.5, 0, side * (0.9 + sin(_ph * 2.0) * 0.25))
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
		var k := 1.0 - exp(-14.0 * delta)
		_hips[i].rotation = _hips[i].rotation.lerp(hip, k)
		_knees[i].rotation = _knees[i].rotation.lerp(knee, k)
		_ankles[i].rotation = _ankles[i].rotation.lerp(ankle, k)
		_shoulders[i].rotation = _shoulders[i].rotation.lerp(shv, k)
		_elbows[i].rotation = _elbows[i].rotation.lerp(elv, k)
	# Body bob.
	_body.position.y = sin(_ph * 2.0) * 0.02 * (walk * move + surface)
