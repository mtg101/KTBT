extends GdUnitTestSuite
## Tests for the instant replays: the rules (scripts/rules/replays.gd), the screen
## (scripts/ui/replay_screen.gd) on made-up frames, and the part (scripts/bar/replays.gd) on a
## made-up night with a made-up recorder (headless there's no screen to record). The desk's button
## on a real night is in test_visit.gd.

const Replays = preload("res://scripts/rules/replays.gd")
const ReplayScreen = preload("res://scripts/ui/replay_screen.gd")
const ReplaysPart = preload("res://scripts/bar/replays.gd")
const Recorder = preload("res://scripts/bar/recorder.gd")
const Night = preload("res://scripts/bar/night.gd")
const NightEvents = preload("res://scripts/bar/night_events.gd")
const NightStats = preload("res://scripts/bar/night_stats.gd")
const Autopilot = preload("res://scripts/bar/autopilot.gd")
const Glossary = preload("res://scripts/rules/glossary.gd")

const SHOCK := {"who": "Kim Ji-ho", "mood": "shock", "size": 4, "hangul": "헐!", "said": "You kept it?"}
const SAD := {"who": "Kim Ji-ho", "mood": "sad", "size": 4, "hangul": "눈물주의", "said": "I miss her."}

var _events: Array = []
var _lines: Array = []
var _stings: Array = []
var _clock := 100.0


func before_test() -> void:
	_events = []
	_lines = []
	_stings = []
	_clock = 100.0


func _frames(count: int, size := Vector2i(624, 127)) -> Array:
	var out := []
	for k in count:
		var image := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
		image.fill(Color(k / float(count), 0.2, 0.4))
		out.append(image)
	return out


func _recorder(frames: int) -> Recorder:
	var rec := Recorder.new()
	rec.size = Vector2i(624, 127)
	rec.fps = 24
	var images := _frames(frames)
	for k in images.size():
		rec.keep(images[k], 10.0 + k / 24.0)
	return rec


func _part(rec: Recorder) -> ReplaysPart:
	var night := Night.new()
	night.events = NightEvents.new()
	night.owner = {"name": "Park Mi-sook"}
	night.said = [{"speaker": "Kim Ji-ho", "text": "I quit today."}, {"speaker": "Park Mi-sook", "text": "Good for you."}]
	var host := Control.new()
	add_child(host)
	auto_free(host)
	var part := ReplaysPart.new()
	part.night = night
	part.host = host
	part.recorder = func(): return rec
	part.stage_at = func(): return Vector2(24, 141)
	part.aim = func(who: String) -> Variant:
		if who == "Kim Ji-ho":
			return Vector2(24 + 300, 141 + 150)
		return null
	part.camera_who = func(): return ""
	part.clock = func(): return _clock
	part.event = func(kind: String, facts: Dictionary): _events.append([kind, facts])
	part.narrate = func(text: String): _lines.append(text)
	part.sting = func(sound: String): _stings.append(sound)
	part.scaled = func(seconds: float) -> float: return seconds * 0.01
	return part


# --- The rules -----------------------------------------------------------------------------------

func test_a_big_moment_replayed_by_itself_three_a_night_apart() -> void:
	assert_str(Replays.auto_refusal(SAD, 0, -1.0, 100.0)).is_equal("")
	assert_str(Replays.auto_refusal({"size": 3}, 0, -1.0, 100.0)).is_equal("small")
	assert_str(Replays.auto_refusal(SAD, 3, -1.0, 100.0)).is_equal("too_many")
	assert_str(Replays.auto_refusal(SAD, 1, 90.0, 100.0)).is_equal("too_soon")
	assert_str(Replays.auto_refusal(SAD, 1, 70.0, 100.0)).is_equal("")


func test_the_triple_for_a_shock_or_the_biggest() -> void:
	assert_bool(Replays.triple(SHOCK)).is_true()
	assert_bool(Replays.triple(SAD)).is_false()
	assert_bool(Replays.triple({"mood": "funny", "size": 5})).is_true()
	assert_array(Replays.triple_captions(SHOCK)).is_equal(["뭐야?", "뭐야??", "뭐야???"])
	assert_array(Replays.triple_captions({"mood": "funny", "hangul": "빵 터짐", "size": 5})).is_equal(["빵 터짐", "빵 터짐!", "빵 터짐!!"])


