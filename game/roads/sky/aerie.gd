extends Node3D

const FROM := "aerie"
const TO := "wing"
const Atlas = preload("res://atlas.gd")
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
var art := preload("res://roads/sky/joinery.gd").new()
var glider := Node3D.new()
var sails: Array[Node3D] = []
var flock: Array[Node3D] = []
var clock := 0.

static func route() -> PackedVector3Array:
	# Leave beside the open fan. Swing out to see both summits before
	# turning into the new landing, which lies almost at right angles.
	var start := Vector3(10.8,60,-192.3)
	var landing := Atlas.placement(FROM).affine_inverse()*Atlas.placement(TO)
	# The forward edge overlaps the planks without covering the raised
	# shell ring at the origin. Both checkpoint branches leave to starboard.
	var end := landing*Vector3(0,0,4.05)
	var track := PackedVector3Array()
	for i in 41:
		var t := i/40.
		var p := start.bezier_interpolate(start-Z*49,landing*Vector3(0,0,57),end,t)
		p.y += 11.*pow(sin(PI*t),2.)
		track.append(p)
	return track

static func width() -> float:
	return 2.5

static func ride_seconds() -> float:
	return 16.

static func guidance() -> String:
	return "Walk onto the kite deck together. Step off at the far perch."

func build() -> void:
	add_child(glider)
	glider.position = route()[0]
	# A square, flush basket. Lashings run clear of both exits.
	var deck := MeshInstance3D.new()
	deck.name = "Tread"
	deck.mesh = art.box
	deck.scale = Vector3(5.88,.33,5.88)
	deck.position.y = -.122
	deck.material_override = art.wood
	glider.add_child(deck)
	for j in 19:
		var p := Z*(j-9)*.31
		art.put(art.box,art.dark,p+UP*.045,Vector3(5.86,.012,.021))
		for side: int in [-1,1]:
			var edge := X*side*2.82+p
			art.put(art.box,art.bronze,edge,Vector3(.21,.13,.29))
			art.put(art.egg,art.bone,edge+UP*.066,Vector3(.061,.033,.061))
	for i in 2:
		var s := i*2-1
		var anchor := Vector3(s*1.68,.02,-2.91)
		# Keep the stays ahead of even the outer corners at eye height.
		var joint := Vector3(s*4.1,4.8,-3.42)
		art.rod(joint,joint+Z*2.3,.095,art.bronze)
		art.rod(anchor,joint,.108,art.bronze)
		art.rod(anchor+X*.13,joint+X*.13,.046,art.threads[i])
		art.put(art.egg,art.red,anchor,Vector3(.33,.89,.33))
		art.put(art.egg,art.pearl,anchor+UP*.42,Vector3.ONE*.18)
		art.rod(joint,UP*4.1,.18,art.bone)
		art.rod(joint,UP*4.1+Z*3.,.088,art.bronze)
		# Laced cloth under the two travellers' feet.
		for j in 36:
			var a := TAU*j/36.
			var b := a+TAU/36.
			var p := X*s*.94+UP*.06
			art.rod(p+Vector3(cos(a),0,sin(a))*.83,p+Vector3(cos(b),0,sin(b))*.83,
				.039,art.threads[i] if j%3 else art.bone)
	art.flush(glider)
	for side: int in [-1,1]:
		var sail := Node3D.new()
		glider.add_child(sail)
		sail.position = UP*4.1
		sails.append(sail)
		for j in 15:
			var t := j/14.
			var a := Vector3(0,0,-1.85+3.9*t)
			var b := Vector3(side*(4.4+5.1*sin(PI*(.08+.9*t))),1.5+.9*sin(PI*t),-2.3+7.6*t)
			var angle := Basis(Quaternion(UP,a.direction_to(b)))
			art.put(art.egg,art.blue if j%4 else art.red,(a+b)*.5,Vector3(.19,a.distance_to(b),.99),angle)
			art.rod(a-UP*.09,b-UP*.09,.048,art.bronze)
			art.put(art.egg,art.pearl,b,Vector3.ONE*.12)
		art.flush(sail)
	# The smaller kites peel away from the carrier and beat it to shore.
	var skin := PlaneMesh.new()
	skin.subdivide_width = 32
	skin.subdivide_depth = 6
	var cloth := ShaderMaterial.new()
	cloth.shader = preload("res://wing_silk.gdshader")
	cloth.set_shader_parameter("beating",.62)
	for j in 7:
		var kite := MeshInstance3D.new()
		kite.mesh = skin
		kite.material_override = cloth
		kite.scale = Vector3(1.35+(j%3)*.65,.54,.84)
		kite.extra_cull_margin = 4.
		glider.add_child(kite)
		flock.append(kite)

func present(delta: float, fraction: float, centre: Vector3) -> void:
	clock += delta
	glider.position = centre
	for i in 2:
		sails[i].rotation.z = (2*i-1)*.075*sin(clock*1.4)
	for j in flock.size():
		var t := clock*1.7+j*2.4
		var s := 2*(j%2)-1
		var flight := smoothstep(.08+.045*j,.76+.03*j,fraction)
		flock[j].position = Vector3(s*(9.+3.2*sin(t*.33))+flight*9.,
			4.8+1.9*cos(t)+.6*j,9.+j-34.*flight+2.*sin(t*.5))
		flock[j].rotation = Vector3(0,-flight*1.18,.34*sin(t))
