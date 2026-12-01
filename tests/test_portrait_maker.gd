extends GdUnitTestSuite
## Tests for scripts/ai/portrait_maker.gd: the workflow filled in as the helper fills it, ComfyUI's
## folder read from the settings or tools/comfyui_path.txt, pictures made and split, and a face
## redrawn in its TV moods with each mood's best seed picked (here from the test's own pictures,
## Hooks.fake_comfy, the library's reaction faces in tests/support/reactions: the suite never
## needs ComfyUI).

const PortraitMaker = preload("res://scripts/ai/portrait_maker.gd")
const PortraitSplit = preload("res://scripts/rules/portrait_split.gd")
const AiSettings = preload("res://scripts/ai/ai_settings.gd")
const Hooks = preload("res://scripts/test_hooks.gd")
const PortraitRules = preload("res://scripts/rules/portraits.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const NightStats = preload("res://scripts/bar/night_stats.gd")

const FIXTURE := "res://tests/support/portraits/portrait_w_20s_long_8000.png"


func after_test() -> void:
	Hooks.fake_comfy = []
	Hooks.fake_upload_refused = false
	AiSettings.override = {}
	DebugLog.everything_to_console = false
	DebugLog.printed = []


func _workflow() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(PortraitMaker.WORKFLOW))


func test_the_workflow_is_filled_in_as_the_helper_fills_it() -> void:
	var base := _workflow()
	var filled := PortraitMaker.workflow_for(base, "a portrait", 81230, 768, 960, "ktbt/faces/owner")
	var by_type := {}
	for id in filled:
		by_type[str(filled[id]["class_type"]) + "|" + str(filled[id].get("_meta", {}).get("title", ""))] = filled[id]["inputs"]
	assert_str(str(by_type["CLIPTextEncode|CLIP Text Encode (Positive Prompt)"]["text"])).is_equal("a portrait")
	assert_int(by_type["RandomNoise|RandomNoise"]["noise_seed"]).is_equal(81230)
	assert_int(by_type["PrimitiveInt|Width"]["value"]).is_equal(768)
	assert_int(by_type["PrimitiveInt|Height"]["value"]).is_equal(960)
	assert_str(str(by_type["SaveImage|Save Image"]["filename_prefix"])).is_equal("ktbt/faces/owner")
	assert_bool(by_type["EmptyFlux2LatentImage|Empty Flux 2 Latent"]["batch_size"] is int).override_failure_message("JSON's floats left as floats").is_true()
	assert_bool(by_type["EmptyFlux2LatentImage|Empty Flux 2 Latent"]["width"] is Array).override_failure_message("a link overwritten").is_true()
	assert_str(str(_workflow()["77:92"]["inputs"]["text"])).is_not_equal("a portrait")  # (the exported one isn't changed)
	assert_dict(PortraitMaker.workflow_for({"1": {"class_type": "SaveImage", "inputs": {}}}, "x", 1, 8, 8, "p")).is_empty()  # (no prompt box)


func test_comfyuis_folder_comes_from_the_settings_and_must_have_its_python() -> void:
	assert_str(PortraitMaker.clean_path("  \"C:\\AI\\ComfyUI_windows_portable\\\"  \nsecond line")).is_equal("C:\\AI\\ComfyUI_windows_portable")
	assert_str(PortraitMaker.clean_path("")).is_empty()
	var folder := ProjectSettings.globalize_path("user://test_comfy")
	DirAccess.make_dir_recursive_absolute(folder.path_join("python_embeded"))
	AiSettings.override = {"comfyui": folder}
	assert_str(PortraitMaker.comfy_folder()).is_empty()  # (no Python in it)
	FileAccess.open(folder.path_join("python_embeded/python.exe"), FileAccess.WRITE).close()
	assert_str(PortraitMaker.comfy_folder()).is_equal(folder)
	DirAccess.remove_absolute(folder.path_join("python_embeded/python.exe"))
	DirAccess.remove_absolute(folder.path_join("python_embeded"))
	DirAccess.remove_absolute(folder)


func test_pictures_are_made_and_split_and_counted() -> void:
	Hooks.fake_comfy = [Image.load_from_file(ProjectSettings.globalize_path(FIXTURE)), "not a picture"]
	var maker = auto_free(PortraitMaker.new())
	add_child(maker)
	assert_str(await maker.open()).is_empty()
	var shown: Array = []  # (each picture that came out, handed on for the summary page)
	maker.picture_made.connect(func(pic: Image, who: String, mood: String): shown.append([pic != null, who, mood]))
	var made: Array = await maker.make("a portrait", "owner", 3, 500)
	maker.close()
	assert_int(made.size()).is_equal(2)  # (the second "picture" failed, and the rest carried on)
	assert_array(shown).is_equal([[true, "owner", ""], [true, "owner", ""]])  # (casting photos: no mood; the failed one not shown)
	assert_array(made.map(func(m): return m["seed"])).is_equal([500, 502])
	var split: Dictionary = made[0]["split"]
	assert_object(split["layer"]).is_not_null()
	assert_int((split["layer"] as Image).get_width()).is_equal(PortraitSplit.W)
	assert_float(made[0]["score"]).is_equal(float(split["score"]))
	assert_int(maker.counts["made"]).is_equal(2)
	assert_int(maker.counts["failed"]).is_equal(1)
	assert_bool(maker.counts.has("started")).is_false()  # (nothing started, so nothing to stop)
	assert_bool(maker.counts.has("seconds")).is_true()


func test_a_test_pictures_split_is_kept_and_the_same_as_a_fresh_one() -> void:
	Hooks.kept_splits = {}
	Hooks.fake_comfy = [Image.load_from_file(ProjectSettings.globalize_path(FIXTURE))]
	var maker = auto_free(PortraitMaker.new())
	add_child(maker)
	assert_str(await maker.open()).is_empty()
	var made: Array = await maker.make("a portrait", "owner", 2, 700)
	var fresh: Dictionary = made[0]["split"]
	var kept: Dictionary = made[1]["split"]
	assert_bool(fresh.get("kept", false)).override_failure_message("the first one wasn't split").is_false()
	assert_bool(kept.get("kept", false)).override_failure_message("the second one was split again").is_true()
	for part in ["part", "step", "score", "shares", "resized"]:
		assert_that(kept[part]).override_failure_message("kept %s isn't the fresh one's" % part).is_equal(fresh[part])
	assert_bool((kept["layer"] as Image).get_data() == (fresh["layer"] as Image).get_data()).override_failure_message("kept layer isn't the fresh one's").is_true()
	# What's handed back is a copy: drawing on it leaves the kept one alone.
	(kept["layer"] as Image).fill(Color.RED)
	var again: Array = await maker.make("a portrait", "owner", 1, 702)
	assert_bool((again[0]["split"]["layer"] as Image).get_data() == (fresh["layer"] as Image).get_data()).override_failure_message("the kept layer was changed").is_true()
	# Scored as someone else (glasses and balding asked for, and not there): the same split, its own score.
	var other: Array = await maker.make("a portrait", "m_50s_balding_glasses", 1, 703)
	maker.close()
	var theirs: Dictionary = other[0]["split"]
	assert_bool(theirs.get("kept", false)).is_true()
	assert_float(float(theirs["score"])).is_equal(PortraitSplit.score(fresh["part"], "m_50s_balding_glasses"))
	assert_float(float(theirs["score"])).is_greater(float(fresh["score"]))
	assert_int(Hooks.kept_splits.size()).is_equal(1)
	Hooks.kept_splits = {}


# --- Their moods (redraw) ---------------------------------------------------------------------

const REACTIONS := "res://tests/support/reactions/"
const CALM := REACTIONS + "portrait_m_40s_side_part_8902.png"
const NEAR_SCORE := 0.005  # (test_reaction_split's: Godot's Lanczos isn't PIL's)


