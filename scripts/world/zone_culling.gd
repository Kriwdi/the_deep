class_name ZoneCulling
extends RefCounted
## Rendering budget for a built zone. Run once at the end of the build:
## - small things get a visibility range by their size (a pebble is not drawn
##   60 m away, a boulder is), unless they already have one;
## - tiny things cast no shadow;
## - point and spot lights fade out with distance, so far lights stop costing.
## The camera's far plane follows the fog (Atmosphere.update_for), which culls
## everything the water hides anyway. Never changes layout, collision or loot.

## [longest side in m, visibility range in m]: the first row that fits wins.
const RANGES := [[0.8, 60.0], [3.0, 140.0], [8.0, 260.0]]
const NO_SHADOW_BELOW := 0.6
const FADE_SHARE := 0.25  # the last quarter of a visibility range fades
const LIGHT_FADE_FROM := 55.0   # m past the light's own range
const LIGHT_FADE_LENGTH := 25.0


## Ranges are scaled by the graphics preset (Low draws small things nearer).
const QUALITY_SCALE := {"low": 0.6, "medium": 0.8, "high": 1.0, "ultra": 1.4}


static func range_for(size: float) -> float:
	var k: float = QUALITY_SCALE.get(Options.quality(), 1.0)
	for r: Array in RANGES:
		if size < float(r[0]):
			return float(r[1]) * k
	return 0.0


static func apply(root: Node) -> Dictionary:
	var stats := {"ranged": 0, "unshadowed": 0, "lights": 0}
	var fade := Options.quality() != "low"
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is GeometryInstance3D:
			var g := n as GeometryInstance3D
			var size := _size(g)
			if size <= 0.0:
				continue
			if g.visibility_range_end <= 0.0:
				var r := range_for(size)
				if r > 0.0:
					g.visibility_range_end = r
					stats.ranged += 1
			if g.visibility_range_end > 0.0:
				# Fade out over the last stretch instead of popping (a glowing
				# coral blinking in and out at its range reads as flicker).
				if g.visibility_range_end_margin <= 0.0:
					g.visibility_range_end_margin = g.visibility_range_end * FADE_SHARE
				if fade and g.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED:
					g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			if size < NO_SHADOW_BELOW and g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				stats.unshadowed += 1
		elif n is Light3D and not n is DirectionalLight3D:
			var l := n as Light3D
			if not l.distance_fade_enabled:
				var reach := 0.0
				if l is OmniLight3D:
					reach = (l as OmniLight3D).omni_range
				elif l is SpotLight3D:
					reach = (l as SpotLight3D).spot_range
				l.distance_fade_enabled = true
				l.distance_fade_begin = reach + LIGHT_FADE_FROM
				l.distance_fade_length = LIGHT_FADE_LENGTH
				l.distance_fade_shadow = l.distance_fade_begin
				stats.lights += 1
	return stats


## The longest side of what the node draws, in world metres (0: unknown or
## huge, such as a MultiMesh spread over the zone, which keeps no range).
static func _size(g: GeometryInstance3D) -> float:
	if g is MultiMeshInstance3D or g is GPUParticles3D or g is CPUParticles3D:
		return 0.0
	var box := g.get_aabb()
	var sc := g.global_transform.basis.get_scale() if g.is_inside_tree() else g.transform.basis.get_scale()
	var s := box.size * sc.abs()
	return maxf(s.x, maxf(s.y, s.z))
