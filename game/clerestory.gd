extends "res://atlas_relief.gd"

# Large forms in the openings above the play space. Local coordinates keep
# every cut, seam and light source attached when a road changes frame.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const NIGHT := Color("19213a")
const COPPER := Color("b66335")
const IVORY := Color("ffe5b5")
const LAGOON := Color("257586")
const WINE := Color("772844")

# Reflected light, distant scattering, extinction multiplier, exposure multiplier.
# Only grade channels that blend during the walk between rooms.
const AIR := {
	"passage":["688ec1","394877",1.,.94],
	"grove":["719bbb","316262",.91,.97],
	"rain":["7389c6","322a51",.91,1.04],
	"prism":["72cdd5","114062",.84,.95],
	"aerie":["ab86c7","9a4c70",.91,.89],
	"wing":["898fc8","644372",1.13,.96],
	"silk":["af94ad","d37a58",1.22,.92],
	"whistle":["9f94de","7e527c",1.15,.98],
	"cochlea":["668ac5","264066",1.19,1.06],
	"loom":["9b88ba","302452",1.16,.94],
	"clock":["8e89d3","463579",1.25,.96],
	"eclipse":["836da5","452541",.87,.98],
	"highstreet":["b092ba","844d75",1.12,.91],
	"tide":["559dc5","103359",1.12,.87],
	"lowstreet":["7aa6ac","255366",1.04,.97],
	"berth":["8196bc","173355",.95,1.02],
	"springs":["cf928d","582039",.86,1.03],
	"resonance":["9971ad","511e41",1.28,.94],
	"helm":["aa91bb","b36776",1.27,.91],
	"wake":["8aa7c9","775587",1.37,.98],
}

func light_room(room: String, air: Environment) -> void:
	var grade: Array = AIR[room]
	air.ambient_light_color = air.ambient_light_color.lerp(Color(grade[0]),.48)
	air.fog_light_color = air.fog_light_color.lerp(Color(grade[1]),.58)
	air.fog_density *= grade[2]
	air.tonemap_exposure *= grade[3]

# A folded vane with a raised keel. Two independently curved edges let
# the broad side catch the sky even when the viewer approaches from below.
func vane(a: Vector3, b: Vector3, bow: Vector3, span: Vector3, tint: Color) -> void:
	var keel := PackedVector3Array()
	for i in 13:
		var t := i/12.
		keel.append(a.lerp(b,t)+bow*sin(PI*t))
	for side in [-1.,1.]:
		var edge := PackedVector3Array()
		for i in 13:
			var t := i/12.
			var opening := sin(PI*t)*(.47+t)
			edge.append(keel[i]+(side*span-bow*.38)*opening)
			if i == 0:
				continue
			var n := (keel[i]-keel[i-1]).cross(side*span-bow*.38).normalized()
			var base: int = count[0]
			for j in 4:
				var k := i-1+j/2
				var rim := j%2 == 1
				mass.set_color(tint.lerp(NIGHT,.57 if rim else .06))
				mass.set_normal(n*side)
				mass.set_uv(Vector2(.08 if rim else .29,0))
				mass.set_uv2(Vector2(side if rim else 0.,k*.72))
				mass.add_vertex(edge[k] if rim else keel[k])
			# At the tips the two rails meet. Emit a single triangle there.
			var faces := [0,1,2,1,3,2]
			if i == 1:
				faces = [1,3,2]
			elif i == 12:
				faces = [0,1,2]
			for offset in faces:
				mass.add_index(base+offset)
			count[0] += 4
		thread(COPPER,edge,.048,.23)
	thread(IVORY,keel,.056,.76)

