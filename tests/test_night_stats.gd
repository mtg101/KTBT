extends GdUnitTestSuite
## Tests for scripts/bar/night_stats.gd: the debug stats and the night log.

const NightStats = preload("res://scripts/bar/night_stats.gd")
const Menu = preload("res://scripts/rules/menu.gd")
const Talk = preload("res://scripts/rules/talk.gd")
const Text = preload("res://scripts/rules/text.gd")
const TonightSoFar = preload("res://scripts/rules/tonight_so_far.gd")
const DebugLog = preload("res://scripts/debug_log.gd")

const TEST_FOLDER := "user://test_stats/"

var _real_folder := ""


## The faces' line saying how long their splits took (ai/portrait_maker.gd's split_ms: on the CPU,
## the fresh splits only), and nothing when none was split.
func test_the_faces_line_says_how_long_the_splits_took() -> void:
	assert_str(NightStats.comfy_text({"made": 3, "failed": 0, "seconds": 95, "split_ms": 2400})).is_equal(" · 3 made, 0 failed · 95s · split in 2.4s")
	assert_str(NightStats.comfy_text({"made": 3, "failed": 0, "split_ms": 0})).is_equal(" · 3 made, 0 failed")
	assert_str(NightStats.shoot_text({"made": 3, "shown": 3})).is_equal(" · 3 shown on the summary page as they came out")  # (the shoot: visit.gd _show_shoot)
	assert_str(NightStats.shoot_text({"made": 1, "shown": 1})).is_equal(" · 1 shown on the summary page as it came out")
	assert_str(NightStats.shoot_text({"made": 3})).is_empty()
	assert_str(NightStats.comfy_text({"made": 8, "failed": 0, "retries": 1})).is_equal(" · 8 made, 0 failed (1 a mood's second try)")
	assert_str(NightStats.comfy_text({"made": 3, "failed": 0, "started": true, "stopped": true, "start_ms": 31000, "early": true, "waited_ms": 0})).is_equal(" · 3 made, 0 failed · ComfyUI started in 31.0s and stopped · started early, 0.0s waited for it")
	assert_str(NightStats.comfy_text({"made": 9, "failed": 0, "started": true, "stopped": true, "start_ms": 12400, "seconds": 95, "gpu_ms": 57300, "first_ms": 30100, "split_ms": 16000})).is_equal(
		" · 9 made, 0 failed · ComfyUI started in 12.4s and stopped · 95s · on the GPU 57.3s (first picture 30.1s: the model loading) · split in 16.0s")


func before_test() -> void:
	_real_folder = NightStats.folder
	NightStats.folder = TEST_FOLDER
	_clear()


func after_test() -> void:
	_clear()
	NightStats.folder = _real_folder


func _clear() -> void:
	var dir := DirAccess.open(TEST_FOLDER)
	if dir == null:
		return
	for file_name in dir.get_files():
		dir.remove(file_name)


func test_ai_calls_are_counted_with_their_problems() -> void:
	var stats := NightStats.new()
	stats.record_ai(2.0, [], true)
	stats.record_ai(4.0, ["someone called Kim Ji-ho is already at the counter: pick a different name"], true)
	stats.record_ai(6.0, ["it wasn't a JSON object", "it wasn't a JSON object", "it left out \"line\""], false)
	assert_int(stats.ai_calls).is_equal(3)
	assert_float(NightStats.average(stats.ai_seconds)).is_equal(4.0)
	assert_int(stats.rejected).is_equal(4)
	assert_int(stats.gave_up).is_equal(1)
	assert_int(int(stats.rejections["missing or broken JSON"])).is_equal(3)
	# Most common first.
	assert_str(stats.rejection_text()).is_equal("missing or broken JSON 3, same name 1")


func test_averages_cope_with_nothing_yet() -> void:
	assert_float(NightStats.average([])).is_equal(0.0)
	assert_float(NightStats.longest([])).is_equal(0.0)
	assert_float(NightStats.shortest([])).is_equal(0.0)
	assert_int(NightStats.percent(1.0, 0.0)).is_equal(0)


func test_panel_shows_every_section() -> void:
	var stats := NightStats.new()
	stats.arrived = 7
	stats.chats_started = 2
	stats.chat_lines = 10
	stats.owner_lines = 30
	var text := stats.panel_text(3, 1)
	for part in ["PEOPLE", "TALK", "FOOD", "AI", "Arrived 7", "At the counter 3", "Wait for the owner", "Wait for first drinks", "on the stove now 1", "2 started (0 drawing in someone quiet), 10 lines (25% of all lines)"]:
		assert_str(text).contains(part)


func test_closing_up_early_is_counted() -> void:
	var stats := NightStats.new()
	assert_str(stats.closing_up_text()).is_empty()  # (not closed early: no line)
	assert_str(stats.panel_text(0, 0)).not_contains("Closed early")
	stats.record_closing_up(2)
	assert_str(stats.closing_up_text()).is_equal("Closed early: 2 still in, still finishing up")
	stats.record_closed_up(41.6)
	assert_str(stats.panel_text(0, 0)).contains("Closed early: 2 still in, empty after 42s")


## Tonight's sound: the cues by sound, the tent's and the Effects', not heard, the mixing, and
## the night's events with no sound yet (SoundCues.EVENTS []), the most first.
func test_the_sound_cues_are_counted() -> void:
	var stats := NightStats.new()
	assert_str(stats.sound_text()).is_equal("Sound: cues 0 (the tent 0 · effects 0) · ducked 0 · cut off 0 · waited for a gap 0 · dropped 0 · events with no sound 0")
	stats.sound.merge({"played": {"clink": 3, "ding": 1, "dun": 1}, "muted": 5, "ducked": 2, "cut": 1, "delayed": 1, "dropped": {"busy": 2}})
	stats.event_counts = {"greeted": 2, "chat_started": 1, "paid": 1}  # (paid has its sounds)
	assert_str(stats.sound_text()).is_equal("Sound: cues 5 (the tent 3 · effects 2): clink 3, ding 1, dun 1 · not heard 5 · ducked 2 · cut off 1 · waited for a gap 1 · dropped 2 (a bigger one playing 2) · events with no sound 3 (greeted 2, chat_started 1)")
	assert_str(stats.panel_text(0, 0)).contains("Sound: cues 5")
	assert_int(int(stats.summary({})["sound"]["played"]["clink"])).is_equal(3)
	stats.sound["background"] = {"times": 1, "seconds": 12.4}  # quiet while the window was behind another (Game.quiet_counts)
	assert_str(stats.sound_text()).ends_with(" · quiet in the background 1 time, 12s in all")
	stats.sound["background"] = {"times": 2, "seconds": 305.0}
	assert_str(stats.sound_text()).ends_with(" · quiet in the background 2 times, 305s in all")


