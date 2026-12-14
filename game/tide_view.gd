extends Node3D

const Patina = preload("res://patina.gd")

const Tide = preload("res://tide.gd")
const COLORS := [Color("ffb14e"),Color("44fff0")]
const TASK := ["Stitch","Clamp"]
const TOOLS := ["Living needle","Magnetic splint"]
const HALL := ["The Bindery","The Choir","The Deep Index","Last Anchorage"]
const INK := "102139"
const JADE := "20616e"
const GOLD := "d78555"
const PEARL := "ffdbac"
const GLOW := "68ffe8"

var data: Tide
var role: int
var clock := 0.0
var rng := RandomNumberGenerator.new()
var box := BoxMesh.new()
var sphere := SphereMesh.new()
var hoop := TorusMesh.new()
var finishes := {}
var batches := {}
var gates: Array[Node3D] = []
var flood: MeshInstance3D
var gear: Array[Node3D] = []
var ports: Array = []
var pumps: Array[Label3D] = []
var records: Array[Label3D] = []
var watcher := Node3D.new()
var skiff := Node3D.new()
var family := Node3D.new()
var lock_bars := Node3D.new()
var last_stage := -1
var last_tries := 0
var last_records := 0
var last_count := 0
var last_equipment := 0
var hint := -1
var message := ""
var until := 0.0

func build(state: Tide, player: int) -> void:
	data = state
	role = player
	rng.seed = 50591
	sphere.radial_segments = 12
	sphere.rings = 6
	hoop.rings = 40
	hoop.ring_segments = 6
	hoop.inner_radius = 0.93
	hoop.outer_radius = 1.0
	_ocean()
	_city()
	_walk()
	_station()
	_visions()
	_bake()
	last_tries = data.retries
	last_records = data.records
	last_count = data.count()
	last_equipment = data.equipment
	update(0,data.checkpoint())

func _mat(hex: String, power := 0.0) -> Material:
	var key := hex + str(power)
	if not finishes.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(hex)
		mat.roughness = 0.38
		if power == 0:
			Patina.apply(mat, Patina.BRONZE if mat.albedo_color.r > mat.albedo_color.b else Patina.CERAMIC)
		mat.metallic = 0.35
		if power > 0:
			mat.emission_enabled = true
			mat.emission = Color(hex)
			mat.emission_energy_multiplier = power
		finishes[key] = mat
	return finishes[key]

func _piece(mesh: Mesh, mat: Material, pos: Vector3, size: Vector3, parent: Node3D = self) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = mat
	part.position = pos
	part.scale = size
	parent.add_child(part)
	return part

func _static(mesh: Mesh, mat: Material, pos: Vector3, size: Vector3, rotation_y := 0.0) -> void:
	if not batches.has(mesh):
		batches[mesh] = {}
	if not batches[mesh].has(mat):
		batches[mesh][mat] = []
	batches[mesh][mat].append(Transform3D(Basis(Vector3.UP,rotation_y).scaled_local(size),pos))

func _bake(parent: Node3D = self) -> void:
	for mesh: Mesh in batches:
		for mat: Material in batches[mesh]:
			var parts: Array = batches[mesh][mat]
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = mesh
			batch.instance_count = parts.size()
			for i in parts.size():
				batch.set_instance_transform(i,parts[i])
			var inst := MultiMeshInstance3D.new()
			inst.multimesh = batch
			inst.material_override = mat
			parent.add_child(inst)
	batches.clear()

func _label(pos: Vector3, words: String, color: Color, parent: Node3D = self) -> Label3D:
	var sign := Label3D.new()
	sign.text = words
	sign.modulate = color
	sign.position = pos
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.font_size = 40
	sign.pixel_size = 0.011
	sign.outline_size = 12
	sign.visibility_range_end = 41
	parent.add_child(sign)
	return sign

func _point(pos: Vector2, y: float) -> Vector3:
	return Vector3(pos.x,y,pos.y)

