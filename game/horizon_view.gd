extends Node3D

const Body = preload("res://body.gd")
const Patina = preload("res://patina.gd")

const Crossing = preload("res://horizon.gd")
const AMBER := Color("ffad54")
const JADE := Color("4dfadd")
const RED := Color("ff4365")
const PEARL := Color("ffeac0")
const DEEP := Color("113346")
const GOLD := Color("b6763c")
const TEAL := Color("156775")
const NAMES := ["Human","Robot"]
const COLORS := [AMBER,JADE]
var p: Crossing
var role: int
var clock := 0.0
var home_ticks := 0.
var post_labels: Array[Label3D] = []
var rim: Array[MeshInstance3D] = []
var marks: Array[Label3D] = []
var core := Node3D.new()
var shutters: Array[Node3D] = []
var shoal: Array[Node3D] = []
var target: MeshInstance3D
var lens: MeshInstance3D
var curtain: Node3D
var thread: MeshInstance3D
var sunrise: ShaderMaterial
var beam: DirectionalLight3D
var down: MeshInstance3D
var stage := -1
var old_cycle := 0
var last_hit := 0
var hint := -1
var hint_time := 0.0
var text := ""
var text_time := 0.0
var note := -1
var ending := -1
var materials := {}
var orb := SphereMesh.new()
var box := BoxMesh.new()

func shape(parent: Node3D, mesh: Mesh, pos: Vector3, size: Vector3, color: Color, power := 0.0) -> MeshInstance3D:
	var key := Vector4(color.r,color.g,color.b,power)
	if not materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.metallic = 0.36
		mat.roughness = 0.48
		if power == 0:
			Patina.apply(mat, Patina.BRONZE if color.r > color.b else Patina.CERAMIC)
		mat.emission_enabled = power > 0
		mat.emission = color
		mat.emission_energy_multiplier = power
		materials[key] = mat
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = materials[key]
	node.scale = size
	node.position = pos
	parent.add_child(node)
	return node

func ring(parent: Node3D, pos: Vector3, radius: float, width: float, color: Color, power := 0.0) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.outer_radius = radius
	mesh.inner_radius = radius - width
	mesh.rings = 80
	mesh.ring_segments = 8
	return shape(parent,mesh,pos,Vector3.ONE,color,power)

func label(pos: Vector3, color: Color) -> Label3D:
	var signpost := Label3D.new()
	signpost.font_size = 36
	signpost.pixel_size = 0.011
	signpost.outline_size = 9
	signpost.modulate = color
	signpost.position = pos
	signpost.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	signpost.no_depth_test = true
	add_child(signpost)
	return signpost

func at(pos: Vector2, h: float) -> Vector3:
	return Vector3(pos.x,h,pos.y)

func build(state: Crossing, player: int) -> void:
	p = state
	old_cycle = p.cycle
	last_hit = p.shield
	role = player
	orb.radial_segments = 20
	orb.rings = 10
	_sky()
	_basin()
	_sentinel()
	for i in 4:
		var loc: Vector2 = p.POSTS[i]
		ring(self,at(loc,0.02),1.34,0.09,COLORS[i%2],1.4)
		post_labels.append(label(at(loc,1.85),COLORS[i%2]))
		var wind: Vector2 = p.POINTS[i]
		rim.append(ring(self,at(wind,0.05),2.26,0.15,PEARL,1.3))
		marks.append(label(at(wind*1.15,2.75),PEARL))
	down = ring(self,Vector3.ZERO,1.1,0.16,RED,3)
	target = ring(self,Vector3.ZERO,3.3,0.14,RED,4)
	thread = shape(self,box,Vector3.ZERO,Vector3.ONE,RED,2.5)
	for i in 3:
		shoal.append(_singer(1.0-i*.23))

