extends Node3D

const Body = preload("res://body.gd")
const Berth = preload("res://berth.gd")
const Patina = preload("res://patina.gd")
const Relief = preload("res://berth_relief.gd")
const UP := Vector3.UP
const FRONT := Basis(Vector3.RIGHT,PI/2)
var replay_ticks := 0.
var ink := finish("15233d")
var slate := finish("315167")
var wood := finish("6f3e3a",0,Patina.WOOD)
var brass := finish("dc8840",0,Patina.BRONZE)
var wax := finish("ffce85")
var clay := finish("dc6650")
var tile := finish("308492")
var amber := finish("ff9a30",2.4)
var honey := finish("ffe0a3",2.8)
var jade := finish("37edd0",1.7)
var mist := finish("74caff",1.55)
var rose := finish("ff5756",2.2)
var glass := finish("106080",.22)
var opal := finish("4daaca",.46)
var flame := finish("fd9954",.97)
var cube := BoxMesh.new()
var drum := CylinderMesh.new()
var pearl := SphereMesh.new()
var hoops := {}
var batches := {}
var boat: Node3D
var lantern: Node3D
var gate: Node3D
var doors: Node3D
var shutter: Node3D
var iris: Node3D
var customs: Node3D
var scar: Node3D
var copies: Node3D
var mirror: Node3D
var eyes: Node3D
var landing: Node3D
var time := 0.
var sails: Array[Node3D] = []
var locks: Array[Node3D] = []
var grain := NoiseTexture2D.new()
var relief := Relief.tracery()
var planks := Relief.hull(false)
var gunwale := Relief.hull(true)
var cloth := Relief.canvas()
var swimmer := Relief.swimmer()
var sea: ShaderMaterial
var tide: ShaderMaterial
var fish_skin := ShaderMaterial.new()
var school := MultiMeshInstance3D.new()
var path: Node3D
var beams: Array[Node3D] = []
var lantern_glow: OmniLight3D
var echoes: Array[Node3D] = []
var marks: Array[Node3D] = []
var panes: Array[Node3D] = []
var shoal: Array[Node3D] = []
var lights: Array[Node3D] = []
var motes: Array[Node3D] = []

func finish(tint: String, glow := 0., kind := Patina.CERAMIC) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tint)
	mat.metallic = .58 if kind == Patina.BRONZE else .09
	mat.roughness = .38
	if glow:
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = glow
	else:
		Patina.apply(mat,kind)
	return mat

func group(p := Vector3.ZERO, parent: Node3D = self) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	n.position = p
	return n

# Static fittings share one draw per mesh and finish in their pivot's frame.
func part(n: Node3D, mesh: Mesh, mat: Material, p: Vector3, size: Vector3, rot := Basis.IDENTITY) -> void:
	if not batches.has(n):
		batches[n] = {}
	var key := [mesh,mat]
	if not batches[n].has(key):
		batches[n][key] = []
	batches[n][key].append(Transform3D(rot.scaled_local(size),p))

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
			if key[1] is ShaderMaterial or key[1].emission_enabled:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batches.clear()

func rod(n: Node3D, mat: Material, a: Vector3, b: Vector3, d: float) -> void:
	part(n,drum,mat,(a+b)/2,Vector3(d,a.distance_to(b),d),Basis(Quaternion(UP,a.direction_to(b))))

func ring(n: Node3D, mat: Material, p: Vector3, radius: float, wire: float, b := FRONT) -> void:
	var ratio := snappedf(wire/radius,.005)
	if not hoops.has(ratio):
		var mesh := TorusMesh.new()
		mesh.inner_radius = 1.-ratio
		mesh.outer_radius = 1.+ratio
		mesh.ring_segments = 6
		mesh.rings = 48
		hoops[ratio] = mesh
	part(n,hoops[ratio],mat,p,Vector3.ONE*radius,b)

