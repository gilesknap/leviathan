extends SceneTree

const Session = preload("res://session.gd")
const Campaign = Session.Campaign
const Travel = Session.Travel
const STEP := 1./60.

func _initialize() -> void:
	run.call_deferred()

# Reach each departure from real gameplay, including the previous arrival.
func solve(host: Session) -> int:
	var next := [0,0]
	for tick in 18000:
		for role in 2:
			var action: Vector3 = host.passage.probe(role,host.positions)
			host.positions[role] = host._move(host.positions[role],Vector2(action.x,action.y),role)
			if action.z and tick >= next[role]:
				host.passage.interact(role,host.positions)
				next[role] = tick+24
		host.passage.tick(host.positions)
		if host.passage.victory:
			return tick+1
	return 0

# Start on the wrong side of the shared landing, find each role's own
# floor, then walk back to meet a late companion. No change of chapter.
func reverse(road: Travel) -> void:
	var dock := Travel.xz(road.path[-1])
	var across := Vector2.RIGHT if road.duration else Travel.xz(road.path[-1]-road.path[-2]).normalized().orthogonal()
	for role in 2:
		var side := signf((Travel.xz(road.entries[role])-dock).dot(across))
		var p := dock-across*side*road.width*.85
		for step in 1200:
			if road.ready(p,role):
				break
			p = road.move(p,p.direction_to(road.target(p,role))*.07,role)
		assert(road.ready(p,role),str([road.art.FROM,role,p]))
		for step in 1200:
			if p.distance_to(dock) < .1:
				break
			p = road.move(p,p.direction_to(dock)*.07,role)
		assert(p.distance_to(dock) < .1,str([road.art.FROM,role,p]))
		if not road.duration:
			for step in 30:
				var back := road.fraction(p)*road.distance[-1]-1.
				p = road.move(p,p.direction_to(Travel.xz(road.sample(back)))*.07,role)
			assert(road.fraction(p)*road.distance[-1] < road.distance[-1]-1.)

func sync(host: Session, client: Session, view: Node, delta: float) -> void:
	client._sync(host.positions.duplicate(),host.angles.duplicate(),3,0,0,host.packet())
	view._process(delta)
	assert(view.find_children("*","WorldEnvironment",true,false).size() == 1)
	assert(not "Continue together" in view.hud.text)
	assert(view.camera.global_position.is_finite())

func run() -> void:
	for player in 2:
		await journey(player)
		await create_timer(.3).timeout
	quit()

