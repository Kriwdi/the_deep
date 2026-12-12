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
	var m := DiverParts.material()
	var c := suit_color
	_body = Node3D.new()
	add_child(_body)
	BuildKit.mesh(_body, DiverParts.torso(c), Vector3.ZERO, m)
	BuildKit.mesh(_body, DiverParts.vest(c), Vector3.ZERO, m)
	BuildKit.mesh(_body, DiverParts.tank(c), Vector3.ZERO, m)
	var head := Node3D.new()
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
		BuildKit.mesh(el, DiverParts.forearm(c, side, side < 0.0), Vector3.ZERO, m)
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
