extends Node3D

const Ear = preload("res://cochlea.gd")
const Patina = preload("res://patina.gd")
const UP := Vector3.UP
const Z := Vector3.BACK
const X := Vector3.RIGHT
const FRONT := Basis(X,PI/2)
var shell := finish("d4bda6")
var lip := finish("c65d49")
var ink := finish("102437")
var tile := finish("27636a")
var brass := finish("d18a45",0,.57)
var gold := finish("ffce89",0,.42)
var velvet := finish("84214c")
var flame := finish("ff9a41",1.65)
var aqua := finish("41ebd9",1.25)
var pearl := finish("fff3cb",2.7)
var pink := finish("ff7067",1.04)
var violet := finish("957dff",1.3)
var ball := SphereMesh.new()
var block := BoxMesh.new()
var tube := CylinderMesh.new()
var hoop := TorusMesh.new()
var batches := {}
var curtains: Array[Node3D] = []
var buds: Array[Node3D] = []
var washes: Array[Node3D] = []
var glints: Array[Node3D] = []
var lines: Array[Node3D] = []
var trails: Array[Node3D] = []
var shoal: Array[Node3D] = []
var gates: Node3D
var horn: Node3D
var door: Node3D
var empty: Node3D
var bridge: Node3D
var path: Node3D
var gear: Node3D
var tape: Node3D
var stars: Node3D
var spindle: Node3D
var impressions: Array[Node3D] = []
var last_felt := Ear.NONE
var felt_age := 0.
var reels: Array[Node3D] = []
var answers: Array[Node3D] = []
var phase := 0.
var previous_stage := -1
var time := 0.

static func at(p: Vector2, dy := 0.) -> Vector3:
	return Vector3(p.x,Ear.height(p)+dy,p.y)

func finish(hex: String, light := 0., metal := .08) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.roughness = .48
	m.metallic = metal
	if light:
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = light
	else:
		Patina.apply(m,Patina.BRONZE if metal > .4 else Patina.CERAMIC)
	return m

func group(parent: Node3D = self, p := Vector3.ZERO) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.position = p
	return node

# Collect repeated details per moving assembly, including growth rings and
# rivets. Bespoke ridged surfaces below use their own continuous mesh.
func part(parent: Node3D, mesh: Mesh, mat: Material, p: Vector3, size: Vector3, b := Basis.IDENTITY) -> void:
	var key := [parent,mesh,mat]
	if not batches.has(key):
		batches[key] = []
	batches[key].append(Transform3D(b.scaled_local(size),p))

