extends "res://tests/support/bar_test.gd"
## Tests for booking a guest (섭외, PLAN's PD controls Stage 5): the rules (rules/guests.gd: the
## show's own stars, a star once every 7 nights, a star written in, when they come and are found
## out), the panel on the edit suite and the production meeting (ui/booking_panel.gd), the
## autopilot's bookings, and on the night: a booked regular coming in knowing why, and a star in
## a cap and mask found out (the caption, the ratings, the mask off, the tent told).

const Guests = preload("res://scripts/rules/guests.gd")
const Looks = preload("res://scripts/rules/looks.gd")
const Talk = preload("res://scripts/rules/talk.gd")
const Captions = preload("res://scripts/rules/captions.gd")
const Ratings = preload("res://scripts/rules/ratings.gd")
const MinuteRatings = preload("res://scripts/rules/minute_ratings.gd")
const Hangul = preload("res://scripts/rules/hangul.gd")
const NightRules = preload("res://scripts/rules/night_rules.gd")
const NightStats = preload("res://scripts/bar/night_stats.gd")
const Regulars = preload("res://scripts/rules/regulars.gd")
const PeopleArt = preload("res://scripts/ui/people_art.gd")
const BookingPanel = preload("res://scripts/ui/booking_panel.gd")
const EditSuite = preload("res://scripts/ui/edit_suite.gd")
const ShowSetup = preload("res://scripts/ui/show_setup.gd")
const SetupChoices = preload("res://scripts/rules/setup_choices.gd")
const Autopilot = preload("res://scripts/bar/autopilot.gd")

const SCENE := "res://scenes/visit.tscn"
const TEST_SAVES := "user://test_saves_booking/"
const TEST_TRANSCRIPTS := "user://test_transcripts_booking/"
const TEST_STATS := "user://test_stats_booking/"
const USUAL := {"open": 18 * 60, "close": 27 * 60}
const OFFER := {"regulars": [{"id": "r1", "name": "Choi Hye-rin", "due": false}, {"id": "r2", "name": "Oh Sang-chul", "due": true}], "stars": Guests.STARS, "star_wait": ""}


func _setup() -> void:
	Hooks.random_seed = 4321
	Hooks.run_clock = false  # (these tests bring people in themselves)


func _open_bar() -> GdUnitSceneRunner:
	var runner := scene_runner(SCENE)
	var scene = runner.scene()
	var bar_open: bool = await _wait_until(func(): return not scene.busy and not scene._owner.is_empty() and scene._night_open)
	assert_bool(bar_open).override_failure_message("the bar never opened").is_true()
	return runner


func _panel(offer: Dictionary = OFFER) -> BookingPanel:
	var panel := BookingPanel.new()
	add_child(panel)
	panel.build(offer, 380)
	return panel


# --- The rules --------------------------------------------------------------------------------

func test_the_stars_are_the_shows_own() -> void:
	assert_int(Guests.STARS.size()).is_equal(8)
	var ids := {}
	for one in Guests.STARS:
		assert_bool(ids.has(one["id"])).is_false()
		ids[one["id"]] = true
		assert_str(Talk.real_brand(str(one["name"]) + " " + str(one["famous_for"]))).is_empty()  # (nothing real by name)
		assert_bool(["man", "woman"].has(str(one["gender"]))).is_true()
		assert_bool(Looks.AGE_RANGES.has(str(one["age_range"]))).is_true()
		assert_bool(Looks.CLOTHES.has(str(one["clothes"]))).is_true()
	assert_str(str(Guests.star("trot")["name"])).is_equal("Bang Ok-sun")
	assert_dict(Guests.star("nobody")).is_empty()


func test_a_star_once_every_seven_nights() -> void:
	assert_str(Guests.star_wait({}, 1)).is_empty()  # (a new bar's first night: always)
	assert_str(Guests.star_wait({"last_star_night": 3}, 5)).contains("the next in 5 nights")
	assert_str(Guests.star_wait({"last_star_night": 3}, 9)).contains("the next in 1 night.")
	assert_str(Guests.star_wait({"last_star_night": 3}, 10)).is_empty()


