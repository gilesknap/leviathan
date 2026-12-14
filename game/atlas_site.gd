extends "res://atlas_relief.gd"

const Journey = preload("res://passage_journey.gd")
const Aerie = preload("res://aerie.gd")
const Wing = preload("res://wing.gd")
const Loom = preload("res://loom.gd")
const City = preload("res://city.gd")
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const FLAT := Basis(X,PI/2)
const INK := Color("142438")
const BLUE := Color("215067")
const JADE := Color("378982")
const WINE := Color("692e4b")
const ROSE := Color("d95657")
const BONE := Color("e8ba91")
const BRASS := Color("b37745")
const GOLD := Color("ffbc68")
const ICE := Color("6ce8de")

var visited: bool
var vein: Color
var light: float

func make(site: String, past: bool, keepsake: int, drained: bool) -> void:
	visited = past
	# The two cuts have the same colours as the original lantern. Repaired
	# tissue carries its filament on the way back, including after rejoin.
	vein = BRASS
	if past and keepsake != Journey.NONE:
		vein = GOLD if keepsake == Journey.MOON else ICE
	light = .82 if past else .06
	match site:
		"passage": passage()
		"grove": orchard()
		"rain": hollow()
		"prism": glasshouse()
		"aerie","wing": climb(site == "aerie")
		"silk": fork()
		"whistle": choir()
		"cochlea": shell()
		"loom": galleries()
		"clock": meridian()
		"eclipse": shaft()
		"highstreet": city(drained)
		"tide": stacks()
		"berth": window()
		"springs": springs()
		"resonance": vault()
		"helm": shoulder()
		"wake": prow()

# Uneven ranks of overlapping blades. Long dark roots close the spaces
# between the knuckles. Gold follows the split in the outermost layer.
func mantle(curve: PackedVector3Array) -> void:
	var ridge := PackedVector3Array()
	for i in curve.size()-1:
		var n := ceili(curve[i].distance_to(curve[i+1])/13.)
		for k in n:
			var p := curve[i].lerp(curve[i+1],float(k)/n)
			var phase := p.x*.19 + p.z*.23 + 1.75*sin(k*3.7+i)
			var axis := curve[i].direction_to(curve[i+1])
			var side := axis.cross(UP).normalized()
			var peak := p+UP*(7.*sin(phase)+9.*cos(.37*phase))+side*4.*sin(phase)
			ridge.append(peak-UP*15.)
			var base := peak-UP*83.+side*9.
			var bend := peak-UP*17.-axis*6.
			tube(INK if k%3 else BLUE,[base,base+UP*42.,bend,peak,peak+UP*3.+axis*5.],
				[18.,19.,15.,7.,.1],0.,false,10)
			for j in 4:
				var foot := bend+side*(j-1.5)*6.
				var h := 11.+6.*sin(j*.7+phase)+12.*sin(phase*.48)
				var tip := peak+axis*(15.-j*3.)+UP*(h+j*1.64)+side*(j-1.5)*8.
				var joint := foot.lerp(tip,.57)-axis*6.+UP*6.
				var edge := tip+axis*(3.+4.*cos(phase+j))-UP*2.
				var color := BLUE.lerp(JADE,.37+.34*sin(j*1.26+phase))
				tube(color,[foot-UP*23.,foot,foot.lerp(joint,.5)-axis*1.25,joint,
					joint.lerp(tip,.56)+UP*1.7,tip,edge],[6.,7.,6.3,5.,3.8,1.32,.05],0.,false,8,.69)
				tube(INK,[foot+side*3.,joint+side*3.,tip+side,edge],[1.3,.67,.31,.03])
				if j == 1:
					tube(BRASS,[foot-axis*5.,joint-axis*4.,tip,edge],[.51,.48,.28,.04],.26)
					for ray in 3:
						var b := joint.lerp(tip,.27*ray)
						thread(GOLD,[b-axis*4.,b+UP*4.,tip+axis*2.],.16,.35)
	tube(INK,ridge,[19.],0.,false,12)

