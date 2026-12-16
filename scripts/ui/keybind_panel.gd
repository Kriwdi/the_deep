class_name KeybindPanel
extends PanelContainer
## Controls: one row per action with the key that does it; click a key,
## then press the new one (Esc cancels). Used by the main menu and the
## pause menu; `closed` fires on Back.

signal closed

var _rows := {}      # action -> Button
var _waiting := ""   # action waiting for a key press


func _ready() -> void:
	custom_minimum_size = Vector2(860, 0)
	add_to_group("pad_focus")
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	var title := Label.new()
	title.text = Loc.t("controls_title")
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.6, 0.95, 1.0))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	# Two columns of rows (label, key) so the panel fits a 720p screen.
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 6)
	box.add_child(grid)
	for action in GameInput.REBINDABLE:
		var row := grid
		var l := Label.new()
		l.text = Loc.t("key_" + action)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var b := Button.new()
		b.custom_minimum_size = Vector2(120, 32)
		var act: String = action
		b.pressed.connect(func() -> void:
			_waiting = act
			_refresh())
		row.add_child(b)
		_rows[action] = b
	var pad := Label.new()
	pad.text = Loc.t("controls_pad")
	pad.add_theme_font_size_override("font_size", 14)
	pad.add_theme_color_override("font_color", Color(0.7, 0.8, 0.85))
	pad.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pad.custom_minimum_size = Vector2(840, 0)
	box.add_child(pad)
	var reset := Button.new()
	reset.text = Loc.t("controls_reset")
	reset.custom_minimum_size = Vector2(0, 38)
	reset.pressed.connect(func() -> void:
		GameInput.reset_binds()
		_waiting = ""
		_refresh())
	box.add_child(reset)
	var back := Button.new()
	back.text = Loc.t("btn_back")
	back.custom_minimum_size = Vector2(0, 38)
	back.pressed.connect(func() -> void:
		_waiting = ""
		closed.emit())
	box.add_child(back)
	_refresh()


func _refresh() -> void:
	for action in _rows:
		var b: Button = _rows[action]
		b.text = Loc.t("controls_press") if action == _waiting else GameInput.key_name(GameInput.key_of(action))


func _input(event: InputEvent) -> void:
	if _waiting == "" or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode
		if k != KEY_ESCAPE:
			GameInput.set_bind(_waiting, k)
		_waiting = ""
		_refresh()
		get_viewport().set_input_as_handled()
