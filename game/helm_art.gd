extends Node3D

const Body = preload("res://body.gd")
const Helm = preload("res://helm.gd")
const Patina = preload("res://patina.gd")
const UP := Vector3.UP
const FRONT := Basis(Vector3.RIGHT,PI/2)
var ink := paint("10233b")
var tile := paint("205064")
var shell := paint("d8c7ad")
var jade := paint("258584")
var bronze := paint("c07b47",0,.64)
var gold := paint("ffcf88",0,.48)
var red := paint("ed3844",.36)
var rose := paint("bc5260")
var amber := paint("ff932a",2.3)
var mint := paint("46ffdc",1.85)
var white := paint("ffe5a4",2.6)
var blue := paint("66bcff",1.65)
var basalt := paint("283453")
var box := BoxMesh.new()
var orb := SphereMesh.new()
var drum := CylinderMesh.new()
var peak := CylinderMesh.new()
var rings := {}
var batches := {}
var coast: Node3D
var sails: Array[Node3D] = []
var mark_lights: Array[Node3D] = []
var shuttle: Array[Node3D] = []
var locks: Array[Node3D] = []
var flows: Array[Node3D] = []
var pointers: Array[Node3D] = []
var flock: Array[Node3D] = []
var fin := ShaderMaterial.new()
var env := Environment.new()
var time := 0.
var yaw := 0.
var travel := Vector3.ZERO
var stroke_ticks := 0.
var hand := Vector2.ZERO
var span: Node3D
var artery: Node3D

func paint(tint: String, glow := 0., metal := .14) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tint)
	mat.metallic = metal
	mat.roughness = .46
	if glow:
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = glow
	else:
		Patina.apply(mat,Patina.BRONZE if metal > .4 else Patina.CERAMIC)
		mat.uv2_world_triplanar = false
		mat.uv1_world_triplanar = false
	return mat

func group(parent: Node3D, p := Vector3.ZERO, rot := Basis.IDENTITY) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.transform = Transform3D(rot,p)
	return node

func part(parent: Node3D, mesh: Mesh, mat: Material, p: Vector3, size: Vector3, rot := Basis.IDENTITY) -> void:
	var key := [parent,mesh,mat]
	if not batches.has(key):
		batches[key] = []
	batches[key].append(Transform3D(rot.scaled_local(size),p))

func flush() -> void:
	for key: Array in batches:
		var items: Array = batches[key]
		var mm := MultiMesh.new()
		mm.mesh = key[1]
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = items.size()
		for i in items.size():
			mm.set_instance_transform(i,items[i])
		var node := MultiMeshInstance3D.new()
		key[0].add_child(node)
		node.multimesh = mm
		node.material_override = key[2]
		if key[2] in [white,mint,blue,amber,red]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batches.clear()

func ring(parent: Node3D, mat: Material, p: Vector3, r: float, wire: float, rot := Basis.IDENTITY) -> void:
	var ratio := snappedf(wire/r,.002)
	if not rings.has(ratio):
		var torus := TorusMesh.new()
		torus.inner_radius = 1-ratio
		torus.outer_radius = 1+ratio
		torus.rings = 48 if r > .4 else 24
		torus.ring_segments = 8
		rings[ratio] = torus
	part(parent,rings[ratio],mat,p,Vector3.ONE*r,rot)

func rod(parent: Node3D, mat: Material, a: Vector3, b: Vector3, d: float) -> void:
	part(parent,drum,mat,(a+b)/2,Vector3(d,a.distance_to(b),d),Basis(Quaternion(UP,a.direction_to(b))))

func lamp(p: Vector3, mat: StandardMaterial3D, reach: float, energy: float) -> void:
	var light := OmniLight3D.new()
	light.position = p
	light.light_color = mat.albedo_color
	light.light_energy = energy
	light.omni_range = reach
	add_child(light)

