extends RefCounted

const Loom = preload("loom.gd")
const CENTER := Vector3(-7,5.7,-23)
const TEAL := Color(.028,.102,.124)
const BONE := Color(.78,.45,.215)
const INK := Color(.013,.022,.052)
const WINE := Color(.31,.052,.042)
const HONEY := Color(1.,.37,.058,.16)
const JADE := Color(.04,.92,.76,.2)

var skin := Loom.new()
var glass := Loom.new()
var rng := RandomNumberGenerator.new()

func build(parent: Node3D, finish: Material, lens: Material) -> void:
	rng.seed = 403
	orbit()
	cheek()
	brow()
	garden()
	gills()
	scutes()
	skin.mount(parent,finish)
	skin = Loom.new()
	horizon()
	skin.mount(parent,finish).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.mount(parent,lens)
	spores(parent,finish)

# Local curvature carries the snout away to the right and the jaw past our feet.
func face(x: float, y: float, z: float) -> Vector3:
	return CENTER + Vector3(x, y+.115*x, z-.33*x-.014*x*x-.021*y*y)

func rim(a: float, r: float) -> Vector3:
	var h := sin(a)
	var x := cos(a)
	var line := 1.-.18*pow(absf(x),3.)
	var spread := r-1.
	var dx := x*(10.4+spread*10.)
	var dy := h*(6.35*line+spread*8.)
	var depth := 1.28*sin(minf(spread*6.,PI)) + .38*sin(spread*26.)*exp(-spread*2.)
	depth += .91*sin(a*4.+r*3.)*spread + .55*sin(12.*a+spread*3.)*spread
	depth += sin(a*28.+spread*3.)*.10 + .16*sin(spread*63.+a*3.)
	return face(dx,dy,depth)

func orbit() -> void:
	const N := 160
	for j in 41:
		var t := maxf(.0001,j/40.)*1.078
		for i in N+1:
			var a := TAU*i/N
			var x := 10.4*cos(a)*t
			var y := 6.35*sin(a)*(1.-.18*pow(absf(cos(a)),3.))*t
			var p := face(x,y,3.48*(1.-t*t)-.4)
			glass.put(p,Color.WHITE, Vector2(x,y)/6.1,Vector2(0,t))
	glass.stitch(N+1,true)

	# Join the lens to a fold underneath the mobile lid. This lining stays
	# visible in the corners when seen obliquely from the low path.
	for i in N+1:
		skin.put(glass.points[40*(N+1)+i],INK,Vector2(i*.12,0))
	for i in N+1:
		skin.put(rim(TAU*i/N,1.31),INK,Vector2(i*.12,2))
	skin.stitch(N+1,true)

	# The lid's inner edge follows the bulge of the cornea during a blink.
	for j in 97:
		var s := j/96.
		var r := 1.+s*1.79
		for i in N+1:
			var a := TAU*i/N
			var p := rim(a,r)
			if j == 0:
				p.z -= .55
			var high := smoothstep(-.3,.7,sin(a))
			var ridge := smoothstep(-.14,.48,sin(26.*(r-1.)))
			var c := INK.lerp(TEAL,ridge*.68+.22)
			c = c.lerp(WINE,.22*high+.56*exp(-8.*s))
			if j <= 4:
				c = [INK,INK,Color(.36,.17,.065),WINE,INK][j]
			var slide := 6.50*sin(a)*(1.-.18*pow(absf(cos(a)),3.))*pow(maxf(0.,1.-maxf(0.,s-.011)*4.6),1.72)
			skin.put(p,c,Vector2(a*9.,s*17.),Vector2(slide,0))
	skin.stitch(N+1,true)
	for row in 4:
		for j in 45:
			var a := TAU*(j+rng.randf()*.42)/45.
			var r := 1.44+row*.13+rng.randf()*.035
			var size := rng.randf_range(.028,.153)*(1.45-.24*row)
			skin.bead(rim(a,r),Vector3(size*1.42,size,size*1.29),JADE if row % 2 else HONEY)
	for i in 27:
		var a := i*.228
		var path := PackedVector3Array()
		var widths := PackedFloat32Array()
		for j in 23:
			var u := float(j)/22
			var r := 1.44+u*1.28
			path.append(rim(a+.32*u,r))
			widths.append(.04+(.5+.2*sin(i*2.))*sin(u*PI))
		skin.tendon(path,widths,TEAL,BONE,12,0.,.11)

