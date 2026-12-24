class_name Diver
extends CharacterBody3D
## A diver: swimming, surface and walking movement, first-person camera,
## flashlight and survival stats (GDD 5), co-op interactions (GDD 11).
## A fallen diver leaves remains on the floor and follows a living teammate
## as a spirit (third-person orbit camera); the others see that spirit as a
## mermaid where the fallen diver's view comes from.
## Every diver is controlled by the peer that owns it (multiplayer
## authority); the other peers see a smoothed copy driven by _net_state.

signal died(cause_key: String)
signal revived
signal message(text: String)
signal damaged(amount: float)

enum Mode { SWIM, SURFACE, LAND }

const SWIM_SPEED := 4.2
const SPRINT_SPEED := 7.5
const WALK_SPEED := 4.5
const GRAVITY := 18.0
const BODY_HALF := 0.9
const HEAD_OFFSET := 0.7
const SURFACE_HOLD := 0.4  # body centre this far below the water line when floating
const TANK_SECONDS := 200.0  # a full tank at rest, Normal difficulty
const BATTERY_SECONDS := 300.0
const SCOOTER_SPEED := 9.0
const SCOOTER_SECONDS := 150.0  # a full battery drives the scooter this long
const SHARE_AMOUNT := 20.0
## Supplies a diver can use straight on a teammate who needs them; any other
## item in hand is handed over.
const TREATS := ["oxygen", "medkit", "warmth"]
const BUDDY_RANGE := 8.0  # a living teammate this close calms the breathing
const NET_RATE := 20.0

var zone: Zone
var peer_id := 1
var display_name := "Diver"
var suit_color := Color(0.2, 0.55, 1.0)
var is_local := true

var mode := Mode.SURFACE
var underwater := false
var dead := false
var oxygen := 100.0
var stamina := 100.0
var health := 100.0
var warmth := 100.0
var strain := 0.0
var battery := 100.0
var exhausted := false
var help_t := 0.0     # seconds left on a call for help (callout), on every peer
var buddy := false    # a living teammate is within BUDDY_RANGE (local diver)
var gifts_received := 0  # items handed over by teammates (tests)
var stim_t := 0.0     # seconds left on a stim shot
var seek_t := 0.0     # seconds left on the hand sonar's contacts
var seek_hits: Array = []  # [{node, kind}] found by the last sonar ping
## Towing: `towing` is the teammate this diver pulls along on a short line
## (known on every peer from the synced state); on the towed diver's own
## peer `towed_by_peer` names who pulls it.
const TOW_BREAK := 7.0
const TOW_SPEED := 7.5
var towing: Diver = null
var towed_by_peer := 0
var tows_received := 0  # how often a line was clipped on (tests)
var _tow_peer := 0      # remote: peer id of the diver this one tows
var _rope: MeshInstance3D
var sprinting := false
var _silt_t := 0.0
var _silt_last := Vector3.INF
var drowning := false
var money := 0
var max_depth := 0.0
const SLOTS := 5
## Load at which a diver counts as fully laden (Pickup weights; five full
## slots of air tanks are about 1.4 of this).
const LOAD_FULL := 22.0
var bag: Array = []  # what is in the loot bag, while one is carried (Pickup.BAG_CAP)
var inventory: Array[Dictionary] = []  # SLOTS entries of {"kind": String, "n": int}; kind "" = empty
var selected_slot := 0
var held := false  # the selected item is out, in the right hand
var using := ""  # item being used right now (its animation is playing)
var _charging := false  # the drop key is held: winding up a throw
var _charge_t := 0.0
var _use_t := 0.0
var _use_done := false
var _outlined: Node = null
## Seconds each item takes to use, and when in that time it takes effect.
const USE_TIME := {"oxygen": [1.3, 0.7], "battery": [1.2, 0.75], "warmth": [1.1, 0.6],
		"medkit": [1.5, 0.9], "flare": [0.9, 0.55], "chemlight": [1.3, 0.8], "stim": [1.0, 0.55], "seeker": [1.4, 0.55]}
const SEEK_TIME := 25.0    # how long the hand sonar's contacts stay on screen
const SEEK_RANGE := 80.0
const STIM_TIME := 20.0    # sprinting costs no stamina for this long after a stim
const OUTLINE_RANGE := 1.7  # the outline (and its glow) only right next to the item
var flashlight_on := false
var fps_view := false
var current_pocket: AirPocket = null
var last_hit_dir := Vector3.ZERO  # world direction towards the last thing that hit us
var last_hit_t := 0.0             # 1 just hit, fades to 0
var shake := 0.0                  # camera jolt from hits, fades out
var focus: Node = null  # interactable currently in reach

var cam_yaw: Node3D
var cam_pitch: Node3D
var spring: SpringArm3D
var camera: Camera3D
var flashlight: SpotLight3D
var rig: DiverRig
var arms: FPArms
var bubbles: GPUParticles3D
var _plankton: GPUParticles3D  # glowing plankton stirred up in the dark zones
var _plank_prev := Vector3.ZERO
var _last_ping := -10000
var scooting := false        # riding the dive scooter (held, E down, battery left)
var scoot_override := false  # tests: ride as if E were held
var _fp_bubbles: Array[GPUParticles3D] = []  # first person: out of the regulator on both sides of the mask
var name_tag: Label3D
var ghost: GhostMermaid
var spectate_target: Diver = null  # fallen local diver: whom the spirit follows
var _shape: CollisionShape3D
var _excl_clock := 0.0

var _jump_lock := 0.0
var _dive_lock := 0.0
var _t := 0.0
var _warned := {}
var _net_timer := 0.0
var _net_pos := Vector3.ZERO
var _net_vel := Vector3.ZERO
var _net_body_yaw := 0.0
var _net_has := false
# Anti-stuck (see _check_stuck).
var move_override := Vector3.ZERO  # tests/bots: world-space swim direction instead of input
var _stuck_ref := Vector3.ZERO
var _stuck_clock := 0.0
var _stuck_t := 0.0
var _nudged := false
var _safe_spots: Array[Vector3] = []
var _safe_clock := 0.0


func _ready() -> void:
	is_local = is_multiplayer_authority()
	add_to_group("divers")
	if not is_local:
		add_to_group("interactable")
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = BODY_HALF * 2.0
	cs.shape = cap
	add_child(cs)
	_shape = cs
	floor_snap_length = 0.3
	for i in SLOTS:
		inventory.append({"kind": "", "n": 0})
	# The bag starts empty: the team's supplies wait in the start pack.

	rig = DiverRig.new()
	rig.suit_color = suit_color
	add_child(rig)

	cam_yaw = Node3D.new()
	cam_yaw.position = Vector3(0, 0.6, 0)
	add_child(cam_yaw)
	cam_pitch = Node3D.new()
	cam_yaw.add_child(cam_pitch)
	spring = SpringArm3D.new()
	var probe := SphereShape3D.new()
	probe.radius = 0.25
	spring.shape = probe
	spring.add_excluded_object(get_rid())
	cam_pitch.add_child(spring)
	camera = Camera3D.new()
	camera.fov = 75.0
	camera.far = 600.0
	camera.near = 0.03
	spring.add_child(camera)
	camera.current = is_local

	flashlight = SpotLight3D.new()
	flashlight.spot_range = 40.0
	flashlight.spot_angle = 26.0
	flashlight.spot_attenuation = 0.8
	flashlight.light_energy = 7.0
	flashlight.light_volumetric_fog_energy = 2.5
	flashlight.light_color = Color(1.0, 0.96, 0.85)
	flashlight.shadow_enabled = is_local and Options.quality() != "low"
	flashlight.position = Vector3(-0.35, -0.1, -0.4)
	flashlight.visible = false
	cam_pitch.add_child(flashlight)

	if is_local:
		arms = FPArms.new()
		arms.suit_color = suit_color
		arms.visible = false
		camera.add_child(arms)
	else:
		name_tag = Label3D.new()
		name_tag.text = display_name
		name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		name_tag.position = Vector3(0, 1.35, 0)
		name_tag.font_size = 48
		name_tag.pixel_size = 0.004
		name_tag.modulate = suit_color.lightened(0.4)
		name_tag.no_depth_test = true
		name_tag.fixed_size = false
		add_child(name_tag)

	bubbles = _make_bubbles()
	_plankton = _make_plankton()
	add_child(bubbles)
	if is_local:
		for sx in [-1.0, 1.0]:
			# Far enough out to sit inside the view's lower corners, so the
			# stream rises up past both sides of the mask.
			var fb := _make_bubbles(0.05, 36)
			fb.position = Vector3(sx * 0.26, -0.24, -0.42)
			var fpm := fb.process_material as ParticleProcessMaterial
			fpm.emission_sphere_radius = 0.06
			fpm.direction = Vector3(sx * 0.3, 1.0, 0.05)
			fpm.spread = 18.0
			fpm.initial_velocity_min = 0.3
			fpm.initial_velocity_max = 0.7
			fpm.gravity = Vector3(0, 1.2, 0)
			camera.add_child(fb)
			_fp_bubbles.append(fb)
	ghost = GhostMermaid.new()
	ghost.tint = suit_color
	add_child(ghost)

	# The living play in first person only; the orbit camera (spring arm) is
	# for spirits, and other peers use it to place a spirit's mermaid.
	set_fps_view(is_local)
	_net_pos = global_position


