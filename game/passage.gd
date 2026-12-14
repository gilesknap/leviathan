extends RefCounted

# Shared geometry for authoritative movement, prediction, and the rendered puzzle.
const Body = preload("res://body.gd")
const Crossing = preload("res://crossing.gd")
const Journey = preload("res://passage_journey.gd")
const CLEARANCE := 1.34
const ARCH_Z := -19.0
const ARCH_DEPTH := 4.0
const LIFTS := [Vector2(-1.35,-15), Vector2(1.35,-23)]
const DOORS := [-13.0, -45.0, -77.0]
const NAMES := ["Seed", "Tide", "Wing", "Star"]
const KEYS := [[2,0,3,1], [1,3,0,2]]
const PLATES := [Vector2(-7,-28), Vector2(7,-32), Vector2(-7,-36), Vector2(7,-40)]
const NESTS := [Vector2(-6,-62),Vector2(6,-71),Vector2(-6,-71),Vector2(6,-62)]
const CROSS := [-30.0,-34.0,-38.0,-42.0]
const REACH := 3.2
const RIB_HALF_WIDTH := 1.65
const TERRACE := -57.0
const PULSE := 540
var stage := 0
var counts := PackedInt32Array([0,0])
var opened := 0
var lifted := false
var defeated := 0
var marked := false
var health := PackedInt32Array([4,4])
var countdown := 0
var rescue := 0
var epoch := 0
var victory := false
var journey := Journey.new()

func snapshot() -> PackedInt32Array:
	var state := PackedInt32Array([stage, counts[0], counts[1], opened, defeated, int(marked),
		health[0],health[1], countdown, rescue, epoch, int(victory),int(lifted)])
	state.append_array(journey.snapshot())
	return state

func apply(data: PackedInt32Array) -> void:
	stage = data[0]
	counts = data.slice(1,3)
	opened = data[3]
	defeated = data[4]
	marked = data[5] != 0
	health = data.slice(6,8)
	countdown = data[8]
	rescue = data[9]
	epoch = data[10]
	victory = data[11] != 0
	lifted = data[12] != 0 if data.size() > 12 else (stage >= 2 or opened > 0)
	if data.size() > 13:
		journey.apply(data.slice(13))
	else:
		journey = Journey.new()

func progress() -> Array:
	# Persist the departure and midpoint, never a stream of per-frame writes.
	return [stage,victory,opened,lifted,journey.active,journey.flight > 0,
		journey.flight >= journey.DURATION/2,journey.flight == journey.DURATION]

func probe(role: int, players: PackedVector2Array) -> Vector3:
	return journey.probe(role,players[role])

func checkpoint() -> PackedVector2Array:
	if journey.active:
		return journey.checkpoint(victory)
	var z: float = 5.0 if stage == 0 else DOORS[stage-1] - 2
	return PackedVector2Array([Vector2(-1.3,z), Vector2(1.3,z)])

func key_position(role: int, index: int) -> Vector2:
	return Vector2(-6.5 if role == 0 else 6.5, 2-3*index)

func nearest_key(role: int, pos: Vector2) -> int:
	for i in 4:
		if key_position(role,i).distance_to(pos) < 1.48:
			return i
	return -1

func move(pos: Vector2, motion: Vector2, role: int) -> Vector2:
	if journey.active:
		return journey.move(pos,motion)
	if health[role] == 0:
		return pos
	var next := pos + motion
	next.y = clampf(next.y, DOORS[stage]+0.55 if stage < 3 else -86.4, 6.55)
	for center in [-19.0,-51.0,-83.0]:
		if absf(next.y-center) < 6.45 and absf(next.x) > 2.6:
			next.y = pos.y
		if absf(next.y-center) < 6.45:
			next.x = clampf(next.x,-2.6,2.6)
	next.x = clampf(next.x,-9.5,9.5)
	if stage == 1:
		if not lifted and Body.HEIGHT[role] > CLEARANCE:
			next.y = maxf(next.y,ARCH_Z+ARCH_DEPTH/2.0+0.34)
		if next.y <= -26.0 and next.y >= -43.0:
			var sign_x := -1.0 if role == 0 else 1.0
			if next.x * sign_x < 0.55:
				if pos.x * sign_x < 0.55:
					next.y = pos.y
					if absf(pos.x) <= 0.55 and motion.y < 0:
						next.x = move_toward(next.x,sign_x*0.56,-motion.y)
				else:
					next.x = sign_x*0.55
		for i in 4:
			if opened <= i and i % 2 != role:
				next.y = maxf(next.y,CROSS[i]+0.55)
	for side in 2:
		for key in 4:
			var p := key_position(side,key)
			if next.distance_to(p) < 0.66:
				next = p + (next-p).normalized()*0.66
	return next

