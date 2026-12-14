extends Node3D

const Anatomy = preload("anatomy.gd")
const Body = preload("res://body.gd")
const Companion = preload("res://companion.gd")

var camera := Camera3D.new()
var finish := ShaderMaterial.new()
var lens := ShaderMaterial.new()
var players := PackedVector2Array([Vector2(-1.8,10.8),Vector2(-3.82,7.2)])
var role := 0

class GardenFloor:
	extends RefCounted
	func height(p: Vector2) -> float:
		return Anatomy.ground(p.x,p.y)+.096

var floor_surface := GardenFloor.new()
var buddy := Companion.new()
var eyes := Vector2.ZERO
var clock := 0.
var event := -1.
var following := true
var entered := false
var gaze := Vector2(.21,-.16)
var answer := 0.
var open_eye := "--open-eye" in OS.get_cmdline_user_args()
var opening := 0.
var roots := PackedVector2Array([Vector2.ZERO,Vector2.ZERO])
var flash := OmniLight3D.new()
var shoal := preload("shoal.gd").new()

const KEYS := preload("res://controls.gd").DEFAULTS

func _ready() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 574
	noise.frequency = .047
	noise.fractal_octaves = 5
	var map := noise.get_seamless_image(512,512)
	map.generate_mipmaps()
	var grain := ImageTexture.create_from_image(map)
	finish.shader = preload("skin.gdshader")
	lens.shader = preload("eye.gdshader")
	for paint in [finish,lens]:
		paint.set_shader_parameter("grain",grain)
	Anatomy.new().build(self,finish,lens)
	light(grain)
	add_child(flash)
	add_child(shoal)
	flash.light_color = Color("ff8d42")
	flash.omni_range = 17.
	camera.fov = 76
	camera.far = 480.
	add_child(camera)
	if "--robot" in OS.get_cmdline_user_args():
		role = 1
		players.reverse()
	add_child(buddy)
	buddy.setup(1-role)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	pose()

func light(grain: Texture2D) -> void:
	var sky := ShaderMaterial.new()
	sky.shader = preload("afterglow.gdshader")
	sky.set_shader_parameter("grain",grain)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("9ec8ee")
	env.ambient_light_energy = .26
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.ssao_enabled = true
	env.ssao_intensity = 1.9
	env.ssao_radius = .92
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 4.
	env.fog_depth_end = 145.
	env.fog_depth_curve = 1.65
	env.fog_density = .91
	env.fog_light_color = Color("a4686c")
	env.fog_sky_affect = .0
	env.tonemap_exposure = .79
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 1.08
	env.glow_bloom = .06
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.look_at(Vector3(-.66,-.185,1.))
	sun.light_color = Color("ffbf79")
	sun.light_energy = 2.32
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 54.
	var bounce := DirectionalLight3D.new()
	add_child(bounce)
	bounce.look_at(Vector3(-1,-.6,-.42))
	bounce.light_color = Color("ffac81")
	bounce.light_energy = .72
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(590,590)
	plane.subdivide_width = 224
	plane.subdivide_depth = 224
	water.mesh = plane
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var surface := ShaderMaterial.new()
	surface.shader = preload("tide.gdshader")
	surface.set_shader_parameter("grain",grain)
	water.material_override = surface
	water.position.y = -4.3
	add_child(water)

func world(p: Vector2) -> Vector3:
	return Vector3(p.x,floor_surface.height(p),p.y)

func bounded(p: Vector2) -> Vector2:
	var z := clampf(p.y,-9.6,13.7)
	var center := Anatomy.spine(z)
	var limit := Anatomy.width(z)*.69
	return Vector2(clampf(p.x,center-limit,center+limit),z)

func pose() -> void:
	camera.position = world(players[role])+Vector3.UP*Body.EYES[role]
	camera.rotation = Vector3(eyes.y,eyes.x,0.)
	buddy.position = world(players[1-role])
	var blink := 1.-smoothstep(0.,1.,opening)
	if open_eye:
		blink = smoothstep(1.14,1.76,event)*(1.-smoothstep(1.86,2.97,event))
	var idle := .076+.032*sin(.81*clock)
	answer = smoothstep(1.9,3.65,event)*(1.-smoothstep(6.9,10.,event))
	finish.set_shader_parameter("caller",players[role])
	finish.set_shader_parameter("partner",players[1-role])
	finish.set_shader_parameter("clock",clock)
	finish.set_shader_parameter("blink",maxf(idle*(1.-answer),blink))
	finish.set_shader_parameter("wave",event*8.)
	finish.set_shader_parameter("origins",Vector4(roots[0].x,roots[0].y,roots[1].x,roots[1].y))
	lens.set_shader_parameter("clock",clock)
	lens.set_shader_parameter("gaze",gaze)
	lens.set_shader_parameter("answer",answer)
	flash.position = Vector3(-3.2,3.2,-14.2)
	flash.light_energy = answer*6.
	var diver := world(players[0])
	var robot := world(players[1])
	shoal.fly(clock,event,diver.lerp(robot,.5),diver+Vector3.UP*Body.EYES[0],robot+Vector3.UP*Body.EYES[1])

