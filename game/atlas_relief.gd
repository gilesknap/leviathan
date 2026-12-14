extends RefCounted

# One opaque indexed surface per landmark. The fine inlays and rigging have
# a second, shorter draw distance. Both share the same chapter material.
var mass := SurfaceTool.new()
var trim := SurfaceTool.new()
var count := [0,0]

func _init() -> void:
	for surface: SurfaceTool in [mass,trim]:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)

func mount(parent: Node3D, material: Material) -> void:
	for i in 2:
		if count[i] == 0:
			continue
		var node := MeshInstance3D.new()
		node.name = "Inlay" if i else "Relief"
		node.mesh = (trim if i else mass).commit()
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i:
			# Godot measures from the AABB centre, including long galleries.
			node.visibility_range_end = 135. + node.mesh.get_aabb().size.length() * .5
		parent.add_child(node)

# Transport the cross section around each bend, including upright trunks.
func tube(color: Color, points: PackedVector3Array, widths: PackedFloat32Array,
		glow := 0., fine := false, sides := 7, flat := 1.) -> void:
	var st := trim if fine else mass
	var id := int(fine)
	var ref := Vector3.UP
	var run := 0.
	if absf(points[0].direction_to(points[1]).y) > .92:
		ref = Vector3.BACK
	for i in points.size():
		if i:
			run += points[i].distance_to(points[i-1])
		var along := points[maxi(i-1,0)].direction_to(points[mini(i+1,points.size()-1)])
		var across := along.cross(ref).normalized()
		ref = across.cross(along)
		var width := widths[mini(i,widths.size()-1)]
		var base: int = count[id]
		for j in sides:
			var a := TAU*j/sides
			var n := (across*cos(a)+ref*sin(a)/flat).normalized()
			st.set_normal(n)
			st.set_color(color)
			st.set_uv2(Vector2(sin(a),run))
			st.set_uv(Vector2(glow,width if fine else 0.))
			st.add_vertex(points[i]+width*(across*cos(a)+ref*sin(a)*flat))
			if i:
				var k := (j+1)%sides
				for offset in [j-sides,k-sides,j,k-sides,k,j]:
					st.add_index(base+offset)
		if (i == 0 or i == points.size()-1) and not points[0].is_equal_approx(points[-1]):
			for j in range(1,sides-1):
				st.add_index(base)
				st.add_index(base+j)
				st.add_index(base+j+1)
		count[id] += sides

func thread(color: Color, path: PackedVector3Array, width := .12, glow := .48) -> void:
	tube(color,path,[width],glow,true,5)

func hoop(color: Color, p: Vector3, radius: float, width: float, frame := Basis.IDENTITY,
		glow := 0., fine := false) -> void:
	var path := PackedVector3Array()
	var steps := 40 if radius > 9 else 24
	for i in steps+1:
		var a := TAU*i/steps
		path.append(p+radius*(frame.x*cos(a)+frame.y*sin(a)))
	tube(color,path,[width],glow,fine,6)

func bulb(color: Color, p: Vector3, radius: float, height: float, glow := 0.) -> void:
	var path := PackedVector3Array()
	var widths := PackedFloat32Array()
	for i in 9:
		var a := PI*i/8.
		path.append(p-Vector3.UP*height*cos(a))
		widths.append(maxf(.01,radius*sin(a)))
	tube(color,path,widths,glow,false,14)
