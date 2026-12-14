extends Node3D

const FROM := "clock"
const TO := "eclipse"
const Atlas = preload("res://atlas.gd")
const Craft = preload("craft.gd")
const UP := Vector3.UP
var metal := Craft.new()
var hands: Array[Node3D] = []
var wheel: MeshInstance3D

static func route() -> PackedVector3Array:
	# Continue down the existing apron, pass through the meridian hoops,
	# then curl outside the sweep of all three moving satellites.
	var d := Atlas.placement(FROM).affine_inverse()*Atlas.placement(TO)
	return PackedVector3Array([
		Vector3(0,-3.74,-38),Vector3(0,-3.91,-39),Vector3(0,-3.,-55),
		Vector3(.9,-3.,-58.5),Vector3(3.1,-3.,-60.8),Vector3(6.2,-3.,-61.4),
		Vector3(9,-3.,-60),Vector3(9.82,-3.,-57),Vector3(9.82,-3.,-51),
		Vector3(11.6,-3.,-45.5),Vector3(15,-3.,-41.6),Vector3(21,-3.,-39.8),
		Vector3(30,-3.5,-39.8),Vector3(37,-3.91,-42),Vector3(42,-3.91,-46),
		d*Vector3(-30,1.48,10),d*Vector3(-23,.65,8.3),
		d*Vector3(-16,0,6),d*Vector3(-12.8,0,6.76),d*Vector3(-10.9,0,6.45),
		d*Vector3(-10,0,5.05)])

static func width() -> float:
	return 1.92

static func ride_seconds() -> float:
	return 0.

static func guidance() -> String:
	return "Walk through the brass rings and follow the gold hour marks."

func build() -> void:
	add_child(metal)
	metal.prepare()
	for s: int in [-1,1]:
		metal.stamp(metal.block,metal.brass,Vector3(0,0,s*2.4),Vector3(.25,.13,4.8))
		metal.stamp(metal.bud,metal.light[int(s>0)],Vector3(0,0,s*4.7),Vector3(.48,.44,.73))
	wheel = metal.cast(Vector3.ZERO)
	var path := route()
	path[0] -= UP*.025
	var edges := metal.ribbon(path,width()+.4,metal.slate,metal.hairline)
	# The face extends beyond the causeway. Only the hands move, well below
	# the feet, visible through the open crescents between successive dials.
	for i in range(1,path.size()):
		var a := path[i-1]
		var p := path[i]
		var side := (p-a).cross(UP).normalized()
		var count := ceili(p.distance_to(a)/.92)
		for j in count:
			var t := (j+.5)/count
			var across := edges[i-1].lerp(edges[i],t)
			var q := a.lerp(p,t)+UP*.012
			for s: int in [-1,1]:
				metal.bar(metal.brass,q+across*.84*s,q+across*1.89*s,.046,.024)
				metal.bar(metal.hairline,q+across*1.89*s,q+across*2.22*s,.065,.027)
			if j%3 == 0:
				metal.stamp(metal.bud,metal.pearl,q,Vector3(.13,.025,.13))
		if i in [2,7,11,14,16]:
			dial(p,side)
		if i in [2,5,10,14,17]:
			metal.lamp(p+UP*2.6,Color("ffc47d"),8.)
	# Fan onto both ends of the curved entrance terrace.
	var d := Atlas.placement(FROM).affine_inverse()*Atlas.placement(TO)
	metal.stamp(metal.block,metal.slate,d*Vector3(-10,-.16,4.3),Vector3(7.3,.29,6.24),d.basis)
	metal.cast(Vector3.ZERO)

func dial(p: Vector3, side: Vector3) -> void:
	var pivot := p-UP*1.65
	for r: float in [4.6,5.2,5.42]:
		metal.hoop(metal.brass,pivot,r,.094,Basis.IDENTITY)
	for j in 48:
		var b := Basis(UP,TAU*j/48.)
		metal.stamp(metal.block,metal.hairline if j%4==0 else metal.brass,
			pivot+b.z*4.91,Vector3(.11,.11,1.1 if j%4==0 else .54),b)
		if j%4 == 0:
			metal.bar(metal.oxide,pivot,b.z*4.56+pivot,.22,.24)
	metal.bar(metal.enamel,pivot-UP*8,pivot+UP,1.2,1.2)
	var hand := wheel if hands.is_empty() else wheel.duplicate() as MeshInstance3D
	if hand!=wheel:
		metal.add_child(hand)
	hand.position = pivot+UP*.38
	hand.basis = Basis.looking_at(side)
	hands.append(hand)

func present(delta: float, _fraction: float, _centre: Vector3) -> void:
	for hand in hands:
		hand.rotate_y(delta*.24)
