extends GdUnitTestSuite
## Tests for scripts/sound/tv_sounds.gd (sound step 1c): the TV pops, each caption's and
## reaction's own sting made in K-TV's way instead of one of six shared ones; each measuring as
## it should, used by a caption or a reaction, and mixed (the reactions over the captions).

const TvSounds = preload("res://scripts/sound/tv_sounds.gd")
const Captions = preload("res://scripts/rules/captions.gd")
const SoundList = preload("res://scripts/sound/sound_list.gd")
const Synth = preload("res://scripts/sound/synth.gd")


## Every TV pop is somebody's: a caption's sting or a reaction's (the reactions' own four), on
## the Effects slider, mixed, in the sound list; the captions that borrowed a sting have their own.
func test_every_pop_is_a_captions_or_a_reactions() -> void:
	for sound in TvSounds.EXPECT:
		assert_bool(Ambience.STINGS.has(sound)).override_failure_message("%s has no level" % sound).is_true()
		assert_bool(SoundCues.MIX.has(sound)).override_failure_message("%s isn't mixed" % sound).is_true()
		assert_bool(SoundList.all().has(sound)).is_true()
		assert_bool(SoundList.used_by(sound).size() > 0).override_failure_message("%s isn't used" % sound).is_true()
	for mood in TvSounds.REACTIONS:
		assert_int(int(SoundCues.MIX[mood]["rank"])).is_equal(2)
	assert_str(SoundCues.for_reaction("awkward")).is_equal("tv_caw")
	assert_str(SoundCues.for_reaction("roast")).is_not_equal(SoundCues.for_reaction("funny"))
	for kind in ["rush", "quiet", "bill_fight", "last_orders", "founding", "bill", "game_369", "late_guest", "game_titanic", "dawn"]:
		assert_str(SoundCues.for_caption(kind)).override_failure_message("%s still borrows a sting" % kind).starts_with("tv_")
	assert_str(SoundCues.for_caption("full_house")).is_equal("siren")  # (the ones that fit keep theirs)


## Each is as long as it should be (a sting: short), heard and not broken, at its pitch where
## it has one; the same every time.
func test_each_measures_as_it_should() -> void:
	for sound in TvSounds.EXPECT:
		var x := TvSounds.make(sound)
		var span: Array = TvSounds.EXPECT[sound]["seconds"]
		assert_bool(Synth.length_of(x) >= float(span[0]) and Synth.length_of(x) <= float(span[1])).override_failure_message("%s is %.2fs long" % [sound, Synth.length_of(x)]).is_true()
		assert_bool(Synth.peak(x) > 0.05 and is_finite(Synth.peak(x))).override_failure_message("%s is silent or broken" % sound).is_true()
		for each in TvSounds.EXPECT[sound].get("pitch", []):
			var hz := Synth.pitch_of(x, float(each[0]))
			assert_float(hz).override_failure_message("%s at %.2fs: %.1fHz" % [sound, each[0], hz]).is_equal_approx(float(each[1]), float(each[1]) * 0.04)
	assert_array(TvSounds.make("tv_cricket")).is_equal(TvSounds.make("tv_cricket"))


## A reaction's sting cuts in over a caption's still playing; a caption's under a reaction's waits its turn (is dropped).
func test_a_reaction_outranks_a_caption() -> void:
	var playing := [{"sound": "tv_cricket", "rank": 1, "at": 0.0, "until": 2.0}]
	var said := SoundCues.admit("tv_thwack", 0.5, playing, {})
	assert_bool(bool(said["play"])).is_true()
	assert_array(said["cut"]).is_equal([0])
	assert_bool(bool(SoundCues.admit("tv_bell", 0.5, [{"sound": "tv_harp", "rank": 2, "at": 0.0, "until": 2.0}], {})["play"])).is_false()


## The PD's soundboard (sound step 1): its four are made, mixed over the captions, on the
## Effects slider and say so on their hover; 띠용 rises as it rings (the old boing fell), and
## the sad trombone's four notes go down, a semitone each.
func test_the_soundboards_sounds() -> void:
	assert_array(SoundCues.SOUNDBOARD).is_equal(["tv_caw", "ding", "boing", "tv_trombone"])
	for sound in SoundCues.SOUNDBOARD:
		assert_bool(Ambience.STINGS.has(sound)).override_failure_message("%s has no level" % sound).is_true()
		assert_int(int(SoundCues.MIX[sound]["rank"])).is_greater_equal(1)
		assert_str(", ".join(SoundList.used_by(sound))).contains("soundboard")
	var boing := TvSounds.make("boing")
	assert_float(Synth.pitch_of(boing, 0.6)).is_greater(Synth.pitch_of(boing, 0.1))
	var notes: Array = TvSounds.TROMBONE
	for k in range(1, notes.size()):
		assert_float(float(notes[k - 1]) / float(notes[k])).is_equal_approx(pow(2.0, 1.0 / 12.0), 0.01)
	var horn := TvSounds.make("tv_trombone")
	assert_float(Synth.pitch_of(horn, 1.5)).is_equal_approx(164.8, 164.8 * 0.05)


## The screens' sounds (SoundCues.SCREENS): each a known Effects sound, outside the pecking
## order (never dropped); played from any screen through the tent's Ambience (Ambience.screen),
## nothing without one; each logged and counted.
func test_the_screens_have_their_sounds() -> void:
	for sound in SoundCues.SCREENS:
		assert_bool(Ambience.STINGS.has(sound)).override_failure_message("%s has no level" % sound).is_true()
		assert_bool(SoundList.used_by(sound).size() > 0).is_true()
		if str(sound).begins_with("screen_"):
			assert_int(int(SoundCues.MIX[sound]["rank"])).is_equal(0)
	var was := Ambience.current
	Ambience.current = null
	Ambience.screen("screen_page", "nothing to play it")  # (no tent: nothing, and no error)
	var ambience: Ambience = auto_free(Ambience.new())
	add_child(ambience)
	assert_object(Ambience.current).is_same(ambience)
	Ambience.screen("screen_page", "a page turned")
	Ambience.screen("screen_stamp", "the stamp", 0.1)
	Ambience.screen("screen_stamp", "the stamp again", 0.2)  # (rank 0: never dropped as a repeat)
	await await_millis(450)
	assert_int(int(ambience.counts["played"]["screen_page"])).is_equal(1)
	assert_int(int(ambience.counts["played"]["screen_stamp"])).is_equal(2)
	remove_child(ambience)
	assert_object(Ambience.current).is_null()
	Ambience.current = was
