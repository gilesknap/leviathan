extends Node3D

const Rain = preload("res://rain.gd")
const Body = preload("res://body.gd")
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const BARK := Color("723d41")
const CORE := Color("834038")
const VEIN := Color("ffc369")
const GOLD := Color("ff9e39")
const SAP := Color("59fff0")
const MILK := Color("ffe6a5")
const RED := Color("e43f40")
const PINK := Color("ff7360")
const INK := Color("192342")
const JADE := Color("24766b")
const MOSS := Color("60bd72")
var rng := RandomNumberGenerator.new()
var mesh := SurfaceTool.new()
var films: Array[ShaderMaterial] = []
var fruit: Node3D
var join: Node3D
var feeder: Node3D
var loose: Node3D
var pair: Node3D
var roots: Array[Node3D] = []
var flowers: Array[Node3D] = []
var tips: Array[Node3D] = []
var gates: Array[Node3D] = []
var shoal: Array[Node3D] = []
var falling: Array[Node3D] = []
var time := 0.
var lift := Vector2.ZERO
var spring := 0.

func randf_between(a: float, b: float) -> float:
	return rng.randf_range(a,b)

static func radial(a: float) -> Vector3:
	return X*cos(a)+Z*sin(a)

func lamp(p: Vector3, c: Color, reach: float, energy: float, parent: Node3D = self) -> void:
	var light := OmniLight3D.new()
	light.position = p
	light.light_color = c
	light.light_energy = energy
	light.omni_range = reach
	parent.add_child(light)

# Each independently moving piece is one draw. The two large branches
# deform in the shader from the same normalised rise as the walking surface.
func bake(limb := 0, parent: Node3D = self) -> MeshInstance3D:
	mesh.index()
	mesh.generate_normals()
	var item := MeshInstance3D.new()
	item.mesh = mesh.commit()
	item.material_override = films[limb]
	item.extra_cull_margin = 14 if limb else 1
	parent.add_child(item)
	mesh = SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	return item

func point(p: Vector3, c: Color, glow: float) -> void:
	mesh.set_color(Color(c.srgb_to_linear(),glow*.25))
	mesh.add_vertex(p)

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, dye: Color, glow := 0.) -> void:
	point(a,dye,glow)
	point(b,dye,glow)
	point(c,dye,glow)
	point(a,dye,glow)
	point(c,dye,glow)
	point(d,dye,glow)

# Transport the section along the grain, keeping curves tapered and joined.
func stem(path: PackedVector3Array, a: float, b: float, dye: Color, glow := 0., n := 7) -> void:
	var ref := UP
	var prev := PackedVector3Array()
	for i in path.size():
		var axis := path[maxi(i-1,0)].direction_to(path[mini(path.size()-1,i+1)])
		if absf(axis.dot(ref)) > .98:
			ref = X if absf(axis.x)<.9 else Z
		var left := axis.cross(ref).normalized()
		ref = left.cross(axis)
		var ring := PackedVector3Array()
		var r := lerpf(a,b,float(i)/(path.size()-1))
		for j in n:
			var t := TAU*j/n
			ring.append(path[i]+(ref*cos(t)+left*sin(t))*r)
		if i:
			for j in n:
				quad(prev[j-1],ring[j-1],ring[j],prev[j],dye,glow)
		prev = ring

func bead_at(p: Vector3, span: Vector3, c: Color, glow := 0., n := 10) -> void:
	var last := PackedVector3Array()
	for i in 7:
		var t := (i/6.-.5)*3.13
		var ring := PackedVector3Array()
		for j in n:
			ring.append(p+(radial(TAU*j/n)*cos(t)+UP*sin(t))*span)
		if i:
			for j in n:
				quad(last[j-1],ring[j-1],ring[j],last[j],c,glow)
		last = ring

func leaf(p: Vector3, end: Vector3, width: float, curl: float, c: Color, glow := 0.) -> void:
	var normal := end.cross(UP).normalized()
	var prev := p
	var span := Vector3.ZERO
	for i in range(1,7):
		var t := i/6.
		var mid := p+t*end+UP*curl*sin(PI*t)
		var wing := normal*width*pow(sin(PI*t*.999),.75)
		var fold := UP*width*.32*sin(PI*t)
		for s: int in [-1,1]:
			quad(prev,prev+s*span+UP*span.length()*.32,mid+s*wing+fold,mid,c.lightened(.12*t),glow)
		prev = mid
		span = wing

