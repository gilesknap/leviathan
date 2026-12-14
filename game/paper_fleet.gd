extends Node3D

# Two halves of the same sheet. Each client sees its own boat. Nothing
# collected or latched locally, so a snapshot also restores the reading.
const REACH := 1.65
# Stage, Human and Robot moorings, their readings, then the joined sheet.
const SHEETS := {
	"passage": [0, Vector2(-7,5.8), Vector2(7,5.8),
		"A paper boat. Someone folded a shopping list into the hull.",
		"Graphite under the keel. Milk, string, two hundred stamps.",
		"Across the fold, in very small letters — POST OFFICE AFLOAT."],
	"grove": [0, Vector2(-28,4.35), Vector2(-30,-12),
		"A fig seed has put a root through the postage stamp.",
		"The stamp has teeth marks. The bite missed every seed.",
		"An orchard plan, one address to a tree."],
	"rain": [0, Vector2(7,8), Vector2(-7,8),
		"Dry ink on the outside. The little cabin is soaking wet.",
		"Drops climb the mast at intervals of eight seconds.",
		"A laundry bill. Extra charge for pegging things down."],
	"prism": [2, Vector2(-15,-69), Vector2(15,-69),
		"The sail casts a pink shadow the size of an egg.",
		"Seven dates scratched into glass. Six have a shell beside them.",
		"The seventh reads ‘Still singing in there. We can wait.’"],
	"aerie": [2, Vector2(-12,-108), Vector2(12,-108),
		"A strand of hair hums between two bent pins.",
		"The pins are tuned to the whistle of a kettle.",
		"A tea invitation. The wind has been calling them for years."],
	"wing": [0, Vector2(-11,-5), Vector2(10,-7),
		"Down tucked under the bow. It’s warm against my wrist.",
		"Tiny claw marks alternate along both gunwales.",
		"A fledgling walked the length of this boat before it flew."],
	"silk": [2, Vector2(-9,-14), Vector2(9,-14),
		"The torn sail is darned with dozens of different colours.",
		"Every knot was tied with a different tool.",
		"A repair guild register. Even the apprentice signed in thread."],
	"whistle": [2, Vector2(-9,-29), Vector2(9,-25.5),
		"A verse about a gull who stole a whole pie.",
		"A second verse. The gull disputes the weight of the pie.",
		"Both verses end in the same greasy thumbprint."],
	"cochlea": [0, Vector2(10.6,11.2), Vector2(11,-9.15),
		"Soft felt lines the hold. There’s a little dent for a head.",
		"The lining cancels everything except a low double beat.",
		"A ferry ticket for one sleeping baby. Please carry flat."],
	"loom": [0, Vector2(-18,9), Vector2(18,9),
		"Pinpricks in black paper. I know that patch of sky.",
		"The holes trace a street grid, accurate to half a metre.",
		"Every lit kitchen window got a star."],
	"clock": [0, Vector2(-23,19), Vector2(23,19),
		"A time slip for eleven minutes, stamped in red.",
		"Eleven minutes removed from every shift for thirty years.",
		"Filed under ‘Watching the sea come in’."],
	"eclipse": [0, Vector2(-7,-5), Vector2(-13,-2.5),
		"A pressed petal. Its veins are full of soot.",
		"Three circles of clear paper in the ash.",
		"Two round eyes and a mouth. Someone held it up and roared."],
	"highstreet": [2, Vector2(-7,12.8), Vector2(-12,9.4),
		"A tailor’s ticket. Let out both sleeves again.",
		"The customer’s arm span increased six metres in April.",
		"Delivery address — the awning above the fish shop."],
	"tide": [0, Vector2(-11,4), Vector2(11,4),
		"Salt has eaten every word except ‘darling’.",
		"The paper was folded and opened at least four hundred times.",
		"The return address is the next desk over."],
	"lowstreet": [1, Vector2(12,9), Vector2(4,-2),
		"Inside the fold, a pencilled outline of a bare foot.",
		"A tread pattern cut from a retired crane belt.",
		"A cobbler’s promise. Free soles for anyone still growing."],
	"berth": [0, Vector2(-8,4), Vector2(8,9),
		"Against the light the sail looks full of passengers.",
		"Forty silhouettes. Each one cut from a different ticket.",
		"On the back, forty forwarding addresses in the same hand."],
	"springs": [0, Vector2(-4,3), Vector2(4,3),
		"A crooked blue line rises and falls with my breath.",
		"A second line follows the cooling cycle of my motor.",
		"A blank space headed ‘Other ways to tell someone is alive’."],
	"resonance": [2, Vector2(-11,-84), Vector2(11,-84),
		"A circle of rust on the deck. Just the size of a mug.",
		"The ring breaks into dots when the engine starts.",
		"A whole shift of heartbeats printed in cold tea."],
	"helm": [0, Vector2(-4,10), Vector2(4,10),
		"A chart with all the coastlines rubbed away.",
		"The remaining routes follow drifting shoals of fish.",
		"The post office kept a change of address for every shoal."],
	"wake": [2, Vector2(-6,-12.5), Vector2(6,-12.5),
		"A fresh sheet. Someone saved the last stamp for us.",
		"The address field is empty. The paper is already creased.",
		"Fold along either line. There’s room for two names on the bow."],
}

