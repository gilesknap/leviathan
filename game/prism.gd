extends RefCounted

# Each player walks their own floor, but reads the other floor's living chart.
# Rows run north to south, as seen on the chart. The eggs open the opposite sluice.
const MAPS := [
	[["##E..","####.",".....",".##.#","S..##"],
	 ["..E##",".####","..#..","#...#","###.S"]],
	[["..E#2",".###.",".#...","G##.#","S..1#"],
	 ["2.E..",".###G","..#..","#.#.#","#1..S"]],
	[["2..#E","##.#.",".G...",".####","S..1#"],
	 ["E#..2",".#.#.","...#G","####.","#1..S"]]
]
const LETTERS := "ABCDE"
const ENTRY := [20,24]
const STEP := [1,-1,5,-5]
var stage := 0
var victory := false
var health := PackedInt32Array([4,4])
var cell := PackedInt32Array(ENTRY)
var eggs := PackedInt32Array([0,0])
var records := 0
var last_record := -1
var pages := 0
var released := 0

func snapshot() -> PackedInt32Array:
	return PackedInt32Array([stage,int(victory),cell[0],cell[1],eggs[0],eggs[1],records,last_record,pages,released])

func apply(data: PackedInt32Array) -> void:
	stage = data[0]
	victory = data[1] != 0
	cell = data.slice(2,4)
	eggs = data.slice(4,6)
	records = data[6]
	last_record = data[7]
	pages = data[8]
	released = data[9]

func checkpoint() -> PackedVector2Array:
	var z := 2.0-34*stage
	return PackedVector2Array([Vector2(-8,z), Vector2(8,z)])

func height(_p: Vector2) -> float:
	return 0.0

func move(pos: Vector2, motion: Vector2, role: int) -> Vector2:
	var p := (pos+motion).clamp(Vector2(-15.7,-111.7),Vector2(15.7,5.7))
	if stage < 3:
		p.y = maxf(p.y,-29.15-34*stage)
	for bay in 3:
		var z := p.y+34*bay
		if z < -2.62 and z > -29.38:
			var previous := pos.y+34*bay
			if previous >= -2.62 or previous <= -29.38:
				if absf(p.x) < 0.4 or (role == 0 and p.x > 0):
					p.y = pos.y
			elif pos.x < 0:
				p.x = minf(-0.4,p.x)
			else:
				p.x = maxf(0.4,p.x)
	return p

static func at(bay: int, role: int, id: int) -> Vector2:
	return Vector2(-8+16*role+(id%5-2)*2.7,-24-34*bay+floori(id/5.0)*4)

static func name_of(id: int) -> String:
	return LETTERS[id%5]+str(1+floori(id/5.0))

static func shell(bay: int, role: int) -> Vector2:
	return Vector2(-14.6+29.2*role,-27-34*bay)

func symbol(role: int, id: int) -> String:
	return MAPS[stage][role][floori(id/5.0)][id%5]

func nearest(role: int, p: Vector2) -> int:
	# A current ring belongs to the guide, even where it overlaps a tile.
	if stage == 2 and blowing(role,p) >= 0:
		return -1
	if stage < 3:
		for id in 25:
			var offset := (at(stage,role,id)-p).abs()
			if offset.x <= 1.3 and offset.y <= 1.94:
				return id
	return -1

func adjacent(a: int, b: int) -> bool:
	return abs(a%5-b%5) + absi(floori(a/5.0)-floori(b/5.0)) == 1

func allowed(role: int, id: int) -> bool:
	match symbol(role,id):
		"#": return false
		"G": return eggs[1-role] >= 1
		"2": return eggs[role] >= 1
		"E": return stage == 0 or eggs[role] == 2
	return true

# The older swimmers can glide along a clear line, stopping to collect eggs.
func obstruction(role: int, id: int) -> int:
	var start := cell[role]
	if id == start or (stage == 0 and not adjacent(start,id)):
		return -2
	var stride := 5 if id%5 == start%5 else 1
	if stride == 1 and floori(id/5.0) != floori(start/5.0):
		return -2
	stride *= signi(id-start)
	for square in range(start+stride,id+stride,stride):
		if not allowed(role,square):
			return square
		if square != id and symbol(role,square) in ["1","2"] and int(symbol(role,square)) > eggs[role]:
			return square
	return -1

