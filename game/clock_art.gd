extends Node3D

const Body = preload("res://body.gd")
const Clock = preload("res://clock.gd")
const Patina = preload("res://patina.gd")
const UP := Vector3.UP
const FRONT := Basis(Vector3.RIGHT,PI/2)
var ink := enamel("14263c")
var tile := enamel("245068")
var jade := enamel("277776")
var brass := enamel("ca803e",0,.62)
var gold := enamel("ffd799",0,.48)
var ivory := enamel("cbd4bc")
var amber := enamel("ff9a36",2.1)
var aqua := enamel("3df6df",1.55)
var star := enamel("d1edff",3.2)
var lilac := enamel("c792ff",1.7)
var warning := enamel("ff6944",1.8)
var box := BoxMesh.new()
var globe := SphereMesh.new()
var drum := CylinderMesh.new()
var hoops := {}
var batches := {}
var time := 0.
var turning := Vector2.ZERO
var elbows: Array[Node3D] = []
var bearings: Array[Node3D] = []
var gates: Array[Node3D] = []
var rails: Array[Node3D] = []
var locks: Array[Node3D] = []
var pressure: Array[Node3D] = []
var chains: Dictionary[int,Node3D] = {}
var halves: Array[Node3D] = []
var reels: Array[Node3D] = []
var motes: Array[Node3D] = []
var gears: Array[Node3D] = []
var pinions: Array[Node3D] = []
var scroll_lights: Array[Node3D] = []
var shadows: Array[Node3D] = []
var chart: Node3D
var clutch: Node3D
var lens: Node3D
var ear: Node3D
var song: Node3D

func enamel(hex: String, glow := 0., metal := .14) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.roughness = .47
	m.metallic = metal
	if glow:
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = glow
	else:
		Patina.apply(m,Patina.BRONZE if metal > .3 else Patina.CERAMIC)
	return m

func group(p := Vector3.ZERO, rot := Basis.IDENTITY, parent: Node3D = self) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.transform = Transform3D(rot,p)
	return node

static func at(p: Vector2, h := 0.) -> Vector3:
	return Vector3(p.x,Clock.height(p)+h,p.y)

# Batch in the moving part's local frame. A whole elbow moves as one object.
func part(parent: Node3D, mesh: Mesh, mat: Material, p: Vector3, size: Vector3, rot := Basis.IDENTITY) -> void:
	if not batches.has(parent):
		batches[parent] = {}
	var key := [mesh,mat]
	if not batches[parent].has(key):
		batches[parent][key] = []
	batches[parent][key].append(Transform3D(rot.scaled_local(size),p))

func flush() -> void:
	for parent: Node3D in batches:
		for key: Array in batches[parent]:
			var items: Array = batches[parent][key]
			var mm := MultiMesh.new()
			mm.mesh = key[0]
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.instance_count = items.size()
			for i in items.size():
				mm.set_instance_transform(i,items[i])
			var node := MultiMeshInstance3D.new()
			parent.add_child(node)
			node.multimesh = mm
			node.material_override = key[1]
			if key[1] not in [brass,ink,ivory,tile,jade]:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batches.clear()

func ring(parent: Node3D, mat: Material, p: Vector3, r: float, wire: float, rot := Basis.IDENTITY, stretch := 1.) -> void:
	var ratio := snappedf(wire/r,.002)
	if not hoops.has(ratio):
		var torus := TorusMesh.new()
		torus.inner_radius = 1-ratio
		torus.outer_radius = 1+ratio
		torus.ring_segments = 8
		torus.rings = 14 if r < .25 else (40 if r < 2 else 96)
		hoops[ratio] = torus
	part(parent,hoops[ratio],mat,p,Vector3(r,r,r*stretch),rot)

func rod(parent: Node3D, mat: Material, a: Vector3, b: Vector3, diameter: float) -> void:
	part(parent,drum,mat,(a+b)/2,Vector3(diameter,a.distance_to(b),diameter),Basis(Quaternion(UP,a.direction_to(b))))