## Exhaled air: bursts of bubbles from the regulator that wobble, grow as
## they rise and pop at the water line.
func _make_bubbles(size: float = 0.055, amount: int = 44) -> GPUParticles3D:
	var b := GPUParticles3D.new()
	b.amount = amount
	b.lifetime = 3.2
	b.randomness = 0.4
	b.emitting = false
	b.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 8, 6))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.05
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 40.0
	pm.initial_velocity_min = 0.25
	pm.initial_velocity_max = 0.8
	pm.gravity = Vector3(0, 2.0, 0)  # buoyancy
	pm.damping_min = 0.8
	pm.damping_max = 1.6
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.8
	pm.turbulence_noise_scale = 1.6
	pm.turbulence_influence_min = 0.05
	pm.turbulence_influence_max = 0.18
	pm.scale_min = 0.35
	pm.scale_max = 1.4
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.55))
	grow.add_point(Vector2(1, 1.35))
	var ct := CurveTexture.new()
	ct.curve = grow
	pm.scale_curve = ct
	b.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/bubble.gdshader")
	q.material = sm
	b.draw_pass_1 = q
	return b


## Bubbles leave the regulator while the diver breathes out, in step with
## the breathing sound for the local player.
## Tiny blue-green sparks that flare where a diver moves through the dark
## water of Zones 3–5 and fade a moment later.
## Marks the spot under the crosshair (or a point ahead in open water)
## for the whole team.
func _ping() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_ping < 600:
		return
	_last_ping = now
	var from := camera.global_position
	var dir := -camera.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 90.0)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var pos: Vector3 = hit.position - dir * 0.3 if hit else from + dir * 25.0
	var dv := get_tree().get_first_node_in_group("dive")
	if dv:
		dv.send_ping(peer_id, pos)
	if arms and fps_view:
		arms.poke()


