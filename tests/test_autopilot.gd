extends GdUnitTestSuite
## Tests for scripts/bar/autopilot.gd: the autopilot PD's choices, on their own (it playing a
## night in a batch is in test_night.gd).

const Autopilot = preload("res://scripts/bar/autopilot.gd")
const Plants = preload("res://scripts/rules/plants.gd")
const NightStats = preload("res://scripts/bar/night_stats.gd")



## The menu board (Stage 8: 0 in 46 nights): read now and then through the night, never before the
## first card's time or after closing, counted, and the same for the same night.
func test_it_reads_the_menu_board_now_and_then() -> void:
	var pilot := Autopilot.new("bar-1 night 3")
	assert_bool(pilot.menu_due(float(Autopilot.FIRST_CARD) - 1.0)).is_false()
	var read := []
	var minutes := float(Autopilot.FIRST_CARD)
	while minutes < Autopilot.GIVE_UP_AT + 60:
		if pilot.menu_due(minutes):
			assert_bool(minutes < Autopilot.GIVE_UP_AT).is_true()
			read.append(minutes)
		minutes += 10.0
	assert_int(int(pilot.counts["menu"])).is_equal(read.size())
	var again := Autopilot.new("bar-1 night 3")
	var read_again := []
	minutes = float(Autopilot.FIRST_CARD)
	while minutes < Autopilot.GIVE_UP_AT + 60:
		if again.menu_due(minutes):
			read_again.append(minutes)
		minutes += 10.0
	assert_array(read_again).is_equal(read)
	# Over a week of nights, it's read on most.
	var nights_read := 0
	for night in 7:
		var crew := Autopilot.new("bar-1 night %d" % night)
		var was_read := false
		minutes = float(Autopilot.FIRST_CARD)
		while minutes < Autopilot.GIVE_UP_AT:
			was_read = crew.menu_due(minutes) or was_read
			minutes += 10.0
		nights_read += 1 if was_read else 0
	assert_int(nights_read).is_greater_equal(4)
	# In the stats' line for the crew.
	var stats := NightStats.new()
	stats.autopilot = {"menu": 2}
	assert_str(stats.panel_text(0, 0)).contains("menu read 2")


func test_its_cards_are_spread_over_the_evening_and_the_same_for_the_same_night() -> void:
	var pilot := Autopilot.new("bar-1 nights 3")
	pilot.plan(["phone", "rain", "cue_card", "ppl"], 18 * 60)
	assert_int(pilot.schedule.size()).is_equal(4)
	for k in pilot.schedule.size():
		assert_float(float(pilot.schedule[k]["at"])).is_between(float(Autopilot.FIRST_CARD), float(Autopilot.LAST_CARD))
		if k > 0:
			assert_float(float(pilot.schedule[k]["at"])).is_greater_equal(float(pilot.schedule[k - 1]["at"]))  # (soonest first)
	var again := Autopilot.new("bar-1 nights 3")
	again.plan(["phone", "rain", "cue_card", "ppl"], 18 * 60)
	assert_array(again.schedule).is_equal(pilot.schedule)  # (its own dice: the same night, the same plan)


func test_a_card_is_due_then_played_or_tried_again_later() -> void:
	var pilot := Autopilot.new("x")
	pilot.plan(["phone"], 18 * 60)
	var at := float(pilot.schedule[0]["at"])
	assert_dict(pilot.card_due(at - 1)).is_empty()  # (not yet)
	assert_str(str(pilot.card_due(at)["card"])).is_equal("phone")
	pilot.card_tried("phone", false, at)  # (couldn't be played: nobody with time left)
	assert_float(float(pilot.schedule[0]["at"])).is_equal(at + Autopilot.RETRY_MINUTES)
	pilot.card_tried("phone", true, at + Autopilot.RETRY_MINUTES)
	assert_array(pilot.schedule).is_empty()
	assert_int(int(pilot.counts["cards"])).is_equal(1)
	# Too late to try again: dropped.
	pilot.plan(["rain"], 18 * 60)
	pilot.card_tried("rain", false, Autopilot.GIVE_UP_AT - 1)
	assert_array(pilot.schedule).is_empty()


func test_its_write_ins_pass_the_checks_a_players_do() -> void:
	for card in Autopilot.WRITE_INS:
		assert_bool(Plants.is_write(card)).is_true()
		for words in Autopilot.WRITE_INS[card]:
			assert_str(str(Plants.check_written(card, words)["problem"])).override_failure_message("%s: %s" % [card, words]).is_empty()
	var pilot := Autopilot.new("y")
	pilot.plan(["cue_card"], 18 * 60)
	var due := pilot.card_due(Autopilot.LAST_CARD)
	assert_array(Autopilot.WRITE_INS["cue_card"]).contains([due["text"]])