func lamp(parent: Node3D, p: Vector3, mat: StandardMaterial3D, reach: float, power: float) -> void:
	var light := OmniLight3D.new()
	light.position = p
	light.light_color = mat.albedo_color
	light.light_energy = power
	light.omni_range = reach
	parent.add_child(light)

func gear(parent: Node3D, radius: float, count: int, light: Material) -> void:
	ring(parent,brass,Vector3.ZERO,radius,.044*radius)
	ring(parent,gold,Vector3.ZERO,radius*.93,.012*radius)
	ring(parent,light,Vector3.ZERO,radius*.84,.007*radius)
	for i in count:
		var b := Basis(UP,TAU*i/count)
		part(parent,box,brass,b.z*radius*1.05,Vector3(2.65/count,.064,.11)*radius,b)
		if i%4 == 0:
			part(parent,box,gold,b.z*radius*.89,Vector3(.018,.04,.13)*radius,b)

func observatory() -> void:
	var sky := ShaderMaterial.new()
	sky.shader = Shader.new()
	sky.shader.code = """shader_type sky;
	float hash(vec2 p){return fract(sin(dot(p,vec2(43.17,17.41)))*13716.23);}
	void sky(){
		vec3 d = EYEDIR;
		float v = d.y+.31*d.x+.12*sin(d.z*5.);
		float veil = sin(18.*v+4.*sin(d.x*7.)+cos(d.z*11.));
		float dust = .56+.21*veil+.14*sin(33.*d.z+v*34.+veil)+.09*cos(v*96.+veil*4.);
		vec3 c = vec3(.003,.008,.033)+vec3(.05,.032,.137)*exp(-abs(v)*3.);
		c += mix(vec3(.09,.22,.35),vec3(.42,.087,.16),d.x*.5+.5)*dust*exp(-abs(v-.16)*8.);
		vec2 cell = vec2(atan(d.x,d.z),asin(d.y))*201.;
		float point = smoothstep(.978,1.,hash(floor(cell)))*(1.-smoothstep(.02,.19,length(fract(cell)-.5)));
		COLOR = c + vec3(.72,.86,1.)*point*2.;
	}"""
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("aacfff")
	env.ambient_light_energy = .47
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = .83
	env.fog_enabled = true
	env.fog_density = .009
	env.fog_light_color = Color("262456")
	env.fog_sky_affect = .07
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-39,138,0)
	sun.light_color = Color("ffddb2")
	sun.light_energy = 1.8
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60
	add_child(sun)
	# A marbled primary hangs inside the tilted meridian. Bronze ribs continue
	# into the dark under the chamber, with a second orrery far below the floor.
	var focus := Vector3(0,13,-70)
	var marble := ShaderMaterial.new()
	marble.shader = Shader.new()
	marble.shader.code = """shader_type spatial;
	varying vec3 p;
	void vertex(){p=VERTEX;}
	void fragment(){
		float y = p.y*47.+sin(13.*p.x+TIME*.1)+sin(8.*p.z);
		float t = .5+.3*sin(y+sin(2.*y))+.2*sin(4.*y);
		float day = smoothstep(-.2,.35,dot(normalize(p),normalize(vec3(.8,.5,-.22))));
		float edge = pow(1.-max(0.,dot(NORMAL,VIEW)),3.);
		ALBEDO = vec3(.018,.008,.04);
		EMISSION = mix(vec3(.26,.038,.091),vec3(2.2,.85,.29),t)*day+vec3(1.55,.69,.44)*edge;
	}"""
	var sphere := SphereMesh.new()
	sphere.radial_segments = 96
	sphere.rings = 48
	part(self,sphere,marble,focus,Vector3.ONE*31)
	for i in 7:
		ring(self,gold if i%3 else amber,focus,19+i*.57,.052 if i%2 else .18,Basis(Vector3.BACK,.36)*Basis(Vector3.RIGHT,-.16))
	for i in 3:
		var axis := group(focus,Basis(Vector3.BACK,.4*i)*Basis(Vector3.RIGHT,1.43-.27*i))
		gears.append(axis)
		gear(axis,24+i*4,80,brass)
		part(axis,globe,ivory,Vector3(24+i*4,0,0),Vector3.ONE*(2+i))
	gear(group(Vector3(0,-35,0)),39,96,aqua)
	var rng := RandomNumberGenerator.new()
	rng.seed = 408
	for i in 1800:
		var p := Vector3(rng.randf_range(-65,65),rng.randf_range(-53,36),rng.randf_range(-58,40))
		if absf(p.y)>7:
			part(self,globe,star if i%6 else amber,p,Vector3.ONE*rng.randf_range(.024,.15))
	for side: int in [-1,1]:
		for i in 7:
			var base := Vector3(side*(59+i*.83),-38,-26+9*i)
			var previous := base
			for j in range(1,23):
				var a := j*PI/44
				var q := Vector3(base.x*cos(a),-38+(65+3*sin(i))*sin(a),base.z-5*sin(2*a))
				rod(self,ink,previous,q,2.8)
				rod(self,brass,previous+Vector3(-side*1.3,-.8,0),q+Vector3(-side*1.3,-.8,0),.32)
				previous = q