func test_a_star_written_in() -> void:
	var written := Guests.own_star("  Ma Bong-sook ", "The Weather Lady On Channel 9.", "woman")
	assert_str(str(written["problem"])).is_empty()
	assert_str(str(written["star"]["name"])).is_equal("Ma Bong-sook")
	assert_str(str(written["star"]["famous_for"])).is_equal("the Weather Lady On Channel 9")  # (lower-case to start, to follow "is")
	assert_str(str(written["star"]["id"])).is_equal("own")
	assert_str(str(Guests.own_star("Ma", "a weather presenter", "woman")["problem"])).contains("The star's name: Write a few words first.")
	assert_str(str(Guests.own_star("Ma Bong-sook", "", "woman")["problem"])).contains("What they're famous for")
	assert_str(str(Guests.own_star("Ma Bong-sook", "the face of " + str(Talk.REAL_BRANDS[0]), "woman")["problem"])).contains("names a real brand")
	assert_str(str(Guests.own_star("Ma Bong-sook", "a weather presenter", "??")["star"]["gender"])).is_equal("woman")  # (nonsense: the panel's default)
	assert_str(str(Guests.own_star("Ma Bong-sook", "KBS-style news", "man")["star"]["famous_for"])).starts_with("KBS")  # (letters in capitals kept)


func test_when_they_come_and_are_found_out() -> void:
	for roll in [0.0, 0.5, 1.0]:
		var at := Guests.arrival_at(USUAL, roll)
		assert_float(at).is_between(float(USUAL["open"]), float(NightRules.last_arrival(int(USUAL["close"]))))
		var reveal := Guests.reveal_after(float(Guests.STAR_STAYS_LEAST), roll)
		assert_float(reveal).is_between(float(Guests.REVEAL_SOONEST), float(Guests.REVEAL_LATEST))
	assert_float(Guests.arrival_at(USUAL, 0.0)).is_greater(float(USUAL["open"]) + 60.0)  # (not in the quiet first hour)
	assert_float(Guests.arrival_at({"open": 21 * 60, "close": 24 * 60}, 1.0)).is_less(float(NightRules.last_arrival(24 * 60)))


func test_a_star_in_disguise() -> void:
	var one := Guests.star("chef")
	var look := Guests.star_look(one, "cold")
	assert_bool(look["mask"]).is_true()
	assert_str(str(look["hat"])).is_equal("cap")
	assert_str(str(look["age_range"])).is_equal("40s")
	assert_str(Looks.look_text(look)).contains("a baseball cap and a face mask")
	var customer := Guests.customer(one, look)
	assert_str(str(customer["name"])).is_equal("Chef Yeom Dae-gu")
	assert_str(str(customer["job"])).contains("TV chef").contains("in disguise")
	assert_str(str(customer["reason"])).contains("PD booked them").contains("hoping nobody")
	assert_str(str(customer["star"])).is_equal("chef")
	assert_str(Guests.words({"kind": "star", "star": one})).contains("a star, Chef Yeom Dae-gu")
	assert_str(Guests.words({"kind": "regular", "name": "Kim Ji-ho"})).is_equal("a regular, Kim Ji-ho")
	assert_str(Guests.words({})).is_equal("nobody")
	assert_str(Guests.revealed_happened(one)).contains("the customer in the cap and mask is Chef Yeom Dae-gu")


func test_the_mask_is_drawn() -> void:
	var look := Guests.star_look(Guests.star("idol"), "")
	assert_bool(PeopleArt.layers_for(look, "front").has("front_mask")).is_true()
	assert_bool(PeopleArt.layers_for(look, "back").has("front_mask")).is_false()  # (from behind: nothing shows)
	assert_bool(PeopleArt.side_layers(look, 0).has("side_mask")).is_true()
	look["mask"] = false
	assert_bool(PeopleArt.layers_for(look, "front").has("front_mask")).is_false()
	for id in ["front_mask", "side_mask"]:
		assert_bool(FileAccess.file_exists("res://art/people/%s.png" % id)).override_failure_message("no layer for %s" % id).is_true()


