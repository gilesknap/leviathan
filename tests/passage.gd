extends SceneTree

const Passage = preload("res://passage.gd")
const Echoes = preload("res://echoes.gd")
var failed := false
var game: Passage
var players: PackedVector2Array

func check(condition: bool, reason: String) -> void:
	if not condition:
		failed = true
		push_error(reason)

# Use the movement constraints at two different walking speeds. Each waypoint
# has a deadline so a blocked entrance or a stranded player fails this test.
func walk(a: Vector2, b: Vector2) -> void:
	for frame in 900:
		for i in 2:
			var motion := (a if i==0 else b) - players[i]
			players[i] = game.move(players[i],motion.limit_length(.073 if i == 0 else .042),i)
		game.tick(players)
		if players[0].distance_to(a)<.01 and players[1].distance_to(b)<.01:
			return
	check(false,"Blocked at %s en route to %s / %s" % [players,a,b])

func resume_from(data: PackedInt32Array) -> void:
	game = Passage.new()
	game.apply(data)
	players = game.checkpoint()
	check(game.snapshot().slice(0,data.size())==data,"Checkpoint changed")
	if game.stage == 0:
		for i in 2:
			for j in range(game.counts[i],4):
				var targets := players.duplicate()
				targets[i] = game.key_position(i,game.KEYS[i][j])+Vector2(1-2*i,0)
				walk(targets[0],targets[1])
				check(game.interact(i,players),"Key unreachable")
		walk(Vector2(-1.5,-10),Vector2(1.5,-10))
	if game.stage == 1:
		walk(game.LIFTS[0],game.LIFTS[1])
		check(game.lifted,"Lift did not latch")
		walk(Vector2(-1.5,-26),Vector2(1.5,-26))
		for j in range(game.opened,4):
			var targets := players.duplicate()
			targets[j%2] = game.PLATES[j]
			walk(targets[0],targets[1])
			check(game.opened==j+1,"Crossing failed")
		walk(Vector2(-1.5,-44),Vector2(1.5,-44))
	if game.stage == 2:
		walk(Vector2(-1.5,-58),Vector2(1.5,-58))
		for j in range(game.defeated,4):
			var nest: Vector2 = game.NESTS[j]
			walk(nest-Vector2.RIGHT,nest+Vector2.RIGHT)
			var marker := game.attacker()
			check(game.interact(marker,players) and game.marked,"Mark failed")
			check(not game.interact(marker,players),"Solo dislodge")
			check(game.interact(1-marker,players) and game.defeated==j+1,"Lost a dislodge")
		walk(Vector2(-1.5,-76),Vector2(1.5,-76))
	walk(Vector2(-1.5,-85),Vector2(1.5,-82))
	check(not game.victory,"One walker crossed alone")
	walk(players[0],Vector2(1.5,-85))
	check(game.journey.active and not game.victory,"No way out from %s" % data)

func signals(role: int) -> void:
	var state := Passage.new()
	var view := Echoes.new()
	var pos := state.checkpoint()
	var other := 1-role
	state.counts[other] = 2
	view.build(state,role)
	view.update(1.,pos)
	var art := view.mechanism
	check(not art.sparks[other].visible and art.markers[1].visible,"Replayed saved input")
	for key in [state.KEYS[other][0],state.KEYS[other][2]]:
		pos[other] = state.key_position(other,key)
		state.interact(other,pos)
		view.update(.1,pos)
		check(art.sparks[other].visible==(state.counts[other]>0),"Stale glint on reset")
		view.update(1.,pos)
		check(not art.markers[1].visible and not art.sparks[other].visible,"Ghost note")
		check(art.markers[0].visible==(state.counts[other]==1),"Lost first note on reset")
	state.apply(PackedInt32Array([1,4,4,0,0,0,4,4,0,0,0,0,0]))
	pos = state.checkpoint()
	pos[0] = Vector2.ZERO
	pos[other] = state.LIFTS[other]
	view.update(1.,pos)
	check(absf(art.wedges[other].position.x)<1. and is_equal_approx(art.canopy.position.y,state.CLEARANCE),"False lift")
	pos[role] = state.LIFTS[role]
	state.tick(pos)
	view.update(1.,pos)
	check(art.canopy.position.y>state.Body.HEIGHT[0],"Blocked view after lift")
	for i in 4:
		pos[i%2] = state.PLATES[i]
		state.tick(pos)
		view.update(1.,pos)
		check(art.bars[i].position.y<0 and not view.runes[i].visible,"Stale gate")
		view.request_hint()
		check(not view.caption().is_empty(),"Missing guidance")
	view.free()