func chain(parent: Node3D, a: Vector3, b: Vector3, width: float) -> void:
	var count := roundi(a.distance_to(b)/(width*2.48))
	var rot := Basis(Quaternion(Vector3.BACK,a.direction_to(b)))
	for i in count:
		var spin := rot*Basis(Vector3.BACK,.18+PI*.5*(i%2))
		ring(parent,brass if i%4 else gold,a.lerp(b,(i+.5)/count),width,width*.24,spin,1.6)

func control(w: int, node: int, sign_turn: int) -> void:
	var p := at(Clock.handle(w,node,sign_turn))
	var inkling := amber if sign_turn>0 else aqua
	var y := (5.8 if node != Clock.HUB else 7.4)-p.y
	var grip := group(p)
	chains[Clock.grip_id(w,node,sign_turn)] = grip
	chain(grip,UP*.2,UP*y,.105)
	for height in [.54,1.32,y]:
		part(grip,drum,brass,UP*height,Vector3(.41,.19,.41))
		ring(grip,inkling,UP*height,.21,.025)
	# Outward-facing arrowheads around an opaque enamel sleeve. The two
	# grips also differ by touch marks cut into the brass collars.
	part(grip,drum,ink,UP*.93,Vector3(.47,.68,.47))
	for i in 6:
		var b := Basis(UP,i*TAU/6)
		var point := b.z*.242+UP*.93+b.x*.08*sign_turn
		for s in [-1,1]:
			rod(grip,inkling,point,point-b.x*.146*sign_turn+UP*.15*s,.057)
		for j in (1 if sign_turn>0 else 2):
			part(grip,box,ivory,UP*(.76-.07*j)+b.z*.24,Vector3(.105,.038,.025),b)
	var top := p+UP*y
	var axle := at(Clock.center(w),8)
	rod(self,brass,top,axle,.095)
	part(self,globe,brass,top,Vector3.ONE*.44)
	part(self,drum,brass,p-UP*.15,Vector3(.96,.34,.96))
	ring(self,gold,p,.48,.049)

