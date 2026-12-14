extends Node3D

const Atlas = preload("res://atlas.gd")
const High = preload("res://highstreet.gd")
const Low = preload("res://lowstreet.gd")
const City = preload("res://city.gd")
const Body = preload("res://body.gd")
const Finish = preload("res://patina.gd")
const HIGH_WATER := 9.49
const UP := Vector3.UP
const FACE := Basis(Vector3.RIGHT,PI/2)
const FRONT := Vector3.BACK
var high := false
var flood: Node3D
var water := ShaderMaterial.new()
var rng := RandomNumberGenerator.new()
var cube := BoxMesh.new()
var ball := SphereMesh.new()
var column := CylinderMesh.new()
var spire := CylinderMesh.new()
var hoops := {}
var batches := {}
var ink := glaze("152039")
var slate := glaze("25344f")
var sea := glaze("216372")
var pearl := glaze("ebe2c0")
var wood := glaze("994831",0,Finish.WOOD)
var bronze := glaze("bc7532",0,Finish.BRONZE)
# Distant towers cast solid shadows. Keep their fine window and roof trim
# out of the sun's shadow cascades, in separate batches from nearby brass.
var distant_brass := glaze("bc7532",0,Finish.BRONZE)
var gold := glaze("ffd483",0,Finish.BRONZE)
var roof := glaze("b63e45")
var canvas_linen := glaze("c4ab86")
var weathered := glaze("40605c",0,Finish.BRONZE)
var leaf := glaze("3cad87",.13)
var rose := glaze("ff694b",.5)
var honey := glaze("ff9736",1.68)
var jade := glaze("1ce0ac",.64)
var mint := glaze("38ffda",1.24)
var milk := glaze("ffedba",2.6)
var blue := glaze("2a62ad")
var shade := glaze("10172d")
var boat: Node3D
var stairs: Node3D
var canvas: Node3D
var rig: Node3D
var sail: Node3D
var rudder: Node3D
var girls: Node3D
var gangway: Node3D
var spray: Node3D
var wheels: Array[Node3D] = []
var vanes: Array[Node3D] = []
var brakes: Node3D
var schools: Array[Node3D] = []
var lights: Array[Node3D] = []
var hands: Array[Node3D] = []
var swing_ticks := 0.
var launch_ticks := 0.
var orchard: Node3D
var windows: Node3D
var mooring: Node3D
var time := 0.

func glaze(hex: String, glow := 0., finish := Finish.CERAMIC) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.roughness = .39
	if glow:
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = glow
	else:
		m.metallic = .54 if finish==Finish.BRONZE else .09
		Finish.apply(m,finish)
	return m

static func at(point: Vector2, h := 0.) -> Vector3:
	return Vector3(point.x,h,point.y)

func group(p: Vector3, parent: Node3D = self, rot := Basis.IDENTITY) -> Node3D:
	var g := Node3D.new()
	parent.add_child(g)
	g.transform = Transform3D(rot,p)
	return g

# Keep transforms in the frame of the piece they move with.
func part(g: Node3D, mesh: Mesh, m: Material, p: Vector3, size: Vector3, b := Basis.IDENTITY) -> void:
	var key := [g,mesh,m]
	if not batches.has(key):
		batches[key] = []
	batches[key].append(Transform3D(b.scaled_local(size),p))