func _light(pos: Vector3, color: Color, radius: float, energy: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.omni_range = radius
	light.light_energy = energy
	add_child(light)

func _ocean() -> void:
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color("175272")
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color("a0dbf9")
	air.ambient_light_energy = 0.66
	air.fog_enabled = true
	air.fog_density = 0.016
	air.fog_light_color = Color("32789a")
	air.tonemap_mode = Environment.TONE_MAPPER_ACES
	air.glow_enabled = true
	air.glow_intensity = 0.62
	var world := WorldEnvironment.new()
	world.environment = air
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52,45,0)
	sun.light_color = Color("b8e9ff")
	sun.light_energy = 1.12
	add_child(sun)
	var membrane := ShaderMaterial.new()
	membrane.shader = Shader.new()
	membrane.shader.code = """
	shader_type spatial;
	render_mode cull_disabled, unshaded;
	varying vec2 p;
	void vertex(){
		p = VERTEX.xz;
		VERTEX.y += 1.55*sin(.22*p.x+.35*TIME)+1.7*sin(.14*p.y+.5*TIME);
	}
	void fragment(){
		vec2 uv = p*.31;
		float t = TIME*.31;
		uv += .45*sin(uv.yx*1.7+t)+.13*cos(uv*4.-t);
		float a = sin(uv.x+t)+cos(uv.y-t)+.48*sin(uv.x+uv.y+t);
		float vein = exp(-14.*abs(a));
		float cells = pow(abs(sin(uv.x*4.+a)*cos(uv.y*4.-a)),6.);
		vec3 body = mix(vec3(.012,.055,.16),vec3(.015,.65,.73),smoothstep(-1.8,2.,a));
		ALBEDO = body + vein*vec3(.68,1.9,1.65) + cells*vec3(.06,.21,.26);
	}"""
	var roof := PlaneMesh.new()
	roof.size = Vector2(245,370)
	roof.subdivide_depth = 120
	roof.subdivide_width = 80
	_piece(roof,membrane,Vector3(0,23,-80),Vector3.ONE)
	var sea := ShaderMaterial.new()
	sea.shader = Shader.new()
	sea.shader.code = """
	shader_type spatial;
	render_mode unshaded, cull_disabled;
	varying vec3 p;
	void vertex(){
		p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
		VERTEX.y += .039*sin(p.x*2.1+p.z+TIME*3.)+.05*cos(p.z*1.7-TIME*1.8);
	}
	void fragment(){
		float t = TIME*1.7;
		float a = sin(p.z*4.+sin(p.x*2.+t)+t);
		float b = cos(p.x*3.+a+sin(p.z*4.-t));
		float c = sin(p.z*11.+b*2.+a-t);
		float rim = pow(1.-abs(normalize(p-CAMERA_POSITION_WORLD).y),4.);
		vec3 deep = mix(vec3(.002,.06,.14),vec3(.03,.41,.52),.42+.21*a+.16*c);
		ALBEDO = deep + vec3(.25,.68,.71)*(rim*.46+smoothstep(1.9,2.9,a+b+c));
		ALPHA = .79+.19*rim;
	}"""
	var plane := PlaneMesh.new()
	plane.size = Vector2(215,345)
	plane.subdivide_width = 125
	plane.subdivide_depth = 190
	_piece(plane,sea,Vector3(0,-2.1,-82),Vector3.ONE)
	var pool := PlaneMesh.new()
	pool.size = Vector2(26,31)
	pool.subdivide_width = 56
	pool.subdivide_depth = 62
	flood = _piece(pool,sea,Vector3.ZERO,Vector3.ONE)