func test_the_camera_pins_and_spins_now_and_then() -> void:
	var pilot := Autopilot.new("z")
	pilot.plan([], 18 * 60)
	var moves := 0
	var minutes := float(Autopilot.FIRST_CARD)
	for k in 40:
		minutes += Autopilot.CAMERA_EVERY
		var move := pilot.camera_due(minutes, 4, k % 2 == 1)
		if not move.is_empty():
			moves += 1
			if str(move["do"]) == "follow":
				assert_int(int(move["who"])).is_between(0, 3)
	assert_int(moves).is_between(5, 39)  # (now and then: not never, not every time)
	assert_dict(pilot.camera_due(minutes + 1, 4, false)).is_empty()  # (not again so soon)
	# Pins, as a PD would: lines worth keeping now and then, ordinary ones hardly ever, a big
	# moment's always (3 Dec: at random, its cut never beat the writers').
	var ordinary := 0
	var choosy := Autopilot.new("pins")
	for k in 100:
		ordinary += 1 if choosy.pins_it(false) else 0
	var worth := 0
	for k in 100:
		worth += 1 if Autopilot.new("pins %d" % k).pins_it(true) else 0
	assert_int(ordinary).is_less(worth)
	assert_int(worth).is_between(20, 60)  # (often, as a PD with three to fill would: not every one)
	var pins := 0
	for k in 1000:
		pins += 1 if pilot.pins_it(true) else 0
	assert_int(pins).is_equal(Autopilot.MOST_PINS)
	assert_bool(pilot.pins_moment()).is_true()  # (past the most, too: the desk keeps three)
	var spins: Array = []
	for k in 50:
		spins.append(pilot.spin_for(3))
	assert_array(spins).contains([-1, 0, 2])  # (left to the AI sometimes, any spin other times)
	assert_int(pilot.spin_for(0)).is_equal(-1)


func test_the_cut_picks_from_whats_there_and_never_writes_its_own() -> void:
	var pilot := Autopilot.new("w")
	for k in 30:
		var chosen := pilot.cut_choices(3, 2, 5)
		assert_int(int(chosen["title"])).is_between(0, 2)
		assert_int(int(chosen["cliffhanger"])).is_between(0, 2)  # (0: the writers'; then the game's two; never "your own")
		var scenes: Array = chosen["scenes"]
		assert_int(scenes.size()).is_less_equal(3)
		for scene in scenes:
			assert_int(int(scene)).is_between(0, 4)
			assert_int(scenes.count(scene)).is_equal(1)
		assert_bool(["strip", "list"].has(str(chosen["from"]))).is_true()  # (ticked from the night's strip or the list)
		assert_bool(["", "pin", "moment", "post", "comment"].has(str(chosen["filter"]))).is_true()
	assert_int(int(pilot.cut_choices(0, 0, 0)["title"])).is_equal(-1)  # (no titles drafted: it leaves the title)


func test_taking_over_part_way_through_a_night_plays_whats_left_from_now() -> void:
	var pilot := Autopilot.new("a night taken over")
	pilot.plan(["phone", "rain", "cue_card"], 23 * 60 + 30)  # (the crew take over at 11:30pm)
	for planned in pilot.schedule:
		assert_float(float(planned["at"])).is_greater(23 * 60 + 30)  # never in the past (they'd all go at once)
		assert_float(float(planned["at"])).is_less(Autopilot.GIVE_UP_AT)
	pilot.plan(["phone"], 26 * 60 + 30)  # (as late as 2:30am)
	assert_float(float(pilot.schedule[0]["at"])).is_between(26 * 60 + 30, Autopilot.GIVE_UP_AT)


func test_it_follows_the_viewers_request_or_a_lead_now_and_then() -> void:
	var pilot := Autopilot.new("leads")
	var picks := {}
	for k in 200:
		var pick := pilot.lead_pick(3, k % 2 == 0)
		picks[pick] = int(picks.get(pick, 0)) + 1
		assert_bool(pick >= -2 and pick <= 2).is_true()
		if k % 2 == 1:
			assert_int(pick).is_not_equal(-1)  # (no request up: never the request)
	assert_int(int(picks.get(-1, 0))).is_greater(20)
	assert_int(int(picks.get(-2, 0))).is_greater(20)
	assert_int(int(picks.get(0, 0)) + int(picks.get(1, 0)) + int(picks.get(2, 0))).is_greater(20)
	assert_int(int(pilot.counts["leads"])).is_equal(200 - int(picks.get(-2, 0)))
	assert_int(Autopilot.new("none").lead_pick(0, false)).is_equal(-2)
