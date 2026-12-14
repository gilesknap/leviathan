extends "res://roads/canopy/trail.gd"

const FROM := "grove"
const TO := "rain"
const Grove = preload("res://grove.gd")

static func route() -> PackedVector3Array:
	var start: Vector2 = Grove.CENTERS[20]
	var root := Vector3(start.x,Grove.Crossing.terrain(start),start.y)
	var end := landing(FROM,TO)
	# Climb through the eye of the brass wheel, turn between the two
	# outer trunks, then descend along the axis of the hollow.
	return PackedVector3Array([root,root+Vector3(0,4.9,-10),root+Vector3(0,5.7,-13),
		Vector3(30,-7.7,-122),Vector3(33,-7.7,-125),Vector3(37,-7.9,-127),
		Vector3(43,-8.6,-128.6),Vector3(47,-9.5,-130.5),Vector3(50,-10.4,-134),
		end*Vector3(0,2.4,25),end*Vector3(0,.5,16),end*Vector3(0,0,11),
		end*Vector3(0,0,6)])

static func width() -> float:
	return 2.55

static func ride_seconds() -> float:
	return 0.

static func guidance() -> String:
	return "Climb through the brass wheel and follow the flowering branch."

func build() -> void:
	path(route(),width(),Color("99513e"),1.24)
	for edge: PackedVector3Array in [left,right]:
		var other := right if edge == left else left
		var vine := PackedVector3Array()
		for i in range(3,edge.size()-1):
			var p := edge[i]
			var out := other[i].direction_to(p)
			var along := out.cross(UP)
			vine.append(p+UP*(.41+.23*sin(i*2.7))+out*.19)
			art.tube(JADE,[p-UP*.41,vine[-1],p+out*.8+UP*.57],[.21,.14,.02])
			# Folded, tapering fronds along the runner.
			for k in 7:
				var reach := 1.25+.61*sin(i*3.+k)
				var tip := p+out*reach+along*(k-3)*.5+UP*(.1+.21*k)
				art.tube(JADE.lerp(Color("8ebf68"),k*.105),
					[p,p.lerp(tip,.61)+UP*.56,tip],[.04,.44,.01],.13,false,7,.21)
			if (i%2 == 0) == (edge == left):
				bell(p,out,along,i)
		art.tube(Color("59a57a"),vine,[.105])
		art.thread(ICE,Transform3D(Basis.IDENTITY,UP*.102)*vine,.027)
	finish()

func bell(p: Vector3, out: Vector3, along: Vector3, i: int) -> void:
	var bough := p+out*1.6+UP*(5.9+1.25*sin(i*2.))
	var throat := bough-out*1.5-UP*.3
	art.tube(JADE,[p-UP*6.,p+out,bough-UP,bough,throat],[.86,.65,.33,.19,.08])
	for j in 9:
		var d := out*cos(TAU*j/9)+along*sin(TAU*j/9)
		art.tube(ROSE.lerp(HONEY,.43+.42*cos(j*2.4)),[throat,throat+d*.53-UP*.49,
			throat+d*.78-UP*1.31,throat+d*1.42-UP*1.5],[.08,.27,.44,.02],.39,false,7,.43)
	var drop := throat-UP*1.75
	art.thread(HONEY,[throat,drop],.043)
	art.bulb(HONEY,drop,.23,.39,1.7)