func test_the_crops_whole_art_pixels_inside_the_frame() -> void:
	for crop_size in [Replays.CROP] + Replays.TRIPLE_CROPS:
		assert_int(Replays.SCREEN.x % (crop_size as Vector2i).x).is_equal(0)  # (a whole zoom: crisp pixels)
		assert_int(Replays.SCREEN.y % (crop_size as Vector2i).y).is_equal(0)
		assert_float(float(Replays.SCREEN.x) / (crop_size as Vector2i).x).is_equal(float(Replays.SCREEN.y) / (crop_size as Vector2i).y)  # (the same zoom both ways)
	var frame := Vector2i(624, 127)
	assert_that(Replays.crop(Vector2(300, 60), frame)).is_equal(Rect2i(220, 15, 160, 90))
	assert_that(Replays.crop(Vector2(5, 5), frame)).is_equal(Rect2i(0, 0, 160, 90))  # (kept inside)
	assert_that(Replays.crop(Vector2(620, 126), frame)).is_equal(Rect2i(464, 37, 160, 90))
	assert_that(Replays.to_art(Vector2(324, 291), Vector2(24, 141), 3)).is_equal(Vector2(100, 50))


func test_the_beats_slowed() -> void:
	var frames := _frames(72)
	var one := Replays.beats(frames, 24, SAD, Vector2(300, 60), Vector2i(624, 127), false)
	assert_int(one.size()).is_equal(1)
	assert_str(str(one[0]["caption"])).is_equal("눈물주의")
	assert_float(Replays.length(one, 24)).is_equal_approx(6.0, 0.01)  # (3 seconds at half speed)
	var three := Replays.beats(frames, 24, SHOCK, Vector2(300, 60), Vector2i(624, 127), true)
	assert_int(three.size()).is_equal(3)
	assert_int((three[0]["frames"] as Array).size()).is_equal(24)  # (the last second)
	assert_bool(three[0]["frames"][-1] == frames[-1]).is_true()
	assert_int((three[0]["crop"] as Rect2i).size.x).is_greater((three[2]["crop"] as Rect2i).size.x)  # (closer each time)
	assert_float(Replays.length(three, 24)).is_equal_approx(6.0, 0.01)


func test_the_line_under_it_on_one_row() -> void:
	assert_str(Replays.short_line("You kept it?")).is_equal("You kept it?")
	var long := "I keep thinking about last time. They said: here, keep the change, I'll come back when things are better. How's all that now?"
	var cut := Replays.short_line(long)
	assert_int(cut.length()).is_less_equal(Replays.LINE_MOST)
	assert_str(cut).ends_with("…").starts_with("I keep thinking")
	assert_str(cut).not_contains("better")


func test_its_korean_explained() -> void:
	for words in [Replays.TITLE, "×0.5 슬로우", ReplaysPart.BUTTON] + Replays.MWOYA:
		assert_str(Glossary.hangul_tips(str(words))).not_contains("Korean, in Hangul")


# --- The screen ----------------------------------------------------------------------------------

func test_the_screen_plays_its_beats_and_ends() -> void:
	var screen := ReplayScreen.new()
	screen.time_scale = 0.01
	screen.setup(Replays.beats(_frames(48), 24, SHOCK, Vector2(300, 60), Vector2i(624, 127), true), 24, "Ji-ho", "You kept it?", "01:12")
	add_child(screen)
	var ended := []
	screen.finished.connect(func(skipped): ended.append([skipped, screen.beat_now()]))
	assert_str(screen.caption.text).is_equal("뭐야?")
	assert_str(screen.tag.text).contains("1/3")
	assert_str(screen.line.text).is_equal("JI-HO «You kept it?»")
	assert_that(screen.picture.texture.get_size()).is_equal(Vector2(224, 126))
	assert_that(screen.picture.size).is_equal(Vector2(Replays.SCREEN))
	for _k in 120:
		if not ended.is_empty():
			break
		await get_tree().process_frame
	assert_array(ended).is_equal([[false, 2]])  # (all three beats, then it frees itself)


func test_skip_ends_it() -> void:
	var screen := ReplayScreen.new()
	screen.setup(Replays.beats(_frames(48), 24, SAD, Vector2(300, 60), Vector2i(624, 127), false), 24, "", "", "01:12")
	add_child(screen)
	var ended := []
	screen.finished.connect(func(skipped): ended.append(skipped))
	screen.skip.pressed.emit()
	assert_array(ended).is_equal([true])


