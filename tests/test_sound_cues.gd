extends GdUnitTestSuite
## Tests for scripts/sound/cues.gd, the cue table: a sound named for everything that happens
## (so sound can't fall behind again), the mix's pecking order, gaps and ducking, and every
## cue logged and counted (autoplay has no audio device, so the log is how it's checked).

const Captions = preload("res://scripts/rules/captions.gd")
const Plants = preload("res://scripts/rules/plants.gd")
const NightEvents = preload("res://scripts/bar/night_events.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const Story = preload("res://scripts/rules/story.gd")
const Tunes = preload("res://scripts/sound/tunes.gd")
const RecapScreen = preload("res://scripts/ui/recap_screen.gd")
const Babble = preload("res://scripts/sound/babble.gd")
const Spoken = preload("res://scripts/sound/spoken.gd")


## Every PD card, TV caption kind and reaction names a sting that's made and mixed; every
## night event says what it sounds like in the tent ([] for nothing yet), with sounds that
## are made; and every sound made has its mix.
func test_everything_that_happens_names_a_sound() -> void:
	for card in Plants.CARDS:
		var sound := SoundCues.for_card(str(card))
		assert_bool(Ambience.STINGS.has(sound) and SoundCues.MIX.has(sound)).override_failure_message("the %s card has no sound (its caption's): give it one in the cue table" % card).is_true()
	for kind in Captions.CAPTIONS:
		var sound := SoundCues.for_caption(str(kind))
		assert_bool(SoundCues.MIX.has(sound)).override_failure_message("the %s caption's sound %s isn't in the cue table" % [kind, sound]).is_true()
	for mood in Captions.REACTIONS:
		assert_bool(SoundCues.MIX.has(SoundCues.for_reaction(str(mood)))).override_failure_message("the %s reaction has no sound in the cue table" % mood).is_true()
	for kind in NightEvents.KINDS:
		assert_bool(SoundCues.EVENTS.has(kind)).override_failure_message("the %s night event isn't in SoundCues.EVENTS: say what it sounds like ([] for nothing yet)" % kind).is_true()
	for kind in SoundCues.EVENTS:
		assert_bool(NightEvents.KINDS.has(kind)).override_failure_message("SoundCues.EVENTS has %s, which isn't a night event" % kind).is_true()
		for each in SoundCues.EVENTS[kind]:
			assert_bool(Ambience.is_tent_sound(str(each["sound"]))).override_failure_message("%s plays %s, which isn't a tent sound" % [kind, each["sound"]]).is_true()
	assert_array(SoundCues.MIX.keys()).contains_exactly_in_any_order(Ambience.STINGS.keys())
	assert_bool(Ambience.make("click").get_length() > 0.0).is_true()


## The pecking order: the same sting again too soon is dropped; a smaller one under a bigger
## one still playing is dropped; a bigger one cuts the smaller off; two of a size get a gap,
## and one that would wait too long is dropped; a click is never held up.
func test_the_mix_has_a_pecking_order_and_gaps() -> void:
	var ding := {"sound": "ding", "rank": 1, "at": 10.0, "until": 11.0}
	var dun := {"sound": "dun", "rank": 3, "at": 10.0, "until": 12.0}
	assert_str(str(SoundCues.admit("ding", 10.2, [ding], {"ding": 10.0})["why"])).is_equal("repeat")
	assert_bool(SoundCues.admit("ding", 10.0 + SoundCues.SAME_GAP + 0.5, [], {"ding": 10.0})["play"]).is_true()  # (long enough after)
	assert_str(str(SoundCues.admit("pop", 10.5, [dun], {})["why"])).is_equal("busy")
	var big := SoundCues.admit("siren", 10.5, [ding], {})
	assert_bool(big["play"]).is_true()
	assert_array(big["cut"]).contains_exactly([0])
	assert_float(float(big["delay"])).is_equal(0.0)
	var next := SoundCues.admit("pop", 10.1, [ding], {})  # (the same size: waits its gap)
	assert_bool(next["play"]).is_true()
	assert_float(float(next["delay"])).is_equal_approx(SoundCues.EFFECT_GAP - 0.1, 0.001)
	assert_bool(SoundCues.admit("pop", 12.0, [ding], {})["play"]).is_true()  # (the ding's over)
	var crowded := {"sound": "sparkle", "rank": 1, "at": 11.0, "until": 12.0}  # (one already waiting its turn)
	assert_str(str(SoundCues.admit("pop", 10.1, [ding, crowded], {})["why"])).is_equal("gap")
	assert_bool(SoundCues.admit("click", 10.5, [dun], {"click": 10.49})["play"]).is_true()


## The tent and the music dip under a sting while it plays, and come back up after it.
func test_the_tent_and_music_duck_under_a_sting() -> void:
	assert_float(SoundCues.duck_db(5.0, 6.0, 8.0)).is_equal(-8.0)
	assert_float(SoundCues.duck_db(6.0 + SoundCues.DUCK_RELEASE / 2.0, 6.0, 8.0)).is_equal_approx(-4.0, 0.001)
	assert_float(SoundCues.duck_db(7.0, 6.0, 8.0)).is_equal(0.0)
	assert_float(SoundCues.duck_db(5.0, 6.0, 0.0)).is_equal(0.0)
	assert_bool(float(SoundCues.MIX["dun"]["duck"]) > float(SoundCues.MIX["ding"]["duck"])).is_true()
	assert_float(float(SoundCues.MIX["click"]["duck"])).is_equal(0.0)


## Every cue's counted and logged, heard or not: a night event's tent sounds, a sting and its
## mix, one dropped, and Effects off.
func test_every_cue_is_logged_and_counted() -> void:
	var was_file = DebugLog._file
	var was_waiting: Array = DebugLog._waiting
	DebugLog._file = null  # (notes wait for a night's file: read them there)
	DebugLog._waiting = []
	var ambience: Ambience = auto_free(Ambience.new())
	add_child(ambience)
	ambience.event("paid")
	ambience.event("greeted")  # (nothing yet: no cue)
	ambience.sting("dun", "a reaction")
	ambience.sting("pop", "new_face")  # (under the dun: dropped)
	ambience.effects_enabled = false
	ambience.cue("click", 1.0, 0.0, "button X")
	var counts := ambience.counts
	var lines: Array = DebugLog._waiting.filter(func(line): return str(line).contains("  Sound: ")).map(func(line): return str(line))
	DebugLog._file = was_file
	DebugLog._waiting = was_waiting
	assert_int(int(counts["played"]["cash"])).is_equal(1)
	assert_int(int(counts["played"]["scrape"])).is_equal(1)
	assert_int(int(counts["played"]["dun"])).is_equal(1)
	assert_bool(counts["played"].has("pop")).is_false()
	assert_int(int(counts["dropped"]["busy"])).is_equal(1)
	assert_int(int(counts["ducked"])).is_equal(1)
	assert_int(int(counts["played"]["click"])).is_equal(1)
	assert_int(int(counts["muted"])).is_greater_equal(1)  # (no sound in tests: none of it heard)
	assert_int(lines.size()).override_failure_message("the log: %s" % "\n".join(PackedStringArray(lines))).is_equal(5)
	assert_str(lines[0]).contains("tent: cash (paid)")
	assert_str(lines[2]).contains("dun (a reaction)").contains("down 9dB")
	assert_str(lines[3]).contains("pop dropped (new_face): a bigger sound's playing")
	assert_str(lines[4]).contains("click (button X)").contains("Effects off")


## "Previously on…": every style has music under it, a tune of the desk's, and long enough to
## last the longest recap (three beats and the teaser) up to its title card's theme.
func test_every_recap_style_has_music_under_it() -> void:
	var longest := 0.9 + 3 * (RecapScreen.BEAT_SECONDS + 0.3) + RecapScreen.TEASER_SECONDS
	for style in Story.RECAP_STYLES:
		var tune := str(Story.RECAP_STYLES[style].get("music", ""))
		assert_bool(Tunes.TUNES.has(tune)).override_failure_message("%s has no tune (%s)" % [style, tune]).is_true()
		assert_float(Tunes.seconds_of(tune)).override_failure_message("%s's %s is shorter than a recap" % [style, tune]).is_greater_equal(longest - 1.0)


## Every bus made one way (SoundCues.bus): found if it's there, or made sending where it should,
## its effects added once (on or off as asked); and the game's own each sending where they did.
func test_a_bus_is_made_once() -> void:
	var count := AudioServer.bus_count
	var muffle := AudioEffectLowPassFilter.new()
	var index := SoundCues.bus("TestBus", "Master", [[muffle, false]])
	assert_int(AudioServer.bus_count).is_equal(count + 1)
	assert_str(AudioServer.get_bus_name(index)).is_equal("TestBus")
	assert_str(str(AudioServer.get_bus_send(index))).is_equal("Master")
	assert_int(AudioServer.get_bus_effect_count(index)).is_equal(1)
	assert_bool(AudioServer.is_bus_effect_enabled(index, 0)).is_false()
	assert_int(SoundCues.bus("TestBus", "Master", [[AudioEffectReverb.new(), true]])).is_equal(index)  # (there already: as it was)
	assert_int(AudioServer.bus_count).is_equal(count + 1)
	assert_int(AudioServer.get_bus_effect_count(index)).is_equal(1)
	AudioServer.remove_bus(index)
	assert_int(SoundCues.under_bus()).is_equal(1)
	var sends := {"Ambience": "Under", "Music": "Under", "Effects": "Master", "Voices": "Master", "Spoken": "Voices"}
	var made := {"Ambience": Ambience._bus(), "Music": Music._bus(), "Effects": Ambience._effects_bus(), "Voices": Babble._bus(), "Spoken": Spoken._bus()}
	for bus_name in sends:
		assert_str(AudioServer.get_bus_name(made[bus_name])).is_equal(bus_name)
		assert_str(str(AudioServer.get_bus_send(made[bus_name]))).override_failure_message("%s sends to %s" % [bus_name, AudioServer.get_bus_send(made[bus_name])]).is_equal(sends[bus_name])
