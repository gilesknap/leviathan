extends Node3D

const Path = preload("res://roads/music/path.gd")
const Loom = preload("res://loom.gd")
const Clock = preload("res://clock.gd")
const FROM := "loom"
const TO := "clock"
const UP := Vector3.UP
const Z := Vector3.BACK
var escapement := Node3D.new()
var time := 0.

static func route() -> PackedVector3Array:
	# Modern pier only. The legacy gallery continues beyond the observatory.
	var z := -Loom.INTRO*Loom.RUN-26.
	var d := Path.frame(FROM,TO)
	return Path.curve([
		Vector3(0,z*Loom.SLOPE,z),Vector3(0,-11.58,-103),Vector3(0,-11.18,-115),Vector3(3,-10.8,-120),
		Vector3(9,-10.04,-130),Vector3(26,-7.2,-122),Vector3(39,-5.4,-125),
		Vector3(44,-4.71,-126.15),d*Vector3(0,7.25,52),d*Vector3(0,Clock.height(Vector2(0,46)),46)])

static func width() -> float:
	return 3.2

static func ride_seconds() -> float:
	return 0.

static func guidance() -> String:
	return "Cross by the pendulum, then follow your path to the clock."

func build() -> void:
	var art := Path.new()
	var path := route()
	art.pave(path,width(),Color("245066"),Path.frame(FROM,TO),Clock.new(),1.8)
	# A single enormous timepiece on the lake, suspended between two
	# trusses. Its hand sweeps parallel to the long face of the bridge.
	var pivot := Vector3(22,2,-146)
	for radius: float in [12.8,13.5,14.4]:
		art.hoop(Path.BRASS,pivot,radius,.26)
	for i in 60:
		var b := Basis(Z,i*TAU/60.)
		var length := 2.4 if i%5==0 else .65
		art.tube(Path.GOLD,[pivot+b.y*(13.2-length),pivot+b.y*14.7],[.14,.085],.57)
		if i%5==0:
			art.bulb(Path.BONE,pivot+b.y*15.1,.3,.3,.54)
	for s: int in [-1,1]:
		var foot := pivot+Vector3(17*s,-31,0)
		art.tube(Path.INK,[foot,foot+UP*30.,pivot+UP*16.],[4.2,1.73,.46])
		art.thread(Path.MINT,[foot+Z*4.,foot+UP*30.+Z*1.7,pivot+UP*16.+Z*.46],.15)
		art.tube(Path.BRASS,[foot+UP*30.,pivot],[.51])
	art.bulb(Path.BRASS,pivot,1.36,1.36)
	add_child(escapement)
	escapement.position = pivot+Z*1.62
	var hand := Path.new()
	var bob := -UP*12.
	hand.tube(Path.GOLD,[UP*4.,bob],[.09,.26],.46)
	hand.bulb(Path.MINT,bob,1.65,1.65,1.15)
	hand.hoop(Path.GOLD,bob,2.1,.18,Basis.IDENTITY,.62)
	# Catenaries underneath, two lines of fine survey marks at eye level.
	for s: int in [-1,1]:
		var cable := PackedVector3Array()
		for i in range(14,path.size()-2):
			var p := path[i]+Path.side(path,i)*4.55*s
			var drop := 5.6*sin(PI*(i-14)/(path.size()-17))
			cable.append(p-UP*(.6+drop))
			art.tube(Path.BRASS,[cable[-1],p+UP*.96],[.08,.045])
			art.bulb(Path.MINT,p+UP*.96,.078,.28 if i%5==0 else .11,1.2)
		art.tube(Path.BRASS,cable,[.29])
	art.finish(self,2)
	hand.mount(escapement,art.material)

func present(delta: float, _fraction: float, _centre: Vector3) -> void:
	time += delta
	escapement.rotation.z = .71*sin(time*.9)