func tuft(p: Vector3, r: float, c: Color) -> void:
	for i in 9:
		var angle := i*2.4+p.x
		leaf(p,(radial(angle)*randf_between(.48,1.3)+UP*randf_between(.1,1.))*r,
			.16*r,.28*r,c.darkened(randf_between(0,.36)),.12)

func flower(p: Vector3, r: float, c: Color) -> void:
	for i in 16:
		var d := radial(i*2.4)
		var f := i/16.
		leaf(p,d*r*(.34+f)+UP*r*(1.-1.2*f),r*.32,r*(.07+.33*f),c.lerp(PINK,f),.34)
	for i in 9:
		var end := p+(radial(i*2.4)*.43+UP*randf_between(.6,1.4))*r
		stem([p,end],.023*r,.012*r,VEIN,.6,4)
		bead_at(end,Vector3(.05,.105,.05)*r,MILK,2.,5)

# A flat crown over fluted, narrowing heartwood. Hairline sap channels
# wrap over the exposed ends. The edge leaves stay outside the footpath.
func wood(x: float, z0: float, z1: float, radius: float, y := 0., flowing := false, downhill := false) -> void:
	var prev := PackedVector3Array()
	var edges := [PackedVector3Array(),PackedVector3Array()]
	var veins := [PackedVector3Array(),PackedVector3Array()]
	var count := maxi(10,ceili((z0-z1)*2))
	for i in count+1:
		var z := lerpf(z0,z1,float(i)/count)
		var center := Vector3(x,y-(6.*smoothstep(53,62,-z) if downhill else 0.),z)
		var radius_here := radius+.32+.1*sin(2*z+x)
		var ring := PackedVector3Array()
		for j in 13:
			var t := (j/12.-.5)*PI
			ring.append(center+X*radius_here*sin(t)-UP*(.025+.24*pow(sin(t),8.0)))
		for j in 13:
			var t := PI*j/12.
			ring.append(center+X*radius_here*cos(t)-UP*(.4+sin(t)*minf(3,radius*.76)*(.92+.075*sin(z+4*j))))
		if i:
			for j in ring.size():
				var dye := BARK if j>12 or j==0 else CORE.lerp(Color("ba7047"),.3+.3*sin(j*2.4))
				quad(prev[j-1],ring[j-1],ring[j],prev[j],dye)
		if i==0 or i==count:
			for j in ring.size():
				quad(ring[j-1],ring[j],center-UP*.45,center-UP*.46,CORE)
		for j in 2:
			var s := 2*j-1
			edges[j].append(center+X*s*radius_here*.93-UP*.09)
			veins[j].append(center+X*s*radius_here*(.53+.09*sin(z*.85+s))-.014*UP)
			if i%4==1 and not (flowing and radius<2):
				tuft(center+X*s*radius_here-UP*.23,randf_between(.34,.9),JADE if i%3 else MOSS)
		prev = ring
	for j in 2:
		stem(edges[j],.075,.065,VEIN,.78,6)
		stem(veins[j],.036,.055,SAP if flowing else GOLD,4. if flowing else .49,5)

func arch(x: float, y: float, z: float) -> void:
	for k in 3:
		var p := Vector3(x,y,z-.42*k)
		var path := PackedVector3Array()
		for i in 19:
			var t := i*PI/18.
			path.append(p+X*cos(t)*1.93+UP*(1.62*pow(sin(t*.999),.42)))
		stem(path,.25,.24,BARK if k!=1 else JADE,0,10)
		for s: int in [-1,1]:
			var q := p+X*s*1.68+UP*.9
			tuft(q,.7,JADE)
			if not k:
				flower(q+UP*.48,.58,RED)
		if k==0:
			for h: float in [.03,.16]:
				var track := PackedVector3Array()
				for v in path:
					track.append(v+Z*.24+UP*h)
				stem(track,.037,.037,SAP,1.7,6)

func socket(p: Vector3) -> void:
	for s: int in [-1,1]:
		var start := p+X*s*.21
		stem([start,start+UP*.45,start+UP*.69+X*s*.23,start+UP*1.21+X*s*.13],.14,.055,JADE)
		bead_at(start+UP*1.19+X*s*.13,Vector3(.092,.17,.092),SAP,1.9)
		stem([start+Z*.126,start+UP*.48+Z*.09],.023,.032,SAP,1.3,5)
	tuft(p,.47,MOSS)

