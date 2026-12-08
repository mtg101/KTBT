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
const Plants = preload("res://scripts/rules/plants.gd")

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
	for words in [Replays.TITLE, "×0.5 슬로우", "카메라"] + Replays.MWOYA:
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


func test_the_desk_s_replay_then_a_minute_s_wait_for_them_all() -> void:
	var part := _part(_recorder(120))
	assert_str(part.desk_refusal("replay")).is_empty()
	assert_bool(part.desk_press()).is_true()  # (nobody followed: whoever spoke last, the owner)
	assert_str(str(_events[0][1]["how"])).is_equal("desk")
	assert_str(str(_events[0][1]["trope"])).is_equal("replay")
	assert_str(str(_events[0][1]["who"])).is_equal("Park Mi-sook")
	assert_str(part.playing.line.text).is_equal("THE OWNER «Good for you.»")
	assert_str(part.desk_refusal("freeze")).is_equal("waiting")
	assert_int(part.wait_left()).is_greater(0)
	part.playing.end(true)
	assert_bool(part.night.held).is_false()
	assert_int(int(part.night.stats.replays["skipped"])).is_equal(1)
	assert_bool(part.desk_press("pd", "triple")).is_false()  # (one wait for them all)
	assert_int(int(part.night.stats.replays["waiting"])).is_equal(1)
	part._desk_ready_ms = 0  # (the minute up)
	assert_int(part.wait_left()).is_equal(0)
	assert_bool(part.desk_press("pd", "freeze")).is_true()
	assert_str(str(_events[1][1]["trope"])).is_equal("freeze")
	assert_int(int(part.night.stats.replays["freeze"])).is_equal(1)
	part.playing.end(false)


## The camera board's other tricks (8 Dec): on whoever the camera's on, the reaction's box on
## whoever they've been talking with, the pupil earthquake only on the owner's face.
func test_the_desk_s_tricks_need_a_face_or_a_listener() -> void:
	var part := _part(_recorder(120))
	part.camera_who = func(): return "Kim Ji-ho"
	var facts := part.desk_facts("Kim Ji-ho")
	assert_str(str(facts["said"])).is_equal("I quit today.")
	assert_array(facts["with"]).is_equal(["Park Mi-sook"])
	assert_str(part.desk_refusal("pupil")).is_equal("no_face")  # (a customer: their back's to the camera)
	assert_str(part.desk_refusal("reaction")).is_equal("no_listener")  # (the owner's not on stage)
	assert_str(part.desk_refusal("rewind")).is_equal("no_such")  # (the show's own)
	assert_bool(part.desk_press("pd", "pupil")).is_false()
	assert_int(int(part.night.stats.replays["desk_no_face"])).is_equal(1)
	part.aim = func(who: String) -> Variant: return Vector2(24 + (300 if who == "Kim Ji-ho" else 400), 141 + 150)  # (both on stage)
	assert_str(part.desk_refusal("reaction")).is_empty()
	assert_bool(part.desk_press("pd", "reaction")).is_true()
	assert_str(str(_events[0][1]["trope"])).is_equal("reaction")
	assert_str(_lines[0]).contains("the owner's face in the corner")
	assert_str(part.desk_refusal("replay")).is_equal("waiting")
	part.playing.end(false)
	var owner_part := _part(_recorder(120))
	owner_part.aim = part.aim
	owner_part.camera_who = func(): return "Park Mi-sook"
	assert_str(owner_part.desk_refusal("pupil")).is_empty()
	assert_bool(owner_part.desk_press("pd", "pupil")).is_true()
	assert_str(str(_events[1][1]["trope"])).is_equal("pupil")
	owner_part.playing.end(false)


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


# --- The camera's tropes (Stage 3) ----------------------------------------------------------------

