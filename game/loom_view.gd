extends Node3D

const Patina = preload("res://patina.gd")
const Loom = preload("res://loom.gd")
const LOGS := [
	"IRI  /  Field note 81. Each time she breathes in, a thousand little suns rise.",
	"IRI  /  I left my recorder in a fold of her ear. Listen for the little one beneath the bass.",
	"IRI  /  Seven nights. Always the same intervals. I plotted them against the migration charts.",
	"IRI  /  Every place they used to meet is under water now.",
	"IRI  /  She kept the exact pitch of her mother's voice. Even after all these years.",
	"IRI  /  I'm going down to the floodline. Sound travels farther there."
]
const STORY := [
	"IRI   /   Field biologist. Day 43. I climbed down from the leaves and found a sky inside her.",
	"ROBOT   /   These teeth are worn on one side. She keeps turning back to the same patch of sky.",
	"IRI   /   I recorded the song here. It’s a lullaby. But why would it move the stars?",
	"HUMAN   /   Those pauses between notes… they’re distances. Iri recorded a set of coordinates.",
	"IRI   /   Hear the low notes? Those belong to the adults. She’s singing both halves of a duet.",
	"ROBOT   /   I found the other voices in her memory. She’s trying to find her family.",
	"IRI   /   There! An answer from below the floodline. Follow the sound into the water."
]
var data: Loom
var role: int
var rng := RandomNumberGenerator.new()
var box := BoxMesh.new()
var ball := SphereMesh.new()
var hoops := {}
var batches := {}
var spinners: Array[Node3D] = []
var speeds: Array[float] = []
var bridges: Array[Node3D] = []
var sockets: Array[Node3D] = []
var pedals: Array[Node3D] = []
var switches: Array[Node3D] = []
var lamps: Array[MeshInstance3D] = []
var unlit := TorusMesh.new()
var barriers: Array[Node3D] = []
var beacons: Array[Node3D] = []
var time := 0.0
var last_flight := -1
var last_records := 0
var last_bits := -1
var last_catches := 0
var guidance := false
var last_locked := false
var hint := -1
var line := ""
var until := 0.0
var local_pos := Vector2.ZERO
var brass := metal("da9851",0.56)
var gold := metal("ffdc92",0.38)
var dark := metal("101636",0.32)
var jade := metal("176274",0.29)
var tile := metal("214459",0.38)
var edge := metal("4dada9",0.32)
var flesh := metal("492b57",0.21)
var cyan := metal("38fff3",0.1,2.1)
var honey := metal("ffac40",0.12,2.4)
var star := metal("acdfff",0.0,3.6)
var blue := metal("188bff",0.0,1.4)
var ruby := metal("ff283a",0.0,1.4)
var violet := metal("ae8cff",0.1,1.65)
var slope := Basis(Vector3.RIGHT,-atan(Loom.SLOPE))

