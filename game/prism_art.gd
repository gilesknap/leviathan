extends Node3D

const Patina = preload("res://patina.gd")

var rng := RandomNumberGenerator.new()
var ball := SphereMesh.new()
var block := BoxMesh.new()
var rod := CylinderMesh.new()
var pane := QuadMesh.new()
var batches := {}
var schools: Array[Node3D] = []
var currents: Array[Vector3] = []
var elapsed := 0.

var enamel := dye("123450", .08, .42)
var bronze := dye("d89856", .12, .58)
var kelp := dye("116474", .09)
var leaf := dye("28bfa8", .23)
var foam := dye("72ffed", 1.8)
var gold := dye("ffb64d", 2.1)
var cream := dye("fffaba", 3.)
var petals := [dye("ff7348", .55), dye("d754a5", .58), dye("359fdb", .64)]
var tips := [dye("ffce69", .95), dye("ffaccc", .99), dye("86fff1", 1.1)]
var glass: ShaderMaterial
var shaft: ShaderMaterial
var bell: ArrayMesh
var jelly: ShaderMaterial

func dye(hex: String, glow: float = 0., metal: float = 0.) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.metallic = metal
	m.roughness = .42
	if metal > 0:
		Patina.apply(m, Patina.BRONZE if metal >= .5 else Patina.CERAMIC)
	m.emission_enabled = glow > 0.
	m.emission = m.albedo_color
	m.emission_energy_multiplier = glow
	return m

func paint(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = "shader_type spatial;\n" + code
	return m

func stamp(mesh: Mesh, mat: Material, p: Vector3, size: Vector3, rotation := Basis.IDENTITY) -> void:
	if not batches.has(mesh):
		batches[mesh] = {}
	if not batches[mesh].has(mat):
		batches[mesh][mat] = []
	batches[mesh][mat].append(Transform3D(rotation.scaled_local(size), p))

func flush() -> void:
	for mesh: Mesh in batches:
		for mat: Material in batches[mesh]:
			var items: Array = batches[mesh][mat]
			var mm := MultiMesh.new()
			mm.mesh = mesh
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.instance_count = items.size()
			for i in items.size():
				mm.set_instance_transform(i, items[i])
			var node := MultiMeshInstance3D.new()
			node.multimesh = mm
			node.material_override = mat
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.extra_cull_margin = 2.
			add_child(node)
	batches.clear()

func beam(m: Material, a: Vector3, b: Vector3, w: float, oval := false) -> void:
	var basis := Basis(Quaternion(Vector3.UP, a.direction_to(b)))
	stamp(ball if oval else rod, m, (a+b)*.5, Vector3(w, a.distance_to(b), w), basis)

func ring(m: Material, p: Vector3, r: float, w: float, tilt: float) -> void:
	var a := p + Vector3.RIGHT*r
	for i in range(1, 49):
		var t := TAU*i/48
		var b := p + Vector3(cos(t), sin(t), 0).rotated(Vector3.RIGHT, tilt)*r
		beam(m, a, b, w)
		a = b

func water() -> void:
	var sky := ShaderMaterial.new()
	sky.shader = Shader.new()
	sky.shader.code = """
	shader_type sky;
	void sky(){
		vec3 d = EYEDIR;
		float h = smoothstep(-.38, .87, d.y);
		vec2 p = d.xz / max(.16, d.y);
		float swell = sin(16.*p.x + 3.*sin(9.*p.y)) + sin(23.*p.y + sin(18.*p.x));
		COLOR = mix(vec3(.002,.009,.048), vec3(.024,.48,.59), h*h);
		COLOR += vec3(.54,.95,.8)*smoothstep(.15,.85,d.y)*(.33+.15*swell);
		COLOR += vec3(1.8,1.23,.43)*pow(max(0., dot(d,normalize(vec3(.45,.8,-.42)))),18.);
	}"""
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a6e2ff")
	env.ambient_light_energy = .65
	env.fog_enabled = true
	env.fog_density = .021
	env.fog_light_color = Color("176885")
	env.fog_sky_affect = .12
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = .64
	env.glow_enabled = true
	env.glow_intensity = .66
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 137, 0)
	sun.light_color = Color("ffe4af")
	sun.light_energy = 1.24
	add_child(sun)
	glass = paint("""
	render_mode unshaded, cull_disabled, depth_draw_never;
	varying vec3 p;
	void vertex(){ p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }
	void fragment(){
		float rim = pow(1.-abs(dot(NORMAL,VIEW)), 4.);
		float streak = smoothstep(.965,1.,sin(dot(p,vec3(.63,-.58,.72))));
		ALBEDO = vec3(.09,.75,.88) + vec3(.28,.34,.3)*streak;
		ALPHA = .07 + .17*rim + .062*streak;
	}""")
	shaft = paint("""
	render_mode blend_add, unshaded, cull_disabled, depth_draw_never, fog_disabled;
	varying float phase;
	void vertex(){ phase = MODEL_MATRIX[3].z; }
	void fragment(){
		float u = UV.x+.025*sin(TIME*.48+phase+UV.y*3.);
		float ray = pow(max(0.,sin(u*3.14159)),3.) * sin(UV.y*3.14159);
		float lines = sin(47.*u+TIME*.5)+sin(25.*u-TIME*.36);
		ALBEDO = mix(vec3(.17,1.,.95),vec3(1.,.66,.21),step(0.,sin(phase)));
		ALPHA = ray*(.15+.035*lines)*smoothstep(0.,5.,-VERTEX.z)*(1.-smoothstep(24.,55.,-VERTEX.z));
	}""")
	var dust := paint("""
	render_mode unshaded, world_vertex_coords;
	void vertex(){
		float a = float(INSTANCE_ID)*1.39;
		VERTEX += vec3(sin(a+TIME*.48),cos(2.*a+TIME*.56),sin(a+TIME*.32))*.59;
	}
	void fragment(){ ALBEDO = vec3(1.6,2.1,1.78); }""")
	for i in 1700:
		stamp(ball, dust, Vector3(rng.randf_range(-20,20),rng.randf_range(.5,15),rng.randf_range(-122,7)),Vector3.ONE*rng.randf_range(.012,.046))
	for i in 55:
		var p := Vector3(rng.randf_range(-18,18),9,rng.randf_range(-122,5))
		var rot := Basis(Vector3.UP,rng.randf_range(-.8,.8))*Basis(Vector3.FORWARD,.39)
		stamp(pane, shaft, p, Vector3(rng.randf_range(1.4,7),26,1), rot)

