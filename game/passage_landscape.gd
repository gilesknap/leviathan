extends Node3D

const Landing = preload("res://landing.gd")
const Journey = preload("res://passage_journey.gd")
const Lantern = preload("res://passage_lantern.gd")
const Atrium = preload("res://atrium.gd")
const Art = preload("res://passage_art.gd")
const Passage = preload("res://passage.gd")
const Body = preload("res://body.gd")
const UP := Vector3.UP
var frames: Array[Node3D] = []
var hands: Array[Node3D] = []
var releases: Array[Node3D] = []
var flowers: Array[Node3D] = []
var wings: Array[Node3D] = []
var craft: Node3D
var signet := Lantern.new()
var school: Array[Lantern] = []
var time := 0.
var ticks := 0.
var first := true
var hall: Atrium
var road: Journey
var art := Art.new()

func build(atrium: Atrium, journey: Journey, landing: Landing = null) -> void:
	hall = atrium
	road = journey
	add_child(art)
	art.bud.radial_segments = 12
	art.bud.rings = 6
	if not landing:
		landing = Landing.new()
		add_child(landing)
		landing.build()
	craft = landing.craft
	add_child(signet)
	signet.build()
	hall.paving(12,10,-91,hall.amber)
	# A brass threshold covers the joint with the old gangway.
	hall.piece(hall.blocks,hall.brass,Vector3(0,.002,-86.5),Vector3(6,.026,1.01))
	hall.lamp(Vector3(0,4,-92),"ffc781",3.,12.)
	for i in 2:
		var side := 2*i-1
		var pos: Vector2 = Journey.CUTS[i]
		var base := Vector3(pos.x,0.,pos.y)
		var frame := Lantern.cut(art,self,i+1)
		frame.position = base+UP*1.48
		frames.append(frame)
		for k in 2:
			var radius := 1.3+.27*k
			art.hoop(art.brass,base+UP*.025,radius,.068,Basis.IDENTITY)
			art.hoop(art.light[k],base+UP*.062,radius,.026,Basis.IDENTITY)
			hands.append(art.cast(Vector3.ZERO))
		for k in 12:
			var spoke := Basis(UP,k*TAU/12.)
			art.stamp(art.bud,art.oxide,base+spoke.z*.54,Vector3(.3,.22,1.22),spoke)
			art.stamp(art.bud,art.ivory,base+spoke.z*.72+UP*.12,Vector3(.04,.04,.56),spoke)
		art.cast(Vector3.ZERO)
		track(side)
		reel(side)
		hall.lamp(Vector3(side*9,6,-106),"8de6ef",4.,12.)
	recovery()
	hall.flush()

func bank_point(side: int, d: float) -> Vector3:
	return Vector3(side*Journey.path(d),Journey.height(d),-d)

# The walkable surface is a ruled strip with horizontal cross sections.
# Build each row from the very same curve as movement and the camera.
func track(side: int) -> void:
	for half in 2:
		var start := Journey.FORK if half == 0 else Journey.PERCH+1.5
		var end := Journey.PERCH+1.5 if half == 0 else Journey.JOIN
		var strip := SurfaceTool.new()
		strip.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 41:
			var d := lerpf(start,end,k/40.)
			var p := bank_point(side,d)
			for s: int in [-1,1]:
				strip.set_normal(UP)
				strip.set_uv(Vector2(s,d))
				strip.add_vertex(p+Vector3.RIGHT*s*2.15)
			if k:
				for n in [-2,0,-1,-1,0,1]:
					strip.add_index(2*k+n)
			if k%2:
				art.stamp(art.block,art.brass,p,Vector3(4.27,.024,.032))
				art.stamp(art.bud,art.hairline,p+UP*.024,Vector3(.19,.035,.08))
			if k < 40:
				var tip := bank_point(side,lerpf(start,end,(k+1)/40.))
				for s: int in [-1,1]:
					var offset := Vector3.RIGHT*s*2.04
					art.bar(art.ivory,p+offset-UP*.14,tip+offset-UP*.14,.22,.39)
					art.bar(art.light[half],p+offset+UP*.075,tip+offset+UP*.075,.066,.055)
					art.bar(art.oxide,p+offset*.9,tip+offset*.9,.16,.04)
		var node := art.cast(Vector3.ZERO,hall)
		var floor_mesh := MeshInstance3D.new()
		floor_mesh.mesh = strip.commit()
		floor_mesh.material_override = art.enamel
		node.add_child(floor_mesh)
		wings.append(node)
	# A lattice of curling roots under each half of the living bridge.
	for strand in 5:
		var spine := PackedVector3Array()
		for k in 41:
			var d := Journey.FORK+k*.5
			var u := strand*TAU/5.+k*.27
			spine.append(bank_point(side,d)+Vector3(1.4*cos(u),-.92+.38*sin(u),0))
		hall.tube(hall.fin,spine,[.47],.72)
		for k in spine.size():
			spine[k].y += .35
		hall.tube(hall.mint if strand == 0 else hall.brass,spine,[.043])

