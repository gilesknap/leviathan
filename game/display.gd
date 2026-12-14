extends Node3D

signal quit_requested(exit_code: int)

const Session = preload("res://session.gd")
const Body = preload("res://body.gd")
const Companion = preload("res://companion.gd")
const Pulse = preload("res://pulse.gd")
const NAMES := ["Human", "Robot"]
var net: Session
var shore := preload("res://shore.gd").new()
const Echoes = preload("res://echoes.gd")
var echoes: Node3D
const CrossingView = preload("res://crossing_view.gd")
var staged: CrossingView
const TravelView = preload("res://travel_view.gd")
var road: TravelView
var bearing_until := 0
const Atlas = preload("res://atlas.gd")
var atlas: Atlas
var visible_region := -1
var chapter_card := Label.new()
var signs: Array[Label3D] = []
var role_markers: Array[Label3D] = []
var transition_time := 0.0
var atrium: Node3D
var narration := Label.new()
var story_voice := preload("res://story_voice.gd").new()
var intro_pending := false
var archive_left := 0.
var score := preload("res://score.gd").new()
const Journey = preload("res://passage_journey.gd")
var deck_z := -Journey.DOCK
var walked := 0.0
var partner_walked := 0.0
var adjusting := false
var save_warning_until := 0
var subtitle := Label.new()
var resume := Button.new()
var leave := Button.new()
var mouse_speed := HSlider.new()
var camera := Camera3D.new()
var partner: Companion
var pulse: Pulse
var instruments := preload("res://instruments.gd").new()
var look := Vector2.ZERO
var layer := CanvasLayer.new()
var fleet := preload("res://paper_fleet.gd").new()
var panel := PanelContainer.new()
var controls := preload("res://controls.gd").new()
var pause_panel := PanelContainer.new()
var pause_status := Label.new()
var continue_button := Button.new()
var finish_button := Button.new()
var address := LineEdit.new()
var message := Label.new()
var choices: Array[Button] = []
var hud := Label.new()
var stats := Label.new()
var locator := Label.new()
var locate_until := 0
var identity: String
var prefs := ConfigFile.new()
var profile_path: String
var sensitivity := HSlider.new()
var invert := CheckBox.new()
var dead := HSlider.new()
var pad := -1
var wait_for_click := false
var capture := ""
var frames := 0
var arrival := 0.0
var last_note := ""
var note_until := 0
var active := false

func start(session: Session, args: Dictionary) -> void:
	net = session
	# Two local windows can both report focus during X11 startup.
	wait_for_click = args.has("--join-local")
	add_child(score)
	score.setup(story_voice)
	profile_path = "user://player-second.cfg" if args.has("--second") else "user://player.cfg"
	if net.solo:
		profile_path = "user://solo-player.cfg"
	prefs.load(profile_path)
	identity = prefs.get_value("player", "key", Crypto.new().generate_random_bytes(16).hex_encode())
	add_child(shore)
	add_child(instruments)
	instruments.build(Session.PADS)
	add_child(camera)
	camera.fov = 76
	camera.position = Vector3(0, 1.62, 5)
	add_child(layer)
	add_child(fleet)
	fleet.setup(layer)
	style_label(fleet.reading,18)
	fleet.reading.add_theme_color_override("font_color",Color("ffdfa3"))
	make_menu()
	layer.add_child(locator)
	style_label(locator, 18)
	locator.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	locator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	locator.size = Vector2(260, 32)
	layer.add_child(narration)
	layer.add_child(story_voice)
	style_label(narration,18)
	narration.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	narration.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	narration.offset_top = 72
	narration.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	narration.mouse_filter = Control.MOUSE_FILTER_IGNORE
	style_label(hud, 19)
	style_label(stats, 15)
	hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hud.offset_top = -84
	hud.offset_bottom = -24
	layer.add_child(stats)
	stats.position = Vector2(24, 18)
	layer.add_child(chapter_card)
	chapter_card.position = Vector2(24,40)
	chapter_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	style_label(chapter_card,21)
	chapter_card.add_theme_color_override("font_color", Color("ffdfa3"))
	chapter_card.hide()
	net.sounded.connect(_note)
	capture = args.get("--capture", "")
	menu("")
	# Keep the offline screenshot tool separate from the bare server flag.
	if args.get("--preview") in ["0","1"]:
		net.role = int(args["--preview"])
		net.story = args.has("--story")
		if args.has("--region"):
			net.enter(int(args["--region"]))
		if args.has("--stage"):
			net.passage.stage = int(args["--stage"])
		net.present = 3
		net.predicted = Session.SPAWN[net.role]
		if net.story:
			net.predicted = net.positions[net.role] if net.chapter else Vector2(-1, 5 - 32 * net.passage.stage)
			net.positions[net.role] = net.predicted
		net.positions[1-net.role] = net.predicted + Vector2(1.1, -3.2)
		net.angles[1-net.role] = Vector2(PI-0.3,0)
		play()