func _make_plankton() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 70
	p.lifetime = 1.8
	p.randomness = 0.6
	p.emitting = false
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.6, 0.5, 0.9)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.02
	pm.initial_velocity_max = 0.15
	pm.gravity = Vector3.ZERO
	pm.damping_min = 0.5
	pm.damping_max = 1.0
	pm.scale_min = 0.4
	pm.scale_max = 1.0
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.0))
	curve.add_point(Vector2(0.08, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.03, 0.03)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.disable_fog = true
	m.albedo_color = Color(0.35, 0.95, 1.0)
	m.albedo_texture = _dot_texture()
	q.material = m
	p.draw_pass_1 = q
	add_child(p)
	return p


static func _dot_texture() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 32
	t.height = 32
	return t


func _update_bubbles() -> void:
	var bt := -1.0
	if is_local:
		bt = Sfx.breath_time()
	if bt < 0.0:
		bt = fposmod(_t * (1.35 if sprinting else 1.0) + float(peer_id % 7) * 0.6, 4.5)
	var exhale := bt > 1.65 and bt < 3.4
	var breathing_out := underwater and not dead and exhale
	# In first person the bubbles come past the mask; the body's own stream
	# would start inside the camera.
	bubbles.emitting = breathing_out and not (is_local and fps_view)
	if _plankton:
		var dt := maxf(get_process_delta_time(), 0.001)
		var spd := maxf(velocity.length(), global_position.distance_to(_plank_prev) / dt)
		_plank_prev = global_position
		_plankton.emitting = underwater and not dead and zone != null and zone.zone_index >= 3 and spd > 0.9
	if rig.head:
		bubbles.global_position = rig.head.global_transform * Vector3(0, -0.1, -0.24)
	var wl := zone.water_level_at(bubbles.global_position) if zone else 1000.0
	var sm := (bubbles.draw_pass_1 as QuadMesh).material as ShaderMaterial
	sm.set_shader_parameter("surface_y", wl)
	for fb in _fp_bubbles:
		fb.emitting = breathing_out and fps_view
		((fb.draw_pass_1 as QuadMesh).material as ShaderMaterial).set_shader_parameter("surface_y", wl)


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if not is_local:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens: float = GameState.settings.get("mouse_sensitivity", 0.0025)
		cam_yaw.rotation.y -= event.relative.x * sens
		var inv := -1.0 if GameState.settings.get("invert_y", false) else 1.0
		cam_pitch.rotation.x = clampf(cam_pitch.rotation.x - event.relative.y * sens * inv, -1.45, 1.3)
	if event.is_action_released("drop_item") and _charging:
		_release_throw()
	if dead or event is InputEventJoypadMotion:
		return  # triggers act on their edge in _pad_triggers
	if event.is_action_pressed("flashlight"):
		set_flashlight(not flashlight_on)
	elif event.is_action_pressed("ping"):
		_ping()
	elif event.is_action_pressed("tow"):
		if towing:
			stop_tow()
		elif focus is Diver and not (focus as Diver).dead:
			start_tow(focus)
		else:
			message.emit(Loc.t("msg_tow_none"))
	elif event.is_action_pressed("interact"):
		_interact()
	elif event.is_action_pressed("drop_item"):
		_begin_throw()
	elif event.is_action_pressed("slot_prev") or event.is_action_pressed("slot_next"):
		var st := 1 if event.is_action_pressed("slot_next") else -1
		select_slot(posmod(selected_slot + st, SLOTS), true)
	elif event is InputEventMouseButton and event.pressed and \
			event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var step := 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
		select_slot(posmod(selected_slot + step, SLOTS), true)
	else:
		for i in SLOTS:
			if event.is_action_pressed("slot_%d" % (i + 1)):
				# Take the item out; the same key again puts it away.
				select_slot(i, not (held and selected_slot == i))
				break


func _interact() -> void:
	if focus and is_instance_valid(focus):
		if arms:
			var at: Vector3 = (focus as Node3D).global_position if focus is Node3D else camera.global_position - camera.global_transform.basis.z
			if focus is LootCrate:
				at += Vector3.UP * 0.45
			arms.reach(at)
		focus.interact(self)
	elif held:
		begin_use(selected_slot)


var _rt_down := false

## The right trigger uses like X, once per squeeze.
func _pad_triggers() -> void:
	var rt := false
	for j in Input.get_connected_joypads():
		rt = rt or Input.get_joy_axis(j, JOY_AXIS_TRIGGER_RIGHT) > 0.5
	if rt and not _rt_down and not dead and not GameInput.menu_open:
		_interact()
	_rt_down = rt


## Right stick: turn rate grows with the stick (squared) and follows the
## mouse sensitivity setting.
func _pad_look(delta: float) -> void:
	var v := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if v == Vector2.ZERO:
		return
	var sens: float = GameState.settings.get("mouse_sensitivity", 0.0025)
	var rate := 3.0 * sens / 0.0025 * delta
	v *= v.length()
	cam_yaw.rotation.y -= v.x * rate
	var inv := -1.0 if GameState.settings.get("invert_y", false) else 1.0
	cam_pitch.rotation.x = clampf(cam_pitch.rotation.x - v.y * rate * 0.7 * inv, -1.45, 1.3)


func select_slot(i: int, hold: bool) -> void:
	if using != "":
		return
	selected_slot = i
	held = hold and inventory[i].kind != ""
	if held:
		Sfx.play("click", 1.4, -14.0)


func set_fps_view(on: bool) -> void:
	fps_view = on
	if on:
		spring.spring_length = 0.0
		spring.position = Vector3(0, 0.1, -0.12)
	else:
		spring.spring_length = 4.0
		spring.position = Vector3(0.55, 0.25, 0)
	rig.visible = true
	rig.set_fp(on)
	if not on:
		rig.position = Vector3.ZERO
	if arms:
		arms.visible = on


func set_flashlight(on: bool) -> void:
	if on and battery <= 0.0:
		message.emit(Loc.t("msg_battery_dead"))
		on = false
	if on != flashlight_on and is_local:
		Sfx.play("click")
	flashlight_on = on
	flashlight.visible = on


# ---------------------------------------------------------------- movement

func _physics_process(delta: float) -> void:
	if not is_local:
		_remote_physics(delta)
		return
	_jump_lock = maxf(0.0, _jump_lock - delta)
	_dive_lock = maxf(0.0, _dive_lock - delta)
	if dead:
		# The spirit is tied to the teammate it watches (no collision).
		towing = null
		towed_by_peer = 0
		velocity = Vector3.ZERO
		if spectate_target and is_instance_valid(spectate_target) and not spectate_target.dead:
			global_position = spectate_target.global_position
		_send_state(delta)
		return

	current_pocket = zone.pocket_at(global_position)
	var wl := zone.water_level_at(global_position)
	var head := global_position.y + HEAD_OFFSET
	var feet := global_position.y - BODY_HALF
	var was_under := underwater
	if feet > wl + 0.05:
		mode = Mode.LAND
	elif _dive_lock <= 0.0 and head >= wl - (0.3 if mode == Mode.SURFACE else 0.0):
		mode = Mode.SURFACE
	else:
		mode = Mode.SWIM
	underwater = mode == Mode.SWIM
	if was_under != underwater:
		_on_breathing_changed()

	var in2 := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	sprinting = Input.is_action_pressed("sprint") and in2.length() > 0.1 and not exhausted and stamina > 0.0
	var yaw_basis := Basis(Vector3.UP, cam_yaw.global_rotation.y)
	var mult := _speed_mult()

	var riding: bool = mode == Mode.SWIM and not dead and held and inventory[selected_slot].kind == "scooter" \
			and (scoot_override or (Input.is_action_pressed("interact") and focus == null)) and battery > 0.0
	if riding != scooting:
		scooting = riding
		if riding and battery <= 0.5:
			scooting = false
	match mode:
		Mode.SWIM when scooting:
			# The scooter pulls the diver where they look; it runs on the
			# flashlight battery.
			motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
			var sdir := -camera.global_transform.basis.z
			velocity = velocity.lerp(sdir * SCOOTER_SPEED * (0.4 + 0.6 * minf(1.0, battery / 10.0)), 1.0 - exp(-2.0 * delta))
			velocity += zone.current_at(global_position) * delta * 0.5
			battery = maxf(0.0, battery - 100.0 / SCOOTER_SECONDS * delta)
			if battery <= 0.0:
				message.emit(Loc.t("msg_scooter_dead"))
		Mode.SWIM:
			motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
			var dir: Vector3 = cam_pitch.global_transform.basis * Vector3(in2.x, 0.0, in2.y)
			dir += Vector3.UP * Input.get_axis("swim_down", "swim_up")
			if move_override != Vector3.ZERO:
				dir = move_override
			if dir.length() > 1.0:
				dir = dir.normalized()
			var spd := (SPRINT_SPEED if sprinting else SWIM_SPEED) * mult
			velocity = velocity.lerp(dir * spd, 1.0 - exp(-3.0 * delta))
			velocity += zone.current_at(global_position) * delta
			if dir.length() < 0.05:
				velocity.y -= 0.3 * delta  # slightly negative buoyancy
		Mode.SURFACE:
			motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
			var hdir := yaw_basis * Vector3(in2.x, 0.0, in2.y)
			if move_override != Vector3.ZERO:
				hdir = Vector3(move_override.x, 0.0, move_override.z).normalized()
				if move_override.y < -0.5:
					velocity.y = -3.0
					_dive_lock = 0.6
			var hspd := SWIM_SPEED * 0.8 * (1.5 if sprinting else 1.0) * mult
			var hv := Vector3(velocity.x, 0, velocity.z).lerp(hdir * hspd, 1.0 - exp(-3.0 * delta))
			velocity.x = hv.x
			velocity.z = hv.z
			if _jump_lock > 0.0:
				velocity.y -= GRAVITY * delta
			else:
				var target_vy := (wl - SURFACE_HOLD - global_position.y) * 5.0
				velocity.y = lerpf(velocity.y, target_vy, 1.0 - exp(-8.0 * delta))
			if Input.is_action_just_pressed("swim_up") and _jump_lock <= 0.0:
				velocity.y = 8.0  # climb out onto a ledge
				_jump_lock = 0.5
				if arms and _ledge_ahead(yaw_basis * Vector3.FORWARD, wl):
					arms.climb()
				Sfx.play("splash")
			elif Input.is_action_pressed("swim_down"):
				velocity.y = -3.0
				_dive_lock = 0.6
		Mode.LAND:
			motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
			var wdir := yaw_basis * Vector3(in2.x, 0.0, in2.y)
			if move_override != Vector3.ZERO:
				wdir = Vector3(move_override.x, 0.0, move_override.z).normalized()
			if not is_on_floor():
				# Hanging on an edge (a low box in a corner, a rim): do not let
				# the input press into it, so gravity slides the diver off
				# instead of leaving it perched there.
				for i in get_slide_collision_count():
					var cn := get_slide_collision(i).get_normal()
					var nh := Vector3(cn.x, 0.0, cn.z)
					if cn.y > 0.15 and nh.length() > 0.1:
						nh = nh.normalized()
						var into := wdir.dot(nh)
						if into < 0.0:
							wdir -= nh * into
			var wspd := (SPRINT_SPEED if sprinting else WALK_SPEED) * mult
			velocity.x = lerpf(velocity.x, wdir.x * wspd, 1.0 - exp(-10.0 * delta))
			velocity.z = lerpf(velocity.z, wdir.z * wspd, 1.0 - exp(-10.0 * delta))
			velocity.y -= GRAVITY * delta
			if is_on_floor() and Input.is_action_just_pressed("swim_up"):
				velocity.y = 6.0
	_tow_pull(delta)
	# Bump off creatures and teammates (a soft push, never a collider).
	velocity += Bodies.push_for(self, global_position + Vector3(0, 0.1, 0), delta)
	move_and_slide()
	var wants := in2.length() > 0.3 or move_override != Vector3.ZERO \
			or absf(Input.get_axis("swim_down", "swim_up")) > 0.3
	_check_stuck(delta, wants)
	_update_stats(delta)
	_send_state(delta)


# ---------------------------------------------------------------- anti-stuck

const STUCK_DIRS := [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK,
		Vector3(1, 1, 0), Vector3(-1, 1, 0), Vector3(0, 1, 1), Vector3(0, 1, -1),
		Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1)]


## Remembers safe spots while the diver moves freely. When the diver wants
## to move but has barely moved for a while, it checks whether it can move
## in any direction at all: pushing against a wall is fine, being wedged is
## not. A wedged diver is first pushed towards the freest direction, then
## put back on the last safe spot.
## Is there something to climb onto just ahead, at the water line?
func _ledge_ahead(fwd: Vector3, wl: float) -> bool:
	var from := global_position + fwd * 0.9 + Vector3(0, 1.4, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 2.2, 0))
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and (hit.position as Vector3).y > wl - 0.35


func _check_stuck(delta: float, wants: bool) -> void:
	_stuck_clock += delta
	_safe_clock += delta
	if _stuck_clock < 0.5:
		return
	var moved := global_position.distance_to(_stuck_ref)
	var free := get_slide_collision_count() == 0
	if moved > 0.6 and free and _safe_clock > 1.0 and current_pocket == null:
		_safe_clock = 0.0
		_safe_spots.append(global_position)
		if _safe_spots.size() > 12:
			_safe_spots.pop_front()
	var stalled := moved < 0.12
	if mode == Mode.LAND and not is_on_floor():
		stalled = moved < 0.05  # resting on a slope that is too steep to stand on
		wants = true
	if wants and stalled and not free:
		_stuck_t += _stuck_clock
	else:
		_stuck_t = 0.0
		_nudged = false
	_stuck_ref = global_position
	_stuck_clock = 0.0
	if _stuck_t >= 1.5 and not _nudged:
		var way := escape_direction()
		if way == Vector3.ZERO and (mode != Mode.LAND or is_on_floor()):
			_stuck_t = 0.0  # free to move somewhere: just pushing a wall (or a sofa)
			return
		if way == Vector3.ZERO and mode == Mode.LAND:
			# Caught on an edge (a rim, a steep lip): slide off it, away
			# from what the diver is touching, rather than hop in place.
			var n := Vector3.ZERO
			for i in get_slide_collision_count():
				n += get_slide_collision(i).get_normal()
			n.y = 0.0
			if n.length() > 0.05:
				way = (n.normalized() + Vector3.UP * 0.6).normalized()
		_nudged = true
		velocity = (way if way != Vector3.ZERO else Vector3.UP) * 5.0
	elif _stuck_t >= 4.0:
		unstuck()


