extends RefCounted
## Every sound in the game, by group, with what it's for: the Sound test's list (Options →
## Sound test, ui/sound_test.gd) and the WAVs written out by tools/export_sounds.gd (checked by
## tools/check_sounds.py against EXPECT). A sound is found by its name alone (Ambience.make,
## or Music's tune), so a recording can take a made-in-code sound's place later without
## anything else changing. A new sound goes in a group here (the test says if one's missing).

const Captions = preload("res://scripts/rules/captions.gd")
const Cues = preload("res://scripts/sound/cues.gd")
const KitSounds = preload("res://scripts/sound/kit_sounds.gd")

## The groups, in the Sound test's order: [title, what they are, the bus they'd play on, names].
const GROUPS := [
	["The street", "Going by on the overpass and the road, now and then (more when it's busy).", "Ambience",
		["car", "truck", "scooter", "subway"]],
	["The tent's loops", "Always there under the night, each faded up and down to match the weather, the hour and the counter.", "Ambience",
		["hum", "drizzle", "rain", "wind", "simmer", "sizzle", "murmur", "cicadas"]],
	["In the tent", "What happens at the counter (the cue table's night events, SoundCues.EVENTS).", "Ambience",
		["clink", "pour", "scrape", "cash", "meow"]],
	["The TV's stings", "Under the TV captions, the reactions and the PD's cards (the Effects slider).", "Effects",
		["dun", "siren", "thunder", "sad", "boing", "ding", "sparkle", "whoosh", "pop", "nyang"]],
	["The desk", "The PD's buttons.", "Effects", ["click"]],
	["Music", "Under the night, now and then (the Music slider).", "Music", ["arirang"]],
	["The kit (try-outs)", "One of each of the kit's building blocks (sound/synth.gd), the start of the sounds still to come: not in a night yet.", "Effects",
		["kit_pluck", "kit_chime", "kit_gong", "kit_oh", "kit_gasp", "kit_caw", "kit_whisper", "kit_shutter", "kit_tarp",
		"kit_buzz", "kit_jingle", "kit_jingle_phone", "kit_jingle_tv", "kit_jingle_street", "kit_jingle_tent"]],
]

## What each sound is.
const ABOUT := {
	"car": "A car going by on the overpass.",
	"truck": "A truck going by: deeper, slower, longer.",
	"scooter": "A delivery scooter buzzing past.",
	"subway": "The subway rumbling under the street (not after the last train, at 1am).",
	"hum": "The city's hum, under everything.",
	"drizzle": "Drizzle pattering on the tarp.",
	"rain": "Rain drumming on the tarp.",
	"wind": "Wind gusting round the tent.",
	"simmer": "The odeng pot simmering on the stove.",
	"sizzle": "The griddle sizzling while something's cooking.",
	"murmur": "The counter's murmur of talk, louder the more are in.",
	"cicadas": "Cicadas on a summer night.",
	"clink": "Glasses clinking (lower: a bowl set down).",
	"pour": "A drink poured into a glass.",
	"scrape": "A plastic stool pulled up, or pushed back.",
	"cash": "The cash tin, when someone pays.",
	"meow": "The cat.",
	"dun": "Dun dun DUN: a shock.",
	"siren": "A two-tone wail: an emergency.",
	"thunder": "A crack and a long rumble rolling away.",
	"sad": "A soft, falling aww.",
	"boing": "A cartoon spring, for a laugh.",
	"ding": "A game-show ding-dong.",
	"sparkle": "Twinkling notes running up.",
	"whoosh": "A swoosh across the screen.",
	"pop": "A bubbly cartoon pop.",
	"nyang": "A cartoon nyang!, short and bright.",
	"click": "A soft tick for every button.",
	"arirang": "Arirang, the folk song, on a plucked string over a drone (twice through, about two minutes).",
	"kit_pluck": "A plucked string (Karplus-Strong): a gayageum's falling run, ringing in the tent.",
	"kit_chime": "Bells (FM): a quiz's ding-dong, two chimes falling a third.",
	"kit_gong": "Bells (FM), clangy and low: a gong.",
	"kit_oh": "A voice's vowels (formants): a surprised oh?, rising.",
	"kit_gasp": "A voice, all breath: a gasp.",
	"kit_caw": "A voice, high and harsh: a crow's caw from across the street (까악 까악, kkaak kkaak).",
	"kit_whisper": "A voice, whispered: syllables of breath through changing vowels.",
	"kit_shutter": "Noise, shaped: a camera's shutter, two clicks.",
	"kit_tarp": "Noise, shaped: the tarp snapping taut, and a thump.",
	"kit_buzz": "A buzzing motor: a phone vibrating on the counter, 200Hz in two 0.4s pulses.",
	"kit_jingle": "The sequencer: a made-up little jingle on bells, dry.",
	"kit_jingle_phone": "The jingle through a phone's little speaker.",
	"kit_jingle_tv": "The jingle on a TV in a small room.",
	"kit_jingle_street": "The jingle from across the street.",
	"kit_jingle_tent": "The jingle in the tent.",
}

