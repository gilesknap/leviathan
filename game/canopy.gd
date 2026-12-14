extends "res://clerestory.gd"

# Sculpted crowns on the inside of the mantle. Each row is a local anchor,
# the reach of the two ribs, and their roll. Keep the central opening clear.
const UP := Vector3.UP
const INK := Color("122039")
const BRASS := Color("bb6d39")
const SHELL := Color("ffe1ac")
enum { FROND, SAIL, CHIME, LANTERN, FAN }
const ROOMS := {
	"passage": [FROND,"ed7852",[[0,11,-17,12,.06],[0,13,-59,13,-.12]]],
	"grove": [FROND,"ffb457",[[-5,14,-32,20,.11],[9,13,-72,17,-.19]]],
	"rain": [FROND,"fb616c",[[0,22,-31,19,-.08],[0,22,-53,16,.06]]],
	"prism": [FROND,"76ffe4",[[0,14,-23,16,.0],[0,14,-62,16,.0],[0,14,-97,16,.0]]],
	"aerie": [SAIL,"ffb76a",[[0,23,-28,24,.14],[0,41,-91,23,-.21],[0,67,-158,26,.22]]],
	"wing": [SAIL,"ff836a",[[0,24,-33,26,-.24],[0,43,-93,22,.12]]],
	"silk": [SAIL,"ffe09d",[[1,13,-22,17,.18]]],
	"whistle": [SAIL,"88ffff",[[0,15,-21,18,-.12],[2,16,-54,19,.17]]],
	"cochlea": [CHIME,"8dfbff",[[0,14,-14,23,-.04]]],
	"loom": [CHIME,"ffbc65",[[0,13,-24,21,.0],[0,7,-62,21,.0],[0,2,-94,21,.0]]],
	"clock": [CHIME,"da99ff",[[0,17,-22,26,.0],[-22,15,9,13,-.22],[22,15,9,13,.22]]],
	"eclipse": [CHIME,"ff8752",[[0,15,-14,21,.17]]],
	"highstreet": [LANTERN,"ffd77a",[[0,25,-6,29,.0],[0,25,17,29,.0]]],
	"tide": [LANTERN,"80e9ff",[[0,24,-37,24,.03],[0,24,-93,24,-.08],[0,24,-151,24,.05]]],
	"lowstreet": [LANTERN,"ff9465",[[0,25,-6,29,.0],[0,25,17,29,.0]]],
	"berth": [LANTERN,"ffc06b",[[0,8,-6,10,.0]]],
	"springs": [FAN,"ff9658",[[0,13,-16,15,-.1],[0,15,-38,18,.14]]],
	"resonance": [FAN,"ff416d",[[0,14,-24,19,.08],[0,16,-65,19,-.09],[0,15,-109,19,.1]]],
	"helm": [FAN,"ff7261",[[0,14,-16,27,.0]]],
	"wake": [FAN,"ffbd82",[[0,17,-30,30,.0]]],
}

func build(parent: Node3D, region: String, air: Environment) -> void:
	if not ROOMS.has(region):
		return
	var design: Array = ROOMS[region]
	var dye := Color(design[1])
	light_room(region,air)
	rake(parent,region)
	sculpture(region,dye)
	for anchor: Array in design[2]:
		for side in [-1,1]:
			var frame := Basis(Z,anchor[4])
			var root := Vector3(anchor[0],anchor[1],anchor[2])
			var arm: Vector3 = frame.x*side*anchor[3]
			crown(root,arm,frame.y,design[0],dye)
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://atlas.gdshader")
	skin.set_shader_parameter("lantern",dye)
	skin.set_shader_parameter("mist",air.fog_light_color)
	skin.set_shader_parameter("density",clampf(air.fog_density*.65,.005,.018))
	mount(parent,skin)

