extends Node3D

const Body = preload("res://body.gd")
const Game = preload("res://resonance.gd")
const MARROW := "4d2045"
const INK := "13223b"
const VIOLET := "804369"
const ROSE := "ff5478"
const PEARL := "ffe6bc"
const GOLD := "ffae57"
const ICE := "55ffe8"
const BLUE := "236582"
var rng := RandomNumberGenerator.new()
var ball := SphereMesh.new()
var box := BoxMesh.new()
var ring := TorusMesh.new()
var materials := {}
var groups := {}
var heart := Node3D.new()
var keeper := Node3D.new()
var wings: Array[Node3D] = []
var eyes: Array[MeshInstance3D] = []
var wounds: Array[MeshInstance3D] = []
var tendrils: Array[Node3D] = []
var swarm: Array[Node3D] = []
var gates: Array[Node3D] = []
var beacon := OmniLight3D.new()
var pulse := AudioStreamPlayer3D.new()
var clock := 0.0
var floor_mat := ShaderMaterial.new()
var mantle := ShaderMaterial.new()
var jets: Array[Node3D] = []
var threads: Array[MultiMeshInstance3D] = []
var haloes: Array[MeshInstance3D] = []
var flyer := Game.CENTER
var fold := 0.
var bloom := 0.
var guard_light := OmniLight3D.new()

func finish(hex: String, power := 0.0) -> StandardMaterial3D:
	var key := hex+str(power)
	if not materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(hex)
		mat.roughness = .31
		mat.metallic = .21
		mat.emission_enabled = power > 0
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = power
		materials[key] = mat
	return materials[key]

