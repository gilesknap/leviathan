extends Node3D

const Game = preload("res://resonance.gd")
const Art = preload("res://resonance_art.gd")
const INTRO := [
	"ROBOT   /   I can feel her pulse through my feet. Every fourth beat is missing.",
	"HUMAN   /   Look under the skin. Those little lights are trying to get back into circulation.",
	"ROBOT   /   She’s sending a white cell to fight us. It’s caught in the same fever.",
	"HUMAN   /   She’s breathing all the way out.    ROBOT   /   I didn’t know I was holding mine."
]
const ROLES := ["Human","Robot"]
const COLORS := [Color("ffbd67"),Color("69ffea")]
var data: Game
var role: int
var rendered_players := PackedVector2Array()
var art := Art.new()
var map := Control.new()
var players := PackedVector2Array()
var roots: Array[MeshInstance3D] = []
var cells: Array[MeshInstance3D] = []
var receivers: Array[MeshInstance3D] = []
var sockets: Array[MeshInstance3D] = []
var wards: Array[MeshInstance3D] = []
var petals: Array[Node3D] = []
var gifts: Array[MeshInstance3D] = []
var carriers: Array[MeshInstance3D] = []
var bubble: MeshInstance3D
var beam: MeshInstance3D
var echoes: Array[MeshInstance3D] = []
var line := ""
var duration := 0.0
var hint := 0
var before := PackedInt32Array()
var was_cooled := false
var time := 0.0

func point(p: Vector2, h := 0.0) -> Vector3:
	return Vector3(p.x,h,p.y)

func sign_at(p: Vector2, words: String, tint: Color, height := 2.1) -> void:
	var label := Label3D.new()
	label.position = point(p,height)
	label.text = words
	label.pixel_size = .012
	label.font_size = 44
	label.outline_size = 12
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = tint
	label.visibility_range_end = 32
	add_child(label)

func disc(p: Vector2, color: String, radius := 1.88) -> MeshInstance3D:
	art.part(self,art.ball,point(p),Vector3(radius*2,.22,radius*2),art.finish(Art.INK))
	return art.part(self,art.ring,point(p,.13),Vector3.ONE*radius,art.finish(color,1.5))

