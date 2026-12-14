extends RefCounted

# Two tributaries feed the heart. Each partner can sense only what the
# opposite bank needs. A collected cell stays with its carrier until planted.
const CALLS := [[2,0],[0,3],[3,1],[1,2]]
const NAMES := [["Fan","Cup","Fork","Spire"],["One","Two","Three","Four"]]
const BEDS := [Vector2(-5,-8),Vector2(-16,-11),Vector2(-16,-30),Vector2(-5,-33)]
const RELIC := Vector2(0,-23)
const SEED := 0b000010101
const GOALS := [0b100001010,0b000001011]
const STATIONS := ["A","B","C","1","2","3"]
const CENTER := Vector2(0,-101)
const NESTS := [Vector2(-11,-11),Vector2(11,-11),Vector2(11,11),Vector2(-11,11)]
const FLOWERS := ["Iris","Lily","Bell","Rose"]
const THREATS := [[0,2],[3,0],[1,3],[2,1]]
const WOUNDS := [1,2,0,3]
const LIMIT := [-39,-79,-118,-139]
const RANGE := 2.0
const REACH := 6.5
const DRINK := 3.0
const PLUME := 2.65
const FLIGHT := 5.5/60.
const RIM := Vector2(16,16)
var stage := 0
var victory := false
var health := PackedInt32Array([4,4])
var pair := 0
var carrying := 0
var planted := 0
var memory := 0
var board := SEED
var circuit := 0
var healed := 0
var shield := -1
var lure := -1
var recovery := 0
var misses := 0
var farewell := 0
var routes := [{},{}]
var cell := CENTER
var cooled := false

# Keep the fourteen-word save. The low two bits still name the lured
# flower. Higher bits carry two 12-bit coordinates in centimetres and the
# spring flag. Old -1 and 0..3 values remain untouched until first motion.
func _flight() -> int:
	if lure < 0:
		return lure
	var cm := Vector2i(((cell-CENTER+RIM)*100).round())
	if not cooled and cm == Vector2i((NESTS[lure]+RIM)*100):
		return lure
	return lure | (cm.x << 2) | (cm.y << 14) | (int(cooled) << 26) | (1 << 27)

func snapshot() -> PackedInt32Array:
	return PackedInt32Array([stage,int(victory),pair,carrying,planted,memory,board,circuit,
		healed,shield,_flight(),recovery,misses,farewell])

# Save the crossing in two-metre steps. Every interaction still saves the
# position to the nearest centimetre, as does reaching the spring.
func progress() -> Array:
	return [stage,victory,cooled,Vector2i((cell-CENTER)/2.)]

func apply(data: PackedInt32Array) -> void:
	stage = data[0]
	victory = data[1] != 0
	pair = data[2]
	carrying = data[3]
	planted = data[4]
	memory = data[5]
	board = data[6]
	circuit = data[7]
	healed = data[8]
	shield = data[9]
	var flight := data[10]
	lure = (flight & 3) if flight >= 0 else -1
	cooled = flight > 3 and bool(flight & (1 << 26))
	if flight > 3:
		cell = CENTER-RIM+Vector2((flight >> 2) & 4095,(flight >> 14) & 4095)/100.
	else:
		cell = nest(lure) if lure >= 0 else CENTER
	recovery = data[11]
	misses = data[12]
	farewell = data[13]

func checkpoint() -> PackedVector2Array:
	if stage == 2 and lure >= 0:
		var pair_at := PackedVector2Array([shadow(0),shadow(1)])
		# Keep the leader on the saved point and give both eyes clear space
		# if a restart catches them passing each other at the spring.
		if pair_at[0].distance_to(pair_at[1]) < 1.4:
			pair_at[1-leader()] = pair_at[leader()]+Vector2.RIGHT*1.6
		return pair_at
	var z: float = [2,-43,-84,-120][stage]
	return PackedVector2Array([Vector2(-3,z),Vector2(3,z)])

func height(_pos: Vector2) -> float:
	return 0.0

func move(pos: Vector2, motion: Vector2, _role: int) -> Vector2:
	return (pos+motion).clamp(Vector2(-18,LIMIT[stage]),Vector2(18,5))

