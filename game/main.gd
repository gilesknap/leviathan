extends Node

const Passage = preload("res://passage.gd")
const Session = preload("res://session.gd")
var solo: Node
var net := Session.new()
var args := {}
var view: Node
var port: int
var closing := false
var last_probe_region := -1
var cleared := -1
var probe_region := -1

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=", true, 1)
		args[parts[0]] = parts[1] if parts.size() == 2 else ""
	if args.has("--list-regions"):
		print("CAMPAIGN ",",".join(Session.Campaign.ROUTE))
		net.free()
		get_tree().quit()
		return
	last_probe_region = int(args.get("--through",-1))
	port = int(args.get("--port", Session.PORT))
	if args.has("--solo"):
		args = {"--solo": ""}
		solo = preload("res://solo.gd").new()
		add_child(solo)
		# All three multiplayer roots see the same relative RPC path, Session.
		solo.add_peer("Human",net)
	else:
		net.name = "Session"
		add_child(net)
	net.problem.connect(_problem)
	net.joined.connect(_joined)
	if args.has("--server"):
		net.preview = args.has("--preview")
		net.story = args.has("--story") and not net.preview
		net.playtest = net.story and args.has("--playtest")
		net.status_path = args.get("--status","")
		if net.story and args.has("--test-region") and args.has("--save"):
			var region := str(args["--test-region"])
			var index := region.to_int() if region.is_valid_int() else Session.Campaign.REGIONS.find(region)
			if index < 0 or index >= Session.Campaign.REGIONS.size():
				push_error("Unknown test region " + region)
				get_tree().quit(2)
				return
			net.enter(index)
		var path := "user://story.cfg" if net.story else "user://calibration.cfg"
		net.serve(args.get("--save", path), port, args.has("--reset-roles"), args.get("--bind","*"))
		return
	if not args.has("--probe"):
		view = load("res://display.gd").new()
		add_child(view)
		view.start(net, args)
		view.address.text = join_address(args, view.address.text)
		get_tree().auto_accept_quit = false
		get_window().close_requested.connect(shutdown)
		view.quit_requested.connect(shutdown)
	if solo:
		solo.start(net)
	elif view and args.has("--join-local"):
		# The two-window launcher uses each window's normal menu identity.
		view.address.text = "127.0.0.1"
		view._join(int(args.has("--second")))
	elif args.has("--role"):
		var choice := int(args["--role"])
		net.join_session(join_address(args,"127.0.0.1"), port, choice, args.get("--profile", str(choice).repeat(32)))

static func join_address(options: Dictionary, fallback: String) -> String:
	if options.has("--solo") or options.has("--join-local"):
		return "127.0.0.1"
	if options.has("--host"):
		return options["--host"]
	if OS.has_feature("template"):
		var file := FileAccess.open(OS.get_executable_path().get_base_dir().path_join("server.txt"),FileAccess.READ)
		if file:
			var host := file.get_line().strip_edges()
			if not host.is_empty():
				return host
	return fallback

func _problem(message: String) -> void:
	if message == Session.FINISHED and args.has("--probe"):
		print(message)
		get_tree().quit()
		return
	print("ERROR " if net.hosting or args.has("--probe") else "MENU ", message)
	if solo:
		if not closing:
			if DisplayServer.get_name() != "headless":
				OS.alert(message, "Leviathan solo demo")
			shutdown.call_deferred(FAILED)
	elif net.hosting or args.has("--probe"):
		get_tree().quit(2)
	elif view:
		view.menu(message)

func _joined() -> void:
	print("ACCEPT ", net.role, " progress=", net.tuned)
	probe_region = net.chapter
	if view:
		view.play()

func _physics_process(_delta: float) -> void:
	if not args.has("--probe") or net.role < 0:
		return
	if net.story:
		_probe_story()
		return
	# Drive the same input and interaction requests as a player. No state overrides.
	var pad: Vector2 = net.PADS[net.role]
	var offset := pad - net.predicted
	var move := Vector2.ZERO
	if offset.length() > 1.5:
		move = offset.normalized()
	net.control(move, Vector2.ZERO)
	if Engine.get_physics_frames() % 15 == 0:
		print("STATE ", net.present, " ", net.tuned, " ", net.positions[net.role])
		net.activate.rpc_id(1,net.chapter)

var next_action := 0
var crossing := 0
var last_stage := -1