func weather() -> void:
	var sky := ShaderMaterial.new()
	sky.shader = Shader.new()
	sky.shader.code = """shader_type sky;
	float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.54);}
	float cloud(vec2 p){
		vec2 i=floor(p),f=smoothstep(vec2(0.),vec2(1.),fract(p));
		return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);
	}
	void sky(){
		vec3 d=EYEDIR;
		float h=max(0.,d.y);
		float east=max(0.,dot(d,normalize(vec3(.19,.02,-1.))));
		vec3 c=mix(vec3(.26,.16,.31),vec3(.007,.026,.099),smoothstep(0.,.45,h));
		c+=vec3(1.24,.46,.15)*exp(-10.*h)*pow(east,4.);
		vec2 p=d.xz/(h+.08)*vec2(2.,7.);
		float mist=.55*cloud(p)+.26*cloud(p*2.2)+.13*cloud(p*4.7)+.06*cloud(p*9.4);
		c=mix(c,vec3(.115,.076,.21)+vec3(.78,.24,.095)*east*exp(-4.*h),smoothstep(.48,.78,mist)*.71);
		vec2 cell=d.xz/max(h,.12)*112.;
		c+=smoothstep(.984,1.,hash(floor(cell)))*(1.-smoothstep(.01,.21,length(fract(cell)-.5)))*smoothstep(.12,.48,h);
		float moon=distance(d,normalize(vec3(.41,.44,-1.)));
		float dark=distance(d,normalize(vec3(.33,.48,-1.)));
		c+=vec3(.22,.45,.67)*exp(-moon*6.);
		if(moon<.145){c=mix(vec3(.037,.096,.21),vec3(1.32,1.61,1.76),smoothstep(.143,.155,dark));}
		COLOR=c;
	}"""
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("adcaff")
	env.ambient_light_energy = .55
	env.ssao_enabled = true
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = .84
	env.fog_enabled = true
	env.fog_light_color = Color("81799a")
	env.fog_density = .004
	env.fog_sky_affect = .04
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-23,147,0)
	light.light_color = Color("ffbc87")
	light.light_energy = 1.43
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 65.
	add_child(light)
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(930,930)
	plane.subdivide_width = 380
	plane.subdivide_depth = 380
	var water := ShaderMaterial.new()
	water.shader = preload("res://tidal_sea.gdshader")
	plane.material = water
	sea.mesh = plane
	sea.position.y = -1.65
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)

# Independent leading spar and trailing fan on a single compliant membrane.
func flipper() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 37:
		var v := j/36.
		for i in 109:
			var u := i/108.
			var x := lerpf(-12.,12.,u)+v*(-4.+u*11.)-9.*v*v*u
			var y := -.51-.56*v+.4*sin(u*PI)*v
			var z := -3.-v*(25.-19.*u+4.*sin(PI*u))
			tool.set_normal(UP)
			tool.set_uv(Vector2(u,v))
			tool.add_vertex(Vector3(x,y,z))
			if i and j:
				var k := j*109+i
				for index in [k-110,k-109,k,k-110,k,k-1]:
					tool.add_index(index)
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	fin.shader = preload("res://helm_fin.gdshader")
	node.material_override = fin
	node.extra_cull_margin = 12
	add_child(node)

func deck(p: Vector3, width: float, length: float, slope := 0.) -> void:
	var b := Basis(Vector3.RIGHT,slope)
	part(self,box,ink,p-b.y*.25,Vector3(width,.42,length),b)
	var n := ceili(length/1.1)
	for i in n:
		var q := p+b.z*((i+.5)/n-.5)*length
		part(self,box,tile,q-b.y*.06,Vector3(width-.14,.12,length/n-.022),b)
		for side: int in [-1,1]:
			var end := q+Vector3.RIGHT*side*(width*.5-.21)
			part(self,box,bronze,end,Vector3(.22,.04,length/n-.024),b)
			part(self,orb,gold,end+b.y*.014,Vector3(.083,.031,.083))
	for side: int in [-1,1]:
		var q := p+Vector3.RIGHT*side*(width*.5-.46)
		rod(self,gold,q-b.z*length*.5,q+b.z*length*.5,.036)

