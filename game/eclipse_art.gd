extends Node3D

const E = preload("res://eclipse.gd")
const Patina = preload("res://patina.gd")
const UP := Vector3.UP
const FRONT := Basis(Vector3.RIGHT,PI/2)
const R := E.ROBOT
const H := E.HUMAN
const W := E.WIDTH
var ink := finish("182641")
var shell := finish("32616c")
var chalk := finish("c9d4bd")
var brass := finish("cf8644",0,.63)
var bevel := finish("ffcf84",0,.45)
var gold := finish("ffac4d",1.95)
var mint := finish("46ffda",1.7)
var pearl := finish("d4faff",2.8)
var rose := finish("ff716b",1.45)
var iris := finish("9a84ff",1.55)
var glow := finish("ffc787",1.8)
var disc := CylinderMesh.new()
var orb := SphereMesh.new()
var hoop := TorusMesh.new()
var brick := BoxMesh.new()
var batches := {}
var time := 0.
var reflector: Node3D
var grip: Node3D
var petals := {}
var buds := {}
var rays := {}
var leaks := {}
var caught := {}
var caps: Array[Node3D] = []
var stair: Node3D
var lanterns: Node3D
var flock: Node3D
var heart: Node3D
var daylight: Node3D
var windows := ShaderMaterial.new()
var awaken := -1.
var fan := tissue("183966","66ffde")
var blush := tissue("591b50","ff7c95")
var veil := tissue("172649","a695ff")
var leaf := tissue("132655","60ffe1",true)
var shade := ShaderMaterial.new()
var spray: ArrayMesh
var beam := ShaderMaterial.new()

func finish(hex: String, emission := 0., metal := .07) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.roughness = .42
	m.metallic = metal
	if emission:
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = emission
	else:
		Patina.apply(m,Patina.BRONZE if metal>.3 else Patina.CERAMIC)
	return m