func _picture(path: String) -> Image:
	return Image.load_from_file(ProjectSettings.globalize_path(path))


func _mood_pictures(mood: String, first: int) -> Array:
	return [_picture(REACTIONS + "react_m_40s_side_part_%s_%d.png" % [mood, first]), _picture(REACTIONS + "react_m_40s_side_part_%s_%d.png" % [mood, first + 1])]


func _inputs(workflow: Dictionary, type: String) -> Dictionary:
	for id in workflow:
		if str(workflow[id]["class_type"]) == type:
			return workflow[id]["inputs"]
	return {}


func test_the_edit_workflow_is_given_the_picture_it_redraws() -> void:
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PortraitMaker.EDIT_WORKFLOW))
	var filled := PortraitMaker.workflow_for(base, "Same person, sad", 41410, 768, 960, "ktbt/faces/owner_sad", "ktbt/ktbt_owner_calm.png")
	assert_str(str(_inputs(filled, "LoadImage")["image"])).is_equal("ktbt/ktbt_owner_calm.png")
	assert_str(str(_inputs(filled, "CLIPTextEncode")["text"])).is_equal("Same person, sad")
	assert_int(_inputs(filled, "RandomNoise")["noise_seed"]).is_equal(41410)
	assert_str(str(_inputs(filled, "SaveImage")["filename_prefix"])).is_equal("ktbt/faces/owner_sad")
	assert_bool(_inputs(filled, "EmptyFlux2LatentImage")["width"] is Array).override_failure_message("the size is the picture's (a link), not overwritten").is_true()
	assert_str(str(_inputs(base, "LoadImage")["image"])).is_not_equal("ktbt/ktbt_owner_calm.png")  # (the exported one isn't changed)
	assert_dict(PortraitMaker.workflow_for(_workflow(), "x", 1, 8, 8, "p", "ktbt/a.png")).is_empty()  # (a reference, and no Load Image to give it to)
	# Redrawn at the face's own size (768 x 960), not the exported 1 megapixel (~1.36 times the pixels).
	assert_float(float(_inputs(base, "ImageScaleToTotalPixels")["megapixels"])).is_equal(1.0)
	assert_float(float(_inputs(filled, "ImageScaleToTotalPixels")["megapixels"])).is_equal_approx(768 * 960 / 1000000.0, 0.000001)


func test_comfyui_started_early_is_waited_for_and_not_started_twice() -> void:
	# Started as the owner's invented (visit.gd _start_comfy_early), so its start-up overlaps the AI
	# making the bar; open() at the faces step only waits for what's left of it.
	Hooks.fake_comfy = [Image.load_from_file(ProjectSettings.globalize_path(FIXTURE))]
	DebugLog.everything_to_console = true
	var maker = auto_free(PortraitMaker.new())
	add_child(maker)
	maker.launch()
	maker.launch()  # (once)
	assert_str(await maker.open()).is_empty()
	assert_bool(bool(maker.counts.get("early", false))).is_true()
	assert_bool(maker.counts.has("waited_ms")).is_true()
	assert_bool(bool(maker.counts.get("fake", false))).is_true()
	assert_int(DebugLog.printed.filter(func(line): return "starting ComfyUI early" in str(line)).size()).is_equal(1)
	assert_int(DebugLog.printed.filter(func(line): return "ComfyUI was started early" in str(line)).size()).is_equal(1)
	assert_int((await maker.make("a portrait", "owner", 1, 500)).size()).is_equal(1)
	assert_int(int(maker.counts["made"])).is_equal(1)  # (the counts launch() began carry on)
	maker.close()
	assert_str(PortraitMaker.time_text({"made": 1, "failed": 0, "early": true, "waited_ms": 4200, "seconds": 9})).is_equal("1 pictures · started early, 4.2s waited for it · 9s in all")
	# Not launched: open() starts it there and then, as before.
	var plain = auto_free(PortraitMaker.new())
	add_child(plain)
	assert_str(await plain.open()).is_empty()
	assert_bool(plain.counts.has("early")).is_false()
	plain.close()


func test_a_face_is_redrawn_in_its_moods_and_each_moods_best_seed_picked() -> void:
	var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(REACTIONS + "expected.json"))
	Hooks.fake_comfy = _mood_pictures("shock", 41400) + _mood_pictures("sad", 41410) + _mood_pictures("sweet", 41420)
	var maker = auto_free(PortraitMaker.new())
	add_child(maker)
	assert_str(await maker.open()).is_empty()
	DebugLog.everything_to_console = true
	DebugLog.printed = []
	var shown: Array = []  # (each picture handed on for the summary page, with its mood)
	maker.picture_made.connect(func(_pic: Image, who: String, mood: String): shown.append("%s %s" % [who, mood]))
	var moods: Dictionary = await maker.redraw(_picture(CALM), "owner", false, ["shock", "sad", "sweet"], 2, 41400)
	maker.close()
	assert_array(shown).is_equal(["owner shock", "owner shock", "owner sad", "owner sad", "owner sweet", "owner sweet"])
	# Noted: the upload, each picture (who, mood, seed, made in, split in, score) and each mood's pick.
	var noted := "\n".join(DebugLog.printed)
	assert_str(noted).contains("Faces: the calm picture sent up as ktbt/ktbt_owner_calm.png")
	assert_str(noted).contains("Faces: owner, sad, seed 41410: made in ").contains("split in ").contains("score ")
	assert_str(noted).contains("Faces: owner, sweet: seed 41421 picked")
	assert_array(moods.keys()).contains_exactly(["shock", "sad", "sweet"])
	for mood in moods:
		var pick: Dictionary = moods[mood]
		assert_int(int(pick["seed"])).override_failure_message("%s's pick isn't the Python's" % mood).is_equal(int(expected["picks"][mood]))
		assert_int(pick["scores"].size()).is_equal(2)
		for pic_seed in pick["scores"]:
			var want := float(expected["pictures"]["react_m_40s_side_part_%s_%d.png" % [mood, pic_seed]]["score"])
			assert_float(float(pick["scores"][pic_seed])).override_failure_message("%s %d scored %.3f, the Python's %.3f" % [mood, pic_seed, pick["scores"][pic_seed], want]).is_equal_approx(want, NEAR_SCORE)
		assert_int((pick["split"]["layer"] as Image).get_width()).is_equal(PortraitSplit.W)
		assert_object(pick["picture"]).is_not_null()
	# What would have been queued: the edit workflow, the calm picture as its reference, each mood's words and seeds.
	assert_int(maker.sent.size()).is_equal(6)
	var seeds: Array = []
	for k in maker.sent.size():
		var workflow: Dictionary = maker.sent[k]
		var mood: String = ["shock", "sad", "sweet"][int(k / 2.0)]
		assert_str(str(_inputs(workflow, "LoadImage")["image"])).is_equal("ktbt/ktbt_owner_calm.png")
		assert_str(str(_inputs(workflow, "CLIPTextEncode")["text"])).is_equal(PortraitRules.react_prompt(mood, false))
		seeds.append(int(_inputs(workflow, "RandomNoise")["noise_seed"]))
	assert_array(seeds).is_equal([41400, 41401, 41410, 41411, 41420, 41421])
	assert_int(maker.counts["made"]).is_equal(6)
	assert_int(maker.counts["uploads"]).is_equal(1)


