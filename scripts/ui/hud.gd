class_name Hud
extends CanvasLayer
## Compact HUD (GDD 13), team list, message feed, help, pause, death,
## team-lost and zone-complete screens. All text comes from Loc so the
## language can change at any time.

var dive: Dive
var diver: Diver
var atmosphere: Atmosphere

var _fx_mat: ShaderMaterial
var _strip: InfoStrip
var _fps: Label
var _fps_t := 0.0
var _computer: DiveComputer
var _compass: CompassBar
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
var _help_grid: GridContainer
var _help_lang := ""
var _overlay: PanelContainer
var _dim: ColorRect
var _keybind: KeybindPanel
var _tip: PanelContainer
var _tip_label: Label
var _tip_t := 0.0       # seconds the shown tip stays up
var _tip_check := 1.0   # seconds to the next look for a tip
var _under_t := 0.0     # seconds spent under water this dive
var _log_t := 1.0       # seconds to the next logbook look-round
var _overlay_box: VBoxContainer
var _overlay_kind := ""
var _death_cause := ""
var _dead_banner := false
var _damage_flash := 0.0
var _help_timer := 14.0
var _wheel: CalloutWheel
const TREATS_TIP := ["oxygen", "medkit", "warmth"]
var _team_layer: TeamLayer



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

	# Top left: hatch power, coins, clock and the team, drawn as icons.
	_strip = InfoStrip.new()
	_strip.hud = self
	root.add_child(_strip)
	_strip.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_strip.offset_left = 22
	_strip.offset_top = 16
	_strip.offset_right = 22 + 420
	_strip.offset_bottom = 16 + 220

	# Top right: the frame rate, when asked for in the options.
	_fps = _label(root, 13)
	_fps.modulate = Color(0.75, 0.95, 1.0, 0.8)
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_fps.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 6)

	# Bottom left: the dive computer.
	_computer = DiveComputer.new()
	_computer.diver = diver
	root.add_child(_computer)
	# Explicit offsets: the combined minimum size is not known yet here.
	_computer.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_computer.offset_left = 22
	_computer.offset_right = 22 + DiveComputer.W
	_computer.offset_top = -22 - DiveComputer.H
	_computer.offset_bottom = -22

	# Top centre: heading tape.
	_compass = CompassBar.new()
	_compass.dive = dive
	root.add_child(_compass)
	_compass.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_compass.offset_left = -CompassBar.W * 0.5
	_compass.offset_right = CompassBar.W * 0.5
	_compass.offset_top = 10
	_compass.offset_bottom = 10 + CompassBar.H

	_build_hotbar(root)
	if dive and dive.zone and not dive.lobby:
		_map = DiveMap.new()
		_map.zone = dive.zone
		_map.dive = dive
		_map.visible = false
		root.add_child(_map)
		_compass.map = _map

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
	_feed.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 78)
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_feed)

	# Controls: a compact two-column card (key, action), top right.
	_help = PanelContainer.new()
	var hs := StyleBoxFlat.new()
	hs.bg_color = Color(0.02, 0.06, 0.08, 0.62)
	hs.set_corner_radius_all(8)
	hs.set_content_margin_all(8)
	hs.border_color = Color(0.4, 0.8, 0.9, 0.25)
	hs.set_border_width_all(1)
	_help.add_theme_stylebox_override("panel", hs)
	root.add_child(_help)
	_help.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var hb := VBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	_help.add_child(hb)
	_help_label = _label(hb, 11)
	_help_label.modulate = Color(0.6, 0.9, 1.0)
	_help_grid = GridContainer.new()
	_help_grid.columns = 2
	_help_grid.add_theme_constant_override("h_separation", 8)
	_help_grid.add_theme_constant_override("v_separation", -3)
	hb.add_child(_help_grid)
	_help.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 14)

	_build_tip(root)
	_team_layer = TeamLayer.new()
	_team_layer.dive = dive
	_team_layer.hud = self
	root.add_child(_team_layer)
	_team_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pings := PingLayer.new()
	root.add_child(pings)
	pings.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wheel = CalloutWheel.new()
	_wheel.dive = dive
	_wheel.z_index = 15  # over the title card, under the menus
	root.add_child(_wheel)
	_wheel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Menus sit above everything else on screen, over a dimmed view.
	_dim = ColorRect.new()
	_dim.color = Color(0.0, 0.02, 0.04, 0.5)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.z_index = 19
	_dim.visible = false
	root.add_child(_dim)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay = PanelContainer.new()
	_overlay.z_index = 20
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
	var zi: int = dive.zone.zone_index
	# The controls card and the goal lines show the first time only (H and
	# the sonar map keep them at hand), so the screen stays clear.
	_help.visible = first_time("help")
	if dive.lobby:
		show_title(Loc.t("lobby_top"), Loc.t("lobby_title"), Loc.t("lobby_sub"), 1.0)
		if first_time("goal_lobby"):
			show_message(Loc.t("lobby_goal"))
		return
	var bi: String = dive.zone.biome
	show_title(Loc.t("zone_title_top", [zi]), Biome.title(bi), Biome.depths(bi), 1.5)
	if first_time("goal_" + bi):
		show_message(Biome.goal(bi))
	if dive.zone.supply_crate and not dive.zone.supply_crate.opened and first_time("supply"):
		show_message(Biome.supply_msg(bi))
	if dive.zone.arrival_beacon and not dive.zone.arrival_beacon.on and first_time("beacon"):
		show_message(Loc.t("msg_beacon_find"))


