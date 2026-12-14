extends Node3D

const Passage = preload("res://passage.gd")
const Atrium = preload("res://atrium.gd")
const Art = preload("res://passage_art.gd")
const Landscape = preload("res://passage_landscape.gd")
const PALETTE := Art.PALETTE
const ALERT := Color("ff3852")
const INK := Color("11374a")
const ROLES := ["Human", "Robot"]
var hint_state := []
var together := false
var mechanism := Art.new()
var arch_open := false
var enemy := Node3D.new()
var core: MeshInstance3D
var nests: Array[MeshInstance3D] = []
var beacon: OmniLight3D
var blades: Array[MeshInstance3D] = []
var time := 0.0
var stage := -1
var hint := -1
var hint_until := 0
var runes: Array[Label3D] = []
var plaque: Label3D
var line := ""
var line_until := 0
var data: Passage
var role: int
const ARCHIVE := "ARCHIVE   /   Iri. I taught her to call my name when she was afraid. I never taught her when to stop."
const ARCHIVE_SECONDS := 14.
var archive_left := 0.
var finale := false
var shelter := StandardMaterial3D.new()
var burst: MeshInstance3D
var aid: MeshInstance3D
var last_count := 0
var landing: Landscape.Landing
var crossing: Landscape
var moment := -1

func piece(mesh: Mesh, pos: Vector3, size: Vector3, color: Color, power := 0.0, parent: Node3D = self) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.4
	mat.emission_enabled = power > 0
	mat.emission = color
	mat.emission_energy_multiplier = power
	node.material_override = mat
	node.position = pos
	node.scale = size
	parent.add_child(node)
	return node

func inscription(pos: Vector3, text: String, color: Color, size := 36) -> Label3D:
	var label := Label3D.new()
	add_child(label)
	label.text = text
	label.position = pos
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = size
	label.modulate = color
	label.outline_size = 10
	label.pixel_size = 0.009
	label.visibility_range_end = 14
	label.visibility_range_end_margin = 3
	label.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	label.double_sided = true
	return label

func point(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x,y,p.y)

func build(state: Passage, player: int) -> void:
	data = state
	role = player
	add_child(mechanism)
	mechanism.build(data,shelter,role)
	for i in 4:
		var p := data.key_position(role,i)
		inscription(point(p,2.0),Passage.NAMES[i],PALETTE[role],36)
		var s := 1 if i%2==0 else -1
		var rune := inscription(Vector3(s*1.8,1.39,Passage.CROSS[i]+.45),str(i+1),PALETTE[i%2],66)
		rune.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		runes.append(rune)
	var code := PackedStringArray()
	for key in Passage.KEYS[1-role]:
		code.append(Passage.NAMES[key])
	var receiver := "ROBOT" if role == 0 else "HUMAN"
	var x := -6.42 if role==0 else 6.42
	var sign_pos := Vector3(x,Art.SIGN_HEIGHT,Passage.DOORS[0]+.26)
	plaque = inscription(sign_pos,"FOR THE " + receiver + "\n" + "  ·  ".join(code),PALETTE[1-role],51)
	plaque.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	plaque.visibility_range_end = 28
	plaque.modulate.a = 0.
	aid = piece(TorusMesh.new(),Vector3.ZERO,Vector3.ONE,PALETTE[1-role],2.0)
	aid.visible = false
	shelter.albedo_color = Color("427870")
	shelter.emission_enabled = true
	shelter.emission = Color("b2ffdc")
	var length: float = Passage.TERRACE-Passage.DOORS[2]
	for side in [-1,1]:
		var edge := Vector3(side*Passage.RIB_HALF_WIDTH,.018,Passage.TERRACE-length*.5)
		piece(BoxMesh.new(),edge,Vector3(.065,.025,length),INK).material_override = shelter
	add_child(enemy)
	core = piece(SphereMesh.new(),Vector3.ZERO,Vector3.ONE*.72,ALERT,1.2,enemy)
	beacon = OmniLight3D.new()
	beacon.omni_range = 6.
	beacon.light_energy = 3.
	enemy.add_child(beacon)
	for i in 9:
		var blade := piece(SphereMesh.new(),Vector3.ZERO,Vector3(.38,1.13,.46),Color("552144"),.24,enemy)
		piece(SphereMesh.new(),Vector3(0,.28,0),Vector3(.42,.48,1.01),Color("d74859"),.51,blade)
		piece(SphereMesh.new(),Vector3(0,.52,0),Vector3(.36,.14,.36),Color("ffb267"),1.1,blade)
		blades.append(blade)
	var wave := TorusMesh.new()
	wave.inner_radius = .955
	burst = piece(wave,Vector3.ZERO,Vector3.ONE,ALERT,1.6)
	for i in 4:
		nests.append(piece(wave,point(Passage.NESTS[i],.04),Vector3(1.63,.13,1.63),Color("9c657f"),.4))

