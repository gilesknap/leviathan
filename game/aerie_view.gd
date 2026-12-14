extends Node3D

const Aerie = preload("res://aerie.gd")
const NAMES := ["Human","Robot"]
const VOICES := [
	"IRI   /   We’re inside a breath. Those little sails sleep on it, sometimes for years.",
	"ROBOT   /   The wind took my weight.    HUMAN   /   I’ve still got your hand.",
	"IRI   /   If you can hear the high part, you’re standing where my sister used to stand.",
	"HUMAN   /   They’re turning with us.    ROBOT   /   I think we’re the flock now."
]
const MEMORIES := [
	"IRI   /   My sister could whistle through a blade of grass. I had to build a whole machine.",
	"IRI   /   She carried my machine to school every day. I only found out when the strap broke.",
	"IRI   /   We kept a nest here for a bird with a crooked wing. It left before she got to see it fly.",
	"IRI   /   She asked if it looked frightened. I told her it looked busy.",
	"IRI   /   It came back with a little one today. Two perfectly straight wings.",
	"IRI   /   I held the recorder up to the wind. All you can hear is me laughing."
]
var data: Aerie
var rendered_players := PackedVector2Array()
var role: int
var art := preload("res://aerie_art.gd").new()
var labels: Array[Label3D] = []
var signal_light: Label3D
var last_stage := -1
var last_pages := 0
var last_puzzle := []
var behind := false
var taut := 0
var hint := 0
var line := ""
var duration := 0.0
var breeze := AudioStreamPlayer.new()
var reply := AudioStreamPlayer.new()
var last_note := -1
var grips: Array[Label3D] = []
var edges: Array[Label3D] = []

func sign_at(p: Vector3, text: String, limit: float) -> Label3D:
	var label := Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.text = text
	label.font_size = 44
	label.outline_size = 10
	label.pixel_size = .007
	label.position = p
	label.visibility_range_end = limit
	add_child(label)
	return label