func lamp(n: Node3D, p: Vector3, mat: StandardMaterial3D, reach: float, power: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = mat.albedo_color
	l.light_energy = power
	l.omni_range = reach
	n.add_child(l)
	return l

func signboard(n: Node3D, word: String, p: Vector3, w: float, size := .13) -> void:
	part(n,cube,ink,p,Vector3(w,size*1.8,.06))
	var label := Label3D.new()
	label.text = word
	label.font_size = 60
	label.pixel_size = size/55.
	label.modulate = Color("ffedbd")
	label.position = p+Vector3.BACK*.035
	n.add_child(label)

func hall() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("101b36")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b5d7ff")
	env.ambient_light_energy = .36
	env.ssao_enabled = true
	env.ssao_radius = .85
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = .93
	env.fog_enabled = true
	env.fog_density = .027
	env.fog_light_color = Color("174369")
	env.tonemap_exposure = .86
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52,138,0)
	sun.light_color = Color("8ee6ff")
	sun.light_energy = .94
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 22.
	add_child(sun)
	var paving := material(preload("res://berth_slate.gdshader"))
	for i in range(-9,9):
		for span in [[2.,4.],[4.,10.5],[-2.,2.],[-10.,-2.]]:
			var a := Vector2(i+.5,span[0])
			var b := Vector2(i+.5,span[1])
			var u := Vector3(a.x,Berth.height(a),a.y)
			var v := Vector3(b.x,Berth.height(b),b.y)
			var rot := Basis(Vector3.RIGHT,-atan2(v.y-u.y,v.z-u.z))
			part(self,cube,paving,(u+v)/2.-rot.y*.08,Vector3(.994,.16,u.distance_to(v)),rot)
			if i == 6 or i == 8:
				rod(self,brass,u,v,.045)
	part(self,cube,ink,Vector3(-1.5,5,-4.35),Vector3(15,20,.32))
	# A brass portcullis rides in a full-depth opening. In isolated
	# chapter views both outer doors stay down.
	for side in [-1,1]:
		part(self,cube,wood,Vector3(side*6.1,6,10.6),Vector3(6.8,18,.35))
	part(self,cube,wood,Vector3(0,-1.125,10.6),Vector3(5.4,3.75,.35))
	part(self,cube,wood,Vector3(0,10.425,10.6),Vector3(5.4,9.15,.35))
	part(self,cube,ink,Vector3(7.5,9.,-4.35),Vector3(3.,11.5,.32))
	part(self,cube,wood,Vector3(0,14,0),Vector3(19,.21,23))
	for s in [-1,1]:
		part(self,cube,ink,Vector3(9.2*s,5,0),Vector3(.42,20,23))
		for z in range(-3,11,3):
			var foot := Vector3(s*8.97,0,z)
			rod(self,wood,foot-UP*2,foot+UP*5,.51)
			for h in [2.,4.,6.]:
				part(self,cube,brass,Vector3(s*8.93,h,z+1.5),Vector3(.14,.096,2.94))
				for i in 9:
					var book := Vector3(s*8.99,h-.7,z+.165+i*.32)
					part(self,cube,wood if (i+z)%2 else tile,book,Vector3(.16,1.3,.265))
					for dy in [-.44,.44]:
						part(self,cube,brass,book+UP*dy,Vector3(.19,.029,.263))
					part(self,cube,ink,book,Vector3(.17,.41,.21))
					part(self,cube,brass,book-Vector3.RIGHT*s*.091,Vector3(.01,.091,.091),Basis(Vector3.RIGHT,.78))
			for j in 6:
				var rot := Basis(Vector3.BACK,s*(j+.5)*PI/12)
				part(self,cube,brass,Vector3(0,4.7,z)+rot.x*s*8.87,Vector3(.37,2.39,.34),rot)
				part(self,cube,wax,Vector3(0,4.7,z)+rot.x*s*8.64,Vector3(.1,2.3,.22),rot)
			for h in [1.4,1.62,4.8]:
				ring(self,brass,foot+UP*h,.29,.05,Basis.IDENTITY)
			if z%2:
				lamp(self,foot+UP*3.6,amber,5.,3.)
				part(self,pearl,amber,foot+UP*3.6,Vector3(.81,1.35,.81))
				for h in [3.14,3.53,3.61,4.06]:
					ring(self,brass,foot+UP*h,.43,.05,Basis.IDENTITY)
	# Inlaid harbour compass and the sealed doors from Low Street.
	var medallion := Vector3(0,.763,7.1)
	for r in [1.69,2.41,2.6]:
		ring(self,brass,medallion,r,.024,Basis.IDENTITY)
	for j in 32:
		var b := Basis(UP,j*TAU/32.)
		part(self,cube,wax if j%4 == 0 else brass,medallion+b.z*2.06,Vector3(.036,.009,.49 if j%4 == 0 else .16),b)
	doors = group()
	for side in [-1,1]:
		var p := Vector3(1.36*side,3.3,10.36)
		part(doors,cube,ink,p,Vector3(2.7,5.1,.19))
		for j in 7:
			part(doors,cube,tile,p+Vector3((j-3)*.35,0,-.115),Vector3(.32,4.81,.12))
		for h in [-1.,1.]:
			part(doors,cube,brass,p+Vector3(0,h*1.7,-.21),Vector3(2.7,.12,.12))
		ring(doors,brass,p+Vector3(-side*.93,-.6,-.29),.26,.045)
		lamp(self,p+Vector3(2.15*side,.4,-.62),jade,4.6,2.1)
		for j in 13:
			var b := Basis(Vector3.BACK,side*j*.107)
			part(self,cube,brass,Vector3(0,5.77,10.22)+b.x*side*2.78,Vector3(.19,.39,.21),b)
	window()
	customs = group(Vector3(0,6.85,-3.4))
	signboard(customs,"C U S T O M S     /     T I D E    R E C O R D S",Vector3.ZERO,6.,.24)
	for i in 13:
		var x := (i-6)*1.26
		var p := Vector3(x,7.4+sin(i*2.6)*1.5+absf(x)*.18,sin(i*4.9)*1.7)
		rod(self,brass,p,p+UP*8,.025)
		part(self,pearl,amber,p,Vector3(.27,.51,.27))
		for k in 6:
			var b := Basis(UP,TAU*k/6.)
			part(self,cube,brass,p+b.z*.135,Vector3(.036,.44,.036),b)
		ring(self,brass,p,.22,.036,Basis.IDENTITY)
		rod(self,brass,p,p-UP*.61,.028)
		part(self,pearl,honey,p-UP*.64,Vector3.ONE*.09)
	for i in 4:
		var dust := group()
		motes.append(dust)
		for j in 55:
			part(dust,pearl,mist if i%2 else honey,Vector3(8*sin(j*16.4+i),1+fmod(j*1.43,8.),2+5*cos(j*9.6+i)),Vector3.ONE*(.009+.013*absf(sin(j))))

