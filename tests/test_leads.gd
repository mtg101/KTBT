extends GdUnitTestSuite
## Tests for scripts/rules/leads.gd: the PD's leads (from last episode's cliffhanger, a card
## playing out, a pair hitting it off, a regular's thread; one a person, three at most) and the
## viewers' requests (when they come, what they ask in the stream's place, followed in time or let
## go, the 3am cheer), every request's words passing the viewers' check and their Korean explained.

const Leads = preload("res://scripts/rules/leads.gd")
const Viewers = preload("res://scripts/rules/viewers.gd")
const NightRules = preload("res://scripts/rules/night_rules.gd")
const Glossary = preload("res://scripts/rules/glossary.gd")
const Story = preload("res://scripts/rules/story.gd")

const OPEN := float(NightRules.OPEN_MINUTES)


func _dice(seed_value := 7) -> RandomNumberGenerator:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value
	return dice


func _facts() -> Dictionary:
	return {"here": ["Kim Ji-ho", "Lee Min-su", "Choi Do-yun", "Han Seo-yeon"],
		"cliffhanger": {"kind": "comes_back", "who": ["Han Seo-yeon"], "teaser": "Will Seo-yeon come back?"},
		"cards": [{"who": "Choi Do-yun", "card": "The ex walks past"}],
		"pairs": [{"a": "Kim Ji-ho", "b": "Lee Min-su", "why": "Ji-ho and Min-su got friendlier tonight."}],
		"threads": [{"who": "Han Seo-yeon", "text": "a job interview on Friday"}, {"who": "Lee Min-su", "text": "moving house next week"}]}


func test_leads_come_from_what_the_game_knows_one_a_person_three_at_most() -> void:
	var leads := Leads.gather(_facts())
	assert_array(leads.map(func(l): return l["kind"])).is_equal(["cliffhanger", "card", "pair"])
	assert_str(str(leads[0]["who"])).is_equal("Han Seo-yeon")
	assert_str(str(leads[0]["words"])).is_equal("Seo-yeon: last time's cliffhanger")
	assert_str(str(leads[0]["why"])).contains("Will Seo-yeon come back?")
	assert_str(str(leads[1]["words"])).is_equal("Do-yun: the ex walks past")
	assert_str(str(leads[2]["words"])).is_equal("Ji-ho & Min-su hitting it off")
	# Room for more: the threads, but never someone who's already got one (Seo-yeon, Min-su).
	assert_int(Leads.gather(_facts(), 6).size()).is_equal(3)
	var no_cliff := _facts()
	no_cliff["cliffhanger"] = {}
	no_cliff["pairs"] = []
	var threads := Leads.gather(no_cliff)
	assert_array(threads.map(func(l): return l["kind"])).is_equal(["card", "thread", "thread"])
	assert_str(str(threads[1]["why"])).contains("a job interview on Friday")
	# Fewer when a viewer's request is up (it takes a place).
	assert_int(Leads.gather(_facts(), Leads.MOST - 1).size()).is_equal(2)
	# A cliffhanger whose people aren't here yet is still a lead, to watch for (nobody to follow);
	# the cat's is the cat's.
	var gone := _facts()
	gone["here"] = ["Kim Ji-ho"]
	var waiting: Dictionary = Leads.gather(gone)[0]
	assert_str(str(waiting["kind"])).is_equal("cliffhanger")
	assert_str(str(waiting["who"])).is_empty()
	assert_str(str(waiting["words"])).is_equal("will Seo-yeon come back?")
	gone["cliffhanger"] = {"kind": "cat_strikes", "who": [], "teaser": "Will the cat steal again?"}
	assert_str(str(Leads.gather(gone)[0]["who"])).is_equal("cat")
	assert_array(Leads.gather({})).is_empty()
	for lead in Leads.gather(_facts(), 6):
		assert_int(str(lead["words"]).length()).is_less_equal(Leads.WORDS_MOST)