## The freest direction when every short move collides, else ZERO.
func escape_direction() -> Vector3:
	var best := Vector3.ZERO
	var best_free := -1.0
	var all_blocked := true
	for d in STUCK_DIRS:
		var dir := (d as Vector3).normalized()
		var col := KinematicCollision3D.new()
		if not test_move(global_transform, dir * 0.6, col):
			all_blocked = false
			continue
		var travel := col.get_travel().length()
		if travel > best_free:
			best_free = travel
			best = dir
	return best if all_blocked else Vector3.ZERO


## Puts the diver back on the last safe spot (also from the pause menu).
func unstuck() -> void:
	set_meta("stuck_from", global_position)  # for the stuck/ship tests
	_stuck_t = 0.0
	_nudged = false
	var to := zone.spawn_point if zone else global_position + Vector3.UP
	while not _safe_spots.is_empty():
		var p: Vector3 = _safe_spots.pop_back()
		if p.distance_to(global_position) > 1.0:
			to = p
			break
	global_position = to
	velocity = Vector3.ZERO
	_stuck_ref = to
	message.emit(Loc.t("msg_unstuck"))


func _speed_mult() -> float:
	var m := 0.85 if towing else 1.0
	if health < 30.0:
		m *= 0.8
	if warmth < 25.0:
		m *= 0.85
	if exhausted:
		m *= 0.85
	return m


func _on_breathing_changed() -> void:
	if underwater:
		Sfx.play("splash")
	else:
		Sfx.play("gasp")
		if current_pocket:
			message.emit(Loc.t("msg_safe_room" if current_pocket.safe else "msg_air_pocket"))


# ---------------------------------------------------------------- networking

func _send_state(delta: float) -> void:
	if not Net.is_online():
		return
	_net_timer -= delta
	if _net_timer > 0.0:
		return
	_net_timer = 1.0 / NET_RATE
	var flags := (1 if flashlight_on else 0) | (2 if dead else 0) | (4 if underwater else 0) | (8 if sprinting else 0) | (16 if scooting else 0)
	_net_state.rpc(global_position, velocity, cam_yaw.rotation.y, cam_pitch.rotation.x,
			rig.rotation.y, mode, flags, int(oxygen), int(health), int(warmth), towing.peer_id if towing else 0)


@rpc("authority", "call_remote", "unreliable_ordered")
func _net_state(pos: Vector3, vel: Vector3, yaw: float, pitch: float, body_yaw: float,
		m: int, flags: int, o2: int, hp: int, warm: int, tow: int) -> void:
	if tow != _tow_peer:
		_tow_peer = tow
		towing = _diver_by_peer(tow)
	_net_pos = pos
	_net_vel = vel
	_net_body_yaw = body_yaw
	if not _net_has:
		global_position = pos
		_net_has = true
	cam_yaw.rotation.y = yaw
	cam_pitch.rotation.x = pitch
	mode = m as Mode
	var was_dead := dead
	set_flashlight(flags & 1 != 0)
	dead = flags & 2 != 0
	underwater = flags & 4 != 0
	sprinting = flags & 8 != 0
	scooting = flags & 16 != 0
	oxygen = o2
	health = hp
	warmth = warm
	if dead != was_dead:
		_shape.set_deferred("disabled", dead)
		rig.visible = not dead
		if dead:
			died.emit("death_generic")
		else:
			global_position = pos
			revived.emit()


func _remote_physics(delta: float) -> void:
	var target := _net_pos + _net_vel * 0.05
	if global_position.distance_to(target) > 6.0:
		global_position = target  # teleports (recall, unstuck, spirit switching)
	global_position = global_position.lerp(target, 1.0 - exp(-12.0 * delta))
	velocity = _net_vel
	rig.rotation.y = lerp_angle(rig.rotation.y, _net_body_yaw, 1.0 - exp(-10.0 * delta))


## Teammate interaction (GDD 11). E on a living diver: with a supply in
## hand that they need (oxygen, medkit, heat pack), use it on them; with any
## other item in hand, hand it over; empty-handed, share air from your own
## tank. Fallen divers come back at a safe room's recall pod (ReviveStation).
func get_prompt() -> String:
	if dead:
		return ""
	return Loc.t("prompt_share", [display_name])


func interact(by: Diver) -> void:
	if dead or by.dead:
		return
	var kind: String = by.inventory[by.selected_slot].kind if by.held else ""
	if kind != "":
		var treat := kind in TREATS and needs(kind)
		by._take_one(by.selected_slot)
		if treat:
			net_treat.rpc_id(peer_id, kind, by.display_name)
			by.message.emit(Loc.t("msg_treated", [Loc.t("item_" + kind), display_name]))
		else:
			net_gift.rpc_id(peer_id, kind, by.display_name, by._bag_leaving(kind))
			by.message.emit(Loc.t("msg_gave", [Loc.t("item_" + kind), display_name]))
		Sfx.play("pickup", 0.9)
		return
	if by.oxygen < SHARE_AMOUNT + 10.0:
		by.message.emit(Loc.t("msg_share_low"))
		return
	by.oxygen -= SHARE_AMOUNT
	net_give_oxygen.rpc_id(peer_id, SHARE_AMOUNT, by.display_name)
	by.message.emit(Loc.t("msg_shared", [display_name]))
	Sfx.play("hiss")


## Whether this diver could use that supply now (read from the synced stats
## on other peers).
func needs(kind: String) -> bool:
	match kind:
		"oxygen":
			return oxygen < 90.0
		"medkit":
			return health < 90.0
		"warmth":
			return warmth < 70.0
	return false


## Why this diver is in trouble ("" if not): low air, hurt, freezing or a
## call for help. Works on every peer from the synced stats.
func distress() -> String:
	if dead:
		return ""
	if underwater and oxygen < 25.0:
		return "air"
	if health < 30.0:
		return "hurt"
	if warmth < 20.0:
		return "cold"
	if help_t > 0.0:
		return "help"
	return ""


## On the receiving diver's own peer: a teammate handed over an item.
@rpc("any_peer", "call_local", "reliable")
func net_gift(kind: String, from_name: String, payload: Array = []) -> void:
	if not is_local or not Pickup.DEFS.has(kind):
		return
	gifts_received += 1
	message.emit(Loc.t("msg_got_gift", [from_name, Loc.t("item_" + kind)]))
	receive_item(kind, payload)


## On the treated diver's own peer: a teammate used a supply on us.
@rpc("any_peer", "call_local", "reliable")
func net_treat(kind: String, from_name: String) -> void:
	if not is_local:
		return
	if dead:
		receive_item(kind)
		return
	gifts_received += 1
	match kind:
		"oxygen":
			oxygen = minf(100.0, oxygen + 45.0)
			Sfx.play("hiss")
		"medkit":
			health = minf(100.0, health + 50.0)
			Sfx.play("pickup")
		"warmth":
			warmth = minf(100.0, warmth + 60.0)
			Sfx.play("pickup")
	message.emit(Loc.t("msg_got_treat", [from_name, Loc.t("item_" + kind)]))


## A short arm signal seen by the team (a wave with the free hand).
func signal_arm() -> void:
	rig.gesture = 1.6
	if arms and fps_view:
		arms.poke()


# ---------------------------------------------------------------- towing

func _diver_by_peer(id: int) -> Diver:
	if id == 0:
		return null
	for d in get_tree().get_nodes_in_group("divers"):
		if (d as Diver).peer_id == id:
			return d
	return null


## Clips a short line onto a teammate's harness and pulls them along.
func start_tow(t: Diver) -> void:
	if t == self or t == null or t.dead or dead:
		return
	towing = t
	Sfx.play("click", 0.8)
	message.emit(Loc.t("msg_tow_on", [t.display_name]))
	t.net_towed.rpc_id(t.peer_id, peer_id, true, display_name)


func stop_tow() -> void:
	if towing and is_instance_valid(towing):
		towing.net_towed.rpc_id(towing.peer_id, peer_id, false, display_name)
		message.emit(Loc.t("msg_tow_off", [towing.display_name]))
	towing = null


