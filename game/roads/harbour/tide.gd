extends "res://roads/harbour/quay.gd"

const FROM := "tide"
const TO := "lowstreet"
const Low = preload("res://lowstreet.gd")
const START := Vector3(0,0,-178)
const LANDING := Vector3(8,10,7.4)
var car := Node3D.new()
var rails := Node3D.new()
var shoal := Node3D.new()
var time := 0.

static func route() -> PackedVector3Array:
	# Circle the end of the stacks, then thread the gap between the
	# copper roofs and the membrane. Turn over the laundry and coast in level.
	var path := PackedVector3Array([START])
	var d := relative(FROM,TO)
	bend(path,Vector3(0,0,-204),Vector3(14,8,-210),Vector3(38,10,-203),17)
	bend(path,Vector3(83,14,-190),Vector3(88,13,-147),Vector3(91,13,-98),24)
	bend(path,Vector3(94,13,-55),d*Vector3(18,16,-59),d*Vector3(8,16.7,-39),23)
	bend(path,d*Vector3(4,16.98,-31),d*Vector3(4,17,-30),d*Vector3(4,15.8,-20),9)
	bend(path,d*Vector3(4,14,-5),d*Vector3(4,15,0),d*Vector3(4,15,4),10)
	bend(path,d*Vector3(4,15,12),d*Vector3(-6,15,13),d*Vector3(-6,15,21),12)
	bend(path,d*Vector3(-6,15,25),d*Vector3(-3,14,28),d*Vector3(1,13,28),9)
	bend(path,d*Vector3(5,12,28),d*Vector3(8,10,25),d*Vector3(8,10,21),9)
	path.append(d*LANDING)
	return path

static func width() -> float:
	return 1.85

static func ride_seconds() -> float:
	return 32.

static func guidance() -> String:
	return "Step aboard the brass cable car together."

func build() -> void:
	var path := route()
	# A short fixed apron spans the exposed end of the old promenade.
	boards(self,[Vector3(0,-.02,-172.28),START+Z*.08],12.85,Color("38616b"))
	var d := relative(FROM,TO)
	var p := Low.stair(0.)
	boards(self,[d*(LANDING-Z*2.1),d*Vector3(p.x,10,p.y+.1)],1.54,Color("795348"))
	for side: int in [-1,1]:
		var cable := PackedVector3Array()
		for i in path.size():
			cable.append(path[i]-Y*.92+across(path,i)*side*.58)
		trim.tube(BRASS,cable,[.115])
		trim.thread(FOAM,cable,.125,.7)
		for i in range(5,70,8):
			var pivot := path[i]-Y*1.33
			var arm := across(path,i)*side
			trim.tube(DARK,[pivot,pivot+arm*2.,pivot+arm*4.-Y*4.,pivot+arm*6.-Y*47.],[.37,.42,1.,2.])
			trim.bulb(FOAM,pivot+arm*2.,.29,.46,2.)
		var start := START+Vector3(12.65*side,0,2.32)
		trim.tube(BRASS,[start-Y*4.,start+Y*3.2],[.22,.14])
		trim.bulb(HONEY,start+Y*2.9,.39,.58,2.)
		var end := d*Vector3(8+side*1.41,10,4.76)
		trim.tube(BRASS,[end-Y*.3,end+Y*1.16],[.08])
		trim.bulb(FOAM,end+Y*1.16,.15,.22,1.7)
	_breakwater()
	mount()
	add_child(car)
	car.name = "CableCar"
	boards(car,[Z*2.18,-Z*2.18],2.18,Color("996144"))
	var cab := Relief.new()
	var sides := Relief.new()
	cab.bulb(DARK,-Y*.56,2.24,.5)
	for side: int in [-1,1]:
		var wall := X*side*2.12
		for i in 5:
			var q := wall+Z*(i-2)
			sides.tube(BRASS,[q-Y*.27,q+Y*.77],[.044])
			if i%2==0:
				sides.bulb(HONEY,q+Y*.77,.08,.095,1.7)
		for h: float in [.2,.7]:
			sides.tube(BRASS,[wall+Z*2.+Y*h,wall-Z*2.+Y*h],[.053])
		for i in 2:
			var centre := wall+Z*(2*i-1)-Y*.62
			cab.hoop(COPPER,centre,.51,.14,Basis(Y,PI/2.))
			cab.hoop(FOAM,centre+X*side*.12,.42,.035,Basis(Y,PI/2.),1.35)
	for radius: float in [1.24,1.39]:
		cab.hoop(HONEY,Y*.015,radius,.024,FLAT,.69)
	cab.mount(car,finish)
	car.add_child(rails)
	sides.mount(rails,finish)
	lamp(car,Y*2.,HONEY,5.)
	_school()

# The shelf curls up at the edge of the drowned stacks. Long ribbons
# of suspended eggs mark the high side of the return current.
func _breakwater() -> void:
	for ends in [[Vector3(-96,0,-243),Vector3(102,0,-243)],
			[Vector3(102,0,-243),Vector3(111,0,-72)]]:
		var ledge := PackedVector3Array()
		for j in 27:
			var p: Vector3 = ends[0].lerp(ends[1],j/26.)
			ledge.append(p-Y*3.)
			var tip := p+Y*(19.+6.*sin(j*4.))+X*3.*cos(j*1.3)
			trim.tube(DARK,[p-Y*19.,p,p.lerp(tip,.75),tip+Y*5.],[8.,6.,4.2,.22],0.,false,9)
			for k in 4:
				var arm: Vector3 = (ends[1]-ends[0]).normalized()*(k-1.5)*1.7
				var toe := p+arm+Vector3(-5,0,4)
				trim.tube(COPPER,[toe-Y*6.,toe,tip+arm],[1.3,1.,.08])
				for h in 3:
					trim.bulb(FOAM,toe.lerp(tip+arm,.16+.08*h)+Z,.16,.32,1.)
		trim.tube(DARK,ledge,[8.])
	for i in 11:
		var p := Vector3(67+4.*sin(i),13+4.*cos(i*3.3),-159+i*9.)
		var r := 1.+.56*sin(i*5.6)
		trim.bulb(ROSE,p,r,r*.65,.56)
		trim.hoop(HONEY,p,r,.075,FLAT,1.)
		for j in 8:
			var foot := p+Basis(Y,j*TAU/8.).x*r
			trim.thread(HONEY,[foot,foot-Y*2.+Z*.41,foot-Y*(4.+sin(j))-X],.045,.75)

# A pod rides the updraft alongside the track. The distant calf leads.
func _school() -> void:
	add_child(shoal)
	var mesh := preload("res://berth_relief.gd").swimmer()
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color("3886a7")
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	skin.emission_enabled = true
	skin.emission = Color("154570")
	for i in 6:
		var swimmer := MeshInstance3D.new()
		shoal.add_child(swimmer)
		swimmer.mesh = mesh
		swimmer.material_override = skin
		swimmer.scale *= 11. if i==1 else 3.5+i*.48
		swimmer.rotation.y = -1.18
		swimmer.position = Vector3(43+i*4.5,0,-139-i*8.)

func present(delta: float, fraction: float, centre: Vector3) -> void:
	car.position = centre
	rails.position.y = -.88*(1.-smoothstep(0.,.026,fraction))
	time += delta
	shoal.position = Vector3(18.*fraction,10.,150.*fraction-30.)
	for i in shoal.get_child_count():
		var fish := shoal.get_child(i)
		fish.position.y = 3.*sin(time*.7+i*2.)
		fish.rotation.z = .24*cos(time*.7+i*2.)