func metal(hex: String, metallic: float, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.metallic = metallic
	m.roughness = 0.38
	if glow == 0:
		Patina.apply(m, Patina.BRONZE if metallic >= .5 else Patina.CERAMIC)
	if glow > 0:
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = glow
	return m

func at(p: Vector2, dy := 0.0) -> Vector3:
	return Vector3(p.x,data.height(p)+dy,p.y)

func group(parent: Node3D, pos: Vector3, basis := Basis.IDENTITY, speed := 0.0) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.transform = Transform3D(basis,pos)
	if speed != 0:
		spinners.append(node)
		speeds.append(speed)
	return node

func piece(parent: Node3D, mesh: Mesh, mat: Material, p: Vector3, size: Vector3, rot := Basis.IDENTITY) -> void:
	if not batches.has(parent):
		batches[parent] = {}
	var batch: Dictionary = batches[parent]
	if not batch.has(mesh):
		batch[mesh] = {}
	if not batch[mesh].has(mat):
		batch[mesh][mat] = []
	batch[mesh][mat].append(Transform3D(rot.scaled_local(size),p))

func flush() -> void:
	for parent: Node3D in batches:
		for mesh: Mesh in batches[parent]:
			for mat: Material in batches[parent][mesh]:
				var items: Array = batches[parent][mesh][mat]
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = mesh
				mm.instance_count = items.size()
				for i in items.size():
					mm.set_instance_transform(i,items[i])
				var node := MultiMeshInstance3D.new()
				parent.add_child(node)
				node.multimesh = mm
				node.material_override = mat
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batches.clear()

func ring(parent: Node3D, mat: Material, p: Vector3, radius: float, wire: float, rot := Basis.IDENTITY) -> void:
	var ratio := snappedf(wire/radius,0.002)
	if not hoops.has(ratio):
		var hoop := TorusMesh.new()
		hoop.inner_radius = 1-ratio
		hoop.outer_radius = 1+ratio
		hoop.rings = 80 if radius > 3 else 36
		hoop.ring_segments = 8
		hoops[ratio] = hoop
	piece(parent,hoops[ratio],mat,p,Vector3.ONE*radius,rot)

func beam(parent: Node3D, mat: Material, a: Vector3, b: Vector3, width: float) -> void:
	var dir := (b-a).normalized()
	var up := Vector3.RIGHT if absf(dir.y)>0.98 else Vector3.UP
	piece(parent,box,mat,(a+b)/2,Vector3(width,width,a.distance_to(b)),Basis.looking_at(dir,up))

func light(p: Vector3, color: Color, energy: float, reach: float, parent: Node3D = self) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = p
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	parent.add_child(lamp)

func build(state: Loom, player_role: int) -> void:
	data = state
	role = player_role
	rng.seed = 7521
	ball.radial_segments = 16
	ball.rings = 8
	unlit.inner_radius = .26
	unlit.outer_radius = .51
	# Keep the lamps distinct even beside the orrery's sun.
	blue.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ruby.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	last_records = data.records
	sky()
	for f in data.flights:
		orrery(f)
		for side in 2:
			deck(f,side)
			for s in 3:
				bridge(f,side,s)
			for t in 2:
				turn(f,side,t)
	sea()
	flush()
	update(0,data.checkpoint())

func sky() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("040821")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a6cfff")
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 1.0
	env.glow_bloom = 0.0
	env.fog_enabled = true
	env.fog_density = 0.009
	env.fog_light_color = Color("112454")
	env.fog_sky_affect = 0.2
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52,-32,0)
	sun.light_color = Color("ffe2bb")
	sun.light_energy = 1.7
	add_child(sun)
	for i in 5200:
		var a := rng.randf()*TAU
		var r := rng.randf_range(31,96)
		var z := rng.randf_range(-330,65)
		var p := Vector3(r*cos(a),z*Loom.SLOPE+r*sin(a),z)
		var w := rng.randf_range(0.045,0.22)
		piece(self,box,star if i%7 else honey,p,Vector3.ONE*w,Basis(Vector3.BACK,a))
		if i%31 == 0:
			piece(self,box,star,p,Vector3(0.035,1.1,0.035))
			piece(self,box,star,p,Vector3(0.7,0.035,0.035))
	# Cords descend out of the forest and feed the pinions.
	for i in 65:
		var x := rng.randf_range(-27,27)
		var y := rng.randf_range(4.8,27)
		var z := rng.randf_range(-7,16)
		var tip := Vector3(x,y,z)
		beam(self,jade,tip,tip+Vector3(2,32,-2),rng.randf_range(0.04,0.19))
		for j in 6:
			piece(self,ball,edge if j else cyan,tip+Vector3(0,j*0.5,0),Vector3(.36,1,.25),Basis(Vector3.BACK,0.8*(-1 if j%2 else 1)))

func wheel(parent: Node3D, radius: float, teeth: int, ink: Material) -> void:
	var r := radius
	ring(parent,brass,Vector3.ZERO,r,r*0.047)
	ring(parent,gold,Vector3.ZERO,r*.89,r*.014)
	ring(parent,ink,Vector3.ZERO,r*.855,r*.006)
	ring(parent,brass,Vector3.ZERO,r*.21,r*.045)
	for i in teeth:
		var b := Basis(Vector3.UP,TAU*i/teeth)
		piece(parent,box,brass,b.z*r*1.05,Vector3(r*3/teeth,r*.072,r*.11),b)
		piece(parent,box,ink,b.z*r*.935,Vector3(r*.013,r*.045,r*.11 if i%5==0 else r*.048),b)
		if i%10 == 0 and r < 28:
			piece(parent,box,brass,b.z*r*.58,Vector3(.037,.038,.76)*r,b)
			piece(parent,ball,gold,b.z*r*.79,Vector3.ONE*r*.09)
			piece(parent,ball,ink,b.z*r*.79+Vector3.UP*.04*r,Vector3.ONE*r*.05)