func bridge(w: int) -> void:
	var origin := at(Clock.center(w))
	var hub := group(origin)
	bearings.append(hub)
	for i in 4:
		part(hub,drum,[brass,ink,gold,tile][i],UP*(-.52+i*.04),Vector3(6.-.24*i,.83,6.-.24*i))
	for r in [1.,1.22,2.38,2.79]:
		ring(hub,gold,UP*.04,r,.033)
	for j in 48:
		var b := Basis(UP,j*TAU/48)
		part(hub,box,brass,b.z*2.1+UP*.04,Vector3(.064,.045,.47 if j%4==0 else .19),b)
	var seam := group(origin)
	pressure.append(seam)
	ring(seam,star,UP*.045,2.49,.039)
	ring(seam,star,UP*.045,1.29,.03)
	part(hub,globe,ivory,UP*.025,Vector3(1.92,.12,1.92))
	part(self,drum,ink,origin-UP*12,Vector3(2.7,23,2.7))
	for j in 7:
		ring(self,brass,origin-UP*(1.4+j*1.6),2.3-j*.13,.21)
	gear(group(origin-UP*1.75),Clock.RADIUS,64,brass)
	var shadow := group(origin)
	shadows.append(shadow)
	for i in 2:
		var b := Basis(UP,-i*PI/2)
		part(shadow,box,ink,-b.z*10.64+UP*.058,Vector3(3.7,.024,1.13),b)
		part(shadow,box,amber,-b.z*11.18+UP*.077,Vector3(3.7,.04,.058),b)
	var arm := group(origin)
	elbows.append(arm)
	var rail := group(Vector3.ZERO,Basis.IDENTITY,arm)
	rails.append(rail)
	for index in 2:
		var b := Basis(UP,-index*PI/2)
		var tint := amber if w == 0 else aqua
		for j in 15:
			var p := -b.z*(2.75+j*.5)
			part(arm,box,tile if j%3 else jade,p-UP*.155,Vector3(2*Clock.WIDTH,.31,.49),b)
			part(arm,box,tint,p+UP*.018,Vector3(.113,.025,.47),b)
			for side: int in [-1,1]:
				var nail := p+b.x*side*1.54
				part(arm,box,brass,nail+UP*.008,Vector3(.35,.036,.49),b)
				part(arm,globe,gold,nail+UP*.025,Vector3(.11,.07,.11))
		for side: int in [-1,1]:
			var edge := -b.z*6.26+b.x*side*1.88
			part(rail,box,brass,edge-UP*.26,Vector3(.14,.71,7.46),b)
			part(rail,box,tint,edge+UP*.105,Vector3(.078,.025,7.46),b)
			rod(arm,brass,edge+b.z*3.5-UP*1.8,edge-b.z*3.4-UP*.4,.24)
	for side: int in [-1,1]:
		control(w,Clock.HUB,side)
	var axle := group(origin+UP*8)
	gear(axle,2.6,24,gold)
	lamp(self,origin+UP*4,amber if w==0 else aqua,10,3.)
	var spark := group()
	motes.append(spark)
	part(spark,globe,star,Vector3.ZERO,Vector3.ONE*.34)
	ring(spark,gold,Vector3.ZERO,.32,.025,FRONT)
	lamp(spark,UP*.3,star,3,1.5)

func plank(parent: Node3D, a: Vector2, b: Vector2, width: float, mat: Material, rim: Material) -> void:
	var p := (at(a)+at(b))*.5
	var axis := Basis.looking_at(at(b)-at(a))
	var length := at(a).distance_to(at(b))
	part(parent,box,mat,p-UP*.17,Vector3(width,.34,length-.007),axis)
	for side: int in [-1,1]:
		var edge := p+axis.x*side*(.5*width-.19)
		part(parent,box,brass,edge,Vector3(.36,.055,length),axis)
		part(parent,box,rim,edge+UP*.036,Vector3(.049,.023,length),axis)
		part(parent,globe,gold,edge+axis.x*.104+UP*.028,Vector3(.074,.043,.074))