func test_one_seed_a_mood_and_a_second_only_when_it_scores_badly() -> void:
	# The game's way (visit.gd passes MOOD_CLEAN_ENOUGH): a mood's two seeds were never more than
	# 0.03 apart, so the second's only made when the first scores worse than retry_over.
	# shock 41400 scores 0.180 (kept), sad 41410 0.422 (over 0.3: 41411 too, 0.125, picked).
	Hooks.fake_comfy = [_picture(REACTIONS + "react_m_40s_side_part_shock_41400.png"), _picture(REACTIONS + "react_m_40s_side_part_sad_41410.png"), _picture(REACTIONS + "react_m_40s_side_part_sad_41411.png")]
	var maker = auto_free(PortraitMaker.new())
	add_child(maker)
	assert_str(await maker.open()).is_empty()
	DebugLog.everything_to_console = true
	DebugLog.printed = []
	var moods: Dictionary = await maker.redraw(_picture(CALM), "owner", false, ["shock", "sad"], 2, 41400, 0.3)
	assert_array(moods.keys()).contains_exactly(["shock", "sad"])
	assert_int(int(moods["shock"]["seed"])).is_equal(41400)
	assert_int(moods["shock"]["scores"].size()).is_equal(1)
	assert_int(int(moods["sad"]["seed"])).is_equal(41411)
	assert_array(moods["sad"]["scores"].keys()).contains_exactly([41410, 41411])
	assert_array(maker.order).is_equal(["ask 41400", "split", "ask 41410", "split", "split", "ask 41411", "split"])  # (the retry asked for once it's known it's needed)
	assert_int(maker.counts["made"]).is_equal(3)
	assert_int(maker.counts["retries"]).is_equal(1)
	assert_str("\n".join(DebugLog.printed)).contains("Faces: owner, sad: scored 0.42").contains("over 0.30, so seed 41411 too")
	# A first picture that doesn't come out is tried again too; never more than seeds.
	Hooks.fake_comfy = ["not a picture", _picture(REACTIONS + "react_m_40s_side_part_sad_41411.png")]
	maker.order = []
	var again: Dictionary = await maker.redraw(_picture(CALM), "owner", false, ["sad"], 2, 500, 0.3)
	assert_int(int(again["sad"]["seed"])).is_equal(501)
	assert_int(maker.counts["retries"]).is_equal(2)
	Hooks.fake_comfy = ["not a picture"]
	var none: Dictionary = await maker.redraw(_picture(CALM), "owner", false, ["sad"], 2, 500, 0.3)
	assert_str(str(none["sad"].get("failed", ""))).is_equal("the test's picture wasn't one")  # (two tries, then the calm face)
	assert_int(maker.counts["retries"]).is_equal(3)
	maker.close()


func test_a_mood_that_fails_says_why_and_the_rest_carry_on() -> void:
	Hooks.fake_comfy = ["not a picture", "not a picture"] + _mood_pictures("sweet", 41420)
	var maker = auto_free(PortraitMaker.new())
	add_child(maker)
	assert_str(await maker.open()).is_empty()
	var moods: Dictionary = await maker.redraw(_picture(CALM), "regular_minji", true, ["sad", "bored", "sweet"], 2, 500)
	assert_str(str(moods["sad"].get("failed", ""))).is_equal("the test's picture wasn't one")
	assert_str(str(moods["bored"].get("failed", ""))).contains("no face for the mood bored")
	assert_int(int(moods["sweet"]["seed"])).is_between(520, 521)  # (sweet's seeds still its own: the third mood's)
	assert_str(str(_inputs(maker.sent[0], "CLIPTextEncode")["text"])).contains("same glasses")
	assert_int(maker.counts["failed"]).is_equal(2)
	# Nothing to try: the upload refused, no edit workflow, no calm picture. The calm face is kept.
	Hooks.fake_upload_refused = true
	assert_dict(await maker.redraw(_picture(CALM), "owner", false, ["sad"], 2, 500)).is_empty()
	assert_str(maker.last_error).contains("refused the calm picture")
	Hooks.fake_upload_refused = false
	assert_dict(await maker.redraw(null, "owner", false, ["sad"], 2, 500)).is_empty()
	assert_str(maker.last_error).contains("no calm picture")
	var fresh = auto_free(PortraitMaker.new())
	add_child(fresh)
	fresh.edit_workflow = "res://tools/art/no_such_workflow.json"
	assert_str(await fresh.open()).is_empty()
	assert_dict(await fresh.redraw(_picture(CALM), "owner", false, ["sad"], 2, 500)).is_empty()
	assert_str(fresh.last_error).contains("no edit workflow")
	maker.close()
	fresh.close()
	assert_int(maker.counts["redraws_failed"]).is_equal(2)


func test_each_picture_is_asked_for_before_the_last_ones_split() -> void:
	# So ComfyUI makes the next picture while the CPU splits this one (it sat idle half the time).
	Hooks.fake_comfy = [Image.load_from_file(ProjectSettings.globalize_path(FIXTURE))]
	var maker = auto_free(PortraitMaker.new())
	add_child(maker)
	assert_str(await maker.open()).is_empty()
	var made: Array = await maker.make("a portrait", "owner", 3, 500)
	assert_int(made.size()).is_equal(3)
	assert_array(maker.order).is_equal(["ask 500", "ask 501", "split", "ask 502", "split", "split"])
	# The moods too, from one mood to the next, the calm picture's split while the first is made.
	Hooks.fake_comfy = _mood_pictures("shock", 41400) + _mood_pictures("sad", 41410)
	maker.order = []
	var moods: Dictionary = await maker.redraw(_picture(CALM), "owner", false, ["shock", "sad"], 2, 41400)
	maker.close()
	assert_array(moods.keys()).contains_exactly(["shock", "sad"])
	assert_array(maker.order).is_equal(["ask 41400", "split", "ask 41401", "split", "ask 41410", "split", "ask 41411", "split", "split"])


func test_stopped_soon_the_picture_being_made_is_finished_and_kept_and_no_more_asked_for() -> void:
	# The PD's "Do it another time": the first picture out, the second's already asked for (made
	# while the first's split), so it's finished and kept; the third never asked for.
	Hooks.fake_comfy = [Image.load_from_file(ProjectSettings.globalize_path(FIXTURE))]
	var maker = auto_free(PortraitMaker.new())
	add_child(maker)
	assert_str(await maker.open()).is_empty()
	DebugLog.everything_to_console = true
	DebugLog.printed = []
	maker.picture_made.connect(func(_pic: Image, _who: String, _mood: String): maker.stop_soon(), CONNECT_ONE_SHOT)
	var made: Array = await maker.make("a portrait", "owner", 3, 500)
	assert_array(made.map(func(m): return m["seed"])).is_equal([500, 501])
	assert_array(maker.order).is_equal(["ask 500", "ask 501", "split", "split"])
	assert_bool(maker.counts["stopped_early"]).is_true()
	assert_str("\n".join(DebugLog.printed)).contains("Faces: asked to stop: the picture being made is finished, no more asked for")
	# The moods the same: shock's two seeds finished (the second in flight), sad never asked for.
	var fresh = auto_free(PortraitMaker.new())
	add_child(fresh)
	Hooks.fake_comfy = _mood_pictures("shock", 41400) + _mood_pictures("sad", 41410)
	assert_str(await fresh.open()).is_empty()
	fresh.picture_made.connect(func(_pic: Image, _who: String, _mood: String): fresh.stop_soon(), CONNECT_ONE_SHOT)
	var moods: Dictionary = await fresh.redraw(_picture(CALM), "owner", false, ["shock", "sad"], 2, 41400)
	assert_array(moods.keys()).contains_exactly(["shock"])
	assert_array(moods["shock"]["scores"].keys()).contains_exactly([41400, 41401])
	assert_array(fresh.order).is_equal(["ask 41400", "split", "ask 41401", "split", "split"])
	# Stopped part-way through a mood (its second seed a retry, never asked for): its one picture kept.
	var third = auto_free(PortraitMaker.new())
	add_child(third)
	Hooks.fake_comfy = [_picture(REACTIONS + "react_m_40s_side_part_sad_41410.png")]  # (0.422: over 0.3, a retry wanted)
	assert_str(await third.open()).is_empty()
	third.picture_made.connect(func(_pic: Image, _who: String, _mood: String): third.stop_soon(), CONNECT_ONE_SHOT)
	var part: Dictionary = await third.redraw(_picture(CALM), "owner", false, ["sad"], 2, 41410, 0.3)
	assert_int(int(part["sad"]["seed"])).is_equal(41410)
	assert_int(part["sad"]["scores"].size()).is_equal(1)
	maker.close()
	fresh.close()
	third.close()