# Longitudinal muscle, overlapping scutes, then the narrow branching line
# on the exposed edge. The buttresses go down into the body, not flat discs.
func bank(start: Vector3, end: Vector3, span: float) -> void:
	var rows := maxi(4,ceili(start.distance_to(end)/12.))
	var spine := PackedVector3Array()
	var sizes := PackedFloat32Array()
	for j in rows+1:
		var t := float(j)/rows
		var p := start.lerp(end,t)
		spine.append(p-UP*(span*.78+2.)+X*(2.*sin(4.*t)))
		sizes.append(span*(.72+.31*sin(PI*t)))
	# Roll both ends under, with converging roots below the terminal lip.
	for side: int in [-1,1]:
		var lip := spine[0 if side == 1 else -1]
		for i in 9:
			var base := lip+X*(i-4)*span*.15
			var elbow := base+Z*side*span*(.4+.18*cos(i*1.31))
			var tip := base+UP*span*.48
			tube(BLUE if i%3 else INK,[base-UP*74.,elbow-UP*16.,elbow,tip],
				[span*.25,span*.18,span*.13,.09])
			thread(vein,[elbow-UP*16.+Z*side*span*.18,elbow+Z*side*span*.13,tip],.16,light)
	tube(INK,spine,sizes,0.,false,16,.72)
	for s: int in [-1,1]:
		var border := PackedVector3Array()
		for j in rows+1:
			var p := spine[j]
			var w := sizes[j]
			var axis := X*s
			var crown := p+axis*w*.81+UP*(span*.42+2.5*sin(j*1.96+s))
			var elbow := p+axis*w*.66-UP*3.
			var root := p+axis*w*.15-UP*(92.+.5*span)
			tube(BLUE if j%3 else INK,[root,elbow-UP*22.,elbow,crown,crown+axis*3.+UP],
				[w*.53,w*.57,w*.42,w*.24,.12],0.,false,9)
			border.append(crown)
			if j%2:
				var tip := crown+Vector3(s*4.,6.+3.*cos(j),-6.)
				tube(JADE,[elbow,crown,tip],[2.,2.7,.03],0.,false,7,.38)
				thread(vein,[elbow+axis*2.,crown+axis*2.7,tip],.16,light)
		tube(vein,border,[.32],light)

func arch(p: Vector3, width: float, height: float, r: float, skew := 0.) -> void:
	var path := PackedVector3Array()
	var inlay := PackedVector3Array()
	for i in 21:
		var a := PI*i/20.
		var v := p+Vector3(width*cos(a)+skew*sin(a),height*sin(a),skew*.56*sin(2*a))
		path.append(v)
		inlay.append(v-UP*r)
	tube(BONE if visited else BLUE,path,[r])
	thread(vein,inlay,.14,light)

