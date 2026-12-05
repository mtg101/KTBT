extends GdUnitTestSuite
## Tests for scripts/rules/groups.gd: customers coming in together (what they are to each other,
## who they are, how they pay).

const Groups = preload("res://scripts/rules/groups.gd")
const Orders = preload("res://scripts/rules/orders.gd")
const Talk = preload("res://scripts/rules/talk.gd")
const Glossary = preload("res://scripts/rules/glossary.gd")
const Story = preload("res://scripts/rules/story.gd")
const Prompts = preload("res://scripts/ai/prompts.gd")
const CannedAi = preload("res://scripts/ai/canned_ai.gd")


func test_what_two_people_are_to_each_other() -> void:
	var total := 0.0
	for kind in Groups.KINDS:
		total += float(Groups.KINDS[kind]["chance"])
		var pay: Dictionary = Groups.KINDS[kind]["pay"]
		assert_float(pay.values().reduce(func(a, b): return a + b, 0.0)).is_equal_approx(1.0, 0.001)
	assert_float(total).is_equal_approx(1.0, 0.001)
	assert_str(Groups.pick(0.0)).is_equal("couple")
	assert_str(Groups.pick(0.999)).is_equal("sunbae")
	assert_bool(Groups.info("regulars")["close"]).is_true()
	assert_dict(Groups.info("no such")).is_empty()
	assert_str(Groups.note("colleagues", "Kim Ji-ho")).contains("Kim Ji-ho").contains("hoesik").contains("by name")
	assert_str(Groups.is_to("sunbae")).contains("hoobae")


func test_who_comes_with_whom() -> void:
	assert_str(Groups.second_gender("couple", "woman", 0.5, 0.0)).is_equal("man")
	assert_str(Groups.second_gender("couple", "woman", 0.05, 0.0)).is_equal("woman")  # (now and then)
	assert_str(Groups.second_gender("colleagues", "woman", 0.5, 0.7)).is_equal("man")
	assert_str(Groups.second_age_range("sunbae", "40s", 0.5)).is_equal("30s")  # (the hoobae's younger)
	assert_str(Groups.second_age_range("sunbae", "20s", 0.5)).is_equal("20s")
	assert_str(Groups.second_age_range("couple", "50s", 0.1)).is_equal("50s")
	assert_str(Groups.second_age_range("colleagues", "30s", 0.1)).is_equal("40s")


func test_how_they_pay() -> void:
	assert_str(Groups.pay_style("sunbae", 0.5)).is_equal("one_pays")
	assert_str(Groups.pay_style("sunbae", 0.9)).is_equal("fight")
	assert_str(Groups.pay_style("school_friends", 0.5)).is_equal("fight")
	assert_str(Groups.pay_style("couple", 0.95)).is_equal("split")
	assert_int(Groups.payer("sunbae", 0.9)).is_equal(0)  # (the sunbae pays)
	assert_int(Groups.payer("couple", 0.9)).is_equal(1)
	assert_int(Groups.bill_fight_loser(0.2)).is_equal(0)
	assert_int(Groups.bill_fight_loser(0.7)).is_equal(1)


## Greeted and ordering together (Stage 7: the owner's the bottleneck): one welcome for a pair,
## one of them ordering for both now and then (a sunbae nearly always), the order shared out.
func test_greeted_and_ordering_together() -> void:
	assert_str(Talk.pair_welcome("")).is_equal(Talk.PAIR_WELCOME)
	assert_str(Talk.pair_welcome("★★")).is_equal(Talk.door_welcome("★★"))  # (a regular: how close they are says it)
	assert_int(Glossary.words_in(Talk.PAIR_WELCOME).size()).is_equal(2)  # (eoseo oseyo, du bun: both explained on hover)
	for kind in Groups.KINDS:
		assert_bool(Groups.orders_together(kind, 0.0)).is_true()
		assert_bool(Groups.orders_together(kind, 0.99)).is_false()
	assert_bool(Groups.orders_together("sunbae", 0.7)).is_true()
	assert_bool(Groups.orders_together("colleagues", 0.7)).is_false()
	assert_str(Groups.for_two_note("couple", ["Park Ji-ho"])).contains("Park Ji-ho").contains("for both of them").contains("between 3 and 5")
	# Shared out: a drink each, the food to the other first, so both have something.
	assert_array(Groups.share_out(["soju", "soju", "tteokbokki", "gyeran_mari"])).is_equal([["soju", "gyeran_mari"], ["soju", "tteokbokki"]])
	assert_array(Groups.share_out(["makgeolli", "pajeon"])).is_equal([["makgeolli"], ["pajeon"]])
	# A pair's order may be bigger than one person's.
	var five := {"items": ["soju", "soju", "tteokbokki", "pajeon", "gyeran_mari"], "line": "Two soju, tteokbokki, pajeon and gyeranmari to share, please."}
	assert_str(Orders.validate_order(five.duplicate(true), 2, 2)).contains("most is 4")
	assert_str(Orders.validate_order(five.duplicate(true), Groups.PAIR_MAX_MAINS, Groups.PAIR_MAX_DRINKS, Groups.PAIR_MAX_ITEMS)).is_empty()
	# The canned AI's order for two passes the same check.
	var canned := CannedAi.new()
	for k in 20:
		var order: Dictionary = canned._order_for_two("Imo")
		assert_str(Orders.validate_order(order, Groups.PAIR_MAX_MAINS, Groups.PAIR_MAX_DRINKS, Groups.PAIR_MAX_ITEMS)).override_failure_message(str(order)).is_empty()
	# The prompt's told.
	var owner_data := {"name": "Park Mi-sook", "age": 58, "title": "Imo", "archetype": "a gruff ajumma", "appearance": "short grey perm", "personality": "blunt", "speech_style": "short", "secret": "a son abroad"}
	var customer := {"name": "Kim Min-ji", "age": 30, "job": "nurse", "appearance": "tired", "mood": "tired", "reason": "a long shift", "speech_style": "quick", "gender": "woman"}
	var asked := str(Prompts.order_messages(owner_data, customer, {"day": "Friday", "time": "9pm", "weather": "rain"}, "soju", [], false, false, "", Groups.for_two_note("couple", ["Park Ji-ho"]))[1]["content"])
	assert_str(asked).contains("ordering for both of them").not_contains("Order between 2 and 4 items")


