extends "res://passage_art.gd"

# Shared brasswork. Keep grain fixed to the sliding car, and broad surfaces
# matte even under the city's brightest lamps.
const UP := Vector3.UP
var slate := finish(Color("35566b"),.08)
var oak := finish(Color("92674b"),.05)
var wine := finish(Color("883854"),.16)
var jade := finish(Color("58cba6"),.07,.92)

func prepare() -> void:
	bud.radial_segments = 12
	bud.rings = 6
	Patina.apply(oak,Patina.WOOD)
	for material in [slate,oak,wine,oxide,enamel,brass]:
		material.uv2_world_triplanar = false
		material.uv1_world_triplanar = false
		material.roughness = .85
		material.metallic_specular = .18

func lamp(p: Vector3, tint: Color, radius: float, parent: Node3D = self) -> void:
	var source := OmniLight3D.new()
	source.light_color = tint
	source.light_energy = 1.8
	source.omni_range = radius
	source.position = p
	parent.add_child(source)

# The mitre is shared by both faces at every bend. Keep the cross section
# horizontal, including at grade changes, and fold the outer lip underneath.
func ribbon(path: PackedVector3Array, radius: float, surface: Material, edge: Material) -> PackedVector3Array:
	var edges := PackedVector3Array()
	var deck := SurfaceTool.new()
	deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev: Vector3
	var prev_edge: Vector3
	for i in path.size():
		var p := path[i]
		var a := (p-path[maxi(0,i-1)]).cross(UP).normalized()
		var b := (path[mini(path.size()-1,i+1)]-p).cross(UP).normalized()
		var side := (a+b).normalized()
		side /= side.dot(a if i else b)
		edges.append(side)
		if i:
			for s: int in [-1,1]:
				var near := prev+prev_edge*radius*s
				var far := p+side*radius*s
				bar(enamel,near-UP*.21,far-UP*.21,.23,.43)
				bar(edge,near+UP*.02,far+UP*.02,.086,.05)
				bar(brass,near-UP*.12,far-UP*.12,.29,.085)
			var l := prev-prev_edge*radius
			var r := prev+prev_edge*radius
			var end_l := p-side*radius
			var end_r := p+side*radius
			for v: Vector3 in [l,end_l,r,r,end_l,end_r]:
				deck.set_uv(Vector2(v.x,v.z))
				deck.add_vertex(v)
		prev = p
		prev_edge = side
	deck.generate_normals()
	deck.generate_tangents()
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = deck.commit()
	floor_mesh.material_override = surface
	add_child(floor_mesh)
	return edges
