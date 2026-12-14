extends Node3D

const Prism = preload("res://prism.gd")
const Chart = preload("res://prism_chart.gd")
const VOICES := [
	"IRI   /   The little ones won’t cross alone. Keep a light beside them and they’ll follow it home.",
	"HUMAN   /   That one came back for us.    ROBOT   /   I think it came back for you.",
	"ROBOT   /   I left my lamp on last night. This morning there were hundreds of them.",
	"IRI   /   We used to count them as they left. We never thought to count how many came back."
]
const RECORDS := [
	"IRI   /   Day six. My hand on the glass. Five little mouths on the other side, tasting the warmth.",
	"IRI   /   Day seven. Left the heater on. They still came to my hand.",
	"IRI   /   The current took the smallest one. Her brother stayed at the bend for three days.",
	"IRI   /   I moved him to the next pool twice. Twice he swam back.",
	"IRI   /   This morning there were two of them at the bend.",
	"IRI   /   I had a whole paper ready about instinct. I’ve torn it up."
]
var data: Prism
var role: int
var chart := Chart.new()
var gates: Array[Node3D] = []
var young: Array[Node3D] = []
var fins: Array[Node3D] = []
var tails: Array[Node3D] = []
var roe: Array[Node3D] = []
var squares: Array[MeshInstance3D] = []
var active_floor := Node3D.new()
var last_stage := -1
var last_pages := 0
var line := ""
var duration := 0.0
var hint := 0
var time := 0.0
var previous := -1
var compass: Array[MeshInstance3D] = []
var previous_tiles := [-1,-1]
var current := [surface("bb6526",.48),surface("137e79",.55)]
var stone := surface("173e50",0.2)
var brass := surface("b77c46",0.15)
var amber := surface("ffb749",1.6)
var mint := surface("65ffd1",1.6)
var pearl := surface("fff4cb",2.0)