## The story: who came in with whom, in the diary's facts and "Previously on…"'s scenes.
func test_who_came_in_with_whom_in_the_story() -> void:
	var events := [
		{"kind": "sat_down", "name": "Kim Min-ji", "seated": 1, "at": 1200},
		{"kind": "sat_down", "name": "Park Ji-ho", "seated": 2, "at": 1201, "together": "school_friends", "with": "Kim Min-ji"},
		{"kind": "paid", "name": "Kim Min-ji", "gender": "woman", "job": "nurse", "ordered": "soju"},
		{"kind": "paid", "name": "Park Ji-ho", "gender": "man", "job": "chef", "ordered": "pajeon"},
	]
	var facts := Story.diary_facts(events, {"day": "Friday", "weather": "rain", "customers": 2})
	var people: Array = facts["people"]
	assert_str(str(people[0].get("came_with", ""))).is_equal("Park Ji-ho")
	assert_str(str(people[1].get("came_with", ""))).is_equal("Kim Min-ji")
	assert_bool(facts["happenings"].any(func(h): return str(h["text"]) == "Kim Min-ji and Park Ji-ho came in together: old school friends catching up.")).is_true()
	assert_str(Prompts.diary_facts_text(facts)).contains("came in with Park Ji-ho (old school friends catching up)")


## Threes (no fours: five stools): now and then a group's three, who come in only if there's room
## for three now; welcomed together ("Se bun-iseyo?"), one ordering for all of them, shared out
## three ways, a three-way bill fight, and the story with all three.
func test_threes() -> void:
	var total := 0.0
	for kind in Groups.THREES:
		total += float(Groups.THREES[kind]["chance"])
		assert_int(Groups.size_of(kind)).is_equal(3)
		var pay: Dictionary = Groups.THREES[kind]["pay"]
		assert_float(pay.values().reduce(func(a, b): return a + b, 0.0)).is_equal_approx(1.0, 0.001)
	assert_float(total).is_equal_approx(1.0, 0.001)
	assert_str(Groups.pick_three(0.0)).is_equal("nurses")
	assert_str(Groups.pick_three(0.999)).is_equal("old_friends")
	assert_int(Groups.size_of("couple")).is_equal(2)
	assert_str(Groups.names_text(["A", "B", "C"])).is_equal("A, B and C")
	assert_str(Groups.names_text(["A", "B"])).is_equal("A and B")
	# Welcomed together.
	assert_str(Talk.pair_welcome("", 3)).is_equal(Talk.THREE_WELCOME)
	assert_int(Glossary.words_in(Talk.THREE_WELCOME).size()).is_equal(2)
	# Who pays, and the fight, three ways.
	var seen := {}
	for k in 30:
		seen[Groups.bill_fight_loser(k / 30.0, 3)] = true
	assert_int(seen.size()).is_equal(3)
	assert_int(Groups.payer("team", 0.99, 3)).is_equal(2)
	# One ordering for all three: shared out so each has something.
	assert_str(Groups.for_two_note("nurses", ["B", "C"])).contains("B and C").contains("all 3 of them").contains("between 3 and 7")
	var shares := Groups.share_out(["soju", "soju", "soju", "tteokbokki", "pajeon"], 3)
	assert_array(shares).is_equal([["soju"], ["soju", "pajeon"], ["soju", "tteokbokki"]])
	var canned := CannedAi.new()
	var limits := Groups.order_limits(3)
	for k in 20:
		var order: Dictionary = canned._order_for_two("Imo", 3)
		assert_str(Orders.validate_order(order, int(limits["mains"]), int(limits["drinks"]), int(limits["items"]))).override_failure_message(str(order)).is_empty()
	# The story, with all three.
	var events := [
		{"kind": "sat_down", "name": "A", "seated": 1, "at": 1200},
		{"kind": "sat_down", "name": "B", "seated": 2, "at": 1200, "together": "nurses", "with": "A"},
		{"kind": "sat_down", "name": "C", "seated": 3, "at": 1200, "together": "nurses", "with": "A"},
		{"kind": "paid", "name": "C", "gender": "woman", "job": "nurse", "ordered": "soju"},
	]
	var facts := Story.diary_facts(events, {"day": "Friday", "weather": "rain", "customers": 3})
	assert_str(str(facts["people"][0]["came_with"])).is_equal("A and B")
	assert_bool(facts["happenings"].any(func(h): return str(h["text"]) == "A, B and C came in together: three nurses just off a night shift.")).is_true()