func style_label(label: Label, size: int) -> void:
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_outline_color",Color("04141c"))
	label.add_theme_constant_override("outline_size", 5)

func make_menu() -> void:
	var accept := InputEventJoypadButton.new()
	accept.device = -1
	accept.button_index = JOY_BUTTON_A
	if not InputMap.action_has_event("ui_accept", accept):
		InputMap.action_add_event("ui_accept", accept)
	layer.add_child(panel)
	panel.z_index = 2
	controls.z_index = 2
	panel.position = Vector2(56, 40)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("06232bea")
	style.set_content_margin_all(30)
	style.border_width_top = 3
	style.border_color = Color("6dedda")
	panel.add_theme_stylebox_override("panel", style)
	_build_pause(style)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 328
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	var title := Label.new()
	title.text = "L E V I A T H A N"
	title.add_theme_font_size_override("font_size", 31)
	col.add_child(title)
	subtitle.text = "EXPEDITION    /    Connect to host"
	subtitle.modulate = Color("7defdc")
	col.add_child(subtitle)
	address.placeholder_text = "Server IP or hostname"
	address.text = prefs.get_value("player", "host", "127.0.0.1")
	address.custom_minimum_size.y = 42
	col.add_child(address)
	for i in 2:
		var button := Button.new()
		button.text = "Join as " + NAMES[i]
		button.custom_minimum_size.y = 48
		button.pressed.connect(_join.bind(i))
		choices.append(button)
		col.add_child(button)
	resume.text = "Resume"
	resume.custom_minimum_size.y = 44
	resume.pressed.connect(_resume)
	col.add_child(resume)
	_slider(col, sensitivity, "Controller sensitivity", 0.25, 2.5, prefs.get_value("player","Look sensitivity",1.0))
	_slider(col, mouse_speed, "Mouse sensitivity", 0.25, 2.5, prefs.get_value("player","Look sensitivity",1.0))
	_slider(col, dead, "Stick dead zone", 0.05, 0.45, 0.15)
	invert.text = "Invert vertical look"
	invert.button_pressed = prefs.get_value("player","invert",false)
	col.add_child(invert)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.custom_minimum_size.y = 50
	col.add_child(message)
	layer.add_child(controls)
	controls.build(prefs, style, profile_path)
	get_window().focus_exited.connect(func():
		if active:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE)
	get_window().focus_entered.connect(func():
		if wait_for_click:
			return
		# X11 may still be releasing the previous window’s pointer grab.
		# Connecting the method lets Godot drop it if the view closes first.
		get_tree().create_timer(.12).timeout.connect(_capture_after_switch))
	var settings := Button.new()
	settings.text = "Controls and sound"
	settings.pressed.connect(func():
		panel.hide()
		controls.open())
	controls.done.connect(func(saved: bool):
		if not saved:
			message.text = "Could not save controller settings."
		panel.show()
		settings.grab_focus())
	col.add_child(settings)
	leave.text = "Quit"
	leave.pressed.connect(func():
		if adjusting and not net.solo:
			net.fail("Disconnected. Choose a role to rejoin.")
		else:
			quit_requested.emit(OK))
	col.add_child(leave)

func _build_pause(style: StyleBoxFlat) -> void:
	layer.add_child(pause_panel)
	pause_panel.z_index = 2
	pause_panel.add_theme_stylebox_override("panel",style)
	pause_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pause_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pause_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 460
	column.add_theme_constant_override("separation",14)
	pause_panel.add_child(column)
	var heading := Label.new()
	heading.text = "Chapter 1 complete"
	heading.add_theme_font_size_override("font_size",32)
	column.add_child(heading)
	column.add_child(pause_status)
	continue_button.text = "Continue together"
	finish_button.text = "Save and finish for both"
	for button in [continue_button,finish_button]:
		button.custom_minimum_size.y = 52
		column.add_child(button)
		button.pressed.connect(_choose.bind(button == finish_button))
	pause_panel.hide()

func _choose(finish: bool) -> void:
	if net.intermission and (finish or net.present == 3):
		net.decide.rpc_id(1,finish)

