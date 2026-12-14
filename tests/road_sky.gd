extends SceneTree

# --path game --script ../tests/road_sky.gd [-- /absolute/path/to/frames]
const Atlas = preload("res://atlas.gd")
const Body = preload("res://body.gd")
const Campaign = preload("res://campaign.gd")
const ROADS := [preload("res://roads/sky/aerie.gd"),preload("res://roads/sky/wing.gd"),
	preload("res://roads/sky/silk.gd")]
const UP := Vector3.UP

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if OS.is_debug_build() and await verify():
		print("SKY ROADS PASS")
		quit()
	else:
		quit(1)

func verify() -> bool:
	var args := OS.get_cmdline_user_args()
	for edge: Script in ROADS:
		var road := edge.new() as Node3D
		root.add_child(road)
		road.build()
		var index := Campaign.ROUTE.find(edge.FROM)
		assert(Campaign.ROUTE[index+1] == edge.TO)
		var source := Campaign.create(index)
		var destination := Campaign.create(index+1)
		var start := victory(edge.FROM,source)
		var landing := Atlas.placement(edge.FROM).affine_inverse()*Atlas.placement(edge.TO)
		var path: PackedVector3Array = edge.route()
		assert(path == edge.route() and path.size() >= 2 and not edge.guidance().is_empty())
		for role in 2:
			var end: Vector2 = destination.checkpoint()[role]
			assert(branch(source,start[role],path[0],role,0.))
			assert(branch(destination,end,landing.affine_inverse()*path[-1],role,1.,landing.basis))
		assert(check_track(edge,road,path))
		if not args.is_empty():
			assert(await render(road,edge,source,destination,landing,start,args[0]))
		road.free()
	return true

func victory(key: String, source: RefCounted) -> PackedVector2Array:
	source.stage = 3
	if key == "aerie":
		source.released = 3
		source.ascent = source.FLIGHT-1
		source.tick(source.checkpoint())
	elif key == "wing":
		source.camp = 3
		var points := PackedVector2Array([source.perch(0),source.perch(1)])
		for role in 2:
			assert(source.interact(role,points))
		assert(source.victory)
		return points
	else:
		source.tick(PackedVector2Array([source.exit_point(0),source.exit_point(1)]))
	assert(source.victory)
	return source.checkpoint()

# Where the kite overlaps Wing, each branch runs over the fixed-yaw deck
# until it reaches the planks (the wood extends to z=2).
func branch(state: RefCounted, checkpoint: Vector2, join: Vector3, role: int,
		radius: float, basis := Basis.IDENTITY) -> bool:
	var point := Vector2(join.x,join.z)
	assert(absf(state.height(checkpoint)-join.y) < .001)
	var side := checkpoint.direction_to(point).orthogonal()
	for i in 33:
		for offset: float in [-radius,0.,radius]:
			var p := checkpoint.lerp(point,i/32.)+side*offset
			assert(absf(state.height(p)-join.y) < .001)
			if state.get_script() == preload("res://wing.gd") and p.y > 1.65:
				var deck := basis*Vector3(p.x-point.x,0,p.y-point.y)
				assert(maxf(absf(deck.x),absf(deck.z)) < 2.94 or (p.y <= 2. and absf(p.x)<14.))
			elif state.get_script() == preload("res://silk.gd"):
				assert(state.floor_at(p,role))
			elif state.get_script() == preload("res://aerie.gd"):
				assert(state.move(p,Vector2.ZERO,role).is_equal_approx(p))
			else:
				assert(state.valid(p,role))
	return true

func check_track(edge: Script, road: Node3D, path: PackedVector3Array) -> bool:
	var deck := road.find_child("Tread",true,false) as MeshInstance3D
	var radius: float = edge.width()
	var ride: bool = edge.ride_seconds() > 0.
	assert(radius >= 2.5 and deck != null)
	var faces := deck.mesh.get_faces()
	var length := 0.
	for i in path.size()-1:
		var diff := path[i+1]-path[i]
		assert(diff.length() > .01 and (ride or absf(diff.normalized().y) < .27))
		length += diff.length()
	var distance := 0.
	for direction: int in [1,-1]:
		for k in path.size()-1:
			var i := k if direction == 1 else path.size()-2-k
			var diff := path[i+1]-path[i]
			var across := diff.cross(UP).normalized()
			for step in 5:
				var t := step/4. if direction == 1 else 1.-step/4.
				var centre := path[i]+diff*t
				var fraction := (distance+diff.length()*(t if direction == 1 else t-1.))/length
				road.present(0. if k+step == 0 else .016,clampf(fraction,0.,1.),centre)
				if ride:
					assert(road.glider.position.is_equal_approx(centre) and road.glider.basis == Basis.IDENTITY)
				for side: int in [-1,0,1]:
					if ride:
						for z: int in [-1,0,1]:
							assert(supported(deck,faces,centre+Vector3(side,0,z)*radius))
					elif step in [1,2,3]:
						assert(supported(deck,faces,centre+across*radius*side))
			distance += direction*diff.length()
	print("%s  %.2f m  %s -> %s"%[edge.FROM,length,path[0],path[-1]])
	return true