func test_the_esc_menu_and_quitting_are_counted() -> void:
	var stats := NightStats.new()
	assert_str(stats.panel_text(0, 0)).contains("Esc menu opened 0")
	stats.record_esc_menu()
	stats.record_quit("asked")
	stats.record_quit("kept_playing")
	assert_str(stats.esc_menu_text()).is_equal("Esc menu opened 1 · quitting with the bar open: asked 1 (closed up first 0, quit after the crew's night 0, quit now 0, kept playing 1)")


func test_the_ratings_have_their_own_section() -> void:
	var stats := NightStats.new()
	assert_str(stats.panel_text(0, 0)).contains("[b]RATINGS[/b]\nTonight: at closing\nTonight as busy as usual")
	assert_bool(stats.sections(0, 0).any(func(s): return s["tab"] == "Ratings")).is_true()  # (its own tab)
	# So far tonight: the score as it stands, part by part, and the last nights'.
	stats.ratings_so_far = {"rating": 4.9, "band": "a good episode", "parts": [["2 big moments", 2.2], ["1 regular back", 0.3], ["the cat's theft", 0.0]]}
	stats.ratings_before = [6.4, 8.9, 7.0]
	var live := stats.panel_text(0, 0)
	assert_str(live).contains("So far: 4.9% (a good episode), before luck").contains("  +2.2 2 big moments").contains("  +0.3 1 regular back").not_contains("cat's theft")
	assert_str(live).contains("Last nights: 6.4%, 8.9%, 7.0% · best 8.9%")
	stats.story["ratings"] = 6.4
	stats.story["ratings_text"] = "6.4% (a good episode): +2.2 2 big moments, +0.3 luck (what else was on)"
	stats.story["ratings_banner"] = "jache choego sicheongnyul!: the show's highest ratings ever"
	stats.story["busier"] = 1.1
	var text := stats.panel_text(0, 0)
	assert_str(text).contains("Tonight: 6.4% (a good episode): +2.2 2 big moments").contains("· jache choego sicheongnyul!").contains("Tonight 10% busier")
	stats.story["busier"] = 0.95
	assert_str(stats.panel_text(0, 0)).contains("Tonight 5% quieter")
	var data = JSON.parse_string(FileAccess.get_file_as_string(stats.save({"bar": "Golmok Pocha", "night": 3}, "golmok-pocha", 3)))
	assert_float(float(data["story"]["ratings"])).is_equal_approx(6.4, 0.001)


func test_who_filmed_it_and_the_titles_drafted_are_in_the_story() -> void:
	var stats := NightStats.new()
	stats.story["show"] = {"place": "Season 2, episode 1 of 8", "finale": false, "so_far": "", "on_air": "on an online video channel (나이트서브, Night Subs)", "crew": "The channel's camera"}
	assert_str(stats.panel_text(0, 0)).contains("· filmed by the channel's camera")  # (mid-sentence: no capital, 20 Nov)
	assert_str(stats.panel_text(0, 0)).not_contains("Titles:")
	stats.story["titles"] = {"titles": ["The Blind Date Disaster", "추억의 밤 · A Night of Memories", "Somaek and Secrets"], "by": "ai", "dropped_hangul": ["할로하세실"]}
	assert_str(stats.panel_text(0, 0)).contains("Titles: The Blind Date Disaster | 추억의 밤 · A Night of Memories | Somaek and Secrets (by the ai) · Korean dropped, not words the game knows: 할로하세실")


func test_the_shows_season_is_in_the_story() -> void:
	var stats := NightStats.new()
	assert_str(stats.panel_text(0, 0)).not_contains("Season:")
	stats.story["show"] = {"place": "Season 1, episode 3 of 8", "finale": false, "so_far": "average 6.1%, best 7.0% (2 aired)"}
	assert_str(stats.panel_text(0, 0)).contains("Season: Season 1, episode 3 of 8 · the season before tonight: average 6.1%, best 7.0% (2 aired)")
	stats.story["show"] = {"place": "Season 1, episode 8 of 8, the finale", "finale": true, "so_far": ""}
	assert_str(stats.panel_text(0, 0)).contains("Season: Season 1, episode 8 of 8, the finale · the verdict at closing")
	stats.story["show"]["verdict"] = "Season 1: average 6.2% = 6.2: stay (재계약!)"
	stats.story["show"]["looked_back"] = 8
	assert_str(stats.panel_text(0, 0)).contains("the finale · Season 1: average 6.2% = 6.2: stay (재계약!), looked back on (8 episodes)")
	var data = JSON.parse_string(FileAccess.get_file_as_string(stats.save({"bar": "Golmok Pocha", "night": 8}, "golmok-pocha", 8)))
	assert_str(str(data["story"]["show"]["verdict"])).starts_with("Season 1")  # (in the night's log)


func test_the_night_log_is_saved_as_json() -> void:
	var stats := NightStats.new()
	stats.served = 4
	stats.chats_started = 1
	var path := stats.save({"bar": "Golmok Pocha", "night": 3}, "golmok-pocha", 3)
	assert_str(path).ends_with("_golmok-pocha_night3.json")
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert_int(int(data["people"]["served"])).is_equal(4)
	assert_int(int(data["talk"]["chats_started"])).is_equal(1)
	assert_str(str(data["context"]["bar"])).is_equal("Golmok Pocha")


func test_the_log_keeps_the_actual_reasons_with_what_was_asked() -> void:
	var stats := NightStats.new()
	var two_mains := "they ordered 2 main dishes, but most people order just one main (add a side instead)"
	stats.record_ai(1.0, [two_mains, two_mains], true, "order")
	stats.record_ai(1.0, ["there's no food: nobody drinks on an empty stomach, so order at least one food"], true, "order")
	var reasons: Dictionary = stats.summary({})["ai"]["rejection_reasons"]["order rules"]
	assert_int(int(reasons["order: " + two_mains])).is_equal(2)
	assert_int(reasons.size()).is_equal(2)


func test_how_full_the_tent_was() -> void:
	var stats := NightStats.new()
	stats.real_seconds = 100.0
	stats.seated_seconds = 150.0  # e.g. one person for half the night, two for the other half
	stats.together_seconds = 50.0
	assert_float(stats.average_seated()).is_equal(1.5)
	var text := stats.panel_text(2, 0)
	assert_str(text).contains("avg 1.5")
	assert_str(text).contains("Two or more in: 50% of the night")
	assert_float(float(stats.summary({})["people"]["average_seated"])).is_equal(1.5)


func test_chat_chances_are_counted() -> void:
	var stats := NightStats.new()
	stats.chat_chances = 10
	stats.chats_started = 2
	stats.chats_continued = 3
	assert_str(stats.panel_text(2, 0)).contains("Chat chances: 10 · taken 5 (2 new, 3 carried on)")
	assert_int(int(stats.summary({})["talk"]["chat_chances"])).is_equal(10)
	stats.free_turns = 30
	assert_str(stats.panel_text(2, 0)).contains("Owner free: 30 times (a chat possible in 10)")