func shoulder() -> void:
	for side: int in [-1,1]:
		lamp(Vector3(side*2.,1.55,13),amber if side < 0 else mint,7,1.55)
		for j in 4:
			var p := Vector3(side*(5.6+j*2.7),-1.78,12.-j*2.)
			part(self,orb,ink,p,Vector3(4.3,2.,3.8))
			branches(self,p,UP*(1.64+j*.23),4,j+7)
			for k in 13:
				var b := Basis(UP,k*2.4)*Basis(Vector3.BACK,.93+.47*sin(k*4.9))
				part(self,orb,jade if k%3 else blue,p+UP*.85+b.y,Vector3(.24,2.4,.34),b)
	deck(Vector3(0,-.55,13),10,10.06,atan(.11))
	deck(Vector3(0,0,5.8),24,4.4)
	deck(Vector3(0,0,-.7),4,8.6)
	artery = group(self)
	for i in 33:
		var z := 7.8+i*.307
		var p := Vector3(0,Helm.height(Vector2(0,z)),z)
		for side: int in [-1,1]:
			var at := p+Vector3(side*1.32,.02,0)
			part(self,box,bronze,at,Vector3(.14,.054,.3),Basis(Vector3.RIGHT,atan(.11)))
			part(self,orb,gold,at+UP*.026,Vector3(.08,.033,.08))
			if i%5 == 0:
				part(self,orb,amber if side < 0 else mint,at+Vector3.RIGHT*side*.24,Vector3(.17,.043,.12))
		part(self,box,ink,p,Vector3(2.4,.035,.14),Basis(Vector3.RIGHT,atan(.11)))
		for side: int in [-1,1]:
			part(self,orb,rose,p+Vector3(side*4.94,-.2,0),Vector3(.94,1.22,.84))
			part(artery,orb,amber,p+Vector3(side*4.87,.33,0),Vector3(.1,.11,.31))
	for side: int in [-1,1]:
		for i in 3:
			var prev := Vector3.ZERO
			for k in 21:
				var t := k/20.
				var q := Vector3(side*(6.+i*3.+sin(t*PI)*2.-t*t*(5.+i*2.1)),-3.+(13.+2.*i)*sin(t*1.53),14.-i*4.8-3.*t)
				if k:
					rod(self,shell,prev,q,1.6-t*1.46)
					rod(self,amber if side < 0 else mint,prev+Vector3(0,0,.8-.73*t),q+Vector3(0,0,.8-.73*t),.061)
				prev = q
		deck(Vector3(8*side,0,2.25),4,2.7)
		deck(Vector3(8*side,0,-1.05),11.5,3.9)
		var mat := amber if side < 0 else mint
		for i in (1 if side < 0 else 2):
			var x := 8.*side+.26*i
			rod(self,mat,Vector3(side*1.9,0,6.3+.26*i),Vector3(x,0,6.3+.26*i),.055)
			rod(self,mat,Vector3(x,0,6.3+.26*i),Vector3(x,0,-2.9),.055)
		lamp(Vector3(8*side,1,2.2),mat,5,.86)
	# A walk-through rib just high enough for both antennae.
	for z in [1.1,2.2,3.3]:
		for side: int in [-1,1]:
			var foot := Vector3(8+side*1.9,0,z)
			rod(self,shell,foot,foot+UP*1.5,.32)
			ring(self,bronze,foot+UP*1.16,.18,.045)
		var q := Vector3(8,Helm.HATCH+.16,z)
		rod(self,shell,q-Vector3.RIGHT*1.95,q+Vector3.RIGHT*1.95,.32)
		for i in 2:
			ring(self,mint,q+Vector3.RIGHT*(i-.5)*.26,.17,.032,Basis(Vector3.BACK,PI/2))
	# Graded centre landing. The last two leaves rise outside the walkable rim.
	span = group(self,Vector3(0,0,Helm.BOW.y))
	for side: int in [-1,1]:
		var b := Basis(UP,-side*Helm.SPLIT)
		part(span,box,ink,b*Vector3(0,-.27,-Helm.LENGTH*.5),Vector3(3.6,.48,Helm.LENGTH),b)
		for j in 13:
			var at := b*Vector3(0,-.08,-.6-j*1.22)
			part(span,box,tile,at,Vector3(3.45,.16,1.18),b)
			for n: int in [-1,1]:
				part(span,orb,bronze,at+b.x*n*1.43+UP*.08,Vector3(.16,.086,.16))
		for i in [-1,1]:
			rod(span,white,b*Vector3(i*1.6,0,0),b*Vector3(i*1.6,0,-Helm.LENGTH),.1)