func test_comfyuis_own_time_is_read_from_its_history() -> void:
	var entry := {"status": {"status_str": "success", "messages": [["execution_start", {"prompt_id": "a", "timestamp": 1000}],
		["execution_cached", {"nodes": [], "timestamp": 1001}], ["execution_success", {"prompt_id": "a", "timestamp": 10500}]]}}
	assert_int(PortraitMaker.comfy_ms(entry)).is_equal(9500)
	assert_int(PortraitMaker.comfy_ms({})).is_equal(-1)
	assert_int(PortraitMaker.comfy_ms({"status": {"messages": [["execution_start", {"timestamp": 1000}]]}})).is_equal(-1)  # (not finished)
	assert_int(PortraitMaker.comfy_ms({"status": {"messages": ["junk", [1]]}})).is_equal(-1)
	assert_float(PortraitMaker._took({"ms": 9500, "asked": 0})).is_equal(9.5)
	# Noted when it closes: where the gap's time went.
	assert_str(PortraitMaker.time_text({"made": 30, "failed": 1, "gpu_ms": 300200, "first_ms": 30100, "split_ms": 55800, "start_ms": 12000, "seconds": 340})).is_equal(
		"31 pictures, 300.2s on the GPU (the first 30.1s: the model loading) · splits 55.8s, alongside the next picture · ComfyUI started in 12.0s · 340s in all")
	assert_str(PortraitMaker.time_text({"made": 2, "failed": 0, "seconds": 3})).is_equal("2 pictures · 3s in all")


func test_a_picture_given_up_on_is_found_in_comfyuis_queue_and_the_gpu_noted() -> void:
	# 26 Nov: a picture past PICTURE_SECONDS was left queued, and each next one waited behind it.
	var queue := {"queue_running": [[7, "abc", {}]], "queue_pending": [[8, "def", {}], [9, "ghi", {}]]}
	assert_str(PortraitMaker.queue_place(queue, "abc")).is_equal("running")
	assert_str(PortraitMaker.queue_place(queue, "ghi")).is_equal("waiting")
	assert_str(PortraitMaker.queue_place(queue, "zzz")).is_empty()
	assert_str(PortraitMaker.queue_place({}, "abc")).is_empty()
	assert_str(PortraitMaker.queue_place({"queue_running": "junk", "queue_pending": [["x"]]}, "abc")).is_empty()
	# The GPU's free memory, noted as the pictures start.
	var gb := 1024 * 1024 * 1024
	assert_str(PortraitMaker.gpu_text({"devices": [{"vram_total": 12 * gb, "vram_free": 3 * gb}]})).is_equal("3.0 of 12.0 GB free on the GPU")
	assert_str(PortraitMaker.gpu_text({})).is_empty()
	assert_str(PortraitMaker.gpu_text({"devices": [{"name": "cpu"}]})).is_empty()
	# Counted in the notes and the night's stats.
	assert_str(PortraitMaker.time_text({"made": 2, "failed": 1, "cancelled": 1, "seconds": 3})).is_equal("3 pictures · 1 given up on and taken off ComfyUI · 3s in all")
	assert_str(NightStats.comfy_text({"made": 2, "failed": 1, "cancelled": 1})).contains("(1 given up on)")


## ComfyUI's started with its memory switches (its dynamic VRAM loader off so the text encoder's
## kept at 8 bits, no RAM pinned, 1.5 GB kept back: so a 12 GB card holds it all, 29 Nov); a
## version that doesn't know some says so in its error log, read here (it's started again without
## just those); the night stats say which, and whether Ollama really let go of the GPU first.
func test_comfyui_starts_with_its_memory_switches() -> void:
	var line := PortraitMaker.start_line("C:/ComfyUI", "C:/KTBT/logs/", PortraitMaker.MEMORY_SWITCHES)
	assert_str(line).contains("main.py --windows-standalone-build --disable-auto-launch --disable-dynamic-vram --fp8_e4m3fn-text-enc --disable-pinned-memory --reserve-vram 1.5 > ")
	assert_array(PortraitMaker.kept_switches(PortraitMaker.MEMORY_SWITCHES, "--disable-dynamic-vram")).is_equal(["--fp8_e4m3fn-text-enc", "--disable-pinned-memory", "--reserve-vram", "1.5"])
	assert_array(PortraitMaker.kept_switches(PortraitMaker.MEMORY_SWITCHES, "--reserve-vram 1.5")).is_equal(["--disable-dynamic-vram", "--fp8_e4m3fn-text-enc", "--disable-pinned-memory"])
	assert_str(NightStats.comfy_text({"started": true, "stopped": true, "switches": "some", "refused": "--disable-dynamic-vram"})).contains("(memory switches some REFUSED: --disable-dynamic-vram)")
	assert_str(line).contains("\"C:\\ComfyUI\\python_embeded\\python.exe\"").contains("C:\\KTBT\\logs\\comfyui_errors.log")
	assert_str(PortraitMaker.start_line("C:/ComfyUI", "C:/KTBT/logs/", [])).contains("--disable-auto-launch > ")
	assert_str(PortraitMaker.refused_switches("usage: main.py [-h]\nmain.py: error: unrecognized arguments: --disable-pinned-memory\n")).is_equal("--disable-pinned-memory")
	assert_str(PortraitMaker.refused_switches("Total VRAM 12288 MB\nTraceback: CUDA out of memory")).is_empty()
	assert_str(NightStats.comfy_text({"started": true, "stopped": true, "start_ms": 12000, "switches": "on"})).is_equal(" · ComfyUI started in 12.0s and stopped (memory switches on)")
	assert_str(NightStats.comfy_text({"started": true, "stopped": true, "switches": "refused"})).contains("(memory switches REFUSED: started without them)")
	assert_str(NightStats.comfy_text({"started": true, "stopped": true, "ollama_gone": true, "ollama_ms": 1500})).contains(" · Ollama let go in 1.5s")
	assert_str(NightStats.comfy_text({"started": true, "stopped": true, "ollama_gone": false, "ollama_ms": 10200})).contains(" · Ollama STILL LOADED after 10s")