func say(text: String, seconds := 8) -> void:
	line = text
	line_until = Time.get_ticks_msec()+seconds*1000

func travel_beat() -> int:
	var j := data.journey
	if data.victory:
		return 6
	if j.flight == j.DURATION:
		return 5
	if j.flight:
		return 4 if j.flight >= j.DURATION/2 else 3
	if j.joined():
		return 2
	return 1 if j.choice() else 0

func question() -> Array:
	if data.journey.active:
		var j := data.journey
		return [3,travel_beat(),j.picks[0],j.picks[1],j.lines[0],j.lines[1]]
	match data.stage:
		0: return [0,data.counts[0],data.counts[1]]
		1: return [1,data.lifted,data.opened]
		2: return [2,together,data.defeated,data.marked,data.health.has(0),data.epoch]
		_: return [3,data.victory]

func request_hint() -> void:
	if data.victory:
		return
	archive_left = 0.
	hint_state = question()
	hint = mini(hint+1,2)
	hint_until = Time.get_ticks_msec()+12500

func guidance() -> String:
	var j := data.journey
	if j.active:
		if not j.choice():
			return ["Watch the two hanging lights.", "You can change your mind until you agree.",
				"Both use the same frame. Moon is on the left and Star on the right as you approach."][hint]
		if not j.joined():
			var bank := j.lines[0] if j.lines[0] else j.lines[1]
			var next := "Take different paths. Use the wheel halfway round your side."
			if bank:
				next = "%s, take the %s path from the frames and use its wheel." % [
					ROLES[j.lines.find(0)],"right" if bank < 0 else "left"]
			return ["Follow the strands around the heart.", "Two lines to the boat. One each.", next][hint]
		if not j.flight:
			return ["The two paths meet again.", "The boat needs both of you.",
				"Follow the lit edges to the boat and walk onto its central circle together."][hint]
		if j.flight < j.DURATION:
			return "Look back through the ribs. You can move freely on deck."
		return ["Follow the little light.", "The shore is within reach.",
			"Both walk off the front of the boat to the far edge of the landing."][hint]
	match data.stage:
		0:
			var other := 1-role
			var next := data.counts[other]
			var clue := "Ask %s for word %d. Play that name on your side." % [ROLES[other],data.counts[role]+1]
			if next < 4:
				clue = "Tell %s to play %s next on their side." % [ROLES[other], Passage.NAMES[Passage.KEYS[other][next]]]
			return ["Whose name is above the inscription?", "Each of you can read the other's music.", clue][hint]
		1:
			if not data.lifted:
				return ["Look beneath the low arch.", "Only Robot fits through. The two discs work together.",
					"Human, stand on the near amber disc. Robot, go under to the far jade disc."][hint]
			var side := data.opened%2
			return ["Look where the bright thread crosses the divide.", "A disc on one side lowers a rib on the other.",
				"%s, step on the %s disc on the %s as you face the far gate." % [ROLES[side],
				["first","second"][int(data.opened/2.0)],["left","right"][side]]][hint]
		2:
			if data.rescue:
				return "The signals will return together. Your work here will hold."
			if data.health.has(0):
				return ["Look for a flickering ring.", "A close companion can restore a signal.",
					"%s, stand beside your companion and use Revive." % ROLES[1-data.health.find(0)]][hint]
			if not together and not data.countdown:
				return ["The rib continues beyond the bridge.", "She waits for both of you.",
					"Both walk past the start of the centre rib into the feeding vault."][hint]
			var where: String = ["near left","far right","far left","near right"][data.defeated]
			return ["Watch the visitor when one of you stands on the centre rib.",
				"One can shelter both on the rib while the other marks or dislodges.",
				"%s, approach the %s nest from the entrance and use %s. %s can brace the rib." % [
				ROLES[data.attacker()],where,"Dislodge" if data.marked else "Mark",ROLES[1-data.attacker()]]][hint]
		_:
			return ["Look beyond the last arch.", "She needs to hear both sets of footsteps.",
				"Walk together to the very end of the causeway."][hint]

