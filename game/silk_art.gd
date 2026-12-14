extends Node3D

const Silk = preload("res://silk.gd")
const Patina = preload("res://patina.gd")
const UP := Vector3.UP
const FRONT := Basis(Vector3.RIGHT, PI/2)
const FACE := Vector3.BACK
const H := Vector3(0,0,-14)
var brass := paint("bd7436",0,Patina.BRONZE)
var rim := paint("ffd58b",0,Patina.BRONZE)
var bark := paint("532b39",0,Patina.WOOD)
var wood := paint("985437",0,Patina.WOOD)
var deep := paint("142531")
var glaze := paint("176061")
var ivory := paint("e7d6ab")
var warm := paint("ff8c22",1.4)
var cold := paint("1de5d1",.89)
var pearl := paint("fff0b5",1.6)
var scarlet := paint("ff2d16",2.4)
var dyes := [warm,cold]
var ball := SphereMesh.new()
var pipe := CylinderMesh.new()
var disc := CylinderMesh.new()
var tile := BoxMesh.new()
var cloth := PlaneMesh.new()
var rings := {}
var batches := {}
var rng := RandomNumberGenerator.new()
var whistle: Node3D
var upper: Node3D
var stays: MultiMeshInstance3D
var sails: Array[Node3D] = []
var ends: Array[Node3D] = []
var eyes: Array[Node3D] = []
var guides: Array[Node3D] = []
var threads: Array[MultiMeshInstance3D] = []
var pennants: Array[ShaderMaterial] = []
var leaves: Array[ShaderMaterial] = []
var looms: Array[Node3D] = []
var shuttle: Node3D
var wings: Array[Node3D] = []
var lines: MultiMeshInstance3D
var swarm: MultiMeshInstance3D
var cursor := Vector2.ZERO
var station := -1
var tilt := 0.
var drift: MultiMeshInstance3D
var elapsed := 0.
var lift := 0.

func paint(hex: String, intensity := 0., finish := Patina.CERAMIC) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	if intensity:
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = intensity
	else:
		m.metallic = .6 if finish == Patina.BRONZE else .08
		m.roughness = .46
		Patina.apply(m,finish)
	return m

func group(p: Vector3, parent: Node3D = self, b := Basis.IDENTITY) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.transform = Transform3D(b,p)
	return node

static func at(p: Vector2, h := 0.) -> Vector3:
	return Vector3(p.x,h,p.y)

func part(node: Node3D, mesh: Mesh, mat: Material, p: Vector3, size: Vector3, b := Basis.IDENTITY) -> void:
	var key := [node,mesh,mat]
	if not batches.has(key):
		batches[key] = []
	batches[key].append(Transform3D(b.scaled_local(size),p))

func instances(parent: Node3D, mesh: Mesh, mat: Material, count: int) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.mesh = mesh
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = count
	node.multimesh = mm
	node.material_override = mat
	parent.add_child(node)
	return node

func flush() -> void:
	for key: Array in batches:
		var items: Array = batches[key]
		var node := instances(key[0],key[1],key[2],items.size())
		for i in items.size():
			node.multimesh.set_instance_transform(i,items[i])
	batches.clear()

func hoop(node: Node3D, mat: Material, p: Vector3, r: float, wire: float, b := Basis.IDENTITY) -> void:
	var ratio := snappedf(wire/r,.001)
	if not rings.has(ratio):
		var m := TorusMesh.new()
		m.inner_radius = 1-ratio
		m.outer_radius = 1+ratio
		m.rings = 24 if r < .4 else (64 if r < 3 else 120)
		m.ring_segments = 8
		rings[ratio] = m
	part(node,rings[ratio],mat,p,Vector3.ONE*r,b)

static func shaft(a: Vector3, b: Vector3, diameter: float) -> Transform3D:
	var axis := Basis(Quaternion(UP,a.direction_to(b)))
	return Transform3D(axis.scaled_local(Vector3(diameter,a.distance_to(b)+diameter*.18,diameter)),(a+b)*.5)

func rod(node: Node3D, mat: Material, a: Vector3, b: Vector3, diameter: float) -> void:
	var t := shaft(a,b,diameter)
	part(node,pipe,mat,t.origin,Vector3.ONE,t.basis)

