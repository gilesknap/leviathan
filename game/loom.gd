extends RefCounted

# Depth increases towards the sea. Each flight has three narrow spans and
# two broad turning galleries. All dimensions are shared with the view.
const RUN := 36.0
const SLOPE := 0.115
const START := [4.0, 15.0, 26.0]
const PATHS := [
	[[0,1,2], [1,2,0]], [[2,0,1], [0,1,2]],
	[[1,0,2], [2,1,0]], [[0,2,1], [1,0,2]],
	[[2,1,0], [0,2,1]], [[1,2,0], [2,0,1]]
]
# Bits 0..2 represent the human's spans, 3..5 the robot's.
const CHORDS := [
	[8,16,32,1,2,4], [32,8,16,2,4,1],
	[24,48,32,3,6,4], [48,40,16,5,3,1],
	[25,48,32,3,6,36], [49,40,16,5,3,17]
]
# In the short descent Low touches the other bank's first two lamps.
# Middle and High overlap on their third and echo back to our third
# and second respectively. Keep SCORE unchanged so saved locks hold.
const DUET := [24,52,34,3,38,20]
const SCORE := [0b011101,0b110011,0b101011,0b111101,0b110111,0b111111]
const NOTES := ["Low", "Middle", "High"]
var stage := 0
var victory := false
var health := PackedInt32Array([4,4])
# Two crossings introduce the clock. Old saves already on a later flight
# retain their original six-flight geometry through the end of this region.
const INTRO := 2
var flights := INTRO
var flight := 0
var pressed := 0
var catches := 0
var records := 0

func snapshot() -> PackedInt32Array:
	return PackedInt32Array([stage,flight,pressed,catches,records,int(victory),health[0],health[1]])

func apply(data: PackedInt32Array) -> void:
	stage = data[0]
	flight = data[1]
	flights = PATHS.size() if flight > INTRO or (flight == INTRO and stage != 3) else INTRO
	pressed = data[2]
	catches = data[3]
	records = data[4]
	victory = bool(data[5])
	health = data.slice(6,8)

func checkpoint() -> PackedVector2Array:
	var z := -RUN*flight + (8.0 if flight == 0 else 2.4)
	return PackedVector2Array([Vector2(-10,z),Vector2(10,z)])

func height(pos: Vector2) -> float:
	return pos.y*SLOPE

func lane(role: int, index: int) -> float:
	return (4.0+6*index)*(-1 if role == 0 else 1)

func track(f: int, role: int, span: int) -> float:
	return lane(role,PATHS[f][role][span])

func console(f: int, role: int, index: int) -> Vector2:
	return Vector2(lane(role,index), -RUN*f-0.8)

func catch_point(f: int, role: int, turn: int) -> Vector2:
	var route: Array = PATHS[f][role]
	return Vector2(lane(role,3-route[turn]-route[turn+1]),-RUN*f-12.5-11*turn)

func recorder(f: int, role: int) -> Vector2:
	return Vector2(-18.1 if role == 0 else 18.1,-RUN*f+2.45)

func nearest(role: int, pos: Vector2) -> int:
	if stage < 3 and not locked():
		for i in 3:
			if pos.distance_to(console(flight,role,i)) < 1.85:
				return i
	return -1

func locked() -> bool:
	return stage == 3 or pressed == SCORE[flight]

func chord(f: int, key: int) -> int:
	return DUET[key] if flights == INTRO and f == 1 else CHORDS[f][key]

func tuning(f: int) -> int:
	if f < flight:
		return 63
	var diff: int = SCORE[f] ^ (pressed if f == flight else 0)
	var result := 63
	for i in 6:
		if diff & (1<<i):
			result ^= chord(f,i)
	return result

func needs_catch(f: int, turn: int) -> bool:
	if flights == INTRO:
		return f == 1 and turn == 1
	return f >= 4 or (f >= 2 and turn == f%2)

func released(f: int, role: int, turn: int) -> bool:
	return f < flight or not needs_catch(f,turn) or (f == flight and bool(catches & (1<<(2*role+turn))))

# The low four bits are permanent releases. The next four hold the
# diamonds picked up but still waiting to be drawn across a gallery.
func drawing(role: int, turn: int) -> bool:
	return bool(catches & (16 << (role*2+turn)))

