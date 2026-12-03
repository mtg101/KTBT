extends GdUnitTestSuite
## Tests for scripts/rules/voices.gd, scripts/sound/voice_sounds.gd and scripts/sound/babble.gd
## (voices stage 1, babble): each person's voice from their facts, tonight's mood and drink on
## it, a line's syllables from its words, how loud the camera says, the syllables' sounds, and
## the babble played and counted.

const Voices = preload("res://scripts/rules/voices.gd")
const VoiceSounds = preload("res://scripts/sound/voice_sounds.gd")
const Babble = preload("res://scripts/sound/babble.gd")
const SoundList = preload("res://scripts/sound/sound_list.gd")
const Synth = preload("res://scripts/sound/synth.gd")
const NightStats = preload("res://scripts/bar/night_stats.gd")


## Gender and age set the pitch; the speech style the pace and loudness; their roll a little of
## their own, the same every time.
func test_a_voice_comes_from_who_they_are() -> void:
	var man := Voices.of({"gender": "man", "age": 40}, 0.5)
	var woman := Voices.of({"gender": "woman", "age": 40}, 0.5)
	assert_float(float(woman["pitch"])).is_greater(float(man["pitch"]) * 1.5)
	assert_float(float(man["pitch"])).is_equal_approx(Voices.PITCH["man"], 0.5)  # (a roll of 0.5: their own's in the middle)
	assert_str(str(man["kind"])).is_equal("man 40s")
	# The old lower and slower, the young a little higher.
	var old := Voices.of({"gender": "man", "age": 68}, 0.5)
	assert_float(float(old["pitch"])).is_less(float(man["pitch"]))
	assert_float(float(old["pace"])).is_less(float(man["pace"]))
	assert_float(float(Voices.of({"gender": "woman", "age": 21}, 0.5)["pitch"])).is_greater(float(woman["pitch"]))
	assert_int(Voices.age_of({"age_range": "30s"})).is_equal(30)
	assert_int(Voices.age_of({})).is_equal(0)
	# The speech style: "quick and teasing" quicker, "gruff, few words" slower, loud and soft.
	var quick := Voices.of({"gender": "woman", "age": 40, "speech_style": "quick and teasing"}, 0.5)
	var gruff := Voices.of({"gender": "man", "age": 40, "speech_style": "gruff, few words"}, 0.5)
	assert_float(float(quick["pace"])).is_greater(float(woman["pace"]))
	assert_float(float(gruff["pace"])).is_less(float(man["pace"]))
	assert_str(str(quick["kind"])).contains("quick")
	assert_float(float(Voices.of({"gender": "man", "speech_style": "loud and booming"}, 0.5)["db"])).is_greater(0.0)
	assert_float(float(Voices.of({"gender": "man", "speech_style": "soft-spoken, shy"}, 0.5)["db"])).is_less(0.0)
	# Their own: two people alike in every fact still sound a little different; the same key, the same voice.
	assert_float(float(Voices.of({"gender": "man", "age": 40}, 0.1)["pitch"])).is_not_equal(float(Voices.of({"gender": "man", "age": 40}, 0.9)["pitch"]))
	assert_float(Voices.roll_for("lee-sang-ho-3")).is_equal(Voices.roll_for("lee-sang-ho-3"))
	assert_float(Voices.roll_for("anyone")).is_between(0.0, 1.0)


## Tonight: a nervous or happy mood hurries a voice and lifts it, a sad or tired one slows and
## lowers it; from a second drink each more slows it and makes it wobble, to a point.
func test_tonights_mood_and_drink_change_a_voice() -> void:
	var voice := Voices.of({"gender": "woman", "age": 30}, 0.5)
	var nervous := Voices.tonight(voice, "nervous about tomorrow", 0)
	var worn := Voices.tonight(voice, "worn out", 0)
	assert_float(float(nervous["pace"])).is_greater(float(voice["pace"]))
	assert_float(float(nervous["pitch"])).is_greater(float(voice["pitch"]))
	assert_float(float(worn["pace"])).is_less(float(voice["pace"]))
	assert_float(float(worn["pitch"])).is_less(float(voice["pitch"]))
	assert_dict(Voices.tonight(voice, "", 1)).is_equal(voice)  # (one drink: still themselves)
	var tipsy := Voices.tonight(voice, "", Voices.TIPSY)
	var drunk := Voices.tonight(voice, "", 9)
	assert_float(float(tipsy["wobble"])).is_greater(Voices.WOBBLE)
	assert_float(float(drunk["wobble"])).is_equal(Voices.WOBBLE_MOST)
	assert_float(float(drunk["pace"])).is_less(float(tipsy["pace"]))
	assert_float(float(voice["wobble"])).is_equal(Voices.WOBBLE)  # (the voice itself left as it was)


