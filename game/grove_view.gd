extends "res://grove_art.gd"

const JOURNAL := [
	"IRI   /   Day 6. Pitched my tent by the red tree. Woke up three kilometres offshore.",
	"IRI   /   I let the little one go today. By dusk she was back with six others. They brought me fruit.",
	"IRI   /   Someone cut into the bone long before we came. The wound has grown around the teeth."
]
const INTRO := [
	"DISTRESS BAND   /   Iri, can you hear me?   …   The call is coming from inside that egg.",
	"FIELD TAG   /   Iri   ·   Keeper, field biology   ·   If you find my sunling, lead her home by light.",
	"IRI   /   They grow a new heart every spring. This year something underneath kept the old one beating.",
	"RECEIVER   /   A second signal. Below the canopy, moving against the pulse."
]
var role := 0
var time := 0.
var stage := -1
var previous := PackedInt32Array()
var hint := -1
var until := 0.
var line := ""
var line_end := 0.
# A walking arrival can reach the first interaction during the outgoing
# caption. Keep the introduction ahead of the latest interaction feedback.
var intro_end := 0.
var labels: Array[Label3D] = []
var buds: Array[Node3D] = []
var stars: Array[MeshInstance3D] = []
var eggs: Array[MeshInstance3D] = []
var cradle := Node3D.new()
var sleeper := Node3D.new()
var heart := OmniLight3D.new()
var split := 0.
var beam: MeshInstance3D
var guide: Node3D
var guide_light := OmniLight3D.new()
var lock: MeshInstance3D
var target := Vector3.ZERO
var origin := Vector3.ZERO
var travel := 1.
var landing := 0.
var finale := false
var cove := preload("res://grove_cove.gd").new()
var whistle := AudioStreamPlayer3D.new()

var dials: Array[MeshInstance3D] = []

func build(state: Grove, player: int) -> void:
	data = state
	role = player
	landscape()
	var rim := TorusMesh.new()
	rim.inner_radius = Grove.FOOT-.09
	rim.outer_radius = Grove.FOOT
	for n in (3 if role == 0 else 4):
		var disc := model(self,rim,gold,Vector3.ZERO)
		disc.visible = false
		var tag := Label3D.new()
		tag.text = (Grove.HEIGHTS if role == 0 else Grove.PERCH)[n]
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.position.y = .45
		tag.font_size = 40
		tag.pixel_size = .004
		disc.add_child(tag)
		dials.append(disc)
	var plaque := paint("""
	render_mode unshaded, fog_disabled, depth_draw_never;
	void vertex(){
		VERTEX*=length(MODEL_MATRIX[0].xyz);
		MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
	}
	void fragment(){
		vec2 d=abs(UV-.5);
		if(d.x+.22*d.y>.55) discard;
		ALBEDO=mix(vec3(.005,.024,.03),vec3(.72,.42,.13),step(.457,d.y));
		ALPHA=.92;
	}""")
	plaque.render_priority = -1
	for i in Grove.COVE:
		# Keep the first survey stake beside the bend, out of both eye lines.
		var p := at(Grove.CENTERS[i]+Vector2(0,.94)) if i == 21 else center(i)
		var label := Label3D.new()
		label.position = p+Vector3.UP*(3.25 if i in [14,15,16,17] else 2.8)
		if i in [18,19]:
			label.position.y += 1.6 # Clear the brow of the slope at the lower eye height.
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.add_to_group("distance_scaled_signs")
		label.font_size = 42
		label.outline_size = 12
		label.pixel_size = .005
		label.modulate = Color("fff1b2")
		add_child(label)
		labels.append(label)
		model(label,QuadMesh.new(),plaque,Vector3.ZERO).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i in [5,13,18,19]:
			continue
		if i >= 21:
			# The survey stakes still carry the keeper's amber tags.
			stem(brass,[p,p+Vector3.UP*1.68],[.09,.045])
			for k in 3:
				pearl(gold,p+Vector3.UP*(1.+k*.23),Vector3(.52,.115,.52))
			arc(brass,p+Vector3.UP*1.32,.55,.04,PI*.5)
			continue
		if i >= 14 and i < 18:
			arc(brass,p+Vector3.UP*1.22,1.05,.1,PI*.5)
			for j in 2:
				stars.append(model(self,sphere,ice,p+Vector3.UP*(.69+j*.76),Vector3.ONE*.45))
			for j in 10:
				var a := TAU*j/10
				var d := Vector3(cos(a),sin(a),0)
				var pivot := p+Vector3.UP*1.22
				stem(gold if i%2 == 0 else ice,[pivot+d*.97,pivot+d*1.28],[.06,.014])
			continue
		if i in [10,11,12]:
			for j in 3:
				arc(brass if j < 2 else ice,p+Vector3.UP*1.62,.66+j*.18,.064,PI*(.5+j*.14))
			pearl(ice,p+Vector3.UP*1.62,Vector3.ONE*.68)
			continue
		if i == 20:
			arc(ice,p+Vector3.UP*.18,2.35,.1)
			continue
		flower(i)
		if i == 0:
			nest()
		if i in [6,7,8,9]:
			var bud := Node3D.new()
			add_child(bud)
			buds.append(bud)
			model(bud,hoop,brass,Vector3.ZERO,Vector3.ONE*.76)
			model(bud,sphere,nectar,Vector3.ZERO,Vector3(.44,.23,.44))
	flush()
	plumage.shader = preload("res://grove_sunling.gdshader")
	guide = animal(.86,Color("ffec74"))
	# The lamp lights the nearby leaves. Keep it off its own wings.
	guide.layers = 2
	guide_light.light_cull_mask = 1
	heart.light_cull_mask = 1
	guide.add_child(guide_light)
	guide.add_child(whistle)
	whistle.stream = sunling_call()
	whistle.unit_size = 12.
	whistle.volume_db = -11
	guide_light.omni_range = 5
	guide_light.light_color = Color("ffb556")
	guide_light.light_energy = 2.
	for i in 10:
		animal(rng.randf_range(.85,1.74),Color("ff6381") if i%3 else Color("5bffed"))
	add_child(cove)
	cove.build(self,sunling,plumage)
	beam = model(self,sphere,gold,Vector3.ZERO)
	lock = model(self,hoop,milk,Vector3.ZERO)
	update(0.,data.checkpoint())

