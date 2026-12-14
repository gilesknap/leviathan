extends RefCounted

# Each shelf spans 16 metres, then a twenty-metre updraft to the landing above.
# Always use physical shelf numbers for world positions (including chime lookup).
const PITCH := 36.0
const RISE := 10.0
const SUMMIT := 5
const NESTS := [0,2,4]
const CALL := [2,0]
const LOADS := [[2,4,6],[1,2,3]]
const TOTAL := [7,5]
const JAMMED := [2,0]
const PARTS := ["HRRH","RHRHH"]
const MELODY := ["1321","32132"]
const NOTES := ["Low","Mid","High"]
const START := [0,1,3,SUMMIT,SUMMIT+1]
const DRAW := 5.0
const FLIGHT := 300
const FIVE_SHELVES := 8 # Old saves used shelf IDs 0..7 in the same ten words.
var stage := 0:
	set(value):
		stage = value
		if shelf < START[stage] or shelf >= START[stage+1]:
			shelf = START[stage]
			beat = 0
var victory := false
var health := PackedInt32Array([4,4])
var shelf := 0
var selected := PackedInt32Array([-1,-1])
var beat := 0
var released := 0
var ascent := 0
var records := 0
var last_record := -1
var pages := 0

func snapshot() -> PackedInt32Array:
	return PackedInt32Array([stage,int(victory),FIVE_SHELVES+shelf,selected[0],selected[1],
		ascent if stage == 3 else beat,released,records,last_record,pages])

func apply(data: PackedInt32Array) -> void:
	var id := data[2]
	var legacy := id < FIVE_SHELVES
	# Bank the retired second call and third duet. Keep both weights,
	# both retained scores, all six recordings and either summit latch.
	if legacy:
		shelf = [0,1,1,2,3,4,SUMMIT,SUMMIT][id]
		stage = [0,1,1,1,2,2,3,3][id]
	else:
		shelf = id-FIVE_SHELVES
		stage = data[0]
	victory = data[1] != 0
	selected = data.slice(3,5)
	if legacy and id == 1:
		selected.fill(-1)
	beat = data[5] if stage == 2 else 0
	ascent = data[5] if stage == 3 and not legacy else 0
	if victory:
		ascent = FLIGHT
	released = data[6]
	records = data[7]
	last_record = data[8]
	pages = data[9]

static func center(role: int) -> float:
	return -7.0 if role == 0 else 7.0

static func throat(i: int, role: int) -> float:
	return center(role) + (3.0 if (i+role)%2 else -3.0)

static func string_at(i: int, role: int, n: int) -> Vector2:
	return Vector2(center(role)+(n-1)*3.5,-i*PITCH-13)

static func nest(i: int, role: int) -> Vector2:
	return Vector2(center(role)*1.75,-i*PITCH-9.5)

static func perch(role: int) -> Vector2:
	return Vector2(-1.35+2.7*role,-SUMMIT*PITCH-9)

static func draw(role: int, p: Vector2) -> float:
	if -p.y < SUMMIT*PITCH+2:
		return 0
	return clampf(p.x if role else -p.x,0,DRAW)

func checkpoint() -> PackedVector2Array:
	var z := -shelf*PITCH
	if shelf == SUMMIT:
		var pair := PackedVector2Array([Vector2(-7,z),Vector2(7,z)])
		for side in 2:
			if released & (1<<side):
				pair[side] = perch(side)
				if ascent:
					pair[side].x = center(side)
		return pair
	return PackedVector2Array([Vector2(throat(shelf,0),z),Vector2(throat(shelf,1),z)])

func height(p: Vector2) -> float:
	var distance := maxf(0,-p.y)
	if ascent and distance >= SUMMIT*PITCH-2:
		return RISE*(SUMMIT+smoothstep(0,FLIGHT,ascent))
	return RISE*(floorf(distance/PITCH)+smoothstep(16,PITCH,fmod(distance,PITCH)))