## On the towed diver's own peer: the line is clipped on or off.
@rpc("any_peer", "call_local", "reliable")
func net_towed(by_peer: int, on: bool, by_name: String) -> void:
	if not is_local:
		return
	if on:
		towed_by_peer = by_peer
		tows_received += 1
		message.emit(Loc.t("msg_towed", [by_name]))
	elif towed_by_peer == by_peer:
		towed_by_peer = 0


## On the towing diver's own peer: the line came loose at the other end.
@rpc("any_peer", "call_local", "reliable")
func net_tow_lost() -> void:
	if is_local and towing:
		message.emit(Loc.t("msg_tow_lost", [towing.display_name]))
		towing = null


## The towed diver is pulled to a spot just behind the one towing it; the
## line lets go if they drift too far apart, either dies or leaves the water.
func _tow_pull(delta: float) -> void:
	if towing and (not is_instance_valid(towing) or towing.dead or dead or mode != Mode.SWIM
			or towing.global_position.distance_to(global_position) > TOW_BREAK):
		if is_instance_valid(towing):
			towing.net_towed.rpc_id(towing.peer_id, peer_id, false, display_name)
			message.emit(Loc.t("msg_tow_lost", [towing.display_name]))
		towing = null
	if towed_by_peer == 0:
		return
	var t := _diver_by_peer(towed_by_peer)
	if t == null or t.dead or dead or mode != Mode.SWIM or t.global_position.distance_to(global_position) > TOW_BREAK:
		if t:
			t.net_tow_lost.rpc_id(t.peer_id)
		towed_by_peer = 0
		return
	var anchor := t.global_position + t.rig.global_transform.basis.z * 1.4
	var to := anchor - global_position
	if to.length() > 0.3:
		velocity = velocity.lerp((to * 2.2).limit_length(TOW_SPEED), 1.0 - exp(-4.0 * delta))


## The line, drawn on every peer from the hand of the one towing to the
## harness of the one towed.
func _update_rope() -> void:
	var on := towing != null and is_instance_valid(towing) and not towing.dead and not dead
	if not on:
		if _rope:
			_rope.visible = false
		return
	if _rope == null:
		_rope = MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.009
		cm.bottom_radius = 0.009
		cm.height = 1.0
		cm.radial_segments = 5
		cm.rings = 1
		_rope.mesh = cm
		_rope.material_override = BuildKit.smooth(Color(0.95, 0.6, 0.1), 0.3)
		_rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rope.top_level = true
		add_child(_rope)
	var a := global_position + rig.global_transform.basis.x * 0.3 + Vector3.UP * (0.1 if fps_view and is_local else 0.35)
	if fps_view and is_local:
		a = camera.global_position - camera.global_transform.basis.y * 0.45 + camera.global_transform.basis.x * 0.25
	var b := towing.global_position + Vector3.UP * 0.45
	var mid := (a + b) * 0.5
	var rl := maxf(0.05, a.distance_to(b))
	var up := (b - a) / rl
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	_rope.global_transform = Transform3D(Basis(side, up * rl, side.cross(up)), mid)
	_rope.visible = true


@rpc("any_peer", "call_local", "reliable")
func net_give_oxygen(amount: float, from_name: String) -> void:
	if not is_local or dead:
		return
	oxygen = minf(100.0, oxygen + amount)
	message.emit(Loc.t("msg_got_oxygen", [from_name]))
	Sfx.play("hiss")


## The host calls a fallen diver back at a recall pod.
@rpc("any_peer", "call_local", "reliable")
func net_revive(from_name: String, at: Vector3) -> void:
	if not is_local or not dead:
		return
	dead = false
	spectate_target = null
	global_position = at
	velocity = Vector3.ZERO
	_shape.set_deferred("disabled", false)
	health = 60.0
	oxygen = 100.0
	warmth = maxf(warmth, 60.0)
	stamina = 100.0
	strain = 0.0
	drowning = false
	_safe_spots.clear()
	_stuck_t = 0.0
	cam_pitch.rotation.x = 0.0
	camera.current = true
	rig.dead = false
	set_fps_view(true)
	message.emit(Loc.t("msg_revived", [from_name]))
	revived.emit()


# ---------------------------------------------------------------- survival stats

func depth() -> float:
	return maxf(0.0, Zone.SEA_LEVEL - global_position.y)


func _update_stats(delta: float) -> void:
	var d := depth()
	max_depth = maxf(max_depth, d)
	var diff := GameState.diff()
	var pk := current_pocket
	var breathing_air := not underwater

	# Oxygen (5.1). An air station within reach refills the tank instead.
	var station: AirStation = null
	if underwater:
		for n in get_tree().get_nodes_in_group("air_station"):
			if (n as Node3D).global_position.distance_to(global_position) < AirStation.REACH + 0.6:
				station = n
				break
	_warn_once("station", station != null, station == null, "msg_station")
	if station:
		station.users += 1
		oxygen = minf(100.0, oxygen + float(diff.station) * delta)
	elif underwater:
		var drain := 100.0 / TANK_SECONDS * float(diff.oxygen)
		if sprinting:
			drain *= 1.8
		drain *= 1.0 + strain / 100.0 * 0.6
		if buddy:
			drain *= 0.92  # calmer breathing next to a teammate
		oxygen = maxf(0.0, oxygen - drain * delta)
	elif pk:
		oxygen = minf(100.0, oxygen + pk.refill_rate * delta)
	drowning = underwater and oxygen <= 0.0
	if drowning:
		_hurt(9.0 * delta, "death_drown", false)
	_warn_once("low_o2", underwater and oxygen < 25.0, oxygen > 40.0, "msg_low_oxygen")

	# Stamina (5.2). What a diver carries weighs on it: sprinting drains
	# faster, rest recovers slower, and a heavy load tires even at a swim.
	var laden := clampf(load_weight() / LOAD_FULL, 0.0, 1.5)
	if sprinting:
		stamina -= 24.0 * (1.0 + laden * 0.9) * delta * (0.0 if stim_t > 0.0 else 1.0)
		if stamina <= 0.0:
			exhausted = true
	else:
		var regen := 15.0 * (0.4 if warmth < 35.0 else 1.0) * (1.0 - minf(laden, 1.0) * 0.55)
		if moving_hard() and stim_t <= 0.0:
			regen -= maxf(0.0, laden - 0.35) * 14.0
		stamina += regen * delta
		if stamina <= 0.0:
			exhausted = true
	if exhausted and stamina > 30.0:
		exhausted = false
	stamina = clampf(stamina, 0.0, 100.0)

	# Cold (5.4)
	if pk and pk.warm and breathing_air:
		warmth += 15.0 * delta
	elif mode != Mode.LAND:
		var temp := zone.water_temperature_at(global_position)
		warmth -= maxf(0.0, 21.0 - temp) * 0.06 * float(diff.cold) * delta
		if temp > 24.0:
			warmth += (temp - 24.0) * 0.8 * delta  # hot water (warm seeps, vents) warms
	else:
		warmth += 3.0 * delta
	warmth = clampf(warmth, 0.0, 100.0)
	if warmth <= 0.0:
		_hurt(2.5 * delta, "death_cold", false)
	_warn_once("cold", warmth < 25.0, warmth > 40.0, "msg_freezing")
	var icy := underwater and zone.in_cold_spot(global_position)
	_warn_once("cold_spot", icy, not icy, "msg_cold_spot")

	# Pressure strain, light version (5.5): never kills on its own.
	# Deeper zones count from their own base depth (the team is acclimatised
	# by the time it arrives), so Zone 2 is not one long strain warning.
	var rd := d - zone.strain_free_depth
	if underwater:
		if rd > 25.0:
			strain += (rd - 25.0) * 0.025 * float(diff.strain) * delta
		if velocity.y > 3.0 and d > 8.0:
			strain += (velocity.y - 3.0) * 2.0 * delta
		if rd < 12.0:
			strain -= 1.5 * delta
	else:
		strain -= 8.0 * delta
	if buddy and underwater:
		strain -= 1.2 * delta  # a teammate at your side steadies the breathing
	strain = clampf(strain, 0.0, 100.0)
	_warn_once("strain", strain > 50.0, strain < 30.0, "msg_strain")

	# Flashlight battery (5.7)
	if flashlight_on:
		battery = maxf(0.0, battery - 100.0 / BATTERY_SECONDS * delta)
		flashlight.light_energy = 7.0 * (0.25 if battery < 12.0 and randf() < 0.1 else 1.0)
		if battery <= 0.0:
			set_flashlight(false)

	# Safe room: rest and heal (5.6)
	if pk and pk.safe and breathing_air:
		health = minf(100.0, health + 6.0 * delta)
		_bank_valuables()