func deck() -> void:
	var floor_mat := paint("""
	varying vec2 p;
	// Chapter metres, even while mounted in the previous room's frame.
	uniform vec4 deck_frame;
	void vertex(){ p = VERTEX.xz*deck_frame.xy+deck_frame.zw; }
	void fragment(){
		// Cut glass with a brass diamond at each joint. Keep the light
		// shafts above the deck independent of its fixed mineral grain.
		vec2 tile = abs(fract(p*.25+.5)-.5)*4.;
		float aa = clamp(length(fwidth(p)),.002,.18);
		float edge = min(tile.x,tile.y);
		float seam = 1.-smoothstep(.0,.018+aa,edge);
		float border = abs(edge-.11);
		float diamond = abs(tile.x+tile.y-.46);
		float wire = 1.-smoothstep(.009,.016+aa,min(border,diamond));
		wire *= 1.-smoothstep(.025,.16,aa);
		float cut = sin(p.x*4.+p.y*1.4+sin(p.y*.81));
		float fibre = sin(p.x*72.+p.y*23.+cut*7.)*(1.-smoothstep(.008,.05,aa));
		vec3 glass = mix(vec3(.012,.053,.092),vec3(.05,.17,.18),.5+.35*cut+.12*fibre);
		ALBEDO = mix(glass*(1.-.72*seam),vec3(.53,.28,.083),wire);
		EMISSION = vec3(.14,.071,.021)*wire;
		ROUGHNESS = .43+.07*fibre-.13*wire;
		METALLIC = .29;
	}""")
	var center := Vector3(0,-.32,-53)
	var extent := Vector3(32,.64,118)
	floor_mat.set_shader_parameter("deck_frame",Vector4(extent.x,extent.z,center.x,center.z))
	stamp(block,floor_mat,center,extent)
	for s in [-1,1]:
		for x in [15.25,15.8]:
			stamp(block, bronze, Vector3(s*x,-.025,-53),Vector3(.09,.06,118))
		for i in 59:
			stamp(block, foam, Vector3(s*15.53,0,5-i*2), Vector3(.055,.015,1.52))
	for z in [6.,-112.]:
		stamp(block, gold, Vector3(0,0,z), Vector3(32,.02,.085))
		# Dry openings through the end glazing, facing the two trails.
		stamp(pane,glass,Vector3(0,9.5,z),Vector3(32,9,1))
		beam(bronze,Vector3(-4,5,z),Vector3(4,5,z),.18)
		for side in [-1,1]:
			stamp(pane,glass,Vector3(side*10,2.5,z),Vector3(12,5,1))
			beam(bronze,Vector3(side*4,0,z),Vector3(side*4,5,z),.18)
			beam(foam,Vector3(side*3.9,0,z),Vector3(side*3.9,5,z),.04)

