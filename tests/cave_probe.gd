extends Node
## Dev helper: casts rays along the cave tunnels and reports what blocks them.

func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	Net.start_solo()
	var sd := int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else 12345
	GameState.dive_seed = sd
	main._begin(main._new_data(sd))
	for i in 5:
		await get_tree().physics_frame
	var z: Zone = main.dive.zone
	print("mirror ", z.layout.mirror, " sink ", z.layout.sink.c)
	var space := z.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	for ti in z.caves.tubes.size():
		var pts: PackedVector3Array = z.caves.tubes[ti].pts
		for i in pts.size() - 1:
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = cap
			q.transform = Transform3D(Basis(), pts[i] + Vector3.DOWN * 0.3)
			q.motion = pts[i + 1] - pts[i]
			var res := space.cast_motion(q)
			if res[0] < 1.0:
				q.transform.origin += q.motion * res[1]
				var info := space.get_rest_info(q)
				var col: Object = instance_from_id(info.get("collider_id", 0)) if not info.is_empty() else null
				print("tube ", ti, " seg ", i, " blocked at ", q.transform.origin, " by ", col, " ", (col as Node).get_parent().name if col is Node else "", " normal ", info.get("normal"))
	get_tree().quit()
