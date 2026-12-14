extends RefCounted

# The last stretch of stage 3. Positive distances run forward along -Z.
enum { NONE, MOON, STAR }
const NAMES := ["","Moon","Star"]
const CUTS := [Vector2(-3.6,-92),Vector2(3.6,-92)]
const FORK := 96.
const PERCH := 106.
const JOIN := 116.
const DOCK := 122.
const TRIP := 44.
const DURATION := 720
const SHORE := DOCK+TRIP+4.
const END := SHORE+10.
const DECK := 3.2
const REACH := 2.35

var active := false
var picks := PackedInt32Array([NONE,NONE])
# Each line belongs to a different player. Either may take either bank.
var lines := PackedInt32Array([0,0])
var flight := 0

func snapshot() -> PackedInt32Array:
	return PackedInt32Array([int(active),picks[0],picks[1],lines[0],lines[1],flight])

func apply(state: PackedInt32Array) -> void:
	active = bool(state[0])
	picks = state.slice(1,3)
	lines = state.slice(3,5)
	flight = state[5]

func valid(stage: int, victory: bool) -> bool:
	if not active:
		return not flight and not picks[0] and not picks[1] and not lines[0] and not lines[1]
	if stage != 3 or flight < 0 or flight > DURATION or (victory and flight < DURATION):
		return false
	for i in 2:
		if picks[i] not in [NONE,MOON,STAR] or lines[i] not in [-1,0,1]:
			return false
	if (lines[0] or lines[1]) and (not choice() or lines[0] == lines[1]):
		return false
	return not flight or joined()

func choice() -> int:
	return picks[0] if picks[0] == picks[1] else NONE

func joined() -> bool:
	return lines[0] * lines[1] == -1

static func path(d: float) -> float:
	return 2.8 + 7.2 * sin(PI * clampf((d-FORK)/(JOIN-FORK),0.,1.))

static func height(d: float) -> float:
	# Both wheels and the last boarding seam sit on level ground.
	return 3.2*(smoothstep(FORK,PERCH-2.,d)+smoothstep(PERCH+2.,JOIN,d))

static func boat(ticks: float) -> float:
	return DOCK + TRIP*smoothstep(0.,DURATION,ticks)

func checkpoint(arrived := false) -> PackedVector2Array:
	if flight:
		var z := -END if arrived else -boat(flight)
		return PackedVector2Array([Vector2(-1.4,z),Vector2(1.4,z)])
	if lines[0] or lines[1]:
		var left := lines[0] if lines[0] else -lines[1]
		var p := Vector2(path(PERCH)*left,-PERCH+1.)
		return PackedVector2Array([p,Vector2(-p.x,p.y)])
	var dist := FORK-1. if choice() else 86.
	return PackedVector2Array([Vector2(-1.6,-dist),Vector2(1.6,-dist)])

func move(pos: Vector2, motion: Vector2) -> Vector2:
	var next := pos+motion
	var d := -next.y
	if flight:
		var centre := boat(flight)
		d = clampf(d,centre-3.6,END+2. if flight == DURATION else centre+3.6)
		return Vector2(clampf(next.x,-DECK,DECK),-d)
	d = clampf(d,84.,DOCK+3.6 if joined() else (PERCH+1.5 if choice() else FORK))
	var width := 5.6 if d >= 87. and d <= FORK else (DECK if d >= JOIN else 2.6)
	if d > FORK and d < JOIN:
		var bank := signf(pos.x) if -pos.y > FORK and -pos.y < JOIN else signf(next.x)
		# Slide along the curved rail, even when walking straight forward.
		var x := clampf(absf(next.x),path(d)-1.9,path(d)+1.9)
		return Vector2(x if bank >= 0 else -x,-d)
	return Vector2(clampf(next.x,-width,width),-d)

static func nearest(pos: Vector2) -> int:
	for i in 2:
		if CUTS[i].distance_to(pos) <= REACH:
			return i+1
	return NONE

static func line_at(pos: Vector2) -> int:
	return int(signf(pos.x)) if Vector2(absf(pos.x),pos.y).distance_to(Vector2(path(PERCH),-PERCH)) < REACH else 0

func interact(role: int, pos: Vector2) -> bool:
	if not choice():
		var cut := nearest(pos)
		if not cut or picks[role] == cut:
			return false
		picks[role] = cut
		return true
	var bank := line_at(pos)
	if not bank or lines[role] or lines[1-role] == bank:
		return false
	lines[role] = bank
	return true

func tick(players: PackedVector2Array) -> bool:
	var behind := -maxf(players[0].y,players[1].y)
	if not active:
		active = behind >= 84.
	elif joined() and flight < DURATION and (flight > 0 or behind >= DOCK-2.5):
		var previous := boat(flight)
		flight += 1
		var drift := boat(flight)-previous
		for role in 2:
			players[role].y -= drift
	return flight == DURATION and behind >= END-2.

# Follow the physical paths using ordinary movement and use requests. On a
# partial save honour a partner's first suggestion and choice of bank.
func probe(role: int, pos: Vector2) -> Vector3:
	var next := Vector2(2*role-1,-END)
	var use := false
	if not choice():
		var pick := picks[0] if picks[0] else (picks[1] if picks[1] else MOON)
		next = CUTS[pick-1]+Vector2(2*role-1,1)
		use = picks[role] != pick
	elif not lines[role]:
		var bank := -lines[1-role] if lines[1-role] else 2*role-1
		if -pos.y > FORK and pos.x*bank < 0:
			next = Vector2(2.8*signf(pos.x),-FORK+1.)
		elif -pos.y <= FORK and pos.x*bank < 1.:
			next = Vector2(2.8*bank,-FORK+1.)
		else:
			next = Vector2(bank*path(PERCH),-PERCH)
			use = true
	elif not joined():
		return Vector3.ZERO
	elif flight < DURATION:
		next = Vector2(2*role-1,-boat(flight))
	if pos.distance_to(next) < .32:
		return Vector3(0,0,int(use))
	var direction := pos.direction_to(next)
	return Vector3(direction.x,direction.y,0)