const MUSIC_LEVEL := -8.0


## Every sound's name, in the list's order.
static func all() -> Array:
	var names := []
	for group in GROUPS:
		names.append_array(group[3])
	return names


static func group_of(sound: String) -> Array:
	for group in GROUPS:
		if (group[3] as Array).has(sound):
			return group
	return []


## The sound, made (or Music's tune, made once).
static func make(sound: String) -> AudioStreamWAV:
	if sound == "arirang":
		return Music.tune()
	return Ambience.make(sound)


## How loud it plays in the night (dB): its level in the tables.
static func level(sound: String) -> float:
	if sound == "arirang":
		return MUSIC_LEVEL
	for table in [Ambience.LOOPS, Ambience.SOUNDS, Ambience.STINGS, KitSounds.SOUNDS]:
		if table.has(sound):
			return float(table[sound])
	return -12.0


static func is_loop(sound: String) -> bool:
	return Ambience.LOOPS.has(sound)


## What plays it in a night: the TV captions, reactions and PD cards whose sting it is, and
## the night events it's heard at (from the cue table, so it's never out of date).
static func used_by(sound: String) -> PackedStringArray:
	var users := PackedStringArray()
	var cards := PackedStringArray()
	for kind in Captions.CAPTIONS:
		if Cues.for_caption(str(kind)) == sound:
			if str(kind).begins_with("plant_"):
				cards.append(str(kind).trim_prefix("plant_").replace("_", " "))
			else:
				users.append(str(kind).replace("_", " "))
	var said := PackedStringArray()
	if not users.is_empty():
		said.append("captions: " + ", ".join(users))
	if not cards.is_empty():
		said.append("PD cards: " + ", ".join(cards))
	var reactions := PackedStringArray()
	for mood in Captions.REACTIONS:
		if Cues.for_reaction(str(mood)) == sound:
			reactions.append(str(mood))
	if not reactions.is_empty():
		said.append("reactions: " + ", ".join(reactions))
	var events := PackedStringArray()
	for kind in Cues.EVENTS:
		for each in Cues.EVENTS[kind]:
			var event := str(kind).replace("_", " ")
			if str(each["sound"]) == sound and not events.has(event):
				events.append(event)
	if not events.is_empty():
		said.append("night events: " + ", ".join(events))
	return said


## Its hover in the Sound test: what it is, what plays it, how it plays.
static func about(sound: String) -> String:
	var lines := [str(ABOUT.get(sound, sound))]
	var users := used_by(sound)
	if not users.is_empty():
		lines.append("Heard for " + "; ".join(users) + ".")
	var group := group_of(sound)
	if not group.is_empty():
		lines.append("%s (%s slider, %.0fdB%s)." % [group[0], group[2], level(sound), ", a loop" if is_loop(sound) else ""])
	return "\n".join(lines)


## What a sound should measure as a WAV (tools/check_sounds.py): the kit's try-outs their
## own (KitSounds.EXPECT); every loop joins up with no gap; everything is heard and not
## clipped.
static func expect(sound: String) -> Dictionary:
	var wanted: Dictionary = KitSounds.EXPECT.get(sound, {}).duplicate(true)
	if is_loop(sound):
		wanted["loop"] = true
		wanted["no_gaps"] = not ["murmur", "cicadas"].has(sound)  # (talk has its pauses; the cicadas' song swells and dies away)
	return wanted