func test_a_big_moment_plays_as_its_mood_suits() -> void:
	assert_str(Replays.style_for(SHOCK, false, true)).is_equal("triple")
	assert_str(Replays.style_for({"mood": "awkward", "size": 4}, false, true)).is_equal("rewind")
	assert_str(Replays.style_for({"mood": "funny", "size": 4}, false, true)).is_equal("freeze")
	assert_str(Replays.style_for(SAD, false, true)).is_equal("reaction")
	assert_str(Replays.style_for(SAD, false, false)).is_equal("replay")
	assert_str(Replays.style_for({"mood": "warm", "size": 4}, true, true)).is_equal("bite_triple")  # (just after their first dish)
	assert_str(Replays.style_for(SAD, true, false)).is_equal("replay")  # (not a happy one: not the bite's)


func test_one_at_a_time_never_two_in_a_minute_two_of_each() -> void:
	assert_str(Replays.trope_refusal(0, -1, 5000)).is_equal("")
	assert_str(Replays.trope_refusal(0, 1000, 30000)).is_equal("too_close")
	assert_str(Replays.trope_refusal(0, 1000, 62000)).is_equal("")
	assert_str(Replays.trope_refusal(2, -1, 5000)).is_equal("too_many")
	assert_str(Replays.cctv_time(23 * 60 + 41.12, "2026-12-05")).is_equal("2026-12-05 23:41:07")
	assert_str(Replays.cctv_time(24 * 60 + 12.5, "2026-12-05")).is_equal("2026-12-05 00:12:30")


func test_each_trope_s_beats() -> void:
	var frames := _frames(96)
	var at := Vector2(300, 60)
	var frame := Vector2i(624, 127)
	var bite := Replays.trope_beats("first_bite", frames, 24, {}, at, frame)
	assert_str(str(bite[0]["caption"])).is_equal(Replays.BITE_CAPTION)
	assert_float(Replays.length(bite, 24)).is_equal_approx(6.0, 0.01)  # (2 seconds at a third)
	var great := Replays.trope_beats("bite_triple", frames, 24, {}, at, frame)
	assert_array(great.map(func(b): return b["caption"])).is_equal(Replays.BITE_CAPTIONS)
	var freeze := Replays.trope_beats("freeze", frames, 24, {}, at, frame)
	assert_str(str(freeze[0]["stamp"])).is_equal("정지")
	assert_float(Replays.length(freeze, 24)).is_equal_approx(4.0 + Replays.FREEZE_HOLD, 0.01)  # (2 seconds at half, then held)
	var rewind := Replays.trope_beats("rewind", frames, 24, {}, at, frame)
	assert_int(rewind.size()).is_equal(2)
	assert_bool(bool(rewind[0]["reverse"])).is_true()
	assert_str(str(rewind[1]["caption"])).is_equal(Replays.REWIND_CAPTION)
	assert_float(Replays.length(rewind, 24)).is_equal_approx(2.5 / 4.0 + 5.0, 0.01)  # (rewound at 4x, then at half)
	var box := Replays.trope_beats("reaction", frames, 24, SAD, at, frame, Vector2(500, 60))
	assert_that((box[0]["box"]["crop"] as Rect2i).size).is_equal(Replays.BOX_CROP)
	assert_int(int(box[0]["box"]["lag"])).is_equal(12)
	assert_str(str(box[0]["caption"])).is_equal("눈물주의")
	assert_bool(Replays.trope_beats("reaction", frames, 24, SAD, at, frame)[0].has("box")).is_false()  # (nobody listening)
	var cctv := Replays.trope_beats("cctv", frames, 24, {}, at, frame)
	assert_str(str(cctv[0]["look"])).is_equal("cctv")
	assert_float(Replays.length(cctv, 24)).is_equal_approx(4.0, 0.01)  # (at full speed)
	assert_int(Replays.BOX_SCREEN.x % Replays.BOX_CROP.x).is_equal(0)  # (whole pixels)
	assert_float(float(Replays.BOX_SCREEN.x) / Replays.BOX_CROP.x).is_equal(float(Replays.BOX_SCREEN.y) / Replays.BOX_CROP.y)  # (the same zoom both ways)


