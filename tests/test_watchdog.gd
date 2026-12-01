extends GdUnitTestSuite
## Tests for scripts/watchdog.gd: a freeze (the main thread standing still) is noted, with what
## the game was last doing, and again when it's back; tonight's freezes counted for the stats.

const Watchdog = preload("res://scripts/watchdog.gd")
const DebugLog = preload("res://scripts/debug_log.gd")


func before_test() -> void:
	DebugLog._file = null  # (the notes wait for a night's file: read them there)
	DebugLog._waiting = []
	DebugLog.waiting_on = {}


func after_test() -> void:
	DebugLog._waiting = []
	DebugLog.waiting_on = {}


func _freeze_notes() -> Array:
	return DebugLog._waiting.filter(func(line): return "Freeze: " in str(line))


func test_standing_still_too_long_is_a_freeze_noted_with_what_it_was_doing() -> void:
	var dog := Watchdog.new()
	dog.frozen_seconds = 0.2
	dog.beat()
	DebugLog.say("Faces", "asking ComfyUI for Ji-ho's photo")
	DebugLog.waiting("ComfyUI (/prompt, request 7)")
	dog.look()
	assert_bool(dog.frozen()).is_false()  # (not long enough yet)
	OS.delay_msec(300)  # (the main thread standing still)
	dog.look()
	dog.look()  # (noted once, not every look)
	assert_bool(dog.frozen()).is_true()
	var notes := _freeze_notes()
	assert_int(notes.size()).is_equal(1)
	assert_str(str(notes[0])).contains("the game hasn't moved for").contains("Faces: asking ComfyUI for Ji-ho's photo").contains("waiting on ComfyUI (/prompt, request 7)")
	dog.beat()  # (moving again)
	assert_bool(dog.frozen()).is_false()
	notes = _freeze_notes()
	assert_int(notes.size()).is_equal(2)
	assert_str(str(notes[1])).contains("the game's moving again, after")
	var tonight := dog.tonight()
	assert_int(int(tonight["freezes"])).is_equal(1)
	assert_float(float(tonight["longest"])).is_greater_equal(0.3)
	dog.start_night()
	assert_int(int(dog.tonight()["freezes"])).is_equal(0)


func test_frames_going_by_are_no_freeze() -> void:
	var dog := Watchdog.new()
	dog.frozen_seconds = 0.2
	for i in 5:
		dog.beat()
		OS.delay_msec(50)
		dog.look()
	assert_array(_freeze_notes()).is_empty()
	assert_int(int(dog.tonight()["freezes"])).is_equal(0)


func test_it_runs_on_its_own_thread_and_stops() -> void:
	var dog := Watchdog.new()
	dog.frozen_seconds = 0.3
	dog.start()
	OS.delay_msec(1200)  # (the thread looks every half second: it sees this)
	assert_bool(dog.frozen()).is_true()
	dog.beat()
	dog.stop()
	assert_int(int(dog.tonight()["freezes"])).is_equal(1)
	assert_bool(Game.watchdog != null).is_true()  # (the game's own, started at launch)