func update(delta: float, players: PackedVector2Array) -> void:
	time += delta
	# Bring up the lettering as the chapter title fades. A reader who walks
	# straight to the instrument or resumes a phrase need never wait for it.
	if plaque.modulate.a < 1.:
		var reading := players[role].y <= 2.5 or data.counts[0]+data.counts[1] > 0
		plaque.modulate.a = 1. if reading else smoothstep(3.2,3.9,time)
	together = data.together(players)
	if hint_until and (Time.get_ticks_msec() >= hint_until or hint_state != question()):
		hint_until = 0
	if stage != data.stage:
		stage = data.stage
		hint = -1
		hint_until = 0
		say([
			"FLIGHT LOG   /   We were following a distress call. Then the ground drew breath.",
			"ROBOT   /   I can feel her breathing through the floor.",
			"BIOSCAN   /   Something is feeding here.",
			"ROBOT   /   Did you feel that too? She drew a breath, right under our feet."
		][stage])
	if data.lifted != arch_open:
		arch_open = data.lifted
		if get_parent() is Atrium:
			get_parent().lifted = arch_open
		hint = -1
		hint_until = 0
		if arch_open and stage == 1 and not data.opened:
			say("HUMAN   /   It moved. All that weight, and we barely touched it.", 5)
	mechanism.update(data,role,players,delta)
	if data.stage >= 2 and get_parent() is Atrium and (not data.victory or data.journey.active):
		if not crossing:
			crossing = Landscape.new()
			add_child(crossing)
			crossing.build(get_parent(),data.journey,landing)
		crossing.advance(delta,-players[role].y,-minf(players[0].y,players[1].y))
	if data.journey.active and not data.victory and moment != travel_beat():
		moment = travel_beat()
		hint = -1
		say([
			"ROBOT   /   She’s lost. Can we make her a light her family will see?",
			"HUMAN   /   My sister and I cut moons from old maps. We hung them in our window."
				if data.journey.choice() == data.journey.MOON else
				"HUMAN   /   My sister and I cut stars from old maps. Four points each.",
			"ROBOT   /   Look back at the nests. She’s got company.",
			"ROBOT   /   If you lost me, how long would you look?",
			"HUMAN   /   Until I found you.",
			"ROBOT   /   There she goes."
		][moment])
	if not finale and (data.victory or (moment == 5 and -players[role].y >= data.journey.END-3.)):
		finale = true
		archive_left = ARCHIVE_SECONDS
	archive_left = maxf(0.,archive_left-delta)
	for i in 4:
		runes[i].visible = i >= data.opened
		var healed := i < data.defeated
		nests[i].material_override.emission = Color("7cf7d5") if healed else ALERT
		nests[i].material_override.emission_energy_multiplier = .81 if healed else (.64 if i==data.defeated else .13)
	aid.visible = data.health[1-role] == 0
	aid.position = point(players[1-role],0.09+0.035*sin(time*4))
	aid.scale = Vector3(1,0.2,1)*(1.35+0.3*sin(time*4))
	enemy.visible = stage == 2
	burst.visible = enemy.visible and data.countdown > 0 and not data.sheltered(players)
	if enemy.visible:
		shelter.emission_energy_multiplier = 1.2 if data.sheltered(players) else .18
		enemy.position = point(Passage.NESTS[data.defeated],1.55+0.22*sin(time*3))
		var tint: Color = PALETTE[data.attacker()] if data.marked else ALERT
		beacon.light_color = tint
		core.material_override.albedo_color = tint
		core.material_override.emission = tint
		for i in 9:
			var a := TAU*i/9+time*0.7
			var limb := blades[i]
			var reach := .8 if data.marked else .55
			var curl := .74*sin(3*a+time)
			limb.position = Vector3(sin(a),cos(a),curl)*(reach+.08*sin(5*time))
			limb.rotation.x = curl
			limb.scale.y = .69 if data.marked else 1.08
			limb.rotation.z = -a
		var u := clampf(1-data.countdown/180.0,0,1)
		burst.visible = burst.visible and u>0
		burst.position = enemy.position.lerp(point(players[data.victim()],0.35),u)
		burst.scale = Vector3.ONE*(0.2+u*0.8)
	if data.counts[role] < last_count:
		say("The sequence broke. Listen to your companion and try again.",4)
	last_count = data.counts[role]

