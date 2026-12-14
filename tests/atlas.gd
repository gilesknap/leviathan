extends SceneTree

const Atlas = preload("res://atlas.gd")
const Campaign = preload("res://campaign.gd")
const Journey = preload("res://passage_journey.gd")
const Grove = preload("res://grove.gd")

# Conservative movement envelopes, including both eye heights, moving
# platforms, and the sum of both roles' paths. Min/max Z, half width, Y.
const BOUNDS := {
	"passage": [-182,8,13,-1,10], "grove": [-114,10,40,-16,6],
	"rain": [-66,10,13,-3,14], "prism": [-113,7,17,-1,4],
	"aerie": [-197,3,15,-1,64], "wing": [-127,4,16,-1,34],
	"silk": [-42,12,12,-1,4], "whistle": [-66,4,12,-1,4],
	"cochlea": [-24,23,25,-1,7], "loom": [-101,13,21,-14,5],
	"clock": [-38,32,40,-5,8], "eclipse": [-20,20,20,-13,5],
	"highstreet": [-28,34,27,-1,17], "tide": [-179,8,15,-1,16],
	"lowstreet": [-28,34,27,-1,17], "berth": [-11,12,11,-3,5],
	"springs": [-44,10,16,-4,6], "resonance": [-138,7,20,-1,4],
	"helm": [-25,20,16,-3,5], "wake": [-42,15,32,-1,7],
}

func _initialize() -> void:
	run.call_deferred()

func seam() -> void:
	var journey := Journey.new()
	journey.flight = Journey.DURATION
	var grove := Grove.new()
	var entry := grove.checkpoint()
	var landing := journey.checkpoint(true)
	var passage := preload("res://passage.gd").new()
	grove.approach = true
	# Exercise swapped sides at different distances, not just the midpoint.
	for p: Vector2 in [Vector2(2.4,-179.9),Vector2(-2.1,-178.3)]:
		var q := p-passage.Crossing.ORIGIN
		var foot := Atlas.placement("grove")*Vector3(q.x,grove.height(q),q.y)
		assert(foot.distance_to(Vector3(p.x,passage.height(p),p.y)) < .0001)
	var a := Vector3.ZERO
	var b := Vector3.ZERO
	for i in 2:
		a += Atlas.placement("passage")*Vector3(landing[i].x,passage.height(landing[i]),landing[i].y)
		b += Atlas.placement("grove")*Vector3(entry[i].x,grove.height(entry[i]),entry[i].y)
	assert(a.distance_to(b)<.001)
	assert(Atlas.placement("passage").basis == Atlas.placement("grove").basis)
	assert("grove" not in Atlas.WINDOWS.passage and "passage" in Atlas.WINDOWS.grove)

func clear_path(region: String, node: MeshInstance3D) -> void:
	var b: Array = BOUNDS[region]
	var path := AABB(Vector3(-b[2],b[3],b[0]),Vector3(2*b[2],b[4]-b[3],b[1]-b[0]))
	var arrays := node.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = node.global_transform*arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	assert(points.size() > 3 and indices.size()%3 == 0)
	for p in points:
		assert(p.is_finite())
	if not path.intersects(node.global_transform*node.mesh.get_aabb()):
		return
	for i in range(0,indices.size(),3):
		var box := AABB(points[indices[i]],Vector3.ZERO)
		box = box.expand(points[indices[i+1]]).expand(points[indices[i+2]])
		# Only the circular entry crown reaches the two moorings.
		if region == "grove" and box.position.z > 6. and box.position.x > -6. and box.end.x < 6.:
			var x := clampf(0.,box.position.x,box.end.x)
			assert(Vector2(x,box.position.z).length() > Grove.RADII[0])
			continue
		assert(not path.intersects(box),"%s clips %s: %s"%[node.get_parent().name,region,box])

func traces() -> void:
	var first := Atlas.new()
	var second := Atlas.new()
	root.add_child(first)
	root.add_child(second)
	first.build("grove",Journey.MOON)
	second.build("grove",Journey.STAR)
	var moon: Array = first.get_node("passage/Inlay").mesh.surface_get_arrays(0)
	var star: Array = second.get_node("passage/Inlay").mesh.surface_get_arrays(0)
	assert(moon[Mesh.ARRAY_VERTEX] == star[Mesh.ARRAY_VERTEX])
	assert(moon[Mesh.ARRAY_COLOR] != star[Mesh.ARRAY_COLOR])
	# Looking ahead should not reveal either choice.
	var next: Array = first.get_node("rain/Inlay").mesh.surface_get_arrays(0)
	var other: Array = second.get_node("rain/Inlay").mesh.surface_get_arrays(0)
	assert(next[Mesh.ARRAY_COLOR] == other[Mesh.ARRAY_COLOR])
	first.free()
	second.free()

func run() -> void:
	seam()
	traces()
	assert(Atlas.placement("highstreet") == Atlas.placement("lowstreet"))
	var seen := {}
	for region: String in Campaign.ROUTE:
		var host := Atlas.new()
		root.add_child(host)
		host.build(region,Journey.MOON)
		var here := Atlas.placement(region)
		assert(here.basis.is_conformal() and is_equal_approx(here.basis.determinant(),1.))
		assert(here.basis.y == Vector3.UP)
		assert(not Atlas.WINDOWS[region].is_empty())
		for other: String in Atlas.WINDOWS[region]:
			seen[other] = true
			var proxy: Node3D = host.get_node(other)
			var there := Atlas.placement(other)
			assert(here != there and here.origin.distance_to(there.origin) < 600.)
			assert((here*proxy.transform).origin.distance_to(there.origin) < .001)
			assert((here.basis*proxy.basis).is_equal_approx(there.basis))
			assert(proxy.has_node("Relief"))
			if other == "grove":
				var bounds: AABB = proxy.get_node("Relief").mesh.get_aabb()
				assert(bounds.end.y > 64. and bounds.end.y < 68.)
		var total := 0
		for mesh: MeshInstance3D in host.find_children("*","MeshInstance3D",true,false):
			total += mesh.mesh.surface_get_array_len(0)
			assert(mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			assert((mesh.visibility_range_end > 0.) == (mesh.name == "Inlay"))
			clear_path(region,mesh)
		assert(total > 0 and total < 150000)
		assert(host.find_children("*","CollisionObject3D",true,false).is_empty())
		assert(host.find_children("*","WorldEnvironment",true,false).is_empty())
		host.free()
	for region: String in Campaign.ROUTE:
		assert(region in seen or region == "lowstreet")
	var legacy := Atlas.new()
	root.add_child(legacy)
	legacy.build("horizon",0)
	assert(legacy.get_child_count() == 0)
	legacy.free()
	var gallery := preload("res://loom_view.gd").new()
	gallery.data = preload("res://loom.gd").new()
	gallery.data.flights = 6
	root.add_child(gallery)
	var old := Atlas.new()
	gallery.add_child(old)
	old.build("loom",0)
	assert(old.get_child_count() == 0)
	gallery.free()
	print("Atlas geometry and placements passed for all 20 chapters")
	quit()