## Every kind of cliffhanger gets its lead before it can come true (3 Dec: 0 cliffhanger leads in
## 20 nights, as comes_back comes true as they sit down, full_house is about nobody, and
## stays_away had failed by the time its person was here to be a lead).
func test_a_cliffhanger_is_a_lead_from_opening_whatever_its_kind() -> void:
	var cliff := func(kind: String, who: Array) -> Dictionary:
		return Leads.gather({"here": [], "seated": 3, "cliffhanger": {"kind": kind, "who": who, "teaser": "teaser"}})[0]
	assert_str(str(cliff.call("comes_back", ["Han Seo-yeon"])["words"])).is_equal("will Seo-yeon come back?")
	assert_str(str(cliff.call("stays_away", ["Han Seo-yeon"])["words"])).is_equal("will Seo-yeon stay away?")
	var full: Dictionary = cliff.call("full_house", [])
	assert_str(str(full["words"])).is_equal("every stool taken again?")
	assert_str(str(full["why"])).contains("3 of %d stools" % NightRules.SEATS)
	assert_str(str(cliff.call("tears", [])["words"])).is_equal("tears again?")
	assert_str(str(cliff.call("closer", ["Kim Ji-ho", "Lee Min-su"])["words"])).is_equal("waiting for Ji-ho & Min-su")
	for kind in Story.CLIFFHANGERS:
		if kind != "other":
			assert_bool(Leads.gather({"here": [], "cliffhanger": {"kind": kind, "who": ["Han Seo-yeon"], "teaser": ""}}).is_empty()) 				.override_failure_message("no lead for a %s cliffhanger" % kind).is_false()
	# Staying away, but they came: it won't come true tonight, so no lead.
	assert_array(Leads.gather({"here": ["Han Seo-yeon"], "cliffhanger": {"kind": "stays_away", "who": ["Han Seo-yeon"], "teaser": ""}})).is_empty()


func test_requests_come_about_once_an_hour_from_the_leads_the_cat_the_owner_and_the_food() -> void:
	var dice := _dice()
	var first := Leads.first_request(OPEN, dice)
	assert_float(first).is_between(OPEN + Leads.REQUEST_FIRST - Leads.REQUEST_SPREAD, OPEN + Leads.REQUEST_FIRST + Leads.REQUEST_SPREAD)
	assert_float(Leads.next_request(first, dice) - first).is_between(Leads.REQUEST_EVERY - Leads.REQUEST_SPREAD, Leads.REQUEST_EVERY + Leads.REQUEST_SPREAD)
	assert_dict(Leads.request([], {}, "phone", OPEN, dice)).is_empty()  # (nothing to ask for)
	var leads := Leads.gather(_facts())
	var abouts := {}
	for seed_value in 60:
		var asked := Leads.request(leads, {"cat": "Nabi", "owner": "Park Mi-sook", "eating": ["Kim Ji-ho"]}, "phone", OPEN + 60, _dice(seed_value))
		abouts[asked["about"]] = true
		assert_bool(Viewers.HANDLES.has(str(asked["viewer"]))).is_true()
		assert_str(str(asked["place"])).is_equal("live")
		assert_str(str(asked["hangul"])).is_equal("실시간 채팅")
		assert_float(float(asked["at"])).is_equal(OPEN + 60)
		assert_str(str(asked["text"])).not_contains("{")
	assert_array(abouts.keys()).contains(["cat", "owner", "food", "pair", "card", "cliffhanger"])
	# Higher up, the comments and the board.
	assert_str(str(Leads.request(leads, {}, "video", OPEN, _dice())["place"])).is_equal("comments")
	assert_str(str(Leads.request(leads, {}, "network", OPEN, _dice())["place"])).is_equal("board")


func test_a_request_is_followed_with_the_camera_or_a_card_in_time_or_let_go() -> void:
	var asked := {"viewer": "soju_aunty", "about": "cat", "who": "cat", "text": "show the cat!!", "english": "live chat", "at": OPEN + 60, "waited": 10.0}
	assert_bool(Leads.followed(asked, "cat", [])).is_true()
	assert_bool(Leads.followed(asked, "Kim Ji-ho", [])).is_false()
	asked["who"] = "Kim Ji-ho"
	assert_bool(Leads.followed(asked, "", ["Kim Ji-ho"])).is_true()  # (a card on them)
	assert_bool(Leads.lapsed(asked)).is_false()
	# Real seconds, long enough to read and click (3 Dec: 20 game minutes was 2 to 11 seconds).
	assert_float(Leads.FOLLOW_SECONDS).is_greater_equal(30.0)
	asked["waited"] = Leads.FOLLOW_SECONDS + 1.0
	assert_bool(Leads.lapsed(asked)).is_true()
	assert_bool(Leads.followed(asked, "", ["Kim Ji-ho"])).is_false()  # (too late)
	assert_bool(Leads.lapsed({})).is_false()
	assert_bool(Leads.followed({}, "cat", [])).is_false()
	assert_str(Leads.log_text(asked)).contains("soju_aunty")