## The 8-bit text encoder file (tools/make_small_text_encoder.bat's) is used whenever it's in
## ComfyUI's models/text_encoders, the full-size one otherwise: both workflows given it, ComfyUI
## started without the old loader's switch with it (the file's already small), and noted and
## counted which (29 Nov: the full one left the PC crawling, a picture never finished).
func test_the_8_bit_text_encoder_is_used_when_its_there() -> void:
	var folder := ProjectSettings.globalize_path("user://test_comfy_te")
	var encoders := folder.path_join("ComfyUI/models/text_encoders")
	DirAccess.make_dir_recursive_absolute(encoders)
	assert_str(PortraitMaker.text_encoder_in(folder)).is_equal(PortraitMaker.TEXT_ENCODER)
	assert_str(PortraitMaker.text_encoder_in("")).is_equal(PortraitMaker.TEXT_ENCODER)
	assert_str(PortraitMaker.text_encoder_note(folder, PortraitMaker.TEXT_ENCODER)).contains("FULL SIZE").contains("make_small_text_encoder.bat")
	var small := FileAccess.open(encoders.path_join(PortraitMaker.SMALL_TEXT_ENCODER), FileAccess.WRITE)
	small.store_buffer(PackedByteArray([1, 2, 3, 4]))
	small.close()
	assert_str(PortraitMaker.text_encoder_in(folder)).is_equal(PortraitMaker.SMALL_TEXT_ENCODER)
	assert_str(PortraitMaker.text_encoder_note(folder, PortraitMaker.SMALL_TEXT_ENCODER)).is_equal("qwen_3_4b_fp8.safetensors, the 8-bit copy, 0.0 GB")
	DirAccess.remove_absolute(encoders.path_join(PortraitMaker.SMALL_TEXT_ENCODER))
	for each in [encoders, folder.path_join("ComfyUI/models"), folder.path_join("ComfyUI"), folder]:
		DirAccess.remove_absolute(each)
	# Both workflows' text encoder loader given the file, the exported ones left as they were.
	for path in [PortraitMaker.WORKFLOW, PortraitMaker.EDIT_WORKFLOW]:
		var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		var given := PortraitMaker.with_text_encoder(base, PortraitMaker.SMALL_TEXT_ENCODER)
		var names := []
		for id in given:
			if str(given[id].get("class_type", "")) == "CLIPLoader":
				names.append(given[id]["inputs"]["clip_name"])
				assert_str(str(base[id]["inputs"]["clip_name"])).is_equal(PortraitMaker.TEXT_ENCODER)
		assert_array(names).is_equal([PortraitMaker.SMALL_TEXT_ENCODER])
		assert_dict(PortraitMaker.with_text_encoder(base, "")).is_equal(base)
	# The old loader's switch with both files (29 Nov, night 23: the dynamic one with the 8-bit
	# file, a picture 42s and the GPU down to 1.4 GB free).
	assert_array(PortraitMaker.switches_for(PortraitMaker.TEXT_ENCODER)).is_equal(PortraitMaker.MEMORY_SWITCHES + PortraitMaker.CACHE_SWITCHES)
	assert_array(PortraitMaker.switches_for(PortraitMaker.SMALL_TEXT_ENCODER)).is_equal(PortraitMaker.MEMORY_SWITCHES + PortraitMaker.CACHE_SWITCHES)
	assert_bool(PortraitMaker.switches_for(PortraitMaker.SMALL_TEXT_ENCODER).has("--disable-dynamic-vram")).is_true()
	# Noted after closing and counted in the night stats: the dynamic loader on is flagged, 8-bit
	# file or not.
	var dynamic := PortraitMaker.loaded_models("DynamicVRAM support detected and enabled\n[INFO] Model Flux2TEModel_ prepared for dynamic VRAM loading. 4400MB Staged.\n")
	assert_str(PortraitMaker.loaded_text(dynamic, true)).contains("DYNAMIC VRAM loader ON").not_contains("FULL SIZE")
	assert_str(NightStats.comfy_text({"started": true, "stopped": true, "te_file": "8-bit", "te_mb": 4400, "dynamic": true})).contains(" · the 8-bit text encoder file · text encoder 4.3 GB · its DYNAMIC VRAM loader ON").not_contains("FULL")
	# ComfyUI counts the 8-bit one at 7.7 GB too (29 Nov, night 23): its dtype says it's 8-bit.
	var eight := PortraitMaker.loaded_models("[INFO] CLIP/text encoder model load device: cuda:0, offload device: cpu, current: cpu, dtype: torch.float8_e4m3fn\r\n[INFO] Requested to load Flux2TEModel_\n[INFO] Model Flux2TEModel_ prepared for dynamic VRAM loading. 7671MB Staged. 0 patches attached.\n")
	assert_str(str(eight["te_dtype"])).is_equal("float8_e4m3fn")
	assert_bool(PortraitMaker.text_encoder_full(eight)).is_false()
	assert_str(PortraitMaker.loaded_text(eight, true)).contains("Flux2TEModel_ 7671 MB (the text encoder at float8_e4m3fn)").not_contains("FULL SIZE")
	assert_str(NightStats.comfy_text({"started": true, "stopped": true, "te_mb": 7671, "te_dtype": "float8_e4m3fn"})).contains(" · text encoder 7.5 GB (at float8_e4m3fn)").not_contains("FULL")
	var full := PortraitMaker.loaded_models("CLIP/text encoder model load device: cuda:0, offload device: cpu, current: cpu, dtype: torch.bfloat16\nRequested to load Flux2TEModel_\nloaded completely; 9531.67 MB usable, 7671.00 MB loaded, full load: True\n")
	assert_bool(PortraitMaker.text_encoder_full(full)).is_true()
	assert_str(PortraitMaker.loaded_text(full)).contains("(the text encoder at bfloat16) (TEXT ENCODER AT FULL SIZE)")
	assert_str(NightStats.comfy_text({"started": true, "stopped": true, "te_file": "full"})).contains(" · the FULL-SIZE text encoder file (no 8-bit copy: tools/make_small_text_encoder.bat)")


## After closing, the notes say what ComfyUI's log says it put on the GPU, and flag a text
## encoder at full size or its dynamic loader on (29 Nov: 7.7 GB, the 8-bit switch ignored, the
## PC crawling); the lowest free on the GPU while making is in the night stats, flagged under 1 GB.
func test_comfyui_log_says_what_it_loaded() -> void:
	var dynamic := "DynamicVRAM support detected and enabled\r\n[INFO] Model Flux2TEModel_ prepared for dynamic VRAM loading. 7671MB Staged. 0 patches attached.\n[INFO] Model Flux2 prepared for dynamic VRAM loading. 3882MB Staged.\n[INFO] Model AutoencoderKL prepared for dynamic VRAM loading. 160MB Staged.\n"
	var loaded := PortraitMaker.loaded_models(dynamic)
	assert_dict(loaded["models"]).is_equal({"Flux2TEModel_": 7671, "Flux2": 3882, "AutoencoderKL": 160})
	assert_int(PortraitMaker.text_encoder_mb(loaded)).is_equal(7671)
	assert_str(PortraitMaker.loaded_text(loaded)).contains("Flux2TEModel_ 7671 MB, Flux2 3882 MB").contains("dynamic VRAM loader ON").contains("TEXT ENCODER AT FULL SIZE")
	var estimated := "Requested to load Flux2TEModel_\nloaded completely; 9531.67 MB usable, 3836.46 MB loaded, full load: True\nRequested to load Flux2\nloaded partially; 5000.00 MB usable, 3500.10 MB loaded, 382.00 MB offloaded\n"
	loaded = PortraitMaker.loaded_models(estimated)
	assert_dict(loaded["models"]).is_equal({"Flux2TEModel_": 3836, "Flux2": 3500})
	assert_str(PortraitMaker.loaded_text(loaded)).not_contains("FULL SIZE").not_contains("dynamic").contains("some only partly on the GPU")
	assert_str(PortraitMaker.loaded_text(PortraitMaker.loaded_models("nothing here"))).is_empty()
	assert_float(PortraitMaker.gpu_free_gb({"devices": [{"vram_free": 1024 * 1024 * 1024 * 2}]})).is_equal_approx(2.0, 0.01)
	assert_float(PortraitMaker.gpu_free_gb({})).is_equal(-1.0)
	var stats := NightStats.comfy_text({"started": true, "stopped": true, "te_mb": 7671, "dynamic": true, "gpu_low_gb": 0.3})
	assert_str(stats).contains(" · text encoder 7.5 GB (FULL SIZE)").contains(" · its DYNAMIC VRAM loader ON").contains(" · GPU lowest free 0.3 GB (SPILLING into the PC's RAM)")
	assert_str(NightStats.comfy_text({"started": true, "stopped": true, "te_mb": 3836, "gpu_low_gb": 2.4})).contains(" · text encoder 3.7 GB · GPU lowest free 2.4 GB").not_contains("FULL").not_contains("SPILLING")


