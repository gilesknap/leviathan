extends RefCounted

const ALPHA_REGIONS := ["passage","grove","loom","tide","horizon"]

# Insertion order is the travel order. The keys are permanent save identifiers.
const CHAPTERS := {
	"passage": ["First Breath", [1,2,3,4]],
	"grove": ["The Orchard of Light", [1,0,1,4]],
	"rain": ["The Upside-Down Rain", [0,1,2,4]],
	"prism": ["The Glass Nursery", [0,1,2,4]],
	"aerie": ["The Wind Harps", [1,2,1,4]],
	"wing": ["The Borrowed Wing", [1,2,1,4]],
	"silk": ["The Broken Strap", [0,1,2,4]],
	"whistle": ["A Song for Two Sisters", [1,1,1,4]],
	"cochlea": ["Where the Sound Sleeps", [4,4,0,1]],
	"loom": ["The Patient Stars", [2,2,3,4]],
	"clock": ["The Clock That Turns Back", [1,2,3,4]],
	"eclipse": ["The Falling Sky", [1,2,0,4]],
	"highstreet": ["The High Street", [1,2,2,4]],
	"tide": ["The Drowned Archive", [2,3,3,4]],
	"lowstreet": ["The Low Street", [0,2,1,4]],
	"berth": ["The Empty Berth", [0,0,2,4]],
	"springs": ["Two Springs", [1,2,1,4]],
	"resonance": ["The Quiet Engine", [0,2,3,4]],
	"helm": ["A Hand on the Sea", [1,2,1,4]],
	"wake": ["The Last Wake", [2,2,3,4]],
}
static var ROUTE := CHAPTERS.keys()

# Opt in by directed edge, never just by chapter number. Inserting a
# chapter between the two endpoints restores ordinary confirm-to-travel.
const CROSSINGS := {"passage": preload("res://crossing.gd")}

static func crossing(index: int) -> Script:
	if index < 0 or index+1 >= ROUTE.size():
		return null
	var edge: Script = CROSSINGS.get(ROUTE[index])
	return edge if edge and edge.TO == ROUTE[index+1] else null

# Older saves already in the original finale finish there, outside the new route.
const LEGACY := {
	"horizon": ["A Sea Between Us", [2,3,3,4]],
}
static var REGIONS := ROUTE + LEGACY.keys()

static func entry(index: int) -> Array:
	var key: String = REGIONS[index]
	return CHAPTERS[key] if key in CHAPTERS else LEGACY[key]

static func listening(index: int, stage: int) -> bool:
	match REGIONS[index]:
		"aerie": return stage in [0,2,3]
		"whistle": return true
		"cochlea": return stage < 2
		"wake", "horizon": return stage == 3
		_: return false

static func create(index: int) -> RefCounted:
	return load("res://%s.gd" % REGIONS[index]).new()

static func scenery(index: int) -> Node3D:
	return load("res://%s_view.gd" % REGIONS[index]).new()

static func title(index: int) -> String:
	return entry(index)[0]

static func music(index: int, stage: int) -> int:
	return entry(index)[1][stage]

# Load just the active road. A chapter inserted between two endpoints
# must never inherit the old neighbour's scenery or coordinate frame.
const ROADS := {
	"grove":"canopy", "rain":"canopy", "prism":"canopy",
	"aerie":"sky", "wing":"sky", "silk":"sky",
	"whistle":"music", "cochlea":"music", "loom":"music",
	"clock":"descent", "eclipse":"descent", "highstreet":"descent",
	"tide":"harbour", "lowstreet":"harbour", "berth":"harbour",
	"springs":"heart", "resonance":"heart", "helm":"heart",
}

static func road(index: int) -> Script:
	if index < 0 or index+1 >= ROUTE.size():
		return null
	var key: String = ROUTE[index]
	if not ROADS.has(key):
		return null
	var path := "res://roads/%s/%s.gd" % [ROADS[key],key]
	if not ResourceLoader.exists(path):
		return null
	var art: Script = load(path)
	return art if art.FROM == key and art.TO == ROUTE[index+1] else null