func crown(root: Vector3, arm: Vector3, up: Vector3, shape: int, dye: Color) -> void:
	var r := arm.length()
	var curve := PackedVector3Array()
	var widths := PackedFloat32Array()
	for i in 17:
		var u := i/16.
		curve.append(root+arm*(1.14-.82*u)+r*(up*(.23*sin(PI*u)-.11)+Z*(.19*u*u-.08)))
		widths.append(r*(.015+.089*pow(1.-u,2.)))
	# The root grows out of a thick buttress. Swept ribs join the
	# outside of the arch, leaving both the route and the sky open.
	var heel := curve[0]
	var spine := PackedVector3Array()
	var girth := PackedFloat32Array()
	for i in 13:
		var t := i/12.
		spine.append(heel+arm*(.24*sin(t*PI*.8)+.32*t)+UP*r*(.18*t-2.2*t*t)-Z*t*r*.21)
		girth.append(r*(.102+.21*t+.045*sin(t*PI*4.)))
	tube(INK.lerp(dye,.18),spine,girth,.02,false,12,.8)
	for j in 5:
		var edge := PackedVector3Array()
		for i in spine.size():
			var a := j*.48+.12*i
			edge.append(spine[i]+girth[i]*(Z*sin(a)-arm.normalized()*.84*cos(a)))
		tube(BRASS if j==2 else INK,edge,[r*(.013 if j==2 else .033)],.17 if j==2 else .0)
	for j in range(2,9,2):
		var joint := curve[j]
		var knee := spine[5]+UP*r*j*.033
		var bow := joint.lerp(knee,.46)+UP*r*.13
		tube(INK.lerp(dye,.24),[joint,bow,knee],[r*.016,r*.036,r*.08],.07)
		thread(dye,[joint,bow+Z*r*.035,knee],r*.005,.36)
	tube(INK,curve,widths,0.,false,11,.74)
	var lip := PackedVector3Array()
	for i in curve.size():
		lip.append(curve[i]+Z*widths[i]*.93)
	tube(BRASS,lip,[r*.012],.21)
	for i in lip.size():
		lip[i] += Z*r*.012
	thread(SHELL,lip,r*.005,.7)
	for i in range(3,16):
		var p := curve[i]
		var t := (i-3.)/12.
		var h := r*(.06+.12*sin(t*PI))
		var foot := p-up*h
		match shape:
			FROND:
				var bud := foot-arm*.087+Z*(.9*h)
				tube(dye.lerp(INK,t*.66),[p,p+Z*h*.46,foot+Z*h*.78,bud],
					[.04,h*.31,h*.18,.025],.12,false,8,.38)
				thread(SHELL,[p,p+Z*h*.55,foot+Z*h*.87,bud],.032,.48)
				if i%3 == 1:
					pearl(dye,bud,.13,.23,1.8)
			SAIL:
				var pennant := p+up*h*1.6+Z*r*(.36-.19*t)-arm*.13
				tube(dye.lerp(SHELL,t),[p,p+Z*h*.6,pennant-up*h*.45,pennant],
					[.045,h*.32,h*.11,.018],.15,false,7,.26)
				thread(SHELL,[p,p+Z*h*.75,pennant],.043,.6)
			CHIME:
				var end := foot+up*(i%4)*.36
				tube(BRASS,[p,end],[.065,.13],.18)
				pearl(dye,end,.16,.24,1.2)
				if i%4 == 1:
					hoop(SHELL,end,.48,.035,Basis.IDENTITY,.55)
			LANTERN:
				if i%3 == 0:
					tube(BRASS,[p,foot],[.045])
					pearl(dye,foot,.32,.56,1.32)
					for ring in [-1,1]:
						hoop(INK,foot+UP*ring*.29,.29,.056,Basis(X,PI/2))
				if i < 15:
					thread(BRASS,[p,p.lerp(curve[i+1],.5)-UP*.23,curve[i+1]],.035)
			FAN:
				var tip := p+up*h*1.12+Z*(.42*h)-arm*.14
				tube(dye.lerp(INK,.53),[p,p+up*h*.54,tip],[.08,h*.34,.025],.22,false,9,.34)
				tube(dye,[p,p+up*h*.52+Z*.18,tip],[.028,.08,.016],.89)
				pearl(SHELL,tip,.074,.12,1.3)

# Small hanging lights need far fewer facets than a distant landmark.
func pearl(dye: Color, p: Vector3, radius: float, h: float, glow: float) -> void:
	tube(dye,[p-UP*h,p-UP*.55*h,p,p+UP*.55*h,p+UP*h],
		[.01,radius*.81,radius,radius*.81,.01],glow,false,8)