func _sky() -> void:
	var shader := Shader.new()
	shader.code = """
	shader_type sky;
	uniform float morning = 0.;
	void sky(){
		vec3 d=EYEDIR;
		float h=max(0.,d.y);
		float f=exp(-h*4.);
		vec3 col = mix(vec3(.009,.016,.073),vec3(.048,.29,.37),f);
		vec2 uv=d.xz/(h+.12);
		float band=sin(uv.x*2.3+uv.y*1.7+sin(uv.y*2.));
		col+=vec3(.08,.4,.33)*smoothstep(.28,.98,band)*exp(-abs(h-.45)*5.);
		vec2 seed=floor(uv*130.);
		float star=fract(sin(dot(seed,vec2(11.3,49.1)))*4382.);
		col+=vec3(1.6)*step(.9985,star)*smoothstep(.05,.4,h);
		col=mix(col,mix(vec3(.055,.38,.67),vec3(1.,.48,.23),f),morning);
		float r=distance(d,normalize(vec3(.38,.36,-1.)));
		col+=vec3(1.,.64,.47)*exp(-r*6.);
		col=mix(col,vec3(1.6,1.05,.76),1.-smoothstep(.117,.119,r));
		COLOR=col;
	}"""
	sunrise = ShaderMaterial.new()
	sunrise.shader = shader
	var env := Environment.new()
	env.sky = Sky.new()
	env.sky.sky_material = sunrise
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("9cd3eb")
	env.ambient_light_energy = .5
	env.glow_enabled = true
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_density = .0025
	env.fog_light_color = Color("66849f")
	env.fog_sky_affect = .04
	var sky := WorldEnvironment.new()
	sky.environment = env
	add_child(sky)
	beam = DirectionalLight3D.new()
	beam.light_color = Color("ffce9d")
	beam.rotation_degrees = Vector3(-26,155,0)
	beam.shadow_enabled = true
	add_child(beam)
	var water := PlaneMesh.new()
	water.size = Vector2.ONE*800
	var sea := shape(self,water,Vector3.DOWN*1.4,Vector3.ONE,TEAL)
	var surf := ShaderMaterial.new()
	surf.shader = Shader.new()
	surf.shader.code = """
	shader_type spatial;
	varying vec3 world;
	void vertex(){
		VERTEX.y+=.15*sin(VERTEX.x*.37+TIME)*sin(VERTEX.z*.66+.8*TIME);
		world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	}
	void fragment(){
		float a=sin(world.z*4.+TIME+sin(.6*world.x+TIME));
		float b=sin(8.*world.z+.9*TIME+sin(world.x*2.-TIME));
		float crest=smoothstep(1.42,2.,a+b);
		vec3 v=normalize(world-CAMERA_POSITION_WORLD);
		ALBEDO=vec3(.005,.085,.125);
		EMISSION=vec3(.02,.21,.23)*crest+vec3(.84,.5,.35)*exp(-abs(v.x+.38*v.z)*7.)*(.16+crest);
		ROUGHNESS=.36;
	}"""
	sea.material_override = surf

func _basin() -> void:
	var floor_mesh := CylinderMesh.new()
	floor_mesh.radial_segments = 96
	shape(self,floor_mesh,Vector3.DOWN,Vector3(26,1,26),DEEP)
	for r in [2.6,3.0,7.2,7.4,12.55,12.88]:
		ring(self,Vector3.ZERO,r,.066,GOLD,.55)
	for i in 64:
		var a := TAU*i/64
		var q := shape(self,box,Vector3(sin(a),0,cos(a))*12.1,Vector3(.085,.04,.55 if i%4==0 else .22),PEARL,1.2)
		q.rotation.y = a
	for i in 32:
		var a := TAU*i/32
		var pos := Vector3(sin(a),0,cos(a))*(35+9*cos(a*7))
		if pos.z < -9 and absf(pos.x)<15:
			continue
		var rib := shape(self,orb,pos-Vector3.UP*3,Vector3(6,19+11*cos(5*a),4),TEAL)
		rib.rotation.z = -.36*sin(a)
		shape(self,orb,pos+Vector3.UP*(5+4*cos(5*a)),Vector3(1.2,2.5,1.2),JADE,1.3)
	curtain = Node3D.new()
	add_child(curtain)
	for i in range(-18,19):
		shape(curtain,box,Vector3(3*i,12,-34),Vector3(.085,37,.085),JADE,2.4)
	for i in [-1,1]:
		shape(self,orb,Vector3(23*i,2,-32),Vector3(6,51,7),GOLD)
		ring(self,Vector3(23*i,20,-32),4,.38,PEARL,2.2).rotation.x = 1.57

