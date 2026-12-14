class_name Hud
extends CanvasLayer
## Compact HUD (GDD 13), team list, message feed, help, pause, death,
## team-lost and zone-complete screens. All text comes from Loc so the
## language can change at any time.

var dive: Dive
var diver: Diver
var atmosphere: Atmosphere

var _fx_mat: ShaderMaterial
var _info: Label
var _team: Label
var _bars := {}
var _bar_labels := {}
var _icons: ItemIcons
var _slots: Array[Dictionary] = []  # {panel, icon, count, style}
var _slot_kinds: Array[String] = []
var _item_name: Label
var _item_name_t := 0.0
var _last_selected := -1
var _map: DiveMap
var _prompt: Label
var _status: Label
var _banner: Label
var _feed: VBoxContainer
var _help: PanelContainer
var _help_label: Label
var _overlay: PanelContainer
var _overlay_box: VBoxContainer
var _overlay_kind := ""
var _death_cause := ""
var _dead_banner := false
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
	var fx := ColorRect.new()
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_mat = ShaderMaterial.new()
	_fx_mat.shader = load("res://scripts/ui/screen_fx.gdshader")
	fx.material = _fx_mat
	add_child(fx)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiStyle.theme()
	add_child(root)

	var top_left := VBoxContainer.new()
	top_left.position = Vector2(24, 18)
	top_left.add_theme_constant_override("separation", 12)
	top_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_left)
	_info = _label(top_left, 20)
	_team = _label(top_left, 17)

	var bars := VBoxContainer.new()
	bars.add_theme_constant_override("separation", 6)
	bars.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(bars)
	for b in BARS:
		var row := HBoxContainer.new()
		bars.add_child(row)
		var l := _label(row, 16)
		l.custom_minimum_size = Vector2(120, 0)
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

	_build_hotbar(root)
	if dive and dive.zone:
		_map = DiveMap.new()
		_map.zone = dive.zone
		_map.dive = dive
		_map.visible = false
		root.add_child(_map)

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

	_banner = _label(root, 24)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 170)
	_banner.modulate = Color(1.0, 0.75, 0.6)

	_feed = VBoxContainer.new()
	_feed.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_feed.custom_minimum_size = Vector2(700, 0)
	_feed.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 20)
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_feed)

	_help = PanelContainer.new()
	root.add_child(_help)
	_help.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_help_label = _label(_help, 16)
	_help.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 18)

	_overlay = PanelContainer.new()
	root.add_child(_overlay)
	_overlay.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_overlay.grow_vertical = Control.GROW_DIRECTION_BOTH
	_overlay.custom_minimum_size = Vector2(540, 0)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_overlay.visible = false
	_overlay_box = VBoxContainer.new()
	_overlay_box.add_theme_constant_override("separation", 12)
	_overlay.add_child(_overlay_box)

	diver.message.connect(show_message)
	diver.damaged.connect(func(_a: float) -> void: _damage_flash = 0.6)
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
	if dive.cells_in >= Zone.CELLS_NEEDED:
		lines.append(Loc.t("hud_cells_done"))
	else:
		var carried := diver.item_count("cell")
		lines.append(Loc.t("hud_cells", [dive.cells_in, Zone.CELLS_NEEDED])
				+ (Loc.t("hud_cells_carried", [carried]) if carried > 0 else ""))
	lines.append(Loc.t("hud_seed", [GameState.dive_seed]) + "  ·  " + Loc.t("diff_" + GameState.difficulty()))
	_info.text = "\n".join(lines)

	var team: Array[String] = []
	for d in dive.divers():
		if d == diver:
			continue
		if d.dead:
			team.append(Loc.t("team_dead", [d.display_name]))
		else:
			team.append(Loc.t("team_line", [d.display_name, int(d.oxygen), int(d.health), d.depth()]))
	_team.text = (Loc.t("team_title") + "\n" + "\n".join(team)) if not team.is_empty() else ""

	var values := {"oxygen": diver.oxygen, "stamina": diver.stamina, "health": diver.health,
			"warmth": diver.warmth, "strain": diver.strain, "battery": diver.battery}
	for k in _bars:
		_bars[k].value = values[k]
		_bar_labels[k][0].text = Loc.t(_bar_labels[k][1])
	var low_o2: bool = diver.oxygen < 25.0 and diver.underwater and not diver.dead
	_bars["oxygen"].modulate.a = (0.4 + 0.6 * absf(sin(Time.get_ticks_msec() * 0.006))) if low_o2 else 1.0

	_update_hotbar(delta)
	if _map:
		_map.track(delta)

	_prompt.text = diver.focus.get_prompt() if diver.focus and is_instance_valid(diver.focus) else ""
	_status.text = Loc.t("status_drowning") if diver.drowning else ""
	_banner.text = ""
	if _dead_banner and diver.dead and _overlay_kind != "lost":
		var v := dive.view_diver()
		_banner.text = Loc.t("death_banner", [Loc.t(_death_cause)]) + "\n" + \
				(Loc.t("spectating", [v.display_name]) if v != diver else Loc.t("death_hint"))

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
	elif diver.warmth < 25.0 and not diver.dead:
		tint = Color(0.75, 0.9, 1.0, 0.35 * (1.0 - diver.warmth / 25.0))
	_fx_mat.set_shader_parameter("tint", tint)
	var s := maxf(0.0, diver.strain - 40.0) / 60.0 if not diver.dead else 0.0
	_fx_mat.set_shader_parameter("blur", s * 1.5)
	_fx_mat.set_shader_parameter("wobble", s)
	var vd := dive.view_diver()
	_fx_mat.set_shader_parameter("vignette", 0.35 + (0.4 if vd and vd.underwater else 0.0))