## 30 Nov: ComfyUI stuck (the image model never loaded) or crashed, and the game waited 180s a
## picture, every picture: 9-27 minutes a night for nothing. A picture stuck or gone has ComfyUI
## restarted, once, before the next's asked for; again, and the shoot's ended: make() and redraw()
## hand back what they've done, and nothing more is asked of it.
func test_a_stuck_or_gone_comfyui_is_restarted_once_then_the_shoot_ends() -> void:
	var face := Image.load_from_file(ProjectSettings.globalize_path(FIXTURE))
	Hooks.fake_comfy = [face, "stuck", face, "gone", face]
	var maker = auto_free(PortraitMaker.new())
	add_child(maker)
	assert_str(await maker.open()).is_empty()
	var made: Array = await maker.make("a portrait", "owner", 5, 500)
	assert_array(made.map(func(m): return m["seed"])).is_equal([500, 502])
	assert_array(maker.order.filter(func(each): return each == "restart")).has_size(1)
	assert_int(maker.order.find("restart")).is_less(maker.order.find("ask 502"))  # (restarted before the next was asked for)
	assert_bool(maker.order.has("ask 504")).is_false()  # (nothing asked for once it ended)
	assert_str(maker.ended).contains("gone").contains("again after its restart")
	assert_int(int(maker.counts["restarts"])).is_equal(1)
	assert_int(int(maker.counts["failed"])).is_equal(2)
	assert_array(await maker.make("a portrait", "owner", 3, 600)).is_empty()  # (ended: nothing more)
	assert_dict(await maker.redraw(face, "owner", false, ["sad"], 1, 700)).is_empty()
	assert_str(maker.last_error).is_equal(maker.ended)
	maker.close()
	assert_str(PortraitMaker.time_text(maker.counts)).contains("restarted once").contains("the shoot ended early")
	assert_str(NightStats.comfy_text(maker.counts)).contains(" · ComfyUI STUCK 1 time · ComfyUI GONE (crashed or not answering) 1 time · restarted once · the SHOOT ENDED EARLY")
	# One that was already running isn't ours to restart: the first ends the shoot.
	Hooks.fake_comfy = ["gone", face]
	var theirs = auto_free(PortraitMaker.new())
	add_child(theirs)
	assert_str(await theirs.open()).is_empty()
	theirs.counts["already"] = true
	assert_array(await theirs.make("a portrait", "owner", 3, 500)).is_empty()
	assert_str(theirs.ended).contains("not ours to restart")
	assert_bool(theirs.order.has("restart")).is_false()
	assert_bool(theirs.order.has("ask 501")).is_false()
	theirs.counts.erase("already")  # (else close() asks a real ComfyUI to unload)
	theirs.close()


## redraw(): a mood stuck has ComfyUI restarted and the next mood carries on; again, and it stops
## there, the moods done kept (the ones not reached left out: still wanted).
func test_a_stuck_comfyui_mid_moods_is_restarted_once_and_the_moods_done_kept() -> void:
	Hooks.fake_comfy = [_mood_pictures("shock", 41400)[0], "stuck", _mood_pictures("sweet", 41420)[0], "gone", _mood_pictures("sad", 41410)[0]]
	var maker = auto_free(PortraitMaker.new())
	add_child(maker)
	assert_str(await maker.open()).is_empty()
	var moods: Dictionary = await maker.redraw(_picture(CALM), "owner", false, ["shock", "sad", "sweet", "warm", "funny"], 1, 41400)
	maker.close()
	assert_array(moods.keys()).contains_exactly(["shock", "sad", "sweet", "warm"])  # (funny never reached)
	assert_int(int(moods["shock"]["seed"])).is_equal(41400)
	assert_str(str(moods["sad"].get("failed", ""))).contains("no picture after")
	assert_int(int(moods["sweet"]["seed"])).is_equal(41420)
	assert_str(str(moods["warm"].get("failed", ""))).contains("process is gone")
	assert_array(maker.order.filter(func(each): return each == "restart")).has_size(1)
	assert_str(maker.ended).is_not_empty()


## What ComfyUI's log ended with when it's gone, the PC's memory as it starts (a crash loading the
## weights is often memory running out: night 47), and each start's log kept (only night 47's
## survived); and a "loaded" line goes with its own "Requested to load" only (30 Nov: the text
## encoder's reload read as "AutoencoderKL 7672 MB").
func test_comfyuis_crash_and_the_pcs_memory_are_noted_and_its_logs_kept() -> void:
	var crash := "\u001b[32m[INFO]\u001b[0m Model storage policy: fast_disk=False\nWindows fatal exception: access violation\n\nThread 0x0001 (most recent call first):\n  File \"sd.py\", line 3 in load\n"
	assert_str(PortraitMaker.last_words(crash)).is_equal("Windows fatal exception: access violation")
	assert_str(PortraitMaker.last_words("\u001b[32m[INFO]\u001b[0m Starting server\r\n")).is_equal("[INFO] Starting server")
	assert_str(PortraitMaker.last_words("")).is_empty()
	var memory := PortraitMaker.memory_from("ram 22334455 51463168\r\ncommit 31666666 67000000\r\npagefile 16384 1229 3482\r\n", -1, -1)
	assert_str(str(memory["text"])).is_equal("21.3 of 49.1 GB RAM free · 30.2 of 63.9 GB commit free (RAM and pagefile) · pagefile 16.0 GB (1.2 used, peak 3.4)")
	assert_float(float(memory["pagefile_gb"])).is_equal_approx(16.0, 0.01)
	assert_str(str(PortraitMaker.memory_from("ram 5242880 51463168\ncommit 4194304 67000000\n", -1, -1)["text"])).is_equal("5.0 of 49.1 GB RAM free (LOW) · 4.0 of 63.9 GB commit free (RAM and pagefile) (LOW) · no pagefile")
	var gb := 1024 * 1024 * 1024
	assert_str(str(PortraitMaker.memory_from("", 8 * gb, 16 * gb)["text"])).is_equal("8.0 of 16.0 GB RAM free")  # (Godot's own, without Windows' figures)
	assert_dict(PortraitMaker.memory_from("junk", -1, -1)).is_empty()
	assert_str(NightStats.comfy_text({"started": true, "stopped": true, "ram_free_gb": 5.0, "commit_free_gb": 30.2, "pagefile_gb": 16.0})).contains(" · PC RAM 5.0 GB free (LOW), commit 30.2 GB free, pagefile 16.0 GB")
	# The log's kept under when it was last written, local time.
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var unix := Time.get_unix_time_from_datetime_string("2026-11-30T07:41:49") - bias
	assert_str(PortraitMaker.archive_name("comfyui_errors.log", unix)).is_equal("comfyui_errors_2026-11-30_074149.log")
	var logs := ProjectSettings.globalize_path("user://test_comfy_logs/")
	DirAccess.make_dir_recursive_absolute(logs + "comfyui")
	for k in PortraitMaker.KEEP_LOGS + 2:  # (older ones, past the number kept)
		FileAccess.open(logs + "comfyui/comfyui_errors_2000-01-01_%06d.log" % k, FileAccess.WRITE).store_string("old")
	var file := FileAccess.open(logs + "comfyui_errors.log", FileAccess.WRITE)
	file.store_string(crash)
	file.close()
	FileAccess.open(logs + "comfyui.log", FileAccess.WRITE).close()  # (empty: not kept)
	var maker = auto_free(PortraitMaker.new())
	add_child(maker)
	maker._keep_logs(logs)
	var kept := Array(DirAccess.get_files_at(logs + "comfyui"))
	assert_int(kept.size()).is_equal(PortraitMaker.KEEP_LOGS)
	assert_bool(kept.has("comfyui_errors_2000-01-01_000000.log")).is_false()  # (the oldest gone)
	assert_int(kept.filter(func(each): return not str(each).begins_with("comfyui_errors_2000")).size()).is_equal(1)
	assert_bool(FileAccess.file_exists(logs + "comfyui_errors.log")).is_false()  # (moved, so the next start writes afresh)
	for each in kept:
		DirAccess.remove_absolute(logs + "comfyui/" + str(each))
	DirAccess.remove_absolute(logs + "comfyui.log")
	DirAccess.remove_absolute(logs + "comfyui")
	DirAccess.remove_absolute(logs)
	# A "loaded" line goes with the "Requested to load" just before it, once.
	var reloaded := "Requested to load Flux2TEModel_\nloaded completely; 9000.0 MB usable, 7672.00 MB loaded, full load: True\nRequested to load AutoencoderKL\nloaded completely; 8000.0 MB usable, 160.00 MB loaded, full load: True\nloaded completely; 9000.0 MB usable, 7672.00 MB loaded, full load: True\n"
	assert_dict(PortraitMaker.loaded_models(reloaded)["models"]).is_equal({"Flux2TEModel_": 7672, "AutoencoderKL": 160})


