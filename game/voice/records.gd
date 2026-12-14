extends RefCounted

# Keep the original spacing and punctuation for exact subtitle matching.
const CUES := {
	"passage": {
		"FLIGHT LOG   /   We were following a distress call. Then the ground drew breath.": "res://voice/records/passage_01.ogg",
		"BIOSCAN   /   Something is feeding here.": "res://voice/records/passage_02.ogg",
		"ARCHIVE   /   Iri. I taught her to call my name when she was afraid. I never taught her when to stop.": "res://voice/records/passage_03.ogg",
	},
	"prism": {
		"IRI   /   The little ones won’t cross alone. Keep a light beside them and they’ll follow it home.": "res://voice/records/prism_01.ogg",
		"IRI   /   We used to count them as they left. We never thought to count how many came back.": "res://voice/records/prism_02.ogg",
		"IRI   /   Day six. My hand on the glass. Five little mouths on the other side, tasting the warmth.": "res://voice/records/prism_03.ogg",
		"IRI   /   Day seven. Left the heater on. They still came to my hand.": "res://voice/records/prism_04.ogg",
		"IRI   /   The current took the smallest one. Her brother stayed at the bend for three days.": "res://voice/records/prism_05.ogg",
		"IRI   /   I moved him to the next pool twice. Twice he swam back.": "res://voice/records/prism_06.ogg",
		"IRI   /   This morning there were two of them at the bend.": "res://voice/records/prism_07.ogg",
		"IRI   /   I had a whole paper ready about instinct. I’ve torn it up.": "res://voice/records/prism_08.ogg",
	},
	"aerie": {
		"IRI   /   We’re inside a breath. Those little sails sleep on it, sometimes for years.": "res://voice/records/aerie_01.ogg",
		"IRI   /   If you can hear the high part, you’re standing where my sister used to stand.": "res://voice/records/aerie_02.ogg",
		"IRI   /   My sister could whistle through a blade of grass. I had to build a whole machine.": "res://voice/records/aerie_03.ogg",
		"IRI   /   She carried my machine to school every day. I only found out when the strap broke.": "res://voice/records/aerie_04.ogg",
		"IRI   /   We kept a nest here for a bird with a crooked wing. It left before she got to see it fly.": "res://voice/records/aerie_05.ogg",
		"IRI   /   She asked if it looked frightened. I told her it looked busy.": "res://voice/records/aerie_06.ogg",
		"IRI   /   It came back with a little one today. Two perfectly straight wings.": "res://voice/records/aerie_07.ogg",
		"IRI   /   I held the recorder up to the wind. All you can hear is me laughing.": "res://voice/records/aerie_08.ogg",
	},
	"wing": {
		"IRI   /   My sister slept here for three nights. On the fourth, it brought her a blanket.": "res://voice/records/wing_01.ogg",
	},
	"silk": {
		"IRI   /   My sister wore that strap right through, carrying my whistle to school.": "res://voice/records/silk_01.ogg",
		"IRI   /   I’d sew it up on the school steps. She’d sit so still, holding the ends together.": "res://voice/records/silk_02.ogg",
		"IRI   /   I asked why she took the long way. She said, ‘You only sing when we’re walking.’": "res://voice/records/silk_03.ogg",
	},
	"whistle": {
		"IRI   /   My sister and I had a song for the walk home. We never played it the same way twice.": "res://voice/records/whistle_01.ogg",
		"IRI   /   I used to stop outside our door so we could finish the last line.": "res://voice/records/whistle_02.ogg",
	},
	"cochlea": {
		"IRI   /   I slowed the tape right down. Listen in the gaps.": "res://voice/records/cochlea_01.ogg",
	},
	"loom": {
		"IRI  /  Field note 81. Each time she breathes in, a thousand little suns rise.": "res://voice/records/loom_01.ogg",
		"IRI  /  I left my recorder in a fold of her ear. Listen for the little one beneath the bass.": "res://voice/records/loom_02.ogg",
		"IRI  /  Seven nights. Always the same intervals. I plotted them against the migration charts.": "res://voice/records/loom_03.ogg",
		"IRI  /  Every place they used to meet is under water now.": "res://voice/records/loom_04.ogg",
		"IRI  /  She kept the exact pitch of her mother's voice. Even after all these years.": "res://voice/records/loom_05.ogg",
		"IRI  /  I'm going down to the floodline. Sound travels farther there.": "res://voice/records/loom_06.ogg",
		"IRI   /   Field biologist. Day 43. I climbed down from the leaves and found a sky inside her.": "res://voice/records/loom_07.ogg",
		"IRI   /   I recorded the song here. It’s a lullaby. But why would it move the stars?": "res://voice/records/loom_08.ogg",
		"IRI   /   Hear the low notes? Those belong to the adults. She’s singing both halves of a duet.": "res://voice/records/loom_09.ogg",
		"IRI   /   There! An answer from below the floodline. Follow the sound into the water.": "res://voice/records/loom_10.ogg",
	},
	# Four field recordings also appear on the longer Loom route.
	"clock": {
		"IRI   /   Two clocks, one on either side of her spine. Neither keeps the time.": "res://voice/records/clock_01.ogg",
		"IRI   /   Each tooth is worn smooth where a hand would rest. Who stood here before us?": "res://voice/records/clock_02.ogg",
		"IRI   /   Seven nights. Always the same intervals. I plotted them against the migration charts.": "res://voice/records/loom_03.ogg",
		"IRI   /   Every place they used to meet is under water now.": "res://voice/records/loom_04.ogg",
		"IRI   /   She kept the exact pitch of her mother’s voice. Even after all these years.": "res://voice/records/loom_05.ogg",
		"IRI   /   I’m going down to the floodline. Sound travels farther there.": "res://voice/records/loom_06.ogg",
		"IRI   /   When I pulled the chain, the other clock moved. I couldn’t go any further alone.": "res://voice/records/clock_07.ogg",
		"IRI   /   Those pauses between notes… they’re distances. There’s an answer below the floodline.": "res://voice/records/clock_08.ogg",
	},
	"eclipse": {
		"IRI   /   I used to count the stars with her. She always counted one more.": "res://voice/records/eclipse_01.ogg",
		"IRI   /   A light in every window.": "res://voice/records/eclipse_02.ogg",
	},
	"highstreet": {
		"IRI   /   The librarians used to lend out the rooftop. On clear nights they lent us the sky.": "res://voice/records/highstreet_01.ogg",
		"IRI   /   They put every fruit tree on one raft. The fish came of their own accord.": "res://voice/records/highstreet_02.ogg",
		"IRI   /   My sister pinned our washing to the rigging. Nobody had clean shirts the day it rained.": "res://voice/records/highstreet_03.ogg",
	},
	"tide": {
		"IRI  /  Years ago I took the last skiff to find your family. Today they answered.": "res://voice/records/tide_01.ogg",
		"IRI  /  The migration barrier shut behind me. I can’t come back. We’re all trapped over here.": "res://voice/records/tide_02.ogg",
	},
	"lowstreet": {
		"IRI   /   I thought the tide would take the chalk off the walls.": "res://voice/records/lowstreet_01.ogg",
		"IRI   /   We learnt to turn here. A broken window cost us a whole summer of sweeping.": "res://voice/records/lowstreet_02.ogg",
		"IRI   /   She drew me taller. She said I’d grow into it.": "res://voice/records/lowstreet_03.ogg",
	},
	"berth": {
		"IRI   /   That little one… she still sleeps under your fin.": "res://voice/records/berth_01.ogg",
		"IRI   /   I found your family.   [ The lock falls shut behind her. ]": "res://voice/records/berth_02.ogg",
	},
	"resonance": {
		"IRI   /   That second sound was my own heart. For nine minutes, she slowed hers to match it.": "res://voice/records/resonance_01.ogg",
		"IRI   /   I fell asleep here once. Listen closely. Can you hear two beats?": "res://voice/records/resonance_02.ogg",
		"IRI   /   I can hear her again. Come up to the light.": "res://voice/records/resonance_03.ogg",
	},
	"helm": {
		"IRI   /   I can hear you. You’re up on her shoulder. Can you see the light over the inlet?": "res://voice/records/helm_01.ogg",
		"IRI   /   Turn her towards the sunrise for me. I’d like to see where she’s looking.": "res://voice/records/helm_02.ogg",
		"IRI   /   Wait…": "res://voice/records/helm_03.ogg",
	},
	"wake": {
		"IRI    /    If you can hear me, keep her facing the sunrise. We’re on the other side.": "res://voice/records/wake_01.ogg",
		"IRI    /    There’s one last thing. She won’t cross alone. Will you sing with her?": "res://voice/records/wake_02.ogg",
		"IRI    /    I used to count the seconds between her calls.": "res://voice/records/wake_03.ogg",
		"IRI    /    For the first year I called back every time.": "res://voice/records/wake_04.ogg",
		"IRI    /    Then one morning I heard two answers.": "res://voice/records/wake_05.ogg",
		"IRI    /    She’d taught the little ones my name.": "res://voice/records/wake_06.ogg",
		"IRI    /    Look at her now.": "res://voice/records/wake_07.ogg",
	},
	# Legacy saves use the same performance as Wake.
	"horizon": {
		"IRI    /    If you can hear me, keep her facing the sunrise. We’re on the other side.": "res://voice/records/wake_01.ogg",
		"IRI    /    There’s one last thing. She won’t cross alone. Will you sing with her?": "res://voice/records/wake_02.ogg",
		"IRI    /    I used to count the seconds between her calls.": "res://voice/records/wake_03.ogg",
		"IRI    /    For the first year I called back every time.": "res://voice/records/wake_04.ogg",
		"IRI    /    Then one morning I heard two answers.": "res://voice/records/wake_05.ogg",
		"IRI    /    She’d taught the little ones my name.": "res://voice/records/wake_06.ogg",
		"IRI    /    Look at her now.": "res://voice/records/wake_07.ogg",
	},
}