func part(parent: Node3D, mesh: Mesh, p: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	parent.add_child(node)
	node.position = p
	node.mesh = mesh
	node.scale = size
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func bead(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, rot := Vector3.ZERO) -> void:
	var key := [parent,mat]
	if not groups.has(key):
		groups[key] = []
	groups[key].append(Transform3D(Basis.from_euler(rot).scaled_local(size),pos))

func bake() -> void:
	for key: Array in groups:
		var transforms: Array = groups[key]
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.mesh = ball
		mesh.instance_count = transforms.size()
		for i in transforms.size():
			mesh.set_instance_transform(i,transforms[i])
		var instance := MultiMeshInstance3D.new()
		key[0].add_child(instance)
		instance.multimesh = mesh
		instance.material_override = key[1]
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	groups.clear()

func light_at(p: Vector3, color: String, radius: float, energy: float) -> void:
	var light := OmniLight3D.new()
	add_child(light)
	light.position = p
	light.light_color = Color(color)
	light.omni_range = radius
	light.light_energy = energy

func build() -> void:
	rng.seed = 510036
	ball.radial_segments = 14
	ball.rings = 8
	ring.inner_radius = .93
	ring.outer_radius = 1
	ring.rings = 48
	ring.ring_segments = 6
	var world := WorldEnvironment.new()
	var env := Environment.new()
	world.environment = env
	add_child(world)
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("140f2d")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a8bde7")
	env.ambient_light_energy = .58
	env.fog_enabled = true
	env.fog_density = .009
	env.fog_light_color = Color("352345")
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = .73
	var rim := DirectionalLight3D.new()
	rim.light_color = Color("ffbaa8")
	rim.light_energy = .64
	rim.rotation = Vector3(-.72,-.8,0)
	add_child(rim)
	_vault()
	_organ()
	_cells()
	_sound()
	bake()

func _vault() -> void:
	floor_mat.shader = Shader.new()
	floor_mat.shader.code = """shader_type spatial;
	uniform float heart_time;
	uniform float fourth;
	uniform float fever;
	uniform vec2 below;
	varying vec2 pos;
	// Chapter metres, even while mounted in the previous room's frame.
	uniform vec4 deck_frame;
	void vertex(){ pos = VERTEX.xz*deck_frame.xy+deck_frame.zw; }
	void fragment(){
		vec2 p = pos;
		p.x += sin(p.y*.41 + sin(p.x*.5))*.36 + .1*sin(3.*p.y);
		float vein = abs(sin(p.x*.82+sin(p.y*.33)));
		float branch = abs(sin(2.7*p.x + p.y*1.9 + 2.*sin(p.x+p.y*.3)));
		float line = exp(-vein*22.) + .34*exp(-branch*16.);
		float cycle = heart_time - (pos.y+160.)*.055;
		float wave = pow(.5+.5*cos(cycle*6.283185),6.);
		if (mod(cycle+.5,4.) >= 3.) wave *= fourth;
		ALBEDO = mix(vec3(.009,.025,.06),vec3(.038,.15,.18),vein);
		// Fixed collagen fibres under the pulse and fever warnings.
		float strand = 37.*p.x + 8.*p.y + 2.*sin(p.y*2.1);
		float nap = cos(strand)*(1.-smoothstep(.4,2.4,fwidth(strand)));
		ALBEDO *= .88+.12*nap;
		ROUGHNESS = .56+.07*nap;
		EMISSION = vec3(.035,.61,.56)*line*(.24+wave*.65);
		float radius = distance(pos,below);
		float front = fract(radius*.079-heart_time*.5);
		float ripple = pow(max(0.,sin(front*3.14159)),21.);
		EMISSION += vec3(.9,.032,.087)*fever*(.28+line)*ripple*(1.-smoothstep(6.,25.,radius));
	}"""
	var center := Vector3(0,-.32,-67)
	var extent := Vector3(37,.64,145)
	floor_mat.set_shader_parameter("deck_frame",Vector4(extent.x,extent.z,center.x,center.z))
	part(self,box,center,extent,floor_mat)
	for d in [-1,1]:
		for i in 51:
			var z := 6.0-i*3.0
			var x: float = d*(19.2+.5*sin(i*.6))
			bead(self,Vector3(x,0,z),Vector3(2.2,1.6,5),finish(BLUE))
			bead(self,Vector3(x,.67,z),Vector3(.7,.43,4.5),finish(ICE,.8))
			for j in 7:
				var p := Vector3(x+d*rng.randf_range(2,8),-3,z+rng.randf_range(-2,2))
				var h := rng.randf_range(4,16)
				var tilt := rng.randf_range(-.4,.4)
				bead(self,p,Vector3(.65,h,.73),finish(BLUE,.08),Vector3(0,0,tilt))
				bead(self,p+Vector3(-sin(tilt),cos(tilt),0)*h*.5,Vector3(.53,1,.53),finish(ICE,.55) if j == i%7 else finish(BLUE),Vector3(0,0,tilt))
		for i in 17:
			var z := 9.0-i*10+3.1*sin(i*1.4)
			bead(self,Vector3(46*d,6,z),Vector3(27,80,23),finish(MARROW))
			for j in 28:
				var a := j*.057
				var p := Vector3(d*(31+3*sin(i))*cos(a),-4+39*sin(a),z+4*sin(2*a+i))
				var swell := 1.+.32*sin(i*2+a*5+d)
				bead(self,p,Vector3(7*swell,9,8*swell),finish(VIOLET if i%3 else MARROW),Vector3(0,0,d*a))
				if i%3 == 1 or j%6 == 0:
					bead(self,p*.86+Vector3(0,0,p.z*.14),Vector3(.51,2.8,.49),finish(ROSE,.42),Vector3(0,0,d*a))
		for i in 330:
			bead(self,Vector3(d*rng.randf_range(2,30),rng.randf_range(3,29),rng.randf_range(-157,6)),Vector3.ONE*rng.randf_range(.04,.21),finish(PEARL,2))
		for z in [-14,-34,-56,-74,-99,-129]:
			light_at(Vector3(15*d,6,z),ICE,17,2.4)
	for i in 3:
		var gate := Node3D.new()
		add_child(gate)
		gates.append(gate)
		gate.position.z = Game.LIMIT[i]-.5
		for j in range(-36,37):
			var h := 2.8+.7*cos(.4*j)
			bead(gate,Vector3(j*.5,0,0),Vector3(.47,h*2,.5),finish(MARROW))
			bead(gate,Vector3(j*.5,h,0),Vector3(.32,.4,.32),finish(ROSE,1.9))
			bead(gate,Vector3(j*.5,h*.48,.24),Vector3(.045,h,.05),finish(ROSE,.65))

func _organ() -> void:
	add_child(heart)
	heart.position = Vector3(0,15,-160)
	heart.rotation.z = -.23
	var skin := ShaderMaterial.new()
	skin.shader = Shader.new()
	skin.shader.code = """shader_type spatial;
	void fragment(){
		vec2 q = UV * vec2(6.283185,3.141593);
		float v = sin(13.*q.x + 3.*sin(q.y*4.) + .35*sin(q.y*19.+q.x*5.));
		float tissue = .5+.5*cos(q.y*26.+v+sin(q.x*9.));
		float rim = pow(1.-max(0.,dot(NORMAL,VIEW)),2.);
		ALBEDO = mix(vec3(.17,.009,.05),vec3(.72,.056,.11),tissue);
		EMISSION = vec3(1.,.12,.14)*(.22 + .34*tissue + .6*rim + exp(-abs(v)*12.));
		ROUGHNESS = .29;
	}"""
	var muscle := SphereMesh.new()
	muscle.radial_segments = 64
	muscle.rings = 36
	part(heart,muscle,Vector3(0,-1,0),Vector3(27,37,22),skin)
	for d in [-1,1]:
		part(heart,muscle,Vector3(d*7,6,1),Vector3(19,23,20),skin)
		for j in 3:
			for i in 39:
				var t := i/38.0
				var p := Vector3(d*(4+j*4+24*t*t),9+30*t-j*2,1-j*4+5*sin(t*5+j))
				bead(heart,p,Vector3.ONE*(4.7-j*.85),finish(VIOLET,.29))
				bead(heart,p+Vector3(0,0,2.1-j*.4),Vector3.ONE*.93,finish(ROSE,1.3))
	# Coronary filaments follow the curved surface all the way to the apex.
	for j in 15:
		for i in 66:
			var a := -1.47+i*.042
			var b := j*TAU/15+.65*a+.11*sin(a*5+j)
			var p := Vector3(14*cos(a)*cos(b),-1+19*sin(a),12*cos(a)*sin(b))
			bead(heart,p,Vector3.ONE*1.12,finish(MARROW,.36))
			bead(heart,p*1.045,Vector3.ONE*.73,finish(GOLD,1.8))
	add_child(beacon)
	beacon.position = Vector3(0,9,-139)
	beacon.light_color = Color(ROSE)
	beacon.omni_range = 35

func _cells() -> void:
	add_child(keeper)
	keeper.position = Vector3(0,8,-105)
	_mantle()
	for i in 4:
		var jet := Node3D.new()
		add_child(jet)
		jets.append(jet)
		var v := Game.vent(i)
		jet.position = Vector3(v.x,0,v.y)
		part(jet,ring,Vector3.UP*.09,Vector3.ONE*Game.PLUME,finish(ROSE,1.8))
		for j in 18:
			var b := Basis(Vector3.UP,j*TAU/18)
			var height := 2.7+1.65*sin(j*2.1)
			var tilt := b*Basis(Vector3.RIGHT,-.64)
			var root := b.z*2.13
			bead(jet,root+tilt.y*height*.5,Vector3(.23,height,.23),finish(MARROW,.71),tilt.get_euler())
			bead(jet,root+tilt.y*height,Vector3.ONE*.27,finish(ROSE,2))
		for j in 86:
			var t := j/86.
			var orbit := Vector3(cos(t*19.),0,sin(t*19.))
			bead(jet,orbit*(1.52-t)+Vector3.UP*t*7.,Vector3(.19,.44,.19)*(1.-t*.77),finish(ROSE,1.3))
	part(keeper,ball,Vector3.ZERO,Vector3(5.7,4,4.7),finish(BLUE,.38))
	for d in [-1,1]:
		var halo := part(self,ring,Vector3.ZERO,Vector3.ONE,finish(ICE,1.8))
		haloes.append(halo)
		var thread := MultiMeshInstance3D.new()
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.mesh = ball
		mesh.instance_count = 64
		thread.multimesh = mesh
		thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(thread)
		threads.append(thread)
		for k in 16:
			var t := k/15.
			var base := Vector3(d*(1.8-.87*t),.92+t*.76,.68-t*2.16)
			var length := .38+sin(t*PI)*1.37
			var tilt := Vector3(-.48,0,-d*(.93-t*.72))
			bead(keeper,base,Vector3(.16,2*length,.19),finish(BLUE,.55),tilt)
			bead(keeper,base+Basis.from_euler(tilt).y*length,Vector3.ONE*.21,finish(PEARL,2))
		var p := Vector3(1.12*d,.3,2)
		part(keeper,ball,p,Vector3.ONE*1.28,finish(INK))
		eyes.append(part(keeper,ball,p+Vector3(0,0,.49),Vector3(.48,.76,.37),finish(PEARL,3)))
		var eyelid := part(keeper,ring,p+Vector3(0,0,.21),Vector3.ONE*.66,finish(GOLD,1.65))
		eyelid.rotation.x = PI*.5
		for j in 5:
			var wing := Node3D.new()
			keeper.add_child(wing)
			wings.append(wing)
			wing.position = Vector3(d*1.6,.7-j*.44,1-j*.68)
			wing.rotation.y = d*(j*.26-.37)
			var length := 8-j*.76
			part(wing,ball,Vector3(d*length*.42,0,0),Vector3(length,.4,2),finish(BLUE,.62))
			part(wing,ball,Vector3(d*length*.41,0,.82),Vector3(length*.86,.21,.24),finish(ICE,1.5))
			for k in 5:
				part(wing,ball,Vector3(d*length*(.31+k*.11),.18,.1),Vector3(.2,.11,.68),finish(PEARL,1.5))
	# Two scars close together on each new pulse.
	for i in 4:
		var p := Vector3((i-1.5)*.89,-.89,1.78-.19*absf(i-1.5))
		var collar := part(keeper,ring,p,Vector3.ONE*.41,finish(INK))
		collar.rotation.x = 2.12
		wounds.append(part(keeper,ball,p,Vector3.ONE*.69,finish(ROSE,2)))
		var joint := keeper
		for j in 7:
			var segment := Node3D.new()
			joint.add_child(segment)
			segment.position = Vector3(p.x,-1.26,-.6) if j == 0 else Vector3(0,0,-.8)
			var width := .34-.032*j
			part(segment,ball,Vector3(0,0,-.43),Vector3(width,width,1.25),finish(BLUE,.86))
			if j == 6:
				part(segment,ball,Vector3(0,0,-.89),Vector3.ONE*.38,finish(ICE,2))
			tendrils.append(segment)
			joint = segment
	for i in 30:
		var cell := Node3D.new()
		add_child(cell)
		swarm.append(cell)
		cell.scale *= rng.randf_range(.36,1.4)
		part(cell,ball,Vector3.ZERO,Vector3(1.32,1,1.32),finish(BLUE,.52))
		part(cell,ring,Vector3.ZERO,Vector3.ONE*.72,finish(ICE,1.7))
		for j in 7:
			var rad := j*TAU/7
			part(cell,ball,Vector3(.45*cos(rad),-.54,.45*sin(rad)),Vector3(.13,1.25,.13),finish(ICE,.9))
		part(cell,ball,Vector3(0,.37,0),Vector3.ONE*.58,finish(PEARL,2.3))

# Two mirrored lobes share one sheet. Rays branch along the folds, and
# the colour change travels out to the tips as the cell starts to breathe.
func _mantle() -> void:
	var mesh := PlaneMesh.new()
	mesh.subdivide_width = 112
	mesh.subdivide_depth = 36
	mantle.shader = Shader.new()
	mantle.shader.code = """shader_type spatial;
	render_mode cull_disabled;
	uniform float pulse;
	uniform float open;
	uniform float relief;
	varying vec2 wing;
	void vertex() {
		float v = UV.y;
		float u = abs(UV.x*2.-1.);
		wing = vec2(u,v);
		float span = pow(max(.0,sin(v*3.14159)),.72);
		float reach = (6.2+5.*span+sin(32.*v)*.45)*u;
		float fan = pulse*3.4-u*3.9-v*2.4;
		float angle = mix(.96,.17+.31*sin(fan),open);
		VERTEX.x = sign(UV.x-.5)*reach*cos(angle);
		VERTEX.y = reach*sin(angle)+.27*sin(32.*v+u*5.)*u-.43;
		VERTEX.z = 2.-v*(6.7+u*3.)+.8*sin(fan)*u+2.7*u*u;
	}
	void fragment() {
		if (!FRONT_FACING) NORMAL = -NORMAL;
		float u = wing.x;
		float v = wing.y;
		float ray = v*31.+u*2.9+sin(u*3.1);
		float bone = exp(-abs(sin(ray))*12.);
		float vein = exp(-abs(sin(ray*3.+.83*sin(29.*u)))*8.);
		float edge = smoothstep(.94,.99,u)+1.-smoothstep(0.,.06,v);
		float wave = pow(.5+.5*cos(pulse*6.283185-8.*u+2.*v),5.);
		vec3 hot = mix(vec3(.19,.028,.14),vec3(1.,.11,.12),wave);
		vec3 cold = mix(vec3(.006,.19,.32),vec3(.35,.98,.74),wave);
		vec3 tint = mix(hot,cold,smoothstep(u*.48,u*.48+.5,relief));
		ALBEDO = .4*tint;
		EMISSION = tint*(.66+vein*.42+bone*1.7)+vec3(.94,.65,.22)*edge*1.6;
		ROUGHNESS = .32;
	}"""
	var skin := part(keeper,mesh,Vector3.ZERO,Vector3.ONE,mantle)
	skin.extra_cull_margin = 14
	keeper.add_child(guard_light)
	guard_light.position.y = -1.9
	guard_light.omni_range = 12.

func _signals(state: Game, role: int, holders: PackedVector2Array) -> void:
	var bound := state.lure >= 0
	for i in 4:
		jets[i].visible = state.plumes()
		if jets[i].visible:
			jets[i].rotation.y = clock*(1.6+i*.07)
			# The jets stop the wings. Players can walk through the spray.
			var distance := holders[role].distance_to(Game.vent(i))
			jets[i].scale.y = .09+(.75+.16*sin(clock*TAU+i))*smoothstep(2.2,4.1,distance)
	for i in 2:
		var halo := haloes[i]
		var thread := threads[i]
		halo.visible = state.stage == 2 and bound
		thread.visible = state.stage == 2 and (bound or role != state.warder() or state.recovery)
		if not thread.visible:
			continue
		var ink := ROSE
		var end: Vector2
		var start := keeper.position+Vector3((2*i-1)*2.12,-.4,0)
		if bound:
			end = Game.mirror(flyer) if i == state.warder() else flyer
			ink = GOLD if i == 0 else ICE
			if not state.tethered(i,holders):
				ink = ROSE
			halo.position = Vector3(end.x,.08+.04*i,end.y)
			halo.scale = Vector3(Game.REACH,.88,Game.REACH)
			halo.material_override = finish(ink,1.7 if role == i else .55)
			start = Vector3(holders[i].x,.2,holders[i].y)
		else:
			end = Game.nest(Game.THREATS[state.healed][i])
		thread.material_override = finish(ink,2.1)
		for j in 64:
			var t := fposmod(j/64.+clock*.55,1.)
			var p := start.lerp(Vector3(end.x,.16,end.y),t)
			if bound:
				p.y += .11*sin(PI*t)
			else:
				var a := t*TAU*3.-clock*4
				p += Vector3(cos(a)*.43,3.6+.45*sin(a),sin(a)*.37)*sin(PI*t)
			var size := .088 if bound else .14+.28*pow(maxf(0.,sin(t*9.-clock*5.)),6.)
			thread.multimesh.set_instance_transform(j,Transform3D(Basis.from_scale(Vector3.ONE*size),p))

func _sound() -> void:
	var clip := AudioStreamWAV.new()
	clip.mix_rate = 22050
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	var pcm := PackedByteArray()
	pcm.resize(2*clip.mix_rate)
	for i in clip.mix_rate:
		var t := float(i)/clip.mix_rate
		var value := 0.0
		for offset in [0.0,.31]:
			var u: float = maxf(0,t-offset)
			value += (sin(TAU*u*(61+31*exp(-u*17)))+.36*sin(TAU*u*121))*exp(-u*12)*minf(1,u*70)
		pcm.encode_s16(i*2,roundi(value*18000))
	clip.data = pcm
	pulse.stream = clip
	pulse.unit_size = 30
	pulse.volume_db = -12
	pulse.position = Vector3(0,8,-138)
	add_child(pulse)

func _exit_tree() -> void:
	pulse.stop()

func animate(dt: float, state: Game, role := 0, holders := PackedVector2Array()) -> void:
	if holders.is_empty():
		holders = state.checkpoint()
	var rate: float = [0.59,.69,.88,.64][state.stage]
	var before := floori(clock)
	clock += dt*rate
	var fourth := state.healed*.25
	var strength := fourth if floori(clock)%4 == 3 else 1.
	floor_mat.set_shader_parameter("heart_time",clock)
	floor_mat.set_shader_parameter("fourth",fourth)
	if floori(clock) != before and strength > 0 and pulse.is_inside_tree():
		pulse.pitch_scale = rate/.76
		pulse.volume_db = -12.+linear_to_db(strength)
		pulse.play()
	var phase := fmod(clock,1.0)
	var beat := strength*(exp(-phase*13)+.65*exp(-absf(phase-.236)*21))
	heart.scale = Vector3(1+.066*beat,1-.045*beat,1+.09*beat)
	beacon.light_energy = 3+beat*6
	beacon.light_color = Color(ICE if state.stage == 3 else ROSE)
	for i in gates.size():
		var level := -4.5 if state.stage > i else 0.
		gates[i].position.y = move_toward(gates[i].position.y,level,dt*3) if dt else level
	var happy := state.stage == 3 or state.cooled
	var open := state.lure < 0 or (state.tethered(0,holders) and state.tethered(1,holders))
	fold = lerpf(fold,float(not open),Body.motion_blend(dt*.18))
	bloom = lerpf(bloom,float(happy),Body.motion_blend(dt*.1))
	mantle.set_shader_parameter("pulse",clock)
	mantle.set_shader_parameter("open",1.-fold)
	mantle.set_shader_parameter("relief",bloom)
	floor_mat.set_shader_parameter("fever",float(state.stage == 2)*(1.-bloom))
	# A newly cast ring starts at the chosen flower. Interpolate its travel
	# only after it has appeared, including a rejoin mid-crossing.
	if state.lure >= 0 and not haloes[0].visible:
		flyer = state.cell
	else:
		flyer = flyer.lerp(state.cell,Body.motion_blend(dt))
	floor_mat.set_shader_parameter("below",flyer)
	guard_light.light_color = Color(ROSE).lerp(Color(ICE),bloom)
	guard_light.light_energy = 3.+beat*3.
	for i in swarm.size():
		var a := i*2.4+clock*(.19+.04*(i%5))
		var cell := swarm[i]
		var free := Vector3(19*cos(a),7+4*sin(a*2+i),-4-i*4.6+5*sin(a))
		var orbit := Vector3(14*cos(a),11+8*sin(a),-131+5*cos(a*3))
		var destination := orbit if state.stage == 3 else free
		cell.position = cell.position.move_toward(destination,dt*11) if dt else destination
		cell.rotation.z = .4*sin(a*3)
		cell.scale.y = cell.scale.x*(1+.17*sin(a*13))
	var dest := Vector2(0,-142) if state.stage == 3 else flyer
	var h := 5.6+.53*sin(clock*2)-fold*.86
	if state.stage == 3:
		h = 12.+1.3*sin(clock*1.4)
	elif state.recovery:
		h = 7.6+1.6*sin(clock*4)
	var target := Vector3(dest.x,h,dest.y)
	keeper.position = keeper.position.move_toward(target,dt*11.) if dt else target
	var turn := -.44*sin(clock*.76)
	if state.lure >= 0:
		var face := Game.CENTER-flyer
		if face.length() > 2.:
			turn = atan2(face.x,face.y)
	keeper.rotation.y = lerp_angle(keeper.rotation.y,turn,Body.motion_blend(dt*.16))
	_signals(state,role,holders)
	for i in wings.size():
		wings[i].rotation.z = (-1 if i<5 else 1)*(.21+.32*sin(clock*3-i%5*.48)+.73*fold)
	for i in 4:
		wounds[i].material_override = finish(ICE if i < state.healed or state.stage == 3 else ROSE,2)
		for j in 7:
			var segment := tendrils[7*i+j]
			segment.rotation.x = -.68 if j == 0 else .22*sin(clock*4+i-.7*j)
			segment.rotation.y = (1.5-i)*.27 if j == 0 else .14*cos(clock*3-.65*j)
	for eye in eyes:
		eye.material_override = finish(ROSE if state.stage == 2 and state.lure < 0 else PEARL,3)
		eye.scale.y = .76-.69*pow(maxf(0,sin(clock*1.52)),64)
