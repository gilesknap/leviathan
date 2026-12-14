extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func pad(button: JoyButton) -> void:
	for pressed in [true,false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()

func settings() -> bool:
	var controls := preload("res://controls.gd").new()
	var path := "user://test-voice-%s.cfg" % OS.get_process_id()
	var style := StyleBoxFlat.new()
	style.set_content_margin_all(30)
	root.add_child(controls)
	controls.build(ConfigFile.new(),style,path)
	controls.open()
	await process_frame
	await process_frame
	for i in controls.buttons.size()+1:
		pad(JOY_BUTTON_DPAD_DOWN)
	assert(controls.voice_volume.has_focus())
	for i in 10:
		pad(JOY_BUTTON_DPAD_LEFT)
	assert(controls.voice_volume.value == 0 and "Captions only" in controls.voice_label.text)
	assert(controls.volume.value == 80 and not AudioServer.is_bus_mute(0))
	await process_frame
	assert(controls.get_rect().end.y <= 720)
	pad(JOY_BUTTON_START)
	assert(not controls.visible)
	controls.free()
	var saved := ConfigFile.new()
	assert(saved.load(path) == OK)
	controls = preload("res://controls.gd").new()
	root.add_child(controls)
	controls.build(saved,style,path)
	assert(controls.voice_volume.value == 0 and "Captions only" in controls.voice_label.text)
	controls.open()
	controls.voice_volume.grab_focus()
	pad(JOY_BUTTON_DPAD_RIGHT)
	assert(is_equal_approx(controls.voice_volume.value,0.1))
	controls.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return true

func playback() -> bool:
	var voice := preload("res://story_voice.gd").new()
	root.add_child(voice)
	var view := preload("res://grove_view.gd").new()
	var state := preload("res://grove.gd").new()
	root.add_child(view)
	view.build(state,0)
	var seen := {}
	for cue in 8:
		if cue < 4:
			state.stage = cue
		elif cue < 7:
			state.reading = cue-4
			state.page += 1
		else:
			state.victory = true
		view.update(.016,state.checkpoint())
		var caption := view.caption()
		var interrupted := voice.playing
		voice.present("grove",caption,.8)
		if interrupted:
			assert(not voice.playing and not voice._credit.visible)
			await create_timer(.2).timeout
			voice.present("grove",caption,.8)
		assert(voice.playing and voice.max_polyphony == 1 and voice._credit.visible)
		assert(voice.stream.get_length() > 2 and voice.stream.get_length() < view.line_end-view.time)
		var clip: String = voice.CUES[caption]
		assert(not voice.stream.loop and clip not in seen)
		seen[clip] = true
		var playback := voice.get_stream_playback()
		voice.present("grove",view.caption(),.4)
		assert(playback == voice.get_stream_playback() and is_equal_approx(voice.volume_linear,.4))
		if cue == 0:
			var capture := AudioEffectCapture.new()
			capture.buffer_length = 1.5
			AudioServer.add_bus_effect(0,capture)
			await create_timer(1.).timeout
			var peak := 0.
			for frame in capture.get_buffer(capture.get_frames_available()):
				peak = maxf(peak,absf(frame.x))
			AudioServer.remove_bus_effect(0,0)
			assert(peak > .01 and peak < .99)
			view.request_hint()
			voice.present("grove",view.caption(),.8)
			assert(not voice.playing and not voice._credit.visible)
			voice.present("grove",caption,.8)
			assert(not voice.playing)
		elif cue == 1:
			voice.seek(voice.stream.get_length()-.2)
			await voice.finished
			await process_frame
			voice.present("grove",caption,.8)
			assert(not voice.playing and not voice._credit.visible)
	var last := view.caption()
	voice.present("grove",last,0.)
	voice.present("grove",last,.8)
	assert(not voice.playing and not voice._credit.visible and view.caption() == last)
	voice.present("grove","",.8)
	voice.present("grove",last,0.)
	assert(not voice.playing)
	voice.present("","",0.)
	voice.present("grove",last,.8)
	assert(voice.playing)
	voice.present("passage",last,.8)
	assert(not voice.playing)
	voice.free()
	view.free()
	await create_timer(.2).timeout
	return true

func interruption() -> bool:
	var voice := preload("res://story_voice.gd").new()
	root.add_child(voice)
	var first: String = voice.CUES.keys()[0]
	var second: String = voice.CUES.keys()[1]
	# Exercise identical wording in two regions even on a Grove-only checkout.
	voice.catalog["test"] = voice.catalog.grove
	voice.present("grove",first,.8)
	voice.present("test",first,.8,true)
	assert(voice.playing and is_equal_approx(voice.volume_linear,.56))
	voice.present("test","Unlabelled hint",.8)
	assert(not voice.playing and not voice._credit.visible)
	voice.present("test",first,.8)
	assert(not voice.playing)
	voice.present("test","",.8)
	voice.present("test",first,.8)
	assert(not voice.playing)
	voice.present("test",first.replace("   /   ","  /  "),.8)
	assert(not voice.playing)
	for cancel in ["hint","mute","disconnect"]:
		voice.present("","",0.)
		voice.present("test",first,.8)
		assert(voice.playing)
		voice.present("test",second,.8)
		assert(not voice.playing and not voice._credit.visible)
		match cancel:
			"hint": voice.present("test","HINT   /   test",.8)
			"mute": voice.present("test",second,0.)
			"disconnect": voice.present("","",0.)
		await create_timer(.2).timeout
		assert(not voice.playing and not voice._credit.visible)
		voice.present("test",second,.8)
		assert(voice.playing == (cancel == "disconnect"))
	voice.free()
	await create_timer(.2).timeout
	return true

func run() -> void:
	if not await settings() or not await playback() or not await interruption():
		quit(1)
		return
	print("Story voice, timing, mixer, captions and controller settings passed")
	quit()