func _warn_once(id: String, condition: bool, reset: bool, key: String) -> void:
	if condition and not _warned.get(id, false):
		_warned[id] = true
		message.emit(Loc.t(key))
	elif reset:
		_warned[id] = false


func _hurt(amount: float, cause_key: String, flash: bool) -> void:
	if dead:
		return
	health -= amount
	if flash:
		damaged.emit(amount)
	if health <= 0.0:
		health = 0.0
		_die(cause_key)


## Called by hazards and creatures. Only the owning peer applies damage.
func take_damage(amount: float, push: Vector3 = Vector3.ZERO, msg_key: String = "") -> void:
	if dead or not is_local:
		return
	velocity += push
	if push.length() > 0.1:
		# Remember where the blow came from (for the HUD) and jolt the view.
		last_hit_dir = -push.normalized()
		last_hit_t = 1.0
	shake = minf(1.0, shake + 0.35 + amount * 0.02)
	if msg_key != "":
		message.emit(Loc.t(msg_key))
	Sfx.play("hurt")
	Sfx.alert(0.9)
	_hurt(amount * float(GameState.diff().damage), "death_generic", true)


## The body stays behind as remains with the diver's items scattered around
## it (so nothing important, like a power cell, is lost); the diver goes on
## as a spirit with an orbit camera.
func _die(cause_key: String) -> void:
	dead = true
	set_flashlight(false)
	bubbles.emitting = false
	drowning = false
	strain = 0.0
	rig.dead = true
	var dive := get_tree().get_first_node_in_group("dive")
	if dive:
		dive.announce_remains(peer_id, global_position, rig.rotation.y)
		var i := 0
		for sl in inventory:
			for k in int(sl.n):
				var a := float(i) * 2.4
				dive.request_drop(sl.kind, global_position + Vector3(cos(a), 0.3, sin(a)) * (0.5 + 0.12 * i),
						bag if sl.kind == "lootbag" else [])
				i += 1
		bag = []
	for j in SLOTS:
		inventory[j] = {"kind": "", "n": 0}
	_shape.set_deferred("disabled", true)
	set_fps_view(false)
	rig.visible = false
	died.emit(cause_key)


## Others see a fallen diver as a mermaid where its view comes from: at the
## orbit camera, which sits opposite to where the spirit looks, facing the
## teammate it follows. Every peer runs the same spring arm, so they agree.
func _update_ghost(delta: float) -> void:
	ghost.shown = dead and not is_local
	if not dead:
		return
	_excl_clock -= delta
	if _excl_clock <= 0.0:
		_excl_clock = 1.0
		spring.clear_excluded_objects()
		for d in get_tree().get_nodes_in_group("divers"):
			spring.add_excluded_object((d as CollisionObject3D).get_rid())
	if is_local:
		return
	var look := global_position + Vector3.UP * 0.3
	var at := camera.global_position
	if at.distance_to(look) < 1.2:
		at = look + (at - look).normalized() * 1.2
	ghost.follow(at, look, delta)
	if name_tag:
		name_tag.global_position = ghost.global_position + Vector3.UP * 0.55


# ---------------------------------------------------------------- items

static func stack_size(kind: String) -> int:
	return int(Pickup.DEFS[kind].get("stack", 3))


func item_count(kind: String) -> int:
	var n := 0
	for sl in inventory:
		if sl.kind == kind:
			n += int(sl.n)
	return n


func total_items() -> int:
	var n := 0
	for sl in inventory:
		n += int(sl.n)
	return n


func can_take(kind: String) -> bool:
	if kind == "lootbag" and has_bag():
		return false  # one sack per diver
	if Pickup.valuable(kind) and has_bag() and bag.size() < Pickup.BAG_CAP:
		return true
	for sl in inventory:
		if sl.kind == "" or (sl.kind == kind and int(sl.n) < stack_size(kind)):
			return true
	return false


## Swimming or walking along at a fair pace (load tires a diver then).
func moving_hard() -> bool:
	return velocity.length() > 1.6


func has_bag() -> bool:
	return item_count("lootbag") > 0


## What the diver carries, in kg-ish units: every item by its weight, the
## loot bag with everything in it. A full, heavy bag tires a diver fast.
func load_weight() -> float:
	var w := 0.0
	for sl in inventory:
		if sl.kind != "":
			w += Pickup.weight_of(sl.kind) * int(sl.n)
	for k in bag:
		w += Pickup.weight_of(str(k))
	return w


## Puts one item in the first stack with room, else the first empty slot
## (valuables go into the loot bag first, if there is one with room).
func add_item(kind: String) -> bool:
	if Pickup.valuable(kind) and has_bag() and bag.size() < Pickup.BAG_CAP:
		bag.append(kind)
		return true
	for sl in inventory:
		if sl.kind == kind and int(sl.n) < stack_size(kind):
			sl.n = int(sl.n) + 1
			return true
	for sl in inventory:
		if sl.kind == "":
			sl.kind = kind
			sl.n = 1
			return true
	return false


func remove_item(kind: String) -> bool:
	for i in range(SLOTS - 1, -1, -1):
		if inventory[i].kind == kind:
			_take_one(i)
			return true
	return false


func _take_one(i: int) -> void:
	inventory[i].n = int(inventory[i].n) - 1
	if int(inventory[i].n) <= 0:
		inventory[i] = {"kind": "", "n": 0}


## What a diver takes down to the next zone: the bag (minus power cells,
## which belong to the hatch they were found for) and the flashlight charge.
func carry_state() -> Dictionary:
	var inv: Array = []
	for s in inventory:
		inv.append({"kind": "", "n": 0} if s.kind == "cell" else s.duplicate())
	return {"inventory": inv, "battery": battery, "bag": bag.duplicate()}


func apply_carry(c: Dictionary) -> void:
	var inv: Array = c.get("inventory", [])
	for i in mini(inv.size(), inventory.size()):
		inventory[i] = {"kind": str(inv[i].get("kind", "")), "n": int(inv[i].get("n", 0))}
	battery = float(c.get("battery", battery))
	bag = []
	for k in c.get("bag", []):
		if Pickup.valuable(str(k)) and bag.size() < Pickup.BAG_CAP:
			bag.append(str(k))
	if not has_bag():
		bag = []


## The host hands us an item we asked for. If the inventory filled up in the
## meantime, it goes straight back into the water.
func receive_item(kind: String, payload: Array = []) -> void:
	if not add_item(kind):
		message.emit(Loc.t("msg_inv_full"))
		_drop(kind, payload)
		return
	if kind == "lootbag":
		bag = []
		for k in payload:
			if Pickup.valuable(str(k)) and bag.size() < Pickup.BAG_CAP:
				bag.append(str(k))
		if not bag.is_empty():
			message.emit(Loc.t("msg_bag", [bag.size(), Pickup.BAG_CAP]))
	if kind == "cell":
		message.emit(Loc.t("msg_cell_hint"))
	Sfx.play("pickup")


func use_slot(i: int) -> void:
	var kind: String = inventory[i].kind
	if not _usable(kind):
		return
	use_item(kind)


## Whether this item can be used now (says why not).
func _usable(kind: String) -> bool:
	if kind == "":
		return false
	if Pickup.DEFS[kind].has("money"):
		message.emit(Loc.t("msg_valuable"))
		return false
	if kind == "lootbag":
		message.emit(Loc.t("msg_bag", [bag.size(), Pickup.BAG_CAP]))
		return false
	if kind == "cell":
		message.emit(Loc.t("msg_cell_hint"))
		return false
	if kind == "scooter":
		return false  # ridden while E is held, not used up
	var full := {"oxygen": oxygen >= 99.0, "battery": battery >= 99.0, "medkit": health >= 99.0,
			"stim": stamina >= 99.0 and strain < 5.0 and health >= 99.0 and not exhausted}
	if full.get(kind, false):
		message.emit(Loc.t("msg_full"))
		return false
	return true


## E with an item in hand: play its use animation; it takes effect part way
## through (see USE_TIME), e.g. when the flare leaves the hand.
func begin_use(i: int) -> void:
	if using != "" or dead:
		return
	var kind: String = inventory[i].kind
	if not _usable(kind):
		return
	using = kind
	_use_t = 0.0
	_use_done = false
	if arms:
		arms.play_use(kind, float(USE_TIME[kind][0]))


