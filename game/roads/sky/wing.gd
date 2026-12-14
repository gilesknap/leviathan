extends Node3D

const FROM := "wing"
const TO := "silk"
const Atlas = preload("res://atlas.gd")
const UP := Vector3.UP
var art := preload("res://roads/sky/joinery.gd").new()
var young: Array[Node3D] = []
var clock := 0.

static func route() -> PackedVector3Array:
	# Pass to port of the nest and meet the round timber deck head-on.
	var start := Vector3(-4.65,30,-118.9)
	var landing := Atlas.placement(FROM).affine_inverse()*Atlas.placement(TO)
	var track := PackedVector3Array()
	for j in 33:
		var t := j/32.
		var p := start.bezier_interpolate(Vector3(-5,30,-137),landing*Vector3(0,0,25),
			landing*Vector3(0,0,8),t)
		p.y += 2.1*pow(sin(PI*t),2.)
		track.append(p)
	return track

static func width() -> float:
	return 2.65

static func ride_seconds() -> float:
	return 0.

static func guidance() -> String:
	return "Follow the broad feather past the nests to the trees."

func build() -> void:
	var path := route()
	art.floorboards(self,path,width()+.47,art.dark)
	# The central shaft runs underfoot. Swept ivory barbs flare into
	# primaries below the two edges, leaving the skyline open on both sides.
	for j in path.size()-1:
		var a := path[j]
		var b := path[j+1]
		var right := a.direction_to(b).cross(UP).normalized()
		art.rod(a-UP*.54,b-UP*.54,1.06,art.wood)
		art.rod(a+UP*.031,b+UP*.031,.078,art.bronze)
		for i in 2:
			var side := right*(i*2-1)
			var root := a+side*3.02
			var end := b+side*3.02
			art.rod(root-UP*.24,end-UP*.24,.58,art.bone)
			art.rod(root+UP*.05,end+UP*.05,.042,art.threads[i])
			for k in 3:
				var p := a.lerp(b,k/3.)
				var q := a.lerp(b,(k+1)/3.)+side*2.92
				art.rod(p+side*.13+UP*.033,q+UP*.033,.035,art.bronze if k else art.bone)
				art.rod(p-UP*.35,q-UP*.18,.31,art.wood)
			if j < 4 or j > 28:
				continue
			var t := (j-4)/24.
			var tip := root+side*(1.6+8.*sin(PI*t))-(b-a)*3.5-UP*(.45+3.1*sin(t*PI))
			var axis := Basis(Quaternion(UP,root.direction_to(tip)))
			art.put(art.egg,art.blue if j%4 else art.red,(root+tip)*.5-UP*.26,
				Vector3(1.6,tip.distance_to(root),1.09),axis)
			art.rod(root,tip,.14,art.bone)
			art.put(art.egg,art.threads[i],tip,Vector3(.28,.95,.32),axis)
			if j == 11+i*9:
				nest(root+side*1.46,side,i)
	art.flush(self)

func nest(p: Vector3, side: Vector3, index: int) -> void:
	art.rod(p-side*1.6-UP*.75,p-UP*.34,.5,art.bronze)
	art.put(art.egg,art.wood,p-UP*.22,Vector3(2.86,1.08,2.86))
	for j in 38:
		var angle := TAU*j/38.
		var axis := Basis(UP,angle)
		var pos := p+axis.z*1.24+UP*(.38+.095*sin(angle*5))
		art.put(art.egg,art.bone if j%3 else art.bronze,pos,Vector3(1.23,.24,.32),axis*Basis(Vector3.BACK,.29))
	art.put(art.egg,art.bone,p+Vector3(.16,.61,.64),Vector3(.61,.86,.61))
	art.flush(self)
	var chick := Node3D.new()
	chick.position = p+UP*.29
	add_child(chick)
	young.append(chick)
	art.put(art.egg,art.blue,UP*.31,Vector3(1.32,1.08,1.14))
	art.put(art.egg,art.bone,UP*.71,Vector3(.96,.98,.96))
	art.put(art.egg,art.red,Vector3(0,.67,-.49),Vector3(.35,.19,.54))
	for s: int in [-1,1]:
		var eye := Vector3(s*.27,.81,-.36)
		art.put(art.egg,art.dark,eye,Vector3.ONE*.18)
		art.put(art.egg,art.pearl,eye+Vector3(.02,.024,-.074),Vector3.ONE*.056)
		art.put(art.egg,art.threads[index],Vector3(s*.12,1.23,.12),Vector3(.12,.51,.16),
			Basis(Vector3.RIGHT,.54)*Basis(Vector3.BACK,-s*.38))
	art.flush(chick)

func present(delta: float, _fraction: float, centre: Vector3) -> void:
	clock += delta
	for i in young.size():
		var chick := young[i]
		var gaze := centre-chick.position
		var attention := 1.-smoothstep(5.,12.,gaze.length())
		chick.rotation.y = atan2(-gaze.x,-gaze.z)
		chick.rotation.z = .18*sin(clock*2.1+i)
		chick.scale.y = .61+.51*attention+.048*sin(clock*3.4+i)