func journey(player: int) -> void:
	var host := Session.new()
	root.add_child(host)
	host.story = true
	host.hosting = true
	host.present = 3
	host.save_path = "user://travel-%d.cfg" % OS.get_process_id()
	# Carry the first crossing's actual scenery and choice into the next road.
	host.passage.apply(PackedInt32Array([3,4,4,4,4,0,4,4,0,0,0,0,1,1,2,2,-1,1,720]))
	host.positions = host.passage.journey.checkpoint(true)
	var main := preload("res://main.tscn").instantiate()
	root.add_child(main)
	var view: Node = main.view
	var client: Session = main.net
	view.set_process(false)
	client._accepted(player,host.positions.duplicate(),0,host.packet())
	sync(host,client,view,STEP)
	host._advance()
	sync(host,client,view,STEP)
	assert(host.chapter == 1 and host.keepsake == 2 and view.staged == null)
	for i in range(1,Campaign.ROUTE.size()-1):
		var solved := solve(host)
		assert(solved,Campaign.REGIONS[i])
		host._depart()
		if player:
			# A host restart resumes at the completed source with the shared
			# keepsake and both claims, never back at an unsolved checkpoint.
			host.keys = ["a".repeat(32),"b".repeat(32)]
			assert(host._save())
			var saved := host.save_path
			host.free()
			host = Session.new()
			root.add_child(host)
			host.story = true
			host.serve(saved,0,false,"127.0.0.1")
			assert(host.peer and host.chapter == i and host.passage.victory)
			assert(host.keepsake == 2 and host.keys == ["a".repeat(32),"b".repeat(32)])
			host.close_session()
			host.present = 3
		var road := host.travel
		assert(road and road.art.TO == Campaign.REGIONS[i+1])
		host.angles.fill(Vector2(.24,-.2))
		host.inputs.fill(Vector2.UP)
		view.look = Vector2(PI-.24 if player else .24,-.2)
		sync(host,client,view,0.)
		var preview: Node3D = view.road.destination
		var placement := preview.global_transform
		assert(not view.atlas.has_node(road.art.TO))
		assert(not view.atlas.has_node(road.art.FROM))
		if road.art.TO == "lowstreet":
			assert(not view.atlas.has_node("highstreet"))
		if road.art.FROM == "lowstreet":
			assert(view.echoes.art.water.get_shader_parameter("berth_open"))
		if road.art.FROM == "helm" and not player:
			# Both can leave the central mouth during the final countdown.
			host.positions = PackedVector2Array([Vector2(-12.4,-1),Vector2(12,-1)])
		if road.duration:
			var waiting := road.restart()
			waiting[0] = Travel.xz(road.path[0])
			assert(not road.advance(waiting) and road.ticks == 0)
		var resumed := Session.new()
		var checked := false
		var tread := false
		for tick in 10000:
			for role in 2:
				var p := host.positions[role]
				var goal := road.target(p,role)
				var motion := p.direction_to(goal) if p.distance_to(goal)>.08 else Vector2.ZERO
				if role and tick < 100:
					motion = Vector2.ZERO
				host.positions[role] = host._move(p,motion,role)
				assert(p.distance_to(host.positions[role]) < .074)
				# Compare on the same ride tick so only the player's step counts.
				var rise := absf(road.height(p)-road.height(host.positions[role]))
				assert(rise < .12,str([road.art.FROM,role,p,rise]))
			if road.art.TO == "lowstreet" and road.ticks == road.duration:
				tread = tread or road.local(host.positions[1]).distance_to(road.destination.stair(0)) < .36
			if tick % 30 == 0:
				sync(host,client,view,.5)
			if not checked and road.fraction(host.positions[0]) > .42:
				resumed._accepted(player,host.positions+host.angles,0,host.packet())
				assert(resumed.travel.ticks == road.ticks)
				assert(resumed.travel.centre(resumed.predicted).is_equal_approx(road.centre(host.positions[player])))
				if road.riding():
					# The deck carries both riders through a bend without footsteps.
					sync(host,client,view,0.)
					view.walked = 0.
					view.partner_walked = 0.
					host._advance()
					sync(host,client,view,STEP)
					assert(view.walked < .001 and view.partner_walked < .001)
				checked = true
			if road.ready(host.positions[0],0) and road.ready(host.positions[1],1):
				print("Route ",i," simulated seconds ",(solved+tick)*STEP)
				assert((solved+tick)*STEP < 240.)
				break
			host._advance()
			assert(host.chapter == i)
		resumed.free()
		reverse(road)
		assert(checked and road.ready(host.positions[0],0) and road.ready(host.positions[1],1),str([i,host.positions]))
		sync(host,client,view,0.)
		match road.art.FROM:
			"highstreet":
				var water: Node3D = view.echoes.art.flood
				assert(is_equal_approx(water.position.x-130.*water.scale.x,-54.))
			"tide": assert(tread)
			"berth": assert(preview.art.grille.position.y > 5.)
		var facing: Transform3D = view.camera.global_transform
		var partner: Vector3 = view.partner.global_position
		host._advance()
		assert(host.chapter == i+1 and host.keepsake == 2 and host.in_transit == 3)
		client.sequence = 1
		client.pending = [Vector2.UP]
		sync(host,client,view,STEP)
		assert(client.predicted.is_equal_approx(host._move(host.positions[player],host.inputs[player],player)))
		assert(view.echoes == preview and view.echoes.global_transform.is_equal_approx(placement))
		assert(view.camera.global_basis.is_equal_approx(facing.basis))
		assert(view.camera.global_position.distance_to(facing.origin) < .08)
		assert(view.partner.global_position.distance_to(partner) < .01)
		assert(view.road.arrived and view.road.source.is_inside_tree())
		if road.art.FROM == "lowstreet":
			assert(not view.atlas.has_node("highstreet"))
		client.sequence = 0
		print("Travel ",road.art.FROM," -> ",road.art.TO)
		await process_frame
	assert(solve(host))
	host.enter(Campaign.ROUTE.find("loom"))
	host.passage.apply(PackedInt32Array([3,6,0,0,0,1,4,4]))
	host._depart()
	assert(not host.walking_exit())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(host.save_path))
	host.free()
	main.queue_free()