func _show_pause() -> void:
	if not pause_panel.visible:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		pause_panel.show()
		continue_button.grab_focus()
		fleet.clear()
		story_voice.present("","",0.)
		stats.hide()
		chapter_card.hide()
		locator.hide()
		hud.text = ""
		narration.text = ""
	var status := "Both players must choose Continue together."
	if net.present != 3:
		status = "Waiting for your companion to rejoin."
	elif net.votes & (1 << net.role):
		status = "Your vote is in. Waiting for your companion."
	pause_status.text = "Paused  ·  Chapter 2 saved. Rejoin to resume.\n" + status

func _capture_after_switch() -> void:
	if net.intermission or wait_for_click or not active or adjusting or not get_window().has_focus():
		return
	# A failed X11 grab can leave Godot reporting capture. Force a fresh grab.
	if DisplayServer.get_name() == "X11":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _slider(parent: Control, slider: HSlider, title: String, low: float, high: float, initial: float) -> void:
	var label := Label.new()
	parent.add_child(label)
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.05
	slider.value_changed.connect(func(v: float): label.text = "%s     %.2f" % [title,v])
	slider.value = prefs.get_value("player",title,initial)
	label.text = "%s     %.2f" % [title, slider.value]
	parent.add_child(slider)

func _settings_mode(enabled: bool) -> void:
	adjusting = enabled
	address.visible = not enabled and not net.solo
	for choice in choices:
		choice.visible = not enabled and not net.solo
	resume.visible = enabled
	leave.text = "Disconnect" if enabled and not net.solo else "Quit"
	subtitle.text = "SETTINGS    /    Game continues online" if enabled else "EXPEDITION    /    Connect to host"
	message.text = "Esc or Start to resume" if enabled else ""
	panel.reset_size()