func flush() -> void:
	for key: Array in batches:
		var items: Array = batches[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = key[1]
		mm.instance_count = items.size()
		for i in items.size():
			mm.set_instance_transform(i,items[i])
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = key[2]
		if key[2].emission_enabled:
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		key[0].add_child(n)
	batches.clear()

func rod(parent: Node3D, mat: Material, a: Vector3, b: Vector3, width: float) -> void:
	part(parent,tube,mat,(a+b)*.5,Vector3(width,a.distance_to(b)*1.02,width),Basis(Quaternion(UP,a.direction_to(b))))

func ring(parent: Node3D, mat: Material, p: Vector3, r: float, rot := Basis.IDENTITY) -> void:
	part(parent,hoop,mat,p,Vector3.ONE*r,rot)

func lamp(parent: Node3D, p: Vector3, mat: StandardMaterial3D, reach: float, power: float) -> void:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = mat.albedo_color
	l.light_energy = power
	l.omni_range = reach
	parent.add_child(l)

# A bell grown around a curved spine. Scallops continue down the throat
# and roll back over the rim, like a conch seen from inside.
func flare(parent: Node3D, length: float, radius: float, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 22:
		var t := minf(j,40-j)/20.
		var r := radius*(.13+.87*t*t*t)*(.91 if j==21 else 1.)
		for k in 73:
			var a := TAU*k/72
			var v := Vector3(cos(a),sin(a),0)*r*(1.+.047*cos(9*a+.68*t))
			v.y += radius*.32*t*t
			v.z = length*t+.06*radius*sin(9*a)*t*t
			st.add_vertex(v)
			if j and k:
				var i := j*73+k
				for idx in [i-74,i-73,i,i,i-1,i-74]:
					st.add_index(idx)
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = mat
	parent.add_child(node)
	var mouth := Z*length+UP*radius*.32
	for i in 9:
		var a := TAU*i/9
		part(parent,ball,gold,mouth+Vector3(cos(a),sin(a),0)*radius,Vector3.ONE*radius*.085)
	ring(parent,brass,mouth,radius,FRONT)
	ring(parent,flame,mouth-Z*.15*length-UP*.09*radius,.64*radius,FRONT)
	part(parent,ball,ink,Z*.45*length+UP*.065*radius,Vector3(.44,.44,.08)*radius)

func light_pool() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("091527")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("adc6ff")
	env.ambient_light_energy = .42
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ssao_enabled = true
	env.glow_enabled = true
	env.glow_intensity = .72
	env.fog_enabled = true
	env.fog_density = .015
	env.fog_light_color = Color("161d34")
	var sky := WorldEnvironment.new()
	sky.environment = env
	add_child(sky)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-51,148,0)
	sun.light_energy = .74
	sun.light_color = Color("acd9ff")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 55
	add_child(sun)
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	# End the pool beneath the western lip before the gallery descends.
	plane.size = Vector2(122.5,155)
	sea.position.x = 16.25
	sea.mesh = plane
	sea.position.y = -1.5
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = """shader_type spatial;
	varying vec2 p;
	void vertex(){
		p=VERTEX.xz+vec2(16.25,0.);
		VERTEX.y+=.15*sin(p.x*1.4+TIME*.5)*cos(p.y*.9+TIME);
	}
	void fragment(){
		vec2 uv=p+vec2(sin(p.y*2.+TIME*.5),cos(p.x+TIME*.43))*.23;
		float r=length(uv);
		float wave=sin(uv.x*3.+sin(uv.y*4.-TIME))+cos(r*4.-TIME);
		float lace=pow(max(0.,wave*.5),6.);
		ALBEDO=vec3(.005,.027,.047);
		EMISSION=vec3(.018,.21,.29)*(.08+lace)*exp(-.042*r);
		ROUGHNESS=.51;
		NORMAL=normalize(NORMAL+vec3(sin(wave)*.16,cos(wave)*.09,0.));
	}"""
	sea.material_override = m
	add_child(sea)

func spiral() -> void:
	# A tilted, interrupted coil. Amber nuclei shine through the seams of
	# its overlapping plates. The furthest whorl passes behind the gallery.
	var center := Vector3(-2,10,-29)
	for i in 197:
		var t := i/196.
		var a := 12.8*t-2
		var r := 1.6+24*t*t
		var b := Basis(Z,a)
		var p := center+b.x*r+Z*(t*9-1)
		var w := 1.+7*t*t
		part(self,ball,lip,p,Vector3(w*.88,w*.73,w),b)
		part(self,ball,shell,p+b.x*w*.18,Vector3(w*.78,w*.58,w*.96),b)
		part(self,ball,pink,p-b.x*w*.23+Z*w*.47,Vector3(.08,w*.17,.09),b)
		if i%4==0:
			part(self,ball,pearl,p+b.x*w*.19+Z*w*.48,Vector3.ONE*w*.04)
	for i in 34:
		var a := TAU*i/34
		var b := Basis(UP,a)
		if (b.z.x < -.88 and b.z.z < .22) or i in [32,33,0,1,2]:
			continue
		var foot := b.z*(39+4*sin(i))
		var h := 20+10*sin(i*2.42)
		part(self,ball,ink,foot,Vector3(15,h*2,16),b)
		for j in 5:
			var v := b*Basis(X,.24*j)
			part(self,ball,tile if i%3 else lip,foot+UP*h*.62+v.y*j*4,Vector3(3,15,4.2),v)
	# Overlapping shell plates curl in from either side of the inlet.
	# Leave the centre open for a view through to the upper coil.
	for side: int in [-1,1]:
		for j in 6:
			var p := Vector3(5+side*(12-j*.77),.4+j*2.4,34+j*1.6)
			var tilt := Basis(Z,side*(.11+.09*j))
			part(self,ball,ink,p,Vector3(10,21,7),tilt)
			part(self,ball,lip,p-X*side*2.,Vector3(6.4,19,5),tilt)
			part(self,ball,shell,p-X*side*2.47,Vector3(5.8,16,4.6),tilt)
			var edge := p-tilt.x*side*5.35
			rod(self,gold,edge-tilt.y*3.,edge+tilt.y*3.,.14)
			part(self,ball,pearl,edge,Vector3.ONE*.32)
	# Filter-feeders with long trailing filaments.
	for i in 13:
		var body := group(self,Vector3(20*cos(i*2.4),6.+fmod(i*3.2,9.),18*sin(i*2.4)))
		shoal.append(body)
		var color := aqua if i%3 else pink
		part(body,ball,tile,UP*.2,Vector3(1.3,.79,1.3))
		part(body,ball,flame,UP*.12,Vector3(.79,1,.79))
		for j in 11:
			var b := Basis(UP,j*TAU/11)
			part(body,ball,color,b.z*.54+UP*.21,Vector3(.21,.78,.28),b*Basis(X,-.57))
			rod(body,color,b.z*.55,b.z*.43-UP*(1.5+.86*sin(j*4+i)),.019)
	# Cilia growing away from the outer edge of the whorl.
	for i in 42:
		var a := .23*i
		var b := Basis(Z,a)
		var p := center+b.x*(3.+.15*i)+Z*4
		for j in 7:
			var q := p+b.x*1.23+b.y*(.14*j)+Z*.24
			rod(self,brass if j<4 else lip,p,q,.19-.02*j)
			p = q
		part(self,ball,flame,p,Vector3.ONE*.13)
	# Cool suspended plankton against the dark outer chamber.
	for i in 860:
		var b := Basis(UP,i*2.38)
		var p := b.z*(16+10*sin(i*.43))+UP*(9+8*sin(i*3.78))
		part(self,ball,aqua if i%4 else flame,p,Vector3.ONE*(.017+.012*(i%4)))
	lamp(self,center+Z*8,pink,19,5)
	lamp(self,Vector3(8,9,-14),aqua,17,4)

# Tessellate the exact walking curves. Each span's underside is edged with
# rolled bronze and two differently spaced rows of pins.
func paving(parent: Node3D, a: Vector2, b: Vector2, axis: Vector3, mat: Material) -> void:
	var u := at(b)-at(a)
	var along := u.normalized()
	var across := along.cross(UP).normalized()
	var basis := Basis(across,across.cross(along),-along)
	var p := (at(a)+at(b))*.5
	if parent == path:
		p.y += .029
	elif parent == bridge:
		p.y += .012
	var width := 3.76*absf(axis.dot(across))
	part(parent,block,mat,p-basis.y*.19,Vector3(width,.38,u.length()+.008),basis)
	for side: int in [-1,1]:
		var end := axis*side
		rod(parent,brass,at(a)+end*1.79,at(b)+end*1.79,.135)
		rod(parent,gold,at(a,.015)+end*1.51,at(b,.015)+end*1.51,.04)
		part(parent,ball,brass,p+end*1.64,Vector3.ONE*.093)
		rod(parent,ink,at(a,-.38)+end*1.42,at(b,-.38)+end*1.42,.35)

func galleries() -> void:
	gates = group()
	for which in 3:
		var across := X if which == Ear.CANAL else Z
		var start := -11.4 if which == Ear.CANAL else -9.4
		for i in 52:
			var a := Ear.rail(which,lerpf(start,11.4,i/52.))
			var b := Ear.rail(which,lerpf(start,11.4,(i+1)/52.))
			paving(self,a,b,across,ink if i%5 == 0 else tile)
			if which == Ear.CANAL and absf(a.y)<9.8:
				# Continuous low roof with long open windows onto the basin.
				var crown := at(a,1.57)
				part(self,ball,shell,crown,Vector3(4.65,.43,.97))
				if i%4==0:
					rod(self,brass,crown-X*2.25,crown+X*2.25,.26)
					for side: int in [-1,1]:
						part(self,ball,gold,crown+X*side*2.23,Vector3.ONE*.33)
				rod(self,aqua,crown+X-UP*.19,at(b,1.38)+X,.035)
				if i%6 == 0 and absf(a.y+6) > 1.7:
					for side: int in [-1,1]:
						part(self,ball,shell,crown+X*side*1.98-UP*.78,Vector3(.56,2.4,.57))
			elif which == Ear.HORN and a.x < 9.4:
				var parent := gates if absf(a.x-6.)<2.05 else self
				rod(parent,brass,at(a,.2)-Z*1.82,at(b,.2)-Z*1.82,.09)
			if i%6 == 0:
				var p := at(a)+across*(2.4 if which!=Ear.FELT else -2.4)
				part(self,ball,lip,p-UP*3,Vector3(2,6,2))
				# Both inlet lanes cross this planting strip. Keep the supports.
				if which == Ear.HORN and absf(a.x-5.)<3.:
					continue
				for j in 11:
					var rot := Basis(UP,j*2.4)*Basis(X,j*.11)
					var h := .45+.35*sin(j*5+i)
					part(self,ball,aqua if j%4==0 else tile,p+rot.y*h*.47,Vector3(.15,h,.27),rot)
		for i in 3:
			var socket := at(Ear.stop(which,i),.045)
			ring(self,brass,socket,1.21)
			ring(self,aqua if which==1 else flame,socket,.96)
			if which == Ear.FELT:
				reflector(i,socket)
			else:
				for j in 3:
					var pos := socket-across*1.89+(Z if which==1 else X)*.34*(j-1)
					var light := group(self,pos+UP*.38)
					glints.append(light)
					part(light,ball,aqua if which else flame,Vector3.ZERO,Vector3.ONE*.23)
					rod(gates if i==Ear.TAPE[which] else self,brass,pos,pos+UP*.29,.07)
				lamp(self,socket+UP*.94,aqua if which else flame,4,1.18)
	for side: int in [-1,1]:
		var corner := Vector2(11,11*side)
		part(self,tube,tile,at(corner,-.16),Vector3(4.35,.36,4.35))
		ring(self,brass,at(corner,.04),1.69)
	door = group(self,at(Ear.rail(Ear.CANAL,-9.65)))
	for i in range(-5,6):
		part(door,ball,brass,Vector3(.33*i,.63,0),Vector3(.32,2.1,.31))
		part(door,ball,pink,Vector3(.33*i,.84,0),Vector3.ONE*.16)

func reflector(i: int, p: Vector3) -> void:
	var panel := group(self,p-Z*5.4+UP*2.5)
	flare(panel,3.15,2.37,[shell,lip,tile][i])
	for j in i+1:
		var pos := UP*5.+X*(j-.5*i)+Z*1.9
		rod(panel,brass,pos,pos-UP*3.,.32)
		part(panel,ball,brass,pos,Vector3(.9,3,.9))
		part(panel,ball,pearl,pos+UP*1.45,Vector3.ONE*.41)
	part(panel,ball,ink,-Z*2,Vector3(6.,15.,5.))
	for side: int in [-1,1]:
		rod(panel,brass,X*side*2.56+Z*3.44-UP*3.5,X*side*2.56+Z*3.44+UP*3.25,.17)
		for j in 8:
			part(panel,ball,gold,X*side*2.56+Z*3.44+UP*(j*.8-2.8),Vector3.ONE*.23)
	var cloth := group(self,p-Z*1.93)
	curtains.append(cloth)
	for j in range(-10,11):
		var v := X*j*.23+Z*.08*cos(PI*j)
		part(cloth,ball,velvet,v+UP*2.8,Vector3(.42,6.7,.37))
		part(cloth,ball,gold,v+UP*5.69,Vector3.ONE*.16)
	rod(cloth,brass,-X*2.6+UP*5.6,X*2.6+UP*5.6,.17)
	lamp(self,p+UP*3,flame,6,1.8)

func basin() -> void:
	for z in 3:
		for x in 3:
			var p := Vector3(Ear.axis(x),-.84,Ear.axis(z))
			var bud := group(self,p)
			buds.append(bud)
			part(bud,ball,ink,Vector3.ZERO,Vector3(4,2.2,4))
			for i in 17:
				var b := Basis(UP,i*TAU/17)
				var lean := b*Basis(X,.56+.18*sin(i*2.4))
				var tip := b.z*1.05
				part(bud,ball,lip,tip,Vector3(.66,3.35,.7),lean)
				part(bud,ball,shell,tip+lean.y*.66-b.z*.16,Vector3(.44,1.89,.38),lean)
				part(bud,ball,pink,tip+lean.y*1.57,Vector3.ONE*.155)
			ring(bud,brass,UP*.94,.95)
			ring(bud,violet,UP*1.,.82)
			var wash := group(self,p+UP*1.18)
			washes.append(wash)
			ring(wash,pearl,Vector3.ZERO,1.45)
			lamp(wash,UP,flame,4,2)
	empty = group(self,Vector3(-6,.14,0))
	ring(empty,gold,Vector3.ZERO,1.57)
	ring(empty,flame,Vector3.ZERO,1.34)
	part(empty,tube,ink,-UP*.12,Vector3(2.6,.19,2.6))
	for i in 14:
		var a := i/14.
		part(empty,ball,pink,Vector3(.34*sin(a*15),1.4*a,-a*12),Vector3.ONE*.18)
	bridge = group()
	path = group()
	part(bridge,tube,shell,at(Ear.FOLD,-.16),Vector3(4.9,.39,4.9))
	ring(bridge,brass,at(Ear.FOLD,.05),1.63)
	for i in 39:
		var a := Ear.FOLD+Vector2.DOWN*i*.5
		paving(bridge,a,a+Vector2.DOWN*.5,X,shell)
	for i in 15:
		var a := Ear.FOLD+Vector2.RIGHT*i*.5
		paving(bridge,a,a+Vector2.RIGHT*.5,Z,shell)
	for i in 56:
		var a := Ear.FOLD+Vector2.LEFT*i*.5
		paving(path,a,a+Vector2.LEFT*.5,Z,ink)
		for side: int in [-1,1]:
			part(path,ball,pearl if i%7==0 else violet,at(a,.045)+Z*side*1.24,Vector3.ONE*.095)
	stars = group()
	gear = group(self,Vector3(-19,2.4,-6))
	gear.rotation.z = PI/2
	for i in 33:
		var b := Basis(UP,TAU*i/33)
		part(gear,block,brass,b.z*6.23,Vector3(.84,1,.97 if i else .38),b)
		part(gear,ball,violet,b.z*5.6+UP*.45,Vector3.ONE*.26)
	for r in [5.4,5.9,6.]:
		ring(gear,gold if r==5.4 else brass,Vector3.ZERO,r)
	for i in 380:
		var p := Vector3(-23.-i%15,12*sin(i*2.63)+3,-6.+11*cos(i*.39))
		part(stars,ball,pearl if i%6==0 else violet,p,Vector3.ONE*(.04+.01*(i%11)))
	for i in 8:
		var b := Basis(X,.21*i)
		ring(stars,violet if i==0 else brass,Vector3(-23-i*2,2,-6),5.-.27*i,b*Basis(Z,PI/2))
	lamp(stars,Vector3(-17,3,-6),violet,12,5)
	tape = group(self,at(Ear.FOLD,.83)-X*1.28-Z*1.45)
	tape.rotation.y = .68
	part(tape,ball,brass,-UP*.53,Vector3(1.,1.5,.94))
	part(tape,block,ink,Vector3.ZERO,Vector3(1.32,.89,.42))
	for side: int in [-1,1]:
		rod(tape,gold,Vector3(-.65,.43*side,.2),Vector3(.65,.43*side,.2),.035)
		rod(tape,brass,Vector3(.65*side,.43,.2),Vector3(.65*side,-.43,.2),.04)
		part(tape,block,velvet,X*side*.46-UP*.3+Z*.23,Vector3(.27,.08,.08))
	for j in 2:
		var answer := group(self,at(Ear.FOLD,.24))
		answers.append(answer)
		ring(answer,pearl if j else aqua,Vector3.ZERO,1.)
	for side: int in [-1,1]:
		var p := X*side*.31+Z*.23+UP*.12
		var reel := group(tape,p)
		reels.append(reel)
		part(reel,tube,gold,Vector3.ZERO,Vector3(.51,.09,.51),FRONT)
		ring(tape,flame,p+Z*.07,.21,FRONT)
		for i in 5:
			part(reel,ball,ink,Z*.055+Basis(Z,i*TAU/5).x*.132,Vector3.ONE*.097)
	for i in 2:
		part(tape,ball,aqua,Vector3(i*.21-.1,-.29,.24),Vector3.ONE*.1)
	lamp(tape,UP*.64,flame,5,2)

func instrument() -> void:
	horn = group()
	# The tape guide turns beside the horn. Two pale cuts break its rim.
	spindle = group(horn,Vector3(-.55,1.21,.68))
	ring(spindle,gold,Vector3.ZERO,.48,FRONT)
	part(spindle,tube,ink,Vector3.ZERO,Vector3(.93,.18,.93),FRONT)
	ring(spindle,brass,Z*.1,.32,FRONT)
	part(spindle,ball,gold,Z*.1,Vector3(.24,.24,.12))
	for side: int in [-1,1]:
		part(spindle,block,pearl,X*.36*side+Z*.12,Vector3(.28,.09,.08))
	rod(horn,brass,spindle.position,Vector3.ZERO,.11)
	# Each impact leaves a lit stud pressed into the hanging felt.
	for j in 3:
		var stud := group()
		impressions.append(stud)
		ring(stud,gold,Vector3.ZERO,.16,FRONT)
		part(stud,ball,aqua,Vector3.ZERO,Vector3(.19,.19,.12))
	rod(horn,brass,-X*1.5,Vector3.ZERO,.15)
	var bell := group(horn,UP*.61)
	bell.rotation.y = PI
	flare(bell,1.38,.73,brass)
	rod(horn,brass,Vector3.ZERO,UP*.63,.19)
	for i in 5:
		ring(horn,gold if i%2 else ink,UP*(.27+.06*i),.15)
	part(horn,ball,ink,UP*.61,Vector3(.47,.43,.57))
	ring(horn,gold,UP*.61+Z*.26,.17,FRONT)
	part(horn,ball,flame,UP*.61+Z*.28,Vector3(.23,.23,.07))
	for role in 2:
		var beam := group()
		lines.append(beam)
		var color := flame if role==0 else aqua
		rod(beam,color,Vector3.ZERO,Z,.056)
		for j in 31:
			part(beam,ball,color,Z*j/31.,Vector3(.135,.135,.006))
		for j in 3:
			var ripple := group()
			trails.append(ripple)
			ring(ripple,color,Vector3.ZERO,.64)
			part(ripple,ball,pearl,Vector3.ZERO,Vector3.ONE*.16)

func build() -> void:
	ball.radial_segments = 12
	ball.rings = 6
	tube.height = 1.
	tube.radial_segments = 10
	tube.rings = 1
	hoop.inner_radius = .966
	hoop.outer_radius = 1.034
	hoop.rings = 48
	hoop.ring_segments = 6
	for m in [brass,shell,lip,tile]:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	light_pool()
	spiral()
	galleries()
	basin()
	instrument()
	flush()

func update(data: Ear, players: PackedVector2Array, role: int, delta: float, human_x: float) -> void:
	time += delta
	if data.stage != previous_stage:
		phase = 0. if previous_stage>=0 else 1.
		previous_stage = data.stage
	phase = minf(1.,phase+delta*1.6)
	spindle.visible = data.stage==1 and role==0
	spindle.rotation.z = time*1.31
	felt_age += delta
	if last_felt != data.felt:
		last_felt = data.felt
		felt_age = 0.
	for j in 3:
		var stud := impressions[j]
		stud.visible = role==1 and j<data.caught()
		if stud.visible:
			var center := at(Ear.stop(Ear.FELT,data.felt),1.25)-Z*1.52
			stud.position = center+X*.46*(j-.5*(data.caught()-1))
			stud.scale = Vector3.ONE*(1.+.54*exp(-7.*absf(felt_age-.27*j)))
	for reel in reels:
		reel.rotation.z = time*2.8 if data.stage==3 else 0.
	for i in 2:
		var t := fposmod(time-1.25*i,2.4)
		answers[i].visible = data.stage==3 and t<1.1
		answers[i].scale = Vector3.ONE*(.16+t*(1.55 if i else 3.))
		answers[i].position.y = .12+.4*sin(PI*t/1.1)
	door.visible = data.stage == 0
	empty.visible = data.stage in [1,2]
	bridge.visible = data.stage >= 2
	gates.visible = not bridge.visible
	tape.visible = bridge.visible
	path.visible = data.stage == 3
	stars.visible = path.visible
	bridge.position.y = -2.*(1.-phase) if data.stage==2 else 0.
	path.position.y = -2.*(1.-phase)
	tape.position.y = .83+bridge.position.y
	gear.basis = Basis(Z,PI/2)*Basis(UP,time*(.12 if path.visible else .025))
	for i in shoal.size():
		shoal[i].position.y = 6.+fmod(i*3.2,9.)+.72*sin(time*.7+i)
		shoal[i].scale.y = .94+.21*sin(time*1.6+i)
	for i in 3:
		var curtain := curtains[i]
		var goal := 1. if data.felt==i else .105
		curtain.scale.y = move_toward(curtain.scale.y,goal,delta*2.) if delta else goal
	var cart := clampf(human_x,-8.,8.) if data.pins[0]<0 else Ear.axis(data.pins[0])
	horn.position = at(Ear.rail(Ear.HORN,cart),.21)-Z*1.9+X*.98
	horn.scale = Vector3.ONE*.65
	horn.visible = not bridge.visible
	for i in buds.size():
		var cell := Vector2i(i%3,floori(i/3.))
		var hit := data.crossing()==cell and data.stage<2
		washes[i].visible = hit
		washes[i].scale = Vector3.ONE*(1.+.4*sin(time*3.))
		var down := (bridge.visible and cell.x==2) or (path.visible and cell.y==0) or (empty.visible and cell==Ear.ECHO)
		buds[i].position.y = -2.75 if down else -.84+.08*sin(time*1.55+i)+(.72 if hit else 0.)
	for r in 2:
		var pin := data.pins[r]
		var index := Ear.socket(players[r],r)
		for j in 9:
			var bead := glints[9*r+j]
			bead.visible = role==r and j%3 < data.count_at(r,floori(j/3.))
			var faint := data.stage==1 and data.felt!=Ear.ECHO.x and floori(j/3.)!=Ear.ECHO[r]
			bead.scale = Vector3.ONE*(.55 if faint else 1.)*(1.+.26*sin(time*5.-j))
		var beam := lines[r]
		beam.visible = data.stage<2 and pin>=0
		var live := pin if pin>=0 else index
		var count := data.count_at(r,live)
		if live<0:
			for j in 3:
				trails[3*r+j].hide()
			continue
		var a := at(Ear.stop(r,live),.41)-(X if r else Z)*1.94
		if not r:
			a.y = 2.82
		var b := Vector3(-9,1.18,a.z) if r else Vector3(a.x,.6,-9)
		beam.position = a
		beam.basis = Basis(Quaternion(Z,a.direction_to(b))).scaled_local(Vector3(1,1,a.distance_to(b)))
		for j in 3:
			var ripple := trails[3*r+j]
			ripple.visible = live>=0 and j<count and (r==role or beam.visible)
			var t := fposmod((time-j*.27)/2.4,1.)
			ripple.position = b.lerp(a,t)
			ripple.scale = Vector3.ONE*(.45+t)
