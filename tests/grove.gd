extends SceneTree

const Grove = preload("res://grove.gd")
const View = preload("res://grove_view.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	mistakes()
	var g := Grove.new()
	var saves: Array[PackedInt32Array] = [g.snapshot()]
	if not walk(g,saves):
		quit(1)
		return
	construction(saves)
	print("Full route completed. Replaying ",saves.size()," saves")
	for save in saves:
		var restored := Grove.new()
		restored.apply(save)
		assert(restored.snapshot() == save and save.size()*4 < 300)
		if not walk(restored,[]):
			quit(1)
			return
	print("GROVE PASS")
	quit()

func walk(g: Grove, saves: Array) -> bool:
	var p := g.checkpoint()
	var ready := [0,0]
	for frame in 9000:
		var before := g.snapshot()
		for role in 2:
			var input := g.probe(role,p)
			p[role] = g.move(p[role],Vector2(input.x,input.y)*4.4/60,role)
			if input.z > 0 and frame >= ready[role]:
				assert(g.interact(role,p))
				ready[role] = frame+24
		g.tick(p)
		if g.snapshot() != before and g.charge == 0:
			saves.append(g.snapshot())
		if g.victory:
			if saves.size() > 20:
				print(frame," frames")
			return true
	printerr("STUCK ",p," ",g.snapshot()," ",g.goal(0)," ",g.goal(1))
	return false

func construction(saves: Array) -> void:
	for role in 2:
		var view := View.new()
		root.add_child(view)
		var g := Grove.new()
		view.build(g,role)
		var camera := Camera3D.new()
		root.add_child(camera)
		var eye: float = preload("res://body.gd").EYES[role]
		for p in [Grove.CENTERS[0],g.checkpoint()[role]]:
			camera.position = view.at(p,eye)
			view.update(0.,g.checkpoint())
			var outside: bool = p != Grove.CENTERS[0]
			assert(view.sleeper.is_visible_in_tree() == outside)
			assert(view.eggs[0].is_visible_in_tree() == outside and view.eggs[1].is_visible_in_tree() == outside)
			assert(view.heart.is_visible_in_tree() and view.heart.light_energy > 0.)
		camera.free()
		detour(view,g,role)
		assert(not view.labels[0].visible and view.labels[2].visible and view.labels[3].visible)
		assert(view.sleeper.visible and not view.guide.visible)
		view.update(10.,g.checkpoint())
		assert(view.labels[0].visible)
		# Each gift lights its own membrane. Either partner can go first.
		g.fed = 1 << role
		view.update(.016,g.checkpoint())
		assert(view.eggs[role].material_override.get_shader_parameter("warmth") == 1.)
		assert(view.eggs[1-role].material_override.get_shader_parameter("warmth") == 0.)
		g.fed = 3
		g.stage = 1
		view.update(.016,g.checkpoint())
		assert(view.guide.visible and not view.sleeper.visible)
		assert(view.origin.is_equal_approx(view.center(0,1.)))
		assert(view.guide.position.distance_to(view.origin) < .2)
		view.update(1.,g.checkpoint())
		assert(view.eggs[0].position.x < 0. and view.eggs[1].position.x > 0.)
		for save in saves:
			g.apply(save)
			var p := g.checkpoint()
			view.update(.016,p)
			if g.stage == 3 and not g.victory:
				assert(view.labels[18].text == "Down" and view.labels[19].text == "Down")
			for j in 3:
				view.request_hint()
				assert(view.caption() != "")
			for i in Grove.CENTERS.size():
				p[role] = Grove.CENTERS[i]
				assert(view.prompt(p,"E") != "")
		g = Grove.new()
		view.data = g
		g.stage = 1
		for flight in 3:
			g.flights = flight
			view.update(.016,g.checkpoint())
			assert(not view.caption().begins_with("HINT"))
			view.request_hint()
			assert("Follow the beam" in view.caption())
			view.request_hint()
			assert(("matching rings" in view.caption()) == (flight > 0))
			view.request_hint()
			assert("Human at" in view.caption())
			assert(("ring at the lens" in view.caption()) == (flight > 0))
		view.free()

func mistakes() -> void:
	var g := Grove.new()
	var p := PackedVector2Array([Grove.CENTERS[1],Grove.CENTERS[2]])
	assert(g.interact(0,p) and g.interact(1,p))
	p.fill(Grove.CENTERS[0])
	assert(g.interact(0,p) and g.interact(1,p))
	assert(g.stage == 0 and g.fed == 2 and g.misses == 1)
	assert(not g.interact(1,p))
	for j in 180:
		p[0] = g.move(p[0],Vector2(0,-.07),0)
	assert(p[0].y >= -7.)
	p[0] = Grove.CENTERS[3]
	assert(g.interact(0,p))
	p[0] = Grove.CENTERS[0]
	assert(g.interact(0,p) and g.stage == 1)
	p[0] = Grove.CENTERS[7]
	p[1] = Grove.CENTERS[10]
	assert(g.interact(0,p) and g.interact(0,p) and g.interact(1,p))
	for i in 45:
		g.tick(p)
	assert(g.charge == 45)
	p[1] = Grove.CENTERS[5]
	g.tick(p)
	assert(g.charge == 0 and g.flights == 0)
	p[1] = Grove.CENTERS[10]
	for j in Grove.HOLD:
		g.tick(p)
	assert(not g.interact(1,p) and g.interact(0,p))
	assert(g.flights == 1)
	for j in 3:
		p[0] = Grove.CENTERS[21+j]
		assert(g.interact(0,p))
	assert(g.records == 7)
	# Exhaust every reachable valve configuration, including out-of-order turns.
	for n in 27:
		g.stage = 2
		g.sap[0] = n%3
		g.sap[1] = floori(n/3.)%3
		g.sap[2] = floori(n/9.)
		g.sap[3] = posmod(g.sap[0]+g.sap[2]-g.sap[1],3)
		if g.sap.count(2) == 4:
			continue
		var plan := g.turns()
		for i in 4:
			p.fill(Grove.CENTERS[14+i])
			for j in plan[i]:
				assert(not g.interact(1-i%2,p))
				assert(g.interact(i%2,p))
		assert(g.stage == 3)
	p[0] = Grove.CENTERS[20]
	g.tick(p)
	assert(not g.victory)

func detour(view: View, g: Grove, role: int) -> void:
	const Body = preload("res://body.gd")
	var p := g.checkpoint()
	var before := g.snapshot()
	var cove := view.cove
	var eye := view.at(cove.SHORE,Body.EYES[role])
	assert((eye.y > cove.glass.position.y) == (role == 0))
	for who in [role,1-role]:
		for i in [0,1,21,Grove.COVE]:
			walk_to(g,p,who,Grove.CENTERS[i])
		assert(not g.interact(who,p))
		cove.update(3.,p)
		assert(cove.opening == float(who != role))
	assert(cove.family[0].visible)
	p[role] = Grove.CENTERS[21]
	cove.update(3.,p)
	assert(cove.opening == 0. and not cove.family[0].visible)
	# Restoring the same positions reconstructs the same shared scene.
	p[role] = Grove.CENTERS[Grove.COVE]
	cove.update(0.,p)
	assert(cove.opening == 1.)
	for who in 2:
		for i in [21,1,0]:
			walk_to(g,p,who,Grove.CENTERS[i])
	cove.update(0.,p)
	assert(g.snapshot() == before and before.size() == 22)
	assert(g.checkpoint() == Grove.new().checkpoint())

func walk_to(g: Grove, p: PackedVector2Array, role: int, target: Vector2) -> void:
	for i in 300:
		var step := (target-p[role]).limit_length(4.4/60.)
		p[role] = g.move(p[role],step,role)
		g.tick(p)
		if p[role].is_equal_approx(target):
			return
	assert(false,"Path interrupted")
