extends SceneTree

const Session = preload("res://session.gd")
const Grove = preload("res://grove.gd")

func _initialize() -> void:
	if "--network" in OS.get_cmdline_user_args():
		player.call_deferred()
	else:
		checkpoints.call_deferred()

func server(preview: bool, path: String, reset := false) -> Session:
	var host := Session.new()
	root.add_child(host)
	host.story = true
	host.preview = preview
	host.serve(path,0,reset,"127.0.0.1")
	return host

func checkpoints() -> void:
	# A direct --script invocation must not overwrite a player's preview.
	if FileAccess.file_exists(Session.PREVIEW_PATH):
		push_error("Run with tests/headless.py in an isolated data directory")
		quit(1)
		return
	var path := "user://campaign-test-%s.cfg" % OS.get_process_id()
	var old := ConfigFile.new()
	old.set_value("station","story",true)
	old.set_value("station","chapter",1)
	old.set_value("station","passage",Grove.new().snapshot())
	old.set_value("roles","0","a".repeat(32))
	assert(old.save(path) == OK)
	var original := FileAccess.get_file_as_bytes(path)
	var host := server(true,path,true)
	assert(host.peer and host.keys == ["",""] and host.save_path == Session.PREVIEW_PATH)
	assert(host.passage is Grove and host.final_region() and not host.passage.approach)
	host.keys[1] = "b".repeat(32)
	host.passage.stage = 2
	assert(host._save())
	host.close_session()
	host.free()
	host = server(true,path)
	assert(host.peer and host.passage.stage == 2 and host.keys[1] == "b".repeat(32))
	assert(FileAccess.get_file_as_bytes(path) == original)
	var replica := Session.new()
	assert(replica.wire_prefix.begins_with("12:") and replica.packet().is_empty())
	replica.unpack(host.packet(),true)
	assert(replica.preview and replica.passage.stage == 2 and replica.final_region())
	assert(not replica.passage.approach and not replica.incoming())
	host.close_session()
	host.free()
	# Explicitly pointing the campaign at a preview (or vice versa) must
	# fail before even a role reset can touch the other mode's file.
	var saved := FileAccess.get_file_as_bytes(Session.PREVIEW_PATH)
	host = server(false,Session.PREVIEW_PATH,true)
	assert(not host.peer and FileAccess.get_file_as_bytes(Session.PREVIEW_PATH) == saved)
	host.free()
	assert(old.save(Session.PREVIEW_PATH) == OK)
	host = server(true,path,true)
	assert(not host.peer and FileAccess.get_file_as_bytes(Session.PREVIEW_PATH) == original)
	host.free()
	host = server(false,path)
	assert(host.peer and host.keys[0] == "a".repeat(32))
	replica.unpack(host.packet(),true)
	assert(not replica.preview and not replica.final_region() and replica.passage is Grove)
	host.close_session()
	host.free()
	replica.free()
	for file in [path,Session.PREVIEW_PATH]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	quit()

# Run the normal menu and scenery in two separate processes. Replace only
# keyboard movement with the same controls and reliable actions as a player.
func player() -> void:
	var main := preload("res://main.tscn").instantiate()
	root.add_child(main)
	var net: Session = main.net
	var view: Node = main.view
	var role := int(main.args.has("--second"))
	view.set_physics_process(false)
	if not main.args.has("--join-local"):
		view.choices[role].pressed.emit()
	while not view.active:
		await physics_frame
	assert(net.role == role and net.preview and net.passage is Grove)
	assert(view.atlas == null and view.staged == null and not net.passage.approach)
	assert(net.passage.victory == main.args.has("--restart"))
	assert(view.wait_for_click == main.args.has("--join-local"))
	var voice = view.story_voice
	var grove: Grove = net.passage
	if not grove.victory:
		if role == 0:
			# The second process won't even start until the normal subtitle
			# window has elapsed. The first player must still get the whole cue.
			while view.echoes.time < 10.:
				assert(view.narration.text.is_empty() and not voice.playing and not voice._credit.visible)
				net.control(Vector2.ZERO,Vector2.ZERO)
				await physics_frame
			print("WAITED FOR PARTNER")
		while net.present != 3 or view.intro_pending:
			net.control(Vector2.ZERO,Vector2.ZERO)
			await physics_frame
		assert(view.narration.text == view.echoes.INTRO[0] and voice._last_caption == view.narration.text)
		assert(voice.playing and voice._credit.is_visible_in_tree() and not view.pulse.current.playing)
	var detour := [0,1,21,Grove.COVE,21,1,0]
	var linger := 0
	var next := 0
	while not grove.victory:
		await physics_frame
		assert(net.passage == grove and net.preview)
		var players := net.positions.duplicate()
		players[role] = net.predicted
		var action := Vector3.ZERO
		if not detour.is_empty():
			var point: Vector2 = Grove.CENTERS[detour.front()]
			var step := net.predicted.direction_to(point)
			if net.predicted.distance_to(point) > .35:
				action = Vector3(step.x,step.y,0.)
			elif detour.front() == Grove.COVE:
				if view.echoes.cove.opening == 1.:
					linger += 1
				if linger >= 60:
					assert(grove.snapshot() == Grove.new().snapshot())
					detour.pop_front()
			else:
				detour.pop_front()
		else:
			action = grove.probe(role,players)
		net.control(Vector2(action.x,action.y),Vector2.ZERO)
		if action.z and net.present == 3 and net.sequence >= next:
			net.activate.rpc_id(1,net.chapter)
			next = net.sequence + 24
	while net.present != 3:
		net.control(Vector2.ZERO,Vector2.ZERO)
		await physics_frame
	var position := net.positions[role]
	var last_sync := net.last_sync
	view._note(1-role)
	for frame in 120:
		net.control(Vector2.UP,Vector2.ZERO)
		if frame % 6 == 0:
			net.activate.rpc_id(1,net.chapter)
		await physics_frame
		assert(net.passage == grove and grove.victory and net.votes == 0)
		if frame > 5:
			assert(view.hud.visible and view.hud.text.begins_with("Preview complete"))
			assert(not view.stats.visible and view.narration.text.is_empty())
			assert(not voice.playing and not voice._credit.visible and voice._last_caption.is_empty())
	assert(net.positions[role] == position and net.last_sync > last_sync)
	print("PREVIEW COMPLETE ",role)
	main.shutdown()
