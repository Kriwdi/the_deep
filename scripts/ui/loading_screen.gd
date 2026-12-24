class_name LoadingScreen
extends CanvasLayer
## The way into a dive: deep water with drifting light shafts, rising
## bubbles and a slow sonar sweep; the world's name and depths, a progress
## line that follows the zone being built a step per frame (Zone.staged),
## what is being built right now, and a tip. Fades in, emits `covered`, then
## follows the dive (`track`) and fades out once the team can play.

signal covered

const TIPS := ["tip_swim", "tip_crate", "tip_items", "tip_map", "tip_dark", "tip_cold", "tip_strain", "tip_o2",
		"tip_share", "tip_ping", "tip_tow", "tip_callout", "tip_treat", "tip_station", "tip_seeker", "tip_chemlight", "tip_lootbag"]
const MIN_TIME := 2.2  # seconds on screen at least, so it never just flickers

const BG_SHADER := """
shader_type canvas_item;
uniform float fade = 1.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
void fragment() {
	vec2 uv = UV;
	float t = TIME;
	vec3 top = vec3(0.03, 0.2, 0.3);
	vec3 deep = vec3(0.0, 0.015, 0.035);
	vec3 col = mix(top, deep, smoothstep(0.0, 1.0, uv.y));
	// Light shafts from above, swaying.
	float shafts = 0.0;
	for (int i = 0; i < 5; i++) {
		float fi = float(i);
		float x = 0.15 + fi * 0.18 + sin(t * 0.21 + fi * 1.7) * 0.05;
		float w = 0.025 + 0.02 * sin(fi * 3.1);
		float slant = (uv.x - x) + (uv.y - 0.0) * 0.18;
		shafts += smoothstep(w, 0.0, abs(slant)) * (0.5 + 0.5 * sin(t * 0.7 + fi * 2.3)) * (1.0 - uv.y);
	}
	col += vec3(0.25, 0.55, 0.6) * shafts * 0.22;
	// Caustic shimmer near the top.
	float c = sin(uv.x * 40.0 + t * 1.3 + sin(uv.y * 30.0 + t)) * sin(uv.y * 35.0 - t * 1.1 + sin(uv.x * 25.0));
	col += vec3(0.1, 0.3, 0.32) * smoothstep(0.6, 1.0, c) * (1.0 - smoothstep(0.0, 0.45, uv.y)) * 0.5;
	// Rising bubbles in a few columns.
	for (int i = 0; i < 14; i++) {
		float fi = float(i);
		float bx = hash(vec2(fi, 3.0));
		float sp = 0.05 + hash(vec2(fi, 7.0)) * 0.08;
		float by = 1.1 - fract(t * sp + hash(vec2(fi, 11.0)));
		vec2 bp = vec2(bx + sin(t * 1.5 + fi) * 0.01, by);
		vec2 d = (uv - bp) * vec2(16.0 / 9.0, 1.0);
		float r = 0.004 + hash(vec2(fi, 13.0)) * 0.006;
		float ring = smoothstep(r, r * 0.6, length(d)) - smoothstep(r * 0.6, r * 0.2, length(d)) * 0.6;
		col += vec3(0.5, 0.8, 0.85) * ring * 0.5;
	}
	// Floating particles.
	// Floating specks: a soft round dot at a random spot in some grid cells.
	vec2 gp = uv * vec2(90.0, 50.0) + vec2(0.0, t * 0.6);
	vec2 g = floor(gp);
	vec2 f = fract(gp) - 0.5 - (vec2(hash(g + 3.1), hash(g + 7.7)) - 0.5) * 0.6;
	float sp2 = step(0.985, hash(g)) * smoothstep(0.16, 0.04, length(f * vec2(1.0, 0.56)));
	col += vec3(0.4, 0.6, 0.6) * sp2 * 0.35;
	// Vignette.
	vec2 v = uv - 0.5;
	col *= 1.0 - dot(v, v) * 1.1;
	COLOR = vec4(col, fade);
}
"""