# ---------------------------------------------------------------- inventory bar

func _build_hotbar(root: Control) -> void:
	_icons = ItemIcons.new()
	add_child(_icons)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_END
	col.add_theme_constant_override("separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(col)
	_item_name = _label(col, 18)
	_item_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(bar)
	for i in Diver.SLOTS:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.02, 0.07, 0.1, 0.55)
		style.set_corner_radius_all(10)
		style.set_border_width_all(2)
		style.border_color = Color(0.6, 0.8, 0.9, 0.25)
		var panel := Panel.new()
		panel.custom_minimum_size = Vector2(78, 78)
		panel.add_theme_stylebox_override("panel", style)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_child(panel)
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 6
		icon.offset_top = 6
		icon.offset_right = -6
		icon.offset_bottom = -6
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(icon)
		var key := _label(panel, 13)
		key.text = str(i + 1)
		key.position = Vector2(7, 3)
		key.modulate = Color(1, 1, 1, 0.6)
		var count := _label(panel, 17)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		count.offset_left = -40
		count.offset_top = -26
		count.offset_right = -7
		count.offset_bottom = -3
		_slots.append({"panel": panel, "icon": icon, "count": count, "style": style})
		_slot_kinds.append("")
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 22)


func _update_hotbar(delta: float) -> void:
	for i in Diver.SLOTS:
		var sl: Dictionary = diver.inventory[i]
		var ui: Dictionary = _slots[i]
		if _slot_kinds[i] != sl.kind:
			_slot_kinds[i] = sl.kind
			ui.icon.texture = _icons.icon(sl.kind) if sl.kind != "" else null
		ui.count.text = ("×%d" % sl.n) if int(sl.n) > 1 else ""
		var sel := i == diver.selected_slot
		var st: StyleBoxFlat = ui.style
		st.border_color = Color(0.55, 0.95, 1.0, 0.95) if sel else Color(0.6, 0.8, 0.9, 0.25)
		st.set_border_width_all(3 if sel else 2)
		st.bg_color = Color(0.05, 0.16, 0.2, 0.7) if sel else Color(0.02, 0.07, 0.1, 0.55)
		ui.panel.scale = Vector2.ONE * (1.06 if sel else 1.0)
		ui.panel.pivot_offset = ui.panel.size * 0.5
	if diver.selected_slot != _last_selected:
		_last_selected = diver.selected_slot
		_item_name_t = 2.5
	_item_name_t = maxf(0.0, _item_name_t - delta)
	var k: String = diver.inventory[diver.selected_slot].kind
	_item_name.text = Loc.t(Pickup.DEFS[k].key) if k != "" else ""
	_item_name.modulate.a = clampf(_item_name_t, 0.0, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("language"):
		Loc.cycle_language()
	elif event.is_action_pressed("map") and _map and _overlay_kind == "":
		_map.visible = not _map.visible
	elif event.is_action_pressed("help"):
		_help.visible = not _help.visible
		_help_timer = 0.0
	elif event.is_action_pressed("pause"):
		if _overlay_kind == "pause":
			_close_pause()
		elif _overlay_kind == "":
			_open_overlay("pause")
			if not Net.is_online():
				get_tree().paused = true
	elif event is InputEventMouseButton and event.pressed and _overlay_kind == "":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------------------------------------------------------------- overlays

func show_death(cause_key: String) -> void:
	_death_cause = cause_key
	_dead_banner = true


func hide_death() -> void:
	_dead_banner = false


func show_team_lost() -> void:
	_open_overlay("lost")


func show_zone_complete() -> void:
	_open_overlay("complete")
	if not Net.is_online():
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


func _app() -> Node:
	return dive.get_parent()


func _rebuild_overlay() -> void:
	if _overlay_kind == "":
		return
	for c in _overlay_box.get_children():
		c.queue_free()
	var host := multiplayer.is_server()
	match _overlay_kind:
		"pause":
			_title(Loc.t("pause_title"))
			_button(Loc.t("btn_resume"), _close_pause)
			if diver and not diver.dead:
				_button(Loc.t("btn_unstuck"), func() -> void:
					diver.unstuck()
					_close_pause())
			_button(Loc.t("btn_language", [Loc.t("lang_name")]), Loc.cycle_language)
			if not Net.is_online():
				_button(Loc.t("btn_difficulty", [Loc.t("diff_" + GameState.difficulty())]), func() -> void:
					GameState.cycle_difficulty()
					GameState.session_difficulty = GameState.settings.difficulty
					_rebuild_overlay())
			_button(Loc.t("btn_view", [Loc.t("view_fps" if diver.fps_view else "view_tps")]), func() -> void:
				diver.set_fps_view(not diver.fps_view)
				GameState.settings["fps_view"] = diver.fps_view
				GameState.save_settings()
				_rebuild_overlay())
			_button(Loc.t("btn_graphics", [Loc.t("gfx_" + str(GameState.settings.get("graphics", "high")))]), func() -> void:
				GameState.settings["graphics"] = "low" if GameState.settings.get("graphics", "high") == "high" else "high"
				GameState.save_settings()
				atmosphere.apply_quality()
				_rebuild_overlay())
			if host:
				_button(Loc.t("btn_retry"), func() -> void: _app().host_restart(false))
				_button(Loc.t("btn_new_dive"), func() -> void: _app().host_restart(true))
			_button(Loc.t("btn_leave"), func() -> void: _app().leave_to_menu())
			_button(Loc.t("btn_quit"), func() -> void: get_tree().quit())
		"lost":
			_title(Loc.t("lost_title"))
			_text(Loc.t(_death_cause) if _death_cause != "" else "")
			_text(Loc.t("hud_max_depth", [diver.max_depth]))
			_host_or_wait(host, true)
		"complete":
			_title(Loc.t("complete_title"))
			var secs := int(dive.elapsed)
			_text(Loc.t("complete_body", [diver.max_depth, "%d:%02d" % [secs / 60, secs % 60], diver.money]))
			_text(Loc.t("complete_banked", [int(GameState.profile.coins)]))
			_text(Loc.t("complete_next"))
			_host_or_wait(host, false)


func _host_or_wait(host: bool, allow_retry: bool) -> void:
	if host:
		if allow_retry:
			_button(Loc.t("btn_retry"), func() -> void: _app().host_restart(false))
		_button(Loc.t("btn_new_dive"), func() -> void: _app().host_restart(true))
	else:
		_text(Loc.t("wait_host"))
	_button(Loc.t("btn_leave"), func() -> void: _app().leave_to_menu())


func _title(text: String) -> void:
	var l := _label(_overlay_box, 38)
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.modulate = Color(0.6, 0.95, 1.0)


func _text(text: String) -> void:
	if text == "":
		return
	var l := _label(_overlay_box, 19)
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _button(text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 44)
	b.pressed.connect(cb)
	_overlay_box.add_child(b)