func dock(w: int, node: int) -> void:
	var p := Clock.stop(w,node)
	var b := Basis(UP,-node*PI/2)
	var base := at(p)
	for j in 12:
		var a := p+Vector2.RIGHT*(.5*j-3)
		plank(self,a,a+Vector2.RIGHT*.5,6,ink if j%3 else tile,gold)
	for direction: int in [-1,1]:
		control(w,node,direction)
	var gate := group(at(Clock.center(w)),b)
	gates.append(gate)
	for i in 9:
		for radius in [2.76,10.22]:
			var tooth := Vector3((i-4)*.41,0,-radius)
			part(gate,box,brass,tooth,Vector3(.36,.52,.22))
			part(gate,box,warning,tooth+UP*.27,Vector3(.29,.035,.18))
	# Four silhouettes, always in the same order. No letters or compass.
	var signet := group(base+UP*4.05,b)
	part(signet,drum,ink,Vector3.ZERO,Vector3(2.8,.048,2.8),FRONT)
	ring(signet,brass,Vector3.ZERO,1.43,.127,FRONT)
	ring(signet,gold,Vector3.ZERO,1.27,.04,FRONT)
	for side: int in [-1,1]:
		rod(signet,gold,Vector3(.75*side,1.23,0),Vector3(3*side,1.8,0),.075)
	match node:
		Clock.NORTH:
			for i in 6:
				rod(signet,star,Vector3((i-3)*.29,.71 if i%2==0 else -.15,0),Vector3((i-2)*.29,.71 if i%2 else -.15,0),.135)
			part(signet,box,star,Vector3(0,-.43,0),Vector3(1.68,.18,.16))
			var iris := group(base+Vector3(0,0,-2.69))
			locks.append(iris)
			for i in 15:
				var h := 3.1-.12*absf(i-7)
				part(iris,box,brass if i%2 else ink,Vector3((i-7)*.4,h*.5,0),Vector3(.39,h,.25))
			for r in [.74,1.14]:
				ring(iris,gold,UP*1.51,r,.056,FRONT)
		Clock.EAST:
			part(signet,globe,amber,Vector3.ZERO,Vector3(.89,.89,.27))
			for i in 9:
				var ray := Vector3(cos(i*PI/8),sin(i*PI/8),0)
				rod(signet,amber,ray*.63,ray*1.04,.091)
			rod(signet,amber,Vector3(-1,-.24,0),Vector3(1,-.24,0),.18)
		Clock.SOUTH:
			for i in 4:
				part(signet,box,ivory,Vector3(.42*i-.63,.34*i-.51,0),Vector3(.45,.25,.17))
		Clock.WEST:
			for i in 17:
				var angle := (i/16.-.5)*4.25
				part(signet,globe,aqua,Vector3(-cos(angle)*.75,sin(angle)*.85,0),Vector3.ONE*(.42-.036*absf(i-8)))

func outer(w: int) -> void:
	var tint := amber if w == 0 else aqua
	var sign_x := w*2-1
	for i in 24:
		var t := 3+i*.25
		var p := Clock.groove(w,t)
		var q := Clock.groove(w,t+.25)
		var start := Vector2(p.x,Clock.groove(w,t+.125).y)
		plank(self,start,start+Vector2(sign_x*.25,0),3.56,jade if i%2 else tile,tint)
		rod(self,tint,at(p,.04),at(q,.04),.072)
		if w == 1 and i%2==0:
			var top := at(p,1.48)
			part(self,box,ink,top,Vector3(.49,.26,3.78))
			for side: int in [-1,1]:
				var edge := top+Vector3(0,0,side*1.84)
				rod(self,brass,edge,edge-UP*1.71,.21)
				part(self,box,gold,edge-UP*.43,Vector3(.36,.048,.71))
	var end := at(Clock.groove(w,8))
	ring(self,tint,end+UP*.061,.87,.05)
	lamp(self,end+UP*.87,tint,6,1.35)
	if w == 0:
		lens = group(end+Vector3(-1.61,2.97,0),Basis(Vector3.BACK,PI/2))
		for i in 4:
			ring(lens,brass if i%2 else amber,UP*(i*.18),2.24-i*.18,.09)
		part(lens,globe,jade,Vector3.ZERO,Vector3(3.22,.37,3.22))
		for i in 3:
			ring(lens,aqua,UP*.18,.63+.34*i,.038)
		part(lens,globe,star,UP*.2,Vector3.ONE*.49)
		rod(self,brass,end+Vector3(-1.61,-1,0),end+Vector3(-1.61,2.,0),.42)
	else:
		ear = group(end+Vector3(1.4,.75,0),Basis(Vector3.BACK,PI/2))
		gear(ear,.57,16,aqua)
		gear(group(Vector3(.11,.07,0),Basis.IDENTITY,ear),.31,12,amber)
		for i in 8:
			var spiral := end+Vector3(2.6+i*.39,1.7+i*.16,0)
			ring(self,brass if i%2 else ivory,spiral,1.76+.22*i,.16,Basis(Vector3.BACK,PI/2))