# Backlit membranes open around the same curled sleeper that answers a gift.
func nest() -> void:
	# Batch this flower separately so a camera inside it can see out.
	add_child(cradle)
	flush(true,cradle)
	var shell := ShaderMaterial.new()
	shell.shader = preload("res://grove_amber.gdshader")
	shell.set_shader_parameter("grain",grain)
	var oval := SphereMesh.new()
	oval.radial_segments = 40
	oval.rings = 20
	for side in [-1,1]:
		var mat := shell.duplicate() as ShaderMaterial
		mat.set_shader_parameter("side",side)
		# Render both inner walls before either outer wall, even mid-split.
		var lining := mat.duplicate() as ShaderMaterial
		lining.set_shader_parameter("interior",true)
		lining.render_priority = -2
		mat.next_pass = lining
		var half := model(cradle,oval,mat,center(0,1.),Vector3(1.19,1.62,1.19))
		half.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eggs.append(half)
	cradle.add_child(sleeper)
	sleeper.position = center(0,1.)
	# The folded wings expose only the narrow luminous edges.
	model(sleeper,oval,shade,Vector3(-.09,.08,.08),Vector3(.53,.46,.48))
	var iris := dye("49dfbd",.41)
	var pupil := dye("030918")
	pupil.roughness = .17
	for side in [-1,1]:
		var eye := Vector3(-.17,.11,.08+.23*side)
		model(sleeper,oval,iris,eye,Vector3(.165,.169,.082))
		model(sleeper,oval,pupil,eye+Vector3.BACK*.03*side,Vector3(.119,.14,.059))
		model(sleeper,sphere,milk,eye+Vector3(-.019,.028,.089*side),Vector3.ONE*.033)
		model(sleeper,sphere,iris,eye+Vector3(.029,-.031,.071*side),Vector3.ONE*.014)
		for j in 6:
			var root := Vector3(-.067,.02,.08+.132*side)
			var bend := Vector3(.15+j*.03,.23-j*.087,.08+.136*side)
			var tip := Vector3(.14+.066*j,.43-j*.143,.08+.027*side)
			spline(hull,[root,bend,tip],[.082,.096,.003],.51)
			spline(iris,[root,bend+Vector3.BACK*.086*side,tip],[.006,.011,.002],1.,5)
			pearl(milk,bend+Vector3.BACK*.086*side,Vector3.ONE*.024)
		spline(shade,[Vector3(.16,.02,.08),Vector3(.2,-.23,.08),Vector3(-.09,-.29,.08+.074*side),Vector3(-.32,-.2,.08+.092*side)],[.14,.092,.053,.009])
		pearl(gold,Vector3(-.32,-.2,.08+.092*side),Vector3.ONE*.044)
	flush(false,sleeper)
	add_child(heart)
	heart.position = center(0,1.13)
	heart.light_color = Color("ff9a45")
	heart.omni_range = 3.2