func passage() -> void:
	bank(Vector3(0,0,6),Vector3(0,0,-117),22.)
	for j in 8:
		arch(Vector3(0,-5,8.-j*14.),19.,32.+sin(j)*3.,1.5)
	var center := Vector3(0,7,-115)
	hoop(BRASS,center,12.1,.6)
	hoop(GOLD,center,11.58,.2,Basis.IDENTITY,light)
	hoop(BONE,center,14.35,.25,Basis(UP,.21))
	var heart := Vector3(0,9,-102)
	for j in 9:
		var axis := Basis(UP,j*TAU/9.).x
		var base := heart-UP*6.
		var bud := heart+axis*3.28
		var end := heart+axis*2.+UP*(5.2+1.4*sin(j*3.4))
		tube(WINE if j%3 else ROSE,[base,base+axis*2.,bud,end],[.32,1.,1.6,.14],light*.7)
		thread(GOLD,[base,bud+axis*1.55,end],.15,light)
		tube(WINE,[bud,end,end+axis*7.+UP*6.,end+axis*13.+UP*10.],[.62,1.12,.54,.05])
	for i in 36:
		var ray := Basis(Z,TAU*i/36.).y
		thread(GOLD,[center+ray*11.,center+ray*(15. if i%3 else 17.)],.19,light)
	# The fork, folded ribs and moored craft follow the crossing itself.
	var deck := Journey.height(Journey.JOIN)
	for s: int in [-1,1]:
		var path := PackedVector3Array()
		for i in 25:
			var d := lerpf(Journey.FORK,Journey.JOIN,i/24.)
			path.append(Vector3(s*Journey.path(d),Journey.height(d)-.48,-d))
		tube(JADE,path,[2.1],0.,false,8,.24)
		for i in path.size():
			path[i].y += .52
		thread(vein,path,.14,light)
		for j in 4:
			var rib := PackedVector3Array()
			var edge := PackedVector3Array()
			var widths := PackedFloat32Array()
			for i in 23:
				var t := i/22.
				var a := lerpf(-1.1,1.51,t)
				var p := Vector3(s*((11.+j)*cos(a)+2.6),6.+(12.+1.52*j)*sin(a),-125.-4.8*j-t*7.)
				var w := 1.63*(1.-t)+.16
				rib.append(p)
				widths.append(w)
				edge.append(p+Vector3(-s*cos(a),-sin(a),.14)*w)
			tube(BONE,rib,widths,0.,false,10,1.39)
			thread(vein,edge,.11,light)
			for i in [5,9,14]:
				var basis := Basis(Quaternion(Z,rib[i].direction_to(rib[i+1])))
				hoop(BRASS,rib[i],widths[i]*1.15,.14,basis,.1,true)
	# The ship is moored at the split jetty. Two slack lines meet the
	# sloping lip of the entry crown outside the playable disc.
	var boat := Vector3(0,deck,-Journey.boat(Journey.DURATION))
	var quay := Vector3(0,deck,-Journey.SHORE)
	tube(INK,[quay+Z*3.-UP*15.,quay+Z*3.-UP*5.,quay+Z*3.-UP*.44],[4.85,4.31,3.62])
	for j in 19:
		var q := quay+Z*(j*.52-1.56)
		var w := 5.8 if j < 4 else 3.37
		tube(JADE if j%3 else BLUE,[q-X*w-UP*.26,q+X*w-UP*.26],[.36],0.,false,8,.67)
		thread(BRASS,[q-X*w-UP*.06,q+X*w-UP*.06],.045,.13)
		for s: int in [-1,1]:
			var rivet := q+X*(w-.29)*s
			thread(GOLD,[rivet-UP*.1,rivet+UP*.032],.082,.26)
	tube(INK,[boat+Z*4.-UP*.58,boat-UP*.88,boat-Z*4.-UP*.58],[3.46,3.8,3.46],0.,false,16,.16)
	for s: int in [-1,1]:
		var post := quay+Vector3(4.7*s,-.12,-1.56)
		var rim := quay+Vector3(3.2*s,-.59+.49*s,-6.44)
		var sag := post.lerp(rim,.56)-UP*.73
		tube(BRASS,[post-UP*.48,post+UP*.42],[.23])
		hoop(GOLD,post+UP*.32,.23,.047,FLAT,.3)
		var rope := PackedVector3Array([post+UP*.22,post.lerp(sag,.5)-UP*.19,sag,sag.lerp(rim,.5)-UP*.17,rim])
		tube(JADE,rope,[.21,.19,.15,.13,.082])
		for i in rope.size():
			rope[i].y += .16-.024*i
		thread(vein,rope,.034,light)
		var rail := boat+X*s*3.34
		for j in 10:
			var q := rail+Z*(j*.84-3.8)
			tube(BRASS,[q-UP*1.2,q+UP*.18+X*s*(.55-.02*pow(j-4.5,2))],[.14])
		for j in 8:
			var foot := quay+Vector3(s*(6.1+j*.38),-1.8,1.5+2.*j)
			var height := 3.+1.3*cos(j*2.23)
			tube(BLUE,[foot-UP*18.,foot-UP*4.,foot,foot+UP],[3.6,2.8,1.6,.11])
			for k in 7:
				var d := Basis(UP,k*2.4).x
				var tip := foot+d*2.8+UP*(height+sin(k))
				var bend := foot+d+UP*height*.72
				var end := tip+d*.75-UP*.37
				var leaf := ROSE.lerp(GOLD,.41+.39*sin(k*1.45+j))
				tube(leaf,[foot,foot.lerp(bend,.61),bend,bend.lerp(tip,.5)+UP*.22,tip,end],
					[.13,.38,.53,.46,.22,.015],.06,false,8,.27)
				thread(vein,[foot,bend+UP*.14,tip+UP*.07,end],.038,light)
				if k%2:
					bulb(GOLD,tip,.085,.19,.62)
			if j < 3:
				thread(BRASS,[foot+UP*.37,quay+X*s*4.-UP*.78,rail-Z*3.8],.084,.12)
		for j in 5:
			var tree := Vector3(s*(22.+2.8*sin((2*j+int(s>0))*3.82)),-6.,-134.-6.*j-3.*int(s>0))
			var top := tree+UP*(18.+6.*sin(j*3.6+s))
			tube(WINE,[tree-UP*24.,tree,top-UP*6.,top],[5.,3.,2.1,.23])
			for k in 8:
				var d := Basis(UP,k*2.4+j).x
				var tip := top+d*(7.+2.*sin(k))+UP*(3.+3.*cos(k))
				tube(ROSE if k%3 else GOLD,[top-UP*7.,top,tip-UP,tip+UP*2.],[1.,2.,2.6,.04],.05,false,6,.48)
		thread(BRASS,[rail+Z*4.,rail+X*s*.6,rail-Z*4.],.24,.14)
		thread(vein,[rail+Z*4.+UP*.2,rail+X*s*.6+UP*.2,rail-Z*4.+UP*.2],.09,light)
	hoop(GOLD,boat+UP*.04,2.07,.09,FLAT,.42)