func scroll(p: Vector3, radius: float, turns: float, tilt: float, color: Color) -> void:
	var path := PackedVector3Array()
	var seam := PackedVector3Array()
	var widths := PackedFloat32Array()
	for i in 73:
		var t := i/72.
		var a := turns*TAU*t+tilt
		var w := radius*(.025+.105*t*t)
		var q := p+radius*((X*cos(a)+Y*sin(a))*(.09+.91*t*t)-Z*t*.36)
		path.append(q)
		widths.append(w)
		seam.append(q+Z*w)
		if i%4 == 0:
			var v := (X*cos(a)+Y*sin(a))*w
			thread(COPPER,[q-v,q+Z*w*1.15,q+v],.085,.21)
	tube(color,path,widths,.12,false,10)
	thread(IVORY,seam,.082,.9)

func sculpture(room: String, dye: Color) -> void:
	match room:
		"passage":
			# A second, unopened seed with its husk peeling away.
			var p := Vector3(-7,13,-29)
			tube(COPPER,[p,p+Y*4.,Vector3(-12,11,-18)],[.2,.39,.8],.17)
			bulb(dye,p,1.4,2.6,1.4)
			for i in 9:
				var axis := X.rotated(Y,TAU*i/9.)
				vane(p-Y*2.6,p+Y*4.+axis*3.,axis*1.6,axis.cross(Y)*1.05,LAGOON)
		"grove":
			var p := Vector3(13,18,-42)
			tube(WINE,[p,Vector3(17,19,-38),Vector3(19,14,-32)],[.53,1.1,2.2])
			for i in 15:
				var axis := X.rotated(Z,i*2.4)
				vane(p,p+axis*(5.+i*.43),Z*3.,axis.cross(Z)*1.6,dye.lerp(WINE,i/16.))
			bulb(COPPER,p,2.,2.,.4)
		"rain":
			# Drops drawn into the roots, thinnest at the top.
			for i in 11:
				var p := Vector3(-15+i*3,18+3*sin(i*.75),-36-6*cos(i))
				var reach := 6.+4.*cos(i*1.2)
				tube(LAGOON,[p,p+Y,p+Y*2.,p+Y*reach+X*2.],[.04,.74,.48,.045],.34)
				bulb(dye,p+Y,.34,.66,1.8)
		"prism":
			for i in 13:
				var p := Vector3(7,10,-39)
				var axis := X.rotated(Z,.19+i*.21)
				tube(dye.lerp(LAGOON,i/13.),[p,p+axis*5.,p+axis*(7.+i%4)+Z*2.],[.13,1.,.02],.35,false,4)
		"aerie":
			var p := Vector3(-36,9,-42)
			tube(NIGHT,[p-X*3.,p+X*10.,p+X*15.+Y*3.],[1.7,.8,.12])
			tube(COPPER,[p+Y*23.,p+Vector3(19,7.2,-5.83)],[.38,.22],.15)
			for i in 12:
				var top := p+Vector3(i*1.7,23.-i*1.43,-i*.53)
				thread(IVORY,[p+X*i*.8,top],.1,.83)
				tube(COPPER,[top,top+Y*(1.+i%3)],[.21,.52],.17)
			vane(p,p+Y*26.,-X*4.,Z*3.,dye)
		"wing":
			tube(WINE,[Vector3(11,36,-42),Vector3(22,39,-42),Vector3(30,40,-35)],[.13,.91,1.57])
			for i in 14:
				var a := Vector3(11+i*.85,36+i*.24,-42)
				vane(a,a+Vector3(-16+i*.48,4-i*.64,6),Y*4.,Vector3(.65,.63,0),dye.lerp(WINE,i/14.))
		"silk":
			for i in 7:
				var path := PackedVector3Array()
				for j in 41:
					var t := j/40.
					var a := 12.*t+i*.86
					path.append(Vector3(-22+44*t,16-8*sin(PI*t)+1.4*cos(a),-29+2*sin(a)))
				tube(dye if i%2 else WINE,path,[.23],.32,false,6)
		"whistle":
			for side in [-1,1]:
				var p := Vector3(side*15,9,-33)
				scroll(p,5.,side*1.25,1.4,COPPER)
				tube(dye,[p,p+Y*4.,p+Y*8.-X*side*3.,p+Y*9.-X*side*5.],[.42,.52,1.,2.],.21)
		"cochlea":
			scroll(Vector3(9,12,-34),13.,2.36,-1.,dye)
		"loom":
			tube(COPPER,[Vector3(-22,15,-43),Vector3(22,15,-43)],[.31],.15)
			tube(NIGHT,[Vector3(-18,6,-32),Vector3(18,6,-32)],[.22])
			for i in 17:
				var a := Vector3(-21+i*2.6,15,-43)
				var b := Vector3(17-i*2.1,6,-32)
				thread(dye,[a,b],.064,.95)
				bulb(IVORY,a.lerp(b,.21+.16*sin(i)),.23,.33,1.7)
		"clock":
			var p := Vector3(-13,19,-31)
			tube(COPPER,[p,p+Z*5.,Vector3(-16,18,-22)],[.74,.5,1.3],.14)
			for i in 3:
				hoop(COPPER,p,8.-i,.29,Basis(Y,i*.73)*Basis(Z,.4),.21)
			for i in 24:
				var axis := X.rotated(Z,TAU*i/24.)
				tube(dye,[p+axis*7.7,p+axis*(9. if i%3 else 10.)],[.14,.23],.62)
			tube(IVORY,[p-Y*2.,p,p+Vector3(5,4,1)],[.56,.39,.04],.85)
		"eclipse":
			var p := Vector3(6,8,-31)
			bulb(NIGHT,p,6.,6.)
			for i in 18:
				var axis := X.rotated(Z,TAU*i/18.)
				vane(p+axis*5.,p+axis*(7.+i%4),axis.cross(Z)*2.,Z*1.3,dye)
			hoop(IVORY,p+Z*2.,5.81,.13,Basis.IDENTITY,2.)
		"highstreet","lowstreet":
			# Same viaduct both visits. Flood lamps above, exposed
			# foundations and the long waterline below after draining.
			for i in 4:
				var p := Vector3(-41+i*11,18,-49)
				if i == 0:
					var foot := p-X*5.5
					tube(NIGHT,[foot-Y*26.,foot,foot+Y*8.],[2.1,.84,1.4])
				var arch := PackedVector3Array()
				for j in 17:
					var a := PI*j/16.
					arch.append(p+Vector3(5.5*cos(a),7*sin(a),0))
				tube(WINE,arch,[.86],.07)
				thread(dye,arch,.18,.92)
				var pier := p+X*5.5
				tube(NIGHT,[pier-Y*26.,pier,pier+Y*8.],[2.1,.84,1.4])
				if room == "highstreet":
					bulb(dye,pier+Y*10.,1.3,2.3,1.45)
				else:
					for j in 4:
						vane(pier-Y*9.,pier+Vector3(j-2,-20,5),Z*2.,X*.54,LAGOON)
		"tide":
			for i in 12:
				var p := Vector3(-17+i*2.9,18+sin(i*.66),-53)
				vane(p,p+Vector3(3,4,-13),Y*3.,X*1.39,dye.lerp(LAGOON,i/12.))
		"berth":
			var p := Vector3(0,7.6,-9)
			for side in [-1,1]:
				thread(IVORY,[p+X*side*5.,Vector3(side*8,9,-6)],.061,.53)
			vane(p-X*5.,p+X*5.,-Y*1.5,Z*2.,COPPER)
			for i in 9:
				var rib := p+X*(i-4)
				tube(dye,[rib-Z*1.8,rib-Y*(1.5-.08*abs(i-4)),rib+Z*1.8],[.05,.15,.05],.32)
		"springs":
			for side in [-1,1]:
				var p := Vector3(7*side,10,-27)
				for i in 8:
					var axis := X.rotated(Y,i*PI/4)
					vane(p,p+Y*8.+axis*4.,axis*2.,axis.cross(Y)*1.3,dye if side<0 else LAGOON)
				bulb(IVORY,p,1.,1.7,1.18)
		"resonance":
			tube(COPPER,[Vector3(-15,15,-39),Vector3(15,15,-39)],[.49],.2)
			for i in 15:
				var p := Vector3((i-7)*1.6,8+3*abs(sin(i*.65)),-38-3*cos(i*.65))
				tube(WINE,[p,p+Y,p+Y*8.],[.87,.53,.76],.25)
				hoop(dye,p,.77,.12,Basis(X,1.21),1.38)
		"helm":
			var p := Vector3(19,11,-40)
			tube(NIGHT,[p-Y*23.,p-Y*5.,p],[3.1,1.7,.74])
			for i in 11:
				var axis := X.rotated(Z,.14+i*.245)
				vane(p,p+axis*(8.+i*.79),Z*5.,axis.cross(Z)*2.,dye.lerp(LAGOON,i/11.))
			hoop(COPPER,p,5.,.41)
		"wake":
			# Receding flukes, leaving the last sun open.
			for i in 5:
				var p := Vector3(23-i*10,12+i*3,-54-i*7)
				for side in [-1,1]:
					vane(p,p+Vector3(side*(8-i),3,2),-Y*2.,Z*3.,dye.lerp(LAGOON,i*.2))

