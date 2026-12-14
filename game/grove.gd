extends RefCounted

# Each crown is a disc. New runners connect them as the sunling feeds.
const Crossing = preload("res://crossing.gd")
var approach := false
const COVE := 24
const CENTERS := [
	Vector2(0,0), Vector2(-14,3), Vector2(-11,-11), Vector2(12,-10), Vector2(15,4),
	Vector2(0,-23),
	Vector2(-10,-32), Vector2(-23,-41), Vector2(-8,-47), Vector2(-18,-57),
	Vector2(12,-31), Vector2(19,-44), Vector2(8,-56),
	Vector2(-4,-70), Vector2(-18,-70), Vector2(-4,-84), Vector2(10,-70), Vector2(-4,-59),
	Vector2(9,-94), Vector2(21,-92), Vector2(29,-106),
	Vector2(-28,0), Vector2(33,-38), Vector2(-32,-79),
	Vector2(-30,-13)
]
const RADII := [7,5,6,5,6, 6, 5,6,5,5, 5,6,5, 6,5,6,5,4, 5,5,7, 5,5,6, 5]
const LINKS := [
	[0,1],[0,2],[0,3],[0,4],[1,2],[3,4],[1,21],
	[0,5,1],[5,6,1],[5,10,1],[6,7,1],[6,8,1],[7,8,1],[8,9,1],[7,9,1],
	[10,11,1,1],[11,22,1,1],[11,12,1,2],
	[9,17,2],[12,17,2],[17,13,2],[17,14,2],[17,16,2],[14,13,2],[16,13,2],
	[13,15,2],[14,15,2],[16,15,2],[14,23,2],
	[15,18,3],[18,19,3],[19,20,3],
	[21,COVE]
]
const WIDTH := 1.65
const FLOWERS := ["Lace","Crown","Bell","Fan"]
const SCENTS := ["Salt","Fig","Honey","Rain"]
const BEATS := [2,4,1,3]
const SOURCE := [3,2]
const PERCH := ["Reed","Spire","Shell","Thorn"]
const ROUTE := [1,0,3]
const LIFT := [2,1,2]
const HEIGHTS := ["low","middle","high"]
const VALVES := ["Dusk","Ice","Dawn","Ember"]
const HOLD := 75
const REACH := 2.5
const FOOT := .92
var stage := 0
var victory := false
var health := PackedInt32Array([4,4])
var sample := PackedInt32Array([0,0])
var fed := 0
var misses := 0
var flights := 0
var aim := 0
var bloom := PackedInt32Array([0,0,0,0])
var charge := 0
var sap := PackedInt32Array([0,1,0,2])
var records := 0
var reading := -1
var page := 0

func snapshot() -> PackedInt32Array:
	var out := PackedInt32Array([stage,int(victory),fed,misses,flights,aim,charge,records])
	out.append_array(health)
	out.append_array(sample)
	out.append_array(bloom)
	out.append_array(sap)
	out.append(reading)
	out.append(page)
	return out

func apply(data: PackedInt32Array) -> void:
	stage = data[0]
	victory = data[1] != 0
	fed = data[2]
	misses = data[3]
	flights = data[4]
	aim = data[5]
	charge = data[6]
	records = data[7]
	health = data.slice(8,10)
	sample = data.slice(10,12)
	bloom = data.slice(12,16)
	sap = data.slice(16,20)
	reading = data[20]
	page = data[21]

func checkpoint() -> PackedVector2Array:
	if victory:
		return PackedVector2Array([CENTERS[20]+Vector2.LEFT,CENTERS[20]+Vector2.RIGHT])
	var p: Vector2 = CENTERS[[0,5,13,15][stage]]
	return PackedVector2Array([p+Vector2(-1.2,Crossing.ENTRY),p+Vector2(1.2,Crossing.ENTRY)])

