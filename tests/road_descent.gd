extends SceneTree

const Atlas = preload("res://atlas.gd")
const Campaign = preload("res://campaign.gd")
const Body = preload("res://body.gd")
const Roads := [preload("res://roads/descent/clock.gd"),
	preload("res://roads/descent/eclipse.gd"),preload("res://roads/descent/highstreet.gd")]
const UP := Vector3.UP
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	for road in Roads:
		check(road)
	await create_timer(.3).timeout
	print("Descent road failures ",failures)
	quit(int(failures>0))

func expect(ok: bool, label: String, p: Vector3) -> void:
	if not ok:
		failures += 1
		if failures<=10:
			push_error("%s at %s"%[label,p])

# Query the actual triangles even under the headless dummy renderer.
func surfaces(view: Node3D, omit: Node3D = null) -> TriangleMesh:
	var faces := PackedVector3Array()
	for mesh: MeshInstance3D in view.find_children("*","MeshInstance3D",true,false):
		if not omit or not omit.is_ancestor_of(mesh):
			faces.append_array(view.global_transform.affine_inverse()*mesh.global_transform*mesh.mesh.get_faces())
	var result := TriangleMesh.new()
	result.create_from_faces(faces)
	return result

func clear_above(mesh: TriangleMesh, p: Vector3) -> void:
	for eye: float in Body.EYES:
		expect(mesh.intersect_segment(p+UP*.13,p+UP*(eye+.24)).is_empty(),"Obstruction",p)

func supported(mesh: TriangleMesh, p: Vector3) -> void:
	expect(not mesh.intersect_segment(p+UP*.085,p-UP*.085).is_empty(),"Missing floor",p)
	clear_above(mesh,p)

func check(road: Script) -> void:
	var index := Campaign.ROUTE.find(road.FROM)
	var from := Campaign.create(index)
	var to := Campaign.create(index+1)
	var d := Atlas.placement(road.FROM).affine_inverse()*Atlas.placement(road.TO)
	var path: PackedVector3Array = road.route()
	var radius: float = road.width()
	var ride: bool = road.ride_seconds()>0
	var art = road.new()
	root.add_child(art)
	art.build()
	art.present(0,0,path[0])
	var fixed := surfaces(art,art.car if ride else null)
	var deck := surfaces(art.car) if ride else fixed
	var nodes: int = art.find_children("*","Node",true,false).size()
	expect(Campaign.ROUTE[index+1]==road.TO and path.size()>=2 and radius>1,"Route",path[0])
	from.stage = 3
	from.victory = true
	if road.FROM=="clock":
		from.arrived = 3
		from.crossed = 3
	if road.FROM=="highstreet":
		from.pose = from.goal
	for role in 2:
		var p: Vector2 = from.checkpoint()[role]
		var q: Vector2 = to.checkpoint()[role]
		var start := Vector3(p.x,from.height(p),p.y)
		var finish := d*Vector3(q.x,to.height(q),q.y)
		expect(from.valid(p,role),"Victory",start)
		expect(to.move(q,Vector2.ZERO,role).is_equal_approx(q),"Entry",finish)
		expect(start.distance_to(path[0])<11 and finish.distance_to(path[-1])<7,"Endpoint",finish)
		for j in 21:
			var a := start.lerp(path[0],j*.05)
			var b := path[-1].lerp(finish,j*.05)
			clear_above(fixed,a)
			clear_above(fixed,b)
			# The clock apron and final two metres of the mooring are
			# chapter floors. The car covers both ends of its rail.
			if road.FROM=="clock":
				expect(absf(from.height(Vector2(a.x,a.z))-a.y)<.001,"Apron slope",a)
			elif not ride:
				supported(fixed,a)
			elif a.z<1.5:
				for offset: int in [-1,0,1]:
					var boarding := a+Vector3.RIGHT*offset
					if boarding.z> -3.35:
						supported(fixed,boarding)
					else:
						supported(deck,boarding-path[0])
			var side := (finish-path[-1]).cross(UP).normalized()
			for x: int in [-1,0,1]:
				var foot := b+side*x
				var local := d.affine_inverse()*foot
				if ride and local.z>7.66:
					supported(deck,foot-path[-1])
				elif ride and local.z<=7:
					expect(absf(local.y)<.001,"Archive slope",foot)
				else:
					supported(fixed,foot)
	var distance := 0.
	for i in range(1,path.size()):
		distance += path[i].distance_to(path[i-1])
	for reverse in [false,true]:
		var run := 0.
		for k in path.size()-1:
			var i := path.size()-1-k if reverse else k
			var a := path[i]
			var b := path[i-1 if reverse else i+1]
			var side := (b-a).cross(UP).normalized()
			var length := a.distance_to(b)
			expect(length>.001 and (ride or absf(a.y-b.y)<length*.35),"Slope",a)
			var steps := ceili(length/.35)
			for j in steps+1:
				var t := float(j)/steps
				var p := a.lerp(b,t)
				var fraction := (run+t*length)/distance
				art.present(1./60.,1.-fraction if reverse else fraction,p)
				for x: int in [-1,0,1]:
					if ride:
						expect(art.car.position.is_equal_approx(p),"Deck drift",p)
						for z in [-1,0,1]:
							var offset := Vector3(x,0,z)*radius
							supported(deck,offset)
							clear_above(fixed,p+offset)
					else:
						supported(fixed,p+side*x*radius)
			run += length
	expect(art.find_children("*","Node",true,false).size()==nodes,"Rebuilt art",path[-1])
	print(road.FROM," ",distance,"m ",path[0]," to ",path[-1])
	art.free()