func _open_settings() -> void:
	_settings_mode(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	panel.show()
	resume.grab_focus()

func _resume() -> void:
	save_warning_until = 0 if _save_look() else Time.get_ticks_msec() + 4000
	panel.hide()
	_settings_mode(false)
	if controls.window_focused and not wait_for_click:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func menu(text: String) -> void:
	pause_panel.hide()
	if controls.visible:
		controls.store_settings()
	if (adjusting or controls.visible) and not _save_look():
		text += " Cannot save your profile."
	save_warning_until = 0
	controls.hide()
	controls.waiting = -1
	_settings_mode(false)
	active = false
	fleet.clear()
	visible_region = -1
	chapter_card.hide()
	signs.clear()
	role_markers.clear()
	if atrium:
		_clear_region()
		atrium = null
		echoes = null
		pulse = null
		add_child(shore)
	instruments.show()
	score.set_stage(0)
	score.set_context("", Vector3.ZERO, Vector3.ZERO, false)
	story_voice.present("", "", 0.0)
	narration.hide()
	camera.position = Vector3(0,1.62,5)
	camera.rotation = Vector3.ZERO
	if partner:
		partner.queue_free()
		partner = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	panel.show()
	hud.hide()
	locator.hide()
	locate_until = 0
	stats.hide()
	if net.solo:
		subtitle.text = "FIRST BREATH    /    Solo demo"
		message.text = "Starting your local game…"
		return
	message.text = text if text else "Enter the host address. Choose a different role on each PC."
	for b in choices:
		b.disabled = false
	choices[0].grab_focus()

func _join(i: int) -> void:
	if net.solo:
		return
	var host := address.text.strip_edges()
	if host.is_empty():
		message.text = "Enter the server address first."
		return
	prefs.set_value("player","host",host)
	prefs.set_value("player","key",identity)
	if not _save_look():
		return
	message.text = "Connecting…"
	for b in choices:
		b.disabled = true
	net.join_session(host, get_parent().port, i, identity)

func _save_look() -> bool:
	prefs.set_value("player","Controller sensitivity",sensitivity.value)
	prefs.set_value("player","Mouse sensitivity",mouse_speed.value)
	prefs.set_value("player","Stick dead zone",dead.value)
	prefs.set_value("player","invert",invert.button_pressed)
	if prefs.save(profile_path) != OK:
		message.text = "Cannot save your profile."
		return false
	return true

func play() -> void:
	arrival = 0.
	active = true
	if net.story:
		remove_child(shore)
		instruments.hide()
		_enter_region()
		narration.show()
	panel.hide()
	# Joining can finish while the player is editing bindings.
	if controls.visible:
		_settings_mode(true)
	hud.show()
	stats.show()
	if controls.window_focused and not adjusting and not wait_for_click:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	look = net.angles[net.role]
	partner = Companion.new()
	add_child(partner)
	partner.setup(1-net.role)
	partner.position = world(net.positions[1-net.role])
	camera.position = eye()

func _clear_region() -> void:
	if road:
		road.release()
		road = null
	bearing_until = 0
	if atlas:
		remove_child(atlas)
		atlas.queue_free()
		atlas = null
	archive_left = 0.
	if staged:
		remove_child(staged)
		staged.queue_free()
		staged = null
	elif atrium:
		remove_child(atrium)
		atrium.queue_free()
	transform = Transform3D.IDENTITY

func _cross() -> void:
	# Change coordinate frame without disturbing global transforms,
	# movement smoothing, partner animation, pitch or yaw.
	var offset := staged.position
	camera.position -= offset
	partner.position -= offset
	position = Vector3.ZERO
	archive_left = echoes.archive_left
	if not echoes.finale:
		archive_left = Echoes.ARCHIVE_SECONDS
	echoes.queue_free()
	pulse.queue_free()
	atrium.recede()
	staged.arrive(net.passage)
	atlas.rebase(offset)
	atlas.match_air(staged.pulse.water)
	atrium = staged
	echoes = staged.destination
	pulse = staged.pulse
	staged = null
	visible_region = net.chapter
	signs.clear()
	role_markers.clear()
	intro_pending = net.present != 3

func _landmarks(neighbour := "") -> void:
	remove_child(atlas)
	atlas.queue_free()
	atlas = Atlas.new()
	add_child(atlas)
	atlas.overlap = net.incoming() != null
	atlas.build(Session.Campaign.REGIONS[net.chapter],net.keepsake,neighbour)

func _depart() -> void:
	road = TravelView.new()
	add_child(road)
	road.build(net.travel,atrium,echoes,net.role)
	road.present(0.,eye(),world(net.positions[1-net.role]),net.pulse_time())
	_landmarks(net.travel.art.TO)
	bearing_until = 0

func _arrive() -> void:
	# Re-express all live transforms together. Input is local to the new
	# frame from this point, while world-space pitch, yaw and motion persist.
	var frame := road.road.frame
	transform *= frame
	camera.transform = frame.affine_inverse()*camera.transform
	partner.transform = frame.affine_inverse()*partner.transform
	look.x = wrapf(look.x-net.turn,-PI,PI)
	road.arrive()
	atrium = road.destination
	echoes = atrium
	pulse = road.pulse
	visible_region = net.chapter
	_landmarks(road.road.art.FROM)
	_collect_signs()
	_title()

func _enter_region() -> void:
	if road and not road.arrived and net.arrived_by_road and net.chapter == visible_region+1:
		_arrive()
		return
	var incoming := net.incoming()
	if staged and net.chapter == visible_region+1 and incoming:
		_cross()
		return
	_clear_region()
	visible_region = net.chapter
	if net.chapter == 0:
		deck_z = -Journey.boat(net.passage.journey.flight)
		atrium = preload("res://atrium.gd").new()
		if Session.Campaign.crossing(net.chapter) and (not net.passage.victory or net.walking_exit()):
			staged = CrossingView.new()
			add_child(staged)
			staged.build(net.chapter,net.role)
			atrium.world = staged.world
			position = -staged.position
			atrium.position = position
			staged.add_child(atrium)
			atrium.env.fog_height += position.y
		else:
			add_child(atrium)
		echoes = Echoes.new()
		atrium.add_child(echoes)
		if staged:
			echoes.landing = staged.landing
	else:
		atrium = Session.Campaign.scenery(net.chapter)
		add_child(atrium)
		echoes = atrium
	# A rejoining holder may be far from the chapter's default checkpoint.
	if "rendered_players" in echoes:
		echoes.rendered_players = net.positions.duplicate()
		echoes.rendered_players[net.role] = net.predicted
	echoes.build(net.passage,net.role)
	if incoming:
		CrossingView.restore(atrium,incoming.offset())
	if not net.preview:
		atlas = Atlas.new()
		add_child(atlas)
		atlas.overlap = staged != null or incoming != null
		atlas.build(Session.Campaign.REGIONS[net.chapter],net.keepsake)
	intro_pending = Session.Campaign.REGIONS[net.chapter] == "grove" and net.present != 3
	pulse = Pulse.new()
	atrium.add_child(pulse)
	pulse.build(Session.Campaign.REGIONS[net.chapter])
	_collect_signs()
	look = Vector2.ZERO
	camera.position = eye()
	if partner:
		partner.arrive()
		partner.position = world(net.positions[1-net.role])
	_title()

func _collect_signs() -> void:
	signs.clear()
	role_markers.clear()
	for label: Label3D in atrium.find_children("*","Label3D",true,false):
		# Some chapters scale the sign and its backing together and hide it at reach.
		if label.is_in_group("distance_scaled_signs"):
			continue
		if label.billboard == BaseMaterial3D.BILLBOARD_ENABLED and not label.fixed_size:
			signs.append(label)
			if label.text in NAMES:
				role_markers.append(label)

func _title() -> void:
	transition_time = 3.8
	var number := "Preview" if net.preview else "%02d" % mini(net.chapter+1,Session.Campaign.ROUTE.size())
	chapter_card.text = "%s    /    %s" % [number,Session.Campaign.title(net.chapter)]
	chapter_card.show()

# Cap billboard text at roughly 5% of the screen height. Use forward depth
# so a sign at the edge of the view stays the same size as one in the centre.
func _fit_signs() -> void:
	var forward := -camera.global_basis.z
	for marker in role_markers:
		var distance := camera.global_position.distance_to(marker.global_position)
		marker.transparency = 1. - smoothstep(.9,1.65,distance)
	for label in signs:
		var depth := forward.dot(label.global_position-camera.global_position)
		var height := label.font_size*label.pixel_size
		var factor := clampf(depth*.08/height,.001,1.)
		if not is_equal_approx(label.scale.x,factor):
			label.scale = Vector3.ONE*factor

func eye() -> Vector3:
	return world(net.predicted) + Vector3.UP*Body.EYES[net.role]

func world(pos: Vector2) -> Vector3:
	if net.story and net.travel:
		return Session.Travel.floor_point(net.travel,pos)
	var y: float = net.passage.height(pos) if net.story else 0.0
	return Vector3(pos.x,y,pos.y)

func _use_target(i: int) -> Vector3:
	if not echoes:
		return world(Session.PADS[i])+Vector3.UP
	var data := net.passage
	var pos := net.positions[i]
	match Session.Campaign.REGIONS[net.chapter]:
		"passage":
			var key: int = data.nearest_key(i,pos)
			if key >= 0:
				return to_global(world(data.key_position(i,key)))+Vector3.UP
		"grove":
			var site: int = data.site(pos)
			if site >= 0:
				return world(data.CENTERS[site])+Vector3.UP
	return Vector3.INF

# Use the visible grip after scenery interpolation, never a puzzle goal.
func _grip(i: int) -> Vector3:
	if not echoes or net.travel:
		return Vector3.INF
	var data := net.passage
	match Session.Campaign.REGIONS[net.chapter]:
		"rain":
			if i == 0 and data.hauling:
				return echoes.art.tips[data.index(data.hauling)].global_position
		"aerie":
			if data.released & (1<<i) and not data.ascent:
				return echoes.art.handles[i].global_position
		"wing":
			if data.caught & (1<<i) and data.groove(i,echoes.rendered_players[i]):
				return echoes.art.bobbins[i].global_position
		"silk":
			if data.hands[i] == data.HELD:
				return echoes.art.ends[i].global_position
		"eclipse":
			if i == 0 and data.towing:
				return echoes.art.grip.global_position
		"springs":
			if i == 0 and data.held:
				return echoes.art.cuff.to_global(echoes.art.HANDLE)
	return Vector3.INF

func _note(i: int, played_string := -1) -> void:
	if partner:
		if i != net.role:
			partner.acknowledge(_use_target(i))
		else:
			partner.listen()
	var pitch := 1.0
	if played_string in [0,1,2]:
		pitch = pow(2.0,[0,4,7][played_string]/12.0)
	elif echoes and not net.preview and not net.solo and net.final_region() and net.passage.stage == 3:
		var steps := [0,2,4,7,4,0]
		pitch = pow(2.0,steps[clampi(net.passage.song,0,5)]/12.0)
	instruments.sounders[i].pitch_scale = pitch
	if echoes:
		instruments.sounders[i].global_position = to_global(world(net.positions[i])+Vector3.UP*Body.EYES[i])
	else:
		instruments.sounders[i].position = world(Session.PADS[i])+Vector3.UP*1.45
	instruments.ring(i)
	last_note = ["Amber • low tone", "Jade • high tone"][i]
	note_until = Time.get_ticks_msec() + 1400

func _input(event: InputEvent) -> void:
	if not controls.window_focused:
		return
	# Only deliberate input changes the prompts. Ignore stick releases,
	# trigger rest positions and the keys used to switch windows.
	if event is InputEventJoypadMotion:
		if event.axis <= JOY_AXIS_RIGHT_Y and absf(event.axis_value)>dead.value:
			pad = event.device
		return
	if event is InputEventJoypadButton and event.pressed:
		pad = event.device
	elif event is InputEventKey and event.pressed:
		var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
		if key not in [KEY_ALT,KEY_TAB,KEY_META,KEY_SHIFT,KEY_CTRL]:
			pad = -1
	elif event is InputEventMouseButton and event.pressed:
		pad = -1
	if not active:
		return
	if controls.visible:
		return
	if net.intermission and not adjusting:
		if pause_panel.visible and event is InputEventJoypadButton and event.pressed:
			if event.button_index in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN]:
				var target := continue_button if event.button_index == JOY_BUTTON_DPAD_UP else finish_button
				target.grab_focus()
				get_viewport().set_input_as_handled()
		return
	if event.is_pressed() and not event.is_echo() and (event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_START)):
		get_viewport().set_input_as_handled()
		if adjusting:
			_resume()
		else:
			_open_settings()
		return
	if adjusting:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse_look(event.relative)
	if not event.is_pressed() or event.is_echo():
		return
	if event is InputEventMouseButton:
		if wait_for_click:
			if event.button_index == MOUSE_BUTTON_LEFT:
				wait_for_click = false
				_capture_after_switch()
			get_viewport().set_input_as_handled()
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			_capture_after_switch()
		elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if echoes and not intro_pending and controls.pressed(event,5):
		archive_left = 0.
		if net.travel:
			bearing_until = Time.get_ticks_msec()+9000
		else:
			echoes.request_hint()
	elif controls.pressed(event,4) and not net.travel:
		if echoes and echoes.has_method("attempted"):
			echoes.attempted(net.predicted)
		net.activate.rpc_id(1,net.chapter)
	elif (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE) or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_DPAD_UP):
		locate_until = Time.get_ticks_msec() + 4000