func build(state: Game, player: int) -> void:
	role = player
	data = state
	add_child(art)
	art.build()
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(map)
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.clip_contents = true
	map.size = Vector2(204,250)
	map.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	map.position = get_viewport().get_visible_rect().size*Vector2(1,.5)-Vector2(224,125)
	map.draw.connect(_draw_map)
	for side in 2:
		var ink := Art.GOLD if side == 0 else Art.ICE
		for i in 4:
			var p := Game.bed(side,i)
			disc(p,ink)
			if side == role:
				sign_at(p,Game.NAMES[side][i],COLORS[side],2.65)
			# Fan, cup, fork and spire keep the opposite bank’s bead count.
			for j in 9:
				var a := TAU*j/9
				var r := Vector3(cos(a),0,sin(a))
				var lean := .55
				var length := 1.4
				if side == 0:
					match i:
						0:
							r = Vector3.RIGHT*sin((j-4)*.29)
							lean = 1.1
							length = 1.9
						2:
							lean = .32
							r = Vector3(signf(cos(a)),0,sin(a)*.43)
							length = 2.
						3:
							r *= .39
							lean = -.9
							length = 2.3
				var stem := art.part(self,art.ball,point(p,length*.42)+r*.82,Vector3(.29,length,.31),art.finish(Art.BLUE,.27))
				stem.rotation = Vector3(lean*r.z,0,-lean*r.x)
			for j in i+1:
				var a := TAU*j/(i+1)
				var tip := point(p,1.35)+Vector3(cos(a),0,sin(a))*.54
				if side == 0 and i != 1:
					tip = point(p,1.92)+Vector3((j-i*.5)*.69,0,0)
				art.part(self,art.ball,tip,Vector3.ONE*.54,art.finish(ink,2))
		receivers.append(art.part(self,art.ring,Vector3.ZERO,Vector3.ONE*Game.RANGE,art.finish(ink,3)))
		receivers.back().visible = false
		disc(Game.root(side),ink)
		sign_at(Game.root(side),ROLES[side]+"  /  Cradle",COLORS[side])
		roots.append(art.part(self,art.ball,point(Game.root(side),.55),Vector3(.92,1.1,.92),art.finish(Art.BLUE)))
		echoes.append(art.part(self,art.ring,point(Game.RELIC,.28+.39*side),Vector3.ONE,art.finish(ink,2)))
		carriers.append(art.part(self,art.ball,Vector3.ZERO,Vector3.ONE*.5,art.finish(ink,2.4)))
		gifts.append(disc(Game.end(side),ink))
		sign_at(Game.end(side),ROLES[side],COLORS[side])
	disc(Game.RELIC,Art.PEARL,1)
	sign_at(Game.RELIC,"Iri",Color(Art.PEARL),1.4)
	for i in 12:
		var a := i*2.4
		art.part(self,art.ball,point(Game.RELIC,.2+i*.067)+Vector3(cos(a),0,sin(a))*.29,Vector3.ONE*(.41-i*.018),art.finish(Art.PEARL,1.2))
	for i in 6:
		var p := Game.valve(i)
		var side := int(i>=3)
		var ink := Art.GOLD if side == 0 else Art.ICE
		disc(p,ink)
		sign_at(p,Game.STATIONS[i],COLORS[side])
		var step := Vector3.RIGHT if side == 0 else Vector3.BACK
		for j in 12:
			var origin := Vector3(-12,.06,p.y) if side == 0 else Vector3(p.x,.06,-72)
			art.part(self,art.ball,origin+step*(j*2),Vector3.ONE*.18,art.finish(ink,1))
	for i in 9:
		var p := Game.socket(i)
		sockets.append(disc(p,Art.BLUE,2.4))
		cells.append(art.part(self,art.ball,point(p,.61),Vector3(1.5,1.2,1.5),art.finish(Art.PEARL,2)))
	disc(Game.CENTER,Art.ICE,Game.DRINK)
	sign_at(Game.CENTER,"Spring",Color(Art.ICE),1.3)
	for i in 4:
		var p := Game.nest(i)
		wards.append(disc(p,Art.PEARL))
		sign_at(p,Game.FLOWERS[i],Color(Art.PEARL),2.6)
		var bloom := Node3D.new()
		add_child(bloom)
		bloom.position = point(p)
		petals.append(bloom)
		for j in 8+i*2:
			var a := j*TAU/(8+i*2)
			var leaf := art.part(bloom,art.ball,Vector3(cos(a),.49,sin(a))*.81,Vector3(.57,1.91,.33),art.finish(Art.VIOLET,.77))
			leaf.rotation = Vector3(.96,a+PI/2,0)
		art.part(bloom,art.ball,Vector3.UP*.7,Vector3.ONE*.83,art.finish(Art.PEARL,1.6))
	var film := art.finish(Art.ICE,.46).duplicate() as StandardMaterial3D
	film.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	film.albedo_color.a = .065
	film.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam = art.part(self,art.box,Vector3.ZERO,Vector3.ONE,art.finish(Art.ICE,1.6))
	bubble = art.part(self,art.ball,Vector3.ZERO,Vector3.ONE*5,film)
	update(0,data.checkpoint())

func say(words: String, seconds := 8.0) -> void:
	line = words
	duration = seconds

func caption() -> String:
	return line if duration > 0 else ""