func turn(amount: Vector2) -> void:
	eyes.x = wrapf(eyes.x-amount.x,-PI,PI)
	eyes.y = clampf(eyes.y-amount.y,-1.48,1.48)

func _unhandled_input(input: InputEvent) -> void:
	if not get_window().has_focus():
		return
	if input is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		turn(input.relative*.004)
	if not input.is_pressed() or input.is_echo():
		return
	var key: int = input.physical_keycode if input is InputEventKey else -1
	var pad: int = input.button_index if input is InputEventJoypadButton else -1
	if key == KEY_ESCAPE or pad == JOY_BUTTON_START:
		get_tree().quit()
	if key == KEYS[4] or pad == KEYS[6]:
		following = not following
	if key == KEY_TAB or pad == JOY_BUTTON_Y:
		role = 1-role
		following = false
		buddy.queue_free()
		buddy = Companion.new()
		add_child(buddy)
		buddy.setup(1-role)
		pose()

func stick(device: int, x: JoyAxis, y: JoyAxis) -> Vector2:
	var v := Vector2(Input.get_joy_axis(device,x),Input.get_joy_axis(device,y)).limit_length()
	return v.normalized()*maxf(0.,(v.length()-.2)/.8)

func _process(delta: float) -> void:
	var move := Vector2.ZERO
	if get_window().has_focus():
		move.x = int(Input.is_physical_key_pressed(KEYS[3]))-int(Input.is_physical_key_pressed(KEYS[2]))
		move.y = int(Input.is_physical_key_pressed(KEYS[1]))-int(Input.is_physical_key_pressed(KEYS[0]))
		for device in Input.get_connected_joypads():
			move += stick(device,JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y)
			var look := stick(device,JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y)
			turn(look*look.length()*3.3*delta)
	advance(move.limit_length().rotated(-eyes.x),delta)

func advance(move: Vector2, delta: float) -> void:
	clock += delta
	var other := 1-role
	var old := players[other]
	var next := bounded(players[role]+move*delta*3.7)
	var gap := next-old
	if gap.length() < .88:
		next = bounded(old+gap.normalized()*.88)
	players[role] = next
	if following:
		var side := lerpf(1.50,-2.02,smoothstep(1.,9.,next.y))
		var lead := bounded(next+Vector2(side,-3.6))
		if lead.distance_to(next) < 1.3:
			lead = bounded(next+Vector2(-1.84,-3.6))
		var step := old.move_toward(lead,delta*4.4)
		if step.distance_to(next) < .9:
			step = next+(step-next).normalized()*.9
		players[other] = bounded(step)
	var travel := players[other]-old
	var speed := travel.length()/delta
	var target := travel if speed > .2 else next-players[other]
	if event > 0. and event < 8.:
		target = Vector2(-7.,-23.)-players[other]
	var look := Vector2(atan2(-target.x,-target.y),.28 if event > 0 else 0.)
	# Once per visit. The first footsteps alone cannot wake the iris.
	if event >= 0.:
		event += delta
		if event > 10.:
			event = -1.
	if not entered and event < 0. and maxf(next.y,players[other].y) < -3.:
		entered = true
		roots = players.duplicate()
		event = 0.
	if minf(next.y,players[other].y) > 1.:
		entered = false
	# Give the two waves time to reach the sleeping ridge. Stay awake
	# until both visitors leave, and settle gradually on the return walk.
	if not entered:
		opening = move_toward(opening,0.,delta/1.6)
	elif event >= 1.42 or event < 0.:
		opening = move_toward(opening,1.,delta/1.74)
	var focus := players[0].lerp(players[1],.5)
	var aim := Vector2(.19+focus.x*.035,-.21-focus.y*.006)
	aim += Vector2(.057*sin(clock*.87),.045*cos(clock*.72))*(1.-answer)
	gaze = gaze.lerp(aim,1.-exp(-delta*2.1))
	pose()
	buddy.rotation.y = lerp_angle(buddy.rotation.y,look.x,minf(1.,delta*5.))
	buddy.pose(delta,world(players[other])-world(old),look,camera.position,floor_surface,Vector3.INF)
