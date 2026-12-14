extends Node3D

# One slow circulation with a small intake followed by a much longer release.
const PERIOD := preload("res://session.gd").PULSE_MS*.001
const SCHOOL := 7
const TINT := Color("69ffe0")
const Fins = preload("res://pulse_fins.gdshader")

var previous := -1.
var singer: OmniLight3D
var material := ShaderMaterial.new()
var current := AudioStreamPlayer3D.new()
var light: Array[OmniLight3D] = []
var water: Environment
var ambient: Color
var energy: float
var haze: Color
var lanes: Array[Vector4] = []
static var call_sound: AudioStreamWAV

# Centre and scale of each clear volume. A school spans about fourteen
# metres at full size. Keep the small ones inside the vaults, above signs
# and moving parts. Long climbs and descents have their own height profiles.
func _channels(region: String) -> void:
	match region:
		"passage":
			lanes = [Vector4(-4.4,5.45,-4.7,.64),Vector4(4,6.6,-35,.78),Vector4(-3,6,-66,.87),Vector4(0,5,-87,.6)]
		"grove":
			lanes = [Vector4(-1,4.5,-5.7,.94),Vector4(-14,5,-34,1.2),Vector4(16,6,-40,1.1),
				Vector4(-5,5.5,-74,1.2),Vector4(26,-4,-104,1.)]
		"rain":
			lanes = [Vector4(4,8,-11,.84),Vector4(-4,10,-25,.86),Vector4(0,16,-50,1.45)]
		"prism":
			for i in 4:
				for s in [-1,1]:
					lanes.append(Vector4(s*8,5.7,-12-i*34,.8))
		"aerie","wing":
			for i in (6 if region == "aerie" else 4):
				lanes.append(Vector4(6*(2*(i%2)-1),7+i*10,-12-i*36,1.))
		"silk":
			lanes = [Vector4(-6,6,-6,.72),Vector4(6,7,-17,.82),Vector4(0,6,-33,1.)]
		"whistle":
			lanes = [Vector4(-5,7,-11,.74),Vector4(0,9,-36,1.1),Vector4(-5,7,-63,.84)]
		"cochlea":
			lanes = [Vector4(-4,8,0,1.),Vector4(5,8,-15,.8)]
		"loom":
			for i in 6:
				lanes.append(Vector4(10*(2*(i%2)-1),6.-i*4.14,-14-i*36,.88))
		"clock":
			lanes = [Vector4(-21,7,9,1.13),Vector4(21,7,9,1.13),Vector4(0,4,-24,1.1)]
		"eclipse":
			lanes = [Vector4(-16,4,-12,.65),Vector4(16,5,-9,.65),Vector4(3,-3,16,.68)]
		"highstreet":
			lanes = [Vector4(-7,17,14,1.),Vector4(6,18,0,.85)]
		"tide":
			for i in 4:
				lanes.append(Vector4(0,7,-12-i*48,1.15))
		"lowstreet":
			lanes = [Vector4(13,16,-1,.72),Vector4(4,6,-4,.5),Vector4(-10,7,-15,.56)]
		"berth":
			lanes = [Vector4(-4.5,4.47,2.1,.38)]
		"springs":
			lanes = [Vector4(3,5.3,-1.9,.64),Vector4(-1,6,-13,.68),Vector4(-2,4,-34,.92)]
		"resonance":
			for i in 4:
				lanes.append(Vector4(-6,8,-12-i*37,.86))
		"helm":
			lanes = [Vector4(-16,6,-7,1.1),Vector4(16,7,-12,1.1)]
		"wake","horizon":
			lanes = [Vector4(-11,6,-12,1.2),Vector4(20,9,-11,.79)]
			if region == "wake":
				lanes.append(Vector4(0,7,-39,1.35))

func build(region: String) -> void:
	_channels(region)
	water = get_world_3d().environment
	preload("res://canopy.gd").new().build(self,region,water)
	ambient = water.ambient_light_color
	energy = water.ambient_light_energy
	haze = water.fog_light_color
	var school := MultiMesh.new()
	school.transform_format = MultiMesh.TRANSFORM_3D
	school.mesh = _ray()
	school.instance_count = SCHOOL*lanes.size()
	for i in lanes.size():
		var lane := lanes[i]
		var center := Vector3(lane.x,lane.y,lane.z)
		var frame := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*lane.w),center)
		for j in SCHOOL:
			school.set_instance_transform(i*SCHOOL+j,frame)
		var glow := OmniLight3D.new()
		glow.light_color = TINT
		glow.light_specular = .16
		glow.omni_range = 19.*lane.w
		glow.light_energy = 0.
		glow.position = center
		add_child(glow)
		light.append(glow)
	var fish := MultiMeshInstance3D.new()
	material.shader = Fins
	fish.multimesh = school
	fish.material_override = material
	fish.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fish)
	if not call_sound:
		call_sound = _call()
	current.stream = call_sound
	current.unit_size = 13.
	current.volume_db = -16.
	current.max_db = -16.
	add_child(current)