func orrery(f: int) -> void:
	var focus := at(Vector2(0,-Loom.RUN*f-31),11 if f%2==0 else 8.5)
	var ink := [honey,cyan,violet][f>>1] as StandardMaterial3D
	var axle := Basis(Vector3.RIGHT,PI/2)
	# The aperture surrounds both galleries. Rib tendons disappear into darkness.
	var frame := group(self,focus,axle,0.019 if f%2 else -0.023)
	wheel(frame,28,100,ink)
	for side in [-1,1]:
		var hub := focus+Vector3(36*side,-19,5)
		var gear := group(self,hub,Basis(Vector3.BACK,1.24*side),0.07*side)
		wheel(gear,19,60,cyan)
		beam(self,brass,hub+Vector3(-9,0,0),hub+Vector3(9,0,0),2.8)
		for j in 8:
			var foot := hub+Vector3(side*(j+4),-42,j*1.8)
			var peak := focus+Vector3(side*(7+j),32,8+j)
			var prev := foot
			for k in range(1,15):
				var p := foot.lerp(peak,k/14.0)+Vector3(side*14,2,7)*sin(PI*k/14)
				beam(self,flesh,prev,p,1.3)
				beam(self,brass if j%3 else violet,prev-Vector3.RIGHT*side*.68,p-Vector3.RIGHT*side*.68,.095)
				prev = p
	var core := group(self,focus,axle,0.08)
	wheel(core,6.3,60,ink)
	for i in 4:
		var orbit := group(self,focus,Basis(Vector3.RIGHT,.42+i*.38)*Basis(Vector3.BACK,.62*i),(.25+i*.092)*(-1 if i%2 else 1))
		var r := 2.8+i*.86
		ring(orbit,gold,Vector3.ZERO,r,.065)
		piece(orbit,ball,ink,Vector3(r,0,0),Vector3.ONE*(.38+i*.13))
		ring(orbit,brass,Vector3(r,0,0),.63,.043,Basis(Vector3.RIGHT,.6))
		piece(orbit,ball,star,Vector3(-r,0,0),Vector3.ONE*.28)
	var orb := SphereMesh.new()
	orb.radius = 2.12
	orb.height = 4.24
	var solar := ShaderMaterial.new()
	solar.shader = Shader.new()
	solar.shader.code = """shader_type spatial;
	uniform vec3 tint : source_color;
	varying vec3 local;
	void vertex(){ local=VERTEX; }
	void fragment(){
		float latitude=local.y*9.0+sin(local.x*3.0+TIME)+sin(local.z*4.0-TIME*.8);
		float clouds=.5+.5*sin(latitude+sin(latitude*2.4+TIME));
		float rim=pow(1.0-clamp(dot(NORMAL,VIEW),0.,1.),2.);
		ALBEDO=tint*.35;
		EMISSION=tint*(.65+clouds*1.8)+vec3(2.8)*rim;
	}"""
	solar.set_shader_parameter("tint",ink.albedo_color)
	piece(self,orb,solar,focus,Vector3.ONE)
	light(focus,ink.albedo_color,8,26)
	# Counterweight deep below the footway.
	wheel(group(self,focus-Vector3.UP*34,Basis.IDENTITY,-.045),24,80,cyan)