# The split trunk, two ranks of petals and hooked anthers share the
# orchard's local centre, golden-angle phyllotaxis and outer profile.
func blossom() -> void:
	var p := Vector3(-1,34,-19)
	for foot: Vector3 in [Vector3(-19,9,-17),Vector3(11,9,-20)]:
		tube(WINE,[foot-UP*4.,foot,foot+UP*6.,foot.lerp(p,.45)+UP*4.,p],
			[2.,3.,3.6,3.2,2.])
	for j in 37:
		var d := Vector3(cos(j*2.4),0,sin(j*2.4))
		var outer := j%2 == 0
		var span := (30. if outer else 18.)+3.*sin(j*1.78)
		var h := (8. if outer else 18.)+2.7*sin(j*.96)
		var tip := p+d*span+d.cross(UP)*4.+UP*h
		var mid := p+d*span*.67+UP*h*.32
		var bend := tip-d*3.-UP*4.
		var path := PackedVector3Array([p,p+d*6.-UP,mid,bend,tip])
		tube(Color("f43728") if outer else Color("ff9727"),path,[1.1,3.6,5.9,3.21,.025],.86,false,8,.18)
		thread(GOLD,[p,mid+UP,bend+UP*.6,tip],.21,.82)
		if outer:
			var drop := mid-UP*(9.+3.6*sin(j*1.71))
			tube(vein,[mid,mid-UP*4.+d.cross(UP),drop],[.29,.17,.08],light)
			bulb(GOLD,drop,.39,.94,.76)
	for j in 19:
		var d := Vector3(cos(j*2.4),0,sin(j*2.4))
		var tip := p+d*(8.+5.*sin(5.*j))+UP*(27.+4.*sin(j*1.41))
		var hook := tip+d*1.86-UP*1.13
		tube(ROSE,[p,p+d*2.+UP*12.,tip-d-UP*2.,tip,hook],[.7,.5,.34,.24,.14],.49)
		bulb(GOLD,hook,.82,1.19,1.18)