static func beat(t: float) -> float:
	var first := smoothstep(0.,1.05,t)*(1.-smoothstep(1.05,2.45,t))
	var second := smoothstep(1.7,3.45,t)*(1.-smoothstep(3.45,7.4,t))
	return .48*first+second

func nearest(point: Vector3) -> OmniLight3D:
	var best := light[0]
	for source in light:
		if point.distance_squared_to(source.position) < point.distance_squared_to(best.position):
			best = source
	return best

func update(listener: Vector3, quiet: bool, now: float) -> float:
	var t := fposmod(now,PERIOD)
	var swell := beat(t)
	var phase := TAU*t/PERIOD
	var breath := .035*(1.-cos(4.*phase))
	var angle := phase-.63+.46*sin(phase-.63)
	material.set_shader_parameter("phase",phase)
	material.set_shader_parameter("angle",angle)
	material.set_shader_parameter("swell",swell)
	water.ambient_light_energy = energy*(1.+breath+.34*swell)
	water.ambient_light_color = ambient.lerp(TINT,.39*swell)
	water.fog_light_color = haze.lerp(TINT,.16*swell)
	for i in lanes.size():
		var lane := lanes[i]
		var source := light[i]
		source.position.x = lane.x+5.*lane.w*sin(angle)
		source.position.z = lane.z-1.6*lane.w*cos(angle)
		source.light_energy = 5.4*lane.w*lane.w*swell
	# Start only on a crossing. Mounting a scene midway through a breath
	# must not replay the attack, or mask a listening prompt.
	if quiet and current.playing:
		current.stop()
	elif not quiet and previous >= 0. and floor(now/PERIOD) > floor(previous/PERIOD) and t < 1.:
		singer = nearest(listener)
		current.position = singer.position
		current.play(t)
	elif current.playing:
		current.position = singer.position
	previous = now
	return swell

# Swept membranes meet at the spine. The fins and two streamers flex
# independently in the vertex shader, in one opaque draw for the whole shoal.
func _ray() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := -1
	for s in [-1,1]:
		for i in 9:
			var u := i/8.
			var ridge := pow(1.-u,2.)
			var leading := Vector3(s*.76*u,.15*ridge-.075*u,-.5+.64*u*u)
			var trailing := leading+Vector3(0,-.07*ridge,.89*ridge+.13*(1.-u))
			for j in 5:
				var v := j*.25
				var p := leading.lerp(trailing,v)
				p.y += .11*sin(PI*v)*(1.-u)
				st.set_uv(Vector2(u,v))
				st.add_vertex(p)
				n += 1
				if i and j:
					for k in [n-6,n-5,n,n-6,n,n-1]:
						st.add_index(k)
		for i in 9:
			var t := i/8.
			for edge in 2:
				st.set_uv(Vector2(-1.,t))
				st.add_vertex(Vector3(s*(.044+.2*t),.105-.1*t+(.065-.04*t)*edge,.22+1.25*t))
				n += 1
				if i and edge:
					for k in [n-3,n-2,n,n-3,n,n-1]:
						st.add_index(k)
	var mesh := st.commit()
	mesh.custom_aabb = AABB(Vector3(-8,-3,-5),Vector3(16,7,10))
	return mesh

# A low, descending double call. Generate once, with no looping sound bed
# or high harmonics to compete with the instruments.
static func _call() -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 12000
	var samples := PackedByteArray()
	samples.resize(clip.mix_rate*15)
	var phase := 0.
	for i in samples.size()/2:
		var t := float(i)/clip.mix_rate
		var envelope := beat(t)
		phase += TAU*(74.+19.*envelope-16.*smoothstep(2.,6.,t)+.7*cos(t*6.))/clip.mix_rate
		var tone := .54*sin(phase)+.24*sin(2.*phase)+.16*sin(3.01*phase+sin(t*4.))
		samples.encode_s16(i*2,int(20300.*envelope*tone))
	clip.data = samples
	return clip