func instruments(role: int) -> void:
	var x := 16.*role-8.
	var mat := amber if role == 0 else mint
	var h := .81 if role == 0 else .44
	for i in 2:
		var at := Vector3(x,h-i*.25,-2.98)
		rod(self,bronze,at-Vector3.RIGHT*5.7,at+Vector3.RIGHT*5.7,.092)
		rod(self,gold,at-Vector3.RIGHT*5.7+UP*.04,at+Vector3.RIGHT*5.7+UP*.04,.025)
	var b := Basis(Vector3.BACK,PI/2)
	for value: int in range(-2,3) if role == 0 else range(1,4):
		var q := Vector3(Helm.station(role,value).x,0,-2.97)
		part(self,drum,bronze,q+UP*h*.5,Vector3(.21,h,.21))
		ring(self,gold,q+UP*h,.09,.025,b)
		ring(self,mat,q+UP*h,.068,.02,b)
		part(self,box,ink,q+Vector3(0,.016,1.7),Vector3(1.45,.03,3.31))
		for i in range(1,5):
			var p := q+Vector3(0,.034,i*.7)
			if role == 0:
				for side: int in [-1,1]:
					rod(self,mat,p+Vector3(value*.14,0,0),p+Vector3(-value*.14,0,side*.22),.04)
			else:
				for n in value:
					var a := p+Vector3.RIGHT*(n-(value-1)*.5)*.3
					rod(self,mat,a-Vector3.BACK*.27,a+Vector3.BACK*.27,.038)
	for i in 2:
		var a := Vector3(x+(2*i-1)*5.5,0,-2.96)
		part(self,drum,jade,a+UP*h*.47,Vector3(.34,h,.34))
		part(self,orb,gold,a+UP*h,Vector3(.42,.43,.42))
		ring(self,mat,a+UP*h,.22,.032)
	var car := group(self,Vector3(x,h,-2.97))
	shuttle.append(car)
	part(car,drum,ink,Vector3.ZERO,Vector3(.36,.77,.36),b)
	for i in [-1,1]:
		ring(car,bronze,Vector3.RIGHT*i*.35,.185,.04,b)
		ring(car,mat,Vector3.RIGHT*i*.23,.18,.018,b)
		rod(car,gold,Vector3(.27*i,0,0),Vector3(.25*i,.21,.17),.061)
	rod(car,bronze,Vector3(-.25,.21,.17),Vector3(.25,.21,.17),.096)
	for i in 9:
		ring(car,gold,Vector3(.043*(i-4),.21,.17),.05,.005,b)
	for i in [-1,1]:
		var at := Vector3(.49*i,0,0)
		part(car,drum,jade,at,Vector3(.31,.22,.31),b)
		ring(car,gold,at,.162,.025,b)
		rod(car,bronze,at,at+Vector3(.2*i,-.65,-1.5),.055)
		rod(car,mat,at+UP*.048,at+Vector3(.2*i,-.6,-1.5),.021)
	var lock := group(car)
	locks.append(lock)
	ring(lock,white,Vector3(0,0,.21),.106,.021,FRONT)
	part(lock,orb,white,Vector3(0,0,.21),Vector3.ONE*.085)
	for i in 3:
		var vane := group(self)
		if role == 0:
			pointers.append(vane)
			var tip := Vector3(0,0,-6.)
			rod(vane,bronze,tip,tip+UP*.85,.066)
			ring(vane,amber if i == 0 else white,tip+UP*.94,.18,.043,FRONT)
			if i == 0:
				part(vane,orb,amber,tip+UP*.94,Vector3.ONE*.16)
		else:
			flows.append(vane)
			for side: int in [-1,1]:
				var tip := Vector3(.3,0,0)
				var tail := Vector3(-.18,.16*side,0)
				rod(vane,ink,tip,tail,.128)
				rod(vane,mint,tip+Vector3.BACK*.05,tail+Vector3.BACK*.05,.061)
			part(vane,orb,white,Vector3(.29,0,.081),Vector3.ONE*.082)