func test_the_stats_count_the_nights_events() -> void:
	const NightEvents = preload("res://scripts/bar/night_events.gd")
	var stats := NightStats.new()
	var events := NightEvents.new()
	events.happened.connect(stats.record_event)
	stats.events = events.timeline
	events.emit_event("arrived", 1100.0)
	events.emit_event("sat_down", 1100.0, {"seated": 3})
	events.emit_event("sat_down", 1110.0, {"seated": 2})
	events.emit_event("greeted", 1110.0, {"quick": true})
	events.emit_event("greeted", 1111.0, {"quick": false})
	events.emit_event("walked_on", 1120.0, {"first": true})
	events.emit_event("dish_served", 1130.0, {"wait": 8.0})
	events.emit_event("paid", 1140.0, {"bill": 26000})
	events.emit_event("chat_started", 1150.0)
	events.emit_event("joined_chat", 1151.0)
	events.emit_event("owner_joined", 1152.0)
	events.emit_event("became_regular", 1160.0)
	events.emit_event("friendlier", 1170.0)
	events.emit_event("big_moment", 1180.0, {"mood": "shock"})
	assert_int(stats.arrived).is_equal(1)
	assert_int(stats.peak_seated).is_equal(3)
	assert_int(stats.quick_greetings).is_equal(1)
	assert_int(stats.proper_greetings).is_equal(1)
	assert_int(stats.walked_past).is_equal(1)
	assert_int(stats.dishes_cooked).is_equal(1)
	assert_array(stats.food_waits).is_equal([8.0])
	assert_int(stats.served).is_equal(1)
	assert_int(stats.chats_started).is_equal(1)
	assert_int(stats.customer_joins).is_equal(1)
	assert_int(stats.owner_joins).is_equal(1)
	assert_int(stats.became_regulars).is_equal(1)
	assert_int(stats.friendlier_moments).is_equal(1)
	assert_int(int(stats.reactions_shown["shock"])).is_equal(1)
	# The timeline goes in the log, each event with its kind and time.
	var logged: Array = stats.summary({})["events"]
	assert_int(logged.size()).is_equal(14)
	assert_str(str(logged[0]["kind"])).is_equal("arrived")
	assert_int(int(logged[7]["bill"])).is_equal(26000)
	assert_int(int(logged[7]["at"])).is_equal(1140)
	# Every kind is counted, whether or not it has a stat of its own.
	assert_int(int(stats.event_counts["sat_down"])).is_equal(2)
	assert_int(int(stats.summary({})["event_counts"]["greeted"])).is_equal(2)