# The vault springs from beyond the deck. The longitudinal glazing follows each facet.
func vault(a: float) -> Vector3:
	return Vector3(16.6*cos(a), 5.+13.*sin(a), 0)

func conservatory() -> void:
	for s in [-1,1]:
		stamp(pane, glass, Vector3(s*16.6,2,-53), Vector3(118,6,1), Basis(Vector3.UP,PI*.5))
		for y in [.36,4.95]:
			beam(bronze, Vector3(16.55*s,y,6),Vector3(16.55*s,y,-112),.18)
	for j in 24:
		var a := vault(PI*j/24)
		var b := vault(PI*(j+1)/24)
		var basis := Basis(Vector3.BACK,a.direction_to(b),Vector3.BACK.cross(a.direction_to(b)))
		stamp(pane,glass,(a+b)*.5+Vector3(0,0,-53),Vector3(118,a.distance_to(b),1),basis)
		if j%3 == 0:
			beam(bronze,a+Vector3.BACK*6,a+Vector3.FORWARD*112,.13)
	for z in [6,-3,-16,-29,-37,-50,-63,-71,-84,-97,-112]:
		var origin := Vector3(0,0,z)
		for s in [-1,1]:
			var base := origin+Vector3(16.6*s,0,0)
			beam(enamel,base-Vector3.UP*8,base+Vector3.UP*5,.86)
			beam(gold,base+Vector3(-s*.43,0,0),base+Vector3(-s*.43,5,0),.065)
		for j in 24:
			var a := vault(PI*j/24)
			var b := vault(PI*(j+1)/24)
			beam(enamel,origin+a,origin+b,.65)
			beam(gold if z in [-16,-50,-84] else foam,origin+a*.977,origin+b*.977,.072)
			if j%3 == 0:
				stamp(ball,bronze,origin+a,Vector3.ONE*.82)

func partition(z: float) -> void:
	stamp(block,glass,Vector3(0,8.9,z-16),Vector3(.2,17.8,26))
	for y in [.14,3.8,12.]:
		stamp(block,bronze,Vector3(0,y,z-16),Vector3(.21,.13,26))
		stamp(block,foam,Vector3(0,y+.09,z-16),Vector3(.215,.028,26))
	for end in [z-3,z-29]:
		stamp(block,bronze,Vector3(0,9,end),Vector3(.2,18,.16))
		stamp(block,enamel,Vector3(8,1.93,end),Vector3(16,1.1,.5))
		for y in [1.46,2.4]:
			stamp(block,gold,Vector3(8,y,end),Vector3(16,.09,.51))
		for i in 8:
			var p := Vector3(1+i*2,1.81,end)
			for s in [-1,1]:
				stamp(block,cream,p+Vector3(s*.24,.12,0),Vector3(.57,.105,.515),Basis(Vector3.BACK,s*.48))
		for x in [1.,8.,15.]:
			var h := vault(acos(x/16.6)).y
			beam(bronze,Vector3(x,2.48,end),Vector3(x,h,end),.19)
			stamp(ball,gold,Vector3(x,2.63,end),Vector3(.38,.59,.38))
		for s in [-1,1]:
			var prev := Vector3(8+8*s,2.48,end)
			for j in range(1,13):
				var t := PI*.5*j/12
				var next := Vector3(8+s*8*cos(t),2.48+4*sin(t),end)
				beam(bronze,prev,next,.21)
				prev = next

