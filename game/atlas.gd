extends Node3D

const Campaign = preload("res://campaign.gd")
const Crossing = preload("res://crossing.gd")
const Site = preload("res://atlas_site.gd")

# Metres in a frame fixed to the animal, +Y up. The last component is yaw
# in degrees. The outer climb doubles back above the shorter inner descent.
# Both stretches under the ringed sky have the same compass heading.
const MAP := {
	"passage": Vector4.ZERO,
	"rain": Vector4(60,-7,-346,-20),
	"prism": Vector4(148,-3,-474,-65),
	"aerie": Vector4(284,-2,-503,-128),
	"wing": Vector4(497,58,-299,139),
	"silk": Vector4(387,88,-166,121),
	"whistle": Vector4(333,86,-116,139),
	"cochlea": Vector4(253,73,-10,0),
	"loom": Vector4(146,58,-22,12),
	"clock": Vector4(184,46,-207,-18),
	"eclipse": Vector4(269,40,-259,20),
	"highstreet": Vector4(262,15,-154,-173),
	"tide": Vector4(347,15,-114,-175),
	"berth": Vector4(191,14,-132,43),
	"springs": Vector4(134,11,-168,18),
	"resonance": Vector4(111,7,-251,-5),
	"helm": Vector4(97,0,-534,27),
	"wake": Vector4(54,0,-618,27),
}

# Crest lines of the same pleated mantle from different openings. These
# points are in the shared frame, including parts seen from both sides.
const FOLDS := {
	"flank": [Vector3(-69,-21,-388),Vector3(-83,2,-274),Vector3(-61,8,-176),
		Vector3(-61,22,-51),Vector3(-31,17,43),Vector3(36,9,71),Vector3(104,23,67),Vector3(201,42,93)],
	"gills": [Vector3(-42,-23,-411),Vector3(43,7,-451),Vector3(95,-31,-459),
		Vector3(151,-12,-430),Vector3(189,16,-398),Vector3(238,-15,-346)],
	"crest": [Vector3(215,-18,-607),Vector3(408,16,-547),Vector3(556,49,-376),
		Vector3(565,61,-222),Vector3(477,74,-128),Vector3(389,71,-64),Vector3(316,46,32)],
	"keel": [Vector3(220,-19,-397),Vector3(306,19,-330),Vector3(379,50,-266),
		Vector3(334,62,-212),Vector3(278,54,-164),Vector3(197,39,-97)],
	"lining": [Vector3(71,-6,-295),Vector3(75,1,-212),Vector3(69,29,-113),Vector3(82,36,-48)],
}
const EXPOSURE := {
	"passage": ["flank","lining"], "grove": ["flank","lining","gills"],
	"rain": ["flank","gills"], "prism": ["gills","crest"],
	"aerie": ["gills","crest","keel"], "wing": ["crest","keel"],
	"silk": ["crest","keel"], "whistle": ["crest","keel"],
	"cochlea": ["crest"], "loom": ["flank","lining"], "clock": ["lining"],
	"springs": ["lining"], "resonance": ["lining","gills"],
	"helm": ["flank","gills","crest"], "wake": ["flank","gills","crest"],
}

# Only the mouths opening onto this chamber. Opaque local walls, canopy,
# ribs and actual terrain do the occluding. No distant cutaway through
# unrelated chambers. Passage owns its own full-size orchard approach.
const WINDOWS := {
	"passage": ["rain"],
	"grove": ["passage","rain","prism"],
	"rain": ["grove","prism"],
	"prism": ["grove","rain","aerie"],
	"aerie": ["grove","rain","prism","wing","silk"],
	"wing": ["prism","aerie","silk","whistle"],
	"silk": ["aerie","wing","whistle","cochlea"],
	"whistle": ["wing","silk","cochlea"],
	"cochlea": ["silk","whistle","loom"],
	"loom": ["grove","cochlea","clock"],
	"clock": ["grove","loom","eclipse"],
	"eclipse": ["clock","highstreet"],
	"highstreet": ["eclipse","tide"],
	"tide": ["highstreet","berth"],
	"lowstreet": ["eclipse","tide","berth"],
	"berth": ["highstreet","springs"],
	"springs": ["berth","resonance"],
	"resonance": ["springs","helm"],
	"helm": ["grove","rain","prism","aerie","resonance","wake"],
	"wake": ["grove","rain","prism","aerie","helm"],
}

# Both full scenes are present along a walking edge. Build their combined
# sightlines once and keep the same landmark meshes when the frame changes.
var overlap := false
var stone := ShaderMaterial.new()
var emerging: Array[GeometryInstance3D] = []

func reveal(fraction: float) -> void:
	for mesh in emerging:
		mesh.transparency = 1.-smoothstep(.16,.54,fraction)

# Both visits to the city occupy the same site, including its distant model.
static func site_key(region: String) -> String:
	return "highstreet" if region == "lowstreet" else region

static func placement(region: String) -> Transform3D:
	if region == Crossing.TO:
		return Transform3D(Basis.IDENTITY,Crossing.offset())
	var p: Vector4 = MAP.get(site_key(region),Vector4.ZERO)
	return Transform3D(Basis(Vector3.UP,deg_to_rad(p.w)),Vector3(p.x,p.y,p.z))

func rebase(offset: Vector3) -> void:
	for landmark: Node3D in get_children():
		landmark.position -= offset

func match_air(air: Environment) -> void:
	stone.set_shader_parameter("mist",air.fog_light_color if air else Color("435674"))
	stone.set_shader_parameter("density",clampf(air.fog_density*.65,.005,.018) if air else .008)

func build(region: String, keepsake: int, neighbour := "") -> void:
	if not WINDOWS.has(region):
		return
	# A legacy six-flight gallery extends straight through the new
	# observatory's footprint. Leave that saved view intact.
	if region == "loom":
		var view := get_parent()
		if "atrium" in view:
			view = view.atrium
		if view and "data" in view and view.data is Site.Loom and view.data.flights > Site.Loom.INTRO:
			return
	stone.shader = preload("res://atlas.gdshader")
	match_air(get_world_3d().environment)
	var window := Crossing.TO if overlap else region
	if neighbour == "helm" and region == "resonance":
		window = "helm"
	var here := placement(region).inverse()
	for ridge: String in EXPOSURE.get(window,[]):
		var relief := Site.new()
		relief.mantle(FOLDS[ridge])
		var fold := Node3D.new()
		fold.name = ridge
		fold.transform = here
		add_child(fold)
		relief.mount(fold,stone)
	var progress := Campaign.ROUTE.find(region)
	for other: String in WINDOWS[window]:
		if site_key(other) in [site_key(region),site_key(neighbour)]:
			continue
		if overlap and other == "passage":
			continue
		var site := Site.new()
		site.make(other,Campaign.ROUTE.find(other)<progress,keepsake,
			progress>Campaign.ROUTE.find("tide"))
		var root := Node3D.new()
		root.name = other
		root.transform = here*placement(other)
		add_child(root)
		site.mount(root,stone)
		if window == "helm" and region == "resonance":
			for mesh: GeometryInstance3D in root.get_children():
				emerging.append(mesh)
