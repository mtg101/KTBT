extends GdUnitTestSuite
## Tests for scripts/sound/music.gd's tunes over the night (and sound/tunes.gd, and the cue
## table's SONGS): every song names a tune that's made, the right length; songs as reactions
## coming in for the right events; the crossfade; a tune coming in over the night, cut short
## by another and handing back, logged and counted; and the night stats' line.

const Tunes = preload("res://scripts/sound/tunes.gd")
const Plants = preload("res://scripts/rules/plants.gd")
const NightEvents = preload("res://scripts/bar/night_events.gd")
const SoundList = preload("res://scripts/sound/sound_list.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const NightStats = preload("res://scripts/bar/night_stats.gd")


## Every song names a tune, and comes in for a night event or a PD's card that's real; every
## tune is made, as long as its notes say (and its EXPECT), listed for the Sound test with
## what it is, and in the public domain (its "about" says when it was written).
func test_every_song_is_a_tune_that_is_made() -> void:
	for key in SoundCues.SONGS:
		var song: Dictionary = SoundCues.SONGS[key]
		assert_bool(Tunes.TUNES.has(str(song["tune"]))).override_failure_message("%s's song %s isn't a tune in sound/tunes.gd" % [key, song["tune"]]).is_true()
		if str(key).begins_with("card:"):
			assert_bool(Plants.CARDS.has(str(key).trim_prefix("card:"))).override_failure_message("%s isn't a PD card" % key).is_true()
		else:
			assert_bool(NightEvents.KINDS.has(key)).override_failure_message("%s isn't a night event" % key).is_true()
	var songs := SoundCues.SONGS.values().map(func(song): return str(song["tune"]))
	var year := RegEx.create_from_string("1[6-9][0-9][0-9]")
	for tune in Tunes.TUNES:
		var lengths := {tune: Tunes.seconds_of(str(tune))}
		assert_float(float(lengths[tune])).override_failure_message("%s has no length in Tunes.seconds_of" % tune).is_greater(5.0)
		var made := Music.tune_called(str(tune))
		assert_object(made).override_failure_message("%s isn't made" % tune).is_not_null()
		var secs := made.get_length()
		assert_float(secs).override_failure_message("%s is %.1fs, its notes %.1fs" % [tune, secs, lengths[tune]]).is_between(float(lengths[tune]) - 0.1, float(lengths[tune]) + 2.0)
		var wanted: Array = Tunes.EXPECT[tune]["seconds"]
		assert_float(secs).is_between(float(wanted[0]), float(wanted[1]))
		assert_bool(SoundList.all().has(tune)).override_failure_message("%s isn't in the Sound test's list" % tune).is_true()
		if songs.has(tune):
			assert_str(SoundList.about(str(tune))).contains("songs as reactions")
		assert_str(SoundList.about(str(tune))).contains("Its mood: %s." % Tunes.TUNES[tune]["mood"])
		assert_object(year.search(str(Tunes.TUNES[tune]["about"]))).override_failure_message("%s's about doesn't say when it was written" % tune).is_not_null()  # (and so that it's in the public domain)
		assert_int(int(year.search(str(Tunes.TUNES[tune]["about"])).get_string())).override_failure_message("%s is too new to be in the public domain" % tune).is_less_equal(1929)
	assert_object(Tunes.make("nope")).is_null()
	assert_float(Tunes.seconds_of("nope")).is_equal(0.0)


## Every tune has a mood; the moods listed once each, sorted, and every tune found by its own.
## The desk's music so far: heartfelt, showdown, sad, rush, late night, lullaby and bright.
func test_every_tune_has_a_mood() -> void:
	var moods := Tunes.moods()
	for tune in Tunes.TUNES:
		var mood := str(Tunes.TUNES[tune].get("mood", ""))
		assert_str(mood).override_failure_message("%s has no mood" % tune).is_not_empty()
		assert_bool(moods.has(mood)).is_true()
		assert_bool(Tunes.by_mood(mood).has(tune)).is_true()
	var sorted := moods.duplicate()
	sorted.sort()
	assert_array(moods).is_equal(sorted)
	for mood in ["birthday", "chaos", "sneaky", "heartfelt", "showdown", "sad", "rush", "late night", "lullaby", "bright"]:
		assert_bool(moods.has(mood)).override_failure_message("no %s tune" % mood).is_true()
	assert_array(Tunes.by_mood("heartfelt")).is_equal(["canon"])
	assert_array(Tunes.by_mood("nope")).is_empty()


## Each new tune's notes are the tune's: the Canon's first violin starts on F#5 over a D bass
## and its second violin plays the first's half notes a cycle behind; Mars is in fives on G;
## Saeya saeya starts on G and ends on D, on its three notes (the third line a fifth up);
## the Bumblebee falls from E6 and its theme buzzes round E; the Nocturne's pickup is B-flat
## into G-F-G-F-E-flat, in whole bars of twelve eighths, ending on E-flat; the Lullaby opens
## E-E-G, leaps the octave from low C to C into its second half, and ends on the low C; Spring
## opens E into G#-G#-G#-F#-E up to B, echoes its first phrase softly, in whole bars after the
## pickup, its second phrase reaching C# and E, and ends on E.
func test_the_new_tunes_are_their_tunes() -> void:
	assert_str(str(Tunes.CANON_FIRST[0][0])).is_equal("F#5")
	assert_str(str(Tunes.CANON_BASS[0])).is_equal("D3")
	assert_int(Tunes.CANON_BASS.size()).is_equal(Tunes.CANON_CHORDS.size())
	assert_float(Tunes.beats(Tunes.CANON_FIRST)).is_equal(Tunes.beats(Tunes.CANON_QUARTERS))  # (one cycle each)
	var rhythm := 0.0
	for each in Tunes.MARS_RHYTHM:
		rhythm += float(each)
	assert_float(rhythm).is_equal_approx(5.0, 0.001)
	assert_float(Tunes.beats(Tunes.MARS_BRASS)).is_equal_approx(5.0 * Tunes.MARS_BARS + 3.0, 0.001)
	assert_str(str(Tunes.SAEYA[0][0])).is_equal("G4")
	assert_str(str(Tunes.SAEYA[Tunes.SAEYA.size() - 1][0])).is_equal("D4")
	for each in Tunes.SAEYA:
		assert_bool(["D4", "G4", "A4", "D5", "E5"].has(str(each[0]))).override_failure_message("%s isn't one of Saeya saeya's notes" % each[0]).is_true()
	assert_float(fmod(Tunes.beats(Tunes.SAEYA), 3.0)).is_equal(0.0)  # (whole bars of three)
	assert_str(str(Tunes.BEE_FALL[0])).is_equal("E6")
	assert_str(str(Tunes.BEE_THEME[0])).is_equal("E5")
	assert_int(Tunes.BEE_THEME.size()).is_equal(Tunes.BEE_THEME_UP.size())
	assert_array(Tunes.NOCTURNE.slice(0, 6).map(func(each): return str(each[0]))).is_equal(["Bb4", "G5", "F5", "G5", "F5", "Eb5"])
	assert_float(fmod(Tunes.beats(Tunes.NOCTURNE) - 1.0, 12.0)).is_equal(0.0)  # (the pickup, then whole bars)
	assert_str(str(Tunes.NOCTURNE[Tunes.NOCTURNE.size() - 1][0])).is_equal("Eb5")
	assert_float(Tunes.beats(Tunes.NOCTURNE_HALVES.map(func(_half): return ["-", 6.0]))).is_equal(Tunes.beats(Tunes.NOCTURNE) - 1.0)
	assert_array(Tunes.LULLABY.slice(0, 3).map(func(each): return str(each[0]))).is_equal(["E4", "E4", "G4"])
	var leap := Tunes.LULLABY.map(func(each): return str(each[0])).find("C4")
	assert_str(str(Tunes.LULLABY[leap + 2][0])).override_failure_message("no octave leap from C4 to C5").is_equal("C5")
	assert_str(str(Tunes.LULLABY[Tunes.LULLABY.size() - 1][0])).is_equal("C4")
	assert_float(Tunes.beats(Tunes.LULLABY)).is_equal(1.0 + 3.0 * Tunes.LULLABY_BARS.size())  # (the pickup, then a chord a bar)
	var spring := Tunes.spring_notes()
	assert_array(spring.slice(0, 7).map(func(each): return str(each[0]))).is_equal(["E5", "G#5", "G#5", "G#5", "F#5", "E5", "B5"])
	var echo := spring.filter(func(each): return each.size() > 2)
	assert_int(echo.size()).is_equal(Tunes.SPRING_PHRASE.size())  # (the first phrase again, softly)
	assert_float(float(echo[0][2])).is_less(1.0)
	assert_float(fmod(Tunes.beats(spring) - 0.5, 4.0)).is_equal(0.0)  # (the pickup, then whole bars)
	assert_float(Tunes.beats(Tunes.SPRING_BASS.map(func(_bar): return ["-", 4.0]))).is_equal(Tunes.beats(spring) - 0.5)
	var second := Tunes.SPRING_SECOND.map(func(each): return str(each[0]))
	assert_bool(second.has("C#6") and second.has("E6")).is_true()
	assert_str(str(spring[spring.size() - 1][0])).is_equal("E5")


## Songs as reactions: the cat's theft brings the Can-can, the hidden camera the Mountain
## King, a round for a birthday Happy Birthday (but not a round for a promotion); an event
## with none brings nothing.
func test_songs_as_reactions_come_in_for_their_events() -> void:
	assert_str(str(SoundCues.song_for("cat_stole", {"cat": "Nabi"}).get("tune", ""))).is_equal("can_can")
	assert_str(str(SoundCues.song_for("plant_played", {"card": "hidden_camera", "what": "their soju won't open"}).get("tune", ""))).is_equal("mountain_king")
	assert_str(str(SoundCues.song_for("plant_played", {"card": "round_on", "what": "it's their birthday"}).get("tune", ""))).is_equal("happy_birthday")
	assert_bool(SoundCues.song_for("plant_played", {"card": "round_on", "what": "they've just been promoted"}).is_empty()).is_true()
	assert_bool(SoundCues.song_for("plant_played", {"card": "rain"}).is_empty()).is_true()
	assert_bool(SoundCues.song_for("arrived").is_empty()).is_true()
	assert_bool((Plants.CARDS["round_on"]["variants"] as Array).any(func(variant): return str(variant).contains("birthday"))).override_failure_message("the round's birthday variant's gone: SONGS' \"when\" never matches").is_true()


## The crossfade: the mix moves towards the tune (1) or the night's music (0) over FADE_SECONDS.
func test_the_crossfade_takes_its_time() -> void:
	var half := Music.FADE_SECONDS / 2.0
	assert_float(Music.step_mix(0.0, 1.0, half)).is_equal_approx(0.5, 0.001)
	assert_float(Music.step_mix(0.5, 1.0, Music.FADE_SECONDS)).is_equal(1.0)
	assert_float(Music.step_mix(1.0, 0.0, half)).is_equal_approx(0.5, 0.001)
	assert_float(Music.step_mix(0.0, 0.0, 1.0)).is_equal(0.0)


## A tune over the night: in (counted, logged with what brought it and when it hands back),
## the same again ignored, an unknown one refused, cut short by another, handing back when
## it's done; a night event bringing its song; back() early. No sound device here, so none
## of it heard (counted too).
func test_a_tune_comes_in_over_the_night_and_hands_back() -> void:
	var was_file = DebugLog._file
	var was_waiting: Array = DebugLog._waiting
	var was_sound := Ambience.make_sound
	DebugLog._file = null  # (notes wait for a night's file: read them there)
	DebugLog._waiting = []
	Ambience.make_sound = false
	var music: Music = auto_free(Music.new())
	add_child(music)
	Ambience.make_sound = was_sound
	var counts := {}
	music.counts = counts
	assert_bool(music.over("can_can", "the cat's theft")).is_true()
	assert_str(music.over_tune).is_equal("can_can")
	assert_bool(music.over("can_can", "again")).is_false()
	assert_bool(music.over("nope", "a typo")).is_false()
	assert_bool(music.over("happy_birthday", "a round for a birthday")).is_true()
	music._process(0.4)
	assert_str(music.over_tune).is_equal("happy_birthday")
	music._process(30.0)
	assert_str(music.over_tune).is_equal("")
	music.event("cat_stole", {"cat": "Nabi", "name": "Jiwoo", "dish": "odeng"})
	assert_str(music.over_tune).is_equal("can_can")
	music.event("arrived", {})
	assert_str(music.over_tune).is_equal("can_can")
	music.back("the PD's pick")
	assert_str(music.over_tune).is_equal("")
	var lines: Array = DebugLog._waiting.filter(func(line): return str(line).contains("  Music: ")).map(func(line): return str(line))
	DebugLog._file = was_file
	DebugLog._waiting = was_waiting
	assert_int(int(counts["over"]["can_can"])).is_equal(2)
	assert_int(int(counts["over"]["happy_birthday"])).is_equal(1)
	assert_int(int(counts["cut_short"])).is_equal(1)
	assert_int(int(counts["unknown"])).is_equal(1)
	assert_int(int(counts["moods"]["chaos"])).is_equal(2)
	assert_int(int(counts["moods"]["birthday"])).is_equal(1)
	assert_int(int(counts["not_heard"])).is_equal(3)
	var log_text := "\n".join(PackedStringArray(lines))
	assert_int(lines.size()).override_failure_message("the log: %s" % log_text).is_equal(7)
	assert_str(lines[0]).contains("can_can over the night (the cat's theft), over a quiet spell, back in").contains(", mood chaos").contains("not heard (no sound device)")
	assert_str(lines[1]).contains("can_can already playing (again)")
	assert_str(lines[2]).contains("no such tune: nope (a typo)")
	assert_str(lines[3]).contains("happy_birthday over the night (a round for a birthday), cutting can_can short")
	assert_str(lines[4]).contains("back to the night's music after happy_birthday (it's done)")
	assert_str(lines[5]).contains("can_can over the night (the cat's theft)")
	assert_str(lines[6]).contains("back to the night's music after can_can (the PD's pick)")


## The night stats' line: nothing with no tunes; the tunes, the most first, and what was cut
## short or not heard.
func test_the_night_stats_say_what_came_in_over_the_music() -> void:
	assert_str(NightStats.music_text({})).is_equal("")
	assert_str(NightStats.music_text({"over": {"can_can": 1, "happy_birthday": 2}, "cut_short": 1, "not_heard": 3})).is_equal(" · music: over the night 3 (happy_birthday 2, can_can 1) · cut short 1 · not heard 3")
	assert_str(NightStats.music_text({"over": {"canon": 1, "mars": 1}, "moods": {"heartfelt": 1, "showdown": 1}})).is_equal(" · music: over the night 2 (canon 1, mars 1) · moods: heartfelt 1, showdown 1")
	assert_str(NightStats.music_moods_text({})).is_equal("")
	var stats := NightStats.new()
	stats.sound["music"] = {"over": {"mountain_king": 1}}
	assert_str(stats.sound_text()).ends_with(" · music: over the night 1 (mountain_king 1)")
