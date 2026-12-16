class_name MainMenu
extends Node3D
## Main menu over a live underwater scene: solo, host, join, settings and
## the saved profile.

signal solo_pressed
signal host_pressed
signal join_pressed(address: String)

const BG_SEED := 4242

var _bg: Node3D
var _zone: Zone
var _atmo: Atmosphere
var _cam: Camera3D
var _t := 0.0
var _layer: CanvasLayer
var _name_edit: LineEdit
var _ip_edit: LineEdit
var _status: Label
var _box: VBoxContainer
var _profile_label: Label
var _buttons := {}
var _opt_buttons: Array = []
var _opt_panel: PanelContainer


func _ready() -> void:
	_layer = CanvasLayer.new()
	add_child(_layer)
	Loc.language_changed.connect(refresh)
	visibility_changed.connect(_on_visibility)
	_build_ui()
	_build_bg()


func _on_visibility() -> void:
	_layer.visible = visible
	if visible:
		if _bg == null:
			_build_bg()
	elif _bg:
		_bg.queue_free()
		_bg = null


func _build_bg() -> void:
	_bg = Node3D.new()
	add_child(_bg)
	_zone = Zone.new()
	_zone.seed_value = BG_SEED
	_bg.add_child(_zone)
	_atmo = Atmosphere.new()
	_atmo.time_of_day = 0.45
	_atmo.use_day_cycle = false
	_bg.add_child(_atmo)
	_cam = Camera3D.new()
	_cam.fov = 70.0
	_cam.far = 400.0
	_bg.add_child(_cam)
	_cam.current = true


