extends "res://roads/canopy/trail.gd"

const FROM := "rain"
const TO := "prism"

static func route() -> PackedVector3Array:
	var end := landing(FROM,TO)
	# Skirt the open notch on the east side of the great gill plates.
	return PackedVector3Array([Vector3(0,4,-64.35),Vector3(0,4,-71),
		Vector3(0,6.6,-80),Vector3(2,7.4,-85),Vector3(7,8.2,-89),
		Vector3(17,10.2,-94),Vector3(23,11,-98),Vector3(27,11,-103),
		Vector3(29,10,-110),Vector3(29,8.8,-116),Vector3(27,7.1,-124),
		Vector3(27,5.8,-131),end*Vector3(0,0,11),end*Vector3(0,0,2)])

static func width() -> float:
	return 3.3

static func ride_seconds() -> float:
	return 0.

static func guidance() -> String:
	return "Follow the amber edge up the ridge to the glasshouse."

func build() -> void:
	path(route(),width(),Color("448484"),2.55)
	for edge: PackedVector3Array in [left,right]:
		var other := right if edge == left else left
		for i in range(2,edge.size()-1):
			var p := edge[i]
			var out := other[i].direction_to(p)
			var along := out.cross(UP)
			# Low polished lips over layered ridges. Keep the western
			# edge open high on the saddle for a view back over the fins.
			art.tube(BRASS,[p-UP*2.,p,p+UP*.53],[.52,.21,.12])
			art.bulb(ICE,p+UP*.56,.15,.19,1.3)
			var high := edge == right and i in [4,5,9] or edge == left and i in [3,10]
			var peak := p+out*(4.4 if high else 2.)+UP*(6. if high else -1.2)
			var base := p+out*1.6-UP*11
			art.tube(INK,[base-UP*28.,base,peak-UP*2.,peak],[5.,4.,2.,.14])
			for j in 11:
				var a := (j-5)*.205
				var tip := peak+along*sin(a)*5.+UP*(cos(a)*5.-4.)+out*(.73*cos(a*4.))
				var bend := base.lerp(tip,.59)-out*1.6
				var colour := JADE.lerp(Color("95dabc"),.48+.42*sin(j*1.5+i))
				art.tube(colour,[base,bend,tip,tip+out*.66],[.21,.81,.5,.018],.12,false,7,.6)
				art.thread(HONEY if j%3 == 0 else ICE,[bend-out*.62,tip-out*.34,tip+out*.66],.057,.83)
		var cord := PackedVector3Array()
		for i in range(2,edge.size()-1):
			if not cord.is_empty():
				cord.append(cord[-1].lerp(edge[i]+UP*.44,.5)-UP*.23)
			cord.append(edge[i]+UP*.44)
		art.tube(BRASS,cord,[.047])
	finish()
