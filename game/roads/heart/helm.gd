extends Node3D

const FROM := "helm"
const TO := "wake"
const Walk = preload("res://roads/heart/walk.gd")
const UP := Vector3.UP
const CEDAR := Color("996142")
const TEAL := Color("238f92")

var vanes: Array[Node3D] = []
var time := 0.

static func route() -> PackedVector3Array:
	var door := Walk.landing(FROM,TO)
	# Carry the port leaf out past the library and through the notch
	# between the tall teeth of the outer basin.
	return PackedVector3Array([
		Vector3(0,0,-4.6),Vector3(-.7,.28,-8),Vector3(-2.6,1.63,-15),
		Vector3(-4.3,3.37,-22),Vector3(-4.9,4.98,-29),Vector3(-6.3,5.99,-35.5),Vector3(-7.98,6.34,-38.22),
		Vector3(-13,6.82,-43),Vector3(-23.6,7.14,-48),Vector3(-28.15,7.18,-54),
		Vector3(-28.73,6.87,-57.5),Vector3(-28.28,6.64,-59.8),
		Vector3(-27.3,6.33,-61.8),Vector3(-25.81,5.87,-63.52),Vector3(-24.08,5.3,-65),
		Vector3(-21.5,4.43,-66.5),Vector3(-13.5,2.23,-71),Vector3(-5.7,.43,-75),
		door*Vector3(0,0,14),door*Vector3(0,0,8)])

static func width() -> float:
	return 2.5

static func ride_seconds() -> float:
	return 0.

static func guidance() -> String:
	return "Follow the wooden walk past the wind vanes."

func build() -> void:
	var w := Walk.new()
	var path := route()
	# Underlap the narrow landing so the road's rounded start is solid.
	path[0].y += .055
	path.insert(0,Vector3(0,-.05,-2.3))
	path[-1].y -= .04
	w.pave(self,path,width(),CEDAR,.51,w.Patina.WOOD,Color("686080"))
	for s: int in [-1,1]:
		var line := PackedVector3Array()
		for i in range(3,path.size()-1):
			var q := path[i]+w.side[i]*s*2.93
			var toe := q+w.side[i]*s*.84
			var top := q+UP*.58
			w.tube(w.BLUE,[toe-UP*14.,toe-UP*2.,q,top],[.74,.54,.17,.12])
			w.hoop(w.BRASS,top-UP*.14,.143,.039,w.FLAT)
			w.bulb(w.BONE,top,.128,.14,.52)
			if line.size():
				line.append(line[-1].lerp(top,.5)-UP*.21)
			line.append(top)
			# Sparse headlands leave the long seaward view unbroken.
			if i in ([4,9,18] if s > 0 else [5,16]):
				var mast := toe+w.side[i]*s*1.15
				var high := mast+UP*(4.15+1.18*sin(i*3.7))
				w.tube(w.BRASS,[mast-UP*12.,mast-UP*2.,high,high+UP*.89],[.61,.28,.105,.017])
				w.tube(w.BLUE,[mast-UP*2.,q-UP*.18],[.41,.11])
				w.bulb(w.GOLD,high+UP*.81,.11,.18,1.4)
				w.light(self,mast+UP*1.6,w.GOLD,7.)
				vane(w,high)
		w.tube(w.BONE,line,[.038],.16)
	w.mount(self,w.stone)

func vane(w: Walk, high: Vector3) -> void:
	var root := Node3D.new()
	root.position = high
	add_child(root)
	vanes.append(root)
	var bird := Walk.new()
	var bill := Vector3(-1.32,.11,0)
	var tail := Vector3(1.43,.14,0)
	bird.tube(w.BRASS,[bill,Vector3.LEFT*.66,Vector3.ZERO,tail],[.018,.18,.21,.045])
	bird.bulb(w.MINT,bill+Vector3.RIGHT*.51,.1,.11,1.4)
	for s: int in [-1,1]:
		for j in 6:
			var p := Vector3((j-2)*.17,0,0)
			var elbow := p+Vector3(.1,.28,.73*s)
			var tip := elbow+Vector3(.41,.3-.11*j,s*(.85-.115*j))
			bird.tube(TEAL if j%2 else w.BONE,[p,elbow,tip],[.1,.148,.012],.16,false,7,.39)
		bird.tube(w.GOLD,[tail-Vector3.RIGHT*.82,tail+Vector3.BACK*s*.37],[.14,.01],.36)
	bird.mount(root,w.stone)

func present(delta: float, _fraction: float, _centre: Vector3) -> void:
	time += delta
	for i in vanes.size():
		vanes[i].rotation.y = .7+.46*sin(time*.56-i*.87)+.05*sin(time*2.+i)