func _sentinel() -> void:
	add_child(core)
	lens = shape(core,orb,Vector3.ZERO,Vector3(3,3,2.2),RED,3.0)
	for i in 4:
		ring(core,Vector3.ZERO,2.1+i*.55,.18,GOLD,1.1).rotation.x = 1.57
		var sector := Node3D.new()
		core.add_child(sector)
		shutters.append(sector)
		for j in 5:
			var a := j*.27
			var vane := shape(sector,orb,Vector3(sin(a),cos(a),0)*4.2,Vector3(.9,4.4-.45*j,.84),PEARL)
			vane.rotation.z = -a+.4
			shape(sector,orb,vane.position+Vector3.BACK*.5,Vector3(.28,.28,.28),RED,3)
	core.position = Vector3(0,7,-19)

func _singer(size: float) -> Node3D:
	var body := Node3D.new()
	add_child(body)
	body.scale = Vector3.ONE*size
	shape(body,orb,Vector3.ZERO,Vector3(34,10,12),TEAL)
	shape(body,orb,Vector3(9,-1.9,0),Vector3(17,6.8,10.5),PEARL)
	for i in 13:
		var a := i/12.0
		shape(body,orb,Vector3(13-26*a,4*sin(PI*a),0),Vector3(1.6,3+7*sin(PI*a),2.7),DEEP).rotation.z = .47
		shape(body,orb,Vector3(12-24*a,1,5.6*sin(PI*a)+.44),Vector3(.54,.38,.62),JADE,3)
	for s in [-1,1]:
		shape(body,orb,Vector3(11,0,4.3*s),Vector3(1.7,1.7,1.7),DEEP)
		shape(body,orb,Vector3(11.3,0,4.82*s),Vector3(.96,.96,.96),AMBER,2)
		shape(body,orb,Vector3(1,-2,9*s),Vector3(5,1.2,13),TEAL).rotation.y = -.54*s
		shape(body,orb,Vector3(-17,0,3*s),Vector3(5,1.2,11),TEAL).rotation.y = -.86*s
	return body

func say(words: String, seconds := 8.0) -> void:
	text = words
	text_time = clock+seconds

func update(delta: float, players: PackedVector2Array) -> void:
	clock += delta
	if stage != p.stage:
		stage = p.stage
		hint = -1
		hint_time = 0
		say([
			"IRI    /    If you can hear me, keep her facing the sunrise. We’re on the other side.",
			"CURRENT MAP    /    Your instrument reads the bearing of your companion.",
			"The warden follows one of you. Let it break its own seals.",
			"IRI    /    There’s one last thing. She won’t cross alone. Will you sing with her?"
		][stage])
	home_ticks = Body.countup(home_ticks,p.home,delta)
	var dawn := smoothstep(0.0,1150.0,home_ticks)
	if p.stage == 3:
		sunrise.set_shader_parameter("morning",dawn)
	beam.light_energy = .78+dawn
	curtain.position.y = -34*smoothstep(0.0,500.0,home_ticks)
	core.position.y = 7+.44*sin(clock)-18*smoothstep(0.,3.,float(p.ticks)/60.)*float(stage==3)
	core.visible = stage != 3
	for j in 4:
		shutters[j].rotation.z = j*PI/2+clock*(.21 if stage==2 else .066)
		shutters[j].visible = j >= p.shield
		post_labels[j].visible = stage == 0
		if stage == 0:
			var own := j%2 == role
			var heading: String = p.WINDS[p.dials[j] if own else p.TARGET[j]]
			var title: String = ["Lily","Kite","Iris","Shell"][j]
			post_labels[j].text = title+"\n"+("Dial  " if own else "Need  ")+heading
		var color := PEARL
		var word: String = p.WINDS[j]
		if stage == 1 and j == p.track(1-role):
			color = COLORS[1-role]
			word += "\n" + NAMES[1-role]
		if stage == 2:
			if j == p.vulnerable():
				color = RED
				word += "\nDraw fire"
			if j == (p.vulnerable()+2)%4:
				color = JADE
				word += "\nGround"
		marks[j].text = word
		marks[j].modulate = color
		marks[j].visible = stage < 3
		if not rim[j].has_meta("own"):
			rim[j].material_override = rim[j].material_override.duplicate()
			rim[j].set_meta("own",true)
		rim[j].material_override.emission = color
		rim[j].position.y = 0.06+(.045*sin(clock*4) if color != PEARL else 0.0)
	var lure := p.bait()
	down.visible = p.health[1-role] == 0
	down.position = at(players[1-role],.08)
	target.visible = stage == 2 and p.pulse >= p.PAUSE
	thread.visible = stage == 2
	if stage == 2:
		var destination: Vector2 = p.impact[lure] if target.visible else players[lure]
		target.position = at(destination,.08)
		var end := at(destination,.35)
		thread.position = core.position.lerp(end,.5)
		thread.look_at(end)
		thread.scale = Vector3(.09,.09,core.position.distance_to(end))
		if p.cycle != old_cycle:
			if p.shield > last_hit:
				say("A seal has broken. Exchange roles.",3)
			else:
				say("Stand inside the red circle until the beam stops following. Then move clear.",4)
			last_hit = p.shield
			old_cycle = p.cycle
	for j in 3:
		var whale := shoal[j]
		var t := clock*.24+j*2
		whale.position = Vector3(-26+26*j+sin(t)*3, -5+cos(t)*2+10*dawn,-89-14*j+47*dawn)
		whale.rotation = Vector3(.16*sin(t),.16*cos(t)+.35,.09*cos(t*.7))
		if j == 1:
			whale.rotation.y = PI-.22
	if p.song == 6:
		hint_time = 0
	if p.home > 0:
		var beat := int(p.home/330.0)
		if beat != ending:
			ending = beat
			say([
				"Listen.",
				"IRI    /    I used to count the seconds between her calls.",
				"IRI    /    For the first year I called back every time.",
				"IRI    /    Then one morning I heard two answers.",
				"IRI    /    She’d taught the little ones my name.",
				"IRI    /    Look at her now.",
				""
			][beat],5.3)