static func bed(role: int, id: int) -> Vector2:
	return BEDS[id]*Vector2(1-2*role,1)

static func root(role: int) -> Vector2:
	return Vector2(-3+6*role,-20)

static func valve(id: int) -> Vector2:
	return Vector2(-13,-68+8*id) if id < 3 else Vector2((id-4)*8,-47)

static func nest(id: int) -> Vector2:
	return CENTER+NESTS[id]

static func end(role: int) -> Vector2:
	return Vector2(-2.5+5*role,-135)

static func near(p: Vector2, target: Vector2) -> bool:
	return p.distance_squared_to(target) <= RANGE*RANGE

static func flower(p: Vector2) -> int:
	for i in 4:
		if near(p,nest(i)):
			return i
	return -1

# Human pushes a row east. Robot draws a column south. Flow wraps at the rim.
static func shift(mask: int, id: int, stride := 1) -> int:
	var first := 3*id if id < 3 else id-3
	var step := 1 if id < 3 else 3
	var result := mask
	for n in 3:
		var src := first+step*n
		var dest := first+step*((n+stride)%3)
		result = (result & ~(1<<dest)) | (((mask>>src)&1)<<dest)
	return result

static func socket(i: int) -> Vector2:
	return Vector2(-8+8*(i%3),-68+8*floori(i/3.))

# A moving three-place current always fills exactly one empty socket.
# Stand there to catch the incoming pearl, even when it wraps at the rim.
func landing(id: int) -> int:
	var filled := shift(board,id) & ~board
	for i in 9:
		if filled & (1<<i):
			return i
	return -1

func station(role: int, pos: Vector2) -> int:
	for i in range(role*3,role*3+3):
		if near(pos,valve(i)):
			return i
	return -1

# Reverse search gives a shortest suggestion from every placement of three cells.
func suggestion() -> int:
	var table: Dictionary = routes[circuit]
	if table.is_empty():
		var queue := [GOALS[circuit]]
		table[GOALS[circuit]] = -1
		while not queue.is_empty():
			var goal: int = queue.pop_front()
			for id in 6:
				var prev := shift(goal,id,2)
				if not table.has(prev):
					table[prev] = id
					queue.append(prev)
	return table[board]

# Keep the old call and wound indices until the active round is complete.
# Earlier saves may already have a cell in hand or a ward in place.
func _open_current() -> void:
	if stage == 0 and planted == 3 and memory == 3:
		pair = CALLS.size()
		carrying = 0
		planted = 0
		stage = 1

func warder() -> int:
	return 1 if healed == 0 else 0

func opposite_wound() -> int:
	return (WOUNDS[healed]+2)%4

func interact(role: int, players: PackedVector2Array) -> bool:
	var p := players[role]
	var bit := 1<<role
	if victory:
		return false
	if near(p,RELIC) and not memory & bit:
		memory |= bit
		_open_current()
		return true
	match stage:
		0:
			if planted & bit:
				return false
			if not carrying & bit:
				if not near(p,bed(role,CALLS[pair][role])):
					return false
				carrying |= bit
			elif near(p,root(role)):
				planted |= bit
				_open_current()
			else:
				return false
		1:
			for id in range(3*role,3*role+3):
				if near(p,valve(id)):
					var moved := shift(board,id)
					if moved == board or not near(players[1-role],socket(landing(id))):
						return false
					board = moved
					if board == GOALS[circuit]:
						circuit += 1
						if circuit == GOALS.size():
							stage = 2
					return true
			return false
		2:
			if recovery:
				if not near(p,CENTER) or not recovery & bit:
					return false
				recovery &= ~bit
				return true
			var id := flower(p)
			if id < 0:
				return false
			if role == warder():
				if lure >= 0 or shield == id:
					return false
				shield = id
			elif lure == -1:
				if shield == -1 or shield == id:
					return false
				if id in THREATS[healed] and shield in THREATS[healed]:
					lure = id
					cell = nest(id)
				else:
					shield = -1
					recovery = 3
					misses += 1
			elif id == WOUNDS[healed] and can_mend(players):
				healed = 2 if healed == 0 else WOUNDS.size()
				shield = -1
				lure = -1
				cooled = false
				cell = CENTER
				if healed == WOUNDS.size():
					stage = 3
			else:
				return false
		3:
			if farewell & bit or not near(p,end(role)):
				return false
			farewell |= bit
			victory = farewell == 3
	return true