func orchard() -> void:
	blossom()
	bank(Vector3(0,0,10),Vector3(0,-10,-112),35.)
	for p: Vector3 in [Vector3(-8,0,9),Vector3(9,0,10),Vector3(-19,0,-17),Vector3(11,0,-20),
			Vector3(-1,0,-37),Vector3(27,0,-56),Vector3(-25,0,-63),Vector3(17,0,-79),
			Vector3(-16,-4,-92),Vector3(8,-12,-106),Vector3(37,-3,-90)]:
		var top := p+UP*(16.+4.*cos(p.x))
		tube(WINE,[p-UP*26.,p,p.lerp(top,.5)-X*2.,top],[6.,3.,2.2,1.])
		for j in 12:
			var d := Basis(UP,j*2.4+p.z).x
			var end := top+d*(8.+4.*sin(j))+UP*(3.+3.*cos(j*2.))
			var bend := top.lerp(end,.55)+UP*2.
			tube(ROSE if j%3 else GOLD,[top-UP*5.,top+d*2.,bend,end,end+UP*2.],
				[.8,1.5,3.,1.7,.04],.05,false,6,.42)
			if visited and j%3 == 0:
				thread(vein,[end,end-UP*4.],.11,light)
				bulb(GOLD,end-UP*4.,.41,.96,.92)

func hollow() -> void:
	bank(Vector3(0,0,18),Vector3(0,4,-72),23.)
	for j in 32:
		var a := TAU*j/32.
		var p := Vector3(21.*sin(a),0,46.*cos(a)-27.)
		var d := Vector3(cos(a),0,-sin(a))
		var outward := d.cross(UP)
		var tip := p+d*7.+UP*(39.+4.*sin(3.*a)+6.*sin(j*3.42))
		var bend := p+UP*22.+d+outward*(3.*sin(j))
		tube(WINE if j%3 else BLUE,[p-UP*24.-d*4.,p,bend,tip,tip+UP*2.],[5.,4.,3.6,2.7,.22])
		tube(vein,[p+outward*4.,bend+outward*3.6,tip+outward*2.7],[.28,.38,.14],light)
		for i in 5:
			var branch := d*(i-2)*2.4+outward*(3.+1.5*cos(i+j))
			var leaf := tip+branch+UP*(5.+2.4*sin(i+j))
			tube(JADE if i else ROSE,[tip-UP*6.,tip,leaf-UP*2.,leaf,leaf+branch*.4-UP],
				[.8,1.5,2.6,1.1,.02],.08,false,6,.4)
			if i%2:
				thread(vein,[leaf,leaf+outward-UP*5.,leaf-UP*12.],.14,light)

func glasshouse() -> void:
	bank(Vector3(0,0,6),Vector3(0,0,-112),19.)
	for z: float in [6,-3,-16,-29,-37,-50,-63,-71,-84,-97,-112]:
		arch(Vector3(0,5,z),16.6,13.,.48)
		for s: int in [-1,1]:
			var foot := Vector3(s*16.6,5,z)
			tube(BRASS,[foot-UP*15.,foot],[.69])
	for j in 13:
		var a := PI*j/12.
		var p := Vector3(16.6*cos(a),5.+13.*sin(a),0)
		tube(JADE if j%3 else BRASS,[p+Z*6.,p-Z*112.],[.28])
		if visited:
			thread(vein,[p+UP*.24+Z*6.,p+UP*.24-Z*112.])