func _locate(other: int) -> void:
	locator.visible = partner.visible and (partner.down or Time.get_ticks_msec() < locate_until)
	if not locator.visible:
		return
	var point: Vector3 = partner.global_position + Vector3.UP * (0.65 if partner.down else Body.HEIGHT[other] + 0.3)
	var bounds := get_viewport().get_visible_rect().size
	var margin := Vector2(locator.size.x * 0.5 + 10, 140)
	var center := bounds * 0.5
	var direction := ""
	if camera.to_local(point).z >= -camera.near:
		var right := camera.global_basis.x.dot(point - camera.global_position) >= 0
		center.x = bounds.x if right else 0.0
		direction = "Turn right" if right else "Turn left"
	else:
		center = camera.unproject_position(point)
		if center.x < margin.x or center.x > bounds.x - margin.x:
			direction = "Left" if center.x < margin.x else "Right"
		elif center.y < margin.y or center.y > bounds.y - margin.y:
			direction = "Above" if center.y < margin.y else "Below"
	locator.position = center.clamp(margin, bounds - margin) - locator.size * 0.5
	if fleet.reading.visible:
		locator.position.y = minf(locator.position.y, fleet.reading.position.y - locator.size.y - 10)
	if echoes and echoes.has_method("hud_obstacle"):
		var occupied: Rect2 = echoes.hud_obstacle()
		if locator.get_rect().intersects(occupied):
			if fleet.reading.visible:
				locator.position.x = occupied.position.x - locator.size.x - 10
			else:
				locator.position.y = occupied.end.y + 10
	locator.modulate = Color("ffda8a") if other == 0 else Color("8affdf")
	var title: String = ("Assist " if partner.down else "") + NAMES[other]
	var metres := world(net.predicted).distance_to(partner.position)
	locator.text = "%s   %.1f m" % [title, metres]
	if direction != "":
		locator.text += "   ·   " + direction

