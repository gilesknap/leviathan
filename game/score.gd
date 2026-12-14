extends Node

# Eight pulses per bar. Keep the original tide, harmonic rhythm and glass.
const PULSE := [1.12, 0.83, 0.72, 0.39, 1.24]
const HARMONY := [
	[[40, 47, 54, 59], [36, 47, 52, 55], [33, 45, 52, 59], [38, 45, 52, 54]],
	[[33, 52, 59, 61], [37, 47, 56, 64], [38, 49, 57, 64], [40, 47, 54, 61]],
	[[35, 42, 53, 60], [35, 47, 54, 62], [31, 42, 53, 59], [30, 42, 55, 61]],
	[[33, 40, 47, 60], [33, 41, 48, 59], [29, 41, 52, 60], [32, 40, 50, 59]],
	[[33, 45, 52, 61], [38, 45, 54, 61], [40, 47, 56, 59], [33, 49, 56, 64]],
]
# Two rising fifths, a held breath, then a stepwise fall. Tighten the
# second leap under tension. The two parts answer in contrary motion.
const THEME := [
	[64, 71, 78, 76, 74],
	[57, 64, 71, 69, 68],
	[59, 66, 72, 71, 69],
	[57, 64, 71, 69, 67],
	[57, 64, 71, 69, 68],
]
const CALL := [0, -1, 1, 2, -1, 3, 4, -1]
const DISTANT := [0, -1, -1, 1, -1, 2, -1, -1]
const ANSWER := [2, -1, 1, 0, -1, -1, 1, -1]
const Rooms = preload("res://score_rooms.gd")

enum { PAD, GLASS, STEP, BOW, PLUCK, PIPE, SURF }
const LENGTH := [8192, 8192, 2304, 16384, 12288, 16384, 49152]
const REFERENCE := [45, 69, 0, 57, 57, 69]
const MAX_VOICES := 24
var _clips: Array[AudioStreamWAV] = []
var _pcm := PackedByteArray()
var _cursor := 0
var _rng := RandomNumberGenerator.new()
var _low := Vector2.ZERO
var _foam := Vector2.ZERO
var _stage := 0
var _listening := false
var _beat := 0
var _until := 0.0
var _tide := 0.0
var _surf_db := -21.0
var _waves: Array[AudioStreamPlayer] = []
var _left := false
var _next_step := Vector2.ZERO
var _rooms := Rooms.new()
var _region := ""
var _fresh := false
var _present := false
var _distance := 0.0
var _dwell := 0.0
var _apart := false
var _duet := false
var _dialogue: AudioStreamPlayer
var _music_bus: StringName
var _duck_db := 0.0

class Voice extends AudioStreamPlayer:
	var envelope: Tween
	var releasing := false

	func fade(seconds: float) -> void:
		if releasing:
			return
		releasing = true
		envelope.kill()
		envelope = create_tween()
		envelope.tween_property(self, "volume_db", -80.0, seconds)
		envelope.tween_callback(queue_free)

func setup(dialogue: AudioStreamPlayer = null) -> void:
	_dialogue = dialogue
	# A separate bus lets sustained notes follow speech without changing
	# their envelopes, room effects, footsteps or any puzzle instrument.
	_music_bus = "Score %s" % get_instance_id()
	var index := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(index, _music_bus)
	_rng.seed = 8675309
	add_child(_rooms)
	set_process(true)

func _exit_tree() -> void:
	var index := AudioServer.get_bus_index(_music_bus)
	if index > 0:
		AudioServer.remove_bus(index)

func _mix_dialogue(delta: float) -> void:
	var speaking := _dialogue and _dialogue.playing
	var target := -4.0 if speaking and not _listening else 0.0
	if _duck_db != target:
		_duck_db = move_toward(_duck_db, target, delta * (32.0 if target < _duck_db else 6.0))
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(_music_bus), _duck_db)

func set_stage(index: int, listening := false) -> void:
	index = clampi(index, 0, 4)
	if index == _stage and listening == _listening:
		return
	_listening = listening
	_stage = index
	_duet = false
	_restart()
	_until = 0.0

func _restart() -> void:
	_beat = 0
	for child in get_children():
		if child is Voice:
			child.fade(0.35 if _listening else 1.2)

# Supplied by the story view each frame. Expire it on return to the menu
# even when the last region and the shore share the same music index.
func set_context(region: String, local_position: Vector3, remote_position: Vector3, together: bool) -> void:
	if _region != region:
		_region = region
		_dwell = 0.0
		_apart = false
		_duet = false
		_restart()
		_until = 0.0
	_fresh = true
	_present = together
	_distance = local_position.distance_to(remote_position)
	_rooms.place(region, local_position)

func _update_pair(delta: float) -> void:
	if not _fresh and _region != "":
		set_context("", Vector3.ZERO, Vector3.ZERO, false)
	_fresh = false
	if not _present:
		_dwell = 0.0
		if _apart or _duet:
			_apart = false
			_duet = false
			_restart()
		return
	# Crossing paths briefly or hovering at a boundary isn't a new phrase.
	var change := _distance < 6.0 if _apart else _distance > 13.0
	_dwell = _dwell + delta if change else 0.0
	if _dwell >= (0.6 if _apart else 1.3):
		_dwell = 0.0
		_duet = _apart and not _listening
		_apart = not _apart
		if not _listening:
			_restart() # Keep the next pulse on the existing clock.