# --- The part --------------------------------------------------------------------------------------

func test_a_shock_replayed_three_times_the_night_held() -> void:
	var part := _part(_recorder(120))
	part.on_event("big_moment", SHOCK, null, Vector2(-1, -1))
	assert_bool(await _until(func(): return part.playing != null)).is_true()
	assert_bool(part.night.held).is_true()
	assert_int(part.playing.beats.size()).is_equal(3)
	assert_that((part.playing.beats[1]["crop"] as Rect2i).get_center()).is_equal(Vector2i(100, 50 + int(Replays.AIM_DOWN)))  # (on Ji-ho's face)
	assert_array(_stings).contains(["whoosh"])
	assert_str(str(_events[0][0])).is_equal("replay")
	assert_bool(bool(_events[0][1]["triple"])).is_true()
	assert_str(str(_lines[0])).contains("다시 보기").contains("Ji-ho's moment").contains("three times over")
	assert_bool(await _until(func(): return part.playing == null)).is_true()
	assert_bool(part.night.held).is_false()
	assert_int(int(part.night.stats.replays["auto"])).is_equal(1)
	assert_int(int(part.night.stats.replays["triple"])).is_equal(1)
	assert_str(part.night.stats.replays_text()).contains("Replays: 1 (by itself 1")


func test_too_soon_too_many_too_small_or_no_frames_none() -> void:
	var part := _part(_recorder(120))
	part.on_event("big_moment", {"who": "Kim Ji-ho", "size": 3}, null, Vector2(-1, -1))
	assert_int(int(part.night.stats.replays["small"])).is_equal(1)
	part.on_event("big_moment", SAD, null, Vector2(-1, -1))
	assert_bool(await _until(func(): return part.playing == null and int(part.night.stats.replays.get("auto", 0)) == 1)).is_true()
	_clock += 5.0
	part.on_event("big_moment", SAD, null, Vector2(-1, -1))
	assert_int(int(part.night.stats.replays["too_soon"])).is_equal(1)
	var empty := _part(_recorder(3))
	assert_bool(empty.play("auto", "Kim Ji-ho", SAD, Replays.AUTO_SECONDS)).is_false()
	assert_int(int(empty.night.stats.replays["no_frames"])).is_equal(1)
	assert_bool(empty.night.held).is_false()


func test_the_desk_s_button_then_a_minute_s_wait() -> void:
	var part := _part(_recorder(120))
	var button := part.make_button()
	auto_free(button)
	assert_str(button.text).is_equal(ReplaysPart.BUTTON)
	assert_bool(part.desk_press()).is_true()  # (nobody followed: whoever spoke last, the owner)
	assert_str(str(_events[0][1]["how"])).is_equal("desk")
	assert_str(str(_events[0][1]["who"])).is_equal("Park Mi-sook")
	assert_str(part.playing.line.text).is_equal("THE OWNER «Good for you.»")
	assert_bool(button.disabled).is_true()
	assert_str(button.text).starts_with("▶ 0:")
	part.playing.end(true)
	assert_bool(part.night.held).is_false()
	assert_int(int(part.night.stats.replays["skipped"])).is_equal(1)
	assert_bool(part.desk_press()).is_false()  # (still waiting)
	assert_int(int(part.night.stats.replays["waiting"])).is_equal(1)


func test_the_crew_have_the_desk() -> void:
	var part := _part(_recorder(120))
	var crew := Autopilot.new()
	part.autopilot = func(): return crew
	assert_bool(part.desk_press("pd")).is_false()
	assert_bool(part.desk_press("crew")).is_true()
	assert_int(int(part.night.stats.replays["crew"])).is_equal(1)
	part.playing.end(false)


func test_the_crews_pd_presses_it_now_and_then() -> void:
	var crew := Autopilot.new("replays")
	crew.set_hours({"open": 21 * 60, "close": 27 * 60})
	var pressed := 0
	for minute in range(21 * 60, 27 * 60):
		if crew.replay_due(float(minute)):
			pressed += 1
	assert_int(pressed).is_between(1, 6)
	assert_int(int(crew.counts["replays"])).is_equal(pressed)


func _until(condition: Callable) -> bool:
	for _k in 300:
		if condition.call():
			return true
		await get_tree().process_frame
	return false