func platform(p: Vector2, depth: float, side: int) -> Node3D:
	var floor_node := group(self,at(p),slope)
	var length := depth*sqrt(1+Loom.SLOPE*Loom.SLOPE)
	piece(floor_node,box,dark,Vector3(0,-.53,0),Vector3(18.6,1,length))
	for i in 12:
		var x := (i-5.5)*1.55
		piece(floor_node,box,tile if i%3 else jade,Vector3(x,-.085,0),Vector3(1.53,.17,length-.06))
		for sign_z in [-1,1]:
			piece(floor_node,box,gold,Vector3(x,.013,sign_z*(length*.5-.38)),Vector3(.11,.025,.12))
	for sz in [-1,1]:
		for offset in [.09,.61]:
			piece(floor_node,box,brass,Vector3(0,.012,sz*(length*.5-offset)),Vector3(18.6,.03,.095))
		piece(floor_node,box,brass,Vector3(0,-.67,sz*length*.5),Vector3(18.65,.15,.1))
	for sx in [-1,1]:
		piece(floor_node,box,brass,Vector3(sx*9.24,.1,0),Vector3(.13,.28,length))
		piece(floor_node,box,cyan,Vector3(sx*9.23,.248,0),Vector3(.052,.026,length))
		for sz in [-1,1]:
			var post := Vector3(9.25*sx,.36,sz*(length*.5-.24))
			piece(floor_node,box,brass,post,Vector3(.18,.85,.18))
			piece(floor_node,ball,honey,post+Vector3.UP*.49,Vector3.ONE*.23)
	var support := 8.4*(-1 if side==0 else 1)
	piece(floor_node,box,brass,Vector3(support,-7,0),Vector3(.86,13,.86))
	for i in 4:
		ring(floor_node,edge,Vector3(support,-1.6-i*.55,0),1-i*.1,.12)
	return floor_node

func deck(f: int, side: int) -> void:
	var z := -f*Loom.RUN
	var x := data.lane(side,1)
	platform(Vector2(x,z+(3 if f==0 else 0)),14 if f==0 else 8,side)
	light(at(Vector2(x,z),4),Color("ffbd7d"),2.7,10)
	var log_node := group(self,at(data.recorder(f,side)),slope)
	ring(log_node,violet,Vector3.ZERO,.78,.046)
	piece(log_node,box,brass,Vector3(0,.43,0),Vector3(.32,.86,.32))
	for i in 7:
		piece(log_node,box,violet,Vector3((i-3)*.11,1.25,0),Vector3(.069,.22+.48*absf(sin(i*2)),.08))
	ring(log_node,gold,Vector3(0,1.25,0),.61,.044,Basis(Vector3.RIGHT,PI/2))
	for i in 3:
		var p := data.console(f,side,i)
		var dial := group(self,at(p),slope)
		ring(dial,brass,Vector3.UP*.032,1.47,.076)
		ring(dial,gold,Vector3.UP*.042,1.29,.021)
		for j in 24:
			var b := Basis(Vector3.UP,j*TAU/24)
			piece(dial,box,gold,b.z*1.15+Vector3.UP*.032,Vector3(.046,.04,.18 if j%3 else .33),b)
		var toggle := group(dial,Vector3.UP*.07)
		switches.append(toggle)
		ring(toggle,honey,Vector3.ZERO,.9,.038)
		for j in i+1:
			piece(dial,box,honey,Vector3((j-i*.5)*.32,.07,0),Vector3(.15,.05,.68))
	# Each teller faces its own walker and shows both sets of spans.
	var board := group(self,at(Vector2(x,z-4.6),1.85))
	for col in 2:
		var centre := Vector3((col*2-1)*1.28,.11,-.16)
		piece(board,box,brass,centre,Vector3(2.38,1.18,.17))
		piece(board,box,dark,centre+Vector3.BACK*.05,Vector3(2.3,1.10,.16))
		piece(board,box,honey if col==0 else cyan,centre+Vector3(0,-.54,.22),Vector3(2.1,.035,.03))
		for j in 3:
			var q := Vector3((col*2-1)*(.55+j*.73),0,0)
			ring(board,brass,q,.31,.058,Basis(Vector3.RIGHT,PI/2))
			var lamp := MeshInstance3D.new()
			lamp.rotation.x = PI/2
			lamp.position = q
			lamp.scale = Vector3.ONE*.43
			board.add_child(lamp)
			lamps.append(lamp)
			for k in j+1:
				piece(board,box,gold,q+Vector3((k-j*.5)*.13,.49,0),Vector3(.067,.20,.05))
	piece(board,box,brass,Vector3(0,-.38,0),Vector3(5,.09,.09))
	barriers.append(board)

