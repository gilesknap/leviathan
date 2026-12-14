extends Node

signal joined
signal problem(message: String)
signal sounded(index: int, played_string: int)

# Bump on incompatible changes to RPCs, level geometry or snapshots.
const PROTOCOL := "15"
const Aerie = preload("res://aerie.gd")
const VERSION_ERROR := "Update both PCs and the server to the same build."
const PORT := 29418
const SPAWN := [Vector2(-3, 5), Vector2(3, 5)]
const PADS := [Vector2(-3, -3), Vector2(3, -3)]
const SPEED := 4.4
const STEP := 1.0 / 60.0
var positions := PackedVector2Array(SPAWN)
var angles := PackedVector2Array([Vector2.ZERO, Vector2.ZERO])
var present := 0
var tuned := 0
var role := -1
var hosting := false
var story := false
var solo := false
var preview := false
var playtest := false
var intermission := false
var status_path := ""
var next_status := 0
const PAUSED := 4
const FINISHED := "Saved. Rejoin with the same roles for chapter 2."
const PREVIEW_PATH := "user://preview.cfg"
const PREVIEW_REGION := "grove"
const Campaign = preload("res://campaign.gd")
# Packets encode chapters by index. Reject a different route before decoding them.
var wire_prefix := PROTOCOL + ":" + ",".join(Campaign.REGIONS).sha256_text().left(12) + ":"
var chapter := 0
var passage: RefCounted = Campaign.create(0)
var votes := 0
const Travel = preload("res://travel.gd")
var travel: Travel
# Keep the frame change until both peers have sent new-region inputs.
var in_transit := 0
var arrived_by_road := false
var turn := 0.
# The shared keepsake travels with the campaign, independently of role claims.
var keepsake := 0

# A single host phase sample rides with each story snapshot. Start on the
# shared beat, then absorb jitter at up to 2% speed without stepping backwards.
const PULSE_MS := 32000
var pulse_stamp := 0
var pulse_phase := 0.
var pulse_correction := 0.

func pulse_time(now := Time.get_ticks_msec()) -> float:
	var elapsed := now - pulse_stamp
	return (pulse_phase + elapsed + move_toward(0.,pulse_correction,elapsed*.02))*.001

func _sample_pulse(sample: int, now: int, joining: bool) -> void:
	pulse_phase = float(sample) if joining else pulse_time(now)*1000.
	pulse_stamp = now
	pulse_correction = wrapf(sample-pulse_phase,-PULSE_MS*.5,PULSE_MS*.5)

func final_region() -> bool:
	return solo or preview or chapter >= Campaign.ROUTE.size()-1

func _carry(value: int) -> void:
	keepsake = value
	if Campaign.crossing(chapter-1):
		passage.approach = incoming() != null
	if Campaign.REGIONS[chapter] == "wake":
		passage.keepsake = keepsake

func _depart() -> void:
	if travel or not passage.victory or final_region():
		return
	# The retired six-flight gallery extends beyond the new exit.
	if Campaign.REGIONS[chapter] == "loom" and passage.flights > passage.INTRO:
		return
	var art := Campaign.road(chapter)
	if art:
		travel = Travel.new(art,passage,Campaign.create(chapter+1))

func walking_exit() -> bool:
	if travel:
		return true
	var edge := Campaign.crossing(chapter)
	return edge != null and edge.active(passage)

func incoming() -> Script:
	var edge := Campaign.crossing(chapter-1)
	return edge if edge and not preview and edge.arrived(keepsake) else null

func enter(index: int, walking := false) -> void:
	var carried: int = passage.journey.choice() if chapter == 0 else keepsake
	arrived_by_road = walking and travel != null
	turn = travel.frame.basis.get_euler().y if arrived_by_road else 0.
	chapter = index
	passage = travel.destination if arrived_by_road else Campaign.create(index)
	_carry(carried)
	votes = 0
	in_transit = present if hosting and walking else 0
	if arrived_by_road:
		for i in 2:
			positions[i] = travel.local(positions[i])
			angles[i].x -= turn
			inputs[i] = inputs[i].rotated(turn)
		for i in pending.size():
			pending[i] = pending[i].rotated(turn)
	elif walking:
		var edge := Campaign.crossing(index-1)
		for i in 2:
			positions[i] -= edge.ORIGIN
	else:
		positions = passage.checkpoint()
		angles.fill(Vector2.ZERO)
		inputs.fill(Vector2.ZERO)
		pending.clear()
	travel = null
	print("CHAPTER ", index)

