extends Node3D

const FROM := "resonance"
const TO := "helm"
const Walk = preload("res://roads/heart/walk.gd")
const Helm = preload("res://helm.gd")
const UP := Vector3.UP
const JADE := Color("398782")
const CROWN := 10

var balance := Node3D.new()
var time := 0.

static func route() -> PackedVector3Array:
	var door := Walk.landing(FROM,TO)
	# Round the outside of the beating muscle, then cross the low saddle
	# between the gills. The last two metres belong to the rising ramp.
	return PackedVector3Array([
		Vector3(0,0,-138.8),Vector3(5,0,-141.5),Vector3(11,0,-145),
		Vector3(15.2,0,-152),Vector3(16.35,0,-159),Vector3(15.4,.1,-166),
		Vector3(11.5,1.2,-173),Vector3(5,3.6,-180),Vector3(-5,6.9,-189),
		Vector3(-16,9.5,-198),Vector3(-24,10,-206),Vector3(-27,9.22,-212),Vector3(-28.1,8.32,-216),
		Vector3(-29,6.23,-223),Vector3(-28.9,3.1,-233),Vector3(-27.65,0,-242),
		Vector3(-26.88,-2.1,-248),Vector3(-26.55,-3.4,-252),Vector3(-26.6,-4.8,-256),
		Vector3(-27.09,-6.15,-260),Vector3(-27.96,-7.23,-263),
		door*Vector3(0,-1.1,18),door*Vector3(0,Helm.height(Vector2(0,16)),16)])

static func width() -> float:
	return 2.65

static func ride_seconds() -> float:
	return 0.

static func guidance() -> String:
	return "Take the rising bridge on the right. Look back through the brass wheel."

func build() -> void:
	var w := Walk.new()
	var path := route()
	path[0].y -= .035
	path[1].y -= .035
	path[-1].y -= .035
	w.pave(self,path,width(),Color("678689"),1.32,w.Patina.CERAMIC,Color("685670"))
	for s: int in [-1,1]:
		var strand := PackedVector3Array()
		var rail := PackedVector3Array()
		for i in range(1,path.size()-1):
			var q := path[i]+w.side[i]*s*3.12
			var lift := maxf(0.,sin((i-4)*PI/15.))
			var top := q+UP*(.74+lift*.09)
			w.tube(w.BRASS,[q-UP*.54,top],[.117,.069])
			w.bulb(w.MINT,top,.097,.12,1.2)
			rail.append(top)
			strand.append(q-UP*(.9+lift*2.))
			if i in [5,9,13,18]:
				var knee := q+w.side[i]*s*3.-UP*5.
				var head := knee+UP*(14.+4.*s+3.*cos(i))-w.side[i]*s
				w.tube(w.BLUE,[knee-UP*38.,knee-UP*5.,knee,q-UP*.52],[4.,2.3,1.8,.22])
				w.tube(JADE,[knee,head-UP*4.,head,head+UP*3.+w.side[i]*s*2.],[1.31,.84,.46,.03])
				for j in 5:
					var root := head-UP*j*.42
					w.hoop(w.BRASS,root,.54+j*.04,.086,w.FLAT,.24)
				for d: int in [-1,1]:
					var anchor := clampi(i+d,1,path.size()-2)
					var end := path[anchor]+w.side[anchor]*s*3.15
					var mid := head.lerp(end,.52)+w.side[i]*s*2.-UP*1.1
					w.tube(w.BRASS,[head,mid,end],[.092,.071,.085],.24)
		w.tube(w.BONE,rail,[.053],.28)
		w.tube(JADE,strand,[.34],.08)
	# One working counterweight in the suspension. The aperture sights
	# along the old climb in Atlas coordinates, even from the lower eye.
	var eye := path[CROWN]+UP*1.2
	var canopy := Walk.landing(FROM,"rain")*Vector3(0,46,-61)
	var axis := eye.direction_to(canopy)
	var hub := eye+axis*18.
	var frame := Basis.looking_at(axis)
	w.hoop(w.BRASS,hub,5.24,.31,frame)
	w.hoop(w.GOLD,hub,5.03,.044,frame,.88)
	w.hoop(w.BLUE,hub,5.75,.21,frame)
	for s: int in [-1,1]:
		var axle := hub+frame.x*s*5.4
		w.tube(JADE,[axle-UP*34.,axle-UP*9.,axle,axle+UP*1.3],[2.6,1.4,.57,.04])
		w.bulb(w.BONE,axle,.75,.75,.24)
		w.thread(w.MINT,[axle-UP*15.-frame.z,axle-UP*4.-frame.z*.9,axle],.075)
	add_child(balance)
	balance.transform = Transform3D(frame,hub)
	var wheel := Walk.new()
	wheel.hoop(w.BONE,Vector3.ZERO,4.7,.11)
	for j in 48:
		var ray := Basis(Vector3.BACK,TAU*j/48.).x
		wheel.tube(w.GOLD,[ray*4.72,ray*(4.08 if j%6 == 0 else 4.48)],[.075,.042],.67)
		if j%6 == 0:
			wheel.bulb(w.MINT,ray*4.15,.16,.16,.87)
	wheel.mount(balance,w.stone)
	w.light(self,hub-frame.z*2.,w.GOLD,14.)
	w.mount(self,w.stone)

func present(delta: float, _fraction: float, _centre: Vector3) -> void:
	time += delta
	balance.rotate_object_local(Vector3.FORWARD,delta*.042*cos(.34*time))