func request_hint() -> void:
	if p.song == 6:
		return
	hint = mini(hint+1,2)
	hint_time = clock+12

func caption() -> String:
	if clock < hint_time:
		return [
			["Compare the words you see above the four posts.","Each of you sees what the other person needs.","Lily to Dawn, Kite to Land, Iris to Sea, Shell to Dusk."],
			["Talk about what’s lit.","Your light marks the ring where your partner must stand.","Tell your partner to stand at "+p.WINDS[p.track(1-role) if stage==1 else 0]+" and hold your own position."],
			["Let the beam follow you. Your partner can ground it.","The beam stops tracking when the red circle appears.","One player grounds on green. The other lures to red, waits for lock, then runs to the middle."],
			["Head towards the opening.","Stand together at the sea edge.","Take turns pressing Use at the edge closest to the family."]
		][stage][hint]
	if clock < text_time:
		return text
	return ""

func prompt(players: PackedVector2Array, key: String) -> String:
	var here := players[role]
	match stage:
		0:
			var j := p.near_post(here)
			if j>=0 and j%2 == role:
				return "[ %s ]   Turn dial" % key
			return "Align the four dials    ·    Compare your readings"
		1:
			return "Locate your partner’s ring   ·   %d / 4     %s" % [p.pair,"Hold…" if p.held else ""]
		2:
			if p.health[role] <= 0:
				return "Signal lost   ·   Call your partner over"
			if p.health[1-role] <= 0:
				return "[ %s ]   Revive your companion up close" % key
			var action: String = "Hold ground at "+p.WINDS[(p.vulnerable()+2)%4]
			if role == p.bait():
				action = "Draw the beam to "+p.WINDS[p.vulnerable()] if p.pulse < p.PAUSE else "Move clear of the beam!"
			return "Vitality %d    ·    %s    ·    %d / 4 seals" % [p.health[role],action,p.shield]
		_:
			if p.victory:
				return "L E V I A T H A N      /      For the two who found the way together."
			if p.song == 6:
				return ""
			if here.distance_to(p.POINTS[0]) >= 3:
				return "Come to the sea edge together"
			return "[ %s ]    Sing back" % key if role == p.song%2 else "Listen for your companion"