static func spine(z: float) -> float:
	return -1.45+.98*sin(z*.32)

static func width(z: float) -> float:
	return 4.6+1.15*sin(z*.46)+.63*cos(z*.67)

static func ground(x: float,z: float) -> float:
	var f := (x-spine(z))/width(z)
	return -.38*f*f+.24*cos(z*.5)+.065*sin(x*1.6+z*.65)+.04*cos(z*1.81+x*.4)-.38*pow(maxf(absf(z-1.)-13.8,0.),2.)

func cheek() -> void:
	for j in 225:
		var z := -17.+j*.16
		for i in 97:
			var f := (i/48.-1.)*1.52
			var x := spine(z)+width(z)*f
			var y := ground(x,z)-6.9*pow(maxf(0.,absf(f)-.99)*2.,2.)
			var seam := absf(sin(7.*f+sin(z*.78)+.34*sin(16.*f-z)))
			var c := TEAL.lerp(INK,.68*seam)
			skin.put(Vector3(x,y,z),c,Vector2(x,z))
	skin.stitch(97)
	for side: float in [-1.,1.]:
		for row in 3:
			var path := PackedVector3Array()
			var widths := PackedFloat32Array()
			for j in 131:
				var z := -17.+j*.27
				var x := spine(z) + side*width(z)*(.79+.096*row)
				path.append(Vector3(x,ground(x,z),z))
				widths.append((.08+.13*row)*(1.+.18*sin(z*2.3)))
			skin.tendon(path,widths,TEAL,BONE,10)

func brow() -> void:
	for i in 7:
		var root := rim(2.67-i*.182,1.68)
		var path := PackedVector3Array()
		var widths := PackedFloat32Array()
		for j in 51:
			var t := j/50.
			var p := root+Vector3(7.*t+13.*t*t, (18.-i*1.7)*t-11.*t*t, (33.-i*4.)*t)
			path.append(p)
			widths.append((.015+pow(1.-t,1.19))*(2.96-.24*i))
		skin.tendon(path,widths,TEAL,BONE,24,.42,.13)
		for j in range(16,47,3):
			var t := j/50.
			var h := (2.3+1.45*sin(j*1.34+i))*sin(t*PI)
			var p := path[j]+Vector3.RIGHT*.28*t*t
			var d := Vector3(.18,-h-.56,-.12)
			var q := p+d+Vector3(.65,-.92,.56)
			skin.tendon([p,p+.57*d,p+d,p+d+Vector3(.17,-.54,.15),q],
				[.12,.082,.056,.029,.009],WINE,Color(.93,.36,.075,.66),6,.47)
			skin.bead(q,Vector3(.055,.12,.055),HONEY,6,.47)

func garden() -> void:
	for side: float in [-1.,1.]:
		for j in 66:
			var z := rng.randf_range(-13.,15.)
			var x := spine(z)+side*width(z)*rng.randf_range(.82,1.05)
			var p := Vector3(x,ground(x,z)-.09,z)
			var h := rng.randf_range(.46,1.49)
			for k in 5:
				var d := Vector3(rng.randf_range(-.44,.44),rng.randf_range(.42,1.),rng.randf_range(-.45,.45))*h
				var c := WINE if j%2 else Color(.045,.55,.46,.53)
				skin.tendon([p,p+d*.45+Vector3.UP*.12,p+d], [.032,.066,.006],TEAL,c,5,.09)
			if j % 2 == 0:
				feather(p,side,h,j)
			if j % 3 == 0:
				continue
			skin.tendon([p,p+Vector3.UP*h],[.044,.014],TEAL,BONE,6,.133)
			skin.bead(p+Vector3.UP*h,Vector3(.067,.104,.067),HONEY,7,.133)

