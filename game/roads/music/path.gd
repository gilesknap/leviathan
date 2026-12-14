extends "res://atlas_relief.gd"

const Atlas = preload("res://atlas.gd")
const UP := Vector3.UP
const INK := Color("18263e")
const BRASS := Color("c6864f")
const GOLD := Color("ffbc66")
const BONE := Color("f7d0a1")
const WINE := Color("742346")
const ROSE := Color("ff7167")
const MINT := Color("61e9df")
var pavement := SurfaceTool.new()
var material := ShaderMaterial.new()

static func frame(from: String, to: String) -> Transform3D:
	return Atlas.placement(from).affine_inverse()*Atlas.placement(to)

# Piecewise cubics in metres. The same samples go to the walking simulation
# and the edges of the deck, including where the grade changes.
static func curve(points: PackedVector3Array) -> PackedVector3Array:
	var path := PackedVector3Array([points[0]])
	for i in range(0,points.size()-1,3):
		var steps := ceili(points[i].distance_to(points[i+3])*.6)
		for j in range(1,steps+1):
			path.append(points[i].bezier_interpolate(points[i+1],points[i+2],points[i+3],float(j)/steps))
	return path

static func side(path: PackedVector3Array, i: int) -> Vector3:
	var a := (path[i]-path[maxi(0,i-1)]).cross(UP).normalized()
	var b := (path[mini(i+1,path.size()-1)]-path[i]).cross(UP).normalized()
	return (a+b)/(1.+a.dot(b))

func _init() -> void:
	super()
	pavement.begin(Mesh.PRIMITIVE_TRIANGLES)

func strip(path: PackedVector3Array, span: float, color: Color, lift := .015, bank := 0.) -> void:
	var dist := 0.
	var edge := PackedVector3Array()
	for i in path.size():
		var previous := dist
		if i:
			dist += path[i].distance_to(path[i-1])
		var p := path[i]+UP*lift
		var x := side(path,i)
		if i>=path.size()-2:
			x.y = bank
		var section := PackedVector3Array([p-x*span,p,p+x*span])
		if i:
			var normal := x.cross(path[i]-path[i-1]).normalized()
			for j in [0,4,1,0,3,4,1,5,2,1,4,5]:
				pavement.set_normal(normal)
				pavement.set_color(color)
				pavement.set_uv(Vector2((j%3-1)*span,dist if j>=3 else previous))
				pavement.set_uv2(Vector2(span,0.))
				pavement.add_vertex(section[j%3] if j>=3 else edge[j])
		edge = section
	for s: int in [-1,1]:
		var lip := PackedVector3Array()
		for i in path.size():
			var x := side(path,i)
			if i>=path.size()-2:
				x.y = bank
			lip.append(path[i]+x*s*(span-.19)-UP*.27)
		tube(INK,lip,[.31],0.,false,8,.86)

# Stop on the existing apron. Only the short overlap changes crossfall,
# matching the tilted boards without running a ledge through the station.
func pave(path: PackedVector3Array, width: float, color: Color, target: Transform3D,
		chapter: RefCounted, apron := 0.) -> void:
	var deck := path.duplicate()
	deck.insert(0,path[0]+path[1].direction_to(path[0])*1.6)
	deck.append(path[-1]+path[-2].direction_to(path[-1])*1.1)
	strip(deck,width+.47,color)
	var fork := path[-1]
	for role in 2:
		var point: Vector2 = chapter.checkpoint()[role]
		var end := target*Vector3(point.x,chapter.height(point),point.y)
		var dir := fork.direction_to(end)
		var joint := end-dir*apron
		var x := dir.cross(UP).normalized()
		var across := target.basis.inverse()*x
		var bank: float = chapter.height(point+Vector2(across.x,across.z))-chapter.height(point)
		# The first point of contact is the apron corner, several metres
		# ahead of the checkpoint along the two diagonal approaches.
		if apron>0.:
			var corner := end-dir*(apron+2.6)
			strip([fork-dir*.02,corner-dir,corner,joint],1.41,color,.011+role*.008,bank)
		else:
			strip([fork-dir*.02,joint],1.41,color,.011+role*.008)
		x.y = bank
		tube(BRASS,[joint-x*1.41,joint+x*1.41],[.052],.14)
	# Pair of low rails. Stop clear of the shared turning space.
	for s: int in [-1,1]:
		var line := PackedVector3Array()
		for i in range(1,path.size()-1):
			var p := path[i]+side(path,i)*s*(width+.32)
			if p.distance_to(fork)<3. or p.distance_to(path[0])<3.:
				continue
			line.append(p+UP*.62)
			if i%2==0:
				tube(BRASS,[p-UP*.24,p+UP*.64],[.095,.055])
				bulb(GOLD,p+UP*.67,.078,.092,.85)
		tube(BRASS,line,[.058],.16)

func finish(parent: Node3D, pattern: int) -> void:
	material.shader = preload("res://atlas.gdshader")
	var env := parent.get_world_3d().environment
	material.set_shader_parameter("mist",env.fog_light_color if env else Color("243550"))
	material.set_shader_parameter("density",.007)
	mount(parent,material)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "Footway"
	floor_mesh.mesh = pavement.commit()
	var dry := ShaderMaterial.new()
	dry.shader = preload("res://roads/music/inlay.gdshader")
	dry.set_shader_parameter("pattern",pattern)
	floor_mesh.material_override = dry
	parent.add_child(floor_mesh)
