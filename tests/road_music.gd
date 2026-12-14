extends SceneTree

const Atlas = preload("res://atlas.gd")
const Campaign = preload("res://campaign.gd")
const ROADS := [preload("res://roads/music/whistle.gd"),
	preload("res://roads/music/cochlea.gd"),preload("res://roads/music/loom.gd")]
const EYES := [1.62,.972]
const UP := Vector3.UP
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, detail: String) -> void:
	if not ok and not failed:
		failed = true
		push_error(detail)

func departure(state: RefCounted, key: String) -> PackedVector2Array:
	state.stage = 3
	match key:
		"whistle": return PackedVector2Array([Vector2(-1.15,-64),Vector2(1.15,-64)])
		"cochlea": return PackedVector2Array([Vector2(-21,-6.7),Vector2(-21,-5.3)])
		"loom": state.flight = state.flights
	return PackedVector2Array([Vector2(-1.28,-98),Vector2(1.28,-98)])

func sample(a: Vector3, b: Vector3, width: float, floor_mesh: TriangleMesh, trim: Array,
		apron := 0.) -> void:
	var x := (b-a).cross(UP).normalized()
	var steps := ceili(a.distance_to(b)*3.)
	check(not x.is_zero_approx() and absf(a.direction_to(b).y)<.26,"Invalid grade")
	for j in steps+1:
		for lane: float in [-1.,-.5,0.,.5,1.]:
			# Offset the ray just off the shared triangle edge at the centre.
			var p := a.lerp(b,float(j)/steps)+x*(lane*width+.0003)
			# The last boards twist onto existing sloping platforms. Check
			# the centreline at full precision even at that joint.
			var remaining := (1.-float(j)/steps)*a.distance_to(b)
			if remaining>apron:
				var margin := .07 if not apron or remaining>apron+3.6 or not lane else .19
				var hit := floor_mesh.intersect_segment(p+UP*margin,p-UP*margin)
				check(not hit.is_empty(),"Missing pavement at %s"%p)
			for mesh: TriangleMesh in trim:
				for h: float in EYES:
					check(mesh.intersect_segment(p+UP*(h-.18),p+UP*(h+.18)).is_empty(),
						"Obstructed at %s height %.3f"%[p,h])

func run() -> void:
	for road: Script in ROADS:
		var index := Campaign.ROUTE.find(road.FROM)
		var from := Campaign.create(index)
		var to := Campaign.create(index+1)
		var d := Atlas.placement(road.FROM).affine_inverse()*Atlas.placement(road.TO)
		var start := departure(from,road.FROM)
		from.tick(start)
		check(from.victory and Campaign.ROUTE[index+1]==road.TO,"Wrong chapter boundary")
		var node := road.new() as Node3D
		root.add_child(node)
		node.build()
		var path: PackedVector3Array = road.route()
		check(road.ride_seconds()==0 and road.width()>=2.5 and not road.guidance().is_empty(),"Walk contract")
		var trim := []
		for child in node.find_children("*","MeshInstance3D",true,false):
			if child.name!="Footway":
				var mesh := TriangleMesh.new()
				mesh.create_from_faces(child.global_transform*child.mesh.get_faces())
				trim.append(mesh)
		var floor_mesh: TriangleMesh = node.get_node("Footway").mesh.generate_triangle_mesh()
		var length := 0.
		for i in range(1,path.size()):
			length += path[i-1].distance_to(path[i])
			sample(path[i-1],path[i],road.width(),floor_mesh,trim)
		for role in 2:
			var a := start[role]
			var b: Vector2 = to.checkpoint()[role]
			var end := d*Vector3(b.x,to.height(b),b.y)
			check(from.valid(a,role) and to.valid(b,role),"Invalid checkpoint")
			check(path[0].distance_to(Vector3(a.x,from.height(a),a.y))<1.4,"Wrong departure")
			sample(Vector3(a.x,from.height(a),a.y),path[0],0.,floor_mesh,trim)
			var apron: float = {"cochlea":0., "loom":1.1, "clock":1.8}[road.TO]
			var local := d.affine_inverse()*path[-1]
			var axis := Vector2(local.x,local.z).direction_to(b)
			for lane: int in [-1,0,1]:
				var corner := b-axis*apron+axis.orthogonal()*lane
				check(to.valid(corner,role),"Landing misses the starting platform")
			sample(path[-1],end,1.,floor_mesh,trim,apron)
			print(road.FROM," role ",role," walk ",snappedf(length,.01)," m, fork ",path[-1]," to ",end)
		for step in [0,1,2,3,4,3,2,1,0]:
			var fraction: float = step*.25
			node.present(0. if step==0 else .2,fraction,path[roundi(fraction*(path.size()-1))])
		if DisplayServer.get_name()!="headless":
			await inspect(node,path,index,from,to,d)
		node.free()
	await process_frame
	quit(int(failed))

# Optional non-headless run captures the actual chapter scenery at both
# heights, looking along the path and back toward the previous chapter.
func inspect(node: Node3D, path: PackedVector3Array, index: int, from: RefCounted, to: RefCounted, d: Transform3D) -> void:
	var dest := Campaign.scenery(index+1)
	dest.transform = d
	root.add_child(dest)
	dest.build(to,1)
	for item in dest.find_children("*","WorldEnvironment",true,false)+dest.find_children("*","DirectionalLight3D",true,false):
		item.free()
	var source := Campaign.scenery(index)
	root.add_child(source)
	source.build(from,0)
	for view in [source,dest]:
		for sound in view.find_children("*","AudioStreamPlayer3D",true,false):
			sound.stop()
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 76.
	var sheet := Image.create(1440,1080,false,Image.FORMAT_RGB8)
	for role in 2:
		for j in 12:
			var i := roundi((path.size()-1)*[0.,.18,.38,.56,.78,.94,.87,.53,.21,1.,1.,1.][j])
			var dir := 1 if j<6 else -1
			node.present(.35,float(i)/(path.size()-1),path[i])
			camera.position = path[i]+UP*EYES[role]
			camera.look_at(path[clampi(i+dir*4,0,path.size()-1)]+UP*.56)
			if j>=9:
				var p: Vector2 = to.checkpoint()[role]
				var end := d*Vector3(p.x,to.height(p),p.y)
				camera.position = path[-1].lerp(end,[0.,.72,1.][j-9])+UP*EYES[role]
				camera.look_at((end if j<11 else path[-1])+UP*.63)
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			image.resize(480,270)
			sheet.blit_rect(image,Rect2i(0,0,480,270),Vector2i(j%3*480,(j/3)*270))
		check(sheet.save_png("user://%s-%d.png"%[Campaign.ROUTE[index],role])==OK,"Capture failed")
	camera.free()
	dest.free()
	source.free()