func test_found_out_on_tv() -> void:
	assert_dict(Captions.for_event("guest_revealed", {"name": "Bang Ok-sun"})).is_equal({"kind": "cameo", "fill": {"name": "Bang Ok-sun"}})
	assert_bool(Captions.CAPTIONS["cameo"]["emergency"]).is_true()
	assert_str(Captions.caption_text("cameo", {"name": "Bang Ok-sun"}, 0.0)).contains("특별출연!")
	assert_float(float(Ratings.HAPPENINGS["guest_revealed"])).is_greater(0.0)
	assert_str(str(Ratings.HAPPENING_WORDS["guest_revealed"])).is_equal("a star's cameo")
	var scored := Ratings.score([{"kind": "guest_revealed", "at": 1300, "name": "Bang Ok-sun"}])
	assert_bool(scored["parts"].any(func(p): return str(p[0]) == "a star's cameo")).is_true()
	assert_float(float(MinuteRatings.BUMPS["cameo"])).is_greater(0.0)
	for words in ["특별출연!", "특별출연", "섭외"]:
		assert_str(str(Hangul.MEANINGS.get(words, ""))).override_failure_message("no meaning for %s" % words).is_not_empty()
	assert_bool(Talk.hint_taken("plant_cameo", "No way, it's really you! Can I get a selfie?")).is_true()
	assert_bool(Talk.hint_taken("plant_booked", "The producer rang me yesterday, so here I am.")).is_true()
	assert_str(NightStats.booked_text({"kind": "star", "who": "a star, Bang Ok-sun", "by": "pd", "due": "9:00pm", "came": "9:05pm", "revealed": "9:40pm"})).is_equal(
		"a star, Bang Ok-sun, by the PD; due 9:00pm, in at 9:05pm, found out at 9:40pm")
	assert_str(NightStats.booked_text({"kind": "regular", "who": "a regular, Kim Ji-ho", "by": "autopilot", "due": "9:00pm", "came": ""})).contains("never came in").contains("the autopilot")


# --- The panel, the edit suite and the meeting ------------------------------------------------

func test_the_booking_panel() -> void:
	var panel := _panel()
	assert_str(panel.picked()).is_empty()  # (nobody, to start with: booking's the PD's to do)
	assert_dict(panel.value()["booking"]).is_empty()
	assert_str((panel.find_child("BookingHeading", true, false) as Label).tooltip_text).contains("seobwe")  # (its Korean, on hover)
	var texts: Array = range(panel.menu.item_count).map(func(k): return panel.menu.get_item_text(k))
	assert_bool(texts.has("Oh Sang-chul  · likely in anyway")).is_true()
	assert_bool(texts.has("Choi Hye-rin")).is_true()
	assert_bool(texts.has("★ Bang Ok-sun, the queen of trot, whose new single plays in every taxi")).is_true()
	assert_bool(panel.pick("regular:r1")).is_true()
	assert_dict(panel.value()["booking"]).is_equal({"kind": "regular", "id": "r1", "name": "Choi Hye-rin"})
	assert_str(panel.short_words()).is_equal("Choi Hye-rin")
	assert_bool(panel.pick("star:pitcher")).is_true()
	assert_str(str(panel.value()["booking"]["star"]["name"])).is_equal("Tak Man-sik")
	assert_bool(panel.find_child("OwnStar", true, false).visible).is_false()
	assert_bool(panel.write_star("Ma", "", "man")).is_true()
	assert_bool(panel.find_child("OwnStar", true, false).visible).is_true()
	assert_str(str(panel.value()["problem"])).contains("Booking a guest: The star's name")
	panel.write_star("Ma Bong-sook", "the weather presenter", "woman")
	assert_dict(panel.value()["booking"]["star"]).contains_key_value("name", "Ma Bong-sook")
	assert_str(panel.short_words()).is_equal("★ Ma Bong-sook")
	assert_bool(panel.pick("star:nobody")).is_false()
	panel.show_booking({"kind": "regular", "id": "r2"})
	assert_str(panel.picked()).is_equal("regular:r2")
	panel.queue_free()
	var waiting := _panel({"regulars": [], "stars": Guests.STARS, "star_wait": Guests.star_wait({"last_star_night": 2}, 4)})
	assert_bool(waiting.pick("star:trot")).is_false()  # (a star's not allowed yet: greyed out)
	assert_bool(waiting.pick("own")).is_false()
	assert_str((waiting.find_child("BookingNote", true, false) as Label).text).contains("the next in 5 nights")
	waiting.queue_free()