func bridge(f: int, side: int, s: int) -> void:
	var z: float = -f*Loom.RUN-Loom.START[s]-3
	var p := Vector2(data.track(f,side,s),z)
	var base := group(self,at(p),slope)
	var node := group(base,Vector3.ZERO)
	bridges.append(node)
	for i in 12:
		var offset := Vector3(0,-.14,(i-5.5)*.503)
		piece(node,box,jade if i%2 else tile,offset,Vector3(3.56,.28,.49))
		for sx in [-1,1]:
			piece(node,box,brass,offset+Vector3(1.56*sx,.14,0),Vector3(.24,.034,.47))
			piece(node,box,gold,offset+Vector3(1.56*sx,.17,0),Vector3(.082,.025,.084))
	for sx in [-1,1]:
		piece(node,box,brass,Vector3(sx*1.77,-.32,0),Vector3(.16,.84,6.04))
		piece(node,box,cyan,Vector3(sx*1.77,.115,0),Vector3(.086,.043,6.04))
		for i in 3:
			beam(node,cyan,Vector3(0,.025,i*1.62-2),Vector3(sx*.58,.025,i*1.62-1.55),.057)
	var beacon := group(base,Vector3(0,.08,3.72))
	beacons.append(beacon)
	for sx in [-1,1]:
		beam(beacon,cyan,Vector3(0,0,-.36),Vector3(sx*.9,0,.24),.11)

func turn(f: int, side: int, t: int) -> void:
	var p := data.catch_point(f,side,t)
	platform(Vector2(data.lane(side,1),p.y),5,side)
	var pad := group(self,at(p,.08),slope)
	pedals.append(pad)
	var socket := group(self,at(Vector2(data.track(f,side,t+1),p.y),.12),slope)
	sockets.append(socket)
	if not data.needs_catch(f,t):
		return
	ring(socket,gold,Vector3.ZERO,1.55,.085)
	for i in 3:
		ring(pad,honey,Vector3.ZERO,.65+i*.39,.05)
	for sx in [-1,1]:
		for sz in [-1,1]:
			beam(pad,honey,Vector3(sx*.51,0,0),Vector3(0,0,sz*.51),.08)
	# A suspended diamond faces both the approach and the walk across the bend.
	var gong := group(pad,Vector3.UP*1.2,slope.inverse())
	for sign_y in [-1,1]:
		for axis in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
			beam(gong,honey,Vector3.UP*.78*sign_y,axis*.46,.067)
	var jewel := group(gong,Vector3.ZERO,Basis.IDENTITY,.9)
	piece(jewel,box,gold,Vector3.ZERO,Vector3.ONE*.38,Basis(Vector3.BACK,PI/4))
	light(Vector3.UP*2,Color("ffad48"),2.4,5,pad)

func sea() -> void:
	var z := -Loom.RUN*data.flights
	var pier := group(self,at(Vector2(0,z)),slope)
	for j in 33:
		var w := maxf(3.55,19.4-maxf(0,j-8)*1.15)
		piece(pier,box,tile if j%2 else jade,Vector3(0,-.19,(4-j-.5)*1.007),Vector3(w*2,.38,.99))
		for sx in [-1,1]:
			piece(pier,box,brass,Vector3(w*sx,.01,(4-j-.5)*1.007),Vector3(.36,.12,.96))
			piece(pier,box,cyan,Vector3(2.8*sx,.022,(4-j-.5)*1.007),Vector3(.07,.05,.94))
	var flood := at(Vector2(0,z-29),-.1)
	var water := ShaderMaterial.new()
	water.shader = Shader.new()
	water.shader.code = """shader_type spatial;
	varying vec2 p;
	void vertex(){ p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz; }
	void fragment(){
		float v=sin(p.x*2.+sin(p.y*4.+TIME))+sin(p.y*2.+TIME+sin(p.x+TIME));
		ALBEDO=vec3(.008,.16,.24);
		EMISSION=vec3(.02,.54,.6)*pow(abs(v)*.5,5.);
		ROUGHNESS=.22;
	}"""
	if data.flights == Loom.INTRO:
		# The old flood plane would run through the observatory's west wheel.
		var pool := flood-Vector3.BACK*19.
		var bowl := CylinderMesh.new()
		bowl.height = 1.
		bowl.radial_segments = 96
		piece(self,bowl,water,pool-Vector3.UP*.12,Vector3(68,.24,68))
		piece(self,bowl,dark,pool-Vector3.UP*2.25,Vector3(68,4.,68))
		ring(self,brass,pool,34.,.36)
		ring(self,brass,pool-Vector3.UP*3.9,34.,.48)
		for i in 48:
			var p := pool+Basis(Vector3.UP,TAU*i/48.).z*34.
			beam(self,brass,p,p-Vector3.UP*4.,.32)
			piece(self,ball,cyan,p,Vector3.ONE*.55)
	else:
		piece(self,box,water,flood-Vector3(0,.5,45),Vector3(155,1,120))
	for j in 7:
		var p := flood+Vector3(0,1,-j*3)
		ring(self,brass,p,6+j*.58,.36,Basis(Vector3.RIGHT,PI/2))
		ring(self,cyan,p,5.6+j*.58,.065,Basis(Vector3.RIGHT,PI/2))
	light(flood+Vector3.UP*4,Color("44fff4"),9,20)