func interact(role: int, players: PackedVector2Array) -> bool:
	var pos := players[role]
	if journey.active:
		return journey.interact(role,pos)
	if stage == 0:
		var key := nearest_key(role,pos)
		if key < 0 or counts[role] == 4:
			return false
		if key == KEYS[role][counts[role]]:
			counts[role] += 1
		else:
			counts[role] = 1 if key == KEYS[role][0] else 0
		if counts[0]+counts[1] == 8:
			stage = 1
		return true
	if stage == 2 and health[role] > 0:
		if health[1-role] == 0 and pos.distance_to(players[1-role]) < 2.6:
			health[1-role] = 3
			return true
		if not countdown and not together(players):
			return false
		if role != attacker() or pos.distance_to(NESTS[defeated]) > REACH:
			return false
		if marked:
			defeated += 1
			health[0] = mini(4,health[0]+1)
			health[1] = mini(4,health[1]+1)
			if defeated == 4:
				stage = 3
		countdown = PULSE
		marked = not marked
		return true
	return false

func attacker() -> int:
	return (defeated + int(marked)) % 2

func victim() -> int:
	return attacker() if health[attacker()] else 1-attacker()

func together(players: PackedVector2Array) -> bool:
	return maxf(players[0].y,players[1].y) < TERRACE

# The centre rib shelters both companions while either one braces it.
# A fallen player cannot hold it, so a stranded rescuer can still regroup.
func bracing(pos: Vector2, role: int) -> bool:
	return health[role] > 0 and absf(pos.x) <= RIB_HALF_WIDTH

func sheltered(players: PackedVector2Array) -> bool:
	return not together(players) or bracing(players[0],0) or bracing(players[1],1)

func tick(players: PackedVector2Array) -> void:
	if stage == 1:
		if not lifted:
			lifted = players[0].distance_to(LIFTS[0])<1.32 and players[1].distance_to(LIFTS[1])<1.32
			return
		if opened < 4 and players[opened%2].distance_to(PLATES[opened]) < 1.5:
			opened += 1
		if opened == 4:
			stage = 2
	elif stage == 2:
		if health[0]+health[1] == 0:
			rescue += 1
			if rescue >= 150:
				rescue = 0
				health.fill(4)
				countdown = 0
				marked = false
				epoch += 1
				var spawn := checkpoint()
				players[0] = spawn[0]
				players[1] = spawn[1]
			return
		# The first mark wakes the pulse. Until then both can explore freely.
		if countdown == 0:
			return
		if sheltered(players):
			countdown = maxi(countdown, PULSE)
			return
		countdown -= 1
		if countdown == 0:
			health[victim()] -= 1
			countdown = PULSE
	elif stage == 3:
		victory = victory or journey.tick(players)

func height(pos: Vector2) -> float:
	if -pos.y >= Journey.SHORE:
		return Crossing.offset().y + Crossing.floor_at(pos-Crossing.ORIGIN)
	return journey.height(-pos.y)

func save_state() -> PackedInt32Array:
	# Keep defeated enemies on restart, and resume the encounter at rest.
	var data := snapshot()
	data[5] = 0
	data[6] = 4
	data[7] = 4
	data[8] = 0
	data[9] = 0
	return data
