extends GdUnitTestSuite
## Tests for scripts/bar/soundboard.gd, the PD's soundboard (효과음) on the desk: a button for
## each of SoundCues.SOUNDBOARD, a press fired as an Effects cue, logged and counted (and one the
## mix drops); the crew's desk; the counter now and then hearing it (or a BGM pick), the next
## line given it once (bar/conversation.gd), gone stale after a while; the autopilot's presses;
## and the night stats' line.

const Soundboard = preload("res://scripts/bar/soundboard.gd")
const BgmDesk = preload("res://scripts/bar/bgm_desk.gd")
const Conversation = preload("res://scripts/bar/conversation.gd")
const Night = preload("res://scripts/bar/night.gd")
const Talk = preload("res://scripts/rules/talk.gd")
const Hangul = preload("res://scripts/rules/hangul.gd")
const Autopilot = preload("res://scripts/bar/autopilot.gd")
const NightStats = preload("res://scripts/bar/night_stats.gd")
const DebugLog = preload("res://scripts/debug_log.gd")

var _was_file
var _was_waiting: Array


## Just what the conversations look at.
class Someone:
	extends RefCounted
	var customer := {"name": "Kim Ji-ho", "gender": "woman", "age": 34}
	var together := {}
	var quick_greeting := false
	var stay_left := 60.0
	var topic := ""
	var stunned := ""
	var food_moment := ""
	var cat_moment := ""
	var camera_moment := ""
	var plant_moment := ""
	var thread_moment := ""
	var recall_moment := ""
	var plant_card := ""
	var plant_happened := ""
	var card_turn := false
	var plant_queue: Array = []
	var pd_topic := ""
	var pd_topic_lines := 0
	var pd_topic_card := ""
	var pd_topic_personal := false
	var pd_topic_queue: Array = []


func before_test() -> void:
	_was_file = DebugLog._file
	_was_waiting = DebugLog._waiting
	DebugLog._file = null  # (notes wait for a night's file: read them there)
	DebugLog._waiting = []


func after_test() -> void:
	DebugLog._file = _was_file
	DebugLog._waiting = _was_waiting


func _board(night: Night = null) -> Soundboard:
	var was_sound := Ambience.make_sound
	Ambience.make_sound = false
	var ambience: Ambience = auto_free(Ambience.new())
	add_child(ambience)
	Ambience.make_sound = was_sound
	ambience.counts = {}
	var board: Soundboard = auto_free(Soundboard.new())
	board.setup(ambience, night)
	add_child(board)
	return board


func _notes(part: String) -> Array:
	return DebugLog._waiting.filter(func(line): return str(line).contains(part)).map(func(line): return str(line))


## A button for each of the soundboard's sounds, its hover saying what it is; the Hangul on it
## (the heading, and each hover's: the labels in English, 3 Dec) explained.
func test_a_button_for_every_sound() -> void:
	var board := _board()
	assert_int(board.buttons.get_child_count()).is_equal(SoundCues.SOUNDBOARD.size())
	for sound in SoundCues.SOUNDBOARD:
		var button: Button = board.buttons.get_node("Sfx_" + str(sound))
		assert_str(button.text).is_equal("%s · %s" % ["QWER"[SoundCues.SOUNDBOARD.find(sound)], Soundboard.LABELS[sound]])  # (its key first)
		assert_str(button.tooltip_text).contains("press %s" % "QWER"[SoundCues.SOUNDBOARD.find(sound)])
		assert_bool(button.disabled).is_false()
		assert_str(button.tooltip_text).contains(str(Soundboard.ABOUT[sound]).get_slice(": ", 0))
		assert_bool(Soundboard.HEARD.has(sound)).is_true()
	for label in ["효과음"] + Soundboard.ABOUT.values().map(func(about): return str(about).get_slice(" (", 0)):
		assert_bool(Hangul.MEANINGS.has(label)).override_failure_message("no meaning for %s" % label).is_true()
	assert_str(board.heading.text).contains("효과음")
	assert_str(board.heading.text.get_slice("[/hint]", 1)).contains("sound effects")  # (the English on screen, not just in the hover)


