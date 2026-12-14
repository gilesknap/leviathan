extends SceneTree

# Render the actual campaign entrance from each checkpoint, without a server.
const Session = preload("res://session.gd")
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var folder := OS.get_environment("OUT")
	if not folder.is_absolute_path() or DirAccess.make_dir_recursive_absolute(folder) != OK:
		push_error("Set OUT to a writable absolute directory")
		quit(1)
		return
	var host := Session.new()
	root.add_child(host)
	host.hosting = true
	host.story = true
	host.present = 3
	for index in Session.Campaign.ROUTE.size():
		host.enter(index)
		for role in 2:
			var main := preload("res://main.tscn").instantiate()
			root.add_child(main)
			var view: Node = main.view
			view.set_process(false)
			main.net._accepted(role,host.positions.duplicate(),0,host.packet(3450))
			main.net._sync(host.positions.duplicate(),host.angles.duplicate(),3,0,0,host.packet(3450))
			main.net._sample_pulse(3450,Time.get_ticks_msec(),true)
			view._process(.016)
			for frame in 4:
				await RenderingServer.frame_post_draw
			assert(view.pulse.get_node("Relief").mesh.get_surface_count() == 1)
			var path := folder.path_join("%02d-%s-%d.png"%[index,Session.Campaign.ROUTE[index],role])
			assert(root.get_texture().get_image().save_png(path) == OK)
			print(path)
			for player in main.find_children("*","AudioStreamPlayer",true,false):
				player.stop()
			main.free()
			await process_frame
	host.free()
	# Fixed simulation time can outrun the audio mixer at shutdown.
	var until := Time.get_ticks_msec()+300
	while Time.get_ticks_msec() < until:
		await process_frame
	quit()