func test_the_tropes_korean_explained() -> void:
	var words: Array = [Replays.BITE_CAPTION, Replays.REWIND_CAPTION, Replays.CCTV_CAPTION, Replays.FREEZE_STAMP] + Replays.BITE_CAPTIONS
	for trope in Replays.TROPES:
		words.append(str(Replays.TROPES[trope]["title"]))
	for each in words:
		assert_str(Glossary.hangul_tips(str(each))).not_contains("Korean, in Hangul")


func test_the_screen_rewinds_then_plays_again() -> void:
	var screen := ReplayScreen.new()
	screen.time_scale = 0.01
	var frames := _frames(60)
	screen.setup(Replays.trope_beats("rewind", frames, 24, {}, Vector2(300, 60), Vector2i(624, 127)), 24, "Ji-ho", "I'm a dentist.", "01:12", "rewind")
	add_child(screen)
	assert_str(screen.tag.text).is_equal("◀◀ REW")
	assert_float(screen.picture.texture.get_image().get_pixel(0, 0).r).is_greater(0.9)  # (the newest frame first: backwards)
	assert_str((screen.title.get_child(0) as Label).text).is_equal(Replays.TROPES["rewind"]["title"])
	var ended := []
	screen.finished.connect(func(skipped): ended.append(skipped))
	assert_bool(await _until(func(): return not ended.is_empty() or screen.beat_now() == 1)).is_true()
	if ended.is_empty():
		assert_str(screen.caption.text).is_equal(Replays.REWIND_CAPTION)
	assert_bool(await _until(func(): return not ended.is_empty())).is_true()


func test_the_screen_freezes_with_its_stamp() -> void:
	var screen := ReplayScreen.new()
	screen.time_scale = 0.05
	var sounds := []
	screen.sting = func(sound: String): sounds.append(sound)
	screen.setup(Replays.trope_beats("freeze", _frames(60), 24, {}, Vector2(300, 60), Vector2i(624, 127)), 24, "", "", "01:12", "freeze", {"line": "And that's when Ji-ho said it…"})
	add_child(screen)
	assert_str(screen.line.text).is_equal("And that's when Ji-ho said it…")
	assert_bool(screen.stamp.visible).is_false()
	assert_bool(await _until(func(): return not is_instance_valid(screen) or screen.frozen())).is_true()
	if is_instance_valid(screen):
		assert_bool(screen.stamp.visible).is_true()
	assert_array(sounds).contains(["screen_stamp"])


func test_the_screen_s_reaction_box_and_cctv() -> void:
	var screen := ReplayScreen.new()
	screen.setup(Replays.trope_beats("reaction", _frames(60), 24, SAD, Vector2(300, 60), Vector2i(624, 127), Vector2(500, 60)), 24, "Ji-ho", "I miss her.", "01:12", "reaction", {"box_name": "the owner"})
	add_child(screen)
	assert_bool(screen.box.get_parent().visible).is_true()
	assert_that(screen.box.texture.get_size()).is_equal(Vector2(Replays.BOX_CROP))
	assert_str(screen.box_name.text).is_equal("THE OWNER")
	assert_bool(screen.cctv.visible).is_false()
	screen.end(true)
	var cam := ReplayScreen.new()
	cam.setup(Replays.trope_beats("cctv", _frames(60), 24, {}, Vector2(300, 60), Vector2i(624, 127)), 24, "", "", "01:12", "cctv", {"timestamp": "2026-12-05 23:41:07", "line": ""})
	add_child(cam)
	assert_bool(cam.cctv.visible).is_true()
	assert_str((cam.cctv.get_node("Timestamp") as Label).text).is_equal("2026-12-05 23:41:07")
	assert_str(cam.tag.text).is_equal("")  # (its own ● REC, not twice)
	assert_str((cam.cctv.get_node("Rec") as Label).text).is_equal("● REC")
	assert_bool(cam.box.get_parent().visible).is_false()
	cam.end(true)