func sling(p: Vector3) -> void:
	for i in 6:
		var d := radial(i*TAU/6.)
		bead_at(p+d*.32,Vector3(.26,.58,.26),PINK if i%2 else RED,.24)
		stem([p+d*.22+UP*.66,p+d*.6+UP*.14,p+d*.56-UP*.3,p-UP*.72],.036,.04,VEIN,1.)
	leaf(p+UP*.5,X*1.2+UP*.23,.32,.3,MOSS)
	leaf(p+UP*.5,-X*.94,.34,.27,JADE)
	bead_at(p-UP*.68,Vector3(.13,.17,.13),MILK,2.3)

func atmosphere() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("96ebe1")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("9ac0fa")
	env.ambient_light_energy = .32
	env.ssao_enabled = true
	env.ssao_radius = .78
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = .89
	env.fog_enabled = true
	env.fog_density = .024
	env.fog_light_color = Color("203650")
	env.fog_sky_affect = .5
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-51,129,0)
	sun.light_color = Color("ffd499")
	sun.light_energy = 1.06
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 43
	add_child(sun)

func hollow() -> void:
	# A spiral of split buttresses leaves long windows to the green water.
	for i in 46:
		var t := i*TAU/46.
		var p := Vector3(sin(t)*21.,0,cos(t)*46.-27.)
		var along := Vector3(cos(t),0,-sin(t))
		var inside := Vector3(-sin(t),0,-cos(t))
		var path := PackedVector3Array()
		for j in 21:
			var h := j*4.-32
			var lean := sin(.12*h+i)+1.4*sin(.22*h+t)
			var trunk := p+UP*h+along*(h*.16+lean)+inside*(2*sin(h*.13)+lean)
			# Split the buttresses into two living arches. Vines and
			# epiphytes follow the displaced trunk, including their roots.
			if absf(p.z+27.) > 34.:
				var side := 1. if i < 23 else -1.
				var lift := 4. if p.z < 0. else 0.
				var part := 1.-smoothstep(7.,19.,absf(h-lift-2.))
				trunk.x += side*maxf(0.,12.-side*trunk.x)*part
			path.append(trunk)
		var width := randf_between(2.4,5.3)
		stem(path,width,width*.64,INK.lerp(BARK,randf_between(.16,.65)),0.,11)
		for j in 4:
			var vine := PackedVector3Array()
			for k in path.size():
				var a := .4*k+j*1.44
				vine.append(path[k]+(along*sin(a)+inside*cos(a))*width*(1.-k*.016))
			stem(vine,.74,.24,BARK.darkened(.2) if j%2 else INK)
			if not j:
				stem(vine,.82,.28,RED,.28,5)
		for j in 5:
			var q := path[rng.randi_range(5,14)]+inside*width
			var r := randf_between(1.2,3.5)
			bead_at(q,Vector3(r*1.4,.47,r*1.3),BARK)
			tuft(q+UP*.4,r,JADE if j%2 else RED)
			for k in 3:
				var tip := q+inside*r*1.38+along*(k-1)*r*.6
				leaf(q,tip-q+UP*randf_between(-2.,1.),r*.44,r*.3,JADE if k==1 else BARK)
			for k in 4:
				var tendril := q+inside*r*.65+along*randf_between(-r*.68,r*.68)
				var tail := tendril-UP*randf_between(2,11)
				stem([tendril,tendril.lerp(tail,.4)+X*.52,tail-UP],.057,.016,JADE,.08,5)
				bead_at(tail-UP,Vector3(.06,.12,.06),GOLD,.54,5)
		if i%8==7:
			bake()
	# Deep red parasols high inside the trunk, their seeds falling upwards.
	for i in 21:
		var q := Vector3(randf_between(-16,16),randf_between(20,39),randf_between(-68,16))
		flower(q,randf_between(2.8,8),RED.lerp(JADE,i%3*.35))
		stem([q,q+UP*18+X*3],.53,.26,BARK)
	for s: int in [-1,1]:
		for j in 8:
			var p := Vector3(s*randf_between(10,14),randf_between(-13,-5),6-j*10)
			flower(p,3.8,PINK)
			lamp(p+UP*3,SAP,14,2.3)
	bake()

