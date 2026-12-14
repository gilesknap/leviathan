extends SceneTree

const Session = preload("res://session.gd")
const Edge = preload("res://crossing.gd")
const Echoes = preload("res://echoes.gd")
const Eyes = preload("res://body.gd").EYES
const STEP := 1./60.

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	for role in 2:
		await walk(role)
		await process_frame
	await create_timer(.3).timeout
	quit()

func walk(role: int) -> void:
	var main := preload("res://main.tscn").instantiate()
	root.add_child(main)
	var host := Session.new()
	root.add_child(host)
	host.story = true
	host.present = 3
	host.save_path = "user://crossing-%d.cfg" % OS.get_process_id()
	host.passage.apply(PackedInt32Array([3,4,4,4,4,0,4,4,0,0,0,0,1,1,2,2,-1,1,720]))
	host.positions = PackedVector2Array([Vector2(2.4,-179.9),Vector2(-2.1,-166.)])
	host.angles = PackedVector2Array([Vector2(PI-.12,.18),Vector2(.3,-.2)])
	host.inputs[1] = Vector2.UP
	var departure := host.packet()
	var landing: PackedVector2Array = host.passage.journey.checkpoint(true)
	var entry: PackedVector2Array = Session.Campaign.create(1).checkpoint()
	assert(landing[0].lerp(landing[1],.5)-Edge.ORIGIN == entry[0].lerp(entry[1],.5))
	# The first arrival can return to the boat. Joining late doesn't
	# change the side or order in which the players chose to walk.
	for i in 600:
		host._advance()
	assert(host.chapter == 0 and not host.passage.victory)
	var returning := host.positions[0]
	for i in 300:
		returning = host._move(returning,Vector2.DOWN,0)
	assert(is_equal_approx(returning.y,Edge.BACK+Edge.ORIGIN.y))
	var client: Session = main.net
	var view: Node = main.view
	view.set_process(false)
	client._accepted(role,host.positions.duplicate(),0,host.packet())
	var road = client.passage.journey
	view._process(STEP)
	var bridge = view.echoes.crossing
	road.picks.fill(0)
	road.lines.fill(0)
	bridge.advance(STEP,95.,95.)
	assert(bridge.wings[0].position.y < 0.)
	road.picks.fill(2)
	bridge.advance(STEP,95.,95.)
	assert(bridge.wings[0].position.y == 0. and bridge.wings[1].position.y < 0.)
	road.lines = PackedInt32Array([-1,1])
	bridge.advance(STEP,106.,106.)
	assert(bridge.wings[1].position.y == 0.)
	view.look = Vector2(PI-.12,.18)
	var approach = view.staged.landing
	var destination = view.staged.destination
	var vault = view.atrium.heart
	var atlas = view.atlas
	assert(atlas.transform == Transform3D.IDENTITY and atlas.get_parent() == view)
	assert(not atlas.has_node("passage") and not atlas.has_node("grove"))
	var landmark := atlas.get_node("rain") as Node3D
	var placement := landmark.global_transform
	var start := Time.get_ticks_usec()
	while host.positions[1].y > -178.:
		host.positions[1] = host._move(host.positions[1],Vector2.UP,1)
		if host.positions[1].y > -178.:
			host._advance()
		client._sync(host.positions.duplicate(),host.angles,3,0,0,host.packet())
		view._process(STEP)
		assert(not "Continue together" in view.hud.text)
	# The trailing player can still be in the short pause between cues.
	var voice = view.story_voice
	while Time.get_ticks_msec() < voice._start_at:
		await process_frame
	view._process(STEP)
	assert(host.chapter == 0 and voice.playing and voice._credit.visible)
	assert(voice._region == "passage" and voice._last_caption == Echoes.ARCHIVE)
	assert(voice.stream.get_length() + voice.BREATH_MS*.001 < Echoes.ARCHIVE_SECONDS)
	var reading = voice.get_stream_playback()
	var remaining: float = view.echoes.archive_left
	assert(view.narration.text == Echoes.ARCHIVE)
	assert(approach.is_visible_in_tree() and destination.is_visible_in_tree())
	var cam: Camera3D = view.camera
	var eye: Vector3 = cam.global_position
	var partner: Vector3 = view.partner.global_position
	var facing := cam.global_basis
	var sky: Environment = view.get_world_3d().environment
	var pair := host.positions.duplicate()
	var angles := host.angles.duplicate()
	var before := get_node_count()
	var mark := Time.get_ticks_usec()
	host._advance()
	assert(host.chapter == 1 and host.keepsake == 2 and not host.votes)
	assert(host.angles == angles and host.inputs[1] == Vector2.UP)
	for i in 2:
		assert(host.positions[i].is_equal_approx(pair[i]-Edge.ORIGIN))
		var here := host.positions[i]
		var y: float = host.passage.height(here)
		assert(absf(y+Edge.offset().y-client.passage.height(pair[i])) < .0001)
	# Replay the one unacknowledged motion in the new frame.
	client.sequence = 3
	client.pending = [Vector2.ZERO,Vector2.ZERO,Vector2.UP]
	client._sync(host.positions.duplicate(),host.angles,3,0,2,host.packet())
	assert(client.predicted.is_equal_approx(host._move(host.positions[role],Vector2.UP,role)))
	view._process(STEP)
	var elapsed := Time.get_ticks_usec()-mark
	assert(view.echoes == destination and view.echoes.data == client.passage)
	assert(view.get_world_3d().environment == sky and view.staged == null)
	assert(view.find_children("*","WorldEnvironment",true,false).size() == 1)
	assert(view.atlas == atlas and atlas.transform == Transform3D.IDENTITY)
	assert(landmark.global_transform.is_equal_approx(placement))
	assert(view.look == Vector2(PI-.12,.18) and cam.global_basis.is_equal_approx(facing))
	assert(cam.global_position.distance_to(eye) < .08 and view.partner.global_position.distance_to(partner) < .08)
	assert(view.narration.text == Echoes.ARCHIVE and voice._region == "passage")
	assert(voice.playing and voice.get_stream_playback() == reading and voice._credit.visible)
	assert(is_equal_approx(view.archive_left,remaining-STEP) and view.score._region == "grove")
	voice.seek(voice.stream.get_length()-.2)
	await voice.finished
	view._process(STEP)
	assert(view.narration.text == Echoes.ARCHIVE and not voice.playing and not voice._credit.visible)
	await process_frame
	await process_frame
	assert(vault.is_visible_in_tree() and approach.is_visible_in_tree() and destination.is_visible_in_tree())
	assert(get_node_count() < before)
	print("Crossing role ",role," frame us ",elapsed," nodes ",before," -> ",get_node_count(),
		" approach us ",mark-start)
	# Fast play can trigger feedback before the voice starts. Keep it
	# behind both the archive caption and the first complete Grove cue.
	if role == 1:
		client.passage.fed = 1
		client.present = 1 << role
	for tick in 60:
		view._process(.25)
	if role == 1:
		assert(view.intro_pending and view.narration.text.is_empty() and not voice.playing)
		client.present = 3
		view._process(STEP)
	assert(view.narration.text == destination.INTRO[0] and voice.playing)
	assert(voice._region == "grove" and voice._last_caption == destination.INTRO[0])
	assert(absf(cam.global_position.y-host.passage.height(client.predicted)-Eyes[role]) < .001)
	if role == 1:
		assert(destination.line != destination.INTRO[0])
		assert(destination.intro_end-destination.time >= view.story_voice.stream.get_length())
		for tick in 37:
			view._process(.25)
		assert(view.narration.text == destination.line)
	# Backtrack the complete overlap, then rejoin and verify identical footing.
	for tick in 300:
		host.positions[role] = host._move(host.positions[role],Vector2.DOWN,role)
	assert(is_equal_approx(host.positions[role].y,Edge.BACK))
	view.menu("")
	assert(not atlas.is_inside_tree())
	client._accepted(role,host.positions.duplicate(),0,host.packet())
	assert(not view.atlas.has_node("passage"))
	assert(view.atlas.get_node("rain").global_transform.is_equal_approx(placement))
	assert(client.passage.approach and view.find_children("*","WorldEnvironment",true,false).size() == 1)
	assert(absf(cam.global_position.y-host.passage.height(host.positions[role])-Eyes[role]) < .001)
	var restart := Session.new()
	root.add_child(restart)
	restart.story = true
	restart.serve(host.save_path,0,false,"127.0.0.1")
	assert(restart.peer and restart.chapter == 1 and restart.keepsake == 2 and restart.passage.approach)
	assert(restart.positions == restart.passage.checkpoint())
	restart.close_session()
	# Miss the final approach snapshots. The first incoming frame must
	# still carry the outgoing cue, and a requested hint can interrupt it.
	view.menu("")
	client._accepted(role,landing,0,departure)
	if role == 1:
		view.controls.voice_volume.value = 0.
		view._process(STEP)
		assert(not voice.playing and view.narration.text == Echoes.ARCHIVE)
		view.controls.voice_volume.value = .8
	client._sync(host.positions.duplicate(),host.angles,3,0,0,host.packet())
	view._process(STEP)
	assert(view.narration.text == Echoes.ARCHIVE and voice.playing == (role == 0))
	var hint := InputEventKey.new()
	hint.physical_keycode = KEY_H
	hint.pressed = true
	view._input(hint)
	view._process(STEP)
	assert(view.narration.text.begins_with("HINT") and not voice.playing and not voice._credit.visible)
	view.menu("")
	host.enter(0)
	host.passage.apply(PackedInt32Array([3,4,4,4,4,0,4,4,0,0,0,0,1,1,2,2,-1,1,240]))
	host.positions = host.passage.journey.checkpoint()
	client._accepted(role,host.positions.duplicate(),0,host.packet())
	view.walked = 0.
	view.partner_walked = 0.
	for tick in range(240,480,3):
		host.passage.journey.flight = tick
		host.positions = host.passage.journey.checkpoint()
		client._sync(host.positions.duplicate(),host.angles,3,0,0,host.packet())
		client.predicted = host.positions[role]
		for frame in 3:
			view._process(STEP)
			assert(view.walked < .01 and view.partner_walked < .01)
	client.predicted.x += .5
	client.positions[1-role].x += .5
	for frame in 10:
		view._process(STEP)
	assert(view.walked > .4 and view.partner_walked > .4)
	restart.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(host.save_path))
	host.free()
	main.queue_free()
