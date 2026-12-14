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

var _ph := 0.0
var _stroke := 0.0  # same cycle as DiverRig.stroke_pose
var _stroke_on := 0.0
var _poke := 0.0
var _upper: Array[MeshInstance3D] = []
var _fore: Array[MeshInstance3D] = []
var _hand: Array[Node3D] = []
var _hand_pos: Array[Vector3] = [Vector3(-0.2, -0.35, -0.4), Vector3(0.2, -0.35, -0.4)]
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
		BuildKit.mesh(hand, DiverParts.glove(suit_color, side), Vector3(0, 0.0, 0), m, Vector3.ZERO, Vector3.ONE * 1.45)
		_hand.append(hand)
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


## Hand target in camera space for arm i (0 left, 1 right).
func _target(i: int) -> Vector3:
	var side := float(i * 2 - 1)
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
	var t := walk_t.lerp(scull, surface).lerp(swim_t, swim)
	if i == 0 and flashlight_on:
		var aim := Vector3(-0.17, -0.2, -0.5) + Vector3(sin(_ph * 0.7), cos(_ph * 0.9), 0) * 0.006
		t = t.lerp(aim, 0.85)
	if i == 1 and _poke > 0.0:
		var k2 := sin(_poke / 0.35 * PI)
		t = t.lerp(Vector3(0.08, -0.16, -0.62), k2)
	return t


func _process(delta: float) -> void:
	_ph += delta * (1.2 + move * (2.0 if walk < 0.5 else 7.0))
	_stroke_on = move_toward(_stroke_on, 1.0 if move > 0.15 else 0.0, delta * 1.5)
	if _stroke_on > 0.0:
		_stroke = fposmod(_stroke + delta * (0.3 + move * 0.3), 1.0)
	elif _stroke > 0.64:
		_stroke = 0.64
	_poke = maxf(0.0, _poke - delta)
	_torch_glow.visible = flashlight_on
	_screen.text = "%5.1f m\nO2 %3d%%" % [depth, int(round(oxygen))]
	_screen.modulate = Color(1.0, 0.35, 0.3) if oxygen < 25.0 else Color(0.45, 1.0, 0.8)
	for i in 2:
		var side := float(i * 2 - 1)
		var target := _target(i)
		_hand_pos[i] = _hand_pos[i].lerp(target, 1.0 - exp(-8.0 * delta))
		var s := Vector3(side * 0.25, -0.38, 0.02)
		var h := _hand_pos[i]
		var e := _ik_elbow(s, h, Vector3(side * 1.0, -1.0, 0.3))
		_upper[i].transform = Transform3D(_segment_basis(s, e, Vector3.UP), (s + e) * 0.5)
		_fore[i].transform = Transform3D(_segment_basis(e, h, Vector3.UP), (e + h) * 0.5)
		# Hand continues the forearm; palm faces inward/down, back of the left
		# hand (with the computer) faces the eyes.
		var hb := _segment_basis(e, h, Vector3.UP)
		hb = hb.rotated(hb.y, side * 0.4)
		_hand[i].transform = Transform3D(hb, h)
