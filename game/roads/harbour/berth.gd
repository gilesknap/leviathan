extends "res://roads/harbour/quay.gd"

const FROM := "berth"
const TO := "springs"
const Berth = preload("res://berth.gd")
const Springs = preload("res://springs.gd")
var buds := Node3D.new()
var time := 0.

static func route() -> PackedVector3Array:
	var mouth := Berth.EXIT+Vector2.UP*5.
	var path := PackedVector3Array([Vector3(mouth.x,Berth.height(mouth),mouth.y)])
	bend(path,Vector3(7.45,-3.9,-21),Vector3(4,-4.8,-23),Vector3(-6,-3.8,-28),9)
	var d := relative(FROM,TO)
	var foot := Springs.new().checkpoint()[0]
	var sill := Vector3(0,Springs.height(foot),foot.y)
	bend(path,Vector3(-19,-2.5,-34.5),d*(sill+Vector3(0,4,21)),d*(sill+Vector3(0,1.3,10)),12)
	path.append(d*(sill+Vector3(0,.377,2.9)))
	path.append(d*sill)
	return path

static func width() -> float:
	return 2.62

static func ride_seconds() -> float:
	return 0.

static func guidance() -> String:
	return "Walk through the hatch and follow the flowering roots."

func build() -> void:
	var path := route()
	var lip := Vector2(Berth.EXIT.x,-9.92)
	boards(self,[Vector3(lip.x,Berth.height(lip)-.01,lip.y),path[0]],1.48,Color("544059"))
	# A narrow join under the hatch spreads into a broad living ribbon.
	var span := path.slice(0,-1)
	span[-1] -= Y*.012
	span.insert(0,path[0].lerp(Vector3(lip.x,Berth.height(lip),lip.y),.49)-Y*.016)
	boards(self,span,3.08,Color("7b383d"))
	add_child(buds)
	for side: int in [-1,1]:
		var rim := PackedVector3Array()
		var stem := PackedVector3Array()
		for i in path.size()-1:
			var arm := across(path,i)*side
			var edge := path[i]+arm*2.98
			rim.append(edge)
			stem.append(edge-Y*.87)
			if i>0 and i<20:
				var root := edge+arm*(3.8+1.24*sin(i*2.+side))
				_root(root,arm,i)
				if (i+side)%3 == 0:
					_bloom(edge,arm,i)
		trim.tube(PLUM,stem,[.85])
		trim.tube(BRASS,rim,[.096])
		trim.thread(HONEY,rim,.099,1.1)
	mount()

func _root(p: Vector3, arm: Vector3, i: int) -> void:
	var high := 6.+8.*(.5+.5*sin(i*4.+arm.x))
	var knee := p+arm*1.4+Y*high
	var bow := knee-arm*4.+Y*4.
	var tip := bow-arm*(2.+sin(i))+Y*3.
	var line := PackedVector3Array([p-Y*30.,p-Y*2.,knee,bow,tip])
	trim.tube(DARK,line,[3.,1.36,1.1,.62,.014],0.,false,10)
	for j in 3:
		var root := p-Y*7.+Z*(j-1)*.38
		var end := tip+arm*(j-1)*1.54
		trim.tube(PLUM,[root,p-arm*1.32,knee-arm*1.06,bow-Y*.52,end],[.42,.34,.24,.19,.03])
		trim.thread(ROSE,[root,p-arm*1.61,knee-arm*1.23,bow-Y*.67,end],.057,.79)
	for j in 4:
		var drop := bow.lerp(tip,j*.23)-Y*(2.7+2.*sin(i+j))
		trim.thread(PLUM,[bow.lerp(tip,j*.23),drop],.033)
		trim.bulb(ROSE if j%2 else HONEY,drop,.13,.23,1.34)

func _bloom(edge: Vector3, arm: Vector3, i: int) -> void:
	var bud := Node3D.new()
	buds.add_child(bud)
	bud.position = edge+arm*1.53+Y*(.62+.71*sin(i))
	trim.tube(PLUM,[edge-Y*1.3,bud.position+arm-Y*.7,bud.position],[.42,.32,.24])
	var petals := Relief.new()
	var tint := HONEY if i%2 else ROSE
	petals.bulb(tint,Y*.41,.42,.79,2.)
	for j in 9:
		var ray := Basis(Y,TAU*j/9.).x
		petals.tube(ROSE,[Vector3.ZERO,ray*.8+Y*.49,ray*1.2+Y*1.54],
			[.11,.34,.03],.47,false,8,.42)
		petals.thread(HONEY,[ray*.14,ray*.66+Y*.64,ray*1.2+Y*1.54],.032,1.4)
	petals.mount(bud,finish)
	if i%2:
		lamp(self,bud.position-arm*1.26+Y,tint,6.)

func present(delta: float, fraction: float, _centre: Vector3) -> void:
	time += delta
	for i in buds.get_child_count():
		var flower := buds.get_child(i)
		var pulse := pow(.5+.5*cos(time*2.7-i*1.5),4.)
		var opening := smoothstep(-.17,.07,fraction-(float(i%6)+.5)/6.)
		var size := .57+.41*opening+.15*pulse
		flower.scale = Vector3(size,1.18-.21*opening+.12*pulse,size)

func sightlines(source: Node3D, destination: Node3D, fraction: float) -> void:
	source.art.shutter.position.y = 5.*smoothstep(0.,.47,time)
	if "grille" in destination.art:
		destination.art.grille.position.y = 6.*smoothstep(.65,.86,fraction)
