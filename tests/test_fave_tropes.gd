extends "res://tests/support/bar_test.gd"
## Tests for the user's fave tropes (rules/fave_tropes.gd, the topics in rules/talk.gd): everyone's
## MBTI and year's animal (kept with a regular, on their card, told to the AI), the MBTI and age
## topics (age only with a gap, never how old anyone looks), the royal titles in teasing and the
## writers' guide, doubled words as food arrives, each spotted in a line for the night's stats, and
## the canned AI's lines passing the game's own checks.

const FaveTropes = preload("res://scripts/rules/fave_tropes.gd")
const Talk = preload("res://scripts/rules/talk.gd")
const Prompts = preload("res://scripts/ai/prompts.gd")
const Regulars = preload("res://scripts/rules/regulars.gd")
const NightStats = preload("res://scripts/bar/night_stats.gd")
const Glossary = preload("res://scripts/rules/glossary.gd")
const SCENE := "res://scenes/visit.tscn"
const TEST_SAVES := "user://test_saves_fave_tropes/"
const TEST_STATS := "user://test_stats_fave_tropes/"
const TEST_TRANSCRIPTS := "user://test_transcripts_fave_tropes/"


func _setup() -> void:
	Hooks.random_seed = 1357
	Hooks.run_clock = false  # (the clock held: a slow machine ran the whole night out before anything happened, GitHub 5 Dec)



func test_everyone_has_a_type_and_a_year_s_animal() -> void:
	assert_int(FaveTropes.MBTI.size()).is_equal(16)
	var seen := {}
	for k in 200:
		seen[FaveTropes.pick_mbti(k / 200.0)] = true
	assert_int(seen.size()).is_equal(16)  # (every type turns up)
	assert_str(FaveTropes.pick_mbti(0.0)).is_equal("INFP")  # (the likeliest first)
	assert_str(str(FaveTropes.animal(30, 2026)["id"])).is_equal("rat")  # (born 1996)
	assert_str(str(FaveTropes.animal("38", 2026)["id"])).is_equal("dragon")  # (born 1988)
	assert_dict(FaveTropes.animal("", 2026)).is_empty()
	var customer := {"name": "Kim Min-ji", "age": 40}
	assert_bool(FaveTropes.fill_in(customer, 0.5, 2026)).is_true()
	assert_str(str(customer["tti"])).is_equal("tiger")  # (born 1986)
	var type := str(customer["mbti"])
	assert_bool(FaveTropes.fill_in(customer, 0.99, 2026)).is_false()  # (kept: a regular's the same each visit)
	assert_str(str(customer["mbti"])).is_equal(type)
	assert_str(FaveTropes.card_text(customer)).is_equal("%s · 호랑이띠, the tiger" % type)
	assert_str(FaveTropes.prompt_text(customer)).contains("Their MBTI is %s" % type).contains("year of the tiger")
	# Kept with a regular, from their first visit.
	customer.merge({"hangul": "", "gender": "woman", "job": "nurse", "speech_style": "quick", "appearance": "tired"})
	var regular := Regulars.new_regular(customer, {}, [], 3, 1, 20 * 60, 0.5)
	assert_str(str(regular["mbti"])).is_equal(type)
	assert_str(str(regular["tti"])).is_equal("tiger")
	# Told to the AI (as they are, if it comes up).
	customer.merge({"mood": "tired", "reason": "a long shift"})
	assert_str(Prompts.describe_person(customer)).contains("Their MBTI is %s" % type)


func test_the_topics_mbti_and_age() -> void:
	assert_bool(Talk.CHAT_TOPICS.has("mbti")).is_true()
	assert_bool(Talk.OWNER_TOPICS.has("mbti")).is_true()
	assert_bool(Talk.LIGHT_TOPICS.has("mbti") and Talk.LIGHT_TOPICS.has("age_gap")).is_true()
	assert_str(Talk.CHAT_TOPICS["age_gap"]).contains("kkondae").contains("never how old anyone looks")
	assert_bool(Talk.has_age_gap([24, 51])).is_true()
	assert_bool(Talk.has_age_gap([24, 30, ""])).is_false()
	assert_bool(Talk.has_age_gap([40])).is_false()
	# Age only with a gap in the chat.
	var with_gap := {}
	var without := {}
	for k in 400:
		with_gap[Talk.pick_chat_topic(k / 400.0, "none", "", false, false, true)] = true
		without[Talk.pick_chat_topic(k / 400.0, "none", "", false, false, false)] = true
	assert_bool(with_gap.has("age_gap")).is_true()
	assert_bool(without.has("age_gap")).is_false()
	assert_bool(without.has("mbti")).is_true()
	# How old someone looks crosses the line, as looks always have.
	assert_str(Talk.crosses_line("Ha, you look old tonight")).is_not_empty()
	assert_str(Talk.crosses_line("Back in my day we poured for our elders")).is_empty()