func test_everything_gets_counted() -> void:
	const NightEvents = preload("res://scripts/bar/night_events.gd")
	var stats := NightStats.new()
	var events := NightEvents.new()
	events.happened.connect(stats.record_event)
	events.emit_event("ordered", 1100.0, {"items": ["somaek", "dakgalbi"], "first": true})
	events.emit_event("ordered", 1130.0, {"items": ["somaek", "bokkeumbap"], "first": false})
	assert_int(int(stats.ordered["somaek"])).is_equal(2)
	assert_int(stats.first_orders).is_equal(1)
	assert_int(stats.extra_orders).is_equal(1)
	# Hints: given, and (roughly) taken up.
	stats.record_hint(Talk.moment_kind(Talk.SERVED_MOMENTS["dakgalbi"][0]), "Let me wrap you some ssam.")
	stats.record_hint(Talk.moment_kind(Talk.SERVED_MOMENTS["dakgalbi"][0]), "This is great.")
	stats.record_hint(Talk.moment_kind(Talk.sharing_moment("Kim Ji-ho", "Lee Min-jun", false, false, true, 0.0, 0.0)), "Here, let me top you up.")
	stats.record_hint("", "No hint, not counted.")
	assert_int(int(stats.hints_given["dakgalbi"])).is_equal(2)
	assert_int(int(stats.hints_taken["dakgalbi"])).is_equal(1)
	assert_int(int(stats.hints_taken["pour"])).is_equal(1)
	assert_str(stats.hints_text()).is_equal("dakgalbi 1/2 · pour 1/1")
	stats.record_hint("food", "Mm, this is good.")  # (no tell-tale words: just counted)
	assert_str(stats.hints_text()).is_equal("dakgalbi 1/2 · food ×1 · pour 1/1")
	# Korean words said, by word (two spellings of one word count together; names don't count).
	stats.record_line("Jjan! Ramen, ramyeon, aigoo, Imo.", ["Park Mi-sook"])
	stats.record_line("Jeong, more soju.", ["Jeong Min-ho"])
	assert_int(int(stats.korean_words["Ramyeon"])).is_equal(2)
	assert_int(int(stats.korean_words["Imo"])).is_equal(1)
	assert_int(int(stats.korean_words["Soju"])).is_equal(1)
	assert_str(NightStats.counts_text(stats.korean_words, 1)).is_equal("Ramyeon 2")
	var text := stats.panel_text(0, 0)
	for part in ["Orders 1 first, 1 more · somaek 2", "Hints taken up: dakgalbi 1/2", "Korean words said: Ramyeon 2", "EVERYTHING THAT HAPPENED", "ordered 2"]:
		assert_str(text).contains(part)
	# How samey lines are: their first two words, counted.
	stats.record_opening("order", "Ajumma, I'll have a soju.")
	stats.record_opening("order", "Ajumma, I'll take the odeng.")
	stats.record_opening("order", "Just a beer, please.")
	stats.record_opening("owner", "You look like you've had a day.")
	assert_str(stats.opening_text("order")).is_equal("\"ajumma i'll\" 2 of 3")
	assert_str(stats.opening_text("owner")).is_equal("\"you look\" 1 of 1")
	assert_str(stats.panel_text(0, 0)).contains("Commonest start: orders \"ajumma i'll\" 2 of 3")
	# Who came in: genders, ages and moods for company, from their sitting down.
	events.emit_event("sat_down", 1200.0, {"seated": 1, "gender": "woman", "age_range": "20s", "company": "chatty"})
	events.emit_event("sat_down", 1210.0, {"seated": 2, "gender": "woman", "age_range": "50s", "company": "quiet"})
	events.emit_event("sat_down", 1220.0, {"seated": 3, "gender": "non-binary", "age_range": "20s", "company": "chatty"})
	stats.tipsy = 1
	assert_int(int(stats.who["woman"])).is_equal(2)
	assert_str(stats.panel_text(0, 0)).contains("Who: woman 2 · non-binary 1 · ages 20s 2 · 50s 1")
	assert_str(stats.panel_text(0, 0)).contains("Company: chatty 2 · quiet 1 · tipsy 1")
	# How the night opened and its diary.
	stats.story = {"loading_seconds": 12.4, "recap_style": "stormy", "recap_by": "ai", "diary_stamp": "early", "diary_by": "game"}
	assert_str(stats.panel_text(0, 0)).contains("Opening: loading 12s · recap stormy (ai)")
	stats.story["loading_tent"] = "placeholder, then the bar's"  # (the loading screen's tent: see loading_screen.gd)
	assert_str(stats.panel_text(0, 0)).contains("Opening: loading 12s (tent: placeholder, then the bar's) · recap stormy (ai)")
	stats.story["warm_up"] = {"ok": true, "seconds": 8.6, "why": ""}  # (the title screen's warm-up of the model: Game.warm_up_ai)
	assert_str(stats.panel_text(0, 0)).contains("recap stormy (ai) · model warmed up at the title: loaded in 8s")
	stats.story["warm_up"] = {"going": true, "ok": false, "seconds": 0.0, "why": ""}
	assert_str(stats.panel_text(0, 0)).contains("model warmed up at the title: still going")
	stats.story["warm_up"] = {"ok": false, "seconds": 2.0, "why": "Can't reach Ollama"}
	assert_str(stats.panel_text(0, 0)).contains("model warmed up at the title: failed (Can't reach Ollama)")
	stats.story.erase("warm_up")
	assert_str(stats.panel_text(0, 0)).not_contains("warmed up")
	assert_str(stats.panel_text(0, 0)).not_contains("Making the bar:")  # (a reopened bar: nothing made)
	stats.story["opening_steps"] = {"owner": 11.6, "sign": 4.2, "faces": 128.0, "recap": 19.4}  # (a new bar's steps: visit.gd _step_done)
	assert_str(stats.panel_text(0, 0)).contains("Making the bar: 2m24s · owner 12s · sign 4s · faces 2m08s · then the series opener shown 19s")  # (the opener's shown, not made: not in the total)
	stats.story["opening_steps"] = {"recap": 18.8, "owner": 11.6}  # (wherever it comes, it goes last)
	assert_str(stats.panel_text(0, 0)).contains("Making the bar: 12s · owner 12s · then the series opener shown 19s")
	stats.story.erase("opening_steps")
	stats.story["recap_faces"] = {"beats": ["Kim Ji-ho", "Park Min-seo"], "card": ["Kim Ji-ho"], "kept": 4}  # (last night's faces in "Previously on…")
	assert_str(stats.panel_text(0, 0)).contains("recap stormy (ai) · faces beside the beats 2, on the card 1 (of 4 kept)")
	stats.story["edit"] = {"stepped_in": "loading", "title_by": "pd", "cliffhanger_by": "writers", "title": "Salt", "scene_faces": [3, 5]}
	assert_str(stats.panel_text(0, 0)).contains(" · scenes the writers' · scenes with faces 3/5")
	stats.story.erase("edit")
	assert_str(stats.panel_text(0, 0)).contains("Diary: stamp early (game)")
	assert_str(stats.panel_text(0, 0)).not_contains("Art:")  # (nothing recorded: nothing said)
	stats.art = {"images": ["touch/lucky_cat"], "drawn": ["touch/lanterns", "touch/radio"], "broken": []}
	assert_str(stats.panel_text(0, 0)).contains("Art: images 1 · drawn in code 2 · lit by the hour 0 · words in pixels 0 · poses 0 · glasses raised 0 · mouthfuls 0 · the owner: poured 0, carried 0, stirred 0, waved 0\n")
	stats.art["street"] = {"lamps": 7, "stars": 18, "moon": "waxing gibbous", "road": "wet"}
	assert_str(stats.panel_text(0, 0)).contains("Street: lamps 7 · stars 18 · moon waxing gibbous · road wet")
	stats.art["broken"] = ["touch/plants"]
	assert_str(stats.panel_text(0, 0)).contains("Art: images 1 · drawn in code 2 · lit by the hour 0 · words in pixels 0 · poses 0 · glasses raised 0 · mouthfuls 0 · the owner: poured 0, carried 0, stirred 0, waved 0 · BROKEN touch/plants")
	stats.art["broken"] = []
	assert_str(stats.panel_text(0, 0)).not_contains("Portraits:")  # (nobody's yet: nothing said)
	stats.portraits = {"matched": 4, "fallback": 1, "seen": 3}
	assert_str(stats.panel_text(0, 0)).contains("Portraits: matched 4 · fallback 1 · seen in a hover 3")
	stats.portraits["none"] = 2
	assert_str(stats.panel_text(0, 0)).contains("Portraits: matched 4 · fallback 1 · NONE 2 · seen in a hover 3")
	assert_dict(stats.summary({})["portraits"]).is_equal({"matched": 4, "fallback": 1, "seen": 3, "none": 2})
	stats.portraits["cat_face"] = 1
	stats.portraits["cat_seen"] = 5
	assert_str(stats.panel_text(0, 0)).contains("seen in a hover 3 · the cat's face, seen 5")
	stats.portraits.erase("cat_face")
	stats.portraits["cat_none"] = 1
	assert_str(stats.panel_text(0, 0)).contains("seen in a hover 3 · the cat: NO FACE")
	stats.art["lit"] = 40
	stats.art["pools"] = 0.84  # (the brightest a bulb's pool was over the counter's far end: pixel_light.gd)
	assert_str(stats.panel_text(0, 0)).contains("lit by the hour 40 (a bulb's pool +0.8 steps over the counter's end) · words in pixels 0")
	stats.art["broken"] = ["touch/plants"]
	assert_array(stats.summary({})["art"]["images"]).is_equal(["touch/lucky_cat"])
	assert_int(int(stats.summary({})["who"]["genders"]["non-binary"])).is_equal(1)
	assert_str(str(stats.summary({})["story"]["recap_style"])).is_equal("stormy")
	# The street, and the sides added to orders.
	stats.record_street("in twos")
	stats.record_street("umbrella: bubble")
	stats.record_street("umbrella: bubble")
	stats.sides_added = 2
	assert_str(stats.panel_text(0, 0)).contains("Street: umbrella: bubble 2 · in twos 1")
	assert_str(stats.panel_text(0, 0)).contains("sides added 2")
	var logged := stats.summary({})
	assert_int(int(logged["street"]["umbrella: bubble"])).is_equal(2)
	assert_int(int(logged["food"]["sides_added"])).is_equal(2)
	assert_int(int(logged["talk"]["openings"]["order"]["ajumma i'll"])).is_equal(2)
	assert_int(int(logged["food"]["ordered"]["dakgalbi"])).is_equal(1)
	assert_int(int(logged["talk"]["korean_words"]["Aigoo"])).is_equal(1)
	assert_int(int(logged["talk"]["hints_given"]["pour"])).is_equal(1)


func test_what_talk_turned_to_is_counted() -> void:
	var stats := NightStats.new()
	stats.record_topic("food_fight", true)
	stats.record_topic("ribbing", true)
	stats.record_topic("on_their_mind", false)
	stats.record_topic("the_cat", false)  # (neither light nor deep)
	stats.record_topic("", true)  # (nothing)
	stats.record_ai(1.0, [Talk.validate_line({"line": "You've put on weight!"}, "Kim Ji-ho", "")], true, "chat")
	assert_array(stats.topic_mix()).is_equal([2, 1])
	var text := stats.panel_text(0, 0)
	assert_str(text).contains("Talk turned to: light 2 · deep 1").contains("chat: food_fight").contains("Teasing that crossed the line (dropped): 1")
	var logged := stats.summary({})
	assert_dict(logged["talk"]["topics"]).is_equal({"chat: food_fight": 1, "chat: ribbing": 1, "owner: on_their_mind": 1, "owner: the_cat": 1})
	assert_int(logged["talk"]["crossed_the_line"]).is_equal(1)