func wind() -> void:
	# A low filtered rustle shifts between ears on the ascent.
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 16000
	sound.stereo = true
	sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sound.loop_end = 48000
	var bytes := PackedByteArray()
	bytes.resize(sound.loop_end*4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 441
	var slow := Vector2.ZERO
	var fast := Vector2.ZERO
	for i in sound.loop_end:
		var t := TAU*i/sound.loop_end
		var noise := Vector2(rng.randf()-.5,rng.randf()-.5)
		fast = fast.lerp(noise,.19)
		slow = slow.lerp(noise,.045)
		var s := (fast-slow)*minf(1.,minf(i,sound.loop_end-i)/480.)*32000
		bytes.encode_s16(i*4,int(s.x*(.7+.28*sin(t))))
		bytes.encode_s16(i*4+2,int(s.y*(.7-.28*sin(t))))
	sound.data = bytes
	breeze.stream = sound
	breeze.volume_db = -34
	add_child(breeze)
	breeze.play()
	# The flock whistles back the second duet over the five-second ride.
	var whistle := AudioStreamWAV.new()
	whistle.format = AudioStreamWAV.FORMAT_16_BITS
	whistle.mix_rate = 16000
	var samples := PackedByteArray()
	samples.resize(26000)
	for i in 13000:
		var t := i/16000.
		var wave := sin(TAU*330*t+.27*sin(33*t))
		samples.encode_s16(i*2,int(9200*wave*smoothstep(0,.07,t)*exp(-6*t)))
	whistle.data = samples
	reply.stream = whistle
	reply.max_polyphony = 2
	add_child(reply)

func build(state: Aerie, player: int) -> void:
	data = state
	role = player
	last_pages = data.pages
	add_child(art)
	art.build()
	wind()
	for i in Aerie.SUMMIT:
		var y := Aerie.RISE*i
		sign_at(Vector3(Aerie.throat(i,role),y+1.07,-i*Aerie.PITCH-6.7),["High rib","Hollow rib"][role],9)
		if i in Aerie.NESTS:
			var q := Aerie.nest(i,role)
			sign_at(Vector3(q.x,y+1.25,q.y),"Iri",8)
	for n in 3:
		labels.append(sign_at(Vector3.ZERO,"",11))
	signal_light = sign_at(Vector3.ZERO,"",16)
	for side in 2:
		var p := Aerie.perch(side)
		var grip := sign_at(Vector3(p.x,1.45,p.y-art.deck.position.z),NAMES[side],15)
		grip.reparent(art.deck,false)
		grips.append(grip)
		var edge := sign_at(Vector3(Aerie.center(side),1.25,-10),NAMES[side]+" cleat",14)
		edge.reparent(art.deck,false)
		edges.append(edge)
	update(0,data.checkpoint())

func title(n: int) -> String:
	if data.stage == 1:
		return str(Aerie.LOADS[role][n])
	return Aerie.NOTES[n]

func update(delta: float, players: PackedVector2Array) -> void:
	duration -= delta
	if data.stage != last_stage:
		last_stage = data.stage
		line = VOICES[data.stage]
		duration = 8
	if last_pages != data.pages:
		last_pages = data.pages
		if data.last_record%2 == role or duration <= 0 or not line.begins_with("HINT"):
			line = MEMORIES[data.last_record]
			duration = 9
	taut = 0
	for side in 2:
		grips[side].visible = not data.released & (1<<side)
		edges[side].visible = not data.ascent
		if data.released & (1<<side) and Aerie.draw(side,players[side]) == Aerie.DRAW:
			taut |= 1<<side
	behind = shelf_at(players[role]) < data.shelf
	var puzzle := [data.shelf,data.beat,data.selected[0],data.selected[1],data.released,taut,behind]
	if last_puzzle != puzzle:
		last_puzzle = puzzle
		hint = 0
		if line.begins_with("HINT"):
			duration = 0
	if data.ascent and not art.flight:
		line = "ROBOT   /   We’re lighter than a feather.    HUMAN   /   Look who’s coming with us."
		duration = 7
	art.respond(data,players if rendered_players.is_empty() else rendered_players,delta)
	if data.ascent and not data.victory:
		var note := floori(art.flight*Aerie.MELODY[1].length())
		if note != last_note:
			last_note = note
			var pitch := int(Aerie.MELODY[1][note])-1
			var voice := 1. if Aerie.PARTS[1][note] == "H" else 1.5
			reply.pitch_scale = voice*pow(2.,[0,4,7][pitch]/12.)
			reply.play()
	var marked := data.nearest(role,players[role]) if data.stage == 2 else data.selected[role]
	for n in 3:
		var label := labels[n]
		label.visible = data.stage < 3
		var p := Aerie.string_at(data.shelf,role,n)
		label.position = Vector3(p.x,data.shelf*Aerie.RISE+1.75,p.y-.5)
		label.text = title(n)
		if data.stage == 1 and role == 1 and Aerie.JAMMED[data.shelf-1] == n:
			label.text += "  ×"
		if marked == n:
			label.text += "  •"
		label.modulate = Color.WHITE if marked == n else Color("fff0c2")
	var here := players[role]
	var d := fposmod(-here.y,Aerie.PITCH)
	var flying := (here.y < 0 and d > 16 and d < 34) or (data.ascent and not data.victory)
	breeze.volume_db = move_toward(breeze.volume_db,-9 if flying else -30,delta*14)
	signal_light.visible = here.y < 0 and -here.y < data.shelf*Aerie.PITCH and d >= 8 and d < 16
	signal_light.position = Vector3(Aerie.center(role),floorf(-here.y/Aerie.PITCH)*10+2.25,here.y+d-16)
	signal_light.text = "Ride the wind"

func hud_obstacle() -> Rect2:
	return Rect2()

func attempted(p: Vector2) -> void:
	for shelf in Aerie.NESTS:
		var index := 2*Aerie.NESTS.find(shelf)+role
		if data.records & (1<<index) and p.distance_to(Aerie.nest(shelf,role)) < 1.5:
			line = MEMORIES[index]
			duration = 9
			return
	var n := data.nearest(role,p)
	if n < 0:
		return
	if data.stage == 1 and role == 1 and n == Aerie.JAMMED[data.shelf-1]:
		line = "That vent is sealed. The weight hasn’t moved."
	elif data.stage == 2 and data.turn() != role:
		line = "The other voice comes in here. The phrase holds."
	elif data.stage == 2 and n != data.answer(role):
		line = "The pitch slips. The phrase holds."
	else:
		return
	duration = 4

func clue() -> String:
	match data.stage:
		0:
			return NAMES[1-role]+"’s note   /   "+Aerie.NOTES[data.answer(1-role)]
		1:
			if role == 0:
				return "Target load   /   %d" % Aerie.TOTAL[data.shelf-1]
			return "Sealed vent   /   %d" % Aerie.LOADS[1][Aerie.JAMMED[data.shelf-1]]
		2:
			var duet := data.shelf-Aerie.START[2]
			var score := "Voices   /   " if role == duet else "Notes   /   "
			for j in Aerie.PARTS[duet].length():
				var item: String = Aerie.PARTS[duet][j]
				if role != duet:
					item = Aerie.NOTES[int(Aerie.MELODY[duet][j])-1]
				score += ("[ "+item+" ]" if j == data.beat else item)+"   "
			return score.strip_edges()
	return ""

func request_hint() -> void:
	if data.ascent:
		return
	hint = mini(3,hint+1)
	duration = 12
	line = "HINT   /   "
	if behind:
		line += "Beyond the lit arch, walk between the two bright posts. Keep walking into the wind to reach the next shelf."
	elif hint == 1:
		line += ["Whose name is written beside the note?",
			"One scale has a target. One vent has a slack string.",
			"One score has voices, the other has notes. Look at the brackets.",
			"Two handles share a spindle. Follow the inlaid tracks out to the cleats."][data.stage]
	elif hint == 2:
		line += ["Tell your partner their note. They can read yours.",
			"Tell each other the target and sealed vent. Add one weight from each side.",
			"Pair the bracketed voice (H or R) with the bracketed note. The other voice stands on the opposite pitch.",
			"Each take a handle and walk apart. Both lines must stretch out at once. There’s no timer."][data.stage]
	elif data.stage == 3:
		var side := 1-role if taut & (1<<role) else role
		if not data.released & (1<<side):
			line += NAMES[side]+", take your handle at the centre of the top deck."
		else:
			line += NAMES[side]+", walk out to your named cleat on the deck and stay there."
	elif data.stage == 2:
		var n := data.answer(data.turn())
		line += NAMES[data.turn()]+" plays "+title(n)+". "+NAMES[1-data.turn()]+" stands on "+title(2-n)+"."
	else:
		var side := 1-role if data.selected[role] == data.answer(role) else role
		var n := data.answer(side)
		if data.stage == 1:
			line += "%s sets weight %d." % [NAMES[side],Aerie.LOADS[side][n]]
		else:
			line += NAMES[side]+" plays "+Aerie.NOTES[n]+"."

func caption() -> String:
	return line if duration > 0 else ""

func shelf_at(p: Vector2) -> int:
	return maxi(0,floori((-p.y+2)/Aerie.PITCH))

func prompt(players: PackedVector2Array, key: String) -> String:
	var p := players[role]
	var use := "[ %s ]   " % key
	var i := shelf_at(p)
	var d := -p.y-i*Aerie.PITCH
	if i in Aerie.NESTS and p.distance_to(Aerie.nest(i,role)) < 1.5:
		return use+"Listen at the nest"
	if i == Aerie.SUMMIT:
		if data.ascent:
			return "The whole deck is singing"
		if not data.released & (1<<role):
			return use+"Take the line" if p.distance_to(Aerie.perch(role)) <= 1.6 else "Twin handles   /   Centre spindle"
		var status := ["Human slack","Robot slack"]
		for side in 2:
			if taut & (1<<side):
				status[side] = NAMES[side]+" taut"
		var action := "Holding the line" if taut & (1<<role) else "Walk to draw the line"
		return action+"   /   "+"   ·   ".join(status)
	if d < 8:
		return ["High rib","Hollow rib"][role]+"   /   "+("Through the arch" if absf(Aerie.throat(i,role)-p.x)<.95 else "Find the lit arch")
	if i < data.shelf:
		return "Gliding on the updraft" if d>16 else "Wind rising   /   Walk between the two bright posts"
	var n := data.nearest(role,p)
	if data.stage == 2:
		var held := data.nearest(1-role,players[1-role])
		var action := "Low pairs with High   ·   Mid pairs with Mid"
		if n >= 0 and held == 2-n:
			action = use+"Play "+title(n) if role == data.turn() else "Damping "+title(n)+"   ·   Hold here"
		elif n >= 0:
			action = "Stand opposite each other   ·   "+title(n)+" pairs with "+title(2-n)
		return clue()+"\n"+action
	var action := "Approach a string"
	if n >= 0:
		action = use+"Play "+title(n)
		if data.stage == 1:
			action = "Sealed vent" if role == 1 and n == Aerie.JAMMED[i-1] else use+"Set weight "+title(n)
		if data.selected[role] == n:
			action = "Set to "+title(n)+"   /   Move to change"
	if data.stage == 1:
		var load := 0
		for side in 2:
			if data.selected[side] >= 0:
				load += Aerie.LOADS[side][data.selected[side]]
		action += "   ·   Load %d" % load
	elif data.stage == 0 and not data.selected.has(-1):
		action += "   /   Not in harmony"
	return clue()+"\n"+action
