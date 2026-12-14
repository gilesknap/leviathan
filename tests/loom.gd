extends SceneTree

const Loom = preload("res://loom.gd")
const View = preload("res://loom_view.gd")
var failed := false

func _initialize() -> void:
	call_deferred("check_chapter")

func check(ok: bool, detail: String) -> void:
	if not ok and not failed:
		failed = true
		push_error(detail)

func check_chapter() -> void:
	for flights in [2,6]:
		controls(flights)
	for role in 2:
		duet(role)
		run(role)
	for flight in range(2,7):
		run(1,flight)
	quit(int(failed))

func run(reload_mode: int, legacy := -1) -> void:
	var data := Loom.new()
	if legacy >= 0:
		data.apply(PackedInt32Array([legacy>>1,legacy,0,0,3,0,4,4]))
		check(data.flights == 6 and data.records == 3,"Legacy route lost")
	var players := data.checkpoint()
	var view := View.new()
	root.add_child(view)
	view.build(data,reload_mode)
	var cooldown := [0,0]
	var seen := 0
	for frame in 24000:
		var old := data.snapshot()
		for role in 2:
			if role == 1 and frame % 5 == 0:
				continue
			var input := data.probe(role,players)
			players[role] = data.move(players[role],Vector2(input.x,input.y)*4.4/60,role)
			check(data.valid(players[role],role),"Off the deck")
			if input.z > 0 and frame >= cooldown[role]:
				check(data.interact(role,players),"Key rejected")
				cooldown[role] = frame+24
		data.tick(players)
		if frame%60 == 0 or old != data.snapshot():
			view.update(1.0,players)
			check(not view.prompt(players,"Use").is_empty(),"Missing prompt")
			view.request_hint()
			check(not view.caption().is_empty(),"Missing hint")
		if data.victory:
			view.free()
			check(data.stage == 3 and data.flight == data.flights,"Early victory")
			check(legacy >= 0 or seen == 9,"Unexpected stage")
			print("Loom complete in ",frame," ticks, reload mode ",reload_mode)
			return
		seen |= 1<<data.stage
		if reload_mode and old != data.snapshot():
			var saved := data.snapshot()
			data = Loom.new()
			data.apply(saved)
			view.data = data
			check(saved.size() == 8 and saved == data.snapshot(),"Checkpoint changed")
			players = data.checkpoint()
	view.free()
	check(false,"Loom stalled: %s %s" % [data.snapshot(),players])

func controls(flights: int) -> void:
	var data := Loom.new()
	var players := data.checkpoint()
	data.flights = flights
	for f in flights:
		data.flight = f
		data.stage = f>>1
		var patterns := {}
		for state in 64:
			data.pressed = state
			if flights == 2:
				var saved := data.snapshot()
				data = Loom.new()
				data.apply(saved)
				check(data.snapshot()==saved,"Partial chord lost")
			patterns[data.tuning(f)] = true
			check((data.tuning(f)==63) == data.locked(),"False lock")
			if state & 7 == 0 or state & 56 == 0:
				check(not data.locked(),"Solo solution")
			if not data.locked():
				# Recover from every wrong chord by playing only the differing keys.
				for key in 6:
					if (state ^ Loom.SCORE[f]) & (1<<key):
						var role := key/3
						players[role] = data.console(f,role,key%3)
						var before := data.tuning(f)
						check(data.interact(role,players),"Unable to recover")
						check(before ^ data.tuning(f) == data.chord(f,key),"Incorrect key effect")
				check(data.locked(),"Unrecoverable chord")
		check(patterns.size() == 64,"Ambiguous chord")
		data.pressed = 0
		for role in 2:
			players[role] = data.recorder(f,role)
			check(data.interact(role,players) == (role == 0),"Recorder replay")
			for i in 3:
				players[role] = data.console(f,role,i)
				check(data.interact(role,players) and data.interact(role,players),"Repeated key rejected")
				check(data.pressed == 0,"Key did not undo")
			var p := Vector2(data.track(f,role,0),-f*Loom.RUN)
			check(data.move(p,Vector2(0,-9),role).y > p.y-4,"Locked bridge passable")
			check(absf(data.move(p,Vector2(50 if role==0 else -50,0),role).x)>1.0,"Changed sides")
	check(data.records == (1<<flights)-1,"Lost field notes")

