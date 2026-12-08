extends GdUnitTestSuite
## Tests for scripts/bar/camera_board.gd: the desk's camera board (8 Dec), the replay and the
## camera's tricks on A S D F G, made like the soundboard beside it, one wait after any of them.

const CameraBoard = preload("res://scripts/bar/camera_board.gd")
const Soundboard = preload("res://scripts/bar/soundboard.gd")
const ReplaysPart = preload("res://scripts/bar/replays.gd")
const Replays = preload("res://scripts/rules/replays.gd")
const Recorder = preload("res://scripts/bar/recorder.gd")
const Night = preload("res://scripts/bar/night.gd")
const NightEvents = preload("res://scripts/bar/night_events.gd")
const Autopilot = preload("res://scripts/bar/autopilot.gd")
const HoverButton = preload("res://scripts/ui/hover_button.gd")

var _events: Array = []


func before_test() -> void:
	_events = []


func _part() -> ReplaysPart:
	var rec := Recorder.new()
	rec.size = Vector2i(624, 127)
	rec.fps = 24
	for k in 120:
		var image := Image.create(rec.size.x, rec.size.y, false, Image.FORMAT_RGB8)
		image.fill(Color(k / 120.0, 0.2, 0.4))
		rec.keep(image, 10.0 + k / 24.0)
	var night := Night.new()
	night.events = NightEvents.new()
	night.owner = {"name": "Park Mi-sook"}
	night.said = [{"speaker": "Kim Ji-ho", "text": "I quit today."}, {"speaker": "Park Mi-sook", "text": "Good for you."}]
	var host: Control = auto_free(Control.new())
	add_child(host)
	var part := ReplaysPart.new()
	part.night = night
	part.host = host
	part.recorder = func(): return rec
	part.stage_at = func(): return Vector2(24, 141)
	part.aim = func(who: String) -> Variant:  # (the owner's off stage)
		if who == "Kim Ji-ho":
			return Vector2(324, 291)
		return null
	part.camera_who = func(): return "Kim Ji-ho"
	part.clock = func(): return 100.0
	part.event = func(kind: String, facts: Dictionary): _events.append([kind, facts])
	part.narrate = func(_text: String): pass
	part.sting = func(_sound: String): pass
	part.scaled = func(seconds: float) -> float: return seconds * 0.01
	return part


func _board(part: ReplaysPart) -> CameraBoard:
	var board: CameraBoard = auto_free(CameraBoard.new())
	board.setup(part)
	return board


func _button(board: CameraBoard, trope: String) -> HoverButton:
	return board.buttons.get_node("Vfx_" + trope) as HoverButton


func test_made_like_the_soundboard_beside_it() -> void:
	var board := _board(_part())
	var sounds: Soundboard = auto_free(Soundboard.new())
	sounds.setup(null)
	assert_str(board.heading.get_parsed_text()).contains("카메라").contains("camera")
	assert_int(board.buttons.columns).is_equal(3)
	var names := board.buttons.get_children().map(func(each): return (each as Button).text)
	assert_array(names).is_equal(["A · Replay", "S · Freeze", "D · Triple", "F · React", "G · Pupil quake"])
	var a_sound := sounds.buttons.get_child(0) as Button
	for each in board.buttons.get_children():
		assert_int((each as Button).get_theme_font_size("font_size")).is_equal(a_sound.get_theme_font_size("font_size"))
		assert_int((each as Button).focus_mode).is_equal(a_sound.focus_mode)
	var replay := _button(board, "replay")
	assert_bool(replay.disabled).is_false()
	assert_str(str(replay.card["title"])).is_equal("다시 보기 · Replay")
	assert_str(str(replay.card["note"])).contains("press A")


func test_keys_call_them_then_all_wait_a_minute() -> void:
	var part := _part()
	var board := _board(part)
	assert_bool(board.by_key(KEY_H)).is_false()
	assert_bool(board.by_key(KEY_Q)).is_false()  # (the soundboard's)
	assert_bool(board.by_key(KEY_S)).is_true()
	assert_str(str(_events[0][1]["trope"])).is_equal("freeze")
	assert_str(str(_events[0][1]["who"])).is_equal("Kim Ji-ho")
	assert_int(int(part.night.stats.replays["keys"])).is_equal(1)
	part.playing.end(false)
	board.refresh()
	assert_str(board.heading.get_parsed_text()).contains("ready in 0:0")
	for each in board.buttons.get_children():
		assert_bool((each as Button).disabled).is_true()
	assert_str(str(_button(board, "replay").card["note"])).contains("Ready again")
	assert_bool(board.by_key(KEY_A)).is_true()  # (the key's used up, but nothing plays)
	assert_int(_events.size()).is_equal(1)
	assert_int(int(part.night.stats.replays["waiting"])).is_equal(1)


func test_a_trick_that_can_t_go_on_them_is_greyed_saying_why() -> void:
	var board := _board(_part())
	var pupil := _button(board, "pupil")
	assert_bool(pupil.disabled).is_true()  # (Kim Ji-ho has their back to the camera)
	assert_str(str(pupil.card["note"])).contains("owner")
	var react := _button(board, "reaction")
	assert_bool(react.disabled).is_true()  # (the owner they're talking with isn't on stage)
	assert_str(str(react.card["note"])).contains("talking with them")
	assert_bool(_button(board, "triple").disabled).is_false()


func test_the_crew_have_the_desk() -> void:
	var part := _part()
	var crew := Autopilot.new()
	part.autopilot = func(): return crew
	var board := _board(part)
	board.crew_running = true
	board.refresh()
	for each in board.buttons.get_children():
		assert_bool((each as Button).disabled).is_true()
	assert_str(str(_button(board, "replay").card["note"])).contains("The crew are at the desk")
	assert_bool(board.call_trope("replay")).is_false()
	assert_bool(part.desk_press("pd", "replay")).is_false()  # (a player's press, the crew at the desk)
	assert_bool(part.desk_press("crew", "replay")).is_true()
	part.playing.end(false)
