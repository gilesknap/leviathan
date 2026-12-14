extends SceneTree

# Run with a renderer, e.g. --resolution 480x270 --script ../tests/deck_frames.gd
# Move camera, floor and light together through the real arrival transform.
# Any shift of the grain then comes from the shader, not the viewpoint.
const Atlas = preload("res://atlas.gd")
const Campaign = preload("res://campaign.gd")

func _initialize() -> void:
	run.call_deferred()

func sample() -> Image:
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.resize(96,54,Image.INTERPOLATE_LANCZOS)
	return image

func run() -> void:
	for room in ["prism","eclipse","resonance"]:
		var world := Node3D.new()
		root.add_child(world)
		var eye := Camera3D.new()
		world.add_child(eye)
		eye.position = Vector3(0,3,0)
		eye.rotation.x = -PI*.5
		var sun := DirectionalLight3D.new()
		sun.rotation.x = -1.1
		world.add_child(sun)
		match room:
			"prism":
				var art := preload("res://prism_art.gd").new()
				art.deck()
				art.flush()
				world.add_child(art)
			"resonance":
				var art := preload("res://resonance_art.gd").new()
				art.build()
				for mesh: MeshInstance3D in art.find_children("*","MeshInstance3D",false,false):
					if mesh.material_override == art.floor_mat:
						mesh.reparent(world,false)
				art.free()
			"eclipse":
				var art := preload("res://eclipse_art.gd").new()
				art.build()
				art.daylight.reparent(world,false)
				eye.position = art.at(1.,art.R+art.W+.2,1.)
				art.free()
		var before := await sample()
		var previous: String = Campaign.ROUTE[Campaign.ROUTE.find(room)-1]
		world.transform = Atlas.placement(previous).inverse()*Atlas.placement(room)
		var after := await sample()
		var change := 0.
		var low := 1.
		var high := 0.
		for x in before.get_width():
			for y in before.get_height():
				var a := before.get_pixel(x,y)
				var b := after.get_pixel(x,y)
				low = minf(low,a.v)
				high = maxf(high,a.v)
				change += absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)
		change /= 3*before.get_width()*before.get_height()
		print(room," change ",change," contrast ",high-low)
		world.free()
		if change > .006 or high-low < .04:
			push_error(room+" floor shifted or was not visible")
			quit(1)
			return
	quit()