func reel(side: int) -> void:
	var p := bank_point(side,Journey.PERCH)
	for i in 2:
		art.hoop(art.brass,UP*.06,1.5-i*.27,.081,Basis.IDENTITY)
		art.hoop(art.light[i],UP*.13,1.5-i*.27,.022,Basis.IDENTITY)
	for i in 20:
		var rot := Basis(UP,i*TAU/20)
		art.stamp(art.bud,art.ivory,rot.z*.8+UP*.08,Vector3(.14,.12,.86),rot)
	art.cast(p)
	var axle := Vector3(side*1.37,1.16,0)
	for i in 3:
		art.hoop(art.brass,axle,.81-i*.24,.059)
	for i in 12:
		var rot := Basis(Vector3.FORWARD,i*TAU/12)
		art.bar(art.light[i%2],axle+rot.y*.17,axle+rot.y*.78,.044,.05)
		art.stamp(art.bud,art.oxide,axle+rot.y*.88,Vector3(.16,.39,.13),rot)
	art.stamp(art.bud,art.pearl,axle,Vector3.ONE*.33)
	releases.append(art.cast(p))

# Each repaired nest sends up a different curl. The four streams are
# anchored at the actual wounds, visible behind both sides of the crossing.
func recovery() -> void:
	for i in 4:
		var nest: Vector2 = Passage.NESTS[i]
		var fish := Lantern.new()
		fish.build()
		fish.scale = Vector3.ONE*(.44+.06*i)
		school.append(fish)
		add_child(fish)
		for k in 12:
			var rot := Basis(UP,k*TAU/12)
			var lean := rot*Basis(Vector3.RIGHT,-.78)
			art.stamp(art.bud,art.oxide,lean.z*1.9,Vector3(.83,.46,4.1),lean)
			art.stamp(art.bud,art.light[i%2],lean.z*2.5+UP*.23,Vector3(.14,.13,2.61),lean)
		for k in 60:
			var t := k/60.
			var p := Vector3(2.4*sin(t*11.),1.6+8.*t,2.4*cos(t*11.))
			art.stamp(art.bud,art.pearl if k%4 else art.light[i%2],p,Vector3.ONE*(.11+.2*t))
		flowers.append(art.cast(Vector3(nest.x,0,nest.y)))

func advance(delta: float, distance: float, leader: float) -> void:
	time += delta
	var choice := road.choice()
	var step := 1. if first else delta
	for i in 2:
		frames[i].visible = not choice
		frames[i].position.y = 1.48+.11*sin(2.*time+i)
		frames[i].rotation.y = .22*sin(time+i)
		for k in 2:
			hands[i*2+k].visible = road.picks[k] == i+1
			var bridge := wings[i*2+k]
			var shown := choice != 0 if k == 0 else road.joined()
			# Traversal unlocks on this same snapshot.
			bridge.position.y = 0. if shown else -1.9
		var pulled := road.lines.has(2*i-1)
		var reel_node := releases[i]
		reel_node.position.y = move_toward(reel_node.position.y,Journey.height(Journey.PERCH)-(2.7 if pulled else 0.),step*5.)
	for i in 4:
		var bud := flowers[i]
		bud.rotation.y = time*(.24 if i%2 else -.24)
		bud.scale = Vector3.ONE*move_toward(bud.scale.x,1. if choice else .001,step*1.1)
	ticks = Body.countup(ticks,road.flight,0. if first else delta)
	first = false
	craft.position = Vector3(0,Journey.height(Journey.JOIN),-Journey.boat(ticks))
	var day := smoothstep(112.,143.,distance)
	hall.env.fog_light_color = Color("284975").lerp(Color("44849b"),day)
	hall.env.ambient_light_energy = .42-day*.11
	hall.env.fog_density = .009+day*.007
	hall.key.light_color = Color("a4e7ff").lerp(Color("ffda94"),day)
	hall.key.light_energy = .88+day*.65
	if choice and not signet.design:
		signet.carry(choice)
	var ahead := 94.
	if choice:
		ahead = clampf(leader+5.,94.,Journey.boat(ticks)+7.)
		if ticks > 0.:
			ahead = Journey.boat(ticks)+7.
		if ticks >= Journey.DURATION:
			ahead = maxf(ahead,leader+6.)
	# Fly around the muscle on the side the players chose. Both clients
	# use the same leader, even if one player stays behind to watch.
	var curve := smoothstep(94.,99.,ahead)*(1.-smoothstep(106.,116.,ahead))
	var x := (2*choice-3)*7.6*curve
	var leave := smoothstep(Journey.SHORE-3.,Journey.END-2.,leader)
	# Depart into the canopy before the last walker reaches the crown.
	signet.scale = Vector3.ONE*maxf(.001,1.-smoothstep(.6,1.,leave))
	var fly := Vector3(x+leave*8.,Journey.height(ahead)+2.92+leave*4.,-ahead-10.*leave)
	signet.rotation.y = -PI*leave
	signet.position = fly+Vector3(.68*sin(time*.79),.24*sin(time*1.71),0.)
	signet.swim(time)
	for i in 4:
		var fish := school[i]
		fish.visible = choice != 0 and leave < 1.
		if fish.visible:
			fish.scale = Vector3.ONE*(.44+.06*i)*signet.scale.x
			var origin := flowers[i].position+UP*6.
			var side := 2*(i%2)-1
			var join := smoothstep(110.+2.*i,130.+2.*i,leader)
			var end := Vector3(side*(3.6+i*.8+leave*8.),10.+1.2*sin(i*4.)+leave*3.,-ahead-i*.8-leave*11.)
			fish.position = origin.lerp(end,join)+Vector3(sin(time+i),.57*cos(1.35*time+i),0)
			fish.position.x += side*5.*sin(PI*join)
			fish.rotation.y = PI*(1.-join-side*leave)
			fish.swim(time+i*2.)
