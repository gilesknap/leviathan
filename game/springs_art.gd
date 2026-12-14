extends "res://springs_life.gd"

const Body = preload("res://body.gd")
const Springs = preload("res://springs.gd")
const HANDLE := Vector3(-1.12,.76,0.)
var cuff: Node3D
var bridge: Node3D
var grille: Node3D
var gate: Node3D
var valves: Array[Node3D] = []
var buds: Array[Node3D] = []
var paths: Array[ShaderMaterial] = []
var drifters: Array[Node3D] = []
var little: Node3D
var child := 0.
var swell: ShaderMaterial
var rail: ShaderMaterial
var time := 0.
var hoops := {}
var reunion := 0.
var return_flow: ShaderMaterial
var shadows: Array[Node3D] = []

func at(p: Vector2, h := 0.) -> Vector3:
	return Vector3(p.x,Springs.height(p)+h,p.y)

func ring(parent: Node3D, mat: Material, p: Vector3, r: float, wire: float, axis := FRONT) -> void:
	var ratio := snappedf(wire/r,.001)
	if not hoops.has(ratio):
		var mesh := TorusMesh.new()
		mesh.ring_segments = 7
		mesh.rings = 40
		mesh.inner_radius = 1-ratio
		mesh.outer_radius = 1+ratio
		hoops[ratio] = mesh
	part(parent,mat,p,Vector3.ONE*r,axis,hoops[ratio])

func vault() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("180e28")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("adbfea")
	env.ambient_light_energy = .36
	env.fog_enabled = true
	env.fog_density = .036
	env.fog_light_color = Color("271931")
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 4.5
	env.ssao_enabled = true
	env.ssao_radius = .65
	env.glow_enabled = true
	env.glow_intensity = .7
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var key := DirectionalLight3D.new()
	key.light_color = Color("ffd3ae")
	key.rotation_degrees = Vector3(-43,124,0)
	key.light_energy = 1.05
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 38
	add_child(key)
	canopy()
	heart(Vector3(-9,4.,-6),3.95)
	heart(Vector3(8,5.3,-21),3.18)
	# Two great arteries curve down into the rail. A thinner, returning
	# vessel makes the connection to the old wall visible from the bow.
	for side in [-1,1]:
		var path := PackedVector3Array()
		for i in 29:
			var t := i/28.
			path.append(Vector3(side*(8.5-8.5*cos(PI*t*.5)),.6+6.*t+4.*sin(PI*t),
				-12.-side*(12.-6.*t)))
		var trunk := SurfaceTool.new()
		trunk.begin(Mesh.PRIMITIVE_TRIANGLES)
		tube(trunk,path,.73,1.3,Color(.7,0,0),16)
		surface(self,trunk,forest)
	var thread := SurfaceTool.new()
	thread.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 3:
		var route := PackedVector3Array()
		for i in 49:
			var t := i/48.
			route.append(Vector3(12.-21.*t*t,1.2+11.*sin(PI*t)+3.*t,-6.+j*.23+.6*sin(6.*t)))
		tube(thread,route,.06+j*.05,.14+j*.04)
	return_flow = shader("""shader_type spatial;
	uniform float restored;
	uniform float beat;
	void fragment(){
		float wave = pow(.5+.5*cos(UV.y*.58-beat*6.283),5.);
		ALBEDO = vec3(.13,.032,.043);
		EMISSION = vec3(1.,.47,.12)*(.055+restored*(.38+wave*2.));
	}""")
	surface(self,thread,return_flow)
	for i in 720:
		var p := Vector3(rng.randf_range(-19,19),rng.randf_range(.4,15),rng.randf_range(-42,6))
		part(self,pearl if i%5==0 else coral,p,Vector3.ONE*rng.randf_range(.012,.047))

# Two ruled surfaces meet at the throat of the bypass. The shader's
# bright band is exactly as wide as the warm tissue that supports a child.
func current() -> ShaderMaterial:
	return shader("""shader_type spatial;
	render_mode cull_disabled;
	uniform float front;
	uniform float beat;
	uniform float heat;
	varying float z;
	void vertex(){ z = (MODEL_MATRIX*vec4(VERTEX,1.)).z; }
	void fragment(){
		float d = abs(z-front);
		float span = 1.-smoothstep(3.55,3.85,d);
		float thread = .5+.5*cos(UV.x*38.+sin(UV.y*2.));
		float pulse = pow(.5+.5*cos(UV.y*2.-beat*6.283),6.);
		ALBEDO = vec3(.068,.024,.054)+vec3(.056,.032,.063)*thread;
		ROUGHNESS = .31;
		EMISSION = vec3(1.,.26,.058)*heat*(.12+.34*pulse+thread*.16)*span
			+vec3(.15,.56,.52)*pow(thread,12.)*.23;
	}""")