# Each tower holds a stack of circular reading rooms under a fluted crown.
func _city() -> void:
	for side in [-1,1]:
		for row in 3:
			for i in 16:
				var p := Vector3(side*(21+row*17+rng.randf_range(-2,4)),0,12-i*14+rng.randf_range(-4,4))
				var r := rng.randf_range(2.3,5.4)
				var h := rng.randf_range(3,17)
				_static(sphere,_mat(INK),p+Vector3.UP*(h*.5-3),Vector3(r*1.65,h+10,r*1.65))
				for j in range(0,int(h)+1,3):
					var center := p+Vector3.UP*j
					_static(sphere,_mat(JADE),center,Vector3(r*2,.94,r*2))
					_static(hoop,_mat(GOLD),center,Vector3(r,1.1,r))
					for k in 14:
						var a := TAU*k/14+j*.17
						var w := center+Vector3(sin(a)*r*.76,.83,cos(a)*r*.76)
						_static(box,_mat(PEARL if (k+i)%4 else GLOW,1.25),w,Vector3(.27,1.16,.26),a)
				for k in 9:
					var a := TAU*k/9
					var tip := p+Vector3(sin(a)*r*.62,h,cos(a)*r*.62)
					_static(sphere,_mat(GOLD),tip,Vector3(.38,5+2*sin(a),.38))
					_static(sphere,_mat("ff9166",2),tip+Vector3.UP*(2.4+sin(a)),Vector3.ONE*.36)
		# Bioluminescent polyp banks spill between the buildings.
		for i in 180:
			var p := Vector3(side*rng.randf_range(13.7,17.4),-1,rng.randf_range(-182,10))
			var h := rng.randf_range(1.2,5)
			_static(sphere,_mat("287986"),p,Vector3(.44,h*2,.44))
			_static(sphere,_mat("f07477",.7),p+Vector3.UP*h,Vector3(.66,1.13,.66))
			_static(hoop,_mat(PEARL,1.2),p+Vector3.UP*h,Vector3(.49,1,.49))

func _walk() -> void:
	_static(box,_mat(INK),Vector3(0,-1.22,-83),Vector3(26,2.3,180))
	for i in 45:
		var z := 5-i*4
		for j in 7:
			_static(box,_mat("275868" if (i+j)%2 else "295261"),Vector3((j-3)*3.7,-.1,z),Vector3(3.65,.2,3.94))
		for side in [-1,1]:
			_static(box,_mat(GOLD),Vector3(side*12.9,.31,z),Vector3(.24,.62,4))
			_static(box,_mat(GLOW,1.3),Vector3(side*12.9,.64,z),Vector3(.1,.04,3.85))
			_static(box,_mat(GOLD),Vector3(side*2,.014,z),Vector3(.12,.02,4))
			_static(box,_mat(PEARL,1),Vector3(side*.32,.02,z),Vector3(.12,.02,.84),-side*.9)
	for i in 4:
		var z := -12-i*48
		_light(Vector3(0,6,z),Color("ff9466"),19,4)
		for j in 3:
			_static(hoop,_mat(GOLD),Vector3(0,.02,z),Vector3(6+j*.45,.8,6+j*.45))
		for k in [-1,1]:
			for side in [-1,1]:
				var foot := Vector3(side*13.55,0,z+k*13)
				_static(sphere,_mat(JADE),foot,Vector3(2,32,2.6))
				_light(foot+Vector3(-side*2,3,0),Color("42eaff"),10,3)
				for j in 7:
					_static(hoop,_mat(GOLD),foot+Vector3.UP*(j*2+1),Vector3(1.3,2,1.52))
			# Whalebone arcade rising through the skin of the ocean.
			for j in 28:
				var a := PI*j/27
				var rib := Vector3(14*cos(a),13+8*sin(a),z+k*13)
				_static(sphere,_mat(PEARL),rib,Vector3(1.84,1.28,1.5))
				if j%3 == 1:
					var drop := 1.5+3*sin(a)*sin(a)
					_static(box,_mat(GOLD),rib-Vector3.UP*drop,Vector3(.07,drop*2,.07))
					_static(sphere,_mat(GLOW,2),rib-Vector3.UP*drop*2,Vector3(.34,1.36,.34))
		if i == 3:
			break
		var gate := Node3D.new()
		add_child(gate)
		gates.append(gate)
		gate.position.z = z-17
		_piece(box,_mat(INK),Vector3(0,1.85,0),Vector3(26,3.7,.45),gate)
		for j in 27:
			var x := j-13
			_piece(sphere,_mat(JADE),Vector3(x,1.9,.26),Vector3(.9,4+cos(x*.6),.38),gate)
		for j in 2:
			_piece(box,_mat(GOLD),Vector3(0,.22+3.25*j,.53),Vector3(26,.13,.08),gate)
		_label(Vector3(0,2,.78),HALL[i+1].to_upper(),Color(PEARL),gate)