## Where the text encoder runs is picked from the GPU's free memory as the pictures start: on the
## CPU when it won't fit beside the image model (BOTH_ON_CARD_GB: what the card's trial used, 1 Dec,
## and room so Windows never spills), on the card when it will (the 12 GB card, 10.8 free once
## Ollama's let go); each picture's workflow given it, noted and counted; and a picture ComfyUI
## finished with an error says ComfyUI's own words.
func test_the_text_encoder_runs_on_the_cpu_when_the_card_cant_hold_both() -> void:
	assert_float(PortraitMaker.BOTH_ON_CARD_GB).is_equal_approx(10.6, 0.001)  # (the trial's 9.6, and 1 GB so Windows never spills)
	assert_str(PortraitMaker.text_encoder_device(9.5)).is_equal("cpu")
	assert_str(PortraitMaker.text_encoder_device(10.8)).is_equal("default")  # (this PC's card, once Ollama's let go)
	assert_str(PortraitMaker.text_encoder_device(-1.0)).is_equal("cpu")  # (not known: the safe side)
	assert_str(PortraitMaker.text_encoder_device(PortraitMaker.BOTH_ON_CARD_GB)).is_equal("default")
	assert_str(PortraitMaker.text_encoder_device(22.5)).is_equal("default")
	for path in [PortraitMaker.WORKFLOW, PortraitMaker.EDIT_WORKFLOW]:
		var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		assert_str(str(_inputs(PortraitMaker.with_text_encoder_device(base, "cpu"), "CLIPLoader")["device"])).is_equal("cpu")
		assert_str(str(_inputs(base, "CLIPLoader")["device"])).is_equal("default")  # (the exported one left as it was)
		assert_dict(PortraitMaker.with_text_encoder_device(base, "")).is_equal(base)
	# The game's way: open() picks it from the GPU's free memory, and each picture's given it.
	for card_free in [9.5, 22.5]:
		Hooks.fake_comfy = [_picture(REACTIONS + "react_m_40s_side_part_shock_41400.png")]
		var maker = auto_free(PortraitMaker.new())
		add_child(maker)
		maker.start_free_gb = card_free
		maker.te_setting = "auto"
		DebugLog.everything_to_console = true
		DebugLog.printed = []
		assert_str(await maker.open()).is_empty()
		await maker.redraw(_picture(CALM), "owner", false, ["shock"], 1, 41400)
		var cpu: bool = card_free < PortraitMaker.BOTH_ON_CARD_GB
		assert_str(str(_inputs(maker.sent[0], "CLIPLoader")["device"])).is_equal("cpu" if cpu else "default")
		assert_str(str(maker.counts["te_device"])).is_equal("cpu" if cpu else "gpu")
		var noted := "Faces: text encoder on the CPU, only the image model on the card (auto: 9.5 GB free on the GPU, both need 10.6)" if cpu else "Faces: text encoder on the card, beside the image model (auto: 22.5 GB free on the GPU, both need 10.6)"
		assert_str("\n".join(DebugLog.printed)).contains(noted)
		maker.close()
	# The night stats say where.
	assert_str(NightStats.comfy_text({"started": true, "stopped": true, "te_device": "cpu"})).contains(" · text encoder on the CPU")
	assert_str(NightStats.comfy_text({"started": true, "stopped": true, "te_device": "gpu"})).contains(" · text encoder on the card")
	# ComfyUI's own error from a picture's history, its first line.
	var entry := {"status": {"status_str": "error", "messages": [["execution_start", {}], ["execution_error", {"node_type": "CLIPTextEncode", "exception_message": "expected scalar type Float\nbut found Float8"}]]}}
	assert_str(PortraitMaker.history_error(entry)).is_equal("CLIPTextEncode: expected scalar type Float")
	assert_str(PortraitMaker.history_error({"status": {"messages": [["execution_success", {}]]}})).is_empty()
	assert_str(PortraitMaker.history_error({})).is_empty()


## ComfyUI's cache keeps an encoded prompt for reuse (--cache-lru, big enough for a face's 7
## moods: a mood's prompt the second time 3.7s, not 22s; the bench, 1 Dec), on the CPU or the card; its PyTorch's given 4 CPU
## threads as it starts (as fast as 8 at half the CPU); a switch it doesn't know is dropped with
## its value, as the memory switches are.
func test_comfyui_keeps_encoded_prompts_and_starts_with_4_threads() -> void:
	var switches := PortraitMaker.switches_for(PortraitMaker.SMALL_TEXT_ENCODER)
	assert_bool(switches.has("--cache-lru")).is_true()
	assert_int(int(switches[switches.find("--cache-lru") + 1])).is_greater_equal(10 + 9 * 8)  # (it counts nodes: 7 moods' pictures between a face's mood and the next face's, about 9 nodes each)
	assert_array(PortraitMaker.kept_switches(switches, "--cache-lru 150")).is_equal(PortraitMaker.MEMORY_SWITCHES)
	var line := PortraitMaker.start_line("C:/ComfyUI", "C:/KTBT/logs/", switches)
	assert_str(line).contains("--reserve-vram 1.5 --cache-lru 150 > ")
	assert_int(PortraitMaker.CPU_THREADS).is_equal(4)
	assert_str(line).starts_with("@echo off\r\nset OMP_NUM_THREADS=4\r\nset MKL_NUM_THREADS=4\r\ncd /d ")
	assert_int(line.find("MKL_NUM_THREADS")).is_less(line.find("main.py"))


