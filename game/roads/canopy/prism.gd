extends "res://roads/canopy/trail.gd"

const FROM := "prism"
const TO := "aerie"

static func route() -> PackedVector3Array:
	var end := landing(FROM,TO)
	return PackedVector3Array([Vector3(0,0,-110),Vector3(0,0,-123),Vector3(0,.7,-131),
		Vector3(.8,1,-135),Vector3(3,1,-138),Vector3(7,1,-139.5),
		Vector3(11,1,-139.5),Vector3(16,1,-138.2),Vector3(20,1,-135.5),
		Vector3(23,1,-133.7),end*Vector3(0,0,5),end.origin])

static func width() -> float:
	return 2.8

static func ride_seconds() -> float:
	return 0.

static func guidance() -> String:
	return "Walk beneath the shoal and round the bend to the twin landings."

func build() -> void:
	path(route(),width(),Color("90455c"),.51)
	for edge: PackedVector3Array in [left,right]:
		var other := right if edge == left else left
		for i in range(1,edge.size()-2):
			var p := edge[i]
			var out := other[i].direction_to(p)
			var foot := p-UP*4.-out*2.
			art.tube(BRASS,[foot-UP*20.,foot,p,p+UP*.65],[.91,.41,.18,.085])
			art.bulb(HONEY,p+UP*.67,.126,.14,1.3)
			if i >= 3 and (edge == left or i == 8):
				pennant(p,out,edge[i].direction_to(edge[i+1]),i)
	# Cover the slot between Aerie's two slatted entry decks. Leave
	# both paths open from the same last point, including rounded ends.
	var end := landing(FROM,TO)
	var board := BoxMesh.new()
	board.size = Vector3(22.6,.19,2.7)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("773657")
	wood.roughness = .91
	var shelf := MeshInstance3D.new()
	shelf.mesh = board
	shelf.material_override = wood
	shelf.transform = end*Transform3D(Basis.IDENTITY,Vector3(0,-.067,0))
	add_child(shelf)
	for side in [-1,1]:
		for i in 21:
			var p := end*Vector3(side*(i+.5)*.5,.03,0)
			art.thread(ICE if side == 1 else HONEY,[p-end.basis.z*1.32,p+end.basis.z*1.32],.021,.61)
	finish()

func pennant(p: Vector3, out: Vector3, along: Vector3, i: int) -> void:
	var tip := p+out*1.4+UP*(4.9+1.6*cos(i*1.4))
	art.tube(Color("ffd29b"),[p-UP,p+out*.55+UP*2.,tip],[.22,.112,.05])
	art.bulb(ICE,tip,.13,.21,1.2)
	for k in 7:
		var root := tip-UP*(.17+.24*k)
		var mid := root+out*1.4+along*.27+UP*(.4-.21*k)
		var tail := mid+out*(1.2+.24*k)+along*1.5+UP*(.78-.13*k)
		var dye := ROSE.lerp(HONEY,k/6.)
		art.tube(dye,[root,mid,tail,tail+out*1.4+UP*.66],[.04,.26,.18,.01],-.43,false,6,.43)