# One shared loop, pitched and attenuated independently at each torn seam.
func _hiss() -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.mix_rate = 16000
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = 32000
	var pcm := PackedByteArray()
	pcm.resize(wav.loop_end*2)
	var low := 0.0
	var high := 0.0
	for sample in wav.loop_end:
		var noise := rng.randf_range(-1,1)
		low = lerpf(low,noise,.042)
		high = lerpf(high,noise,.54)
		var gust := .8+.14*sin(sample*TAU*3/wav.loop_end)+.06*sin(sample*TAU*11/wav.loop_end)
		pcm.encode_s16(sample*2,clampi(int((low*2+.48*high)*gust*24000),-32767,32767))
	wav.data = pcm
	return wav

func _station() -> void:
	var hiss := _hiss()
	for i in 2:
		var rack := Node3D.new()
		add_child(rack)
		gear.append(rack)
		rack.position = _point(Tide.TOOLS[i],1.2)
		var tint := _mat(COLORS[i].to_html(false),2)
		_static(hoop,tint,_point(Tide.TOOLS[i],.05),Vector3(1.55,1,1.55))
		_label(Vector3(0,1.05,0),TOOLS[i],COLORS[i],rack)
		if i == 0:
			_piece(sphere,tint,Vector3.ZERO,Vector3(.11,1.44,.11),rack)
			_piece(hoop,tint,Vector3(0,.56,0),Vector3(.17,.75,.28),rack).rotation.x = PI/2
		else:
			for side in [-1,1]:
				_piece(box,tint,Vector3(side*.32,0,0),Vector3(.15,.91,.26),rack)
				_piece(box,tint,Vector3(side*.19,.39,0),Vector3(.3,.13,.26),rack)
			_piece(box,_mat(GOLD),Vector3(0,-.45,0),Vector3(.8,.22,.26),rack)
	for s in 3:
		if s:
			var p := Vector3(0,.06,-12-s*48)
			for j in 4:
				_static(hoop,_mat("b592ff",1.3),p,Vector3(.5+j*.46,1,.5+j*.46))
			var marker := _label(p+Vector3.UP*2,"",Color("e3cfff"))
			marker.no_depth_test = true
			pumps.append(marker)
		for i in Tide.PORTS[s].size():
			var point: Vector2 = Tide.PORTS[s][i]
			var anchor := _point(point,0)
			_static(sphere,_mat(INK),anchor,Vector3(3,.45,3))
			_static(hoop,_mat(GOLD),anchor+Vector3.UP*.1,Vector3(1.65,2,1.65))
			_static(sphere,_mat("c76271"),anchor+Vector3.UP*20,Vector3(4.5,6,4.5))
			var ring := _piece(hoop,_mat(GLOW),anchor+Vector3.UP*.25,Vector3(1.36,1,1.36))
			var stream := Node3D.new()
			add_child(stream)
			stream.position = anchor
			for k in 5:
				var a := k*TAU/5
				var jet := _piece(sphere,_mat("7cf4ff" if k%2 else "299aca",.86),Vector3(.17*sin(a),9,.17*cos(a)),Vector3(.18,19,.21),stream)
				jet.rotation.z = .032*cos(a)
			for k in 13:
				_piece(sphere,_mat("adffff",1.6),Vector3.ZERO,Vector3(.08,.19,.09),stream)
			var tag := _label(anchor+Vector3.UP*2.8,"",Color.WHITE)
			tag.no_depth_test = true
			var audio := AudioStreamPlayer3D.new()
			audio.stream = hiss
			audio.unit_size = 4
			audio.max_distance = 30
			audio.pitch_scale = .85+.07*i
			audio.position = anchor+Vector3.UP
			add_child(audio)
			var grips: Array[MeshInstance3D] = []
			if s == 2:
				for side in 2:
					var pos := _point(Tide.lip(i,side),.25)
					var grip := _piece(hoop,_mat(COLORS[side].to_html(false),2),pos,Vector3.ONE*Tide.GRIP)
					var name_tag := _label(Vector3.UP*.35,["Human","Robot"][side],COLORS[side],grip)
					name_tag.visibility_range_end = 9.
					name_tag.pixel_size = .004
					grips.append(grip)
			ports.append({"grips":grips,"audio":audio,"room":s,"index":i,"ring":ring,"stream":stream,"tag":tag})