func _probe_story() -> void:
	if net.intermission:
		net.control(Vector2.ZERO,Vector2.ZERO)
		if net.sequence % 20 == 0 and net.present == 3:
			print("PAUSED ",net.votes)
			if not args.has("--wait"):
				net.decide.rpc_id(1,args.has("--finish"))
		return
	# A walk-through edge can complete between two snapshots.
	var crossed := net.chapter != probe_region
	var finished := probe_region if crossed else net.chapter
	probe_region = net.chapter
	if crossed or (net.passage.victory and not net.walking_exit()):
		if cleared != finished:
			cleared = finished
			print("CLEARED ",Session.Campaign.REGIONS[cleared])
		if (not crossed and net.final_region()) or args.has("--single") or finished == last_probe_region:
			print("FINISHED")
			get_tree().quit()
			return
		if not crossed:
			net.control(Vector2.ZERO,Vector2.ZERO)
			if net.sequence % 20 == 0:
				net.activate.rpc_id(1,net.chapter)
			return
	if net.travel:
		var target := net.travel.target(net.predicted,net.role)
		var step := target-net.predicted
		net.control(step.normalized() if step.length() > .08 else Vector2.ZERO,Vector2.ZERO)
		if net.sequence % 180 == 0:
			print("TRAVEL ",net.positions," TARGET ",target," RIDE ",net.travel.ticks)
		return
	if net.chapter > 0 or net.passage.journey.active:
		var players := net.positions.duplicate()
		players[net.role] = net.predicted
		var action: Vector3 = net.passage.probe(net.role,players)
		net.control(Vector2(action.x,action.y).limit_length(),Vector2.ZERO)
		if action.z > 0 and net.present == 3 and net.sequence >= next_action:
			net.activate.rpc_id(1,net.chapter)
			next_action = net.sequence + 24
		if net.sequence % 180 == 0:
			print("AT ",players," ACTION ",action," STATE ",net.passage.snapshot())
		return
	var p := net.passage as Passage
	var side := -1 if net.role == 0 else 1
	var here := net.predicted
	var target := here
	var interact := false
	if p.stage != last_stage:
		print("REGION ",p.stage)
		last_stage = p.stage
	match p.stage:
		0:
			if p.counts[net.role] < 4:
				var k: int = p.KEYS[net.role][p.counts[net.role]]
				target = p.key_position(net.role,k) - Vector2(side*1.0,0)
				interact = here.distance_to(target)<0.25
		1:
			if crossing == 0:
				target = Vector2(side*1.5,-10)
			elif not p.lifted:
				target = p.LIFTS[net.role]
			elif crossing == 1:
				target = Vector2(side*1.5,-26)
			elif crossing == 2:
				target = p.PLATES[net.role]
			else:
				target = p.PLATES[net.role+2]
			if (crossing == 0 or p.lifted) and here.distance_to(target)<0.35:
				crossing = mini(3,crossing+1)
		2:
			if here.y > -44:
				target = Vector2(side*1.5,-44.4)
			elif here.y > -58:
				target = Vector2(side*1.5,-58.4)
			else:
				target = p.NESTS[p.defeated]+Vector2(side,0)
				interact = p.attacker() == net.role and here.distance_to(target)<0.6
		3:
			if here.y > -76:
				target = Vector2(side*1.5,-76.4)
			else:
				target = Vector2(side*1.5,-85)

	var direction := (target-here).normalized() if here.distance_to(target)>0.15 else Vector2.ZERO
	net.control(direction, Vector2.ZERO)
	if interact and net.present == 3 and net.sequence >= next_action:
		net.activate.rpc_id(1,net.chapter)
		next_action = net.sequence + 24
	if net.sequence % 120 == 0:
		print("AT ",here," TARGET ",target," PROGRESS ",p.snapshot())

func shutdown(exit_code := OK) -> void:
	if closing:
		return
	closing = true
	# A close request can arrive before this frame’s view update.
	view.active = false
	view.process_mode = Node.PROCESS_MODE_DISABLED
	net.close_session()
	if solo:
		solo.stop()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Free the audio players first. The mixer retires their voices asynchronously.
	RenderingServer.render_loop_enabled = false
	view.queue_free()
	# Even on a slow renderer, run the mixer cleanup across several idle frames.
	for i in 8:
		await get_tree().process_frame
	await get_tree().create_timer(.2, true, false, true).timeout
	get_tree().quit(exit_code)
