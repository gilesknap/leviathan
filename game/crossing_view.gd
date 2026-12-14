extends Node3D

# Build once on join. The destination owns the only WorldEnvironment,
# its pulse and the shared strip, even while the old rules are active.

const Campaign = preload("res://campaign.gd")
const Landing = preload("res://landing.gd")
const Pulse = preload("res://pulse.gd")
var destination: Node3D
var landing: Landing
var pulse := Pulse.new()
var world: WorldEnvironment
var suns := {}
var edge: Script

static func add_approach(parent: Node3D, offset: Vector3) -> Landing:
	var strip := Landing.new()
	parent.add_child(strip)
	strip.position = -offset
	strip.build()
	return strip

static func restore(parent: Node3D, offset: Vector3) -> void:
	var strip := add_approach(parent,offset)
	var hall := preload("res://atrium.gd").new()
	hall.backdrop = true
	strip.add_child(hall)

func build(index: int, role: int) -> void:
	edge = Campaign.crossing(index)
	position = edge.offset()
	destination = Campaign.scenery(index+1)
	add_child(destination)
	var state: RefCounted = Campaign.create(index+1)
	state.approach = true
	destination.build(state,role)
	landing = add_approach(destination,position)
	world = destination.find_children("*","WorldEnvironment",true,false)[0]
	for sun: DirectionalLight3D in destination.find_children("*","DirectionalLight3D",true,false):
		suns[sun] = sun.light_energy
	add_child(pulse)
	pulse.build(edge.TO)
	destination.hide()
	pulse.hide()

func approach(delta: float, hall: Node3D, players: PackedVector2Array, role: int, beat: float) -> void:
	destination.show()
	pulse.show()
	var local := players.duplicate()
	for i in 2:
		local[i] -= edge.ORIGIN
	# Animate the actual residents and signs without spending the intro.
	destination.line_end += delta
	destination.update(delta,local)
	pulse.update(Vector3(local[role].x,0,local[role].y),true,beat)
	var day := smoothstep(110.,155.,-players[role].y)
	for sun: DirectionalLight3D in suns:
		sun.light_energy = suns[sun]*day
	hall.key.light_energy *= 1.-day
	var sky := pulse.water
	var env: Environment = hall.env
	if env.sky != sky.sky:
		env.sky = sky.sky
		env.background_mode = Environment.BG_SKY
		env.fog_sky_affect = sky.fog_sky_affect
		env.reflected_light_source = sky.reflected_light_source
	env.tonemap_exposure = lerpf(1.,sky.tonemap_exposure,day)
	env.glow_intensity = lerpf(.86,sky.glow_intensity,day)
	env.fog_density = lerpf(.009,sky.fog_density,day)
	env.fog_height = lerpf(-6.-position.y,sky.fog_height,day)
	env.ambient_light_energy = lerpf(env.ambient_light_energy,sky.ambient_light_energy,day)
	env.ambient_light_color = env.ambient_light_color.lerp(sky.ambient_light_color,day)
	env.fog_light_color = env.fog_light_color.lerp(sky.fog_light_color,day)
	if day == 1. and world.environment != sky:
		world.environment = sky

func arrive(state: RefCounted) -> void:
	position = Vector3.ZERO
	destination.data = state
	destination.intro_end = destination.line_end
	world.environment = pulse.water
	for sun: DirectionalLight3D in suns:
		sun.light_energy = suns[sun]
	destination.show()
	pulse.show()
