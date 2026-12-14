extends Node3D

const Atlas = preload("res://atlas.gd")
const Relief = preload("res://atlas_relief.gd")
const UP := Vector3.UP
const INK := Color("19263b")
const BRASS := Color("bf7650")
const HONEY := Color("ffc56a")
const ICE := Color("77ffed")
const JADE := Color("257477")
const ROSE := Color("ef5b62")
var art := Relief.new()
var material := ShaderMaterial.new()
var left := PackedVector3Array()
var right := PackedVector3Array()
var elapsed := 0.
var skin := ShaderMaterial.new()

static func landing(from: String, to: String) -> Transform3D:
	return Atlas.placement(from).affine_inverse()*Atlas.placement(to)

# Intersect offset lines at each bend. Shared end vertices keep the grain,
# edging and walking surface continuous all the way around the outside.
func path(points: PackedVector3Array, half_width: float, dye: Color, pitch: float) -> void:
	material.shader = preload("res://roads/canopy/fibre.gdshader")
	material.set_shader_parameter("pitch",pitch)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var run := 0.
	for i in points.size():
		var p := points[i]
		var before := points[maxi(0,i-1)].direction_to(p).cross(UP).normalized()
		var after := p.direction_to(points[mini(i+1,points.size()-1)]).cross(UP).normalized()
		var normal := (before+after).normalized()
		var offset := normal*(half_width+.42)/normal.dot(after if i == 0 else before)
		if i:
			run += points[i-1].distance_to(p)
		p.y += .016
		left.append(p-offset)
		right.append(p+offset)
		for side in [-1,1]:
			surface.set_normal(UP)
			surface.set_color(dye)
			surface.set_uv(Vector2(side,run))
			surface.set_uv2(Vector2(side*half_width,run))
			surface.add_vertex(p+offset*side)
		if i:
			for k in [-2,-1,0,0,-1,1]:
				surface.add_index(2*i+k)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "Tread"
	floor_mesh.mesh = surface.commit()
	floor_mesh.material_override = material
	add_child(floor_mesh)
	for edge: PackedVector3Array in [left,right]:
		art.tube(INK,Transform3D(Basis.IDENTITY,-UP*.34)*edge,[.34],0.,false,8,1.24)
		art.thread(HONEY,edge,.043,.8)
	# Build the keel from the same mitres as the deck. Transporting an
	# oval tube through a climbing bend would twist it up through the floor.
	for i in points.size():
		for p: Vector3 in [left[i],points[i]-UP*1.55,right[i]]:
			art.mass.set_normal((p-points[i]-UP).normalized())
			art.mass.set_uv(Vector2.ZERO)
			art.mass.set_uv2(Vector2.ZERO)
			art.mass.set_color(INK)
			art.mass.add_vertex(p)
		if i:
			for k in [-3,0,1,1,-2,-3,-2,1,2,2,-1,-2]:
				art.mass.add_index(art.count[0]+k)
		art.count[0] += 3

func finish() -> void:
	skin.shader = material.shader
	art.mount(self,skin)

func present(delta: float, _fraction: float, _centre: Vector3) -> void:
	elapsed += delta
	skin.set_shader_parameter("time",elapsed)