func _changed(event: PackedInt32Array) -> void:
	var next_task := before.is_empty() or data.stage != before[0] or data.pair != before[2] or data.circuit != before[7] or data.healed != before[8]
	if next_task:
		hint = 0
	var regroup := not before.is_empty() and bool(data.recovery) != bool(before[11])
	var flight := before.is_empty() or data.lure != before[10] or was_cooled != data.cooled
	was_cooled = data.cooled
	if line.begins_with("HINT") and (next_task or hint == 3 or regroup or flight):
		duration = 0
	if not before.is_empty() and data.memory != before[5]:
		if data.memory == 3:
			say("IRI   /   That second sound was my own heart. For nine minutes, she slowed hers to match it.",11)
		else:
			say("IRI   /   I fell asleep here once. Listen closely. Can you hear two beats?",10)
	elif data.recovery and (next_task or data.misses != before[12]):
		say("Watch the two red trails. Those are the flowers it strikes. The spring can cool us both.")
	elif data.stage == 2 and (next_task or flight):
		if data.cooled:
			say("The cell drinks. Now it follows the ward’s reflection. Stay inside your moving rings.")
		elif data.plumes():
			say("The cell’s beating wings have torn the floor open. It shies away from those red jets.")
		elif data.lure >= 0:
			say("The cell follows the lure. Two rings linked through the spring. One for each of us.")
		elif data.healed:
			say("ROBOT   /   I see the strikes now. I’ve got the lure.    HUMAN   /   And I’ve got your ward.")
		else:
			say(INTRO[2])
	elif before.is_empty() or data.stage != before[0]:
		say(INTRO[data.stage])
	elif data.circuit != before[7]:
		say("One current restored. The golden sockets have moved.")
	elif data.farewell != before[13]:
		say("IRI   /   I can hear her again. Come up to the light.")
	before = event
	for i in 2:
		var filled := data.stage > 0 or data.planted & (1<<i)
		roots[i].material_override = art.finish(Art.PEARL,2) if filled else art.finish(Art.BLUE)
		echoes[i].visible = bool(data.memory & (1<<i))
	for i in 9:
		cells[i].visible = bool(data.board & (1<<i))
		var socket: int = Game.GOALS[mini(1,data.circuit)] & (1<<i)
		sockets[i].material_override = art.finish(Art.GOLD,2) if socket else art.finish(Art.BLUE,.35)
	bubble.visible = data.shield >= 0
	if bubble.visible:
		bubble.position = point(Game.nest(data.shield))
	for i in 4:
		var ink := Art.PEARL
		if data.stage == 2:
			if data.lure < 0 and (role != data.warder() or data.recovery) and i in Game.THREATS[data.healed]:
				ink = Art.ROSE
			if role == data.warder() and i == Game.WOUNDS[data.healed]:
				ink = Art.GOLD
			if i == data.shield and data.lure < 0:
				ink = Art.ICE
		wards[i].material_override = art.finish(ink,1.8)
	map.visible = data.stage < 3

func update(delta: float, positions: PackedVector2Array) -> void:
	players = positions
	time += delta
	duration -= delta
	# Motion on the wire is continuous. Update prompts, hints and dialogue
	# only when the task changes, not every time the cell moves.
	var event := data.snapshot()
	event[10] = data.lure
	if before != event or was_cooled != data.cooled:
		_changed(event)
	elif data.lure >= 0 and hint == 3 and duration > 0 and line.begins_with("HINT"):
		if line != "HINT   /   "+_fever_hint():
			duration = 0
	for side in 2:
		var dest := receiving(side,players) if data.stage == 1 else -1
		receivers[side].visible = dest >= 0
		if dest >= 0:
			receivers[side].position = point(Game.socket(dest),.32+.08*sin(4*time))
	var holders := players if rendered_players.is_empty() else rendered_players
	art.animate(delta,data,role,holders)
	# Once the lure takes, the ward shines through the spring to the far bed.
	beam.visible = data.stage == 2 and data.lure >= 0
	if beam.visible:
		var origin := holders[data.warder()]
		var offset := origin-Game.CENTER
		bubble.position = point(origin)
		beam.position = point(Game.CENTER,.16)
		beam.rotation.y = atan2(offset.x,offset.y)
		beam.scale = Vector3(.09,.09,maxf(.01,2*offset.length()))
	map.queue_redraw()
	for i in 2:
		echoes[i].scale = Vector3.ONE*(.83+.23*sin(art.clock*TAU-i*.7))
		carriers[i].visible = bool(data.carrying & ~data.planted & (1<<i))
		carriers[i].position = point(holders[i],2.36+.13*sin(time*3))
		if data.farewell & (1<<i):
			gifts[i].position.y = minf(8,gifts[i].position.y+delta)
	for i in 9:
		cells[i].position.y = .8+.23*sin(2*time+i)
	for i in 4:
		petals[i].scale.y = .94+.12*sin(3*time+i)
		if data.stage == 2 and data.lure < 0 and role != data.warder() and i in Game.THREATS[data.healed]:
			petals[i].scale.y += .36*sin(time*5)

func hud_obstacle() -> Rect2:
	return map.get_global_rect() if map.visible else Rect2()