static func mirror(p: Vector2) -> Vector2:
	return CENTER*2-p

func shadow(role: int) -> Vector2:
	return mirror(cell) if role == warder() else cell

func leader() -> int:
	return warder() if cooled else 1-warder()

func tethered(role: int, players: PackedVector2Array) -> bool:
	return players[role].distance_to(shadow(role)) <= REACH

func can_mend(players: PackedVector2Array) -> bool:
	return cooled and cell.distance_to(nest(WOUNDS[healed])) <= DRINK \
		and near(players[warder()],nest(opposite_wound())) and near(players[1-warder()],nest(WOUNDS[healed]))

static func vent(index: int) -> Vector2:
	return CENTER+NESTS[index]*.5

func plumes() -> bool:
	return stage == 2 and healed > 0 and lure >= 0

func brushing() -> bool:
	if plumes():
		for i in 4:
			if cell.distance_to(vent(i)) < PLUME+.3:
				return true
	return false

func tick(players: PackedVector2Array) -> void:
	if stage != 2 or lure < 0:
		return
	# The lure draws the cell into the spring. Once it drinks, it swims
	# after the ward's reflection instead. Losing contact folds the wings
	# on the spot. Either player can retrace at leisure without a reset.
	if not tethered(0,players) or not tethered(1,players):
		return
	var target := mirror(players[warder()]) if cooled else players[1-warder()]
	cell = cell.move_toward(target.clamp(CENTER-RIM,CENTER+RIM),FLIGHT)
	# In the second fever the cell lashes out at its own reflection.
	# Players can cross the jets, but the broad wings slide along the rim.
	if plumes():
		for i in 4:
			var p := vent(i)
			if cell.distance_to(p) < PLUME:
				cell = p+p.direction_to(cell)*PLUME
	if cell.distance_to(CENTER) <= DRINK:
		cooled = true

# An unattended pair aims along the nearer tangent when a jet is in the
# way. Plan in the cell's space so the two players agree on a side.
func lead_point() -> Vector2:
	var goal := nest(WOUNDS[healed]) if cooled else CENTER
	var stride := REACH*.5
	if plumes():
		var direction := cell.direction_to(goal)
		for i in 4:
			var v := vent(i)-cell
			var along := v.dot(direction)
			if along <= 0 or along >= cell.distance_to(goal) or absf(v.cross(direction)) > PLUME+.25:
				continue
			var side := 1 if v.cross(direction) >= 0 else -1
			var angle := asin(minf(1.,(PLUME+.5)/v.length()))
			return cell+v.normalized().rotated(side*angle)*stride
	return cell.move_toward(goal,stride)

func probe(role: int, players: PackedVector2Array) -> Vector3:
	var p := players[role]
	var target := end(role)
	var use := true
	var bit := 1<<role
	match stage:
		0:
			if planted & bit:
				if memory & bit:
					return Vector3.ZERO
				target = RELIC
			else:
				target = root(role) if carrying & bit else bed(role,CALLS[pair][role])
		1:
			var id := suggestion()
			var catch_at := socket(landing(id))
			if (id < 3) == (role == 0):
				target = valve(id)
				use = near(players[1-role],catch_at)
			else:
				target = catch_at
				use = false
		2:
			var threats: Array = THREATS[healed]
			if recovery:
				if not recovery & bit:
					return Vector3.ZERO
				target = CENTER
			elif lure >= 0:
				target = lead_point()
				if role == warder():
					target = mirror(target)
				use = role != warder() and can_mend(players)
			elif role == warder():
				use = shield not in threats
				target = nest(threats[1] if use else shield)
			else:
				target = nest(threats[1] if threats[0] == shield else threats[0])
				use = shield in threats
		3:
			if farewell & bit:
				return Vector3.ZERO
	if p.distance_to(target) < 0.55:
		return Vector3(0,0,int(use))
	var direction := p.direction_to(target)
	return Vector3(direction.x,direction.y,0)
