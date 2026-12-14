extends Node3D

const Path = preload("res://roads/music/path.gd")
const Ear = preload("res://cochlea.gd")
const Loom = preload("res://loom.gd")
const FROM := "cochlea"
const TO := "loom"
const UP := Vector3.UP
var embers := Node3D.new()
var time := 0.

static func route() -> PackedVector3Array:
	# Rise through the narrowing brass hoops, then bank out over the
	# western edge of the pool before descending into the stellar gallery.
	var d := Path.frame(FROM,TO)
	return Path.curve([
		Vector3(Ear.EXIT.x,0,Ear.EXIT.y),Vector3(-26,0,-6),Vector3(-29,1.45,-6),Vector3(-37,1.45,-6),
		Vector3(-45,1.45,-6),Vector3(-53,-1.9,-5),Vector3(-65,-4.2,5),
		Vector3(-77,-6.5,15),Vector3(-85,-10.25,26),Vector3(-95,-10.65,26),
		Vector3(-101,-10.68,26),d*Vector3(0,4.1,29),d*Vector3(0,22*Loom.SLOPE,22)])

static func width() -> float:
	return 2.5

static func ride_seconds() -> float:
	return 0.

static func guidance() -> String:
	return "Walk through the hoops and down the lined gallery."

func build() -> void:
	var art := Path.new()
	var path := route()
	art.pave(path,width(),Color("744160"),Path.frame(FROM,TO),Loom.new(),1.1)
	add_child(embers)
	var sparks := Path.new()
	# The curled lining unrolls into warp threads. Staggered slits let in
	# the stars on the outer bank, then the whole roof peels away.
	for j in 19:
		var a := lerpf(-.51,PI+.51,j/18.)
		var rib := PackedVector3Array()
		var seam := PackedVector3Array()
		var sizes := PackedFloat32Array()
		var end := path.size()-11-int(6.*cos(a))
		for i in range(11,end):
			var t := float(i-11)/(end-12)
			var phase := a+.48*sin(t*TAU)
			var radial := Path.side(path,i)*cos(phase)+UP*sin(phase)
			var r := 6.3+.5*sin(3.*phase+t*13.)+5.*pow(t,4.)
			var w := (1.08+.18*cos(phase*6.))*(1.-smoothstep(.48,1.,t))+.1
			var p := path[i]+UP*1.35+radial*r
			rib.append(p)
			sizes.append(w)
			seam.append(p-radial*w)
			if (i*7+j*19)%23==0:
				sparks.bulb(Path.GOLD if j%3 else Path.MINT,p-radial*(w+.67),.068,.091,1.6)
		art.tube([Path.WINE,Path.INK,Color("9c4849")][j%3],rib,sizes,.04)
		art.thread(Path.ROSE if j%3 else Path.GOLD,seam,.056,.6)
	# Echo the teeth of the exit wheel along the inside of a single turn.
	for i in range(16,path.size()-13,4):
		var x := Path.side(path,i)
		for s: int in [-1,1]:
			var p := path[i]+x*s*3.97
			art.tube(Path.BRASS,[p-UP*6.,p,p+UP*2.3+x*s*1.2],[.85,.49,.21])
			art.bulb(Path.GOLD,p+UP*.95,.18,.47,1.1)
	art.finish(self,1)
	sparks.mount(embers,art.material)

func present(delta: float, _fraction: float, _centre: Vector3) -> void:
	time += delta
	embers.position.y = .24*sin(.79*time)
