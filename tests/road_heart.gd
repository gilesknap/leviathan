extends SceneTree

# Optional -- /absolute/ignored/output after --script renders both eye
# heights with the real rooms mounted. Headless runs need no arguments.
const Atlas = preload("res://atlas.gd")
const Campaign = preload("res://campaign.gd")
const Body = preload("res://body.gd")
const ROADS := [preload("res://roads/heart/springs.gd"),
	preload("res://roads/heart/resonance.gd"),preload("res://roads/heart/helm.gd")]
const UP := Vector3.UP
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures < 10:
			push_error(message)

func foot(state: RefCounted, p: Vector2) -> Vector3:
	return Vector3(p.x,state.height(p),p.y)

func win(key: String, state: RefCounted) -> PackedVector2Array:
	state.stage = 3
	if key == "resonance":
		# Its save checkpoint is back in the room. Use the two real rings.
		state.healed = 4
		var rings := PackedVector2Array([state.end(0),state.end(1)])
		for role in 2:
			state.interact(role,rings)
		return rings
	if key == "helm":
		state.reach = state.MARKS.size()
		state.east = 29
		state.tick(PackedVector2Array([
			state.ROOST+Vector2.LEFT,state.ROOST+Vector2.RIGHT]))
		for i in state.ANSWER:
			state.tick(state.checkpoint())
	else:
		state.tick(PackedVector2Array([Vector2(-1,state.EXIT),Vector2(1,state.EXIT)]))
	return state.checkpoint()

func endpoints(edge: Script, path: PackedVector3Array, src: RefCounted, dst: RefCounted,
		start: PackedVector2Array, door: Transform3D) -> void:
	check(src.victory and dst.stage == 0,edge.FROM+" state")
	var entry: PackedVector2Array = dst.checkpoint()
	for role in 2:
		var a := foot(src,start[role])
		var b := foot(dst,entry[role])
		check(a.distance_to(path[0]) <= 4.56,edge.FROM+" departure")
		check((door*b).distance_to(path[-1]) <= 3.01,edge.TO+" arrival")
		for j in 21:
			var t := j/20.
			var p := a.lerp(path[0],t)
			var q := b.lerp(door.affine_inverse()*path[-1],t)
			check(p.distance_to(foot(src,Vector2(p.x,p.z))) < .001,edge.FROM+" grade")
			check(q.distance_to(foot(dst,Vector2(q.x,q.z))) < .001,edge.TO+" grade")
			check(src.move(start[role],Vector2(p.x,p.z)-start[role],role).distance_to(
				Vector2(p.x,p.z)) < .001,edge.FROM+" approach")
			check(dst.move(entry[role],Vector2(q.x,q.z)-entry[role],role).distance_to(
				Vector2(q.x,q.z)) < .001,edge.TO+" branch")
	check((door*foot(dst,(entry[0]+entry[1])*.5)).distance_to(path[-1]) < .001,edge.TO+" centre")

func inspect(edge: Script, road: Node3D, path: PackedVector3Array) -> void:
	var deck := TriangleMesh.new()
	var decoration := TriangleMesh.new()
	var faces := PackedVector3Array()
	for node: MeshInstance3D in road.find_children("*","MeshInstance3D",true,false):
		var tris := node.global_transform*node.mesh.get_faces()
		if node.name == "Treads":
			deck.create_from_faces(tris)
		else:
			faces.append_array(tris)
	decoration.create_from_faces(faces)
	var distance := 0.
	for i in range(1,path.size()):
		var v := path[i]-path[i-1]
		check(v.length() > 0. and absf(v.y) < .36*v.length(),edge.FROM+" grade "+str(v))
		distance += v.length()
	var travelled := 0.
	var worst := 0.
	for i in range(1,path.size()):
		var a := path[i-1]
		var b := path[i]
		var across := (b-a).cross(UP).normalized()
		var steps := ceili(a.distance_to(b)*4)
		for j in steps+1:
			var t := float(j)/steps
			var p := a.lerp(b,t)
			var fraction := (travelled+t*a.distance_to(b))/distance
			road.present(.016,fraction,p)
			for lane: float in [-1.,-.5,0.,.5,1.]:
				var q: Vector3 = p+across*lane*edge.width()
				var hit := deck.intersect_segment(q+UP,q-UP)
				check(not hit.is_empty(),edge.FROM+" gap "+str(q))
				if not hit.is_empty():
					worst = maxf(worst,q.distance_to(hit.position))
				for eye: float in Body.EYES:
					var obstruction := decoration.intersect_segment(q+UP*.15,q+UP*(eye+.25))
					check(obstruction.is_empty(),edge.FROM+" blocked "+str(q))
		travelled += a.distance_to(b)
	for i in path.size():
		road.present(.05,1.-float(i)/(path.size()-1),path[-1-i])
	print("%s %.1fm, largest sampled floor offset %.3fm"%[edge.FROM,distance,worst])
	check(worst < .1,edge.FROM+" treads")