func test_booking_in_the_edit_suite() -> void:
	var cuts: Array = []
	var suite := EditSuite.new()
	add_child(suite)
	suite.open("season 1, episode 2", [{"hangul": "", "english": "A Night"}], "Will he?", [], [], {}, USUAL, OFFER)
	suite.finished.connect(func(cut): cuts.append(cut))
	assert_object(suite.booking).is_not_null()
	suite.booking.write_star("Ma", "the weather presenter", "woman")
	await await_idle_frame()
	var column := suite.find_child("EditRight", true, false) as Control
	assert_float(column.get_combined_minimum_size().y).override_failure_message("the right column's too tall with your own star open").is_less_equal(EditSuite.BOTTOM - EditSuite.TOP)
	suite.cut()
	assert_array(cuts).is_empty()  # (a star's name too short: it says so, and stays open)
	assert_str(suite.problem.text).contains("The star's name")
	suite.booking.pick("regular:r2")
	suite.cut()
	assert_dict(cuts[0]["booking"]).is_equal({"kind": "regular", "id": "r2", "name": "Oh Sang-chul"})
	var nobody := EditSuite.new()
	add_child(nobody)
	nobody.finished.connect(func(cut): cuts.append(cut))
	nobody.open("season 1, episode 2", [{"hangul": "", "english": "A Night"}], "Will he?", [], [], {}, USUAL, OFFER)
	nobody.cut()
	assert_bool(cuts[1].has("booking")).is_false()  # (nobody picked: nothing booked)
	var open_already := EditSuite.new()  # (the night's open: no booking)
	add_child(open_already)
	open_already.open("season 1, episode 2", [{"hangul": "", "english": "A Night"}], "Will he?", [])
	assert_object(open_already.booking).is_null()
	open_already.leave_it()


func test_booking_at_the_production_meeting() -> void:
	var chosen: Array = []
	var screen := ShowSetup.new()
	add_child(screen)
	screen.open({"rung": "phone"}, 0, {"regulars": [], "stars": Guests.STARS, "star_wait": ""})
	screen.finished.connect(func(c): chosen.append(c))
	assert_object(screen.booking).is_not_null()
	assert_str((screen.find_child("SheetValue_guest", true, false) as Label).text).is_equal("Nobody")
	screen.booking.write_star("Ma Bong-sook", "the weather presenter", "woman")
	await await_idle_frame()
	await await_idle_frame()
	assert_str((screen.find_child("SheetValue_guest", true, false) as Label).text).is_equal("★ Ma Bong-sook")  # (the call sheet, as it changes)
	for pair in [["CallSheet", ShowSetup.SHEET_RECT], ["BookingBox", ShowSetup.BOOKING_RECT]]:
		var panel := screen.find_child(pair[0], true, false) as Control
		var tall := panel.get_combined_minimum_size().y
		assert_float(tall).override_failure_message("%s too tall: %d of %d" % [pair[0], tall, (pair[1] as Rect2).size.y]).is_less_equal((pair[1] as Rect2).size.y)
		assert_bool(Rect2(0, 0, 1920, 980).encloses(panel.get_global_rect())).is_true()
	assert_bool((screen.find_child("CallSheet", true, false) as Control).get_global_rect().intersects((screen.find_child("BookingBox", true, false) as Control).get_global_rect())).is_false()
	screen.booking.pick("star:anchor")
	screen.done()
	assert_str(str(chosen[0]["booking"]["star"]["name"])).is_equal("Moon Ga-ram")
	assert_str(str(SetupChoices.tidy(chosen[0]).get("rung", ""))).is_equal("phone")  # (the rest of the setup as ever)
	var next_season := ShowSetup.new()  # (between seasons: booked in the edit bay)
	add_child(next_season)
	next_season.open({"rung": "phone"}, 2)
	assert_object(next_season.booking).is_null()
	assert_object(next_season.find_child("BookingBox", true, false)).is_not_null()
	next_season.queue_free()


