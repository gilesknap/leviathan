extends SceneTree

const Campaign = preload("res://campaign.gd")
const Voice = preload("res://story_voice.gd")
var voice := Voice.new()
var lengths := {}
var failures := 0
var checked := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, problem: String) -> void:
	if not ok:
		push_error(problem)
		failures += 1

func run() -> void:
	root.add_child(voice)
	var packaged := "--packaged" in OS.get_cmdline_user_args()
	var full := "--full" in OS.get_cmdline_user_args()
	var collections := []
	for collection in Voice.COLLECTIONS:
		var path := "res://voice/%s.gd" % collection
		if ResourceLoader.exists(path):
			collections.append(collection)
			var cues: Dictionary = load(path).CUES
			check(not cues.is_empty(), "Empty " + collection)
			for region in cues:
				for caption in cues[region]:
					var clip: String = cues[region][caption]
					check(clip.begins_with("res://voice/%s/" % collection) and clip.ends_with(".ogg"), clip)
					check(voice.catalog[region][caption] == clip, "Conflicting cue " + clip)
		else:
			check(not full and "--" + collection not in OS.get_cmdline_user_args(), "Missing " + collection)
	full = collections.size() == Voice.COLLECTIONS.size()
	for region in voice.catalog:
		check(region in Campaign.REGIONS, "Unknown region " + region)
		for caption in voice.catalog[region]:
			var path: String = voice.catalog[region][caption]
			check(not caption.is_empty() and not caption.begins_with("HINT"), path)
			voice.present("","",0.)
			voice.present(region,caption,.8)
			check(voice.playing and voice._credit.visible, "No playback for " + path)
			if voice.playing:
				var clip := voice.stream as AudioStreamOggVorbis
				check(clip != null and not clip.loop and clip.get_length() > .25, "Invalid clip " + path)
				if packaged:
					check(clip.resource_path == path and not FileAccess.file_exists(path), "Expected import " + path)
				if path not in lengths:
					levels(path,clip)
					lengths[path] = clip.get_length()
				checked += 1
				if checked % 12 == 0:
					await process_frame
	voice.present("","",0.)
	if not packaged:
		subtitles(full)
		if full:
			timing()
			locations()
		if "records" in collections:
			endings(full)
	print("Checked ",checked," cues, ",lengths.size()," recordings in ",voice.catalog.size()," regions")
	voice.free()
	await create_timer(.3).timeout
	quit(int(failures > 0))

# Decode every recording, including the imported Vorbis data in each pack.
func levels(path: String, clip: AudioStreamOggVorbis) -> void:
	check("AI-generated" in clip.tags.get("artist",""), "Missing AI disclosure " + path)
	var reading := clip.instantiate_playback()
	reading.start()
	var frames := reading.mix_audio(1., roundi(clip.get_length()*AudioServer.get_mix_rate()))
	reading.stop()
	var peak := 0.
	var energy := 0.
	for frame in frames:
		peak = maxf(peak,absf(frame.x))
		energy += frame.x*frame.x
	var rms := sqrt(energy/maxi(1,frames.size()))
	check(peak < .9 and rms > .05 and rms < .18, "%s peak %.3f RMS %.3f" % [path,peak,rms])

# Read the actual literals, preserving speaker labels, punctuation and spacing.
func subtitles(full: bool) -> void:
	var dialogue := RegEx.create_from_string('"((?:HUMAN|ROBOT|IRI|FLIGHT LOG|BIOSCAN|ARCHIVE) +/ +[^"]+)"')
	for region in Campaign.REGIONS:
		var file: String = "echoes" if region == "passage" else region + "_view"
		var source := FileAccess.get_file_as_string("res://%s.gd" % file)
		if region == "wake":
			source += FileAccess.get_file_as_string("res://horizon_view.gd")
		var cues: Dictionary = voice.catalog.get(region,{})
		for caption in cues:
			check(source.contains('"' + caption + '"'), "Subtitle mismatch " + cues[caption])
		if full:
			for found in dialogue.search_all(source):
				check(found.get_string(1) in cues, "Missing %s dialogue at offset %d" % [region,found.get_start()])