func first_fork() -> void:
	wood(0,9.5,1.85,8.45)
	wood(0,1.85,-5,1.96)
	wood(0,-5,-10,4.58)
	for s: int in [-1,1]:
		wood(7*s,1.85,-10,1.28)
		arch(7*s,0,.94)
		socket(Vector3(6.45*s,0,-9.3))
		flower(Vector3(7.8*s,.01,-9.9),.92,JADE)
		# Brass horns where the sling can be caught.
		var tip := Vector3(s*4.25,0,-9.41)
		stem([tip,tip+UP*.91,tip+UP*1.2-X*s*.35,tip+UP*1.14-X*s*.61],.17,.07,VEIN,.6)
		bead_at(tip+UP*1.14-X*s*.61,Vector3.ONE*.1,MILK,2.)
		for j in 4:
			tuft(Vector3(s*(3+j*.84),-.65,1.65),1.62,RED if j%2 else JADE)
	bake(1)
	wood(0,-10,-20.,1.72,0,true)
	for s: int in [-1,1]:
		var path := PackedVector3Array()
		for j in 21:
			var t := j*PI/20.
			path.append(Vector3(1.68*s*cos(t),3.7*sin(t),-10.2-.37*sin(t)))
		if s < 0:
			stem(path,.24,.15,BARK)
			stem([Vector3(0,3.5,-10.5),Vector3(.13,2.3,-9.65),Vector3(0,1.65,-9.6)],.12,.055,VEIN,.72)
		for j in 7:
			var q := path[j+3 if s>0 else 17-j]
			leaf(q,Vector3(s*1.45,.9,.2*sin(j)),.33,.25,RED,.23)
	sling(Vector3(0,1.4,-9.6))
	fruit = bake(2)
	lamp(Vector3(0,2.1,-8.6),GOLD,5,2.2,fruit)
	wood(5.4,-6.5,-9.54,.84)
	stem([Vector3(4.3,.15,-9.32),Vector3(5.3,.24,-9.38),Vector3(6.6,.37,-9.28)],.08,.11,SAP,1.2)
	join = bake(1)
	for s: int in [-1,1]:
		lamp(Vector3(6.6*s,1.45,-3),SAP,6,1.4)
		lamp(Vector3(9*s,3,-11),PINK,11,2.3)

func stocking(p: Vector3) -> Node3D:
	var path := PackedVector3Array([UP*.01,-UP*.42,-UP*.66,-UP*.73+X*.16,-UP*.73+X*.44])
	stem(path,.166,.134,RED)
	for h: float in [.04,.22,.43]:
		stem([-UP*h,-UP*(h+.09)],.174,.17,MILK,.5)
	bead_at(path[4],Vector3(.15,.14,.15),MILK,.46)
	var item := bake()
	item.position = p
	return item

func laundry() -> void:
	for s: int in [-1,1]:
		var p := Vector3(s*10,5,-24)
		stem([p,p+UP*3,p+UP*6.7+X*s*.6],.31,.16,BARK)
		flower(p+UP*5.8,1.65,PINK)
		tuft(p,2.,MOSS)
		lamp(p+UP*1.7,VEIN,9,2.)
	var cord := PackedVector3Array()
	for i in 41:
		var x := i*.5-10.
		cord.append(Vector3(x,8.52+.019*x*x,-24))
	stem(cord,.042,.042,VEIN,.45)
	for k in [-8,-5,1,5,8]:
		# Hems ripple upwards. One small vest stitched from a larger shirt.
		var p := cord[20+k*2]
		var size := .72 if k==1 else 1.14
		for j in 12:
			var t := j/12.
			var a := p+Vector3((2*t-1)*size,.058*k*(t-.5),0)
			var b := a+Vector3(size/6.,.058*k/12.,0)
			var dye := MILK if k<0 or k==1 else Color("379eac")
			for n in 9:
				var u := n/9.
				var l := .98 if k==-8 or n<3 else .66
				if absf(2*t-.92)>l:
					continue
				var trail := Vector3(.22*u,-1.6*u,.17*sin(j*1.5)*u+.63*u*u)*size
				var tip := Vector3(.22*(u+.112),-1.6*(u+.112),.17*sin(j*1.5)*(u+.112)+.63*pow(u+.112,2))*size
				var pleat := Z*.17*(sin((j+1)*1.5)-sin(j*1.5))*size
				quad(a+trail,b+trail+pleat*u,b+tip+pleat*(u+.112),a+tip,RED if n in [1,7] else dye,.26)
		if k==1:
			# A twice-let-out hem on the little shirt.
			for j in 10:
				var pos := p+Vector3(-.4+j*.085,-.895,.5)
				stem([pos,pos+X*.052+UP*.028],.012,.014,VEIN,.5,4)
		for s: int in [-1,1]:
			var peg := p+X*s*size*.78
			stem([peg+UP*.23,peg-UP*.18+Z*.06],.052,.044,CORE)
	bake()
	stocking(cord[16])
	pair = stocking(cord[14])
	loose = stocking(Vector3(-.98,2.48,-36))
	lamp(Vector3(0,9,-22),VEIN,12,1.7)

