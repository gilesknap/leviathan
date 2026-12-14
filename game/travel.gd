extends RefCounted

# Positions stay in the departing chapter's XZ frame, including on deck.
# Only elapsed ride ticks need replicating alongside the usual pair snapshot.
const Atlas = preload("res://atlas.gd")
const BRANCH := 1.
const ARRIVAL := 1.05
var art: Script
var source: RefCounted
var destination: RefCounted
var frame: Transform3D
var path: PackedVector3Array
var distance := PackedFloat64Array([0.])
var width: float
var duration: int
var ticks := 0
var start: Vector3
var approach_width: float
var entries := PackedVector3Array()

static func xz(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)

static func floor_point(room: RefCounted, p: Vector2) -> Vector3:
	return Vector3(p.x,room.height(p),p.y)

func _init(script: Script, before: RefCounted, after: RefCounted) -> void:
	art = script
	source = before
	destination = after
	frame = Atlas.placement(art.FROM).affine_inverse()*Atlas.placement(art.TO)
	path = art.route()
	width = art.width()
	duration = roundi(60.*art.ride_seconds())
	for i in range(1,path.size()):
		distance.append(distance[-1]+path[i-1].distance_to(path[i]))
	for p in destination.checkpoint():
		entries.append(frame*floor_point(destination,p))
	# Some checkpoint() implementations restore the last puzzle, even
	# after it was solved. Start their approach on the actual exit floor.
	var pair: PackedVector2Array = source.checkpoint()
	var exit := (pair[0]+pair[1])*.5
	match art.FROM:
		"prism": exit = Vector2(0,-108)
		"wing": exit = (source.perch(0)+source.perch(1))*.5
		"whistle": exit = Vector2(0,source.END)
		"loom": exit = Vector2(0,-source.RUN*source.flight-26)
		"tide": exit = Vector2(0,-171)
		"resonance": exit = (source.end(0)+source.end(1))*.5
	start = floor_point(source,exit)
	approach_width = width
	if art.FROM in ["berth","highstreet","eclipse"]:
		approach_width = BRANCH
	elif art.FROM == "helm":
		approach_width = 1.6

func restart() -> PackedVector2Array:
	var p := xz(path[0])
	var gap := Vector2.RIGHT*(width*.8 if duration else .75)
	return PackedVector2Array([p-gap,p+gap])

func sample(metres: float) -> Vector3:
	var i := clampi(distance.bsearch(metres),1,path.size()-1)
	return path[i-1].lerp(path[i],clampf(inverse_lerp(distance[i-1],distance[i],metres),0.,1.))

func fraction(p: Vector2) -> float:
	if duration:
		return smoothstep(0.,duration,ticks)
	var best := INF
	var along := 0.
	for i in range(1,path.size()):
		var a := xz(path[i-1])
		var d := xz(path[i])-a
		var t := clampf((p-a).dot(d)/d.length_squared(),0.,1.)
		var gap := p.distance_squared_to(a+d*t)
		if gap < best:
			best = gap
			along = lerpf(distance[i-1],distance[i],t)
	return along/distance[-1]

func centre(p := Vector2.ZERO) -> Vector3:
	return sample(fraction(p)*distance[-1])

static func line(p: Vector2, a: Vector3, b: Vector3) -> Vector3:
	var d := xz(b-a)
	if d.length_squared() < .00001:
		return b
	return a.lerp(b,clampf((p-xz(a)).dot(d)/d.length_squared(),0.,1.))

static func disc(p: Vector2, anchor: Vector3, radius: float) -> Vector2:
	return xz(anchor)+(p-xz(anchor)).limit_length(radius)

func riding() -> bool:
	return ticks > 0 and ticks < duration

func branch_at(p: Vector2, role: int) -> Vector3:
	if art.TO == "lowstreet" and role:
		# Walk down the first tread rather than cutting the corner in mid-air.
		var approach := line(p,path[-1],entries[0])
		var tread := line(p,entries[0],entries[1])
		return tread if p.distance_to(xz(tread)) < p.distance_to(xz(approach)) else approach
	return line(p,path[-1],entries[role])