func test_someone_s_first_dish_gets_the_first_bite() -> void:
	var part := _part(_recorder(120))
	part.on_event("dish_served", {"name": "Kim Ji-ho", "dish": "tteokbokki", "food_served": 2}, null, Vector2(-1, -1))  # (not their first)
	assert_array(_events).is_empty()
	part.on_event("dish_served", {"name": "Kim Ji-ho", "dish": "tteokbokki", "food_served": 1}, null, Vector2(-1, -1))
	assert_bool(await _until(func(): return part.playing != null)).is_true()
	assert_str(str(_events[0][1]["trope"])).is_equal("first_bite")
	assert_bool(part.playing.sparkle.visible).is_true()
	assert_str(part.playing.line.text).is_equal("JI-HO · the first bite of the tteokbokki")
	assert_array(_stings).contains(["tv_munch"])
	assert_str(str(_lines[0])).starts_with("첫 입: Ji-ho's first bite of the tteokbokki")
	assert_bool(await _until(func(): return part.playing == null)).is_true()
	assert_int(int(part.night.stats.replays["first_bite"])).is_equal(1)
	# Another within the minute: none, counted.
	part.on_event("dish_served", {"name": "Lee Min-ho", "dish": "odeng", "food_served": 1}, null, Vector2(-1, -1))
	assert_int(int(part.night.stats.replays["first_bite_too_close"])).is_equal(1)
	assert_str(part.night.stats.replays_text()).contains("tropes: the first bite 1").contains("within the minute 1")


func test_a_great_first_bite_three_times() -> void:
	var part := _part(_recorder(120))
	part._first_dish["Kim Ji-ho"] = _clock - 5.0
	part.on_event("big_moment", {"who": "Kim Ji-ho", "mood": "warm", "size": 4, "hangul": "감동", "said": "This is my mum's recipe."}, null, Vector2(-1, -1))
	assert_bool(await _until(func(): return part.playing != null)).is_true()
	assert_str(str(_events[0][1]["trope"])).is_equal("bite_triple")
	assert_int(part.playing.beats.size()).is_equal(3)
	assert_str(part.playing.caption.text).is_equal("첫 입…")
	part.playing.end(true)


func test_big_moments_rewound_frozen_or_with_the_reaction_box() -> void:
	for mood_trope in [["awkward", "rewind"], ["funny", "freeze"], ["sad", "reaction"]]:
		_events.clear()
		var part := _part(_recorder(120))
		part.aim = _two_on_stage
		part.on_event("big_moment", {"who": "Kim Ji-ho", "mood": mood_trope[0], "size": 4, "hangul": "어색…", "said": "I'm a dentist.", "with": ["Park Mi-sook"]}, null, Vector2(-1, -1))
		assert_bool(await _until(func(): return part.playing != null)).is_true()
		assert_str(str(_events[0][1]["trope"])).is_equal(mood_trope[1])
		if mood_trope[1] == "reaction":
			assert_str(part.playing.box_name.text).is_equal("THE OWNER")
			assert_that((part.playing.beats[0]["box"]["crop"] as Rect2i).get_center()).is_equal(Vector2i(200, 50 - int(Replays.FACE_UP)))  # (close on their face)
		if mood_trope[1] == "freeze":
			assert_str(part.playing.line.text).is_equal("And that's when Ji-ho said it…")
		part.playing.end(true)
		assert_int(int(part.night.stats.replays[mood_trope[1]])).is_equal(1)