func exercise() -> void:
	game = Passage.new()
	players = game.checkpoint()
	var view := Echoes.new()
	view.build(game,0)
	view.update(.1,players)
	for i in 3:
		view.request_hint()
	check(view.caption().contains("Tide"),"No live clue")
	for attempt in 8:
		for key in [2,0,2]:
			players[0] = game.key_position(0,key)
			game.interact(0,players)
			view.update(.1,players)
		check(game.counts[0]==1 and not view.caption().contains("HINT"),"Wrong prefix recovery")
	game.apply(PackedInt32Array([2,4,4,4,0,0,4,4,0,0,0,0,1]))
	players.fill(game.NESTS[0])
	for frame in 7200:
		game.tick(players)
	check(game.countdown==0 and game.epoch==0,"Idle pair attacked before first mark")
	for i in 2:
		players.fill(game.NESTS[i])
		check(game.interact(i,players),"No mark")
		game.countdown = 1
		view.update(.1,players)
		check(view.burst.visible,"Missing exposed pulse")
		players[i] = Vector2(0,-65)
		for frame in 3600:
			game.tick(players)
		view.update(.1,players)
		check(game.marked and game.health[1-i]==4 and not view.burst.visible,"Shelter failed")
		check(game.countdown==game.PULSE and game.save_state()[4]==i,"Lost safe retry")
		players[i] = game.NESTS[i]
		game.health[i] = 0
		check(game.interact(1-i,players) and game.health[i]>0 and game.marked,"Revive lost mark")
		check(game.interact(1-i,players),"Could not finish after rescue")
		view.update(1.,players)
		check(view.mechanism.flowers[i].visible,"Wound failed to bloom")
	view.free()

func journey_from(state: PackedInt32Array, collect: bool) -> Array:
	game = Passage.new()
	game.apply(state)
	players = game.checkpoint()
	var saved := []
	var last := game.progress()
	for frame in 3000:
		var changed := false
		for role in 2:
			var request := game.probe(role,players)
			players[role] = game.move(players[role],Vector2(request.x,request.y)*(.073 if role else .036),role)
			if request.z:
				changed = game.interact(role,players) or changed
		game.tick(players)
		if collect and (changed or last != game.progress()):
			saved.append(game.save_state())
			last = game.progress()
		if game.victory:
			return saved
	check(false,"Journey stuck at %s" % [players])
	return saved

func journey() -> void:
	game = Passage.new()
	game.apply(PackedInt32Array([3,4,4,4,4,0,4,4,0,0,0,0,1]))
	players = game.checkpoint()
	walk(Vector2(-1.5,-85),Vector2(1.5,-85))
	var j := game.journey
	var start := game.snapshot()
	walk(j.CUTS[0],j.CUTS[1])
	check(game.interact(0,players) and not game.interact(0,players),"One player signed twice")
	check(game.interact(1,players) and not j.choice(),"Disagreement discarded")
	var split := game.save_state()
	players[0] = j.CUTS[1]
	check(game.interact(0,players) and j.choice() == j.STAR,"Unable to change proposal")
	players[0] = j.CUTS[0]
	check(not game.interact(0,players) and j.choice() == j.STAR,"Changed a confirmed choice")
	var star := game.save_state()
	players[0] = Vector2(j.path(j.PERCH),-j.PERCH)
	players[1] = players[0]
	check(game.interact(0,players) and not game.interact(1,players),"One line released both sides")
	var swapped := game.save_state()
	players[0].x *= -1
	check(not game.interact(0,players) and not j.joined(),"One player took both lines")
	check(game.move(players[0],Vector2(0,-3),0).y >= -j.PERCH-1.5,"Skipped locked span")
	players[1] = players[0]
	check(game.interact(1,players) and j.joined(),"Failed to release both lines")
	players[0] = Vector2(1,-j.DOCK)
	game.tick(players)
	check(not j.flight,"Left a companion behind")
	players[1] = Vector2(-1,-j.DOCK)
	game.tick(players)
	for frame in j.DURATION:
		for role in 2:
			players[role] = game.move(players[role],Vector2.DOWN*.073,role)
		game.tick(players)
		check(absf(players[0].y+j.boat(j.flight)) <= 3.61,"Lost footing at the back of the deck")
	check(j.flight == j.DURATION and not game.victory,"Arrival needs both walkers")
	for data in [start,split,star,swapped]:
		var saves := journey_from(data,true)
		var chosen := game.journey.choice()
		check(chosen in [j.MOON,j.STAR],"Missing choice on arrival")
		if data == star or data == swapped:
			check(chosen == j.STAR,"Changed prior choice")
		var middle := false
		for save: PackedInt32Array in saves:
			game.apply(save)
			check(game.journey.valid(game.stage,game.victory),"Invalid journey checkpoint")
			if game.victory:
				check(game.checkpoint()[0].y <= -j.END+2.,"Restarted behind the exit")
			middle = middle or save[-1] == j.DURATION/2
			journey_from(save,false)
		check(middle,"Missing mid-journey checkpoint")

