extends SceneTree

# Same two initial eye lines as a fresh calibration session, with local snapshots.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var out := OS.get_environment("OUT")
	assert(not out.is_empty() and out.is_absolute_path())
	var log_file := FileAccess.open(out.path_join("alpha.jsonl"),FileAccess.WRITE)
	var main := preload("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var net = main.net
	var view = main.view
	for role in 2:
		if view.active:
			view.menu("")
			await process_frame
		net.present = 3
		net.role = role
		net.predicted = net.positions[role]
		view.play()
		for frame in 6:
			await RenderingServer.frame_post_draw
		var times := []
		var before := Time.get_ticks_usec()
		for frame in 4:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			times.append((now-before)/1000.)
			before = now
		var path := out.path_join("alpha-%d.png" % role)
		assert(root.get_texture().get_image().save_png(path) == OK)
		var counters := {"role":role,"ms":times,"camera":str(view.camera.position),
			"draws":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)}
		print(counters)
		log_file.store_line(JSON.stringify(counters))
	main.shutdown()
