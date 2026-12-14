extends SceneTree

const Session = preload("res://session.gd")
const Grove = preload("res://grove.gd")
const Loom = preload("res://loom.gd")
const Tide = preload("res://tide.gd")
const EngineRoom = preload("res://resonance.gd")

func _initialize() -> void:
	var host := Session.new()
	host.story = true
	for role in 2:
		light(host,role)
		bridge(host,role)
		seam(host,role)
		current(host,role)
	host.free()
	quit()

# Live actions are reconstructed from the ordinary join packet, including
# positions. Neither role has to press Use again to restore a held object.
func reconnect(host: Session) -> void:
	for role in 2:
		var client := Session.new()
		client._accepted(role,host.positions+host.angles,0,host.packet())
		assert(client.positions == host.positions)
		assert(client.passage.snapshot() == host.passage.snapshot())
		assert(client.passage.probe(role,client.positions) == host.passage.probe(role,host.positions))
		client.free()

func light(host: Session, side: int) -> void:
	host.enter(Session.Campaign.ROUTE.find("grove"))
	var game: Grove = host.passage
	game.stage = 1
	game.flights = 1
	host.positions = PackedVector2Array([Grove.dial(6,1),Grove.dial(11,0)])
	for tick in Grove.HOLD:
		game.tick(host.positions)
	assert(game.charge == Grove.HOLD)
	reconnect(host)
	host.positions[side] = Grove.CENTERS[game.goal(side)]
	assert(not game.interact(0,host.positions))
	game.tick(host.positions)
	assert(game.charge == 0 and game.flights == 1)

func bridge(host: Session, side: int) -> void:
	host.enter(Session.Campaign.ROUTE.find("loom"))
	var game: Loom = host.passage
	game.flight = 1
	game.pressed = Loom.SCORE[1]
	host.positions = game.checkpoint()
	host.positions[side] = game.catch_point(1,side,1)
	game.tick(host.positions)
	assert(game.drawing(side,1) and not game.open_span(1,1-side,2))
	reconnect(host)
	host.positions[side] = game.socket(side,1)
	game.tick(host.positions)
	assert(game.open_span(1,1-side,2) and not game.open_span(1,side,2))

func seam(host: Session, side: int) -> void:
	host.enter(Session.Campaign.ROUTE.find("tide"))
	var game: Tide = host.passage
	game.stage = 2
	game.running = true
	game.equipment = 3
	host.positions.fill(Tide.PORTS[2][side])
	assert(game.interact(side,host.positions))
	host.positions[1-side] = Tide.lip(side,1-side)
	assert(not game.interact(1-side,host.positions))
	reconnect(host)
	var saved := game.save_state()
	game.apply(saved)
	assert(not game.running and game.primed == 1<<side)
	# A fresh pressure cycle keeps the first stitch.
	game.tick(host.positions)
	host.positions[side] = Tide.lip(side,side)
	assert(game.interact(1-side,host.positions) and game.sealed == 1<<side)

func current(host: Session, side: int) -> void:
	host.enter(Session.Campaign.ROUTE.find("resonance"))
	var game: EngineRoom = host.passage
	game.stage = 1
	var id := side*3
	host.positions[side] = EngineRoom.valve(id)
	host.positions[1-side] = EngineRoom.valve((1-side)*3)
	assert(not game.interact(side,host.positions))
	var dest := game.landing(id)
	assert(dest >= 0 and not game.board & (1<<dest))
	host.positions[1-side] = EngineRoom.socket(dest)
	reconnect(host)
	assert(game.interact(side,host.positions) and game.board & (1<<dest))
