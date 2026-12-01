extends GdUnitTestSuite
## Tests for scripts/error_notes.gd: Godot's errors, always, in the night's notes and counted for
## its stats; the same one over and over noted a few times, then only counted.

const ErrorNotes = preload("res://scripts/error_notes.gd")
const DebugLog = preload("res://scripts/debug_log.gd")


func before_test() -> void:
	DebugLog._file = null  # (the notes wait for a night's file: read them there)
	DebugLog._waiting = []


func after_test() -> void:
	DebugLog._waiting = []


func test_each_error_is_noted_and_counted() -> void:
	var notes := ErrorNotes.new()
	notes.note("Couldn't save the bar (game.gd:160, save)")
	assert_int(notes.count).is_equal(1)
	assert_str(str(DebugLog._waiting[-1])).contains("Error: Couldn't save the bar (game.gd:160, save)")
	var tonight := notes.tonight()
	assert_int(int(tonight["count"])).is_equal(1)
	assert_array(tonight["kept"]).is_equal(["Couldn't save the bar (game.gd:160, save)"])
	assert_dict(tonight["repeated"]).is_empty()


func test_the_same_error_over_and_over_is_only_counted_after_a_few() -> void:
	var notes := ErrorNotes.new()
	for i in 50:  # (one a frame, say)
		notes.note("Invalid access to property 'x' (people_view.gd:88, _draw)")
	var noted := DebugLog._waiting.filter(func(line): return "Error: Invalid access" in str(line))
	assert_int(noted.size()).is_equal(ErrorNotes.NOTED_EACH)
	assert_str(str(noted[-1])).contains("only counted from now on")
	var tonight := notes.tonight()
	assert_int(int(tonight["count"])).is_equal(50)
	assert_int(tonight["kept"].size()).is_equal(1)  # (kept once, word for word)
	assert_int(int(tonight["repeated"]["Invalid access to property 'x' (people_view.gd:88, _draw)"])).is_equal(50)


func test_a_new_night_counts_afresh() -> void:
	var notes := ErrorNotes.new()
	notes.note("one")
	notes.start_night()
	assert_int(int(notes.tonight()["count"])).is_equal(0)
	notes.note("one")  # (noted again: a new night's notes)
	assert_int(DebugLog._waiting.filter(func(line): return "Error: one" in str(line)).size()).is_equal(2)


func test_the_game_has_one_listening_always() -> void:
	assert_object(Game.error_notes).is_not_null()
	var counted := Game.error_notes.count
	push_error("A test error, on purpose (test_error_notes.gd)")
	assert_int(Game.error_notes.count).is_equal(counted + 1)