func _visions() -> void:
	add_child(watcher)
	_piece(sphere,_mat("070f20"),Vector3(0,0,-2),Vector3(19,8,6),watcher)
	_piece(sphere,_mat("ff8253",1.9),Vector3.ZERO,Vector3(4.8,4.8,2.8),watcher)
	_piece(sphere,_mat("140e24"),Vector3(0,0,1),Vector3(.86,4.4,1.1),watcher)
	for j in 18:
		var a := TAU*j/18
		var lash := _piece(sphere,_mat("141631"),Vector3(3.7*cos(a),3.7*sin(a),0),Vector3(.25,3.3,.25),watcher)
		lash.rotation.z = a-PI/2
	# An echo of the missing boat, etched in light between two log readers.
	add_child(skiff)
	skiff.position = Vector3(0,2,-155)
	_piece(sphere,_mat("669cc5",.65),Vector3.ZERO,Vector3(2.4,.66,5),skiff)
	for j in 8:
		var rib := _piece(hoop,_mat(GLOW,1.6),Vector3(0,0,-1.8+j*.51),Vector3(1.3-.04*(j-3.5)**2,.85,.64),skiff)
		rib.rotation.x = PI/2
	_piece(box,_mat(GOLD),Vector3(0,1,0),Vector3(.08,3,.08),skiff)
	_piece(sphere,_mat(PEARL,1.4),Vector3(.42,1.66,0),Vector3(.92,1.68,.13),skiff)
	for i in 2:
		var p := _point(Tide.RECORDS[i],.06)
		_static(hoop,_mat(COLORS[i].to_html(false),1.7),p,Vector3(1.6,1,1.6))
		records.append(_label(p+Vector3.UP*2,["Skiff log","Return signal"][i],COLORS[i]))
	# Raise the entire comb together, keeping both sides of the
	# returning car clear even when restoring an earned crossing.
	_bake()
	add_child(lock_bars)
	for x in range(-90,91,3):
		_static(box,_mat("ed6667",1.55),Vector3(x,10,-174),Vector3(.09,30,.09))
		_static(sphere,_mat(INK),Vector3(x,0,-174),Vector3(.72,8+4*cos(x*.32),.72))
	_bake(lock_bars)
	for j in 3:
		var gate := _piece(hoop,_mat(GOLD),Vector3(0,0,-173),Vector3.ONE*(10+j*.64))
		gate.rotation.x = PI/2
	_label(Vector3(0,3.5,-172),"M I G R A T I O N    /    L O C K",Color("ffaaa0"))
	add_child(family)
	for i in 3:
		var p := Vector3((i-1)*14,7+5*sin(i*4),-193-i*5)
		_piece(sphere,_mat("263754"),p,Vector3(14,5,5),family)
		for k in 8:
			_piece(sphere,_mat(GLOW,2),p+Vector3(k-4,.5*sin(k*.8),2.4),Vector3.ONE*.34,family)
		for side in [-1,1]:
			var fin := _piece(sphere,_mat(JADE),p+Vector3(-7,side*1.18,0),Vector3(4,1,.9),family)
			fin.rotation.z = -side*.68