func climb(harps: bool) -> void:
	var n := Aerie.SUMMIT if harps else 3
	var step := Vector3(0,Aerie.RISE,-Aerie.PITCH) if harps else Vector3(0,Wing.RISE,-Wing.PITCH)
	bank(Z*2.,step*n-Z*15.,18.)
	for j in n+1:
		var p := step*j
		for s: int in [-1,1]:
			var base := p+Vector3(s*20.,-9,-11)
			tube(WINE,[base-UP*65.,base,base+UP*12.,base+UP*18.],[5.,5.,3.5,.09])
			if harps:
				for i in 4:
					var ring := base+UP*i*2.
					tube(ROSE if i%2 else BRASS,[ring,ring+UP*1.3],[5.4])
				if j == n:
					var lift := Vector3(0,10 if visited else 0,-15)
					if s < 0:
						tube(WINE,[p-X*13.+lift-UP,p+lift-UP,p+X*13.+lift-UP],[3.,5.,3.],0.,false,10,.25)
					tube(BRASS,[p+lift+X*10.*s,p+lift+X*10.*s-UP*17.],[.44])
					for k in 7:
						var foot := p+X*.44*s+lift
						var tip := foot+Vector3(s*k*1.35,9.-k*.67,0)
						tube(ROSE,[foot,tip-UP,tip],[.21,.52,.06])
						thread(vein,[foot+Z*.4,tip+Z*.4],.11,light)
			else:
				var rib := PackedVector3Array()
				var widths := PackedFloat32Array()
				for i in 15:
					var t := i/14.
					var x := 16.+5.*sin(3.*t)-17.*pow(t,4.)+(15.*t if j == n else 0.)
					var q := p+Vector3(s*x,-14.+37.*sin(1.37*t),-8.-11.*t)
					rib.append(q)
					widths.append(1.4-t)
					if i%2 == 0:
						thread(vein,[q,p+Vector3(s*14,0,-7-i*.5)],.1,light)
				tube(BONE,rib,widths)
		if harps and j < 3:
			for k in 3:
				arch(p+Vector3(0,-16,-4-k*5),21.,32.-absf(k-1)*3.,.85)

func fork() -> void:
	bank(Z*6.,-Z*38.,15.)
	for s: int in [-1,1]:
		var foot := Vector3(10*s,-3,-18)
		var path := PackedVector3Array()
		for i in 13:
			var t := i/12.
			var q := foot+Vector3(s*(2.5*sin(PI*t)-7.*t*t),(12. if s < 0 else 15.)*t,-2.*t)
			path.append(q)
			if i%2 and visited:
				thread(vein,[q,Vector3(q.x-2*s,-3,q.z)])
		tube(BONE,path,[.86])
		var tip := path[-1]
		hoop(BRASS,tip,1.,.21)
		for j in 3:
			var root := tip+UP*(1.+j*.46)
			tube(ROSE if j%2 else GOLD,[root,root+X*3.+UP*.65,root+X*6.],[.3,.5,.03])
	tube(BRASS,[X*4.,X*4.+UP*8.],[.82])
	hoop(GOLD,X*4.+UP*8.,1.2,.19)

func choir() -> void:
	bank(Z*7.,-Z*82.,15.)
	for j in 9:
		for s: int in [-1,1]:
			var foot := Vector3(s*(13.+2.*cos(j*.83)),-10.,6.-8.6*j)
			var h := 21.+4.*sin(j+s)
			var tip := foot+Vector3(-s*(8.+4.*sin(j*3.7)+s*3.),h,-6.)
			var knee := foot+UP*h-X*s
			tube(BONE if j%3 else WINE,[foot,foot+UP*12.,knee,tip+UP*2.,tip],[1.61,1.2,.83,.42,.05])
			for i in 3:
				thread(vein,[knee-X*s*i,foot+UP*6.-X*s*i],.13,light)
	var path := PackedVector3Array()
	for i in 81:
		var t := 14.88*i/80.
		path.append(Vector3(.88*t*cos(t),2.+.88*t*sin(t),-83.+.56*t))
	tube(BONE,path,[1.1])

