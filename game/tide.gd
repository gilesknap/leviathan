extends RefCounted

# Stations run from the skiff landing towards the migration barrier (-Z).
const TOOLS := [Vector2(-5,-3), Vector2(5,-3)]
const RECORDS := [Vector2(-4,-149), Vector2(4,-161)]
const PORTS := [
	[Vector2(0,-19)],
	[Vector2(-9,-53), Vector2(9,-53), Vector2(9,-68), Vector2(-9,-68)],
	[Vector2(10,-98), Vector2(-10,-98), Vector2(-10,-116),
	 Vector2(10,-116), Vector2(0,-121), Vector2(0,-101)]
]
const REACH := 2.45
const GRIP := 1.18
const CAPACITY := 210000
const FLOAT_DEPTH := 0.62
const PUMP := -2
const NONE := -1

var stage := 0
var victory := false
var health := PackedInt32Array([4,4])
var equipment := 0
var primed := 0
var sealed := 0
var running := false
var water := 0
var elapsed := 0
var pump_role := NONE
var cooldown := 0
var retries := 0
var records := 0

func snapshot() -> PackedInt32Array:
	return PackedInt32Array([stage, int(victory), health[0], health[1], equipment, primed,
		sealed, int(running), water, elapsed, pump_role, cooldown, retries, records])

# The campaign restores at the entrance with the pressure released.
func save_state() -> PackedInt32Array:
	var saved := snapshot()
	saved[7] = 0
	saved[8] = 0
	saved[9] = 0
	saved[10] = NONE
	saved[11] = 0
	return saved

func apply(data: PackedInt32Array) -> void:
	stage = data[0]
	victory = data[1] != 0
	health = data.slice(2,4)
	equipment = data[4]
	primed = data[5]
	sealed = data[6]
	running = data[7] != 0
	water = data[8]
	elapsed = data[9]
	pump_role = data[10]
	cooldown = data[11]
	retries = data[12]
	records = data[13]

func center() -> float:
	return -12.0 - 48.0 * stage

func checkpoint() -> PackedVector2Array:
	var z := center() + (12 if running else 16)
	return PackedVector2Array([Vector2(-1.5,z), Vector2(1.5,z)])

func height(_pos: Vector2) -> float:
	# Buoyancy keeps both players above the flood, including the smaller robot.
	return maxf(0, surface_height()-FLOAT_DEPTH) if running else 0.0

func surface_height() -> float:
	return .03+1.31*water/CAPACITY

func move(pos: Vector2, motion: Vector2, _role: int) -> Vector2:
	var back := center()+13 if running else 6.0
	return (pos + motion).clamp(Vector2(-12.5,center()-16.4), Vector2(12.5,back))

func count() -> int:
	if stage == 3:
		return 0
	if stage == 0:
		return 1 if equipment == 3 else 0
	if not running:
		return 0
	# Each pair ruptures on a pressure pulse, or earlier if the crew is ahead.
	var n := 2
	while n < PORTS[stage].size() and (elapsed >= n*420 or sealed & ((1<<n)-1) == (1<<n)-1):
		n += 2
	return n

func needed(i: int) -> int:
	if sealed & (1<<i):
		return NONE
	return (i + int(bool(primed & (1<<i)))) % 2

func pump() -> Vector2:
	return Vector2(0,center())

func can_pump(role: int) -> bool:
	return running and cooldown == 0 and pump_role != role

func target(role: int, pos: Vector2) -> int:
	if stage == 3:
		if elapsed == 0 and role == records and pos.distance_to(RECORDS[role]) <= REACH:
			return role
	elif stage == 0 and not (equipment & (1<<role)):
		if pos.distance_to(TOOLS[role]) <= REACH:
			return role
	else:
		for i in count():
			if stage == 2 and primed & (1<<i) and needed(i) == role and pos.distance_to(lip(i,role)) <= GRIP:
				return i
			if needed(i) == role and pos.distance_to(PORTS[stage][i]) <= REACH:
				return i
		if can_pump(role) and pos.distance_to(pump()) <= REACH:
			return PUMP
	return NONE

