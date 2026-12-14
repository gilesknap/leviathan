extends Node3D

const FROM := "highstreet"
const TO := "tide"
const Atlas = preload("res://atlas.gd")
const Craft = preload("craft.gd")
const UP := Vector3.UP
var works := Craft.new()
var car := Node3D.new()
var drum: Node3D

static func route() -> PackedVector3Array:
	var d := Atlas.placement(FROM).affine_inverse()*Atlas.placement(TO)
	var anchors := PackedVector3Array([
		Vector3(8.1,10.22,-5.8),Vector3(5,10.52,-6.6),Vector3(-4,11,-6.05),
		Vector3(-8.8,11.5,-8.4),Vector3(-12,11.5,-13.02),Vector3(-17,11.58,-13.57),
		Vector3(-23,12.3,-15),Vector3(-30,14.9,-17.8),
		Vector3(-35.5,13.5,-25),Vector3(-39,12.6,-31.1),Vector3(-50,11.5,-32.2),
		d*Vector3(22,10.25,21),d*Vector3(12,8.3,22),d*Vector3(4,4.1,20),
		d*Vector3(.5,.95,15),d*Vector3(0,0,10)])
	# Sample the bends for the suspension line as well as the moving car.
	var track := PackedVector3Array()
	for i in anchors.size()-1:
		for j in 8:
			track.append(anchors[i].cubic_interpolate(anchors[i+1],anchors[maxi(0,i-1)],
				anchors[mini(i+2,anchors.size()-1)],j/8.))
	track.append(anchors[-1])
	return track

static func width() -> float:
	return 2.15

static func ride_seconds() -> float:
	return 19.

static func guidance() -> String:
	return "Step aboard the pump car together. Walk off at the lower landing."

func build() -> void:
	add_child(works)
	works.prepare()
	add_child(car)
	var path := route()
	spillway()
	# The little boarding pier runs beside the mooring hoop. Match the
	# doorway of the arriving car to the last dry row of the archive.
	# A shallow rise clears the last submerged stair rail.
	var pier := Vector3(8.05,10.03,1.73)
	var sill := Vector3(8.05,10.19,-3.45)
	works.bar(works.oxide,pier-UP*.17,sill-UP*.17,2.62,.34)
	for s: int in [-1,1]:
		var edge := Vector3.RIGHT*s*1.17
		works.bar(works.pearl,pier+edge,sill+edge,.05,.05)
	var d := Atlas.placement(FROM).affine_inverse()*Atlas.placement(TO)
	works.stamp(works.block,works.oxide,d*Vector3(0,-.18,7),Vector3(5.9,.34,1.62),d.basis)
	# The pressure main carries a pair of slim rails clear above the car.
	for i in range(1,path.size()):
		var a := path[i-1]+UP*4.95
		var p := path[i]+UP*4.95
		works.bar(works.enamel,a,p,.41,.48)
		for s: int in [-1,1]:
			var offset := Vector3(s*.19,-.2,0)
			works.bar(works.hairline,a+offset,p+offset,.066,.066)
		if i%4==0:
			works.stamp(works.block,works.brass,p,Vector3(.71,.61,.17),Basis.looking_at(p-a))
		if i in [12,55,85,104]:
			var tip := p+UP*1.22
			for s: int in [-1,1]:
				var foot := tip+(p-a).cross(UP).normalized()*s*6
				works.bar(works.oxide,foot-UP*19,foot,.47,.51)
				works.bar(works.brass,foot-UP*4.1,tip,.31,.31)
				works.stamp(works.bud,works.jade,foot,Vector3(.74,1.88,.74))
			works.bar(works.brass,p,tip,.48,.37)
	works.cast(Vector3.ZERO)
	cabin()
	car.position = path[0]

# The upper pool ends at the west wall. Seen from below it has a row
# of bronze sluices, with a break in the parapet for the descending line.
func spillway() -> void:
	works.stamp(works.block,works.slate,Vector3(-53.8,3,0),Vector3(.92,12.95,260))
	for j in range(-16,17):
		var p := Vector3(-54.3,9.46,j*8)
		works.stamp(works.block,works.brass,p-UP*.23,Vector3(.46,.42,8))
		works.stamp(works.block,works.enamel,p-UP*6,Vector3(1.72,12,1.06))
		works.stamp(works.block,works.oxide,p-UP*5+Vector3.BACK*4,Vector3(.3,8,6.4))
		for h in 6:
			works.stamp(works.block,works.brass,p+Vector3(-.25,-2-h,4),Vector3(.32,.15,6.24))
		if absf(p.z+31)>6:
			works.stamp(works.bud,works.hairline,p,Vector3(.76,1.12,.76))
	# Turn the far shore up to meet the overhead membrane, braced by
	# smaller versions of the archive's illuminated reading rooms.
	var d := Atlas.placement(FROM).affine_inverse()*Atlas.placement(TO)
	for i in range(-6,2):
		var p := d*Vector3(i*13,0,67+9*sin(i*2.4))
		var h := 14+6*cos(i*4.)
		works.stamp(works.bud,works.slate,p,Vector3(25,h*2,25))
		for k in 4:
			var shelf := p+UP*h*k*.225
			var r := 12.35*sqrt(1.-pow(k*.225,2))
			works.hoop(works.brass,shelf,r,.31,Basis.IDENTITY)
			for j in 8:
				var face := Basis(UP,(j-3.5)*.36)
				works.stamp(works.block,works.hairline,shelf-face.z*r+UP,Vector3(.28,1.24,.26),face)

func cabin() -> void:
	works.stamp(works.block,works.enamel,Vector3.DOWN*.28,Vector3(5.32,.56,5.0))
	for j in 17:
		works.stamp(works.block,works.oxide,Vector3(0,.002,(j-8)*.29),Vector3(5.24,.014,.278))
	for r: float in [1.34,1.48,1.55]:
		works.hoop(works.hairline,UP*.014,r,.022,Basis.IDENTITY)
	for s: int in [-1,1]:
		for k in [-1,1]:
			var corner := Vector3(s*2.52,0,k*2.39)
			works.bar(works.brass,corner,corner+UP*2.91,.12,.12)
			works.bar(works.brass,corner+UP*2.91,UP*4.5,.15,.15)
			works.stamp(works.bud,works.jade,corner+UP*2.58,Vector3(.24,.48,.24))
		for h: float in [.22,.66]:
			works.bar(works.brass,Vector3(s*2.52,h,-2.39),Vector3(s*2.52,h,2.39),.08,.08)
		works.stamp(works.bud,works.wine,Vector3(s*2.42,-.75,0),Vector3(.78,1.35,5.))
	works.hoop(works.pearl,UP*3.15,1.28,.047,Basis.IDENTITY)
	works.lamp(UP*2.94,Color("ffcb93"),6.,car)
	works.cast(Vector3.ZERO,car)
	for i in 12:
		var b := Basis(UP,i*PI/6)
		works.stamp(works.block,works.brass,b.x*.62,Vector3(.42,.34,.23),b)
	works.hoop(works.oxide,Vector3.ZERO,.58,.26,Basis.IDENTITY)
	drum = works.cast(UP*4.39,car)

func present(_delta: float, fraction: float, centre: Vector3) -> void:
	car.position = centre
	drum.rotation.y = fraction*TAU*8