func test_the_bill_fight_frozen_and_the_cat_on_cctv() -> void:
	var part := _part(_recorder(120))
	part.on_event("bill_fight", {"name": "Kim Ji-ho", "friend": "Lee Min-ho", "loser": "Lee Min-ho"}, null, Vector2(-1, -1))
	assert_bool(await _until(func(): return part.playing != null)).is_true()
	assert_str(str(_events[0][1]["trope"])).is_equal("freeze")
	assert_str(part.playing.line.text).is_equal("And that's when Ji-ho and Min-ho both grabbed for the bill…")
	part.playing.end(true)
	var cat := _part(_recorder(120))
	cat.on_event("cat_stole", {"cat": "Dubu", "name": "Kim Ji-ho", "dish": "odeng"}, null, Vector2(-1, -1))
	assert_bool(await _until(func(): return cat.playing != null)).is_true()
	assert_str(str(_events[-1][1]["trope"])).is_equal("cctv")
	assert_bool(cat.playing.cctv.visible).is_true()
	assert_str(str(_lines[-1])).is_equal("관찰카메라: Dubu caught on CCTV, on the way to Ji-ho's plate.")
	assert_array(_stings).contains(["tv_tiptoe"])
	cat.playing.end(true)


func test_the_cookie_kept_at_closing_played_at_3am() -> void:
	var rec := _recorder(120)
	var part := _part(rec)
	part.cat_at = func(): return Vector2(24 + 500, 141 + 100)
	part.keep_cookie()
	rec.frames.clear()  # (the recorder stopping lets its frames go: the cookie's kept its own)
	rec.stamps.clear()
	var played := [null]
	var playing_it := func(): played[0] = await part.play_cookie()
	playing_it.call()
	assert_object(part.playing).is_not_null()
	assert_str((part.playing.title.get_child(0) as Label).text).is_equal(Replays.TROPES["cookie"]["title"])
	assert_int((part.playing.beats[0]["frames"] as Array).size()).is_equal(roundi(Replays.TROPE_SECONDS["cookie"] * 24))
	var on_cat := Replays.crop(Replays.to_art(Vector2(24 + 500, 141 + 100), Vector2(24, 141), Recorder.PIXEL), Vector2i(624, 127), Replays.TRIPLE_CROPS[0])
	assert_that(part.playing.beats[0]["crop"]).is_equal(on_cat)  # (on the cat, wide)
	assert_str(part.playing.line.text).is_equal("")
	assert_array(_stings).contains(["tv_lonely"])
	assert_str(str(_lines[-1])).contains("쿠키 영상").contains("the cat")
	assert_array(_events).is_empty()  # (not a replay of the night's: the night's over)
	assert_bool(part.night.held).is_false()
	assert_bool(await _until(func(): return played[0] != null)).is_true()
	assert_bool(played[0]).is_true()
	assert_int(int(part.night.stats.replays["cookie"])).is_equal(1)
	assert_str(part.night.stats.tropes_text()).contains("the cookie 1")
	# Played once: another call, none (counted).
	assert_bool(await part.play_cookie()).is_false()
	assert_int(int(part.night.stats.replays["cookie_none"])).is_equal(1)


func test_the_cookie_on_the_owner_or_none() -> void:
	var part := _part(_recorder(120))
	part.aim = _two_on_stage
	part.keep_cookie()  # (no cat about: the owner)
	assert_str(str(part._cookie["on"])).is_equal("the owner")
	var empty := _part(_recorder(3))
	empty.keep_cookie()  # (too few frames: none kept)
	assert_bool(await empty.play_cookie()).is_false()
	assert_int(int(empty.night.stats.replays["cookie_none"])).is_equal(1)