func test_the_autopilot_books_guests() -> void:
	var kinds := {}
	for k in 60:
		var pilot := Autopilot.new("booking %d" % k)
		var key := str(pilot.booking_choice(OFFER)["key"])
		kinds[key.get_slice(":", 0)] = int(kinds.get(key.get_slice(":", 0), 0)) + 1
		assert_str(key).is_not_equal("regular:r2")  # (a regular not likely in anyway first)
		assert_str(str(pilot.counts["booked"])).is_equal(key.get_slice(":", 0))
	for kind in ["", "regular", "star"]:
		assert_int(int(kinds.get(kind, 0))).override_failure_message("never booked: %s" % kind).is_greater(0)
	var waiting := {"regulars": [], "stars": Guests.STARS, "star_wait": "A star once every 7 nights: the next in 3 nights."}
	for k in 20:
		assert_str(str(Autopilot.new("waiting %d" % k).booking_choice(waiting)["key"])).is_empty()  # (no regulars, and no star yet: nobody)
	var own := 0
	for k in 200:
		var choice := Autopilot.new("own %d" % k).booking_choice({"regulars": [], "stars": Guests.STARS, "star_wait": ""})
		if str(choice["key"]) == "own":
			own += 1
			assert_str(str(Guests.own_star(choice["own"][0], choice["own"][1], choice["own"][2])["problem"])).is_empty()
	assert_int(own).is_greater(0)


# --- On the night -----------------------------------------------------------------------------

func test_a_booked_regular_comes_in_knowing_why() -> void:
	Hooks.stay_minutes_override = 600
	var runner := await _open_bar()
	var scene = runner.scene()
	var customer := {"name": "Choi Hye-rin", "hangul": "최혜린", "gender": "woman", "age": 31, "job": "pharmacist", "speech_style": "precise", "appearance": "A camel coat."}
	var regular := Regulars.new_regular(customer, Looks.pick_look("woman", "30s", ""), ["soju", "tteokbokki"], 1, 0, 21 * 60, 0.5)
	Game.bar["regulars"] = Game.bar.get("regulars", []) + [regular]
	var id := str(regular["id"])
	assert_bool(scene._booking_offer()["regulars"].any(func(r): return str(r["id"]) == id)).is_true()
	scene._night_open = false  # (as before the night: the edit suite's booking)
	scene._book({"kind": "regular", "id": id, "name": "Choi Hye-rin"}, "pd")
	scene._night_open = true
	assert_str(_transcript(runner)).contains("The PD books a regular, Choi Hye-rin for tonight.")
	scene._plan_booking()
	assert_str(scene._booked_regular).is_equal(id)
	var due: Array = scene._regulars_due.filter(func(d): return str(d["id"]) == id)
	assert_int(due.size()).is_equal(1)  # (once, when the PD asked)
	assert_str(str(scene._stats.story["guest"]["kind"])).is_equal("regular")
	assert_bool(scene._regulars_away().any(func(r): return str(r["id"]) == id)).is_false()  # (not rung again by a card)
	scene._clock = float(due[0]["time"])
	scene._regulars_arrive()
	assert_bool(await _wait_until(func(): return scene._guests.any(func(g): return str(g.customer.get("regular_id", "")) == id))).is_true()
	var guest = scene._guests.filter(func(g): return str(g.customer.get("regular_id", "")) == id)[0]
	assert_bool(guest.plant_card == "booked" or guest.plant_queue.any(func(e): return str(e["card"]) == "booked") or guest.transcript.any(func(e): return str(e.get("action", "")).contains("booked them"))).is_true()
	assert_str(str(scene._stats.story["guest"]["came"])).is_not_empty()
	assert_str(scene._booked_regular).is_empty()
	assert_str(scene._stats.panel_text(0, 0)).contains("Booked guest: a regular, Choi Hye-rin, by the PD")


