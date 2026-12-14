extends SceneTree

const Session = preload("res://session.gd")
var host: Session
var clients: Array[Session] = []
var port: int

func _initialize() -> void:
	run.call_deferred()

# Give each peer a separate ENet endpoint and the same relative RPC path.
func endpoint() -> Session:
	var branch := Node.new()
	root.add_child(branch,true)
	set_multiplayer(SceneMultiplayer.new(),branch.get_path())
	var net := Session.new()
	net.name = "Session"
	branch.add_child(net)
	return net

func join(role: int) -> void:
	var client := clients[role]
	client.join_session("127.0.0.1",port,role,str(role).repeat(32))
	await client.joined
	assert(client.role == role and client.chapter == host.chapter)
	assert(client.travel.ticks == host.travel.ticks)
	assert(client.predicted == host.positions[role] and client.angles == host.angles)

func frame() -> void:
	for client in clients:
		if client.role >= 0:
			client.control(Vector2.ZERO,Vector2(.32+client.role,-.25))
	await physics_frame

func run() -> void:
	host = endpoint()
	host.story = true
	host.enter(Session.Campaign.ROUTE.find("tide"))
	host.passage.stage = 3
	host.passage.records = 2
	host.positions = PackedVector2Array([Vector2(-1,-171),Vector2(1,-171)])
	host.serve("user://ride-%s.cfg" % OS.get_process_id(),0,false,"127.0.0.1")
	port = host.peer.host.get_local_port()
	host._advance()
	host.positions.fill(Session.Travel.xz(host.travel.path[0]))
	var old := endpoint()
	old.wire_prefix = "13:" + old.wire_prefix.split(":",true,1)[1]
	old.join_session("127.0.0.1",port,0,"a".repeat(32))
	var reason: String = await old.problem
	assert(reason == Session.VERSION_ERROR and host.keys == ["",""])
	for role in 2:
		clients.append(endpoint())
		await join(role)
	for role in 2:
		var start := host.travel.ticks
		while host.travel.ticks < start+30:
			await frame()
		clients[role].close_session()
		while host.present == 3:
			await frame()
		var paused := host.travel.ticks
		for i in 12:
			await frame()
		assert(host.present == 1 << (1-role) and host.travel.ticks == paused)
		await join(role)
		while host.travel.ticks == paused:
			await frame()
		assert(host.present == 3)
	for client in clients:
		client.close_session()
	host.close_session()
	assert(host.slots == [0,0] and host.present == 0)
	host.ticks = 2
	host._physics_process(1./60.)
	assert(host.ticks == 2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(host.save_path))
	quit()