func caption() -> String:
	if archive_left > 0.:
		return ARCHIVE
	if Time.get_ticks_msec() < hint_until and hint_state == question() and not data.victory:
		return "HINT    /    " + guidance()
	if Time.get_ticks_msec() < line_until:
		return line
	return ""

func prompt(players: PackedVector2Array, key: String) -> String:
	var pos := players[role]
	var j := data.journey
	if j.active and not data.victory:
		if not j.choice():
			var cut := j.nearest(pos)
			if cut and cut != j.picks[role]:
				return "[ %s ]   Choose %s   ·   Agree on one lantern" % [key,j.NAMES[cut]]
			if j.picks[role]:
				var other: String = j.NAMES[j.picks[1-role]]
				return "You chose %s   ·   %s" % [j.NAMES[j.picks[role]],
					"Waiting for your companion" if not other else "They chose "+other+"   ·   Either can change"]
			if j.picks[1-role]:
				return "They chose %s   ·   Visit either frame" % j.NAMES[j.picks[1-role]]
			return "Choose a lantern together   ·   Moon or Star"
		if not j.joined():
			if j.lines[role]:
				return "Line released   ·   Your companion has the other wheel"
			var bank := j.line_at(pos)
			if bank:
				return "Take the other path" if bank == j.lines[1-role] else "[ %s ]   Release the line" % key
			return "One path each   ·   Find the two wheels"
		if not j.flight:
			return "Waiting for your companion" if pos.y <= -j.DOCK+2.5 else "Board together"
		return "Step ashore together" if j.flight == j.DURATION else ""
	match data.stage:
		0:
			if data.counts[role] == 4:
				return "Your phrase is complete. Help your companion finish theirs."
			var nearby := data.nearest_key(role,pos)
			var action := "[ %s ]   %s" % [key,Passage.NAMES[nearby]] if nearby >= 0 else "Read the inscription on your side"
			return "%s      ·      %d / 4" % [action,data.counts[role]]
		1:
			if not data.lifted:
				if pos.distance_to(Passage.LIFTS[role]) < 1.32:
					return "Rib braced   ·   Waiting for the other side"
				if pos.y > -10:
					return "Follow the causeway"
				return "Amber brace" if role == 0 else "Jade brace"
			if pos.y > -23:
				return "Follow the causeway"
			return "Ribs cleared   ·   %d / 4" % data.opened
		2:
			if data.rescue:
				return "Signal fading…"
			if data.health[role] == 0:
				return "Down    ·    Call your companion over"
			if data.health[1-role] == 0:
				return "Approach your companion    ·    [ %s ]  Revive" % key
			if not data.countdown and not data.together(players):
				return "Reach the next terrace together"
			var safe := data.sheltered(players)
			var pulse := "Pulse in %ds" % ceili(data.countdown/60.0)
			if safe:
				pulse = "Both sheltered"
			elif not data.countdown:
				pulse = "At rest"
			var action := "Dislodge" if data.marked else "Mark"
			if role == data.attacker():
				var close := pos.distance_to(Passage.NESTS[data.defeated]) <= Passage.REACH
				action = "[ %s ]  %s" % [key,action] if close else "Approach to " + action.to_lower()
			else:
				action = "%s can %s" % [ROLES[1-role],action.to_lower()]
			return "Vitality %d / 4     ·     %s     ·     %s" % [data.health[role],action,pulse]
		_:
			return "End of the first passage" if finale else "Approach the far edge together"