func tissue(a: String, b: String, floor_mesh := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://eclipse_petal.gdshader")
	m.set_shader_parameter("base",Color(a))
	m.set_shader_parameter("rim",Color(b))
	m.set_shader_parameter("floor_petals",floor_mesh)
	return m

static func at(u: float, radius: float, h := 0.) -> Vector3:
	var p := E.point(u,radius)
	return Vector3(p.x,E.level(u,radius)+h,p.y)

static func frame(u: float) -> Basis:
	return Basis(UP,-E.ARC*u)

func group(parent: Node3D, p := Vector3.ZERO, rot := Basis.IDENTITY) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.transform = Transform3D(rot,p)
	return node

func stamp(parent: Node3D, mesh: Mesh, m: Material, p: Vector3, size: Vector3, rot := Basis.IDENTITY) -> void:
	if not batches.has(parent):
		batches[parent] = {}
	var key := [mesh,m]
	if not batches[parent].has(key):
		batches[parent][key] = []
	batches[parent][key].append(Transform3D(rot.scaled_local(size),p))

func bake() -> void:
	for parent: Node3D in batches:
		for key: Array in batches[parent]:
			var poses: Array = batches[parent][key]
			if poses.size() == 1:
				mesh_node(parent,key[0],key[1]).transform = poses[0]
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = key[0]
			mm.instance_count = poses.size()
			for i in poses.size():
				mm.set_instance_transform(i,poses[i])
			var node := MultiMeshInstance3D.new()
			node.multimesh = mm
			node.material_override = key[1]
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(node)
	batches.clear()

func ring(parent: Node3D, m: Material, p: Vector3, r: float, rot := Basis.IDENTITY) -> void:
	stamp(parent,hoop,m,p,Vector3.ONE*r,rot)

func rod(parent: Node3D, m: Material, a: Vector3, b: Vector3, diameter: float) -> void:
	stamp(parent,disc,m,(a+b)/2,Vector3(diameter,a.distance_to(b),diameter),Basis(Quaternion(UP,a.direction_to(b))))

func lamp(parent: Node3D, p: Vector3, color: Color, reach: float, power: float) -> void:
	var light := OmniLight3D.new()
	light.position = p
	light.light_color = color
	light.light_energy = power
	light.omni_range = reach
	parent.add_child(light)

func mesh_node(parent: Node3D, mesh: Mesh, m: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

# A bent, fluted membrane. Rest UVs run from the dark root to the luminous tip.
func blade() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 15:
		var t := j/14.
		for i in 7:
			var x := (i-3)/3.
			var w := (.04+.33*pow(sin(PI*t),.64))*(.56+.65*t)
			s.set_uv(Vector2((x+1)*.5,t))
			s.add_vertex(Vector3(x*w,t-.32*t*t+.11*x*x*w,.75*t*t+.11*x*x*sin(PI*t)+.03*cos(x*7.)*t))
			if i and j:
				var k := 7*j+i
				for n: int in [k-8,k-7,k,k-8,k,k-1]:
					s.add_index(n)
	s.generate_normals()
	return s.commit()

func flower(parent: Node3D, p: Vector3, scale: float, m: Material, count := 13, tilt := 0.) -> void:
	for j in count:
		var rot := Basis(UP,j*2.4)*Basis(Vector3.RIGHT,tilt+.38*sin(j*1.84))
		stamp(parent,spray,m,p,Vector3.ONE*scale*(1.+.28*cos(7.*j)),rot)
		var tip := p+rot*Vector3(0,.68,.75)*scale*(1.+.28*cos(7.*j))
		stamp(parent,orb,rose if m == blush else mint,tip,Vector3.ONE*.044*scale)

# All walks, including the moving shade, are polar strips in the simulation's
# own coordinate system. Draw a curved edge instead of a chord over a gap.
func strip(parent: Node3D, m: Material, a: float, b: float, inner: float, outer: float, lift := 0., spiral := false) -> MeshInstance3D:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := ceili((b-a)*10)
	for i in count+1:
		var u := lerpf(a,b,float(i)/count)
		for j in 9:
			var r := lerpf(inner,outer,j/8.)
			if spiral:
				r = E.spine(u)+E.width(u)*r
			s.set_uv(Vector2(float(i)/count,j/8.))
			s.add_vertex(at(u,r,lift))
			if i and j:
				var k := 9*i+j
				for n: int in [k-10,k,k-1,k-10,k-9,k]:
					s.add_index(n)
	s.generate_normals()
	s.generate_tangents()
	return mesh_node(parent,s.commit(),m)

func cable(parent: Node3D, m: Material, a: float, b: float, r: float, lift: float, diameter: float) -> void:
	var count := ceili((b-a)*6)
	for n in count:
		rod(parent,m,at(lerpf(a,b,float(n)/count),r,lift),at(lerpf(a,b,(n+1.)/count),r,lift),diameter)

func terrace(a: float, b: float, inner: float, outer: float) -> void:
	strip(self,shell,a,b,inner,outer)
	for r: float in [inner,outer]:
		cable(self,brass,a,b,r,-.13,.28)
		cable(self,bevel,a,b,lerpf(r,(inner+outer)/2,.13),.004,.025)
	var n := ceili((b-a)*2)
	for i in n:
		var u := lerpf(a,b,float(i)/n)
		rod(self,ink,at(u,inner),at(u,outer),.028)
		for r: float in [inner+.1,outer-.1]:
			stamp(self,orb,bevel,at(u,r),Vector3(.09,.04,.09))

func sky() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("050c1e")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b6c8ff")
	env.ambient_light_energy = .32
	env.ssao_enabled = true
	env.ssao_radius = .64
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = .85
	env.fog_enabled = true
	env.fog_density = .027
	env.fog_light_color = Color("19213b")
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-52,-34,0)
	key.light_energy = 1.06
	key.light_color = Color("ffdebf")
	add_child(key)
	lamp(self,Vector3(-9,3,1),Color("ffc98a"),9,1.55)
	lamp(self,Vector3(0,2,-10),Color("86dfff"),11,3.)
	lamp(self,Vector3(10,-4,5),Color("d89dff"),14,2.8)

func chart(rng: RandomNumberGenerator) -> void:
	var center := UP*8.
	stamp(self,disc,ink,center,Vector3(74,.42,74))
	for i in 8:
		var r := 3.+3.5*i
		ring(self,brass,center-UP*.25,r)
		ring(self,ink,center-UP*.24,r)
		for j in 39:
			var rot := Basis(UP,j*TAU/39+i)
			var p := center+rot.z*(r+1.4)-UP*.3
			stamp(self,orb,pearl if j%6 else gold,p,Vector3.ONE*rng.randf_range(.045,.24))
			if j%4 == 1:
				rod(self,bevel,p,p+rot.x*1.15+rot.z*.59,.02)
	# A chipped gear on the arrival rim, with the pale ceramic repair.
	var gear := group(self,Vector3(-4.95,3.48,-2.22),Basis(Vector3.BACK,PI*.5))
	ring(gear,brass,Vector3.ZERO,2.62)
	ring(gear,bevel,Vector3.ZERO,2.47)
	ring(gear,gold,Vector3.ZERO,2.38)
	for i in 24:
		var b := Basis(UP,i*TAU/24+PI*.5)
		var tooth := b.z*2.84
		if i == 12:
			stamp(gear,brick,chalk,tooth-b.z*.11,Vector3(.37,.36,.32),b*Basis(UP,.25))
			stamp(gear,brick,brass,tooth+b.x*.14,Vector3(.13,.35,.54),b)
		else:
			stamp(gear,brick,brass,tooth,Vector3(.41,.36,.52),b)
		if i%4==0:
			rod(gear,brass,Vector3.ZERO,b.z*2.44,.13)
	stamp(gear,disc,shell,Vector3.ZERO,Vector3(1.5,.72,1.5))
	rod(gear,brass,-UP*.38,-UP*4.95,.33)
	for j in 7:
		ring(gear,bevel,UP*(.4+j*.12),.26)
	ring(gear,chalk,UP*.4,.59)
	for k in [-1,1]:
		rod(gear,brass,Vector3(k*2.33,0,.97),Vector3(k*4.1,0,2.2),.091)
	for i in 23:
		var rot := Basis(UP,TAU*i/23)
		var p := rot.z*rng.randf_range(25,36)
		var last := p+UP*8.
		for n in 12:
			var next := p+rot.z*(sin(n*.25)*6.-8.*exp(-n*.52))+UP*(6.-n*2.6)
			rod(self,shell,last,next,1.1+i%3)
			last = next
		var root := p-UP*rng.randf_range(1,9)
		rod(self,shell,root-UP*.26,root+rot.z*6.-UP*1.8,.55)
		flower(self,root,rng.randf_range(1.5,4),blush if i%3 else veil)
	for i in 520:
		var d := Basis(UP,i*2.4).z
		stamp(self,orb,pearl if i%4 else iris,d*rng.randf_range(18,38)+UP*rng.randf_range(-9,7),Vector3.ONE*rng.randf_range(.026,.11))
	heart = group(self,Vector3(0,1.2,0))
	flower(heart,Vector3.ZERO,4.4,veil,31,-.46)
	flower(heart,Vector3.ZERO,2.75,fan,25,.2)
	stamp(heart,orb,pearl,UP*.64,Vector3.ONE*1.6)
	for i in 39:
		var rot := Basis(UP,i*2.4)
		var last := rot.z*.49
		for n in 15:
			var next := rot.z*(.5+.65*sin(.39*n+i)+n*.13)-UP*(n*.67)
			rod(heart,iris if i%3 else mint,last,next,.022)
			last = next
		stamp(heart,orb,pearl,last,Vector3.ONE*.11)

func yoke() -> void:
	# Trace the same full-size sector on the gauze below the living floor.
	# Its rim, the overhead mirror and all cut beams share one polar angle.
	shade.shader = Shader.new()
	shade.shader.code = """shader_type spatial;
	render_mode unshaded;
	uniform float azimuth;
	uniform float half_arc;
	varying vec2 p;
	void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
	void fragment(){
		float a = atan(-p.y,-p.x);
		float dist = abs(a-azimuth)-half_arc;
		float thread = .12*sin(length(p)*31.+sin(a*28.+TIME));
		ALBEDO = mix(vec3(.015,.005,.047),vec3(.16,.32,.50),step(0.,dist))*(1.+thread);
		ALBEDO += vec3(.9,.58,.18)*exp(-abs(dist)*480.);
		ALPHA = .65;
	}"""
	shade.set_shader_parameter("half_arc",E.HALF*E.ARC)
	strip(daylight,shade,0.,8.,R-W-.4,R-W,-.35)
	strip(daylight,shade,0.,8.,R+W,R+W+.4,-.35)
	reflector = group(self)
	var half := E.HALF
	var underside := finish("20516c",.22,.3)
	underside.cull_mode = BaseMaterial3D.CULL_DISABLED
	strip(reflector,underside,-half,half,H+W,R+W+.4,3.45)
	for r: float in [H+W,R-.22,R+W+.4]:
		cable(reflector,brass,-half,half,r,3.45,.14)
		cable(reflector,gold,-half,half,r,3.36,.027)
	for n in 7:
		var u := lerpf(-half,half,n/6.)
		rod(reflector,bevel,at(u,H+W,3.42),at(u,R+W+.4,3.42),.076)
	rod(reflector,brass,at(0,H+W),at(0,H+W,3.5),.14)
	rod(reflector,bevel,at(0,H+W,2.),at(0,R,3.4),.095)
	for h in [.27,.37,2.18,2.23]:
		ring(reflector,bevel,at(0,H+W,h),.139)
	var p := at(0,H+W,1.22)
	ring(reflector,brass,p,.62,Basis(UP,.56)*FRONT)
	ring(reflector,gold,p,.55,Basis(UP,.56)*FRONT)
	for i in 24:
		var axis := (Basis(UP,.56)*FRONT*Basis(UP,i*TAU/24)).z
		rod(reflector,chalk if i==0 else brass,p+axis*.55,p+axis*.62,.036)
	stamp(reflector,orb,gold,p,Vector3.ONE*.28)
	grip = group(reflector,p,Basis(UP,.56))
	rod(grip,bevel,Vector3.LEFT*.59,Vector3.RIGHT*.59,.11)
	for signum in [-1,1]:
		stamp(grip,orb,gold,Vector3.RIGHT*.54*signum,Vector3.ONE*.17)
	cable(self,brass,0,E.LIMIT*.01,H+W,.18,.11)
	cable(self,gold,0,E.LIMIT*.01,H+W,.255,.03)

func gallery(j: int) -> void:
	var u: float = E.WELLS[j]+.5
	terrace(u-.5,u+.5,R-W,E.POCKET)
	strip(self,ink,u-.41,u+.41,R+W,E.POCKET,E.ARCH+.06)
	stamp(self,brick,shell,at(u,E.POCKET-.98,E.ARCH+.09),Vector3(2.23,.18,2.85),frame(u))
	for r: float in [R+W,E.POCKET]:
		cable(self,brass,u-.41,u+.41,r,E.ARCH+.06,.12)
		for k in [-1,1]:
			var side: float = u+k*.395
			rod(self,brass,at(side,r),at(side,r,E.ARCH+.06),.24)
			ring(self,bevel,at(side,r,1.18),.18)
			ring(self,mint,at(side,r,1.1),.15)
			ring(self,mint,at(side,r,1.03),.15)
	var b := frame(u)*Basis(Vector3.BACK,PI*.5)
	var middle := at(u,E.POCKET,.74)
	stamp(self,disc,shell,middle,Vector3(1.36,.22,1.36),b)
	ring(self,brass,middle+frame(u).x*.11,.67,b)
	ring(self,bevel,middle+frame(u).x*.12,.61,b)
	for n in 18:
		var axis := (b*Basis(UP,n*TAU/18)).z
		var stud := middle+frame(u).x*.13+axis*.635
		stamp(self,orb,chalk if n==5 else brass,stud,Vector3.ONE*.066)
		if n%3:
			rod(self,bevel,stud-axis*.06,stud-axis*.12,.013)
	for k in [-1,1]:
		var p := aperture(j,k)
		stamp(self,orb,pearl,p,Vector3.ONE*.23)
		ring(self,mint,p,.19,b)
	var cap := group(self,middle+frame(u).x*.22,frame(u))
	caps.append(cap)
	stamp(cap,disc,brass,Vector3.BACK*.39,Vector3(.48,.15,.48),Basis(Vector3.BACK,PI*.5))
	var end := Vector3.BACK*.39+Vector3.RIGHT*.08
	ring(cap,bevel,end,.2,Basis(Vector3.BACK,PI*.5))
	ring(cap,mint,end,.098,Basis(Vector3.BACK,PI*.5))
	rod(cap,bevel,Vector3.ZERO,Vector3.BACK*.39,.09)
	stamp(cap,orb,mint,Vector3.RIGHT*.08,Vector3.ONE*.15)
	lamp(self,at(u,E.POCKET-1.,.85),Color("5effdf"),3.6,1.4)
	flower(self,at(u,E.POCKET,1.44),2.,blush)
	for k in [-1,1]:
		flower(self,at(u+k*.34,E.POCKET-.6,1.46),.92,fan)

func aperture(j: int, side: int) -> Vector3:
	var u: float = E.WELLS[j]+.5
	return at(u,E.POCKET-.12,.74)+frame(u).z*.39*side

func shaft(parent: Node3D, a: Vector3, b: Vector3, width: float, m: Material) -> void:
	rod(parent,beam,a,b,width)
	rod(parent,m,a,b,.025)

func anemone(i: int) -> void:
	var u := i+.5
	var p := at(u,R)
	var bloom := group(self)
	petals[i] = bloom
	strip(bloom,leaf,i,i+1,R-W,R+W)
	for side in [-1,1]:
		flower(bloom,at(u,R+side*W,-.14),.52,fan,9)
		cable(bloom,mint,i,i+1,R+side*W,-.04,.064)
	if i == 7:
		strip(bloom,leaf,7.,9.,H-W,H+W)
		for side in [-1,1]:
			cable(bloom,mint,7.,9.,H+side*W,-.04,.065)
		rod(bloom,mint,at(u,R-W,-.12),at(u,H+W,-.1),.085)
	var bud := group(self)
	buds[i] = bud
	flower(bud,p-UP*.94,1.12,blush,14,.51)
	stamp(bud,orb,rose,p-UP*.33,Vector3(.35,.59,.35))
	rod(self,shell,p-UP*3.8,p-UP*.89,.25)
	ring(self,brass,p-UP*.92,.49)
	var hold := group(self)
	caught[i] = hold
	ring(hold,gold,p+UP*.035,.51)
	if i != 8:
		var top := Vector3(p.x,7.66,p.z)
		var stop := Vector3(p.x,3.45,p.z)
		ring(self,bevel,top,.49)
		stamp(self,orb,pearl,top,Vector3(.67,.23,.67))
		shaft(daylight,top,stop,.52,pearl)
		rays[i] = group(self)
		shaft(rays[i],stop,p,.52,pearl)
	if i not in [0,6]:
		var start := aperture(0 if i<4 else 1,1 if i in [1,4] else -1)
		leaks[i] = group(self)
		shaft(leaks[i],start,p,.25,gold)

func staircase() -> void:
	stair = group(self)
	for i in 36:
		var a := 9.+i/3.
		var b := 9.+(i+1.)/3.
		strip(stair,leaf,a,b,-1.,1.,0,true)
		var inside := at(a,E.spine(a)-E.width(a))
		var outside := at(a,E.spine(a)+E.width(a))
		if a >= 10.:
			rod(stair,shell,inside,outside,.066)
			rod(stair,bevel,inside+UP*.032,outside+UP*.032,.014)
			for k in [-1,1]:
				stamp(stair,orb,bevel,at(a,E.spine(a)+k*(E.width(a)-.24),.025),Vector3(.1,.045,.1))
		for k in [-1,1]:
			var p := at(a,E.spine(a)+k*E.width(a))
			var q := at(b,E.spine(b)+k*E.width(b))
			rod(stair,brass,p-UP*.13,q-UP*.13,.23)
			rod(stair,pearl,p,q,.037)
			rod(stair,bevel,p+UP*.33,q+UP*.33,.041)
			if i%3==0:
				rod(stair,brass,p,p+UP*.35,.076)
				flower(stair,p-UP*.15,.7,fan if k>0 else veil,7)
			if i%6==0:
				rod(stair,bevel,p,p+UP,.046)
				stamp(stair,orb,glow,p+UP,Vector3.ONE*.18)
	strip(self,shell,E.ROOF,E.END,-1.,1.,0,true)
	for k in [-1,1]:
		# Frame the two sides of the roof, clear of the onward footbridge.
		var p := at(22.83,6.3+k*2.65)
		p.x = -7.8 if k>0 else -.2
		rod(self,brass,p,at(22.83,6.3+k*2.65),.14)
		flower(self,p-UP*.3,1.3,blush)
		rod(self,brass,p,p+UP*3,.14)
		stamp(self,orb,gold,p+UP*2.83,Vector3(.52,.91,.52))
		ring(self,bevel,p+UP*2.83,.38)
		ring(self,brass,p+UP*2.83,.61,FRONT)
	lamp(self,at(22,6.3,2),Color("ffaf58"),6.,2.6)

func city(rng: RandomNumberGenerator) -> void:
	var sea := ShaderMaterial.new()
	sea.shader = Shader.new()
	sea.shader.code = """shader_type spatial;
	varying vec3 p;
	void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
	void fragment(){
		vec2 q = p.xz;
		float swell = sin(q.x*1.2+TIME)+sin(q.y*1.7-TIME+.7*sin(q.x));
		float glint = sin(q.y*17.+swell*3.+TIME*1.4)+sin(q.x*6.+swell*4.);
		float ray = pow(.5+.5*sin(q.x*.63+swell*.33),9.);
		ALBEDO = vec3(.005,.07,.12);
		EMISSION = vec3(.01,.19,.24)*(.42+.22*swell)+vec3(1.,.52,.23)*ray*pow(max(0.,glint*.5),4.);
		ROUGHNESS=.23;
	}"""
	stamp(self,disc,sea,Vector3(0,-15.4,0),Vector3(136,.4,136))
	windows.shader = Shader.new()
	windows.shader.code = """shader_type spatial;
	render_mode unshaded;
	uniform float wave;
	varying float light;
	void vertex(){
		vec3 p=MODEL_MATRIX[3].xyz;
		float start = .52*length(p.xz)/47.+.26*fract(p.y*2.17);
		light = smoothstep(start,start+.19,wave);
		VERTEX.xy *= .15+.85*light;
	}
	void fragment(){
		ALBEDO = mix(vec3(.1,.27,.51),vec3(2.3,1.04,.28),light);
	}"""
	lanterns = group(self)
	var cone := CylinderMesh.new()
	cone.height = 1.
	cone.top_radius = .04
	cone.radial_segments = 8
	for i in 61:
		var radius := rng.randf_range(17.5,44.)
		var rot := Basis(UP,i*2.4)
		# Leave the gap between the two roots open for the roof walk.
		if i == 34:
			rot = Basis(UP,.13)
		var p := rot.z*radius-UP*15.5
		var h := rng.randf_range(2.3,7.) if radius<26 else rng.randf_range(3,14)
		var w := rng.randf_range(2.1,4.8)
		if i == 0:
			p = Vector3(-13,-15.5,12)
			rot = Basis(Vector3.BACK,-.18)
			h = 12.5
			w = 5.8
		stamp(self,disc,ink if i%3 else shell,p+rot.y*h*.5,Vector3(w,h,w),rot)
		for j in ceili(h/1.65):
			var level := p+rot.y*(h-j*1.65)
			stamp(self,disc,brass,level,Vector3(w+.21,.12,w+.21),rot)
			for k in 10:
				if (k+i*3+j)%7 > 2 and i != 0:
					continue
				var face := rot*Basis(UP,k*TAU/10)
				var pane := level+face.z*w*.5-rot.y*.8
				stamp(lanterns,brick,windows,pane,Vector3(.32,.77,.09),face)
				stamp(lanterns,brick,ink,pane,Vector3(.34,.065,.11),face)
				stamp(self,orb,pearl,pane+face.z*.08,Vector3.ONE*.086)
		var roof := p+rot.y*h
		if i == 0:
			# The leaning library, with a reading stair and two taut stays.
			for j in 76:
				var turn := rot*Basis(UP,.141*j)
				var step := p+turn.z*3.28+rot.y*(.161*j)
				stamp(self,brick,brass,step,Vector3(.48,.09,1.1),turn)
				if j%3==0:
					rod(self,bevel,step+turn.z*.47,step+turn.z*.47+rot.y*.81,.05)
					stamp(self,orb,gold,step+turn.z*.47+rot.y*.81,Vector3.ONE*.106)
			for k in [-1,1]:
				rod(self,brass,roof+Vector3.BACK*k*2.,Vector3(-22,-15.,12+k*6),.13)
			lamp(self,Vector3(-6,-6,10),Color("ffbd83"),12.,4.)
		if i%3 or i==0:
			var spire := w*(1.32 if i%2 else .63)
			stamp(self,cone,shell,roof+rot.y*spire*.5,Vector3(w*1.24,spire,w*1.24),rot)
			for j in 6:
				var spoke := rot*Basis(UP,j*TAU/6)
				rod(self,brass,roof+spoke.z*w*.62,roof+rot.y*spire,.074)
			rod(self,brass,roof,roof+rot.y*(spire+1.),.087)
			stamp(self,orb,gold,roof+rot.y*(spire+1.),Vector3.ONE*.19)
		else:
			flower(self,roof,1.8,blush,9)
	# Lantern fish slip in and out of the upper windows.
	flock = group(self)
	for i in 19:
		var p := Vector3(rng.randf_range(10,15),rng.randf_range(-12.4,-7.8),rng.randf_range(-5,5))
		stamp(flock,orb,bevel,p,Vector3(.25,.34,.83))
		stamp(flock,orb,iris,p+Vector3.FORWARD*.42,Vector3(.1,.49,.32))
		stamp(flock,orb,mint,p+Vector3.BACK*.31,Vector3.ONE*.18)

func build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1207
	orb.radial_segments = 12
	orb.rings = 6
	disc.height = 1.
	disc.radial_segments = 24
	hoop.rings = 48
	hoop.ring_segments = 6
	hoop.inner_radius = .959
	hoop.outer_radius = 1.041
	spray = blade()
	beam.shader = Shader.new()
	beam.shader.code = """shader_type spatial;
	render_mode unshaded, blend_add;
	varying vec3 p;
	void vertex(){p=VERTEX;}
	void fragment(){
		float band=pow(max(0.,dot(NORMAL,VIEW)),3.);
		ALBEDO=vec3(.45,.72,1.);
		ALPHA=band*(.26+.05*sin(p.y*47.+TIME*1.7));
	}"""
	daylight = group(self)
	sky()
	chart(rng)
	terrace(E.START,7,H-W,H+W)
	terrace(E.START,0,R-W,R+W)
	terrace(E.START,-.28,H+W,R-W)
	var lintel := at(-.12,R,E.ARCH+.12)
	stamp(self,brick,brass,lintel,Vector3(3.85,.24,.45),frame(-.12))
	for k in [-1,1]:
		rod(self,brass,at(-.12,R+k*W),at(-.12,R+k*W,E.ARCH+.17),.23)
		flower(self,at(-.12,R+k*W,1.53),.7,fan,8)
	for h in [1.38,1.47]:
		rod(self,mint,at(-.12,R-W,h)+Vector3.BACK*.23,at(-.12,R+W,h)+Vector3.BACK*.23,.038)
	for j in 2:
		gallery(j)
	yoke()
	for i in E.BUDS:
		anemone(i)
	staircase()
	city(rng)
	bake()

func update(data: E, delta: float, players := PackedVector2Array()) -> void:
	time += delta
	var mirror := data.mirror*.01
	if data.towing and not players.is_empty():
		mirror = clampf(E.unit(players[0]),0.,E.LIMIT*.01)
	reflector.basis = frame(mirror)
	shade.set_shader_parameter("azimuth",mirror*E.ARC)
	grip.basis = Basis(UP,.56)*Basis(Vector3.BACK,PI*.5 if data.towing else .0)
	for i in E.BUDS:
		# Clip the light at the visible rim. Walkable petals follow the server.
		var overhead: bool = data.stage < 3 and i != 8 and absf(i+.5-mirror) > E.HALF+.000001
		var out := data.open(i)
		petals[i].visible = out
		buds[i].visible = not out
		caught[i].visible = out and data.stage < 3 and (overhead or data.stray(i))
		if rays.has(i):
			rays[i].visible = overhead
		if leaks.has(i):
			leaks[i].visible = data.stray(i)
	for j in 2:
		caps[j].basis = frame(E.WELLS[j]+.5)*Basis(Vector3.RIGHT,PI if data.caps & (1<<j) else 0.)
	stair.visible = data.stage == 3
	daylight.visible = not stair.visible
	lanterns.visible = stair.visible
	# A wave of kitchen lights follows the opening. Restore settled on join.
	if not stair.visible:
		awaken = 0.
	elif awaken < 0.:
		awaken = 1.
	else:
		awaken = minf(1.,awaken+delta*.23)
	windows.set_shader_parameter("wave",awaken)
	heart.rotation.y = time*.037
	heart.position.y = 1.2+.23*sin(time*.77)
	flock.rotation.y = time*.15
	flock.position.y = .45*sin(time)