func surface(hex: String, glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.roughness = 0.34
	m.metallic = 0.35
	m.emission_enabled = true
	m.emission = m.albedo_color
	m.emission_energy_multiplier = glow
	return m

func piece(parent: Node3D, mesh: Mesh, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = mat
	part.position = pos
	part.scale = size
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

func sign_at(parent: Node3D, pos: Vector3, text: String, end: float) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.pixel_size = 0.008
	label.font_size = 46
	label.outline_size = 10
	label.modulate = Color("fff6dc")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.visibility_range_end = end
	parent.add_child(label)
	return label

func build(state: Prism, player: int) -> void:
	data = state
	role = player
	last_pages = data.pages
	var garden := preload("res://prism_art.gd").new()
	add_child(garden)
	garden.build()
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(chart)
	chart.state = data
	chart.other = 1-role
	chart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chart.size = Vector2(214,268)
	chart.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	chart.position = Vector2(get_viewport().get_visible_rect().size.x-232,get_viewport().get_visible_rect().size.y*0.5-134)
	var rim := TorusMesh.new()
	rim.outer_radius = Prism.PAD
	rim.inner_radius = Prism.PAD-.08
	for wind in 4:
		var pad := piece(self,rim,Vector3.ONE,Vector3.ZERO,pearl)
		pad.visible = false
		var tag := sign_at(pad,Vector3.UP*.36,Prism.WINDS[wind],12)
		tag.pixel_size = .003
		compass.append(pad)
	var cube := BoxMesh.new()
	var ball := SphereMesh.new()
	for bay in 3:
		var gate := Node3D.new()
		add_child(gate)
		gates.append(gate)
		gate.position.z = -29.6-34*bay
		for n in 9:
			piece(gate,cube,Vector3(32,0.052,0.07),Vector3(0,0.21+n*0.36,0),mint if n%2 else amber)
		for side in 2:
			var x := -8+side*16
			sign_at(self,Vector3(x,1.85,-3-34*bay),["HUMAN","ROBOT"][side],8)
			var shell := Prism.shell(bay,side)
			var base := Vector3(shell.x,0,shell.y)
			for i in 8:
				var ang := i*0.6
				piece(self,ball,Vector3(.1,.9-i*.07,.12),base+Vector3(.25*cos(ang),.54+i*.05,.25*sin(ang)),brass)
			piece(self,ball,Vector3.ONE*.34,base+Vector3.UP*.82,pearl)
			sign_at(self,base+Vector3.UP*1.52,"Iri",8)
	add_child(active_floor)
	for side in 2:
		var light := amber if side == 0 else mint
		for id in 25:
			var p := Prism.at(0,side,id)
			var base := Vector3(p.x,.035,p.y)
			piece(active_floor,cube,Vector3(2.56,.055,3.82),base,brass)
			var tile := piece(active_floor,cube,Vector3(2.46,.05,3.72),base+Vector3.UP*.024,stone)
			squares.append(tile)
			if side == role:
				sign_at(active_floor,base+Vector3.UP*.36,Prism.name_of(id),9.5)
		var child := Node3D.new()
		add_child(child)
		young.append(child)
		piece(child,ball,Vector3(.75,.46,1.32),Vector3.ZERO,light)
		for d in [-1,1]:
			piece(child,ball,Vector3(.17,.18,.18),Vector3(.26*d,.10,-.36),stone)
			piece(child,ball,Vector3(.07,.08,.08),Vector3(.29*d,.13,-.43),pearl)
			var fin := Node3D.new()
			child.add_child(fin)
			fin.position = Vector3(.23*d,0,.10)
			fin.rotation.y = -.44*d
			fins.append(fin)
			piece(fin,ball,Vector3(.76,.065,.38),Vector3(.29*d,0,0),light)
			roe.append(piece(child,ball,Vector3.ONE*.16,Vector3(.12*d,.19,.15),pearl))
		var joint := child
		for n in 5:
			var segment := Node3D.new()
			joint.add_child(segment)
			segment.position.z = .48 if n == 0 else .19
			piece(segment,ball,Vector3(.25-.035*n,.19-.018*n,.36),Vector3(0,0,.12),light)
			tails.append(segment)
			joint = segment
		var end := Vector3(-2+4*side,0,-108)
		piece(self,cube,Vector3(2,.08,2),end,light)
		sign_at(self,end+Vector3.UP*1.35,["Human","Robot"][side],14)
	_set_stage()

func _set_stage() -> void:
	var initial := last_stage < 0
	last_stage = data.stage
	hint = 0
	line = VOICES[data.stage]
	duration = 9.0
	active_floor.visible = data.stage < 3
	active_floor.position.z = -34*data.stage
	for b in 3:
		gates[b].visible = b >= data.stage
	if initial:
		for side in 2:
			var p := Prism.at(data.stage,side,data.cell[side]) if data.stage < 3 else Vector2(-2+4*side,-108)
			young[side].position = Vector3(p.x,.82,p.y)
	chart.refresh()

func update(delta: float, players: PackedVector2Array) -> void:
	time += delta
	duration -= delta
	if data.stage != last_stage:
		_set_stage()
	if data.pages != last_pages:
		last_pages = data.pages
		line = RECORDS[data.last_record]
		duration = 8.0
	for wind in 4:
		var pad := compass[wind]
		pad.visible = data.stage == 2 and not data.docked(1-role)
		if pad.visible:
			var p := data.vane(role,wind)
			pad.position = Vector3(p.x,.18,p.y)
			pad.material_override = pearl if data.blowing(role,players[role]) == wind else (mint if role else amber)
	var layout := data.cell[role]+25*data.cell[1-role] if data.stage == 2 else data.cell[role]
	if layout != previous:
		previous = layout
		hint = 0
		if line.begins_with("HINT"):
			duration = 0.0
	chart.refresh()
	for side in 2:
		var pos := Prism.at(data.stage,side,data.cell[side])
		if data.stage == 3:
			pos = Vector2(-2+4*side,-108)
		var fish := young[side]
		var gap := players[role].distance_to(pos)
		var depth := lerpf(.35,.84,smoothstep(.55,1.85,gap))
		var goal := Vector3(pos.x,depth+.07*sin(3*time+side),pos.y)
		if data.released & (1<<side):
			goal = Vector3(-.7+side*1.4,3.5,-115)
		var offset := goal-fish.position
		var speed := minf(1.0,offset.length()/2.0)
		if Vector2(offset.x,offset.z).length() > .15:
			fish.rotation.y = lerp_angle(fish.rotation.y,atan2(-offset.x,-offset.z),1-exp(-7*delta))
		fish.position += (offset*(1-exp(-3*delta))).limit_length(7.0*delta)
		fish.rotation.z = .1*sin(time*4+side)
		for i in 2:
			fins[side*2+i].rotation.z = (2*i-1)*(.22+.32*speed)*sin(time*5+side)
			roe[side*2+i].visible = data.eggs[side] > i
		for n in 5:
			tails[side*5+n].rotation.y = (.09+.10*speed)*sin(time*7-.7*n+side)
		if previous_tiles[side] != data.cell[side]:
			if previous_tiles[side] != -1:
				squares[side*25+previous_tiles[side]].material_override = stone
			previous_tiles[side] = data.cell[side]
			squares[side*25+data.cell[side]].material_override = current[side]

func hud_obstacle() -> Rect2:
	return chart.get_global_rect() if chart.visible else Rect2()

# Give immediate feedback for a failed call, without revealing reefs on approach.
# Only the host can advance a swimmer.
func attempted(p: Vector2) -> void:
	var square := data.nearest(role,p)
	if square < 0 or data.docked(role):
		return
	var block := data.obstruction(role,square)
	if block < 0:
		return
	duration = 4.0
	match data.symbol(role,block):
		"G": line = "Gate closed. Your partner’s first egg opens it."
		"#": line = "A reef blocks that route. Ask your partner for a clear stretch."
		_: line = "Stop at each egg in order before reaching the exit."

func request_hint() -> void:
	duration = 12.0
	hint = mini(3,hint+1)
	var text := "The chart shows your partner’s floor. Call out a clear square beside their light."
	if data.stage == 3:
		text = "Meet at the two glowing pads beyond the last gate. Each of you can release one swimmer."
	elif data.stage == 2:
		text = "Stand on a wind ring beside your swimmer to push the other swimmer. Your partner calls it to a square."
		if hint >= 2:
			var side := data.rider()
			var next := data.next_cell(side)
			text = "%s, stand on %s. %s, call your swimmer to %s." % [["Robot","Human"][side],Prism.WINDS[data.direction(side,next)],["Human","Robot"][side],Prism.name_of(next)]
	elif data.docked(role):
		var target := "the star" if data.stage == 0 or data.eggs[1-role] == 2 else "egg "+str(data.eggs[1-role]+1)
		text = "Your swimmer is safe. Guide your partner to "+target+" on your chart."
	elif data.next_cell(role) < 0:
		text = "Your gate needs your partner’s first egg. Guide them to the first egg on your chart."
	elif hint == 1 and data.stage > 0:
		text = "Follow a clear row or column. Stop at eggs in order. Egg 1 opens your partner’s gate."
	elif hint == 2:
		text = "Start at "+Prism.name_of(data.cell[role])+". Move one square across or along, then use it."
	elif hint == 3:
		text = "Stand on "+Prism.name_of(data.next_cell(role))+" and call your swimmer."
	line = "HINT   /   "+text

func caption() -> String:
	return line if duration > 0 else ""

func prompt(players: PackedVector2Array, key: String) -> String:
	var p := players[role]
	var use := "[ %s ]   " % key
	for bay in range(mini(data.stage+1,3)):
		if p.distance_to(Prism.shell(bay,role)) < 1.7:
			return use+"Listen to Iri’s shell"
	if data.stage == 3:
		if data.released & (1<<role):
			return "Wait for the other swimmer"
		return use+"Release your swimmer" if p.distance_to(Vector2(-2+4*role,-108)) <= 2 else "Follow the swimmers to the two lights"
	if role == 1 and p.x < 0 and p.y+34*data.stage <= -3:
		return "Return to the entrance and take the low passage on the right"
	if data.stage == 2:
		var wind := data.blowing(role,p)
		var other := 1-role
		var id := data.nearest(other,players[other])
		var request := data.direction(other,id) if id >= 0 and not data.docked(other) else -1
		var dest := data.nearest(role,p)
		var send := data.direction(role,dest) if dest >= 0 and not data.docked(role) else -1
		if send >= 0 and data.blowing(other,players[other]) == send:
			return use+"Call your swimmer to "+Prism.name_of(dest)+"   ·   "+Prism.WINDS[send]+" current"
		if wind >= 0 and not data.docked(other):
			if request >= 0 and request != wind:
				return "Sending "+Prism.WINDS[wind]+"   ·   Step to "+Prism.WINDS[request]+" to reach "+Prism.name_of(id)
			return "Sending "+Prism.WINDS[wind]+"   ·   Your partner can call along this current"
		if request >= 0:
			return "Stand on "+Prism.WINDS[request]+" beside your swimmer to guide your partner to "+Prism.name_of(id)
		if send >= 0:
			return "To reach "+Prism.name_of(dest)+", have your partner stand on "+Prism.WINDS[send]
		if data.docked(role):
			return "Guide your partner   ·   Stand on a wind ring beside your resting swimmer"
		return "Choose a square to call your swimmer or stand on a wind ring to guide your partner"
	if data.docked(role):
		return "Your swimmer is safe   /   Guide your partner on the chart"
	var here := data.nearest(role,p)
	var origin := Prism.name_of(data.cell[role])
	var task := "Reach the star" if data.stage == 0 or data.eggs[role] == 2 else "Find egg "+str(data.eggs[role]+1)+" before the star"
	if p.y+34*data.stage > -4:
		if data.stage > 0:
			return "Swimmers can now glide in straight lines   /   Egg 1 opens your partner’s gate"
		return ["Enter the tall gallery on the left","Take the low passage on the right"][role]+"   /   "+task
	if here == -1 or here == data.cell[role]:
		if data.stage > 0:
			return task+"   /   Glide along any clear row or column from "+origin
		return task+"   /   Ask for a square next to "+origin+" and walk there"
	var title := Prism.name_of(here)
	var block := data.obstruction(role,here)
	if block == -2:
		if data.stage > 0:
			return title+"   /   Glide along a clear row or column from "+origin
		return title+"   /   Move one square from "+origin+" without going diagonally"
	return use+"Call your swimmer from "+origin+" to "+title+"   /   "+task