func window(region: String, caption: String, seconds: float) -> void:
	var path: String = voice.catalog.get(region,{}).get(caption,"")
	check(not path.is_empty(), "Missing timed cue in " + region)
	if path in lengths:
		check(lengths[path] <= seconds, "%s lasts %.2fs in a %.2fs window" % [path,lengths[path],seconds])

func timing() -> void:
	# Automatic handoffs and queues. Interactive actions can always cut in.
	var passage := preload("res://echoes.gd").new()
	var passage_state := preload("res://passage.gd").new()
	root.add_child(passage)
	passage.build(passage_state,0)
	passage_state.stage = 3
	passage_state.journey.active = true
	for tick in [1,360]:
		passage_state.journey.flight = tick
		passage.update(.016,passage_state.checkpoint())
		window("passage",passage.caption(),6.)
	passage.free()
	for region in ["silk","clock","rain","highstreet","lowstreet"]:
		var duration: float = {"silk":6.5,"clock":8.,"rain":6.}.get(region,7.5)
		for caption in voice.catalog.get(region,{}):
			window(region,caption,duration)
	var song := preload("res://whistle_view.gd").STORY
	var whistle := preload("res://whistle.gd").new()
	for i in song.size():
		var duration := (whistle.LEAD + 9*whistle.BEAT)/60. if i == 1 else 7.
		window("whistle",song[i],duration)
	for caption in preload("res://cochlea_view.gd").VOICES:
		window("cochlea",caption,6.)
	var berth := preload("res://berth_view.gd").new()
	root.add_child(berth)
	berth.build(preload("res://berth.gd").new(),0)
	berth.data.stage = 3
	for span in [[0,250],[250,520],[520,760]]:
		berth.data.elapsed = span[0]
		window("berth",berth.caption(),(span[1]-span[0])/60.)
	berth.free()

func endings(full: bool) -> void:
	# The last campaign region inherits its timed readings from a legacy
	# view. Check both entry paths, including the speaker-label spacing.
	for region in ["wake","horizon"]:
		var index := Campaign.REGIONS.find(region)
		var state = Campaign.create(index)
		var view = Campaign.scenery(index)
		root.add_child(view)
		view.build(state,0)
		view.update(.016,state.checkpoint())
		window(region,view.caption(),8.)
		state.stage = 3
		view.update(.016,state.checkpoint())
		window(region,view.caption(),8.)
		state.song = 6
		for beat in range(1,6):
			state.home = beat*330
			view.update(.016,state.checkpoint())
			window(region,view.caption(),5.3)
		if region == "wake" and full:
			for choice in [1,2]:
				state.keepsake = choice
				window(region,view.caption(),5.5)
			state.home = 1980
			window(region,view.caption(),220./60.)
		view.free()

func locations() -> void:
	var ear := preload("res://cochlea.gd").new()
	ear.stage = 1
	for role in 2:
		var view := preload("res://cochlea_view.gd").new()
		root.add_child(view)
		view.build(ear,role)
		var players := ear.checkpoint()
		view.update(7.,players)
		var caption := view.caption()
		var expected := "res://voice/pair/cochlea_%02d.ogg" % (6 + role)
		check(voice.catalog.cochlea.get(caption) == expected, "Wrong location cue " + expected)
		voice.present("cochlea",caption,.8,true)
		check(voice.playing, "Silent location cue " + expected)
		players[role] = ear.rail(ear.HORN,3.) if role == 0 else ear.stop(ear.CANAL,1)
		view.update(.1,players)
		voice.present("cochlea",view.caption(),.8,true)
		check(view.caption().is_empty() and not voice.playing, "Stale location cue " + expected)
		view.update(.1,ear.checkpoint())
		voice.present("cochlea",view.caption(),.8,true)
		check(view.caption() == caption and not voice.playing, "Repeated location cue " + expected)
		voice.present("","",0.)
		view.free()