## A line's syllables: one for each vowel sound in a word (three at most), a gap after a word, a
## pause at a comma and a longer one at a full stop, up before a question mark, a word's first a
## little louder; twenty a line at most.
func test_a_lines_rhythm_comes_from_its_words() -> void:
	var said := Voices.syllables("Hello, how are you?")
	assert_array(said.map(func(s): return s["vowel"])).is_equal(["e", "o", "o", "a", "o"])  # (hel-lo, how, are (its e silent), you (its y a consonant))
	assert_float(float(said[0]["after"])).is_equal(1.0)  # (inside "hello")
	assert_float(float(said[1]["after"])).is_equal(1.0 + Voices.WORD_GAP + Voices.COMMA_PAUSE)
	assert_float(float(said[2]["after"])).is_equal(1.0 + Voices.WORD_GAP)
	assert_float(float(said[-1]["after"])).is_equal(1.0 + Voices.WORD_GAP + Voices.STOP_PAUSE)
	assert_float(float(said[-1]["lift"])).is_equal(Voices.QUESTION_LIFT)
	assert_float(float(said[0]["db"])).is_equal(Voices.STRESS_DB)
	assert_float(float(said[1]["db"])).is_equal(0.0)
	assert_float(float(Voices.syllables("Fine.")[-1]["lift"])).is_equal(1.0)  # (a full stop: not up)
	# Korean's own vowels, Hangul a syllable a block, a word with no vowels still a sound.
	assert_array(Voices.syllables("Seoul").map(func(s): return s["vowel"])).is_equal(["eo"])
	assert_array(Voices.syllables("소주")).has_size(2)
	assert_array(Voices.syllables("Hmm")).has_size(1)
	assert_array(Voices.syllables("extraordinarily")).has_size(Voices.WORD_MOST)
	assert_array(Voices.syllables("la ".repeat(40))).has_size(Voices.MOST)
	assert_array(Voices.syllables("...")).is_empty()
	for each in Voices.syllables("Ajumma, one more soju! 소주 한 병 더요?"):
		assert_bool(Voices.VOWELS.has(each["vowel"])).is_true()


## The camera decides who's heard: on camera (them, or who they're talking to) at full; the wide
## shot (nobody followed) a little under; everyone else a murmur.
func test_the_camera_decides_whos_heard() -> void:
	assert_float(Voices.camera_db(true, false, true)).is_equal(Voices.ON_CAMERA_DB)
	assert_float(Voices.camera_db(false, true, true)).is_equal(Voices.ON_CAMERA_DB)  # (the owner talking to the one followed)
	assert_float(Voices.camera_db(false, false, false)).is_equal(Voices.WIDE_DB)
	assert_float(Voices.camera_db(false, false, true)).is_equal(Voices.MURMUR_DB)
	assert_float(Voices.WIDE_DB).is_less(Voices.ON_CAMERA_DB)
	assert_float(Voices.MURMUR_DB).is_less(Voices.WIDE_DB)
	assert_str(Voices.heard_as(Voices.ON_CAMERA_DB)).is_equal("on camera")
	assert_str(Voices.heard_as(Voices.WIDE_DB)).is_equal("the wide shot")
	assert_str(Voices.heard_as(Voices.MURMUR_DB)).is_equal("murmured")


## A syllable for each vowel: short, heard, at the reference pitch in its middle, in the sound
## list's Voices group on the Voices slider.
func test_each_syllable_measures_as_it_should() -> void:
	for vowel in Voices.VOWELS:
		var sound := VoiceSounds.name_of(vowel)
		assert_bool(VoiceSounds.EXPECT.has(sound) and VoiceSounds.SOUNDS.has(sound)).override_failure_message(sound).is_true()
		var x := VoiceSounds.make(sound)
		assert_float(Synth.length_of(x)).is_between(0.1, 0.2)
		assert_bool(Synth.peak(x) > 0.5 and Synth.peak(x) <= 1.0).override_failure_message("%s is quiet, or clips" % sound).is_true()
		assert_float(Synth.pitch_of(x, 0.06)).is_equal_approx(Voices.REFERENCE_HZ, 8.0)
		assert_bool(SoundList.all().has(sound)).is_true()
		assert_str(str(SoundList.group_of(sound)[2])).is_equal("Voices")
	assert_array(VoiceSounds.make("voice_a")).is_equal(VoiceSounds.make("voice_a"))


## Babbling a line: counted (lines, syllables, how it was heard); a speaker's new line cuts their
## last one short; several speak at once; its length from their pace; the stats' Sound line.
func test_a_line_is_babbled_and_counted() -> void:
	var babble: Node = auto_free(Babble.new())
	add_child(babble)
	var voice := Voices.of({"gender": "woman", "age": 30}, 0.5)
	var seconds: float = babble.say("ji-ho", voice, "Hello, how are you?", Voices.ON_CAMERA_DB)
	assert_float(seconds).is_greater(0.5)
	assert_bool(babble.speaking("ji-ho")).is_true()
	babble.say("owner", Voices.of({"gender": "man", "age": 60}, 0.2), "Sit, sit.", Voices.MURMUR_DB)  # (another, at once)
	babble.say("ji-ho", voice, "Soju, please.", Voices.WIDE_DB)  # (her next line: the last cut short)
	assert_int(int(babble.counts["lines"])).is_equal(3)
	assert_int(int(babble.counts["cut"])).is_equal(1)
	assert_int(int(babble.counts["on camera"])).is_equal(1)
	assert_int(int(babble.counts["murmured"])).is_equal(1)
	assert_int(int(babble.counts["the wide shot"])).is_equal(1)
	assert_float(babble.say("ji-ho", voice, "...", 0.0)).is_equal(0.0)  # (nothing to say: nothing said)
	var slower := Voices.of({"gender": "woman", "age": 30, "speech_style": "slow, tired"}, 0.5)
	assert_float(babble.say("seo-yeon", slower, "Hello, how are you?", 0.0)).is_greater(seconds)
	await await_millis(1500)
	assert_bool(babble.speaking("owner")).is_false()  # (a short line, done)
	babble.counts["voices"] = 2
	assert_str(NightStats.voices_text(babble.counts)).contains("voices: 2 people, 4 lines babbled (on camera 2, the wide shot 1, murmured 1)")
	assert_str(NightStats.voices_text({})).is_empty()
