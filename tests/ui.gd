extends SceneTree

# Exercise the real menu and scene lifecycle without a display server.
func _initialize() -> void:
	run.call_deferred()

class UseProbe extends Node3D:
	var used := false
	func attempted(_position: Vector2) -> void:
		used = true

func press_pad(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 2
	event.button_index = button
	for pressed in [true, false]:
		event.pressed = pressed
		root.push_input(event)

func check_look(view: Node) -> void:
	view.look = Vector2.ZERO
	view.mouse_speed.value = 1.0
	view.sensitivity.value = 1.0
	view._mouse_look(Vector2(100,0))
	assert(is_equal_approx(view.look.x,-0.4))
	view.mouse_speed.value = 2.0
	view._controller_look(Vector2.RIGHT,0.1)
	assert(is_equal_approx(view.look.x,-0.73))
	view.sensitivity.value = 0.5
	view._mouse_look(Vector2(100,0))
	assert(is_equal_approx(view.look.x,-1.53))
	view._controller_look(Vector2.RIGHT,0.1)
	assert(is_equal_approx(view.look.x,-1.695))

func local_input(view: Node) -> void:
	assert(not view.wait_for_click)
	view.wait_for_click = true
	await process_frame
	assert("Left click" in view.stats.text)
	var stick := InputEventJoypadMotion.new()
	stick.device = 2
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = .8
	view._input(stick)
	stick.axis_value = 0.
	view._input(stick)
	var key := InputEventKey.new()
	key.pressed = true
	for modifier in [KEY_ALT,KEY_TAB,KEY_META,KEY_CTRL,KEY_SHIFT]:
		key.physical_keycode = modifier
		view._input(key)
	root.focus_exited.emit()
	root.focus_entered.emit()
	await create_timer(.18).timeout
	assert(view.pad == 2 and "Left click" not in view.stats.text)
	view._open_settings()
	view._resume()
	assert(view.wait_for_click)
	key.physical_keycode = KEY_W
	view._input(key)
	await process_frame
	await process_frame
	assert(view.pad == -1 and "Left click" in view.stats.text)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_MIDDLE
	click.pressed = true
	view._input(click)
	assert(view.wait_for_click and view.locate_until == 0)
	click.button_index = MOUSE_BUTTON_LEFT
	view._input(click)
	await process_frame
	assert(not view.wait_for_click and "Left click" not in view.stats.text)

func check_stamp() -> bool:
	var dial := preload("res://instruments.gd").new()
	var size := Vector3(.04,.08,.17)
	var frame := Basis(Vector3.UP,.43)
	dial._stamp(dial._gem,dial._brass,Vector3.ZERO,size,frame)
	var arrays := dial._cast(Vector3.ZERO).mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var valid := not vertices.is_empty() and normals.size() == vertices.size()
	for i in vertices.size():
		var local := frame.inverse()*vertices[i]
		var expected := frame*(local/(size*size)).normalized()
		valid = valid and normals[i].dot(expected) > .999
	dial.free()
	return valid

func run() -> void:
	if not check_stamp():
		push_error("Stretched beacon normals are incorrect")
		quit(1)
		return
	var main := preload("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var view: Node = main.view
	var net: Node = main.net
	view.profile_path = "user://ui-test-%s.cfg" % OS.get_process_id()
	view.controls.profile_path = view.profile_path
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	assert(enter.is_action("ui_accept"))
	check_look(view)
	for role in 2:
		net.story = true
		net.role = role
		net.present = 3
		net.predicted = net.positions[role]
		if role == 1:
			view.panel.hide()
			view.controls.open()
			view.controls.buttons[6].grab_focus()
			press_pad(JOY_BUTTON_A)
			assert(view.controls.waiting == 6)
		view.play()
		if role == 0:
			await local_input(view)
		if role == 1:
			press_pad(JOY_BUTTON_START)
			assert(view.adjusting and view.controls.visible and view.controls.waiting == -1)
			press_pad(JOY_BUTTON_START)
			assert(view.adjusting and view.panel.visible and not view.address.visible)
			press_pad(JOY_BUTTON_START)
			assert(view.active and not view.adjusting and not view.panel.visible)
		await process_frame
		var find
		if role == 0:
			find = InputEventMouseButton.new()
			find.button_index = MOUSE_BUTTON_MIDDLE
		else:
			find = InputEventJoypadButton.new()
			find.button_index = JOY_BUTTON_DPAD_UP
		find.pressed = true
		view._input(find)
		var other := 1-role
		for side in [-1, 1]:
			view.partner.position = view.camera.position + Vector3(side*3,0,4)
			view._locate(other)
			assert(view.locator.visible)
			assert(view.locator.text.ends_with("Turn right" if side > 0 else "Turn left"))
		view.fleet.reading.show()
		view.partner.position = view.camera.to_global(Vector3(0,-6,-2))
		view._locate(other)
		assert(view.locator.visible and not view.locator.get_rect().intersects(view.fleet.reading.get_rect()))
		view.fleet.clear()
		view.locate_until = 0
		view._locate(other)
		assert(not view.locator.visible)
		view.partner.down = true
		view._locate(other)
		assert(view.locator.visible and view.locator.text.begins_with("Assist"))
		view.partner.visible = false
		view._locate(other)
		assert(not view.locator.visible)
		for stage in 4:
			net.passage.stage = stage
			await process_frame
			for i in 3:
				var joy := InputEventJoypadButton.new()
				joy.button_index = JOY_BUTTON_Y
				joy.pressed = true
				view._input(joy)
				await process_frame
				if not view.narration.text.begins_with("HINT"):
					quit(1)
					return
		net.intermission = true
		await process_frame
		assert(view.continue_button.has_focus() and "Chapter 2 saved" in view.pause_status.text)
		press_pad(JOY_BUTTON_DPAD_DOWN)
		await process_frame
		assert(view.finish_button.has_focus())
		net.intermission = false
		await process_frame
		assert(not view.pause_panel.visible)
		var original: float = view.sensitivity.value
		for press in 2:
			var esc := InputEventKey.new()
			esc.keycode = KEY_ESCAPE
			esc.pressed = true
			root.push_input(esc)
			assert(view.pad == -1)
			if press == 0:
				assert(view.adjusting and view.resume.visible and not view.address.visible)
				view.mouse_speed.value = 1.65
		assert(view.active and not view.adjusting and view.sensitivity.value == original)
		var saved := ConfigFile.new()
		assert(saved.load(view.profile_path) == OK)
		assert(is_equal_approx(saved.get_value("player","Mouse sensitivity"),1.65))
		var probe := UseProbe.new()
		var echoes: Node = view.echoes
		view.echoes = probe
		press_pad(JOY_BUTTON_START)
		assert(view.resume.has_focus())
		press_pad(JOY_BUTTON_A)
		assert(view.active and not view.adjusting and not probe.used)
		view.echoes = echoes
		probe.free()
		press_pad(JOY_BUTTON_START)
		if role == 0:
			view.leave.grab_focus()
			press_pad(JOY_BUTTON_A)
		else:
			var path: String = view.profile_path
			view.profile_path = "user://missing-directory/profile.cfg"
			press_pad(JOY_BUTTON_A)
			await process_frame
			assert(view.active and not view.adjusting and view.hud.text.contains("could not save"))
			view.profile_path = path
			press_pad(JOY_BUTTON_START)
			view.mouse_speed.value = 2.25
			view.panel.hide()
			view.controls.open()
			view.controls.volume.value = 32
			net.fail("Connection lost.")
			assert(saved.load(path) == OK)
			assert(is_equal_approx(saved.get_value("player","Mouse sensitivity"),2.25))
			assert(saved.get_value("settings","volume") == 32)
		await process_frame
		if not view.panel.visible or view.active:
			quit(1)
			return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(view.profile_path))
	main.queue_free()
	await create_timer(0.3).timeout
	print("Both role menus, hints and exit paths passed")
	quit()
