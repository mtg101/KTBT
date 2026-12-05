extends GdUnitTestSuite
## Tests for scripts/debug_log.gd: the game's notes, quiet on the console, each night's in its
## own file.

const DebugLog = preload("res://scripts/debug_log.gd")

const TEST_FOLDER := "user://test_debug_log/"


func before_test() -> void:
	DebugLog.folder = TEST_FOLDER
	DebugLog.everything_to_console = false
	DebugLog.printed = []
	DebugLog._file = null  # (no night's file open yet: notes wait for it)
	DebugLog._waiting = []
	DebugLog._launch_path = ""
	DebugLog._in_launch = false


func after_test() -> void:
	DebugLog._file = null
	DebugLog._launch_path = ""  # (the tests have no launch file)
	DebugLog._in_launch = false
	DebugLog.folder = ""
	DebugLog.everything_to_console = false
	DebugLog.printed = []
	var dir := DirAccess.open(TEST_FOLDER)
	if dir != null:
		for file_name in dir.get_files():
			dir.remove(file_name)


func test_notes_go_to_the_nights_file_and_only_a_few_to_the_console() -> void:
	DebugLog.say("Regulars", "Ji-ho's coming in around the same time as her friend Min-jun")  # (before tonight's file: kept for it)
	var path := DebugLog.start_night("golmok-1", 3)
	assert_str(path).contains("golmok-1_night3.txt")
	DebugLog.say("Facts", "Ji-ho's job, \"a nurse\"")
	DebugLog.say("Light", "11:00pm · the night -1.7 steps")
	var text := FileAccess.get_file_as_string(path)
	assert_str(text).contains("Regulars: Ji-ho's coming in").contains("Facts: Ji-ho's job").contains("Light: 11:00pm")
	assert_int(text.find("Regulars:")).is_less(text.find("Facts:"))  # (in the order they happened)
	assert_array(DebugLog.printed).is_equal(["Light: 11:00pm · the night -1.7 steps"])  # (the console: only what's worth watching)
	for kind in ["Autoplay", "Season", "Night transcript", "Night stats saved", "Debug log"]:
		assert_bool(kind in DebugLog.CONSOLE).override_failure_message(kind).is_true()
	assert_bool("Owner" in DebugLog.CONSOLE).is_false()


func test_log_all_puts_everything_on_the_console() -> void:
	DebugLog.from_args(PackedStringArray(["--autoplay=3"]))
	assert_bool(DebugLog.everything_to_console).is_false()
	DebugLog.from_args(PackedStringArray(["--log-all"]))
	assert_bool(DebugLog.everything_to_console).is_true()
	DebugLog.say("Threads", "Ji-ho has something coming up: an exam")
	assert_array(DebugLog.printed).contains(["Threads: Ji-ho has something coming up: an exam"])


func test_it_knows_what_the_game_was_last_doing() -> void:
	DebugLog.waiting_on = {}
	DebugLog.say("Faces", "Ji-ho's three photos taken")
	assert_str(DebugLog.last_note).ends_with("Faces: Ji-ho's three photos taken")
	assert_str(DebugLog.doing_text()).starts_with("last note: ").contains("Faces: Ji-ho's three photos taken").not_contains("waiting on")
	DebugLog.waiting("ComfyUI (/prompt, request 4)")  # (what a freeze note says it was waiting on: watchdog.gd)
	DebugLog.waiting("the AI (order, call 12)")
	assert_str(DebugLog.doing_text()).contains("; waiting on ").contains("ComfyUI (/prompt, request 4) (0s)").contains("the AI (order, call 12)")
	DebugLog.done("ComfyUI (/prompt, request 4)")
	DebugLog.done("the AI (order, call 12)")
	assert_str(DebugLog.doing_text()).not_contains("waiting on")


func test_notes_from_launch_go_in_the_launch_file_until_a_night_and_again_back_at_the_title() -> void:
	DebugLog.say("Sound", "Behind (at launch); the window says behind")  # (before the launch file: kept for it)
	var launch := DebugLog.start_launch()
	assert_str(launch).ends_with("_launch.txt")
	assert_bool(DebugLog.in_launch()).is_true()
	DebugLog.say("Title", "the title screen: 2 bars saved")
	DebugLog.bar_opening()  # (the night's file starts with the bar's first notes, not the title's)
	DebugLog.say("Loading", "the bar's owner")
	var night := DebugLog.start_night("golmok-1", 1)
	assert_bool(DebugLog.in_launch()).is_false()
	DebugLog.say("Light", "6:00pm")
	var launched := FileAccess.get_file_as_string(launch)
	assert_str(launched).contains("Sound: Behind (at launch)").contains("Title: the title screen").contains("Loading: the bar's owner")
	assert_str(launched).contains("Debug log: the night's notes go on in " + night.get_file()).not_contains("Light: 6:00pm")
	var tonight := FileAccess.get_file_as_string(night)
	assert_str(tonight).contains("Loading: the bar's owner").contains("Light: 6:00pm").not_contains("Title: the title screen")
	assert_bool(DebugLog.back_to_launch()).is_true()  # back at the title: the launch file again, after what was there
	DebugLog.say("Title", "the title screen: 3 bars saved")
	launched = FileAccess.get_file_as_string(launch)
	assert_str(launched).contains("Title: the title screen: 2 bars").contains("Title: the title screen: 3 bars")
	assert_bool(FileAccess.get_file_as_string(night).contains("3 bars")).is_false()
	DebugLog._launch_path = ""  # with none (the tests): nothing to go back to
	assert_bool(DebugLog.back_to_launch()).is_false()


func test_the_launch_is_noted_and_the_tests_have_no_launch_file() -> void:
	assert_bool(Game.running_tests()).is_true()
	assert_str(Game.launch_note("Windows", "Windows", PackedStringArray())).starts_with("KTBT started on Windows (display Windows), Godot ").ends_with("; arguments: none")
	assert_str(Game.launch_note("Linux", "headless", PackedStringArray(["--autoplay=3"]))).ends_with("arguments: --autoplay=3")


func test_a_batch_can_start_minimized_out_of_the_way() -> void:
	assert_bool(Game.starts_minimized(PackedStringArray(["--autoplay=2", "--minimized"]), "Windows")).is_true()
	assert_bool(Game.starts_minimized(PackedStringArray(["--autoplay=2"]), "Windows")).is_false()
	assert_bool(Game.starts_minimized(PackedStringArray(["--minimized"]), "headless")).is_false()  # (no window to minimize)
