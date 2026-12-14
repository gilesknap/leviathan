extends SceneTree

const Aerie = preload("res://aerie.gd")
const View = preload("res://aerie_view.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	legacy_saves()
	controls()
	for side in 2:
		var game := Aerie.new()
		var players := game.checkpoint()
		var view := View.new()
		root.add_child(view)
		view.build(game,side)
		hints(view,game,side)
		game.apply(Aerie.new().snapshot())
		view.update(.1,players)
		view.request_hint()
		var peer := 1-side
		players[peer] = Aerie.nest(0,peer)
		assert(game.interact(peer,players))
		view.update(.1,players)
		assert(view.caption().begins_with("HINT"))
		assert(not game.interact(peer,players))
		players = game.checkpoint()
		var cooldown := [0,0]
		var saves := 0
		for frame in 16000:
			var before := game.snapshot()
			var progress := game.progress()
			for role in 2:
				if role == side and frame%2 == 0:
					continue
				var input := game.probe(role,players)
				var p := players[role]
				players[role] = game.move(p,Vector2(input.x,input.y)*4.4/60,role)
				assert(absf(game.height(p)-game.height(players[role])) < .07)
				if input.z and frame >= cooldown[role]:
					assert(game.interact(role,players))
					cooldown[role] = frame+24
					# Mirrored pitches can already be ready for a reply.
					# Round-trip each committed note separately.
					break
			game.tick(players)
			var state := game.snapshot()
			if before != state:
				var restored := Aerie.new()
				restored.apply(state)
				assert(restored.snapshot() == state)
				if not game.ascent or progress != game.progress():
					saves += 1
					assert(solve_from(restored))
					if side == 1:
						players = game.checkpoint()
			if frame%60 == 0 or before != state:
				var y := view.art.deck.position.y
				view.update(.1,players)
				assert(not view.prompt(players,"Use").is_empty())
				var target := game.height(Aerie.perch(side))
				assert(is_equal_approx(view.art.deck.position.y,lerpf(y,target,1.-exp(-1.8))))
			if game.victory:
				print("Wind Harps role ",side," frames ",frame," saves ",saves)
				break
		# Six call/load actions, nine notes, two grips, takeoff and arrival.
		if not game.victory or saves != 19:
			push_error("Stalled at %s %s" % [game.snapshot(),players])
			quit(1)
			return
		view.free()
	await create_timer(.15).timeout
	quit()

func solve_from(game: Aerie) -> bool:
	var players := game.checkpoint()
	for frame in 9000:
		if game.victory:
			return true
		for side in 2:
			var action := game.probe(side,players)
			players[side] = game.move(players[side],Vector2(action.x,action.y)*4.4/60,side)
			if action.z and not game.interact(side,players):
				return false
		game.tick(players)
	return false

func legacy_saves() -> void:
	# The old format had two calls, two scales, three scores and two lights.
	for old in 8:
		var stage: int = [0,0,1,1,2,2,2,3][old]
		var mapped: int = [0,1,1,2,3,4,5,5][old]
		for step: int in [2,2,2,2,4,5,6,4][old]:
			var chosen := PackedInt32Array([-1,-1])
			if old < 4:
				chosen[step] = 1
			var beat := step if stage == 2 else 0
			var lights := step if stage == 3 else 0
			var game := Aerie.new()
			game.apply(PackedInt32Array([stage,int(lights==3),old,chosen[0],chosen[1],beat,lights,3,1,2]))
			assert(game.shelf == mapped and game.stage == [0,1,1,2,2,3][mapped])
			assert(game.selected == (PackedInt32Array([-1,-1]) if old == 1 else chosen))
			assert(game.beat == (0 if old == 6 else beat))
			assert(game.victory == (lights == 3) and game.released == lights)
			assert(game.records == 3 and game.pages == 2 and game.last_record == 1)
			var upgraded := game.snapshot()
			assert(upgraded.size() == 10 and upgraded[0] == game.stage)
			game.apply(upgraded)
			assert(game.snapshot() == upgraded and solve_from(game))

func hints(view: View, game: Aerie, role: int) -> void:
	for i in Aerie.SUMMIT+1:
		game.shelf = i
		game.stage = [0,1,1,2,2,3][i]
		var pair := game.checkpoint()
		if i > 0:
			var behind := pair.duplicate()
			behind[role] = Aerie.string_at(i-1,role,0)
			view.update(.1,behind)
			view.request_hint()
			assert(view.caption().contains("bright posts"))
			view.update(.1,pair)
			assert(view.hint == 0 and not view.caption().begins_with("HINT"))
		if i < Aerie.SUMMIT:
			pair[role] = Aerie.string_at(i,role,1)
		view.update(.1,pair)
		var prompt := view.prompt(pair,"Use")
		assert(not prompt.contains("Tell") and not prompt.contains("Ask"))
		if i == 0:
			assert(prompt.contains(["Robot’s note   /   Low","Human’s note   /   High"][role]))
		if i in [1,2]:
			assert(prompt.contains(["Target load","Sealed vent"][role]))
			assert(not prompt.contains(["Sealed vent","Target load"][role]))
		if i in [3,4]:
			assert(prompt.contains("Voices") == (role == i-3))
			assert(prompt.contains("Notes") == (role != i-3))
		for level in 3:
			view.request_hint()
			assert(view.hint == level+1 and view.caption().begins_with("HINT"))
		if i == 1:
			assert(view.caption().contains(["weight 6","weight 1"][role]))
			pair[role] = Aerie.string_at(i,role,game.answer(role))
			assert(game.interact(role,pair))
			view.update(.1,pair)
			assert(view.caption() == "")
			for level in 3:
				view.request_hint()
			assert(view.caption().contains(["weight 1","weight 6"][role]))
			game.selected.fill(-1)
		if i == 3:
			assert(view.caption().contains("Human plays Low"))
			pair[0] = Aerie.string_at(i,0,0)
			pair[1] = Aerie.string_at(i,1,0)
			# Older snapshots can carry a previous selection into the duet.
			for stale in [0,1]:
				game.selected[role] = stale
				view.update(.1,pair)
				for n in 3:
					assert(view.labels[n].text.count("•") == int(n == 0))
			game.selected.fill(-1)
			assert(not game.interact(0,pair))
			pair[1] = Aerie.string_at(i,1,2)
			assert(game.interact(0,pair))
			view.update(.1,pair)
			assert(view.caption() == "")
			game.beat = 0
		if i == Aerie.SUMMIT:
			assert(view.caption().contains("handle"))
			pair[role] = Aerie.perch(role)
			assert(game.interact(role,pair))
			view.update(.1,pair)
			assert(view.caption() == "")
			for level in 3:
				view.request_hint()
			assert(view.caption().contains("cleat"))
			pair[role].x = Aerie.center(role)
			view.update(.1,pair)
			assert(view.caption() == "")
			for level in 3:
				view.request_hint()
			assert(view.caption().contains(View.NAMES[1-role]) and view.caption().contains("handle"))

func controls() -> void:
	var game := Aerie.new()
	var players := game.checkpoint()
	for side in 2:
		var start := Vector2(Aerie.center(side),-2)
		assert(game.move(start,Vector2(0,-.06),side) == start)
		players[side] = Aerie.string_at(0,side,1)
		assert(game.interact(side,players))
	assert(game.shelf == 0 and solve_from(game))
	game = Aerie.new()
	game.stage = 1
	for i in [1,2]:
		game.shelf = i
		players[1] = Aerie.string_at(i,1,Aerie.JAMMED[i-1])
		for repeat in 3:
			assert(not game.interact(1,players))
		var count := 0
		for a in 3:
			for b in 3:
				if b != Aerie.JAMMED[i-1] and Aerie.LOADS[0][a]+Aerie.LOADS[1][b] == Aerie.TOTAL[i-1]:
					count += 1
					assert(game.answer(0) == a and game.answer(1) == b)
		assert(count == 1)
	game.stage = 2
	for i in [3,4]:
		game.shelf = i
		for j in Aerie.PARTS[i-3].length():
			game.beat = j
			var before := game.snapshot()
			for side in 2:
				for n in 3:
					if side != game.turn() or n != game.answer(side):
						players[side] = Aerie.string_at(i,side,n)
						assert(not game.interact(side,players))
						assert(game.snapshot() == before)
	game.stage = 3
	for i in Aerie.NESTS:
		for side in 2:
			players[side] = Aerie.nest(i,side)
			assert(game.interact(side,players))
			assert(not game.interact(side,players))
	assert(game.records == 63 and game.pages == 6)
	players = game.checkpoint()
	for side in 2:
		players[side] = Aerie.perch(side)
		assert(game.interact(side,players))
		assert(not game.interact(side,players))
	players[0].x = -7
	for frame in 360:
		game.tick(players)
	assert(not game.ascent)
	# Walking down the last current must not launch the deck, even with both grips.
	players[1].x = 7
	for side in 2:
		for step in 450:
			players[side] = game.move(players[side],Vector2(0,.065),side)
		assert(game.height(players[side]) <= 40.1)
	game.tick(players)
	assert(not game.ascent)
	# Rejoin the same lift from below without restoring or taking the grips again.
	for frame in 900:
		for side in 2:
			var action := game.probe(side,players)
			assert(not action.z)
			players[side] = game.move(players[side],Vector2(action.x,action.y)*4.4/60,side)
		game.tick(players)
		if game.ascent:
			break
	assert(game.ascent == 1 and not game.victory)
	for frame in Aerie.FLIGHT-1:
		var h := game.height(players[0])
		game.tick(players)
		assert(game.height(players[0])-h < .06)
	assert(game.victory and game.height(players[0]) == 60)