func _spray(port: Dictionary) -> void:
	var i: int = port.index
	var active: bool = port.room == data.stage and i < data.count() and data.needed(i) >= 0
	var stream: Node3D = port.stream
	var sign: Label3D = port.tag
	var ring: MeshInstance3D = port.ring
	var audio: AudioStreamPlayer3D = port.audio
	if active and not audio.playing:
		audio.play(i*.21)
	elif not active and audio.playing:
		audio.stop()
	for grip: MeshInstance3D in port.grips:
		grip.visible = active and bool(data.primed & (1<<i))
		grip.position.y = maxf(.25,flood.position.y+.14)
	stream.visible = active
	sign.visible = active
	if not active:
		ring.position.y = .25
		ring.material_override = _mat(GLOW,.44)
		return
	var who := data.needed(i)
	var partial := bool(data.primed & (1<<i))
	audio.volume_db = -21 if partial else -12
	sign.text = "%d   %s%s" % [i+1,TASK[who],"  •  finish" if partial else ""]
	if port.room == 2 and partial:
		sign.text = "%d   Pull apart   ·   %s" % [i+1,TASK[who]]
	sign.modulate = COLORS[who]
	ring.material_override = _mat(COLORS[who].to_html(false),2.2)
	ring.position.y = maxf(.25,flood.position.y+.11)
	stream.rotation.y = clock*2
	stream.scale.x = .46 if partial else 1.0
	stream.scale.z = stream.scale.x
	for k in 13:
		var f := fmod(clock*1.32+k*.319,1.0)
		var d := .2+1.48*f
		var drop := stream.get_child(5+k) as Node3D
		drop.position = Vector3(d*sin(k*2.4),maxf(.1,flood.position.y)+5*f*(1-f),d*cos(k*2.4))

func update(delta: float, players: PackedVector2Array) -> void:
	clock += delta
	for i in 3:
		var goal := -5.0 if i < data.stage else 0.0
		gates[i].position.y = goal if last_stage < 0 else move_toward(gates[i].position.y,goal,delta*5)
	for i in 2:
		gear[i].visible = not (data.equipment & (1<<i))
		gear[i].position.y = 1.2+.12*sin(clock*2+i)
		gear[i].rotation.y = .55*sin(clock*1.4)
		var label := pumps[i]
		label.visible = data.running and data.stage == i+1
		if data.cooldown:
			label.text = "Refilling   %ds" % ceili(data.cooldown/60.0)
		elif data.pump_role != Tide.NONE:
			label.text = "Pump   •   " + ["Human","Robot"][1-data.pump_role]
		else:
			label.text = "Relief pump"
		records[i].visible = data.stage == 3 and data.records == i
	if data.running:
		flood.position.z = data.center()
		flood.position.y = data.surface_height()
	elif last_stage < 0:
		flood.position.y = -.2
	else:
		# Match the buoyancy reset before animating the remaining shallow water.
		flood.position.y = move_toward(minf(flood.position.y,Tide.FLOAT_DEPTH),-.2,delta*.53)
	flood.visible = flood.position.y > -.1
	for port in ports:
		_spray(port)
	var approach := clampf((-players[role].y-79)/15.0,0,1)
	watcher.visible = data.stage == 2 and not data.running and approach > 0
	watcher.position = Vector3(-15+15*approach,7.1+.34*sin(clock),-109)
	watcher.scale.y = .08+.92*smoothstep(.3,.94,approach)
	skiff.position.y = 1.48+.22*sin(clock)
	skiff.rotation.y = .6+.23*sin(clock*.63)
	var open := 21. if data.victory else 0.
	lock_bars.position.y = open if delta==0 else move_toward(lock_bars.position.y,open,delta*32.)
	family.visible = data.records > 0
	family.position.z = -1.6*lock_bars.position.y
	family.position.x = sin(clock*.22)*6
	family.position.y = sin(clock*.63)*1.4
	_story()

func _say(words: String, seconds := 6.0) -> void:
	message = words
	until = clock+seconds