func _initialize() -> void:
	run.call_deferred()

func campaign() -> void:
	const Session = preload("res://session.gd")
	var path := "user://passage-%s.cfg" % OS.get_process_id()
	var host := Session.new()
	var client := Session.new()
	root.add_child(host)
	host.story = true
	host.save_path = path
	var disk := ConfigFile.new()
	disk.set_value("station","story",true)
	disk.set_value("station","passage",PackedInt32Array([3,4,4,4,4,0,4,4,0,0,0,1,1]))
	check(disk.save(path) == OK,"Legacy save failed")
	host.serve(path,0,false,"127.0.0.1")
	check(host.peer != null and host.passage.victory and not host.keepsake,"Reopened a completed exit")
	for gift in [1,2]:
		host.enter(0)
		var j = host.passage.journey
		host.passage.stage = 3
		j.active = true
		j.picks.fill(gift)
		j.lines = PackedInt32Array([1,-1])
		j.flight = j.DURATION/2
		host.keys[0] = "a".repeat(32)
		for chapter in Session.Campaign.ROUTE.size():
			if chapter:
				host.enter(chapter)
			check(host._save(),"Save failed")
			host.close_session()
			host.free()
			host = Session.new()
			root.add_child(host)
			host.story = true
			host.serve(path,0,true,"127.0.0.1")
			check(host.peer != null and host.keys == ["",""],"Reset failed")
			client.role = chapter%2
			client.unpack(host.packet())
			if not chapter:
				check(client.passage.journey.snapshot() == j.snapshot(),"Midpoint lost on restart")
				check(host.positions == j.checkpoint(),"Wrong resume location")
			else:
				check(client.keepsake == gift,"Cross-chapter state lost")
		check(client.passage.keepsake == gift and host.passage.keepsake == gift,"Missing shared history")
	host.close_session()
	host.free()
	client.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func travel_view(role: int) -> void:
	var hall := preload("res://atrium.gd").new()
	root.add_child(hall)
	var view := Echoes.new()
	hall.add_child(view)
	game = Passage.new()
	game.apply(PackedInt32Array([3,4,4,4,4,0,4,4,0,0,0,0,1]))
	var j := game.journey
	j.active = true
	view.build(game,role)
	players = game.checkpoint()
	players.fill(j.CUTS[role]+Vector2.DOWN)
	view.update(0.,players)
	check(view.prompt(players,"Custom").contains("Custom"),"Missing remapped control")
	for i in 3:
		view.request_hint()
		check(not view.caption().is_empty(),"Missing journey hint")
	for i in 2:
		check(game.interact(i,players),"Shared choice failed")
		view.update(.1,players)
		check(not view.caption().begins_with("HINT"),"Stale choice hint")
	check(view.crossing.signet.design == role+1,"Wrong visual response")
	for i in 2:
		players[i] = Vector2((1-2*i)*j.path(j.PERCH),-j.PERCH)
		view.update(.1,players)
		if i == role:
			check(view.prompt(players,"Custom").contains("Custom"),"Missing prompt")
		check(game.interact(i,players),"Line did not release")
		view.update(.1,players)
		view.request_hint()
		check(not view.caption().is_empty(),"No guidance on crossing")
	for ticks in [1,j.DURATION/2,j.DURATION]:
		j.flight = ticks
		players = j.checkpoint()
		view.update(0.,players)
		check(is_equal_approx(view.crossing.craft.position.z,players[role].y),"Lost the moving deck")
		check(is_equal_approx(view.crossing.craft.position.y,game.height(players[role])),"Height mismatch")
		view.request_hint()
		check(not view.caption().is_empty(),"No guidance in transit")
	players[role].y = -j.END
	view.update(.1,players)
	check(view.caption() == Echoes.ARCHIVE,"Missing arrival cue")
	view.request_hint()
	check(view.caption().begins_with("HINT"),"Arrival cue covered a requested hint")
	hall.free()

func run() -> void:
	campaign()
	journey()
	for role in 2:
		signals(role)
		travel_view(role)
	exercise()
	var runs := 0
	for size in [12,13]:
		for a in 5:
			for b in 5:
				if a+b < 8:
					resume_from(PackedInt32Array([0,a,b,0,0,0,4,4,0,0,0,0,0]).slice(0,size))
					runs += 1
		for n in range(-1,4):
			resume_from(PackedInt32Array([1,4,4,maxi(0,n),0,0,4,4,0,0,0,0,int(n>=0)]).slice(0,size))
			runs += 1
		for n in 5:
			resume_from(PackedInt32Array([3 if n==4 else 2,4,4,4,n,0,4,4,0,0,0,0,1]).slice(0,size))
			runs += 1
	if not failed:
		print("Passage completed from ",runs," current and legacy checkpoints")
	quit(1 if failed else 0)