func test_the_pupil_earthquakes_beats() -> void:
	var quake := Replays.trope_beats("pupil", _frames(120), 24, {}, Vector2(300, 60), Vector2i(624, 127))
	assert_int(quake.size()).is_equal(2)
	assert_that((quake[0]["crop"] as Rect2i).size).is_equal(Replays.TRIPLE_CROPS[1])  # (the crash in)
	assert_float(float(quake[0]["speed"])).is_equal(Replays.CRASH_SPEED)
	assert_that((quake[1]["crop"] as Rect2i).size).is_equal(Replays.EYES_CROP)  # (their eyes)
	assert_bool(bool(quake[1]["quake"])).is_true()
	assert_str(str(quake[1]["caption"])).is_equal(Replays.PUPIL_CAPTION)
	assert_float(Replays.length(quake, 24)).is_less_equal(1.5)  # (a second, no more)
	assert_int(Replays.SCREEN.x % Replays.EYES_CROP.x).is_equal(0)  # (whole pixels)
	assert_float(float(Replays.SCREEN.x) / Replays.EYES_CROP.x).is_equal(float(Replays.SCREEN.y) / Replays.EYES_CROP.y)
	var awkward := {"mood": "awkward", "size": 4}
	assert_str(Replays.style_for(awkward, false, false, true)).is_equal("pupil")  # (the owner, facing us)
	assert_str(Replays.style_for(awkward, false, false, false)).is_equal("rewind")  # (a customer: their back)


func test_the_owner_caught_on_camera() -> void:
	var part := _part(_recorder(120))
	part.aim = _two_on_stage
	part.on_event("owner_noticed_camera", {"name": "Park Mi-sook"}, null, Vector2(-1, -1))
	assert_bool(await _until(func(): return part.playing != null)).is_true()
	assert_str(str(_events[0][1]["trope"])).is_equal("pupil")
	var eyes := Replays.to_art(Vector2(624, 291), Vector2(24, 141), Recorder.PIXEL) - Vector2(0, Replays.EYES_UP)
	assert_that(part.playing.beats[1]["crop"]).is_equal(Replays.crop(eyes, Vector2i(624, 127), Replays.EYES_CROP))
	assert_str(part.playing.line.text).is_equal("THE OWNER · CAUGHT ON CAMERA")
	assert_str(part.playing.tag.text).is_equal("")  # (no beat counter: one moment)
	assert_array(_stings).contains(["tv_dugeun"])
	assert_str(str(_lines[-1])).is_equal("동공지진: the owner's eyes as they spot the camera.")
	assert_bool(await _until(func(): return part.playing == null or part.playing.beat_now() == 1)).is_true()
	if part.playing != null:
		assert_float(float(part.playing._look.get_shader_parameter("quake"))).is_equal(1.0)
		assert_str(part.playing.caption.text).is_equal(Replays.PUPIL_CAPTION)
	assert_bool(await _until(func(): return part.playing == null)).is_true()
	assert_int(int(part.night.stats.replays["pupil"])).is_equal(1)
	assert_str(part.night.stats.tropes_text()).contains("pupil earthquake 1")


func test_an_awkward_moment_of_the_owners_their_eyes_or_none_off_stage() -> void:
	var part := _part(_recorder(120))
	part.aim = _two_on_stage
	part.on_event("big_moment", {"who": "Park Mi-sook", "mood": "awkward", "size": 4, "hangul": "어색…", "said": "I never said that."}, null, Vector2(-1, -1))
	assert_bool(await _until(func(): return part.playing != null)).is_true()
	assert_str(str(_events[0][1]["trope"])).is_equal("pupil")
	assert_str(str(_lines[-1])).is_equal("동공지진: the owner's eyes, caught out.")
	part.playing.end(true)
	var away := _part(_recorder(120))  # (the owner's not on stage: no eyes to zoom to)
	assert_bool(away.play("auto", "Park Mi-sook", {}, 1.0, "pupil")).is_false()
	assert_int(int(away.night.stats.replays["pupil_no_face"])).is_equal(1)


func test_the_break_once_a_night_on_a_size_5() -> void:
	assert_bool(Replays.breaks({"size": 5}, false)).is_true()
	assert_bool(Replays.breaks({"size": 5}, true)).is_false()  # (once a night)
	assert_bool(Replays.breaks({"size": 4, "mood": "shock"}, false)).is_false()
	for words in [Replays.BREAK_TITLE, Replays.BREAK_AD_TAG, str(Replays.TROPES["reveal"]["title"])]:
		assert_str(Glossary.hangul_tips(words)).not_contains("Korean, in Hangul")