func _update_use(delta: float) -> void:
	if using == "":
		return
	if dead or inventory[selected_slot].kind != using:
		using = ""
		if arms:
			arms.play_use("", 0.0)
		return
	_use_t += delta
	var tm: Array = USE_TIME[using]
	if not _use_done and _use_t >= float(tm[1]):
		_use_done = true
		use_item(using)
	if _use_t >= float(tm[0]):
		using = ""
		if inventory[selected_slot].kind == "":
			held = false


func use_item(kind: String) -> void:
	var name_text := Loc.t("item_" + kind)
	if item_count(kind) <= 0:
		message.emit(Loc.t("msg_none", [name_text]))
		return
	match kind:
		"oxygen":
			if oxygen >= 99.0:
				message.emit(Loc.t("msg_full"))
				return
			oxygen = minf(100.0, oxygen + 45.0)
			Sfx.play("hiss")
		"battery":
			if battery >= 99.0:
				message.emit(Loc.t("msg_full"))
				return
			battery = 100.0
			Sfx.play("click")
		"warmth":
			warmth = minf(100.0, warmth + 60.0)
			Sfx.play("pickup")
		"medkit":
			if health >= 99.0:
				message.emit(Loc.t("msg_full"))
				return
			health = minf(100.0, health + 50.0)
			Sfx.play("pickup")
		"flare":
			var dive := get_tree().get_first_node_in_group("dive")
			if dive:
				var fwd := -camera.global_transform.basis.z
				dive.request_flare(camera.global_position + fwd * 0.6, fwd * 7.0 + velocity * 0.5)
			Sfx.play("hiss", 1.6)
		"chemlight":
			var dive2 := get_tree().get_first_node_in_group("dive")
			if dive2:
				var fwd2 := -camera.global_transform.basis.z
				dive2.request_chemlight(camera.global_position + fwd2 * 0.6 - Vector3.UP * 0.2, peer_id)
			Sfx.play("click", 1.4)
		"stim":
			stamina = 100.0
			exhausted = false
			strain = maxf(0.0, strain - 40.0)
			health = minf(100.0, health + 10.0)
			stim_t = STIM_TIME
			Sfx.play("hiss", 2.2, -4.0)
			shake = maxf(shake, 0.4)
		"seeker":
			seek()
	remove_item(kind)


## The hand sonar: a ping that finds unopened crates (mimics show as such),
## power cells, treasure, spare air and air stations within SEEK_RANGE and
## keeps them on screen for SEEK_TIME (TeamLayer draws them).
func seek() -> void:
	seek_hits.clear()
	var here := global_position
	for n in zone.find_children("*", "", true, false):
		if not n is Node3D or (n as Node3D).global_position.distance_to(here) > SEEK_RANGE:
			continue
		if n is LootCrate and not (n as LootCrate).opened:
			seek_hits.append({"node": n, "kind": "mimic" if (n as LootCrate).mimic else "crate"})
		elif n is Pickup and (n as Pickup).kind in ["cell", "relic", "oxygen"]:
			seek_hits.append({"node": n, "kind": (n as Pickup).kind})
		elif n is AirStation:
			seek_hits.append({"node": n, "kind": "station"})
	seek_t = SEEK_TIME
	Sfx.play("sonar", 1.3, -4.0)
	SeaLife.disturb(get_tree(), here, 25.0)
	message.emit(Loc.t("msg_seek", [seek_hits.size()]))


func drop_slot(i: int) -> void:
	var kind: String = inventory[i].kind
	if kind == "":
		return
	_take_one(i)
	_drop(kind, _bag_leaving(kind))


## The loot bag goes with everything in it.
func _bag_leaving(kind: String) -> Array:
	if kind != "lootbag" or has_bag():
		return []
	var out := bag.duplicate()
	bag = []
	return out


# ---------------------------------------------------------------- throwing

const TOSS_TIME := 0.2    # a tap shorter than this just lets the item go
const CHARGE_TIME := 1.0  # held this long past the tap: full power
const THROW_MIN := 4.0    # m/s at the least power
const THROW_MAX := 15.0   # m/s at full power


## 0..1 while winding up a throw, -1 otherwise.
func throw_power() -> float:
	if not _charging:
		return -1.0
	return clampf((_charge_t - TOSS_TIME) / CHARGE_TIME, 0.0, 1.0)


func _begin_throw() -> void:
	if dead or using != "" or inventory[selected_slot].kind == "":
		return
	_charging = true
	_charge_t = 0.0


func _update_throw(delta: float) -> void:
	if not _charging:
		return
	if dead or using != "" or inventory[selected_slot].kind == "":
		_charging = false
		return
	_charge_t += delta


## Let go of the drop key: a quick tap tosses the item just ahead, holding
## it throws it along the aim, the farther the longer it was held.
func _release_throw() -> void:
	_charging = false
	var kind: String = inventory[selected_slot].kind
	if dead or kind == "":
		return
	var dive := get_tree().get_first_node_in_group("dive")
	if dive == null:
		return
	var tap := _charge_t < TOSS_TIME
	var power := clampf((_charge_t - TOSS_TIME) / CHARGE_TIME, 0.0, 1.0)
	_take_one(selected_slot)
	var payload := _bag_leaving(kind)
	var sink := str(Pickup.DEFS[kind].get("drift", "sink")) != "hover"
	var fwd := -camera.global_transform.basis.z
	var hand := camera.global_position + fwd * 0.45 + camera.global_transform.basis.x * 0.18 - camera.global_transform.basis.y * 0.15
	var path := PackedVector3Array()
	var dur := 0.35
	if tap:
		var flat := -cam_yaw.global_transform.basis.z
		path = _throw_path(hand, flat * 2.2 + Vector3.UP * 0.6, 0.35, sink)
	else:
		var speed := lerpf(THROW_MIN, THROW_MAX, power)
		path = _throw_path(hand, fwd * speed + Vector3.UP * (0.4 + power * 0.8), 3.2, sink)
		dur = (path.size() - 1) * THROW_STEP * 2.0
	dive.request_throw(kind, path, maxf(dur, 0.2), payload)
	if arms and fps_view:
		arms.play_use("toss" if tap else "throw", 0.42 if tap else 0.55)
	rig.throw_t = DiverRig.THROW_TIME
	Sfx.play_at("swish", hand, -6.0 if tap else -2.0, 1.2 - power * 0.3, 3.0, 25.0)


const THROW_STEP := 0.025


## Where a thrown item goes: water drag slows it fast and it sinks a little
## (in air it falls); it stops against rock, walls and props. Every second
## step is kept, so the points are THROW_STEP * 2 apart in time.
func _throw_path(from: Vector3, vel: Vector3, max_t: float, sink: bool = true) -> PackedVector3Array:
	var pts := PackedVector3Array([from])
	var p := from
	var v := vel
	var space := get_world_3d().direct_space_state
	var t := 0.0
	var k := 0
	while t < max_t:
		var wet := p.y < 0.0 or _in_water_at(p)
		if wet:
			v *= exp(-1.7 * THROW_STEP)
			if sink:
				v.y -= 1.6 * THROW_STEP
		else:
			v.y -= 9.8 * THROW_STEP
		var nxt := p + v * THROW_STEP
		var q := PhysicsRayQueryParameters3D.create(p, nxt)
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		if hit:
			p = (hit.position as Vector3) + (hit.normal as Vector3) * 0.25
			pts.append(p)
			break
		p = nxt
		t += THROW_STEP
		k += 1
		if k % 2 == 0:
			pts.append(p)
		if wet and v.length() < 0.5:
			break
	if pts[pts.size() - 1] != p:
		pts.append(p)
	return pts


## Under water at a point above the sea surface (air pockets aside, the
## deep zones are water up to their roof).
func _in_water_at(p: Vector3) -> bool:
	var dv := get_tree().get_first_node_in_group("dive")
	if dv == null or dv.zone == null:
		return true
	return (dv.zone as Zone).roof_height(p.x, p.z) != INF