# Pool centre, offset to the opening, colour temperature and beam half-angle.
# Split galleries have a pool on each bank. No shadow maps or per-frame work.
const OPENINGS := {
	"passage":[Vector3(-2,0,-4),Vector3(-7,9,-4),"ffa051",24],
	"grove":[Vector3(1,0,-2),Vector3(7,11,-5),"ffb35c",22],
	"rain":[Vector3(-2,0,-3),Vector3(-6,11,-4),"ff776a",26],
	"prism":[Vector3(8,0,-7),Vector3(6,10,-6),"83fff5",20],
	"aerie":[Vector3(10,0,-8),Vector3(7,12,-4),"ffcc80",19],
	"wing":[Vector3(2,0,-9),Vector3(9,11,-3),"ff805b",27],
	"silk":[Vector3(-3,0,-1),Vector3(-8,10,-3),"ffb468",23],
	"whistle":[Vector3(3,0,-8),Vector3(6,10,-6),"abecff",26],
	"cochlea":[Vector3(4,2,4),Vector3(-7,10,-5),"7fe4ff",25],
	"loom":[Vector3(10,0,-1),Vector3(6,11,-3),"ffc06b",21],
	"clock":[Vector3(21,2,17),Vector3(6,12,-6),"ba9aff",23],
	"eclipse":[Vector3(-8,0,-4),Vector3(-3,9,-6),"ff9259",24],
	"highstreet":[Vector3(-8,12,21),Vector3(-8,11,-5),"ffb362",21],
	"tide":[Vector3(2,0,-6),Vector3(9,15,-6),"84edff",18],
	"lowstreet":[Vector3(7,9,-5),Vector3(-7,12,-5),"ff935d",26],
	"berth":[Vector3(-1,0,1),Vector3(-4,6,-3),"ffbb71",28],
	"springs":[Vector3(1,0,0),Vector3(6,8,-5),"ff9058",27],
	"resonance":[Vector3(-2,0,-7),Vector3(-7,11,-5),"ff527d",26],
	"helm":[Vector3(2,0,5),Vector3(9,12,-4),"ff9967",21],
	"wake":[Vector3(-2,0,-2),Vector3(-9,12,-6),"ffb374",24],
}

func rake(parent: Node3D, room: String) -> void:
	var spec: Array = OPENINGS[room]
	var split := room in ["prism","aerie","loom","clock"]
	for bank in (2 if split else 1):
		var mirror := Vector3(-1 if bank else 1,1,1)
		var offset: Vector3 = spec[1]*mirror
		var lamp := SpotLight3D.new()
		lamp.position = spec[0]*mirror+offset
		lamp.basis = Basis.looking_at(-offset,Y)
		lamp.light_color = Color(spec[2])
		lamp.spot_angle = spec[3]
		lamp.spot_range = offset.length()*1.52
		var gain := .54 if room in ["rain","whistle","eclipse"] else .91
		lamp.light_energy = gain*offset.length_squared()
		lamp.light_specular = .27
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 42.
		lamp.distance_fade_length = 20.
		parent.add_child(lamp)