func hatch(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	cradle.visible = not camera or camera.global_position.distance_to(center(0,1.)) > 1.25
	var open := float(stage > 0)
	split = move_toward(split,open,1. if delta == 0 else delta*1.75)
	sleeper.visible = stage == 0
	sleeper.scale = Vector3.ONE*(1.+.04*sin(time*3.))
	sleeper.rotation.z = .13*sin(time*1.8)
	heart.light_energy = (2.4+.31*sin(5.*time))*(1.-split)
	for j in 2:
		var side := j*2-1
		var half := eggs[j]
		half.position = center(0,1.-.72*split)+Vector3.RIGHT*side*.53*split
		half.rotation.z = -side*split*1.58
		half.scale = Vector3(1.19,1.62,1.19)*(1.-.48*split)
		if previous.is_empty() or previous[2] != data.fed:
			half.material_override.set_shader_parameter("warmth",float((data.fed >> j) & 1))

func animal(size: float, tint: Color) -> MeshInstance3D:
	var fish := model(self,sunling,plumage,Vector3.ZERO,Vector3.ONE*size)
	fish.set_instance_shader_parameter("tint",tint)
	fish.extra_cull_margin = 1.5
	sky_fish.append(fish)
	return fish

func fauna(delta: float) -> void:
	for i in sky_fish.size():
		var fish := sky_fish[i]
		fish.set_instance_shader_parameter("phase",time*(4.1 if i else 7.)+i)
		if i:
			var a := i*2.31+time*.18
			fish.position = Vector3(19*sin(a),7.9+1.3*sin(a*3),-10*i+12*cos(a))
			fish.rotation = Vector3(.12*cos(a*3),atan2(-19*cos(a),12*sin(a)),.19*sin(a))
	guide.visible = stage > 0
	if stage == 0:
		guide.position = center(0,1.)
		target = guide.position
		return
	var to := center(5,2.1)
	if stage == 1 and data.flights:
		to = center(6+Grove.ROUTE[data.flights-1],2.65)
	if stage == 2:
		to = center(9,2.85) if time < landing else center(13,2.3)
	if stage == 3:
		to = center(20,2.1)
	if target != to:
		origin = guide.position
		target = to
		travel = 1. if delta == 0 else 0.
		if delta > 0 and guide.visible:
			whistle.play()
	travel = minf(1.,travel+delta*.32)
	var bob := Vector3(.64*sin(time),.22*sin(time*2),.57*cos(time))
	guide.position = origin.lerp(target,smoothstep(0,1,travel))+Vector3.UP*5*sin(PI*travel)+bob*travel
	guide.rotation.y = -time if travel == 1 else atan2(origin.x-target.x,origin.z-target.z)

func update(delta: float, players: PackedVector2Array) -> void:
	time += delta
	if stage != data.stage:
		if stage == 1 and data.stage == 2:
			landing = time+4.
		stage = data.stage
		hint = -1
		until = 0
		say(INTRO[stage])
	elif not previous.is_empty():
		if previous[3] != data.misses:
			say("The shell falls quiet. That offering didn't match the call.")
		elif previous[2] != data.fed:
			say("A tiny heartbeat answers. Half the shell is warm.")
		elif previous[4] != data.flights:
			hint = -1
			until = 0
			say("A root unfurls towards the next lens. She wants to go higher.")
		elif previous[21] != data.page:
			until = 0
			say(JOURNAL[data.reading])
	hatch(delta)
	previous = data.snapshot()
	if data.victory and not finale:
		finale = true
		say("IRI   /   If you can hear this, keep your hands off the teeth. One of them just turned.",18)
	for i in runners.size():
		var bridge := runners[i]
		var growing := data.grown(Grove.LINKS[i])
		if growing and not bridge.visible:
			bridge.position.y = -4.
		bridge.visible = growing
		bridge.position.y = move_toward(bridge.position.y,0,delta*4.)
	for j in 4:
		var y := 1.12+.63*data.bloom[j]
		buds[j].position = buds[j].position.lerp(center(6+j,y),1. if delta == 0 else 1.-exp(-6*delta))
		for k in 2:
			var star := stars[j*2+k]
			var lit := data.sap[j] > k and (role != j%2 or stage == 3)
			star.material_override = milk if lit else hull
	var station := -1
	if stage == 1 and data.flights:
		for i in (range(6,10) if role == 0 else [10+data.flights]):
			if players[role].distance_to(Grove.CENTERS[i]) <= 5.:
				station = i
				break
	for n in dials.size():
		var disc := dials[n]
		disc.visible = station >= 0
		if disc.visible:
			disc.position = at(Grove.dial(station,n),.15)
			disc.material_override = milk if data.setting(role,players[role]) == n else gold
	beam.visible = stage == 1
	lock.visible = stage == 1 and data.charge > 0
	if stage == 1:
		var a := center(10+data.flights,1.62)
		var b := buds[data.aim].position
		beam.position = (a+b)*.5
		beam.scale = Vector3(.083,.083,a.distance_to(b))
		beam.look_at(b)
		lock.position = b
		lock.scale = Vector3.ONE*(1.63-data.charge/float(Grove.HOLD))
	for i in labels.size():
		var label := labels[i]
		var distance := players[role].distance_to(Grove.CENTERS[i])
		var words := title(i)
		if label.text != words:
			label.text = words
			var plate: QuadMesh = label.get_child(0).mesh
			var width := ThemeDB.fallback_font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,label.font_size).x
			plate.size = Vector2(width+52.,65.)*label.pixel_size
		label.visible = distance > Grove.REACH and distance < 33. and not words.is_empty()
		if i == 0 and distance < Grove.RADII[0] and time < maxf(line_end,until):
			label.hide()
		if label.visible:
			label.scale = Vector3.ONE*clampf(distance*.162,1.,3.6)
	fauna(delta)
	cove.update(delta,players)