func say(message: String, seconds := 9.0) -> void:
	guidance = false
	line = message
	until = time+seconds

func update(delta: float, players: PackedVector2Array) -> void:
	time += delta
	local_pos = players[role]
	if guidance and (last_bits != data.pressed+64*data.flight or last_catches != data.catches):
		until = time
		guidance = false
	last_catches = data.catches
	if last_flight != data.flight:
		last_flight = data.flight
		last_locked = data.locked()
		hint = -1
		if data.stage == 3:
			say("ROBOT   /   I can hear gears turning beneath the water. Two of them.",9)
		else:
			say(STORY[last_flight],11)
	elif last_locked != data.locked():
		last_locked = data.locked()
		hint = -1
		if last_locked and until <= time:
			say("Six bells ring together. The first bridges rise.",4)
	if last_records != data.records:
		last_records = data.records
		if data.stage < 3:
			say(LOGS[data.flight],10)
	for i in spinners.size():
		spinners[i].rotate_object_local(Vector3.UP,delta*speeds[i])
	var refresh := last_bits != data.pressed+64*data.flight
	last_bits = data.pressed+64*data.flight
	for f in data.flights:
		var bits := data.tuning(f)
		var done := f < data.flight or (f == data.flight and data.locked())
		for side in 2:
			var index := f*2+side
			var board := barriers[index]
			board.position.y = board.position.z*Loom.SLOPE + (4.2 if done else 1.85)
			if refresh:
				for j in 6:
					var lamp := lamps[index*6+j]
					var lit := bool(bits & (1<<j))
					lamp.mesh = ball if lit else unlit
					lamp.material_override = blue if lit else ruby
			for j in 3:
				var k := index*3+j
				switches[k].visible = not done and not (f == data.flight and data.pressed & (1<<(side*3+j)))
				var active := data.open_span(f,side,j)
				var tuned := bool(bits & (1<<(side*3+j)))
				var y := 0.0 if active else (-1.55 if tuned else -6.5)
				var bridge_node := bridges[k]
				bridge_node.position.y = move_toward(bridge_node.position.y,y,delta*17) if delta > 0 else y
				bridge_node.rotation.z = .18*bridge_node.position.y
				beacons[k].visible = active
			for t in 2:
				var pad := pedals[index*2+t]
				pad.visible = done and not data.released(f,side,t)
				sockets[index*2+t].visible = pad.visible and data.drawing(side,t)
				if pad.visible:
					var p := data.catch_point(f,side,t)
					if data.drawing(side,t):
						var dest := data.socket(side,t)
						p.x = clampf(players[side].x,minf(p.x,dest.x),maxf(p.x,dest.x))
					pad.position = at(p,.08)
					pad.scale = Vector3.ONE*(1+.065*sin(time*4))

