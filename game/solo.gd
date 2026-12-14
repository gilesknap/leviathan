extends Node

# Local ENet peers live and die with the window. Only Robot sends automated inputs.
const Session = preload("res://session.gd")
const Passage = preload("res://passage.gd")
const LOCAL := "127.0.0.1"
var host: Session
var robot: Session
var next_use := 0
var approach := true

func add_peer(label: String, session: Session) -> void:
	var branch := Node.new()
	branch.name = label
	add_child(branch)
	get_tree().set_multiplayer(SceneMultiplayer.new(),branch.get_path())
	session.name = "Session"
	session.solo = true
	branch.add_child(session)

func start(human: Session) -> void:
	host = Session.new()
	add_peer("Host",host)
	host.problem.connect(human.problem.emit)
	host.story = true
	var crypto := Crypto.new()
	var path := "user://solo-%s.cfg" % crypto.generate_random_bytes(16).hex_encode()
	host.serve(path,0,false,LOCAL)
	if not host.peer or not host.peer.host:
		return
	var port := host.peer.host.get_local_port()
	robot = Session.new()
	add_peer("Robot",robot)
	robot.problem.connect(human.problem.emit)
	robot.join_session(LOCAL,port,1,crypto.generate_random_bytes(16).hex_encode())
	human.join_session(LOCAL,port,0,crypto.generate_random_bytes(16).hex_encode())

func stop() -> void:
	if robot:
		robot.close_session()
	if host:
		host.close_session()
		if FileAccess.file_exists(host.save_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(host.save_path))

static func prompt(p: Passage, here: Vector2, key: String, normal: String) -> String:
	if p.stage == 0:
		var count := p.counts[0]
		if count == 4:
			return "Your phrase is complete   ·   Waiting for Robot"
		var word: String = p.NAMES[p.KEYS[0][count]]
		var reed := p.nearest_key(0,here)
		var nearby := "[ %s ] %s" % [key,p.NAMES[reed]] if reed >= 0 else "Find the amber reeds on the left"
		return "Robot: Play %s   ·   %s   ·   %d / 4" % [word,nearby,count]
	if p.journey.choice() and not p.journey.lines[0] and not p.journey.line_at(here):
		return "Robot: Choose either path and use its wheel. I'll take the other."
	return normal

func _physics_process(_delta: float) -> void:
	if not robot or robot.role != 1:
		return
	var p := robot.passage as Passage
	var here := robot.predicted
	var target := here
	var use := false
	if p.journey.active:
		var j := p.journey
		var action := Vector3.ZERO
		if j.picks[0] and (not j.choice() or j.lines[0]):
			action = j.probe(1,here)
		_drive(Vector2(action.x,action.y),action.z > 0)
		return
	match p.stage:
		0:
			if p.counts[1] < 4:
				target = p.key_position(1,p.KEYS[1][p.counts[1]]) - Vector2.RIGHT
				use = here.distance_to(target) < .25
		1:
			if approach:
				target = Vector2(1.5,-10)
				approach = here.distance_to(target) > .35
			elif not p.lifted:
				target = p.LIFTS[1]
			elif here.y > -25.6:
				target = Vector2(1.5,-26)
			else:
				target = p.PLATES[1 if p.opened < 2 else 3]
		2:
			if here.y > -58:
				target = Vector2(1.5,-58.4)
			elif p.health[0] == 0:
				target = robot.positions[0]
				use = here.distance_to(target) < 2.
			elif p.attacker() == 1:
				target = p.NESTS[p.defeated] + Vector2.RIGHT
				use = here.distance_to(target) < .6
			else:
				target = Vector2(0,-65)
		3:
			target = Vector2(1.5,-85)
	_drive(here.direction_to(target) if here.distance_to(target) > .15 else Vector2.ZERO,use)

func _drive(direction: Vector2, use: bool) -> void:
	robot.control(direction,Vector2.ZERO)
	if use and robot.present == 3 and robot.sequence >= next_use:
		robot.activate.rpc_id(1,0)
		next_use = robot.sequence + 24