func flower(p: Vector3, scale_factor: float, bay: int) -> void:
	var up := Vector3.UP*scale_factor
	var axis := Vector3(-signf(p.x),.45,.45).normalized()
	var tangent := axis.cross(Vector3.UP).normalized()
	var bend := tangent*scale_factor
	var root := p-up*12
	var prev := root
	for j in range(1,13):
		var t := j/12.
		var next := root.lerp(p,t)+bend*sin(t*TAU)
		beam(kelp,prev,next,.34*scale_factor)
		if j > 3 and j < 12:
			var angle := 2.4*j
			var reach := Vector3(cos(angle),.65,sin(angle))*scale_factor*3.
			reach.x = signf(p.x)*maxf(17.2,absf(next.x+reach.x))-next.x
			beam(leaf if j%2 else kelp,next-up*.3,next+reach,.76*scale_factor,true)
			beam(foam,next,next+reach,.034*scale_factor)
		prev = next
	var petals_per_bloom := 18-4*bay
	for j in petals_per_bloom:
		var a := TAU*j/petals_per_bloom
		var d := (tangent*cos(a)+axis.cross(tangent)*sin(a))*scale_factor
		var lip := p+d*(2.35 if j%2 else 1.72)+axis*scale_factor*(.52 if j%2 else 1.15+bay*.32)
		beam(petals[bay] if j%2 else tips[bay],p-d*.34,lip,(.68+bay*.1)*scale_factor,true)
		var stigma := p+d*.66+axis*scale_factor*(1.3+.21*sin(j*1.7))
		beam(bronze,p,stigma,.042*scale_factor)
		stamp(ball,cream,stigma,Vector3.ONE*.15*scale_factor)
	stamp(ball,gold,p+axis*.35*scale_factor,Vector3.ONE*scale_factor*1.42)

# The bell and eight trailing ribbons share a mesh. UV.y runs from crown to fringe
# (0..1) and down each ribbon (1..2), driving both colour and contraction.
func medusa_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 13:
		var v := j/12.
		var r := sin(v*1.78)
		for k in 49:
			var a := TAU*k/48
			var edge := cos(a*12)*pow(v,5.)
			st.set_uv(Vector2(k/48.,v))
			st.add_vertex(Vector3(cos(a)*r,.89*cos(v*1.78)+edge*.08,sin(a)*r))
			if j and k:
				var n := j*49+k
				for idx in [n-50,n-49,n,n-50,n,n-1]:
					st.add_index(idx)
	for k in 8:
		var angle := k*TAU/8
		for j in 15:
			var t := j/14.
			var a := angle+t*2.
			var p := Vector3(.54*cos(a),-.05-t*(1.81+.57*cos(k*2.4)),.54*sin(a))
			for s in [-1,1]:
				st.set_uv(Vector2(k/8.,1.+t))
				st.add_vertex(p+Vector3(-sin(a),0,cos(a))*s*(.055-.048*t))
			if j:
				var n := 13*49+k*30+j*2
				for idx in [n-2,n-1,n,n-1,n+1,n]:
					st.add_index(idx)
	bell = st.commit()
	jelly = paint("""
	render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
	varying float pulse;
	varying vec3 hue;
	void vertex(){
		float a = TIME*1.58 + MODEL_MATRIX[3].z*1.82;
		pulse = sin(a);
		hue = mix(vec3(.07,.78,1.2),vec3(1.19,.21,.74),.5+.5*sin(MODEL_MATRIX[3].x*2.));
		float trail = max(0.,UV.y-1.);
		VERTEX.xz *= 1.+.14*pulse*min(UV.y,1.);
		VERTEX.y += .22*cos(a)+.1*pulse*(1.-UV.y);
		VERTEX.xz += trail*vec2(.34*sin(5.*trail-a),.23*cos(6.*trail-a));
	}
	void fragment(){
		float ribs = pow(abs(cos(37.699*UV.x)),24.);
		float rim = smoothstep(.89,.99,UV.y);
		float glow = .15+.29*ribs+.56*rim+.59*pow(1.-min(UV.y,1.),4.);
		ALBEDO = hue*(1.1+.18*pulse)+vec3(.61,.48,.26)*rim;
		ALPHA = UV.y > 1. ? .71*(2.-UV.y) : glow;
	}""")