func window() -> void:
	# The lower sector of the window is dark behind the two impressions.
	var centre := Vector3(0,6.54,-4.06)
	var pane := QuadMesh.new()
	part(self,pane,sea,centre,Vector3(9.58,9.58,1))
	var gilding := brass.duplicate() as StandardMaterial3D
	gilding.cull_mode = BaseMaterial3D.CULL_DISABLED
	gilding.emission_enabled = true
	gilding.emission = Color("d18e51")
	gilding.emission_energy_multiplier = .21
	iris = group(centre+Vector3.BACK*.32)
	part(iris,relief,gilding,Vector3.ZERO,Vector3.ONE)
	part(self,Relief.ribs(),gilding,centre+Vector3.BACK*.17,Vector3.ONE)
	for r in [1.93,3.96,4.61,4.82]:
		ring(self,brass,centre+Vector3.BACK*.34,r,.081)
		ring(self,opal,centre+Vector3.BACK*.39,r-.098,.018)
	for i in 72:
		var b := Basis(Vector3.BACK,i*TAU/72)
		var p := b.y*4.72+Vector3.BACK*.17
		part(iris,cube,brass,p,Vector3(.054,.57 if i%4==0 else .22,.067),b)
		part(iris,pearl,honey if i%4 == 0 else opal,p+Vector3.BACK*.051,Vector3.ONE*(.131 if i%4==0 else .067))
		if i%4 == 0:
			part(iris,pearl,opal,b.y*3.59+Vector3.BACK*.19,Vector3(.27,.51,.15),b)
	for side: int in [-1,1]:
		var post := Vector3(side*6.82,3.46,-3.72)
		for i in 9:
			var p := post+Vector3(side*(i-4)*.27,1.,.27*sin(i*.69))
			var base := Vector3(p.x,3.57,p.z)
			rod(self,brass,base,p+UP*(2.83+.37*sin(i*.68)),.17)
			rod(self,gilding,base,base+UP*.17,.31)
			for k in 2:
				ring(self,gilding,p+UP*(2.-k*.22),.131,.027,Basis.IDENTITY)
		lamp(self,post+Vector3(0,3.67,1.56),mist,5.2,3.6)
		lamp(self,Vector3(side*3.86,5.33,-2.1),amber,4.5,1.67)
	lamp(self,Vector3(0,9.1,-1.97),jade,7.,4.)
	# The same enamel appears at arm's length beneath the quay.
	var enamel := sea.duplicate() as ShaderMaterial
	enamel.set_shader_parameter("lower",true)
	for i in range(-2,3):
		if i == Berth.LIBRARY or i == 0: # Keep both projections and the wax clear.
			continue
		var p := Vector3(i*Berth.PITCH,.757,-1.451)
		part(self,pane,enamel,p,Vector3(.98,.98,1))
		part(self,relief,gilding,p+Vector3.BACK*.013,Vector3(.099,.099,.05))
		ring(self,brass,p+Vector3.BACK*.014,.496,.029)
		ring(self,opal,p+Vector3.BACK*.014,.469,.006)
		for k in 19:
			var b := Basis(Vector3.BACK,TAU*k/19.)
			part(self,pearl,brass,p+b.y*.498+Vector3.BACK*.042,Vector3.ONE*.036)
	school.multimesh = MultiMesh.new()
	school.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	school.multimesh.mesh = swimmer
	school.multimesh.instance_count = 11
	school.material_override = ink
	school.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(school)

