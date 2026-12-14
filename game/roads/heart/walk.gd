extends "res://atlas_relief.gd"

const Atlas = preload("res://atlas.gd")
const Patina = preload("res://patina.gd")
const UP := Vector3.UP
const INK := Color("142435")
const BRASS := Color("bd7944")
const BONE := Color("ffe4bb")
const GOLD := Color("ffb655")
const MINT := Color("70ffed")
const WINE := Color("64203f")
const BLUE := Color("214862")
const FLAT := Basis(Vector3.RIGHT,PI/2)

var side := PackedVector3Array()
var tiles := SurfaceTool.new()
var stone := ShaderMaterial.new()

static func landing(from: String, to: String) -> Transform3D:
	return Atlas.placement(from).affine_inverse()*Atlas.placement(to)

# Shared vertices at the mitres keep both edges sealed. Subdivide along
# the centre too so the actual standing line survives every grade change.
func pave(parent: Node3D, points: PackedVector3Array, width: float, tint: Color,
		pitch: float, finish: int, mist: Color) -> void:
	var path := points.duplicate()
	path[0] += points[1].direction_to(points[0])*.2
	path[-1] += points[-2].direction_to(points[-1])*.2
	stone.shader = preload("res://atlas.gdshader")
	stone.set_shader_parameter("mist",mist)
	stone.set_shader_parameter("density",.008)
	tiles.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := width+.56
	var n := 0
	for i in path.size():
		var before := path[i]-path[i-1] if i else path[1]-path[0]
		var after := path[i+1]-path[i] if i+1 < path.size() else before
		var normal := before.cross(UP).normalized()
		var bisector := (normal+after.cross(UP).normalized()).normalized()
		side.append(bisector/normal.dot(bisector))
		if not i:
			continue
		var steps := ceili(before.length()/pitch)
		for k in steps:
			var a := float(k)/steps
			var b := float(k+1)/steps
			var p := path[i-1].lerp(path[i],a)
			var q := path[i-1].lerp(path[i],b)
			var u := side[i-1].lerp(side[i],a)
			var v := side[i-1].lerp(side[i],b)
			for s: int in [-1,1]:
				var l := u*rim*s
				var r := v*rim*s
				var seam := tint.lerp(INK,.75)
				var face := tint.lerp(INK,.1+.09*sin(n*7.3+s))
				var end := p.lerp(q,.965)
				var corner := (p+l).lerp(q+r,.965)
				panel(p,p+l,corner,end,face)
				panel(end,corner,q+r,q,seam)
				panel(p+l,q+r,q+r-UP*.42,p+l-UP*.42,INK)
				if n%3 == 0:
					var stud := p+u*s*(rim-.19)
					bulb(GOLD,stud,.063,.035,.46)
			n += 1
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = .8
	Patina.apply(mat,finish)
	var deck := MeshInstance3D.new()
	deck.name = "Treads"
	deck.mesh = tiles.commit()
	deck.material_override = mat
	parent.add_child(deck)
	for s: int in [-1,1]:
		var border := PackedVector3Array()
		for i in path.size():
			border.append(path[i]+side[i]*rim*s-UP*.14)
		tube(BRASS,border,[.16],.06)
		for i in path.size():
			border[i] += UP*.158
		thread(GOLD,border,.034,.83)

func panel(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	var normal := (b-a).cross(d-a).normalized()
	tiles.set_normal(-normal)
	tiles.set_color(tint)
	for p: Vector3 in [a,b,c,a,c,d]:
		tiles.add_vertex(p)

func light(parent: Node3D, at: Vector3, tint: Color, radius: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = tint
	lamp.light_energy = 1.5
	lamp.omni_range = radius
	lamp.light_specular = .08
	parent.add_child(lamp)
