extends Node3D

const Path = preload("res://roads/music/path.gd")
const Whistle = preload("res://whistle.gd")
const Ear = preload("res://cochlea.gd")
const FROM := "whistle"
const TO := "cochlea"
const UP := Vector3.UP
var vanes: Array[Node3D] = []
var time := 0.

static func route() -> PackedVector3Array:
	# Slip between the last harp rib and the spiral. Follow the outside
	# of the shell until the two banks of gills part on the far side.
	var d := Path.frame(FROM,TO)
	return Path.curve([
		Vector3(0,0,Whistle.END-1),Vector3(0,0,-72),Vector3(-11,-.6,-70),Vector3(-20,-1.4,-78),
		Vector3(-29,-2.2,-86),d*Vector3(55,9,-10),d*Vector3(55,8,4),
		d*Vector3(55,6,32),d*Vector3(37,5,55),d*Vector3(17,4,55),
		d*Vector3(6,3.45,55),d*Vector3(5,3.35,48),d*Vector3(5,3,39),
		d*Vector3(5,2.8,32),d*Vector3(5,2.6,25),d*Vector3(5,2.6,19)])

static func width() -> float:
	return 2.65

static func ride_seconds() -> float:
	return 0.

static func guidance() -> String:
	return "Follow the ribbons around the shell."

func build() -> void:
	var art := Path.new()
	var path := route()
	art.pave(path,width(),Color("98593d"),Path.frame(FROM,TO),Ear.new())
	# Two lengths of silk take turns cresting above the windbreak. The
	# exposed bank carries the larger, outward-facing mouths of the horns.
	for s: int in [-1,1]:
		var ribbon := PackedVector3Array()
		var ink := Path.GOLD if s<0 else Path.ROSE
		for i in range(6,path.size()-17):
			var x := Path.side(path,i)*s
			var p := path[i]+x*4.1
			var top := p+UP*(3.3+1.9*s*sin(.24*i))
			ribbon.append(top)
			if i%5==0 or i==6 or i==path.size()-18:
				art.tube(Path.BRASS,[p-UP*1.8,top,top+UP*.38],[.16,.079,.014])
				art.bulb(Path.BONE,top,.16,.25,.42)
			if (i+3*s)%13==0:
				horn(art,p,x.normalized(),ink)
		art.tube(ink,ribbon,[.15],.41,false,6,1.85)
	art.finish(self,0)

func horn(art: Path, p: Vector3, x: Vector3, ink: Color) -> void:
	var z := x.cross(UP)
	var root := p+x*3.
	for j in 5:
		var foot := root+z*(j-2)*1.54
		var bell := foot+UP*(5.+2.7*sin(.78*j))+x*(2.+j*.76)
		art.tube(Path.WINE,[foot-UP*16.,foot-UP,foot+UP*3.,bell-UP,bell],[1.5,1.05,.45,.54,1.1])
		art.hoop(Path.BRASS,bell,1.08,.12,Basis(x,z,UP),.17)
		art.thread(ink,[foot-x,foot+UP*3.-x*.46,bell-UP-x*.54,bell-x*1.1],.075,.62)
	# A wind vane shaped like the paired feathers of a tail.
	art.tube(Path.BRASS,[root,root+UP*9.8],[.11,.045])
	var vane := Node3D.new()
	add_child(vane)
	vane.transform = Transform3D(Basis(x,UP,z),root+UP*9.8)
	vanes.append(vane)
	var silk := Path.new()
	for s: int in [-1,1]:
		var tip := Vector3(s*1.65,.54,4.)
		silk.tube(ink,[Vector3.ZERO,tip*.52+UP*.59,tip],[.08,.49,.016],.42,false,7,.34)
		silk.thread(Path.BONE,[Vector3.ZERO,tip*.52+UP*.69,tip],.036,.74)
	silk.mount(vane,art.material)

func present(delta: float, _fraction: float, _centre: Vector3) -> void:
	time += delta
	for i in vanes.size():
		vanes[i].rotation.x = .22*sin(time*1.32+i)