func _process(delta: float) -> void:
	if _bg == null:
		return
	_t += delta
	# Slow flight along the reef terraces into the wreck basin.
	var k := 0.06 + _t * 0.0016
	if k > 0.42:
		_t = 0.0
	var pos := _zone.route_point(k) + Vector3(sin(_t * 0.1) * 2.0, 1.0 + sin(_t * 0.23) * 0.8, 0)
	_cam.global_position = pos
	var ahead := _zone.route_point(k + 0.03)
	_cam.look_at(Vector3(ahead.x, pos.y - 2.5, ahead.z))
	_atmo.update_for(pos, _zone, delta)


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiStyle.theme()
	_layer.add_child(root)

	var shade := ColorRect.new()
	shade.color = Color(0, 0.02, 0.05, 0.35)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)

	var title := UiStyle.label(root, "DEEP", 120, Color(0.75, 0.97, 1.0))
	title.add_theme_constant_override("outline_size", 14)
	title.add_theme_color_override("font_outline_color", Color(0.0, 0.12, 0.2, 0.9))
	title.position = Vector2(80, 50)
	var sub := UiStyle.label(root, "", 22, Color(0.6, 0.9, 1.0))
	sub.position = Vector2(86, 200)
	sub.set_meta("key", "menu_subtitle")

	var panel := PanelContainer.new()
	panel.position = Vector2(80, 250)
	panel.custom_minimum_size = Vector2(460, 0)
	root.add_child(panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 10)
	panel.add_child(_box)

	var name_row := HBoxContainer.new()
	_box.add_child(name_row)
	var nl := UiStyle.label(name_row, "", 18)
	nl.set_meta("key", "menu_name")
	nl.custom_minimum_size = Vector2(110, 0)
	_name_edit = LineEdit.new()
	_name_edit.max_length = 20
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var saved: String = GameState.settings.get("player_name", "")
	_name_edit.text = saved if saved != "" else "Diver%d" % (randi() % 900 + 100)
	name_row.add_child(_name_edit)

	_buttons.solo = _button("menu_solo", func() -> void: _save(); solo_pressed.emit())
	_buttons.host = _button("menu_host", func() -> void: _save(); host_pressed.emit())
	var join_row := HBoxContainer.new()
	_box.add_child(join_row)
	_ip_edit = LineEdit.new()
	_ip_edit.text = GameState.settings.get("last_ip", "127.0.0.1")
	_ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_row.add_child(_ip_edit)
	var jb := Button.new()
	jb.set_meta("key", "menu_join")
	jb.pressed.connect(func() -> void:
		GameState.settings["last_ip"] = _ip_edit.text.strip_edges()
		_save()
		join_pressed.emit(_ip_edit.text.strip_edges()))
	join_row.add_child(jb)
	_buttons.join = jb

	_box.add_child(HSeparator.new())
	_buttons.difficulty = _button("", func() -> void: GameState.cycle_difficulty(); refresh())
	_buttons.start_zone = _button("", func() -> void: GameState.cycle_start_zone(); refresh())
	_buttons.options = _button("btn_options", func() -> void:
		_opt_panel.visible = not _opt_panel.visible)
	# The options open in a second column beside the menu.
	_opt_panel = PanelContainer.new()
	_opt_panel.position = Vector2(560, 250)
	_opt_panel.custom_minimum_size = Vector2(400, 0)
	_opt_panel.visible = false
	root.add_child(_opt_panel)
	var obox := VBoxContainer.new()
	obox.add_theme_constant_override("separation", 10)
	_opt_panel.add_child(obox)
	var ot := UiStyle.label(obox, "", 24, Color(0.6, 0.95, 1.0))
	ot.set_meta("key", "options_title")
	for id in Options.IDS:
		var oid: String = id
		var ob := _button("", func() -> void:
			Options.cycle(oid)
			if oid == "graphics" and _atmo:
				_atmo.apply_quality()
			refresh())
		ob.set_meta("opt", oid)
		ob.custom_minimum_size = Vector2(0, 40)
		_box.remove_child(ob)
		obox.add_child(ob)
		_opt_buttons.append(ob)
	var kb := Button.new()
	kb.set_meta("key", "btn_controls")
	kb.custom_minimum_size = Vector2(0, 40)
	kb.pressed.connect(func() -> void:
		_opt_panel.visible = false
		var kp := KeybindPanel.new()
		root.add_child(kp)
		kp.position = Vector2(400, 140)
		kp.closed.connect(func() -> void:
			kp.queue_free()
			_opt_panel.visible = true))
	obox.add_child(kb)
	_buttons.language = _button("", Loc.cycle_language)
	_buttons.quit = _button("menu_quit", func() -> void: get_tree().quit())

	_status = UiStyle.label(_box, "", 17, Color(1.0, 0.85, 0.5))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(420, 0)

	var right := PanelContainer.new()
	right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 60)
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right.custom_minimum_size = Vector2(420, 0)
	root.add_child(right)
	var rbox := VBoxContainer.new()
	rbox.add_theme_constant_override("separation", 10)
	right.add_child(rbox)
	var pt := UiStyle.label(rbox, "", 26, Color(0.6, 0.95, 1.0))
	pt.set_meta("key", "menu_profile")
	_profile_label = UiStyle.label(rbox, "", 18)
	rbox.add_child(HSeparator.new())
	var hint := UiStyle.label(rbox, "", 15, Color(0.75, 0.85, 0.9))
	hint.set_meta("key", "menu_net_hint")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(380, 0)

	var ver := UiStyle.label(root, "v" + str(ProjectSettings.get_setting("application/config/version", "")), 14, Color(0.6, 0.7, 0.75))
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	ver.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ver.grow_vertical = Control.GROW_DIRECTION_BEGIN
	refresh()


func _button(key: String, cb: Callable) -> Button:
	var b := Button.new()
	if key != "":
		b.set_meta("key", key)
	b.custom_minimum_size = Vector2(0, 44)
	b.pressed.connect(cb)
	_box.add_child(b)
	return b


func _save() -> void:
	GameState.settings["player_name"] = player_name()
	GameState.save_settings()


func player_name() -> String:
	var n := _name_edit.text.strip_edges()
	return n if n != "" else "Diver"


func set_status(text: String) -> void:
	_status.text = text


func refresh() -> void:
	if _box == null:
		return
	_apply_keys(_layer)
	_buttons.difficulty.text = Loc.t("btn_difficulty_menu", [Loc.t("diff_" + str(GameState.settings.get("difficulty", "normal")))])
	_buttons.start_zone.text = Loc.t("btn_start_zone", [GameState.start_zone(), Loc.t("zone_short_%d" % GameState.start_zone())])
	for b in _opt_buttons:
		(b as Button).text = Options.text(str(b.get_meta("opt")))
	_buttons.language.text = Loc.t("btn_language", [Loc.t("lang_name")])
	var p := GameState.profile
	_profile_label.text = Loc.t("menu_profile_body", [int(p.coins), float(p.best_depth), int(p.dives), int(p.zones_completed)])


func _apply_keys(n: Node) -> void:
	for c in n.get_children():
		if c.has_meta("key"):
			c.text = Loc.t(c.get_meta("key"))
		_apply_keys(c)
