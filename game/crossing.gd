extends RefCounted

# Both chapters face -Z. Keep the simulation in chapter coordinates and
# the rendered world in the destination frame, including before the handoff.
const Journey = preload("res://passage_journey.gd")
const TO := "grove"
const ENTRY := 4.
const SHORE := ENTRY + Journey.END - Journey.SHORE
const BACK := SHORE + 4. + 3.6
const ORIGIN := Vector2(0,-Journey.END-ENTRY)

static func offset() -> Vector3:
	return Vector3(0,Journey.height(Journey.END)-terrain(Vector2(0,ENTRY)),ORIGIN.y)

static func terrain(p: Vector2) -> float:
	return 1.3*sin(p.x*.125) + 1.75*sin(-p.y*.112) - 12*smoothstep(84,108,-p.y)

# Match the entire width of the curved crown before reaching its lip.
# The last few metres of the landing lie over the crown, flush at ENTRY.
static func floor_at(p: Vector2) -> float:
	var deck := terrain(Vector2(0,ENTRY))
	return lerpf(terrain(p),deck,smoothstep(8.,SHORE,p.y))

static func active(state: RefCounted) -> bool:
	return state.journey.active

# Old completed saves and the isolated preview have no journey to preserve.
static func arrived(keepsake: int) -> bool:
	return keepsake != 0

static func ready(state: RefCounted, players: PackedVector2Array) -> bool:
	return state.victory and active(state) and maxf(players[0].y,players[1].y) <= 2.-Journey.END