## A big centred title card that fades in, holds and fades out: the zone's
## name on arrival, and the next zone's when the way down opens.
func show_title(top: String, big: String, sub: String, delay: float = 0.0) -> void:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_bottom = -220
	var cols := [Color(0.55, 0.93, 1.0), Color(0.95, 0.97, 1.0), Color(0.7, 0.8, 0.85)]
	var sizes := [24, 64, 22]
	var texts := [top, big, sub]
	for i in 3:
		var l := _label(box, sizes[i])
		l.text = texts[i]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_color", cols[i])
		l.add_theme_constant_override("outline_size", 8)
		if i == 1:
			var line := ColorRect.new()
			line.color = Color(0.45, 0.93, 1.0, 0.7)
			line.custom_minimum_size = Vector2(0, 2)
			line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			box.add_child(line)
			var lw := create_tween()
			lw.tween_interval(delay)
			lw.tween_property(line, "custom_minimum_size:x", 420.0, 1.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	box.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_interval(maxf(delay - 1.8, 0.0))
	# The swell peaks as the title lands.
	tw.tween_callback(Sfx.play.bind("arrive", 1.0, -4.0))
	tw.tween_interval(minf(delay, 1.8))
	tw.tween_property(box, "modulate:a", 1.0, 1.2)
	tw.tween_interval(3.5)
	tw.tween_property(box, "modulate:a", 0.0, 1.5)
	tw.tween_callback(box.queue_free)


## A small translucent panel in the HUD style (dark glass, cyan rim).
func _hud_panel(parent: Node) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.01, 0.05, 0.08, 0.55)
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(0)
	sb.border_width_left = 3
	sb.border_color = Color(0.45, 0.93, 1.0, 0.8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


func _label(parent: Node, font_size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func show_message(text: String) -> void:
	# A repeat of a line still on screen (a hazard ticking) restarts its fade.
	for c in _feed.get_children():
		if c is Label and (c as Label).text == text and not c.is_queued_for_deletion():
			var old_tw: Tween = c.get_meta("tw", null)
			if old_tw:
				old_tw.kill()
			c.modulate.a = 1.0
			c.set_meta("tw", _fade(c))
			return
	var l := _label(_feed, 17)
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_meta("tw", _fade(l))
	while _feed.get_child_count() > 3:
		var old := _feed.get_child(0)
		_feed.remove_child(old)
		old.queue_free()


func _fade(l: Label) -> Tween:
	var tw := create_tween()
	tw.tween_interval(2.4)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)
	return tw


# ---------------------------------------------------------------- per frame

func _process(delta: float) -> void:
	if diver == null:
		return
	if dive.lobby:
		_strip.lines = (dive.zone as Lobby).hud_lines()
	_fps_t -= delta
	if _fps_t <= 0.0:
		_fps_t = 0.5
		var on := bool(GameState.settings.get("show_fps", false))
		_fps.visible = on
		if on:
			_fps.text = "%d FPS · %.1f ms" % [Engine.get_frames_per_second(), 1000.0 / maxf(1.0, Engine.get_frames_per_second())]
	# The spirit watches its teammate's computer.
	var vd0 := dive.view_diver()
	_computer.diver = vd0 if vd0 else diver
	var low_o2: bool = diver.oxygen < 25.0 and diver.underwater and not diver.dead

	_update_hotbar(delta)
	if _map:
		_map.track(delta)

	_prompt.text = diver.focus.get_prompt() if diver.focus and is_instance_valid(diver.focus) else ""
	_status.text = Loc.t("status_drowning") if diver.drowning else ""
	_banner.text = ""
	if _dead_banner and diver.dead and _overlay_kind != "lost":
		var v := dive.view_diver()
		_banner.text = Loc.t("death_banner", [Loc.t(_death_cause)]) + "\n" + \
				(Loc.t("spectating", [v.display_name]) if v != diver else Loc.t("death_hint")) + \
				"\n" + Loc.t("ghost_hint")

	if _help_timer > 0.0:
		_help_timer -= delta
		if _help_timer <= 0.0:
			_help.visible = false
	if _help.visible and _help_lang != Loc.t("help_title") + help_text():
		_fill_help()

	_update_tips(delta)
	GameInput.menu_open = _overlay_kind != "" or (_wheel != null and _wheel.open)
	_log_t -= delta
	if _log_t <= 0.0:
		_log_t = 0.5
		if not dive.lobby:
			var found: Array[String] = []
			for e in Logbook.scan(diver):
				found.append(Loc.t("log_" + e))
			if not found.is_empty():
				show_message(Loc.t("msg_logbook", [", ".join(found)]))
				Sfx.play("discover", 1.0, -6.0)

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
	if diver.last_hit_t > 0.0 and diver.camera:
		var cb := diver.camera.global_transform.basis
		var hd := Vector2(diver.last_hit_dir.dot(cb.x), -diver.last_hit_dir.dot(cb.z))
		if hd.length() > 0.05:
			_fx_mat.set_shader_parameter("hit_dir", hd.normalized())
	_fx_mat.set_shader_parameter("hit", diver.last_hit_t * 0.85 if not diver.dead else 0.0)
	var s := maxf(0.0, diver.strain - 40.0) / 60.0 if not diver.dead else 0.0
	_fx_mat.set_shader_parameter("blur", s * 1.5)
	_fx_mat.set_shader_parameter("wobble", s)
	var vd := dive.view_diver()
	_fx_mat.set_shader_parameter("vignette", 0.35 + (0.4 if vd and vd.underwater else 0.0))


## Fills the controls card from the help text: one row per "key – action"
## line (the hints in between are left to the tips).
func _fill_help() -> void:
	var txt := help_text()
	_help_lang = Loc.t("help_title") + txt
	_help_label.text = Loc.t("help_title")
	for c in _help_grid.get_children():
		c.queue_free()
	for line in txt.split("\n"):
		var parts := line.split(" – ", true, 1)
		if parts.size() < 2:
			continue
		var k := _label(_help_grid, 11)
		k.text = parts[0]
		k.modulate = Color(1.0, 0.86, 0.5)
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var a := _label(_help_grid, 11)
		a.text = parts[1]
		a.modulate = Color(0.85, 0.92, 0.95)


## The help text with the player's own keys put in where they rebound one.
static func help_text() -> String:
	var lines := Loc.t("help_body").split("\n")
	var custom: Dictionary = GameState.settings.get("binds", {})
	if custom.is_empty():
		return "\n".join(lines)
	var moves := ["move_forward", "move_left", "move_back", "move_right"]
	var single := {"flashlight": "F", "interact": "E", "ping": "Q", "tow": "T", "callout": "V", "map": "M", "help": "H", "sprint": "Shift"}
	for i in lines.size():
		var l: String = lines[i]
		if l.begins_with("WASD") and moves.any(func(a: String) -> bool: return custom.has(a)):
			var ks: Array[String] = []
			for a in moves:
				ks.append(GameInput.key_name(GameInput.key_of(a)))
			l = "/".join(ks) + l.substr(4)
		for a in single:
			var dflt: String = single[a]
			if custom.has(a) and (l.begins_with(dflt + " ") or l.begins_with(dflt + ",")):
				l = GameInput.key_name(GameInput.key_of(a)) + l.substr(dflt.length())
		if custom.has("drop_item"):
			l = l.replace(" / G –", " / %s –" % GameInput.key_name(GameInput.key_of("drop_item")))
		lines[i] = l
	return "\n".join(lines)


# ---------------------------------------------------------------- tips

## One-time hints for new divers, shown once per profile when the moment
## comes up (first time under water, first crate in reach, getting cold...).
func _build_tip(root: Control) -> void:
	_tip = PanelContainer.new()
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.custom_minimum_size = Vector2(560, 0)
	root.add_child(_tip)
	_tip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_tip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_tip.offset_top = -250.0
	_tip.offset_bottom = -170.0
	_tip_label = _label(_tip, 17)
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip.visible = false


func _update_tips(delta: float) -> void:
	if _tip_t > 0.0:
		_tip_t -= delta
		_tip.modulate.a = clampf(_tip_t / 0.6, 0.0, 1.0)
		if _tip_t <= 0.0:
			_tip.visible = false
		return
	if diver.underwater and not diver.dead:
		_under_t += delta
	_tip_check -= delta
	if _tip_check > 0.0 or diver.dead or dive.lobby or _overlay_kind != "":
		return
	_tip_check = 0.5
	var d := diver
	if d.underwater and _under_t > 4.0:
		_show_tip("tip_swim")
	if d.focus is LootCrate and not (d.focus as LootCrate).opened:
		_show_tip("tip_crate")
	for sl in d.inventory:
		if str(sl.kind) != "":
			_show_tip("tip_items")
			break
	if d.held and d.inventory[d.selected_slot].kind == "scooter":
		_show_tip("tip_scooter")
	if _under_t > 70.0:
		_show_tip("tip_map")
	if d.underwater and d.depth() > 35.0 and not d.flashlight_on:
		_show_tip("tip_dark")
	if d.warmth < 60.0:
		_show_tip("tip_cold")
	if d.strain > 25.0:
		_show_tip("tip_strain")
	if d.oxygen < 45.0:
		_show_tip("tip_o2")
	for o in dive.divers():
		if o != d and not o.dead and o.oxygen < 30.0:
			_show_tip("tip_share")
		if o != d and not o.dead and o.health < 45.0:
			_show_tip("tip_tow")
	if dive.divers().size() > 1 and _under_t > 40.0:
		_show_tip("tip_ping")
	if dive.divers().size() > 1 and _under_t > 90.0:
		_show_tip("tip_callout")
	if d.held and d.inventory[d.selected_slot].kind in ["seeker", "chemlight"]:
		_show_tip("tip_" + str(d.inventory[d.selected_slot].kind))
	for st in get_tree().get_nodes_in_group("air_station"):
		if (st as Node3D).global_position.distance_to(d.global_position) < 25.0:
			_show_tip("tip_station")
			break
	if dive.divers().size() > 1 and d.held and TREATS_TIP.has(d.inventory[d.selected_slot].kind):
		for o in dive.divers():
			if o != d and not o.dead and o.needs(d.inventory[d.selected_slot].kind):
				_show_tip("tip_treat")
	if dive.zone and dive.zone.biome == "lake":
		for w in get_tree().get_nodes_in_group("wisp"):
			if (w as Node3D).global_position.distance_to(d.global_position) < 18.0:
				_show_tip("tip_wisp")
				break
	for sn in get_tree().get_nodes_in_group("sentinel"):
		if (sn as Node3D).global_position.distance_to(d.global_position) < 22.0:
			_show_tip("tip_sentinel")
			break
	if dive.zone and dive.zone.biome == "kelp":
		for gp in get_tree().get_nodes_in_group("gas_pod"):
			if (gp as Node3D).global_position.distance_to(d.global_position) < 10.0:
				_show_tip("tip_gas_pod")
				break
	if dive.zone and dive.zone.biome == "temple":
		for lv in get_tree().get_nodes_in_group("trap_lever"):
			if (lv as Node3D).global_position.distance_to(d.global_position) < 12.0:
				_show_tip("tip_lever")
				break
	if dive.divers().size() > 1 and _under_t > 150.0:
		_show_tip("tip_tow")


## Shows the tip if this profile has not seen it yet (only one at a time).
## True the first time this profile meets `key` (and remembers it): for the
## lines a diver only needs to read once (goals, the controls card).
static func first_time(key: String) -> bool:
	var seen := str(GameState.profile.get("seen", "")).split(",", false)
	if key in seen:
		return false
	seen.append(key)
	GameState.profile["seen"] = ",".join(seen)
	GameState.save_profile()
	return true


func _show_tip(key: String) -> void:
	if _tip_t > 0.0:
		return
	var seen := str(GameState.profile.get("tips", "")).split(",", false)
	if key in seen:
		return
	seen.append(key)
	GameState.profile["tips"] = ",".join(seen)
	GameState.save_profile()
	_tip_label.text = Loc.t("tip_title") + "\n" + Loc.t(key)
	_tip.visible = true
	_tip.modulate.a = 1.0
	_tip_t = 9.0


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
		if sl.kind == "lootbag":
			ui.count.text = "%d/%d" % [diver.bag.size(), Pickup.BAG_CAP] if not diver.bag.is_empty() else ""
		else:
			ui.count.text = ("×%d" % sl.n) if int(sl.n) > 1 else ""
		# Bright: the item is out in the hand; faint: only selected.
		var sel := i == diver.selected_slot and diver.held
		var picked := i == diver.selected_slot
		var st: StyleBoxFlat = ui.style
		st.border_color = Color(0.55, 0.95, 1.0, 0.95) if sel else (Color(0.6, 0.85, 0.95, 0.5) if picked else Color(0.6, 0.8, 0.9, 0.25))
		st.set_border_width_all(3 if sel else 2)
		st.bg_color = Color(0.05, 0.16, 0.2, 0.7) if sel else Color(0.02, 0.07, 0.1, 0.55)
		ui.panel.scale = Vector2.ONE * (1.06 if sel else 1.0)
		ui.panel.pivot_offset = ui.panel.size * 0.5
	var sel_key := diver.selected_slot + (10 if diver.held else 0)
	if sel_key != _last_selected:
		_last_selected = sel_key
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
		elif _overlay_kind == "options":
			_open_overlay("pause")
		elif _overlay_kind == "controls" and _keybind:
			_keybind.closed.emit()
		elif _overlay_kind in ["note", "planner"]:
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


## A full-screen flash of `col` that fades out over `dur` seconds.
func flash(col: Color, dur: float) -> void:
	var r := ColorRect.new()
	r.color = col
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tw := r.create_tween()
	tw.tween_property(r, "color:a", 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(r.queue_free)


func show_team_lost() -> void:
	_open_overlay("lost")


func show_zone_complete() -> void:
	_open_overlay("complete")
	if not Net.is_online():
		get_tree().paused = true


var _note_id := ""

## A Halcyon slate read from the floor.
func open_note(id: String) -> void:
	if _overlay_kind == "" or _overlay_kind == "note":
		_note_id = id
		_open_overlay("note")


## The lobby's Dive Planner (opened from its console).
func open_planner() -> void:
	if _overlay_kind == "":
		if multiplayer.is_server():
			# The planner only sets the difficulty: every dive from the lobby
			# starts at the top, on the route the seed rolls.
			GameState.settings["start_zone"] = 1
			GameState.settings["route_picks"] = {}
		_open_overlay("planner")


func _close_pause() -> void:
	get_tree().paused = false
	_overlay_kind = ""
	_overlay.visible = false
	_dim.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _open_overlay(kind: String) -> void:
	# The run's chart needs a wider card.
	var w := 900.0 if kind in ["lost", "complete", "ending"] else 820.0 if kind == "planner" else 740.0 if kind == "options" else 540.0
	_overlay.custom_minimum_size = Vector2(w, 0)
	_overlay.offset_left = -w * 0.5
	_overlay.offset_right = w * 0.5
	_overlay.offset_top = 0.0
	_overlay.offset_bottom = 0.0
	_overlay_kind = kind
	_overlay.visible = true
	_dim.visible = true
	_help.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_rebuild_overlay()


func _open_controls() -> void:
	_overlay_kind = "controls"
	_overlay.visible = false
	_keybind = KeybindPanel.new()
	_keybind.z_index = 20
	_overlay.get_parent().add_child(_keybind)
	_keybind.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_keybind.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_keybind.grow_vertical = Control.GROW_DIRECTION_BOTH
	_keybind.closed.connect(func() -> void:
		_keybind.queue_free()
		_keybind = null
		_open_overlay("options"))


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
			_text(Loc.t("hud_seed", [GameState.dive_seed]) + "  ·  " + Loc.t("diff_" + GameState.difficulty()))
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
			_button(Loc.t("btn_options"), func() -> void: _open_overlay("options"))
			if host and not dive.lobby and not dive.wiped:
				_button(Loc.t("btn_retry"), func() -> void: _app().host_restart(false))
				_button(Loc.t("btn_new_dive"), func() -> void: _app().host_restart(true))
				_button(Loc.t("btn_to_lobby"), func() -> void: _app().host_to_lobby())
			elif host and dive.wiped:
				_button(Loc.t("btn_new_lobby"), func() -> void: _app().host_to_lobby())
			_button(Loc.t("btn_leave"), func() -> void: _app().leave_to_menu())
			_button(Loc.t("btn_quit"), func() -> void: get_tree().quit())
		"options":
			_title(Loc.t("options_title"))
			# Two columns, so the list fits a small screen.
			var grid := GridContainer.new()
			grid.columns = 2
			grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			grid.add_theme_constant_override("h_separation", 10)
			grid.add_theme_constant_override("v_separation", 8)
			_overlay_box.add_child(grid)
			for id in Options.IDS:
				var oid: String = id
				_button(Options.text(oid), func() -> void:
					Options.cycle(oid)
					if oid == "graphics":
						atmosphere.apply_quality()
					_rebuild_overlay())
				var b := _overlay_box.get_child(_overlay_box.get_child_count() - 1)
				_overlay_box.remove_child(b)
				b.custom_minimum_size = Vector2(330, 44)
				grid.add_child(b)
			_button(Loc.t("btn_controls"), _open_controls)
			_button(Loc.t("btn_back"), func() -> void: _open_overlay("pause"))
		"planner":
			_planner(host)
		"note":
			_title(Loc.t("note_%s_t" % _note_id))
			var body := _label(_overlay_box, 19)
			body.text = Loc.t("note_%s" % _note_id)
			body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			body.modulate = Color(1.0, 0.93, 0.75)
			_text(Loc.t("note_count", [Logbook.notes_found().size(), StoryNote.IDS.size()]))
			_button(Loc.t("btn_close"), _close_pause)
		"lost":
			_title(Loc.t("lost_title"))
			_text(Loc.t(_death_cause) if _death_cause != "" else "")
			_run_stats()
			# A lost team starts over from the lobby: a new dive, a new map.
			if host:
				var lb := Button.new()
				lb.text = Loc.t("btn_new_lobby")
				lb.custom_minimum_size = Vector2(0, 54)
				lb.add_theme_font_size_override("font_size", 24)
				lb.pressed.connect(func() -> void: _app().host_to_lobby())
				_overlay_box.add_child(lb)
			else:
				_text(Loc.t("wait_host_lobby"))
			_button(Loc.t("btn_leave"), func() -> void: _app().leave_to_menu())
		"complete":
			var zi: int = dive.zone.zone_index
			if zi >= Zone.LAST_ZONE:
				_title(Loc.t("ending_title"))
				_text(Loc.t("ending_" + dive.ending_id()))
			else:
				_title(Loc.t("complete_title_n", [zi]))
			var secs := int(dive.elapsed)
			_text(Loc.t("complete_body", [diver.max_depth, "%d:%02d" % [secs / 60, secs % 60], diver.money]))
			_text(Loc.t("complete_banked", [int(GameState.profile.coins)]))
			if zi >= Zone.LAST_ZONE:
				_run_stats()
			if zi < Zone.LAST_ZONE:
				_text(Biome.next_text(Biome.of(zi + 1, GameState.route)))
				if host:
					_button(Loc.t("btn_descend"), func() -> void: _app().host_next_zone())
				else:
					_text(Loc.t("wait_host"))
				if host:
					_button(Loc.t("btn_new_dive"), func() -> void: _app().host_restart(true))
				_button(Loc.t("btn_leave"), func() -> void: _app().leave_to_menu())
			else:
				_text(Loc.t("ending_seen", [GameState.endings_seen(), 2]))
				_host_or_wait(host, false)


## The run in numbers: team line, the depth graph and one row per diver.
func _run_stats() -> void:
	var run: Dictionary = GameState.run_log
	var secs := int(float(run.get("t", dive.elapsed)))
	var deepest := 0.0
	for tr in DepthGraph.tracks(run):
		deepest = maxf(deepest, float(tr.max))
	var reached := dive.zone.zone_index
	for z in run.get("zones", []):
		reached = maxi(reached, int(z[1]))
	_text(Loc.t("stats_team", ["%d:%02d" % [secs / 60, secs % 60], deepest, "%d · %s" % [reached, Biome.title(Biome.of(reached, GameState.route))]]))
	var g := DepthGraph.new(run, true)
	_overlay_box.add_child(g)
	for tr in DepthGraph.tracks(run):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var sw := ColorRect.new()
		sw.color = tr.color
		sw.custom_minimum_size = Vector2(14, 14)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(sw)
		var l := _label(row, 16)
		var deaths: Array = tr.deaths
		var fate := Loc.t("stats_made_it")
		if tr.down and not deaths.is_empty():
			var dv: Vector2 = deaths[-1]
			fate = Loc.t("stats_lost_at", ["%d:%02d" % [int(dv.x) / 60, int(dv.x) % 60], dv.y])
		elif not deaths.is_empty():
			fate = Loc.t("stats_revived", [deaths.size()])
		l.text = Loc.t("stats_row", [tr.name, float(tr.max), int(tr.swum), fate])
		_overlay_box.add_child(row)


func _host_or_wait(host: bool, allow_retry: bool) -> void:
	if host:
		if allow_retry:
			_button(Loc.t("btn_retry"), func() -> void: _app().host_restart(false))
		_button(Loc.t("btn_new_dive"), func() -> void: _app().host_restart(true))
		_button(Loc.t("btn_to_lobby"), func() -> void: _app().host_to_lobby())
	else:
		_text(Loc.t("wait_host"))
	_button(Loc.t("btn_leave"), func() -> void: _app().leave_to_menu())


## The Dive Planner: the team, the four difficulties as cards (only the
## host picks), what the picked one means, and the launch.
const DIFF_COLORS := {"easy": Color(0.45, 0.9, 0.55), "normal": Color(0.45, 0.85, 1.0),
		"hard": Color(1.0, 0.65, 0.3), "extreme": Color(1.0, 0.35, 0.3)}


func _planner(host: bool) -> void:
	_title(Loc.t("planner_title"))
	var names: Array[String] = []
	for d in dive.divers():
		names.append(d.display_name)
	var team := _label(_overlay_box, 17)
	team.text = Loc.t("planner_team", [", ".join(names), names.size()])
	team.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	team.modulate = Color(0.75, 0.85, 0.9)
	if not host:
		_text(Loc.t("planner_wait"))
		_button(Loc.t("btn_close"), _close_pause)
		return
	var cur: String = GameState.settings.get("difficulty", "normal")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_overlay_box.add_child(row)
	for id: String in GameState.DIFFICULTIES:
		var col: Color = DIFF_COLORS[id]
		var on := id == cur
		var card := Button.new()
		card.custom_minimum_size = Vector2(0, 150)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.text = Loc.t("diff_" + id).to_upper() + "\n\n" + "\n".join(GameState.diff_lines(id))
		card.add_theme_font_size_override("font_size", 15)
		card.add_theme_color_override("font_color", col.lightened(0.3) if on else Color(0.75, 0.8, 0.85))
		card.add_theme_color_override("font_hover_color", col.lightened(0.45))
		for state in ["normal", "hover", "pressed", "focus"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(col.darkened(0.75), 0.92) if on else Color(0.04, 0.07, 0.09, 0.85)
			if state == "hover":
				sb.bg_color = sb.bg_color.lightened(0.08)
			sb.border_color = col if on or state in ["hover", "focus"] else Color(col, 0.35)
			sb.set_border_width_all(3 if on else 1)
			sb.set_corner_radius_all(10)
			sb.content_margin_left = 10
			sb.content_margin_right = 10
			sb.content_margin_top = 12
			sb.content_margin_bottom = 12
			if state == "focus":
				sb.draw_center = false
			card.add_theme_stylebox_override(state, sb)
		var pick := id
		card.pressed.connect(func() -> void:
			GameState.set_difficulty(pick)
			Sfx.play("click", 1.1)
			_rebuild_overlay())
		row.add_child(card)
	var desc := _label(_overlay_box, 18)
	desc.text = Loc.t("planner_diff_" + cur)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.modulate = (DIFF_COLORS[cur] as Color).lightened(0.4)
	var b := Button.new()
	b.text = Loc.t("btn_start_dive")
	b.custom_minimum_size = Vector2(0, 58)
	b.add_theme_font_size_override("font_size", 26)
	b.pressed.connect(func() -> void: _app().host_start_dive())
	_overlay_box.add_child(b)
	_button(Loc.t("btn_close"), _close_pause)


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