## A press is an Effects cue, logged and counted by who and sound; the same one again at once is
## dropped by the mix (counted as dropped, not as played).
func test_a_press_is_fired_logged_and_counted() -> void:
	var board := _board()
	assert_bool(board.fire("boing")).is_true()
	assert_bool(board.fire("boing")).is_false()  # (it only just played)
	assert_bool(board.fire("tv_trombone", "crew")).is_true()  # (as big as 띠용: it waits its turn, a ding would be dropped under it)
	assert_bool(board.fire("siren")).is_false()  # (not on the soundboard)
	var counts := board.counts()
	assert_dict(counts["by"]).is_equal({"pd": 1, "crew": 1})
	assert_dict(counts["sounds"]).is_equal({"boing": 1, "tv_trombone": 1})
	assert_int(int(counts["dropped"])).is_equal(1)
	assert_int(_notes("Soundboard: the PD fired boing").size()).is_equal(2)  # (played, then dropped)
	assert_int(_notes("the mix dropped it").size()).is_equal(1)
	assert_int(_notes("the PD's soundboard").size()).is_greater(0)  # (the cue's own note says what it's for)
	assert_int(_notes("no such sound siren").size()).is_equal(1)


## Q, W, E and R play the four in order, logged with the key and counted as keys; any other key
## isn't the soundboard's; with the crew at the desk the key's used up but nothing plays.
func test_q_w_e_r_play_the_sounds_in_order() -> void:
	var board := _board()
	assert_bool(board.by_key(KEY_W)).is_true()
	assert_bool(board.by_key(KEY_R)).is_true()
	assert_bool(board.by_key(KEY_T)).is_false()
	assert_bool(board.by_key(KEY_1)).is_false()  # (the edit's)
	assert_dict(board.counts()["sounds"]).is_equal({str(SoundCues.SOUNDBOARD[1]): 1, str(SoundCues.SOUNDBOARD[3]): 1})
	assert_int(int(board.counts()["keys"])).is_equal(2)
	assert_int(_notes("Soundboard: the PD (key W) fired %s" % SoundCues.SOUNDBOARD[1]).size()).is_equal(1)
	board.crew_running = true
	assert_bool(board.by_key(KEY_Q)).is_true()
	assert_int(int(board.counts()["keys"])).is_equal(2)
	assert_int(_notes("the crew have the desk, key Q").size()).is_equal(1)
	assert_str(NightStats.soundboard_text(board.counts())).contains(" · by key 2")


## While the crew have the desk, a player's click does nothing (greyed out, the hover saying
## why); the crew's own presses still go.
func test_the_crew_have_the_desk() -> void:
	var board := _board()
	board.crew_running = true
	board.refresh()
	var button: Button = board.buttons.get_node("Sfx_tv_caw")
	assert_bool(button.disabled).is_true()
	assert_str(button.tooltip_text).contains("Let the crew run it")
	assert_bool(board.fire("tv_caw")).is_false()
	assert_bool(board.fire("tv_caw", "crew")).is_true()
	assert_dict(board.counts()["by"]).is_equal({"crew": 1})


## Now and then the counter hears it: the next line in the tent is given the moment once (and
## counted as a crew_sound hint); a BGM pick is heard the same way; never when the roll says no.
func test_the_counter_hears_it_now_and_then() -> void:
	var night := Night.new()
	var board := _board(night)
	board.notice_chance = 0.0
	board.fire("tv_trombone")
	assert_str(night.crew_sound_moment).is_equal("")
	board.notice_chance = 1.0
	board.fire("tv_caw")
	assert_str(night.crew_sound_moment).contains("a crow cawing")
	assert_int(int(board.counts()["heard"])).is_equal(1)
	var guest := Someone.new()
	var said := Conversation.owner_line(night, guest, 1, false, false)
	assert_str(str(said["direction"])).contains("The show's crew have just played a sound effect")
	assert_str(str(said["hint"])).is_equal("crew_sound")
	assert_str(night.crew_sound_moment).is_equal("")  # (used once)
	assert_str(str(Conversation.owner_line(night, guest, 3, false, false)["direction"])).not_contains("sound effect")
	assert_bool(Talk.hint_taken("crew_sound", "Did the PD just play a sad trombone at me?")).is_true()
	board.notice_tune("can_can")
	assert_str(night.crew_sound_moment).contains("put music on").contains("Can")
	assert_int(_notes("the counter heard").size()).is_equal(2)