func light(node: Node3D, p: Vector3, color: Color, radius: float, power: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = color
	lamp.omni_range = radius
	lamp.light_energy = power
	lamp.position = p
	node.add_child(lamp)

func daylight() -> void:
	var env := Environment.new()
	var sky := ShaderMaterial.new()
	sky.shader = Shader.new()
	sky.shader.code = """shader_type sky;
	void sky(){
		vec3 d = EYEDIR;
		float h = max(d.y,0.);
		float haze = exp(-h*5.);
		vec3 sun = normalize(vec3(.72,.54,-1.));
		float s = max(0.,dot(d,sun));
		vec3 c = mix(vec3(.007,.087,.22),vec3(.72,.45,.3),haze);
		vec2 q = d.xz/(h+.07);
		float drift = sin(q.y*4.+sin(q.x*2.))+sin(q.y*7.+q.x+cos(q.x*5.))*.45;
		c += vec3(.51,.43,.38)*smoothstep(.45,1.4,drift)*haze;
		c += vec3(1.,.71,.36)*(.26*pow(s,8.)+2.*pow(s,164.)+11.*pow(s,1900.));
		COLOR = mix(c,vec3(.048,.27,.38),smoothstep(.0,.37,-d.y));
	}"""
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b1d3f2")
	env.ambient_light_energy = .5
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = .55
	env.tonemap_exposure = .78
	env.ssao_enabled = true
	env.fog_enabled = true
	env.fog_density = .007
	env.fog_light_color = Color("ba9282")
	env.fog_sky_affect = .03
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.look_at(Vector3(-.72,-.54,1))
	sun.light_color = Color("ffdb99")
	sun.light_energy = 1.56
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 44

func flag_material(color: String, ribbon: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://silk_wind.gdshader")
	mat.set_shader_parameter("ribbon",ribbon)
	mat.set_shader_parameter("dye",Color(color))
	return mat

func pennant(node: Node3D, p: Vector3, length: float, index: int, tilt: float) -> void:
	part(node,cloth,pennants[index],p,Vector3(length,.095*length,length),Basis(UP,.34)*Basis(FACE,tilt))

func bough(a: Vector3, dir: Vector3, depth: int) -> void:
	var tip := a+dir
	var radius := dir.length()*.105
	rod(self,bark,a,tip,radius*2)
	part(self,ball,bark,tip,Vector3.ONE*radius*2.1)
	if depth:
		for i in 3:
			var fork := Vector3(rng.randf_range(-1,1),rng.randf_range(-.27,.87),rng.randf_range(-1,1))
			bough(tip,(dir.normalized()+fork).normalized()*dir.length()*rng.randf_range(.54,.77),depth-1)
	else:
		for i in 13:
			var rot := Basis(UP,2.4*i)*Basis(FACE,rng.randf_range(.31,2.05))
			var mat := leaves[rng.randi_range(0,leaves.size()-1)]
			part(self,cloth,mat,tip,Vector3(.62,1.92,1.)*rng.randf_range(.54,1.45),rot)

func crown() -> void:
	for color in ["b82b24","e44313","fe7831","9b1727","ee9b32"]:
		leaves.append(flag_material(color,false))
	for color in ["f57722","16aec1","d42622","ffdf92"]:
		pennants.append(flag_material(color,true))
	for i in 19:
		var d := Vector3(cos(i*TAU/19),0,sin(i*TAU/19))
		var h := rng.randf_range(-4.,5.)
		var p := (H if d.z < 0 else Vector3.ZERO)+d*rng.randf_range(17.,23.)
		# The two bridges pass between these trees. Keep the same seed and
		# number of branches when opening the canopy in both directions.
		p.x = signf(p.x)*maxf(11.,absf(p.x))
		var foot := p*.66-UP*16.
		var tip := p+UP*h
		rod(self,bark,foot,tip,1.2)
		for j in 2:
			bough(tip,Vector3(rng.randf_range(-2,2),rng.randf_range(1,4),rng.randf_range(-2,2)),2)
		for j in 3:
			var base := d*(47+j*18)+Vector3(rng.randf_range(-16.,16.),-23,rng.randf_range(-12.,12.))
			# The distant spires now sit below the neighbouring landings.
			if absf(base.x) < 36 and (base.z > 20 or base.z < -30):
				base.y -= 24.
			part(self,ball,glaze if j else deep,base,Vector3(12,rng.randf_range(34,79),15),Basis(FACE,.3))
	for i in 54:
		var p := Vector3(rng.randf_range(-38,38),rng.randf_range(-18,-12),rng.randf_range(-51,30))
		part(self,ball,ivory,p,Vector3(rng.randf_range(7,22),4,7))
	# Low sprays catch the downwind edges of the walk.
	for deck: Vector3 in Silk.DECKS:
		for j in 14:
			var b := Basis(UP,TAU*j/14.)
			var p := Vector3(deck.x,-.44,deck.y)+b.z*(deck.z+.13)
			if Silk.floor_at(Vector2(p.x,p.z),1):
				continue
			for k in 8:
				var angle := Basis(UP,k*.76)*Basis(FACE,.38+.12*k)
				var size := Vector3(.37,1.34,.63)*rng.randf_range(.71,1.34)
				if absf(p.x) > 4. or (p.z < 8. and p.z > -21.):
					part(self,cloth,leaves[k%5],p,size,b*angle)
	drift = instances(self,ball,pearl,148)
	drift.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func floorboards() -> void:
	var timber := ShaderMaterial.new()
	timber.shader = preload("res://silk_bark.gdshader")
	for i in Silk.DECKS.size():
		var deck: Vector3 = Silk.DECKS[i]
		var p := Vector3(deck.x,-.001*i,deck.y)
		var r := deck.z
		part(self,disc,timber,p-UP*.36,Vector3(2*r,.72,2*r))
		hoop(self,brass,p-UP*.18,r,.13)
		hoop(self,rim,p+UP*.006,r-.18,.026)
		hoop(self,bark,p-UP*.86,r-.32,.44)
		rod(self,bark,p-UP*2.4,p*.72-UP*16,r*.63)
	for i in 2:
		for j in 2:
			var p := at(Silk.AXLES[i]) if j == 0 else H
			var r: float = Silk.RADIUS[j][i]
			for side in [-1,1]:
				hoop(self,brass,p,r+side*.23,.029)
			for k in 64:
				var b := Basis(UP,k*TAU/64)
				var main := k%8 == 0
				part(self,tile,rim if main else brass,p+b.z*r,Vector3(.048,.017,.43 if main else .09),b)
				if main:
					for notch in i+1:
						part(self,ball,dyes[i],p+b.z*(r+.33+notch*.16),Vector3(.09,.043,.09))
		var a := at(Silk.rail(i,0))
		var b := at(Silk.rail(i,8))
		for side in [-1,1]:
			rod(self,brass,a+FACE*.23*side,b+FACE*.23*side,.068)
		for k in 9:
			rod(self,rim,a.lerp(b,k/8.)-FACE*.22,a.lerp(b,k/8.)+FACE*.22,.04)
		hoop(self,rim,b,.54,.042)
	hoop(self,rim,H-FACE*7.5,2.35,.048)

# A split ceramic sleeve mended with one rivet and one square-headed bolt.
func ferrule(node: Node3D, p: Vector3, radius: float) -> void:
	part(node,disc,brass,p,Vector3(radius*2,.32,radius*2))
	for side in [-1,1]:
		hoop(node,rim,p+UP*.15*side,radius,.035)
	part(node,tile,ivory,p+FACE*radius,Vector3(.37,.23,.06))
	for side in [-1,1]:
		part(node,ball if side < 0 else tile,deep,p+FACE*(radius+.036)+Vector3.RIGHT*.109*side,Vector3.ONE*.065)

func drum(p: Vector3, cradle: bool) -> void:
	part(self,disc,wood,p+UP*.72,Vector3(1.62,1.45,1.62))
	ferrule(self,p+UP*.21,.88)
	ferrule(self,p+UP*1.16,.88)
	var roof := p+UP*(Silk.LINTEL+.15)
	part(self,disc,glaze,roof,Vector3(6.44,.3,6.44))
	hoop(self,brass,roof,3.21,.12)
	hoop(self,rim,roof+UP*.14,3.16,.038)
	for i in 32:
		var b := Basis(UP,i*TAU/32)
		part(self,tile,brass,roof+b.z*2.23-UP*.149,Vector3(.055,.015,1.9),b)
		part(self,ball,ivory,roof+b.z*3.32,Vector3(.08,.11,.07),b)
	for i in 2:
		hoop(self,cold,roof-UP*.151,2.76+i*.14,.022)
	light(self,p+Vector3(0,1.,1.59),cold.albedo_color,2.9,.8)
	light(self,p+Vector3(0,1.,-1.59),cold.albedo_color,2.9,.8)
	if cradle:
		part(self,ball,deep,roof+UP*.34,Vector3(5.4,.87,5.4))
		for i in 5:
			hoop(self,rim if i%2 else brass,roof+UP*(.26+i*.11),2.56-i*.21,.078)
		return
	part(self,disc,wood,p+UP*2.15,Vector3(3.96,1.06,3.96))
	for i in 11:
		hoop(self,cold if i == 6 else ivory,p+UP*(1.69+i*.096),1.99,.055)
	part(self,disc,brass,p+UP*2.8,Vector3(5.3,.22,5.3))
	hoop(self,rim,p+UP*2.82,2.64,.075)
	ferrule(self,p+UP*3.1,.57)
	for i in 8:
		var b := Basis(UP,i*TAU/8)
		rod(self,brass,p+UP*3.1,p+UP*3.1+b.z*2.25,.12)
		part(self,ball,glaze,p+UP*3.11+b.z*2.23,Vector3(.32,.36,.32))
	pennant(self,p+UP*3.23,3.7,1,.24)

# The buckle and the eye sit on opposite faces. Inside the low drum two
# stitches cross on a scrap of leather, only legible from the inner path.
func stitching() -> void:
	var rear := H+Vector3(0,.69,-.87)
	part(self,tile,bark,rear,Vector3(.92,.54,.074))
	for side in [-1,1]:
		for k in 8:
			var p := rear+Vector3(k*.101-.35,.237*side,-.044)
			part(self,tile,ivory,p,Vector3(.056,.024,.016),Basis(FACE,.17*cos(k)))
		rod(self,warm if side < 0 else cold,rear+Vector3(-.34,side*.17,-.053),rear+Vector3(.34,-side*.17,-.083),.035)
		hoop(self,rim,rear+Vector3(side*.35,.17,-.068),.047,.012,FRONT)
	hoop(self,brass,rear-FACE*.14,.32,.052,FRONT)
	hoop(self,cold,rear-FACE*.14,.272,.012,FRONT)
	var buckle := H+Vector3(0,1.48,3.32)
	part(self,tile,bark,buckle,Vector3(.65,.5,.12))
	for side in [-1,1]:
		rod(self,rim,buckle+Vector3(-.28,.2*side,.085),buckle+Vector3(.28,.2*side,.085),.052)
		rod(self,rim,buckle+Vector3(.28*side,-.2,.085),buckle+Vector3(.28*side,.2,.085),.052)
	rod(self,brass,buckle+Vector3(0,-.2,.079),buckle+Vector3(0,.1,.14),.062)

func mast() -> void:
	var p := at(Silk.AXLES[0])
	part(self,disc,wood,p+UP*4,Vector3(1.48,8,1.48))
	for i in 12:
		var b := Basis(UP,i*TAU/12)
		rod(self,brass,p+b.z*.73,p+b.z*.73+UP*7.6,.065)
	for h in [.18,1.82,2.21,5.78,7.62]:
		ferrule(self,p+UP*h,.91)
	for i in 6:
		var b := Basis(UP,i*TAU/6)
		part(self,ball,glaze,p+b.z*.83+UP*3.97,Vector3(.51,3.12,.41),b)
		part(self,ball,rim,p+b.z*1.04+UP*3.97,Vector3(.14,2.18,.1),b)
	hoop(self,brass,p+UP*7.9,1.18,.12,FRONT)
	hoop(self,warm,p+UP*7.9,.93,.043,FRONT)
	for i in 5:
		part(self,cloth,pennants[i%3],p+UP*(5.75+i*.48),Vector3(4.8+i*.48,.47,5),Basis(UP,2.8)*Basis(FACE,.036*i-.21))
	drum(at(Silk.AXLES[1]),false)
	drum(H,true)
	stitching()

func harp() -> void:
	# An asymmetrical fork of bone. Individual strings end in tapered reeds.
	for side in [-1,1]:
		var foot := H+Vector3(10.*side,-3,-4)
		var prev := foot
		var length := 12. if side == -1 else 15.
		for i in range(1,25):
			var t := i/24.
			var p := foot+Vector3(side*(2.5*sin(PI*t)-7*t*t),length*t,-t*2.)
			rod(self,ivory,prev,p,1.32-.87*t)
			rod(self,brass,prev+FACE*.54,p+FACE*.54,.16)
			if i%3 == 0:
				rod(self,rim,p,p+UP*.12,1.45-.87*t)
				rod(self,brass,p,p+Vector3(-2*side,-length*t,0),.057)
				rod(self,pearl,p+FACE*.06,p+Vector3(-2*side,-length*t,.06),.014)
			prev = p
		hoop(self,brass,prev,1.,.13,FRONT)
		pennant(self,prev+UP,6.,3,.2)
		rod(self,rim,prev,H+UP*9,.09)
		var wing := group(H+Vector3(side*3.6,2.1,-7.2))
		sails.append(wing)
		for k in 9:
			var b := Basis(FACE,side*(k*.111-.45))
			var pos := b.y*(1.65+.32*sin(k*.47))
			part(wing,ball,glaze if k%2 else ivory,pos,Vector3(.34,3.8,.22),b)
			rod(wing,brass,Vector3.ZERO,pos*2,.059)
			part(wing,ball,warm if side < 0 else cold,pos*2,Vector3(.13,.42,.13),b)
		rod(self,brass,wing.position-UP*7,wing.position, .21)
		hoop(self,brass,wing.position,.48,.07,FRONT)
		hoop(self,rim,wing.position,.31,.03,FRONT)
	upper = group(Vector3.ZERO)
	for i in 2:
		var a := at(Silk.AXLES[i],6.48 if i == 0 else 3.24)
		for k in 3:
			var point := a
			for j in range(1,21):
				var t := j*.05
				var q := a.lerp(H+UP*8.6,t)
				q += Vector3(.8*sin(7*t+k),-.61*k-.42,0)*sin(t*PI)
				rod(upper,dyes[i] if k == 1 else rim,point,q,.055)
				point = q

func bird() -> void:
	stays = instances(self,pipe,rim,4)
	whistle = group(H+UP*6.3)
	part(whistle,ball,glaze,Vector3.ZERO,Vector3(4.,2.14,2.06))
	for k in 3:
		hoop(whistle,brass,Vector3.ZERO,1.03+k*.052,.062,Basis(FACE,.12*k))
	for i in range(-4,5):
		var h := 1.6-.17*absi(i)+.26*cos(4.*i)
		var p := Vector3(i*.36,.48,0)
		rod(whistle,brass,p,p+UP*h,.307)
		rod(whistle,deep,p+UP*h,p+UP*(h+.016),.25)
		for y in [h-.17,h-.034]:
			hoop(whistle,rim,p+UP*y,.166,.026)
		part(whistle,ball,deep,p+UP*(h-.36)+FACE*.15,Vector3(.11,.19,.029))
	for side in [-1,1]:
		var p := Vector3(1.6*side,0,0)
		hoop(whistle,brass,p,.46,.098,FRONT)
		hoop(whistle,rim,p,.32,.048,FRONT)
		rod(whistle,brass,p,p+UP*.51,.073)
		hoop(whistle,rim,p+UP*.59,.145,.03,FRONT)
		pennant(whistle,p+UP*.25,2.65,2,-.6)
		for k in 5:
			var b := Basis(FACE,-side*(.6+k*.19))
			var pos := p+b.y*(1.16-.115*k)
			part(whistle,ball,ivory if k%2 else rim,pos,Vector3(.32,2.48-.22*k,.18),b)
			rod(whistle,brass,p,pos*2-p,.048)
		for i in range(-2,3):
			var offset := Vector3(i*.58,-.53,side*.73)
			part(whistle,ball,brass,offset,Vector3(.28,.63,.22))
			part(whistle,ball,pearl,offset+FACE*side*.111,Vector3(.12,.3,.08))
		var eye: Vector3 = FACE*.94*side
		for i in 3:
			hoop(whistle,rim if i%2 == 0 else brass,eye,.85-i*.119,.057,FRONT)
		part(whistle,ball,deep,eye,Vector3(1.21,1.21,.32))
		part(whistle,ball,warm,eye*1.13,Vector3(.86,.86,.4))
		for i in 24:
			var b := Basis(FACE,i*TAU/24)
			part(whistle,tile,ivory,eye*1.063+b.y*.732,Vector3(.045,.135,.049),b)
	light(whistle,Vector3(0,-.3,1.7),warm.albedo_color,4.,1.5)
	# Two breaks in the same strap. The small end has a child's uneven repair.
	for i in 2:
		var p := Vector3(-1.6+3.2*i,.26,.38)
		for k in (14 if i else 8):
			var b := Basis(FACE,-.31+.17*sin(k*.6))
			part(whistle,tile,bark,p,Vector3(.24,.19,.052),b)
			for side in [-1,1]:
				part(whistle,tile,ivory,p+Vector3(side*.078,0,.036),Vector3(.023,.072,.02),b)
			p -= b.y*.166
		for k in 9:
			rod(whistle,rim,p+Vector3.RIGHT*(k-4)*.024,p+Vector3(-.05,-rng.randf_range(.06,.25),0),.015)

func handle(role: int) -> Node3D:
	var node := group(Vector3.ZERO)
	hoop(node,brass,Vector3.ZERO,.348,.068,FRONT)
	hoop(node,dyes[role],Vector3.ZERO,.249,.042,FRONT)
	rod(node,wood,Vector3.LEFT*.38,Vector3.RIGHT*.38,.123)
	for i in 13:
		hoop(node,rim if i%3 else ivory,Vector3.RIGHT*(i-6)*.046,.066,.014,Basis(FACE,PI/2))
	for i in role+1:
		hoop(node,dyes[role],UP*(.32+i*.093),.12,.023)
	light(node,Vector3.DOWN*.26,dyes[role].albedo_color,2.2,.58)
	return node

# The same brass combs are picked out in the little pattern visible under
# the drum. Columns are one notch apart, with room for the shuttle wings.
func loom(index: int) -> void:
	var frame := group(Vector3(0,6.91,.61) if not index else Vector3(0,10.,-18.4))
	looms.append(frame)
	var rows := 8 if not index else 4
	frame.scale = Vector3(.64,.54,1) if not index else Vector3(1.21,1.6,1)
	for side in [-1,1]:
		var top := Vector3(4.67*side,.49,0)
		rod(frame,brass,top,top-UP*(rows+1),.115)
		hoop(frame,rim,top,.19,.055,FRONT)
		for y in rows+1:
			part(frame,ball,dyes[index],Vector3(top.x,-y,0),Vector3.ONE*.12)
	for y in [-.49,rows+.49]:
		rod(frame,rim,Vector3(-4.67,-y,0),Vector3(4.67,-y,0),.083)
	for x in range(-4,5):
		rod(frame,ivory,Vector3(x,.49,0),Vector3(x,-rows-.49,0),.017)
		part(frame,ball,dyes[1-index],Vector3(x,.49,0),Vector3.ONE*.14)
	for bar: Vector3i in Silk.BARS[index]:
		for x in 9:
			if x < bar.y or x > bar.z:
				var p := Vector3(x-4,.5-bar.x,0)
				part(frame,tile,bark,p,Vector3(.99,.23,.16))
				part(frame,tile,rim,p+FACE*.08,Vector3(.96,.096,.06))
				part(frame,ball,ivory,p+FACE*.1,Vector3.ONE*.12)
			elif x == bar.y or x == bar.z:
				hoop(frame,pearl,Vector3(x-4,.5-bar.x,0),.097,.024,FRONT)
	hoop(frame,pearl,Vector3(4,-rows,0),.46,.045,FRONT)

func moth() -> void:
	loom(0)
	loom(1)
	lines = instances(self,pipe,pearl,2)
	shuttle = group(Vector3.ZERO)
	part(shuttle,ball,pearl,Vector3.ZERO,Vector3(.16,.58,.19))
	light(shuttle,FACE*.12,pearl.albedo_color,2.4,1.2)
	for k in 2:
		var side: int = Silk.SIDE[k]
		var wing := group(Vector3.ZERO,shuttle)
		wings.append(wing)
		for j in 5:
			var b := Basis(FACE,side*(j*.38-2.1))
			var length := .79 if j == 4 else .59
			part(wing,ball,dyes[k] if j%2 == 0 else rim,b.y*length*.5,Vector3(.19,length,.074),b)
			part(wing,ball,pearl,b.y*length*.82+FACE*.041,Vector3.ONE*.06)
		hoop(wing,deep,Vector3(.33*side,.12,.054),.086,.032,FRONT)
		rod(shuttle,brass,UP*.18,Vector3(.18*side,.46,0),.036)
	swarm = instances(self,ball,pearl,144)
	swarm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func fly(data: Silk, dt: float) -> void:
	for i in 2:
		looms[i].visible = i == data.stage
	lines.visible = data.stage < 2
	shuttle.visible = lines.visible
	swarm.visible = data.stage >= 2 and lift > 0
	if lines.visible:
		var frame := looms[data.stage]
		var target := Vector2(data.shuttle())
		# Both the cord endpoints and the pattern follow the moving bobbin.
		if station != data.stage or not dt:
			cursor = target
		else:
			var step := (target-cursor)*(1.-exp(-dt*14.))
			cursor += step.limit_length(dt*7.5)
		station = data.stage
		shuttle.position = frame.transform*Vector3(cursor.x-4,-cursor.y,.19)
		shuttle.scale = Vector3.ONE*(.68 if not data.stage else 1.08)
		for i in 2:
			wings[i].rotation.y = Silk.SIDE[i]*(.39+.31*sin(elapsed*8))
			var top := frame.transform*Vector3(Silk.SIDE[i]*4.67,.49,.18)
			lines.multimesh.set_instance_transform(i,shaft(top,shuttle.position,.034))
	elif swarm.visible:
		# A flock escapes through the reeds and circles the open fans.
		for i in 72:
			var t := elapsed+i*2.4
			var a := t*.69+sin(t*.37)
			var origin := H+Vector3(cos(a)*(4+i%6),3.7+2.7*sin(t*.57),-3.+sin(a)*5.)
			var p := (whistle.position+UP).lerp(origin,smoothstep((i%9)*.05,1.,lift))
			var roll := Basis(UP,-a)*Basis(FACE,.33*sin(t*3.))
			for j in 2:
				var b := roll*Basis(FACE,Silk.SIDE[j]*(.84+.64*sin(t*9.)))
				var size := Vector3(.095,.32,.039)*lift
				swarm.multimesh.set_instance_transform(2*i+j,Transform3D(b.scaled_local(size),p+b.y*size.y*.47))

func build() -> void:
	rng.seed = 7318
	ball.radial_segments = 14
	ball.rings = 7
	pipe.radial_segments = 10
	pipe.height = 1.
	disc.height = 1.
	disc.radial_segments = 96
	cloth.subdivide_depth = 21
	cloth.subdivide_width = 3
	daylight()
	crown()
	floorboards()
	mast()
	harp()
	bird()
	moth()
	for i in 2:
		ends.append(handle(i))
		var eye := group(Vector3.ZERO)
		hoop(eye,dyes[i],Vector3.ZERO,.68,.037)
		for k in 8:
			part(eye,ball,rim,Basis(UP,k*TAU/8).z*.68,Vector3.ONE*.084)
		eyes.append(eye)
		var guide := group(Vector3.ZERO)
		for k in 2:
			rod(guide,scarlet,Vector3.LEFT*.24+UP*(k-.5)*.42,Vector3.RIGHT*.24-UP*(k-.5)*.42,.078)
		guides.append(guide)
		threads.append(instances(self,pipe,dyes[i],96))
	flush()

func tether(data: Silk, players: PackedVector2Array, i: int) -> void:
	var carrying := data.hands[i] == Silk.HELD
	var locked := data.hands[i] == Silk.CLIPPED
	var jammed := data.snag[i] or (data.stage == 1 and not data.crossed() and data.hands[0] == Silk.CLIPPED and data.hands[1] == Silk.CLIPPED)
	var p := players[i] if carrying else data.grip(i)
	var points := PackedVector3Array()
	var hand := at(p,1.04 if i == 0 else .61)
	var flash := sin(elapsed*4.2)
	var end := ends[i]
	if data.stage < 2:
		var axis := data.center(i)
		var radial := axis.direction_to(p)
		var delta := data.offset(i,p) if carrying else 0.
		var arc := (data.turns[i]+delta)*Silk.EIGHTH
		var radius := 3.38 if i == 0 and data.stage == 1 else 1.01
		var h := 1.49 if i == 0 else .86
		var pin := at(axis,h)
		if carrying:
			hand -= at(radial)*.62+at(radial.orthogonal())*.36
			hand.y -= .073
		for j in 49:
			var t := j/48.
			points.append(pin+at(Vector2.DOWN.rotated(arc*t)*radius)-UP*(.45*t))
		var tail := points[-1]
		var loose := .036 if jammed else .12+.16*data.slack()/16.
		for j in range(1,13):
			var t := j/12.
			points.append(tail.lerp(hand,t)-UP*loose*sin(PI*t))
		end.rotation.y = -Vector2.DOWN.angle_to(radial)
		eyes[i].position = at(data.stop(i,4 if data.stage == 1 and i == 1 else 0),.032)
	else:
		hand = at(p if carrying else Silk.rail(i,data.spread[i]),.15 if data.stage == 3 else .76)
		if carrying:
			hand.x -= Silk.SIDE[i]*.7
			hand.z -= Silk.SIDE[i]*.38
		end.rotation.y = PI*.5
		eyes[i].position = at(Silk.rail(i,8),.035)
		var a := whistle.transform*Vector3(Silk.SIDE[i]*1.67,.16,0)
		points.append(hand)
		points.append(H+Vector3(Silk.SIDE[i]*3.14,1.77,0))
		points.append(a)
		for j in range(1,25):
			var angle := j*PI/24.
			points.append(whistle.transform*Vector3(Silk.SIDE[i]*1.67*cos(angle),.16-1.23*sin(angle),(-1+2*i)*.51))
	end.position = hand+UP*(.036*flash if not carrying and not locked else 0.)
	# Fold the idle handle flat when someone stands directly on it.
	var clearance := minf(players[0].distance_to(p),players[1].distance_to(p))
	end.scale = Vector3.ONE*(.49 if carrying else .85)
	if not carrying:
		end.scale.y *= lerpf(.1,1.,smoothstep(.1,.72,clearance))
	end.visible = not locked and data.stage < 3
	eyes[i].visible = data.stage < 3
	guides[i].visible = jammed
	guides[i].scale = Vector3.ONE*.57
	guides[i].position = hand+UP*.45
	guides[i].rotation = end.rotation
	var thread := threads[i]
	thread.material_override = scarlet if jammed else (pearl if locked or data.stage == 3 else dyes[i])
	var count := 0
	for j in points.size()-1:
		if points[j].distance_squared_to(points[j+1]) > .000001:
			thread.multimesh.set_instance_transform(count,shaft(points[j],points[j+1],.087 if i == 0 else .068))
			count += 1
	thread.multimesh.visible_instance_count = count

func update(data: Silk, players: PackedVector2Array, delta: float) -> void:
	elapsed += delta
	var target := minf(data.spread[0],data.spread[1])/8. if data.stage == 2 else float(data.stage == 3)
	lift = target if delta == 0 else move_toward(lift,target,delta*.71)
	whistle.position.y = lerpf(6.3,3.29,lift)+.086*sin(elapsed*1.57)*(1.-lift)
	var imbalance := float(data.spread[0]-data.spread[1])
	tilt = imbalance if not delta else lerpf(tilt,imbalance,1.-exp(-delta*10.))
	whistle.rotation.z = (.047*sin(elapsed*1.26)+.063*tilt)*(1.-lift)
	whistle.rotation.y = .86*lift*signi(data.turns[0])
	upper.visible = data.stage == 0
	fly(data,delta)
	for i in 2:
		var point := H+UP*9
		var buckle := whistle.transform*Vector3(Silk.SIDE[i]*1.6,.64,0)
		stays.multimesh.set_instance_transform(i,shaft(buckle,point,.062))
		stays.multimesh.set_instance_transform(i+2,shaft(buckle+FACE*.11,point+FACE*.11,.028))
		sails[i].rotation.z = Silk.SIDE[i]*lerpf(.58,-1.09,lift)
		tether(data,players,i)
	for i in drift.multimesh.instance_count:
		var p := Vector3(fposmod(i*17.3+elapsed*2.71,28.)-14.,3.9+3.6*sin(i*74.+elapsed*.68),
			fposmod(i*4.3-elapsed*.63,31.)-22.)
		var size := .021+.017*cos(i*2.74+elapsed*2.3)
		drift.multimesh.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(1.7,.56,1)*size),p))
