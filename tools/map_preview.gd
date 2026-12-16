extends SceneTree
## Top-down map of a zone layout for reviewing level shape:
##   godot --headless --path . --script res://tools/map_preview.gd -- <seed> <out.png> [zone] [world]
## Water is shaded by depth, land by height; tunnels are drawn in red.

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var seed_value := int(args[0]) if args.size() > 0 else 1
	var out := args[1] if args.size() > 1 else "user://map.png"
	var lay := ZoneLayout.new()
	var zone := int(args[2]) if args.size() > 2 else 1
	var world := args[3] if args.size() > 3 else ""  # a Biome id (kelp, ice, rift, caldera)
	lay.generate(seed_value, zone, world)
	var deep := 60.0 if zone == 1 else (126.0 if zone == 2 else 192.0 if zone == 3 else 260.0 if zone == 4 else 330.0)
	var scale := 1.0  # metres per pixel
	var w := int((ZoneLayout.X_MAX - ZoneLayout.X_MIN) / scale)
	var h := int((ZoneLayout.Z_MAX - ZoneLayout.Z_MIN) / scale)
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for py in h:
		for px in w:
			var x := ZoneLayout.X_MIN + px * scale
			var z := ZoneLayout.Z_MAX - py * scale
			var y := lay.floor_height(x, z)
			var c: Color
			if y < 0.0:
				var d := clampf(-y / deep, 0.0, 1.0)
				c = Color(0.55, 0.85, 0.9).lerp(Color(0.02, 0.08, 0.25), d)
			else:
				c = Color(0.75, 0.7, 0.55).lerp(Color(0.35, 0.4, 0.3), clampf(y / 25.0, 0.0, 1.0))
			# Hill shading.
			var dx := lay.floor_height(x + 1.0, z) - y
			c = c.lightened(clampf(-dx * 0.08, 0.0, 0.3)).darkened(clampf(dx * 0.08, 0.0, 0.3))
			img.set_pixel(px, py, c)
	for t in lay.tunnels:
		var pts: Array = t.pts
		for i in pts.size() - 1:
			for k in 40:
				var p: Vector3 = pts[i].lerp(pts[i + 1], k / 40.0)
				var px2 := int((p.x - ZoneLayout.X_MIN) / scale)
				var py2 := int((ZoneLayout.Z_MAX - p.z) / scale)
				for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]:
					if px2 + o.x >= 0 and px2 + o.x < w and py2 + o.y >= 0 and py2 + o.y < h:
						img.set_pixel(px2 + o.x, py2 + o.y, Color(1, 0.2, 0.15))
	for p in lay.route:
		var px3 := int((p.x - ZoneLayout.X_MIN) / scale)
		var py3 := int((ZoneLayout.Z_MAX - p.z) / scale)
		for o in range(-2, 3):
			if px3 + o >= 0 and px3 + o < w and py3 >= 0 and py3 < h:
				img.set_pixel(px3 + o, py3, Color(1, 1, 0))
	img.save_png(out)
	print("saved ", out)
	quit()
