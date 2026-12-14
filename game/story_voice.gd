extends AudioStreamPlayer

# Match the complete subtitle so a script edit can never play a stale reading.
const CUES := {
	"DISTRESS BAND   /   Iri, can you hear me?   …   The call is coming from inside that egg.": "cue_01",
	"FIELD TAG   /   Iri   ·   Keeper, field biology   ·   If you find my sunling, lead her home by light.": "cue_02",
	"IRI   /   They grow a new heart every spring. This year something underneath kept the old one beating.": "cue_03",
	"RECEIVER   /   A second signal. Below the canopy, moving against the pulse.": "cue_04",
	"IRI   /   Day 6. Pitched my tent by the red tree. Woke up three kilometres offshore.": "cue_05",
	"IRI   /   I let the little one go today. By dusk she was back with six others. They brought me fruit.": "cue_06",
	"IRI   /   Someone cut into the bone long before we came. The wound has grown around the teeth.": "cue_07",
	"IRI   /   If you can hear this, keep your hands off the teeth. One of them just turned.": "cue_08",
}
const COLLECTIONS := ["pair", "records"]
const BREATH_MS := 160
var catalog := {"grove": {}}
var _region := ""
var _last_caption := ""
var _start_at := 0
var _repeat_after := {}
var _credit := Label.new()

func _ready() -> void:
	for caption in CUES:
		catalog.grove[caption] = "res://voice/%s.ogg" % CUES[caption]
	for collection in COLLECTIONS:
		var path := "res://voice/%s.gd" % collection
		if not ResourceLoader.exists(path):
			continue
		var cues: Dictionary = load(path).CUES
		for region in cues:
			if region not in catalog:
				catalog[region] = {}
			catalog[region].merge(cues[region])
	# Make the disclosure visible even to players who never open Settings.
	_credit.text = "AI-generated voice"
	_credit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_credit.add_theme_font_size_override("font_size",15)
	_credit.add_theme_color_override("font_outline_color",Color("04141c"))
	_credit.add_theme_constant_override("outline_size",5)
	add_child(_credit)
	_credit.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_credit.position += Vector2(-24,40)
	_credit.hide()
	finished.connect(_credit.hide)

func _exit_tree() -> void:
	present("", "", 0.0)

func _silence() -> void:
	_start_at = 0
	if playing:
		stop()
	_credit.hide()

# Called with the visible subtitle every frame. Never queue a reading behind
# another one. Even during a breath, the next frame can cancel the new line.
func present(region: String, caption: String, volume: float, listening := false) -> void:
	if region != _region:
		_silence()
		_region = region
		_last_caption = ""
		_repeat_after.clear()
	var path: String = catalog.get(region,{}).get(caption,"")
	if path.is_empty() or caption.begins_with("HINT"):
		# Some hints lack a prefix. Keep the covered line consumed until
		# the subtitle clears or a different reading appears.
		if caption.is_empty():
			_last_caption = ""
		_silence()
		return
	var changed := caption != _last_caption
	_last_caption = caption
	if volume <= 0.0:
		_silence()
		return
	volume_linear = minf(volume,1.0) * (0.7 if listening else 1.0)
	var now := Time.get_ticks_msec()
	if changed:
		var interrupted := playing or _start_at > 0
		_silence()
		# Stepping back across a trigger must not stutter the same words.
		if now < _repeat_after.get(caption,0):
			return
		if interrupted:
			_start_at = now + BREATH_MS
			return
	elif not _start_at or now < _start_at:
		return
	_start_at = 0
	# A clean source checkout has raw Ogg files. Exports contain imported streams.
	if FileAccess.file_exists(path):
		stream = AudioStreamOggVorbis.load_from_file(path)
	elif ResourceLoader.exists(path):
		stream = load(path)
	else:
		return
	if not stream:
		return
	_repeat_after[caption] = now + int(stream.get_length()*1000) + 1500
	play()
	_credit.show()
