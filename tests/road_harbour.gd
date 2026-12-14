extends SceneTree

const Campaign = preload("res://campaign.gd")
const Atlas = preload("res://atlas.gd")
const Eyes = preload("res://body.gd").EYES
const Roads := [preload("res://roads/harbour/tide.gd"),
	preload("res://roads/harbour/lowstreet.gd"),preload("res://roads/harbour/berth.gd")]

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	for road in Roads:
		if not await check(road):
			quit(1)
			return
	await create_timer(.25).timeout
	quit()

func winners(state: RefCounted, key: String) -> PackedVector2Array:
	state.stage = 3
	var pair: PackedVector2Array
	match key:
		"tide":
			state.records = 2
			pair = PackedVector2Array([Vector2(-1.5,-171),Vector2(1.5,-171)])
		"lowstreet":
			state.pose = state.goal
			pair = PackedVector2Array([state.PIER,state.PIER+Vector2.RIGHT])
			state.launch = 1
		"berth":
			state.elapsed = state.REPLAY
			pair = PackedVector2Array([state.EXIT+Vector2.LEFT*.5,state.EXIT+Vector2.RIGHT*.5])
	state.tick(pair)
	assert(state.victory)
	return pair

func standing(state: RefCounted, p: Vector2) -> Vector3:
	return Vector3(p.x,state.height(p),p.y)

func supported(faces: PackedVector3Array, point: Vector3) -> bool:
	for i in range(0,faces.size(),3):
		if Geometry3D.segment_intersects_triangle(point+Vector3.UP*.12,point-Vector3.UP*.12,
				faces[i],faces[i+1],faces[i+2]) != null:
			return true
	return false

func check(road: Script) -> bool:
	var index := Campaign.ROUTE.find(road.FROM)
	assert(Campaign.ROUTE[index+1] == road.TO)
	var source := Campaign.create(index)
	var destination := Campaign.create(index+1)
	var pair := winners(source,road.FROM)
	var d := Atlas.placement(road.FROM).affine_inverse()*Atlas.placement(road.TO)
	var path: PackedVector3Array = road.route()
	var scene := Node3D.new()
	root.add_child(scene)
	var art: Node3D = road.new()
	scene.add_child(art)
	art.build()
	var riding: bool = road.ride_seconds()>0
	var boards := PackedVector3Array()
	for part: MeshInstance3D in art.find_children("Boards*","MeshInstance3D",true,false):
		boards.append_array(part.global_transform*part.mesh.get_faces())
	var deck := PackedVector3Array()
	if riding:
		deck = art.car.get_node("Boards").mesh.get_faces()
	var length := 0.
	for i in range(1,path.size()):
		var step := path[i]-path[i-1]
		length += step.length()
		assert(step.length()>.01)
		assert(riding or absf(step.normalized().y)<.32)
		for k in 5:
			var p := path[i-1].lerp(path[i],(k+.5)/5.)
			for side: int in [-1,0,1]:
				var edge: float = side*road.width()
				if riding:
					art.present(.016,0.,p)
					assert(art.car.position.is_equal_approx(p))
					for z: int in [-1,0,1]:
						assert(supported(deck,Vector3(edge,0,z*road.width())))
				elif i < path.size()-1:
					assert(supported(boards,p+step.cross(Vector3.UP).normalized()*edge),str(i," ",p))
	for role in 2:
		var entry: Vector2 = destination.checkpoint()[role]
		assert(destination.valid(entry,role))
		var arrival := d*standing(destination,entry)
		var start := standing(source,pair[role])
		for j in 25:
			var a := start.lerp(path[0],j/24.)
			var p := Vector2(a.x,a.z)
			var on_floor: bool = source.move(p,Vector2.ZERO,role).is_equal_approx(p) if riding else source.valid(p,role)
			if on_floor or (road.FROM=="berth" and p.y>=-10.):
				assert(absf(source.height(p)-a.y)<.01)
			else:
				assert(supported(boards,a) or riding and supported(deck,a-path[0]),str(a))
		if riding:
			var top := d*standing(destination,destination.checkpoint()[0])
			assert(top.distance_to(path[-1])<5. and is_equal_approx(top.y,path[-1].y))
			for j in 21:
				var a := path[-1].lerp(top,j/20.)
				var b := d.affine_inverse()*top.lerp(arrival,j/20.)
				var q := Vector2(b.x,b.z)
				assert(supported(deck,a-path[-1]) or supported(boards,a) or a.distance_to(top)<1.49)
				assert(absf(destination.height(q)-b.y)<.005 and destination.valid(q,role))
		else:
			assert(absf(path[-1].y-arrival.y)<.001 and arrival.distance_to(path[-1])<=2.51)
			for j in 21:
				for p: Vector3 in [path[-2].lerp(path[-1],j/20.),path[-1].lerp(arrival,j/20.)]:
					var b := d.affine_inverse()*p
					assert(absf(destination.height(Vector2(b.x,b.z))-b.y)<.001)
		print(road.FROM," ",role," ",start," -> ",path[0]," ... ",path[-1]," -> ",arrival)
	print(road.FROM," ",length," m")
	var ok := await render(index,scene,art,source,destination,d,path,length,pair)
	scene.free()
	return ok