func packet(now := Time.get_ticks_msec()) -> PackedInt32Array:
	if not story:
		return PackedInt32Array()
	var data := PackedInt32Array([chapter, votes | (PAUSED if intermission else 0), keepsake, now % PULSE_MS, int(preview),
		travel.ticks if travel else -1, int(arrived_by_road)])
	data.append_array(passage.snapshot())
	return data

func unpack(data: PackedInt32Array, joining := false, now := Time.get_ticks_msec()) -> void:
	_sample_pulse(data[3],now,joining)
	preview = bool(data[4])
	if joining:
		travel = null
	if chapter != data[0]:
		# A lossy client may never see the last old-region snapshot. Keep
		# unacknowledged motions for the normal replay in the new frame.
		var edge := Campaign.crossing(chapter)
		var walking: bool = not joining and data[0] == chapter+1 and edge and edge.arrived(data[2])
		if not joining and data[0] == chapter+1 and data[6]:
			if not travel:
				travel = Travel.new(Campaign.road(chapter),passage,Campaign.create(data[0]))
			walking = true
		enter(data[0],walking)
	votes = data[1] & 3
	intermission = bool(data[1] & PAUSED)
	_carry(data[2])
	passage.apply(data.slice(7))
	if data[5] >= 0:
		_depart()
		travel.ticks = data[5]
	else:
		travel = null

var slots := [0, 0]
var keys := ["", ""]
var save_path := ""
var peer: ENetMultiplayerPeer
var pending: Array[Vector2] = []
var sequence := 0
var acknowledgements := [0, 0]
var inputs := [Vector2.ZERO, Vector2.ZERO]
var last_seen := [0, 0]
var predicted := Vector2.ZERO
var ticks := 0
var requested: int
var token: String
var deadline := 0
var last_sync := 0
const STALE_MS := 1400

func _ready() -> void:
	multiplayer.peer_disconnected.connect(_left)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(fail.bind("Could not reach the server"))
	multiplayer.server_disconnected.connect(_server_lost)

func _server_lost() -> void:
	if peer:
		fail("Connection lost. Rejoin to resume.")

func serve(path: String, port: int, reset_roles: bool, bind_ip: String) -> void:
	hosting = true
	multiplayer.server_relay = false
	# Never read campaign progress or rewrite its claims, even with --save
	# or --reset-roles. Refuse an existing, unrelated file at the fixed path.
	if preview:
		story = true
		path = PREVIEW_PATH
		enter(Campaign.REGIONS.find(PREVIEW_REGION))
	save_path = path
	var file := ConfigFile.new()
	var result := file.load(path)
	if result == OK:
		if file.get_value("station","preview",false) != preview or file.get_value("station", "story", false) != story:
			fail("Choose a separate save for this game mode")
			return
		if story:
			var index: int = file.get_value("station","chapter",0)
			if file.has_section_key("station","region"):
				index = Campaign.REGIONS.find(file.get_value("station","region"))
			elif index >= 0 and index < Campaign.ALPHA_REGIONS.size():
				index = Campaign.REGIONS.find(Campaign.ALPHA_REGIONS[index])
			else:
				index = -1
			var field := "checkpoint" if file.has_section_key("station","checkpoint") else "passage"
			var state = file.get_value("station",field,false)
			if index < 0 or index >= Campaign.REGIONS.size() or (preview and index != chapter) or not state is PackedInt32Array:
				fail("Unrecognized campaign checkpoint")
				return
			enter(index)
			var legacy: bool = index == 0 and state.size() in [12,13]
			if (not legacy and state.size() != passage.snapshot().size()) or state[0] not in [0,1,2,3]:
				fail("Incompatible campaign checkpoint")
				return
			var carried = file.get_value("station","keepsake",0)
			if typeof(carried) != TYPE_INT or carried not in [0,1,2] or (index == 0 and carried):
				fail("Incompatible campaign checkpoint")
				return
			passage.apply(state)
			if index == 0 and not passage.journey.valid(passage.stage,passage.victory):
				fail("Incompatible campaign checkpoint")
				return
			_carry(carried)
			_depart()
			positions = travel.restart() if travel else passage.checkpoint()
		tuned = file.get_value("station", "tuned", 0)
		for i in 2:
			keys[i] = file.get_value("roles", str(i), "")
	elif result != ERR_FILE_NOT_FOUND:
		fail("Cannot read save file")
		return
	if reset_roles:
		keys = ["", ""]
	if not _save():
		return
	peer = ENetMultiplayerPeer.new()
	peer.set_bind_ip(bind_ip)
	if peer.create_server(port, 8) != OK:
		fail("Cannot bind UDP port %s" % port)
		return
	multiplayer.multiplayer_peer = peer
	print("LISTENING ", port, " tuned=", tuned)

