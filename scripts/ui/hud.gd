class_name Hud
extends CanvasLayer
## Compact HUD (GDD 13), message feed, help, pause, death and zone-complete
## screens. All text comes from Loc so the language can change at any time.

signal retry_requested
signal new_dive_requested

var diver: Diver
var atmosphere: Atmosphere
var elapsed_func: Callable

var _fx: ColorRect
var _fx_mat: ShaderMaterial
var _info: Label
var _bars := {}
var _bar_labels := {}
var _inventory: Label
var _prompt: Label
var _status: Label
var _feed: VBoxContainer
var _help: PanelContainer
var _help_label: Label
var _overlay: PanelContainer
var _overlay_box: VBoxContainer
var _overlay_kind := ""
var _death_cause := ""
var _damage_flash := 0.0
var _help_timer := 25.0

const BARS := [
	["oxygen", "bar_oxygen", Color(0.3, 0.85, 1.0)],
	["stamina", "bar_stamina", Color(0.55, 0.95, 0.4)],
	["health", "bar_health", Color(1.0, 0.35, 0.35)],
	["warmth", "bar_warmth", Color(1.0, 0.65, 0.25)],
	["strain", "bar_strain", Color(0.75, 0.5, 1.0)],
	["battery", "bar_light", Color(1.0, 0.92, 0.35)],
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fx = ColorRect.new()
	_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_mat = ShaderMaterial.new()
	_fx_mat.shader = load("res://scripts/ui/screen_fx.gdshader")
	_fx.material = _fx_mat
	add_child(_fx)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_info = _label(root, 20)
	_info.position = Vector2(24, 18)

	var bars := VBoxContainer.new()
	bars.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bars.add_theme_constant_override("separation", 6)
	root.add_child(bars)
	for b in BARS:
		var row := HBoxContainer.new()
		bars.add_child(row)
		var l := _label(row, 16)
		l.custom_minimum_size = Vector2(110, 0)
		var pb := ProgressBar.new()
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(230, 16)
		pb.max_value = 100
		var fill := StyleBoxFlat.new()
		fill.bg_color = b[2]
		fill.set_corner_radius_all(4)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0, 0, 0, 0.45)
		bg.set_corner_radius_all(4)
		pb.add_theme_stylebox_override("fill", fill)
		pb.add_theme_stylebox_override("background", bg)
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(pb)
		_bars[b[0]] = pb
		_bar_labels[b[0]] = [l, b[1]]
	bars.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 24)

	_inventory = _label(root, 17)
	_inventory.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_inventory.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_inventory.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_inventory.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 24)

	_prompt = _label(root, 22)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_prompt.offset_top += 70
	_prompt.offset_bottom += 70

	_status = _label(root, 34)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_status.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 190)
	_status.modulate = Color(1.0, 0.4, 0.35)

	_feed = VBoxContainer.new()
	_feed.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_feed.custom_minimum_size = Vector2(700, 0)
	_feed.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 20)
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_feed)

	_help = _panel(root)
	_help.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_help_label = _label(_help, 16)
	_help.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 18)

	_overlay = _panel(root)
	_overlay.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_overlay.grow_vertical = Control.GROW_DIRECTION_BOTH
	_overlay.custom_minimum_size = Vector2(520, 0)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_overlay.visible = false
	_overlay_box = VBoxContainer.new()
	_overlay_box.add_theme_constant_override("separation", 12)
	_overlay.add_child(_overlay_box)

	diver.message.connect(show_message)
	diver.damaged.connect(func(_a: float) -> void: _damage_flash = 0.6)
	diver.died.connect(show_death)
	Loc.language_changed.connect(_rebuild_overlay)
	show_message(Loc.t("zone_name"))
	show_message(Loc.t("goal"))


func _label(parent: Node, font_size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _panel(parent: Node) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.06, 0.1, 0.82)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(18)
	sb.border_color = Color(0.3, 0.8, 0.9, 0.6)
	sb.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p


func show_message(text: String) -> void:
	var l := _label(_feed, 20)
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tw := create_tween()
	tw.tween_interval(2.8)
	tw.tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)
	while _feed.get_child_count() > 5:
		var old := _feed.get_child(0)
		_feed.remove_child(old)
		old.queue_free()


# ---------------------------------------------------------------- per frame