func height(p: Vector2) -> float:
	if approach and absf(p.x) <= Crossing.Journey.DECK+.5 and p.y >= Crossing.ENTRY:
		return Crossing.floor_at(p)
	return Crossing.terrain(p)

func grown(edge: Array) -> bool:
	return edge.size() < 3 or stage > edge[2] or (stage == edge[2] and (edge.size() < 4 or flights >= edge[3]))

# Project onto the nearest bank to slide along edges without falling into the canopy.
func move(pos: Vector2, motion: Vector2, _role: int) -> Vector2:
	var p := pos+motion
	var best := pos
	var gap := INF
	if approach and p.y > Crossing.ENTRY:
		var width := Crossing.Journey.DECK
		best = p.clamp(Vector2(-width,Crossing.ENTRY),Vector2(width,Crossing.BACK))
		if best == p:
			return p
		gap = p.distance_to(best)
	for i in CENTERS.size():
		var d: float = p.distance_to(CENTERS[i])-RADII[i]
		if d <= 0:
			return p
		if d < gap:
			best = p+p.direction_to(CENTERS[i])*d
			gap = d
	for edge in LINKS:
		if not grown(edge):
			continue
		var q := Geometry2D.get_closest_point_to_segment(p,CENTERS[edge[0]],CENTERS[edge[1]])
		var d := p.distance_to(q)-WIDTH
		if d <= 0:
			return p
		if d < gap:
			best = p+p.direction_to(q)*d
			gap = d
	return best

func site(p: Vector2) -> int:
	# The cove is scenery. It has no usable station or field-note bit.
	for i in COVE:
		if p.distance_to(CENTERS[i]) <= REACH:
			return i
	return -1

func interact(role: int, players: PackedVector2Array) -> bool:
	var i := site(players[role])
	if i >= 21:
		records |= 1 << (i-21)
		reading = i-21
		page += 1
		return true
	match stage:
		0:
			if fed & (1 << role):
				return false
			if i >= 1 and i <= 4:
				sample[role] = i
			elif i == 0 and sample[role]:
				if sample[role] == SOURCE[role]:
					fed |= 1 << role
				else:
					misses += 1
				sample[role] = 0
				if fed == 3:
					stage = 1
			else:
				return false
		1:
			if charge == HOLD and aligned(players):
				if role != 0:
					return false
				flights += 1
				if flights == 3:
					stage = 2
			elif flights:
				return false
			elif role == 0 and i >= 6 and i <= 9:
				bloom[i-6] = (bloom[i-6]+1)%3
			elif role == 1 and i == 10+flights:
				aim = (aim+1)%4
			else:
				return false
			charge = 0
		2:
			if i < 14 or i > 17 or i%2 != role:
				return false
			for j in [i-14,(i-13)%4]:
				sap[j] = (sap[j]+1)%3
			if sap.count(2) == 4:
				stage = 3
		_:
			return false
	return true

# Beyond the first flight the petals and the lens follow weight.
# The centre stays neutral so either walker can cross to another setting.
static func dial(site_id: int, n: int) -> Vector2:
	var steps := 3 if site_id < 10 else 4
	return CENTERS[site_id]+Vector2.UP.rotated(n*TAU/steps)*1.56

func setting(role: int, p: Vector2) -> int:
	var i := site(p)
	if (role == 0 and i in [6,7,8,9]) or (role == 1 and i == 10+flights):
		for n in (3 if role == 0 else 4):
			if p.distance_to(dial(i,n)) <= FOOT:
				return n
	return -1

func aligned(players: PackedVector2Array) -> bool:
	if stage == 1 and flights and (setting(0,players[0]) != LIFT[flights] or setting(1,players[1]) != ROUTE[flights]):
		return false
	return stage == 1 and aim == ROUTE[flights] and bloom[aim] == LIFT[flights] \
		and site(players[0]) == 6+aim and site(players[1]) == 10+flights