# On the far shore, the original reading room still leans away from the water.
func library() -> void:
	part(self,orb,ink,Vector3(-32,-2.7,-25),Vector3(25,4.6,19))
	part(self,orb,jade,Vector3(-32,-2.4,-25),Vector3(23,4.6,17))
	branches(self,Vector3(-36,-1,-23),UP*4,4,9)
	var tower := group(self,Vector3(-34,-2,-27),Basis(Vector3.BACK,.16))
	part(tower,drum,shell,UP*6,Vector3(6.4,13,6.4))
	for i in 5:
		ring(tower,bronze,UP*(i*2.6+1.),3.25,.16)
		for j in 13:
			var b := Basis(UP,TAU*j/13.)
			var p := b.z*3.17+UP*(i*2.6+2.13)
			part(tower,box,ink,p,Vector3(.82,1.48,.21),b)
			part(tower,box,amber if (j+3*i)%5 < 2 else jade,p+b.z*.11,Vector3(.58,1.17,.1),b)
			part(tower,box,gold,p+b.z*.18,Vector3(.056,1.22,.04),b)
	for i in 84:
		var b := Basis(UP,i*.151)
		var p := b.z*4.04+UP*i*.163
		part(tower,box,jade,p,Vector3(.81,.19,1.92),b)
		part(tower,box,gold,p+b.z*.96,Vector3(.78,.15,.09),b)
		rod(tower,bronze,p+b.z*.91,p+b.z*.91+UP*.74,.057)
		part(tower,box,white,p+b.z*.91+UP*.74,Vector3(.82,.054,.064),b)
	part(tower,peak,jade,UP*15,Vector3(9.8,5,9.8))
	part(tower,peak,bronze,UP*19,Vector3(2.,7,2.))
	ring(tower,amber,UP*17,1.12,.12)
	part(tower,orb,white,UP*22.5,Vector3.ONE*.52)
	var mural := group(self,Vector3(-28,3,-21),Basis(UP,.51))
	part(mural,box,shell,Vector3.ZERO,Vector3(4.2,9,3))
	part(mural,box,bronze,UP*4.5,Vector3(4.6,.45,3.4))
	var diamond := Basis(Vector3.BACK,PI/4)
	part(mural,box,red,Vector3(0,1.9,1.52),Vector3(1.94,1.94,.04),diamond)
	for axis in [UP,Vector3.RIGHT]:
		rod(mural,shell,Vector3(0,1.9,1.56)-axis*1.34,Vector3(0,1.9,1.56)+axis*1.34,.05)
	for i in 2:
		var x := -1.95+3.9*i
		part(mural,box,bronze,Vector3(x,0,1.53),Vector3(.24,9.1,.22))
		for j in 5:
			part(mural,box,gold,Vector3(x,j*1.8-3,1.66),Vector3(.32,.24,.09))
	for i in 3:
		var q := Vector3(-1.1+i*1.1,-2.77,1.56)
		part(mural,box,ink,q,Vector3(.81,1.5,.11))
		part(mural,box,amber,q+Vector3.BACK*.06,Vector3(.61,1.28,.1))
		part(mural,box,bronze,q+Vector3.BACK*.14,Vector3(.11,1.31,.09))
	var prev := Vector3(0,.55,1.55)
	for i in 24:
		var q := Vector3(sin(i*.34)*.6,.44-i*.146,1.55)
		rod(mural,red,prev,q,.09)
		if i%5 == 2:
			part(mural,box,red,q,Vector3(.54,.13,.05),diamond)
		prev = q