func test_after_the_break_the_ad_then_the_reveal() -> void:
	var part := _part(_recorder(120))
	part.night.events.emit_event("plant_played", 90.0, {"card": "ppl", "name": "Kim Ji-ho", "what": str(Plants.SPONSORS["dalbit_taxi"]["what"])})
	part.on_event("big_moment", {"who": "Kim Ji-ho", "mood": "shock", "size": 5, "hangul": "헐!", "said": "I got in. I actually got in to the academy."}, null, Vector2(-1, -1))
	assert_bool(await _until(func(): return part.on_break != null)).is_true()
	assert_bool(part.night.held).is_true()
	assert_str((part.on_break.caption as Label).text).is_equal(Replays.BREAK_TITLE)
	assert_str(part.on_break.line.text).is_equal("JI-HO «I got in. I actually—»")
	assert_array(_stings).contains(["dun"])
	assert_str(str(_lines[-1])).is_equal("잠시 후 공개: at the height of Ji-ho's moment, the show cuts to a break. A word from Dalbit Taxi.")
	var screen = part.on_break
	assert_bool(await _until(func(): return not is_instance_valid(screen) or screen.on_ad())).is_true()
	if is_instance_valid(screen):
		assert_str(screen.ad_line.text).is_equal(str(Plants.SPONSORS["dalbit_taxi"]["ad"]))  # (tonight's sponsor: the PPL card's)
	assert_array(_stings).contains(["sponsor"])
	assert_bool(await _until(func(): return part.playing != null)).is_true()
	assert_str(str(_events[-1][1]["trope"])).is_equal("reveal")
	assert_int(part.playing.beats.size()).is_equal(3)
	assert_bool(part.night.held).is_true()
	part.playing.end(true)
	assert_bool(part.night.held).is_false()
	assert_int(int(part.night.stats.replays["break"])).is_equal(1)
	assert_str(part.night.stats.tropes_text()).contains("after the break 1")
	# Another size 5 tonight: its replay, no break.
	part._last_ms = -1
	part._last_auto_at = -1.0
	part.on_event("big_moment", {"who": "Kim Ji-ho", "mood": "shock", "size": 5, "hangul": "헐!", "said": "Again!"}, null, Vector2(-1, -1))
	assert_bool(await _until(func(): return part.playing != null or part.on_break != null)).is_true()
	assert_object(part.on_break).is_null()
	part.playing.end(true)


func test_skip_the_break_and_the_sponsor_before_the_card() -> void:
	var part := _part(_recorder(120))
	assert_bool(Plants.SPONSORS.values().has(part.sponsor_tonight())).is_true()  # (no PPL yet: one of them)
	part.on_event("big_moment", {"who": "Kim Ji-ho", "mood": "sad", "size": 5, "hangul": "눈물주의", "said": "She's gone."}, null, Vector2(-1, -1))
	assert_bool(await _until(func(): return part.on_break != null)).is_true()
	part.on_break.skip.pressed.emit()
	assert_bool(await _until(func(): return part.playing != null)).is_true()  # (skipped: straight to the reveal)
	assert_int(int(part.night.stats.replays["break_skipped"])).is_equal(1)
	part.playing.end(true)
	assert_bool(part.night.held).is_false()


## Ji-ho and the owner on stage (the window's points), nobody else.
func _two_on_stage(who: String) -> Variant:
	if who == "Kim Ji-ho":
		return Vector2(324, 291)
	if who == "Park Mi-sook":
		return Vector2(624, 291)
	return null


func _until(condition: Callable) -> bool:
	for _k in 300:
		if condition.call():
			return true
		await get_tree().process_frame
	return false