func crossing() -> void:
	for role in 2:
		var tint := amber if role == 0 else aqua
		for side in 2:
			var deck := group()
			halves.append(deck)
			for j in 10:
				var p := Vector2((side*2-1)*j*.5,Clock.TRACK[role])
				var q := p+Vector2((side*2-1)*.5,0)
				plank(deck,p,q,2.62,tile if j%2 else jade,tint)
				if j%2:
					continue
				for n in role+1:
					part(deck,box,tint,at((p+q)*.5,.054)+Vector3((n-.5*role)*.14,0,.72),Vector3(.071,.031,.32))
				for s in [-1,1]:
					rod(deck,tint,at(p.lerp(q,.72 if side!=role else .28),.049),at(p.lerp(q,.28 if side!=role else .72),.049)+Vector3(0,0,.34*s),.049)
		var reel := group(at(Vector2((role*2-1)*5.2,Clock.TRACK[role]),-.51),FRONT)
		reels.append(reel)
		part(reel,drum,brass,Vector3.ZERO,Vector3(.8,2.6,.8))
		for s in [-1,1]:
			ring(reel,tint,UP*1.22*s,.5,.052)
	# A pierced sheet seen from above and below, with two paths behind it.
	chart = group(Vector3(0,.93,0))
	var sheet := ShaderMaterial.new()
	sheet.shader = Shader.new()
	sheet.shader.code = """shader_type spatial;
	render_mode cull_disabled;
	void fragment(){
		vec2 q = (UV-.5)*vec2(8.,4.);
		q.x = abs(q.x)-2.;
		float r = length(q);
		float ink = min(abs(r-1.32),abs(r-1.46));
		bool route = (q.x>=-.1 && abs(q.y)<.15) || (q.y<=.1 && abs(q.x)<.15);
		float hole = length(fract(q*2.+.5)-.5);
		if(route && hole<.2){discard;}
		ALBEDO = mix(vec3(.024,.059,.095),vec3(.72,.31,.09),1.-smoothstep(.013,.035,ink));
		EMISSION = vec3(.72,.52,.24)*float(route)*.3;
	}"""
	var page := PlaneMesh.new()
	page.size = Vector2(8,4)
	part(chart,page,sheet,Vector3.ZERO,Vector3.ONE)
	for side: int in [-1,1]:
		var tint := amber if side<0 else aqua
		var dot := group(Vector3.ZERO,Basis.IDENTITY,chart)
		scroll_lights.append(dot)
		part(dot,globe,star,Vector3.ZERO,Vector3.ONE*.21)
		var joint := Vector3(side*2,-.12,0)
		rod(chart,tint,joint+Vector3(side*1.58,0,0),joint,.079)
		rod(chart,tint,joint,joint+Vector3(0,0,-1.58),.079)
		rod(chart,brass,Vector3(side*4,0,-2.2),Vector3(side*4,0,2.2),.25)
		chain(self,Vector3(-Clock.OFFSET,8+side*.31,side*2),Vector3(Clock.OFFSET,8+side*.31,-side*2),.21)
	clutch = group(Vector3(0,5,0),Basis(Vector3.RIGHT,-PI/2))
	for side: int in [-1,1]:
		var wheel := group(Vector3(side*1.44,0,0),Basis.IDENTITY,clutch)
		gear(wheel,1.34,24,amber if side>0 else aqua)
		pinions.append(wheel)
		for i in 6:
			var b := Basis(UP,i*TAU/6)
			rod(wheel,brass,Vector3.ZERO,b.z*1.28,.15)
		part(wheel,drum,ivory,Vector3.ZERO,Vector3(.47,.54,.47))
		chain(clutch,Vector3(side*1.44,0,1.32),Vector3(side*Clock.OFFSET,0,3.35),.126)

