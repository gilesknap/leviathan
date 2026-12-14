extends Node3D

const Patina = preload("res://patina.gd")

# The choir of tides. All positions are local to the causeway.
var rng := RandomNumberGenerator.new()
var blocks := BoxMesh.new()
var bead := SphereMesh.new()
var batches := {}
var sweeps := {}
var counts := {}
var skin: ShaderMaterial
var fringe: ShaderMaterial
var lantern_bell := Node3D.new()
var lifted := false
var heart := Node3D.new()
var pulse: OmniLight3D
var elapsed := 0.0
var backdrop := false
var world: WorldEnvironment
var env := Environment.new()
var key := DirectionalLight3D.new()
var slate := finish("153142", 0.36)
var tile := finish("39616b", 0.22)
var jade := finish("31535e", 0.24)
var brass := finish("c38853", 0.56)
var ivory := finish("f3cf99", 0.17)
var amber := finish("ffac58", 0.12, 3.4)
var mint := finish("55ffec", 0.1, 2.6)
var lilac := finish("b999ff", 0.1, 2.7)
var rose := finish("ff526a", 0.1, 3.5)
var wall := finish("211d3c", 0.05)
var frond := finish("28b697", 0.12, .23)
var garnet := finish("8e2837",.13,.14)
var scarlet := finish("ef5845", 0.12, .27)
var fin := finish("166478", 0.2)
var bone: ShaderMaterial
var nerve: ShaderMaterial
var silk: ShaderMaterial
var rays: ShaderMaterial
var pollen: ShaderMaterial
var flame: ShaderMaterial

func finish(hex: String, metal: float, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.metallic = metal
	m.roughness = 0.48
	if glow == 0 and metal > 0:
		Patina.apply(m, Patina.BRONZE if metal >= .5 else Patina.CERAMIC)
	if glow > 0:
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = glow
	return m

func paint(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = "shader_type spatial;\n" + code
	return m

func _ready() -> void:
	rng.seed = 318121
	bead.radial_segments = 12
	bead.rings = 6
	atmosphere()
	if backdrop:
		add_child(lantern_bell)
		vault()
		sanctum()
		flush()
		recede()
		return
	causeway()
	vault()
	choir()
	sanctum()
	jaw()
	lantern()
	flush()

# Keep the batched vault and beating heart visible from the far shore.
# There are no local spot shadows or moving puzzle props at this distance.
func recede() -> void:
	backdrop = true
	for child in get_children():
		if child is Light3D and child != pulse:
			child.queue_free()

func flush() -> void:
	for mesh: Mesh in batches:
		for mat: Material in batches[mesh]:
			var items: Array = batches[mesh][mat]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = items.size()
			for i in items.size():
				mm.set_instance_transform(i, items[i])
			var node := MultiMeshInstance3D.new()
			node.multimesh = mm
			node.material_override = mat
			if mat in [rays, pollen, mint, lilac, amber, rose]:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node)
	for mat: Material in sweeps:
		var st: SurfaceTool = sweeps[mat]
		var node := MeshInstance3D.new()
		node.mesh = st.commit()
		node.material_override = mat
		if mat in [nerve, silk, mint, lilac, amber, rose, flame]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mat in [skin,fringe]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lantern_bell.add_child(node)
		elif mat == flame:
			heart.add_child(node)
		else:
			add_child(node)
	batches.clear()
	sweeps.clear()
	counts.clear()

func _process(delta: float) -> void:
	elapsed += delta
	var rise := 3. if lifted else 0.
	lantern_bell.position.y = move_toward(lantern_bell.position.y,7.74+rise+.27*sin(elapsed*.77),delta*1.45)
	lantern_bell.rotation.y = elapsed*.095
	lantern_bell.rotation.z = .089*sin(elapsed*.74)
	var beat := pow(maxf(0.0, cos(elapsed*2.65)), 5.0)
	heart.scale = Vector3.ONE * (1.0 + 0.085*beat)
	heart.position.y = 9.0 + 0.45*sin(elapsed*0.76)
	pulse.light_energy = 6.0 + 5.0*beat

func piece(mesh: Mesh, mat: Material, p: Vector3, size: Vector3, rot := Basis.IDENTITY) -> void:
	if not batches.has(mesh):
		batches[mesh] = {}
	if not batches[mesh].has(mat):
		batches[mesh][mat] = []
	batches[mesh][mat].append(Transform3D(rot.scaled_local(size), p))

# Parallel transport keeps curved, flattened cross sections from flipping.
func tube(mat: Material, path: PackedVector3Array, widths: PackedFloat32Array, depth := 1.0, sides := 8, tint := Color.WHITE) -> void:
	if not sweeps.has(mat):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		sweeps[mat] = tool
		counts[mat] = 0
	var st: SurfaceTool = sweeps[mat]
	var ref := Vector3.BACK
	if absf((path[1]-path[0]).normalized().z) > 0.95:
		ref = Vector3.UP
	for i in path.size():
		var tangent := (path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]).normalized()
		var u := tangent.cross(ref).normalized()
		ref = u.cross(tangent)
		var base: int = counts[mat]
		counts[mat] += sides
		for j in sides:
			var a := TAU*j/sides
			st.set_color(tint)
			st.set_normal((u*cos(a)+ref*sin(a)/depth).normalized())
			st.add_vertex(path[i]+widths[mini(i,widths.size()-1)]*(u*cos(a)+ref*sin(a)*depth))
			if i > 0:
				var k := (j+1)%sides
				for n: int in [j-sides,k-sides,j,k-sides,k,j]:
					st.add_index(base+n)