func test_how_big_the_moments_were_is_counted() -> void:
	var stats := NightStats.new()
	assert_str(stats.panel_text(0, 0)).contains("Moment sizes (a caption at 4+): (none asked yet)")
	stats.reaction_sizes = {"2": 5, "3": 1}
	assert_str(stats.panel_text(0, 0)).contains("Moment sizes (a caption at 4+): 1: 0 · 2: 5 · 3: 1 · 4: 0 · 5: 0")
	assert_dict(stats.summary({})["captions"]["reactions"]["sizes"]).is_equal({"2": 5, "3": 1})


func test_quiet_ones_drawn_into_chats_are_counted() -> void:
	var stats := NightStats.new()
	stats.record_event("chat_started", {"name": "Kim Ji-ho", "friend": "Oh Seong-jun", "drawn_in": true})
	stats.record_event("chat_started", {"name": "Kim Ji-ho", "friend": "Lee Min-jun"})
	assert_str(stats.panel_text(0, 0)).contains("Customer chats: 2 started (1 drawing in someone quiet)")
	assert_int(int(stats.summary({})["talk"]["chats_drawn_in"])).is_equal(1)


func test_big_moments_are_counted_by_the_talk_they_came_from() -> void:
	var stats := NightStats.new()
	assert_str(stats.panel_text(0, 0)).contains("Big moments from: (none yet)")
	stats.record_event("big_moment", {"mood": "funny", "ai_mood": "funny", "topic": "food_fight"})
	stats.record_event("big_moment", {"mood": "roast", "ai_mood": "sad", "topic": "on_their_mind"})  # (the AI's mood counts: the PD's spin is the edit's)
	stats.record_event("big_moment", {"mood": "sad", "ai_mood": "sad", "topic": ""})
	assert_str(stats.panel_text(0, 0)).contains("Big moments from: light talk (funny 1) · deep talk (sad 1) · other talk (sad 1)")
	assert_dict(stats.summary({})["captions"]["reactions"]["from"]).is_equal({"light": {"funny": 1}, "deep": {"sad": 1}, "other": {"sad": 1}})


func test_phrases_said_too_often_are_counted() -> void:
	var stats := NightStats.new()
	stats.record_line("Can't talk right now, I'm trying to drown my sorrows.")
	stats.record_line("You're trying to drown your sorrows?", ["Kang Yoon-ah"])
	assert_array(stats.worn_out()).is_empty()  # (twice isn't worn out)
	stats.record_line("I'm still drowning my sorrows after today's meetings.")
	assert_array(stats.worn_out()).contains(["drown my sorrow"])
	assert_str(stats.panel_text(0, 0)).contains("Said too often").contains("\"drown my sorrow\" 3")
	# Worn out: a line saying it again is sent back (however it's said), one that doesn't isn't.
	assert_str(stats.worn_out_in("Drowning your sorrows again, Imo?")).is_equal("drown my sorrow")
	assert_str(stats.worn_out_in("Another long day, then.")).is_empty()
	assert_str(Text.problem_kind("the line says «drown my sorrow», and that's been said a lot tonight already: say it another way")).is_equal("said too often")
	assert_str(Text.problem_kind("the line says \"hell\": the show's content setting is Family, so no swearing at all, not even mild: say it another way")).is_equal("the content setting")
	assert_str(Text.problem_kind("it doesn't say who: Jeong-hee (\"show mandu behind the counter now\")")).is_equal("viewer requests")
	assert_array(stats.summary({})["talk"]["worn_out"]).contains([["drown my sorrow", 3]])
	# Asked twice and still said: let through rather than the chat given up (counted).
	stats.worn_let_through = 1
	assert_str(stats.panel_text(0, 0)).contains("1 let through on a third try")
	assert_int(stats.summary({})["talk"]["worn_let_through"]).is_equal(1)
	stats.record_card_turn()
	assert_int(stats.summary({})["pd"]["card_turns"]).is_equal(1)


func test_the_pds_camera_is_counted() -> void:
	var stats := NightStats.new()
	assert_str(stats.panel_text(0, 0)).contains("THE PD").contains("Camera: not used tonight")
	stats.events = [{"kind": "camera_on", "name": "Kim Ji-ho", "at": 1300}, {"kind": "camera_on", "name": "Lee Min-jun", "at": 1330, "from": "Kim Ji-ho"},
		{"kind": "camera_off", "name": "Lee Min-jun", "why": "left", "at": 1345}, {"kind": "camera_on", "name": "Kim Ji-ho", "at": 1400}]
	assert_array(stats.camera_follows()).is_equal([{"name": "Kim Ji-ho", "minutes": 30}, {"name": "Lee Min-jun", "minutes": 15}, {"name": "Kim Ji-ho", "minutes": -1}])
	stats.record_camera_line(true)
	stats.record_camera_line(false)
	stats.record_hint("camera", "Is that a camera?")
	var text := stats.panel_text(0, 0)
	for part in ["Camera: followed 3 · Kim Ji-ho 30 min · Lee Min-jun 15 min · Kim Ji-ho (still on)", "Lines on camera 1 of 2 (50%)", "noticed the camera 1/1"]:
		assert_str(text).contains(part)
	assert_str(stats.hints_text()).not_contains("camera")  # (in its own section)
	assert_array(stats.highlights()).contains(["9:40pm  the camera follows Kim Ji-ho"])
	var logged := stats.summary({})
	assert_array(logged["pd"]["lines_on_camera"]).is_equal([1, 2])
	assert_array(logged["pd"]["noticed_camera"]).is_equal([1, 1])
	assert_int(logged["pd"]["camera"].size()).is_equal(3)
	# The plant cards: played, and whether the lines given them took them up.
	assert_str(stats.panel_text(0, 0)).contains("Plants: none played tonight")
	stats.events.append({"kind": "plant_played", "card": "phone", "name": "Kim Ji-ho", "at": 1410})
	assert_bool(stats.record_hint("plant_phone", "Sorry, I have to take this call.")).is_true()  # (said back, for the notes)
	assert_bool(stats.record_hint("plant_phone", "Anyway.")).is_false()
	assert_str(stats.panel_text(0, 0)).contains("Plants: played 1 · turned to first 0 · phone taken up 1/2")
	assert_array(stats.highlights()).contains(["11:30pm  plant: phone (Kim Ji-ho)"])
	assert_array(stats.summary({})["pd"]["plants"]["phone"]).is_equal([1, 2, 1, 0, 0, 0, 0])
	# ... and whether it came up at all, in anyone's lines (the owner's too), soon after.
	stats.record_event("plant_played", {"card": "rain", "name": ""})
	stats.events.append({"kind": "plant_played", "card": "rain", "name": "", "at": 1420})
	stats.record_line("Be careful, it's pouring out there.")
	stats.record_line("Another soju, please.")
	for _k in NightStats.PLANT_WATCH_LINES:
		stats.record_line("Look at all that rain!")  # (past the watch: not counted)
	assert_array(stats.plants()["rain"]).is_equal([1, 0, 0, NightStats.PLANT_WATCH_LINES - 1, 0, 0, 0])
	assert_str(stats.panel_text(0, 0)).contains("rain taken up 0/0, came up in %d lines after" % [NightStats.PLANT_WATCH_LINES - 1])
	# A card that had to wait its turn, or never came up (26 Nov: see CardSlots).
	stats.record_card_waited("rain")
	stats.record_card_lost("rain")
	assert_array(stats.plants()["rain"]).is_equal([1, 0, 0, NightStats.PLANT_WATCH_LINES - 1, 1, 1, 0])
	assert_str(stats.panel_text(0, 0)).contains("lines after, 0 an hour on, waited 1, lost 1")
	# A card for someone is watched for as long as they're here (night 25: the sponsor's keyring came up 25 lines on).
	stats.record_event("plant_played", {"card": "ppl", "name": "Kim Min-seok"})
	for _k in NightStats.PLANT_WATCH_LINES * 2:
		stats.record_line("Snow's still coming down.")
	stats.record_line("Take the Dalbit Taxi keyring with you, it's on the table.")
	stats.record_event("left", {"name": "Kim Min-seok"})
	stats.record_line("A taxi home, then?")  # (gone: not counted)
	assert_int(int(stats.plant_mentions.get("ppl", 0))).is_equal(1)
	assert_bool(stats.plant_watch.has("ppl")).is_false()
	assert_str(stats.hints_text()).not_contains("plant_")
	# What the PD wrote: the words, who for, and the replies (for the log), and taken up by its own words.
	stats.record_written("cue_card", "her first love", "Kim Ji-ho", "", ["first", "love"])
	stats.record_written_line("Kim Ji-ho", ["Kim Ji-ho", "Lee Min-jun"], "My first love? Don't ask.")
	stats.record_written_line("Park Mi-sook", ["Kang Da-eun"], "Somewhere else entirely.")
	stats.record_hint("plant_cue_card", "My first love? Don't ask.")
	assert_int(int(stats.hints_taken.get("plant_cue_card", 0))).is_equal(1)
	assert_array(stats.written[0]["lines"]).is_equal(["Kim Ji-ho: My first love? Don't ask."])
	assert_str(stats.panel_text(0, 0)).contains("Written (cue_card, for Kim Ji-ho): «her first love»")
	assert_str(str(stats.summary({})["pd"]["written"][0]["text"])).is_equal("her first love")


