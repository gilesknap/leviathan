extends MultiMeshInstance3D

# Lift a shoal of sailfish out of the sea and split it round the two visitors.
# The same fish travel the whole arc. Phase offsets keep the tail of the
# school low in the water while the leaders pass above the players.
const Loom = preload("loom.gd")
const GROUP := 116
const DISTANT := 48
var seeds := PackedVector3Array()
var paint := ShaderMaterial.new()

func _ready() -> void:
	var shape := Loom.new()
	var blue := Color(.006,.045,.072)
	var copper := Color(.84,.22,.032,.74)
	shape.tendon([Vector3(.45,0,0),Vector3(.18,0,0),Vector3(-.1,0,0),Vector3(-.58,0,0)],
		[.018,.119,.083,.016],blue,copper)
	for side: float in [-1.,1.]:
		for i in 10:
			var t := i/9.
			for j in 6:
				var u := j/5.
				var point := Vector3(.31-t*t*.67-(.53-.47*t)*u, .044*sin(PI*u),side*(.03+t*.55))
				var c := blue.lerp(copper,t*.94)
				if j == 0 or i == 9:
					c = Color(1.,.53,.16,.21)
				shape.put(point,c,Vector2(t,u))
		shape.stitch(6)
		shape.tendon([Vector3(-.41,0,0),Vector3(-.59,.065*side,0),Vector3(-.78,.2*side,0)],
			[.024,.05,.004],blue,copper,4)
		shape.bead(Vector3(.29,.032,.078*side),Vector3.ONE*.033,Color(.093,.96,.92,0.),5)
	paint.shader = preload("shoal.gdshader")
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = shape.mesh()
	multimesh.instance_count = GROUP+DISTANT
	multimesh.custom_aabb = AABB(Vector3(-50,-12,-60),Vector3(110,60,104))
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rng := RandomNumberGenerator.new()
	rng.seed = 891
	for i in multimesh.instance_count:
		seeds.append(Vector3(rng.randf_range(-1.,1.),rng.randf_range(-1.,1.),rng.randf_range(-1.,1.)))

# A paraboloid tangent to the top of the clearance sphere lies above
# its entire upper hemisphere. Round the join with the flight path so
# neither position nor pitch jumps as a moving visitor comes into range.
func overfly(p: Vector3, heading: Vector3, eye: Vector3, radius: float) -> Vector2:
	var offset := p-eye
	var rise := radius-offset.y-(offset.x*offset.x+offset.z*offset.z)/(2.*radius)
	const BLEND := 2.5
	var weight := clampf(.5+.5*rise/BLEND,0.,1.)
	p.y += maxf(0.,rise)+pow(maxf(0.,BLEND-absf(rise)),2.)/(4.*BLEND)
	var pitch := -(offset.x*heading.x+offset.z*heading.z)/radius
	heading.y = lerpf(heading.y,pitch,weight)
	return Vector2(p.y,heading.y)

func fly(clock: float, event: float, pair: Vector3, diver: Vector3, robot: Vector3) -> void:
	paint.set_shader_parameter("clock",clock)
	paint.set_shader_parameter("answer",smoothstep(1.8,3.6,event)*(1.-smoothstep(6.,9.,event)))
	for i in multimesh.instance_count:
		var s := seeds[i]
		var p: Vector3
		var direction: Vector3
		var size := .42+.16*s.x
		if i >= GROUP:
			var t := .19*clock+i*.035
			p = Vector3(23.+17.*cos(t),5.+2.8*sin(2.*t),-23.+17.*sin(t))+s*2.5
			direction = Vector3(-sin(t),.34*cos(2.*t),cos(t))
			size *= 1.68
		else:
			var k := i/float(GROUP)
			var t := clampf((event-1.32-k*1.83-.14*s.z)/5.8,0.,1.)
			var a := clock*.63+k*4.6
			var shore := Vector3(10.+2.8*sin(a),-.8+1.36*sin(a*2.3),-12.+8.*cos(a))
			var sign_x := -1. if i%2 else 1.
			# A high crossing in front of the eye, two streams over the
			# cheek, then a banking turn back down to their feeding ground.
			var arc := sin(PI*t)
			p = shore.lerp(pair,arc)
			p += Vector3(-10.*sin(TAU*t)+sign_x*arc*3., arc*(4.+3.*sin(TAU*t)), -9.*sin(TAU*t))
			p += s*(1.32+arc*.79)
			direction = Vector3(1.7*cos(a),3.12*cos(a*2.3),-5.*sin(a))
			if t > 0. and t < 1.:
				var leap := (pair-shore+Vector3(sign_x*3.,4.+3.*sin(TAU*t),0))*cos(PI*t)
				leap += Vector3(-20.,6.*arc,-18.)*cos(TAU*t)
				direction = direction.lerp(leap,smoothstep(0.,.16,arc))
			if t > .24 and t < .76:
				size *= 1.+.49*sin(PI*(t-.24)/.52)
		# Lift over both eye lines, including the one currently off camera.
		# Each correction only raises the path so the second preserves the first.
		var radius := 3.25+2.*size
		var height := overfly(p,direction,diver,radius)
		p.y = height.x
		direction.y = height.y
		height = overfly(p,direction,robot,radius)
		p.y = height.x
		direction.y = height.y
		var x := direction.normalized()
		var z := x.cross(Vector3.UP).normalized()
		var basis := Basis(x,z.cross(x),z).rotated(x,.53*sin(s.z*5.+clock*1.1))
		multimesh.set_instance_transform(i,Transform3D(basis.scaled(Vector3.ONE*size),p))