func horizon() -> void:
	# The tapering spine surfaces again in the distance. Its dorsal sails
	# share the same bend, but the spacing opens up towards the tail.
	for index in 3:
		var path := PackedVector3Array()
		var widths := PackedFloat32Array()
		for j in 85:
			var a := .34+index*1.56+j*.022
			var radius := 96.+27.*sin(a*2.3)+13.*index
			var p := Vector3(radius*sin(a),-14.+6.*cos(a*4.1),-radius*cos(a))
			path.append(p)
			widths.append(10.+4.*sin(a*4.8))
			if j%4 != 0:
				continue
			var h := 18.+10.*sin(a*5.2)+5.*sin(a*12.)
			if a < .86:
				h *= .58
			var axis := Vector3(cos(a),0,sin(a))
			var up := Vector3.UP
			var stem := PackedVector3Array()
			var size := PackedFloat32Array()
			for k in 16:
				var t := k/15.
				stem.append(p+h*(t*up-axis*(.18*t+.52*t*t)))
				size.append(.06+(.21*h)*(1.-t))
			skin.tendon(stem,size,INK,TEAL,10,0.,.09)
		skin.tendon(path,widths,INK,TEAL,16,0.,.07)
	for i in 3:
		fluke(Vector3(53+i*8,-6,-44-i*9), 33.-i*7., i)
	fluke(Vector3(15,-6,46), 48., 0)
	fluke(Vector3(-5,-6,56), 31., 1)

# Curl the cheek up into a bank of layered fans. Rows of hanging feelers
# break up the silhouette as it passes just to the left of the lookout.
func gills() -> void:
	for i in 12:
		var z := -24.+i*4.
		var root := Vector3(-20.7+1.6*sin(i*.67),-6.,z)
		var h := 16.+6.*sin(i*.72+.55)
		for j in 43:
			var t := j/42.
			for k in 29:
				var f := k/28.
				var p := root + Vector3(4.6*sin(PI*t)-11.*t*t,h*t,10.*t*t)
				p.z += (f-.5)*11.*pow(1.-t,.54)
				p.x += 1.36*sin(f*PI)+.17*cos(f*TAU*7.)+.24*sin(t*5.+i)
				p.y += (f-.5)*6.*t
				var c := INK.lerp(TEAL,sin(PI*f)).lerp(WINE,t*t)
				if k == 0 or k == 28:
					c = BONE
				skin.put(p,c,Vector2(f*6.,t*h),Vector2(0.,t*.4))
		skin.stitch(29)
		for j in 3:
			var p := root+Vector3(4.+j*.4,0.,j*1.45)
			var path := PackedVector3Array()
			var radii := PackedFloat32Array()
			for k in 24:
				var t := k/23.
				path.append(p+Vector3(3.7*sin(t*PI)-10.*t*t,(h-j*2.1)*t,5.*t))
				radii.append(.018+(1.28-.21*j)*pow(1.-t,1.8))
			skin.tendon(path,radii,TEAL,WINE,14,.43,.14)

