extends Node3D

const Patina = preload("res://patina.gd")

const Grove = preload("res://grove.gd")
var data: Grove
var rng := RandomNumberGenerator.new()
var batches := {}
var meshes := {}
var counts := {}
var runners: Array[Node3D] = []
var sky_fish: Array[Node3D] = []
var sunling := preload("res://grove_sunling.gd").new().build()
var plumage := ShaderMaterial.new()
var grain := NoiseTexture2D.new()
var canopy: Array[ShaderMaterial] = []
var fronds: Array[ShaderMaterial] = []
var sphere := SphereMesh.new()
var hoop := TorusMesh.new()
var bark := dye("462235")
var sunwood := dye("ac5140")
var gold := dye("ffbe55",2.2)
var ice := dye("59fff1",2.2)
var milk := dye("ffdf92",1.55)
var brass := dye("bf7746",0,.55)
var hull := dye("144559",0,.48)
var moss := dye("205d50")
var rim := dye("458975",.022)
var shade := dye("133448")
var leaves := [dye("e5514e",.15),dye("ff9761",.22),dye("fecc74",.25),dye("b62e59",.18)]
var pollen_tip := dye("ffc35a",.2)
var skin: ShaderMaterial
var nectar := dye("ff902f",1.15)
var wine := dye("771737",.045)
var petals: Array[ShaderMaterial] = []
var bloom: Array[ShaderMaterial] = []
var rosette: Array[ShaderMaterial] = []

func dye(hex: String, glow := 0., metal := 0.) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.metallic = metal
	m.roughness = .61
	if hex in ["462235","ac5140","bf7746","144559"]:
		Patina.apply(m, Patina.WOOD if metal == 0 else Patina.BRONZE if metal >= .5 else Patina.CERAMIC)
	if glow > 0:
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = glow
	return m

