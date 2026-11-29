extends GdUnitTestSuite
## Tests for scripts/sound/card_sounds.gd (sound step 1b): every PD card its own sound in the
## scene (its "sound" in rules/plants.gd), the sponsor's card its sponsor's jingle, the card
## slapped down on the desk; each measuring as it should; heard when a card's played, logged
## and counted.

const CardSounds = preload("res://scripts/sound/card_sounds.gd")
const Plants = preload("res://scripts/rules/plants.gd")
const SoundList = preload("res://scripts/sound/sound_list.gd")
const Synth = preload("res://scripts/sound/synth.gd")
const Tunes = preload("res://scripts/sound/tunes.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const NightStats = preload("res://scripts/bar/night_stats.gd")


## Every card names a sound that's made, a tent sound in the Sound test (the sponsor's card,
## each sponsor's own jingle); the slap's on the desk's slider, never held up.
func test_every_card_has_its_own_sound() -> void:
	var heard := {}
	for card in Plants.CARDS:
		var sound := SoundCues.card_sound(str(card), "")
		assert_str(sound).override_failure_message("%s has no sound" % card).is_not_empty()
		assert_bool(Ambience.is_tent_sound(sound)).override_failure_message("%s's %s isn't made" % [card, sound]).is_true()
		assert_bool(SoundList.all().has(sound)).is_true()
		heard[sound] = true
	assert_int(heard.size()).is_equal(Plants.CARDS.size())  # (none shares another's)
	for id in Plants.SPONSORS:
		assert_str(SoundCues.card_sound("ppl", str(Plants.SPONSORS[id]["what"]))).is_equal("sponsor_" + str(id))
	assert_str(SoundCues.card_sound("ppl", "something else")).is_equal("sponsor_haejang_hero")
	assert_str(SoundCues.card_sound("no_such_card")).is_equal("")
	assert_bool(Ambience.STINGS.has(CardSounds.DESK)).is_true()
	assert_int(int(SoundCues.MIX[CardSounds.DESK]["rank"])).is_equal(0)


## Each is as long as it should be, heard and not broken, and at its pitch where it has one;
## the same every time.
func test_each_measures_as_it_should() -> void:
	for sound in CardSounds.EXPECT:
		var x := CardSounds.make(sound)
		var span: Array = CardSounds.EXPECT[sound]["seconds"]
		assert_bool(Synth.length_of(x) >= float(span[0]) and Synth.length_of(x) <= float(span[1])).override_failure_message("%s is %.2fs long" % [sound, Synth.length_of(x)]).is_true()
		assert_bool(Synth.peak(x) > 0.05 and is_finite(Synth.peak(x))).override_failure_message("%s is silent or broken" % sound).is_true()
		for each in CardSounds.EXPECT[sound].get("pitch", []):
			var hz := Synth.pitch_of(x, float(each[0]))
			assert_float(hz).override_failure_message("%s at %.2fs: %.1fHz" % [sound, each[0], hz]).is_equal_approx(float(each[1]), float(each[1]) * 0.04)
	for sound in CardSounds.SOUNDS:
		assert_bool(CardSounds.EXPECT.has(sound)).override_failure_message("%s has no EXPECT" % sound).is_true()
	assert_array(CardSounds.make("card_phone")).is_equal(CardSounds.make("card_phone"))


## A card played: slapped down on the desk and its own sound in the scene, both logged and
## counted (heard or not).
func test_a_card_played_is_heard() -> void:
	var was_file = DebugLog._file
	var was_waiting: Array = DebugLog._waiting
	DebugLog._file = null
	DebugLog._waiting = []
	var ambience: Ambience = auto_free(Ambience.new())
	add_child(ambience)
	ambience.event("plant_played", {"card": "phone", "what": ""})
	ambience.event("plant_played", {"card": "ppl", "what": str(Plants.SPONSORS["banjjak"]["what"])})
	await await_millis(400)  # (the card's own sound a moment after the slap)
	var lines: Array = DebugLog._waiting.filter(func(line): return str(line).contains("  Sound: ")).map(func(line): return str(line))
	DebugLog._file = was_file
	DebugLog._waiting = was_waiting
	var played: Dictionary = ambience.counts["played"]
	assert_int(int(played["card_slap"])).is_equal(2)
	assert_int(int(played["card_phone"])).is_equal(1)
	assert_int(int(played["sponsor_banjjak"])).is_equal(1)
	var log_text := "\n".join(PackedStringArray(lines))
	assert_str(log_text).contains("card_slap (the phone card slapped down)").contains("tent: card_phone (the phone card, ring 1) in 0.").contains("tent: sponsor_banjjak (the ppl card)")


## The phone card rings until their line picks it up (a ring every couple of seconds, at
## most eight, then it rings out); the clack when answered, only by whoever it's ringing for.
## Logged and counted, and in the night stats' Sound line.
func test_the_phone_rings_until_answered() -> void:
	assert_bool(CardSounds.rings_again(0)).is_true()
	assert_bool(CardSounds.rings_again(CardSounds.MOST_RINGS - 1)).is_true()
	assert_bool(CardSounds.rings_again(CardSounds.MOST_RINGS)).is_false()
	var was_file = DebugLog._file
	var was_waiting: Array = DebugLog._waiting
	DebugLog._file = null
	DebugLog._waiting = []
	var ambience: Ambience = auto_free(Ambience.new())
	add_child(ambience)
	ambience.event("plant_played", {"card": "phone", "name": "Ji-yoon", "what": ""})
	assert_str(ambience.ringing).is_equal("Ji-yoon")
	ambience.answer_phone("Min-ho")  # (not their phone)
	assert_str(ambience.ringing).is_equal("Ji-yoon")
	await await_millis(300)
	ambience.answer_phone("Ji-yoon")
	assert_str(ambience.ringing).is_equal("")
	await await_millis(int(CardSounds.RING_EVERY * 1000.0) + 300)  # (no second ring once it's answered)
	var lines: Array = DebugLog._waiting.filter(func(line): return str(line).contains("  Sound: ")).map(func(line): return str(line))
	DebugLog._file = was_file
	DebugLog._waiting = was_waiting
	var phone: Dictionary = ambience.counts["phone"]
	assert_int(int(phone["calls"])).is_equal(1)
	assert_int(int(phone["rings"])).is_equal(1)
	assert_int(int(phone["answered"])).is_equal(1)
	assert_int(int(ambience.counts["played"][CardSounds.ANSWER])).is_equal(1)
	assert_str("\n".join(PackedStringArray(lines))).contains("the phone ringing for Ji-yoon, until they answer").contains("Ji-yoon answered the phone")
	var stats := NightStats.new()
	stats.sound = {"played": {}, "phone": {"calls": 2, "rings": 9, "answered": 1, "rang_out": 1}, "noraebang": 1}
	assert_str(stats.sound_text()).contains("the phone: 2 calls, 9 rings, answered 1, rang out 1").contains("the noraebang's door 1")


## The noraebang card: its door across the street opening three times through the moment,
## Doraji's lines one after another, louder each time; each logged and counted.
func test_the_noraebang_gets_louder() -> void:
	var doors: Array = CardSounds.NORAEBANG_DOORS
	assert_int(doors.size()).is_equal(3)
	for k in range(1, doors.size()):
		assert_float(CardSounds.SOUNDS[doors[k][0]]).is_greater(float(CardSounds.SOUNDS[doors[k - 1][0]]))
		assert_float(float(doors[k][1])).is_greater(float(doors[k - 1][1]))
	assert_float(Tunes.beats(CardSounds.song_part(0))).is_equal(12.0)
	assert_float(Tunes.beats(CardSounds.song_part(1))).is_equal(12.0)
	assert_float(Tunes.beats(CardSounds.song_part(2))).is_equal(12.0)
	var ambience: Ambience = auto_free(Ambience.new())
	add_child(ambience)
	ambience.event("plant_played", {"card": "noraebang", "name": "", "what": "an old ballad"})
	assert_int(int(ambience.counts["noraebang"])).is_equal(1)
	for door in doors:
		assert_int(int(ambience.counts["played"][door[0]])).is_equal(1)


## The power card: the hum and sizzle cut dead while it's dark (not faded), the rest carrying
## on; back on, the bulbs and the fridge, the loops fading back up. Logged and counted.
func test_the_power_cut_is_real_silence() -> void:
	assert_float(Ambience.loop_target("hum", 1.0, true)).is_equal(0.0)
	assert_float(Ambience.loop_target("sizzle", 0.8, true)).is_equal(0.0)
	assert_float(Ambience.loop_target("rain", 1.0, true)).is_equal(1.0)  # (the weather doesn't stop)
	assert_float(Ambience.loop_target("hum", 1.0, false)).is_equal(1.0)
	var was_file = DebugLog._file
	var was_waiting: Array = DebugLog._waiting
	DebugLog._file = null
	DebugLog._waiting = []
	var ambience: Ambience = auto_free(Ambience.new())
	add_child(ambience)
	ambience.power_cut(true)
	ambience.power_cut(true)  # (already out: once)
	assert_bool(ambience.power_out).is_true()
	ambience.power_cut(false)
	await await_millis(800)
	var lines: Array = DebugLog._waiting.filter(func(line): return str(line).contains("  Sound: ")).map(func(line): return str(line))
	DebugLog._file = was_file
	DebugLog._waiting = was_waiting
	assert_int(int(ambience.counts["power_cut"])).is_equal(1)
	assert_int(int(ambience.counts["played"]["open_bulb"])).is_equal(2)
	assert_int(int(ambience.counts["played"][CardSounds.POWER_BACK])).is_equal(1)
	var log_text := "\n".join(PackedStringArray(lines))
	assert_str(log_text).contains("the power's out: hum and sizzle cut dead").contains("the power's back").contains("tent: card_power_back (the fridge back on)")
	var stats := NightStats.new()
	stats.sound = {"played": {"open_bulb": 2}, "power_cut": 1}
	assert_str(stats.sound_text()).contains("power cuts in silence 1")