func ring(mat: Material, p: Vector3, r: float, width: float, horizontal := false, tilt := 0.0) -> void:
	var path := PackedVector3Array()
	for i in 97:
		var a := TAU*i/96
		var d := Vector3(cos(a),sin(a),0).rotated(Vector3.UP,tilt)
		if horizontal:
			d = Vector3(cos(a),0,sin(a))
		path.append(p+r*d)
	tube(mat,path,[width],0.24 if horizontal else 1.0)

func lamp(p: Vector3, color: String, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = p
	light.light_color = Color(color)
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 1.4
	add_child(light)
	return light

func atmosphere() -> void:
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("111632")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("95c5e3")
	env.ambient_light_energy = 0.42
	env.fog_enabled = true
	env.fog_density = 0.009
	env.fog_light_color = Color("284975")
	env.fog_height = -6.0
	env.fog_height_density = 0.14
	env.ssao_enabled = true
	env.ssao_radius = .89
	env.ssao_intensity = 1.65
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.86
	if not backdrop:
		if not world:
			world = WorldEnvironment.new()
			add_child(world)
		world.environment = env
	key.rotation_degrees = Vector3(-53, -38, 0)
	key.light_color = Color("a4e7ff")
	key.light_energy = 0.88
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 48
	add_child(key)
	var pool := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(320,420)
	plane.subdivide_depth = 42
	pool.mesh = plane
	pool.position = Vector3(0,-10,-112)
	pool.material_override = paint("""
	render_mode unshaded;
	varying vec3 pos;
	void vertex(){
		pos=VERTEX;
		pos.z-=64.;
		VERTEX.y-=32.*smoothstep(15.,70.,-VERTEX.z);
	}
	void fragment(){
		vec2 p=pos.xz;
		float t=TIME*.52;
		float a=sin(p.x*1.9+sin(p.y*2.+t)+t);
		float b=sin(p.y*5.+a*2.-t);
		float f=sin(p.y*15.+b*3.+a+t);
		float w=.28*a+.42*b+.3*f;
		float ribbon=abs(sin(.185*p.x+sin(p.y*.28+t)*.4+.26*w));
		vec3 c=mix(vec3(.003,.018,.052),vec3(.01,.4,.49),pow(1.-ribbon,3.));
		c+=vec3(.08,1.,.91)*smoothstep(.56,.95,w)*(1.-ribbon);
		c+=vec3(1.,.22,.08)*exp(-abs(p.x+w*3.)*.5)*smoothstep(24.,55.,-p.y)*(.65+w);
		ALBEDO=c;
	}""")
	add_child(pool)
	var breath := """
	void vertex(){
		float h=smoothstep(1.,27.,VERTEX.y);
		VERTEX.x+=h*1.35*sin(TIME*.44+VERTEX.z*.15);
		VERTEX.y+=h*.85*cos(TIME*.5+VERTEX.x*.13);
	}"""
	bone = paint(breath + """
	void fragment(){
		float rim=pow(1.-max(0.,dot(NORMAL,VIEW)),3.);
		ALBEDO=vec3(.48,.32,.31);
		ROUGHNESS=.36;
		EMISSION=vec3(.025,.16,.21)*rim;
	}""")
	nerve = paint(breath + """
	void fragment(){EMISSION=COLOR.rgb*(1.5+1.25*sin(TIME*1.7+VERTEX.y*.45));}""")
	rays = paint("""
	render_mode unshaded,blend_add,depth_draw_never;
	varying vec3 local;
	void vertex(){local=VERTEX;}
	void fragment(){
		float d=max(0.,dot(NORMAL,VIEW));
		ALBEDO=vec3(.23,.79,1.)*(.6+.19*sin(TIME+local.y*6.));
		ALPHA=.26*d*d*smoothstep(-.5,.12,local.y);
	}""")
	pollen = paint("""
	render_mode unshaded;
	void vertex(){
		float s=MODEL_MATRIX[3].z;
		VERTEX+=vec3(sin(s+TIME*.4),sin(TIME*.56+s*3.),0.)*28.;
	}
	void fragment(){ALBEDO=vec3(.68,2.,1.8);}""")

func causeway() -> void:
	for i in 3:
		var z := -3.0-32*i
		var glow: Material = [mint,lilac,amber][i]
		var light: String = ["ffce88","957aff","ffac58"][i]
		# Local shafts cast actor shadows even below the closed canopy.
		var shaft := SpotLight3D.new()
		shaft.position = Vector3(-5,12,z+4)
		shaft.look_at_from_position(shaft.position,Vector3(0,0,z),Vector3.UP)
		shaft.light_color = Color(light)
		shaft.light_energy = 6.0
		shaft.spot_range = 27
		shaft.spot_angle = 43
		shaft.spot_attenuation = 1.2
		shaft.shadow_enabled = true
		add_child(shaft)
		lamp(Vector3(-4,6,z+2),light,2.8,18)
		if i == 0:
			lamp(Vector3(-5,2.85,2),"ffb369",4.2,10)
			lamp(Vector3(5,2.85,2),"ffe2a3",3.7,10)
			lamp(Vector3(0,3,-9.5),"ff9749",2.95,12)
			lamp(Vector3(0,1.2,-15.7),"ffc26a",1.93,8)
			lamp(Vector3(-2,1.1,-21.6),"54ebcf",.98,8)
		lamp(Vector3(0,4.75,-10),"ff8b4f",1.6,9)
		lamp(Vector3(7,3,z-5),["46ffef","529aff","ff7f65"][i],2.5,14)
		lamp(Vector3(0,4,z-15),light,1.55,13)
		var length := 10 if i == 2 else 12
		paving(20,20,z,glow)
		paving(6,length,z-10-length*0.5,glow)
		var center := Vector3(0,-0.014,z)
		for r: float in [6.82,7.04,7.65,8.98]:
			ring(brass,center,r,0.055,true)
		ring(glow,center,7.34,0.03,true)
		for j in 48:
			var angle := TAU*j/48
			var rot := Basis(Vector3.UP,angle)
			var long_tick := j%4 == 0
			piece(blocks,ivory if long_tick else brass,center+rot.z*8.28,Vector3(0.075,0.016,1.08 if long_tick else 0.32),rot)
			if long_tick:
				piece(blocks,glow,center+rot.z*6.38,Vector3(.31,.022,.31),Basis(Vector3.UP,angle+PI/4))
		for s: int in [-1,1]:
			for end: int in [-1,1]:
				var p := Vector3(s*6.5,-0.105,z+end*9.82)
				piece(blocks,brass,p,Vector3(7,.21,.36))
				piece(blocks,glow,p+Vector3(0,-.24,0),Vector3(6.9,.075,.37))
				# Cantilevered stone roots fold underneath each corner.
				var q := Vector3(s*9,-.76,z+end*9)
				tube(slate,[q,q+Vector3(-s,-2,-end),q+Vector3(-s*4,-4,-end*4),Vector3(0,-9,z)],[1.05,1.4,1.7,2.0])

func paving(width: int, length: int, z: float, glow: Material) -> void:
	piece(blocks,slate,Vector3(0,-.56,z),Vector3(width,1,length))
	for row in range(0,length,2):
		for col in range(0,width,2):
			var p := Vector3(col-width*.5+1,-.113,z+row-length*.5+1)
			piece(blocks,tile if rng.randf()>.48 else jade,p,Vector3(1.976,.19,1.976))
	for s: int in [-1,1]:
		var x := s*(width*.5-.18)
		piece(blocks,brass,Vector3(x,-.145,z),Vector3(.36,.29,length))
		piece(blocks,glow,Vector3(x+s*.165,-.38,z),Vector3(.04,.087,length))
		piece(blocks,brass,Vector3(x-s*.47,-.058,z),Vector3(.08,.11,length))
		for row in range(0,length,2):
			var p := Vector3(x-s*.3,-.042,z+row-length*.5+1)
			piece(blocks,glow,p,Vector3(.13,.082,1.72))
			piece(blocks,ivory,p+Vector3(s*.29,0,0),Vector3(.18,.083,.18),Basis(Vector3.UP,PI/4))

func vault() -> void:
	# A second, darker arcade far beyond the ribs gives the nave depth.
	for s: int in [-1,1]:
		for j in 22:
			var z := 19.0-6.5*j
			var x := s*rng.randf_range(36,43)
			piece(bead,wall,Vector3(x,11,z),Vector3(19,77,17),Basis(Vector3.FORWARD,s*.22))
			piece(bead,wall,Vector3(s*16,39,z),Vector3(52,18,21),Basis(Vector3.FORWARD,-s*.27))
			for k in 3:
				var y := rng.randf_range(-1,17)
				var p := Vector3(s*rng.randf_range(23,30),y,z+k*2)
				piece(blocks,slate,p-Vector3.UP*14,Vector3(1.78,28,1.8))
				piece(blocks,brass,p,Vector3(1.9,.42,1.95))
				piece(blocks,lilac if j%3==0 else mint,p-Vector3(s*.9,4,0),Vector3(.05,6,.125))
		for j in 15:
			var z := 14.0-j*8.1+s*1.3-6.5*floorf(j/5.)
			var span := 18.0+2.8*cos(j*1.34)
			var high := 25.0+3.6*sin(j*.85)
			var path := PackedVector3Array()
			var edge := PackedVector3Array()
			var widths := PackedFloat32Array()
			var tint := Color("42ecdf") if z > -22 else (Color("a771ff") if z > -55 else Color("ff9065"))
			for k in 33:
				var t := k/32.0
				var a := lerpf(-.82,1.68,t)
				var p := Vector3(s*(span*cos(a)+1.8),3+high*sin(a),z-5.6*t+2.4*sin(PI*t))
				var w := 2.25*pow(1.0-t,.62)+.08
				path.append(p)
				widths.append(w)
				edge.append(p-w*Vector3(s*cos(a),sin(a),-.23))
			tube(bone,path,widths,1.39,14)
			tube(nerve,edge,[.098],1.0,6,tint)
			# The branching tines lean into the nave above the player's head.
			for k in range(12,25,4):
				var p := path[k]
				var tip := p+Vector3(-s*7,3,-6)
				tube(bone,[p,p+Vector3(-s*2,.6,-2.5),tip-Vector3(0,1,1),tip],[1.22,.85,.36,.035],.55)
			if j%2 == 1:
				lamp(Vector3(s*12,9,z),tint.to_html(false),4.2,19)
			organ_pipe(s,z,12.9 if j%3 else 15.0)
		for j in 23:
			var p := Vector3(s*rng.randf_range(12,24),-11,rng.randf_range(-109,10))
			garden(p,s)
	for z: int in [24,-128]:
		for i in range(-5,6):
			if z < 0 and absi(i)<3:
				continue
			piece(bead,wall,Vector3(i*7,8,z),Vector3(16,67,18))
	# Shafts break through the upper membrane in small, uneven groups.
	for j in 11:
		var side := 1 if j%2 else -1
		var origin := Vector3(side*rng.randf_range(7,16),14,7-j*10)
		for k in 5:
			var w := 5.8 if k == 0 else rng.randf_range(.22,1.6)
			var p := origin+Vector3(rng.randf_range(-4,4),0,rng.randf_range(-2,2))
			piece(bead,rays,p,Vector3(w,49,w),Basis(Vector3.FORWARD,side*.32))
	for j in 1650:
		var p := Vector3(rng.randf_range(-23,23),rng.randf_range(-7,24),rng.randf_range(-108,12))
		if absf(p.x)<11 and p.y<6 and p.y> -2:
			continue
		piece(bead,pollen,p,Vector3.ONE*rng.randf_range(.025,.092))

func organ_pipe(s: int, z: float, x: float) -> void:
	var h := rng.randf_range(6,15)
	for i in range(-1,2):
		var y := h-absf(i)*3.6
		var p := Vector3(s*(x+absf(i)*.46),y,z+1.43*i)
		var rot := Basis(Vector3.UP,PI*.25)
		piece(blocks,slate,p-Vector3.UP*(y+12)*.5,Vector3(1.56,y+12,1.56),rot)
		for offset: float in [0.0, .55, 3.7]:
			piece(blocks,brass,p-Vector3.UP*offset,Vector3(1.71,.2,1.71),rot)
		piece(blocks,amber,p-Vector3(s*1.1,2.1,0),Vector3(.09,2.55,.09),rot)
		piece(bead,ivory,p,Vector3(1,2.5,1))
		if i==0:
			for j in 4:
				var start := p+Vector3(-s*.92,-.55,rng.randf_range(-1,1))
				garland(start,s,rng.randf_range(3,9))
			var q := p+Vector3.UP*1.46
			ring(brass,q,1.38,.085)
			piece(bead,amber,q,Vector3(.52,.88,.52))

# Trailing fronds favour the warmest, inward-facing side of the organ pipes.
func garland(start: Vector3, s: int, length: float) -> void:
	var path := PackedVector3Array()
	var phase := rng.randf_range(0,TAU)
	for j in 17:
		var t := j/16.0
		var p := start+Vector3(-s*(.42+.35*sin(phase+t*6)), -length*t, .61*cos(t*5+phase))
		path.append(p)
		var side := 1 if j%2 else -1
		var span := rng.randf_range(.6,1.7)*(1.1-t*.69)
		var d := Vector3(-s*.29, .38-t*.67, side*.85)*span
		var mat := frond if j%3 else fin
		if j < 3 and phase > 3.7:
			mat = scarlet
		tube(mat,[p,p+d*.5+Vector3.UP*.15,p+d-Vector3.UP*.31],[.035,.22*span,.01],.4,5)
		if j%5==0:
			piece(bead,amber if phase>3.7 else mint,p+Vector3(-s*.15,0,.03),Vector3(.09,.26,.09))
	tube(fin,path,[.048],1,5)

func garden(p: Vector3, s: int) -> void:
	piece(bead,slate,p,Vector3(6,7,6))
	for j in 9:
		var h := rng.randf_range(3,12)
		var d := Vector3(s*rng.randf_range(-1.0,4.0),h,rng.randf_range(-4,4))
		var bend := Vector3(-s*.89,0,0)
		tube(fin if j%3 else jade,[p,p+d*.35+bend,p+d*.68+bend,p+d],[.1,.92,.62,.02],.23,6)
		if j%3==0:
			piece(bead,mint,p+d,Vector3(.24,.64,.24))

# A single low bell. Its skin, folded lantern and trailing filaments share
# one contraction while the longer tips follow the current a beat later.
func lantern() -> void:
	var current := """
	void vertex(){
		float t=TIME*1.65;
		float length_below=max(0.,-VERTEX.y);
		VERTEX.xz*=1.+.065*sin(t-.43*VERTEX.y);
		VERTEX.x+=.13*length_below*sin(t-.8*length_below+VERTEX.z*.4);
	}"""
	skin = paint(current + """
	void fragment(){
		float rim=pow(1.-abs(dot(NORMAL,VIEW)),2.);
		ALBEDO=vec3(.02,.52,.49);
		EMISSION=vec3(.015,.65,.72)*(.56+rim*1.8);
		ALPHA=.32+.56*rim;
	}""")
	fringe = paint(current + """
	void fragment(){
		float edge=pow(1.-abs(dot(NORMAL,VIEW)),2.);
		ALBEDO=COLOR.rgb*.045;
		ROUGHNESS=.72;
		EMISSION=pow(COLOR.rgb,vec3(2.2))*(.14+.67*edge+COLOR.a*.24);
	}""")
	var dome := PackedVector3Array()
	var width := PackedFloat32Array()
	for j in 21:
		var a := j*PI/40
		dome.append(Vector3.UP*2.26*sin(a))
		width.append(.008+3.16*cos(a))
	tube(skin,dome,width,1.,64)
	for i in 18:
		var a := TAU*i/18
		var d := Vector3(sin(a),0,cos(a))
		var vein := PackedVector3Array()
		for j in 13:
			var b := j*PI/24
			vein.append(d*3.18*cos(b)+Vector3.UP*2.28*sin(b))
		tube(fringe,vein,[.023],1,5,Color("9af5e9"))
		var fold := PackedVector3Array()
		var widths := PackedFloat32Array()
		for j in 17:
			var t := j*PI/16
			var radius := 1.81*pow(maxf(.001,sin(t)),.77)
			widths.append(.018+.12*radius)
			fold.append(d.rotated(Vector3.UP,.36*t)*radius+Vector3.UP*(1.75*cos(t)+.12))
		tube(fringe,fold,widths,.59,8,Color("ffaa4b") if i%2 else Color("da4824"))
		var path := PackedVector3Array()
		var span := 2.19+.8*sin(i*4.17)+.72*cos(i*2.7)
		for j in 17:
			var t := j/16.
			path.append(d.rotated(Vector3.UP,t*.26)*(3.12-.94*t+.13*sin(t*7))+Vector3.DOWN*t*span)
		tube(fringe,path,[.051,.048,.035,.025,.016],1,5,Color("64e8dc"))
	var rim := PackedVector3Array()
	for i in 181:
		var a := TAU*i/180
		rim.append(Vector3(3.14*sin(a),-.13+.14*cos(18*a),3.14*cos(a)))
	tube(fringe,rim,[.083],1,6,Color("125664"))
	for i in rim.size():
		rim[i].y -= .072
	tube(fringe,rim,[.038],1,6,Color("7ffff0"))
	lantern_bell.position = Vector3(.28,7.74,-11.5)
	add_child(lantern_bell)

# A curtain behind the first crossing cuts the line of sight into the vault.
# The red tree has already rooted in the mouths of the old pipes.
func jaw() -> void:
	for s: int in [-1,1]:
		for j in 6:
			var p := Vector3(s*(.85+j*2.18),28,-29.5+j*.6)
			tube(wall,[p,p-Vector3.UP*11,p-Vector3.UP*19,Vector3(p.x,4.74+.64*j,p.z)],[2.8,2.34,1.8,.31],.57,12)
		for n in 4:
			var root := Vector3(s*(11.+.28*n),-3,-14.35-n*1.94)
			var tip := root + Vector3(-s*(1.72+n*1.09),10.6+.91*n+s*.7,1.2)
			var knee := tip+Vector3(s*1.36,-2.,0)
			var branch := [root+Vector3(1.8*s,-9.,2),root,root+Vector3(-s*2.6,5.,0),knee,tip]
			tube(brass,branch,[1.08,.6,.41,.23,.08],.84,8)
			for j in 11:
				var t := j/10.
				var fork := tip.lerp(knee,t)
				var end := fork+Vector3(s*3.25*sin(j*3.8+n+s),2.5-t+sin(s+j),1.34*cos(j*1.6))
				tube(garnet,[fork,fork.lerp(end,.58)-Vector3.UP*.36,end],[.135,.072,.018],.7,6)
				for k in 9:
					var a := TAU*k/9+n
					var d := Vector3(cos(a),.48+.37*sin(j+a),sin(a))*(.52+.54*absf(sin(k+j)))
					var p := end-Vector3.UP*(k%3)*.24
					tube(garnet if k%3 else scarlet,[p,p+d*.63+Vector3.UP*.19,p+d],[.016,.14,.006],.36,5)
				piece(bead,amber,end,Vector3(.09,.31,.09))

func choir() -> void:
	silk = paint("""
	render_mode cull_disabled;
	varying vec3 rest;
	void vertex(){
		rest=VERTEX;
		float t=TIME*.83+VERTEX.z*.65;
		VERTEX.y+=.63*sin(t+VERTEX.x*.14);
		VERTEX.x+=.43*cos(t+VERTEX.y*.57);
	}
	void fragment(){
		float rim=pow(1.-abs(dot(NORMAL,VIEW)),2.);
		float flash=pow(.5+.5*sin(rest.y*3.4-TIME*2.+rest.z*.6),4.);
		ALBEDO=COLOR.rgb*.15;
		EMISSION=pow(COLOR.rgb,vec3(2.2))*(.1+rim*.43+flash*.14+COLOR.a*.34);
	}""")
	for j in 19:
		var s := 1 if j%2 else -1
		var z := 4.0-j*5.45
		var x := s*rng.randf_range(7.8,13.2)
		var y := rng.randf_range(11.8,18.0)
		var tint := Color("44fce9") if z > -20 else (Color("ca79ff") if z > -54 else Color("ffa857"))
		var p := Vector3(x,y,z)
		jelly(p,rng.randf_range(1.05,1.72),tint)
		if j%3 == 1:
			for k in 3:
				jelly(p+Vector3(-s*(k+1)*1.4, rng.randf_range(-3,2),2+k),rng.randf_range(.36,.68),tint)
	jelly(Vector3(8.5,6.2,-51.5),1.51,Color("ef8fff"))

func jelly(p: Vector3, r: float, tint: Color) -> void:
	var bell := PackedVector3Array()
	var widths := PackedFloat32Array()
	var shade := tint
	shade.a = 0
	for k in 15:
		var a := k*PI/28.0
		bell.append(p+Vector3.UP*r*1.13*sin(a))
		widths.append(r*(.005+cos(a)))
	tube(silk,bell,widths,1,32,shade)
	var hem := PackedVector3Array()
	for k in 81:
		var a := TAU*k/80
		hem.append(p+r*Vector3(cos(a),.065*sin(a*10),sin(a)))
	tube(silk,hem,[r*.045],1,6,tint)
	for k in 10:
		var a := TAU*k/10
		var d := Vector3(cos(a),0,sin(a))
		var path := PackedVector3Array()
		var strand := PackedFloat32Array()
		var length := rng.randf_range(2.1,3.85)
		for i in 17:
			var t := i/16.0
			var offset := d*(.84-.54*t)+Vector3(.16*sin(t*8+a),-length*t,.13*cos(t*7+a))
			path.append(p+r*offset)
			strand.append(r*(.012+.041*(1-t)))
		tube(silk,path,strand,1,5,tint)
		var crest := PackedVector3Array()
		for i in 9:
			var b := PI*i/16.0
			crest.append(p+r*(d*cos(b)*1.018+Vector3.UP*1.145*sin(b)))
		tube(silk,crest,[.021*r],1,5,Color("eaffff"))
	tube(silk,[p,p-Vector3.UP*.55*r,p-Vector3.UP*1.1*r],[.64*r,.48*r,.04*r],1,16,Color("fff7ce"))

func sanctum() -> void:
	var c := Vector3(0,9,-102)
	heart.position = c
	add_child(heart)
	pulse = lamp(c,"ff6140",6,29)
	lamp(c+Vector3(0,-7,9),"ffa345",4.5,19)
	# A broken astrolabe cradles the pulse. The rings sit behind the muscle.
	var center := c+Vector3(0,-2,-13)
	ring(brass,center,12.1,.52)
	ring(amber,center,11.58,.105)
	ring(rose,center,9.7,.055)
	ring(ivory,center,14.35,.125,false,.21)
	ring(brass,center,14.35,.17,false,-.21)
	for i in 60:
		var a := TAU*i/60
		var rot := Basis(Vector3.FORWARD,a)
		var long_ray := i%5==0
		piece(blocks,ivory if long_ray else brass,center+rot.y*13.25,Vector3(.31 if long_ray else .14,4.2 if long_ray else 1.75,.46),rot)
		piece(bead,amber,center+rot.y*10.82,Vector3.ONE*(.55 if long_ray else .19))
	for s: int in [-1,1]:
		for i in 5:
			var root := c+Vector3(s*(i*.84-1.3),3,-1)
			var d := Vector3(s*(6+i*2),14+i*2,-7+i*3)
			var path := PackedVector3Array()
			for j in 21:
				var t := j/20.0
				path.append(root+d*t+Vector3(s*2.5*sin(t*6+i),3*sin(t*4),sin(t*6)*2))
			tube(bone,path,[.88,.85,.76,.66,.49],1.2)
			for j in path.size():
				path[j].z+=.55
			tube(nerve,path,[.095],1,6,Color("ff7849"))
	flame = paint("""
	render_mode cull_disabled;
	varying vec3 rest;
	void vertex(){ rest=VERTEX; }
	void fragment(){
		float rim=pow(1.-abs(dot(NORMAL,VIEW)),2.);
		float wave=.5+.5*sin(rest.y*2.6-rest.x*.8-TIME*2.);
		float pulse=pow(max(0.,cos(TIME*2.65)),5.);
		ALBEDO=COLOR.rgb;
		EMISSION=pow(COLOR.rgb,vec3(2.2))*(.58+rim*2.1+wave*.44+pulse*.9)+vec3(.9,.26,.04)*rim;
	}""")
	# Asymmetric lobes spiral to one common apex, wrapped in fine capillaries.
	for i in 9:
		var path := PackedVector3Array()
		var widths := PackedFloat32Array()
		var vein := PackedVector3Array()
		for k in 33:
			var t := k/32.0
			var a := TAU*i/9+t*1.42
			var d := Vector3(cos(a),0,sin(a))
			var f := pow(maxf(0,sin(t*PI)),.55)*(.54+t*.8)
			var p := Vector3(1.8*t-1.25, -6.5+t*(11.7+1.4*cos(a)),0)+d*3.36*f
			var w := .06+1.63*f
			path.append(p)
			widths.append(w)
			vein.append(p+d*w)
		tube(flame,path,widths,1,12,Color("ff344e") if i%2 else Color("ed1a40"))
		tube(flame,vein,[.095],1,6,Color("ffdb80"))
	tube(flame,[Vector3(-1,-5,0),Vector3(0,-2,0),Vector3(0,2,0),Vector3(1,5,0)],[.2,2.5,3.1,.1],1,24,Color("ffb657"))
	for i in 18:
		var a := TAU*i/18
		var r := rng.randf_range(1.0,4.6)
		var p := Vector3(r*cos(a),-1,r*sin(a))
		tube(flame,[p,p-Vector3.UP*3,p-Vector3.UP*rng.randf_range(4.5,9.0)],[.078,.053,.006],1,5,Color("ffb751"))