func _plot(p: Vector2) -> Vector2:
	return Vector2(102,132)+(p-Vector2(0,[-19,-60,-101][data.stage]))*4.6

func _write(p: Vector2, words: String, tint := Color.WHITE, size := 13) -> void:
	map.draw_string(ThemeDB.fallback_font,p+Vector2(-94,4),words,HORIZONTAL_ALIGNMENT_CENTER,188,size,tint)

func _draw_map() -> void:
	if data.stage >= 3:
		return
	map.draw_rect(Rect2(0,0,204,250),Color("100e24e6"))
	map.draw_rect(Rect2(0,0,204,2),COLORS[role])
	var title := ""
	var footer := ""
	match data.stage:
		0:
			title = "%s’s bank   /   %s" % [ROLES[1-role],Game.NAMES[1-role][Game.CALLS[data.pair][1-role]]]
			footer = "Iri’s pearl   ·   %d / 2 beats" % [0,1,1,2][data.memory]
			for i in 4:
				_write(_plot(Game.bed(role,i)),Game.NAMES[role][i],COLORS[role])
			for side in 2:
				map.draw_arc(_plot(Game.root(side)),9,0,TAU,24,COLORS[side],2)
			_write(_plot(Game.RELIC)-Vector2(0,9),"Iri")
		1:
			title = "Current   %d / 2" % (data.circuit+1)
			footer = ["A–C   ·   eastward flow","1–3   ·   southward flow"][role]
			for i in 6:
				_write(_plot(Game.valve(i)),Game.STATIONS[i],COLORS[int(i>=3)],16)
			for side in 2:
				var spot := receiving(side,players)
				if spot >= 0:
					map.draw_arc(_plot(Game.socket(spot)),18,0,TAU,32,COLORS[side],4)
			for i in 9:
				var p := _plot(Game.socket(i))
				map.draw_arc(p,13,0,TAU,32,Color(Art.GOLD) if Game.GOALS[data.circuit] & (1<<i) else Color(Art.BLUE),2.4)
				if data.board & (1<<i):
					map.draw_circle(p,7,Color(Art.PEARL))
		2:
			title = "Fever   %d / 2" % (2 if data.healed else 1)
			footer = "Ward   ·   I see the wound" if role == data.warder() else "Lure   ·   I see both strikes"
			if data.recovery:
				footer = "Spring   ·   "+("fever" if data.recovery & (1<<role) else "clear")
			elif data.lure >= 0:
				footer = ROLES[data.leader()]+" leads   ·   "+("Wound" if data.cooled else "Spring")
				if data.plumes():
					for i in 4:
						var vent := _plot(Game.vent(i))
						map.draw_circle(vent,Game.PLUME*4.6,Color("ac244cbd"))
						map.draw_arc(vent,Game.PLUME*4.6,0,TAU,24,Color(Art.ROSE),2.)
				var origin := players[data.warder()]
				map.draw_line(_plot(origin),_plot(Game.mirror(origin)),Color(Art.ICE),1.5)
				for i in 2:
					var spot := _plot(data.shadow(i))
					var tint: Color = COLORS[i] if data.tethered(i,players) else Color(Art.ROSE)
					map.draw_arc(spot,Game.REACH*4.6,0,TAU,48,tint,2.8 if role == i else 1.)
					if role == i and not data.tethered(i,players):
						map.draw_dashed_line(_plot(players[i]),spot,tint,2,4)
				map.draw_circle(_plot(data.cell),6,Color(Art.PEARL))
			for i in 4:
				var p := _plot(Game.nest(i))
				var tag := ""
				if data.lure < 0 and (role != data.warder() or data.recovery) and i in Game.THREATS[data.healed]:
					tag = "Strike"
				if role == data.warder() and i == Game.WOUNDS[data.healed]:
					tag = "Wound"
				if data.shield == i and data.lure < 0:
					tag = "Ward" if tag.is_empty() else tag+" + Ward"
				if data.cooled and role == data.warder() and i == data.opposite_wound():
					tag = "Mirror"
				_write(p-Vector2(0,12),Game.FLOWERS[i])
				_write(p+Vector2(0,12),tag,COLORS[role],12)
			map.draw_arc(_plot(Game.CENTER),10,0,TAU,20,Color(Art.ICE),2)
	_write(Vector2(102,21),title,COLORS[role],15)
	_write(Vector2(102,233),footer)
	for i in 2:
		var dot := _plot(players[i]).clamp(Vector2(5,31),Vector2(199,216))
		map.draw_circle(dot,4,COLORS[i])
		if i == role:
			map.draw_arc(dot,6,0,TAU,16,Color.WHITE,1)