# Deep seams split under load. The diver who started the stitch has to
# pull the other edge taut while their partner closes it. Alternate axes.
static func lip(i: int, role: int) -> Vector2:
	var axis := Vector2.RIGHT if i < 2 else (Vector2.DOWN if i < 4 else Vector2(.8,.6))
	return PORTS[2][i]+axis*((role*2-1)*1.8)

func braced(i: int, players: PackedVector2Array) -> bool:
	for role in 2:
		if players[role].distance_to(lip(i,role)) > GRIP:
			return false
	return true

func interact(role: int, players: PackedVector2Array) -> bool:
	var i := target(role,players[role])
	if i == NONE:
		return false
	if stage == 3:
		records += 1
		elapsed = 480
	elif stage == 0 and equipment != 3:
		equipment |= 1<<role
	elif i == PUMP:
		if pump_role == NONE:
			pump_role = role
		else:
			water = maxi(0,water-CAPACITY/2)
			pump_role = NONE
			cooldown = 1200
	elif primed & (1<<i):
		if stage == 2 and not braced(i,players):
			return false
		sealed |= 1<<i
		water = maxi(0,water-9000)
		if sealed == (1<<PORTS[stage].size())-1:
			stage += 1
			primed = 0
			sealed = 0
			_reset_pressure()
	else:
		primed |= 1<<i
	return true

func _reset_pressure() -> void:
	running = false
	water = 0
	elapsed = 0
	pump_role = NONE
	cooldown = 0

func tick(players: PackedVector2Array) -> void:
	var last := maxf(players[0].y,players[1].y)
	if stage == 3:
		elapsed = maxi(0,elapsed-1)
		victory = victory or (records == 2 and elapsed == 0 and last < -170)
	elif stage > 0:
		if not running:
			running = last <= center()+13
			return
		elapsed += 1
		cooldown = maxi(cooldown-1,0)
		var rate := 12
		for i in count():
			if needed(i) != NONE:
				rate += 9 if primed & (1<<i) else 22
		water += rate
		if water >= CAPACITY:
			# A relief siphon ejects both divers. Every stitch and clamp holds.
			_reset_pressure()
			retries += 1
			var spawn := checkpoint()
			players[0] = spawn[0]
			players[1] = spawn[1]

func probe(role: int, players: PackedVector2Array) -> Vector3:
	var here := players[role]
	var side := role*2-1
	var goal := Vector2(side*1.5,center()+10)
	var use := false
	if stage == 3:
		goal = RECORDS[role] if records <= role else Vector2(side*1.5,-171)
		use = records == role and elapsed == 0
	elif stage == 0 and equipment != 3:
		goal = TOOLS[role]
		use = not (equipment & (1<<role))
	elif stage == 2 and running:
		# Both follow the same seam through each handover, including reloads.
		for i in count():
			if needed(i) == NONE:
				continue
			var partial := bool(primed & (1<<i))
			goal = lip(i,role) if partial else PORTS[2][i]
			use = needed(i) == role and (not partial or braced(i,players))
			break
	elif stage == 0 or running:
		# Prefer closing a partial repair. If idle, meet the other diver.
		var best := INF
		for i in count():
			if needed(i) == NONE:
				continue
			var point: Vector2 = PORTS[stage][i]
			var cost := here.distance_to(point)
			if needed(i) != role:
				cost += 100
			elif primed & (1<<i):
				cost -= 32
			if cost < best:
				goal = point
				best = cost
				use = needed(i) == role
	var offset := goal-here
	var dir := offset.normalized() if offset.length() > 0.35 else Vector2.ZERO
	return Vector3(dir.x,dir.y,float(use and offset.length() < 1.65))