func footstep(robot := false, source: Node3D = null) -> void:
	# A camera correction can cover several strides. Bound each player's
	# transients independently, below even the shorter robotic stride.
	var walker := int(source != null)
	if _clips.size() <= STEP or _tide < _next_step[walker]:
		return
	_next_step[walker] = _tide + 0.16
	_left = not _left
	var rate := _rng.randf_range(0.91, 1.09) * (1.12 if _left else 1.0)
	if robot:
		rate *= 1.64
	if source != null:
		var spatial := AudioStreamPlayer3D.new()
		source.add_child(spatial)
		spatial.stream = _clips[STEP]
		spatial.bus = _rooms.steps()
		spatial.max_db = -12.0
		spatial.pitch_scale = rate
		spatial.volume_db = -16.0 if robot else -14.0
		spatial.unit_size = 2.5
		spatial.max_distance = 17.0
		spatial.finished.connect(spatial.queue_free)
		spatial.play()
		return
	var player := _player(STEP, rate)
	player.bus = _rooms.steps()
	player.volume_db = _rng.randf_range(-15.0, -12.0) - (2.0 if robot else 0.0)
	player.finished.connect(player.queue_free)
	player.play()

func _player(kind: int, pitch: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = _clips[kind]
	player.pitch_scale = pitch
	add_child(player)
	return player

func _note(kind: int, key: int, level: float, attack: float, decay: float) -> void:
	if kind >= _clips.size() or get_child_count() >= MAX_VOICES:
		return
	if _listening:
		level -= 12.0
	var voice := Voice.new()
	voice.bus = _music_bus
	voice.stream = _clips[kind]
	var pitch := pow(2.0, (key - REFERENCE[kind] + _rng.randf_range(-0.035, 0.035)) / 12.0)
	voice.pitch_scale = pitch
	voice.volume_db = -80.0
	add_child(voice)
	if kind == PLUCK:
		voice.finished.connect(voice.queue_free)
	voice.play()
	voice.envelope = voice.create_tween()
	if kind == BOW or kind == PIPE:
		voice.pitch_scale *= 0.981 if kind == BOW else 1.009
		voice.envelope.tween_property(voice, "pitch_scale", pitch, attack).set_trans(Tween.TRANS_SINE)
		voice.envelope.parallel()
	voice.envelope.tween_property(voice, "volume_db", level, attack).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	voice.envelope.tween_property(voice, "volume_db", -80.0, decay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	voice.envelope.tween_callback(voice.queue_free)

func _play_beat() -> void:
	var pulse: float = PULSE[_stage]
	var slot := _beat % 8
	var bar := (_beat / 8) % 8
	var chord: Array = HARMONY[_stage][bar % 4]
	var danger := _stage in [2, 3]
	# Leave a bar of sea between statements. In the distance just the
	# root and a single upper voice sustain the soloist.
	if slot == 0 and (bar != 7 or danger):
		for i in chord.size():
			if _apart and i % 2 == 1:
				continue
			_note(PAD, chord[i], -18.0 - i * 2.3, pulse * (1.6 + i * 0.45), pulse * 13.0)
	if not _listening:
		if danger and (_stage == 3 or slot in [0, 3, 6]):
			var accent := slot % 3 == 0
			_note(PLUCK, chord[slot % 2] + 12, -18.0 if accent else -25.0, 0.018, pulse * 1.8)
		_phrase(bar, slot, chord, pulse, danger)
	_beat += 1
	if _beat == 16:
		_duet = false
	_until += pulse

func _phrase(bar: int, slot: int, chord: Array, pulse: float, danger: bool) -> void:
	var paired := not _apart and (_duet or _stage == 4)
	var theme: Array = THEME[_stage]
	if bar in [0, 4]:
		var degree: int = DISTANT[slot] if _apart else CALL[slot]
		if degree < 0:
			return
		var key: int = theme[degree]
		if _apart:
			_note(BOW, key - 12, -20.0 - degree * 1.4, 0.33, pulse * 5.0)
		elif danger:
			_note(BOW, key - 12, -17.5, 0.13, pulse * 3.1)
			if degree == 2 or paired:
				_note(GLASS, key, -23.0, 0.05, pulse * 4.5)
		else:
			_note(GLASS, key, -20.0 - degree * 0.8, 0.085, pulse * 4.8)
			if paired or degree == 2 or bar == 4:
				_note(BOW, key - 12, -22.0, 0.32, pulse * 5.4)
			if _region == "grove" and _stage == 1 and degree in [1, 2, 3]:
				_note(PIPE, key + 12, -24.0, 0.19, pulse * 2.6)
			elif degree == 0 and not paired:
				_note(PLUCK, key, -24.0, 0.025, pulse * 2.0)
	elif bar == 1 and paired:
		var degree: int = ANSWER[slot]
		if degree >= 0:
			var key: int = theme[degree]
			_note(PIPE, key, -21.0, 0.24, pulse * 3.8)
			_note(BOW, chord[2 + slot % 2], -23.0, 0.22, pulse * 4.0)
	elif bar in [1, 2, 5, 6] and not _apart:
		# An off-beat echo passes from wood to glass. Every second pass
		# the bow holds the top of the chord across the answer.
		if slot == 2 or (slot == 5 and bar % 2):
			_note(PLUCK if bar < 4 else GLASS, chord[2 + slot % 2] + 12, -23.0, 0.045, pulse * 4.0)
		if slot == 0 and bar >= 5:
			_note(BOW, chord[3], -23.0, pulse * 0.8, pulse * 7.0)

func _process(delta: float) -> void:
	_tide += delta
	_update_pair(delta)
	_mix_dialogue(delta)
	_rooms.advance(delta, _listening)
	if _clips.size() < LENGTH.size():
		_bake_chunk()
	if _clips.size() <= PLUCK:
		return
	_until -= delta
	if _until <= 0.0:
		_play_beat()
	_surf_db = move_toward(_surf_db, -31.0 if _listening else -21.0, delta * 32.0)
	for i in _waves.size():
		var swell := sin(_tide * (0.49 + i * 0.17) + i * 2.2)
		_waves[i].volume_db = _surf_db + 4.0 * swell - 60.0 * maxf(0.0, 1.0 - _tide / 4.0)

# Bake short, periodic stereo instruments in slices. Godot's mixer handles all
# resampling and looping, so sustained chords cost no per-sample script work.
func _bake_chunk() -> void:
	var kind := _clips.size()
	var frames: int = LENGTH[kind]
	if _cursor == 0:
		_pcm.resize(frames * 4)
	var end := mini(_cursor + 1024, frames)
	for i in range(_cursor, end):
		var t := i / 8192.0
		var a := TAU * t
		var sample: Vector2
		match kind:
			PAD:
				var body := 0.57 * sin(110*a) + 0.16 * sin(220*a) + 0.07 * sin(330*a)
				sample = Vector2(body + 0.12 * sin(219*a), body + 0.12 * sin(221*a))
			GLASS:
				var bell := 0.48 * sin(440*a) + 0.21 * sin(881*a) + 0.09 * sin(1787*a)
				sample = Vector2(bell + 0.13 * sin(1318*a), bell + 0.13 * sin(1322*a))
			BOW:
				# Two seconds of slow bow pressure and vibrato. Integer
				# cycles keep the string continuous across the loop seam.
				var pressure := 0.73 + 0.19 * sin(1.5*a) + 0.08 * sin(3*a)
				var v := 220*a + 0.19 * sin(4.5*a + 0.35 * sin(a))
				var bow := 0.48*sin(v) + pressure*(0.19*sin(2*v) + 0.11*sin(3*v) + 0.07*sin(5*v))
				sample = Vector2(bow + 0.08*sin(v-a), bow + 0.08*sin(v+a))
			PLUCK:
				var string := 0.56*sin(220*a) + 0.19*sin(441*a)*exp(-4*t)
				var bridge := (0.12*sin(667*a) + 0.095*sin(1113*a))*exp(-13*t)
				sample = Vector2.ONE * (string + bridge) * exp(-4.5*t) * minf(1.0, t*250)
			PIPE:
				var breath := 0.78 + 0.15*sin(1.5*a) + 0.07*sin(4*a)
				var v := 440*a + 0.27*sin(5*a + 0.35*sin(0.5*a))
				var tube := (0.53*sin(v) + 0.12*sin(2*v) + 0.07*sin(3*v)) * breath
				var air := _rng.randf_range(-0.04, 0.04) * sin(0.25*a)
				sample = Vector2(tube + 0.06*sin(v-a), tube + 0.06*sin(v+a)) + Vector2.ONE*air
			STEP, SURF:
				var noise := Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1))
				_low = _low.lerp(noise, 0.043)
				_foam = _foam.lerp(noise, 0.36)
				if kind == STEP:
					var thud := sin(a * 71.0 + 4.0 * (1.0 - exp(-60*t))) * exp(-27*t)
					sample = (Vector2.ONE * thud * 0.62 + _foam * 0.32 * exp(-16*t)) * minf(t * 400, 1)
				else:
					var edge := minf(1.0, minf(t, 6.0 - t) * 3.0)
					sample = (_low * 1.4 + _foam * 0.12) * edge
		_pcm.encode_s16(i*4, int(clampf(sample.x, -1, 1) * 32767))
		_pcm.encode_s16(i*4+2, int(clampf(sample.y, -1, 1) * 32767))
	_cursor = end
	if end < frames:
		return
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.stereo = true
	clip.mix_rate = 8192
	clip.data = _pcm
	if kind not in [STEP, PLUCK]:
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_end = frames
	_clips.append(clip)
	_cursor = 0
	_pcm = PackedByteArray()
	if kind == SURF:
		for pitch in [0.73, 1.07]:
			var wave := _player(SURF, pitch)
			wave.bus = _music_bus
			wave.volume_db = -80.0
			wave.play()
			_waves.append(wave)