func _story() -> void:
	if last_stage != data.stage:
		hint = -1
		last_stage = data.stage
		_say([
			"The Drowned Archive  /  An ocean hangs above the roofs. Its skin is breathing.",
			"The seam knits shut. Beyond it, a thousand voices whisper from the stacks.",
			"Silence. Something behind the membrane has stopped blinking.",
			"The city exhales. A skiff’s wake plays over and over in the empty berth."
		][data.stage])
	if data.stage == 0 and last_equipment != data.equipment and data.equipment == 3:
		_say("The needle grows a thread. The splint unfolds. A seam has split ahead.")
	if last_count < data.count() and data.running:
		_say("Pressure pulse  /  Two new tears in the ocean skin.",3)
	if last_tries != data.retries:
		_say("The siphon swept you clear. Your repairs held. Cross the arch to resume.")
	if data.records != last_records:
		if data.records == 1:
			_say("IRI  /  Years ago I took the last skiff to find your family. Today they answered.",8)
		elif data.records == 2:
			_say("IRI  /  The migration barrier shut behind me. I can’t come back. We’re all trapped over here.",9)
	last_records = data.records
	last_count = data.count()
	last_equipment = data.equipment
	last_tries = data.retries

func caption() -> String:
	return message if clock < until else ""

func request_hint() -> void:
	hint = mini(2,hint+1)
	if data.stage == 0:
		_say(["The lights match your beacons.", "Each diver has a different tool. A repair needs both.",
			"Collect both tools. Human stitches the first leak, then robot clamps it."][hint])
	elif data.stage == 2:
		_say(["The deep seams have two lips.", "Open one seam, then pull its two edges apart.",
			"Stand in the two rings at one seam. Human takes amber, robot jade. The second tool seals it."][hint])
	elif data.stage == 3:
		_say(["Whose boat is this?", "Two signals survive on opposite sides of the mooring.",
			"Human reads the left log. Robot plays the right signal. Meet at the red bars."][hint])
	else:
		_say(["Every first repair slows the rising tide.", "Trade leaks when the lights change. Either of you can prime the pump.",
			"Both cross the arch. Human takes amber, robot jade. Use the middle pump once each to drain half."][hint])

func prompt(players: PackedVector2Array, key: String) -> String:
	var pos := players[role]
	var i := data.target(role,pos)
	var prefix := "[ %s ]   " % key
	var gauge := "Flood  %d%%    ·    " % (100*data.water/Tide.CAPACITY) if data.running else ""
	if data.stage == 3:
		if data.elapsed > 0:
			return "Skiff recorder   ·   Playing"
		if i >= 0:
			return prefix + ["Read the skiff log","Play the return signal"][role]
		return ["Human   ·   Skiff log","Robot   ·   Return signal","Meet at the migration barrier"][data.records]
	if data.stage == 0 and data.equipment != 3:
		if i >= 0:
			return prefix+"Take the "+TOOLS[role].to_lower()
		if data.equipment & (1<<role):
			return "Your companion’s tool is still in the cradle"
		return "Find the "+TOOLS[role].to_lower()+"   ·   "+["Amber","Jade"][role]
	if i == Tide.PUMP:
		return gauge+prefix+("Prime relief pump" if data.pump_role < 0 else "Drain half the flood")
	if data.stage == 2:
		for k in data.count():
			if data.needed(k) < 0 or not data.primed & (1<<k):
				continue
			if pos.distance_to(Tide.PORTS[2][k]) > 4.:
				continue
			if pos.distance_to(Tide.lip(k,role)) > Tide.GRIP:
				return gauge+"Pull seam %d apart   ·   Stand in the %s ring" % [k+1,["amber","jade"][role]]
			if data.needed(k) != role:
				return gauge+"Keep the seam taut   ·   Ask your partner to "+TASK[1-role].to_lower()
			if not data.braced(k,players):
				return gauge+"Hold here   ·   Your partner takes the other ring"
	if i >= 0:
		return gauge+prefix+TASK[role]+" seam "+str(i+1)
	if not data.count():
		return HALL[data.stage]+"   ·   Cross the next arch together"
	var jobs := PackedStringArray()
	for k in data.count():
		if data.needed(k) == role:
			jobs.append(str(k+1))
	if data.stage == 2 and data.primed & ~data.sealed:
		return gauge+"Meet at a split seam   ·   Take the "+["amber","jade"][role]+" ring"
	if jobs.is_empty():
		return gauge+"Your partner has the next repair"
	return gauge+TASK[role]+"   ·   "+", ".join(jobs)