func branches(parent: Node3D, p: Vector3, axis: Vector3, depth: int, seed_value: int) -> void:
	var tip := p+axis
	rod(parent,rose if depth > 1 else red,p,tip,axis.length()*.18)
	if depth == 0:
		part(parent,orb,amber if seed_value%4 == 0 else red,tip,Vector3.ONE*axis.length()*.3)
		return
	for side: int in [-1,1]:
		var b := Basis(UP,seed_value*.81)*Basis(Vector3.BACK,side*.61)
		branches(parent,tip,b*axis*.69,depth-1,seed_value*2+side)

func crag() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 6:
		var r: float = [.48,.51,.43,.37,.21,.003][j]
		var y: float = [-.31,.04,.11,.36,.44,.5][j]
		for i in 11:
			var b := Basis(UP,TAU*i/11)
			var q := b.x*r*(1.+.16*sin(i*47.+j*.57))+UP*(y+.026*sin(i*9.+j))
			tool.add_vertex(q)
			if j:
				var a := i+j*11
				var c := (i+1)%11+j*11
				for k in [a-11,c-11,a,a,c-11,c]:
					tool.add_index(k)
	tool.generate_normals()
	return tool.commit()

func islands() -> void:
	var rock := crag()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1781
	for i in 39:
		var side := -1 if i%2 else 1
		var p := Vector3(side*rng.randf_range(59,108)+9,-2,-i*10.+22)
		if i == 0:
			p = Vector3(44,-2,-47)
		var height := rng.randf_range(8,36) if i > 0 else 13.
		for j in 6:
			var at := p+Vector3(rng.randf_range(-9,9),0,rng.randf_range(-8,8))
			var size := Vector3(rng.randf_range(5,15),height*rng.randf_range(.42,1.8),rng.randf_range(6,18))
			var b := Basis(Vector3.BACK,side*rng.randf_range(.08,.49))*Basis(UP,rng.randf_range(-1,1))
			part(coast,rock,basalt if j%2 else tile,at,size,b)
			part(coast,orb,jade,at+UP*.45,Vector3(size.x*1.12,2.2,size.z*1.12))
			if j%3 == 0:
				var crown := at+b.y*size.y*.4
				for n in 3:
					var q := crown+b.x*(n-1)
					part(coast,peak,jade,q+UP*1.6,Vector3(2.7,9.-n*1.3,2.7))
					part(coast,orb,amber,q+UP*(5.9-n*.65),Vector3.ONE*.48)
		if i%4 == 0:
			branches(coast,p+Vector3(-side*10,1,5),UP*5,4,i)
	# Four still-closed folds beyond the final reach.
	for i in 36:
		var a := (i-17.5)*.037
		var b := Basis(UP,a)
		var p := Vector3(50,-2,-331)-b.z*138
		var h := 32.+14.*absf(a)+5.*cos(i*.66)
		part(coast,box,basalt if i%2 else ink,p+UP*h*.5,Vector3(5.9,h,3.),b*Basis(UP,.32 if i%2 else -.32))
		if i in [4,13,22,31]:
			rod(coast,white,p+b.z*2,p+UP*h+b.z*2,.64)
			ring(coast,amber,p+UP*h*.71+b.z*2,3,.34,b*FRONT)
	for side: int in [-1,1]:
		var post := Vector3(35+side*21,-1.8,-374)
		for i in 6:
			part(coast,drum,bronze if i%2 else jade,post+UP*i,Vector3(7.-i*.52,1,7.-i*.52))
		ring(coast,amber if side > 0 else blue,post+UP*9,3.6,.24,FRONT)
		for j in 16:
			var b := Basis(Vector3.BACK,TAU*j/16)
			part(coast,peak,gold,post+UP*9+b.y*4.4,Vector3(.68,1.5,.68),b)