func harbour() -> void:
	part(self,cube,wood,Vector3(0,1.45,.1),Vector3(11.8,.22,3.42))
	part(self,cube,tide,Vector3(0,1.58,.1),Vector3(11.6,.065,3.28))
	for j in 17:
		var p := Vector3((j-8)*.67,1.327,.03)
		part(self,cube,brass,p,Vector3(.037,.026,3.33))
		for h in [-1,1]:
			part(self,pearl,wax,p+Vector3(0,-.015,1.25*h),Vector3(.063,.025,.063))
		for k in 3:
			var q := Vector3((j-8)*.63,.18+k*.36,-1.48)
			part(self,cube,slate if (j+k)%2 else ink,q,Vector3(.62,.35,.04))
			part(self,pearl,brass,q+Vector3(.23,.1,.025),Vector3.ONE*.034)
	for j in 2:
		rod(self,brass,Vector3(-5.57,1.13-j*.75,-1.445),Vector3(5.57,1.13-j*.75,-1.445),.034)
	part(self,cube,ink,Vector3(0,.66,-1.62),Vector3(11.8,1.45,.22))
	for s in [-1,1]:
		part(self,cube,wood,Vector3(s*5.78,.69,.04),Vector3(.43,1.4,3.48))
		rod(self,brass,Vector3(s*5.74,0,1.7),Vector3(s*5.74,1.93,1.7),.39)
		for h in [.22,1.17,1.24,1.64]:
			ring(self,wax if h==1.24 else brass,Vector3(s*5.74,h,1.7),.23,.048,Basis.IDENTITY)
		lamp(self,Vector3(s*3.3,3.4,1.25),amber,5.5,1.9)
		lamp(self,Vector3(s*3,.88,1),jade,3.,1.35)
	for j in range(-22,23):
		var x := j*Berth.PITCH/10.
		part(self,cube,wax if j%10 else amber,Vector3(x,1.556,1.827),Vector3(.015,.097 if j%5==0 else .05,.01))
	for j in 3:
		rod(self,brass,Vector3(-5.72,1.41+j*.102,1.81),Vector3(5.72,1.41+j*.102,1.81),.055)
	for role in 2:
		var y := .18 if role else 1.66
		var z := -.99 if role else 1.32
		var col := jade if role else amber
		rod(self,brass,Vector3(-5.6,y,z),Vector3(5.6,y,z),.083)
		rod(self,col,Vector3(-5.6,y+.046,z),Vector3(5.6,y+.046,z),.017)
		for i in range(-2,3):
			var foot := Vector3(i*Berth.PITCH,y,z)
			ring(self,brass,foot,.286,.056,Basis.IDENTITY)
			for k in role+1:
				part(self,cube,col,foot+Vector3((k-.5*role)*.115,.02,.32),Vector3(.07,.06,.22))
			if role:
				rod(self,wood,foot-UP*.22,foot,.38)
				signboard(self,Berth.NAMES[i+2],foot+Vector3(0,1.,-.42),1.28,.123)
			else:
				signboard(self,Berth.NAMES[i+2],foot+Vector3(0,-.18,.526),1.25,.117)
	for i in 23:
		var x := (i-11)*.467
		var h := .43+absf(sin(17.4*i))*.85
		var base := Vector3(x,1.61,-1.14+.19*cos(i*1.65))
		part(self,cube,wax if i%3 else clay,base+UP*h*.5,Vector3(.435,h,.56))
		for s in [-1,1]:
			part(self,cube,tile,base+Vector3(.118*s,h+.087,0),Vector3(.36,.065,.67),Basis(Vector3.BACK,-s*.69))
		part(self,cube,brass,base+Vector3(.14,h+.16,-.15),Vector3(.092,.36,.11))
		var lit := group(base)
		panes.append(lit)
		for row in 2 if h < .85 else 3:
			for s in [-1,1]:
				var p := Vector3(.093*s,h-.15-.23*row,.286)
				part(self,cube,ink,base+p,Vector3(.12,.16,.023))
				part(lit,cube,flame,p+Vector3.BACK*.02,Vector3(.085,.126,.015))
	library()
	stair()
	nursery()
	boat = group()
	hull(boat,wood,brass)
	rod(boat,brass,Vector3(0,.26,0),Vector3(0,1.18,0),.038)
	part(boat,cloth,material(preload("res://berth_canvas.gdshader")),Vector3.ZERO,Vector3.ONE)
	part(boat,pearl,amber,UP*1.21,Vector3.ONE*.11)
	rod(boat,brass,Vector3(-.76,.42,0),UP*1.14,.014)
	rod(boat,wax,Vector3(.73,.42,0),UP*1.13,.013)
	rod(boat,brass,UP*.425,Vector3(.66,.425,0),.031)
	for j in 11:
		var u := (j-5)*.177
		part(boat,pearl,wax,Vector3(u*.805,.36+.04*u*u,.286*(1-u*u)),Vector3.ONE*.031)
	ring(boat,amber,Vector3(0,.24,.37),.135,.028)
	lamp(boat,Vector3(0,.57,.46),amber,1.55,.53)
	lantern = group()
	part(lantern,pearl,jade,Vector3.ZERO,Vector3(.27,.41,.27))
	for h in [-.22,.22]:
		part(lantern,drum,brass,UP*h,Vector3(.41,.085,.41))
		ring(lantern,jade,UP*h,.215,.017,Basis.IDENTITY)
	ring(lantern,brass,Vector3.ZERO,.31,.032)
	lamp(lantern,Vector3.BACK*.21,jade,1.75,.82)