func test_the_royal_titles_in_teasing_and_the_writers_guide() -> void:
	assert_str(Talk.CHAT_TOPICS["ribbing"]).contains("Ye, jeonha").contains("Ye, mama")
	assert_str(Talk.OWNER_TOPICS["ribbing"]).contains("Ye, jeonha")
	assert_str(Prompts.STYLE_GUIDE).contains("jeoha").contains("daebi mama").contains("daewang daebi mama").contains("behind their back").contains("never how they look")
	for word in ["jeoha", "mama", "jungjeon", "daebi", "daewang", "gogi", "chijeu", "kkondae", "ajae", "saju", "mbti"]:
		assert_bool(Glossary.lookup().has(word)).override_failure_message(word).is_true()


func test_doubled_words_as_food_arrives() -> void:
	assert_str(FaveTropes.doubled_word(["dakgalbi"], 0.0)).is_equal("Gogi gogi!")
	assert_str(FaveTropes.doubled_word(["pajeon"], 0.0)).is_equal("Daebak daebak!")
	assert_str(FaveTropes.doubled_moment(["dakgalbi"], 0.0, 0.0)).contains("Gogi gogi!").starts_with(FaveTropes.DOUBLED_LEAD)
	assert_str(FaveTropes.doubled_moment(["dakgalbi"], FaveTropes.DOUBLED_CHANCE, 0.0)).is_empty()  # (now and then)
	assert_str(FaveTropes.doubled_moment(["soju"], 0.0, 0.0)).is_empty()  # (food, not a drink)


func test_each_trope_spotted_and_counted() -> void:
	assert_array(FaveTropes.spot("What's your MBTI? You're such an ENFP.")).is_equal(["mbti"])
	assert_array(FaveTropes.spot("I'm a typical A-type, my mum says.")).is_equal(["mbti"])
	assert_array(FaveTropes.spot("Ye, jeonha. Anything else, Your Majesty?")).is_equal(["royal"])
	assert_array(FaveTropes.spot("Listen to the kkondae, back in my day indeed.")).is_equal(["age"])
	assert_array(FaveTropes.spot("Gogi gogi! Finally!")).is_equal(["doubled"])
	assert_array(FaveTropes.spot("고기 고기!")).is_equal(["doubled"])
	assert_array(FaveTropes.spot("No no, bye bye, really really, it's fine.")).is_empty()
	assert_array(FaveTropes.spot("A quiet night, and the rain on the tarp.")).is_empty()
	var stats := NightStats.new()
	stats.note_tropes(["mbti", "doubled"])
	stats.note_tropes(["doubled"])
	assert_str(stats.fave_tropes_text()).is_equal("Fave tropes heard: MBTI 1 · royal titles 0 · age 0 · doubled words 2")


func test_the_canned_ai_s_lines_pass_the_game_s_checks() -> void:
	for topic in FaveTropes.CANNED:
		for line in FaveTropes.CANNED[topic]:
			assert_str(Talk.validate_line({"line": line}, "Kim Min-ji", "", [], ["Kim Min-ji", "Park Ji-ho"])).override_failure_message("«%s»" % line).is_empty()
			assert_bool(FaveTropes.spot(line).is_empty()).override_failure_message("«%s» isn't spotted" % line).is_false()
	assert_str(FaveTropes.canned_line("the_cat", 0.5)).is_empty()  # (only the tropes' own topics)


func test_in_the_tent_a_customer_s_type_on_their_card() -> void:
	var runner := scene_runner(SCENE)
	var scene = runner.scene()
	assert_bool(await _wait_until(func(): return not scene.busy and not scene._owner.is_empty())).is_true()
	scene._arrive(scene._clock)
	assert_bool(await _wait_until(func(): return not scene._guests.is_empty())).override_failure_message("nobody came in").is_true()
	var guest = scene._guests[0]
	assert_bool(FaveTropes.MBTI.has(str(guest.customer.get("mbti", "")))).is_true()
	var rows: Array = scene._hover_card(guest)["rows"]
	assert_bool(rows.any(func(row): return row[0] == "Type" and str(row[1]).begins_with(str(guest.customer["mbti"])))).is_true()
	assert_str(scene._stats.panel_text(0, 0)).contains("Fave tropes heard:")
	for each in scene._guests:
		each.stay_left = 0.0
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()