func _save() -> bool:
	var file := ConfigFile.new()
	file.set_value("station", "tuned", tuned)
	file.set_value("station", "story",story)
	if preview:
		file.set_value("station","preview",true)
	if story:
		file.set_value("station","chapter",chapter)
		file.set_value("station","region",Campaign.REGIONS[chapter])
		var data: PackedInt32Array = passage.save_state() if passage.has_method("save_state") else passage.snapshot()
		# Alpha rewrites any save it can load, dropping newer campaign state.
		# Emit only the new key so even unchanged regions fail closed there.
		file.set_value("station","checkpoint",data)
		if chapter > 0 and keepsake:
			file.set_value("station","keepsake",keepsake)
	for i in 2:
		file.set_value("roles", str(i), keys[i])
	var path := ProjectSettings.globalize_path(save_path)
	if file.save(path + ".tmp") != OK or DirAccess.rename_absolute(path + ".tmp", path) != OK:
		fail("Unable to write checkpoint to " + path)
		return false
	return true

func join_session(host: String, port: int, choice: int, identity: String) -> void:
	requested = choice
	token = identity
	peer = ENetMultiplayerPeer.new()
	if peer.create_client(host, port) != OK:
		fail("Check the server address")
		return
	multiplayer.multiplayer_peer = peer
	# Solo peers share the render thread. A cold first frame can block all
	# three peers beyond the LAN deadline. ENet still reports failures.
	deadline = 0 if solo else Time.get_ticks_msec() + 8500

func _connected() -> void:
	# Keep the two-argument RPC so older clients can receive a clear refusal.
	_claim.rpc_id(1, requested, wire_prefix + token)

func close_session() -> void:
	# A final physics tick can run after the transport closes. Drop both
	# live peer IDs while keeping the saved role claims for reconnects.
	if hosting:
		for id in slots.duplicate():
			if id:
				_left(id)
	if peer:
		if multiplayer.multiplayer_peer == peer:
			# Godot 4.5.1 clears an unbound callback for a bound tree_exited
			# signal in release builds. Let the one-shot run before clearing.
			var api := multiplayer
			var parent := get_parent()
			parent.remove_child(self)
			api.multiplayer_peer = null
			parent.add_child(self)
		peer.close()
		peer = null
		present = 0
	role = -1
	deadline = 0
	pending.clear()

func fail(message: String) -> void:
	close_session()
	problem.emit(message)