func deck(parent: Node3D, kind: int, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edges := [PackedVector3Array(),PackedVector3Array()]
	var count: int = [104,44,36][kind]
	for j in count+1:
		var t := float(j)/count
		for i in 17:
			var u := i/16.
			var v := u*2.-1.
			var p := Vector2(v*(5.1+.09*cos(t*90)),12.-53.*t)
			if kind == 1:
				p = Springs.bow(-4.4-15.2*t)+Vector2(2.*v,0)
			if kind == 2:
				p = Vector2(4.87+6.9*t,-12.+v*1.94)
			var a := at(p,-.018 if kind==2 else 0.)
			st.set_uv(Vector2(u,t*count*.45))
			st.set_normal(UP)
			st.add_vertex(a)
			if i and j:
				stitch(st,(j-1)*17+i-1,17)
			if i == 0 or i == 16:
				edges[i>>4].append(a)
	surface(parent,st,mat)
	var trim := SurfaceTool.new()
	trim.begin(Mesh.PRIMITIVE_TRIANGLES)
	for points: PackedVector3Array in edges:
		tube(trim,points,.13,.13)
		for i in range(0,points.size(),4):
			part(parent,rim,points[i],Vector3.ONE*.33)
	surface(parent,trim,brass)

func floorboards() -> void:
	deck(self,0,stone)
	swell = current()
	deck(self,1,swell)
	bridge = group(self)
	deck(bridge,2,bone)
	for i in 52:
		var z := 11.-i
		var a := at(Vector2(-5,z),-.012)
		rod(self,brass if i%3==2 else ink,a,a+Vector3.RIGHT*10,.046)
		for side in [-1,1]:
			var b := at(Vector2(side*4.88,z),.015)
			rod(self,rim,b,at(Vector2(b.x,z-1),.015),.033)
			if i%2==0:
				part(self,jade if side == 1 else amber,b,Vector3(.11,.075,.25))
	# A ceramic lintel with twin inlays. Its throat clears the robot by 15 cm.
	for z: float in [2.75,1.95,1.15,-25.68]:
		for x: float in [.89,5.06]:
			rod(self,brass,Vector3(x,0,z),Vector3(x,1.59,z),.38)
			for h: float in [.42,.56]:
				ring(self,jade,Vector3(x,h,z),.196,.022,Basis.IDENTITY)
		rod(self,bone,Vector3(.89,1.76,z),Vector3(5.06,1.76,z),.84)
		for x: float in [1.22,1.43,4.54,4.75]:
			ring(self,brass,Vector3(x,1.76,z),.427,.051,Basis(Vector3.BACK,PI/2))
		for y: float in [1.49,1.62]:
			rod(self,jade,Vector3(2.25,y,z+.4),Vector3(3.72,y,z+.4),.052)
	lamp(self,Vector3(3,.84,2.5),Color("60e9ca"),4,1.2)
	# A grille from the quay, and muscle leaves at the exit.
	grille = group(self)
	for i in 21:
		var p := at(Vector2(i*.5-5,11.5))
		rod(grille,brass,p,p+UP*(6+sin(i*.7)),.15)
	gate = group(self,Vector3(0,0,-26.5))
	for side in [-1,1]:
		for i in 8:
			var rot := Basis(Vector3.BACK,side*(.24+i*.073))
			part(gate,stone,Vector3(side*(i*.62+.4),1.3,0),Vector3(1.6,8,.79),rot)
			part(gate,coral,Vector3(side*(i*.62+.4),1.3,.35),Vector3(.08,6,.06),rot)
	for i in 5:
		var p := at(Vector2(0,-28-i*3),.12)
		ring(self,bone,p,5.5,.55)
		ring(self,coral,p+Vector3.BACK*.51,5.5,.043)
		lamp(self,p+UP*2.,Color("ed7041"),7,1.5)

	# A deep bed of cilia, seen through the final set of ribs.
	for i in 120:
		var base := Vector3(rng.randf_range(-16,16),-7.,rng.randf_range(-59,-44))
		# Part the bed around the outgoing walk, allowing for the lean of each tip.
		base.x = base.x*.625+(-6. if base.x < 0 else 6.)
		branch_tip(base,rng.randf_range(4.2,12.),i%4==0)

func branch_tip(base: Vector3, h: float, bright: bool) -> void:
	var tip := base+Vector3(1.4*sin(base.z),h,0)
	rod(self,stone,base,tip,.24)
	part(self,coral if bright else brass,tip,Vector3(.46,.85,.46))

func keeper() -> void:
	rail = current()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	tube(st,[Vector3(0,.67,0),Vector3(0,.67,-24)],.73,.73,Color.WHITE,32)
	surface(self,st,rail)
	# The artery turns upward inside these two bulbous ends.
	for z in [0.,-24.]:
		part(self,rail,Vector3(0,.67,z),Vector3(1.47,1.47,1.28))
		ring(self,brass,Vector3(0,.67,z),.745,.052)
	for x: float in [-.78,.78]:
		rod(self,brass,Vector3(x,.32,.6),Vector3(x,.32,-24.6),.11)
	for i in 5:
		var p := Vector3(0,.67,-6*i)
		for side in [-1,1]:
			ring(self,brass,p+Vector3.BACK*side*.56,.77,.062)
			rod(self,rim,p+Vector3(side,-.64,0),p+Vector3(4.65*side,-.64,0),.045)
		# Docks are readable from across the artery as well as underfoot.
		if i:
			rod(self,brass,p+Vector3(-.88,-.56,0),p+Vector3(-.88,.12+.19*i,0),.146)
		for j in i:
			part(self,amber,p+Vector3(-.92,.07+j*.19,0),Vector3(.13,.1,.35))
	cuff = group(self,Vector3(0,.67,0))
	for j in 7:
		ring(cuff,brass if j%3 else rim,Vector3(0,0,(j-3)*.105),.86,.084)
	for i in 18:
		var b := Basis(Vector3.BACK,TAU*i/18)
		part(cuff,bone if i==4 else ink,b.x*.92,Vector3(.107,.21,.48),b)
		part(cuff,amber,b.x*.985,Vector3(.068,.098,.32),b)
	for z: float in [-.31,.31]:
		rod(cuff,brass,Vector3(-.63,.5,z),HANDLE+Vector3.BACK*z,.115)
	rod(cuff,rim,HANDLE+Vector3.FORWARD*.36,HANDLE+Vector3.BACK*.36,.135)
	lamp(cuff,Vector3(-1.37,1.,0),Color("ffb549"),5,1.75)

func nursery(i: int) -> void:
	var z := -6.-i*12.
	var root := group(self,Vector3(5.04,.69,z))
	rod(root,brass,Vector3(.04,-.77,0),Vector3(.32,-.08,0),.18)
	rod(root,stone,Vector3(.25,-.2,0),Vector3(.83,.43,0),.34)
	var lid := group(root)
	valves.append(lid)
	var bud := group(root,Vector3(.83,.43,0))
	buds.append(bud)
	var side := Basis(Vector3.BACK,PI/2)
	ring(root,brass,Vector3.ZERO,.64,.09,side)
	for j in 12:
		var a := TAU*j/12.
		var offset := Vector3(0,sin(a),cos(a))
		part(root,rim,offset*.64,Vector3.ONE*.13)
		part(bud,coral,offset*.42,Vector3(.88,.23,.28),Basis(Vector3.RIGHT,-a))
	rod(lid,brass,Vector3(0,-.54,0),Vector3(0,.54,0),.135)
	for h: float in [.21,.36]:
		rod(lid,jade,Vector3(-.14,h,-.33),Vector3(-.14,h,.33),.088)
	ring(lid,jade,Vector3.ZERO,.5,.026,side)
	part(bud,pearl,Vector3.ZERO,Vector3.ONE*.69)
	var m := current()
	paths.append(m)
	var channel := SurfaceTool.new()
	channel.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side_dir in [-1,1]:
		tube(channel,[Vector3(.5,.025,z),Vector3(2,.025,z+.33*side_dir),
			Vector3(4.7,.025,z+.33*side_dir),Vector3(5.4,.65,z)],.08,.055)
	surface(self,channel,m)
	lamp(root,Vector3(-.94,.28,0),Color("75efcc"),4.,1.05)
	var pet := duskling(self)
	drifters.append(pet)

func build() -> void:
	vault()
	floorboards()
	keeper()
	for i in 2:
		nursery(i)
	little = duskling(self)
	lamp(little,UP*.3,Color("62ffeb"),4,1.75)
	for j in 3:
		var shade := group(self)
		shadows.append(shade)
		part(shade,ink,Vector3.ZERO,Vector3(.69,.018,.95))
	for z in [-6,-18]:
		var center := at(Springs.bow(z),.04)
		for j in 3:
			ring(self,amber if z==-6 else jade,center,1.1+j*.14,.034,Basis.IDENTITY)
		for j in 12:
			var dir := Basis(UP,j*TAU/12)
			part(self,bone,center+dir.z*1.42,Vector3(.25,.24,.43),dir)
	flush()

func update(data: Springs, delta: float, human_z: float) -> void:
	time += delta
	var rhythm := time*.91
	# Three strong contractions and a gap, audible as well as visible.
	var beat := 0. if data.stage == 3 and int(rhythm)%4==3 else pow(1.-fmod(rhythm,1.),4)
	forest.set_shader_parameter("beat",rhythm)
	reunion = minf(1.,reunion+delta*.68) if data.nested else 0.
	return_flow.set_shader_parameter("beat",rhythm)
	return_flow.set_shader_parameter("restored",reunion)
	var front := clampf(human_z,-24.,0.) if data.held else -.1*data.cuff
	cuff.position.z = front
	cuff.rotation.z = -.13 if data.held else 0.
	for m: ShaderMaterial in [rail,swell]:
		m.set_shader_parameter("front",front)
		m.set_shader_parameter("beat",rhythm)
		m.set_shader_parameter("heat",1. if m==rail or data.stage >= 2 else 0.)
	bridge.visible = data.stage >= 2
	gate.visible = data.stage < 3
	for i in 2:
		var open := bool(data.valves & (1<<i))
		var awake := bool(data.learned & (1<<i))
		var aligned := absf(front+6.+12.*i)<2.95
		var strength := .13 if not open else (.36 if data.valves==3 and data.stage==0 else 1.)
		paths[i].set_shader_parameter("front",front)
		paths[i].set_shader_parameter("beat",rhythm)
		paths[i].set_shader_parameter("heat",strength*2.)
		var angle := PI*.5 if open else 0.
		valves[i].rotation.x = move_toward(valves[i].rotation.x,angle,delta*6.) if delta else angle
		buds[i].scale = Vector3.ONE*((1. if awake else .47)+beat*(.31 if awake or open and aligned else .04))
		var trained := (data.learned & 1)+(data.learned >> 1)
		var power := (1.+.22*front/6.) if i==0 else .14+.16*trained-.48*front/24.
		if data.nested:
			power = .57 if i==0 else 1.
		skins[i].set_shader_parameter("warmth",power)
		skins[i].set_shader_parameter("beat",beat)
		organs[i].scale = Vector3.ONE*(.87+.13*power-.087*beat*power)
		var pet := drifters[i]
		pet.position = Vector3(5.52+.28*sin(time),2.16+.16*sin(2.*time+i),-6.-12.*i)
		pet.rotation.y = -1.36+.33*sin(time+i)
		pet.scale = Vector3.ONE*(.87 if awake else .52)
		shadows[i].position = Vector3(4.57,.013,-6.-12.*i)
		shadows[i].scale = Vector3.ONE*.53
	# The hand can outrun the warmth. Follow the allowed distance around the bow.
	child = lerpf(child,data.child,Body.motion_blend(delta))
	var cradle := Springs.bow(-18.+child*.1)
	little.visible = data.stage >= 2
	little.position = at(cradle,1.03+.085*sin(time*2.4))+Vector3.RIGHT*.92
	little.rotation.y = .62*cos(child*PI/Springs.SPAN)
	little.scale = Vector3.ONE*(.73 if data.leading or data.nested else .88)
	shadows[2].visible = little.visible
	shadows[2].position = at(cradle+Vector2(.92,0),.023)
	shadows[0].visible = reunion<.2
	if data.nested:
		var guardian := drifters[0]
		guardian.position = guardian.position.lerp(little.position+Vector3(-.56,.28,-.18),reunion)
		guardian.position.y += sin(reunion*PI)*1.65
		guardian.rotation.y = lerpf(guardian.rotation.y,.72,reunion)
		guardian.scale = Vector3.ONE*(.87+reunion*.36)
	for k in wings.size():
		var sleepy := not (data.learned & (1<<(k>>2))) if k < 8 else data.sheltered() and not data.nested
		var lift := 1.08+.12*sin(time*2.) if sleepy else .33+.57*sin(time*5.-k%2*.86+k/4.)
		if data.nested and k < 2:
			lift = lerpf(lift,-.46+.065*sin(time*1.8),reunion)
		wings[k].rotation.z = lift*(-1. if k%4 < 2 else 1.)