## A BGM pick on the desk tells the soundboard (bar/bgm_desk.gd's picked signal).
func test_a_bgm_pick_is_heard_too() -> void:
	var night := Night.new()
	var board := _board(night)
	board.notice_chance = 1.0
	var desk: BgmDesk = auto_free(BgmDesk.new())
	var music: Music = auto_free(Music.new())
	var was_sound := Ambience.make_sound
	Ambience.make_sound = false
	add_child(music)
	Ambience.make_sound = was_sound
	music.counts = {}
	desk.setup(music)
	add_child(desk)
	desk.picked.connect(board.notice_tune)
	var heard := []
	desk.picked.connect(func(tune, by): heard.append([tune, by]))
	desk.picked.emit("can_can", "pd")
	assert_array(heard).is_equal([["can_can", "pd"]])
	assert_str(night.crew_sound_moment).contains("put music on")


## Heard but not said soon enough (NOTICE_SECONDS): gone, counted as stale, never said late.
func test_a_sound_heard_too_long_ago_goes_stale() -> void:
	var night := Night.new()
	night.crew_sound_moment = "The show's crew have just played a sound effect over the moment."
	night.crew_sound_until = Time.get_ticks_msec() - 1
	assert_str(Conversation.crew_sound(night)).is_equal("")
	assert_str(night.crew_sound_moment).is_equal("")
	assert_int(int(night.stats.sound["soundboard"]["stale"])).is_equal(1)
	assert_str(str(Conversation.owner_line(night, Someone.new(), 1, false, false)["hint"])).is_not_equal("crew_sound")


## The autopilot PD: no press before the first card's time or after 3am; some through the night,
## each a soundboard sound, counted.
func test_the_autopilot_presses_now_and_then() -> void:
	var pilot := Autopilot.new("bar-1 night 3")
	assert_str(pilot.sfx_due(float(Autopilot.FIRST_CARD) - 1.0)).is_equal("")
	var pressed := []
	var minutes := float(Autopilot.FIRST_CARD)
	while minutes < Autopilot.GIVE_UP_AT + 60:
		var sound := pilot.sfx_due(minutes)
		if sound != "":
			assert_bool(minutes < Autopilot.GIVE_UP_AT).is_true()
			assert_bool(SoundCues.SOUNDBOARD.has(sound)).is_true()
			pressed.append(sound)
		minutes += 10.0
	assert_int(pressed.size()).is_greater(0)
	assert_int(int(pilot.counts["sfx"])).is_equal(pressed.size())


## The night stats' line for it.
func test_the_night_stats_line() -> void:
	assert_str(NightStats.soundboard_text({})).is_equal("Soundboard: none tonight")
	assert_str(NightStats.soundboard_text({"by": {"pd": 2, "crew": 1}, "sounds": {"boing": 2, "ding": 1}, "dropped": 1, "heard": 2, "stale": 1}, [1, 1]))\
		.is_equal("Soundboard: 3 (the PD's 2, the crew's 1) · boing 2, ding 1 · dropped by the mix 1 · heard at the counter 2 (said 1, taken up 1, gone stale 1)")
	var stats := NightStats.new()
	stats.sound["soundboard"] = {"by": {"crew": 1}, "sounds": {"tv_caw": 1}}
	stats.autopilot = {"cards": 1, "sfx": 1}
	assert_str(stats.panel_text(0, 0)).contains("Soundboard: 1 (the crew's 1) · tv_caw 1").contains("sound effects 1 ·")