func buttress(x: float, y: float, z: float) -> void:
	var s := signf(x)
	var root := Vector3(x,y-.74,z)
	for j in 4:
		var start := root+Vector3(s*1.2*j,-.3*j,-.6*j)
		var path := PackedVector3Array()
		for k in 17:
			var t := k/16.
			path.append(start+Vector3(s*16.*t,-22.*t*t,sin(t*6.+j)*1.2))
		stem(path,1.14,.5,BARK.darkened(.12*j),0,9)
		for k in 6:
			var base := path[3+k*2]
			leaf(base,Vector3(1.2*s,-2.,1.36),.51,.6,JADE)

func gardens() -> void:
	wood(0,-20,-28,10.6,5)
	for s: int in [-1,1]:
		buttress(s*6,5,-22)
		buttress(s*8,10,-49)
		buttress(s*6,3,-62)
		buttress(s*5,0,6)
	arch(0,5,-28)
	for s: int in [-1,1]:
		for j in 4:
			var p := Vector3((2+j*.66)*s,4.4,-28)
			tuft(p,1.6,JADE)
			if j%2:
				flower(p,.97,PINK)
	bake()
	laundry()
	# The little cross root widens at the fork for turning around.
	wood(0,-28,-38.75,1.3)
	bake(5)
	wood(0,-38.75,-41.28,4.98)
	for s: int in [-1,1]:
		socket(Vector3(3.53*s,0,-41.2))
		lamp(Vector3(3.6*s,1.35,-39.97),SAP,5,1.2)
	bake()
	stem([Vector3.ZERO,Vector3(.28,.43,.47),Vector3(.54,.36,.41),Vector3(1,.54,0)],.117,.06,SAP,2.)
	feeder = bake()
	for s: int in [-1,1]:
		var x := 7.*s
		var i := Rain.index(s)
		wood(x,-28,-44.5,2.06,0,true)
		socket(Vector3(x+.94*s,0,-44.12))
		for j in 7:
			var p := Vector3(x+s*2,0,-32-j*1.8)
			tuft(p,1.1,MOSS)
			if j%2:
				flower(p,1.35,RED)
		bake(3+i)
		wood(x,-44.5,-53,3.52,10.)
		wood(x,-53,-60.1,2.26,10.,false,true)
		var rim := Vector3(x,10,-44.8)
		stem([rim-X*.61,rim-X*.47+UP*.62,rim+UP*.27,rim+X*.47+UP*.62,rim+X*.61],.11,.12,VEIN,.8)
		for j in 5:
			var p := Vector3(x+s*3.3,10,-45.2-1.8*j)
			tuft(p,1.58,JADE)
			flower(p,1.5,RED)
		stem([Vector3(x+s*3,10,-52),Vector3(x+s*3,14,-53.3),Vector3(x+s*.97,15,-53),Vector3(x,14,-53)],.58,.14,BARK)
		flower(Vector3(x+s,15,-53),2.4,PINK)
		bake()
		stem([Vector3.ZERO,Vector3(.1,-.29,.05),Vector3(-.06,-.71,-.06),Vector3(0,-1,0)],.11,.07,VEIN,.68)
		roots.append(bake())
		sling(Vector3.ZERO)
		tips.append(bake())
		# An aerial root uncoils down the fixed face of the garden.
		var path := PackedVector3Array()
		for j in 20:
			path.append(Vector3(.17*sin(j*.85),-j*.5,.11+.15*cos(j*.8)))
		stem(path,.123,.08,VEIN,1.4)
		for j in 6:
			leaf(path[j*3],X*(.62 if j%2 else -.58)-UP*.54,.16,.14,MOSS,.5)
		bead_at(path[19],Vector3(.17,.35,.17),MILK,2.)
		falling.append(bake())
		falling[i].position = rim+Z*.35+X*s*.94
		flower(Vector3.ZERO,2.2,GOLD if s<0 else RED)
		flowers.append(bake())
		flowers[i].position = Vector3(x-3.3*s,10,-47)
		# Leave sightlines through the weave at both eye heights.
		for k in 4:
			var strand := PackedVector3Array()
			var thread := PackedVector3Array()
			for j in 25:
				var u := float(j)/24.
				var phase := TAU*2.*u+k*PI
				var q := Vector3(x+s*(3.5-7.*u),10.27+k*.67+.12*sin(phase),-53.64+.12*cos(phase))
				strand.append(q)
				thread.append(q+Z*.135+UP*.04*sin(phase*2.))
				if j%6 == 3:
					bead_at(thread[j],Vector3(.072,.045,.048),VEIN,1.1)
			stem(strand,.17,.105,BARK)
			stem(thread,.019,.011,RED,.5,5)
		gates.append(bake())
		lamp(Vector3(x,13,-47),VEIN,11,2.3)
		lamp(Vector3(x,2,-43),PINK,9,1.8)
	# Egg silhouettes beneath a transparent disc of nursery glass.
	wood(0,-60,-65.5,10.15,2.05)
	for j in 19:
		var p := Vector3(j-9,3.76,-65.42)
		if absf(p.x) < 6:
			p.x = (-1. if j < 9 else 1.)*(6.+.67*absf(p.x))
			p.z += 1.5
		tuft(p,randf_between(1.,2.),JADE)
		if j%3==0:
			flower(p,1.1,PINK)
	for s: int in [-1,1]:
		for j in 4:
			tuft(Vector3((j+.44)*s,3.79,-59.95),1.26,MOSS)
	for j in 3:
		var band := PackedVector3Array()
		for k in 101:
			band.append(Vector3(0,4,-62.7)+radial(k*TAU/100)*Vector3(9.+j*.19,0,2.25+j*.1))
		stem(band,.049,.049,VEIN if j==1 else CORE,.38)
	for j in 58:
		var p := Vector3(randf_between(-9,9),2.43,randf_between(-65,-60))
		bead_at(p,Vector3(.28,.45,.28),JADE,.4)
		bead_at(p+UP*.34,Vector3(.09,.1,.11),SAP,1.6)
	for j in 3:
		var path := PackedVector3Array()
		for k in 81:
			path.append(Vector3(0,4,-62.5)+radial(k*TAU/80)*(2.+j*.15))
		stem(path,.035,.035,VEIN,1.)
	bake()
	for j in 15:
		bead_at(Vector3.ZERO,Vector3(.22,.085,.1),SAP,.88)
		bead_at(Vector3(.1,.057,0),Vector3(.069,.056,.053),INK)
		stem([Vector3.ZERO,-X*.3,-X*.47+Z*.13,-X*.65],.071,.009,VEIN,.98)
		leaf(Vector3.ZERO,Vector3(-.18,0,.18),.079,.015,MILK,.89)
		leaf(Vector3.ZERO,Vector3(-.18,0,-.18),.079,.015,MILK,.89)
		shoal.append(bake())
	var glass := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(21,5.5)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(.05,.21,.37,.23)
	m.roughness = .13
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.mesh = plane
	glass.material_override = m
	glass.position = Vector3(0,4,-62.75)
	add_child(glass)
	lamp(Vector3(0,6,-62),SAP,10,.65)

