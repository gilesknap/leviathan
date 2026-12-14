extends SceneTree

const Atlas = preload("res://atlas.gd")
const Campaign = preload("res://campaign.gd")
const ROADS := [preload("res://roads/canopy/grove.gd"),preload("res://roads/canopy/rain.gd"),
	preload("res://roads/canopy/prism.gd")]
var failures := 0
var samples := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		if failures < 12:
			push_error(label)

func run() -> void:
	for road: Script in ROADS:
		await hike(road)
	print("Canopy floor and eye samples ",samples,", failures ",failures)
	quit(int(failures > 0))

func hike(road: Script) -> void:
	var i := Campaign.ROUTE.find(road.FROM)
	var source := Campaign.create(i)
	var destination := Campaign.create(i+1)
	var end := Atlas.placement(road.FROM).affine_inverse()*Atlas.placement(road.TO)
	var points: PackedVector3Array = road.route()
	check(Campaign.ROUTE[i+1] == road.TO and points == road.route(),road.FROM)
	check(road.ride_seconds() == 0 and not road.guidance().is_empty(),road.FROM)
	source.stage = 3
	if road.FROM == "rain":
		source.lift.fill(source.RISE)
	var pair: PackedVector2Array = source.checkpoint()
	if road.FROM == "prism":
		for role in 2:
			pair[role] = Vector2(-2+4*role,-108)
			check(source.interact(role,pair),"Release")
	else:
		source.victory = true
		pair = source.checkpoint()
		source.victory = false
		source.tick(pair)
	check(source.victory,"Victory "+road.FROM)
	var start := Vector2(points[0].x,points[0].z)
	check(absf(source.height(start)-points[0].y)<.001,"Departure height")
	var centre := Vector3.ZERO
	for role in 2:
		check(start.distance_to(pair[role])<3.1,"Departure spacing")
		check(source.move(pair[role],start-pair[role],role).distance_to(start)<.001,"Approach")
		var p: Vector2 = destination.checkpoint()[role]
		check(destination.move(p,Vector2.ZERO,role).distance_to(p)<.001,"Handoff")
		centre += end*Vector3(p.x,destination.height(p),p.y)*.5
	check(centre.distance_to(points[-1])<.001,"Arrival "+road.TO)

	var trail: Node3D = road.new()
	root.add_child(trail)
	trail.build()
	trail.present(0.,0.,points[0])
	# Ray-test the rendered triangles including stems, rails and ornaments.
	for item: MeshInstance3D in trail.find_children("*","MeshInstance3D",true,false):
		var body := StaticBody3D.new()
		var collider := CollisionShape3D.new()
		var shape := item.mesh.create_trimesh_shape()
		shape.backface_collision = true
		collider.shape = shape
		item.add_child(body)
		body.add_child(collider)
	await physics_frame
	var length := 0.
	for j in range(1,points.size()):
		var step := points[j]-points[j-1]
		check(step.length()>.5 and absf(step.normalized().y)<.46,"Slope")
		length += step.length()
	print(road.FROM," ",points[0]," -> ",points[-1]," length ",length)
	for direction in [1,-1]:
		var distance := 0.
		for j in range(1,points.size()):
			var a := points[j-1] if direction == 1 else points[-j]
			var b := points[j] if direction == 1 else points[-j-1]
			var lateral := a.direction_to(b).cross(Vector3.UP).normalized()
			var n := ceili(a.distance_to(b)*3.)
			for k in n:
				var p := a.lerp(b,(k+.5)/n)
				var t := (distance+a.distance_to(p))/length
				trail.present(.016,t if direction == 1 else 1.-t,p)
				for lane: float in [-1.,-.5,0.,.5,1.]:
					sample(p+lateral*lane*road.width(),1.62 if direction == 1 else .972)
			distance += a.distance_to(b)
	if road.TO == "aerie":
		for role in 2:
			var dest: Vector2 = destination.checkpoint()[role]
			for k in 45:
				for z in [-1,0,1]:
					sample(end*Vector3(dest.x*k/44.,0,z),1.62 if role == 0 else .972)
			for k in 16:
				var toe := dest+Vector2.from_angle(k*TAU/16)
				sample(end*Vector3(toe.x,0,toe.y),1.62 if role == 0 else .972)
	trail.free()

func sample(p: Vector3, eye: float) -> void:
	samples += 1
	var space := root.world_3d.direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(p+Vector3.UP*eye,p-Vector3.UP*.25)
	var hit := space.intersect_ray(ray)
	# Edge samples on a sloping mitre can project onto the next segment.
	check(not hit.is_empty() and absf(hit.position.y-p.y)<.2,"Floor at %s: %s"%[p,hit.get("position")])
	ray.from = p+Vector3.UP*(eye-.19)
	ray.to = p+Vector3.UP*(eye+.3)
	check(space.intersect_ray(ray).is_empty(),"Headroom at %s"%p)
