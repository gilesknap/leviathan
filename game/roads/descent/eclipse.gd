extends Node3D

const FROM := "eclipse"
const TO := "highstreet"
const Atlas = preload("res://atlas.gd")
const Craft = preload("craft.gd")
const UP := Vector3.UP
var wood := Craft.new()
var streamers: Array[Node3D] = []
var time := 0.

static func route() -> PackedVector3Array:
	var d := Atlas.placement(FROM).affine_inverse()*Atlas.placement(TO)
	# The roofs are almost level with the last petal. Follow the open water
	# between the two sets of towers, then join the city's sloping slate.
	return PackedVector3Array([
		Vector3(-4.3,-11.88,10.3),Vector3(-3.8,-11.88,17),Vector3(-3.24,-11.52,27),
		Vector3(-3.5,-11.25,35),Vector3(-4.7,-11.04,39.5),Vector3(-7.8,-10.83,42.65),
		Vector3(-12,-10.68,43),Vector3(-18,-10.66,41.4),Vector3(-25,-10.81,37.8),
		Vector3(-30,-11.05,36.2),Vector3(-34.5,-11.16,37.3),Vector3(-37.5,-11.16,41),
		Vector3(-38,-11.,46),Vector3(-36,-11.,50),Vector3(-32,-11.,54),
		d*Vector3(-8,14,39),d*Vector3(-8,14,35.5)])

static func width() -> float:
	return 2.1

static func ride_seconds() -> float:
	return 0.

static func guidance() -> String:
	return "Follow the lanterns between the roofs to the high street."

func build() -> void:
	add_child(wood)
	wood.prepare()
	var pennants: Array[MeshInstance3D] = [fish(wood.oxide),fish(wood.wine)]
	var path := route()
	var d := Atlas.placement(FROM).affine_inverse()*Atlas.placement(TO)
	path.insert(0,Vector3(-4.3,-11.91,4.1))
	path.append(d*Vector3(-8,12.08,29.5))
	var edges := wood.ribbon(path,width()+.38,wood.oak,wood.jade)
	# Catch the curved edge of the roof under the first planks. At the
	# other end both branches descend at the pitch of the existing slate.
	wood.stamp(wood.block,wood.oxide,Vector3(-3.9,-12.06,6.25),Vector3(7,.26,5.8))
	# A suspended drying line. Reed battens, ties and alternating paper fish
	# change direction with the wind as the walk winds between the stacks.
	for i in range(1,path.size()):
		var a := path[i-1]
		var p := path[i]
		var side := (p-a).cross(UP).normalized()
		var count := ceili(a.distance_to(p)/.54)
		for j in count:
			var t := (j+.5)/count
			var across := edges[i-1].lerp(edges[i],t)
			var q := a.lerp(p,t)+UP*.009
			wood.bar(wood.enamel,q-across*2.17,q+across*2.17,.02,.018)
			for s: int in [-1,1]:
				wood.stamp(wood.bud,wood.hairline,q+across*1.85*s,Vector3(.072,.03,.072))
		if i>1 and i<path.size()-2:
			var post := p+side*2.85*(1 if i%2 else -1)
			wood.bar(wood.oxide,p-UP*.21,post-UP*.21,.23,.25)
			wood.bar(wood.enamel,post-UP*1.67,post+UP*3.7,.12,.13)
			for h: float in [1.34,1.57,1.8]:
				wood.stamp(wood.bud,wood.light[0],post+UP*h,Vector3(.49,.38,.49))
			wood.hoop(wood.brass,post+UP*2.01,.28,.043,Basis.IDENTITY)
			if i%3==0:
				wood.lamp(post+UP*1.54,Color("ffad67"),8.)
			var pennant := pennants[i%2]
			if i>=4:
				pennant = pennant.duplicate() as MeshInstance3D
				wood.add_child(pennant)
			pennant.position = post+UP*3.55
			pennant.basis = Basis.looking_at(side if i%2==0 else -side)
			streamers.append(pennant)
	wood.cast(Vector3.ZERO)

func fish(colour: Material) -> MeshInstance3D:
	for k in 11:
		var r := .11+.47*sin(PI*(k+1)/12.)
		wood.stamp(wood.bud,colour if k%3 else wood.ivory,Vector3(0,0,.17*k),Vector3(.48,r*1.41,.45))
	for s: int in [-1,1]:
		wood.stamp(wood.bud,wood.pearl,Vector3(.19*s,.08,.27),Vector3.ONE*.11)
		wood.stamp(wood.bud,colour,Vector3(0,s*.21,1.85),Vector3(.12,.3,.88),Basis(Vector3.RIGHT,s*-.58))
	wood.hoop(wood.brass,Vector3.ZERO,.2,.03)
	return wood.cast(Vector3.ZERO)

func present(delta: float, _fraction: float, _centre: Vector3) -> void:
	time += delta
	for i in streamers.size():
		streamers[i].rotation.x = .21+.15*sin(1.6*time+i*1.22)
