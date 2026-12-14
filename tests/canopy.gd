extends SceneTree

const Atlas = preload("res://atlas.gd")
const Campaign = preload("res://campaign.gd")
const Canopy = preload("res://canopy.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	for index in Campaign.ROUTE.size():
		var room: String = Campaign.ROUTE[index]
		var mount := Node3D.new()
		Canopy.new().build(mount,room,Environment.new())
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
		for mesh: MeshInstance3D in mount.get_children():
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