func library() -> void:
	var tower := group(Vector3(-4.39,1.63,-.19))
	tower.rotation.z = .17
	for j in 4:
		var p := UP*(.47+.73*j)
		part(tower,drum,wax,p,Vector3(1.28,.77,1.28))
		for h in [-.32,.29]:
			part(tower,drum,brass,p+UP*h,Vector3(1.45,.085,1.45))
		for i in 13:
			var b := Basis(UP,TAU*i/13.)
			part(tower,cube,wood,p+b.z*.637,Vector3(.21,.4,.032),b)
			part(tower,pearl,amber if (i+j)%4==0 else tile,p+b.z*.66,Vector3(.155,.35,.03),b)
	for i in 11:
		part(tower,drum,tile if i%3 else brass,UP*(3.04+i*.078),Vector3(1.56-i*.14,.102,1.56-i*.14))
	part(tower,pearl,honey,UP*3.95,Vector3.ONE*.2)

func stair() -> void:
	var base := Vector3(-2.46,1.62,-.29)
	rod(self,brass,base,base+UP*2.22,.145)
	var last := base+Vector3.BACK*.59
	for i in 33:
		var b := Basis(UP,i*.352)
		var p := base+UP*i*.06
		part(self,cube,wax,p+b.z*.315,Vector3(.222,.06,.62),b)
		var foot := p+b.z*.59
		rod(self,brass,foot,foot+UP*.21,.025)
		if i:
			rod(self,amber,last+UP*.21,foot+UP*.21,.029)
		last = foot

func nursery() -> void:
	var p := Vector3(2.56,2.61,-.16)
	part(self,cube,clay,p,Vector3(1.02,2,.65))
	part(self,cube,wax,p+UP*1.01,Vector3(1.19,.14,.77))
	part(self,cube,tile,p+Vector3.BACK*.33,Vector3(.91,1.81,.024))
	p += Vector3.BACK*.37
	part(self,cube,amber,p+Vector3(.1,.42,0),Vector3(.39,.39,.034),Basis(Vector3.BACK,.785))
	for s in [-1,1]:
		var head := p+Vector3(.19*s,-.26,0)
		part(self,pearl,wax,head,Vector3(.135,.15,.042))
		part(self,cube,wax,head-UP*.21,Vector3(.146,.24,.04))
		rod(self,wax,head-UP*.1,p-UP*.13,.035)
		rod(self,wax,head-UP*.3,head-UP*.47,.045)
	rod(self,honey,p-UP*.14,p+Vector3(.1,.41,.02),.018)
	for i in 14:
		part(self,pearl,tile if i%2 else clay,Vector3(4.38+.53*sin(i*2.4),2.78+.19*sin(i),-.38+.28*cos(i)),Vector3(.37,.72,.24),Basis(Vector3.BACK,sin(i*3.7)))
	part(self,drum,wax,Vector3(4.38,2.46,-.38),Vector3(1.31,.17,1.31))
	for side in [-1,1]:
		rod(self,wood,Vector3(4.38+side*.43,1.61,-.34),Vector3(4.38+side*.43,2.4,-.34),.091)
		rod(self,brass,Vector3(4.38+side*.43,1.62,-.34),Vector3(4.38-side*.43,2.37,-.34),.045)

