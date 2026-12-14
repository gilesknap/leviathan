extends SceneTree

const Session = preload("res://session.gd")
const Campaign = preload("res://campaign.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	for role in 2:
		await exercise(role)
	await create_timer(.4).timeout
	quit()

func exercise(role: int) -> void:
	var main := preload("res://main.tscn").instantiate()
	root.add_child(main)
	var client: Session = main.net
	var view = main.view
	var voice = view.story_voice
	var sound = view.controls
	view.profile_path = "user://campaign-audio-%s.cfg" % OS.get_process_id()
	sound.profile_path = view.profile_path
	sound.volume.value = 80
	var host := Session.new()
	host.story = true
	var region := Campaign.REGIONS.find("grove")
	assert(region >= 0)
	for spoken in [true,false]:
		host.enter(region)
		sound.voice_volume.value = .8 if spoken else 0.
		client.present = 0
		client._accepted(role,host.positions,0,host.packet())
		client._sync(host.positions,host.angles,1 << role,0,0,host.packet())
		# Let the early player wait beyond the entire opening caption.
		view._process(12.)
		assert(not voice.playing and not voice._credit.visible and view.narration.text.is_empty())
		assert(view.intro_pending and view.echoes.time >= 12.)
		var seen := {}
		for cue in 8:
			if cue < 4:
				host.passage.stage = cue
			elif cue < 7:
				host.passage.reading = cue-4
				host.passage.page += 1
			else:
				host.passage.victory = true
			client._sync(host.positions,host.angles,3,0,0,host.packet())
			if cue == 0:
				view.pulse.previous = view.pulse.PERIOD - .01
				client._sample_pulse(client.PULSE_MS-10,Time.get_ticks_msec()-20,true)
			await process_frame
			await process_frame
			if spoken and cue > 0:
				await create_timer(.21).timeout
			var caption: String = view.narration.text
			assert(view.narration.is_visible_in_tree() and caption == view.echoes.caption())
			assert(voice._last_caption == caption and voice.CUES[caption] == "cue_%02d" % (cue+1))
			assert(voice.playing == spoken and voice._credit.is_visible_in_tree() == spoken)
			if cue == 0:
				assert(view.echoes.line_end - view.echoes.time > 8.)
				assert(view.pulse.current.playing != spoken)
				await create_timer(.2).timeout
				var bus := AudioServer.get_bus_index(view.score._music_bus)
				assert(bus > 0 and AudioServer.get_bus_volume_db(bus) == (-4. if spoken else 0.))
				assert(view.score._rooms.steps() != view.score._music_bus)
			if spoken:
				assert(voice.max_polyphony == 1 and voice.bus == &"Master")
				assert(voice.stream is AudioStreamOggVorbis and voice.stream not in seen)
				seen[voice.stream] = true
				assert("AI-generated" in voice._credit.text)
				assert(root.get_visible_rect().encloses(voice._credit.get_global_rect()))
				assert(not voice._credit.get_rect().intersects(view.narration.get_rect()))
			assert(not AudioServer.is_bus_mute(0))
		client.fail("Disconnected")
		assert(not view.active and view.panel.visible and not view.narration.visible)
		assert(not voice.playing and not voice._credit.visible and voice._last_caption.is_empty())
		assert(view.score._region.is_empty() and not view.score._rooms._source.playing)
		# A rejoin can begin with exactly the line being read at disconnect.
		client._accepted(role,host.positions,0,host.packet())
		client._sync(host.positions,host.angles,3,0,0,host.packet())
		await process_frame
		await process_frame
		assert(voice.playing == spoken and voice._credit.visible == spoken)
		if spoken:
			await settings(view,client,role)
		client.fail("Disconnected")
	var saved := ConfigFile.new()
	assert(saved.load(view.profile_path) == OK and saved.get_value("settings","voice_volume") == 0.)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(view.profile_path))
	# Closing the game directly skips the disconnect menu.
	sound.voice_volume.value = .8
	if "rain" in voice.catalog:
		host.enter(Campaign.REGIONS.find("rain"))
	client._accepted(role,host.positions,0,host.packet())
	client._sync(host.positions,host.angles,3,0,0,host.packet())
	await process_frame
	assert(voice.playing)
	await mix(view)
	root.remove_child(main)
	assert(not voice.playing and not voice._credit.visible and voice._last_caption.is_empty())
	host.free()
	main.free()
	await process_frame
	print("Client audio and captions passed for role ",role)

func settings(view: Node, client: Session, role: int) -> void:
	var voice = view.story_voice
	var sound = view.controls
	var reading = voice.get_stream_playback()
	client.present = 1 << role
	view._open_settings()
	await process_frame
	assert(not view.score._present and not view.narration.get_rect().intersects(view.panel.get_rect()))
	view.panel.hide()
	sound.open()
	sound.volume.value = 0
	await process_frame
	await process_frame
	assert(AudioServer.is_bus_mute(0) and voice.get_stream_playback() == reading)
	assert(not view.narration.get_rect().intersects(sound.get_rect()))
	sound.volume.value = 80
	sound.voice_volume.value = .4
	await process_frame
	assert(voice.get_stream_playback() == reading and is_equal_approx(voice.volume_linear,.4))
	sound.voice_volume.value = 0
	await process_frame
	assert(not AudioServer.is_bus_mute(0) and not voice.playing and not voice._credit.visible)
	assert(view.narration.visible and view.narration.text == view.echoes.caption())
	await create_timer(.8).timeout
	assert(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(view.score._music_bus)) == 0.)

func mix(view: Node) -> void:
	# Measure the live game output and its music stem during the same line.
	var bus := AudioServer.get_bus_index(view.score._music_bus)
	var captures := [AudioEffectCapture.new(),AudioEffectCapture.new()]
	for i in 2:
		captures[i].buffer_length = 2.
		AudioServer.add_bus_effect([0,bus][i],captures[i])
	await create_timer(1.2).timeout
	var rms := Vector2.ZERO
	var peak := 0.
	for i in 2:
		var frames: PackedVector2Array = captures[i].get_buffer(captures[i].get_frames_available())
		AudioServer.remove_bus_effect([0,bus][i],0)
		assert(frames.size() > AudioServer.get_mix_rate()*.6)
		for frame in frames:
			rms[i] += frame.length_squared()*.5
			peak = maxf(peak,maxf(absf(frame.x),absf(frame.y)))
		rms[i] = sqrt(rms[i]/frames.size())
	print("Game and music RMS ",rms,", peak ",peak)
	assert(view.story_voice.playing and view.story_voice._credit.visible)
	assert(peak < .99 and rms.y > .001 and rms.x > rms.y)
