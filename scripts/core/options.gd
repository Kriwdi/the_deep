class_name Options
extends RefCounted
## Player options shared by the main menu and the pause menu: each option
## is a button that shows its value and steps to the next one when pressed.
## Values live in GameState.settings and are saved at once.

const IDS := ["volume", "music", "sensitivity", "fov", "invert_y", "head_motion", "window", "vsync", "graphics", "render_scale", "max_fps", "show_fps", "hud_style"]
## Vital-sign displays (DiveComputer.STYLES); names are hud_style_<id>.
const HUD_STYLES := ["dial", "strata", "vials", "gauges", "pips", "halo"]
const QUALITY := ["low", "medium", "high", "ultra"]
const SCALES := [1.0, 0.85, 0.75, 0.6]   # 3D resolution, upscaled with FSR below 1
const FPS_CAPS := [0, 30, 60, 90, 120, 144]
const SENS := [0.0012, 0.0018, 0.0025, 0.0034, 0.0045]
const FOVS := [65.0, 70.0, 75.0, 80.0, 90.0, 100.0]


static func text(id: String) -> String:
	var s := GameState.settings
	match id:
		"volume":
			return Loc.t("btn_volume", [int(round(float(s.get("volume", 0.8)) * 100.0))])
		"music":
			return Loc.t("opt_music", [int(round(float(s.get("music", 0.6)) * 100.0))])
		"sensitivity":
			return Loc.t("opt_sensitivity", [_nearest(SENS, float(s.get("mouse_sensitivity", 0.0025))) + 1, SENS.size()])
		"fov":
			return Loc.t("opt_fov", [int(s.get("fov", 75.0))])
		"invert_y":
			return Loc.t("opt_invert_y", [_on_off(bool(s.get("invert_y", false)))])
		"head_motion":
			return Loc.t("opt_head_motion", [_on_off(bool(s.get("head_motion", true)))])
		"window":
			return Loc.t("opt_window", [Loc.t("opt_fullscreen" if bool(s.get("fullscreen", false)) else "opt_windowed")])
		"vsync":
			return Loc.t("opt_vsync", [_on_off(bool(s.get("vsync", true)))])
		"graphics":
			return Loc.t("btn_graphics", [Loc.t("gfx_" + quality())])
		"render_scale":
			return Loc.t("opt_render_scale", [roundi(float(s.get("render_scale", 1.0)) * 100.0)])
		"max_fps":
			var cap := int(s.get("max_fps", 0))
			return Loc.t("opt_max_fps", [Loc.t("opt_unlimited") if cap == 0 else str(cap)])
		"show_fps":
			return Loc.t("opt_show_fps", [_on_off(bool(s.get("show_fps", false)))])
		"hud_style":
			return Loc.t("opt_hud_style", [Loc.t("hud_style_" + hud_style())])
	return id


static func hud_style() -> String:
	var h := str(GameState.settings.get("hud_style", "dial"))
	return h if h in HUD_STYLES else "dial"


## The graphics preset (old saves had only low / high).
static func quality() -> String:
	var q := str(GameState.settings.get("graphics", "high"))
	return q if q in QUALITY else "high"


## Steps the option to its next value, saves and applies it.
static func cycle(id: String) -> void:
	var s := GameState.settings
	match id:
		"volume":
			var v: float = s.get("volume", 0.8)
			s["volume"] = 0.0 if v >= 0.99 else snappedf(v + 0.2, 0.2)
		"music":
			var mv: float = s.get("music", 0.6)
			s["music"] = 0.0 if mv >= 0.99 else snappedf(mv + 0.2, 0.2)
		"sensitivity":
			s["mouse_sensitivity"] = SENS[(_nearest(SENS, float(s.get("mouse_sensitivity", 0.0025))) + 1) % SENS.size()]
		"fov":
			s["fov"] = FOVS[(_nearest(FOVS, float(s.get("fov", 75.0))) + 1) % FOVS.size()]
		"invert_y":
			s["invert_y"] = not bool(s.get("invert_y", false))
		"head_motion":
			s["head_motion"] = not bool(s.get("head_motion", true))
		"window":
			s["fullscreen"] = not bool(s.get("fullscreen", false))
		"vsync":
			s["vsync"] = not bool(s.get("vsync", true))
		"graphics":
			s["graphics"] = QUALITY[(QUALITY.find(quality()) + 1) % QUALITY.size()]
		"render_scale":
			s["render_scale"] = SCALES[(_nearest(SCALES, float(s.get("render_scale", 1.0))) + 1) % SCALES.size()]
		"max_fps":
			s["max_fps"] = FPS_CAPS[(FPS_CAPS.find(int(s.get("max_fps", 0))) + 1) % FPS_CAPS.size()]
		"show_fps":
			s["show_fps"] = not bool(s.get("show_fps", false))
		"hud_style":
			s["hud_style"] = HUD_STYLES[(HUD_STYLES.find(hud_style()) + 1) % HUD_STYLES.size()]
	GameState.save_settings()
	apply()
	if id == "volume":
		Sfx.play("pickup")


## Applies the window and audio options (the camera reads its own each frame).
static func apply() -> void:
	Sfx.apply_volume()
	var s := GameState.settings
	Engine.max_fps = int(s.get("max_fps", 0))
	if DisplayServer.get_name() == "headless":
		return
	var vp := (Engine.get_main_loop() as SceneTree).root
	var sc := float(s.get("render_scale", 1.0))
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if sc < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = sc
	vp.fsr_sharpness = 0.3
	var q := quality()
	vp.msaa_3d = Viewport.MSAA_4X if q == "ultra" else (Viewport.MSAA_2X if q == "high" else Viewport.MSAA_DISABLED)
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q == "medium" else Viewport.SCREEN_SPACE_AA_DISABLED
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(s.get("vsync", true)) else DisplayServer.VSYNC_DISABLED)
	var fs := bool(s.get("fullscreen", false))
	var mode := DisplayServer.window_get_mode()
	if fs and mode != DisplayServer.WINDOW_MODE_FULLSCREEN and mode != DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not fs and (mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


static func _nearest(arr: Array, v: float) -> int:
	var best := 0
	for i in arr.size():
		if absf(float(arr[i]) - v) < absf(float(arr[best]) - v):
			best = i
	return best


static func _on_off(on: bool) -> String:
	return Loc.t("opt_on" if on else "opt_off")