func shell() -> void:
	bank(Z*9.,-Z*34.,21.)
	var path := PackedVector3Array()
	var widths := PackedFloat32Array()
	var seam := PackedVector3Array()
	for i in 89:
		var t := i/88.
		var a := 12.8*t-2.
		var p := Vector3(-2.,10.,-30.+9.*t)+Vector3(cos(a),sin(a),0)*(1.6+24.*t*t)
		var w := .56+3.5*t*t
		path.append(p)
		widths.append(w)
		seam.append(p+Z*w)
		if i%5 == 0:
			thread(BRASS,[p-X*w,p+Z*w,p+X*w],.29,.18)
	tube(BONE,path,widths,0.,false,11)
	thread(vein,seam,.24,light)

func galleries() -> void:
	bank(Z*10.,Vector3(0,-10,-92),27.)
	for j in Loom.INTRO:
		var z := -Loom.RUN*j-31.
		var c := Vector3(0,Loom.SLOPE*z+(11. if not j else 8.5),z)
		hoop(BRASS,c,28.,1.38)
		hoop(vein,c,25.,.39,Basis.IDENTITY,light)
		for s: int in [-1,1]:
			var hub := c+Vector3(s*36,-19,5)
			hoop(BLUE,hub,19.,1.6,Basis(Z,1.24*s)*FLAT)
			for k in 5:
				tube(WINE,[hub-UP*45.+X*s*k,hub+X*s*k,c+Vector3(s*(12+k),32,k)],[2.3,2.,.12])
		for i in 40:
			var d := Basis(Z,TAU*i/40.).x
			thread(GOLD,[c+d*27.,c+d*30.],.45,.16)

func meridian() -> void:
	bank(Z*25.,-Z*77.,34.)
	for s: int in [-1,1]:
		var p := X*s*21.
		hoop(BRASS,p,13.,1.45,FLAT)
		tube(BLUE,[p-UP*12.,p],[5.])
	var focus := Vector3(0,13,-70)
	bulb(ROSE,focus,15.5,15.5,.23)
	for i in 3:
		var b := Basis(Z,.4*i)*Basis(X,1.43-.27*i)*FLAT
		hoop(BRASS,focus,24.+4.*i,.72,b)
		hoop(vein,focus,23.+4.*i,.16,b,light,true)
		tube(INK,[focus+b.x*24.,focus+b.x*24.-UP*42.],[1.1])

func shaft() -> void:
	bank(Z*21.-UP*14.,-Z*20.-UP*14.,24.)
	for i in 24:
		var d := Basis(UP,i*TAU/24.).x
		var p := d*18.
		tube(WINE,[p-UP*24.,p,p+UP*8.,p+UP*12.+d*6.],[3.2,2.5,1.78,.08])
		tube(ROSE,[p+UP*6.,p+UP*11.+d*4.,p+UP*14.+d*5.],[.97,2.5,.09],.06,false,7,.47)
	for i in 3:
		hoop(vein,UP*(7.-i*4.),18.5,.33,FLAT,light)

func tower(foot: Vector3, radius: float, floors: int, lean := 0., water := 0.) -> void:
	var b := Basis(Z,lean)
	var roof := foot+b.y*floors*3.
	tube(BLUE,[foot-UP*10.,roof],[radius],0.,false,12)
	tube(JADE,[roof,roof+b.y*radius*1.55],[radius*1.27,.04],0.,false,12)
	for i in floors:
		var floor_at := foot+b.y*(3.*i)
		if floor_at.y < water:
			continue
		hoop(BRASS,floor_at,radius+.21,.22,b*FLAT)
		for j in 8:
			if (i+3*j)%5 < 2:
				var sill := floor_at+(b*Basis(UP,PI*j/4.)).x*radius
				thread(GOLD,[sill+b.y*.6,sill+b.y*2.],.28,light)

func city(drained: bool) -> void:
	bank(Z*42.,-Z*36.,41.)
	for z: int in [-36,-22,2,26,42]:
		arch(Vector3(0,-4,z),44.,43.,1.6,-7.)
	var line := 0. if drained else City.FLOOD
	tower(Vector3(-21,0,1),4,8,.19,line)
	tower(Vector3(-29,0,0),3,6,-.05,line)
	tower(Vector3(14,-1,3),3.25,6,0,line)
	tower(Vector3(24,-1,-12),4.2,8,0,line)
	tower(Vector3(-24,-1,-25),3.8,7,0,line)
	for h: int in [11,17]:
		tube(BRASS,[Vector3(-30,h,2.8),Vector3(-23,h+.7,4.4)],[.32])
	tube(JADE,[Z*28.+UP*(line-1.),-Z*30.+UP*(line-1.)],[32.],0.,false,16,.03)