func supported(deck: MeshInstance3D, faces: PackedVector3Array, point: Vector3) -> bool:
	var start := deck.to_local(point+UP*.08)
	var end := deck.to_local(point-UP*.08)
	for j in range(0,faces.size(),3):
		if Geometry3D.segment_intersects_triangle(start,end,faces[j],faces[j+1],faces[j+2]) != null:
			return true
	push_error("No floor at %s"%point)
	return false

func scenery(key: String, state: RefCounted, frame: Transform3D) -> Node3D:
	var art: Node3D = load("res://%s_art.gd"%key).new()
	root.add_child(art)
	art.transform = frame
	art.build()
	match key:
		"aerie": art.respond(state,state.checkpoint(),0.)
		"wing": art.animate(state,state.checkpoint(),5. if state.victory else 0.)
		"silk": art.update(state,state.checkpoint(),0.)
		"whistle": art.animate(0.,state)
	if frame != Transform3D.IDENTITY:
		for item in art.get_children():
			if item is WorldEnvironment or item is DirectionalLight3D:
				item.free()
	return art

# Headless Godot does not retain MultiMesh transforms. In the render pass
# sample actual instances at both eye levels, including the edge lanes.
func clear_eyes(node: Node3D, points: PackedVector3Array) -> bool:
	var area := AABB(points[0],Vector3.ZERO)
	for point in points:
		area = area.expand(point)
	for batch: MultiMeshInstance3D in node.find_children("*","MultiMeshInstance3D",true,false):
		if not batch.is_visible_in_tree():
			continue
		var mm := batch.multimesh
		var bounds := mm.mesh.get_aabb()
		for i in mm.instance_count:
			var frame := batch.global_transform*mm.get_instance_transform(i)
			var box := frame*bounds
			if not box.intersects(area) or box.size.length() < .22:
				continue
			for eye in points:
				if not box.has_point(eye):
					continue
				var local := frame.affine_inverse()*eye
				if not bounds.has_point(local):
					continue
				if mm.mesh is SphereMesh and local.length() > .5:
					continue
				push_error("Eye at %s inside %s at %s"%[eye,mm.mesh.get_class(),frame.origin])
				return false
	return true

func sightlines(road: Node3D, edge: Script, first: Node3D, second: Node3D) -> bool:
	var path: PackedVector3Array = edge.route()
	var points := PackedVector3Array()
	var deck := PackedVector3Array()
	for h: float in Body.EYES:
		for i in path.size()-1:
			var across := path[i].direction_to(path[i+1]).cross(UP).normalized()
			for step in 5:
				var p := path[i].lerp(path[i+1],step/5.)+UP*h
				for side in range(-2,3):
					var x: float = side*edge.width()*.5
					if edge.ride_seconds():
						for z in range(-2,3):
							var offset := Vector3(x,0,z*edge.width()*.5)
							points.append(p+offset)
							if i+step == 0:
								deck.append(p+offset)
					else:
						points.append(p+across*x)
	road.present(0.,0.,path[0])
	return clear_eyes(road,deck if edge.ride_seconds() else points) and clear_eyes(first,points) and clear_eyes(second,points)

func render(road: Node3D, edge: Script, source: RefCounted, destination: RefCounted,
		landing: Transform3D, start: PackedVector2Array, folder: String) -> bool:
	assert(DirAccess.make_dir_recursive_absolute(folder) == OK)
	var camera := Camera3D.new()
	camera.fov = 76.
	root.add_child(camera)
	var first := scenery(edge.FROM,source,Transform3D.IDENTITY)
	var second := scenery(edge.TO,destination,landing)
	assert(sightlines(road,edge,first,second))
	var atlas := Atlas.new()
	root.add_child(atlas)
	atlas.build(edge.FROM,0)
	atlas.get_node(edge.TO).hide()
	var path: PackedVector3Array = edge.route()
	for role in 2:
		for step in [-1,0,2,4,6,8,5,3]:
			var i := maxi(0,roundi(step*(path.size()-1)/8.))
			var p := path[i]
			road.present(.2,maxf(0.,step/8.),p)
			var dir := path[maxi(i-1,0)].direction_to(path[mini(i+1,path.size()-1)])
			if step in [5,3]:
				dir = -dir
			if step == 8:
				dir = -landing.basis.z
			camera.position = p+UP*Body.EYES[role]+dir.cross(UP).normalized()*(role*2-1)*.67
			if step == -1:
				camera.position = Vector3(start[role].x,p.y+Body.EYES[role],start[role].y)
				dir = camera.position.direction_to(p+UP*.67)
			camera.look_at(camera.position+dir-UP*.13)
			for frame in 2:
				await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			assert(image.save_png(folder.path_join("%s-%d-%d.png"%[edge.FROM,role,step])) == OK)
	for item in [first,second,camera,atlas]:
		item.free()
	return true