func receiving(side: int, pair: PackedVector2Array) -> int:
	var id := data.station(1-side,pair[1-side])
	return data.landing(id) if id >= 0 else -1

func address(i: int) -> String:
	return Game.STATIONS[floori(i/3.)]+Game.STATIONS[3+i%3]

func attempted(p: Vector2) -> void:
	if data.stage == 0 and not data.carrying & (1<<role):
		for i in 4:
			if Game.near(p,Game.bed(role,i)) and i != Game.CALLS[data.pair][role]:
				say("That cell curls away. It makes no sound.",4)
	elif data.stage == 1:
		for i in range(3*role,3*role+3):
			if Game.near(p,Game.valve(i)) and data.shift(data.board,i) == data.board:
				say("Nothing here can move.",4)
	elif data.stage == 2 and role != data.warder() and data.lure >= 0:
		var flower := Game.flower(p)
		if flower >= 0 and Game.near(players[data.warder()],Game.nest((flower+2)%4)) and flower != Game.WOUNDS[data.healed]:
			say("That flower is healthy.",4)

func _delivery_hint() -> String:
	if hint == 1:
		return "The name above the map belongs to the opposite bank. Two beats lie inside Iri’s pearl."
	if hint == 2:
		return "The name you hear is your partner’s cell. Both cradles and both beats open the current."
	for i in [role,1-role]:
		var bit: int = 1<<i
		if not data.carrying & bit:
			return "%s, collect %s." % [ROLES[i],Game.NAMES[i][Game.CALLS[data.pair][i]]]
		if not data.planted & bit:
			return "%s, plant your cell at the %s cradle." % [ROLES[i],ROLES[i]]
		if not data.memory & bit:
			return "%s, touch Iri’s pearl between the cradles." % ROLES[i]
	return ""

func _fever_hint() -> String:
	if data.recovery:
		if hint == 1:
			return "The spring is clear even in the fever."
		if hint == 2:
			return "The spring restores the ward once you’ve both had a drink."
		return ["","Human","Robot","Both of you"][data.recovery]+", drink at the central spring."
	var guard: String = ROLES[data.warder()]
	var healer: String = ROLES[1-data.warder()]
	if data.lure >= 0:
		if hint == 1:
			return "The two rings mirror each other. Which one does the white cell follow now?"
		if hint == 2:
			return "Keep each player in their ring. The lure leads to the spring. Then the ward leads from across it."
		for i in [role,1-role]:
			if not data.tethered(i,players):
				return "%s, follow the dotted line on the map back inside your ring." % ROLES[i]
		if data.brushing():
			return "%s, steer sideways around the red jet. Keep both players inside their rings." % ROLES[data.leader()]
		if not data.cooled:
			return "%s, walk the cell into the spring. %s, approach from opposite it, inside your ring." % [healer,guard]
		return "%s, walk to %s. %s, follow the cell and mend at %s." % [guard,Game.FLOWERS[data.opposite_wound()],healer,Game.FLOWERS[Game.WOUNDS[data.healed]]]
	if hint == 1:
		return "%s sees the wound. %s sees two strikes. The spring stands between opposite flowers." % [guard,healer]
	if hint == 2:
		return "Ward one strike and lure at the other. Then shine the ward through the spring onto the wound."
	var strikes: Array = Game.THREATS[data.healed]
	if data.shield not in strikes:
		return "%s, ward %s. %s, lure at %s." % [guard,Game.FLOWERS[strikes[1]],healer,Game.FLOWERS[strikes[0]]]
	return "%s, lure at %s." % [healer,Game.FLOWERS[strikes[1] if data.shield == strikes[0] else strikes[0]]]