func test_the_pocha_life_has_a_section_of_its_own() -> void:
	var stats := NightStats.new()
	stats.story = {"date": "15 November", "season": "late autumn", "weather": "thick fog"}
	stats.record_hint("game_spoon_mic", "Pass me that spoon, I'm singing!")
	stats.record_hint("game_titanic", "What a night.")
	stats.events = [{"kind": "table_game_offered", "game": "spoon_mic"}, {"kind": "table_game", "game": "spoon_mic"}, {"kind": "table_game_offered", "game": "titanic"}]
	stats.record_hint("stunned", "Mwo?! You quit?")
	stats.record_hint("soju", "Another glass, then.")
	stats.rituals = {"kya": 3, "tornado": 2}
	stats.record_event("cheered_on", {})
	var text := stats.panel_text(0, 0)
	for part in ["TONIGHT", "15 November, late autumn · thick fog", "POCHA LIFE", "Rituals: kya 3 · tornado 2", "Table games: offered 2, taken up 1",
			"spoon_mic 1/1", "titanic 0/1", "Double-takes: offered 1, taken up 1 · hwaiting chorus 1", "FOOD AND THE MENU"]:
		assert_str(text).contains(part)
	assert_str(stats.hints_text()).contains("soju").not_contains("game_").not_contains("stunned")  # (the pocha's own in their own section)
	var logged := stats.summary({})
	assert_array(logged["pocha_life"]["table_games"]["spoon_mic"]).is_equal([1, 1])
	assert_int(int(logged["pocha_life"]["hwaiting_chorus"])).is_equal(1)
	assert_str(str(logged["tonight"]["season"])).is_equal("late autumn")
	assert_int(int(logged["menu"]["board_opened"])).is_equal(0)
	# The bar's signature dishes, and how often they're ordered.
	Menu.use(Menu.ITEMS + [{"id": "own_halmeoni_kalguksu", "name": "Halmeoni Kalguksu", "hangul": "할머니 칼국수", "kind": "food", "price": 9000, "signature": true}])
	stats.ordered["own_halmeoni_kalguksu"] = 2
	stats.story["signatures_by"] = "ai"
	assert_str(stats.panel_text(0, 0)).contains("Signature dishes: Halmeoni Kalguksu 2 ordered (new tonight, by the ai)")
	assert_int(int(stats.summary({})["menu"]["signatures"]["Halmeoni Kalguksu"])).is_equal(2)
	Menu.use([])



func test_the_highlights_list_tonights_special_moments_in_order() -> void:
	var stats := NightStats.new()
	assert_str(stats.panel_text(0, 0)).contains("HIGHLIGHTS").contains("(nothing special yet)")
	stats.events = [
		{"kind": "sat_down", "at": 21 * 60, "seated": 2},
		{"kind": "table_game_offered", "at": 21 * 60 + 12, "game": "spoon_mic"},
		{"kind": "cheered_on", "at": 21 * 60 + 58},
		{"kind": "sat_down", "at": 22 * 60, "seated": 5},
		{"kind": "sat_down", "at": 22 * 60 + 5, "seated": 5},
		{"kind": "cat_stole", "at": 23 * 60 + 20, "name": "Min-jun"},
		{"kind": "cliffhanger_answered", "at": 24 * 60 + 5, "cliffhanger": "stays_away", "name": "Jin-seok"},
		{"kind": "table_game_offered", "at": 24 * 60 + 10, "game": "nunchi"},
		{"kind": "table_game", "at": 24 * 60 + 16, "game": "nunchi"},
		{"kind": "table_game_offered", "at": 24 * 60 + 40, "game": "nunchi"},
		{"kind": "ordered", "at": 24 * 60 + 41}]
	assert_array(stats.highlights()).is_equal([
		"9:12pm  table game offered: spoon_mic (not taken up)",
		"9:58pm  hwaiting chorus",
		"10:00pm  full house",
		"11:20pm  the cat stole a fish cake (from Min-jun)",
		"12:05am  CLIFFHANGER CAME TRUE (stays_away, Jin-seok)",
		"12:10am  table game offered: nunchi (taken up!)",
		"12:16am  TABLE GAME: nunchi",
		"12:40am  table game offered: nunchi (not taken up)"])  # (the second offer isn't the first one's game)
	var text := stats.panel_text(0, 0)
	assert_int(text.find("HIGHLIGHTS")).is_less(text.find("PEOPLE"))  # (first thing on the panel)
	assert_array(stats.summary({})["highlights"]).has_size(8)
	var sections := stats.sections(0, 0)
	assert_str(str(sections[0]["tab"])).is_equal("Highlights 8")  # (the panel's tabs: one section each)
	assert_str(str(sections[0]["text"])).starts_with("9:12pm").not_contains("PEOPLE")
	assert_array(sections.map(func(s): return s["tab"])).contains(["People", "Talk", "Pocha life", "Menu", "AI", "Running", "Everything"])