# Build the same sweeps of planking in wax and in the two projected negatives.
func hull(n: Node3D, body: Material, rail: Material) -> void:
	for piece in [[planks,body],[gunwale,rail]]:
		var coat := piece[1].duplicate() as StandardMaterial3D
		coat.cull_mode = BaseMaterial3D.CULL_DISABLED
		part(n,piece[0],coat,Vector3.ZERO,Vector3.ONE)
	for i in 4:
		part(n,cube,wax,Vector3(.26*(i-1.5),.384,0),Vector3(.07,.038,.4))

func profile(n: Node3D, direction: int) -> void:
	hull(n,glass,mist)
	for side in [-1,1]:
		var high: bool = side*direction < 0
		var p := Vector3(side*.32,.31 if high else .14,.29)
		part(n,cube,amber,p,Vector3(.19 if high else .42,.065,.056))
		part(n,pearl,honey,p,Vector3.ONE*.079)

func projections() -> void:
	copies = group()
	scar = group()
	mirror = group()
	eyes = group()
	for side in [-1,1]:
		var p := Vector3(side*2.12,4.51,-2.98)
		var impression := group(p,copies)
		impression.scale = Vector3(1.22,1.52,1.2)
		part(impression,cube,ink,Vector3(0,.28,-.33),Vector3(1.76,.63,.07))
		profile(impression,side)
		signboard(impression,"S T A I R" if side < 0 else "K I T E",Vector3(0,-.155,.06),1.62,.16)
		var trace := Vector3(-4.4+side*.49,.83-.128*side,-1.41)
		part(self,cube,wood,trace-Vector3.BACK*.019,Vector3(.79,.166,.029),Basis(Vector3.BACK,side*.081))
		for i in 5:
			part(self,pearl,brass,trace+Vector3(.27*sin(i*8.3),.05*cos(i*2.4),0),Vector3(.069,.029,.015))
		rod(scar,honey,trace-Vector3.RIGHT*(.14 if side<0 else .34),trace+Vector3.RIGHT*(.14 if side<0 else .34),.068)
		for j in 7:
			part(scar,pearl,amber,trace+Vector3((.13 if side<0 else .32)*sin(j*3.7),.032*sin(j*9.4),0),Vector3(.094,.044,.036))
	# Aligned V's close over a broken outline on both faces of the plate.
	for role in 2:
		var p := Vector3(0,.785,-1.36) if role else Vector3(0,4.4,-3.22)
		var k := .35 if role else 1.
		var mark := group(p)
		mark.scale *= k
		marks.append(mark)
		var echo := group(p+Vector3.BACK*.056)
		echo.scale *= k
		echoes.append(echo)
		for s in [-1,1]:
			var tip := Vector3(s*.68,-.64,0)
			rod(mark,brass,Vector3.ZERO,tip,.125)
			rod(echo,jade,Vector3.ZERO,tip,.06)
			for i in 6:
				part(mark,pearl,honey,tip*(i/5.),Vector3.ONE*.097)
		part(mark,drum,ink,Vector3.FORWARD*.075,Vector3(1.96,.035,1.96),FRONT)
		ring(mark,brass,Vector3.ZERO,1.,.057)
		ring(mark,amber,Vector3.ZERO,.915,.012)
		part(echo,pearl,jade,Vector3.ZERO,Vector3(.21,.42,.094))
		var flare := group(Vector3.ZERO,echo)
		beams.append(flare)
		for side in [-1,1]:
			for j in 5:
				part(flare,pearl,mist,Vector3(side*(.18+j*.125),-.14-j*.113,0),Vector3.ONE*.069)
		var eye := group(Vector3(0,.28,-.96) if role else Vector3(0,1.85,1.28),eyes)
		ring(eye,flame,Vector3.ZERO,.19,.036)
		part(eye,pearl,mist,Vector3.ZERO,Vector3(.22,.22,.11))
		var pins_at := group(p+Vector3.BACK*.22,mirror)
		pins_at.scale *= k
		profile(pins_at,Berth.STAIR)
		for s in [-1,1]:
			part(pins_at,cube,rose,Vector3(.32*s,.31 if s<0 else .14,.32),Vector3(.19 if s<0 else .42,.052,.026))
	path = group()
	for j in 21:
		part(path,pearl,jade,Vector3(0,(j+.5)/21.,0),Vector3(.046,.024,.046))
	# The double image resolves into a little family passing the lock.
	for i in 3:
		var fish := group()
		shoal.append(fish)
		part(fish,swimmer,fish_skin,Vector3.ZERO,Vector3.ONE)

	# Repeat the lantern slide in miniature below deck. Both eye lines
	# catch the lock falling behind the sail at the same instant.
	for role in 2:
		var film := group(Vector3(0,.73,-1.34) if role else Vector3(0,4.15,-1.94))
		film.scale *= .38 if role else 1.
		var sail := group(Vector3.ZERO,film)
		sails.append(sail)
		hull(sail,opal,flame)
		rod(sail,honey,UP*.39,UP*1.06,.029)
		var fabric := material(preload("res://berth_canvas.gdshader"))
		fabric.set_shader_parameter("replay",true)
		part(sail,cloth,fabric,Vector3.ZERO,Vector3(.82,.92,1))
		var bars := group(Vector3(-1.75,0,-.05),film)
		locks.append(bars)
		for i in range(-3,4):
			rod(bars,flame,Vector3(.16*i,-.47,0),Vector3(.16*i,.88,0),.033)
		rod(bars,brass,Vector3(-.55,.38,0),Vector3(.55,.38,0),.09)
		if role:
			for i in 3:
				var p := Vector3(1.29+.8*i,.58-.33*i,0)
				part(film,swimmer,fish_skin,p,Vector3.ONE*.72)
			lantern_glow = lamp(film,Vector3(0,0,.25),mist,2.,1.2)
		film.visible = false