func _mouse_look(relative: Vector2) -> void:
	_turn(relative * 0.004 * mouse_speed.value)

func _controller_look(stick: Vector2, delta: float) -> void:
	_turn(stick * stick.length() * 3.3 * delta * sensitivity.value)

func _turn(amount: Vector2) -> void:
	look.x = wrapf(look.x - amount.x, -PI, PI)
	look.y = clampf(look.y + amount.y*(1 if invert.button_pressed else -1), -1.48,1.48)

func _stick(device: int, x: JoyAxis, y: JoyAxis) -> Vector2:
	var v := Vector2(Input.get_joy_axis(device,x), Input.get_joy_axis(device,y)).limit_length()
	return v.normalized() * maxf(0, (v.length()-dead.value)/(1-dead.value))

func _physics_process(delta: float) -> void:
	if not active or not net.peer:
		return
	if net.story and visible_region != net.chapter:
		_enter_region()
	if net.intermission or adjusting or not controls.window_focused:
		# Keep the idle player present while the other window has control.
		net.control(Vector2.ZERO, look)
		return
	var motion := controls.movement()
	for device in Input.get_connected_joypads():
		motion += _stick(device, JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
		var stick := _stick(device, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
		_controller_look(stick, delta)
	net.control(motion.limit_length().rotated(-look.x), look)

func _process(delta: float) -> void:
	frames += 1
	if not capture.is_empty() and frames == 8:
		await RenderingServer.frame_post_draw
		var result := get_viewport().get_texture().get_image().save_png(capture)
		quit_requested.emit(result)
		return
	instruments.update(delta,net.tuned)
	if not net.story:
		shore.swimmer.visible = active and net.tuned == 3
		if shore.swimmer.visible:
			shore.swimmer.advance(delta)
		else:
			shore.swimmer.phase = 0.
	if not active:
		return
	if net.story and visible_region != net.chapter:
		_enter_region()
	if net.intermission and not adjusting:
		_show_pause()
		return
	if pause_panel.visible:
		pause_panel.hide()
		_capture_after_switch()
		_title()
	if road and road.arrived and (net.passage.stage > 0 or net.travel):
		road.release()
		road = null
		_landmarks()
	if net.travel and not road:
		_depart()
	if chapter_card.visible:
		transition_time -= delta
		chapter_card.modulate.a = clampf(transition_time,0,1)
		chapter_card.visible = transition_time > 0
	var i := net.role
	var other := 1-i
	var blend := Body.motion_blend(delta)
	# Filter the deck with the same blend as both riders. Walking on
	# board still counts, even while the boat is moving.
	var carried := Vector3.ZERO
	if net.story and net.chapter == 0:
		var next_z := lerpf(deck_z,-Journey.boat(net.passage.journey.flight),blend)
		carried.z = next_z-deck_z
		deck_z = next_z
	elif net.travel and net.travel.duration:
		carried = (net.travel.centre()-road.rendered)*blend
	var distance := ((eye()-camera.position)*blend-carried).length()
	walked += distance
	if walked > (1.12 if i == 1 else 1.75):
		walked = 0.0
		score.footstep(i == 1)
	camera.position = camera.position.lerp(eye(), blend)
	camera.rotation = Vector3(look.y,look.x,0)
	partner.visible = net.present == 3
	partner.down = net.story and net.passage.health[other] == 0
	var target := world(net.positions[other])
	var motion := (target-partner.position)*blend-carried
	if net.story and Session.Campaign.REGIONS[net.chapter] == "lowstreet" and net.passage.clock:
		motion = Vector3.ZERO
	var travel := motion.length()
	if partner.visible and not partner.down and travel < 1.0:
		partner_walked += travel
		if partner_walked > (1.12 if other == 1 else 1.75):
			partner_walked = 0.0
			score.footstep(other == 1,partner)
	partner.position = partner.position.lerp(target, blend)
	partner.rotation.y = lerp_angle(partner.rotation.y,net.angles[other].x,blend)
	arrival += delta
	stats.modulate.a = 1. if echoes or adjusting else 1.-smoothstep(7.,9.,arrival)
	var device := "Keyboard + mouse" if pad < 0 else Input.get_joy_name(pad)
	stats.text = "%s    /    %s    /    %d fps" % [NAMES[i], device, Engine.get_frames_per_second()]
	var key := controls.binding(4 if pad<0 else 6)
	var response := Vector3.ZERO
	var preview_complete: bool = (net.preview or net.solo) and net.passage.victory
	if echoes:
		# Attach props to the visible pair. Prompts and hints use server positions.
		if "rendered_players" in echoes:
			echoes.rendered_players[i] = Vector2(camera.position.x,camera.position.z)
			echoes.rendered_players[other] = Vector2(partner.position.x,partner.position.z)
		echoes.update(delta, net.positions)
		_fit_signs()
		var region: String = Session.Campaign.REGIONS[net.chapter]
		if net.preview or net.travel or adjusting or controls.visible:
			fleet.clear()
		else:
			fleet.present(region,net.passage,net.positions,i,partner.visible)
		# Keep the full subtitle window for a slow join. Once started, a
		# transient loss of presence must not interrupt or replay the line.
		if archive_left > 0. or intro_pending:
			archive_left = maxf(0.,archive_left-delta)
			echoes.defer_intro(delta)
			intro_pending = not partner.visible
		# Online dialogue continues alongside either settings panel.
		var settings := controls if controls.visible else panel
		narration.offset_left = settings.get_rect().end.x + 16 if adjusting else 0
		narration.text = "" if preview_complete or intro_pending else echoes.caption()
		# Keep the outgoing cue's identity across the change of scenery.
		var voice_region := region
		if archive_left > 0.:
			narration.text = Echoes.ARCHIVE
			voice_region = "passage"
		var listening: bool = Session.Campaign.listening(net.chapter,net.passage.stage)
		story_voice.present(voice_region, narration.text, controls.voice_volume.value, listening)
		stats.visible = not preview_complete
		stats.text = "Hint   " + controls.binding(5 if pad<0 else 7)
		if pad < 0 or JOY_BUTTON_DPAD_UP not in controls.keys.slice(6):
			stats.text += "       Find partner   " + ("Middle mouse" if pad < 0 else "D-pad up")
		score.set_stage(Session.Campaign.music(net.chapter,net.passage.stage),listening)
		score.set_context(region, camera.position, partner.position, partner.visible)
		var swell := pulse.update(camera.position,listening or story_voice.playing,net.pulse_time())
		if staged and echoes.crossing:
			staged.approach(delta,atrium,net.positions,i,net.pulse_time())
			atlas.match_air(staged.world.environment)
		if road:
			road.present(delta,camera.position,partner.position,net.pulse_time())
			atlas.match_air(road.world.environment)
			atlas.reveal(road.viewer_fraction)
		if swell > 0.:
			response = partner.position.direction_to(pulse.nearest(partner.position).position)*swell
	_locate(other)
	partner.pose(delta,motion,net.angles[other],camera.global_position,
		net.travel if net.travel else (net.passage if echoes else null),_grip(other),response)
	var color: String = ["amber", "jade"][i]
	var close := net.predicted.distance_to(Session.PADS[i]) < 2.2
	stats.text += "       Settings   " + ("Esc" if pad < 0 else "Start")
	if wait_for_click and pad < 0 and not adjusting:
		stats.text += "       Left click to look"
	if adjusting:
		hud.text = ""
	elif preview_complete and net.solo:
		hud.text = "First Breath complete    ·    End of solo demo    ·    Close the window to finish"
	elif preview_complete:
		hud.text = "Preview complete    ·    %s then Disconnect, or close this window" % ("Esc" if pad < 0 else "Start")
	elif Time.get_ticks_msec() < save_warning_until:
		hud.text = "Settings applied but could not save your profile."
	elif net.peer and Time.get_ticks_msec() - net.last_sync > net.STALE_MS:
		hud.text = "Waiting for server…"
	elif net.present != 3:
		hud.text = "Waiting for your companion"
	elif net.travel:
		hud.text = _directions()
	elif echoes and net.passage.victory and not net.final_region() and not net.walking_exit():
		hud.text = "Waiting for your companion" if net.votes & (1 << i) else "[ %s ]   Continue together" % key
	elif echoes:
		hud.text = echoes.prompt(net.positions,key)
		if net.solo:
			hud.text = preload("res://solo.gd").prompt(net.passage,net.positions[0],key,hud.text)
	elif Time.get_ticks_msec() < note_until:
		hud.text = last_note
	elif net.tuned == 3:
		if shore.swimmer.phase < 9.5:
			hud.text = "Calibration complete    ·    Look up over the sea"
		else:
			hud.text = "Calibration complete    ·    %s near your beacon to repeat the tone" % key
	elif net.tuned & (1 << i):
		hud.text = "Signal received    ·    Waiting for the second tone"
	elif close:
		hud.text = "[ %s ]    Sound the %s beacon" % [key,color]
	else:
		hud.text = "Approach the %s beacon straight ahead" % color

func _directions() -> String:
	var route := net.travel
	var p := net.predicted
	if route.riding():
		return ""
	if route.ready(p,net.role):
		return "Stay here to enter together   ·   You can walk back"
	if route.duration and not route.ticks and route.aboard(p):
		return "Both aboard to depart   ·   You can step back"
	var note: String = route.art.guidance()
	var target := route.target(p,net.role)
	var dock := Session.Travel.xz(route.path[-1])
	if route.ticks == route.duration and (p.distance_to(dock) < route.width+1. or p.distance_to(Session.Travel.xz(route.branch_at(p,net.role))) < 1.1):
		note = "Walk to your landing"
		bearing_until = Time.get_ticks_msec()+3000
	if Time.get_ticks_msec() < bearing_until:
		var d := (target-p).rotated(look.x)
		var side := "right" if d.x > 0 else "left"
		var direction := "Straight ahead" if -d.y > absf(d.x)*2. else "Turn "+side
		if d.y > absf(d.x)*2.:
			direction = "Behind you"
		return note+"   ·   "+direction
	return note

func _exit_tree() -> void:
	if not shore.get_parent():
		shore.free()