func paint(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = "shader_type spatial;\n"+code
	return m

func at(p: Vector2, y := 0.) -> Vector3:
	return Vector3(p.x,data.height(p)+y,p.y)

func center(i: int, y := 0.) -> Vector3:
	return at(Grove.CENTERS[i],y)

func radial(a: float) -> Vector3:
	return Vector3(cos(a),0,sin(a))

func model(parent: Node3D, mesh: Mesh, mat: Material, p: Vector3, size := Vector3.ONE) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = p
	node.scale = size
	parent.add_child(node)
	return node

func pearl(m: Material,p: Vector3,size: Vector3,rot := Basis.IDENTITY) -> void:
	if not batches.has(m):
		batches[m] = []
	batches[m].append(Transform3D(rot.scaled_local(size),p))

func flush(shadows := true, parent: Node3D = self) -> void:
	# The flecks of pollen and distant seed tips are only a few pixels wide.
	var seed_mesh := SphereMesh.new()
	seed_mesh.radial_segments = 6
	seed_mesh.rings = 2
	for mat: Material in batches:
		var items: Array = batches[mat]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = seed_mesh if mat in [leaves[2],pollen_tip,nectar] or mat is ShaderMaterial else sphere
		mm.instance_count = items.size()
		for i in items.size():
			mm.set_instance_transform(i,items[i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.material_override = mat
		parent.add_child(node)
	for mat: Material in meshes:
		var node := model(parent,meshes[mat].commit(),mat,Vector3.ZERO)
		if not shadows or (mat is ShaderMaterial and (mat in fronds or mat in canopy)):
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batches.clear()
	meshes.clear()
	counts.clear()

# Sweep a tapered oval along a stem, transporting the local frame through bends.
func stem(mat: Material, path: PackedVector3Array, widths: PackedFloat32Array, flat := 1., sides := 7) -> void:
	if not meshes.has(mat):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		meshes[mat] = surface
		counts[mat] = 0
	var st: SurfaceTool = meshes[mat]
	var ref := Vector3.UP
	if absf(path[0].direction_to(path[1]).y) > .94:
		ref = Vector3.BACK
	for i in path.size():
		var t := path[maxi(i-1,0)].direction_to(path[mini(i+1,path.size()-1)])
		var right := t.cross(ref).normalized()
		ref = right.cross(t)
		var base: int = counts[mat]
		counts[mat] += sides
		for j in sides:
			var a := TAU*j/sides
			if mat is ShaderMaterial:
				st.set_uv(Vector2(cos(a),float(i)/(path.size()-1)))
			st.set_normal((right*cos(a)+ref*sin(a)/flat).normalized())
			st.add_vertex(path[i]+widths[mini(i,widths.size()-1)]*(right*cos(a)+ref*sin(a)*flat))
			if i:
				var k := (j+1)%sides
				for n in [j-sides,k-sides,j,k-sides,k,j]:
					st.add_index(base+n)

func arc(mat: Material, p: Vector3, radius: float, width: float, tilt := 0.) -> void:
	var path := PackedVector3Array()
	for j in 81:
		path.append(p+radius*radial(TAU*j/80).rotated(Vector3.RIGHT,tilt))
	stem(mat,path,[width])

func daylight() -> void:
	var sky := ShaderMaterial.new()
	sky.shader = preload("res://grove_sky.gdshader")
	sky.set_shader_parameter("grain",grain)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("90bede")
	env.ambient_light_energy = .38
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_density = .022
	env.fog_light_color = Color("24465a")
	env.fog_height = -15
	env.fog_height_density = .12
	env.fog_sky_affect = .04
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = .38
	env.tonemap_exposure = .86
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42,-152,0)
	sun.light_color = Color("ffdd99")
	sun.light_energy = 1.61
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 47
	add_child(sun)
	var bounce := DirectionalLight3D.new()
	bounce.rotation_degrees = Vector3(-26,44,0)
	bounce.light_color = Color("ffad82")
	bounce.light_energy = .19
	add_child(bounce)
	var shaft := paint("""
	render_mode unshaded,blend_add,cull_disabled,depth_draw_never;
	void fragment(){
		float v=pow(max(0.,sin(UV.x*3.14159)),2.)*sin(UV.y*3.14159);
		v*=.68+.14*cos(22.*UV.x+sin(TIME*.32))+.18*sin(UV.x*45.+TIME*.21);
		ALBEDO=vec3(1.,.79,.35);
		ALPHA=.099*v*smoothstep(.0,.39,UV.y);
	}""")
	var quad := QuadMesh.new()
	# Leave a break high in the canopy along the sun's path to the nest.
	var sunlight := sun.basis.z
	var gap := center(0,1.) + sunlight*15.
	for j in 15:
		var d := radial(TAU*j/15)
		var tip := gap+d*(1.4+.67*sin(2.4*j))-Vector3.UP*.6*cos(j*2.)
		var root := gap+d*(10.+2.*sin(2.1*j))+Vector3.UP*(1.+sin(j))
		var bend := root.lerp(tip,.4)+Vector3.UP+radial(TAU*j/15+PI*.5)
		spline(fronds[j%2],[root,bend,root.lerp(tip,.78),tip],[.27,2.42,1.36,.012],.09,14)
		if j%3 == 0:
			var drop := tip-Vector3.UP*(1.1+.6*sin(j))
			stem(bark,[tip,drop],[.026,.009])
			pearl(nectar,drop,Vector3(.13,.29,.13))
	for i in [0,2,4,6,11,13,15,19]:
		var light := model(self,quad,shaft,center(i)+sunlight*8.,Vector3(3.8 if i == 0 else 4.,26,1))
		light.rotation = Vector3(-PI/2.-sun.rotation.x,PI+sun.rotation.y,0)
		light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dust := paint("""
	render_mode unshaded;
	void vertex(){
		float phase=float(INSTANCE_ID)*.33;
		VERTEX+=vec3(sin(TIME*.41+phase),.72*sin(TIME*.71+phase),cos(TIME*.47+phase))*23.;
	}
	void fragment(){ALBEDO=vec3(2.2,1.63,.5);}""")
	for i in 1000:
		pearl(dust,Vector3(rng.randf_range(-37,37),rng.randf_range(-8,14),rng.randf_range(-110,8)),Vector3.ONE*rng.randf_range(.018,.052))

func tree(p: Vector3, h: float, r: float, detail: bool) -> Vector3:
	var lean := radial(rng.randf()*TAU)
	var top := p+lean*r*1.5+Vector3.UP*h
	var mid := p-lean*r+Vector3.UP*h*.48
	var trunk := PackedVector3Array([p-Vector3.UP*36,p-Vector3.UP*9,p,mid,top])
	if detail:
		spline(bark,trunk,[r*3,r*1.4,r,r*.74,r*.3],1,14)
		# Thin climbing runners trace the twists in the older bark.
		for band in 4:
			var runner_path := PackedVector3Array()
			for k in 17:
				var t := k/16.
				var d := radial(band*1.57+t*2.1+p.x)
				var q := p.lerp(mid,t)+d*r*(1.09-.28*t+.036*sin(11.*t))
				runner_path.append(q)
				if (k+band)%3 == 0:
					var end := q+d*.46+Vector3.UP*.41
					stem(fronds[k%3],[q,q.lerp(end,.47)+d*.18,end],[.02,.15,.003],.14,6)
					pearl(nectar,q+d*.13,Vector3(.07,.16,.07))
			stem(moss,runner_path,[.052],1.,6)
		for j in 11:
			var ridge := PackedVector3Array()
			var girth := PackedFloat32Array()
			for k in 14:
				var u := (k-4.)/9.
				var d := radial(2.4*j+u*.98+.12*sin(7*u+j))
				var axis := p.lerp(mid,u*2.) if u<.5 else mid.lerp(top,2.*u-1.)
				ridge.append(axis+d*r*(.96-.58*u))
				girth.append(r*(.06+.15*absf(cos(j*1.73+u*2.))))
			stem(sunwood if j%4 == 0 else bark,ridge,girth,.73)
			if j%2 == 0:
				# Epiphytes take root in the creases between the buttresses.
				var root := ridge[5+j%3]
				var out := radial(2.4*j+.24)
				for k in 9:
					var fan := out.rotated(Vector3.UP,.31*(k-4))
					var bud := root+fan*(.5+.5*sin(k*2.31))+Vector3.UP*(.5+.42*cos(k))
					stem(fronds[k%3],[root,root.lerp(bud,.54)+out*.43,bud],[.09,.24,.015],.18,6)
				var vine := root+out*.69
				stem(bark,[root,vine,vine-Vector3.UP*2.42],[.041,.021,.008])
				for k in 11:
					var point := vine-Vector3.UP*k*.219
					var tip := point+out.rotated(Vector3.UP,sin(k*2.4))*.27-Vector3.UP*.28
					stem(canopy[1],[point,point.lerp(tip,.42)+out*.08,tip],[.01,.12,.002],.18,6)
	else:
		stem(bark,trunk,[r*3,r*1.4,r,r*.74,r*.3],1,8)
	for i in (9 if detail else 5):
		var d := radial(i*2.4+p.x)
		var reach := d*r*rng.randf_range(2.4,4.4)
		var root := p.lerp(mid,.62)+d*r*.28
		var elbow := top.lerp(mid,.33)+reach*.48
		var end := top+reach+Vector3.UP*rng.randf_range(-3,5)
		var crown := end+d*r*.4+Vector3.UP*2
		if detail:
			spline(sunwood,[root,mid+d*r*.64,elbow,end,crown],[r*.36,r*.44,r*.32,r*.2,.02])
		else:
			stem(bark,[root,mid+d*r*.64,elbow,end,crown],[r*.36,r*.44,r*.32,r*.2,.02])
		if detail:
			var tip := p+d*r*1.52-Vector3.UP*4
			spline(sunwood,[tip,p+d*r,root,mid+d*r*.75],[.025,.29*r,.4*r,.15*r])
			if i%2 == 1:
				var tail := end-Vector3.UP*rng.randf_range(4,12)
				tail.y = maxf(tail.y,data.height(Vector2(tail.x,tail.z))+2.7)
				stem(bark,[end,end.lerp(tail,.42)+d*.5,tail],[.1,.06,.023])
				pearl(gold,tail,Vector3(.28,.68,.28))
		# Coral fans spread out into two ranks of curling fingers.
		var mat: Material = canopy[(i+int(absf(p.z)))%4]
		for j in (11 if detail else 5):
			var fan := d.rotated(Vector3.UP,(j-5)*.45)
			var a := elbow.lerp(end,.52) if j%2 else end
			var tip := a+fan*r*rng.randf_range(1.2,2.6)+Vector3.UP*rng.randf_range(1.2,4.4)
			var bend := a.lerp(tip,.68)+fan*.87
			stem(mat,[a,a.lerp(bend,.52),bend,tip,tip-fan*.3+Vector3.UP*.58],[.16,r*.41,r*.52,r*.31,.02],.22,8 if detail else 5)
			if detail:
				pearl(leaves[2],tip,Vector3(.23,.37,.23))
	return mid

# A split trunk carries one great blossom over the smaller hanging fruit.
# Its crown stays high above the corridor between the two approach trees.
func high_bloom(forks: Dictionary) -> void:
	var p := Vector3(-1,34,-19)
	var up := Vector3.UP
	for root: Vector2 in [Vector2(-19,-17),Vector2(11,-20)]:
		var foot: Vector3 = forks[root]
		for j in 7:
			var d := radial(j*2.4)
			var knee := foot+up*6.+d*2.2
			var arch := p.lerp(foot,.55)+up*4.+d*2.7
			var neck := p+d*2.-up*2.6
			spline(bark if j%3 else sunwood,[foot,knee,arch,neck,p+up],[.77,1.13,1.36,1.5,.4],.83)
	for j in 37:
		var d := radial(j*2.4)
		var side := d.cross(up)
		var outer := j%2 == 0
		var span := (30. if outer else 18.)+3.*sin(j*1.78)
		var height := (8. if outer else 18.)+2.7*sin(j*.96)
		var tip := p+d*span+side*4.+up*height
		var mid := p+d*span*.67+up*(height*.32)
		var bend := tip-d*3.-up*4.
		spline(bloom[0 if outer else 1],[p,p+d*6.-up,mid,bend,tip],
			[1.1,3.6,5.9,3.21,.025],.18,14)
		if outer:
			var drop := mid-up*(9.+3.6*sin(j*1.71))
			spline(sunwood,[mid,mid-up*4.+side,drop],[.21,.09,.037],1,6)
			pearl(nectar,drop,Vector3(.65,1.78,.65))
	for j in 19:
		var d := radial(j*2.4)
		var tip := p+d*(8.+5.*sin(5.*j))+up*(27.+4.*sin(j*1.41))
		var hook := tip+d*1.86-up*1.13
		spline(sunwood,[p,p+d*2.+up*12.,tip,hook],[.7,.45,.22,.11])
		pearl(gold,hook,Vector3(1.63,2.37,1.63))
	flush(false)

func landscape() -> void:
	rng.seed = 27743
	sphere.radial_segments = 9
	sphere.rings = 4
	hoop.inner_radius = .92
	hoop.outer_radius = 1.
	petal_materials()
	daylight()
	# Keep the established tree silhouettes independent of atmospheric effects.
	rng.state = -4933083631456321375
	leviathan()
	var forks := {}
	for p: Vector2 in [Vector2(-8,9),Vector2(9,10),Vector2(-20,-12),Vector2(19,-5),Vector2(-19,-17),Vector2(11,-20),Vector2(-1,-37),Vector2(6,-42),Vector2(-30,-53),Vector2(27,-56),Vector2(-25,-63),Vector2(17,-79),Vector2(-16,-92),Vector2(8,-106),Vector2(37,-90)]:
		forks[p] = tree(at(p),rng.randf_range(10,20),rng.randf_range(1.45,2.5),true)
	pendant(Vector3(-1.1,11,-19),1.,[forks[Vector2(-19,-17)],forks[Vector2(11,-20)]])
	pendant(Vector3(6,13,-56),1.32,[forks[Vector2(-25,-63)],forks[Vector2(27,-56)]])
	pendant(Vector3(-17,9,-82),.83,[forks[Vector2(-25,-63)],forks[Vector2(-16,-92)]])
	flush()
	high_bloom(forks)
	for i in 66:
		var p := Vector3((1 if i%2 else -1)*rng.randf_range(39,87),-6,rng.randf_range(-150,35))
		if i%4 == 0:
			p = Vector3(rng.randf_range(-50,50),-8,25 if i%8 else -137)
			if p.z > 0:
				p.x = (-1. if p.x < 0 else 1.)*(39.+absf(p.x)*.6)
		tree(p,rng.randf_range(10,44),rng.randf_range(2,5),false)
	flush(false)
	skin = ShaderMaterial.new()
	skin.shader = preload("res://grove_leafbed.gdshader")
	skin.set_shader_parameter("grain",grain)
	for i in Grove.CENTERS.size():
		crown_floor(i)
	flush(false)
	for edge in Grove.LINKS:
		runner(edge)
	mechanism()
	flush()

func surface_vertex(st: SurfaceTool,p: Vector2,y: float) -> void:
	var dx := Vector2(.05,0)
	var dz := Vector2(0,.05)
	st.set_normal(Vector3(data.height(p-dx)-data.height(p+dx),.1,data.height(p-dz)-data.height(p+dz)).normalized())
	st.add_vertex(at(p,y))

func crown_floor(index: int) -> void:
	var c: Vector2 = Grove.CENTERS[index]
	var r: float = Grove.RADII[index]+.34
	# On the steep descent the downhill rim can be several metres
	# below the centre. Sink the buttresses as well as the central bole.
	var drop := 1.9 if index in [15,18,19,20] else 0.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var border := PackedVector3Array()
	for j in 65:
		var a := TAU*j/64
		var d := Vector2.from_angle(a)
		var radius := r+.18*sin(8*a)
		var lip := at(c+d*radius)
		if index == 0 and data.approach and lip.z > 0.:
			# Tuck the raised rim under the landing. The isolated shore
			# keeps its uninterrupted border.
			lip.y -= .19*(1.-smoothstep(3.7,4.6,absf(lip.x)))
		border.append(lip)
		for k in 13:
			st.set_uv(d*radius*k/12)
			surface_vertex(st,c+d*radius*k/12,0.)
			if j and k:
				var n := j*13+k
				for t in [n-14,n-13,n,n-14,n,n-1]:
					st.add_index(t)
		if j%4 == 0:
			var start := at(c+d*.68,-.22)
			stem(moss,[start,at(c+d*r*.4,-.84-drop*.42),at(c+d*r*.76,-.96-drop*.48),border[-1]-Vector3.UP*.24],[.05,1.35,1.64,.3],.27)
			var vein := PackedVector3Array()
			for k in range(2,13):
				vein.append(at(c+d*radius*k/12,.008))
			stem(moss,vein,[.001,.016,.021,.026,.03,.031,.03,.029,.026,.02,.005],.32,5)
		if j%3 == 0:
			var p := c+d*(r-.43)
			var clear := true
			for edge in Grove.LINKS:
				if index in edge and p.distance_to(Geometry2D.get_closest_point_to_segment(p,Grove.CENTERS[edge[0]],Grove.CENTERS[edge[1]])) < Grove.WIDTH+.32:
					clear = false
			if clear and not (index == Grove.COVE and d.y < -.48):
				# Keep the sightline from the perches and lenses to the gauges clear.
				var h := rng.randf_range(.38,1.45)
				if index == 0 and (d.y > .82 or d.x > .42):
					h = .14
				if index in [5,15] and d.x > 0.:
					h *= .29
				if index == 21 and d.y < 0. and d.x < 0.:
					h *= .2
				if index == 0 and data.approach and p.y > 4. and absf(p.x) < 4.5:
					# Replant each tuft beside the rail so the remaining
					# trees use exactly the same random sequence.
					var side := -1. if p.x < 0. else 1.
					p = Vector2(side*(4.5+.12*absf(p.x)),p.y-.9)
					h *= .7
				tuft(at(p,-.08),h*.46 if index in [9,12] and d.y < 0. else h)
	model(self,st.commit(),skin,Vector3.ZERO)
	stem(rim,border,[.105])
	var p := center(index)
	stem(bark,[p-Vector3.UP*33,p-Vector3.UP*9,p-Vector3.UP*(3.+drop),p-Vector3.UP*(1.73+drop)],[r*.75,r*.34,r*.5,r*.68],1,14)
	for j in 8:
		var d := radial(TAU*j/8)
		var tip := border[j*8]-Vector3.UP*(.29+drop*.24)
		spline(bark,[p-Vector3.UP*14,p+d*r*.36-Vector3.UP*(4.+drop),tip-d*.87-Vector3.UP*1.02,tip],
			[.18,1.05,.65,.03],.65,7)
		if index < 6:
			# The hanging roots stop below the walking surface.
			for k in 3:
				var root := border[j*8+k]-Vector3.UP*.09
				var reach := 1.7+.78*k+sin(k+j*2.1)
				var end := root-Vector3.UP*reach-d*.41
				spline(moss,[root,root+d*.26-Vector3.UP*.53,end],[.078,.044,.009],1,6)
				pearl(pollen_tip,end,Vector3(.07,.23,.07))
	if index == Grove.COVE:
		return
	var collar := PackedVector3Array()
	for j in 49:
		collar.append(at(c+Vector2.from_angle(TAU*j/48)*1.08,.042))
	stem(brass,collar,[.046])
	for j in range(0,48,3):
		pearl(nectar,collar[j]+Vector3.UP*.038,Vector3(.037,.03,.037))

func tuft(p: Vector3,h: float) -> void:
	for j in 8:
		var d := radial(j*2.4)*rng.randf_range(.35,1.1)*h
		var up := Vector3.UP*h*rng.randf_range(.55,1.35)
		var end := p+d+up
		stem(fronds[j%3],[p,p+.48*up+d*.13,p+.84*up+d*.5,end],[.04,.18*h,.14*h,.002],.16,7)
		if j%3 == 0:
			var side := d.cross(Vector3.UP).normalized()
			for k in 7:
				var t := .14+.096*k
				var base := p+up*t+d*t*t
				var tip := base+(side*(-1 if k%2 else 1)*.44*h+.33*d+.16*up)*(1.-.7*t)
				stem(fronds[(j+k)%3],[base,base.lerp(tip,.57)+up*.082,tip],[.01,.091*h,.002],.14,5)
		if j%4 == 0:
			pearl(pollen_tip,end,Vector3(.12,.26,.12)*h)

func runner(edge: Array) -> void:
	var a: Vector2 = Grove.CENTERS[edge[0]]
	var b: Vector2 = Grove.CENTERS[edge[1]]
	var direction := a.direction_to(b)
	var side := Vector2(-direction.y,direction.x)
	# Tuck each end under the lip. No exposed ribs across the crown.
	a += direction*(Grove.RADII[edge[0]]-.5)
	b -= direction*(Grove.RADII[edge[1]]-.5)
	var parent := Node3D.new()
	add_child(parent)
	runners.append(parent)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	var under := PackedVector3Array()
	for j in 37:
		var p := a.lerp(b,j/36.)
		var w := Grove.WIDTH+.18+.09*sin(j*.87)
		left.append(at(p-side*w,-.024))
		right.append(at(p+side*w,-.024))
		under.append(at(p,-1.91 if p.y < -84. else -1.09))
		for k in 7:
			st.set_uv(Vector2(a.distance_to(p),0))
			st.set_uv2(Vector2(w*(k/3.-1.),1))
			surface_vertex(st,p+side*w*(k/3.-1.),-.032)
			if j and k:
				var n := j*7+k
				for t in [n-8,n-1,n,n-8,n,n-7]:
					st.add_index(t)
	model(parent,st.commit(),skin,Vector3.ZERO)
	var old := meshes
	var old_counts := counts
	counts = {}
	meshes = {}
	stem(moss,under,[1.91],.4,12)
	stem(rim,left,[.078])
	stem(rim,right,[.078])
	for mat: Material in meshes:
		model(parent,meshes[mat].commit(),mat,Vector3.ZERO)
	meshes = old
	counts = old_counts
	parent.visible = data.grown(edge)

# A shaded calyx, curling inner petals and pollen on fine filaments.
func petal_materials() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 484
	noise.frequency = .026
	noise.fractal_octaves = 5
	grain.noise = noise
	grain.seamless = true
	for leaf in leaves+[wine]:
		petals.append(silk(leaf.albedo_color,0.,.6))
		canopy.append(silk(leaf.albedo_color,.32,2.))
	for tint in ["f43728","ff9727"]:
		bloom.append(silk(Color(tint),.78,1.,true))
	for tint in ["f43a37","b3173b","246457"]:
		rosette.append(silk(Color(tint),0.,1.,true))
	for tint in ["0a635a","5ead51","119479"]:
		fronds.append(silk(Color(tint),.091,1.))

func silk(tint: Color, wind: float, size: float, velvet := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	if velvet:
		mat.shader = preload("res://grove_corolla.gdshader")
	else:
		mat.shader = preload("res://grove_silk.gdshader")
		mat.set_shader_parameter("scale",size)
	mat.set_shader_parameter("tint",tint)
	mat.set_shader_parameter("wind",wind)
	mat.set_shader_parameter("grain",grain)
	return mat

# Tangent-continuous centreline and girth for petals that roll back on themselves.
func spline(mat: Material, path: PackedVector3Array, widths: PackedFloat32Array, flat := 1., sides := 9) -> void:
	var curve := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in path.size()-1:
		var prev := maxi(0,i-1)
		var last := mini(path.size()-1,i+2)
		for j in 3:
			var t := j/3.
			curve.append(path[i].cubic_interpolate(path[i+1],path[prev],path[last],t))
			radii.append(maxf(.002,cubic_interpolate(widths[i],widths[i+1],widths[prev],widths[last],t)))
	curve.append(path[-1])
	radii.append(widths[-1])
	stem(mat,curve,radii,flat,sides)

# The orchard's hanging fruit. Two spiral bracts curl back from a crown of tassels.
func pendant(p: Vector3, size: float, anchors: PackedVector3Array) -> void:
	var up := Vector3.UP*size
	for j in 25:
		var d := radial(j*2.4)*size
		var curl := d.cross(up).normalized()*size
		var rim_size := size*(1. if j%2 else .67)
		var lip := p+d*(4.9 if j%2 else 2.88)-up*(1.64+sin(j*3.33))
		spline(canopy[j%4],[p+up*3.,p+.97*d+up,p+2.*d-.72*up,lip,lip+curl*.84+up*1.34],
			[.15*size,.68*rim_size,1.26*rim_size,.92*rim_size,.01],.13,12)
		var base := p+d*.94
		var tip := p+d*(1.+.27*sin(j*1.2))-up*(3.8+1.54*sin(j*2.35))
		stem(brass,[base,base.lerp(tip,.62)+curl*.32,tip],[.052,.024,.012])
		pearl(nectar if j%3 else milk,tip,Vector3(.13,.55,.13)*size)
	# Return to forks in the existing trees, clear of the walkable crowns.
	for anchor in anchors:
		var reach := Vector3(anchor.x-p.x,0.,anchor.z-p.z)
		spline(sunwood,[p+up,p+up*3.5+reach*.09,p+up*5.+reach*.48,p+reach*.87+up*2.,anchor],
			[.47,1.2,.82,1.04,.71],.91,12)
	var lamp := OmniLight3D.new()
	lamp.position = p-up*3.6
	lamp.light_color = Color("ff9647")
	lamp.light_energy = 3.7
	lamp.omni_range = 9.*size
	add_child(lamp)

func flower(i: int) -> void:
	var p := center(i)
	var petal := rosette[0] if i == 0 else petals[i%4]
	var inner := rosette[1] if i == 0 else petals[4]
	var size := 1. if i == 0 else .8
	for j in 12:
		var d := radial(TAU*j/12+i)
		var foot := at(Grove.CENTERS[i]+Vector2(d.x,d.z)*.96,.036)
		if i == 0:
			for k in 3:
				var fan := d.rotated(Vector3.UP,(k-1)*.167)
				var end := at(Vector2(fan.x,fan.z)*(1.04+.25*sin(j*2.4+k)),.07+.042*cos(j))
				var knuckle := at(Vector2(fan.x,fan.z)*.73,.17)
				spline(rosette[2],[p,knuckle,end],[.086,.14,.002],.16)
				if k == 1:
					pearl(nectar,knuckle+Vector3.UP*.039,Vector3.ONE*.039)
		spline(moss,[p-Vector3.UP*.26,p+d*.47+Vector3.UP*.08,foot],[.28,.22,.015],.55,7)
		stem(rim,[p+d*.36+Vector3.UP*.16,foot],[.027,.005])
		var h := (.54+.22*cos(3.1*j))*size
		if i == 0:
			h += .097*sin(2.4*j)
		var tip := p+d*size+Vector3.UP*h
		var bend := p+d*size*.63+Vector3.UP*.19
		var lip := tip-d*.22+Vector3.UP*.035
		if i == 0:
			lip += d.cross(Vector3.UP)*.135
		spline(inner if j%2 else petal,[p,bend,lip,tip,tip+d*.17-Vector3.UP*.18],[.09,.3,.21,.125,.004],.28,14)
		stem(nectar,[bend+Vector3.UP*.08,lip+Vector3.UP*.06,tip+Vector3.UP*.024],[.008,.018,.003],1,5)
		var base := p+d*.28+Vector3.UP*.12
		var end := p+d*(.62+.09*cos(3.1*j))+Vector3.UP*(.93-h*.54)
		var waist := p+d*.59+Vector3.UP*.35
		var crest := end+Vector3.UP*.16-d*.065
		if i == 0:
			crest += d.cross(Vector3.UP)*.161+Vector3.UP*.067*sin(j)
		spline(petal if j%2 else inner,[base,waist,end,crest],[.13,.236,.15,.003],.35,14)
		if i == 0:
			for k in 3:
				var filament := d.rotated(Vector3.UP,(k-1)*.14)
				var curl := p+filament*(.81+.14*cos(j+k))+Vector3.UP*(.74+.16*sin(j*2.4+k))
				spline(brass,[base,base+filament*.21+Vector3.UP*.38,curl],[.021,.012,.004],1.,6)
				pearl(nectar,curl,Vector3(.033,.082,.033))
		if j%2:
			var pollen := tip+Vector3.UP*.26-d*.11
			stem(brass,[base,lip-d*.07,pollen],[.022,.017,.009])
			pearl(gold,pollen,Vector3(.06,.11,.06))
	if i in [1,2,3,4]:
		var stalk := p+Vector3.UP*1.24
		stem(moss,[p,p+Vector3.UP*.84,stalk],[.31,.105,.045])
		for j in 6:
			var d := radial(TAU*j/6)
			var neck := p+d*.09+Vector3.UP*.84
			stem(brass,[neck,stalk+d*.042,stalk+d*.18+Vector3.UP*.042],[.017,.024,.004])
		for j in Grove.BEATS[i-1]:
			var bead: Vector3 = stalk+Vector3.UP*(j*.255)
			pearl(nectar,bead,Vector3(.26,.22,.26))
			arc(brass,bead,.137,.012,.24)
			pearl(milk,bead+Vector3(.05,.044,.094),Vector3.ONE*.05)

func mechanism() -> void:
	var p := center(20)
	for i in 5:
		arc(brass if i%2 == 0 else ice,p+Vector3.UP*(.13-i*1.7),4.8+i*2.1,.18 if i%2 == 0 else .055)
	var axis := p+Vector3(0,6,-11)
	for i in 4:
		arc(hull,axis,4+i*1.6,.67,PI/2)
		arc(gold if i else ice,axis+Vector3.BACK*.68,4+i*1.6,.065,PI/2)
	for i in 40:
		var a := TAU*i/40
		var d := Vector3(sin(a),cos(a),0)
		var len := 4.1 if i%5 == 0 else 2.
		stem(brass,[axis+d*7,axis+d*9,axis+d*(9+len)],[.22,.65,.04])
		pearl(ice,axis+d*8+Vector3.BACK,Vector3.ONE*.23)
	for s in [-1,1]:
		for j in 5:
			var v := Vector3(s*(10+j*1.9),0,-9+j*3)
			stem(hull,[p+v-Vector3.UP*24,p+v,p+v*.8+Vector3.UP*11,p+v*.32+Vector3.UP*18],[2.,1.2,.88,.07],1,10)
	var light := OmniLight3D.new()
	light.position = p+Vector3(0,3,-4)
	light.light_color = Color("54f9ed")
	light.light_energy = 5.
	light.omni_range = 14
	add_child(light)

# Far beneath the crowns the host's back rises and falls in long waves.
func leviathan() -> void:
	var membrane := PlaneMesh.new()
	membrane.size = Vector2(250,290)
	membrane.subdivide_width = 92
	membrane.subdivide_depth = 108
	var tissue := paint("""
	varying vec2 p;
	void vertex(){
		p=VERTEX.xz;
		VERTEX.y+=1.3*sin(p.y*.21+TIME*.85)+2.*cos(p.x*.16)-.002*p.x*p.x;
	}
	void fragment(){
		float vein=sin(p.x*.71+sin(p.y*.4)+.2*sin(p.y*1.3+p.x));
		float pulse=pow(.5+.5*sin(p.y*.21+TIME*.85),9.);
		float thread=pow(abs(vein),23.);
		ALBEDO=mix(vec3(.033,.021,.084),vec3(.2,.061,.089),thread);
		EMISSION=vec3(.88,.14,.065)*thread*(.22+pulse);
	}""")
	model(self,membrane,tissue,Vector3(0,-22,-50))
	for side in [-1,1]:
		for j in 11:
			var x: float = side*(32.+sin(j*.7)*5.)
			var z := 9.-j*12
			# Flare the ribs around the outer crowns and the descending path.
			if z < -75:
				x += side*14.
			var path := PackedVector3Array()
			var sizes := PackedFloat32Array()
			for k in 19:
				var t := k/18.
				path.append(Vector3(x*(.24+.97*sin(t*2.3)),-26+37*t,z+5*t*t))
				sizes.append(.06+2.6*(1.-t))
			stem(leaves[2],path,sizes,.69,8)