func hatch() -> void:
	gate = group(Vector3(7.49,0,-2))
	for j in range(-4,5):
		rod(gate,brass,Vector3(j*.32,0,0),Vector3(j*.32,3.43,0),.084)
	for y in [.23,2.85]:
		part(gate,cube,wood,UP*y,Vector3(3.06,.27,.16))
	ring(gate,brass,UP*1.62,.72,.074)
	ring(gate,rose,UP*1.62,.61,.023)
	signboard(self,"M A I N T E N A N C E",Vector3(7.5,3.5,-1.95),2.93,.18)
	landing = group(Vector3(6,2.09,1.5))
	part(landing,pearl,honey,Vector3.ZERO,Vector3(.47,.71,.47))
	ring(landing,amber,Vector3.ZERO,.38,.035,Basis.IDENTITY)
	lamp(landing,Vector3.ZERO,amber,5.,5.)
	part(self,cube,ink,Vector3(5.73,.2,-6),Vector3(.54,6.64,9))
	part(self,cube,ink,Vector3(7.5,3.32,-6),Vector3(3,.42,8))
	shutter = group()
	part(shutter,cube,ink,Vector3(7.5,0,-9.91),Vector3(4,7,.44))
	for j in 10:
		var p := Vector3(7.5,1.45-.197*j,-2.2-.8*j)
		ring(self,clay,p,1.82,.22)
		for side in [-1,1]:
			part(self,pearl,clay,p+Vector3(side*1.55,0,0),Vector3(.31,2.3,1.02))
		var pulse := group(p)
		lights.append(pulse)
		ring(pulse,rose,Vector3.ZERO,1.625,.036)
		lamp(pulse,Vector3.ZERO,rose,2.7,1.9)

