extends "res://roads/harbour/quay.gd"

const FROM := "lowstreet"
const TO := "berth"
const Berth = preload("res://berth.gd")
const START := Vector3(-17.69,0,-21)
var flotilla := Node3D.new()
var time := 0.
var drained := false

static func route() -> PackedVector3Array:
	# Slip past the leaning tower and climb above the last waterline.
	var path := PackedVector3Array([START,Vector3(-17.69,.43,-27)])
	bend(path,Vector3(-17.69,1.3,-36),Vector3(-13,2.6,-38),Vector3(-6,3.2,-38),8)
	bend(path,Vector3(11,4.8,-38),Vector3(15,6.,-35.5),Vector3(29,4.6,-35.5),12)
	var d := relative(FROM,TO)
	var point := Berth.new().checkpoint()[0]
	var sill := Vector3(0,Berth.height(point),point.y)
	bend(path,Vector3(36,3.8,-34.5),Vector3(40,3.,-39.6),Vector3(47,2.2,-38.3),6)
	bend(path,Vector3(54,1.4,-36.8),d*(sill+Z*25.),d*(sill+Z*14.),6)
	path.append(d*(sill+Z*2.45))
	path.append(d*sill)
	return path

static func width() -> float:
	return 1.45

static func ride_seconds() -> float:
	return 0.

static func guidance() -> String:
	return "Follow the hanging lanterns up from the pier."

func build() -> void:
	var path := route()
	# Fan out to cover the whole launch pier. The last span inside
	# customs is already paved with the inlaid harbour compass.
	boards(self,[Vector3(-19,-.017,-16.22),Vector3(-19,0,-20.94)],3.89,Color("75443a"))
	var span := path.slice(0,-1)
	span.insert(0,Vector3(-17.69,.006,-19.6))
	span[-1] -= Y*.012
	boards(self,span,1.86,Color("9a5135"))
	for side: int in [-1,1]:
		var line := PackedVector3Array()
		for i in range(1,path.size()-1):
			var edge := path[i]+across(path,i)*1.79*side
			line.append(edge+Y*.78)
			trim.tube(BRASS,[edge-Y*.26,edge+Y*.91],[.054])
			trim.bulb(FOAM,edge+Y*.89,.073,.093,1.4)
			if i%4 == 0:
				trim.tube(DARK,[edge-Y*20.,edge-Y*.5,edge-Y*.26],[.46,.25,.33])
				trim.hoop(BRASS,edge-Y*.54,.31,.08,FLAT)
		trim.tube(BRASS,line,[.054])
		trim.thread(HONEY,line,.055,.42)
		_rigging(path,side)
	_doorway()
	mount()
	_launches()

func _rigging(path: PackedVector3Array, side: int) -> void:
	# The two cranes suspend three dipping lines of votive lamps.
	var last := path[6]+across(path,6)*side*2.+Y*3.
	trim.tube(BRASS,[last-Y*6.,last],[.13])
	for i: int in [12,23,31]:
		var arm := across(path,i)*side
		var base := path[i]+arm*2.32
		var peak := base+Y*(11. if i!=31 else 5.)
		trim.tube(COPPER,[base-Y*14.,base,peak,peak+Y*1.7],[.57,.32,.16,.015],0.,false,9)
		trim.bulb(HONEY,peak+Y,.21,.39,2.)
		trim.tube(BRASS,[base+Y*2.,peak+arm*1.3-Y,peak-arm*1.4-Y],[.11])
		trim.tube(DARK,[peak,peak-arm*1.4-Y],[.064])
		var cable := PackedVector3Array()
		for j in 17:
			var t := j/16.
			var p := last.lerp(peak,t)-Y*3.1*sin(PI*t)
			cable.append(p)
			if j%2:
				var drop := p-Y*(.39+.33*sin(j))
				trim.thread(BRASS,[p,drop],.038)
				trim.bulb(FOAM if j%4==1 else HONEY,drop,.2,.42,1.85)
				trim.hoop(BRASS,drop,.22,.034,FLAT)
		trim.tube(BRASS,cable,[.065])
		last = peak
		lamp(self,base+Y*2.5,HONEY,6.)

func _doorway() -> void:
	var d := relative(FROM,TO)
	for side: int in [-1,1]:
		var foot := d*Vector3(3.23*side,.76,11.2)
		trim.tube(COPPER,[foot-Y*7.,foot+Y*4.6,foot+Y*6.],[.56,.56,.21])
		trim.bulb(HONEY,foot+Y*3.,.78,1.,1.3)
		for h: float in [2.32,2.55,3.55,3.68]:
			trim.hoop(BRASS,foot+Y*h,.8,.061,FLAT)
		for j in 5:
			var pilaster := d*Vector3(side*(4.3+j*1.1),0,11.)
			var height := 9.6+3.*cos(.76*j)
			trim.tube(DARK,[pilaster-Y*7.,pilaster+Y*height,pilaster+Y*(height+1.)],[.61,.57,.08])
			trim.thread(BRASS,[pilaster+d.basis.z*.61,pilaster+d.basis.z*.61+Y*height],.13)
			for k in 3:
				var sill := pilaster+d.basis.z*.58+Y*(1.6+2.*k)
				trim.tube(FOAM if k%2 else HONEY,[sill,sill+Y*.86],[.12],.7)
	for j in 3:
		var lintel := PackedVector3Array()
		for k in 21:
			var angle := PI*k/20.
			lintel.append(d*Vector3((4.+j*.24)*cos(angle),4.2+(6.+j*.48)*sin(angle),11.2))
		trim.tube(COPPER if j==1 else BRASS,lintel,[.19])
	var crown := d*Vector3(0,7.6,11.25)
	for radius: float in [1.41,1.74,1.9]:
		trim.hoop(BRASS,crown,radius,.087,d.basis)
	for i in 16:
		var ray := (d.basis*Basis(Z,i*TAU/16.)).y
		trim.tube(HONEY,[crown+ray*.63,crown+ray*1.42],[.067],.96)
	trim.bulb(FOAM,crown,.54,.54,1.)
	lamp(self,d*Vector3(0,4,13),FOAM,7.)

func _launches() -> void:
	add_child(flotilla)
	for i in 6:
		var boat := Node3D.new()
		flotilla.add_child(boat)
		var hull := Relief.new()
		hull.tube(DARK,[-Z*3.+Y*.7,-Z*2.,Z*2.,Z*3.+Y*.7],[.12,1.,1.,.12],0.,false,10,.48)
		hull.tube(BRASS,[Y*.3,Y*5.6],[.083])
		for j in 14:
			var h := j*.27
			var clew := X*(2.9-.17*j)+Z*.46*sin(h*.8)
			hull.tube(ROSE if (j+i)%5 else HONEY,[Y*(1.+h),Y*(1.+h)+clew],[.16],.48)
		hull.bulb(HONEY,Y*5.6,.29,.54,2.)
		hull.mount(boat,finish)
		boat.rotation.y = -.32

func present(delta: float, _fraction: float, _centre: Vector3) -> void:
	time += delta
	for i in flotilla.get_child_count():
		var boat := flotilla.get_child(i)
		boat.position = Vector3(3.+i*4.,-.27+.09*sin(time*1.3+i),-51.+9.*sin(time*.12+i*.63))
		boat.rotation.z = .09*sin(time*1.1+i)

func sightlines(source: Node3D, destination: Node3D, fraction: float) -> void:
	if not drained and "water" in source.art:
		drained = true
		source.art.water.set_shader_parameter("berth_open",true)
	destination.art.doors.position.y = 5.3*smoothstep(.72,.91,fraction)
