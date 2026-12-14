extends Node3D

const FROM := "springs"
const TO := "resonance"
const Walk = preload("res://roads/heart/walk.gd")
const Springs = preload("res://springs.gd")
const UP := Vector3.UP
const ROSE := Color("ff5762")

var pollen := Node3D.new()
var time := 0.

static func route() -> PackedVector3Array:
	var door := Walk.landing(FROM,TO)
	return PackedVector3Array([
		Vector3(0,Springs.height(Vector2(0,Springs.EXIT)),Springs.EXIT),
		Vector3(0,-2.70,-41),Vector3(0,-3.48,-46),Vector3(0,-4.12,-53),
		Vector3(0,-4.4,-60),Vector3(-1.4,-4.65,-67),Vector3(-1.5,-4.5,-72),
		door*Vector3(0,0,8),door*Vector3(0,0,2)])

static func width() -> float:
	return 3.

static func ride_seconds() -> float:
	return 0.

static func guidance() -> String:
	return "Follow the hanging flowers down between the reeds."

func build() -> void:
	var w := Walk.new()
	var path := route()
	# Slip the two ends under the ribbed apron and the vault tiles.
	for i in [0,1,-1]:
		path[i].y -= .025
	w.pave(self,path,width(),Color("517779"),.86,w.Patina.CERAMIC,Color("321932"))
	add_child(pollen)
	var seeds := Walk.new()
	for s: int in [-1,1]:
		var vein := PackedVector3Array()
		for i in range(1,path.size()-1):
			var p := path[i]+w.side[i]*s*3.37
			vein.append(p+UP*.38)
			w.tube(w.WINE,[p-UP*29.,p-UP*4.,p,p+UP*.43],[3.,1.2,.26,.09])
		w.tube(w.BRASS,vein,[.055],.2)
		for j in 6:
			var z := -45.-5.36*j-2.4*s
			var foot := Vector3(s*(9.+2.*cos(j*3.)),-6.,z)
			var joint := foot+Vector3(s*1.6,8.+4.*sin(j*1.7+s),-.9)
			var lip := Vector3(s*(2.5+1.9*sin(j*2.+s)),1.2+1.25*cos(j+s),z-2.)
			var crook := lip.lerp(joint,.36)+UP*3.4
			w.tube(w.WINE,[foot-UP*18.,foot,joint,crook,lip],[3.1,2.1,1.5,.62,.22])
			w.thread(ROSE,[foot-Vector3.RIGHT*s*2.,joint-Vector3.RIGHT*s*1.5,crook-UP*.52,lip],.074)
			# Each bell opens downwards, with a corolla of translucent-looking
			# ribs around a bright pollen sac. Keep the low side aisles open.
			w.bulb(w.GOLD,lip-UP*.68,.38,.75,1.55)
			for k in 9:
				var d := Basis(UP,k*TAU/9.+j).x
				var curl := lip+d*(1.17+.16*sin(k*2.))-UP*(.85+.35*cos(k+j))
				var rim := curl+d*.58+UP*.2
				w.tube(ROSE if k%3 else w.WINE,[lip+UP*.53,lip+d*.64,curl,rim],
					[.13,.39,.35,.02],.17,false,7,.46)
				w.thread(w.GOLD,[lip+d*.74,curl-UP*.12,rim],.025,.86)
				var grain := lip+d*(.73+.39*cos(k))-UP*(1.43+.6*sin(j+k*1.3))
				seeds.bulb(w.GOLD,grain,.032,.047,1.6)
			if j%3 == int(s>0):
				w.light(self,lip-UP*1.35,ROSE,8.)
	w.mount(self,w.stone)
	seeds.mount(pollen,w.stone)

func present(delta: float, _fraction: float, _centre: Vector3) -> void:
	time += delta
	pollen.position = Vector3(.14*sin(.8*time),.31*sin(.66*time),.2*cos(.8*time))