var reading := Label.new()
var paper := StandardMaterial3D.new()

func setup(layer: CanvasLayer) -> void:
	layer.add_child(reading)
	reading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reading.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	reading.offset_top = -155
	reading.offset_bottom = -94
	clear()

	# A creased hull and two faces of a sail, with the keel just above the floor.
	var hull := ImmediateMesh.new()
	paper.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paper.vertex_color_use_as_albedo = true
	paper.vertex_color_is_srgb = true
	paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	hull.surface_begin(Mesh.PRIMITIVE_TRIANGLES,paper)
	var bow := Vector3(.56,.25,0)
	var stern := Vector3(-.56,.25,0)
	var peak := Vector3(-.075,.62,0)
	for side in [-1,1]:
		var fold := Vector3(0,.17,.17*side)
		var left := Vector3(-.28,0,0)
		var right := Vector3(.28,0,0)
		hull.surface_set_color(Color("ffd893"))
		for point in [stern,left,fold, left,right,fold]:
			hull.surface_add_vertex(point)
		hull.surface_set_color(Color("fff6da"))
		for point in [fold,right,bow, stern,fold,bow]:
			hull.surface_add_vertex(point)
		# Inset the sail so the two raised ends still read as a hull.
		var crease := Vector3(.015,.26,.085*side)
		hull.surface_set_color(Color("ff783d"))
		for point in [Vector3(-.29,.22,0),crease,peak]:
			hull.surface_add_vertex(point)
		hull.surface_set_color(Color("d84422"))
		for point in [crease,Vector3(.33,.22,0),peak]:
			hull.surface_add_vertex(point)
	hull.surface_end()
	var boat := MeshInstance3D.new()
	boat.mesh = hull
	boat.rotation.y = .52
	add_child(boat)

func clear() -> void:
	hide()
	reading.hide()
	reading.text = ""

func present(region: String, room: RefCounted, pair: PackedVector2Array, role: int, together: bool) -> void:
	var sheet: Array = SHEETS.get(region,[])
	if sheet.is_empty() or room.victory or room.stage != sheet[0]:
		clear()
		return
	var site: Vector2 = sheet[1+role]
	var distance := pair[role].distance_to(site)
	if distance > 14.:
		clear()
		return
	position = Vector3(site.x,room.height(site)+.18,site.y)
	show()
	# When the other boat is found, the paper here catches its light.
	var matched := together and pair[1-role].distance_to(sheet[2-role]) <= REACH
	paper.albedo_color = Color("aee5ff") if matched else Color.WHITE
	reading.visible = distance <= REACH
	var line := ""
	if reading.visible:
		line = sheet[3+role]
		if matched:
			line += "\n"+sheet[5]
		else:
			line += "\nThe other half of the sheet is sailing somewhere nearby."
	reading.text = line