func request_hint() -> void:
	hint = mini(2,hint+1)
	if data.stage == 3:
		say("Follow the tapering causeway into the blue rings together.")
	elif data.locked():
		if hint == 0:
			say("The lit arrows mark your next crossing. Look sideways at each bend.")
		elif hint == 1:
			if not data.released(data.flight,role,0) or not data.released(data.flight,role,1):
				say("Walk through your gold diamond. Draw it sideways to the next bridge to raise your partner’s span.")
			elif not data.released(data.flight,1-role,0) or not data.released(data.flight,1-role,1):
				say("Your partner’s gold diamond raises your bridge. Tell them which span is still down.")
			else:
				say("Each bridge leads to a wide landing. Walk across it to the next blue arrow.")
		else:
			say(route_text(local_pos))
	elif hint == 0:
		say("Human lamps on the left, robot on the right. Count from the centre. Which are still red rings?")
	elif hint == 1 and data.flights == Loom.INTRO and data.flight == 1:
		say("Only Low flips your partner’s first lamp. Middle and High overlap and echo back. Compare both banks.")
	elif hint == 1:
		say([
			"Your floor keys flip your partner’s lights. The marks count outwards from the centre.",
			"One key can flip several lights. Press it twice to undo it. Compare the pairs that overlap.",
			"Some keys echo back onto your own side. Read the changes aloud before you play."
		][data.stage])
	else:
		var play := PackedStringArray()
		for i in 3:
			if (data.pressed ^ Loom.SCORE[data.flight]) & (1<<(role*3+i)):
				play.append(Loom.NOTES[i])
		say("Your keys are set. Ask your partner to check theirs." if play.is_empty() else "From here, play each once   /   "+"  ·  ".join(play))

	guidance = true

func caption() -> String:
	if until <= time:
		return ""
	if guidance and hint == 2 and data.stage < 3 and data.locked():
		return route_text(local_pos)
	return line

func route_text(pos: Vector2) -> String:
	var d := -pos.y-data.flight*Loom.RUN
	if d > Loom.START[2]-.32 and not data.released(data.flight,role,1):
		return "Go back across the last bridge   /   Your gold diamond still holds your partner’s bridge"
	for s in 3:
		if d > Loom.START[s]+6.32:
			continue
		if s > 0:
			if not data.released(data.flight,role,s-1):
				if data.drawing(role,s-1):
					return "Draw the diamond sideways to the ring "+lane_text(data.socket(role,s-1).x)
				var pad := data.catch_point(data.flight,role,s-1)
				return "Raise their bridge   /   Walk through the gold diamond "+lane_text(pad.x)
			if not data.released(data.flight,1-role,s-1):
				return "Your bridge is held   /   Ask your partner to find their gold diamond"
		var x := data.track(data.flight,role,s)
		if absf(x-pos.x) > 1.45:
			return "Follow the blue arrows   /   Next bridge "+lane_text(x)
		return "Cross the starlit bridge   /   %d of 3" % (s+1)
	return "Meet on the next terrace"

func lane_text(x: float) -> String:
	if absf(x) == data.lane(1,1):
		return "in the middle"
	return "by the central gap" if absf(x) < data.lane(1,1) else "at the outer edge"

func prompt(players: PackedVector2Array, key: String) -> String:
	var pos := players[role]
	if data.stage == 3:
		return "The clock entrance" if data.victory else "Rejoin your companion   /   Reach the water together"
	if not (data.records & (1<<data.flight)) and pos.distance_to(data.recorder(data.flight,role)) < 1.8:
		return "[ %s ]   Listen to Iri’s field recorder" % key
	if data.locked():
		return route_text(pos)
	var i := data.nearest(role,pos)
	if i < 0:
		return "Star loom   /   %d of %d     ·     Play the gold floor keys to turn all six lights blue" % [data.flight+1,data.flights]
	var changes := PackedStringArray()
	var chord := data.chord(data.flight,role*3+i)
	for side in 2:
		var ids := PackedStringArray()
		for j in 3:
			if chord & (1<<(side*3+j)):
				ids.append(str(j+1))
		if not ids.is_empty():
			changes.append(("Human " if side==0 else "Robot ")+" + ".join(ids))
	var missing := PackedStringArray()
	var bits := data.tuning(data.flight)
	for side in 2:
		var ids := PackedStringArray()
		for j in 3:
			if not (bits & (1<<(side*3+j))):
				ids.append(str(j+1))
		if not ids.is_empty():
			missing.append(("H" if side==0 else "R")+"+".join(ids))
	return "[ %s ]  %s   ·   Flip %s   /   Still red    %s" % [key,Loom.NOTES[i]," and ".join(changes),"   ".join(missing)]
