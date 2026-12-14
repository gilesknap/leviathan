extends SceneTree

const Pulse = preload("res://pulse.gd")
const Session = preload("res://session.gd")
const Campaign = preload("res://campaign.gd")

func _initialize() -> void:
	run.call_deferred()

func mount(region: String) -> Pulse:
	var view := SubViewport.new()
	view.world_3d = World3D.new()
	root.add_child(view)
	view.world_3d.environment = Environment.new()
	var pulse := Pulse.new()
	view.add_child(pulse)
	pulse.build(region)
	return pulse

func run() -> void:
	for region in Campaign.REGIONS:
		var pulse := mount(region)
		assert(not pulse.lanes.is_empty())
		var listener := Vector3(0,1.62,4)
		var last := 0.
		for i in range(-2,501):
			var strength := pulse.update(listener,true,i/60.)
			assert(absf(strength-last) < .02)
			assert(not pulse.current.playing)
			last = strength
		assert(last == 0.)
		pulse.get_parent().free()
	var first := mount("grove")
	var far := mount("grove")
	var here := Vector3(0,1.62,4)
	var there := Vector3(-16,.97,-36)
	var host := Session.new()
	host.story = true
	host.enter(Campaign.REGIONS.find("grove"))
	var left := Session.new()
	var right := Session.new()
	# Different process uptimes, a wrap, jitter and missing samples.
	var start := host.packet(31960)
	left.unpack(start,true,100)
	right.unpack(start,true,9000000)
	for dt in [0,60,1090,2040,3490]:
		var a := first.update(here,false,left.pulse_time(100+dt))
		var b := far.update(there,false,right.pulse_time(9000000+dt))
		assert(is_equal_approx(a,b))
		assert(first.light[0].position.is_equal_approx(far.light[0].position))
	assert(first.current.playing and far.current.playing)
	assert(first.current.position.distance_to(far.current.position) > 20.)
	assert(first.water.ambient_light_energy > first.energy)
	assert(first.current.max_db <= -16.)
	var joined := mount("grove")
	right.unpack(host.packet(35450),true,9200000)
	assert(is_equal_approx(joined.update(here,false,right.pulse_time(9200000)),1.))
	assert(joined.light[0].position.is_equal_approx(first.light[0].position))
	assert(not joined.current.playing)
	first.update(here,true,left.pulse_time(3610))
	assert(not first.current.playing)
	# Miss more than a second before a wrap. A quiet wrap stays silent.
	first.update(here,false,62.9)
	first.update(here,false,64.1)
	assert(first.current.playing)
	first.update(here,true,96.05)
	first.update(here,false,96.1)
	assert(not first.current.playing)
	var before := left.pulse_time(3610)
	left.unpack(host.packet(35420),false,3610)
	assert(is_equal_approx(left.pulse_time(3610),before))
	assert(absf(left.pulse_time(3660)-before-.049) < .00001)
	left.unpack(host.packet(35550),false,3660)
	assert(absf(left.pulse_time(3710)-before-.1) < .00001)
	host.free()
	left.free()
	right.free()
	for pulse in [first,far,joined]:
		pulse.get_parent().free()
	await create_timer(.3).timeout
	print("Shared pulse and rejoin passed")
	quit()