func showers() -> void:
	var drops := MultiMesh.new()
	var bead := SphereMesh.new()
	bead.radial_segments = 6
	bead.rings = 3
	drops.mesh = bead
	drops.transform_format = MultiMesh.TRANSFORM_3D
	drops.instance_count = 5300
	for i in drops.instance_count:
		var x := randf_between(-16,16)
		var z := randf_between(-67,11)
		var p := Vector3(x,7,z)
		var r := randf_between(.015,.044)
		drops.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3(r,r*randf_between(3,8),r)),p))
	var skin := ShaderMaterial.new()
	skin.shader = Shader.new()
	skin.shader.code = """shader_type spatial;
	render_mode unshaded, world_vertex_coords;
	varying float glint;
	void vertex() {
		float f = fract(float(INSTANCE_ID)*.4567);
		// Offset the transformed emitter, including when another chapter
		// owns the world origin. The drops span local y = -12 .. 26.
		float phase = fract(float(INSTANCE_ID)*.618034);
		float rise = mod(phase*38.+TIME*(1.8+4.*f),38.)-19.;
		VERTEX.y += rise;
		VERTEX.xyz += normalize(MODEL_MATRIX[0].xyz)*(.23*sin(.39*rise+f*18.));
		glint = .23 + f*f*1.6;
	}
	void fragment() { ALBEDO = vec3(.34,.91,1.)*glint; }"""
	var item := MultiMeshInstance3D.new()
	item.multimesh = drops
	item.material_override = skin
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.extra_cull_margin = 20
	add_child(item)