func socket(role: int, turn: int) -> Vector2:
	return Vector2(track(flight,role,turn+1),catch_point(flight,role,turn).y)

func open_span(f: int, role: int, span: int) -> bool:
	return f < flight or (f == flight and locked() and (span == 0 or released(f,1-role,span-1)))

func interact(role: int, players: PackedVector2Array) -> bool:
	if stage == 3:
		return false
	var pos := players[role]
	if not (records & (1<<flight)) and pos.distance_to(recorder(flight,role)) < 1.8:
		records |= 1<<flight
		return true
	var i := nearest(role,pos)
	if i < 0:
		return false
	pressed ^= 1<<(3*role+i)
	return true

func tick(players: PackedVector2Array) -> void:
	if stage == 3:
		victory = victory or maxf(players[0].y,players[1].y) < -RUN*flight-24
		return
	if not locked():
		return
	for role in 2:
		for t in 2:
			if released(flight,role,t):
				continue
			var bit := 1 << (role*2+t)
			if players[role].distance_to(catch_point(flight,role,t)) < 1.75:
				catches |= bit << 4
			if drawing(role,t) and players[role].distance_to(socket(role,t)) < 1.6:
				catches = (catches & ~(bit << 4)) | bit
	if maxf(players[0].y,players[1].y) < -RUN*(flight+1)+3.45:
		flight += 1
		stage = 3 if flight == flights else flight >> 1
		pressed = 0
		catches = 0

func valid(p: Vector2, role: int) -> bool:
	var d := -p.y
	var x := p.x*(-1 if role == 0 else 1)
	if d > RUN*flights+4:
		return stage == 3 and d <= RUN*flights+28 and absf(x) <= maxf(3.2,19-(d-RUN*flights-4)*1.15)
	if x < 1.1 or x > 18.9 or d < -10:
		return false
	if d < 0:
		return true
	var f := floori(d/RUN)
	if f >= flights:
		return true
	d -= f*RUN
	for s in 3:
		if d > START[s]-0.32 and d < START[s]+6.32:
			return open_span(f,role,s) and absf(p.x-track(f,role,s)) <= 1.48
	return true

func move(pos: Vector2, motion: Vector2, role: int) -> Vector2:
	var steps := maxi(1, ceili(motion.length()/0.25))
	var delta := motion/steps
	for i in steps:
		var across := pos + Vector2(delta.x,0)
		if valid(across,role):
			pos = across
		var along := pos + Vector2(0,delta.y)
		if valid(along,role):
			pos = along
	return pos

func steer(pos: Vector2, goal: Vector2, use := false) -> Vector3:
	var move_dir := pos.direction_to(goal) if pos.distance_to(goal) > 0.26 else Vector2.ZERO
	return Vector3(move_dir.x,move_dir.y,1 if use and pos.distance_to(goal)<0.55 else 0)

func probe(role: int, players: PackedVector2Array) -> Vector3:
	var pos := players[role]
	var d := -pos.y-flight*RUN
	if stage == 3:
		var x := lane(role,0)*0.32
		if absf(pos.x-x)>0.48 and d < 5:
			return steer(pos, Vector2(x,-flight*RUN-2))
		return steer(pos, Vector2(x,-flight*RUN-26))
	if not locked():
		for i in 3:
			if (pressed^SCORE[flight]) & (1<<(role*3+i)):
				return steer(pos,console(flight,role,i),true)
	# A partner may have opened our last span before we stepped on their catch.
	if d >= START[2]-.32 and not released(flight,role,1):
		var x := track(flight,role,2)
		if d >= START[2]+6.32 and absf(pos.x-x) > .5:
			return steer(pos,Vector2(x,-flight*RUN-34))
		return steer(pos,Vector2(x,-flight*RUN-23.5))
	for s in 3:
		var start: float = START[s]
		if d >= start+7.9:
			continue
		if s > 0 and not released(flight,role,s-1):
			return steer(pos,socket(role,s-1) if drawing(role,s-1) else catch_point(flight,role,s-1))
		var x := track(flight,role,s)
		if d < start and absf(pos.x-x)>0.5:
			return steer(pos,Vector2(x,-flight*RUN-start+2.5))
		return steer(pos,Vector2(x,-flight*RUN-start-8.55))
	return Vector3.ZERO
