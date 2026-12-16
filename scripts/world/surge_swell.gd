class_name SurgeSwell
extends Node3D
## The Kelp Forest's swell: every PERIOD seconds (on the shared clock) a
## surge builds and sweeps the whole zone in one direction for a few
## seconds, strong enough to throw a diver into the stinging anemones or a
## gas pod. Close to the floor it is much weaker, so the way through is to
## get low and hold on. Warned by a rumble and a message.

const PERIOD := 17.0
const WARN_AT := 9.0     # the rumble starts
const SURGE_AT := 11.5   # the push starts
const SURGE_LEN := 4.0
const FORCE := 7.5       # m/s² at full strength, well above the floor
const DRAW := 1.4        # the water drawing back before it comes (m/s²)
const DRAW_AT := 9.5     # the draw-back starts
const DIRS := ["n", "ne", "e", "se", "s", "sw", "w", "nw"]

var zone: Zone
var _warned := -1
var _roared := -1


## Where the swell comes from (a locale key suffix): the opposite of where
## it pushes.
static func from_key(push: Vector3) -> String:
	var b := CompassBar.bearing(-push)
	return DIRS[int(round(b / 45.0)) % 8]


## 0..1 strength of the surge now and its direction (same on every peer).
func state() -> Array:
	var t := WorldBuilder.clock(get_tree())
	var cyc := int(floor(t / PERIOD))
	var ph := fposmod(t, PERIOD)
	var s := 0.0
	if ph > SURGE_AT:
		var k := (ph - SURGE_AT) / SURGE_LEN
		s = clampf(minf(k * 3.0, (1.0 - k) * 2.5), 0.0, 1.0)
	var a := float(hash(cyc * 7919 + zone.seed_value) % 6283) * 0.001
	return [s, Vector3(cos(a), 0.0, sin(a)), cyc, ph]


func _physics_process(delta: float) -> void:
	if zone == null:
		return
	var st := state()
	var d := WorldBuilder.local_diver(get_tree())
	if d == null or d.dead:
		return
	var cyc: int = st[2]
	var ph: float = st[3]
	if ph > WARN_AT and ph < SURGE_AT and _warned != cyc and d.underwater:
		_warned = cyc
		d.message.emit(Loc.t("msg_swell", [Loc.t("dir_from_" + from_key(st[1]))]))
	if ph > SURGE_AT - 0.4 and _roared != cyc and d.underwater:
		_roared = cyc
		Sfx.play_at("rocks", d.global_position + (st[1] as Vector3) * -20.0, -2.0, 0.55, 20.0, 200.0)
	var s: float = st[0]
	if not d.underwater:
		return
	if ph > DRAW_AT and ph < SURGE_AT:
		# Before it hits, the water draws back towards the swell: a pull you
		# can feel tells which way it will throw you.
		var k := (ph - DRAW_AT) / (SURGE_AT - DRAW_AT)
		d.velocity -= (st[1] as Vector3) * DRAW * sin(k * PI) * delta
		d.shake = maxf(d.shake, 0.03 * k)
	if s <= 0.0:
		return
	var above := d.global_position.y - zone.floor_height(d.global_position.x, d.global_position.z)
	var shelter := lerpf(0.25, 1.0, smoothstep(1.2, 5.0, above))
	d.velocity += (st[1] as Vector3) * FORCE * s * shelter * delta
	d.shake = maxf(d.shake, 0.08 * s)