## Let go of an item: a short toss out of the hand (animated, seen by every
## peer), then it sinks, hovers or drifts (Pickup.settle).
func _drop(kind: String, payload: Array = []) -> void:
	var dive := get_tree().get_first_node_in_group("dive")
	if dive == null:
		return
	var sink := str(Pickup.DEFS[kind].get("drift", "sink")) != "hover"
	var flat := -cam_yaw.global_transform.basis.z
	var hand := global_position + Vector3.UP * 0.35 + flat * 0.45
	if is_local and camera:
		hand = camera.global_position + (-camera.global_transform.basis.z) * 0.45 - camera.global_transform.basis.y * 0.15
	var path := _throw_path(hand, flat * 2.0 + Vector3.UP * 0.5, 0.35, sink)
	dive.request_throw(kind, path, 0.35, payload)
	if arms and fps_view:
		arms.play_use("toss", 0.42)
	rig.throw_t = DiverRig.THROW_TIME * 0.6


## Valuables are only worth something once they are carried into a safe room.
func _bank_valuables() -> void:
	var total := 0
	for k in bag:
		total += int(Pickup.DEFS[str(k)].money)
	bag = []
	for i in SLOTS:
		var sl := inventory[i]
		if sl.kind != "" and Pickup.DEFS[sl.kind].has("money"):
			total += int(Pickup.DEFS[sl.kind].money) * int(sl.n)
			inventory[i] = {"kind": "", "n": 0}
	if total > 0:
		money += total
		message.emit(Loc.t("msg_banked", [total]))
		Sfx.play("coin")


func _find_focus() -> Node:
	var best: Node = null
	var best_score := INF
	var fwd := -camera.global_transform.basis.z
	var origin := global_position + Vector3.UP * 0.4
	for n in get_tree().get_nodes_in_group("interactable"):
		if n == self or (n is Diver and n.dead):
			continue
		var to: Vector3 = n.global_position - origin
		var dist := to.length()
		if dist > 2.3:
			continue  # the prompt shows only within arm's reach
		var facing := fwd.dot(to / maxf(dist, 0.001))
		if dist > 1.3 and facing < 0.6:
			continue
		var score := dist - facing
		if score < best_score:
			best_score = score
			best = n
	return best


# ---------------------------------------------------------------- visuals

## Zone 3: racing along close to the cave floor kicks up silt (runs on every
## peer for every diver, from the synced sprint flag and position).
func _stir_silt(delta: float) -> void:
	if zone == null or zone.silt == null or dead or not underwater:
		return
	var moved := 0.0 if _silt_last == Vector3.INF else global_position.distance_to(_silt_last) / maxf(delta, 0.001)
	_silt_last = global_position
	_silt_t -= delta
	if _silt_t > 0.0 or not (sprinting or moved > SWIM_SPEED * 1.15):
		return
	var fl := zone.floor_height(global_position.x, global_position.z)
	var gap := global_position.y - fl
	if gap < 1.8:
		_silt_t = 0.3
		zone.silt.stir(Vector3(global_position.x, fl + 0.6, global_position.z), 1.0 - gap / 2.4)


func _process(delta: float) -> void:
	_t += delta
	help_t = maxf(0.0, help_t - delta)
	stim_t = maxf(0.0, stim_t - delta)
	seek_t = maxf(0.0, seek_t - delta)
	_stir_silt(delta)
	_update_rope()
	if is_local:
		_update_throw(delta)
	if is_local:
		buddy = false
		if not dead:
			for o in get_tree().get_nodes_in_group("divers"):
				if o != self and not (o as Diver).dead and (o as Diver).global_position.distance_to(global_position) < BUDDY_RANGE:
					buddy = true
					break
	if is_local and not GameInput.menu_open:
		_pad_look(delta)
	if is_local:
		_pad_triggers()
	if is_local:
		focus = null if dead else _find_focus()
		# Outline what we aim at, only when it is close.
		var want: Node = null
		if focus and not focus is Diver and (focus as Node3D).global_position.distance_to(global_position + Vector3.UP * 0.4) < OUTLINE_RANGE:
			want = focus
		if _outlined != null and not is_instance_valid(_outlined):
			_outlined = null
		if want != _outlined:
			Outline.set_on(_outlined, false)
			Outline.set_on(want, true)
			_outlined = want
		_update_use(delta)
		if held and inventory[selected_slot].kind == "":
			held = false
	var hv := Vector3(velocity.x, 0, velocity.z)
	var spd := velocity.length()
	# Swimming backwards: the body keeps facing where the diver looks.
	var look := -cam_yaw.global_transform.basis.z
	var going_back := is_local and hv.length() > 0.4 and hv.normalized().dot(Vector3(look.x, 0, look.z).normalized()) < -0.35
	if is_local and not dead:
		if going_back:
			rig.rotation.y = lerp_angle(rig.rotation.y, atan2(-look.x, -look.z), 1.0 - exp(-6.0 * delta))
		elif hv.length() > 0.4:
			rig.rotation.y = lerp_angle(rig.rotation.y, atan2(-hv.x, -hv.z), 1.0 - exp(-8.0 * delta))
		elif fps_view:
			# Idle in first person: turn the body slowly to the view.
			rig.rotation.y = lerp_angle(rig.rotation.y, atan2(-look.x, -look.z), 1.0 - exp(-1.5 * delta))
	rig.back = lerpf(rig.back, 1.0 if going_back else 0.0, 1.0 - exp(-4.0 * delta))
	# Body pose: lie horizontal along the swim direction.
	var target_pitch := 0.0
	if mode == Mode.SWIM and not dead:
		var vert := clampf(velocity.y / maxf(spd, 0.01), -1.0, 1.0)
		var horiz_pose := -1.35 * clampf(spd / 1.5, 0.35, 1.0)
		# Hanging still: a slight forward lean, upright in first person so
		# looking down shows your legs and fins below you.
		target_pitch = lerpf(horiz_pose, horiz_pose * 0.25, absf(vert)) if spd > 0.5 else (-0.08 if fps_view else -0.45)
		target_pitch = lerpf(target_pitch, -0.35, rig.back)
	rig.rotation.x = lerpf(rig.rotation.x, target_pitch, 1.0 - exp(-5.0 * delta))
	var k := 1.0 - exp(-6.0 * delta)
	rig.swim = lerpf(rig.swim, 1.0 if mode == Mode.SWIM else 0.0, k)
	rig.surface = lerpf(rig.surface, 1.0 if mode == Mode.SURFACE else 0.0, k)
	rig.walk = lerpf(rig.walk, 1.0 if mode == Mode.LAND else 0.0, k)
	if fps_view and not dead:
		# First person: the body hangs from the eyes, so looking down shows
		# your own chest, legs and fins where they really are.
		rig.global_position += camera.global_position - rig.eye_position()
	var max_spd := SPRINT_SPEED if sprinting else (WALK_SPEED if mode == Mode.LAND else SWIM_SPEED)
	rig.move = lerpf(rig.move, clampf(spd / max_spd, 0.0, 1.0) * (1.0 if spd > 0.4 else 0.0), k)
	rig.scooting = scooting
	rig.flashlight_on = flashlight_on
	rig.dead = dead
	if name_tag:
		name_tag.text = display_name + ("  ✝" if dead else "")
		name_tag.position = Vector3(0, 1.35, 0)
	_update_ghost(delta)
	if arms:
		arms.swim = rig.swim
		arms.surface = rig.surface
		arms.walk = rig.walk
		arms.move = rig.move
		arms.flashlight_on = flashlight_on
		arms.back = rig.back
		arms.held_kind = inventory[selected_slot].kind if (held or _charging) and not dead else ""
		arms.charge = throw_power()
		arms.scooting = scooting
		arms.depth = depth()
		arms.oxygen = oxygen
		# The head surges with the stroke: a slight widening of the view on
		# the shoot forward, a dip of the head on the pull.
		var motion := 1.0 if GameState.settings.get("head_motion", true) else 0.0
		camera.fov = float(GameState.settings.get("fov", 75.0)) + (arms.surge * 60.0 * motion if fps_view else 0.0)
		camera.rotation.x = (-arms.surge * 0.5 * motion if fps_view else 0.0)
		shake = maxf(0.0, shake - delta * 2.5)
		last_hit_t = maxf(0.0, last_hit_t - delta * 0.8)
		var tt := Time.get_ticks_msec() * 0.001
		camera.rotation.x += sin(tt * 47.0) * 0.03 * shake * shake
		camera.rotation.z = sin(tt * 39.0 + 1.0) * 0.04 * shake * shake
		if fps_view:
			flashlight.global_position = arms.torch_tip.global_position
		else:
			flashlight.position = Vector3(-0.35, -0.1, -0.4)
	_update_bubbles()
	# Pressure strain makes the view sway (5.5).
	var sway := maxf(0.0, strain - 40.0) / 60.0
	cam_pitch.rotation.z = sin(_t * 1.3) * 0.05 * sway