# Lantern skates hover head-on over the traversable water. On approach the
# flock opens overhead, leaving an uninterrupted view of the next crossing.
func lantern() -> void:
	var root := group(coast)
	sails.append(root)
	var core := group(root)
	mark_lights.append(core)
	for side: int in [-1,1]:
		var prev := Vector3.ZERO
		for i in 26:
			var t := i/25.
			var q := Vector3(side*(5.*sin(PI*t)+1.7*t),9.*t-4.,sin(t*PI)*2.)
			if i:
				rod(root,bronze,prev,q,.25)
				rod(core,white,prev+Vector3.BACK*.14,q+Vector3.BACK*.14,.125)
			if i%3 == 0:
				var tip := q+Vector3(side*(.7+3.*sin(PI*t)),2.9*t+.33,-1.6)
				rod(root,jade,q,tip,.29)
				part(core,orb,mint,tip,Vector3.ONE*.38)
			prev = q
	ring(core,white,Vector3.ZERO,1.24,.11,FRONT)
	part(core,orb,amber,Vector3.ZERO,Vector3(.7,1.7,.7))
	for i in 12:
		var a := TAU*i/12
		var q := Vector3(1.54*cos(a),1.54*sin(a),0)
		part(core,orb,white,q,Vector3.ONE*.15)

# A school of ribbon rays runs ahead of the pressure wave. The two channels
# bring different shoals alongside, which stay with the ship to the barrier.
func school() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 13:
		for i in 41:
			var x := i*.05-1.
			var t := j/12.
			var u := absf(x)
			var z := .68*u*u-.47+(.86*(1.-u)+.17*sin(u*PI)+.48*exp(-u*15.))*t
			tool.set_uv(Vector2(x,t))
			tool.set_normal(UP)
			tool.add_vertex(Vector3(x,.16*cos(PI*(t-.5))*(1.-u),z))
			if i and j:
				var k := j*41+i
				for index in [k-42,k-41,k,k-42,k,k-1]:
					tool.add_index(index)
	var mesh := tool.commit()
	var skin := ShaderMaterial.new()
	skin.shader = Shader.new()
	skin.shader.code = """shader_type spatial;
	render_mode cull_disabled;
	uniform vec3 tint : source_color;
	void vertex(){
		float x=abs(UV.x);
		VERTEX.y+=.55*x*sin(TIME*2.7+MODEL_MATRIX[3].z*.13-2.7*x-UV.y);
	}
	void fragment(){
		float x=abs(UV.x);
		float rib=smoothstep(.86,1.,sin(66.*x+3.*UV.y));
		float hem=1.-smoothstep(.014,.075,min(UV.y,1.-UV.y));
		float bead=1.-smoothstep(.025,.053,length(vec2((x-.17)*2.,UV.y-.18)));
		ALBEDO=tint*.25;
		EMISSION=tint*(1.3*hem+.36*rib+.14)+bead*vec3(4.,2.,1.);
	}"""
	skin.set_shader_parameter("tint",Color("62eade"))
	var sunset := skin.duplicate()
	sunset.set_shader_parameter("tint",Color("ff8054"))
	for i in 15:
		var ray := group(self)
		flock.append(ray)
		part(ray,mesh,skin if i%3 else sunset,Vector3.ZERO,Vector3.ONE)
		part(ray,orb,ink,Vector3(0,.01,0),Vector3(.23,.22,1.03))
		for side: int in [-1,1]:
			part(ray,orb,white,Vector3(.087*side,.04,-.32),Vector3.ONE*.052)
			rod(ray,mint,Vector3(0,0,.33),Vector3(side*.06,.03,1.45),.018)
		ray.scale = Vector3.ONE*(2.9 if i == 0 else .55+.13*(i%5))

func glide(data: Helm, t: float) -> void:
	var side := data.fork if data.fork else 1
	if data.reach == 2 and data.ticks and data.through():
		side = -1 if data.landing(data.course(data.edge,data.fan)) < 19 else 1
	var surge := sin(t*PI) if data.through() else 0.
	var school_side := lerpf(1.,side,smoothstep(.07,.85,t)) if data.reach == 2 else float(side)
	for i in flock.size():
		var ray := flock[i]
		var a := i*2.4+time*.31
		var s := school_side if i%3 else -school_side
		var x := s*(18.+4.*sin(a)-surge*(9.-i*.41))
		var h := 2.+cos(a)*1.1+surge*(6.+sin(i*4.)*3.)
		ray.position = Vector3(x,h,-16.-fmod(i*7.7,19.)+sin(a)*4.)
		ray.rotation = Vector3(.18*sin(a),.22*cos(a),s*.35*cos(a))
		ray.visible = data.reach > 0 or t > 0 and data.through()
		# The first breach begins under the surface.
		if data.reach == 0:
			ray.position.y -= (1.-smoothstep(.07,.39,t))*10.

