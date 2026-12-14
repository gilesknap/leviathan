extends SceneTree

# Run from game/ with --fixed-fps 30 --script ../tests/grove_cinema.gd -- /absolute/output
# Omit the output path for the headless checks.
const Body = preload("res://body.gd")
const Grove = preload("res://grove.gd")
const View = preload("res://grove_view.gd")
const Pulse = preload("res://pulse.gd")
var camera := Camera3D.new()
var grove := Grove.new()
var view := View.new()
var pulse := Pulse.new()
var folder: String

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	camera.fov = 76
	root.add_child(camera)
	root.add_child(view)
	view.build(grove,0)
	root.add_child(pulse)
	pulse.build("grove")
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		folder = args[0]
		assert(DirAccess.make_dir_recursive_absolute(folder) == OK)
		for i in 4:
			await RenderingServer.frame_post_draw
	for role in 2:
		view.role = role
		var start := grove.checkpoint()[role]
		await shot("entry",start,Vector2.ZERO,0.)
		assert(view.cradle.visible and view.sleeper.visible)
		await shot("swell",start,Vector2.ZERO,3.45)
		await shot("near",start*.58,Vector2(.29 if role else -.29,-.17 if role else -.045),3.45)
		await shot("arrival",Vector2(0,22),Vector2(0,.19),0.)
		await shot("far",Vector2(0,65),Vector2(0,.27),0.)
		await shot("orchard",start,Vector2(-.92,.0),0.)
		await shot("path",Vector2(-6,-6),Vector2(.79,-.29),0.)
		await shot("shore",view.cove.SHORE,Vector2(PI/2,0),0.)
		for i in 7:
			var t := i/6.
			var pos := start.lerp(Vector2(0,1.64),t)
			await shot("motion%d"%i,pos,Vector2(atan2(pos.x,pos.y),-.12*t),t*3.45)
	for stage in range(1,4):
		grove.stage = stage
		for role in 2:
			view.role = role
			await shot("stage%d"%stage,grove.checkpoint()[role],Vector2(0 if stage < 3 else -.95,-.16),3.45)
	for role in 2:
		view.role = role
		await shot("descent",Grove.CENTERS[19],Vector2(-.53,-.28),3.45)
		grove.stage = 0
		grove.fed = 1 << role
		view.update(0.,grove.checkpoint())
		await shot("warm",Vector2(0,2.4),Vector2(0,-.06),0.)
		assert(view.eggs[role].material_override.get_shader_parameter("warmth") == 1.)
		assert(view.eggs[1-role].material_override.get_shader_parameter("warmth") == 0.)
		camera.position = view.at(Vector2.ZERO,Body.EYES[role])
		view.update(.1,grove.checkpoint())
		assert(not view.cradle.visible)
		grove.stage = 1
		grove.fed = 3
		await shot("opening",Vector2(0,2.4),Vector2(0,-.06),3.45)
		assert(view.cradle.visible and not view.sleeper.visible)
		assert(view.split > 0. and view.split < 1.)
		grove.stage = 3
	check_clearance()
	print("GROVE CINEMA PASS")
	quit()

func shot(label: String, p: Vector2, look: Vector2, t: float) -> void:
	var players := grove.checkpoint()
	players[view.role] = p
	camera.position = view.at(p,Body.EYES[view.role])
	camera.rotation = Vector3(look.y,look.x,0)
	var before := grove.snapshot()
	view.update(.1,players)
	pulse.update(camera.position,true,t)
	assert(before == grove.snapshot())
	if folder.is_empty():
		return
	for i in 2:
		await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var key := "%d-%s"%[view.role,label]
	assert(frame.save_png(folder.path_join(key+".png")) == OK)
	var bright := 0
	frame.resize(320,180,Image.INTERPOLATE_BILINEAR)
	for y in frame.get_height():
		for x in frame.get_width():
			if frame.get_pixel(x,y).get_luminance() > .95:
				bright += 1
	var calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var primitives := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	print("%s  draws=%d  primitives=%d  bright=%.3f%%"%[key,calls,primitives,bright/576.])


# With all runners grown, check the structural meshes against the movement
# bounds. Small flower stems deliberately occupy the centre of each pad.
func check_clearance() -> void:
	assert(grove.stage == 3)
	var structure := [view.bark,view.sunwood,view.moss,view.leaves[2]]
	for node: MeshInstance3D in view.find_children("*","MeshInstance3D",true,false):
		if node.material_override not in structure:
			continue
		for vertex: Vector3 in node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var point := node.global_transform*vertex
			var p := Vector2(point.x,point.z)
			var rise := point.y-grove.height(p)
			if rise < .08 or rise > Body.HEIGHT[0]:
				continue
			if node.material_override == view.moss and grove.site(p) != -1:
				continue
			assert(not grove.move(p,Vector2.ZERO,0).is_equal_approx(p),"Scenery on path at %s"%point)