func scutes() -> void:
	for j in 27:
		var z := j*1.17-14.
		for side: float in [-1.,1.]:
			for k in 13:
				var t := k/12.
				for m in 25:
					var u := m/24.
					var depth := z+1.38*t-.74*sin(u*PI)-.37*u
					var x := spine(depth)+side*(.024+width(depth)*u*.85)
					var p := Vector3(x,ground(x,depth),depth)
					p.y += (.09+.044*cos(5.*PI*u))*(1.-t)+.022*sin(PI*t)
					var c := TEAL.lerp(INK,.16+.6*pow(t,4.))
					if k == 0:
						c = Color(.24,.14,.066)
					if m == 1:
						c = Color(.54,.225,.056,.78)
					skin.put(p,c,Vector2(u*3.4,depth))
			skin.stitch(25)
			for k in 4:
				var u := .19+k*.059
				var depth := z-.74*sin(u*PI)-.37*u+.12
				var x := spine(depth)+side*(.024+width(depth)*u*.85)
				var p := Vector3(x,ground(x,depth)+.123,depth)
				skin.bead(p,Vector3(.026,.011,.035),Color(.12,.73,.71,.47),6)

# Paired rows of hooked pinnae share a long, flexible shaft.
func feather(p: Vector3, side: float, h: float, index: int) -> void:
	var color := Color(.8,.118,.046,.45) if index%4 else Color(.036,.62,.51,.52)
	for j in 3:
		var axis := Vector3(side*(j*.42-.29),1.,(j-1)*.56)*h*(1.14+.23*sin(index+j*3.))
		var bow := Vector3(-side*.23,.17,.15)
		skin.tendon([p,p+axis*.5+bow,p+axis],[.036,.018,.003],TEAL,color,5,.16)
		for i in 8:
			var t := .11+.106*i
			var anchor := p+axis*t+bow*(1.-absf(2.*t-1.))
			for s: float in [-1.,1.]:
				var a := .42*index+j*1.9+1.16*t
				var curl := Vector3(.28*s*cos(a),.113,.28*s*sin(a))*sin(PI*t)*h
				for k in 5:
					var u := k/4.
					var pt := anchor+curl*u+Vector3.UP*(.141*u*u)+axis*.025*sin(u*PI)
					var w := .001+.034*sin(PI*u)
					var c := TEAL.lerp(color,.29+.7*u)
					for edge: float in [-1.,0.,1.]:
						var f := .08*t if t < .5 else .24*t-.08
						var brim := Vector3(.46*absf(edge),edge,.36*edge)
						skin.put(pt+brim*w,c,Vector2(u,edge),Vector2(0,f+.084*u))
				skin.stitch(3)

# Each fin has a scalloped, ribbed web between its raised leading rays.
func fluke(root: Vector3,h: float,index: int) -> void:
	for j in 49:
		var t := j/48.
		for k in 97:
			var u := k/96.
			var v := t * (1.-.7*pow(u,.92)-.053*absf(sin(PI*u*12.)))
			var p := root + h*Vector3(.43*u-.53*v*v,v,.46*u+.11*v)
			p += Vector3(.52,0.,-.56)*(sin(u*12.*TAU)+2.*sin(PI*u)+.9*sin(v*4.+index))
			var c := INK.lerp(WINE,pow(v,1.4)*.81)
			if k%8 == 0:
				c = TEAL.lerp(BONE,v)
			if j == 48:
				c = HONEY
			skin.put(p,c,Vector2(u*h,v*h),Vector2(0.,v*2.8))
	skin.stitch(97)

# Tiny opalescent seeds ride updrafts above the two gardens.
func spores(parent: Node3D, finish: Material) -> void:
	var seeds := Loom.new()
	for i in 780:
		var z := rng.randf_range(-17.,14.)
		var x := spine(z)+rng.randf_range(2.4,9.)*(-1 if i%2 else 1)
		var p := Vector3(x,rng.randf_range(.46,8.),z)
		var size := rng.randf_range(.006,.029)
		for j in 3:
			var t := j*.5
			var w := size*(1. if j == 1 else .042)
			for s: float in [-1.,1.]:
				var pt := p+Vector3(s*w,(t-.5)*size*3.,w)
				seeds.put(pt,HONEY if i%3 else JADE,Vector2(t,s),Vector2(0,1.1))
		seeds.stitch(2)
	seeds.mount(parent,finish).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