@rpc("any_peer", "reliable")
func _claim(choice: int, profile: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not hosting or id in slots:
		return
	if not profile.begins_with(wire_prefix):
		_denied.rpc_id(id, VERSION_ERROR)
		return
	var identity := profile.trim_prefix(wire_prefix)
	if choice not in [0,1] or identity.length() != 32:
		_denied.rpc_id(id, "Invalid role or profile")
		return
	if keys[choice] != "" and keys[choice] != identity:
		_denied.rpc_id(id, "Role taken. Choose the other role.")
		return
	if slots[choice]:
		var old: int = slots[choice]
		_left(old)
		_retire.call_deferred(old)
	if keys[1-choice] == identity:
		if slots[1-choice]:
			var previous: int = slots[1-choice]
			_left(previous)
			_retire.call_deferred(previous)
		keys[1-choice] = ""
	keys[choice] = identity
	if not _save():
		return
	slots[choice] = id
	last_seen[choice] = -STALE_MS
	acknowledgements[choice] = 0
	# Restore the same heading on reconnect, even halfway along a bend.
	_accepted.rpc_id(id, choice, positions+angles, tuned, packet())
	print("JOIN ", choice)

@rpc("authority", "reliable")
func _denied(message: String) -> void:
	# Pre-version servers reject the longer profile before reserving a role.
	fail.call_deferred(VERSION_ERROR if message == "Invalid role or profile" else message)

@rpc("authority", "reliable")
func _accepted(choice: int, state: PackedVector2Array, progress: int, data: PackedInt32Array) -> void:
	story = not data.is_empty()
	travel = null
	preview = false
	intermission = false
	if story:
		unpack(data,true)
	role = choice
	last_sync = Time.get_ticks_msec()
	sequence = 0
	deadline = 0
	positions = state.slice(0,2)
	angles = state.slice(2) if state.size() == 4 else PackedVector2Array([Vector2.ZERO,Vector2.ZERO])
	tuned = progress
	predicted = positions[role]
	joined.emit()

func _left(id: int) -> void:
	if not hosting:
		return
	var i := slots.find(id)
	if i >= 0:
		slots[i] = 0
		inputs[i] = Vector2.ZERO
		present &= ~(1 << i)
		in_transit &= ~(1 << i)
		votes = 0
		print("LEFT ", i)

func _move(pos: Vector2, direction: Vector2, index: int) -> Vector2:
	if intermission or ((preview or solo) and passage.victory):
		return pos
	if travel:
		return travel.move(pos,direction*SPEED*STEP,index)
	if story:
		return passage.move(pos, direction * SPEED * STEP, index)
	var next := (pos + direction * SPEED * STEP).clamp(Vector2(-6.6,-8.6), Vector2(6.6,6.6))
	for pad: Vector2 in PADS:
		if next.distance_to(pad) < 0.72:
			next = pad + (next-pad).normalized() * 0.72
	return next

func control(direction: Vector2, look: Vector2) -> void:
	if role < 0:
		return
	sequence += 1
	pending.push_back(direction)
	if pending.size() > 120:
		pending.pop_front()
	predicted = _move(predicted, direction,role)
	_input_frame.rpc_id(1, sequence, direction, look, chapter)

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _input_frame(seq: int, motion: Vector2, look: Vector2, region: int) -> void:
	var i := slots.find(multiplayer.get_remote_sender_id())
	if not hosting or i < 0 or not motion.is_finite() or not look.is_finite():
		return
	if region == chapter:
		in_transit &= ~(1 << i)
	elif region != chapter-1 or not (in_transit & (1 << i)):
		return
	else:
		motion = motion.rotated(turn)
		look.x -= turn
	inputs[i] = motion.limit_length()
	angles[i] = look
	acknowledgements[i] = seq
	last_seen[i] = Time.get_ticks_msec()

func _physics_process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if deadline and now > deadline:
		fail("Join timed out. Check the address and UDP port.")
	if hosting and peer and not status_path.is_empty() and now >= next_status:
		next_status = now + 2000
		_publish_status()
	if not hosting or slots == [0,0]:
		return
	ticks += 1
	present = 0
	for i in 2:
		if slots[i] and now - last_seen[i] < STALE_MS:
			present |= 1 << i
	for i in 2:
		if slots[i] and now - last_seen[i] < 200:
			positions[i] = _move(positions[i], inputs[i],i)
	if intermission and present != 3:
		votes = 0
	if story and present == 3 and not intermission:
		_advance()
	if ticks % 3 == 0:
		for i in 2:
			if slots[i]:
				_sync.rpc_id(slots[i], positions, angles, present, tuned, acknowledgements[i], packet(now))

func _advance() -> void:
	if travel:
		if travel.advance(positions):
			enter(chapter+1,true)
			_save()
		return
	var before := _progress()
	passage.tick(positions)
	_depart()
	var edge := Campaign.crossing(chapter)
	if not solo and edge and edge.ready(passage,positions):
		enter(chapter+1,true)
		if _save() and playtest and chapter == 1:
			intermission = true
			print("PLAYTEST PAUSED")
	elif before != _progress():
		_save()

@rpc("authority", "call_remote", "unreliable_ordered", 2)
func _sync(state: PackedVector2Array, facing: PackedVector2Array, online: int, progress: int, ack: int, data: PackedInt32Array) -> void:
	if role < 0:
		return
	last_sync = Time.get_ticks_msec()
	if story:
		unpack(data)
	positions = state
	angles = facing
	present = online
	tuned = progress
	while pending.size() > maxi(0, sequence-ack):
		pending.pop_front()
	predicted = positions[role]
	for motion in pending:
		predicted = _move(predicted, motion,role)

@rpc("any_peer", "reliable")
func activate(region: int) -> void:
	var i := slots.find(multiplayer.get_remote_sender_id())
	if not hosting or intermission or i < 0 or present != 3 or region != chapter:
		return
	if story:
		if passage.victory:
			if not final_region() and not walking_exit():
				votes |= 1 << i
				if votes == 3:
					enter(chapter+1)
					_save()
			return
		# The duet may advance the shelf before the next position snapshot.
		var played_string: int = passage.nearest(i,positions[i]) if passage is Aerie and passage.stage < 3 else -1
		if passage.interact(i, positions):
			_depart()
			_save()
			for id in slots:
				_chime.rpc_id(id, i, played_string)
		return
	if positions[i].distance_to(PADS[i]) > 2.2:
		return
	var changed := (tuned & (1 << i)) == 0
	tuned |= 1 << i
	if not changed or _save():
		print("TUNED ", tuned)
		for id in slots:
			_chime.rpc_id(id, i, -1)

@rpc("authority", "reliable")
func _chime(index: int, played_string: int) -> void:
	sounded.emit(index, played_string)

func _retire(id: int) -> void:
	if peer and multiplayer.get_peers().has(id):
		peer.disconnect_peer(id, true)

func _progress() -> Array:
	if passage.has_method("progress"):
		return passage.progress()
	match Campaign.REGIONS[chapter]:
		"grove": return [passage.stage, passage.victory, passage.flights]
		"loom": return [passage.stage, passage.victory, passage.flight, passage.catches]
		"horizon": return [passage.stage, passage.victory, passage.pair, passage.shield]
		_: return [passage.stage, passage.victory]

# Only the live session pauses. The durable checkpoint already belongs to
# chapter two, so a host restart cannot repeat the crossing or the vote.
@rpc("any_peer", "reliable")
func decide(finish: bool) -> void:
	var i := slots.find(multiplayer.get_remote_sender_id())
	if not hosting or not intermission or i < 0:
		return
	if finish:
		intermission = false
		for id in slots.duplicate():
			if id:
				_left(id)
				_denied.rpc_id(id, FINISHED)
		print("PLAYTEST FINISHED")
	elif present == 3:
		votes |= 1 << i
		if votes == 3:
			intermission = false
			votes = 0
			print("PLAYTEST CONTINUED")

func _publish_status() -> void:
	var temp := status_path + ".tmp"
	var file := FileAccess.open(temp,FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({
			"players": (present & 1) + (present >> 1),
			"chapter": chapter + 1 if story else 0
		}))
		file.close()
		if DirAccess.rename_absolute(temp,status_path) == OK:
			return
	push_warning("Cannot publish server status")