# With a display, inspect both real chapters and the crossing together.
# -- --frames saves a contact sheet for each role under the ignored .tools.
func render(index: int, scene: Node3D, art: Node3D, source: RefCounted, destination: RefCounted,
		d: Transform3D, path: PackedVector3Array, length: float, pair: PackedVector2Array) -> bool:
	var a := Campaign.scenery(index)
	var b := Campaign.scenery(index+1)
	scene.add_child(a)
	a.build(source,0)
	b.transform = d
	scene.add_child(b)
	b.build(destination,0)
	for child in b.find_children("*","WorldEnvironment",true,false)+b.find_children("*","DirectionalLight3D",true,false):
		child.free()
	for layer in scene.find_children("*","CanvasLayer",true,false):
		layer.visible = false
	var cam := Camera3D.new()
	scene.add_child(cam)
	cam.current = true
	if art.TO=="berth":
		for z: float in [5.,8.]:
			cam.global_position = b.to_global(Vector3(0,1,z))
			b.art.update(destination,0.)
			assert(b.art.customs.get_child(0).transparency==(1. if z<6. else 0.))
	if art.FROM=="tide":
		assert(a.lock_bars.position.y>=20.)
		source.victory = false
		a.update(0.,source.checkpoint())
		assert(a.lock_bars.position.y==0.)
		source.victory = true
		a.update(0.,source.checkpoint())
	var frames := "--frames" in OS.get_cmdline_user_args()
	if frames:
		DirAccess.make_dir_recursive_absolute("res://../.tools")
	for role in 2:
		var sheet := Image.create(1440,1350,false,Image.FORMAT_RGB8) if frames else null
		var frame := 0
		for fraction: float in [0.,0.,.12,.29,.46,.6,.75,.88,.94,.98,1.,1.,.91,.55,.15]:
			var remaining := fraction*length
			var i := 1
			while i<path.size()-1 and remaining>path[i-1].distance_to(path[i]):
				remaining -= path[i-1].distance_to(path[i])
				i += 1
			var tangent := path[i-1].direction_to(path[i])
			var point := path[i-1]+tangent*remaining
			art.present(.5,fraction,point)
			if art.has_method("sightlines"):
				art.sightlines(a,b,fraction)
			if art.TO=="berth":
				if fraction>.92:
					assert(b.art.doors.position.y>5.)
				elif fraction<.72:
					assert(b.art.doors.position.y==0.)
				if "water" in a.art:
					assert(a.art.water.get_shader_parameter("berth_open"))
			if art.FROM=="berth":
				assert(a.art.shutter.position.y>4.)
				if "grille" in b.art and fraction>.9:
					assert(b.art.grille.position.y>5.)
			cam.position = point+Vector3.UP*Eyes[role]
			var forward := Vector3(tangent.x,0,tangent.z).normalized()
			if frame==0:
				cam.position = standing(source,pair[role])+Vector3.UP*Eyes[role]
				forward = (path[0]-cam.position)*Vector3(1,0,1)
				forward = forward.normalized()
			elif frame==11:
				cam.position = d*standing(destination,destination.checkpoint()[role])+Vector3.UP*Eyes[role]
				forward = -d.basis.z
			elif frame>=12:
				forward = -forward
			cam.look_at(cam.position+forward-Vector3.UP*.16)
			if frames:
				await RenderingServer.frame_post_draw
				var image := root.get_texture().get_image()
				image.convert(Image.FORMAT_RGB8)
				image.resize(480,270)
				sheet.blit_rect(image,Rect2i(0,0,480,270),Vector2i(frame%3*480,floori(frame/3.)*270))
			frame += 1
		if frames:
			assert(sheet.save_png("res://../.tools/%s-%d.png" % [art.FROM,role])==OK)
	return true
