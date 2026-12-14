extends SceneTree

# Release exports strip assert(), including calls made inside the expression.
func check(condition: bool) -> void:
	if not condition:
		push_error("Solo check failed")
		quit(1)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var main := preload("res://main.tscn").instantiate()
	root.add_child(main)
	var human = main.net
	var host = main.solo.host
	check(human.deadline == 0 and main.solo.robot.deadline == 0)
	# A queued role-button press must never replace the local peer.
	var local_peer = human.peer
	check(not main.view.address.visible and main.view.address.text == "127.0.0.1")
	for choice in main.view.choices:
		check(not choice.visible)
		choice.pressed.emit()
		check(human.peer == local_peer)
	for i in 900:
		await physics_frame
		if human.present == 3 and human.passage.counts[1] == 4:
			break
	check(human.role == 0 and main.solo.robot.role == 1)
	check(human.passage.counts[0] == 0 and human.passage.counts[1] == 4)
	check("Play Wing" in main.view.hud.text)
	check(main.view.profile_path == "user://solo-player.cfg")
	check(main.view._save_look())
	check(human.positions[0] == host.SPAWN[0])
	check(host.keys[0] != host.keys[1] and host.keys[0].length() == 32)
	# Replace only the test player's keyboard with ordinary network controls.
	main.view.process_mode = Node.PROCESS_MODE_DISABLED
	for i in 12000:
		await physics_frame
		var p = human.passage
		var j = p.journey
		check(host.chapter == 0)
		if i % 600 == 0:
			print("FLOW ",host.positions," ",p.snapshot())
		if p.victory:
			check(j.choice() == j.STAR and j.lines[0] == 1 and j.lines[1] == -1)
			main.view.process_mode = Node.PROCESS_MODE_INHERIT
			await process_frame
			await process_frame
			check("End of solo demo" in main.view.hud.text)
			var path = host.save_path
			check(FileAccess.file_exists(path))
			root.close_requested.emit()
			check(not host.peer and not human.peer and not main.solo.robot.peer)
			check(not FileAccess.file_exists(path))
			# Fixed FPS advances the shutdown timer faster than the audio thread.
			await process_frame
			await process_frame
			OS.delay_msec(300)
			print("SOLO COMPLETE")
			return
		if not j.active or j.joined():
			main._probe_story()
			continue
		# Choose Star and take Robot's default right bank. Wait at each
		# interaction until the partner responds.
		var target := Vector2(3.6,-91)
		if j.choice():
			target = Vector2(j.path(j.PERCH),-j.PERCH)
		var here: Vector2 = human.predicted
		if here.distance_to(target) > .32:
			human.control(here.direction_to(target),Vector2.ZERO)
		else:
			human.control(Vector2.ZERO,Vector2.ZERO)
			if i % 12 == 0:
				human.activate.rpc_id(1,0)
	quit(1)