func title(i: int) -> String:
	if i == Grove.COVE:
		return ""
	if i >= 21:
		return "Field note" if not (data.records & (1 << (i-21))) else ""
	if stage == 0:
		if i == 0:
			return "The call"
		if i >= 1 and i <= 4:
			return Grove.FLOWERS[i-1]
	if stage == 1:
		if i >= 6 and i <= 9:
			return Grove.PERCH[i-6]
		if i == 10+data.flights:
			return "Sun lens"
	if stage == 2 and i >= 14 and i <= 17:
		return Grove.VALVES[i-14]+("  ·  turn" if i%2 == role else "  ·  %d/2" % data.sap[i-14])
	if stage == 3 and not data.victory and i in [18,19,20]:
		return "Descent" if i == 20 else "Down"
	return ""

func defer_intro(delta: float) -> void:
	line_end += delta
	if intro_end > 0.:
		intro_end += delta

func say(text: String, seconds := 9) -> void:
	line = text
	line_end = maxf(time,intro_end)+seconds

func request_hint() -> void:
	hint = mini(hint+1,2)
	until = time+14

func clue() -> String:
	if hint == 0:
		return ["Why do you hear different things from the egg?", "Follow the beam. Compare the wind with the sonar.", "Watch two gauges when your companion turns a wheel.", "Follow the new root from Ice."][stage]
	if hint == 1:
		if stage == 1 and data.flights:
			return "Share the perch and height. Stand in the matching rings together until the human can whistle."
		return ["Share what the egg needs. Only your partner can identify it in the flowers.", "Tell each other the perch and height. Tune the flower and lens, then both stay close.", "Each turn raises this vessel and the next one clockwise. Full wraps to empty.", "The descent needs both of you inside the luminous ring."][stage]
	var goal := data.goal(role)
	match stage:
		0:
			if data.fed & (1 << role):
				return "Your gift was accepted. Help your companion find "+Grove.FLOWERS[Grove.SOURCE[1-role]-1]+"."
			return "Offer your sample at the egg." if goal == 0 else "Collect a sample at "+title(goal)+" and bring it to the egg."
		1:
			if data.flights:
				var perch: String = Grove.PERCH[Grove.ROUTE[data.flights]]
				return "Human at %s in the %s ring. Robot in the %s ring at the lens. Hold until the human whistles." % [perch,Grove.HEIGHTS[Grove.LIFT[data.flights]],perch]
			return "Human at %s, raise to %s. Robot at the sun lens, aim at %s. Hold, then whistle." % [Grove.PERCH[Grove.ROUTE[data.flights]],Grove.HEIGHTS[Grove.LIFT[data.flights]],Grove.PERCH[Grove.ROUTE[data.flights]]]
		2:
			if goal == 13:
				return "Wait here and read the gauges to your companion."
			return "Turn %s %d more time(s)." % [Grove.VALVES[goal-14],data.turns()[goal-14]]
	return "Walk down to the great brass wheel together."