func test_a_few_rejected_replies_are_kept_for_the_logs() -> void:
	var stats := NightStats.new()
	for k in 5:
		stats.record_rejected("order", "the line mentions Dakgalbi, but that isn't in \"items\"", "{\"line\": \"Dak galbi, please %d\"}" % k)
	stats.record_rejected("", "it wasn't a JSON object", "x".repeat(2000))
	var kept: Dictionary = stats.summary({})["ai"]["rejected_replies"]
	assert_int(kept["food that wasn't ordered"].size()).is_equal(NightStats.REPLIES_PER_KIND)  # (the first few of each kind)
	assert_dict(kept["food that wasn't ordered"][0]).is_equal({"for": "order", "problem": "the line mentions Dakgalbi, but that isn't in \"items\"", "reply": "{\"line\": \"Dak galbi, please 0\"}"})
	var other: Array = kept.values().filter(func(replies): return replies[0]["for"] == "other")
	assert_int(str(other[0][0]["reply"]).length()).is_equal(NightStats.REPLY_MOST)  # (cut short)


func test_where_the_owner_was() -> void:
	var stats := NightStats.new()
	assert_str(stats.owner_moves_text()).is_equal("The owner: at the stove 0% · out front 0% · trips over: none · talked from the stove 0")
	stats.owner_stove_seconds = 30.0
	stats.owner_front_seconds = 10.0
	stats.record_owner_trip("carry")
	stats.record_owner_trip("carry")
	stats.record_owner_trip("pour")
	stats.from_the_stove = 3
	assert_str(stats.owner_moves_text()).is_equal("The owner: at the stove 75% · out front 25% · trips over: pour 1 · carry 2 · talked from the stove 3")
	assert_str(stats.panel_text(0, 0)).contains("The owner: at the stove 75%")
	assert_int(stats.summary({})["time"]["owner_at_stove_percent"]).is_equal(75)
	assert_dict(stats.summary({})["time"]["owner_trips"]).is_equal({"carry": 2, "pour": 1})


func test_the_crew_running_it_is_in_the_stats() -> void:
	var stats := NightStats.new()
	assert_str(stats.panel_text(0, 0)).not_contains("The crew ran it")  # (a player's night: nothing said)
	stats.crew_run = {"from": "the menu", "nights": 5, "night": "night 2 of 5", "took_over": "10:40pm", "stopped": "taken over at 11:50pm", "handed_back": "11:50pm"}
	assert_str(stats.panel_text(0, 0)).contains("The crew ran it (from the menu): night 2 of 5 · took over at 10:40pm · stopped: taken over at 11:50pm · handed back at 11:50pm")
	stats.crew_run = {"from": "the command line", "nights": 10, "night": "night 3 of 10"}
	assert_str(stats.panel_text(0, 0)).contains("The crew ran it (from the command line): night 3 of 10\n")
	assert_str(str(stats.summary({})["pd"]["crew"]["night"])).is_equal("night 3 of 10")


func test_the_transcripts_toolbar_is_in_the_stats() -> void:
	var stats := NightStats.new()
	assert_str(stats.panel_text(0, 0)).not_contains("Transcript:")  # (before the night: nothing said)
	stats.transcript_use = {"size": 15, "compact": false}
	for used in [["search", "«soju» · 3 lines"], ["jump", "1 of 3"], ["jump", "2 of 3"], ["filter", "talk"], ["catch_up", "7"], ["catch_up", "2"], ["size", "17"], ["compact", "on"]]:
		stats.note_transcript(used[0], used[1])
	assert_str(stats.panel_text(0, 0)).contains("Transcript: searched 1 (went through matches 2) · showed Talk 1, Events 0, All 0 · caught up 2 (9 new lines) · text 17 · compact")
	assert_int(int(stats.summary({})["pd"]["transcript"]["caught"])).is_equal(9)


func test_the_faces_on_captions_are_in_the_stats() -> void:
	var stats := NightStats.new()
	assert_str(stats.panel_text(0, 0)).not_contains("Faces on captions:")  # (none yet: nothing said)
	stats.stings = {"beside": 3, "zoom": 1, "mood": 4, "calm": 1, "stood_in": 0}
	assert_str(stats.panel_text(0, 0)).contains("Faces on captions: beside 3 · zooms 1 · in the mood 4 · calm 1 · calm standing in 0")
	stats.stings["none"] = 2
	assert_str(stats.panel_text(0, 0)).contains("calm standing in 0 · the cat's 0 · NONE 2")
	stats.stings["cat"] = 2
	assert_str(stats.panel_text(0, 0)).contains("calm standing in 0 · the cat's 2 · NONE 2")
	assert_dict(stats.summary({})["stings"]).is_equal({"beside": 3, "zoom": 1, "mood": 4, "calm": 1, "stood_in": 0, "none": 2, "cat": 2})


func test_the_clipart_on_stage_is_in_the_stats() -> void:
	var stats := NightStats.new()
	assert_str(stats.panel_text(0, 0)).not_contains("Clipart on stage:")  # (none yet: nothing said)
	stats.clipart = {"hearts": 1, "crow": 3, "siren": 1}
	assert_str(stats.panel_text(0, 0)).contains("Clipart on stage: crow 3, hearts 1, siren 1")
	stats.clipart["missing"] = 2
	assert_str(stats.panel_text(0, 0)).contains("siren 1 · MISSING 2")
	assert_dict(stats.summary({})["clipart"]).is_equal({"hearts": 1, "crow": 3, "siren": 1, "missing": 2})


func test_a_card_brought_up_an_hour_on_and_the_remembering_counted() -> void:
	# 28 Nov: events getting forgotten; how often a card comes up an hour on, and what keeps it in mind.
	var stats := NightStats.new()
	stats.events = [{"kind": "plant_played", "card": "ex_walks_past", "at": 1200, "name": "Jae-moon"}]
	stats.record_line("My ex, of all people, walking past.", [], 1210)  # (soon after: not an hour on)
	assert_int(int(stats.plant_later.get("ex_walks_past", 0))).is_equal(0)
	stats.record_line("I still can't believe my ex walked past.", [], 1200 + TonightSoFar.LATER_MINUTES)
	stats.record_line("Anyway, more soju?", [], 1260)
	assert_int(int(stats.plant_later.get("ex_walks_past", 0))).is_equal(1)
	assert_int(int(stats.plants()["ex_walks_past"][6])).is_equal(1)
	stats.record_so_far_prompt()
	stats.record_card_stay(3)
	stats.record_recall("ex_walks_past", true)
	stats.record_recall("phone", false)
	stats.record_card_goodbye()
	stats.record_dark_line()
	var text := stats.panel_text(0, 0)
	assert_str(text).contains("1 an hour on")
	assert_str(text).contains("Remembering the cards: tonight so far in 1 prompts · the owner stayed 1 (3 exchanges) · asked later 1/2")
	assert_str(text).contains("goodbyes told 1 · lines in the dark 1")
	var kept: Dictionary = stats.summary({})["pd"]["remembering"]
	assert_array(kept["stays"]).is_equal([3])
	assert_array(kept["recalls"]["ex_walks_past"]).is_equal([1, 1])


