extends SceneTree

const Prism = preload("res://prism.gd")

func _initialize() -> void:
	var currents := Prism.new()
	currents.stage = 2
	for wind in 4:
		var pair := PackedVector2Array([currents.vane(0,wind),currents.vane(1,wind)])
		for side in 2:
			assert(currents.blowing(side,pair[side]) == wind)
			assert(currents.nearest(side,pair[side]) == -1)
			assert(not currents.interact(side,pair))
	for side in 2:
		for square in 25:
			currents.cell[side] = square
			for wind in 4:
				var centre := currents.vane(side,wind)
				assert(currents.move(centre,Vector2.ZERO,side).is_equal_approx(centre))
				assert(currents.blowing(side,centre) == wind)
				assert(currents.nearest(side,centre) == -1)
	for bay in 3:
		if not check_routes(bay):
			quit(1)
			return
	var game := Prism.new()
	var positions := game.checkpoint()
	var steps := 0
	var saved := 0
	var travel := 0.0
	assert(is_equal_approx(game.move(Vector2(8,-2.6),Vector2(0,-0.07),0).y,-2.6))
	assert(game.move(Vector2(8,-2.6),Vector2(0,-0.07),1).y < -2.62)
	assert(game.move(Vector2(-0.4,-9),Vector2(0.07,0),1).x <= -0.39)
	while not game.victory and steps < 14000:
		steps += 1
		for role in 2:
			if role == 1 and steps%4 == 0:
				continue
			var action := game.probe(role,positions)
			if action.z > 0:
				assert(game.interact(role,positions))
				var restored := Prism.new()
				restored.apply(game.snapshot())
				assert(restored.snapshot() == game.snapshot())
				game = restored
				saved += 1
			else:
				var p := game.move(positions[role],Vector2(action.x,action.y)*4.4/60.0,role)
				travel += positions[role].distance_to(p)
				positions[role] = p
	print("Steps ",steps," distance ",travel," saves ",saved," last ",game.snapshot()," pos ",positions)
	quit(0 if game.victory else 1)

# Enumerate every legal move from both sides. Reverse the graph to prove that
# even a pair who wanders away from the suggested path can still reach the exit.
func check_routes(bay: int) -> bool:
	var game := Prism.new()
	game.stage = bay
	var pending := [game.snapshot()]
	var parents := {game.snapshot(): []}
	var exits := []
	var players := game.checkpoint()
	while not pending.is_empty():
		var before: PackedInt32Array = pending.pop_back()
		game.apply(before)
		if game.next_cell(0) < 0 and game.next_cell(1) < 0:
			push_error("Neither player has a route in bay %d at %s" % [bay+1, before])
			return false
		for role in 2:
			for id in 25:
				game.apply(before)
				players[role] = Prism.at(bay,role,id)
				if bay == 2 and game.direction(role,id) >= 0:
					players[1-role] = Prism.at(bay,1-role,game.cell[1-role])
					assert(not game.interact(role,players))
					players[1-role] = game.vane(1-role,game.direction(role,id))
					assert(game.move(players[1-role],Vector2.ZERO,1-role).is_equal_approx(players[1-role]))
				if not game.interact(role,players):
					continue
				if game.stage != bay:
					exits.append(before)
					continue
				var after := game.snapshot()
				if not parents.has(after):
					parents[after] = []
					pending.append(after)
				parents[after].append(before)
	var count := parents.size()
	while not exits.is_empty():
		var state: PackedInt32Array = exits.pop_back()
		if parents.has(state):
			exits.append_array(parents[state])
			parents.erase(state)
	if not parents.is_empty():
		push_error("Bay %d has %d configurations without an exit" % [bay+1, parents.size()])
		return false
	print("Bay ",bay+1," recoverable configurations ",count)
	return true