func build() -> void:
	globe.radial_segments = 12
	globe.rings = 6
	drum.radial_segments = 24
	drum.height = 1
	drum.rings = 0
	observatory()
	for w in 2:
		bridge(w)
		for node in 4:
			dock(w,node)
		outer(w)
		for z in range(-22,28):
			if z >= -16 and z < 16:
				continue
			var p := Vector2(Clock.center(w).x,z)
			plank(self,p,p+Vector2.DOWN,6,tile if z%3 else ink,gold)
		for z in [-13,13,21]:
			lamp(self,at(Vector2(Clock.center(w).x,z),3.2),gold,8.,2.3)
	crossing()
	for p: Vector2 in Clock.RECORDS:
		var base := at(p)
		rod(self,brass,base,base+UP*.93,.21)
		ring(self,lilac,base+UP, .39,.041,FRONT)
		for i in 5:
			part(self,box,lilac,base+Vector3(.108*(i-2),1,0),Vector3(.043,.17+.35*absf(sin(i*2)),.065))
	song = group()
	var water := ShaderMaterial.new()
	water.shader = Shader.new()
	water.shader.code = """shader_type spatial;
	varying vec2 p;
	void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
	void fragment(){
		float f = sin(p.x*3.+sin(p.y*1.9+TIME))+sin(4.*p.y+sin(p.x+TIME*.7));
		ALBEDO=vec3(.006,.09,.17);
		EMISSION=vec3(.013,.46,.53)*pow(abs(f)*.5,6.);
		ROUGHNESS=.29;
	}"""
	var basin := Vector3(0,-4.8,-87)
	var bowl := CylinderMesh.new()
	bowl.height = 1
	bowl.radial_segments = 112
	part(self,bowl,water,basin,Vector3(100,.2,100))
	part(self,bowl,ink,basin-UP*1.3,Vector3(100,2.5,100))
	for i in 3:
		ring(self,brass,basin-UP*i*.86,50,.25)
	for i in range(-16,17):
		var b := Basis(UP,TAU*i/104)
		part(self,box,brass,basin+b.z*50-UP*1.24,Vector3(.68,2.6,.78),b)
		part(self,globe,aqua,basin+b.z*50-UP*.93,Vector3.ONE*.88)
	for i in 34:
		var p := Vector2(0,-22-i*.5)
		plank(self,p,p+Vector2.UP*.5,Clock.deck_width(p.y)*2,jade if i%4 else tile,star)
		for side: int in [-1,1]:
			var q := at(Vector2(side*maxf(2.85,21-i*.78),p.y),1.6+sin(i*.36)*.5)
			part(song,globe,amber if side<0 else aqua,q,Vector3.ONE*(.26 if i%7 in [0,3] else .086))
	for i in 6:
		var q := Vector3(0,-3,-40-3*i)
		ring(self,brass,q,5+.41*i,.31,FRONT)
		ring(self,aqua,q,4.6+.41*i,.05,FRONT)
	lamp(self,Vector3(0,1,-37),aqua,17,5)
	flush()