func stacks() -> void:
	bank(Z*8.,-Z*180.,25.)
	for j in 7:
		for s: int in [-1,1]:
			tower(Vector3(s*22,0,7.-26.*j),4.,4+(j+2*s+3)%4)
		arch(Vector3(0,0,-19.-j*24.),14.,21.,.82)

func window() -> void:
	bank(Z*11.,-Z*11.,12.)
	var pane := Vector3(0,6.54,-4.06)
	for s: int in [-1,1]:
		var p := Vector3(s*8.,0,-4.)
		tube(BLUE,[p-UP*9.,p+UP*14.],[3.])
		tube(JADE,[p+UP*14.,p+UP*14.+Z*14.],[4.])
	arch(-Z*4.,9.,14.,1.25)
	for r: float in [1.93,3.96,4.61,4.82]:
		hoop(BRASS,pane,r,.16)
	for j in 18:
		var ray := Basis(Z,j*TAU/18.).y
		thread(vein,[pane+ray*2.,pane+ray*4.75],.13,light)

func springs() -> void:
	bank(Z*6.,-Z*42.,15.)
	for s: int in [-1,1]:
		var p := Vector3(8.5*s,4.,-13.5-7.5*s)
		for j in 7:
			var dir := Basis(UP,j*TAU/7.).x
			tube(WINE,[p-UP*16.,p+dir*6.,p+UP*8.+dir*3.,p+UP*11.],[2.7,2.,1.6,.11])
		for j in 3:
			var bend := p+Vector3(-s*4.,7.+j*.47,-s*3.)
			tube(vein,[p+UP*8.,bend,Vector3(0,1,-12)],[.24],light)

func vault() -> void:
	bank(Z*9.,-Z*166.,33.)
	for j in 13:
		var p := Vector3(0,-4.,9.-j*13.)
		arch(p,31.,39.,2.1,3.*sin(j))
		for s: int in [-1,1]:
			var foot := p+X*s*34.
			tube(WINE,[foot-UP*36.,foot,foot+UP*22.,foot+UP*33.-X*s*3.],[9.,8.,5.,.21])
	# The interior is screened by the overlapping leaves of the outlet.
	for i in 19:
		var a := i*PI/18.
		var p := Vector3(31.*cos(a),-7.,-158.+6.*sin(a))
		var q := p+Vector3(-9.*cos(a),14.+24.*sin(a),-11.)
		var end := q+Vector3(-5.*cos(a),3.,-9.)
		tube(WINE if i%2 else BLUE,[p-UP*22.,p,q,end],[6.,6.,4.,.08])
		thread(vein,[p-Z*5.,q-Z*3.,end],.23,light)

func shoulder() -> void:
	bank(Z*16.,-Z*26.,14.)
	tower(Vector3(-34,-2,-27),3.2,5,.16)
	for s: int in [-1,1]:
		var p := Vector3(s*8,0,5)
		for j in 6:
			var tip := p+Vector3(s*(j+1),3.+j*.46,-2.*j)
			tube(JADE,[p-UP*6.,p+UP*2.,tip],[1.3,.8,.08])
			thread(vein,[p,tip],.12,light)

func prow() -> void:
	bank(Z*9.,-Z*29.,27.)
	for s: int in [-1,1]:
		for j in 7:
			var p := Vector3((4.95+j*.68)*s,1,-26-j*.62)
			var peak := p+Vector3(1.2*s,9.5-j*.975,0.)
			tube(BONE if j%2 else BRASS,[p-UP*12.,p,peak],[.6,1.,.11])