func run() -> void:
	for edge: Script in ROADS:
		var index := Campaign.ROUTE.find(edge.FROM)
		check(Campaign.ROUTE[index+1] == edge.TO and edge.ride_seconds() == 0.,edge.FROM)
		var src := Campaign.create(index)
		var dst := Campaign.create(index+1)
		var start := win(edge.FROM,src)
		var door := Atlas.placement(edge.FROM).affine_inverse()*Atlas.placement(edge.TO)
		var path: PackedVector3Array = edge.route()
		endpoints(edge,path,src,dst,start,door)
		var road: Node3D = edge.new()
		root.add_child(road)
		road.build()
		road.present(0.,0.,path[0])
		inspect(edge,road,path)
		var args := OS.get_cmdline_user_args()
		if not args.is_empty():
			await shots(args[0],road,index,src,dst,door,path)
		road.free()
	print("Heart roads failures ",failures)
	quit(int(failures > 0))

func shots(folder: String, road: Node3D, index: int, src: RefCounted, dst: RefCounted,
		door: Transform3D, path: PackedVector3Array) -> void:
	check(DirAccess.make_dir_recursive_absolute(folder) == OK,"output directory")
	var camera := Camera3D.new()
	road.add_child(camera)
	var source := Campaign.scenery(index)
	var destination := Campaign.scenery(index+1)
	road.add_child(source)
	road.add_child(destination)
	destination.transform = door
	source.build(src,0)
	destination.build(dst,0)
	if road.FROM == "springs":
		check(source.art.grille.position == Vector3.ZERO,"entrance grille")
	var room := source if road.FROM == "springs" else destination
	for view: Node3D in [source,destination]:
		for layer: CanvasLayer in view.find_children("*","CanvasLayer",true,false):
			layer.hide()
		if view != room:
			for sun: DirectionalLight3D in view.find_children("*","DirectionalLight3D",true,false):
				sun.hide()
			for env: WorldEnvironment in view.find_children("*","WorldEnvironment",true,false):
				env.environment = null
	var atlas := Atlas.new()
	room.add_child(atlas)
	atlas.build(road.FROM if room == source else road.TO,1)
	for key: String in [road.FROM,road.TO]:
		if atlas.has_node(key):
			atlas.get_node(key).free()
	var last := path.size()-1
	for role in 2:
		for i: int in [0,last/4,last/2,3*last/4,last,-1]:
			var back := i == -1
			if back:
				i = road.CROWN if road.FROM == "resonance" else last/2
			var eye: Vector3 = path[i]+UP*Body.EYES[role]
			var aim := eye+(path[i]-path[i-1] if i else path[1]-path[0])
			if back:
				aim = path[i-1]+UP if road.FROM != "resonance" else road.balance.position
			elif i < last:
				aim = path[i+1]+UP*.54
			road.present(.2,float(i)/last,path[i])
			camera.look_at_from_position(eye,aim)
			await RenderingServer.frame_post_draw
			var key := "%s-%d-%s.png"%[road.FROM,role,"back" if back else str(i)]
			check(root.get_texture().get_image().save_png(folder.path_join(key)) == OK,key)