## Never about someone paying up or leaving, and let go if they go (3 Dec: Hee-seo's food asked
## for 12 seconds after she'd paid); none while the bar's nearly empty.
func test_a_request_is_never_about_someone_going_nor_asked_in_an_empty_bar() -> void:
	var leads := Leads.gather(_facts())
	for seed_value in 60:
		var asked := Leads.request(leads, {"eating": ["Kim Ji-ho"], "going": ["Kim Ji-ho"]}, "phone", OPEN + 60, _dice(seed_value))
		if not asked.is_empty():
			assert_str(str(asked["who"])).is_not_equal("Kim Ji-ho")
			assert_str(str(asked["text"])).not_contains("Ji-ho")
			assert_float(float(asked["waited"])).is_equal(0.0)
	var about := {"who": "Kim Ji-ho"}
	assert_bool(Leads.gone(about, ["Kim Ji-ho", "Lee Min-su"], [])).is_false()
	assert_bool(Leads.gone(about, ["Kim Ji-ho", "Lee Min-su"], ["Kim Ji-ho"])).is_true()  # (paying up)
	assert_bool(Leads.gone(about, ["Lee Min-su"], [])).is_true()  # (gone)
	assert_bool(Leads.gone({"who": "cat"}, [], [])).is_false()  # (the cat and the owner never go)
	assert_bool(Leads.gone({}, [], [])).is_false()
	assert_bool(Leads.can_ask(Leads.REQUEST_FEWEST - 1)).is_false()
	assert_bool(Leads.can_ask(Leads.REQUEST_FEWEST)).is_true()


func test_every_request_and_cheer_passes_the_viewers_check_and_explains_its_korean() -> void:
	var known := ["Kim Ji-ho", "Lee Min-su", "Park Mi-sook", "Nabi"]
	var facts := {"known": known, "figure": "4.2%", "served": []}
	var named := {"{who}": "Ji-ho", "{other}": "Min-su", "{owner}": "Mi-sook", "{cat}": "Nabi"}
	var all_words: Array = Leads.CHEERS.duplicate()
	for about in Leads.ASKS:
		all_words.append_array(Leads.ASKS[about])
	for words in all_words:
		var text := str(words)
		for key in named:
			text = text.replace(key, named[key])
		var comment := {"viewer": "night_owl", "about": "request", "text": text}
		assert_str(Viewers.check(comment, facts)).override_failure_message(text).is_empty()
	# The cheer, from whoever asked, about whoever it was.
	var cheer := Leads.cheer({"who": "cat"}, _dice())
	assert_bool(Leads.CHEERS.any(func(c): return str(c).replace("{who}", "the cat") == cheer)).is_true()


func test_the_3am_comments_have_the_cheer_from_whoever_asked() -> void:
	var info := {"rung": "phone", "score": 5.0, "owner": "Park Mi-sook", "cat": "Nabi", "taken_cards": [],
		"request": {"viewer": "soju_aunty", "who": "cat", "cheer": "they actually listened ㅋㅋㅋ"}}
	var board := Viewers.pick([], info, _dice())
	assert_str(str(board["comments"][1]["about"])).is_equal("request")
	assert_str(str(board["comments"][1]["viewer"])).is_equal("soju_aunty")
	assert_str(str(board["comments"][1]["text"])).is_equal("they actually listened ㅋㅋㅋ")
	assert_int(board["comments"].filter(func(c): return c["viewer"] == "soju_aunty").size()).is_equal(1)  # (nobody else gets their handle)
	assert_str(str(Viewers.ai_facts(board, info)["comments"][1]["happened"])).contains("follow the cat")
	# None followed: no cheer.
	info.erase("request")
	assert_bool(Viewers.pick([], info, _dice())["comments"].any(func(c): return c["about"] == "request")).is_false()


func test_the_leads_meaning_and_requests_korean_are_explained() -> void:
	for word in ["실시간 채팅", "댓글", "시청자 게시판"]:
		assert_str(Glossary.hangul_tip(word)).is_not_empty()
	assert_str(Leads.MEANS).contains("never goals")


## A regular with a big moment from past nights is a CALLBACK lead; and one of each kind comes
## before a second of any (3 Dec: cards filled every place, 62 card leads to 0 threads in 10 nights).
func test_a_story_from_before_is_a_lead_and_every_kind_gets_a_look_in() -> void:
	var facts := {"here": ["Kim Ji-ho", "Lee Min-su", "Choi Do-yun", "Han Seo-yeon", "Park Hee-seung"],
		"cards": [{"who": "Choi Do-yun", "card": "The ex walks past"}, {"who": "Kim Ji-ho", "card": "A phone rings"}, {"who": "Lee Min-su", "card": "A text"}],
		"threads": [{"who": "Han Seo-yeon", "text": "a job interview on Friday"}],
		"callbacks": [{"who": "Park Hee-seung", "text": "Her sister's wedding speech, in May."}]}
	var leads := Leads.gather(facts)
	assert_array(leads.map(func(l): return l["kind"])).is_equal(["card", "thread", "callback"])
	assert_str(str(leads[2]["words"])).is_equal("Hee-seung: a story from before")
	assert_str(str(leads[2]["why"])).contains("wedding speech")
	assert_array(Leads.gather(facts, 5).map(func(l): return l["kind"])).is_equal(["card", "thread", "callback", "card", "card"])
	assert_bool(Leads.KINDS.has("callback") and Leads.ASKS.has("callback")).is_true()
