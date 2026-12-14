extends SceneTree

const Atlas = preload("res://atlas.gd")
const Campaign = preload("res://campaign.gd")
const Canopy = preload("res://canopy.gd")

func _initialize() -> void:
	run.call_deferred()

# Test the new silhouettes separately from the original enclosing arches,
# whose side walls deliberately occupy parts of the rectangular bounds.
func check_sculpture(room: String) -> void:
	var sculpture := Canopy.new()
	sculpture.sculpture(room,Color.WHITE)
	assert(sculpture.count[0] > 0)
	assert(sculpture.count[0]+sculpture.count[1] < 6000)
	var mount := Node3D.new()
	sculpture.mount(mount,StandardMaterial3D.new())
	var b: Array = preload("atlas.gd").BOUNDS[room]
	var path := AABB(Vector3(-b[2],b[3],b[0]),Vector3(2*b[2],b[4]-b[3],b[1]-b[0]))
	for mesh: MeshInstance3D in mount.find_children("*","MeshInstance3D",false,false):
		var arrays := mesh.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0,indices.size(),3):
			var triangle := AABB(points[indices[i]],Vector3.ZERO)
			triangle = triangle.expand(points[indices[i+1]]).expand(points[indices[i+2]])
			assert(not path.intersects(triangle),room+" inside movement envelope "+str(triangle))
	mount.free()

func run() -> void:
	for index in Campaign.ROUTE.size():
		var room: String = Campaign.ROUTE[index]
		check_sculpture(room)
		var mount := Node3D.new()
		var air := Environment.new()
		Canopy.new().build(mount,room,air)
		assert(air.tonemap_exposure > .8 and air.tonemap_exposure < 1.2)
		assert(mount.find_children("*","MeshInstance3D",false,false).size() == 2)
		var lamps := mount.find_children("*","SpotLight3D",false,false)
		assert(lamps.size() in [1,2])
		for lamp: SpotLight3D in lamps:
			assert(not lamp.shadow_enabled and lamp.distance_fade_enabled)
		assert(mount.has_node("Relief") and mount.has_node("Inlay"))
		var paths: Array[AABB] = []
		for edge in [index-1,index]:
			var road := Campaign.road(edge)
			if not road:
				continue
			var transform := Atlas.placement(room).inverse()*Atlas.placement(road.FROM)
			var route: PackedVector3Array = transform*road.route()
			for i in range(1,route.size()):
				var area := AABB(route[i-1],Vector3.ZERO).expand(route[i])
				area = area.grow(road.width()+.5)
				area.size.y += 2.3
				paths.append(area)
		for mesh: MeshInstance3D in mount.find_children("*","MeshInstance3D",false,false):
			var arrays := mesh.mesh.surface_get_arrays(0)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for p in vertices:
				assert(p.is_finite())
			var nearby := paths.filter(func(a: AABB): return a.intersects(mesh.get_aabb()))
			if nearby.is_empty():
				continue
			for i in range(0,indices.size(),3):
				var triangle := AABB(vertices[indices[i]],Vector3.ZERO)
				triangle = triangle.expand(vertices[indices[i+1]]).expand(vertices[indices[i+2]])
				for area in nearby:
					if area.intersects(triangle):
						push_error(room+" intersects road at "+str(triangle))
						quit(1)
						return
		mount.free()
	quit()
