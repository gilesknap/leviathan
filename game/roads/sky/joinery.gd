extends RefCounted

# Local grain even on the moving deck. Each mesh/finish pair costs one draw.
const Patina = preload("res://patina.gd")
const UP := Vector3.UP
var box := BoxMesh.new()
var egg := SphereMesh.new()
var pipe := CylinderMesh.new()
var batches := {}
var wood := finish("773f36",Patina.WOOD)
var dark := finish("253544",Patina.WOOD)
var bronze := finish("c77838",Patina.BRONZE)
var bone := finish("f5c38a")
var red := finish("bf4134")
var blue := finish("167a80")
var pearl := finish("ffdda0",-1,1.65)
var threads := [finish("ffa438",-1,.92),finish("44ecda",-1,.82)]

func _init() -> void:
	egg.radial_segments = 12
	egg.rings = 6
	pipe.height = 1.
	pipe.radial_segments = 8
	pipe.rings = 0

func finish(color: String, kind := Patina.CERAMIC, glow := .1) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mat.emission_enabled = true
	mat.emission = mat.albedo_color
	mat.emission_energy_multiplier = glow
	if kind >= 0:
		Patina.apply(mat,kind)
		mat.uv2_world_triplanar = false
		mat.uv1_world_triplanar = false
		mat.roughness_texture = null
		mat.roughness = .93
		mat.metallic_specular = .18
		mat.normal_scale = .09
	return mat

func put(mesh: Mesh, mat: Material, p: Vector3, size: Vector3, rot := Basis.IDENTITY) -> void:
	if not batches.has(mesh):
		batches[mesh] = {}
	if not batches[mesh].has(mat):
		batches[mesh][mat] = []
	batches[mesh][mat].append(Transform3D(rot.scaled_local(size),p))

func rod(a: Vector3, b: Vector3, diameter: float, mat: Material) -> void:
	put(pipe,mat,(a+b)*.5,Vector3(diameter,a.distance_to(b),diameter),Basis(Quaternion(UP,a.direction_to(b))))

func flush(parent: Node3D) -> void:
	for mesh: Mesh in batches:
		for mat: Material in batches[mesh]:
			var parts: Array = batches[mesh][mat]
			var batch := MultiMesh.new()
			batch.mesh = mesh
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.instance_count = parts.size()
			for i in parts.size():
				batch.set_instance_transform(i,parts[i])
			var item := MultiMeshInstance3D.new()
			item.multimesh = batch
			item.material_override = mat
			item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(item)
	batches.clear()

# Share both side vertices at every bend. Width is measured perpendicular
# to each segment, including on the inside of the bend.
func floorboards(parent: Node3D, track: PackedVector3Array, radius: float, mat: Material) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last := track.size()-1
	var prev := track[0].direction_to(track[1]).cross(UP).normalized()
	for i in track.size():
		var next := track[i].direction_to(track[i+1]).cross(UP).normalized() if i < last else prev
		var bisector := (prev+next).normalized()
		var edge := bisector*radius/bisector.dot(next)
		for side: int in [-1,1]:
			var p := track[i]+edge*side+UP*.026
			surface.set_uv(Vector2(p.x,p.z))
			surface.add_vertex(p)
		if i:
			var n := i*2
			for index in [n-2,n,n-1,n-1,n,n+1]:
				surface.add_index(index)
		prev = next
	surface.generate_normals()
	surface.generate_tangents()
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "Tread"
	floor_mesh.mesh = surface.commit()
	floor_mesh.material_override = mat
	parent.add_child(floor_mesh)