func request_hint() -> void:
	hint = mini(3,hint+1)
	var text := ""
	match data.stage:
		0:
			text = _delivery_hint()
		1:
			text = "Three pearls, three gold rings. A pearl leaving one edge returns at the other."
			if hint >= 2:
				text = "Rows A–C flow right. Columns 1–3 flow down. Shift a pearl into your partner’s current."
			if hint == 3:
				var id := data.suggestion()
				text = "%s, stand in %s. %s, use %s once to send the pearl." % [ROLES[int(id<3)],address(data.landing(id)),ROLES[int(id>=3)],Game.STATIONS[id]]
		2:
			text = _fever_hint()
		3:
			text = "Two rings lie beneath the heart."
			if hint == 2:
				text = "Each ring carries one of your heartbeats back to Iri."
			if hint == 3:
				var i := 1-role if data.farewell & (1<<role) else role
				text = "%s, touch your ring beneath the heart." % ROLES[i] if not data.victory else "Both beats have reached Iri."
	say("HINT   /   "+text,12)

func prompt(positions: PackedVector2Array, key: String) -> String:
	var p := positions[role]
	var bit := 1<<role
	var use := "[ %s ]   " % key
	if Game.near(p,Game.RELIC) and not data.memory & bit:
		return use+"Listen to Iri’s pearl"
	if data.stage > 0 and p.y > Game.LIMIT[data.stage-1]:
		return "The current runs towards the heart"
	match data.stage:
		0:
			if data.planted & bit:
				return "Cell planted   /   "+("My beat is in the pearl" if data.memory & bit else "Iri’s pearl is humming")
			if data.carrying & bit:
				return use+"Plant the cell" if Game.near(p,Game.root(role)) else "Cell in hand   /   My cradle is empty"
			for i in 4:
				if Game.near(p,Game.bed(role,i)):
					return use+"Gather "+Game.NAMES[role][i]
			return "I hear a cell on the other bank"
		1:
			var id := data.station(role,p)
			var receive := receiving(role,positions)
			if id >= 0:
				var dest := data.landing(id)
				if dest >= 0 and Game.near(positions[1-role],Game.socket(dest)):
					return use+"Send a pearl to "+address(dest)
				if dest >= 0 and receive < 0:
					return "Ask "+ROLES[1-role]+" to stand in "+address(dest)
			if receive >= 0:
				if Game.near(p,Game.socket(receive)):
					return "Ready to catch   ·   Ask your partner to send"
				return "Step into "+address(receive)+" to catch the pearl"
			return "Choose a moving "+["row","column"][role]+"   ·   Your partner catches the pearl"
		2:
			if data.recovery:
				if not data.recovery & bit:
					return "My fever has passed"
				return use+"Drink" if Game.near(p,Game.CENTER) else "The spring is clear"
			var id := Game.flower(p)
			if data.lure >= 0:
				if not data.tethered(role,positions):
					return "Lost contact   /   Follow the dotted line back into your ring"
				if not data.tethered(1-role,positions):
					return ROLES[1-role]+" is outside the ring   /   The cell will wait"
				if data.brushing():
					return "Wings caught   /   "+ROLES[data.leader()]+", steer around the red jet"
				if not data.cooled:
					return "Lead the cell to the spring" if role == data.leader() else "Mirror the lure   /   Stay in your ring"
				if role == data.warder():
					return "Reflect into "+Game.FLOWERS[Game.WOUNDS[data.healed]]+"   /   Guide from "+Game.FLOWERS[data.opposite_wound()]
				if data.can_mend(positions):
					return use+"Mend "+Game.FLOWERS[id]
				return "Stay with the cell   /   The ward leads"
			if role == data.warder():
				if id == data.shield and id >= 0:
					return "Ward set   /   "+Game.FLOWERS[id]
				return use+"Ward "+Game.FLOWERS[id] if id >= 0 else "I carry the ward   /   I see a wound"
			if data.shield >= 0 and id >= 0 and id != data.shield:
				return use+"Lure to "+Game.FLOWERS[id]
			return "I carry the lure   /   "+("No ward yet" if data.shield < 0 else "Ward at "+Game.FLOWERS[data.shield])
		3:
			if data.farewell & bit:
				return "My heartbeat echoes"
			return use+"Send a heartbeat" if Game.near(p,Game.end(role)) else "My ring is beneath the heart"
	return ""