func material(shader: Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("grain",grain)
	return mat

func build() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 923
	noise.frequency = .032
	noise.fractal_octaves = 6
	grain.seamless = true
	grain.noise = noise
	sea = material(preload("res://berth_glass.gdshader"))
	tide = material(preload("res://berth_tide.gdshader"))
	fish_skin.shader = preload("res://berth_swimmer.gdshader")
	drum.height = 1.
	drum.radial_segments = 16
	drum.rings = 1
	pearl.radial_segments = 12
	pearl.rings = 6
	glass.roughness = .16
	hall()
	harbour()
	projections()
	hatch()
	flush()

func update(data: Berth, delta: float) -> void:
	time += delta
	iris.rotation.z = time*.019
	# Fade the sign and backing before they reach the subtitle at either eye height.
	var camera := get_viewport().get_camera_3d()
	if camera:
		var fade := 1.-smoothstep(6.,7.,to_local(camera.global_position).z)
		for part: GeometryInstance3D in customs.get_children():
			part.transparency = fade
	for i in motes.size():
		motes[i].position = Vector3(.39*sin(time*.23+i),.24*sin(time*.42+i),.19*cos(time*.37+i))
	replay_ticks = Body.countup(replay_ticks,data.elapsed,delta)
	var t := replay_ticks/60.
	var blend := 1.-exp(-delta*13.) if delta > 0 else 1.
	var sx := lerpf(boat.position.x,data.slots[0]*Berth.PITCH,blend)
	var lx := lerpf(lantern.position.x,data.slots[1]*Berth.PITCH,blend)
	boat.position = Vector3(sx,1.655+.017*sin(time*1.72),1.07)
	boat.rotation.z = .024*sin(time*1.35)
	lantern.position = Vector3(lx,.31,-.94)
	lantern.scale = Vector3.ONE*.61
	# Behind the glass a thin school banks through two broad turns.
	for i in school.multimesh.instance_count:
		var a := time*.31+i*.42
		var p := Vector3(2.88*sin(a),8.61+.58*cos(a)+.23*sin(a*2.+i),-3.92)
		var roll := atan2(-.58*sin(a)+.46*cos(a*2.+i),2.88*cos(a))
		var size := .55+.17*sin(i*2.31)
		var pose := Basis(Vector3.BACK,roll).scaled_local(Vector3(size,size,.12))
		school.multimesh.set_instance_transform(i,Transform3D(pose,p))
	path.visible = data.held != 0 and data.stage < 3
	path.position = lantern.position
	var ray := boat.position-lantern.position
	path.basis = Basis(Quaternion(UP,ray.normalized())).scaled_local(Vector3(1,ray.length(),1))
	copies.visible = data.evidence & Berth.SCAR and data.stage < 3
	scar.visible = copies.visible
	eyes.visible = data.stage == 2 and not data.held and data.aligned() and not data.reflected
	mirror.visible = data.reflected
	for role in 2:
		var k := .35 if role else 1.
		var echo := echoes[role]
		echo.position.x = (2*sx-lx)*.46
		echo.rotation.z = lerp_angle(echo.rotation.z,PI if data.slots[0] == 0 else 0.,blend)
		echo.visible = data.stage < 3 and not data.reflected
		beams[role].scale = Vector3.ONE*(.65+.41*fposmod(time*1.32,1.))
		if data.held:
			echo.position.y = marks[role].position.y+.019*sin(time*21.)
		else:
			echo.position.y = marks[role].position.y
		marks[role].visible = echo.visible
		marks[role].scale = Vector3.ONE*k*(1.+.031*sin(time*2) if not data.aligned() else 1.)
	for i in panes.size():
		panes[i].visible = t > .9+.24*i
	for i in shoal.size():
		var fish := shoal[i]
		fish.visible = t > 0
		var f := clampf((t-.57*i)/7.,0.,1.)
		var size := 1. if i == 0 else .54
		fish.scale = Vector3.ONE*size*maxf(.001,smoothstep(.0,.19,f))
		fish.position = Vector3(-5.4+(7.22+.86*i)*f+.17*sin(time+i),4.88+sin(f*TAU+time*.5+i)*.2-.45*i,-1.62)
		fish.rotation.y = .21*sin(time*3+i)
	for role in 2:
		var sail := sails[role]
		sail.get_parent().visible = t > 0.
		sail.position = Vector3(-3.55+3.93*smoothstep(0.,6.,t),-.63+.063*sin(time*2.),0)
		locks[role].visible = t > 6.
		locks[role].position.y = 1.45*(1.-smoothstep(6.,7.,t))
	lantern_glow.light_energy = .67+.25*sin(time*1.55)
	landing.visible = t >= 10.
	gate.position.y = 3.6*smoothstep(12.,14.,t)
	for i in lights.size():
		lights[i].visible = t>10. and fposmod(time*4.-i,12.)<3.
