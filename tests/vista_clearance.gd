extends SceneTree

# Sample actual instance transforms at 60 Hz. The close pass used to be
# safe for the midpoint but sweep through one visitor's camera.
const Body = preload("res://body.gd")
var scene = preload("res://labs/vista/vista.tscn").instantiate()

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if RenderingServer.get_rendering_device() == null:
		push_error("Run with Vulkan. The headless dummy renderer returns identity transforms.")
		quit(1)
		return
	root.add_child(scene)
	scene.set_process(false)
	for route in 4:
		var previous := PackedVector3Array()
		var nearest := Vector2(INF,INF)
		var largest_step := 0.
		var largest_angle := 0.
		scene.clock = 224./60.+route*3.1
		for step in 631:
			var t := step/60.
			var a := Vector2(-1.8,-3.-minf(.5,t)*3.7)
			var b := a+Vector2(1.5,-3.6)
			if route == 1:
				a = Vector2(-4.,-9.4)
				b = Vector2(.98,-3.1)
			if route >= 2:
				a = Vector2(-1.4+3.*sin(t),-6.+2.*sin(t*.93))
				b = Vector2(-1.2-2.8*sin(t),-6.-2.*sin(t*.93))
			scene.players[route%2] = scene.bounded(a)
			scene.players[1-route%2] = scene.bounded(b)
			scene.role = int(t)%2
			scene.clock += 1./60.
			scene.event = t if t < 10. else -1.
			scene.pose()
			var eyes := PackedVector3Array()
			for r in 2:
				eyes.append(scene.world(scene.players[r])+Vector3.UP*Body.EYES[r])
			var fish: MultiMesh = scene.shoal.multimesh
			for i in fish.instance_count:
				var tr := fish.get_instance_transform(i)
				var size := tr.basis.x.length()
				for r in 2:
					var dist := tr.origin.distance_to(eyes[r])
					if dist < 3.25+2.*size-.001:
						push_error("Clearance failed at frame %d, fish %d, role %d, pose %s" % [step,i,r,tr])
						quit(1)
						return
					nearest[r] = minf(nearest[r],dist)
					# A sphere of radius one bounds the flapping mesh in model space.
					largest_angle = maxf(largest_angle,2.*rad_to_deg(asin(size/dist)))
				if step == 0:
					previous.append(tr.origin)
				largest_step = maxf(largest_step,tr.origin.distance_to(previous[i]))
				previous[i] = tr.origin
		print("route ",route," minimum centre distances ",nearest," m, largest step ",
			largest_step," m, maximum angular diameter ",largest_angle," degrees")
		assert(largest_step < .9 and largest_angle < 22.)
	print("PASS shoal clearance")
	quit()