func _process(delta: float) -> void:
	if diver == null:
		return
	var lines: Array[String] = []
	lines.append(Loc.t("hud_depth", [diver.depth()]) + "    " + Loc.t("hud_max_depth", [diver.max_depth]))
	if atmosphere and atmosphere.use_day_cycle:
		lines.append(Loc.t("hud_time", [atmosphere.clock_text()]))
	lines.append(Loc.t("hud_money", [diver.money]))
	lines.append(Loc.t("hud_seed", [GameState.dive_seed]) + "  ·  " + Loc.t("diff_" + GameState.difficulty()))
	_info.text = "\n".join(lines)

	var values := {"oxygen": diver.oxygen, "stamina": diver.stamina, "health": diver.health,
			"warmth": diver.warmth, "strain": diver.strain, "battery": diver.battery}
	for k in _bars:
		_bars[k].value = values[k]
		_bar_labels[k][0].text = Loc.t(_bar_labels[k][1])
	var low_o2: bool = diver.oxygen < 25.0 and diver.underwater
	_bars["oxygen"].modulate.a = (0.4 + 0.6 * absf(sin(Time.get_ticks_msec() * 0.006))) if low_o2 else 1.0

	var inv := diver.inventory
	_inventory.text = "\n".join([
		Loc.t("inv_line", [1, Loc.t("item_oxygen"), inv.oxygen]),
		Loc.t("inv_line", [2, Loc.t("item_battery"), inv.battery]),
		Loc.t("inv_line", [3, Loc.t("item_warmth"), inv.warmth]),
		Loc.t("inv_line", [4, Loc.t("item_medkit"), inv.medkit]),
	])

	_prompt.text = diver.focus.get_prompt() if diver.focus and is_instance_valid(diver.focus) else ""
	_status.text = Loc.t("status_drowning") if diver.drowning else ""

	if _help_timer > 0.0:
		_help_timer -= delta
		if _help_timer <= 0.0:
			_help.visible = false
	_help_label.text = Loc.t("help_title") + "\n\n" + Loc.t("help_body")

	# Screen effects.
	_damage_flash = maxf(0.0, _damage_flash - delta)
	var tint := Color(0, 0, 0, 0)
	if _damage_flash > 0.0:
		tint = Color(0.8, 0.05, 0.05, _damage_flash)
	elif low_o2:
		tint = Color(0.0, 0.05, 0.25, 0.35 + 0.25 * sin(Time.get_ticks_msec() * 0.005))
	elif diver.warmth < 25.0:
		tint = Color(0.75, 0.9, 1.0, 0.35 * (1.0 - diver.warmth / 25.0))
	_fx_mat.set_shader_parameter("tint", tint)
	var s := maxf(0.0, diver.strain - 40.0) / 60.0
	_fx_mat.set_shader_parameter("blur", s * 1.5)
	_fx_mat.set_shader_parameter("wobble", s)
	_fx_mat.set_shader_parameter("vignette", 0.35 + (0.4 if diver.underwater else 0.0))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("language"):
		Loc.cycle_language()
	elif event.is_action_pressed("help"):
		_help.visible = not _help.visible
		_help_timer = 0.0
	elif event.is_action_pressed("pause"):
		if _overlay_kind == "pause":
			_close_pause()
		elif _overlay_kind == "":
			_open_overlay("pause")
			get_tree().paused = true
	elif event is InputEventMouseButton and event.pressed and _overlay_kind == "":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------------------------------------------------------------- overlays

func show_death(cause_key: String) -> void:
	_death_cause = cause_key
	_open_overlay("death")


func show_zone_complete() -> void:
	_open_overlay("complete")
	get_tree().paused = true


func _close_pause() -> void:
	get_tree().paused = false
	_overlay_kind = ""
	_overlay.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _open_overlay(kind: String) -> void:
	_overlay_kind = kind
	_overlay.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_rebuild_overlay()


func _rebuild_overlay() -> void:
	if _overlay_kind == "":
		return
	for c in _overlay_box.get_children():
		c.queue_free()
	match _overlay_kind:
		"pause":
			_title(Loc.t("pause_title"))
			_button(Loc.t("btn_resume"), _close_pause)
			_button(Loc.t("btn_language", [Loc.t("lang_name")]), Loc.cycle_language)
			_button(Loc.t("btn_difficulty", [Loc.t("diff_" + GameState.difficulty())]), func() -> void:
				GameState.cycle_difficulty()
				_rebuild_overlay())
			_button(Loc.t("btn_view", [Loc.t("view_fps" if diver.fps_view else "view_tps")]), func() -> void:
				diver.set_fps_view(not diver.fps_view)
				GameState.settings["fps_view"] = diver.fps_view
				GameState.save_settings()
				_rebuild_overlay())
			_button(Loc.t("btn_retry"), func() -> void: retry_requested.emit())
			_button(Loc.t("btn_new_dive"), func() -> void: new_dive_requested.emit())
			_button(Loc.t("btn_quit"), func() -> void: get_tree().quit())
		"death":
			_title(Loc.t("death_title"))
			_text(Loc.t(_death_cause))
			_text(Loc.t("hud_max_depth", [diver.max_depth]))
			_text(Loc.t("death_hint"))
			_button(Loc.t("btn_retry"), func() -> void: retry_requested.emit())
			_button(Loc.t("btn_new_dive"), func() -> void: new_dive_requested.emit())
		"complete":
			_title(Loc.t("complete_title"))
			var secs := int(elapsed_func.call()) if elapsed_func.is_valid() else 0
			_text(Loc.t("complete_body", [diver.max_depth, "%d:%02d" % [secs / 60, secs % 60], diver.money]))
			_text(Loc.t("complete_next"))
			_button(Loc.t("btn_new_dive"), func() -> void: new_dive_requested.emit())
			_button(Loc.t("btn_quit"), func() -> void: get_tree().quit())


func _title(text: String) -> void:
	var l := _label(_overlay_box, 38)
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.modulate = Color(0.6, 0.95, 1.0)


func _text(text: String) -> void:
	var l := _label(_overlay_box, 19)
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _button(text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 20)
	b.custom_minimum_size = Vector2(0, 42)
	b.pressed.connect(cb)
	_overlay_box.add_child(b)