func tick(players: PackedVector2Array) -> void:
	if stage == 1:
		if flights:
			var lift := setting(0,players[0])
			var bearing := setting(1,players[1])
			if lift >= 0:
				bloom[site(players[0])-6] = lift
			if bearing >= 0:
				aim = bearing
		charge = mini(charge+1,HOLD) if aligned(players) else 0
	elif stage == 3:
		victory = victory or (site(players[0]) == 20 and site(players[1]) == 20)

# Each turn advances two adjacent vessels. Choosing the first turn count
# fixes the remaining three, so hints adapt even after arbitrary mistakes.
func turns() -> PackedInt32Array:
	var best := PackedInt32Array()
	var cost := 100
	for first in 3:
		var plan := PackedInt32Array([first])
		var total := first
		for i in range(1,4):
			plan.append(posmod(2-sap[i]-plan[i-1],3))
			total += plan[i]
		if total < cost:
			best = plan
			cost = total
	return best

func goal(role: int) -> int:
	match stage:
		0:
			return 0 if sample[role] == SOURCE[role] or fed & (1 << role) else SOURCE[role]
		1:
			return 6+ROUTE[flights] if role == 0 else 10+flights
		2:
			var plan := turns()
			for i in [role,role+2]:
				if plan[i]:
					return 14+i
			return 13
	return 20

# Stateless route following. Start from either end of the runner underfoot,
# or from the centre of this crown, then relax distances back from the goal.
func waypoint(p: Vector2, target: int) -> Vector2:
	if approach and p.y > Crossing.ENTRY and p.length() > RADII[0]:
		return CENTERS[0]
	var distance := PackedFloat32Array()
	distance.resize(CENTERS.size())
	distance.fill(INF)
	distance[target] = 0
	var next := PackedInt32Array()
	next.resize(CENTERS.size())
	next[target] = target
	for step in CENTERS.size():
		var changed := false
		for edge in LINKS:
			if not grown(edge):
				continue
			var a: int = edge[0]
			var b: int = edge[1]
			if distance[a] < distance[b]:
				a = edge[1]
				b = edge[0]
			var d: float = distance[b]+CENTERS[a].distance_to(CENTERS[b])
			if d < distance[a]-.001:
				distance[a] = d
				next[a] = b
				changed = true
		if not changed:
			break
	var nearest := INF
	var result := p
	for i in CENTERS.size():
		var d := p.distance_to(CENTERS[i])
		if d < .55:
			return CENTERS[next[i]]
		if d <= RADII[i]+.01 and d+distance[i] < nearest:
			nearest = d+distance[i]
			result = CENTERS[i]
	for edge in LINKS:
		if not grown(edge):
			continue
		var q := Geometry2D.get_closest_point_to_segment(p,CENTERS[edge[0]],CENTERS[edge[1]])
		if p.distance_to(q) <= WIDTH+.01:
			for i in [edge[0],edge[1]]:
				var d := p.distance_to(CENTERS[i])+distance[i]
				if d < nearest:
					nearest = d
					result = CENTERS[i]
	return result

func probe(role: int, players: PackedVector2Array) -> Vector3:
	var p := players[role]
	var target := goal(role)
	if stage == 1 and flights and site(p) == target:
		var pad := dial(target,LIFT[flights] if role == 0 else ROUTE[flights])
		var move_dir := (pad-p).limit_length()
		if p.distance_to(pad) < .3:
			return Vector3(0,0,int(role == 0 and charge == HOLD and aligned(players)))
		return Vector3(move_dir.x,move_dir.y,0)
	if p.distance_to(CENTERS[target]) > 1.15:
		var dir := p.direction_to(waypoint(p,target))
		return Vector3(dir.x,dir.y,0)
	var use := false
	match stage:
		0:
			use = not (fed & (1 << role))
		1:
			if role == 0:
				use = bloom[target-6] != LIFT[flights] or (charge == HOLD and aligned(players))
			else:
				use = aim != ROUTE[flights]
		2:
			use = target != 13
	return Vector3(0,0,int(use))