var data: Dictionary = {}
var _dive: Node
var _root: Control
var _bar: Control
var _stage: Label
var _shown := 0.0     # displayed progress (eases towards the real one)
var _t := 0.0
var _fade := 0.0
var _leaving := false
var _ready_at := -1.0
var _bg: ColorRect


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.theme = UiStyle.theme()
	add_child(_root)
	_bg = ColorRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = BG_SHADER
	sm.shader = sh
	_bg.material = sm
	_root.add_child(_bg)

	var zi := int(data.get("zone", 1))
	var bi := Biome.of(zi, data.get("route", {}))
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 10)
	_root.add_child(col)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var top := _label(col, 22, Color(0.55, 0.85, 0.95))
	top.text = Loc.t("zone_title_top", [zi]) + "  ·  " + Loc.t("diff_" + str(data.get("difficulty", "normal"))).to_upper()
	var big := _label(col, 64, Color(0.92, 0.98, 1.0))
	big.text = Biome.title(bi)
	var sub := _label(col, 22, Color(0.65, 0.85, 0.9))
	sub.text = Biome.depths(bi)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 30)
	col.add_child(gap)
	_bar = Control.new()
	_bar.custom_minimum_size = Vector2(620, 54)
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_bar.draw.connect(_draw_bar)
	col.add_child(_bar)
	_stage = _label(col, 18, Color(0.7, 0.88, 0.92))
	_stage.text = Loc.t("load_start")
	var tip := _label(_root, 18, Color(0.85, 0.9, 0.9, 0.9))
	tip.text = Loc.t("load_tip") + "  " + Loc.t(TIPS[randi() % TIPS.size()])
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(900, 0)
	tip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 60)
	tip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_root.modulate.a = 0.0
	Sfx.play("sonar", 0.8, -10.0)


func _label(parent: Node, fs: int, c: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l


## Follow this dive's build; fade out when it is playable.
func track(d: Node) -> void:
	_dive = d


func _process(real_delta: float) -> void:
	# A zone build step can stall a frame for a second: clamp the step so the
	# fades and the minimum time stay smooth and visible however slow it is.
	var delta := minf(real_delta, 1.0 / 30.0)
	_t += delta
	if not _leaving:
		_fade = minf(1.0, _fade + delta / 0.35)
		if _fade >= 1.0 and not has_meta("covered"):
			set_meta("covered", true)
			covered.emit()
	_root.modulate.a = _fade
	var target := 0.02
	if _dive != null:
		if not is_instance_valid(_dive):
			queue_free()
			return
		var z: Node = _dive.get("zone")
		if z and is_instance_valid(z) and z is Zone:
			target = maxf(target, (z as Zone).build_progress)
			var key := (z as Zone).build_stage
			if key != "":
				_stage.text = Loc.t("load_" + key)
		if _dive.get("ready_done"):
			target = 1.0
			if _ready_at < 0.0:
				_ready_at = _t
				_stage.text = Loc.t("load_ready")
	_shown = move_toward(_shown, target, delta * maxf(0.4, (target - _shown) * 3.0))
	if _ready_at >= 0.0 and _shown >= 0.999 and _t - _ready_at > 0.35 and _t > MIN_TIME:
		_leaving = true
	if _leaving:
		_fade = maxf(0.0, _fade - delta / 0.9)
		if _fade <= 0.0:
			queue_free()
	_bar.queue_redraw()


func _draw_bar() -> void:
	var w := _bar.size.x
	var y := 30.0
	var font := _bar.get_theme_default_font()
	# Track, glowing fill, and a bright head travelling along it.
	_bar.draw_line(Vector2(0, y), Vector2(w, y), Color(0.3, 0.6, 0.7, 0.35), 3.0, true)
	var fx := w * _shown
	_bar.draw_line(Vector2(0, y), Vector2(fx, y), Color(0.25, 0.85, 0.95, 0.25), 9.0, true)
	_bar.draw_line(Vector2(0, y), Vector2(fx, y), Color(0.55, 0.95, 1.0), 3.0, true)
	var pulse := 0.5 + 0.5 * sin(_t * 6.0)
	_bar.draw_circle(Vector2(fx, y), 5.0 + pulse * 2.0, Color(0.8, 1.0, 1.0))
	_bar.draw_arc(Vector2(fx, y), 10.0 + fmod(_t * 18.0, 14.0), 0.0, TAU, 24, Color(0.6, 0.95, 1.0, 1.0 - fmod(_t * 18.0, 14.0) / 14.0), 1.5, true)
	# Depth ticks under the line, like a dive computer's tape.
	for i in 11:
		var x := w * i / 10.0
		_bar.draw_line(Vector2(x, y + 8), Vector2(x, y + (14 if i % 5 == 0 else 11)), Color(0.5, 0.75, 0.8, 0.5), 1.0)
	var pct := "%d%%" % int(round(_shown * 100.0))
	_bar.draw_string(font, Vector2(w - 40, y - 12), pct, HORIZONTAL_ALIGNMENT_RIGHT, 40, 16, Color(0.75, 0.95, 1.0))
