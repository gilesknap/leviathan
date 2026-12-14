extends SceneTree

const Body = preload("res://body.gd")
var scene = preload("res://labs/vista/vista.tscn").instantiate()
var out := OS.get_environment("OUT")
var role := 0
var frame_log: FileAccess
var capture := DisplayServer.get_name() != "headless"
var sequence := "--sequence" in OS.get_cmdline_user_args()

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	root.add_child(scene)
	scene.set_process(false)
	role = scene.role
	if capture:
		assert(not out.is_empty() and out.is_absolute_path())
		var report := "open-%d.jsonl" if scene.open_eye else "vista-%d.jsonl"
		frame_log = FileAccess.open(out.path_join(report % role),FileAccess.WRITE)
		assert(frame_log)
		for i in 4:
			await RenderingServer.frame_post_draw
	assert(scene.camera.current and scene.camera.fov == 76.)
	if scene.open_eye:
		assert(scene.finish.get_shader_parameter("blink") < .15)
		await shot("open")
		quit()
		return
	assert(scene.finish.get_shader_parameter("blink") == 1.)
	await shot("entry")
	assert(scene.buddy.position.distance_to(scene.camera.position) > 2.)
	assert(scene.camera.position.is_equal_approx(scene.world(scene.players[role])+Vector3.UP*Body.EYES[role]))
	# A companion left on the far side of the garden can't trigger the event.
	var key := InputEventKey.new()
	key.pressed = true
	key.physical_keycode = KEY_E
	var pad := InputEventJoypadButton.new()
	pad.pressed = true
	pad.button_index = JOY_BUTTON_A
	if root.has_focus():
		scene._unhandled_input(key)
		assert(not scene.following)
	else:
		print("Unfocused window, skipping input event checks")
		scene.following = false
	var start = scene.players.duplicate()
	for i in 320:
		scene.advance(Vector2.UP,1./60.)
	assert(scene.event < 0. and scene.players[role].y < -3.)
	assert(scene.opening == 0.)
	scene.players = start
	if root.has_focus():
		scene._unhandled_input(pad)
		assert(scene.following)
	else:
		scene.following = true
	scene.clock = 0.
	for i in 350:
		scene.advance(Vector2.UP,1./60.)
		if sequence and i%6 == 5:
			await shot("walk-%02d" % (i/6),1)
		if i == 135:
			await shot("garden")
		if scene.event >= 0.:
			break
	assert(scene.event == 0.)
	await shot("together")
	assert(scene.opening == 0.)
	for i in 81:
		for step in 6:
			scene.advance(Vector2.UP if i < 5 else Vector2.ZERO,1./60.)
		scene.eyes = Vector2(.22,.159)*smoothstep(0.,2.3,scene.event)
		if sequence or i in [8,17,21,26,34,45,59,78]:
			await shot("motion-%02d" % i,1 if sequence else 3)
	assert(scene.opening == 1.)
	scene.eyes = Vector2(-1.18,.1)
	await shot("sea")
	scene.eyes = Vector2(PI,.0)
	await shot("back")
	for i in 360:
		scene.advance(Vector2.DOWN,1./60.)
	assert(scene.event < 0. and not scene.entered and scene.opening == 0.)
	for i in 420:
		scene.advance(Vector2.UP,1./60.)
	assert(scene.entered)
	if root.has_focus():
		pad.button_index = JOY_BUTTON_Y
		scene._unhandled_input(pad)
		assert(scene.role == 1-role)
		key.physical_keycode = KEY_TAB
		scene._unhandled_input(key)
		assert(scene.role == role)
		print("PASS synthetic key and pad button events")
	if root.has_focus() and capture:
		var motion := InputEventMouseMotion.new()
		motion.relative = Vector2(60,100)
		scene._unhandled_input(motion)
		assert(is_equal_approx(scene.eyes.y,-.4))
		print("PASS synthetic mouse event")
	print("PASS role ",role)
	quit()

func shot(label: String, count := 4) -> void:
	if not capture:
		return
	scene.pose()
	var times := []
	var before := Time.get_ticks_usec()
	for i in count:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append((now-before)/1000.)
		before = now
	var path := out.path_join("%d-%s.png" % [role,label])
	assert(root.get_texture().get_image().save_png(path) == OK)
	var counters := {"frame":label,"ms":times,"camera":str(scene.camera.position),"event":scene.event,
		"fov":scene.camera.fov,"lid":scene.finish.get_shader_parameter("blink"),
		"draws":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)}
	frame_log.store_line(JSON.stringify(counters))
	frame_log.flush()
	print(counters)
