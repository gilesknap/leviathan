extends Node3D

const Atlas = preload("res://atlas.gd")
const Relief = preload("res://atlas_relief.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const FLAT := Basis(X,PI/2.)
const BRASS := Color("ce8147")
const DARK := Color("172e43")
const HONEY := Color("ffb858")
const FOAM := Color("7ff9e5")
const COPPER := Color("35928d")
const ROSE := Color("f44653")
const PLUM := Color("662748")

var trim := Relief.new()
var finish := ShaderMaterial.new()

static func relative(from: String, to: String) -> Transform3D:
	return Atlas.placement(from).affine_inverse()*Atlas.placement(to)

static func bend(path: PackedVector3Array, a: Vector3, b: Vector3, end: Vector3, steps: int) -> void:
	var start := path[-1]
	for i in range(1,steps+1):
		path.append(start.bezier_interpolate(a,b,end,float(i)/steps))

func mount() -> void:
	finish.shader = preload("res://atlas.gdshader")
	var air := get_world_3d().environment
	finish.set_shader_parameter("mist",air.fog_light_color if air else Color("294462"))
	finish.set_shader_parameter("density",.013)
	trim.mount(self,finish)

func lamp(parent: Node3D, p: Vector3, tint: Color, reach: float) -> void:
	var light := OmniLight3D.new()
	parent.add_child(light)
	light.position = p
	light.omni_range = reach
	light.light_color = tint
	light.light_energy = 2.1

# Intersect the outer edges of adjacent strips. A centre seam keeps the
# height exact even where a change of grade coincides with a turn.
static func across(path: PackedVector3Array, i: int) -> Vector3:
	var left := path[maxi(0,i-1)]
	var right := path[mini(i+1,path.size()-1)]
	var a := (path[i]-left).cross(Y).normalized()
	var b := (right-path[i]).cross(Y).normalized()
	if i == 0 or i == path.size()-1:
		return a+b
	return (a+b)/(1.+a.dot(b))

func boards(parent: Node3D, path: PackedVector3Array, half: float, pigment: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var run := 0.
	for i in path.size():
		if i:
			run += path[i-1].distance_to(path[i])
		var axis := across(path,i)
		for j in 5:
			var x := clampf(j-2,-1.,1.)*half
			var drop := .34 if j==0 or j==4 else 0.
			st.set_uv(Vector2(x,run))
			st.add_vertex(path[i]+x*axis-Y*drop)
			if i and j:
				for index in [-6,-1,-5,-5,-1,0]:
					st.add_index(i*5+j+index)
	st.generate_normals()
	var surface := MeshInstance3D.new()
	surface.name = "Boards"
	surface.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://roads/harbour/boards.gdshader")
	mat.set_shader_parameter("wood",pigment)
	mat.set_shader_parameter("span",half)
	surface.material_override = mat
	parent.add_child(surface,true)