func build() -> void:
	orb.radial_segments = 14
	orb.rings = 7
	drum.radial_segments = 12
	drum.rings = 1
	drum.height = 1
	peak.top_radius = 0
	peak.height = 1
	peak.radial_segments = 12
	peak.rings = 1
	coast = group(self)
	weather()
	shoulder()
	flipper()
	for role in 2:
		instruments(role)
		lantern()
	library()
	islands()
	school()
	flush()

func update(data: Helm, players: PackedVector2Array, delta: float) -> void:
	time += delta
	var end := data.stage == 3
	stroke_ticks = Body.countdown(stroke_ticks,data.ticks,delta)
	var t := 1.-stroke_ticks/data.duration() if data.ticks else float(data.victory)
	glide(data,t)
	var fraction := smoothstep(.02,.94,t)
	var course := 3 if end else data.course(data.edge,data.fan)
	var angle := lerpf(data.heading,course,fraction)*Helm.DIV
	var distance := 0. if end or not data.through() else smoothstep(.18,1.,t)
	var centre := Vector3(lerpf(data.east,data.landing(course),distance),0,-(data.reach+distance)*Helm.REACH)
	var blend := 1. if not delta else 1.-exp(-delta*9.)
	yaw = lerpf(yaw,angle,blend)
	travel = travel.lerp(centre,blend)
	coast.rotation.y = yaw
	coast.position = -(coast.basis*travel)
	env.sky_rotation.y = yaw
	var rise := smoothstep(.35,.96,t) if end else 0.
	span.visible = rise > 0
	span.rotation.x = -1.46*(1.-rise)
	span.position.y = -3.*(1.-rise)
	artery.position.y = .024*sin(time*3.7)
	var pull := data.setting(0,players[0])
	var width := data.setting(1,players[1])
	hand = hand.lerp(Vector2(pull,width) if not end else Vector2(0,1),blend)
	fin.set_shader_parameter("pull",hand.x*.5)
	fin.set_shader_parameter("spread",(hand.y-1.)*.5)
	fin.set_shader_parameter("beat",t)
	shuttle[0].position.x = -8.+hand.x*2.2
	shuttle[1].position.x = 8.+(hand.y-2.)*4.
	for i in 2:
		locks[i].visible = data.set_mask & (1<<i)
		sails[i].visible = not end and i < Helm.MARKS[data.reach].size()
		if sails[i].visible:
			var x: int = Helm.MARKS[data.reach][i]
			var lift := smoothstep(.3,.77,distance)
			sails[i].position = Vector3(x,4.+.5*sin(time*1.4+i)+lift*24,-(data.reach+1)*Helm.REACH)
			sails[i].rotation.z = .08*sin(time+i)+lift*.24
			mark_lights[i].scale = Vector3.ONE*(1.-.99*lift)
			pointers[i+1].rotation.y = -(data.bearing(x)-data.heading)*Helm.DIV
		pointers[i+1].visible = sails[i].visible and not data.ticks
	pointers[0].rotation.y = -hand.x*hand.y*Helm.DIV
	pointers[0].scale = Vector3(.72,.84,.86)
	pointers[0].visible = not end and not data.ticks
	var flow := data.current(width)
	for i in 3:
		pointers[i].position = Vector3(-8,0,-2.9)
		flows[i].visible = not data.ticks and i < absi(flow)
		flows[i].position = Vector3(shuttle[1].position.x+signi(flow)*(.73*(i-(absi(flow)-1)*.5)+.12*sin(time*3.)),.82,-6.5)
		flows[i].rotation.z = 0 if flow >= 0 else PI
