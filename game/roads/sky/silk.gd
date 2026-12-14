extends Node3D

const FROM := "silk"
const TO := "whistle"
const Atlas = preload("res://atlas.gd")
const UP := Vector3.UP
var art := preload("res://roads/sky/joinery.gd").new()
var tongues: Array[Node3D] = []
var clock := 0.

static func route() -> PackedVector3Array:
	var start := Vector3(0,0,-21.5)
	var landing := Atlas.placement(FROM).affine_inverse()*Atlas.placement(TO)
	var track := PackedVector3Array()
	for j in 41:
		var t := j/40.
		var p := start.bezier_interpolate(Vector3(0,0,-42),landing*Vector3(1.5,0,17),
			landing*Vector3(1.5,0,0),t)
		# Keep both overlaps flat. The footway dips between the slings.
		p.y = -2.*smoothstep(.1,.9,t)-1.7*pow(sin(PI*smoothstep(.08,.92,t)),2.)
		track.append(p)
	return track

static func width() -> float:
	return 2.6

static func ride_seconds() -> float:
	return 0.

static func guidance() -> String:
	return "Cross the woven bridge between the hanging chimes."

func build() -> void:
	var path := route()
	art.floorboards(self,path,width()+.54,art.wood)
	var previous := PackedVector3Array()
	for j in path.size():
		var a := path[j]
		var b := path[mini(j+1,path.size()-1)]
		var right := path[maxi(j-1,0)].direction_to(b).cross(UP).normalized()
		var row := PackedVector3Array()
		for i in 2:
			var side := right*(2*i-1)
			var rim := a+side*3.05
			var cable := rim+UP*(.66+5.4*pow((j-20)/16.,2.))
			var stitch := a+side*(.62*sin(.63*j))+UP*(.05+.012*(2*i-1)*cos(.63*j))
			row.append_array([rim,cable,stitch])
			if j:
				art.rod(previous[3*i]-UP*.14,rim-UP*.14,.39,art.red)
				art.rod(previous[3*i+2],stitch,.048,art.threads[i])
			if j >= 4 and j <= 36:
				if j > 4:
					art.rod(previous[3*i+1],cable,.125,art.bronze)
					art.rod(previous[3*i+1]+UP*.11,cable+UP*.11,.038,art.threads[i])
				art.rod(rim,cable,.052,art.bone)
				art.put(art.egg,art.pearl,cable,Vector3.ONE*.16)
				if j in [4,36]:
					tower(rim,side,cable)
				elif j in [9,16,24,31]:
					chime(rim,side,i,j)
		previous = row
		art.rod(a-right*3.12-UP*.26,a+right*3.12-UP*.26,.47,art.dark)
		if j == path.size()-1:
			break
		for k in 3:
			var p := a.lerp(b,k/3.)
			art.rod(p-right*3.+UP*.026,p+right*3.+UP*.026,.024,art.bronze)
	art.flush(self)
	for tongue in tongues:
		art.rod(Vector3.ZERO,-UP*1.8,.033,art.bronze)
		art.put(art.egg,art.pearl,-UP*1.8,Vector3(.29,.54,.29))
		art.put(art.egg,art.red,-UP*2.33,Vector3(.21,.92,.08))
		art.flush(tongue)

func tower(p: Vector3, side: Vector3, cable: Vector3) -> void:
	var foot := p+side*.64-UP*4.
	var crown := cable+side*.64+UP*1.22
	art.rod(foot,crown,.61,art.dark)
	art.rod(p-UP*.4,foot,.32,art.bone)
	art.rod(cable-side*.14,cable+side*1.32,.31,art.bronze)
	for y: float in [0.,.44,5.7,6.42,6.7]:
		var ring := p+side*.64+UP*y
		art.rod(ring,ring+UP*.19,.74,art.bronze)
	art.put(art.egg,art.pearl,crown,Vector3(.53,1.46,.53))

# Hollow reeds increase in length towards the choir. Each suspended
# clapper swings a little wider as the travellers pass its bracket.
func chime(p: Vector3, side: Vector3, index: int, j: int) -> void:
	var stem := p+side*1.92
	var cross := side.cross(UP)
	var pivot := stem+UP*(3.+.059*j)
	art.rod(stem-UP*2.,pivot,.19,art.bronze)
	art.rod(stem-UP*1.6,p,.24,art.dark)
	art.rod(pivot-cross*1.21,pivot+cross*1.21,.15,art.bronze)
	for k: int in [-2,-1,1,2]:
		var top := pivot+cross*k*.47
		var bottom := top-UP*(1.96+.059*j-.32*absi(k))
		art.rod(top,bottom,.34,art.bone if index else art.blue)
		art.rod(bottom,bottom+UP*.14,.42,art.bronze)
		art.rod(bottom+UP*.19,bottom+UP*.26,.36,art.threads[index])
	art.rod(pivot,pivot-side*.42,.09,art.bronze)
	var tongue := Node3D.new()
	tongue.position = pivot-side*.42
	add_child(tongue)
	tongues.append(tongue)

func present(delta: float, _fraction: float, centre: Vector3) -> void:
	clock += delta
	for i in tongues.size():
		var tongue := tongues[i]
		var near := 1.-smoothstep(5.,10.,centre.distance_to(tongue.position))
		tongue.rotation.x = (.067+.21*near)*sin(clock*2.9+i*.71)
