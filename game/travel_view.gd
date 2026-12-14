extends Node3D

const Campaign = preload("res://campaign.gd")
const Travel = preload("res://travel.gd")
const Pulse = preload("res://pulse.gd")
const Body = preload("res://body.gd")

var road: Travel
var art: Node3D
var source: Node3D
var previous: Node3D
var destination: Node3D
var pulse := Pulse.new()
var world: WorldEnvironment
var dawn: Environment
var air: Environment
var suns := {}
var rendered: Vector3
var progress := 0.
var viewer_fraction := 0.
var arrived := false

# Only the active chapter owns a HUD and narration clock. Leave the next
# chapter mounted at frame zero, with its shaders and shared pulse alive.
func quiet(view: Node3D, muted: bool) -> void:
	for layer: CanvasLayer in view.find_children("*","CanvasLayer",true,false):
		layer.visible = not muted
	for kind in ["AudioStreamPlayer","AudioStreamPlayer3D"]:
		for player in view.find_children("*",kind,true,false):
			player.stream_paused = muted
	for label: Label3D in view.find_children("*","Label3D",true,false):
		label.transparency = 1. if muted else 0.

func build(state: Travel, room: Node3D, view: Node3D, role: int) -> void:
	road = state
	source = view
	previous = room
	var old: WorldEnvironment = room.find_children("*","WorldEnvironment",true,false)[0]
	dawn = old.environment
	air = dawn.duplicate()
	old.free()
	for sun in source.find_children("*","DirectionalLight3D",true,false):
		suns[sun] = sun.light_energy
	for layer: CanvasLayer in source.find_children("*","CanvasLayer",true,false):
		layer.hide()
	# Siblings keep their audio players and canvas anchors in the same tree
	# when Display changes its coordinate frame.
	destination = Campaign.scenery(Campaign.ROUTE.find(road.art.TO))
	destination.transform = road.frame
	if "rendered_players" in destination:
		destination.rendered_players = road.destination.checkpoint()
	get_parent().add_child(destination)
	destination.build(road.destination,role)
	world = destination.find_children("*","WorldEnvironment",true,false)[0]
	destination.add_child(pulse)
	pulse.build(road.art.TO)
	quiet(destination,true)
	for sun in destination.find_children("*","DirectionalLight3D",true,false):
		suns[sun] = sun.light_energy
	art = road.art.new()
	add_child(art)
	art.build()
	world.environment = air

func light(f: float) -> void:
	var day := smoothstep(.05,.95,f)
	for sun: DirectionalLight3D in suns:
		sun.light_energy = suns[sun]*(day if destination.is_ancestor_of(sun) else 1.-day)
	var sky := pulse.water
	# Change sky material under matching haze. Fade only the sky, keeping
	# the deck, both banks and the companion visible throughout.
	var side := dawn if day < .5 else sky
	if air.sky != side.sky or air.background_mode != side.background_mode:
		air.background_mode = side.background_mode
		air.sky = side.sky
	air.fog_sky_affect = lerpf(side.fog_sky_affect,1.,smoothstep(.18,.5,minf(day,1.-day)))
	air.background_color = dawn.background_color.lerp(sky.background_color,day)
	air.fog_light_color = dawn.fog_light_color.lerp(sky.fog_light_color,day)
	air.ambient_light_color = dawn.ambient_light_color.lerp(sky.ambient_light_color,day)
	for key in ["fog_density","fog_height","fog_height_density","ambient_light_energy","glow_intensity","tonemap_exposure"]:
		air.set(key,lerpf(dawn.get(key),sky.get(key),day))
	var active := sky if day == 1. else air
	if world.environment != active:
		world.environment = active

func present(delta: float, viewer: Vector3, other: Vector3, beat: float) -> void:
	viewer_fraction = 1.
	if not arrived:
		var mid := Travel.xz((viewer+other)*.5)
		var blend := Body.motion_blend(delta) if road.duration else 1.
		progress = lerpf(progress,road.fraction(mid),blend)
		rendered = rendered.lerp(road.centre(mid),blend)
		viewer_fraction = progress if road.duration else road.fraction(Travel.xz(viewer))
		pulse.update(road.frame.affine_inverse()*viewer,true,beat)
		light(viewer_fraction)
		if road.art.FROM == "highstreet":
			source.art.drain(viewer_fraction)
	art.present(delta,progress,rendered)
	if art.has_method("sightlines"):
		art.sightlines(source,destination,viewer_fraction)

func arrive() -> void:
	arrived = true
	progress = 1.
	rendered = road.path[-1]
	light(1.)
	quiet(source,true)
	quiet(destination,false)
	transform = road.frame.affine_inverse()
	previous.transform = transform
	destination.transform = Transform3D.IDENTITY
	present(0.,Vector3.ZERO,Vector3.ZERO,0.)

func release() -> void:
	var obsolete := previous if arrived else destination
	get_parent().remove_child(obsolete)
	obsolete.queue_free()
	get_parent().remove_child(self)
	queue_free()