## Where the text encoder runs is a setting (ai_settings.cfg's text_encoder): "cpu" and "card" as
## set (the card with too little free said so: the card's trial, Stage 3b), "auto" from the
## card's total memory before ComfyUI starts (nvidia-smi: an 8 GB card's too small, this PC's 12 GB
## and a 16 GB one aren't), then its free memory once Ollama's let go, which can only move it to
## the CPU; an unknown setting is auto. Noted and counted.
func test_the_text_encoders_place_is_a_setting_and_auto_reads_the_card() -> void:
	assert_dict(PortraitMaker.device_for("cpu", 24.0, 22.5)).is_equal({"device": "cpu", "why": "set to CPU"})
	assert_dict(PortraitMaker.device_for("card", 24.0, 22.5)).is_equal({"device": "default", "why": "set to card"})
	assert_dict(PortraitMaker.device_for("card", 12.0, 9.0)).is_equal({"device": "default", "why": "set to card, though only 9.0 GB free on the GPU, both need 10.6"})
	assert_dict(PortraitMaker.device_for("card", 12.0, 10.8)).is_equal({"device": "default", "why": "set to card"})
	# auto: an 8 GB card's too small; this PC's 12 GB card (10.8 free once Ollama's let go, as on
	# the trial) and a 16 GB one get the card; the free check can still move it to the CPU.
	assert_dict(PortraitMaker.device_for("auto", 8.0, 7.5)).is_equal({"device": "cpu", "why": "auto: a 8.0 GB card, both need 10.6"})
	assert_dict(PortraitMaker.device_for("auto", 12.0, 10.8)).is_equal({"device": "default", "why": "auto: a 12.0 GB card, 10.8 GB free on the GPU, both need 10.6"})
	assert_dict(PortraitMaker.device_for("auto", 16.0, 14.5)).is_equal({"device": "default", "why": "auto: a 16.0 GB card, 14.5 GB free on the GPU, both need 10.6"})
	assert_dict(PortraitMaker.device_for("auto", 12.0, 9.0)).is_equal({"device": "cpu", "why": "auto: a 12.0 GB card, 9.0 GB free on the GPU, both need 10.6"})  # (something else on the card tonight)
	assert_dict(PortraitMaker.device_for("auto", 24.0, 22.5)).is_equal({"device": "default", "why": "auto: a 24.0 GB card, 22.5 GB free on the GPU, both need 10.6"})
	assert_str(str(PortraitMaker.device_for("auto", 24.0, -1.0)["device"])).is_equal("cpu")  # (free not known: the safe side)
	assert_str(str(PortraitMaker.device_for("auto", -1.0, 22.5)["device"])).is_equal("default")  # (the card's size not known: the free decides)
	# nvidia-smi's answer, MiB a card.
	assert_float(PortraitMaker.card_total_from("12288\r\n")).is_equal_approx(12.0, 0.001)
	assert_float(PortraitMaker.card_total_from("24564\n8192\n")).is_equal_approx(23.988, 0.01)
	assert_float(PortraitMaker.card_total_from("NVIDIA-SMI has failed")).is_equal(-1.0)
	assert_float(PortraitMaker.card_total_from("")).is_equal(-1.0)
	# The setting, read as ComfyUI starts; an unknown one is auto.
	AiSettings.override = {"text_encoder": "card"}
	assert_str(str(AiSettings.load_settings()["text_encoder"])).is_equal("card")
	AiSettings.override = {"text_encoder": "gpu"}
	assert_str(str(AiSettings.load_settings()["text_encoder"])).is_equal("auto")
	for setting in ["cpu", "card", "auto"]:
		AiSettings.override = {"text_encoder": setting}
		Hooks.fake_comfy = [_picture(REACTIONS + "react_m_40s_side_part_shock_41400.png")]
		var maker = auto_free(PortraitMaker.new())
		add_child(maker)
		maker.start_free_gb = 22.5
		maker.card_total_gb = 8.0  # (a card too small for both: auto puts it on the CPU)
		DebugLog.everything_to_console = true
		DebugLog.printed = []
		assert_str(await maker.open()).is_empty()
		assert_str(maker.te_setting).is_equal(setting)
		await maker.redraw(_picture(CALM), "owner", false, ["shock"], 1, 41400)
		var on_card: bool = setting == "card"
		assert_str(str(_inputs(maker.sent[0], "CLIPLoader")["device"])).is_equal("default" if on_card else "cpu")
		assert_str(str(maker.counts["te_setting"])).is_equal(setting)
		assert_str("\n".join(DebugLog.printed)).contains({"cpu": "(set to CPU)", "card": "(set to card)", "auto": "(auto: a 8.0 GB card, both need 10.6)"}[setting])
		maker.close()
	# The night stats say where, and why.
	assert_str(NightStats.comfy_text({"started": true, "stopped": true, "te_device": "cpu", "te_setting": "auto"})).contains(" · text encoder on the CPU (auto)")
	assert_str(NightStats.comfy_text({"started": true, "stopped": true, "te_device": "cpu", "te_setting": "cpu"})).contains(" · text encoder on the CPU (set to CPU)")
	assert_str(NightStats.comfy_text({"started": true, "stopped": true, "te_device": "gpu", "te_setting": "card"})).contains(" · text encoder on the card (set to card)")


## Each picture's prompt encoded anew or reused from ComfyUI's cache, read from its /history
## entry (the nodes it didn't run again, "execution_cached"), noted with the picture and counted
## in the night stats; ComfyUI's RAM looked at after each picture (whether the cache makes it climb).
func test_reused_prompts_are_read_from_the_history_and_counted() -> void:
	var base := _workflow()
	assert_str(PortraitMaker.prompt_node(base)).is_equal("77:92")
	var edit: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PortraitMaker.EDIT_WORKFLOW))
	assert_str(PortraitMaker.prompt_node(edit)).is_equal("75:74")
	assert_str(PortraitMaker.prompt_node({})).is_empty()
	var reused := {"status": {"messages": [["execution_start", {"timestamp": 1000}], ["execution_cached", {"nodes": ["77:88", "77:92", "77:87"], "timestamp": 1001}], ["execution_success", {"timestamp": 5000}]]}}
	var encoded := {"status": {"messages": [["execution_start", {"timestamp": 1000}], ["execution_cached", {"nodes": ["77:88", "77:87"], "timestamp": 1001}], ["execution_success", {"timestamp": 25000}]]}}
	assert_int(PortraitMaker.prompt_reused(reused, "77:92")).is_equal(1)
	assert_int(PortraitMaker.prompt_reused(encoded, "77:92")).is_equal(0)
	assert_int(PortraitMaker.prompt_reused({"status": {"messages": [["execution_start", {}], ["execution_success", {}]]}}, "77:92")).is_equal(0)  # (nothing cached: the first picture)
	assert_int(PortraitMaker.prompt_reused({}, "77:92")).is_equal(-1)
	assert_int(PortraitMaker.prompt_reused(reused, "")).is_equal(-1)
	assert_str(PortraitMaker.encode_text({"reused": true})).is_equal(" (prompt reused)")
	assert_str(PortraitMaker.encode_text({"reused": false})).is_equal(" (prompt encoded)")
	assert_str(PortraitMaker.encode_text({})).is_empty()
	assert_str(NightStats.comfy_text({"started": true, "stopped": true, "encoded": 12, "reused": 18})).contains(" · 12 prompts encoded, 18 reused")
	assert_str(NightStats.comfy_text({"started": true, "stopped": true, "encoded": 1, "reused": 0})).contains(" · 1 prompt encoded, 0 reused")
	assert_str(NightStats.comfy_text({"started": true, "stopped": true})).not_contains("encoded")
	# ComfyUI's RAM, its processes' added up.
	assert_float(PortraitMaker.comfy_ram_from("comfy 14066376704\r\ncomfy 1073741824\r\n")).is_equal_approx(14.1, 0.01)
	assert_float(PortraitMaker.comfy_ram_from("")).is_equal(-1.0)
	var faces := {"comfy_ram_first_gb": 13.1, "comfy_ram_last_gb": 13.4, "comfy_ram_peak_gb": 13.6, "comfy_ram_looks": 12}
	assert_str(PortraitMaker.ram_text(faces)).is_equal("13.1 GB at the first look, 13.4 at the last, peak 13.6 (12 looks)")
	assert_str(PortraitMaker.ram_text({})).is_empty()
	faces.merge({"started": true, "stopped": true})
	assert_str(NightStats.comfy_text(faces)).contains(" · ComfyUI's RAM 13.1 GB at the first look, 13.4 at the last, peak 13.6 (12 looks)")
