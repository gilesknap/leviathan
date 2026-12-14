extends Node3D

# Both shores see the same deck, curved landing and sheltering ribs.
const Art = preload("res://passage_art.gd")
const Crossing = preload("res://crossing.gd")
const Journey = preload("res://passage_journey.gd")
const UP := Vector3.UP
var art := Art.new()
var craft := Node3D.new()

func build() -> void:
	add_child(art)
	for mat in [art.brass,art.oxide,art.enamel]:
		mat.uv2_world_triplanar = false
		mat.uv1_world_triplanar = false
	for mat in [art.oxide,art.enamel]:
		mat.roughness = .94
		mat.metallic = .04
		mat.metallic_specular = .18
	art.bud.radial_segments = 12
	art.bud.rings = 6
	add_child(craft)
	ship()
	landfall()
	orchard()
	craft.position = Vector3(0,Journey.height(Journey.JOIN),-Journey.boat(Journey.DURATION))

func point(x: float, d: float) -> Vector3:
	var p := Vector2(x,-d)
	# A shallow lip clears the veins on the crown and tucks under at the toe.
	var y := Crossing.floor_at(p-Crossing.ORIGIN)+Crossing.offset().y
	return Vector3(x,y+.038*smoothstep(Journey.SHORE,Journey.SHORE+1.,d)-.09*smoothstep(Journey.END-.4,Journey.END,d),-d)

# Brass stitching follows the camber of the walking surface. Use a single
# static grain in model space, including while the boat is moving.
func landfall() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var width := Journey.DECK+.26
	for row in 41:
		var d := lerpf(Journey.SHORE,Journey.END,row/40.)
		for col in 17:
			var x := lerpf(-width,width,col/16.)
			var p := point(x,d)
			var right := point(x+.01,d)-point(x-.01,d)
			var forward := point(x,d+.01)-point(x,d-.01)
			surface.set_normal(right.cross(forward).normalized())
			surface.set_uv(Vector2(x,d))
			surface.add_vertex(p)
			if col and row:
				var n := row*17+col
				for i in [n-18,n-1,n-17,n-17,n-1,n]:
					surface.add_index(i)
			if col and row%2 == 0:
				var prev := point(x-width/8.,d)
				art.bar(art.brass,prev,p,.022,.019)
			if row and col in [0,16]:
				var prev := point(x,d-.25)
				art.bar(art.oxide,prev-UP*.22,p-UP*.22,.25,.52)
				art.bar(art.hairline,prev+UP*.04,p+UP*.04,.07,.06)
				if row%4 == 0:
					art.stamp(art.bud,art.pearl,p+UP*.08,Vector3(.12,.07,.12))
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = surface.commit()
	floor_mesh.material_override = art.enamel
	add_child(floor_mesh)
	art.cast(Vector3.ZERO)

func ship() -> void:
	var y := Journey.height(Journey.JOIN)
	art.stamp(art.block,art.enamel,Vector3.DOWN*.24,Vector3(6.8,.47,8.))
	for i in 21:
		var z := (i-10)*.38
		art.stamp(art.block,art.oxide,Vector3(0,-.025,z),Vector3(6.78,.05,.365))
		art.stamp(art.block,art.brass,Vector3(0,-.002,z),Vector3(.026,.018,.27))
	for side in [-1,1]:
		for k in 21:
			var t := k/20.
			var tip := Vector3(side*(3.38+.68*sin(t*PI)),.16+.54*pow(absf(2*t-1.),3.),4.-8.*t)
			var root := Vector3(side*2.92,-.83,tip.z)
			art.bar(art.brass,tip,root,.24,.28)
			art.stamp(art.bud,art.light[int(side>0)],tip,Vector3(.21,.32,.19))
		for k in 3:
			var rot := Basis(Vector3.FORWARD,side*(.46+.18*k))
			art.stamp(art.bud,art.oxide,Vector3(side*(2.48+.22*k),-1.17,0),Vector3(1.18,2.28,8.1),rot)
			if side < 0:
				art.hoop(art.brass,UP*.017,1.74+.23*k,.032,Basis.IDENTITY)
	art.hoop(art.pearl,UP*.019,2.07,.016,Basis.IDENTITY)
	art.cast(Vector3.ZERO,craft)
	art.stamp(art.block,art.oxide,Vector3.ZERO,Vector3(7.1,.33,2.))
	art.stamp(art.block,art.brass,UP*.17,Vector3(7.,.027,.16))
	art.cast(Vector3(0,y-.166,-117.))

func orchard() -> void:
	var grove := preload("res://grove_art.gd").new()
	add_child(grove)
	grove.data = preload("res://grove.gd").new()
	grove.rng.seed = 1206
	grove.sphere.radial_segments = 10
	grove.sphere.rings = 5
	grove.petal_materials()
	for i in 12:
		var side := 2*(i%2)-1
		var p := Vector3(side*(22.+2.8*sin(i*3.82)), -6.,-134.-i*3.)
		grove.tree(p,15.+7.*cos(i*2.1),2.+.47*sin(i*4.2),i%3 == 0)
		if i%3 == 0:
			grove.tree(p+Vector3(side*24,3,-20),34.+7.*sin(i),3.7,false)
	for side in [-1,1]:
		for i in 4:
			var path := PackedVector3Array()
			var line := PackedVector3Array()
			var widths := PackedFloat32Array()
			for k in 35:
				var t := k/34.
				var a := lerpf(-1.1,1.51,t)
				var p := Vector3(side*((11.+i)*cos(a)+2.6),6.+(12.+1.52*i)*sin(a),-125.-4.8*i-t*7.)
				path.append(p)
				var w := 1.63*(1.-t)+.16
				widths.append(w)
				line.append(p+Vector3(-side*cos(a),-sin(a),.14)*w)
			grove.stem(art.ivory,path,widths,1.39,12)
			grove.stem(art.light[0],line,[.06])
		for j in 9:
			var p := Vector3(side*(5.7+.46*sin(j*3.)),5.1,-170.-j)
			grove.pearl(grove.bark,p-UP*.5,Vector3(3.2,3.,3.))
			grove.pearl(grove.moss,p,Vector3(2.7,2.45,2.7))
			for k in 14:
				var d := Vector3(side*(1.2+1.65*sin(k*3.7)),1.95+.92*cos(k*2.3),sin(k*8.))
				var tip := p+d
				var bend := UP*.61+Vector3(0,0,.54*sin(k*1.74))
				grove.stem(grove.fronds[k%3] if k%3 else grove.petals[j%3],
					[p,p+d*.44+bend,p+d*.8+bend*.72,tip],[.02,.35,.21,.004],.14)
				if k%3 == 0:
					grove.pearl(grove.milk,p+d,Vector3(.1,.26,.1))
	grove.flush()
