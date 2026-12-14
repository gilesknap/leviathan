extends SceneTree

const Atlas = preload("res://atlas.gd")
const Session = preload("res://session.gd")
const Campaign = preload("res://campaign.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	for key in preload("res://score_rooms.gd").LANDMARKS:
		assert(key in Campaign.REGIONS)
	for role in 2:
		await mount_campaign(role)
	await create_timer(.4).timeout
	quit()

func mount_campaign(role: int) -> void:
	var main := preload("res://main.tscn").instantiate()
	root.add_child(main)
	var host := Session.new()
	host.story = true
	var client: Session = main.net
	client.story = true
	client.role = role
	client.present = 3
	client.predicted = client.positions[role]
	main.view.play()
	for i in Campaign.REGIONS.size():
		assert(not Campaign.title(i).strip_edges().is_empty())
		for stage in 4:
			assert(Campaign.music(i,stage) in range(5))
		host.enter(i)
		assert(host.packet().size()*4 < 1024)
		assert(host.passage.snapshot()[0] == host.passage.stage)
		client.unpack(host.packet())
		client.positions = host.positions.duplicate()
		client.predicted = client.positions[role]
		await process_frame
		await process_frame
		assert(main.view.visible_region == i)
		assert(main.view.atlas.get_parent() == main.view)
		assert(main.view.atlas.transform == Transform3D.IDENTITY)
		assert(main.view.get_children().filter(func(node): return node is Atlas).size() == 1)
		var score = main.view.score
		assert(score._region == Campaign.REGIONS[i] and score._rooms._region == score._region)
		assert(score._rooms._listener == main.view.camera.position)
		assert(score._present and is_equal_approx(score._distance,main.view.camera.position.distance_to(main.view.partner.position)))
		var voice = main.view.story_voice
		var region: String = Campaign.REGIONS[i]
		var caption: String = main.view.echoes.caption()
		assert(main.view.narration.text == caption)
		assert(voice.playing == voice.catalog.get(region,{}).has(caption))
		if voice.playing:
			assert(voice._last_caption == caption and voice._credit.visible)
		assert(main.view.echoes.is_inside_tree())
		assert(client.passage.snapshot() == host.passage.snapshot())
		main.view.echoes.request_hint()
		await process_frame
		assert(main.view.camera.position.is_finite())
		assert(not main.view.echoes.caption().is_empty())
		assert(score._listening == (Campaign.REGIONS[i] in ["aerie","whistle","cochlea"]))
		if Campaign.REGIONS[i] == "aerie":
			for stage in [1,2,3]:
				client.passage.stage = stage
				main.view.pulse.previous = main.view.pulse.PERIOD - .01
				client._sample_pulse(client.PULSE_MS-10,Time.get_ticks_msec()-20,true)
				await process_frame
				assert(score._listening == (stage != 1))
				assert(main.view.pulse.current.playing == (stage == 1 and not voice.playing))
		if Campaign.REGIONS[i] in ["wake","horizon"]:
			client.passage.stage = 3
			await process_frame
			assert(score._listening)
		if Campaign.REGIONS[i] == "grove":
			var plaque: Label3D = main.view.echoes.labels[2]
			assert(plaque.visible and plaque.scale.x > 1.)
		if Campaign.REGIONS[i] == "cochlea":
			client.passage.stage = 1
			await process_frame
			assert(main.view.score._listening)
			client.passage.stage = 2
			await process_frame
			assert(not main.view.score._listening)
		assert(main.view.chapter_card.get_rect().end.y <= main.view.narration.position.y)
		if Campaign.REGIONS[i] == "prism":
			var label: Label3D = main.view.role_markers.back()
			var old_position: Vector3 = main.view.camera.position
			main.view.camera.position = label.global_position + Vector3.BACK*.6
			main.view._fit_signs()
			assert(label.transparency == 1.)
			assert(label.scale.x*label.font_size*label.pixel_size <= .049)
			main.view.camera.position = label.global_position + Vector3.BACK*12
			main.view._fit_signs()
			assert(label.transparency == 0.)
			assert(label.scale.is_equal_approx(Vector3.ONE))
			main.view.camera.position = old_position
		if role == 1 and Campaign.REGIONS[i] == "prism":
			var view: Node = main.view
			view.locate_until = Time.get_ticks_msec()+5000
			view.partner.position = view.camera.position + Vector3(16,0,1)
			view._locate(0)
			assert(view.locator.visible and not view.locator.get_rect().intersects(view.echoes.hud_obstacle()))
			var area: Node = view.echoes
			var game = client.passage
			var blocked := Vector2(13.4,-12.0)
			assert(area.prompt(PackedVector2Array([Vector2.ZERO,blocked]),"E").contains("Call"))
			area.attempted(blocked)
			assert(area.caption().contains("reef"))
			game.stage = 1
			game.cell[1] = 2
			game.eggs[1] = 2
			area.update(.1,client.positions)
			area.request_hint()
			assert(area.caption().contains("egg 1"))
			game.stage = 3
			area.update(.1,client.positions)
			assert(not area.chart.visible)
		print(Campaign.REGIONS[i]," mounted for role ",role)
	main.queue_free()
	host.free()
	await process_frame