func move(pos: Vector2, motion: Vector2, role: int) -> Vector2:
	if art.FROM == "helm" and pos.y >= -2.65 and source.valid(pos,role):
		# Keep the hatch and separated side stations solid until the crew
		# reaches the central wooden walk.
		return source.move(pos,motion,role)
	var p := pos+motion
	var point := centre(p)
	var mid := xz(point)
	var closest := mid+(p-mid).clampf(-width,width) if duration else disc(p,point,width)
	if riding() or closest.is_equal_approx(p):
		return closest
	if ticks == duration:
		var dock := disc(p,branch_at(p,role),BRANCH)
		if dock.distance_squared_to(p) < closest.distance_squared_to(p):
			closest = dock
	if not ticks and (duration or fraction(pos)*distance[-1] < width*2):
		var ramp := disc(p,line(p,start,path[0]),approach_width)
		if ramp.distance_squared_to(p) < closest.distance_squared_to(p):
			closest = ramp
		# The first player can still be elsewhere in a completed chapter.
		# Keep that chapter's own walls and never snap them to the ramp.
		if pos.distance_to(xz(start)) > approach_width-.1 and (not source.has_method("valid") or source.valid(pos,role)):
			var old: Vector2 = source.move(pos,motion,role)
			if old.distance_squared_to(p) < closest.distance_squared_to(p) and old.distance_to(pos) <= motion.length()+.001:
				closest = old
	return pos+(closest-pos).limit_length(motion.length())

func height(p: Vector2) -> float:
	var point := centre(p)
	var gap := p.distance_to(xz(point))
	if ticks == duration:
		for i in 2:
			var branch := branch_at(p,i)
			if p.distance_to(xz(branch)) < gap:
				point = branch
				gap = p.distance_to(xz(point))
		var d := minf(p.distance_to(xz(entries[0])),p.distance_to(xz(entries[1])))
		if d < BRANCH+.6:
			var q := local(p)
			# Just beyond a spiral's upper lip, height() samples the floor
			# a storey below the landing. Stay on the apron until the lip.
			if art.TO in ["lowstreet","eclipse"] and not (destination.valid(q,0) or destination.valid(q,1)):
				return point.y
			return lerpf(destination.height(q)+frame.origin.y,point.y,smoothstep(ARRIVAL,BRANCH+.6,d))
	if not ticks and (duration or fraction(p)*distance[-1] < width*2):
		# The first path point's radius can overlap a sloping approach.
		var ramp := line(p,start,path[0])
		if p.distance_to(xz(ramp)) < gap:
			point = ramp
			gap = p.distance_to(xz(ramp))
		elif not duration and gap <= width:
			return point.y
		if duration and maxf(absf(p.x-path[0].x),absf(p.y-path[0].z)) <= width:
			return path[0].y
		if gap > approach_width:
			return lerpf(point.y,source.height(p),smoothstep(approach_width,approach_width+.75,gap))
	return point.y

func local(p: Vector2) -> Vector2:
	return xz(frame.affine_inverse()*Vector3(p.x,0,p.y))

func ready(p: Vector2, role: int) -> bool:
	if ticks != duration or p.distance_to(xz(entries[role])) > ARRIVAL:
		return false
	var q := local(p)
	if destination.has_method("valid"):
		return destination.valid(q,role)
	if art.TO == "silk":
		return destination.floor_at(q,role)
	return destination.move(q,Vector2.ZERO,role).is_equal_approx(q)

func aboard(p: Vector2) -> bool:
	return p.distance_to(xz(path[0])) <= width*.7

func advance(pair: PackedVector2Array) -> bool:
	if ticks < duration:
		if not ticks and not (aboard(pair[0]) and aboard(pair[1])):
			return false
		var old := centre()
		ticks += 1
		var delta := xz(centre()-old)
		for i in 2:
			pair[i] += delta
		return false
	return ready(pair[0],0) and ready(pair[1],1)

# Also used by the HUD. Follow the path to the common landing before
# branching, even if the two players approached on opposite sides.
func target(p: Vector2, role: int) -> Vector2:
	if riding() or ready(p,role):
		return p
	var along := fraction(p)*distance[-1]
	# The player can still leave a station during the final countdown.
	if art.FROM == "helm" and p.y >= -2.65 and absf(p.x) > 1.65:
		if p.y >= 4.:
			return Vector2(0,5.)
		var lane := signf(p.x)*8.
		return Vector2(lane,p.y) if absf(lane-p.x) > 1. else Vector2(lane,5.)
	if along < .01 and p.distance_to(xz(path[0])) > width:
		return xz(line(p,start,path[0])).move_toward(xz(path[0]),1.)
	if duration and not ticks:
		return xz(path[0])+Vector2.RIGHT*(role*2-1)*.7
	var branch := xz(branch_at(p,role))
	if not duration and along < distance[-1]-.45 and p.distance_to(branch) > BRANCH:
		return xz(sample(along+1.5))
	if p.distance_to(branch) > BRANCH:
		return branch
	if art.TO == "lowstreet" and role and p.distance_to(xz(entries[0])) > .35 and branch.is_equal_approx(xz(line(p,path[-1],entries[0]))):
		return xz(entries[0])
	return xz(entries[role])
