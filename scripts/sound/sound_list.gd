extends RefCounted
## Every sound in the game, by group, with what it's for: the WAVs written out by tools/export_sounds.gd (checked by
## tools/check_sounds.py against EXPECT). A sound is found by its name alone (Ambience.make,
## or Music's tune), so a recording can take a made-in-code sound's place later without
## anything else changing. A new sound goes in a group here (the test says if one's missing).

const Captions = preload("res://scripts/rules/captions.gd")
const Cues = preload("res://scripts/sound/cues.gd")
const KitSounds = preload("res://scripts/sound/kit_sounds.gd")
const OpeningSounds = preload("res://scripts/sound/opening_sounds.gd")
const CardSounds = preload("res://scripts/sound/card_sounds.gd")
const NightSounds = preload("res://scripts/sound/night_sounds.gd")
const TvSounds = preload("res://scripts/sound/tv_sounds.gd")
const VoiceSounds = preload("res://scripts/sound/voice_sounds.gd")
const Tunes = preload("res://scripts/sound/tunes.gd")

## The groups, in order: [title, what they are, the bus they'd play on, names].
const GROUPS := [
	["The street", "Going by on the overpass and the road, now and then (more when it's busy).", "Ambience",
		["car", "truck", "scooter", "subway"]],
	["The tent's loops", "Always there under the night, each faded up and down to match the weather, the hour and the counter.", "Ambience",
		["hum", "drizzle", "rain", "runoff", "wind", "hush", "simmer", "sizzle", "murmur", "cicadas"]],
	["In the tent", "What happens at the counter (the cue table's night events, SoundCues.EVENTS).", "Ambience",
		["clink", "pour", "scrape", "cash", "meow"]],
	["The busier night", "Footsteps, umbrellas, the tarp, passers-by; chopsticks, the ladle, a pan; the cat's purr and chirp; closing up (the cue table's night events, and the tent's own).", "Ambience",
		["steps", "umbrella", "tarp_flap", "passersby", "chopsticks", "ladle", "pan", "purr", "chirp", "stools_stacked", "tarp_down"]],
	["The TV's stings", "Under the TV captions, the reactions and the PD's cards (the Effects slider).", "Effects",
		["dun", "siren", "thunder", "sad", "boing", "ding", "sparkle", "whoosh", "pop", "nyang"]],
	["The TV pops", "Each caption's and reaction's own sting, made in K-TV's way (the Effects slider).", "Effects",
		["tv_bustle", "tv_cricket", "tv_bell", "tv_curious", "tv_shutter_down", "tv_piano", "tv_heartbeat", "tv_tiptoe",
		"tv_kaching", "tv_levelup", "tv_mic", "tv_fanfare", "tv_handbell", "tv_fanfare_big", "tv_munch", "tv_coins",
		"tv_claps", "tv_owl", "tv_lonely", "tv_cheers", "tv_cap", "tv_slaps", "tv_titanic", "tv_tick", "tv_bleep",
		"tv_dugeun", "tv_harp", "tv_caw", "tv_thwack", "tv_trombone"]],
	["The desk", "The PD's buttons, and a card slapped down.", "Effects", ["click", "card_slap"]],
	["The screens", "The 3am screens (the ratings, the ladder, the diary, the posts and comments), the desk's ratings line, pins, write-ins and the edit (the Effects slider).", "Effects",
		["screen_rung_up", "screen_drumroll", "screen_reveal", "screen_bump", "screen_peak", "screen_page", "screen_stamp", "screen_shutter",
		"screen_post", "screen_comment", "screen_tape", "screen_clock", "screen_pin", "screen_refused"]],
	["The PD's cards", "Each card's own sound in the scene as it's played (its \"sound\" in rules/plants.gd), besides its caption's sting; the sponsor's card, that sponsor's jingle.", "Ambience",
		["card_phone", "card_phone_answer", "card_text", "card_text_from", "card_regular_in", "card_rain", "card_first_snow", "card_wild_weather", "card_power_goes",
		"card_noraebang", "card_noraebang_2", "card_noraebang_3", "card_breaking_news", "card_ex_walks_past", "card_chaebol", "card_joseon", "card_gossip", "card_quiz", "card_hidden_camera",
		"card_penalty", "card_blind_date", "card_mission", "card_round_on", "card_small_world", "card_cue_card", "card_interview", "card_power_back",
		"sponsor_haejang_hero", "sponsor_glow_up", "sponsor_kkul_ginseng", "sponsor_banjjak", "sponsor_dalbit_taxi"]],
	["Opening the bar", "Under the loading screen: the tent going up (a new bar), or opening again (a saved one); and the crew's captions.", "Ambience",
		["open_tarp", "open_unzip", "open_poles", "open_stools", "open_generator", "open_bulb", "open_gas", "open_pour", "open_boil", "open_neon",
		"crew_shutter", "crew_typing"]],
	["The show's theme", "The show's own fanfare, the same every night: under the series opener and \"Previously on…\"'s title card; its bumper in and out of the 3am screens.", "Effects",
		["theme", "bumper"]],
	["Music", "Under the night, now and then; and the tunes that come in over it, handing back after (the Music slider).", "Music",
		["arirang", "happy_birthday", "can_can", "mountain_king", "canon", "mars", "saeya_saeya", "bumblebee", "nocturne", "lullaby", "spring", "danse_macabre", "william_tell", "doraji", "fate", "fur_elise", "nachtmusik", "bridal_chorus", "turkish_march", "miryang_arirang", "jindo_arirang", "ganggangsullae"]],
	["Voices", "The babble each line's said in: a syllable for each vowel, played faster or slower to each person's pitch (rules/voices.gd; the Voices slider).", "Voices",
		["voice_a", "voice_e", "voice_i", "voice_o", "voice_u", "voice_eo", "voice_eu"]],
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
	"drizzle": "Drizzle on the tarp: light taps, each ringing a little on the stretched plastic, and a fine hiss.",
	"rain": "A downpour drumming on the tarp: dense thumps with the tarp's low boom, a heavy wash under them.",
	"runoff": "The rain running off the tarp's edge onto the pavement: a trickle, splashing and bubbling (in the rain, and a little in drizzle).",
	"wind": "Wind gusting round the tent, whistling at the top of each gust.",
	"hush": "Snow's hush: a soft, airy stillness (in the snow, with everything else muffled).",
	"steps": "Footsteps on the pavement: someone walking up to the tent, or off.",
	"umbrella": "An umbrella shaken off at the tarp's edge, the drops flung off (someone arriving in the wet).",
	"tarp_flap": "The tarp catching the wind: a snap and its flutter (now and then, when it's windy or raining).",
	"passersby": "Two people going by on the pavement, talking (now and then while the bar's open, more when it's busy).",
	"chopsticks": "Metal chopsticks picked up and tapped together (a dish served, now and then).",
	"ladle": "The ladle in the odeng pot: a dip, the broth's slosh and a clank on the rim (an order, now and then).",
	"pan": "A pan set down on the gas ring.",
	"purr": "The cat purring, breathing in and out.",
	"chirp": "The cat's chirp: a quick trill up.",
	"stools_stacked": "Closing up at 3am: plastic stools stacked, three of them.",
	"tarp_down": "Closing up at 3am: the tarp pulled down, its rustle and a last flap.",
	"simmer": "The odeng pot simmering on the stove.",
	"sizzle": "The griddle sizzling while something's cooking.",
	"murmur": "The counter's murmur of talk, louder the more are in.",
	"cicadas": "Cicadas on a muggy summer night: two, pulsing, swelling and easing but never gone quiet.",
	"clink": "Glasses clinking (lower: a bowl set down).",
	"pour": "A drink poured into a glass.",
	"scrape": "A plastic stool pulled up, or pushed back.",
	"cash": "The cash tin, when someone pays.",
	"meow": "The cat.",
	"screen_rung_up": "Up a rung: the brass climbing, drums, a crash on the top.",
	"screen_drumroll": "A snare roll swelling: the ratings coming.",
	"screen_reveal": "The reveal: a cymbal crash and a bright brass chord.",
	"screen_bump": "A rising blip: the minute ratings ticking up.",
	"screen_peak": "A bright chime, three notes up: the night's peak so far.",
	"screen_page": "A diary page turning.",
	"screen_stamp": "A rubber stamp thunked down on the page.",
	"screen_shutter": "A camera's click.",
	"screen_post": "A made-up app's two-note notification blip.",
	"screen_comment": "A soft tick, a comment scrolling in.",
	"screen_tape": "A tape deck's key and the transport's clunk.",
	"screen_clock": "A clock ticking: tick-tock, tick-tock.",
	"screen_pin": "A pin's click.",
	"screen_refused": "A dull bup-bup, down: not that.",
	"dun": "Dun dun DUN, a shock, as K-TV does it: an orchestra hit, brass and strings stabbing down over timpani, the last with a cymbal crash.",
	"siren": "A cartoon emergency (ppippo ppippo): two tones, high and low, warbling like a spinning light.",
	"thunder": "A crack and a long rumble rolling away.",
	"sad": "A soft, falling aww.",
	"boing": "띠용 (ttiyong): a doorstop spring twanged, rising and wobbling, for a laugh.",
	"ding": "The right answer (ding-dong-daeng): three bright notes rising on a xylophone.",
	"sparkle": "A twinkle (banjjak): a celesta running up, a shimmer of chimes ringing on.",
	"whoosh": "A swish across the screen: air rising and falling, a swoop under it.",
	"pop": "A bubbly cartoon blip (ppyong) shooting up, with a mouth-pop on the front.",
	"nyang": "A cartoon cat's nya-ang!, up and down, bright.",
	"click": "A soft tick for every button.",
	"open_tarp": "The tarp unrolled, flapping, and snapping taut.",
	"open_unzip": "The tarp's door unzipped (opening up again).",
	"open_poles": "The metal poles clanking as they go up.",
	"open_stools": "The plastic stools set out, one by one.",
	"open_generator": "The generator: the cord pulled twice, a cough, and it chugs into life.",
	"open_bulb": "A bulb clicking on: a tink and its buzz (one for each bulb).",
	"open_gas": "The gas ring: click, click, whoomp.",
	"open_pour": "Broth poured into the odeng pot.",
	"open_boil": "The pot coming to the boil.",
	"open_neon": "The sign's neon flickering on and buzzing.",
	"crew_shutter": "A camera's shutter: the casting photos (\"Casting the owner…\").",
	"crew_typing": "The subtitle team typing.",
	"theme": "The show's theme: an original fanfare, brass and drums, about six seconds.",
	"bumper": "The theme's bumper: its last flourish, two seconds.",
	"card_slap": "A PD's card slapped down on the desk.",
	"card_phone": "One ring of a phone buzzing on the counter, a made-up ringtone through its speaker: it rings again every couple of seconds until their line picks it up (or rings out after eight).",
	"card_phone_answer": "The phone picked up at last: the clack of it answered, the ringing cut off.",
	"card_text": "A text: a double buzz on the table and a made-up chime.",
	"card_text_from": "A text from someone: the double buzz and a different chime.",
	"card_regular_in": "Ringing a regular: the keys dialled, the ringback's long tones, answered.",
	"card_rain": "Making it rain: a gust, and the first heavy drops on the tarp.",
	"card_first_snow": "The first snow: a soft, slow chime and the street hushing.",
	"card_wild_weather": "Wild weather: a thunder crack and its roll, the tarp snapping, the sign rattling.",
	"card_power_goes": "The power going: the breaker's clunk and the hum dying away.",
	"card_noraebang": "The noraebang's door across the street opening: Doraji taryeong's first two lines (traditional), sung tipsy and off-key over a cheap backing, then the door swinging shut.",
	"card_noraebang_2": "The noraebang's door opening again, louder: the song's next two lines.",
	"card_noraebang_3": "The noraebang's door again, loudest: the eheyo refrain, the machine's score fanfare and a cheer.",
	"card_breaking_news": "Breaking news: a made-up bulletin's dum-de-dum (timpani, a brass stab), a teletype ticking, on a TV.",
	"card_ex_walks_past": "The ex walking past: one heavy piano chord and a heartbeat, time slowing.",
	"card_chaebol": "The chaebol: a big car's deep horn down the street, its engine pulling up, the door's thunk.",
	"card_joseon": "Joseon: a gayageum's sweep and a gong.",
	"card_gossip": "Gossip: a gasp, then whispers.",
	"card_quiz": "The quiz: a ding-dong and a clock ticking.",
	"card_hidden_camera": "The hidden camera: sneaky pizzicato, tiptoeing.",
	"card_penalty": "The penalty: a gong and a forehead flick's ttak!",
	"card_blind_date": "The blind date: a heartbeat's flutter and a harp running up.",
	"card_mission": "The mission: a made-up spy riff on a twangy string.",
	"card_round_on": "The round's on them: bottles set down along the counter, their caps popping.",
	"card_small_world": "Small world: a bright double ding.",
	"card_cue_card": "The cue card: flicked, and a marker squeaking across it.",
	"card_interview": "The interview: the tent falling away, the camera's beep.",
	"card_power_back": "The power back on: the drinks fridge shuddering into life (with the bulbs' tink).",
	"sponsor_haejang_hero": "Haejang Hero's made-up jingle (the hangover drink): a bright brass run.",
	"sponsor_glow_up": "Glow Up Mist's made-up jingle (the face mist): a high shimmer.",
	"sponsor_kkul_ginseng": "Kkul Ginseng Sticks' made-up jingle: a sturdy plucked tune.",
	"sponsor_banjjak": "Banjjak 9's made-up jingle (the phone): a sparkle.",
	"sponsor_dalbit_taxi": "Dalbit Taxi's made-up jingle (the taxi app): a brass chord.",
	"tv_bustle": "The after-work rush: a crowd's bustle swelling.",
	"tv_cricket": "The variety show's silence: one cricket.",
	"tv_bell": "A boxing bell: ding-ding!",
	"tv_curious": "A curious \"oh?\": two plucks, the second up.",
	"tv_shutter_down": "A metal shutter rattling down, and its clang.",
	"tv_piano": "Dawn: one slow piano note.",
	"tv_heartbeat": "A heartbeat: thump-thump, twice.",
	"tv_tiptoe": "Sneaking off: tiptoeing pizzicato.",
	"tv_kaching": "A till's ka-ching.",
	"tv_levelup": "Getting friendlier: a level-up chime.",
	"tv_mic": "A spoon for a mic: feedback's squeal, then a tambourine.",
	"tv_fanfare": "Hwaiting!: a short brass fanfare.",
	"tv_handbell": "Last orders: a handbell.",
	"tv_fanfare_big": "The founding regulars, and the season's page after a finale: a bigger fanfare, with drums.",
	"tv_munch": "Munch, munch, munch.",
	"tv_coins": "A big spender: coins pouring out.",
	"tv_claps": "Claps, on the beat (369).",
	"tv_owl": "A late guest: an owl's hoo-hoo.",
	"tv_lonely": "Drinking alone: one lonely pluck.",
	"tv_cheers": "Cheers!: glasses clinking and a bright ding.",
	"tv_cap": "Another round: a bottle cap popping off, and the fizz.",
	"tv_slaps": "The apartment game: hands slapping as they stack.",
	"tv_titanic": "The Titanic game: a glug, and a ship's horn sinking.",
	"tv_tick": "Nunchi: tense ticking, getting quicker.",
	"tv_bleep": "삐—: the show's bleep over a sworn word, the 1 kHz tone.",
	"tv_dugeun": "두근두근 (dugeun dugeun, a heart racing): a heartbeat, for a sweet moment.",
	"tv_harp": "A warm harp's sweep.",
	"tv_caw": "An awkward silence: the crow's caw (까악 까악, kkaak kkaak).",
	"tv_thwack": "A roast: a punch's thwack.",
	"tv_trombone": "The sad trombone: wah, wah, wah, waaah.",
	"arirang": "Arirang, the folk song, on a plucked string over a drone (twice through, about two minutes).",
	"happy_birthday": "Happy Birthday (1893, in the public domain) on a toy piano over an oom-pah-pah, over the night's music: a round for a birthday.",
	"can_can": "The Can-can (Offenbach, 1858) on brass over a galloping bass, over the night's music: the cat's theft.",
	"mountain_king": "In the Hall of the Mountain King (Grieg, 1875) on sneaky pizzicato, over the night's music: the hidden-camera prank.",
	"canon": "Pachelbel's Canon in D (about 1680 to 1706) on strings, a second violin following the first as a round: for the PD's desk, coming next.",
	"mars": "Mars, the Bringer of War (Holst's The Planets, 1914 to 1916), its five-beat drumming on G under the low horns' theme climbing to the D-flat clash: for the PD's desk, coming next.",
	"saeya_saeya": "Saeya saeya, the Blue Bird folk song (1894), on a bamboo flute over a plucked zither: for the PD's desk, coming next.",
	"bumblebee": "Flight of the Bumblebee (Rimsky-Korsakov, 1900), buzzing sixteenths on a fiddle: for the PD's desk, coming next.",
	"nocturne": "Chopin's Nocturne in E-flat, Op. 9 No. 2 (1830 to 1832), on a soft piano over rocking broken chords: for the PD's desk, coming next.",
	"lullaby": "Brahms' Lullaby (1868), on a music box over a plucked harp: for the PD's desk, coming next.",
	"spring": "Spring, from Vivaldi's The Four Seasons (1725), on violins over a plucked continuo, its first phrase echoed softly: for the PD's desk, coming next.",
	"danse_macabre": "Danse macabre (Saint-Saëns, 1874): midnight on a harp, Death tuning his fiddle to the tritone, then the waltz on a dry fiddle over plucked strings: for the PD's desk, coming next.",
	"william_tell": "The William Tell overture's finale (Rossini, 1829): the trumpet call, the galloping, then the galop on brass over a galloping bass: for the PD's desk, coming next.",
	"doraji": "Doraji taryeong, the bellflower folk song (traditional), on a plucked gayageum with a soft flute over a low drone: for the PD's desk, coming next.",
	"fate": "Beethoven's Fifth, its opening da-da-da-DUM on the strings with timpani: for the PD's desk (shock).",
	"fur_elise": "Für Elise on a soft piano: for the PD's desk (wistful).",
	"nachtmusik": "Eine kleine Nachtmusik's opening on bright strings: for the PD's desk (posh).",
	"bridal_chorus": "The Bridal Chorus, \"Here comes the bride\", on a soft organ over strings: for the PD's desk (romance).",
	"turkish_march": "Mozart's Turkish March on a bright pluck over an oom-pah bass: for the PD's desk (comic).",
	"miryang_arirang": "Miryang Arirang (traditional) on a plucked gayageum over the janggu: for the PD's desk (cheeky).",
	"jindo_arirang": "Jindo Arirang's refrain (traditional) on a bamboo flute and gayageum, twice through: for the PD's desk (sing-along).",
	"ganggangsullae": "Ganggang-sullae (traditional), the chorus answering the flute's calls, twice round and faster: for the PD's desk (together).",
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
	"voice_a": "The babble's \"a\" syllable (as in \"father\").",
	"voice_e": "The babble's \"e\" syllable (as in \"bed\").",
	"voice_i": "The babble's \"i\" syllable (as in \"see\").",
	"voice_o": "The babble's \"o\" syllable (as in \"go\").",
	"voice_u": "The babble's \"u\" syllable (as in \"food\").",
	"voice_eo": "The babble's \"eo\" syllable (Korean's \"eo\", as in \"sun\").",
	"voice_eu": "The babble's \"eu\" syllable (Korean's \"eu\", as in \"book\" with lips spread).",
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


## The sound made from its recipe now, never its file (tools/export_sounds.gd writes the files
## from these; test_sound_files.gd checks the files against them).
static func make_fresh(sound: String) -> AudioStreamWAV:
	if sound == "arirang":
		return Music.make_tune()
	if Tunes.TUNES.has(sound):
		return Tunes.make(sound)
	return Ambience.make(sound)


## The sound as the game plays it: its pre-rendered file, or made (Music's tunes, once).
static func make(sound: String) -> AudioStreamWAV:
	if sound == "arirang":
		return Music.tune()
	if Tunes.TUNES.has(sound):
		return Music.tune_called(sound)
	return Ambience.made(sound)


## How loud it plays in the night (dB): its level in the tables.
static func level(sound: String) -> float:
	if sound == "arirang":
		return MUSIC_LEVEL
	if Tunes.TUNES.has(sound):
		return float(Tunes.TUNES[sound]["level"])
	for table in [Ambience.LOOPS, Ambience.SOUNDS, Ambience.STINGS, KitSounds.SOUNDS, OpeningSounds.SOUNDS, CardSounds.SOUNDS, NightSounds.SOUNDS, VoiceSounds.SOUNDS]:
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
	var songs := PackedStringArray()
	for key in Cues.SONGS:
		if str(Cues.SONGS[key]["tune"]) == sound:
			songs.append(str(Cues.SONGS[key].get("why", key)))
	if not songs.is_empty():
		said.append("songs as reactions: " + ", ".join(songs))
	if Cues.SCREENS.has(sound):
		said.append("the screens: " + str(Cues.SCREENS[sound]))
	if Cues.SOUNDBOARD.has(sound):
		said.append("the PD's soundboard (효과음)")
	return said


## What it is in words, what plays it, how it plays.
static func about(sound: String) -> String:
	var lines := [str(ABOUT.get(sound, sound))]
	var users := used_by(sound)
	if not users.is_empty():
		lines.append("Heard for " + "; ".join(users) + ".")
	if Tunes.TUNES.has(sound):
		lines.append("Its mood: %s." % Tunes.TUNES[sound]["mood"])
	var group := group_of(sound)
	if not group.is_empty():
		lines.append("%s (%s slider, %.0fdB%s)." % [group[0], group[2], level(sound), ", a loop" if is_loop(sound) else ""])
	return "\n".join(lines)


## What a sound should measure as a WAV (tools/check_sounds.py): the kit's try-outs their
## own (KitSounds.EXPECT); every loop joins up with no gap; everything is heard and not
## clipped.
static func expect(sound: String) -> Dictionary:
	var wanted: Dictionary = KitSounds.EXPECT.get(sound, OpeningSounds.EXPECT.get(sound, CardSounds.EXPECT.get(sound, TvSounds.EXPECT.get(sound, NightSounds.EXPECT.get(sound, VoiceSounds.EXPECT.get(sound, Tunes.EXPECT.get(sound, {}))))))).duplicate(true)
	if is_loop(sound):
		wanted["loop"] = true
		wanted["no_gaps"] = sound != "murmur"  # (talk has its pauses)
	return wanted
