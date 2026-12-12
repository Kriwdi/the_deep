class_name Diver
extends CharacterBody3D
## The player's diver: swimming, surface and walking movement, third/first
## person camera, flashlight, and survival stats (GDD section 5).
## Everything that is multiplayer-relevant goes through the "divers" group so
## that up to six divers can share one zone later.

signal died(cause_key: String)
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

var zone: Zone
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
var sprinting := false
var drowning := false
var money := 0
var max_depth := 0.0
var inventory := {"oxygen": 1, "battery": 0, "warmth": 0, "medkit": 0}
var flashlight_on := false
var fps_view := false
var current_pocket: AirPocket = null
var focus: Node = null  # interactable currently in reach

var cam_yaw: Node3D
var cam_pitch: Node3D
var spring: SpringArm3D
var camera: Camera3D
var flashlight: SpotLight3D
var model: Node3D
var mask: MeshInstance3D
var bubbles: GPUParticles3D

var _jump_lock := 0.0
var _dive_lock := 0.0
var _t := 0.0
var _warned := {}


func _ready() -> void:
	add_to_group("divers")
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = BODY_HALF * 2.0
	cs.shape = cap
	add_child(cs)
	floor_snap_length = 0.3
	_build_model()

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
	camera.near = 0.05
	spring.add_child(camera)
	camera.current = true

	flashlight = SpotLight3D.new()
	flashlight.spot_range = 40.0
	flashlight.spot_angle = 26.0
	flashlight.spot_attenuation = 0.8
	flashlight.light_energy = 7.0
	flashlight.light_color = Color(1.0, 0.96, 0.85)
	flashlight.shadow_enabled = true
	flashlight.position = Vector3(0.2, 0.05, -0.35)
	flashlight.visible = false
	cam_pitch.add_child(flashlight)

	bubbles = GPUParticles3D.new()
	bubbles.amount = 10
	bubbles.lifetime = 2.5
	bubbles.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 25.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 1.2
	pm.gravity = Vector3(0, 1.5, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.3
	bubbles.process_material = pm
	var bm := SphereMesh.new()
	bm.radius = 0.04
	bm.height = 0.08
	bm.radial_segments = 6
	bm.rings = 3
	bm.material = BuildKit.mat(Color(0.85, 0.95, 1.0), 0.4, 0.6)
	bubbles.draw_pass_1 = bm
	bubbles.position = Vector3(0, HEAD_OFFSET, -0.2)
	add_child(bubbles)

	set_fps_view(bool(GameState.settings.get("fps_view", false)))
	mask.visible = false


func _build_model() -> void:
	model = Node3D.new()
	model.name = "Model"
	add_child(model)
	var suit := Color.from_hsv(randf(), 0.75, 0.95)
	var dark := Color(0.12, 0.13, 0.16)
	var torso := CapsuleMesh.new()
	torso.radius = 0.32
	torso.height = 1.1
	BuildKit.mesh(model, torso, Vector3(0, 0.05, 0), BuildKit.mat(suit))
	var head := SphereMesh.new()
	head.radius = 0.24
	head.height = 0.48
	BuildKit.mesh(model, head, Vector3(0, 0.68, 0), BuildKit.mat(Color(0.95, 0.78, 0.62)))
	var visor := BoxMesh.new()
	visor.size = Vector3(0.36, 0.2, 0.12)
	mask = BuildKit.mesh(model, visor, Vector3(0, 0.72, -0.2), BuildKit.mat(Color(0.25, 0.85, 1.0), 0.6, 0.8))
	BuildKit.mesh(model, BuildKit.cylinder(0.15, 0.15, 0.7, 10), Vector3(0, 0.15, 0.33), BuildKit.mat(Color(1.0, 0.82, 0.15)))
	for sx in [-0.14, 0.14]:
		var leg := CapsuleMesh.new()
		leg.radius = 0.11
		leg.height = 0.7
		BuildKit.mesh(model, leg, Vector3(sx, -0.7, 0), BuildKit.mat(dark))
		var fin := BoxMesh.new()
		fin.size = Vector3(0.22, 0.04, 0.5)
		BuildKit.mesh(model, fin, Vector3(sx, -1.02, -0.18), BuildKit.mat(suit.darkened(0.3)))
	for sx in [-0.4, 0.4]:
		var arm := CapsuleMesh.new()
		arm.radius = 0.09
		arm.height = 0.65
		BuildKit.mesh(model, arm, Vector3(sx, 0.1, 0), BuildKit.mat(suit.darkened(0.15)))


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens: float = GameState.settings.get("mouse_sensitivity", 0.0025)
		cam_yaw.rotation.y -= event.relative.x * sens
		cam_pitch.rotation.x = clampf(cam_pitch.rotation.x - event.relative.y * sens, -1.45, 1.3)
	if dead:
		return
	if event.is_action_pressed("flashlight"):
		set_flashlight(not flashlight_on)
	elif event.is_action_pressed("toggle_view"):
		set_fps_view(not fps_view)
		GameState.settings["fps_view"] = fps_view
		GameState.save_settings()
	elif event.is_action_pressed("interact"):
		if focus and is_instance_valid(focus):
			focus.interact(self)
	elif event.is_action_pressed("use_oxygen"):
		use_item("oxygen")
	elif event.is_action_pressed("use_battery"):
		use_item("battery")
	elif event.is_action_pressed("use_warmth"):
		use_item("warmth")
	elif event.is_action_pressed("use_medkit"):
		use_item("medkit")


func set_fps_view(on: bool) -> void:
	fps_view = on
	if on:
		spring.spring_length = 0.0
		spring.position = Vector3(0, 0.12, -0.15)
	else:
		spring.spring_length = 4.0
		spring.position = Vector3(0.55, 0.25, 0)
	model.visible = not on


func set_flashlight(on: bool) -> void:
	if on and battery <= 0.0:
		message.emit(Loc.t("msg_battery_dead"))
		on = false
	flashlight_on = on
	flashlight.visible = on


# ---------------------------------------------------------------- movement

func _physics_process(delta: float) -> void:
	_jump_lock = maxf(0.0, _jump_lock - delta)
	_dive_lock = maxf(0.0, _dive_lock - delta)
	if dead:
		motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
		velocity = velocity.lerp(Vector3(0, -0.4, 0), 1.0 - exp(-1.5 * delta))
		move_and_slide()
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

	match mode:
		Mode.SWIM:
			motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
			var dir: Vector3 = cam_pitch.global_transform.basis * Vector3(in2.x, 0.0, in2.y)
			dir += Vector3.UP * Input.get_axis("swim_down", "swim_up")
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
			elif Input.is_action_pressed("swim_down"):
				velocity.y = -3.0
				_dive_lock = 0.6
		Mode.LAND:
			motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
			var wdir := yaw_basis * Vector3(in2.x, 0.0, in2.y)
			var wspd := (SPRINT_SPEED if sprinting else WALK_SPEED) * mult
			velocity.x = lerpf(velocity.x, wdir.x * wspd, 1.0 - exp(-10.0 * delta))
			velocity.z = lerpf(velocity.z, wdir.z * wspd, 1.0 - exp(-10.0 * delta))
			velocity.y -= GRAVITY * delta
			if is_on_floor() and Input.is_action_just_pressed("swim_up"):
				velocity.y = 6.0
	move_and_slide()
	_update_stats(delta)


func _speed_mult() -> float:
	var m := 1.0
	if health < 30.0:
		m *= 0.8
	if warmth < 25.0:
		m *= 0.85
	if exhausted:
		m *= 0.85
	return m


func _on_breathing_changed() -> void:
	mask.visible = underwater or fps_view
	bubbles.emitting = underwater
	if underwater:
		message.emit(Loc.t("msg_mask_on"))
	else:
		message.emit(Loc.t("msg_mask_off"))
		if current_pocket:
			message.emit(Loc.t("msg_safe_room" if current_pocket.safe else "msg_air_pocket"))


# ---------------------------------------------------------------- survival stats

func depth() -> float:
	return maxf(0.0, Zone.SEA_LEVEL - global_position.y)


func _update_stats(delta: float) -> void:
	var d := depth()
	max_depth = maxf(max_depth, d)
	var diff := GameState.diff()
	var pk := current_pocket
	var breathing_air := not underwater

	# Oxygen (5.1)
	if underwater:
		var drain := 100.0 / TANK_SECONDS * float(diff.oxygen)
		if sprinting:
			drain *= 1.8
		drain *= 1.0 + strain / 100.0 * 0.6
		oxygen = maxf(0.0, oxygen - drain * delta)
	elif pk:
		oxygen = minf(100.0, oxygen + pk.refill_rate * delta)
	drowning = underwater and oxygen <= 0.0
	if drowning:
		_hurt(9.0 * delta, "death_drown", false)
	_warn_once("low_o2", underwater and oxygen < 25.0, oxygen > 40.0, "msg_low_oxygen")

	# Stamina (5.2)
	if sprinting:
		stamina -= 24.0 * delta
		if stamina <= 0.0:
			exhausted = true
	else:
		stamina += 15.0 * delta * (0.4 if warmth < 35.0 else 1.0)
	if exhausted and stamina > 30.0:
		exhausted = false
	stamina = clampf(stamina, 0.0, 100.0)

	# Cold (5.4)
	if pk and pk.warm and breathing_air:
		warmth += 15.0 * delta
	elif mode != Mode.LAND:
		var temp := zone.water_temperature(d)
		warmth -= maxf(0.0, 21.0 - temp) * 0.06 * float(diff.cold) * delta
	else:
		warmth += 3.0 * delta
	warmth = clampf(warmth, 0.0, 100.0)
	if warmth <= 0.0:
		_hurt(2.5 * delta, "death_cold", false)
	_warn_once("cold", warmth < 25.0, warmth > 40.0, "msg_freezing")

	# Pressure strain, light version (5.5): never kills on its own.
	if underwater:
		if d > 25.0:
			strain += (d - 25.0) * 0.025 * float(diff.strain) * delta
		if velocity.y > 3.0 and d > 8.0:
			strain += (velocity.y - 3.0) * 2.0 * delta
		if d < 12.0:
			strain -= 1.5 * delta
	else:
		strain -= 8.0 * delta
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


## Called by hazards and creatures.
func take_damage(amount: float, push: Vector3 = Vector3.ZERO, msg_key: String = "") -> void:
	if dead:
		return
	velocity += push
	if msg_key != "":
		message.emit(Loc.t(msg_key))
	_hurt(amount * float(GameState.diff().damage), "death_generic", true)


func _die(cause_key: String) -> void:
	dead = true
	set_flashlight(false)
	bubbles.emitting = false
	model.rotation = Vector3(0, model.rotation.y, PI * 0.5)
	died.emit(cause_key)


# ---------------------------------------------------------------- items

func receive_item(kind: String, def: Dictionary) -> void:
	if def.has("money"):
		money += int(def.money)
		message.emit(Loc.t("msg_money", [int(def.money)]))
	else:
		inventory[kind] = int(inventory.get(kind, 0)) + 1
		message.emit(Loc.t("msg_picked", [Loc.t(def.key)]))


func use_item(kind: String) -> void:
	var name_text := Loc.t("item_" + kind)
	if int(inventory.get(kind, 0)) <= 0:
		message.emit(Loc.t("msg_none", [name_text]))
		return
	match kind:
		"oxygen":
			if oxygen >= 99.0:
				message.emit(Loc.t("msg_full"))
				return
			oxygen = minf(100.0, oxygen + 45.0)
		"battery":
			battery = 100.0
		"warmth":
			warmth = minf(100.0, warmth + 60.0)
		"medkit":
			if health >= 99.0:
				message.emit(Loc.t("msg_full"))
				return
			health = minf(100.0, health + 50.0)
	inventory[kind] -= 1
	message.emit(Loc.t("msg_used", [name_text]))


func _find_focus() -> Node:
	var best: Node = null
	var best_score := INF
	var fwd := -camera.global_transform.basis.z
	var origin := global_position + Vector3.UP * 0.4
	for n in get_tree().get_nodes_in_group("interactable"):
		var to: Vector3 = n.global_position - origin
		var dist := to.length()
		if dist > 3.0:
			continue
		var facing := fwd.dot(to / maxf(dist, 0.001))
		if dist > 1.6 and facing < 0.5:
			continue
		var score := dist - facing
		if score < best_score:
			best_score = score
			best = n
	return best


# ---------------------------------------------------------------- visuals

func _process(delta: float) -> void:
	_t += delta
	focus = null if dead else _find_focus()
	var hv := Vector3(velocity.x, 0, velocity.z)
	if hv.length() > 0.4 and not dead:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-hv.x, -hv.z), 1.0 - exp(-8.0 * delta))
	var target_pitch := 0.0
	if mode == Mode.SWIM and not dead:
		target_pitch = -1.25 * clampf(velocity.length() / SWIM_SPEED, 0.0, 1.0)
	if not dead:
		model.rotation.x = lerpf(model.rotation.x, target_pitch, 1.0 - exp(-5.0 * delta))
	# Pressure strain makes the view sway (5.5).
	var sway := maxf(0.0, strain - 40.0) / 60.0
	cam_pitch.rotation.z = sin(_t * 1.3) * 0.05 * sway