func duet(role: int) -> void:
	var data := Loom.new()
	var view := View.new()
	root.add_child(view)
	view.build(data,role)
	var players := data.checkpoint()
	data.pressed = Loom.SCORE[0]
	view.update(1,players)
	for tier in 3:
		view.request_hint()
		check("diamond" not in view.caption(),"First flight has no diamonds")

	data.apply(PackedInt32Array([0,1,0,0,1,0,4,4]))
	players = data.checkpoint()
	players[role] = data.console(1,role,1)
	view.update(1,players)
	var effect := "Human 3 and Robot 2 + 3" if role == 0 else "Human 2 + 3 and Robot 3"
	check(effect in view.prompt(players,"Use"),"Incorrect Middle clue")
	for bit in 6:
		var lamp := view.lamps[(2+role)*6+bit]
		var lit := bool(data.tuning(1) & (1<<bit))
		check(lamp.mesh == (view.ball if lit else view.unlit),"Lamp disagrees with clue")
	view.request_hint()
	check("ring" in view.caption(),"Missing observation")
	view.request_hint()
	check("overlap" in view.caption(),"Missing overlap clue")
	view.request_hint()
	check("Middle" in view.caption(),"Missing precise key")
	check(data.interact(role,players),"Middle rejected")
	view.update(1,players)
	check(view.caption().is_empty(),"Stale key clue")
	view.request_hint()
	check("Middle" not in view.caption(),"Already played key suggested")

	# A pre-duet lock must still open both approaches after restoring.
	var saved := PackedInt32Array([0,1,0b110011,0,3,0,4,4])
	data.apply(saved)
	players = data.checkpoint()
	view.update(1,players)
	check(data.snapshot()==saved and data.locked(),"Lost old lock")
	for side in 2:
		check(data.open_span(1,side,0) and data.open_span(1,side,1),"Blocked approach")
		var bank := 2+side
		check(not view.pedals[bank*2].visible and view.pedals[bank*2+1].visible,"Missing or extra diamond")
		check(not data.open_span(1,side,2) and not view.beacons[bank*3+2].visible,"Early bridge")
		players[side] = Vector2(data.track(1,side,2),-59.5)
		check(data.move(players[side],Vector2.UP*10,side).y > -62,"Walked through held span")
	view.request_hint()
	view.request_hint()
	check("diamond" in view.caption(),"Missing release clue")
	players[role] = data.catch_point(1,role,1)
	data.tick(players)
	check(data.drawing(role,1) and not data.open_span(1,1-role,2),"Diamond released before delivery")
	players[role] = data.socket(role,1)
	data.tick(players)
	view.update(1,players)
	var other := 1-role
	check(not view.pedals[5+role*2].visible and view.pedals[5+other*2].visible,"Wrong diamond")
	check(not data.open_span(1,role,2) and data.open_span(1,other,2),"Wrong release")
	check(not view.beacons[8+role*3].visible and view.beacons[8+other*3].visible,"Wrong arrow")
	check(view.caption().is_empty(),"Stale release clue")
	saved = data.snapshot()
	data = Loom.new()
	data.apply(saved)
	view.data = data
	check(data.snapshot()==saved and data.open_span(1,other,2),"Lost first release")
	# The other walker can overshoot their own diamond. Send them back.
	players[other] = data.move(players[other],Vector2.UP*11,other)
	check(players[other].y < -69,"Released span blocked")
	view.role = other
	check("back" in view.prompt(players,"Use"),"No return directions")
	for frame in 550:
		var input := data.probe(other,players)
		players[other] = data.move(players[other],Vector2(input.x,input.y)*4.4/60,other)
		data.tick(players)
		if data.open_span(1,role,2):
			break
	check(data.catches == 0b1010,"Missed diamond unrecoverable")
	view.free()