func test_a_star_in_disguise_is_found_out() -> void:
	Hooks.stay_minutes_override = 600
	var runner := await _open_bar()
	var scene = runner.scene()
	scene._booking = {"kind": "star", "star": Guests.star("trot"), "by": "pd"}
	scene._plan_booking()
	assert_int(int(Game.bar["last_star_night"])).is_equal(scene._night_number)  # (the next waits a week)
	assert_str(str(scene._booking_offer()["star_wait"])).contains("A star once every 7 nights")
	_crowd_one(scene)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 1)).is_true()
	scene._clock = float(scene._star["at"])
	scene._star_arrives()
	assert_bool(await _wait_until(func(): return scene._star_guest() != null)).is_true()
	var star = scene._star_guest()
	assert_str(str(star.customer["name"])).is_equal("Bang Ok-sun")
	assert_bool(star.customer["look"]["mask"]).is_true()
	assert_str(_transcript(runner)).contains("Someone in a black cap and a face mask ducks under the tarp")
	scene._star_found_out()  # (sat down: when they'll be found out)
	assert_float(float(scene._star["reveal_at"])).is_greater(scene._clock)
	assert_float(star.stay_left).is_greater_equal(float(Guests.STAR_STAYS_LEAST))
	scene._clock = float(scene._star["reveal_at"])
	scene._star_found_out()
	assert_bool(scene._star["revealed"]).is_true()
	assert_bool(star.customer["look"]["mask"]).is_false()  # (the mask off)
	assert_str(str(star.customer["job"])).not_contains("disguise")
	assert_bool(star.plant_card == "cameo" or star.plant_queue.any(func(e): return str(e["card"]) == "cameo")).is_true()
	var other = scene._guests.filter(func(g): return g != star)[0]
	var told := func(holder) -> bool: return holder.pd_topic_card == "cameo" or holder.pd_topic_queue.any(func(e): return str(e["card"]) == "cameo")
	assert_bool(told.call(other) or scene._chats.any(func(c): return told.call(c))).is_true()  # (the rest of the tent, told)
	assert_str(scene._night.owner_plant_card).is_equal("cameo")
	assert_bool(scene._stats.events.any(func(e): return str(e["kind"]) == "guest_revealed" and str(e["name"]) == "Bang Ok-sun")).is_true()
	assert_int(int(scene._stats.captions.get("cameo", 0))).is_equal(1)
	assert_str(_transcript(runner)).contains("The mask slips: the customer in the cap is Bang Ok-sun")
	assert_str(str(scene._stats.story["guest"]["revealed"])).is_not_empty()
	scene._star_found_out()  # (once)
	assert_int(scene._stats.events.filter(func(e): return str(e["kind"]) == "guest_revealed").size()).is_equal(1)


func test_a_star_comes_once_and_not_at_last_orders() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	scene._star = {"star": Guests.star("idol"), "at": scene._clock + 30.0, "came": false, "revealed": false, "reveal_at": -1.0}
	scene._star_arrives()
	assert_bool(scene._star["came"]).is_false()  # (not yet)
	scene._clock += 30.0
	scene._star_arrives()
	scene._star_arrives()  # (once)
	assert_bool(scene._star["came"]).is_true()
	assert_int(scene._waiting_who.count(Guests.STAR_ID) + scene._guests.filter(func(g): return str(g.customer.get("star", "")) != "").size() + (1 if scene._greeting else 0)).is_less_equal(1)
	scene._star = {"star": Guests.star("idol"), "at": scene._clock, "came": false, "revealed": false, "reveal_at": -1.0}
	scene._last_orders = true
	scene._star_arrives()
	assert_bool(scene._star["came"]).is_false()  # (too late: never at last orders)


func _crowd_one(scene) -> void:
	scene._arrive(scene._clock)