func school(p: Vector3, count: int, tint: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A faceted silver body with a forked tail and dorsal fin.
	var points := [Vector3(.53,0,0),Vector3(.1,.17,0),Vector3(.1,-.13,0),
		Vector3(.08,0,.1),Vector3(.08,0,-.1),Vector3(-.4,0,0),Vector3(-.68,.22,0),
		Vector3(-.58,0,0),Vector3(-.68,-.22,0),Vector3(-.17,.28,0),Vector3(-.11,.08,0)]
	for tri in [
		[0,1,3],[0,3,2],[0,2,4],[0,4,1],[5,3,1],[5,2,3],[5,4,2],[5,1,4],
		[5,6,7],[5,7,8],[1,9,10]]:
		for i in tri:
			st.set_color(Color.WHITE if i in [0,2] else tint.darkened(.43) if i == 1 else tint)
			st.add_vertex(points[i])
	var mm := MultiMesh.new()
	mm.mesh = st.commit()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = count
	for i in count:
		var x := rng.randf_range(-1,1)
		var width := sqrt(1.-x*x)
		var offset := Vector3(x*4,width*rng.randf_range(-1.23,1.23),width*rng.randf_range(-1.8,1.8))
		mm.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*rng.randf_range(.23,.66)),offset))
	var shoal := MultiMeshInstance3D.new()
	shoal.multimesh = mm
	shoal.material_override = paint("""
	render_mode unshaded, cull_disabled;
	void vertex(){
		float phase = float(INSTANCE_ID)*2.4;
		VERTEX.z += max(.0,-VERTEX.x)*.41*sin(TIME*7.+phase);
		VERTEX.y += .52*sin(TIME*1.35+phase);
	}
	void fragment(){ ALBEDO = COLOR.rgb*1.58; }""")
	shoal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shoal)
	schools.append(shoal)
	currents.append(p)

func pool(p: Vector3, color: Color) -> void:
	var light := OmniLight3D.new()
	light.position = p
	light.light_color = color
	light.light_energy = 3.
	light.omni_range = 12
	add_child(light)

func sanctuary() -> void:
	var heart := Vector3(0,6,-128)
	for j in 5:
		ring(bronze,heart+Vector3.FORWARD*j*.74,8+j*2,.35,0.)
		ring(foam if j%2 else gold,heart+Vector3.BACK*(.25-j*.74),8+j*2,.065,0.)
	for i in 32:
		var a := TAU*i/32
		var d := Vector3(cos(a),sin(a),0)
		beam(tips[0] if i%2 else petals[1],heart+d*9,heart+d*(16 if i%2 else 19),1.15,true)
		stamp(ball,cream,heart+d*8,Vector3.ONE*.35)
	# Clear the floor through the wheel even at full trailing length.
	stamp(bell,jelly,heart+Vector3(0,13,4),Vector3.ONE*5.6)
	for i in 36:
		var a := TAU*i/36
		stamp(bell,jelly,heart+Vector3(9*cos(a),4+4*sin(a),6+3*sin(a*3)),Vector3.ONE*rng.randf_range(.32,1.25))
	for s in [-1,1]:
		for i in 6:
			flower(Vector3(s*(22+i*2),rng.randf_range(-2,12),-108-i*3),rng.randf_range(1.4,2.7),i%3)
	school(Vector3(0,5,-119),92,Color("ffbe4b"))
	pool(Vector3(0,4,-109),Color("ffd587"))

func build() -> void:
	rng.seed = 34871
	ball.radial_segments = 10
	ball.rings = 5
	rod.height = 1.
	rod.radial_segments = 8
	rod.rings = 0
	water()
	deck()
	conservatory()
	medusa_mesh()
	for bay in 3:
		var z := -34.*bay
		partition(z)
		for s in [-1,1]:
			for i in 11:
				var pos := Vector3(s*rng.randf_range(21.5,28),rng.randf_range(-1,10),z+3-i*3.2)
				flower(pos,rng.randf_range(.88,1.85),bay)
			for i in 18:
				var pos := Vector3(s*rng.randf_range(19.6,30),rng.randf_range(1,15),z-rng.randf_range(0,34))
				stamp(bell,jelly,pos,Vector3.ONE*rng.randf_range(.4,2.4))
			pool(Vector3(s*11,4,z-15),[Color("ffb952"),Color("ff86bd"),Color("45ffeb")][bay])
		for j in 3:
			school(Vector3(0,5.6+j*2.1,z-7-j*9),48,tips[(bay+j)%3].albedo_color)
		for j in 5+bay*4:
			var pos := Vector3(rng.randf_range(-13,13),rng.randf_range(8,14),z-rng.randf_range(5,26))
			stamp(bell,jelly,pos,Vector3.ONE*rng.randf_range(.46,1.62))
		flush()
	sanctuary()
	flush()
	_process(0.)

func _process(delta: float) -> void:
	elapsed += delta
	for i in schools.size():
		var t := elapsed*(.14+.013*(i%4))+i*2.4
		schools[i].position = currents[i]+Vector3(11*sin(t),.67*sin(2.*t),4*cos(t))
		schools[i].rotation.y = atan2(4*sin(t),11*cos(t))