func move(pos: Vector2, motion: Vector2, role: int) -> Vector2:
	var p := pos+motion
	p.y = clampf(p.y,-shelf*PITCH-15.6,1.9)
	var x := center(role)
	if ascent:
		p.y = minf(p.y,-SUMMIT*PITCH+1.6)
	if -p.y >= SUMMIT*PITCH-2 or (-pos.y >= SUMMIT*PITCH-2 and absf(pos.x-x)>1.6):
		p.y = minf(p.y,-SUMMIT*PITCH+2)
		p.x = clampf(p.x,-13.35,13.35)
		return p
	p.x = clampf(p.x,x-6.35,x+6.35)
	# The small robot passes inside the hollow vein. Walk either way
	# through any unlocked current until the shared deck takes off.
	for i in SUMMIT:
		var d := -p.y-i*PITCH
		var rib := d > 2 and d < 8
		var wind := d > 16 and d < PITCH-2
		if rib or wind:
			var mid := throat(i,role) if rib else x
			var width := (1.28 if role == 0 else .98) if rib else 1.6
			if absf(pos.x-mid) > width:
				p.y = pos.y
			else:
				p.x = clampf(p.x,mid-width,mid+width)
			break
	return p

func nearest(role: int, p: Vector2) -> int:
	if stage < 3:
		for n in 3:
			if p.distance_to(string_at(shelf,role,n)) < 1.48:
				return n
	return -1

func turn() -> int:
	return 0 if PARTS[shelf-START[2]][beat] == "H" else 1

func answer(role: int) -> int:
	match stage:
		0: return CALL[role]
		1:
			for a in 3:
				for b in 3:
					if b != JAMMED[shelf-1] and LOADS[0][a]+LOADS[1][b] == TOTAL[shelf-1]:
						return a if role == 0 else b
		2: return int(MELODY[shelf-START[2]][beat])-1
	return -1

func interact(role: int, players: PackedVector2Array) -> bool:
	var p := players[role]
	for i in NESTS:
		if i <= shelf and p.distance_to(nest(i,role)) < 1.5:
			var index := 2*NESTS.find(i)+role
			if records & (1<<index):
				return false # The listener can replay it locally.
			last_record = index
			records |= 1<<last_record
			pages += 1
			return true
	if stage == 3:
		if p.distance_to(perch(role)) > 1.6 or released & (1<<role):
			return false
		released |= 1<<role
		return true
	var n := nearest(role,p)
	if n < 0:
		return false
	if stage == 2:
		# The opposite string damps the overtone. Either voice can get
		# into place first and wait indefinitely for the other.
		if turn() != role or n != answer(role) or nearest(1-role,players[1-role]) != 2-n:
			return false
		beat += 1
		if beat < PARTS[shelf-START[2]].length():
			return true
	else:
		if stage == 1 and role == 1 and n == JAMMED[shelf-1]:
			return false
		if selected[role] == n:
			return false
		selected[role] = n
		if selected[0] != answer(0) or selected[1] != answer(1):
			return true
	selected.fill(-1)
	beat = 0
	shelf += 1
	if shelf == START[stage+1]:
		stage += 1
	return true

func progress() -> Array:
	return [ascent > 0,victory]

func tick(players: PackedVector2Array) -> void:
	if released != 3 or victory:
		return
	if not ascent and (draw(0,players[0]) < DRAW or draw(1,players[1]) < DRAW):
		return
	ascent += 1
	victory = ascent >= FLIGHT

func probe(role: int, players: PackedVector2Array) -> Vector3:
	if ascent:
		return Vector3.ZERO
	var p := players[role]
	var target := perch(role)
	var play := true
	var drawing := released & (1<<role)
	# Aim across each landing before pushing against its lip. Keep aiming
	# beyond the exit until clear, even if the other player is far ahead.
	for i in SUMMIT:
		var d := -p.y-i*PITCH
		if d < 8.15:
			target = Vector2(throat(i,role),-i*PITCH-9)
			break
		if i == shelf:
			if stage < 2 and selected[role] == answer(role):
				return Vector3.ZERO
			var n := answer(role)
			if stage == 2:
				play = turn() == role and nearest(1-role,players[1-role]) == 2-n
				if turn() != role:
					n = 2-n
			target = string_at(i,role,n)
			break
		if d < PITCH-1.85:
			target = Vector2(center(role),-(i+1)*PITCH)
			break
	if -p.y >= SUMMIT*PITCH-1.85 and drawing:
		target.x = center(role)
		if draw(role,p) == DRAW:
			return Vector3.ZERO
	var dir := p.direction_to(target)
	return Vector3(0,0,int(play)) if p.distance_to(target)<.5 else Vector3(dir.x,dir.y,0)