func docked(role: int) -> bool:
	return stage == 3 or symbol(role,cell[role]) == "E"

# In the last bay either swimmer can ride a current made by the other.
# Its four vanes travel with it, including after it reaches the star.
const WINDS := ["East","West","South","North"]
const AXES := [Vector2.RIGHT,Vector2.LEFT,Vector2.DOWN,Vector2.UP]
const PAD := .95

func vane(role: int, wind: int) -> Vector2:
	return at(stage,role,cell[role])+AXES[wind]*(1.35 if wind < 2 else 1.65)

func blowing(role: int, p: Vector2) -> int:
	for wind in 4:
		if p.distance_to(vane(role,wind)) <= PAD:
			return wind
	return -1

func direction(role: int, id: int) -> int:
	var diff := id-cell[role]
	if diff == 0:
		return -1
	if id%5 == cell[role]%5:
		return 2 if diff > 0 else 3
	if floori(id/5.) == floori(cell[role]/5.):
		return 0 if diff > 0 else 1
	return -1

func interact(role: int, players: PackedVector2Array) -> bool:
	var p := players[role]
	for bay in range(mini(3,stage+1)):
		if p.distance_to(shell(bay,role)) < 1.7:
			last_record = 2*bay+role
			records |= 1 << last_record
			pages += 1
			return true
	if stage == 3:
		if p.distance_to(Vector2(-2+4*role,-108)) > 2 or released & (1<<role):
			return false
		released |= 1<<role
		victory = released == 3
		return true
	var id := nearest(role,p)
	if id < 0 or docked(role) or obstruction(role,id) != -1:
		return false
	if stage == 2 and blowing(1-role,players[1-role]) != direction(role,id):
		return false
	cell[role] = id
	if symbol(role,id) in ["1","2"]:
		eggs[role] = maxi(eggs[role],int(symbol(role,id)))
	if docked(0) and docked(1):
		stage += 1
		cell = PackedInt32Array(ENTRY)
		eggs.fill(0)
	return true

func tick(_players: PackedVector2Array) -> void:
	pass

# Search only traversable squares. Hints and probes share the same route rules.
func next_cell(role: int) -> int:
	if docked(role):
		return -1
	var goal := "E" if stage == 0 or eggs[role] == 2 else str(eggs[role]+1)
	var queue := [cell[role]]
	var parent := {cell[role]: -1}
	while not queue.is_empty():
		var current: int = queue.pop_front()
		for delta in STEP:
			var id: int = current+delta
			if id < 0 or id >= 25 or parent.has(id) or not adjacent(current,id) or not allowed(role,id):
				continue
			parent[id] = current
			if symbol(role,id) == goal:
				while obstruction(role,id) != -1:
					id = parent[id]
				return id
			queue.append(id)
	return -1

# Pick one swimmer for the shared hint. The crew can choose either one.
func rider() -> int:
	var first := int(eggs[1] < eggs[0])
	return first if next_cell(first) >= 0 else 1-first

func probe(role: int, players: PackedVector2Array) -> Vector3:
	var p := players[role]
	var target := Vector2(-2+4*role,-108)
	var use := true
	var tolerance := .6
	if stage == 2:
		var side := rider()
		var next := next_cell(side)
		var wind := direction(side,next)
		if role == side:
			# Stop inside the clear centre between the two horizontal rings.
			tolerance = .35
			target = at(stage,role,next)
			use = blowing(1-role,players[1-role]) == wind
		else:
			target = vane(role,wind)
			use = false
	elif stage < 3:
		var next := next_cell(role)
		if next < 0:
			return Vector3.ZERO
		target = at(stage,role,next)
	elif released & (1<<role):
		return Vector3.ZERO
	var dir := p.direction_to(target)
	return Vector3(0,0,int(use)) if p.distance_to(target) < tolerance else Vector3(dir.x,dir.y,0)