func flush() -> void:
	for key: Array in batches:
		var mm := MultiMesh.new()
		mm.mesh = key[1]
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = batches[key].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i,batches[key][i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = key[2]
		if key[2] not in [slate,sea,pearl,wood,bronze,roof,ink,blue]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		key[0].add_child(node)
	batches.clear()

func ring(g: Node3D, m: Material, p: Vector3, radius: float, wire: float, b := Basis.IDENTITY) -> void:
	var ratio := snappedf(wire/radius,.005)
	if not hoops.has(ratio):
		var mesh := TorusMesh.new()
		mesh.inner_radius = 1-ratio
		mesh.outer_radius = 1+ratio
		mesh.rings = 16 if radius<.5 else 40
		mesh.ring_segments = 6
		hoops[ratio] = mesh
	part(g,hoops[ratio],m,p,Vector3.ONE*radius,b)

func rod(g: Node3D, m: Material, a: Vector3, b: Vector3, d: float) -> void:
	part(g,column,m,(a+b)/2,Vector3(d,a.distance_to(b),d),Basis(Quaternion(UP,a.direction_to(b))))

func lamp(g: Node3D, p: Vector3, color: Color, reach: float, energy: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.position = p
	g.add_child(light)

func atmosphere() -> void:
	var membrane := ShaderMaterial.new()
	membrane.shader = Shader.new()
	membrane.shader.code = """shader_type sky;
	void sky(){
		vec3 d=EYEDIR;
		float reach=max(.08,d.y+.16);
		vec2 p=d.xz/reach;
		float v=sin(4.*p.x+cos(6.*p.y))+cos(4.*p.y+.19*TIME+sin(3.*p.x));
		float wave=sin(v*3.+sin(6.*p.y+.23*TIME));
		vec3 water=mix(vec3(.009,.03,.11),vec3(.009,.16,.24),.49+.23*v+.08*wave);
		float rays=pow(max(0.,1.-abs(wave)),5.)*.07;
		float slit=length(vec2(p.x+.42+.12*sin(2.*p.y),(p.y+.6)*.3));
		vec3 cut=vec3(1.,.71,.42)*(.24/(.055+slit*slit*7.));
		vec3 dawn=vec3(.78,.28,.22)*exp(-abs(d.y)*6.-abs(d.x+.34)*1.9);
		COLOR=mix(vec3(.04,.08,.19),water+cut+rays,smoothstep(-.03,.42,d.y))+dawn;
	}"""
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = membrane
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a4c8ff")
	env.ambient_light_energy = .43
	env.ssao_enabled = true
	env.ssao_radius = .72
	env.glow_enabled = true
	env.glow_intensity = .84
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_light_color = Color("485080") if high else Color("426184")
	env.fog_density = .015
	env.fog_sky_affect = .09
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46,145,0) if high else Vector3(-34,42,0)
	sun.light_energy = 1.83
	sun.light_color = Color("ffcd91")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 65
	add_child(sun)
	water.shader = Shader.new()
	water.shader.code = """shader_type spatial;
	uniform bool berth_open = false;
	uniform mat4 berth_from_sheet;
	varying vec3 pos;
	varying vec2 berth;
	void vertex(){
		pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
		berth=(berth_from_sheet*vec4(VERTEX,1.)).xz;
	}
	void fragment(){
		if (berth_open && abs(berth.x)<9.05 && berth.y<10.55 && berth.y> -11.5) discard;
		vec2 p=pos.xz;
		float t=TIME;
		float a=sin(2.*p.x+.8*t+sin(2.*p.y));
		float b=sin(4.*p.y+1.5*t+sin(1.1*p.x+a));
		float c=sin(14.*p.y+2.*a+b+1.5*t);
		vec3 n=normalize(vec3(.06*a,1.,.09*b+.045*c));
		NORMAL=(VIEW_MATRIX*vec4(n,0.)).xyz;
		float glint=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
		float lace=smoothstep(.89,.99,sin(b+a+c*.32));
		ALBEDO=vec3(.002,.044,.092);
		EMISSION=vec3(.009,.16,.18)*(.13+.23*lace)+vec3(.23,.32,.42)*glint;
		ROUGHNESS=.19;
		METALLIC=.19;
	}"""
	flood = Node3D.new()
	add_child(flood)
	var size := Vector3(260,.1,260)
	var centre := Vector3(0,HIGH_WATER-.05 if high else -.46,0)
	var berth := Atlas.placement("berth").affine_inverse()*Atlas.placement("lowstreet")
	water.set_shader_parameter("berth_from_sheet",berth*Transform3D(Basis.from_scale(size),centre))
	part(flood,cube,water,centre,size)

# Pull the broad flood sheet back to the city before the road descends.
func drain(fraction: float) -> void:
	# The eastern rim stays at +130 m. The western edge ends at -54 m.
	var retreat := 38.*smoothstep(0.,.60,fraction)
	flood.position.x = retreat
	flood.scale.x = 1.-retreat/130.

# A tier of recessed fanlights under an overhanging copper roof.
func tower(p: Vector3, r: float, levels: int, colour: Material, lean := 0., trim: Material = bronze) -> void:
	var b := Basis(FRONT,lean)
	var h := levels*3.
	part(self,column,colour,p+b.y*h*.5,Vector3(2*r,h,2*r),b)
	for floor_id in levels:
		var o := p+b.y*(3*floor_id)
		if high and o.y+3.+r*absf(b.x.y)<HIGH_WATER:
			continue
		part(self,column,ink,o,Vector3(2*r+.68,.26,2*r+.68),b)
		ring(self,trim,o+b.y*.14,r+.31,.058,b)
		for i in 12:
			var a := b*Basis(UP,TAU*i/12.)
			var w := o+a.z*r+a.y*1.38
			var lit := (i+3*floor_id+int(absf(p.x)))%9<2
			part(self,cube,ink,w,Vector3(.46*r,2,.18),a)
			part(self,cube,honey if lit else shade,w+a.z*.11,Vector3(.34*r,1.57,.12),a)
			part(self,cube,trim,w+a.z*.21,Vector3(.065,1.71,.09),a)
			part(self,cube,trim,w+a.z*.21+a.y*.37,Vector3(.38*r,.08,.09),a)
			part(self,ball,trim,w+a.y*1.,Vector3(.54*r,.29,.46),a)
	var cap := p+b.y*h
	part(self,column,bronze,cap,Vector3(2*r+.78,.36,2*r+.78),b)
	part(self,ball,roof if levels%2 else sea,cap+b.y*.28,Vector3(2*r+.45,r*1.45,2*r+.45),b)
	for i in 4:
		ring(self,trim,cap+b.y*(.4+.18*r*i),(r+.23)*sqrt(1.-pow(.25*i,2)),.055,b)
	part(self,spire,gold,cap+b.y*r,Vector3(.48,r*1.1,.48),b)
	part(self,ball,honey,cap+b.y*r*1.55,Vector3.ONE*.37)

func skyline() -> void:
	for i in 29:
		var a := i*TAU/29
		var r := rng.randf_range(40,65)
		if i%6!=1:
			tower(Vector3(sin(a)*r,-2,cos(a)*r-4),rng.randf_range(2.7,5),rng.randi_range(4,10),
				slate if i%3 else sea,rng.randf_range(-.16,.16),distant_brass)
	for z: int in [-36,-22,2,26,42]:
		var last := Vector3.ZERO
		for j in 31:
			var a := PI*j/30.
			var p := Vector3(44*cos(a)-7*sin(a),-4+43*sin(a),z+4*sin(a*2))
			if j:
				rod(self,slate,last,p,2.7+.68*cos(a*4))
				rod(self,bronze,last-UP*1.17,p-UP*1.17,.4)
				rod(self,honey,last-UP*1.38,p-UP*1.38,.073)
			last = p
	# The leaning stacks are held together by a pair of old binding straps.
	tower(Vector3(-21,0,1),4,8,sea,.19)
	tower(Vector3(-29,0,0),3,6,wood,-.05)
	for h: int in [11,17]:
		for j in 2:
			rod(self,bronze,Vector3(-30,h+j*.34,2.8),Vector3(-23,h+.7+j*.34,4.4),.25)
		for i in 13:
			part(self,cube,pearl if i%3 else roof,Vector3(-29+i*.44,h+.51+i*.045,3.1+i*.1),Vector3(.31,1.45,.32),Basis(FRONT,.17))
	tower(Vector3(14,-1,3),3.25,6,sea)
	tower(Vector3(24,-1,-12),4.2,8,wood)
	tower(Vector3(-24,-1,-25),3.8,7,sea)

func stair_lantern(q: Vector3) -> void:
	var core := q+UP*1.55
	rod(stairs,weathered,q-UP*.06,core,.095)
	part(stairs,ball,honey,core,Vector3(.29,.53,.29))
	for side: int in [-1,1]:
		part(stairs,column,bronze,core+UP*.208*side,Vector3(.31,.082,.31))
		rod(stairs,ink,core+Vector3(.14*side,-.2,0),core+Vector3(.14*side,.2,0),.032)
	part(stairs,spire,weathered,core+UP*.32,Vector3(.45,.18,.45))
	part(stairs,ball,gold,core+UP*.42,Vector3.ONE*.095)

func stairway() -> void:
	stairs = group(Vector3.ZERO)
	for i in 84:
		var t := i/84.
		var p := at(City.stair(t),10.*(1.-t))
		var a := Basis(UP,PI-t*City.ARC)
		part(stairs,cube,wood if i%7 else bronze,p-UP*.14,Vector3(3.18,.24,.46),a)
		# The exposed lip is on the downhill edge of each overlapping tread.
		var lip := p+a.z*.19-UP*.04
		part(stairs,cube,gold,lip,Vector3(3.12,.045,.058),a)
		for side: int in [-1,1]:
			part(stairs,cube,honey,lip+a.x*side*1.14,Vector3(.36,.05,.061),a)
			if i<5:
				continue
			var q := p+a.x*side*1.54
			var end := at(City.stair(t+1./84),p.y-10./84)+Basis(UP,PI-(t+1./84)*City.ARC).x*1.54*side
			rod(stairs,bronze,q+UP*.92,end+UP*.92,.104)
			if side==1 and i%4==1:
				# The first three lanterns would pierce the pump car landing.
				if not high or i>13:
					stair_lantern(q)
			elif i%3==0:
				rod(stairs,bronze,q-UP*.06,q+UP,.075)
				part(stairs,ball,milk if i%9==0 else gold,q+UP,Vector3.ONE*.17)
		if i%7==0:
			rod(stairs,bronze,p-a.x*2.9-UP*2,p+a.x*1.47-UP*.25,.24)
			lamp(stairs,p-a.x*1.55+UP*1.26,honey.albedo_color,4,.72)
	part(self,cube,slate,Vector3(9,-.23,9),Vector3(12,.44,3))
	part(self,cube,slate,Vector3(4,-.22,7),Vector3(3,.4,3))
	# The last metre below the salt band stays damp after the pumps stop.
	ring(self,pearl,Vector3(14,9.46,3),3.56,.081)
	for i in 44:
		var a := Basis(UP,TAU*i/44.)
		var p := Vector3(14,9.51,3)+a.z*3.55
		rod(self,sea,p,p-UP*rng.randf_range(.2,1.8),.079)
	# The flood landing folds back to the first tread when the water drops.
	# Its hoop retracts against the tower, clear of the descending rail.
	if high:
		part(self,cube,bronze,Vector3(8,9.79,3),Vector3(3,.38,3))
	else:
		part(self,cube,weathered,Vector3(8,9.79,3.75),Vector3(3,.38,1.5))
	var hub := Vector3(9.36 if high else 10.38,11.55,3)
	for i in 2:
		if not high:
			var bracket := hub+FRONT*(i*2-1)*1.66
			rod(self,weathered,bracket,bracket+Vector3.RIGHT,.34)
			continue
		var p := hub+Vector3(0,-1.55,i*2.2-1.1)
		rod(self,bronze,p,p+UP*3,.34)
		ring(self,gold,p+UP*2.7,.31,.062)
		part(self,ball,milk,p+UP*3,Vector3(.37,.76,.37))
	ring(self,bronze if high else weathered,hub,1.66,.22,Basis(FRONT,PI/2))
	mooring = group(hub-Vector3.RIGHT*.23)
	ring(mooring,mint,Vector3.ZERO,1.54,.04,Basis(FRONT,PI/2))
	lamp(mooring,Vector3(-.43,0,0),mint.albedo_color,5,1.8)
	for i in 18:
		var a := Basis(Vector3.RIGHT,i*TAU/18)
		part(self,ball,gold,mooring.position+a.y*1.66,Vector3.ONE*.16)
	for i in 2:
		var p := Vector3(16-i*3,.16,10.45)
		part(self,column,bronze,p,Vector3(.9,.54,.9))
		tree(self,p+UP*.25,1.28)

func street() -> void:
	for z in range(-11,3):
		for x in range(-10,5):
			var p := at(City.center(Vector3i(x,z,0)))
			if Low.street(x,z):
				part(self,cube,ink,p-UP*.25,Vector3(3,.42,3))
				for i in 3:
					for j in 3:
						part(self,cube,sea if rng.randf()<.14 else slate,p+Vector3(i-1,-.1,j-1),Vector3(.98,.19,.98))
				for side: int in [-1,1]:
					part(self,cube,bronze,p+Vector3(side*1.38,.006,0),Vector3(.05,.02,3))
					part(self,cube,bronze,p+Vector3(0,.006,side*1.38),Vector3(3,.02,.05))
				ring(self,bronze,p,.23,.036)
				continue
			if (x==-2 and z==-4) or (x<=-6 and z==-6) or (x==0 and z==2) or (x>=1 and z>=-2) or (x< -9 and z==-5):
				continue
			var sides := []
			for d in 4:
				var v: Vector2i = City.DIR[d]
				if Low.street(x+v.x,z+v.y):
					sides.append(d)
			if sides.is_empty():
				continue
			var h := 5.9 if z>=-6 else 9.85
			if x< -5 or x>=2 or z< -9:
				h += rng.randi_range(1,3)*3.
			var colour: Material = blue if z<=-8 else [wood,slate,sea][posmod(x+z,3)]
			part(self,cube,colour,p+UP*(h*.5-.35),Vector3(3,h+.7,3))
			part(self,cube,bronze,p+UP*h,Vector3(3.13,.24,3.13))
			if h>10:
				part(self,spire,roof,p+UP*(h+1.4),Vector3(4.3,2.8,4.3),Basis(UP,PI/4))
				part(self,cube,pearl,p+UP*9.48,Vector3(3.04,.11,3.04))
			# Exposed backs of the warehouses carry shuttered oriels and
			# vertical tide gauges visible across the opening from the stair.
			for d in 4:
				if d in sides:
					continue
				var a := Basis(UP,PI-d*PI/2)
				for k in floori((h+.2)/3.):
					var w := p+a.z*1.52+UP*(1.43+3*k)
					part(self,cube,ink,w,Vector3(1.88,2.28,.09),a)
					for side: int in [-1,1]:
						part(self,cube,wood,w+a.x*side*.47+a.z*.07,Vector3(.84,2.15,.11),a)
						for f in 3:
							part(self,cube,bronze,w+a.x*side*.8+a.z*.16+UP*(f-1)*.7,Vector3(.43,.1,.06),a)
					part(self,cube,bronze,w-UP*1.19+a.z*.08,Vector3(2.28,.13,.39),a)
					ring(self,gold,w+a.z*.16,.28,.045,a*FACE)
				if h>10:
					rod(self,bronze,p+a.z*1.57+a.x*1.28,p+a.z*1.57+a.x*1.28+UP*h,.17)
			for d: int in sides:
				var b := Basis(UP,PI-d*PI/2)
				var base := p+b.z*1.48
				for k in floori((h+.2)/3.):
					var w := base+UP*(1.45+3*k)
					part(self,cube,ink,w,Vector3(2.4,2.8,.08),b)
					part(self,cube,honey if (z+x+2*k)%5==0 else shade,w,Vector3(2.1,2.41,.1),b)
					for j in range(-2,3):
						part(self,cube,bronze,w+b.x*(j*.54)+b.z*.068,Vector3(.068,2.48,.04),b)
					for y: float in [-.88,.72,1.14]:
						part(self,cube,wood,w+UP*y+b.z*.09,Vector3(2.35,.095,.07),b)
					if k==0:
						for j in 7:
							var fringe := w+b.x*((j-3)*.41)+b.z*.49+UP*1.27
							part(self,cube,colour if j%2 else pearl,fringe,Vector3(.41,.07,1.15),b*Basis(Vector3.RIGHT,.21))
							part(self,ball,colour if j%2 else pearl,fringe+b.z*.55-UP*.14,Vector3(.44,.39,.14),b)
						part(self,ball,honey,w+UP*.7+b.x*1.27+b.z*.25,Vector3(.26,.49,.26))
						if (x+z)%3==0:
							lamp(self,w+b.z*.6+UP*.65,honey.albedo_color,4.6,1.65)
	# A flush launching quay and a pair of ribbed brass ways into the canal.
	part(self,cube,wood,at(Low.PIER,-.18),Vector3(7.6,.34,3))
	for i in 14:
		part(self,cube,bronze,at(Low.PIER)+Vector3(i*.53-3.44,0,0),Vector3(.035,.03,3))
	for side: int in [-1,1]:
		rod(self,bronze,Vector3(-17,.035,-12+side),Vector3(-28,-.28,-12+side),.16)
		rod(self,mint,Vector3(-17,.11,-12+side),Vector3(-28,-.21,-12+side),.044)
		var p := Vector3(-24,0,-12+side*2.3)
		rod(self,bronze,p-UP,p+UP*5,.33)
		part(self,ball,honey,p+UP*5,Vector3(.42,.8,.42))
	ring(self,bronze,Vector3(-24,3,-12),2.66,.14,Basis(FRONT,PI/2))
	ring(self,mint,Vector3(-24,3,-12),2.48,.035,Basis(FRONT,PI/2))
	lamp(self,Vector3(-21,2,-13),mint.albedo_color,7,2.3)

# Kite and string survive on the high face. The wet plaster below them
# carries the other half of the painting, at a child's eye height.
func nursery() -> void:
	for post: Vector2i in High.POSTS:
		var base := at(City.center(Vector3i(post.x,post.y,0)))
		var arch := post.y==-5
		var h := 17. if arch else (14. if post.x==-3 else 11.6)
		var bottom := 6. if arch else 0.
		part(self,cube,wood,base+UP*(h+bottom)/2,Vector3(2.78,h-bottom,2.78))
		for y: float in [7.,9.48,h-.36,h]:
			part(self,cube,pearl if y==9.48 else bronze,base+UP*y,Vector3(2.94,.16,2.94))
		part(self,spire,roof,base+UP*(h+1.4),Vector3(4.4,2.8,4.4),Basis(UP,PI/4))
		rod(self,gold,base+UP*(h+2.8),base+UP*(h+4),.095)
		if not arch:
			for d in 4:
				var b := Basis(UP,d*PI*.5)
				var w := base+b.z*1.4+UP*10.74
				ring(self,bronze,w,.82,.118,b*FACE)
				part(self,ball,ink,w,Vector3(1.56,1.56,.12),b)
				ring(self,mint,w+b.z*.057,.71,.027,b*FACE)
			continue
		var face := base+FRONT*1.41
		part(self,cube,sea,face+UP*11.35,Vector3(2.32,9.65,.13))
		part(self,cube,honey,face+UP*14.46+FRONT*.09,Vector3(1.38,1.38,.05),Basis(FRONT,PI*.25))
		part(self,cube,roof,face+UP*14.46+FRONT*.13,Vector3(1.11,1.11,.05),Basis(FRONT,PI*.25))
		for j in 19:
			var a := face+Vector3(.48*sin(.57*j),13.62-.4*j,.14)
			var end := face+Vector3(.48*sin(.57*(j+1)),13.22-.4*j,.14)
			rod(self,pearl,a,end,.06)
			if j%3==1:
				part(self,ball,gold,a,Vector3(.5,.18,.11),Basis(FRONT,.3))
	# The over-street chimney is carried on a corbel above the mural.
	part(self,cube,wood,Vector3(-2,4,-9),Vector3(2.96,8,2.96))
	part(self,cube,bronze,Vector3(-2,6.14,-10.5),Vector3(2.8,.33,5.5))
	for i in 7:
		var q := Vector3(-2,8.24,-9.06+i*.45)
		part(self,cube,bronze,q,Vector3(2.91,.13,.06))
	for side: int in [-1,1]:
		rod(self,gold,Vector3(-2+side*1.24,4.3,-10.5),Vector3(-2+side*1.24,6.,-13),.22)
	var mural := Vector3(-2,0,-10.67)
	part(self,cube,sea,mural+UP*2.8,Vector3(2.95,5.6,.13))
	girls = group(mural)
	for j in 19:
		var p := Vector3(1.19*sin(j*2.4),.86+1.88*absf(sin(.53*j)),-.11)
		part(girls,ball,milk,p,Vector3(.046,.046,.025))
	for i in 2:
		var p := Vector3(i-.5,.88+.17*i,-.15)
		part(girls,ball,honey,p+UP*.43,Vector3(.37,.4,.04))
		part(girls,spire,rose if i else mint,p-UP*.018,Vector3(.6,.84,.08))
		for s: int in [-1,1]:
			rod(girls,gold,p+Vector3(.12*s,-.32,0),p+Vector3(.18*s,-.73,0),.066)
			rod(girls,pearl,p+UP*.18,p+Vector3(s*.44,.52 if s==1 else .03,0),.07)
		rod(girls,milk,p+Vector3(.44,.52,0),Vector3(.3,5.5,-.09),.03)
		if i:
			rod(girls,gold,p+Vector3(-.44,.52,-.08),p+Vector3(-.1,.41,-.08),.089)
			part(girls,ball,bronze,p+Vector3(-.42,.52,-.08),Vector3(.18,.18,.11))
		for side: int in [-1,1]:
			part(girls,ball,ink,p+Vector3(side*.062,.45,-.038),Vector3.ONE*.04)
			part(girls,ball,wood,p+Vector3(side*.182,.56,-.035),Vector3(.15,.15,.063))
		part(girls,ball,wood,p+Vector3(0,.587,-.025),Vector3(.39,.16,.06))
	lamp(girls,Vector3(0,1.6,-1.4),honey.albedo_color,4,1.65)

func rooftops() -> void:
	part(self,cube,slate,Vector3(-6,9.63,11),Vector3(24.38,.7,5.8))
	part(self,cube,wood,Vector3(-8,9.61,21),Vector3(5.5,.75,4.6))
	for i in 24:
		part(self,cube,wood if i%2 else sea,Vector3(i-17.5,9.968,11),Vector3(.984,.055,5.68))
	for i in 19:
		var p := Vector2(-8,23+.5*i)
		part(self,cube,slate,at(p,High.height(p)-.13),Vector3(5.4,.25,.54),Basis(Vector3.RIGHT,-atan(.32)))
		for s: int in [-1,1]:
			var q := at(p,High.height(p))+Vector3(s*2.34,0,0)
			part(self,cube,bronze,q,Vector3(.14,.12,.56),Basis(Vector3.RIGHT,-atan(.32)))
			if i%4==0:
				rod(self,bronze,q,q+UP*.57,.084)
				part(self,ball,honey,q+UP*.63,Vector3(.22,.38,.22))
	for p: Vector2 in [Vector2(-16,11),Vector2(-7,11),Vector2(-8,21)]:
		tower(at(p,-4.5),2.4,3,sea)
	# Laundry warp. Knotted twin lines are light enough for the little body.
	for leg in 2:
		var a := at(High.HINGE if not leg else High.LINE,10)
		var b := at(High.LINE if not leg else Vector2(-17,11),10)
		var side := a.direction_to(b).cross(UP)
		for j in 6:
			var offset := side*(j-2.5)*.23
			rod(self,bronze if j in [0,5] else wood,a+offset,b+offset,.1)
		# Paired jade grips pick out the two bends above the water.
		var start := a.lerp(b,.36 if not leg else .12)-side*.96
		var end := b-side*.96
		for q: Vector3 in [start,end]:
			rod(self,weathered,q+side*.45,q,.13)
			rod(self,weathered,q-UP*.12,q+UP*1.04,.14)
			for h: float in [.63,.94]:
				rod(self,jade,q+UP*h,q+UP*(h+.14),.23)
			part(self,ball,gold,q+UP*1.12,Vector3.ONE*.19)
		var middle := (start+end)*.5+UP*.63
		rod(self,jade,start+UP*.83,middle,.073)
		rod(self,jade,middle,end+UP*.83,.073)
		for i in 25:
			var p := a.lerp(b,i/25.)
			rod(self,gold,p-side*.72,p+side*.72,.07)
			if i%3==1:
				part(self,cube,roof if i%2 else pearl,p+side*.69-UP*.35,Vector3(.56,.72,.05),Basis(UP,PI/2*leg))
	# The fabric is continuous from the hinge to either clew.
	canvas = group(at(High.HINGE,10))
	if not high:
		canvas.scale.z = .17
	for i in 9:
		var x := (i-4)*.31
		part(canvas,cube,roof if i%2 else canvas_linen,Vector3(x,-.09,-5.72),Vector3(.308,.14,11.5))
		if i%4==0:
			rod(canvas,bronze,Vector3(x,0,0),Vector3(x,0,-11.49),.072)
	ring(self,bronze,at(High.HINGE,10),1.72,.13)
	ring(self,gold,at(High.HINGE,10.024),1.39,.04)
	rig = group(at(High.HINGE,10))
	for s: int in [-1,1]:
		rod(rig,milk,Vector3(s*1.33,.09,0),Vector3(s*1.33,.09,-11.42),.046)
		grip(at(High.HINGE+Vector2(2.38*s,0),10),0,s)
		# Keep the lip of the hook beyond Robot's reach circle at eye height.
		grip(at(High.CLEWS[int(s>0)]+Vector2.UP*1.52,10),1,s)
		grip(at(High.DRUM+Vector2(1.8*s,-1.13),10),0,s)
	# A low open-sided trimmer with sight slots through the pipe.
	part(self,cube,sea,Vector3(-.14,11.48,9.44),Vector3(5.91,.28,2.16))
	for i in 3:
		var p := at(High.PIPE+Vector2((i-1)*2,-1.15),10)
		grip(p,1,i-1)
		rod(self,bronze,p+UP*1.5,p+UP*1.5+FRONT*2.18,.41)
		part(self,ball,mint,p+UP*1.5+FRONT*2.2,Vector3(.22,.22,.07))
	for x: float in [-2.95,-.53,1.52,2.85]:
		rod(self,bronze,Vector3(x,10,8.38),Vector3(x,11.5,8.38),.13)
	lamp(self,Vector3(.5,11.12,9.7),mint.albedo_color,4,1.8)
	gangway = group(Vector3.ZERO)
	part(gangway,cube,bronze,Vector3(4,9.84,7.7),Vector3(2.48,.3,1.3))
	part(gangway,cube,wood,Vector3(5.93,9.84,3),Vector3(1.48,.3,2.45))
	for s: int in [-1,1]:
		rod(gangway,milk,Vector3(5.17,10,3+s),Vector3(6.6,10,3+s),.052)
		rod(gangway,milk,Vector3(4+s,10,7.15),Vector3(4+s,10,8.18),.052)
	spray = group(Vector3.ZERO)
	for i in 104:
		var end := Vector3(-8,10.,1.)+Vector3(rng.randf_range(-1.1,1.1),0,rng.randf_range(-1.1,1.1))
		var point := end.lerp(Vector3(-17,35,-2),rng.randf_range(0.,1.))
		rod(spray,mint if i%5 else milk,point,point+Vector3(-.14,.39,-.05),.019)

func grip(p: Vector3, role: int, side: int) -> void:
	var g := group(p)
	hands.append(g)
	var color := mint if role else honey
	var h := .69 if role else 1.05
	part(g,column,bronze,UP*.135,Vector3(.77,.26,.77))
	part(g,column,sea,UP*(h*.5-.02),Vector3(.32,h-.38,.32))
	for i in 1+role:
		ring(g,color,UP*(.24+.094*i),.21,.033)
	var o := UP*h
	ring(g,gold,o,.34,.071,FACE)
	ring(g,color,o,.27,.029,FACE)
	part(g,ball,ink,o,Vector3(.53,.53,.13))
	for s: int in [-1,1]:
		rod(g,color,o+Vector3(.14*side,0,.09),o+Vector3(-.11*side,s*.14,.09),.049)
	part(g,ball,pearl,o+Vector3(0,-.32,.06),Vector3(.19,.15,.17))
	lamp(g,o+FRONT*.36,color.albedo_color,2.3,.52)

func tree(g: Node3D, root: Vector3, scale_factor: float) -> void:
	var crown := root+UP*1.38*scale_factor
	rod(g,wood,root,crown,.25*scale_factor)
	for i in 9:
		var b := Basis(UP,i*2.4)
		var end := crown+(b.z*rng.randf_range(.34,.81)+UP*rng.randf_range(.34,1.2))*scale_factor
		rod(g,bronze,crown-UP*.47*scale_factor,end,.093*scale_factor)
		for j in 9:
			var a := b*Basis(UP,j*2.4)*Basis(Vector3.RIGHT,rng.randf_range(-.35,1.3))
			part(g,ball,rose if (i+j)%3 else leaf,end+a.y*.28*scale_factor,Vector3(.22,.79,.37)*scale_factor,a)
		part(g,ball,honey,end-UP*.22*scale_factor,Vector3(.12,.26,.13)*scale_factor)

# Linked brass telltales between the bars and on the forward struts.
# The same arrow shows the driver's stroke at both heights. A shutter
# drops across it when either rider brakes or the trolley reaches a turn.
func telltale(p: Vector3) -> void:
	part(boat,column,ink,p,Vector3(.36,.09,.36),FACE)
	ring(boat,bronze,p,.18,.032,FACE)
	ring(boat,gold,p+FRONT*.042,.15,.009,FACE)
	var vane := group(p+FRONT*.055,boat)
	vanes.append(vane)
	for s: int in [-1,1]:
		rod(vane,mint,UP*.105,Vector3(.084*s,0,0),.033)
		part(boat,column,gold,p+Vector3(s*.18,0,.03),Vector3(.042,.027,.042),FACE)
	rod(vane,mint,UP*.1,-UP*.1,.034)
	part(brakes,cube,honey,p+FRONT*.062,Vector3(.232,.06,.027))

func garden() -> void:
	boat = group(Vector3.ZERO)
	var deck := 0. if high else 1.59
	orchard = group(UP*deck,boat)
	var frame := orchard
	var edge := 4.23 if high else 1.6
	part(frame,cube,wood,Vector3(0,-.13,(edge-4.23)*.5),Vector3(2.48,.24,edge+4.23))
	for side: int in [-1,1]:
		var a := Vector3(side*1.23,-.11,-4.22)
		rod(frame,bronze,a,Vector3(a.x,-.11,edge),.125)
		rod(frame,milk,a+UP*.125,Vector3(a.x,.015,edge),.04)
		tree(frame,Vector3(side*.73,0,-3.47),.86 if high else .7)
		for i in 12:
			var p := Vector3(side*1.09,0,-2.75+i*.34)
			part(frame,ball,leaf,p,Vector3(.19,.55,.52),Basis(FRONT,side*.45))
			part(frame,ball,rose if i%3 else honey,p+UP*.25,Vector3(.17,.18,.17))
	for i in 19:
		part(frame,cube,bronze,Vector3(0,-.01,-4.16+i*.31),Vector3(2.35,.04,.043))
	lamp(frame,Vector3(0,1,-2.7),honey.albedo_color,4,1.7)
	rudder = group(Vector3(0,.24,1.5),boat)
	sail = group(Vector3(-1.14,.01,-1.6),frame)
	rod(sail,bronze,Vector3.ZERO,UP*5.75,.12)
	part(sail,ball,milk,UP*5.77,Vector3.ONE*.23)
	for j in 18:
		var f := j/18.
		var w := 2.23-.72*f
		var p := Vector3(w*.5,1.13+4.4*f,sin(f*PI)*.74)
		part(sail,cube,roof if j%4 else pearl,p,Vector3(w,.275,.105),Basis(Vector3.RIGHT,.47*cos(f*PI)))
		part(sail,ball,gold,p+Vector3(w*.5,0,0),Vector3.ONE*.105)
	if high:
		return
	# Keep the centre aisle 1.34 m clear. The open afterdeck is level
	# with the street so either player can step away to inspect a corner.
	part(boat,cube,wood,Vector3(0,.018,2.95),Vector3(2.49,.065,2.65))
	brakes = group(Vector3.ZERO,boat)
	rod(boat,bronze,Vector3(-.67,1.06,1.78),Vector3(.67,1.06,1.78),.073)
	telltale(Vector3(0,1.075,1.86))
	for s: int in [-1,1]:
		for z: float in [-3.,1.13]:
			var p := Vector3(s*1.09,.44,z)
			rod(boat,bronze,p,p+UP*.97,.14)
			if z<0:
				telltale(p+Vector3(-s*.105,.57,.12))
			var axle := group(Vector3.ZERO,group(p,boat))
			wheels.append(axle)
			var b := Basis(FRONT,PI/2)
			part(axle,column,ink,Vector3.ZERO,Vector3(.87,.23,.87),b)
			for k: int in [-1,1]:
				ring(axle,gold,Vector3(k*.13,0,0),.34,.057,b)
				for a in 5:
					rod(axle,bronze,Vector3(k*.13,0,0),Vector3(k*.13,sin(a*1.257)*.33,cos(a*1.257)*.33),.047)
		# Two toothed races and a sliding yoke, visible above the steering bay.
		rod(boat,bronze,Vector3(.66*s,1.307,-3.96),Vector3(.66*s,1.307,1.49),.056)
		for j in 22:
			part(boat,cube,gold,Vector3(.66*s,1.303,j*.24-3.7),Vector3(.19,.055,.043))
		var handle := Vector3(s*.67,1.23,1.78)
		rod(boat,bronze,handle-UP*.37,handle+UP*.15,.09)
		rod(boat,honey,handle-Vector3(.23,0,0),handle+Vector3(.23,0,0),.127)
		for k: int in [-1,1]:
			rod(boat,honey,Vector3(.68*s,.065,3+.47*s),Vector3(.68*s+k*.27,.065,3),.072)
	for j in 3:
		var p := Vector3(.87,.058,(j-1)*1.5)
		var pin := Vector3(0,1.302,p.z)
		ring(boat,bronze,pin,.43,.047)
		for s: int in [-1,1]:
			rod(boat,mint,pin+Vector3(.23*(j-1),0,-.2),pin+Vector3(.15*s,0,.14),.043)
		ring(boat,bronze,p,.25,.034,Basis(FRONT,PI/2))
		for k in 2:
			for side: int in [-1,1]:
				var start := Vector3(.87*side,0,k*.105)
				rod(boat,mint,Vector3(0,p.y,p.z)+start,Vector3(0,p.y,p.z)+start*.56,.036)
		var light := group(p,boat)
		lights.append(light)
		part(light,ball,milk,UP*.39,Vector3(.12,.33,.12))
	rod(rudder,mint,Vector3(0,.12,0),Vector3(0,.12,-.73),.094)
	lamp(boat,Vector3(0,.96,-.1),mint.albedo_color,3.,1.3)

func life(data: City) -> void:
	for p in data.pages:
		var g := group(at(p,data.height(p)))
		if not high and p==data.pages[2]:
			g.position.x -= 1.12
		ring(g,bronze,UP*.4,.36,.051,FACE)
		for i in 4:
			part(g,cube,milk,Vector3((i-1.5)*.093,.4,0),Vector3(.035,.22+.17*sin(i),.1))
		ring(g,gold,Vector3.ZERO,.44,.045)
	for i in 5:
		var school := group(Vector3.ZERO)
		schools.append(school)
		for j in 11:
			var p := Vector3(rng.randf_range(-1,1),rng.randf_range(-.63,.63),rng.randf_range(-.61,.61))
			part(school,ball,rose if j%2 else mint,p,Vector3(.39,.127,.105))
			part(school,spire,gold,p-Vector3(.21,0,0),Vector3(.21,.2,.065),Basis(FRONT,-PI/2))
			part(school,ball,ink,p+Vector3(.1,.03,.043),Vector3.ONE*.04)
	for i in 260:
		var p := Vector3(rng.randf_range(-28,28),rng.randf_range(4,29),rng.randf_range(-28,21))
		part(self,ball,milk,p,Vector3.ONE*rng.randf_range(.024,.083))

func build(data: City) -> void:
	high = data is High
	rng.seed = 13215
	weathered.roughness = .92
	canvas_linen.roughness = .94
	ball.radial_segments = 10
	ball.rings = 5
	# Straight sides need only the top and bottom vertex loops.
	column.rings = 0
	spire.rings = 0
	column.height = 1.
	spire.height = 1.
	column.radial_segments = 16
	spire.radial_segments = 8
	spire.top_radius = 0.
	atmosphere()
	skyline()
	street()
	stairway()
	nursery()
	rooftops()
	garden()
	life(data)
	windows = group(Vector3.ZERO)
	for i in 11:
		var a := Basis(UP,i*.3+PI*.95)
		var p := Vector3(14,12.38,3)+a.z*3.79
		rod(windows,milk,p,p+UP*.19,.082)
	for i in 7:
		var p := Vector3(-14+i*2.24,10.15,13.83)
		part(self,cube,wood,p,Vector3(1.93,.49,.32))
		for j in 8:
			var f := p+Vector3((j-3.5)*.21,.3,0)
			part(self,ball,leaf,f,Vector3(.17,.47,.31),Basis(FRONT,j*.48))
			part(self,ball,rose,f+UP*.14,Vector3.ONE*.15)
	flush()
	update(data,0)

func update(data: City, delta: float) -> void:
	time += delta
	var previous := Vector2(boat.position.x,boat.position.z)
	var blend := Body.motion_blend(delta)
	var pos := previous.lerp(data.origin(),blend) if delta else data.origin()
	var h := 10. if high else 0.
	var bearing := data.bearing()
	sail.visible = high and data.stage<2
	sail.rotation.y = .12*sin(time*1.4)+.55*data.helm if data.helm!=City.REST else 0.
	gangway.visible = high and data.stage>=2
	mooring.visible = gangway.visible
	windows.visible = mooring.visible or not high
	spray.visible = high
	spray.position.y = -.43*fposmod(time*3.,1.)
	var swing := 0.
	if data is High:
		swing_ticks = Body.countdown(swing_ticks,absi(data.swinging),delta)
		swing = data.angle-signi(data.swinging)*swing_ticks/High.WIND
		h += .055*sin(time*1.54) if data.stage<2 else 0.
		for i in hands.size():
			hands[i].visible = (i in [0,1,3,4]) == (data.stage==0) and data.stage<2
	else:
		for grip_node in hands:
			grip_node.visible = false
		for i in lights.size():
			lights[i].visible = data.helm==i-1
		var steer := data.helm if data.helm!=City.REST else 0
		rudder.rotation.y = -.68*steer
		var spin := 0.
		if delta > 0:
			bearing = lerp_angle(-boat.rotation.y,bearing,blend)
			spin = (pos-previous).dot(Vector2.DOWN.rotated(bearing))/.435
		for i in wheels.size():
			if i%2:
				wheels[i].get_parent().rotation.y = .89*steer
			wheels[i].rotate_object_local(Vector3.RIGHT,spin)
		brakes.visible = not data.clock or data.brake>0
		for vane in vanes:
			vane.visible = not brakes.visible
			vane.rotation.z = PI if data.stroke<0 else 0.
		launch_ticks = Body.countdown(launch_ticks,data.launch,delta)
		if data.launch or data.victory:
			var t := smoothstep(0.,1.,1.-launch_ticks/240.)
			orchard.position = Vector3(0,1.59-1.62*t,-15*t)
		else:
			orchard.position = UP*1.59
	girls.visible = not high
	canvas.rotation.y = -atan(.6*swing)
	canvas.rotation.x = .17 if high and not data.stage else 0.
	rig.rotation.y = canvas.rotation.y
	rig.visible = high and data.stage>0
	boat.rotation.y = -bearing
	boat.position = at(pos,h)
	for i in schools.size():
		var a := time*.53+i*1.41
		var q := Vector3(3.45*sin(a),.27*sin(a*2),1.55*cos(a))
		schools[i].rotation.y = a
		schools[i].position = Vector3(-5,10.9,2)+q if i<2 else boat.position+q+Vector3(0,1.44,-2.)
		if not high:
			schools[i].position = Vector3(-28+.8*orchard.position.z,.56,-12)+q+Vector3(i*.9,.17*i,0)