func update(data: Clock, players: PackedVector2Array, delta: float) -> void:
	time += delta
	var snap := delta == 0
	for i in gears.size():
		gears[i].rotate_object_local(UP,delta*(.018+i*.012)*(-1 if i%2 else 1))
	for w in 2:
		turning[w] = Body.countdown(turning[w],absi(data.turning[w]),delta)
	for w in 2:
		var motion := data.turning[w]
		var fraction := smoothstep(.09,.92,1.-turning[w]/Clock.TURN)
		var angle := data.pose[w]+signi(motion)*fraction
		elbows[w].rotation.y = -PI*.5*angle
		pinions[w].rotation.y = (1-2*w)*PI*.5*angle
		shadows[w].visible = motion != 0
		shadows[w].rotation.y = -PI*.5*(angle+signi(motion)*.026*sin(PI*fraction))
		var shake := .049*sin(time*76)*data.rattle[w]/24
		rails[w].position.y = shake
		var pressed := false
		for role in 2:
			if data.wheel(role) == w and Clock.fixed(players[role],w) == Clock.HUB:
				pressed = true
		pressure[w].visible = pressed and data.stage >= 2
		var depth := -.075 if pressed else 0.
		bearings[w].position.y = depth if snap else move_toward(bearings[w].position.y,depth,.43*delta)
		for i in 4:
			var gate := gates[4*w+i]
			gate.visible = motion != 0
			gate.position.y = .08+shake
		for i in 10:
			var grip := chains[w*10+i]
			var index := data.source.find(w*10+i)
			var draw := sin(PI*turning[index]/Clock.TURN) if index != -1 else 0.
			grip.position.y = Clock.height(Vector2(grip.position.x,grip.position.z))-.34*draw
			grip.rotation.z = shake
		var y := -3.61 if data.stage == 3 else (-.64 if pressure[w].visible else 0.)
		locks[w].position.y = y if snap else move_toward(locks[w].position.y,y,delta*6)
		var spark := motes[w]
		spark.visible = data.catches & (1<<w) and data.open(w,Clock.OUTER[w])
		var t := fmod(time*.36,1.)
		var route := Clock.stop(w,Clock.OUTER[w]).lerp(Clock.center(w),minf(t*2,1))
		if t > .5:
			var dock := Clock.NORTH if data.open(w,Clock.NORTH) else Clock.SOUTH
			route = Clock.center(w).lerp(Clock.stop(w,dock),2*t-1)
		spark.position = at(route,.32+.16*sin(TAU*t))
		for role in 2:
			var half := halves[role*2+w]
			var wound := data.crossed & (1<<role)
			var extent := 1. if (data.catches & (1<<w)) and not wound else .001
			half.scale.x = extent if snap or (data.catches == 3 and not wound) else move_toward(half.scale.x,extent,delta*1.7)
			half.position.x = (1-half.scale.x)*(w*2-1)*5.
			half.visible = half.scale.x > .01
		reels[w].rotation.z = PI*4*halves[2*w+w].scale.x
	chart.visible = data.catches == 3
	var spread := 1. if data.stage >= 2 else .036
	chart.scale.x = spread if snap else move_toward(chart.scale.x,spread,delta*1.5)
	var rise := .93 if data.stage>=2 else -1.78
	chart.position.y = rise if snap else move_toward(chart.position.y,rise,delta*6.)
	for w in 2:
		var t := clampf(fmod(time*.44+.5*w,1.)*2.,0.,1.)
		scroll_lights[w].position = Vector3((w*2-1)*(2.+1.58*maxf(0,1-2*t)),-.15,-1.58*maxf(0,2*t-1))
	var engage := 4.65 if data.stage>=2 else 12.
	clutch.visible = data.stage >= 2
	clutch.position.y = engage if snap else move_toward(clutch.position.y,engage,delta*6.)
	song.visible = data.stage == 3
	var tilt := clampf((-players[0].x-36)/5.,0,1) if not data.catches & 1 else 1.
	lens.rotation.z = PI/2-.78*tilt
	ear.rotate_object_local(UP,delta*(1.8 if data.catches & 2 else .19+sin(8*time)))