func build() -> void:
	rng.seed = 3479
	var grain := NoiseTexture2D.new()
	var noise := FastNoiseLite.new()
	noise.frequency = .038
	noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	noise.domain_warp_enabled = true
	grain.noise = noise
	grain.seamless = true
	for i in 6:
		var skin := ShaderMaterial.new()
		skin.shader = preload("res://rain_skin.gdshader")
		skin.set_shader_parameter("grain",grain)
		skin.set_shader_parameter("limb",i)
		films.append(skin)
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	atmosphere()
	hollow()
	first_fork()
	gardens()
	showers()

func update(data: Rain, players: PackedVector2Array, delta: float) -> void:
	time += delta
	for j in shoal.size():
		var t := time*.5+j*2.4
		var radius := 2.+j*.37
		shoal[j].position = Vector3(radius*sin(t),3.35+.18*sin(t*3),-62.5+1.66*cos(t))
		shoal[j].rotation.y = atan2(1.66*sin(t),radius*cos(t))+.17*sin(11.*t)
	var blend := Body.motion_blend(delta)
	var target := Vector2(smoothstep(0,Rain.RISE,data.lift[0]),smoothstep(0,Rain.RISE,data.lift[1]))
	lift = lift.lerp(target,blend)
	spring = lerpf(spring,smoothstep(0,Rain.RISE,data.spring),blend)
	for i in [1,2]:
		films[i].set_shader_parameter("spring",spring)
	var bend := clampf(players[0].x/3.5,-1.,1.) if data.tug else float(data.lean)/Rain.BEND
	films[2].set_shader_parameter("bend",bend)
	for i in [3,4]:
		films[i].set_shader_parameter("lifts",lift)
	join.visible = data.graft != 0
	join.scale.x = -1 if data.graft < 0 else 1
	fruit.get_child(0).position = Vector3(3.5*bend,2.1+2.8*spring*1.7,-8.6)
	loose.visible = not data.sock
	loose.position.y = data.height(Rain.LOST)+1.07+.13*sin(3*time)
	loose.rotation.z = .34*sin(time*2.3)
	pair.visible = data.sock
	feeder.position = Vector3(0,0,-40.8)
	var reach := data.feed*3.6 if data.feed else clampf(players[1].x,-3.6,3.6)*smoothstep(37.,39.,-players[1].y)
	feeder.scale.x = reach if absf(reach)>.12 else .12
	for s: int in [-1,1]:
		var i := Rain.index(s)
		var point := Vector3(s*7.,11.39,-52.9)
		if data.tied == s:
			point = Vector3(s*7.+s*.94,10.5,-44.7)
		elif data.hauling == s:
			# Carry on the outer shoulder, clear of the centre of the view.
			point = Vector3(players[0].x+s*1.14,10.58,players[0].y+.16)
		tips[i].position = point
		roots[i].position = Vector3(s*7.,14,-53.25)
		var end := point-roots[i].position
		# Stretch only along the stem, keeping a round cross-section.
		var side := end.cross(Z).normalized()
		roots[i].basis = Basis(-side,-end,side.cross(end).normalized())
		falling[i].visible = data.tied == s
		falling[i].scale.y = maxf(.03,1.-lift[i])
		flowers[i].scale = Vector3.ONE*(.36+.64*lift[i])*(1.+.035*sin(time*1.7+i))
		flowers[i].rotation.y = time*.07
		gates[i].position.x = s*6.75*minf(lift.x,lift.y) if data.stage==3 else 0.