func test_the_minute_ratings_are_in_the_stats() -> void:
	var stats := NightStats.new()
	assert_str(stats.panel_text(0, 0)).contains("Minute ratings: (rated at closing)")
	stats.minute_ratings = {"peak": {"at": 1422, "level": 4.0, "base": 2.8, "why": "Ji-ho's big moment"}, "peak_words": "the peak minute, 11:42pm: Ji-ho's big moment",
		"points": 0.6, "bumps": {"moment": 2, "card": 3}, "on_camera": 1, "highest": 6.2}
	assert_str(stats.panel_text(0, 0)).contains("Minute ratings: peak minute, 11:42pm: Ji-ho's big moment (+0.6 to the score) · bumps 5: card 3 · moment 2 · on camera 1 · the line's highest 6.2")
	assert_int(int(stats.summary({})["pd"]["minute"]["bumps"]["card"])).is_equal(3)


## The top bar's hovers and weather icon, counted for THE PD's line.
func test_the_top_bar_is_counted() -> void:
	var stats := NightStats.new()
	assert_str(stats.top_bar_text()).contains("the night's 0").contains("none shown")
	stats.top_bar_hovered("moment")
	stats.top_bar_hovered("graph")
	stats.top_bar_hovered("graph")
	stats.top_bar_icon("☂", "light drizzle")
	stats.top_bar_hovered("ratings")
	stats.top_bar_hovered("opened_the_show")
	stats.top_bar_hovered("crew_badge")
	stats.top_bar_hovered("crew_row")
	stats.top_bar_hovered("crew_row")
	assert_str(stats.top_bar_text()).is_equal("Top bar: hovers opened: the night's 1 · the minute line's 2 · the ratings' 1 · the crew's 1 (their menu row 2) · The show opened from it 1 · weather ☂ (light drizzle)")
	assert_str(stats.panel_text(0, 0)).contains("Top bar:")
	assert_bool(stats.summary({})["pd"].has("top_bar")).is_true()


func test_how_the_game_ran_fps_slow_frames_memory_errors_freezes_and_saves() -> void:
	DebugLog._file = null  # (the notes wait for a night's file: read them there)
	DebugLog._waiting = []
	var stats := NightStats.new()
	for i in 58:
		stats.record_frame(1.0 / 60.0, 800.0, 2000.0)
	stats.record_frame(0.25, 1200.4, 2500.0)  # (slow)
	stats.record_frame(1.5, 900.0, 2100.0)  # (a hitch: noted then and there, with what it was doing)
	assert_int(int(stats.ran["frames"])).is_equal(60)
	assert_int(int(stats.ran["slow"])).is_equal(2)
	assert_int(int(stats.ran["hitches"])).is_equal(1)
	assert_float(float(stats.ran["worst_ms"])).is_equal_approx(1500.0, 0.01)
	assert_float(float(stats.ran["peak_ram_mb"])).is_equal_approx(1200.4, 0.01)
	assert_float(float(stats.ran["peak_vram_mb"])).is_equal(2500.0)
	assert_float(stats.average_fps()).is_equal_approx(60 / (58 / 60.0 + 1.75), 0.1)
	assert_str(str(DebugLog._waiting[-1])).contains("Hitch: a frame took 1.5s (last note: ")
	stats.ran["errors"] = {"count": 2, "kept": ["Couldn't save the bar (game.gd:160, save)"], "repeated": {}}
	stats.ran["freezes"] = 1
	stats.ran["longest_freeze"] = 14.2
	stats.ran["saves"] = {"ok": 21, "failed": 1, "longest_ms": 48}
	var text := "\n".join(stats.ran_lines())
	assert_str(text).contains("Frames 60 · avg 22 fps · over 100 ms 2 · worst 1500 ms · hitches (over 1s) 1")
	assert_str(text).contains("Memory at most 1200 MB · video memory 2500 MB")
	assert_str(text).contains("Freezes (still for 10s or more) 1, longest 14s")
	assert_str(text).contains("Errors 2: Couldn't save the bar")
	assert_str(text).contains("Saves 21 · FAILED 1 · longest 48 ms")
	assert_str(stats.panel_text(0, 0)).contains("[b]HOW IT RAN[/b]")
	var logged: Dictionary = stats.summary({})["ran"]
	assert_int(int(logged["slow"])).is_equal(2)
	assert_int(int(logged["errors"]["count"])).is_equal(2)
	assert_float(float(logged["average_fps"])).is_equal_approx(stats.average_fps(), 0.01)
	DebugLog._waiting = []


## The AI's queue (Stage 7, 6 Dec): how long a newcomer's calls waited for their turn, and the
## rest, on the stats panel and in the saved stats.
func test_the_ais_queue() -> void:
	var stats := NightStats.new()
	assert_str(stats.panel_text(0, 0)).not_contains("The AI's queue")  # (no calls, no line)
	stats.record_queue(0.5, true)
	stats.record_queue(1.5, true)
	stats.record_queue(3.0, false)
	assert_str(stats.panel_text(0, 0)).contains("The AI's queue: a newcomer's calls waited 1.0s on average (longest 1.5, 2 calls) · the rest 3.0s (longest 3.0, 1 calls)")
	var saved: Dictionary = stats.summary({})["people"]["ai_queue_seconds"]
	assert_int(int(saved["urgent"]["calls"])).is_equal(2)
	assert_float(float(saved["rest"]["longest"])).is_equal(3.0)


## The leak (6 Dec): what's alive as the night opens and ends, in HOW IT RAN and the saved stats;
## Godot's own monitors when nothing's given.
func test_whats_alive_as_the_night_opens_and_ends() -> void:
	var stats := NightStats.new()
	stats.count_alive("open", {"objects": 100, "resources": 40, "nodes": 30, "orphan_nodes": 2, "ram_mb": 360.0, "vram_mb": 180.0, "texture_mb": 120.0, "buffer_mb": 20.0})
	assert_str("
".join(stats.ran_lines())).contains("Alive as the night opened: objects 100, resources 40, nodes 30 (orphans 2), memory 360 MB, video 180 MB (textures 120, buffers 20)").not_contains("as the night ended")
	stats.count_alive("close")
	assert_int(int(stats.ran["counts"]["close"]["objects"])).is_greater(0)
	assert_str("
".join(stats.ran_lines())).contains("Alive as the night ended: objects ")
	assert_int(int(stats.summary({})["ran"]["counts"]["open"]["resources"])).is_equal(40)

