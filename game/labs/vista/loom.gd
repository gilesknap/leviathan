extends RefCounted

# One indexed surface per finish. Each patch is a series of equal-length rows.
var points := PackedVector3Array()
var normals := PackedVector3Array()
var paint := PackedColorArray()
var coordinates := PackedVector2Array()
var motion := PackedVector2Array()
var indices := PackedInt32Array()
var start := 0

func put(p: Vector3, tint: Color, uv: Vector2, sway := Vector2.ZERO) -> void:
	points.append(p)
	paint.append(tint)
	coordinates.append(uv)
	motion.append(sway)

func stitch(columns: int, wrap := false) -> void:
	var end := points.size()
	for i in range(start, end):
		var column := (i - start) % columns
		var left := i - 1 if column > 0 else (i + columns - 2 if wrap else i)
		var right := i + 1 if column < columns - 1 else (i - columns + 2 if wrap else i)
		var front := i - columns if i - columns >= start else i
		var back := i + columns if i + columns < end else i
		normals.append((points[back] - points[front]).cross(points[right] - points[left]).normalized())
		if column > 0 and front != i:
			indices.append_array(PackedInt32Array([front-1, front, i, front-1, i, i-1]))
	start = end

func mesh() -> ArrayMesh:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_TEX_UV] = coordinates
	data[Mesh.ARRAY_TEX_UV2] = motion
	data[Mesh.ARRAY_COLOR] = paint
	data[Mesh.ARRAY_INDEX] = indices
	var shape := ArrayMesh.new()
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return shape

func mount(parent: Node3D, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh()
	instance.material_override = material
	parent.add_child(instance)
	return instance

# A parallel-transport frame keeps stripes continuous as each horn turns.
func tendon(path: PackedVector3Array, radii: PackedFloat32Array, base: Color, tip: Color,
		sides := 8, sway := 0., flute := 0.) -> void:
	var axis := Vector3.UP if absf((path[1]-path[0]).normalized().y) < .9 else Vector3.RIGHT
	var length := 0.
	for i in path.size():
		var t := float(i)/(path.size()-1)
		var along := (path[mini(i+1,path.size()-1)] - path[maxi(i-1,0)]).normalized()
		if i:
			length += path[i].distance_to(path[i-1])
		var other := along.cross(axis).normalized()
		axis = other.cross(along)
		for j in sides+1:
			var u := float(j)/sides
			var a := TAU*u
			var n := axis*cos(a) + other*sin(a)
			var ridge := cos(5.*a + 3.*t)
			var p := path[i] + radii[i]*n*(1.+flute*ridge)
			var color := base.lerp(tip,t)
			put(p, color, Vector2(u*maxf(.4,radii[0]*TAU),length), Vector2(0,sway*t*t))
	stitch(sides+1,true)

func bead(p: Vector3, size: Vector3, tint: Color, sides := 8, sway := 0.) -> void:
	for j in 6:
		var lat := (float(j)/5.-.5)*3.137
		for i in sides+1:
			var a := TAU*i/sides
			var n := Vector3(cos(a)*cos(lat),sin(lat),sin(a)*cos(lat))
			put(p + n*size,tint,Vector2(a,lat),Vector2(0,sway))
	stitch(sides+1,true)