func caption() -> String:
	if time < until and hint >= 0:
		return "HINT   /   "+clue()
	if time < intro_end:
		return INTRO[0]
	return line if time < line_end else ""

func prompt(players: PackedVector2Array, key: String) -> String:
	var i := data.site(players[role])
	var use := "[ %s ]  " % key
	if i >= 21:
		return use+"Read Iri’s field note"
	match data.stage:
		0:
			var need := "The egg needs 4 beats" if role == 0 else "The egg needs honey"
			if i in [1,2,3,4]:
				var trait_name: String = Grove.SCENTS[i-1] if role == 0 else "%d beats" % Grove.BEATS[i-1]
				var action := "Gift accepted" if data.fed & (1 << role) else use+("Take nectar" if role == 0 else "Record song")
				return "%s   ·   %s   ·   %s" % [Grove.FLOWERS[i-1],trait_name,action]
			if data.fed & (1 << role):
				return "Gift accepted   ·   "+need
			if data.sample[role]:
				return (use+"Offer " if i == 0 else "Carrying  ·  ")+Grove.FLOWERS[data.sample[role]-1]+"   ·   "+need
			return need+"   ·   "+("Find the right nectar" if role == 0 else "Find the right song")
		1:
			if data.charge == Grove.HOLD and data.aligned(players):
				return use+"Whistle to the sunling" if role == 0 else "Keep the light steady   ·   Ask for a whistle"
			if data.charge:
				return "Hold still   ·   She’s about to leap"
			if data.flights and data.setting(role,players[role]) >= 0:
				var setting := data.setting(role,players[role])
				if role == 0:
					return "Wind towards "+Grove.PERCH[Grove.ROUTE[data.flights]]+"   ·   Holding "+Grove.HEIGHTS[setting]+" at "+Grove.PERCH[i-6]
				return "Sonar  ·  "+Grove.HEIGHTS[Grove.LIFT[data.flights]]+"   ·   Holding light on "+Grove.PERCH[setting]
			if role == 0:
				var wind: String = "Wind towards "+Grove.PERCH[Grove.ROUTE[data.flights]]
				if i >= 6 and i <= 9:
					if data.flights:
						return wind+"   ·   Stand in the height ring your partner calls"
					return wind+"   ·   "+Grove.HEIGHTS[data.bloom[i-6]]+"   ·   "+use+"Lift petals"
				return wind+"   ·   Find the perch"
			var sonar: String = "Sonar  ·  "+Grove.HEIGHTS[Grove.LIFT[data.flights]]
			if i == 10+data.flights:
				if data.flights:
					return sonar+"   ·   Stand in the perch ring your partner calls"
				return sonar+"   ·   Aimed at "+Grove.PERCH[data.aim]+"   ·   "+use+"Turn lens"
			return sonar+"   ·   Find the sun lens"
		2:
			var gauges := "Fill all four"
			for j in [1-role,3-role]:
				gauges += "   ·   %s %d/2" % [Grove.VALVES[j],data.sap[j]]
			if i >= 14 and i <= 17 and i%2 == role:
				return use+"Turn "+Grove.VALVES[i-14]+"   ·   "+gauges
			return gauges
	return "The descent begins" if data.victory else "Descend together to the wheel"


func sunling_call() -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 24000
	var samples := PackedByteArray()
	samples.resize(48000)
	var phase := 0.
	for i in 24000:
		var t := i/24000.
		var sweep := smoothstep(.08,.41,t)-.47*smoothstep(.58,.87,t)
		phase += TAU*(586+430*sweep+7*sin(37*t))/24000.
		var volume := sin(PI*t)*(.69+.28*cos(18*t))
		samples.encode_s16(i*2,int(14600*volume*(sin(phase)+.23*sin(2.02*phase))))
	clip.data = samples
	return clip
