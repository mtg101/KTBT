extends "res://tests/support/bar_test.gd"
## Click-through tests for the visit scene: load the real scene, click the real button with
## simulated mouse input, and check what happens. The AI is offline mode (the canned AI),
## sometimes with scripted replies, so these run without Ollama, quickly and repeatably.

const Settings = preload("res://scripts/settings.gd")
const Voices = preload("res://scripts/rules/voices.gd")
const OptionsMenu = preload("res://scripts/ui/options_menu.gd")
const GameMenu = preload("res://scripts/ui/game_menu.gd")
const PixelFont = preload("res://scripts/ui/pixel_font.gd")
const Bonds = preload("res://scripts/rules/bonds.gd")
const Memories = preload("res://scripts/rules/memories.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const PixelLight = preload("res://scripts/ui/pixel_light.gd")
const Seasons = preload("res://scripts/rules/seasons.gd")
const Visit = preload("res://scripts/visit.gd")
const PdDesk = preload("res://scripts/bar/pd_desk.gd")
const PeopleView = preload("res://scripts/bar/people_view.gd")
const PdCamera = preload("res://scripts/bar/camera.gd")
const Plants = preload("res://scripts/rules/plants.gd")
const MinuteRatings = preload("res://scripts/rules/minute_ratings.gd")
const CardSlots = preload("res://scripts/bar/card_slots.gd")
const TonightSoFar = preload("res://scripts/rules/tonight_so_far.gd")
const CounterChats = preload("res://scripts/bar/counter_chats.gd")
const Autopilot = preload("res://scripts/bar/autopilot.gd")
const Autoplay = preload("res://scripts/autoplay.gd")
const Ai = preload("res://scripts/ai/ai.gd")
const AiSettings = preload("res://scripts/ai/ai_settings.gd")
const CannedAi = preload("res://scripts/ai/canned_ai.gd")
const BarLook = preload("res://scripts/rules/bar_look.gd")
const Captions = preload("res://scripts/rules/captions.gd")
const Leads = preload("res://scripts/rules/leads.gd")
const PeopleArt = preload("res://scripts/ui/people_art.gd")
const CatRules = preload("res://scripts/rules/cat_rules.gd")
const Looks = preload("res://scripts/rules/looks.gd")
const Names = preload("res://scripts/rules/names.gd")
const BackgroundQuiet = preload("res://scripts/sound/background_quiet.gd")
const NightRules = preload("res://scripts/rules/night_rules.gd")
const Orders = preload("res://scripts/rules/orders.gd")
const People = preload("res://scripts/rules/people.gd")
const Story = preload("res://scripts/rules/story.gd")
const Talk = preload("res://scripts/rules/talk.gd")
const StreetLights = preload("res://scripts/bar/street_lights.gd")
const RecapScreen = preload("res://scripts/ui/recap_screen.gd")
const DiaryPage = preload("res://scripts/ui/diary_page.gd")
const Regulars = preload("res://scripts/rules/regulars.gd")
const Prompts = preload("res://scripts/ai/prompts.gd")
const Menu = preload("res://scripts/rules/menu.gd")
const MenuBoard = preload("res://scripts/ui/menu_board.gd")
const SaveStore = preload("res://scripts/save/save_store.gd")
const NightStats = preload("res://scripts/bar/night_stats.gd")

const SCENE := "res://scenes/visit.tscn"
const TEST_SAVES := "user://test_saves_visit/"

## A reply that's valid for either gender of owner (the archetype names no gendered term).
const ANY_OWNER := {"name": "Han Jeong-hee", "age": 47, "archetype": "former chef who walked out of a hotel kitchen", "appearance": "Sleeves rolled up.", "personality": "proud, funny", "speech_style": "quick and teasing", "secret": "She still gets job offers from the hotel."}
const A_BAR_NAME := {"name": "Golmok Pocha", "meaning": "Back Alley Tent"}
const A_CAT_NAME := {"name": "Dubu"}
const A_LOOK := {"hangul": "골목 포차", "tarp": "blue", "sign": "neon", "shape": "peaked", "touches": ["radio", "lanterns"]}
## A customer comes in two steps: their name and gender, then the rest.
const A_NAME := {"name": "Kim Ji-ho", "gender": "woman"}
const A_CUSTOMER := {"name": "Kim Ji-ho", "age": 34, "job": "office worker", "mood": "worn out", "reason": "Her team lead took credit for her work again.", "speech_style": "dry, tired", "appearance": "A crumpled blazer."}


const TEST_TRANSCRIPTS := "user://test_transcripts_visit/"
const TEST_STATS := "user://test_stats_visit/"


func _setup() -> void:
	Hooks.random_seed = 1234
	Hooks.run_clock = false  # no automatic customers: these tests bring people in themselves


# --- Helpers ---------------------------------------------------------------------------

func _open_bar() -> GdUnitSceneRunner:
	var runner := scene_runner(SCENE)
	var scene = runner.scene()
	var bar_open: bool = await _wait_until(func(): return not scene.busy and not scene._owner.is_empty())
	assert_bool(bar_open).override_failure_message("the owner never arrived").is_true()
	return runner


## Someone turns up, and this waits for their whole visit to finish.
func _run_one_visit(runner: GdUnitSceneRunner) -> void:
	var scene = runner.scene()
	_crowd(scene, 1)
	assert_bool(scene.busy).override_failure_message("nobody turned up").is_true()
	var done: bool = await _wait_until(func(): return not scene.busy)
	assert_bool(done).override_failure_message("the visit never finished").is_true()
	await get_tree().process_frame  # let freed dishes disappear


# --- Tests -------------------------------------------------------------------------------

func test_owner_arrives_and_the_bar_is_ready() -> void:
	var runner := await _open_bar()
	assert_bool((runner.find_child("TryAgainButton") as Button).visible).is_false()
	assert_bool((runner.find_child("Owner") as Control).visible).is_true()
	assert_str(_transcript(runner)).contains("opens up for the night")


func test_offline_mode_is_clearly_marked() -> void:
	var runner := await _open_bar()
	var badge := runner.find_child("ModeLabel") as Label
	assert_bool(badge.visible).is_true()
	assert_str(badge.text).is_equal("OFFLINE MODE")


func test_clicking_next_customer_plays_a_whole_visit() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	await _run_one_visit(runner)
	var text := _transcript(runner)
	assert_str(text).contains("Served:")
	assert_str(text).contains("with the free banchan")
	assert_str(text).contains("heads back out into the night")
	# The bill is the game's: exactly the menu prices of everything they ordered.
	assert_int(_last_bill()).is_equal(Orders.bill(scene._order))
	assert_int(_last_bill()).is_greater(0)
	assert_str(text).contains("pays %s" % Menu.format_won(_last_bill()))
	assert_object(runner.find_child("TakingsLabel")).is_null()  # (takings aren't kept: the ratings are the score, 19 Nov)
	assert_bool(Game.bar.has("takings")).is_false()
	# They've gone, and the counter's clear.
	assert_array(scene._guests).is_empty()
	assert_int(scene._table_item_count()).is_equal(0)


## What the last customer paid (from the bar's short history of visits).
func _last_bill() -> int:
	return int(Game.bar["history"][-1]["bill"])


# --- Several at once ---------------------------------------------------------------------

## As if this many people turned up at the same moment.
func _crowd(scene, count: int) -> void:
	for i in count:
		scene._arrive(scene._clock)


func test_several_customers_sit_at_once() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 3)
	var together: bool = await _wait_until(func(): return scene._guests.size() >= 2)
	assert_bool(together).override_failure_message("never more than one customer at a time").is_true()
	assert_bool(await _wait_until(func(): return not scene.busy)).override_failure_message("the customers never all left").is_true()
	# Everyone paid their own bill.
	var saved := SaveStore.load_bar(str(Game.bar["id"]))
	assert_int(int(saved["visits"])).is_equal(3)
	for visit in saved["history"]:
		assert_int(int(visit["bill"])).is_equal(Orders.bill(visit["order"]))
	assert_int(scene._table_item_count()).is_equal(0)


func test_there_are_only_five_stools() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 7)
	var full: bool = await _wait_until(func(): return scene._guests.size() == 5)
	assert_bool(full).override_failure_message("the tent never filled up").is_true()
	assert_int(scene._waiting.size()).is_equal(2)  # the other two wait for a stool
	var most := [0]
	var seats_ok := [true]
	var watch := func() -> bool:
		most[0] = maxi(most[0], scene._guests.size())
		var seats := {}
		for guest in scene._guests:
			if seats.has(guest.seat):
				seats_ok[0] = false
			seats[guest.seat] = true
		return not scene.busy
	var done: bool = await _wait_until(watch, 30000)
	assert_bool(done).is_true()
	assert_int(most[0]).is_equal(5)
	assert_bool(seats_ok[0]).override_failure_message("two customers shared a stool").is_true()
	assert_int(int(Game.bar["visits"])).is_equal(7)


## Ends everyone's stay, so they say goodbye and go (for tests that kept them seated).
func _time_up(scene) -> void:
	for guest in scene._guests:
		guest.stay_left = 0.0


func test_someone_who_waits_too_long_walks_past() -> void:
	Hooks.stay_minutes_override = 600  # nobody leaves, so the tent stays full
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 6)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 5)).is_true()
	# Slower here, so the passer-by is still on screen to look at (at 0.01 they're gone in about
	# 50ms: a frame or two on a slow machine, like GitHub's).
	Hooks.pause_scale_override = 0.2
	scene._clock += NightRules.GIVE_UP_MINUTES + 1  # the one left waiting has waited long enough
	assert_bool(await _wait_until(func(): return scene._street.passers_by == 1)).override_failure_message("nobody gave up").is_true()
	assert_array(scene._waiting).is_empty()
	assert_str(_transcript(runner)).contains("sees every stool taken, and walks on")
	# They really walk past: on screen now, gone once they've walked on.
	var passer := runner.find_child("PasserBy1", true, false) as Control
	assert_object(passer).is_not_null()
	var passer_id := passer.get_instance_id() if passer != null else 0  # (watched by id: a wait holding the node itself complains once it's freed)
	assert_bool(await _wait_until(func(): return not is_instance_id_valid(passer_id))).override_failure_message("the passer-by never left").is_true()
	Hooks.pause_scale_override = 0.01
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy, 30000)).is_true()
	assert_int(int(Game.bar["visits"])).is_equal(5)


func test_cooked_food_waits_at_the_stove() -> void:
	var order := {"items": ["beer", "tteokbokki"], "line": "A cold beer and the tteokbokki, please."}
	CannedAi.scripted = [ANY_OWNER, A_BAR_NAME, A_CAT_NAME, A_LOOK, A_NAME, A_CUSTOMER, order]
	Hooks.stay_minutes_override = 600  # (they stay till it's carried over: on a slow machine their time could run out first)
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return _transcript(runner).contains("brings the Tteokbokki over"), 10000)).override_failure_message(_transcript(runner)).is_true()
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()
	var text := _transcript(runner)
	# The beer comes straight away; the tteokbokki goes on the stove and is carried over later.
	assert_str(text).contains("Served: Beer, with the free banchan")
	assert_str(text).contains("On the stove: Tteokbokki")
	assert_str(text).contains("brings the Tteokbokki over to Kim Ji-ho")
	assert_int(text.find("On the stove: Tteokbokki")).is_less(text.find("brings the Tteokbokki over"))


func test_the_ai_hears_what_is_still_cooking() -> void:
	var order := {"items": ["beer", "dakgalbi"], "line": "A beer and the dakgalbi, please."}
	CannedAi.scripted = [ANY_OWNER, A_BAR_NAME, A_CAT_NAME, A_LOOK, A_NAME, A_CUSTOMER, order]
	Hooks.pause_scale_override = 1.0  # slow the stove, so the dakgalbi is still cooking for the first line
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 1)
	var seated: bool = await _wait_until(func(): return not scene._guests.is_empty() and scene._guests[0].line > 0)
	assert_bool(seated).is_true()
	var guest = scene._guests[0]
	assert_str(scene._table_text(guest)).contains("Still cooking")
	assert_str(scene._table_text(guest)).contains("Dakgalbi")
	var told := false
	for entry in guest.transcript:
		if entry.has("action") and str(entry["action"]).contains("puts Dakgalbi on the stove; it isn't ready yet"):
			told = true
	assert_bool(told).is_true()


func test_the_next_customer_is_invented_ahead() -> void:
	Hooks.prepare_customers = true
	var runner := await _open_bar()
	var scene = runner.scene()
	# The next customer's invented before they arrive, in the background (Stage 7, 6 Dec: it was the
	# owner's turn, and with the real AI the owner seldom had one).
	assert_bool(await _wait_until(func(): return not scene._prepared.is_empty())).override_failure_message("nobody was invented ahead").is_true()
	var ahead := str(scene._prepared["customer"]["name"])
	assert_str(_transcript(runner)).not_contains(ahead)  # (nothing shown: they're not here yet)
	# When someone ducks under the tarp, it's them.
	scene._arrive(scene._clock)
	assert_bool(await _wait_until(func(): return not scene._guests.is_empty())).is_true()
	assert_str(str(scene._guests[0].customer["name"])).is_equal(ahead)
	assert_int(scene._stats.prepared_used).is_equal(1)
	# Too long waiting: from another hour, so thrown away and invented fresh.
	Hooks.prepare_customers = false  # (so another isn't invented meanwhile)
	scene._prepared = {"customer": {"name": "Old Name"}, "at": scene._clock - Visit.PREPARED_FRESH_MINUTES - 10.0}
	assert_dict(scene._take_prepared()).is_empty()
	assert_int(scene._stats.prepared_stale).is_equal(1)
	# Someone at the counter has their name by now: thrown away too.
	scene._prepared = {"customer": {"name": ahead}, "at": scene._clock}
	assert_dict(scene._take_prepared()).is_empty()
	assert_int(scene._stats.prepared_stale).is_equal(2)


func test_the_owner_moves_between_customers() -> void:
	Hooks.stay_minutes_override = 600
	Hooks.chat_chance_override = 0.0  # just the owner talking
	# (Not someone who wants the owner to themselves: the owner favours them for a few turns,
	# which, on a slow machine, took longer than the wait. Which mood each customer got
	# depended on the dice, and every new roll elsewhere shifts them.)
	Hooks.company_override = "chatty"
	Hooks.cat_wanders = false  # (the cat coming and going makes lines be asked for again)
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 2)
	assert_bool(await _wait_until(func(): return _transcript(runner).contains("turns back to"))).is_true()
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()
	var text := _transcript(runner)
	assert_str(text).contains("turns back to")
	# With two in, the owner's lines say who they're talking to.
	assert_str(text).contains(") to ")


func test_each_bill_covers_later_orders_over_several_visits() -> void:
	# Whatever they add partway through goes on their bill.
	var runner := await _open_bar()
	var scene = runner.scene()
	for visit in 4:
		await _run_one_visit(runner)
		assert_int(_last_bill()).is_equal(Orders.bill(scene._order))


func test_a_bad_owner_reply_is_retried() -> void:
	CannedAi.scripted = [{"name": "Nobody", "age": 12}]  # missing fields and far too young
	var runner := await _open_bar()
	var scene = runner.scene()
	# The bad reply really was handed to the game...
	assert_array(CannedAi.scripted).override_failure_message("the scripted bad reply was never used").is_empty()
	# ...rejected, and replaced by a valid owner on the retry.
	assert_bool((runner.find_child("Owner") as Control).visible).is_true()
	assert_str(str(scene._owner["name"])).is_not_equal("Nobody")
	assert_int(int(scene._owner["age"])).is_greater_equal(People.MIN_OWNER_AGE)


func test_owner_that_cant_be_invented_offers_try_again() -> void:
	CannedAi.scripted = [{"bad": 1}, {"bad": 2}, {"bad": 3}]
	var runner := scene_runner(SCENE)
	var scene = runner.scene()
	var button := runner.find_child("TryAgainButton") as Button
	var gave_up: bool = await _wait_until(func(): return button.visible)
	assert_bool(gave_up).is_true()
	assert_bool((runner.find_child("Owner") as Control).visible).is_false()
	# Trying again (the queue's empty now) brings the owner in.
	await _click(runner, button)
	var arrived: bool = await _wait_until(func(): return not scene.busy and not scene._owner.is_empty())
	assert_bool(arrived).is_true()
	assert_bool(button.visible).is_false()


func test_order_falls_back_to_soju_and_odeng_when_the_ai_keeps_failing() -> void:
	CannedAi.scripted = [ANY_OWNER, A_BAR_NAME, A_CAT_NAME, A_LOOK, A_NAME, A_CUSTOMER, {"items": ["pizza"], "line": "Pizza!"}, {"items": []}, {"nope": true}]
	var runner := await _open_bar()
	var scene = runner.scene()
	await _run_one_visit(runner)
	assert_str(_transcript(runner)).contains("so the game served soju and odeng")
	assert_array(scene._order.slice(0, 2)).contains_exactly(["soju", "odeng"])


func test_unreachable_ollama_switches_to_offline_mode() -> void:
	# Auto mode with Ollama "unreachable" (a test hook, so this doesn't depend on how long
	# Windows takes to refuse a connection): the game should go offline and carry on.
	AiSettings.override = {"backend": "auto"}
	Ai.simulate_unreachable = true
	var runner := scene_runner(SCENE)
	var scene = runner.scene()
	var bar_open: bool = await _wait_until(func(): return not scene.busy and not scene._owner.is_empty())
	assert_bool(bar_open).is_true()
	assert_bool((runner.find_child("ModeLabel") as Label).visible).is_true()
	assert_str(_transcript(runner)).contains("switched to offline mode")
	await _run_one_visit(runner)
	assert_int(_last_bill()).is_greater(0)


func test_ollama_backend_never_falls_back() -> void:
	# "ollama" means real AI or nothing: no offline mode, and the owner can't be invented.
	AiSettings.override = {"backend": "ollama"}
	Ai.simulate_unreachable = true
	var runner := scene_runner(SCENE)
	var button := runner.find_child("TryAgainButton") as Button
	var gave_up: bool = await _wait_until(func(): return button.visible)
	assert_bool(gave_up).is_true()
	assert_bool((runner.find_child("ModeLabel") as Label).visible).is_false()
	assert_str(_transcript(runner)).contains("Couldn't invent the owner")


# --- How long people stay, and customers talking to each other -------------------------

func test_customers_say_goodbye_and_leave_when_their_time_is_up() -> void:
	Hooks.stay_minutes_override = 600
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return not scene._guests.is_empty() and scene._guests[0].line >= 4)).is_true()
	var guest = scene._guests[0]
	# Mid-conversation, their time's up: they say goodbye and pay, without finishing it.
	guest.stay_left = 0.0
	assert_bool(await _wait_until(func(): return not scene.busy)).override_failure_message("they never left").is_true()
	assert_int(int(Game.bar["visits"])).is_equal(1)
	var last := ""
	for entry in guest.transcript:
		if entry.has("text"):
			last = str(entry["text"])
	var goodbyes: Array = CannedAi.CUSTOMER_LAST_LINES.map(func(l): return l % scene._owner["title"] if l.contains("%s") else l)
	assert_bool(goodbyes.has(last)).override_failure_message("their last line wasn't a goodbye: %s" % last).is_true()


func test_customers_chat_to_each_other() -> void:
	Hooks.stay_minutes_override = 600
	Hooks.cat_wanders = false  # (19 Nov: the cat going out cut in, and the chat never came)
	Hooks.company_override = "chatty"
	Hooks.chat_chance_override = 1.0
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 2)
	var chatted := func() -> bool:
		if scene._guests.size() < 2 or not _transcript(runner).contains("gets talking to"):
			return false
		for entry in scene._guests[0].transcript:
			if entry.has("action") and str(entry["action"]).contains("has been chatting with"):
				return true
		return false
	var chatting: bool = await _wait_until(chatted)
	assert_bool(chatting).override_failure_message("the customers never chatted").is_true()
	var a: String = scene._name_label(scene._guests[0].customer)
	var b: String = scene._name_label(scene._guests[1].customer)
	# The chat starts before its first line is written, so wait for a line too.
	var spoke := func() -> bool:
		var text := _transcript(runner)
		return text.contains("%s to %s:" % [a, b]) or text.contains("%s to %s:" % [b, a])
	var spoken: bool = await _wait_until(spoke)
	# (Failed once on GitHub's slower runner, never here: say what happened, if it does again.)
	assert_bool(spoken).override_failure_message("no line from one customer to the other (%s to %s). The AI's last error: %s. The transcript's end:\n%s" % [a, b,
		scene._ai.last_error, _transcript(runner).right(1500)]).is_true()
	assert_int(scene._chats.size()).is_equal(1)
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()
	assert_array(scene._chats).is_empty()
	assert_int(int(Game.bar["visits"])).is_equal(2)


func test_quiet_customers_keep_to_themselves() -> void:
	Hooks.stay_minutes_override = 600
	Hooks.company_override = "quiet"
	Hooks.chat_chance_override = 1.0
	Hooks.cat_wanders = false  # (the cat coming and going makes lines be asked for again)
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 2)
	# Plenty of chances to chat (chance 1.0 each time the owner's free), and none taken.
	# (A longer limit: on a slow machine, like GitHub's, the lines can take a while.)
	var talked: bool = await _wait_until(func(): return scene._guests.size() == 2 and scene._guests[0].line >= 4 and scene._guests[1].line >= 4, 45000)
	assert_bool(talked).is_true()
	assert_str(_transcript(runner)).not_contains("gets talking to")
	assert_array(scene._chats).is_empty()
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


func test_no_two_customers_at_the_counter_share_a_name() -> void:
	Hooks.stay_minutes_override = 600
	# Two arrive together. The AI names the second customer the same as the first:
	# rejected, and asked again. (The reply in between is the first one's order: with
	# someone else waiting, the owner greets them quickly, with no chat yet.)
	CannedAi.scripted = [ANY_OWNER, A_BAR_NAME, A_CAT_NAME, A_LOOK, A_NAME, A_CUSTOMER,
		{"items": ["beer", "odeng"], "line": "A beer and some odeng, please."},
		A_NAME]
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 2)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 2)).is_true()
	assert_array(CannedAi.scripted).override_failure_message("the same-name customer was never offered").is_empty()
	assert_str(str(scene._guests[0].customer["name"])).is_equal("Kim Ji-ho")
	assert_str(str(scene._guests[1].customer["name"])).is_not_equal("Kim Ji-ho")
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


func test_greetings_are_quick_when_its_busy() -> void:
	Hooks.stay_minutes_override = 600
	Hooks.chat_chance_override = 0.0
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 3)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 3 and scene._guests[2].line >= 2)).is_true()
	# The first two came with others waiting: order taken and served, chat later.
	assert_bool(scene._guests[0].quick_greeting).is_true()
	assert_bool(scene._guests[1].quick_greeting).is_true()
	assert_array(scene._guests[0].served).is_not_empty()
	# The last had nobody behind them and only two at the counter: a proper hello.
	assert_bool(scene._guests[2].quick_greeting).is_false()
	# Everyone gets their chat with the owner in the end.
	assert_bool(await _wait_until(func(): return scene._guests[0].line >= 2 and scene._guests[1].line >= 2)).is_true()
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


func test_food_is_carried_over_while_the_ai_is_thinking() -> void:
	Hooks.stay_minutes_override = 600
	Hooks.chat_chance_override = 0.0
	var order := {"items": ["beer", "tteokbokki"], "line": "A beer and the tteokbokki, please."}
	CannedAi.scripted = [ANY_OWNER, A_BAR_NAME, A_CAT_NAME, A_LOOK, A_NAME, A_CUSTOMER, order]
	var runner := await _open_bar()
	var scene = runner.scene()
	Ai.canned_think_seconds = 0.3  # a slow AI: the tteokbokki is ready long before the next line
	_crowd(scene, 1)
	var while_thinking := [false]
	var served := func() -> bool:
		if scene._guests.is_empty() or not scene._guests[0].served.has("tteokbokki"):
			return false
		while_thinking[0] = scene._owner_working
		return true
	assert_bool(await _wait_until(served)).override_failure_message("the tteokbokki never came").is_true()
	assert_bool(while_thinking[0]).override_failure_message("the owner waited for the AI before carrying it over").is_true()
	Ai.canned_think_seconds = 0.0
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


# --- Debug stats --------------------------------------------------------------------------

func test_the_panels_under_the_tent() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	var left := runner.find_child("LeftPanel") as Control
	var desk := runner.find_child("PdDesk") as Control
	# Half each: the transcript and its tabs on the left, the PD's desk on the right.
	assert_bool(left.visible and desk.visible).is_true()
	assert_float(left.position.x + left.size.x).is_less(desk.position.x)
	assert_float(desk.position.x + desk.size.x).is_less_equal(Visit.SCREEN.x)
	assert_float(left.size.x).is_equal_approx(desk.size.x, 0.5)
	assert_object(runner.find_child("StatsPanel")).is_null()  # (no side panel of its own any more: 28 Nov)
	# The left panel opens on the transcript; Here now is a tab beside it.
	var side_text := runner.find_child("StatsText") as RichTextLabel
	var transcript_view := runner.find_child("TranscriptView") as Control
	assert_bool(transcript_view.is_visible_in_tree()).is_true()
	assert_bool(side_text.visible).is_false()
	scene._stats_view.show_tab("HERE NOW")
	assert_bool(transcript_view.visible).is_false()
	assert_bool(side_text.visible).is_true()
	assert_str(side_text.get_parsed_text()).contains("HERE NOW").contains("THE OWNER").contains(str(scene._owner["name"]))
	# Ctrl+F from another tab goes back to the transcript, to search it.
	var ctrl_f := InputEventKey.new()
	ctrl_f.keycode = KEY_F
	ctrl_f.ctrl_pressed = true
	ctrl_f.pressed = true
	scene._unhandled_input(ctrl_f)
	assert_bool(transcript_view.visible).is_true()
	assert_str(scene._stats_view.tab).is_equal("TRANSCRIPT")
	# The desk, top to bottom: the status strip, the cards (the edit and the write-in over them),
	# the pins' strip under them (the edit and the write-in over it too), the camera board beside
	# the soundboard, the BGM picks across the bottom (8 Dec); the minute line's in the top bar, not on the desk too (29 Nov: shown twice).
	await get_tree().process_frame
	var strip := runner.find_child("PdDeskText") as RichTextLabel
	var card_area := runner.find_child("PdCardArea") as Control
	var sound_row := runner.find_child("PdSoundRow") as Control
	assert_float(strip.global_position.y).is_less(card_area.global_position.y)
	assert_float(card_area.global_position.y).is_less(sound_row.global_position.y)
	var pins_strip := runner.find_child("PdPins") as Control
	assert_bool(card_area.is_ancestor_of(pins_strip)).is_true()
	assert_float(pins_strip.global_position.y).is_less(sound_row.global_position.y)
	assert_float(sound_row.global_position.y).is_less(scene._bgm.global_position.y)
	assert_bool(sound_row.is_ancestor_of(scene._soundboard)).is_true()
	assert_bool(sound_row.is_ancestor_of(scene._camera_board)).is_true()
	assert_float(scene._camera_board.global_position.x).is_less(scene._soundboard.global_position.x)
	assert_bool(card_area.is_ancestor_of(runner.find_child("PlantCards"))).is_true()
	assert_object(runner.find_child("PdMinutesGraph")).is_null()
	assert_object(runner.find_child("PdDeskScroll")).is_null()  # (no scrolling: 29 Nov)
	assert_bool((runner.find_child("PdDesk") as Control).is_ancestor_of(runner.find_child("TopMinutesGraph"))).is_false()
	assert_str(strip.get_parsed_text()).contains("PLANTS").contains("not on anyone")
	scene._on_cat_clicked(_left_press())
	assert_str(strip.get_parsed_text()).contains("● REC").contains(str(scene._cat["name"]))
	# The camera moving, pins coming and going, the edit and a write-in coming up don't move
	# anything (29 Nov: the buttons bounced about).
	await get_tree().process_frame
	await get_tree().process_frame
	var bgm_at: float = scene._bgm.global_position.y
	var sfx_at: float = scene._soundboard.global_position.y
	scene._camera.stop()
	scene._update_desk()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_float(scene._bgm.global_position.y).is_equal_approx(bgm_at, 0.5)
	assert_bool(strip.scroll_active).is_false()
	# The worst case, all at once (the biggest hand, the edit up, a write-in open, three long
	# pins, the camera on the owner): it all fits on the desk, nothing scrolls,
	# and nothing's moved (29 Nov: "don't want to miss a cue").
	for k in 3:
		scene._pd.pins.append({"id": 100 + k, "speaker": "Kim Ji-ho", "text": "A long line, said at the counter late at night, that goes on and on and on for a while.", "at": 1300})
	var biggest: Array = Plants.CARDS.keys().filter(func(card): return Plants.is_write(card)).slice(0, 1)
	for card in Plants.CARDS.keys():
		if biggest.size() < Plants.HAND_MAX + Plants.SITUATIONS_MAX and not biggest.has(card):
			biggest.append(card)
	var gone: String = Plants.CARDS.keys().filter(func(card): return not biggest.has(card))[0]
	scene._pd.hand = biggest + [gone]
	scene._pd.played = [gone]  # (eight to play and one played: the grid's full, 3×3)
	scene._camera.follow_owner()
	scene._update_desk()
	Hooks.write_ins_offline = true
	scene._pd.open_writing(str(biggest[0]))
	scene._pd.offer_edit([{"mood": "sad", "caption": "SOMEONE GET HIM A TISSUE PLEASE NOW, REALLY, RIGHT NOW"}, {"mood": "funny", "caption": "NAP TIME, THEN? REALLY THOUGH, REALLY, HONESTLY"},
		{"mood": "roast", "caption": "THE CONFIDENCE, THOUGH, HONESTLY NOW, THE CONFIDENCE"}], {"who": "x"}, [], ["x"], 0.0)
	scene._update_desk()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_int(scene._pd.cards.get_child_count()).is_equal(9)
	assert_bool(scene._pd.played_chip.visible).is_true()
	# The cards one line each (8 Dec: shorter, for the camera board), the pins a strip of their
	# own ("Pinned 3/3" and three lines), the camera board's three to a row beside the
	# soundboard's two by two, as tall as it.
	var grid: Control = scene._pd.cards
	var a_card := grid.get_child(0) as Control
	assert_float(a_card.size.y).override_failure_message("cards %dpx tall" % a_card.size.y).is_equal_approx(PdDesk.CARD_HEIGHT, 1.0)
	assert_float(grid.global_position.y + grid.size.y).is_less_equal(card_area.global_position.y + card_area.size.y)
	assert_bool(pins_strip is HBoxContainer).is_true()
	assert_int(pins_strip.get_child_count()).is_equal(1 + PdDesk.MAX_PINS)
	assert_int(scene._soundboard.buttons.columns).is_equal(2)
	assert_int(scene._camera_board.buttons.columns).is_equal(3)
	assert_float(scene._camera_board.size.y).is_equal_approx(scene._soundboard.size.y, 2.0)
	var fit: Dictionary = scene._pd.fit()
	assert_float(float(fit["needs"])).override_failure_message("the desk needs %dpx of its %dpx" % [fit["needs"], fit["room"]]).is_less_equal(float(fit["room"]))
	assert_float(scene._bgm.global_position.y).override_failure_message("the worst case moved the BGM picks").is_equal_approx(bgm_at, 0.5)
	assert_float(scene._soundboard.global_position.y).is_equal_approx(sfx_at, 0.5)
	var bottom: Control = scene._bgm.buttons.get_child(scene._bgm.buttons.get_child_count() - 1)
	assert_float(bottom.global_position.y + bottom.size.y).is_less_equal(desk.global_position.y + desk.size.y)  # (the last BGM pick's on screen)
	assert_float(desk.position.y + desk.size.y).is_less_equal(Visit.SCREEN.y)
	assert_float(desk.position.x + desk.size.x).is_less_equal(Visit.SCREEN.x)
	assert_float(float(strip.get_content_width())).override_failure_message("the strip's too long for one line: %s" % strip.get_parsed_text()).is_less_equal(strip.size.x)
	assert_float(float(scene._stats.desk.get("needs", 0.0))).is_greater(0.0)  # (noted, and in the stats)
	assert_str(scene._stats.desk_text()).override_failure_message(scene._stats.desk_text() + " " + str(scene._stats.desk)).contains("Desk: fits")
	scene._pd.air_edit(0)
	scene._pd.close_writing()
	Hooks.write_ins_offline = false
	var tall: float = a_card.size.y
	scene._pd.hand = biggest.slice(0, 2)  # (two cards left: the same size, not stretched to fill)
	scene._pd.played = []
	scene._update_desk()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_float((grid.get_child(0) as Control).size.y).is_equal_approx(tall, 1.0)


func _left_press() -> InputEventMouseButton:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	return press


func test_stats_count_a_visit() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	await _run_one_visit(runner)
	var stats = scene._stats
	assert_int(stats.arrived).is_equal(1)
	assert_int(stats.served).is_equal(1)
	assert_int(stats.peak_seated).is_equal(1)
	assert_int(stats.proper_greetings).is_equal(1)
	assert_int(stats.owner_lines).is_greater(0)
	assert_int(stats.ai_calls).is_greater(3)  # their name, details, order and lines
	assert_int(stats.owner_lines_each.size()).is_equal(1)
	# The panel refreshes twice a second, so give it a moment to catch up.
	var panel := runner.find_child("StatsText") as RichTextLabel
	assert_bool(panel.visible).is_false()  # (the transcript first)
	await _click(runner, runner.find_child("PanelTab_HERE_NOW", true, false))
	assert_str(panel.get_parsed_text()).contains("HERE NOW").not_contains("Arrived")  # (one section at a time: who's here, then the stats)
	await _click(runner, runner.find_child("PanelTab_STATS", true, false))
	await _click(runner, runner.find_child("Section_PEOPLE", true, false))  # (the sections: a button each, under the tabs)
	assert_bool(await _wait_until(func(): return panel.get_parsed_text().contains("Arrived 1"), 3000)).override_failure_message(panel.get_parsed_text()).is_true()
	assert_str(panel.get_parsed_text()).not_contains("HIGHLIGHTS")


func test_stats_count_customer_chats() -> void:
	Hooks.stay_minutes_override = 600
	Hooks.company_override = "chatty"
	Hooks.chat_chance_override = 1.0
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 2)
	assert_bool(await _wait_until(func(): return scene._stats.chat_lines >= 2)).is_true()
	assert_int(scene._stats.chats_started).is_equal(1)
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


# --- Gender symbols ------------------------------------------------------------------------

func test_names_on_screen_show_gender_symbols() -> void:
	Hooks.stay_minutes_override = 600
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return not scene._guests.is_empty() and scene._guests[0].line >= 2)).is_true()
	var guest = scene._guests[0]
	var symbol: String = Visit.gender_symbol(guest.customer["gender"])
	assert_str(symbol).is_not_empty()
	var label: String = scene._name_label(guest.customer)
	assert_str(label).contains("%s %s" % [guest.customer["name"], symbol])
	assert_str(label).starts_with(str(guest.customer["hangul"]))  # the Hangul first, like the sign
	assert_str((guest.node.get_node("Tag") as Label).text).is_equal(label)
	assert_str(_transcript(runner)).contains(label + ":")
	runner.scene()._stats_view.show_tab("HERE NOW")
	assert_str((runner.find_child("StatsText") as RichTextLabel).get_parsed_text()).contains(label)  # (who's here now)
	var owner_symbol: String = Visit.gender_symbol(scene._owner["gender"])
	assert_str((runner.find_child("Owner").get_node("Tag") as Label).text).contains(owner_symbol)
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


func test_gender_symbols() -> void:
	assert_str(Visit.gender_symbol("woman")).is_equal("♀")
	assert_str(Visit.gender_symbol("man")).is_equal("♂")
	assert_str(Visit.gender_symbol("non-binary")).is_equal("⚲")
	assert_str(Visit.gender_symbol("")).is_empty()


func test_a_non_binary_customer_comes_in() -> void:
	Hooks.gender_override = "non-binary"
	var runner := await _open_bar()
	var scene = runner.scene()
	await _run_one_visit(runner)
	assert_str(str(scene._customer["gender"])).is_equal("non-binary")
	assert_str(_transcript(runner)).contains("%s ⚲:" % scene._with_hangul(scene._customer))


func test_time_speeds_up_when_the_tent_is_empty_and_slows_when_busy() -> void:
	Hooks.run_clock = true
	Hooks.pause_scale_override = 1.0  # real speed, so the night doesn't race past before we look
	Hooks.stay_minutes_override = 600
	var runner := await _open_bar()
	var scene = runner.scene()
	assert_bool(await _wait_until(func(): return scene._time_speed > 5.0)).is_true()
	assert_str((runner.find_child("MomentLabel") as Label).text).contains("▶▶")
	_crowd(scene, 2)
	assert_bool(await _wait_until(func(): return scene._guests.size() >= 2 and scene._time_speed <= 1.0)).override_failure_message("time didn't slow down for two customers").is_true()
	Hooks.run_clock = false  # no more arrivals, so the tent can empty
	Hooks.pause_scale_override = 0.01
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


# --- The cat ----------------------------------------------------------------------------------

func test_a_new_bar_gets_a_cat() -> void:
	Hooks.cat_wanders = false  # (asleep by the stove: one that's wandered out into the street isn't drawn)
	var runner := await _open_bar()
	var cat: Dictionary = Game.bar["cat"]
	assert_str(str(cat["name"])).is_not_empty()
	assert_bool(CatRules.CAT_COATS.has(cat["coat"])).is_true()
	assert_bool(CatRules.CAT_PERSONALITIES.has(cat["personality"])).is_true()
	assert_bool(SaveStore.load_bar(str(Game.bar["id"]))["cat"].has("name")).is_true()  # saved
	assert_bool((runner.find_child("Cat") as Control).visible).is_true()
	runner.scene()._stats_view.show_tab("HERE NOW")
	assert_str((runner.find_child("StatsText") as RichTextLabel).get_parsed_text()).contains("THE CAT")  # (who's here now)
	assert_str(_transcript(runner)).contains("%s, the tent's %s cat" % [cat["name"], cat["coat"]])


func test_the_cat_has_its_face_in_its_hover_and_on_its_captions() -> void:
	Hooks.stay_minutes_override = 600
	Hooks.cat_wanders = false
	var runner := await _open_bar()
	var scene = runner.scene()
	var cat: Dictionary = Game.bar["cat"]
	var hover = scene._cat_node
	assert_object(hover.portrait).override_failure_message(str(cat["coat"])).is_not_null()
	assert_vector(hover.portrait.get_size()).is_equal(Vector2(64, 80))  # (as the people's)
	var tip: Control = auto_free(hover._make_custom_tooltip(hover.tooltip_text))
	assert_object(tip.get_node("Portrait")).is_not_null()
	assert_int(int(scene._stats.portraits.get("cat_face", 0))).is_equal(1)
	assert_int(int(scene._stats.portraits.get("cat_seen", 0))).is_equal(1)
	# Going out: just its face.
	var out: Array = scene._on_tv.tv_faces("cat_out", {"cat": cat["name"]}, scene._cat_node)
	assert_int(out.size()).is_equal(1)
	assert_str(str(out[0]["name"])).is_equal(str(cat["name"]))
	assert_str(str(out[0]["how"])).is_equal("cat")
	assert_object(out[0]["node"]).is_null()  # (no clipart stuck on a cat)
	# On a lap: its face, then theirs.
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return not scene._guests.is_empty() and scene._guests[0].node.get_node("Hover").portrait != null)).is_true()
	var guest = scene._guests[0]
	var lap: Array = scene._on_tv.tv_faces("cat_lap", {"cat": cat["name"], "name": guest.customer["name"]}, guest.node)
	assert_array(lap.map(func(f): return str(f["name"]))).is_equal([str(cat["name"]), str(guest.customer["name"])])
	assert_str(str(lap[0]["mood"])).is_equal("sweet")


func test_the_ai_names_the_cat() -> void:
	CannedAi.scripted = [ANY_OWNER, A_BAR_NAME, A_CAT_NAME]
	await _open_bar()
	assert_str(str(Game.bar["cat"]["name"])).is_equal("Dubu")


func test_the_cat_on_a_lap_is_in_the_conversation() -> void:
	Hooks.stay_minutes_override = 600
	Hooks.cat_wanders = false
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return not scene._guests.is_empty() and scene._guests[0].line >= 2)).is_true()
	var guest = scene._guests[0]
	scene._move_cat("lap")
	var cat_name := str(Game.bar["cat"]["name"])
	assert_str(_transcript(runner)).contains("%s jumps up onto %s's lap" % [cat_name, guest.customer["name"]])
	assert_int(int(scene._stats.captions.get("cat_lap", 0))).is_equal(1)  # a TV caption
	assert_bool(guest.transcript.any(func(e): return e.has("action") and str(e["action"]).contains("lap"))).is_true()
	assert_str(scene._tent_cat.prompt()).contains("on %s's lap" % guest.customer["name"])
	# When they leave, the cat jumps down.
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()
	assert_str(scene._cat_spot).is_not_equal("lap")
	assert_object(scene._cat_with).is_null()


func test_people_get_a_moment_to_talk_to_the_cat() -> void:
	Hooks.stay_minutes_override = 600
	Hooks.cat_wanders = false
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return not scene._guests.is_empty() and scene._guests[0].line >= 2)).is_true()
	var guest = scene._guests[0]
	var cat_name := str(Game.bar["cat"]["name"])
	# On their lap: a moment for the customer (now and then, so it may take a few goes).
	for attempt in 30:
		scene._move_cat("lap")
		if guest.cat_moment != "":
			break
	assert_str(guest.cat_moment).contains(cat_name)
	assert_str(scene._owner_cat_moment).is_empty()
	# Up on the counter: the owner's to deal with, and the customer's moment has gone.
	for attempt in 30:
		scene._move_cat("counter")
		if scene._owner_cat_moment != "":
			break
	assert_str(scene._owner_cat_moment).contains("counter")
	assert_str(guest.cat_moment).is_empty()
	# With a moment, the owner's talk with them turns to the cat (as a situation alone, the AI
	# let it go by).
	scene._owner_cat_moment = ""
	guest.cat_moment = "%s is winding round their ankles." % cat_name
	scene._owner_working = true  # (so nothing else gets to them first)
	scene._talk(guest)
	assert_str(guest.topic).is_equal("the_cat")
	# Out in the street: nobody's.
	scene._move_cat("street")
	assert_str(scene._owner_cat_moment).is_empty()
	assert_str(guest.cat_moment).is_empty()


func test_the_loading_screen_suits_a_new_bar_or_a_reopened_one() -> void:
	var reopened: LoadingScreen = auto_free(LoadingScreen.new())
	reopened.reopening = true
	add_child(reopened)
	var reel = reopened.find_child("CaptionReel", true, false)
	assert_array(reel.lines).is_equal(LoadingScreen.REOPEN_LINES)
	for line in LoadingScreen.REOPEN_LINES:  # nothing that's only for a new bar
		for new_only in ["CAT AUDITIONS", "CASTING THE OWNER", "PAINTING THE SIGN", "TONIGHT'S POCHA IS"]:
			assert_str(str(line[1])).not_contains(new_only)
	var fresh: LoadingScreen = auto_free(LoadingScreen.new())
	add_child(fresh)
	assert_array(fresh.find_child("CaptionReel", true, false).lines).is_equal(LoadingScreen.LINES)


func test_the_loading_screens_tent_is_the_bars_own_with_a_stool_for_every_seat() -> void:
	# A new bar: a placeholder ("?" on the sign, nothing in Korean made up), with every seat.
	var fresh: LoadingScreen = auto_free(LoadingScreen.new())
	add_child(fresh)
	assert_bool(fresh.is_placeholder()).is_true()
	assert_str((fresh.find_child("SignHangul", true, false) as Label).text).is_equal("?")
	assert_int(fresh.find_child("Stools", true, false).get_child_count()).is_equal(NightRules.SEATS * 2)  # (a seat and legs each)
	assert_str((fresh.find_child("Sign", true, false) as Control).tooltip_text).is_empty()
	# Its look's chosen: the tent's redrawn as the bar's, in the same place.
	var at := fresh.get_node("Tent").get_index()
	var bar := {"name": "Dalbit Pocha", "name_meaning": "moonlight tent", "look": {"hangul": "달빛포차", "tarp": "blue_stripes", "sign": "neon", "shape": "peaked", "touches": ["lanterns"]}}
	fresh.show_bar(bar)
	await get_tree().process_frame
	assert_bool(fresh.is_placeholder()).is_false()
	assert_int(fresh.get_node("Tent").get_index()).is_equal(at)
	assert_str((fresh.find_child("SignHangul", true, false) as Label).text).is_equal("달빛포차")
	assert_str((fresh.find_child("SignEnglish", true, false) as Label).text).is_equal("DALBIT POCHA")
	assert_str((fresh.find_child("Sign", true, false) as Control).tooltip_text).contains("달빛포차").contains("moonlight tent")
	assert_that((fresh.find_child("Tarp", true, false) as Polygon2D).color).is_equal(Color(BarLook.BAR_TARPS["blue_stripes"][0]))
	assert_int(fresh.find_child("Stools", true, false).get_child_count()).is_equal(NightRules.SEATS * 2)
	# Reopening a bar: its own tent from the start; one from before looks gets the plain one.
	var reopened: LoadingScreen = auto_free(LoadingScreen.new())
	reopened.bar = bar
	add_child(reopened)
	assert_str((reopened.find_child("SignHangul", true, false) as Label).text).is_equal("달빛포차")
	var older: LoadingScreen = auto_free(LoadingScreen.new())
	older.bar = {"name": "Imo-ne Pocha"}
	add_child(older)
	assert_bool(older.is_placeholder()).is_false()
	assert_str((older.find_child("SignHangul", true, false) as Label).text).is_equal(BarLook.DEFAULT_HANGUL)
	# The title screen's backdrop: the plain tent, its sign explained on hover.
	var title: LoadingScreen = auto_free(LoadingScreen.new())
	title.backdrop = true
	add_child(title)
	assert_str((title.find_child("Sign", true, false) as Control).tooltip_text).contains("pojangmacha")


func test_the_street_behind_the_tent_is_pixel_art_and_reaches_above_it() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	var street = scene._street_art
	assert_bool(street.has_art()).is_true()  # (the game's own art folder has the street)
	assert_array(street.chosen).not_contains([""])  # (this bar's own street, a piece in every slot)
	assert_float(street.position.y + street.size.y).is_equal_approx(scene._stage.position.y + scene.STAGE_SIZE.y, 2.0)  # (behind the stage, and above it)
	assert_int(int(scene.STAGE_ROOM) % street.SCALE).is_equal(0)  # (the stage's top on a row of the grid: the tarp's pixels line up with the street's)
	assert_float(scene._stage.position.y - street.position.y).is_equal(scene.STAGE_ROOM)
	assert_bool(scene._tent_view.sky.visible).is_false()  # (the stage's own sky and city left out, so the street shows through)
	assert_that(street.sky.color).is_equal(scene._tent_view.sky.color)  # (the night by the hour)
	assert_float(scene._log_panel.position.y).is_greater(scene._stage.position.y + scene.STAGE_SIZE.y)  # (the panels below it all)


func test_a_slow_ai_on_the_loading_screen_shows_its_alive() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	scene._typing_label.text = ""
	scene._loading_note = "Writing \"Previously on…\""
	assert_str(scene._loading_status()).is_equal("Writing \"Previously on…\"")  # (it used to be wiped every frame)
	scene._loading_since -= 8.0
	assert_str(scene._loading_status()).contains("(8s)")
	scene._loading_since -= 12.0
	assert_str(scene._loading_status()).contains("(20s: the cast are running their lines)").not_contains("AI")  # (in the show's words)
	scene._loading_note = "The casting photographer's taking the owner's photos..."
	scene._loading_status()
	scene._loading_since -= 31.0
	assert_str(scene._loading_status()).contains("(31s: the lighting's being reset)")
	scene._loading_note = ""


func test_hovering_over_a_customer_says_who_they_are() -> void:
	Hooks.stay_minutes_override = 600
	Hooks.cat_wanders = false
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return not scene._guests.is_empty() and scene._guests[0].line >= 2)).is_true()
	var guest = scene._guests[0]
	await get_tree().create_timer(0.1).timeout  # (on their stool)
	scene._update_info()
	var hover := guest.node.find_child("Hover", true, false) as Control
	assert_object(hover).is_not_null()
	assert_int(hover.mouse_filter).is_equal(Control.MOUSE_FILTER_STOP)
	var tip := hover.tooltip_text
	assert_str(tip).contains(str(guest.customer["name"]))
	assert_str(tip).contains("first time here")
	assert_str(tip).contains("Company:")
	assert_str(tip).contains("On the table:")
	assert_str(tip).not_contains("Here because")  # (a quick summary, not their whole story)
	for line in tip.split("\n"):
		assert_int(line.length()).is_less_equal(Visit.Text.TIP_WIDTH + 12)  # wrapped (the card in plain words, as every hover) (a long name or word can run over a little)
	# The dishes beside them keep their own tooltips: the hover area doesn't cover them.
	assert_bool(hover.get_global_rect().intersects(guest.food_row.get_global_rect())).is_false()
	assert_bool(hover.get_global_rect().intersects(guest.drinks_row.get_global_rect())).is_false()
	# Kept up to date: a cat on their lap shows.
	scene._move_cat("lap")
	scene._update_info()
	assert_str(hover.tooltip_text).contains("on their lap")


func test_the_cat_steals_a_fish_cake() -> void:
	Hooks.stay_minutes_override = 600
	Hooks.cat_wanders = false
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return not scene._guests.is_empty() and scene._guests[0].line >= 2)).is_true()
	var guest = scene._guests[0]
	var cat_name := str(Game.bar["cat"]["name"])
	guest.served.append("odeng")
	scene._add_dish(guest, "odeng")
	var on_table: int = guest.food_row.get_child_count()
	var odeng_before: int = guest.served.count("odeng")  # (they may have ordered some themselves: the seed and the frames decide)
	var bill: int = Orders.bill(guest.order)
	scene._cat_steals(guest)
	assert_int(guest.served.count("odeng")).is_equal(odeng_before - 1)  # gone from the table...
	assert_int(guest.food_row.get_child_count()).is_equal(on_table - 1)
	assert_int(Orders.bill(guest.order)).is_equal(bill)  # ...but still on the bill
	assert_str(_transcript(runner)).contains("%s snatches an odeng skewer off %s's plate" % [cat_name, guest.customer["name"]])
	assert_str(scene._cat_spot).is_equal("street")  # off with it
	assert_str(scene._owner_cat_moment).contains("snatched an odeng skewer")
	assert_str(guest.cat_moment).contains("snatched one of their odeng skewers")
	assert_int(int(scene._stats.captions.get("cat_thief", 0))).is_equal(1)
	assert_int(int(scene._stats.event_counts.get("cat_stole", 0))).is_equal(1)


func test_the_night_has_neon_and_steam() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	assert_object(runner.find_child("Neon", true, false)).is_not_null()
	assert_str((runner.find_child("Neon", true, false) as Label).text).is_equal("노\n래\n방")
	assert_str((runner.find_child("Neon", true, false) as Label).tooltip_text).contains("karaoke")  # Korean on screen explains itself
	assert_int((runner.find_child("Neon", true, false) as Label).mouse_filter).is_equal(Control.MOUSE_FILTER_STOP)
	# A hot dish steams; a drink doesn't.
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return not scene._guests.is_empty())).is_true()
	var guest = scene._guests[0]
	scene._add_dish(guest, "tteokbokki")
	scene._add_dish(guest, "soju")
	assert_object(guest.food_row.get_child(guest.food_row.get_child_count() - 1).find_child("Steam", true, false)).is_not_null()
	assert_object(guest.drinks_row.get_child(guest.drinks_row.get_child_count() - 1).find_child("Steam", true, false)).is_null()
	# Each drawn from what it comes in.
	assert_array(guest.food_row.get_child(guest.food_row.get_child_count() - 1).shapes).is_not_empty()
	assert_str(guest.food_row.get_child(guest.food_row.get_child_count() - 1).tooltip_text).is_equal("Tteokbokki")


func test_the_door_the_chorus_and_the_double_take() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	Hooks.stay_minutes_override = 600
	_crowd(scene, 2)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 2)).is_true()
	var first = scene._guests[0]
	var second = scene._guests[1]
	assert_bool(first.transcript.any(func(entry): return str(entry.get("action", "")).contains("Eoseo oseyo"))).is_true()  # strangers, welcomed politely
	# Someone says hwaiting: the counter joins in, with a caption.
	scene._cheer_along(first, "Hwaiting, you've got this!", [])
	assert_str(_transcript(runner)).contains("Everyone at the counter joins in")
	assert_int(int(scene._stats.event_counts.get("cheered_on", 0))).is_equal(1)
	assert_int(int(scene._stats.captions.get("hwaiting", 0))).is_equal(1)
	assert_bool(second.transcript.any(func(entry): return str(entry.get("action", "")).contains("Hwaiting"))).is_true()
	scene._cheer_along(first, "Have a good night.", [])
	assert_int(int(scene._stats.event_counts.get("cheered_on", 0))).is_equal(1)  # (only when it's said)
	# A shock: everyone else who heard it is stunned for their next line.
	var said_it := str(first.customer["name"])
	scene._on_tv.stun_listeners(said_it, [said_it, str(second.customer["name"]), str(scene._owner["name"])])
	assert_str(second.stunned).contains("hardly believe")
	assert_str(scene._owner_stunned).contains("hardly believe")
	assert_str(first.stunned).is_empty()


func test_the_menu_board_opens_the_whole_menu() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	var board = runner.find_child("MenuBoard", true, false)
	assert_array(board.shown_ids).is_equal(Menu.board_order(scene._specials).map(func(item): return str(item["id"])))
	assert_array(MenuBoard.STYLE_ORDER).contains([board.style])
	assert_str(board.tooltip_text).contains("메뉴").contains("Click")  # Korean on screen explains itself
	assert_int(board.mouse_filter).is_equal(Control.MOUSE_FILTER_STOP)
	# Click it: the whole menu, over the tent.
	board.open()
	assert_bool(board.panel.visible).is_true()
	assert_int(scene._stats.menu_opened).is_equal(1)  # (counted)
	assert_str(scene._stats.panel_text(0, 0)).contains("Menu board opened: 1")
	var text: String = (board.panel.find_child("MenuText", true, false) as RichTextLabel).get_parsed_text()
	assert_str(text).contains("떡볶이").contains("Tteokbokki").contains("₩").contains("DRINKS")
	(board.panel.find_child("CloseMenu", true, false) as Button).pressed.emit()
	assert_bool(board.panel.visible).is_false()
	board.open()  # (the crew's: opened, then closed after reading it)
	board.shut()
	assert_bool(board.panel.visible).is_false()
	assert_int(scene._stats.menu_opened).is_equal(2)
	# Specials first, the favourite and sold out marked.
	var written := MenuBoard.menu_text(Menu.board_order(["pajeon"]), ["pajeon"], ["sundae"], "tteokbokki", "Byeolbit Pocha")
	assert_int(written.find("Pajeon")).is_less(written.find("Tteokbokki"))
	assert_str(written).contains("TONIGHT'S SPECIALS").contains("인기").contains("품절").contains("[s]").contains("Byeolbit Pocha")
	assert_str(written).not_contains("Somaek")  # (never on the menu: everyone knows to mix it)
	assert_str(MenuBoard.style_for("a bar")).is_equal(MenuBoard.style_for("a bar"))  # (the same every night)


func test_drinking_rituals_and_table_games() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	Hooks.stay_minutes_override = 600
	_crowd(scene, 2)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 2 and scene._guests[0].drinks_row.get_child_count() > 0)).is_true()
	var first = scene._guests[0]
	assert_bool(first.kya_done).is_true()  # (the first drink's had its moment: Kya~!, now and then)
	# A new bottle of soju: the tornado.
	scene._add_dish(first, "soju")
	assert_int(int(scene._stats.rituals.get("tornado", 0))).is_greater_equal(1)
	# A table game, taken up: on TV, and for the spoon mic, the spoon in the bottle.
	var chat = Visit.Chat.new()
	chat.game = "spoon_mic"
	scene._table_game_taken(chat, first, "Pass me that spoon, I'm singing!")
	assert_int(int(scene._stats.event_counts.get("table_game", 0))).is_equal(1)
	assert_int(int(scene._stats.captions.get("game_spoon_mic", 0))).is_equal(1)
	assert_object(first.drinks_row.find_child("SpoonMic", true, false)).is_not_null()
	scene._table_game_taken(chat, first, "Pass me that spoon, I'm singing!")
	assert_int(int(scene._stats.event_counts.get("table_game", 0))).is_equal(1)  # (once a chat)
	# Turning away to drink, in front of someone much older: now and then, once a night.
	first.customer["age"] = 24
	scene._owner["age"] = 61
	for _k in 60:
		scene._mind_your_elders(first, null)
	assert_int(int(scene._stats.rituals.get("turned_away", 0))).is_equal(1)
	assert_str(_transcript(runner)).contains("turns away to drink")
	assert_str(scene._stats.panel_text(0, 0)).contains("Rituals:")


func _click_person(scene, guest) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	scene._on_guest_clicked(press, guest)


func test_everyone_has_their_portrait_in_their_hover() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	Hooks.stay_minutes_override = 600
	_crowd(scene, 2)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 2 and scene._guests.all(func(g): return g.node.get_node_or_null("Hover") != null))).is_true()
	for guest in scene._guests:
		var hover = guest.node.get_node("Hover")
		assert_object(hover.portrait).override_failure_message(str(guest.customer.get("look", {}))).is_not_null()
		var tip: Control = auto_free(hover._make_custom_tooltip(hover.tooltip_text))
		assert_object(tip.get_node("Portrait")).is_not_null()
		assert_object(tip.get_node("HoverCard")).is_not_null()  # (their facts as a card beside the face, 29 Nov)
		assert_str(str(hover.card["stripe"])).is_equal("pink" if guest.customer.get("regular", {}).is_empty() else "mint")
		assert_bool(hover.card["rows"].any(func(row): return row[0] == "Company")).is_true()
		assert_str(hover.tooltip_text).contains(str(guest.customer.get("job", ""))).contains("Click to follow them")
	assert_object(scene._owner_node.get_node("Hover").portrait).is_not_null()  # (the owner too)
	DebugLog.everything_to_console = true
	DebugLog.printed = []
	var owner_tip: Control = auto_free(scene._owner_node.get_node("Hover")._make_custom_tooltip("x"))
	DebugLog.everything_to_console = false
	assert_bool(DebugLog.printed.any(func(l): return str(l).contains("card opened (owner)"))).is_true()  # (noted)
	DebugLog.printed = []
	assert_object(owner_tip.get_node("HoverCard")).is_not_null()
	assert_str(str(scene._owner_node.get_node("Hover").card["stripe"])).is_equal("orange")
	assert_int(int(scene._stats.portraits.get("matched", 0))).is_equal(3)  # (once each, however often the hover's updated)
	assert_int(int(scene._stats.portraits.get("seen", 0))).is_equal(3)  # (the owner's opened too)
	assert_str(scene._stats.panel_text(0, 0)).contains("Portraits: matched 3 · fallback 0 · seen in a hover 3").contains("cards opened: customers 2, the owner 1, the cat 0")


func test_the_pds_camera_follows_whoever_is_clicked() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	Hooks.stay_minutes_override = 600
	_crowd(scene, 2)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 2 and scene._guests.all(func(g): return g.node.get_node_or_null("Hover") != null))).is_true()
	var followed = scene._guests[0]
	assert_str(str(followed.node.get_node("Hover").tooltip_text)).contains("Click to follow them with the camera")
	_click_person(scene, followed)
	assert_bool(scene._camera.is_on(followed)).is_true()
	assert_object(followed.node.get_node_or_null("CameraBadge")).is_not_null()
	# Never in a snapshot or a replay's frames, nor the age badge (regression: both were, 5 Dec).
	var kept_out: Array = scene._kept_out_of_shots()
	assert_bool(kept_out.has(followed.node.get_node("CameraBadge"))).is_true()
	assert_bool(kept_out.has(scene._age_badge)).is_true()
	assert_str(str(followed.node.get_node("Hover").tooltip_text)).contains("click to stop")
	assert_str(_transcript(runner)).contains("The camera follows %s." % followed.customer["name"])
	assert_str((runner.find_child("CameraRec") as Label).text).contains(str(followed.customer["name"]))
	assert_bool(followed.transcript.any(func(e): return str(e.get("action", "")) == Talk.camera_happened(followed.customer["name"], scene._camera.crew))).is_true()  # (noticed: in their conversation; on the phone stream, the niece or nephew filming)
	assert_int(int(scene._stats.event_counts.get("camera_on", 0))).is_equal(1)
	# The owner gets to them sooner (as if they'd waited longer).
	assert_int(scene._neediness(followed)).is_equal(followed.attended - PdCamera.PULL - (3 if followed.company == "owner" else 0))
	# Clicked again: it stops.
	_click_person(scene, followed)
	assert_bool(scene._camera.is_on(followed)).is_false()
	assert_str(_transcript(runner)).contains("The camera stops following %s." % followed.customer["name"])
	await get_tree().process_frame
	assert_object(followed.node.get_node_or_null("CameraBadge")).is_null()
	# Followed again, and they go home: the camera stops with them.
	_click_person(scene, followed)
	followed.stay_left = 0.0
	assert_bool(await _wait_until(func(): return not scene._guests.has(followed))).is_true()
	assert_object(scene._camera.following).is_null()
	assert_array(scene._stats.events.filter(func(e): return str(e["kind"]) == "camera_off").map(func(e): return str(e["why"]))).is_equal(["pd", "left"])
	assert_str(scene._stats.panel_text(0, 0)).contains("THE PD")


func test_the_pds_camera_can_follow_the_cat() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	var rec := runner.find_child("CameraRec") as Label
	assert_str(rec.text).is_equal("● REC")  # (the wide shot: up, on nobody)
	assert_str(scene._cat_node.tooltip_text).contains("Click to follow it with the camera")
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	scene._on_cat_clicked(press)
	assert_bool(scene._camera.on_cat).is_true()
	assert_object(scene._cat_node.get_node_or_null("CameraBadge")).is_not_null()
	# The top bar says so (never hidden behind a speech bubble).
	assert_bool(rec.visible).is_true()
	assert_str(rec.text).contains(str(scene._cat["name"]))
	assert_object(runner.find_child("CameraSlot").find_child("CameraRec", true, false)).is_same(rec)  # (in the top bar, after the name: never behind a bubble)
	assert_str(_transcript(runner)).contains("The camera follows %s, the cat." % scene._cat["name"])
	# Clicked again, it stops.
	scene._on_cat_clicked(press)
	assert_bool(scene._camera.on_cat).is_false()
	assert_str(rec.text).is_equal("● REC")  # (back on the wide shot)
	assert_array(scene._stats.events.filter(func(e): return str(e["kind"]).begins_with("camera_")).map(func(e): return str(e["kind"]))).is_equal(["camera_on", "camera_off"])


func test_the_pds_plant_cards() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	Hooks.stay_minutes_override = 600
	# Tonight's hand, on the desk.
	var cards := runner.find_child("PlantCards") as Control
	assert_int(cards.get_children().filter(func(n): return str(n.name).begins_with("Plant_")).size()).is_equal(Plants.HAND)
	assert_bool(scene._pd.hand.all(func(card): return Plants.CARDS.has(card))).is_true()
	assert_array(Game.bar["last_hand"]).is_equal(scene._pd.hand)  # (remembered: not the same tomorrow)
	scene._pd.hand = ["phone", "rain", "regular_in"]  # (these three, for this test)
	scene._update_desk()
	var phone := cards.get_node("Plant_phone") as Button
	assert_bool(phone.disabled).is_true()  # (nobody at the counter yet)
	_crowd(scene, 2)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 2)).is_true()
	scene._update_desk()
	assert_bool(phone.disabled).is_false()
	# A phone rings: for whoever the camera's on.
	var followed = scene._guests[1]
	_click_person(scene, followed)
	followed.camera_moment = ""
	phone.pressed.emit()
	assert_str(followed.plant_card).is_equal("phone")
	assert_str(followed.plant_moment).contains("phone has just started ringing")
	assert_str(_transcript(runner)).contains("%s's phone starts ringing: it's " % followed.customer["name"])  # (who's calling, this time)
	assert_bool(followed.transcript.any(func(e): return str(e.get("action", "")) == followed.plant_happened)).is_true()
	assert_int(int(scene._stats.captions.get("plant_phone", 0))).is_equal(1)  # (so you can see it happen)
	# Whichever conversation they speak in next has it too (once).
	var elsewhere: Array = []
	scene._plant_in(elsewhere, followed)
	scene._plant_in(elsewhere, followed)
	assert_int(elsewhere.size()).is_equal(1)
	scene._update_desk()
	assert_object(cards.get_node_or_null("Plant_phone")).is_null()  # (once a night: folded into "Played")
	assert_str((runner.find_child("PlayedChip") as Button).text).contains("Played: 1")
	assert_str((runner.find_child("PlayedChip") as Button).tooltip_text).contains(str(Plants.CARDS["phone"]["title"]))
	# The rain: tonight's weather, now, for everyone.
	scene._weather_kind = ""
	scene._pd.press("rain")
	assert_str(scene._weather_kind).is_equal("rain")
	assert_str(str(scene._guests[0].moment["weather"])).is_equal(Plants.CARDS["rain"]["weather"])
	assert_str(scene._guests[0].plant_card).is_equal("rain")
	assert_str(_transcript(runner)).contains("the heavens open")
	# A regular rung: on their way, and they'll know why they're here.
	var away: Array = scene._regulars_away()
	if not away.is_empty():
		scene._pd.press("regular_in")
		assert_str(scene._planted_regular).is_not_empty()
		assert_bool(scene._regulars_due.any(func(d): return str(d["id"]) == scene._planted_regular)).is_true()
		assert_str(_transcript(runner)).contains("The PD rings")
	assert_int(int(scene._stats.event_counts.get("plant_played", 0))).is_equal(3 if not away.is_empty() else 2)
	assert_str(scene._stats.panel_text(0, 0)).contains("Plants: played")


func test_cards_dealt_as_the_night_goes_and_a_blind_date() -> void:
	Hooks.stay_minutes_override = 600
	Hooks.company_override = "chatty"
	Hooks.chat_chance_override = 0.0  # (nobody chatting by themselves)
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 1)).is_true()
	var alone = scene._guests[0]
	# 7:30pm: a new card on the desk, noted, and remembered for tomorrow's deal.
	scene._clock = float(Plants.FIRST_DEAL)
	scene._deal_tick()
	assert_int(scene._pd.hand.size()).is_equal(Plants.HAND + 1)
	assert_int(scene._stats.hand["later"].size()).is_equal(1)
	assert_array(Game.bar["last_hand"]).is_equal(scene._pd.hand)
	assert_str(_transcript(runner)).contains("A new card on the PD's desk")
	assert_str(scene._stats.panel_text(0, 0)).contains("The hand: 4 at opening · 1 later")
	# A blind date for someone drinking alone: the next stranger in is the date.
	if not scene._pd.hand.has("blind_date"):
		scene._pd.hand.append("blind_date")
	scene._update_desk()
	assert_bool((runner.find_child("Plant_blind_date") as Button).disabled).is_false()
	scene._pd.press("blind_date")
	assert_object(scene._blind_date).is_same(alone)
	assert_str(alone.plant_moment).contains("blind date")
	assert_str(Plants.why_not("blind_date", scene._plant_now())).contains("already")  # (one at a time)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 2)).is_true()
	var date = scene._guests[1]
	assert_object(scene._chat_of(alone)).is_not_null()
	assert_bool(scene._chat_of(alone).people.has(date)).is_true()
	assert_str(_transcript(runner)).contains("is the blind date")
	assert_int(int(scene._stats.hand["dates_sent"])).is_equal(1)
	assert_int(int(scene._stats.hand["dates_met"])).is_equal(1)
	assert_object(scene._blind_date).is_null()


func test_small_world_gets_two_strangers_talking() -> void:
	Hooks.stay_minutes_override = 600
	Hooks.company_override = "chatty"
	Hooks.chat_chance_override = 0.0  # (nobody chatting by themselves)
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 2)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 2 and scene._guests.all(func(g): return scene._can_chat(g)))).is_true()
	assert_array(scene._chats).is_empty()
	scene._pd.hand = ["small_world", "phone", "rain"]
	scene._update_desk()
	assert_bool((runner.find_child("Plant_small_world") as Button).disabled).is_false()  # (two who could get talking)
	scene._pd.press("small_world")
	assert_int(scene._chats.size()).is_equal(1)
	assert_array(_names(scene._chats[0].people)).contains_exactly_in_any_order(_names(scene._guests))  # (by name: see _names)
	assert_str(_transcript(runner)).contains("gets talking to").contains("have just worked out that they")
	assert_bool(scene._stats.events.any(func(e): return str(e["kind"]) == "plant_played" and str(e.get("what", "")) != "")).is_true()
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


func test_the_pd_pins_lines_for_the_episode() -> void:
	Hooks.stay_minutes_override = 600
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return scene._said.size() >= 2)).is_true()
	assert_str(_transcript(runner)).contains("📌")  # (each line said has one)
	scene._on_transcript_link("pin:1")
	assert_int(scene._pd.pins.size()).is_equal(1)
	assert_str(_transcript(runner)).contains("📌 Pinned for the episode: %s" % scene._said[1]["speaker"])
	assert_str(str(scene._night_quote()["text"])).is_equal(str(scene._said[1]["text"]))  # (the night's quote: the first pin, not the longest line)
	assert_int(scene._diary_facts()["pinned"].size()).is_equal(1)
	assert_str((runner.find_child("PdPinsText") as RichTextLabel).get_parsed_text()).contains("Pinned 1/3")
	assert_str((runner.find_child("Transcript") as RichTextLabel).get_parsed_text()).contains(str(scene._said[1]["text"]))  # (drawn again, the line's still there...)
	assert_bool(scene._transcript_view.chunks.any(func(c): return int(c["pin"]) == 1 and scene._render(c).contains("[bgcolor="))).is_true()  # (...and tinted: it's pinned)
	assert_bool(scene._transcript_view.chunks.any(func(c): return int(c["pin"]) == 0 and not scene._render(c).contains("[bgcolor="))).is_true()
	scene._pd.link.call("pin:1")  # (let go from the desk: the same as clicking its 📌 again)
	assert_int(scene._pd.pins.size()).is_equal(0)
	assert_str(_transcript(runner)).contains("📌 Unpinned")
	assert_bool(scene._transcript_view.chunks.all(func(c): return not scene._render(c).contains("[bgcolor="))).is_true()
	scene._on_transcript_link("pin:999")  # (no such line: nothing happens)
	scene._on_transcript_link("https://example.com")
	assert_int(scene._pd.pins.size()).is_equal(0)
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


func test_the_pd_writes_a_card() -> void:
	Hooks.stay_minutes_override = 600
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 1 and scene._guests[0].line >= 2)).is_true()
	var guest = scene._guests[0]
	scene._pd.hand = ["ppl", "cue_card", "interview", "text_from"]
	scene._update_desk()
	# A text from…: who it's from is said before you type it, and it's who it's from when played.
	Hooks.write_ins_offline = true
	scene._update_desk()
	(runner.find_child("Plant_text_from") as Button).pressed.emit()
	var sender: String = Plants.gendered(str(scene._pd.card_what["text_from"]), str(guest.customer["gender"]))
	assert_str((runner.find_child("PlantWritingLabel") as Label).text).contains("a text from " + sender)
	(runner.find_child("PlantWritingText") as LineEdit).text_submitted.emit("come back to the office")
	assert_str(_transcript(runner)).contains("a text from %s. «come back to the office»" % sender)
	Hooks.write_ins_offline = false
	scene._update_desk()
	# Offline, a write-in's greyed out: the canned lines can't answer what's written.
	var cue := runner.find_child("Plant_cue_card") as Button
	# Each kind looks its own: a stripe in its colour, and the hover says what kind it is.
	assert_str(cue.tooltip_text).contains("WRITE-IN").contains("A write-in")
	assert_str((runner.find_child("Plant_ppl") as Button).tooltip_text).contains("SPONSOR")
	assert_bool(cue.disabled).is_true()
	assert_str(cue.tooltip_text).contains("Needs the AI")
	Hooks.write_ins_offline = true
	scene._update_desk()
	assert_bool(cue.disabled).is_false()
	# Clicking it opens the box on the desk (the night carries on).
	var clock: float = scene._clock
	cue.pressed.emit()
	var box := runner.find_child("PlantWriting") as Control
	var typed := runner.find_child("PlantWritingText") as LineEdit
	assert_bool(box.visible).is_true()
	assert_str((runner.find_child("PlantWritingLabel") as Label).text).contains("The conversation turns to").contains(str(guest.customer["name"]))
	# Esc puts it back (and doesn't open Options).
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	scene._pd.writing_key(esc)
	assert_bool(box.visible).is_false()
	assert_bool((runner.find_child("OptionsPanel") as Control).visible).is_false()
	# Refused: why, and the card stays in the hand.
	cue.pressed.emit()
	typed.text_submitted.emit("hi")
	assert_str((runner.find_child("PlantWritingProblem") as Label).text).contains("a few words")
	typed.text_submitted.emit("a night out drinking jinro")
	assert_str((runner.find_child("PlantWritingProblem") as Label).text).contains("real brands")
	assert_bool(scene._pd.played.has("cue_card")).is_false()
	assert_int(scene._stats.written_refused).is_equal(2)
	# Played: in the scene as a cue card, their conversation's topic for a while, and logged.
	typed.text_submitted.emit("«her first love»")
	assert_bool(box.visible).is_false()
	assert_bool(scene._pd.played.has("cue_card")).is_true()
	assert_str(_transcript(runner)).contains("[PD]").contains("«her first love»")
	# (their moment, or waiting behind a card still to come for them: it never wipes one out)
	assert_bool(([guest.plant_moment] + guest.plant_queue.map(func(e): return str(e["moment"]))).any(func(m): return str(m).contains("«her first love»"))).is_true()
	assert_bool(guest.pd_topic_lines > 0 or scene._chat_of(guest) != null).is_true()
	assert_str(str(scene._stats.written[-1]["text"])).is_equal("her first love")
	assert_int(int(scene._stats.captions.get("plant_cue_card", 0))).is_equal(1)
	assert_float(scene._clock).is_greater_equal(clock)
	# An interview cut: their next line, straight to camera, set apart.
	scene._pd.play("interview", "Who do you wish was here tonight?")
	assert_bool(guest.to_camera).is_true()
	await scene._say(guest, false, "Honestly? My grandmother.")
	assert_bool(guest.to_camera).is_false()
	# (Their next line, whichever it is: the night's own can get in before this one.)
	assert_str(_transcript(runner)).contains("● INTERVIEW").contains(", to camera: ")
	# Whoever a card's just happened to speaks before the owner does (night 27: she spoke in between, and was answered).
	var at: int = guest.line
	guest.line = 4
	guest.plant_moment = "Their phone has just rung."
	assert_bool(scene._their_turn_first(guest)).is_true()
	assert_int(guest.line).is_equal(5)
	assert_bool(scene._their_turn_first(guest)).is_false()  # (theirs already)
	guest.plant_moment = ""
	guest.line = at
	# A word from our sponsor: on their table, label out, and not on their bill.
	var bill: int = Orders.bill(guest.order)
	scene._pd.play("ppl")
	assert_object(guest.drinks_row.find_child("Sponsor", true, false)).is_not_null()
	assert_int(Orders.bill(guest.order)).is_equal(bill)
	assert_int(int(scene._stats.captions.get("plant_ppl", 0))).is_equal(1)
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


func test_the_pds_edit() -> void:
	Hooks.stay_minutes_override = 600
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 1)).is_true()
	var who := str(scene._guests[0].customer["name"])
	var reply := {"mood": "sad", "who": who, "caption": "LONG DAY", "flip_caption": "NAP TIME, THEN?", "roast_caption": "THE CONFIDENCE, THOUGH"}
	var spins := [{"mood": "sad", "caption": "LONG DAY"}, {"mood": "funny", "caption": "NAP TIME, THEN?"}, {"mood": "roast", "caption": "THE CONFIDENCE, THOUGH"}]
	var lines := [{"speaker": who, "text": "What a day."}]
	# Up on the desk: three spins, the AI's first; key 3 picks the roast.
	scene._pd.offer_edit(spins, reply, lines, [who], 0.0)
	assert_bool((runner.find_child("PdEdit") as Control).visible).is_true()
	assert_int(runner.find_child("PdEditSpins").get_child_count()).is_equal(3)
	assert_str((runner.find_child("Edit_1") as Button).text).contains("SAD").contains("LONG DAY")
	var three := InputEventKey.new()
	three.keycode = KEY_3
	three.pressed = true
	scene._unhandled_input(three)
	assert_bool((runner.find_child("PdEdit") as Control).visible).is_false()
	var aired: Array = scene._stats.events.filter(func(e): return str(e["kind"]) == "big_moment")
	assert_str(str(aired[-1]["mood"])).is_equal("roast")
	assert_str(str(aired[-1]["ai_mood"])).is_equal("sad")  # (for the diary: sincere, whatever aired)
	assert_str(str(aired[-1]["caption"])).is_equal("THE CONFIDENCE, THOUGH")
	assert_int(int(scene._stats.edits_made.get("sad→roast", 0))).is_equal(1)
	assert_int(int(scene._stats.edit_log[-1]["aired"])).is_equal(2)  # (logged: every spin offered, and which aired)
	assert_str(str(scene._stats.edit_log[-1]["spins"][2]["caption"])).is_equal("THE CONFIDENCE, THOUGH")
	# Left alone: the AI's own goes out when time's up.
	scene._pd.offer_edit(spins, reply, lines, [who], 0.0)
	assert_bool(await _wait_until(func(): return scene._pd.edit.is_empty(), 3000)).is_true()
	aired = scene._stats.events.filter(func(e): return str(e["kind"]) == "big_moment")
	assert_str(str(aired[-1]["mood"])).is_equal("sad")
	assert_bool(bool(aired[-1]["edited"])).is_false()
	assert_int(scene._stats.edits_offered).is_equal(2)
	assert_str(scene._stats.panel_text(0, 0)).contains("The edit: offered 2 · you picked a spin 1")
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


## Q, W, E and R play the soundboard's four from anywhere in the bar (29 Nov), counted as keys;
## with Ctrl held, or a key that isn't one of them, nothing.
func test_q_w_e_r_play_the_soundboard() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	for keycode in [KEY_E, KEY_T]:
		var press := InputEventKey.new()
		press.keycode = keycode
		press.pressed = true
		scene._unhandled_input(press)
	var held := InputEventKey.new()
	held.keycode = KEY_Q
	held.pressed = true
	held.ctrl_pressed = true
	scene._unhandled_input(held)
	var board: Dictionary = scene._soundboard.counts()
	assert_dict(board.get("sounds", {})).is_equal({str(SoundCues.SOUNDBOARD[2]): 1})
	assert_int(int(board.get("keys", 0))).is_equal(1)
	assert_str(scene._stats.panel_text(0, 0)).contains("by key 1")


## The desk's replay (bar/replays.gd, on the camera board since 8 Dec: bar/camera_board.gd): pressed, the recorder's
## last seconds on TV over the tent (frames made up: headless there's no screen to record), the
## night held while it plays (the clock stops), then on again; an event, the minute line's bump,
## counted and in the transcript; a minute's wait before the next.
func test_the_desks_replay_holds_the_night() -> void:
	Hooks.stay_minutes_override = 600
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 1)).is_true()
	var guest = scene._guests[0]
	var button: Button = scene.find_child("Vfx_replay", true, false)
	assert_object(button).is_not_null()
	assert_bool((scene.find_child("PdDesk", true, false) as Control).is_ancestor_of(button)).is_true()  # (on the desk, with the PD's other controls)
	assert_object(scene.find_child("PdReplay", true, false)).is_null()  # (not in the top bar any more)
	for k in 96:
		var image := Image.create(624, 127, false, Image.FORMAT_RGB8)
		image.fill(Color(k / 96.0, 0.3, 0.3))
		scene._recorder.keep(image, 50.0 + k / 24.0)
	button.pressed.emit()
	var screen: Control = scene.find_child("ReplayScreen", true, false)
	assert_object(screen).is_not_null()
	screen.time_scale = 1.0  # (at its own pace while it's checked: a frame drawn on GitHub's runs can outlast the tests' quick one)
	assert_bool(scene._night.held).is_true()
	var stay_then: float = guest.stay_left
	await get_tree().process_frame
	await get_tree().process_frame
	assert_float(guest.stay_left).is_equal(stay_then)  # (held: their stay isn't running down)
	screen.end(false)
	assert_bool(await _wait_until(func(): return not is_instance_valid(screen))).is_true()
	assert_bool(scene._night.held).is_false()
	assert_bool(await _wait_until(func(): return guest.stay_left < stay_then)).is_true()  # (and on again)
	assert_int(int(scene._stats.replays["desk"])).is_equal(1)
	assert_int(scene._events.of_kind("replay").size()).is_equal(1)
	assert_bool(scene._minutes.bumps.any(func(b): return str(b.get("kind", "")) == "replay")).is_true()
	assert_str(_transcript(runner)).contains("다시 보기:")
	assert_str(scene._stats.panel_text(0, 0)).contains("Replays: 1")


func test_more_of_the_pds_plant_cards() -> void:
	Hooks.cat_wanders = false  # (the cat coming and going makes lines be asked for again, as in the other chat tests)
	Hooks.stay_minutes_override = 600
	Hooks.company_override = "chatty"
	Hooks.chat_chance_override = 1.0
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 3)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 3 and scene._guests.any(func(g): return scene._chat_partner(g) != null))).override_failure_message("nobody got chatting").is_true()
	scene._pd.hand = ["round_on", "small_world", "power_goes"]
	scene._update_desk()
	# Aimed with the camera: the hover says who.
	var buyer = scene._guests[0]
	_click_person(scene, buyer)
	assert_str((runner.find_child("Plant_round_on") as Button).tooltip_text).contains(str(buyer.customer["name"])).contains("the camera's on them")
	# A round on them: a bottle on their bill and their table, and everyone else told.
	var bill_before: Array = buyer.order.duplicate()
	scene._pd.press("round_on")
	assert_int(buyer.order.size()).is_equal(bill_before.size() + 1)
	assert_str(str(buyer.order[-1])).is_equal("soju")
	assert_str(buyer.plant_card).is_equal("round_on")
	for other in scene._guests:
		if other != buyer:
			assert_str(other.plant_moment).contains(Names.given_name(str(buyer.customer["name"])))
	assert_int(int(scene._stats.captions.get("plant_round_on", 0))).is_equal(1)
	# It lingers a line (a round's a smaller thing than the ex walking past), in their chat if they're in one.
	var lingering = scene._chat_of(buyer) if scene._chat_of(buyer) != null else buyer
	var state := "in a chat: %s, card: %s, lines: %d, waiting: %s" % [scene._chat_of(buyer) != null, lingering.pd_topic_card, lingering.pd_topic_lines, lingering.pd_topic_queue]  # (26 Nov: failed once in three runs, with the lines right and no topic)
	assert_int(lingering.pd_topic_lines).override_failure_message(state).is_equal(Plants.lingers("round_on"))
	assert_str(lingering.pd_topic).override_failure_message(state).contains("still on their minds")
	# Someone with it on their mind who starts a chat brings it with them (and it's the chat's now).
	var fresh = CounterChats.Chat.new()
	var mindful = scene._guests.filter(func(g): return g != buyer)[0]
	mindful.pd_topic = "the ex"
	mindful.pd_topic_lines = 2
	scene._bring_into_chat(fresh, [mindful])
	assert_str(fresh.pd_topic).is_equal("the ex")
	assert_int(fresh.pd_topic_lines).is_equal(2)
	assert_int(mindful.pd_topic_lines).is_equal(0)
	# In a chat, whoever a card's just happened to speaks next, even if they spoke last.
	var talking = CounterChats.Chat.new()
	var other = scene._guests.filter(func(g): return g != mindful)[0]
	talking.people = [mindful, other]
	talking.last_speaker = str(mindful.customer["name"])
	var voices := [str(mindful.customer["name"]), str(other.customer["name"])]
	var kept := [mindful.plant_moment, other.plant_moment]  # (put back after: the round's moments)
	mindful.plant_moment = ""
	other.plant_moment = ""
	assert_str(scene._chat_speaker(talking, voices, false)).is_equal(str(other.customer["name"]))  # (not whoever spoke last)
	mindful.plant_moment = "Their phone's just buzzed: a text from their sister."
	assert_str(scene._chat_speaker(talking, voices, false)).is_equal(str(mindful.customer["name"]))
	mindful.plant_moment = kept[0]
	other.plant_moment = kept[1]
	# Something's just happened to them: the owner turns to them sooner, and a chat of theirs carries on.
	var waiting = scene._guests.filter(func(g): return g != buyer)[0]
	assert_int(scene._neediness(waiting)).is_equal(waiting.attended - scene.PLANT_PULL - (3 if waiting.company == "owner" else 0))

	# Small world: two chatting, both told (not a chat about to break up).
	scene._camera_off("pd")
	var partner = scene._chat_partner(scene._pd.target("small_world")[0])
	var stays: float = partner.stay_left
	partner.stay_left = 5.0
	assert_bool(scene._pair_ok(partner)).is_false()
	partner.stay_left = stays
	var pair: Array = scene._pd.target("small_world")
	assert_int(pair.size()).is_equal(2)
	scene._pd.press("small_world")
	# (their moment now, or waiting behind the round's if that's still to come: it never wipes one out)
	var small_world := _moment_for(pair[0], "small_world")
	assert_str(small_world).contains(Names.given_name(str(pair[1].customer["name"])))
	assert_str(_moment_for(pair[1], "small_world")).is_not_empty()
	assert_bool(Plants.CARDS["small_world"]["variants"].any(func(v): return small_world.contains(v))).is_true()  # (what it is, this time)
	# The tent's lights go out: out for a few lines (28 Nov), then back.
	scene._pd.press("power_goes")
	assert_bool(scene._lights_lines > 0 or scene._lights_out > 0.0).is_true()
	# The whole tent's: the owner's next line reacts too, and it stays on everyone's minds a while.
	# (now, or waiting behind a card still to come: it never wipes one out)
	var owners: Array = [scene._night.owner_plant_card] + scene._night.owner_plant_queue.map(func(e): return str(e["card"]))
	assert_array(owners).contains(["power_goes"])
	for chat in scene._chats:
		var steers: Array = [{"card": chat.pd_topic_card, "topic": chat.pd_topic, "lines": chat.pd_topic_lines}] + chat.pd_topic_queue
		var power: Array = steers.filter(func(e): return str(e["card"]) == "power_goes")
		assert_int(power.size()).is_equal(1)
		assert_str(str(power[0]["topic"])).contains("still on their minds")
		assert_int(int(power[0]["lines"])).is_equal(Plants.lingers("power_goes"))
	assert_bool(await _wait_until(func(): return scene._lights_out <= 0.0, 5000)).is_true()
	assert_str(_transcript(runner)).contains("The tent's lights go out")
	assert_int(int(scene._stats.event_counts.get("plant_played", 0))).is_equal(3)
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


func test_last_times_cliffhanger_comes_true() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	scene._cliffhanger = {"kind": "comes_back", "who": ["Kim Jin-seok"], "teaser": "Will Jin-seok come back?", "answered": false}
	var flashes: int = scene._captions_part.red_flashes
	scene._on_tv.watch_cliffhanger("sat_down", {"name": "Lee Ha-na"}, null, Vector2.ZERO)
	assert_bool(scene._cliffhanger["answered"]).is_false()  # (someone else)
	scene._on_tv.watch_cliffhanger("sat_down", {"name": "Kim Jin-seok"}, null, Vector2.ZERO)
	assert_bool(scene._cliffhanger["answered"]).is_true()
	assert_str(_transcript(runner)).contains("Last time's cliffhanger, answered: \"Will Jin-seok come back?\"")
	assert_int(int(scene._stats.captions.get("cliffhanger", 0))).is_equal(1)
	assert_int(scene._captions_part.red_flashes).is_equal(flashes + 1)  # the red light
	scene._on_tv.watch_cliffhanger("sat_down", {"name": "Kim Jin-seok"}, null, Vector2.ZERO)
	assert_int(int(scene._stats.captions.get("cliffhanger", 0))).is_equal(1)  # (once)
	assert_str(scene._diary_facts()["cliffhanger"]["teaser"]).is_equal("Will Jin-seok come back?")


func test_the_street_finished_and_tonights_date() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	var lights = scene._street_lights
	assert_int(lights.lamps.size()).is_equal(StreetLights.LAMP_XS.size())  # the lamps under the overpass...
	assert_object(scene._street_art.sky.find_child("Cables", false, false)).is_not_null()  # ...the cables...
	assert_int(PixelLight.lamps.size()).is_equal(StreetLights.LAMP_XS.size() + 1)  # (lighting the street: the lamps and the neon)
	assert_float(lights.moon_phase).is_equal_approx(StreetLights.phase(318), 0.001)  # ...the moon, in tonight's phase
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()
	assert_int(int(scene._stats.art["street"]["lamps"])).is_equal(StreetLights.LAMP_XS.size())  # (in the night's stats)
	assert_object(runner.find_child("Skyline", true, false)).is_null()  # (the old city drawn in code: retired)
	# Tonight's date, in the season (the tests' calendar starts on 15 November).
	assert_str(str(scene._night_date["text"])).is_equal("15 November")
	assert_str((runner.find_child("MomentLabel", true, false) as Label).text).contains("15 Nov")
	assert_str(_transcript(runner)).contains("15 November, 6:00pm")
	assert_bool(Seasons.options(318).map(func(option): return option["text"]).has(scene._night_weather)).is_true()
	assert_str(str(Game.bar["last_weather"])).is_equal(scene._night_weather)
	assert_int(int(Game.bar["first_date"])).is_equal(318)


func test_a_regular_already_here_doesnt_come_in_twice() -> void:
	Hooks.stay_minutes_override = 600
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 1)).is_true()
	scene._guests[0].customer["regular_id"] = "ho-jin"  # (19 Nov: a PD's call brought him in, then his usual hour came)
	assert_bool(scene._regular_in("ho-jin")).is_true()
	assert_bool(scene._regulars_away().any(func(r): return str(r["id"]) == "ho-jin")).is_false()
	# Nor someone who's been and gone tonight (19 Nov: the PD rang him back two hours after he'd paid).
	var gone := {"id": "gone-tonight", "name": "Lee Ji-hoon", "pull": 0.5}
	Game.bar["regulars"] = Game.bar.get("regulars", []) + [gone]
	assert_bool(scene._regulars_away().any(func(r): return str(r["id"]) == "gone-tonight")).is_true()
	scene._names_tonight.append("Lee Ji-hoon")
	assert_bool(scene._regulars_away().any(func(r): return str(r["id"]) == "gone-tonight")).is_false()
	Game.bar["regulars"].erase(gone)
	scene._regulars_due = [{"time": scene._clock, "id": "ho-jin"}]
	Hooks.run_clock = true
	await get_tree().process_frame
	await get_tree().process_frame
	Hooks.run_clock = false
	assert_array(scene._regulars_due).is_empty()
	assert_bool(scene._waiting_who.has("ho-jin")).is_false()  # not coming in again
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


func test_customers_raise_their_glasses_and_eat() -> void:
	Hooks.cat_wanders = false
	Hooks.stay_minutes_override = 600
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return not scene._guests.is_empty() and not scene._guests[0].walk.is_running())).is_true()
	var guest = scene._guests[0]
	guest.served = ["soju", "tteokbokki"]
	guest.next_gesture = 0.01
	assert_bool(await _wait_until(func(): return scene._stats.gestures.size() > 0)).override_failure_message("nobody raised a glass or ate").is_true()
	assert_float(guest.next_gesture).is_between(0.0, scene.GESTURE_SECONDS.y)  # (and again, in a while)
	assert_int(int(scene._stats.gestures.get("wave", 0))).is_greater(0)  # the owner waved them in...
	assert_bool(await _wait_until(func(): return int(scene._stats.gestures.get("pour", 0)) > 0)).override_failure_message("the owner never poured").is_true()  # ...and pours
	scene._kitchen_part.put_on(guest, ["tteokbokki"], scene._clock)  # something on the stove: a stir now and then
	scene._owner_node.position.x = scene.OWNER_HOME_X
	scene._next_stir = 0.0
	scene._stir(0.1)
	assert_int(int(scene._stats.gestures.get("cook", 0))).is_greater(0)
	assert_str(scene._stats.panel_text(0, 0)).contains("glasses raised")
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


func test_the_pixels_are_lit_by_the_hour() -> void:
	Hooks.cat_wanders = false
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 1)
	assert_int(PixelLight.count_lit(scene)).is_greater(3)  # the tent's pieces, the bulbs, the owner...
	assert_object(scene._owner_node.find_child("Front", true, false).material).is_same(PixelLight.material("people"))
	assert_float(PixelLight.ambient_steps).is_equal_approx(PixelLight.ambient(scene._clock, scene._weather_kind), 0.001)
	assert_array(PixelLight.bulbs.map(func(b): return Vector2(b.x, b.y))).is_equal(scene._tent_view.bulb_spots())
	assert_that(PixelLight.material("tent").get_shader_parameter("to_stage_offset")).is_equal(-scene._stage.global_position)
	@warning_ignore("integer_division")  # (whole numbers meant)
	assert_int(scene._light_hour).is_equal(int(scene._clock) / 60)  # (logged on the hour)
	assert_bool(scene._stats.art.has("pools")).is_true()  # how much brighter under a bulb than at the counter's end, in the stats
	assert_float(float(scene._stats.art["pools"])).is_greater_equal(0.0)  # (none at dusk, or in fog: the night's still as drawn all along the counter)
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()
	assert_int(int(scene._stats.art["lit"])).is_greater(3)  # (in the night's stats)
	assert_int(int(scene._stats.art["pixel_words"])).is_between(3, 4)  # the sign's two lines and the neon in the pixel font (the CLOSED board too, once it's out)...
	assert_int(PixelFont.count_in(scene._owner_node.get_node("Tag"))).is_equal(0)  # ...the name tags in the ordinary font


func test_the_cat_wanders_by_itself() -> void:
	# (The clock held: the cat's time runs on anyway, and with it running a customer can turn up
	# before the bar's seen to be open, and the whole night be over before the cat's watched.)
	var runner := await _open_bar()
	var scene = runner.scene()
	scene._cat_next = 2.0  # (soon: on a slow machine, half an hour of game time can take a while)
	var moved: bool = await _wait_until(func(): return scene._cat_spot != "stove")
	assert_bool(moved).override_failure_message("the cat never moved").is_true()


func test_the_cat_faces_the_way_its_going() -> void:
	Hooks.cat_wanders = false
	var runner := await _open_bar()
	var scene = runner.scene()
	var cat := runner.find_child("Cat") as Control
	scene._move_cat("counter")  # from the stove (left) to the far end of the counter (right)
	assert_float(cat.scale.x).is_equal(1.0)
	# Let it get there (waited for, not timed: GitHub's machines are slower than ours).
	assert_bool(await _wait_until(func(): return not scene._tent_cat.tween.is_running(), 5000)).override_failure_message("the cat never got to the counter").is_true()
	scene._move_cat("stove")  # and back to the left
	assert_float(cat.scale.x).is_equal(-1.0)


func test_a_prowling_cat_keeps_moving() -> void:
	Hooks.cat_wanders = false
	var runner := await _open_bar()
	var scene = runner.scene()
	var cat := runner.find_child("Cat") as Control
	scene._move_cat("stools")
	await get_tree().create_timer(0.1).timeout  # (on its way, if not there yet: either way it's moving)
	var first_x := cat.position.x
	assert_bool(await _wait_until(func(): return absf(cat.position.x - first_x) > 5.0, 5000)).override_failure_message("the cat just sat there").is_true()
	assert_float(cat.position.y).is_equal(348.0)  # along the floor
	# Off somewhere else: the prowling stops.
	scene._move_cat("stove")
	assert_bool(await _wait_until(func(): return not scene._tent_cat.tween.is_running(), 5000)).override_failure_message("the cat never got to the stove").is_true()
	var at_stove := cat.position
	await get_tree().create_timer(0.2).timeout
	assert_vector(cat.position).is_equal(at_stove)


# --- How conversations flow -----------------------------------------------------------------

func test_the_owners_chat_turns_to_a_topic() -> void:
	Hooks.stay_minutes_override = 600
	Hooks.chat_chance_override = 0.0
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return not scene._guests.is_empty() and scene._guests[0].topic != "")).is_true()
	assert_bool(Talk.OWNER_TOPICS.has(scene._guests[0].topic)).is_true()
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


func test_a_line_written_before_a_dish_arrived_is_asked_for_again() -> void:
	Hooks.stay_minutes_override = 600
	Hooks.chat_chance_override = 0.0
	var order := {"items": ["beer", "tteokbokki"], "line": "A beer and the tteokbokki, please."}
	CannedAi.scripted = [ANY_OWNER, A_BAR_NAME, A_CAT_NAME, A_LOOK, A_NAME, A_CUSTOMER, order]
	var runner := await _open_bar()
	var scene = runner.scene()
	Ai.canned_think_seconds = 0.3  # the tteokbokki's ready while the owner's first line is being written
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return scene._stats.stale_redone >= 1)).override_failure_message("no out-of-date line was redone").is_true()
	Ai.canned_think_seconds = 0.0
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


func test_nobody_speaks_twice_running_as_they_leave() -> void:
	Hooks.stay_minutes_override = 600
	Hooks.chat_chance_override = 0.0
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 1)
	# A proper hello ends with the customer's reply: they've had the last word.
	assert_bool(await _wait_until(func(): return not scene._guests.is_empty() and scene._guests[0].line >= 2)).is_true()
	var guest = scene._guests[0]
	guest.stay_left = 0.0
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()
	var speakers: Array = guest.transcript.filter(func(e): return e.has("text")).map(func(e): return str(e["speaker"]))
	for i in range(1, speakers.size()):
		assert_bool(speakers[i] == speakers[i - 1] and speakers[i] == str(guest.customer["name"])).override_failure_message("the customer spoke twice running: %s" % str(speakers)).is_false()


func test_nobody_starts_a_chat_just_before_leaving() -> void:
	Hooks.stay_minutes_override = 600
	Hooks.company_override = "chatty"
	Hooks.chat_chance_override = 0.0  # no chat while they settle in
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 2)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 2 and scene._guests.all(func(g): return not g.order.is_empty()))).is_true()
	assert_bool(scene._chat_possible()).is_true()  # two chatty, settled-in customers could chat...
	for guest in scene._guests:
		guest.stay_left = Visit.CHAT_MIN_STAY_LEFT - 1.0
	assert_bool(scene._chat_possible()).is_false()  # ...but not with minutes to go
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


func test_someone_leaving_a_chat_says_goodbye_to_their_partner() -> void:
	Hooks.stay_minutes_override = 600
	Hooks.company_override = "chatty"
	Hooks.chat_chance_override = 1.0
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 2)
	assert_bool(await _wait_until(func(): return scene._stats.chat_lines >= 2 and not scene._chats.is_empty())).is_true()
	var leaving = scene._guests[0]
	var staying = scene._guests[1]
	leaving.stay_left = 0.0
	var told: bool = await _wait_until(func(): return staying.transcript.any(func(e): return e.has("action") and str(e["action"]).contains("who they were chatting with, says goodbye")))  # by name only if it was said
	assert_bool(told).override_failure_message("their chat partner never heard them go").is_true()
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


func test_a_chat_gets_a_few_lines_before_anything_cuts_in() -> void:
	Hooks.stay_minutes_override = 600
	Hooks.company_override = "chatty"
	Hooks.chat_chance_override = 1.0
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 2)
	assert_bool(await _wait_until(func(): return scene._stats.chats_started >= 1)).is_true()
	_crowd(scene, 1)  # someone new turns up mid-chat: greeting them is urgent...
	assert_bool(await _wait_until(func(): return scene._guests.size() == 3)).is_true()
	assert_int(scene._stats.chat_lines).is_greater_equal(Visit.CHAT_LINES_BEFORE_INTERRUPTING)  # ...but the chat had its say first
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


func test_time_doesnt_race_while_the_first_customer_is_being_greeted() -> void:
	Hooks.stay_minutes_override = 600
	Ai.canned_think_seconds = 0.2  # inventing them takes a while
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 1)
	# While they're being invented they're off the queue but not yet on a stool: still someone in.
	assert_bool(await _wait_until(func(): return scene._greeting)).is_true()
	assert_int(scene._people_in()).is_equal(1)
	Ai.canned_think_seconds = 0.0
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()
	assert_bool(scene._greeting).is_false()


func test_waiting_for_the_owner_and_for_drinks_are_counted_separately() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	await _run_one_visit(runner)
	assert_int(scene._stats.greet_waits.size()).is_equal(1)
	assert_int(scene._stats.serve_waits.size()).is_equal(1)
	assert_float(float(scene._stats.serve_waits[0])).is_greater_equal(float(scene._stats.greet_waits[0]))
	var panel := runner.find_child("StatsText") as RichTextLabel
	scene._stats_view.show_section("ALL")  # (everything at once)
	assert_bool(await _wait_until(func(): return panel.get_parsed_text().contains("Wait for first drinks") and panel.get_parsed_text().contains("HIGHLIGHTS"), 3000)).is_true()


func test_a_new_bars_cat_is_a_she_or_a_he_with_its_own_name() -> void:
	# Another bar (not called Golmok Pocha, like the new one, or they'd share an id).
	var other := SaveStore.new_bar("Sarang Pocha", "Love Tent", ANY_OWNER)
	other["cat"] = {"name": "Dubu", "coat": "black", "personality": "lazy", "sex": "she"}
	SaveStore.save_bar(other)
	CannedAi.scripted = [ANY_OWNER, A_BAR_NAME, A_CAT_NAME]  # the AI suggests Dubu: taken
	await _open_bar()
	var cat: Dictionary = Game.bar["cat"]
	assert_bool(cat["sex"] in CatRules.CAT_SEXES).is_true()
	assert_str(str(cat["name"])).is_not_equal("Dubu")


func test_customers_are_women_and_men_about_equally() -> void:
	var genders := {}
	for i in 200:
		var g: String = People.game_gender(randf())
		genders[g] = int(genders.get(g, 0)) + 1
	assert_int(int(genders.get("woman", 0))).is_between(70, 130)
	assert_int(int(genders.get("man", 0))).is_between(70, 130)


func test_tonights_jobs_and_looks_are_remembered() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	await _run_one_visit(runner)
	assert_int(scene._jobs_tonight.size()).is_equal(1)
	assert_int(scene._looks_tonight.size()).is_equal(1)


# --- How the tent and the night look --------------------------------------------------------

func test_a_new_bar_gets_its_own_look() -> void:
	CannedAi.scripted = [ANY_OWNER, A_BAR_NAME, A_CAT_NAME, A_LOOK]
	var runner := await _open_bar()
	var look: Dictionary = SaveStore.load_bar(str(Game.bar["id"]))["look"]  # saved with the bar
	assert_str(str(look["tarp"])).is_equal("blue")
	assert_str((runner.find_child("SignHangul") as Label).text).is_equal("골목 포차")
	assert_str((runner.find_child("SignEnglish") as Label).text).is_equal("GOLMOK POCHA")
	assert_bool((runner.find_child("Sign") as Control).visible).is_true()
	assert_bool((runner.find_child("Tarp") as Polygon2D).color.is_equal_approx(Color(BarLook.BAR_TARPS["blue"][0]))).is_true()
	assert_int(runner.find_child("DecorCounter").get_child_count()).is_greater(0)  # the radio
	assert_int(runner.find_child("DecorRoof").get_child_count()).is_greater(0)  # the lanterns


func test_rain_falls_when_its_raining() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	scene._show_weather("rain")
	assert_object(runner.find_child("Rain", true, false)).is_not_null()
	assert_object(runner.find_child("Drips", true, false)).is_not_null()  # heavy rain drips off the tarp
	scene._show_weather("snow")
	await get_tree().process_frame
	assert_object(runner.find_child("Snow", true, false)).is_not_null()
	assert_bool(is_instance_valid(runner.find_child("Rain", true, false))).is_false()  # the rain's stopped
	scene._show_weather("fog")
	await get_tree().process_frame
	assert_object(runner.find_child("Fog0", true, false)).is_not_null()


func test_the_sky_darkens_as_the_night_goes_on() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	var sky := runner.find_child("Sky") as ColorRect
	scene._clock = 18 * 60.0
	await get_tree().process_frame
	var dusk := sky.color.get_luminance()
	scene._clock = 24 * 60.0
	await get_tree().process_frame
	assert_float(sky.color.get_luminance()).is_less(dusk)


func test_the_tent_cover_has_the_chosen_shape() -> void:
	CannedAi.scripted = [ANY_OWNER, A_BAR_NAME, A_CAT_NAME, A_LOOK]  # peaked
	var runner := await _open_bar()
	var scene = runner.scene()
	var tarp := runner.find_child("Tarp") as Polygon2D
	assert_int(tarp.polygon.size()).is_equal(5)  # a peak, not the classic four corners
	var top := 999.0
	for point in tarp.polygon:
		top = minf(top, point.y)
	assert_float(top).is_less(40.0)  # higher in the middle than the classic tarp
	var art := runner.find_child("TarpArt") as Control  # ...and drawn in pixel art: this colour, this shape
	var cover := art.get_child(0) as TextureRect
	assert_str(cover.texture.resource_path).ends_with("/tarps/%s_peaked.png" % Game.bar["look"]["tarp"])
	assert_int(cover.texture_filter).is_equal(CanvasItem.TEXTURE_FILTER_NEAREST)
	assert_vector(cover.size).is_equal(cover.texture.get_size() * 3)  # (a pixel of it, 3 on screen: the street's grid)
	assert_vector(cover.position).is_equal(Vector2.ZERO)
	var counter := runner.find_child("Art_tent_counter", true, false) as TextureRect  # the counter and stools too
	assert_vector(counter.position).is_equal(Visit.COUNTER_ART_AT)
	var stools: Array = scene._stage.get_children().filter(func(node): return str(node.name).contains("Art_tent_stool"))
	assert_int(stools.size()).is_equal(NightRules.SEATS)
	for stool in stools:
		assert_int(int(stool.position.x) % 3).is_equal(0)  # (on the grid's lines, as the counter)
	for shape in BarLook.TENT_SHAPES:
		assert_int(scene._tent_view.tent_shape(shape).size()).is_greater_equal(4)


func test_stripes_are_cut_to_the_shape() -> void:
	var look := A_LOOK.duplicate()
	look["tarp"] = "red_stripes"
	look["shape"] = "rounded"
	CannedAi.scripted = [ANY_OWNER, A_BAR_NAME, A_CAT_NAME, look]
	var runner := await _open_bar()
	assert_int(runner.find_child("TarpStripes").get_child_count()).is_greater(0)


func test_people_walk_past_without_coming_in() -> void:
	Hooks.strollers = true  # (off in tests unless they're what's tested: Hooks.for_tests)
	var runner := await _open_bar()
	var scene = runner.scene()
	Hooks.run_clock = true  # (once open: running before, a customer could keep the bar from being seen open)
	assert_bool(await _wait_until(func(): return scene._street.strollers >= 3)).override_failure_message("nobody walked past").is_true()
	var walker := runner.find_child("Stroller1", true, false) as Control
	if walker != null:
		assert_float(walker.position.y).is_greater(Visit.CUSTOMER_Y)  # on the pavement, nearer than the stools
	assert_int(scene._stats.arrived).is_less(scene._street.strollers)  # most just walk on by


func test_no_template_tent_while_the_ai_thinks() -> void:
	Ai.canned_think_seconds = 0.3
	var runner := scene_runner(SCENE)
	var art := runner.find_child("TarpArt") as Control  # (the cover in pixel art: art/tarps)
	assert_bool(art.visible).is_false()
	assert_bool(await _wait_until(func(): return art.visible and art.get_child_count() == 1)).override_failure_message("the tent never went up").is_true()
	assert_bool((runner.find_child("Tarp") as Polygon2D).visible).is_false()  # (the shape it stands in for, left out)


func test_a_new_bar_chooses_from_a_few_colours_and_shapes() -> void:
	Hooks.offer_every_look = false
	var runner := await _open_bar()
	var scene = runner.scene()
	var offer: Dictionary = scene._look_offer
	assert_int(offer["tarp"].size()).is_equal(BarLook.OFFERED_TARPS)
	assert_array(offer["tarp"]).contains([Game.bar["look"]["tarp"]])
	assert_array(offer["shape"]).contains([Game.bar["look"]["shape"]])


func test_a_loading_screen_covers_a_new_bar_being_set_up() -> void:
	Ai.canned_think_seconds = 0.3
	var runner := scene_runner(SCENE)
	var loading := runner.find_child("Loading") as Control
	assert_bool(loading.visible).is_true()
	assert_bool(await _wait_until(func(): return not loading.visible)).override_failure_message("the loading screen never went").is_true()
	assert_bool((runner.find_child("TarpArt") as Control).visible).is_true()
	assert_bool(loading.is_placeholder()).override_failure_message("the loading screen's tent became the bar's").is_false()
	assert_str((loading.find_child("SignHangul", true, false) as Label).text).is_equal(str(Game.bar["look"]["hangul"]))
	assert_str(str(runner.scene()._stats.story.get("loading_tent", runner.scene()._before_night.get("loading_tent", "")))).is_equal("placeholder, then the bar's")
	# Each step of making it is timed, in order, for the stats ("Making the bar:") and the notes.
	assert_bool(await _wait_until(func(): return runner.scene()._stats != null and runner.scene()._stats.story.has("opening_steps"))).override_failure_message("the steps of making the bar weren't timed").is_true()
	var steps: Dictionary = runner.scene()._stats.story["opening_steps"]
	assert_array(steps.keys().slice(0, 4)).is_equal(["owner", "sign", "cat", "tarp"])
	assert_array(steps.keys()).contains(["faces", "waiting on the PD", "channel"])
	assert_float(float(steps["owner"])).is_greater(0.0)  # (the canned AI takes a moment to think)
	# Each thing made revealed on the cast board as it's done (ui/cast_board.gd), counted.
	var board := loading.find_child("CastBoard", true, false)
	assert_object(board).override_failure_message("no cast board on a new bar's loading screen").is_not_null()
	assert_str(str(board.cards[0].get("name", ""))).is_equal(str(Game.bar["owner"]["name"]))
	assert_str(str(board.cards[1].get("big", ""))).is_equal(str(Game.bar["look"]["hangul"]))  # (the sign, as the tarp's done)
	assert_int(int(runner.scene()._stats.story.get("cast_board", {}).get("revealed", 0))).is_greater_equal(1)  # (each held 3 seconds: the rest still queued as the bar opens)


func test_passers_by_carry_umbrellas_in_the_rain() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	scene._weather_kind = "rain"
	scene._street.stroll(Looks.rain_gear("rain", 0.9, 0.5, 0.5), 1)
	var walker := runner.find_child("Stroller%d" % scene._street.strollers, true, false) as Control
	var umbrella := walker.find_child("Umbrella", true, false) as Node2D
	assert_object(umbrella).is_not_null()
	assert_object(umbrella.find_child("Canopy", true, false)).is_not_null()
	assert_bool(walker.has_meta("running")).is_false()
	# Now and then someone has none, and runs for it, something held over their head.
	scene._street.stroll({"umbrella": false}, 1)
	var runner_by := runner.find_child("Stroller%d" % scene._street.strollers, true, false) as Control
	assert_object(runner_by.find_child("Umbrella", true, false)).is_null()
	assert_object(runner_by.find_child("OverHead", true, false)).is_not_null()
	assert_bool(runner_by.get_meta("running", false)).is_true()
	# A clear night: nothing.
	scene._weather_kind = "clear"
	scene._street.stroll({}, 1)
	var dry := runner.find_child("Stroller%d" % scene._street.strollers, true, false) as Control
	assert_object(dry.find_child("Umbrella", true, false)).is_null()
	assert_object(dry.find_child("OverHead", true, false)).is_null()


func test_people_in_the_street_walk_together_and_look_at_phones() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	scene._weather_kind = "clear"
	var strollers_before: int = scene._street.strollers
	scene._street.stroll({}, 3)
	assert_int(scene._street.strollers - strollers_before).is_equal(3)
	var group: Array = []
	for i in range(strollers_before + 1, strollers_before + 4):
		group.append(runner.find_child("Stroller%d" % i, true, false) as Control)
	# Together: one after another, the same way, the same pace, a little apart.
	for i in [1, 2]:
		assert_float(absf(group[i].position.x - group[0].position.x)).is_equal_approx(62.0 * i, 0.5)
	# Phones: a person on one has a lit screen in front of them.
	var person: Control = scene._people_view.new_person(scene._stage, Vector2(0, Visit.STROLL_Y), Color.WHITE)
	scene._people_view.add_phone(person)
	assert_object(person.find_child("Phone", true, false)).is_not_null()
	assert_object(person.find_child("Screen", true, false)).is_not_null()
	assert_bool(person.get_meta("on_phone", false)).is_true()
	# A pair sharing an umbrella in the rain: one umbrella between them, held out over the other.
	scene._weather_kind = "rain"
	var shared := false
	for attempt in 40:
		strollers_before = scene._street.strollers
		scene._street.stroll({}, 2)
		var first := runner.find_child("Stroller%d" % (strollers_before + 1), true, false) as Control
		var second := runner.find_child("Stroller%d" % (strollers_before + 2), true, false) as Control
		if second.find_child("Umbrella", true, false) == null:
			var umbrella := first.find_child("Umbrella", true, false) as Node2D
			assert_object(umbrella).is_not_null()
			assert_float(absf(umbrella.position.x - PeopleView.UMBRELLA_HAND.x)).is_greater(10.0)
			shared = true
			break
		# Not sharing: both have their own (nobody in a group runs off and leaves the other).
		assert_bool(scene._people_view.is_running(first) or scene._people_view.is_running(second)).is_false()
	assert_bool(shared).override_failure_message("no pair ever shared an umbrella").is_true()


func test_customers_come_in_under_umbrellas_and_put_them_down() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	scene._weather_kind = "rain"
	Hooks.rain_gear = {"umbrella": true, "shape": "wide", "size": 1.05, "tilt": 0.05}
	scene._arrive(scene._clock)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 1)).is_true()
	var guest = scene._guests[0]
	assert_dict(guest.rain_gear).is_equal(Hooks.rain_gear)  # kept, to go back out with
	# Sat down: the umbrella's down.
	assert_bool(await _wait_until(func(): return not guest.walk.is_running())).is_true()
	assert_object(guest.node.find_child("Umbrella", true, false)).is_null()
	# The helpers, step by step: up in the street, down under the tarp.
	var person: Control = scene._people_view.new_person(scene._stage, Vector2(0, Visit.CUSTOMER_Y), Color.WHITE)
	scene._street.gear_up(person, Hooks.rain_gear, true)
	var umbrella := person.find_child("Umbrella", true, false) as Node2D
	assert_object(umbrella).is_not_null()
	assert_str(str(umbrella.get_meta("shape"))).is_equal("wide")
	scene._people_view.gear_down(person)
	assert_object(person.find_child("Umbrella", true, false)).is_null()
	# Running for it: the bobbing and leaning stop once they're in.
	scene._street.gear_up(person, {"umbrella": false}, true)
	assert_bool(scene._people_view.is_running(person)).is_true()
	assert_float(scene._people_view.leaning(person)).is_not_equal(0.0)
	assert_float(person.rotation).is_not_equal(0.0)  # (drawn in shapes, they tilt; in pixel art they lean: test_a_couple_of_bottles_and_they_sway)
	scene._people_view.gear_down(person)
	assert_bool(scene._people_view.is_running(person)).is_false()
	assert_float(scene._people_view.leaning(person)).is_equal(0.0)
	assert_float(person.rotation).is_equal(0.0)
	assert_float(person.position.y).is_equal(Visit.CUSTOMER_Y)
	assert_object(person.find_child("OverHead", true, false)).is_null()
	# A dry night: nobody needs anything.
	scene._weather_kind = "clear"
	assert_dict(scene._street.pick_rain_gear()).is_empty()


func test_the_weather_lands_on_umbrellas() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	var gear := {"umbrella": true, "shape": "dome", "size": 1.0, "tilt": 0.0}
	# Snow builds up on top, and gets shaken off under the tarp.
	scene._weather_kind = "snow"
	var snowy: Control = scene._people_view.new_person(scene._stage, Vector2(0, Visit.CUSTOMER_Y), Color.WHITE)
	scene._street.gear_up(snowy, gear, true)
	assert_object(snowy.find_child("SnowCap", true, false)).is_not_null()
	assert_object(snowy.find_child("Drip", true, false)).is_null()
	scene._people_view.gear_down(snowy)
	assert_object(snowy.find_child("ShakenOff", true, false)).is_not_null()
	# Rain runs off the rim.
	scene._weather_kind = "rain"
	var wet: Control = scene._people_view.new_person(scene._stage, Vector2(0, Visit.CUSTOMER_Y), Color.WHITE)
	scene._street.gear_up(wet, gear, true)
	assert_object(wet.find_child("Drip", true, false)).is_not_null()
	assert_object(wet.find_child("SnowCap", true, false)).is_null()
	# A clear night: nothing lands on it.
	scene._weather_kind = "clear"
	var dry: Control = scene._people_view.new_person(scene._stage, Vector2(0, Visit.CUSTOMER_Y), Color.WHITE)
	scene._street.gear_up(dry, gear, true)
	assert_object(dry.find_child("Drip", true, false)).is_null()
	assert_object(dry.find_child("SnowCap", true, false)).is_null()


func test_a_couple_of_bottles_and_they_sway() -> void:
	Hooks.stay_minutes_override = 600
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return not scene._guests.is_empty() and scene._guests[0].line >= 2)).is_true()
	var guest = scene._guests[0]
	scene._stop_swaying(guest.node)
	guest.order = ["tteokbokki", "soju"]
	scene._tipsy(guest)
	assert_bool(guest.node.has_meta("sway")).is_false()  # one bottle: steady
	guest.order.append("soju")
	scene._tipsy(guest)
	assert_bool(guest.node.has_meta("sway")).is_true()  # two: a gentle sway
	# (Waits for it to move, rather than a fixed time: on a slow machine a drink served just then
	# restarts the sway from upright, and a fixed wait could look just as it restarts.)
	assert_bool(await _wait_until(func(): return absf(scene._people_view.leaning(guest.node)) > 0.0)).override_failure_message("never swayed").is_true()
	assert_float(absf(scene._people_view.leaning(guest.node))).is_less(0.08)  # (gentle)
	assert_float(guest.node.rotation).is_equal(0.0)  # in pixel art: never turned (their name stays put)...
	var picture = guest.node.get_node("Look/Back")
	assert_bool(await _wait_until(func(): return picture.lean_x() != 0.0)).override_failure_message("never leaned").is_true()  # ...their head and shoulders lean over
	assert_float(fposmod(picture.lean_x(), 3.0)).is_equal(0.0)  # (by whole pixels of the grid)
	# Going home: the sway stops and the wobble starts.
	scene._guests.erase(guest)  # (off the counter first, so the night doesn't carry on with them)
	scene._walk_out(guest)
	assert_bool(guest.node.has_meta("sway")).is_false()
	assert_bool(guest.node.get_meta("wobbly", false)).is_true()


func test_a_customer_with_no_umbrella_runs_in() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	scene._weather_kind = "snow"
	Hooks.rain_gear = {"umbrella": false}
	scene._arrive(scene._clock)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 1)).is_true()
	var guest = scene._guests[0]
	assert_bool(await _wait_until(func(): return not guest.walk.is_running())).is_true()
	assert_bool(scene._people_view.is_running(guest.node)).is_false()  # stopped, and sat down
	assert_float(guest.node.position.y).is_equal(Visit.CUSTOMER_Y)


func test_sound_is_on_by_default_can_be_turned_off_and_has_a_volume() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.path))
	Game.quiet_in_background = BackgroundQuiet.load_enabled()  # (as the game starts: Game read it when the tests began)
	var runner := await _open_bar()
	var toggle := runner.find_child("SoundToggle") as CheckBox
	assert_bool(toggle.button_pressed).is_true()
	(runner.find_child("OptionsButton") as Button).button_pressed = true  # it's in the menu's options
	await _click(runner, toggle)
	assert_bool(toggle.button_pressed).is_false()
	assert_bool(Ambience.load_enabled()).is_false()  # remembered for next time
	var slider := runner.find_child("SoundVolume") as HSlider
	assert_float(slider.value).is_equal(0.8)  # the default
	slider.value = 0.3
	assert_float(Ambience.load_volume()).is_equal_approx(0.3, 0.001)
	var music := runner.find_child("MusicVolume") as HSlider
	assert_float(music.value).is_equal(0.5)
	music.value = 0.0  # all the way down: no music
	assert_float(Music.load_volume()).is_equal(0.0)
	var music_on := runner.find_child("MusicToggle") as CheckBox  # and its own tick box
	assert_bool(music_on.button_pressed).is_true()
	music_on.button_pressed = false
	assert_bool(Music.load_enabled()).is_false()  # remembered for next time
	var effects_on := runner.find_child("EffectsToggle") as CheckBox  # the show's sounds: their own tick box and slider
	assert_bool(effects_on.button_pressed).is_true()
	effects_on.button_pressed = false
	assert_bool(Ambience.load_effects_enabled()).is_false()  # remembered for next time
	var effects := runner.find_child("EffectsVolume") as HSlider
	assert_float(effects.value).is_equal(0.8)
	effects.value = 0.4
	assert_float(Ambience.load_effects_volume()).is_equal_approx(0.4, 0.001)
	var voices_on := runner.find_child("VoicesToggle") as CheckBox  # the voices: their own tick box and slider (voices stage 1)
	assert_bool(voices_on.button_pressed).is_true()
	voices_on.button_pressed = false
	assert_bool(Settings.flag("voices/on")).is_false()  # remembered for next time
	var voices := runner.find_child("VoicesVolume") as HSlider
	assert_float(voices.value).is_equal(0.7)
	voices.value = 0.3
	assert_float(Settings.level("voices/volume")).is_equal_approx(0.3, 0.001)
	var speed := runner.find_child("VoiceSpeed") as OptionButton  # the AI voices' speed: 1.5x to start with (the user's podcast speed)
	assert_str(speed.get_item_text(speed.selected)).is_equal("Voice speed: 1.5x")
	assert_int(speed.item_count).is_equal(3)  # (1x, 1.25x, 1.5x: 2x went, 5 Dec)
	speed.select(1)
	speed.item_selected.emit(1)
	assert_float(float(Settings.read("voices/speed"))).is_equal(1.25)  # remembered for next time
	var scene = runner.scene()  # tonight's cues counted in tonight's stats: an event's, and a button's click
	var background := runner.find_child("BackgroundQuietToggle") as CheckBox  # quiet while the window's behind another: on to start with
	assert_bool(background.button_pressed).is_true()
	assert_bool(BackgroundQuiet.at_launch("Windows", -1)).is_false()  # launched with no focus signal yet: quiet from the start (PLAN.md 29 Nov)
	assert_bool(BackgroundQuiet.at_launch("Windows", 1)).is_true()
	assert_bool(BackgroundQuiet.at_launch("headless", -1)).is_true()  # (the tests and a batch)
	assert_str(BackgroundQuiet.launch_display("", true, "X11")).is_equal("headless")  # the tests with a display (GitHub's): headless, so in front
	assert_str(BackgroundQuiet.launch_display("Windows", true, "X11")).is_equal("Windows")  # (a test's own launch)
	assert_str(BackgroundQuiet.launch_display("", false, "Windows")).is_equal("Windows")
	Game._front_at_launch()
	assert_bool(Game.in_front).is_true()
	assert_bool(Game.quiet_now).is_false()
	Game.in_front = true
	Game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)  # (another window clicked)
	assert_bool(Game.quiet_now).is_true()
	assert_int(int(scene._stats.sound["background"]["times"])).is_equal(1)  # counted in tonight's stats
	Game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)  # (clicked back in)
	assert_bool(Game.quiet_now).is_false()
	assert_float(float(scene._stats.sound["background"]["seconds"])).is_greater_equal(0.0)
	assert_str(scene._stats.sound_text()).contains(" · quiet in the background 1 time")
	background.button_pressed = false  # turned off: left playing behind another window
	assert_bool(BackgroundQuiet.load_enabled()).is_false()  # remembered for next time
	Game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_bool(Game.quiet_now).is_false()
	Game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	scene._ambience.event("paid")
	assert_int(int(scene._stats.sound["played"]["cash"])).is_equal(1)
	await _click(runner, runner.find_child("OptionsButton") as Button)
	assert_int(int(scene._stats.sound["played"].get("click", 0))).is_greater_equal(1)
	assert_object(runner.find_child("SoundTestButton")).is_null()  # (the Sound test went: 3 Dec)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.path))
	Game.quiet_in_background = true  # (back to how it starts)
	Game.in_front = true


func test_the_loading_screens_light_is_standby_before_air_and_on_air_as_the_bar_opens() -> void:
	var button := Rect2(GameMenu.BUTTON_AT, GameMenu.BUTTON_SIZE)  # (the menu's button, top right)
	for backdrop in [true, false]:  # the title's backdrop, and the loading screen
		var screen: LoadingScreen = auto_free(LoadingScreen.new())
		screen.backdrop = backdrop
		add_child(screen)
		var light := screen.find_child("OnAir", true, false) as Control
		assert_str((screen.find_child("OnAirText", true, false) as Label).text).is_equal("● 방송 준비중 · STANDBY")  # before air: amber, blinking
		assert_bool(screen.on_air).is_false()
		assert_str(light.tooltip_text).contains("bangsong junbijung")  # (its Korean on hover: it takes the mouse for that)
		assert_int(light.mouse_filter).is_equal(Control.MOUSE_FILTER_STOP)
		assert_bool(light.get_global_rect().intersects(button)).override_failure_message("the light's under the menu's button").is_false()
		assert_float(light.get_global_rect().position.x).is_less(400.0)  # (by the channel bug, top left)
	var runner := await _open_bar()  # as the bar opens: ON AIR, then gone with the screen
	var scene = runner.scene()
	assert_bool(scene._loading.on_air).is_true()
	assert_str((runner.find_child("OnAirText", true, false) as Label).text).is_equal("● ON AIR")
	assert_bool(await _wait_until(func(): return not scene._loading.visible)).is_true()
	scene._start_loading()  # (back to it, trying again: standby again)
	assert_bool(scene._loading.on_air).is_false()


func test_an_options_change_with_no_tent_open_is_heard_in_the_next_bar() -> void:
	var options := OptionsMenu.new()  # the Options on their own (ui/options_menu.gd), as on the title screen
	var column: VBoxContainer = auto_free(VBoxContainer.new())
	add_child(column)  # (a slider only says it's moved in the tree)
	options.build(column, 170.0)
	assert_object(column.find_child("ScreenOptions", true, false)).is_not_null()
	assert_bool((column.find_child("SoundOptions", true, false) as Node).is_ancestor_of(options.music_volume)).is_true()
	assert_object(Ambience.current).is_null()  # (no tent)
	options.sound.button_pressed = false
	options.effects_volume.value = 0.4
	options.music.button_pressed = false
	options.bubbles.button_pressed = false
	var runner := await _open_bar()
	var scene = runner.scene()
	assert_bool(scene._ambience.enabled).is_false()  # the next bar's tent hears it
	assert_float(scene._ambience.effects_volume).is_equal_approx(0.4, 0.001)
	assert_bool(Game.music.enabled).is_false()
	assert_bool((runner.find_child("SoundToggle") as CheckBox).button_pressed).is_false()
	assert_bool((runner.find_child("BubblesToggle") as CheckBox).button_pressed).is_false()
	OptionsMenu.change("sound/on", true)  # and with the tent open, a change from the Options anywhere is picked up
	OptionsMenu.change("music/on", true)
	assert_bool(scene._ambience.enabled).is_true()
	assert_bool(Game.music.enabled).is_true()


func test_the_screen_options_are_remembered_for_the_next_bar_and_counted() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	var bubbles := runner.find_child("BubblesToggle") as CheckBox
	var captions := runner.find_child("CaptionsToggle") as CheckBox
	var reading := runner.find_child("ReadingToggle") as CheckBox
	assert_bool(bubbles.button_pressed).is_true()  # a first launch's
	assert_bool(captions.button_pressed).is_true()
	assert_bool(reading.button_pressed).is_false()
	bubbles.button_pressed = false
	captions.button_pressed = false
	reading.button_pressed = true
	(runner.find_child("SoundVolume") as HSlider).value = 0.3  # (a slider moved by the wheel or the keys: noted at once)
	assert_bool(Settings.flag("screen/bubbles")).is_false()  # remembered for everyone on this PC
	assert_bool(Settings.flag("screen/reading_pauses")).is_true()
	assert_dict(scene._stats.settings).is_equal({"Bubbles": 1, "Captions": 1, "Reading pauses": 1, "Sound volume": 1})  # counted tonight
	assert_str(scene._stats.esc_menu_text()).contains(" · options changed: Bubbles 1, Captions 1, Reading pauses 1, Sound volume 1")
	Game.bar = {}  # another bar: as they were left
	var next := await _open_bar()
	assert_bool((next.find_child("BubblesToggle") as CheckBox).button_pressed).is_false()
	assert_bool((next.find_child("CaptionsToggle") as CheckBox).button_pressed).is_false()
	assert_bool((next.find_child("ReadingToggle") as CheckBox).button_pressed).is_true()
	assert_float((next.find_child("SoundVolume") as HSlider).value).is_equal_approx(0.3, 0.001)


## Quiet in the background with the window in front (2 Dec): decided by the focus signals, a
## click, a key or ticking the box, never by what the window says (a step behind: in front just
## after a focus-out). A launch with a focus-in before Game's setup has sound; one with no signal
## yet is quiet till it's clicked or focused.
func test_quiet_in_the_background_follows_the_window_in_front() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.path))
	Game.quiet_in_background = true
	Hooks.display_name = "Windows"  # (a launch with a window: the tests are headless)
	Hooks.window_front = 0  # the window saying behind, a step late...
	Game._focus_seen = -1
	Game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)  # ...after a focus-in that came before setup
	Game._front_at_launch()  # (kept, not overwritten)
	assert_bool(Game.in_front).is_true()
	assert_bool(Game.quiet_now).is_false()
	Game._focus_seen = -1  # a launch behind another window: no signal yet...
	Hooks.window_front = 1  # (the window saying in front, wrongly: ignored)
	Game._front_at_launch()
	assert_bool(Game.quiet_now).is_true()
	var moved := InputEventMouseMotion.new()  # (the mouse moving over it isn't a click)
	Game._input(moved)
	assert_bool(Game.quiet_now).is_true()
	var click := InputEventMouseButton.new()  # ...quiet till it's clicked
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	Game._input(click)
	assert_bool(Game.quiet_now).is_false()
	Game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)  # a focus-out with the window still saying in front: quiet
	assert_bool(Game.quiet_now).is_true()
	var key := InputEventKey.new()  # a key counts as in front too
	key.keycode = KEY_SPACE
	key.pressed = true
	Game._input(key)
	assert_bool(Game.quiet_now).is_false()
	Game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	Game.set_quiet_in_background(false)  # ticking the box: in front to be clicked, whatever was thought
	Hooks.window_front = 0
	Game.set_quiet_in_background(true)
	assert_bool(Game.in_front).is_true()
	assert_bool(Game.quiet_now).is_false()
	assert_str(BackgroundQuiet.front_note(true, "focus in", false)).is_equal("In front (focus in); the window says behind")  # (the notes show the window's answer beside)
	Game._focus_seen = -1  # a launch behind another window again (2 Dec)...
	Game._front_at_launch()
	assert_bool(Game.quiet_now).is_true()
	Game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)  # ...the first click on it sends a late focus-out: in front, sound on
	assert_bool(Game.in_front).is_true()
	assert_bool(Game.quiet_now).is_false()
	Game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)  # (only the first: a focus-out after that is behind)
	assert_bool(Game.quiet_now).is_true()
	Game._focus_seen = -1  # (and only while nothing's settled it since launch: a click first, then a focus-out is behind)
	Game._front_at_launch()
	Game._input(click)
	Game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_bool(Game.quiet_now).is_true()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.path))
	Hooks.window_front = -1
	Hooks.display_name = ""
	Game._focus_seen = -1
	Game._launch_unsure = false
	Game.in_front = true


## The shoot after closing: each picture as it comes out shown on the summary page under the
## backstage note (PLAN.md 29 Nov: watch the faces being made), the newest big with whose and
## what, the ones before it small beside it (SHOOT_EARLIER at most), counted and noted; emptied
## for the next gap.
func test_the_faces_after_closing_are_shown_as_they_come_out() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	var shoot := runner.find_child("BackstageShoot") as Control
	assert_bool(shoot.visible).is_false()  # (nothing to show till a picture's out)
	var picture := Image.create(768, 960, false, Image.FORMAT_RGBA8)
	DebugLog.everything_to_console = true
	DebugLog.printed = []
	scene._faces.shoot_who = "Minji"
	scene._faces.show_shoot(picture, "regular-1", "")
	assert_bool(shoot.visible).is_true()
	assert_str((runner.find_child("ShootCaption") as Label).text).is_equal("Just made: Minji's casting photo")
	var latest := runner.find_child("ShootLatest") as TextureRect
	assert_object(latest.texture).is_not_null()
	assert_int(latest.texture.get_width()).is_equal(int(scene._faces.SHOOT_BIG.x) * 2)  # (kept small)
	var strip := runner.find_child("ShootStrip") as HBoxContainer
	assert_int(strip.get_child_count()).is_equal(0)
	for _k in scene._faces.SHOOT_EARLIER + 2:
		scene._faces.show_shoot(picture, "regular-1", "shock")
	assert_int(strip.get_child_count()).is_equal(scene._faces.SHOOT_EARLIER)  # (the oldest dropped)
	assert_str(latest.tooltip_text).contains("Minji's face for the TV, shock")
	assert_str((strip.get_child(strip.get_child_count() - 1) as TextureRect).tooltip_text).contains("shock")
	assert_int(scene._faces.shoot_shown).is_equal(scene._faces.SHOOT_EARLIER + 3)
	assert_str("\n".join(DebugLog.printed)).contains("Faces: the shoot on the summary page: Minji's casting photo (picture 1 tonight)")
	DebugLog.everything_to_console = false
	scene._faces.show_shoot(null, "regular-1", "sad")  # (nothing to show: ignored)
	assert_int(scene._faces.shoot_shown).is_equal(scene._faces.SHOOT_EARLIER + 3)
	scene._faces.clear_shoot()
	assert_bool(shoot.visible).is_false()
	assert_int(strip.get_child_count()).is_equal(0)
	assert_object(latest.texture).is_null()


func test_people_are_drawn_in_their_look() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	assert_bool(scene._owner.has("look")).is_true()
	assert_bool(scene._owner["look"]["apron"]).is_true()
	assert_bool(Game.bar["owner"].has("look")).is_true()  # saved with the bar
	assert_object(runner.find_child("Owner").find_child("Look", false, false)).is_not_null()
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 1)).is_true()
	var guest = scene._guests[0]
	assert_bool(guest.customer.has("look")).is_true()
	assert_object(guest.node.find_child("Look", false, false)).is_not_null()
	assert_object(guest.node.find_child("Tag", false, false)).is_not_null()
	# Facing us as they come in; once they're sat down, facing the counter (their back to us).
	var front := guest.node.get_node("Look/Front") as Control
	var back := guest.node.get_node("Look/Back") as Control
	assert_bool(await _wait_until(func(): return back.visible)).override_failure_message("they never turned to the counter").is_true()
	assert_bool(front.visible).is_false()
	assert_bool((runner.find_child("Owner").get_node("Look/Front") as Control).visible).is_true()  # the owner faces us


func test_the_cat_has_a_name_tag() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	var tag := runner.find_child("Cat").get_node("Tag") as Label
	assert_str(tag.text).contains(str(scene._cat["name"]))
	assert_str(tag.text).starts_with(str(Names.CAT_HANGUL[scene._cat["name"]]))  # Hangul first, like everyone's
	assert_str(tag.text).ends_with("♀" if scene._cat["sex"] == "she" else "♂")


func test_lines_show_in_speech_bubbles_with_who_they_are_to() -> void:
	Hooks.bubbles = true
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return runner.find_child("Bubble", true, false) != null)).override_failure_message("no speech bubble").is_true()
	var bubble = runner.find_child("Bubble", true, false)
	var header := bubble.find_child("Header", true, false) as Label
	assert_str(header.text).starts_with("→ ")
	assert_object(bubble.listener).is_not_null()
	# Each line babbled too (voices stage 1), in a voice of the speaker's own, counted in tonight's stats.
	assert_int(int(scene._stats.sound["voices"].get("lines", 0))).is_greater(0)
	assert_int(int(scene._stats.sound["voices"].get("voices", 0))).is_greater(0)
	assert_bool(scene._voices_here.voices.has("owner")).is_true()
	assert_bool(Game.bar["owner"].get("voice", {}).is_empty()).is_false()  # (the owner's kept for good)
	assert_str(scene._stats.sound_text()).contains("lines babbled")
	assert_int(int(scene._stats.sound["spoken"].get("voiced", 0))).is_equal(0)  # (Reading pauses off: babble, no AI voices)
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


## With Reading pauses on, every line's said in an AI voice (MOSS, faked: silent lines), counted
## by how the camera heard it; the speaker's AI voice kept with their voice (the owner's for good);
## and the next line waits till one's said.
func test_with_reading_pauses_on_every_line_is_said() -> void:
	Hooks.fake_voice = 0.2
	var runner := await _open_bar()
	var scene = runner.scene()
	scene._reading_toggle.button_pressed = true
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return int(scene._stats.sound["spoken"].get("voiced", 0)) >= 2)).override_failure_message("no line said aloud").is_true()
	assert_str(scene._spoken.state).is_equal("ready")
	var spoken: Dictionary = scene._stats.sound["spoken"]
	assert_int(int(spoken.get("on camera", 0)) + int(spoken.get("the wide shot", 0)) + int(spoken.get("off camera", 0))).is_equal(int(spoken["voiced"]))
	assert_bool(Voices.spoken_clips().has(str(Game.bar["owner"].get("voice", {}).get("spoken", "")))).is_true()
	assert_bool(Game.bar["owner"]["voice"].has("blend")).is_false()
	assert_str(scene._stats.sound_text()).contains("AI voices: ")
	# A line said: the next waits till it's said (speech being slower than reading).
	scene._spoken.ask("test:1", "Hello.", "woman_mid_1", 1.0)
	scene._spoken.play("test", "test:1", 0.0, "on camera")
	scene._give_time_to_read("Hi.")
	assert_int(scene._read_until - Time.get_ticks_msec()).is_greater(250)
	scene._reading_toggle.button_pressed = false
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


## The AI voices start as the tent opens with Reading pauses on (they take seconds to load: the
## first lines babbled meanwhile, 5 Dec), and when Reading pauses are turned on; not otherwise.
func test_the_voices_start_as_the_tent_opens() -> void:
	Hooks.fake_voice = 0.2
	Settings.save("screen/reading_pauses", true)
	var runner := await _open_bar()
	var scene = runner.scene()
	assert_str(scene._spoken.state).is_equal("ready")
	scene._reading_toggle.button_pressed = false
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


## Turned on later: they start then.
func test_the_voices_start_when_reading_pauses_go_on() -> void:
	Hooks.fake_voice = 0.2
	var runner := await _open_bar()
	var scene = runner.scene()
	assert_str(scene._spoken.state).is_equal("off")
	scene._reading_toggle.button_pressed = true
	assert_str(scene._spoken.state).is_equal("ready")
	scene._reading_toggle.button_pressed = false
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


## Two of the same line at once (the owner's welcome to two at the door, 5 Dec): the second's
## babbled, and the first keeps its voice, still waiting to be made (both were babbled).
func test_the_same_line_twice_at_once_keeps_its_voice() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	scene._spoken.state = "ready"
	scene._spoken.set("_making", true)  # (nothing sent: it waits to be made)
	var who: Dictionary = scene._voices_here.speaker_for(scene._owner_node)
	scene._voices_here.voice_for(who)
	var key: String = scene._voices_here.line_key(who, "Eoseo oseyo!")
	scene._voices_here.speak_line(who, {}, "Eoseo oseyo!")
	scene._voices_here.speak_line(who, {}, "Eoseo oseyo!")
	assert_bool(scene._spoken.asked(key)).override_failure_message("the first's voice was thrown away").is_true()
	assert_int(int(scene._spoken.counts.get("late", 0))).is_equal(1)
	scene._spoken.drop(key)
	scene._spoken.state = "off"
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


# --- Regulars ---------------------------------------------------------------------------------

func _a_regular(founding: bool = false) -> Dictionary:
	var customer := {"name": "Choi Hye-rin", "hangul": "최혜린", "gender": "woman", "age": 31, "job": "pharmacist",
		"speech_style": "precise", "appearance": "A camel coat, buttoned to the top."}
	var regular := Regulars.new_regular(customer, Looks.pick_look("woman", "30s", ""), ["soju", "tteokbokki"], 1, 0, 21 * 60, 0.5)
	regular["visits"] = 4
	if founding:
		regular.merge({"founding": true, "role": "looks_out", "since": "for six years", "habit": "most Fridays", "usual": ["beer", "pajeon"],
			"owner_knows_name": true, "knows_owner_name": true, "pull": Regulars.FOUNDING_PULL}, true)
	return regular


func test_a_new_bar_opens_with_two_founding_regulars() -> void:
	Hooks.founding_regulars = true
	var runner := await _open_bar()
	var regulars: Array = Game.bar.get("regulars", [])
	assert_int(regulars.size()).is_equal(2)
	var names := {}
	for regular in regulars:
		assert_bool(regular["founding"]).is_true()
		assert_bool(Regulars.ROLES.has(regular["role"])).is_true()
		assert_float(float(regular["pull"])).is_equal(Regulars.FOUNDING_PULL)
		assert_int(Regulars.usual_of(regular).size()).is_equal(2)
		assert_str(str(regular["name"])).is_not_equal(str(runner.scene()._owner["name"]))
		names[regular["name"]] = true
	assert_int(names.size()).is_equal(2)  # two different people
	assert_str(regulars[0]["role"]).is_not_equal(regulars[1]["role"])


func test_a_regular_comes_back_as_themselves() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	var regular := _a_regular()
	Game.bar["regulars"] = [regular]
	var asked: Array = []
	scene._ai.answered.connect(func(purpose, _s, _p, _ok): asked.append(purpose))
	scene._arrive(scene._clock, regular["id"])
	assert_bool(await _wait_until(func(): return scene._guests.size() == 1)).override_failure_message("the regular never sat down").is_true()
	var guest = scene._guests[0]
	assert_str(str(guest.customer["name"])).is_equal("Choi Hye-rin")
	assert_array(asked).not_contains(["customer_name", "customer"])  # not reinvented
	assert_array(asked).contains(["regular_tonight"])
	assert_str(str(guest.customer["look"]["hair"])).is_equal(str(regular["look"]["hair"]))
	assert_str((guest.node.get_node("Tag") as Label).text).ends_with("★")  # their 5th visit: a regular
	assert_str(_transcript(runner)).contains("Choi Hye-rin is back, for her 5th visit")
	assert_int(int(scene._stats.captions.get("regular_back", 0))).is_equal(1)  # a TV caption
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()
	assert_int(int(regular["visits"])).is_equal(5)
	assert_int(int(regular["last_night"])).is_equal(scene._night_number)


func test_a_founding_regulars_prompt_knows_their_history() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	var regular := _a_regular(true)
	Game.bar["regulars"] = [regular]
	scene._arrive(scene._clock, regular["id"])
	assert_bool(await _wait_until(func(): return scene._guests.size() == 1)).is_true()
	var guest = scene._guests[0]
	var text := Prompts.describe_relationship(scene._owner, guest.customer)
	assert_str(text).contains("been coming for six years, most Fridays")
	assert_str(text).contains("Beer")  # their usual
	assert_str(text).contains("knows their name")
	assert_str(text).contains("looks out for people")
	assert_str((guest.node.get_node("Tag") as Label).text).ends_with("★★")
	assert_str(_transcript(runner)).contains("takes her usual stool")
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


func test_someone_who_enjoyed_their_visit_can_become_a_regular() -> void:
	Hooks.regular_roll_override = 0.0  # if it's possible at all, it happens
	var runner := await _open_bar()
	var scene = runner.scene()
	Game.bar["regulars"] = []
	await _run_one_visit(runner)
	var regulars: Array = Game.bar["regulars"]
	assert_int(regulars.size()).is_equal(1)
	assert_str(str(regulars[0]["name"])).is_equal(str(scene._customer["name"]))
	assert_str(_transcript(runner)).contains("be back")
	assert_bool(SaveStore.load_bar(Game.bar["id"])["regulars"].size() == 1).is_true()  # saved


func test_nobody_becomes_a_regular_when_the_dice_say_no() -> void:
	Hooks.regular_roll_override = 1.0
	var runner := await _open_bar()
	Game.bar["regulars"] = []
	await _run_one_visit(runner)
	assert_array(Game.bar["regulars"]).is_empty()


func test_regulars_who_stay_away_fade() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	var staying := _a_regular()
	staying["pull"] = 0.5
	staying["last_night"] = 0  # not in tonight
	var going := _a_regular()
	going["id"] = "going"
	going["name"] = "Bae Joon-young"
	going["pull"] = 0.105
	going["last_night"] = 0
	Game.bar["regulars"] = [staying, going]
	scene._regulars_here.fade_regulars()
	assert_float(float(staying["pull"])).is_less(0.5)
	assert_array(Game.bar["regulars"]).has_size(1)
	assert_str(_transcript(runner)).contains("Bae Joon-young hasn't been in for a long while")
	assert_str(scene._stats.panel_text(0, 0)).contains("REGULARS")
	assert_str(scene._stats.panel_text(0, 0)).contains("faded away 1")


func test_founding_regulars_always_come_in_the_first_night_and_are_introduced() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	var regular := _a_regular(true)
	regular["introduced"] = false
	regular["pull"] = 0.0  # even someone who'd never come otherwise
	regular["history"] = "She found the tent the night her pharmacy opened"
	Game.bar["regulars"] = [regular]
	scene._regulars_here.plan_regulars_tonight()
	assert_int(scene._regulars_due.size()).is_equal(1)
	scene._regulars_due.clear()
	scene._arrive(scene._clock, regular["id"])
	assert_bool(await _wait_until(func(): return scene._guests.size() == 1)).is_true()
	var text := _transcript(runner)
	assert_str(text).contains("She's the one who looks out for people")
	assert_str(text).contains("She found the tent the night her pharmacy opened.")
	assert_bool(regular["introduced"]).is_true()
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


func _a_departing_guest(scene) -> Visit.Guest:
	var guest := Visit.Guest.new()
	guest.customer = {"name": "Yoon Na-rae", "hangul": "윤나래", "gender": "woman", "age": 28, "job": "nurse", "mood": "tired",
		"reason": "A double shift.", "speech_style": "brisk", "appearance": "Scrubs under a coat.", "look": Looks.pick_look("woman", "20s", "")}
	guest.first_order = ["soju", "odeng"]
	guest.arrived_minutes = int(scene._clock)
	guest.transcript = [{"speaker": "Yoon Na-rae", "text": "Double shift at the hospital again. My mum keeps telling me to quit."},
		{"speaker": scene._owner["name"], "text": "Eat something first."}]
	return guest


func test_a_loved_visit_is_remembered_and_makes_a_regular() -> void:
	Hooks.memories = true
	Hooks.regular_roll_override = 0.05  # under "loved it"'s 1 in 10, over "fine"'s 1 in 200
	var runner := await _open_bar()
	var scene = runner.scene()
	Game.bar["regulars"] = []
	CannedAi.scripted = [{"owner_remembers": "The nurse on a double shift; her mum wants her to quit.", "they_remember": "The owner made her eat first.",
		"job": "nurse at the hospital", "family": "her mum wants her to quit", "home": "Jeju", "other": "", "night": "loved it", "towards_owner": "warmer"}]
	await scene._regulars_here.after_visit(_a_departing_guest(scene))
	var regulars: Array = Game.bar["regulars"]
	assert_int(regulars.size()).is_equal(1)
	var regular: Dictionary = regulars[0]
	assert_str(str(Bonds.memories_by(Bonds.with_owner(Game.bar, str(regular["id"])), Bonds.OWNER)[0]["text"])).contains("double shift")
	assert_str(str(regular["facts"]["job"]["text"])).is_equal("nurse at the hospital")
	assert_array(regular["facts"]["job"]["known_by"]).is_equal([Bonds.OWNER])  # (said to the owner)
	assert_str(str(regular["facts"]["family"]["text"])).contains("mum")
	assert_bool(regular["facts"].has("home")).is_false()  # Jeju was never said
	assert_int(int(scene._stats.verdicts.get("loved", 0))).is_equal(1)
	# Next time, the owner's prompt remembers.
	var facts: Dictionary = scene._regular_facts(regular)
	var text := Prompts.describe_relationship(scene._owner, {"name": "Yoon Na-rae", "regular": facts})
	assert_str(text).contains("her mum wants her to quit")


func test_a_visit_they_didnt_enjoy_makes_no_regular() -> void:
	Hooks.memories = true
	Hooks.regular_roll_override = 0.0
	var runner := await _open_bar()
	var scene = runner.scene()
	Game.bar["regulars"] = []
	CannedAi.scripted = [{"owner_remembers": "Barely said a word.", "they_remember": "Slow food.", "night": "didn't enjoy it", "towards_owner": "cooler"}]
	await scene._regulars_here.after_visit(_a_departing_guest(scene))
	assert_array(Game.bar["regulars"]).is_empty()
	assert_int(int(scene._stats.verdicts.get("didnt", 0))).is_equal(1)


func test_two_regulars_get_to_know_each_other_and_then_ask() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	var younger := _a_regular()
	younger["age"] = 26
	var older := _a_regular()
	older.merge({"id": "older", "name": "Kang Da-eun", "hangul": "강다은", "age": 33}, true)
	Game.bar["regulars"] = [younger, older]
	Hooks.stay_minutes_override = 600
	scene._arrive(scene._clock, younger["id"])
	scene._arrive(scene._clock, older["id"])
	assert_bool(await _wait_until(func(): return scene._guests.size() == 2)).override_failure_message("they never both sat down").is_true()
	var a = scene._guest_named("Choi Hye-rin")
	var b = scene._guest_named("Kang Da-eun")
	assert_object(a).is_not_null()
	assert_object(b).is_not_null()
	if a == null or b == null:
		return
	var chat := Visit.Chat.new()
	chat.people = [a, b]
	chat.transcript = [{"speaker": "Kang Da-eun", "text": "I'm Da-eun, by the way."}]
	scene._remember_chat(chat, "I'm Da-eun, by the way.")
	var friend: Dictionary = Bonds.find(Game.bar, str(younger["id"]), "older")
	assert_int(int(friend["meetings"])).is_equal(1)
	assert_bool(Bonds.knows_name(friend, str(younger["id"]))).is_true()  # (Da-eun's name was said)
	assert_str((a.node.get_node("Tag") as Label).text).ends_with("∞")  # a friend's here too
	scene._remember_chat(chat, "Same night again.")
	assert_int(int(friend["meetings"])).is_equal(1)  # once a night
	assert_str(scene._friendly_moment(a, b)).is_empty()  # not yet
	friend["meetings"] = Visit.FRIENDLY_AFTER
	assert_str(scene._friendly_moment(a, b)).is_equal("eonni")
	assert_str(scene._friendly_moment(b, a)).is_empty()  # the older one doesn't ask
	scene._make_close(a, b, "eonni")
	assert_bool(scene._close(a, b)).is_true()
	assert_bool(friend["close"]).is_true()
	assert_str(_transcript(runner)).contains("are on \"eonni\" terms now")
	assert_int(int(scene._stats.captions.get("friendlier", 0))).is_equal(1)  # a TV caption
	assert_str(scene._to_label("Eonni, look!", a, b, "label")).starts_with("언니 Eonni")
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


func test_the_owner_uses_a_well_known_regulars_given_name() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	var regular := _a_regular(true)
	Game.bar["regulars"] = [regular]
	scene._arrive(scene._clock, regular["id"])
	assert_bool(await _wait_until(func(): return scene._guests.size() == 1)).is_true()
	var note: String = scene._address_note(scene._guests[0])
	assert_str(note).contains("given name, Hye-rin")
	assert_str(note).contains("may call")
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


func test_noteworthy_moments_get_tv_captions() -> void:
	Hooks.stay_minutes_override = 600  # nobody leaves, so the tent stays full
	Hooks.cat_wanders = false  # (a cat making off with a fish cake would be a second red light)
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 6)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 5)).is_true()
	assert_int(int(scene._stats.captions.get("rush", 0))).is_equal(1)  # the counter filling up
	assert_str(_transcript(runner)).contains("[TV] ")
	scene._clock += NightRules.GIVE_UP_MINUTES + 1
	assert_bool(await _wait_until(func(): return scene._street.passers_by == 1)).is_true()
	assert_str(_transcript(runner)).contains("[TV] ")
	assert_int(int(scene._stats.captions["full_house"])).is_equal(1)
	assert_int(scene._captions_part.red_flashes).override_failure_message("no red light for an emergency").is_greater_equal(1)  # (six orders at once can pile up on the stove too: a second emergency)
	# Drawn: Hangul over the English, by the tent (at normal speed, so it's still up to look at).
	Hooks.pause_scale_override = 1.0
	scene._on_tv.show_caption("stove")
	Hooks.pause_scale_override = 0.01
	var caption: Control = scene._captions_part.shown
	assert_object(caption).is_not_null()
	if caption != null:
		assert_str(caption.name).is_equal("Caption")
		var hangul: Array = Captions.CAPTIONS["stove"]["words"].map(func(w): return w[0])
		assert_array(hangul).contains([(caption.find_child("Hangul", true, false) as Label).text])
		assert_str((caption.find_child("English", true, false) as Label).text).is_not_empty().not_contains("{")
	# The Captions toggle turns them off.
	(runner.find_child("CaptionsToggle", true, false) as CheckBox).button_pressed = false
	scene._call_last_orders()
	assert_int(int(scene._stats.captions.get("last_orders", 0))).is_equal(0)
	assert_bool(await _wait_until(func(): return not scene.busy, 30000)).is_true()


func test_the_last_customer_leaving_late_is_all_quiet() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	scene._clock = float(Captions.QUIET_AFTER + 10)
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 1)).is_true()
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()
	assert_int(int(scene._stats.captions.get("quiet", 0))).is_equal(1)


func test_a_big_moment_gets_a_tv_reaction() -> void:
	Hooks.reactions = true
	var runner := await _open_bar()
	var scene = runner.scene()
	var owner_name := str(Game.bar["owner"]["name"])
	var names := ["Kim Ji-ho", owner_name]
	var lines := [{"speaker": "Kim Ji-ho", "text": "I quit my job today."}, {"speaker": owner_name, "text": "You did what?"}]
	CannedAi.scripted = [{"size": 5, "mood": "shock", "who": "Ji-ho", "caption": "she quit her job?!"}]
	await scene._on_tv.react(lines, names, [])
	assert_str(_transcript(runner)).contains("SHE QUIT HER JOB?!")
	assert_int(int(scene._stats.reactions_shown.get("shock", 0))).is_equal(1)
	assert_array(Captions.REACTIONS["shock"]["hangul"]).contains([(scene._captions_part.shown.find_child("Hangul", true, false) as Label).text])
	# Nothing special: no caption. A bad answer: dropped, not asked again.
	CannedAi.scripted = [{"mood": "none"}]
	await scene._on_tv.react(lines, names, [])
	assert_int(scene._stats.reactions_none).is_equal(1)
	CannedAi.scripted = [{"size": 4, "mood": "angry", "who": "Kim Ji-ho", "caption": "GRR"}, {"size": 4, "mood": "funny", "who": "Kim Ji-ho", "caption": "NOT ASKED"}]
	await scene._on_tv.react(lines, names, [])
	assert_int(scene._stats.reactions_dropped).is_equal(1)
	assert_int(CannedAi.scripted.size()).is_equal(1)  # only one try
	assert_str(_transcript(runner)).not_contains("NOT ASKED")
	assert_int(scene._stats.reactions_asked).is_equal(3)
	CannedAi.scripted = []


func test_big_moments_and_captions_have_their_faces_slapped_on() -> void:
	Hooks.caption_pacing = false
	var runner := await _open_bar()
	var scene = runner.scene()
	Hooks.stay_minutes_override = 600
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 1 and scene._guests[0].node.get_node_or_null("Hover") != null)).is_true()
	var guest = scene._guests[0]
	var who := str(guest.customer["name"])
	var owner_name := str(Game.bar["owner"]["name"])
	var lines := [{"speaker": who, "text": "I quit my job today."}, {"speaker": owner_name, "text": "You did what?"}]
	# The night's first big moment: the zoom, their shocked face on its caption over the whole window.
	# (Aired straight from the AI's answer: the reaction check itself is test_a_big_moment_gets_a_tv_reaction's.)
	scene._on_tv.air_moment(0, [{"mood": "shock", "caption": "THEY QUIT?!"}], {"who": who, "topic": ""}, lines, [who, owner_name], 0.0)
	var zoomed = scene._captions_part.shown
	assert_bool(scene._captions_part.shown_zoom != null and scene._captions_part.shown_zoom.get_parent() == scene).is_true()
	assert_object(zoomed.sticker).is_not_null()
	assert_str(str(zoomed.sticker.find_child("Name", true, false).text)).is_equal(who)
	var key := str(guest.node.get_node("Hover").picked_key)
	assert_object(zoomed.sticker.find_child("Picture", true, false).texture).is_equal(PeopleArt.portrait(guest.customer["look"], key, "shock"))
	# The next: on its caption, over the stage.
	scene._on_tv.air_moment(0, [{"mood": "sad", "caption": "OH NO"}], {"who": who, "topic": ""}, lines, [who, owner_name], 0.0)
	assert_object(scene._captions_part.shown_zoom).is_null()
	assert_object(scene._captions_part.shown.sticker).is_not_null()
	assert_bool(scene._captions_part.shown.get_parent() == scene._caption_layer).is_true()
	# A game caption about the owner: the owner's face, in its mood.
	scene._on_tv.show_caption("stove", scene._owner_node, {"dishes": 4})
	assert_str(str(scene._captions_part.shown.sticker.find_child("Name", true, false).text)).is_equal(owner_name)
	# One about the bar as a whole: no face.
	scene._on_tv.show_caption("dawn")
	assert_object(scene._captions_part.shown.sticker).is_null()
	assert_int(int(scene._stats.stings.get("zoom", 0))).is_equal(1)
	assert_int(int(scene._stats.stings.get("beside", 0))).is_greater_equal(2)  # (and any routine caption about someone, as the night goes on)
	assert_str(scene._stats.panel_text(0, 0)).contains("Faces on captions: beside")


func test_the_camera_decides_how_a_big_moment_airs() -> void:
	Hooks.caption_pacing = false
	var runner := await _open_bar()
	var scene = runner.scene()
	Hooks.stay_minutes_override = 600
	_crowd(scene, 2)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 2)).is_true()
	var one = scene._guests[0]
	var other = scene._guests[1]
	var who := str(one.customer["name"])
	var owner_name := str(Game.bar["owner"]["name"])
	var lines := [{"speaker": who, "text": "I quit my job today."}, {"speaker": owner_name, "text": "You did what?"}]
	# The wide shot (the camera on nobody): in full, as ever.
	assert_str(scene._shot_of(who)).is_equal("wide")
	# The camera on someone else: caught on the B-cam, smaller, no face, a smaller bump.
	scene._camera_on(other)
	assert_str(scene._shot_of(who)).is_equal("b_cam")
	scene._on_tv.air_moment(0, [{"mood": "shock", "caption": "THEY QUIT?!"}], {"who": who, "topic": "", "size": 3}, lines, [who, owner_name], 0.0)
	assert_str(str(scene._events.of_kind("big_moment")[-1]["shot"])).is_equal("b_cam")
	assert_object(scene._captions_part.shown_zoom).is_null()
	assert_object(scene._captions_part.shown.sticker).is_null()
	assert_object(scene._captions_part.shown.find_child("BCam", true, false)).is_not_null()
	assert_bool(bool(scene._minutes.bumps[-1]["b_cam"])).is_true()
	assert_str(_transcript(runner)).contains("Caught on the B-cam")
	# The camera on them: the full caption, their face, the bigger bump.
	scene._camera_on(one)
	assert_str(scene._shot_of(who)).is_equal("camera")
	scene._on_tv.air_moment(0, [{"mood": "sad", "caption": "OH NO"}], {"who": who, "topic": "", "size": 3}, lines, [who, owner_name], 0.0)
	assert_str(str(scene._events.of_kind("big_moment")[-1]["shot"])).is_equal("camera")
	assert_object(scene._captions_part.shown.sticker).is_not_null()
	assert_bool(bool(scene._minutes.bumps[-1]["camera"])).is_true()
	assert_dict(scene._stats.moment_shots).is_equal({"b_cam": 1, "camera": 1})
	assert_str(scene._stats.panel_text(0, 0)).contains("on the B-cam 1")


func test_leads_and_a_viewers_request_on_the_desk_and_following_them() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	Hooks.stay_minutes_override = 600
	_crowd(scene, 2)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 2)).is_true()
	var one = scene._guests[0]
	var who := str(one.customer["name"])
	# A card played on them: a lead, on the desk, its hover saying why.
	scene._request_next = 99999.0
	scene._event("plant_played", {"card": "rain", "name": who})
	scene._leads_next = 0.0
	scene._lead_tick()
	var lead: Dictionary = scene._leads.filter(func(l): return l["kind"] == "card")[0]
	assert_str(str(lead["who"])).is_equal(who)
	var shown: String = scene._pd.leads_text.get_parsed_text()
	assert_str(shown).starts_with("LEADS")
	assert_str(shown).contains(Names.given_name(who))
	assert_int(int(scene._stats.leads.get("card", 0))).is_equal(1)
	# Clicked: the camera follows them.
	scene._pd._on_link("lead:%d" % scene._leads.find(lead))
	assert_bool(scene._camera.is_on(one)).is_true()
	# A viewer asks for them: on the desk; following it is the viewers' cheer (and a bump).
	scene._camera_off("pd")
	scene._request = {"viewer": "soju_aunty", "about": "food", "who": who, "text": "show their food pls", "place": "live", "hangul": "실시간 채팅",
		"english": "live chat", "at": scene._clock}
	scene._show_leads()
	assert_str(scene._pd.leads_text.get_parsed_text()).contains("soju_aunty")
	scene._pd._on_link("request")
	assert_bool(scene._camera.is_on(one)).is_true()
	assert_int(scene._events.of_kind("request_followed").size()).is_equal(1)
	assert_dict(scene._request).is_empty()
	assert_int(scene._requests_followed.size()).is_equal(1)
	assert_int(int(scene._stats.requests.get("followed", 0))).is_equal(1)
	assert_bool(scene._minutes.bumps.any(func(b): return b["kind"] == "request")).is_true()
	assert_str(scene._stats.panel_text(0, 0)).contains("followed 1")
	# One not followed in time is let go.
	scene._request = {"viewer": "night_owl", "about": "cat", "who": "cat", "text": "show the cat!!", "place": "live", "hangul": "실시간 채팅",
		"english": "live chat", "at": scene._clock, "waited": Leads.FOLLOW_SECONDS + 1.0}
	scene._lead_tick()
	assert_dict(scene._request).is_empty()
	assert_int(int(scene._stats.requests.get("let_go", 0))).is_equal(1)
	# One about someone paying up is let go at once, said why.
	scene._request = {"viewer": "night_owl", "about": "food", "who": who, "text": "show their food pls", "place": "live", "hangul": "실시간 채팅",
		"english": "live chat", "at": scene._clock, "waited": 0.0}
	one.stay_left = 0.0
	scene._lead_tick()
	assert_dict(scene._request).is_empty()
	assert_int(int(scene._stats.requests.get("gone", 0))).is_equal(1)
	# The next one an hour or so after that one ended, not straight away (3 Dec: three in 72 seconds).
	assert_float(scene._request_next).is_greater(scene._clock + Leads.REQUEST_EVERY - Leads.REQUEST_SPREAD - 1.0)
	# Never about someone with little of their stay left (they'd go before it could be followed).
	one.stay_left = Leads.ASK_STAY_LEFT - 1.0
	for k in 10:
		scene._request = {}
		scene._request_next = 0.0
		scene._lead_tick()
		assert_str(str(scene._request.get("who", ""))).is_not_equal(who)


func test_a_reaction_check_waits_for_the_owner_instead_of_being_lost() -> void:
	Hooks.reactions = true
	var runner := await _open_bar()
	var scene = runner.scene()
	var owner_name := str(Game.bar["owner"]["name"])
	var names := ["Kim Ji-ho", owner_name]
	var lines := [{"speaker": "Kim Ji-ho", "text": "I quit my job today."}, {"speaker": owner_name, "text": "You did what?"}]
	# Someone's waiting to be greeted: the check's put off, not asked (or lost).
	scene._owner_working = true  # (so the owner doesn't get to it before we've looked)
	scene._waiting.append(scene._clock)
	scene._waiting_who.append("")
	await scene._on_tv.react(lines, names, [])
	assert_int(scene._stats.reactions_put_off).is_equal(1)
	assert_int(scene._stats.reactions_asked).is_equal(0)
	assert_dict(scene._on_tv.reaction_pending).is_not_empty()
	# Once she's free, it's the next thing she does.
	scene._waiting.clear()
	scene._waiting_who.clear()
	CannedAi.scripted = [{"size": 5, "mood": "shock", "who": "Ji-ho", "caption": "she quit her job?!"}]
	scene._owner_working = false
	assert_bool(await _wait_until(func(): return scene._stats.reactions_asked == 1)).override_failure_message("the put-off check was never asked").is_true()
	assert_bool(await _wait_until(func(): return _transcript(runner).contains("SHE QUIT HER JOB?!"))).is_true()
	assert_dict(scene._on_tv.reaction_pending).is_empty()
	# Too long ago: dropped, not asked.
	scene._owner_working = true
	scene._on_tv.reaction_pending = {"lines": lines, "names": names, "items": [], "at": scene._clock - Captions.REACTION_STALE_MINUTES - 5.0}
	await scene._ask_pending_reaction()
	assert_int(scene._stats.reactions_asked).is_equal(1)
	assert_int(scene._stats.reactions_skipped).is_equal(1)
	CannedAi.scripted = []


func test_a_diary_entry_fits_its_page_and_a_longer_one_scrolls() -> void:
	var page = auto_free(DiaryPage.new())
	add_child(page)
	var words := "It was a quiet night under the tarp, and the rain kept most people home tonight. "
	@warning_ignore("integer_division")  # (whole numbers meant)
	var longest := words.repeat(Story.MAX_DIARY / words.length() + 1).left(Story.MAX_DIARY)
	page.show_entry({"episode": 2, "day": "Wednesday", "weather": "light drizzle", "text": longest}, "Kim Ji-hyun")
	await get_tree().process_frame
	await get_tree().process_frame
	var body: RichTextLabel = page.find_child("Entry", true, false)
	assert_float(float(body.get_content_height())).is_less_equal(body.size.y)  # as long as the AI may write: on the page
	assert_bool(body.scroll_active).is_true()  # (longer, an old one: the wheel scrolls it)
	page.show_entry({"episode": 2, "day": "Wednesday", "weather": "light drizzle", "text": words.repeat(14)}, "Kim Ji-hyun")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_float(float(body.get_content_height())).is_greater(body.size.y)
	assert_bool(body.get_v_scroll_bar().visible).is_true()  # (a bar in the margin says there's more)


func test_the_diary_can_be_read_during_a_night() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	Game.bar["diary"] = [{"night": 1, "episode": 1, "day": "Friday", "weather": "rain", "text": "The first night.", "stamp": "rain"},
		{"night": 2, "episode": 2, "day": "Saturday", "weather": "snow", "text": "The second night. Jeong Min-ho had the tteokbokki, aigoo.", "stamp": "snow",
			"facts": {"owner": "Park Mi-sook", "people": [{"name": "Jeong Min-ho"}]}}]
	await _click(runner, runner.find_child("PanelTab_DIARY", true, false))  # (the side panel's Diary tab: the book, full size)
	var book = runner.find_child("DiaryBook", true, false)
	assert_object(book).is_not_null()
	assert_int(book.showing_night()).is_equal(2)
	scene._open_diary()  # a second time doesn't open a second book
	assert_int(scene.get_children().filter(func(c): return c.name == "DiaryBook").size()).is_equal(1)
	# Korean words have hover hints in the diary (it's read at leisure); names don't.
	var page_text := (book.find_child("Entry", true, false) as RichTextLabel).text
	assert_str(page_text).contains("Tteokbokki: spicy rice cakes")
	assert_str(page_text).contains("[color=#%s]aigoo" % DiaryPage.WORD_INK)
	assert_str(page_text).contains("Jeong Min-ho had")
	assert_str((book.find_child("Entry", true, false) as RichTextLabel).get_parsed_text()).is_equal("The second night. Jeong Min-ho had the tteokbokki, aigoo.")
	book._flip(-1)
	assert_str((book.find_child("Entry", true, false) as RichTextLabel).get_parsed_text()).is_equal("The first night.")
	book.close()


func test_a_new_bar_opens_with_its_first_episode() -> void:
	Hooks.recaps = true
	var runner := scene_runner(SCENE)
	var scene = runner.scene()
	assert_bool(await _wait_until(func(): return scene._night_number == 1)).override_failure_message("night one never started").is_true()
	assert_str(_transcript(runner)).contains("Series opener: Under a Seoul overpass")


func test_skip_ends_the_recap() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	var screen := RecapScreen.new()
	scene.add_child(screen)
	var ended := [false]
	screen.finished.connect(func(): ended[0] = true)
	screen.play(["Ji-ho quits.", "Tae-oh stays away."], "Will he come back?", 5, "Golmok Pocha", false,
		{"people": {"Kim Ji-ho": "김지호"}, "moments": [{"who": "Kim Ji-ho", "mood": "shock", "caption": "SHE QUIT?!"}], "style": "makjang",
		"quotes": [{"speaker": "Kim Ji-ho", "text": "I quit today, and I'm glad."}], "place": {"season": 2, "episode": 5, "finale": false}})  # at full speed: still on the first beat
	await get_tree().create_timer(1.0).timeout  # past the title card
	assert_str(screen.beat_text()).is_equal("Ji-ho quits.")
	assert_str((screen.find_child("RecapEpisode", true, false) as Label).text).is_equal("시즌 2 · 제5화")  # (always its season and episode)
	assert_str((screen.find_child("RecapEpisodeEnglish", true, false) as Label).text).is_equal("S2 · EP 5 · Golmok Pocha")
	assert_str(screen.who_text()).is_equal("김지호 Kim Ji-ho")  # her name tag, in Hangul too
	assert_str(screen.quote_text()).is_equal("“I quit today, and I'm glad.”  — Ji-ho")  # (the line the PD pinned, under its beat)
	assert_str(screen.style_name()).is_equal("makjang")
	assert_str((screen.find_child("RecapTitle", true, false).get_child(0) as Label).text).is_equal(str(Story.RECAP_STYLES["makjang"]["title"]))
	assert_object(screen.find_child("RecapSticker", true, false)).is_not_null()  # and last time's big moment, stuck on
	(screen.find_child("RecapSkip", true, false) as Button).pressed.emit()
	assert_bool(ended[0]).is_true()



## The music under "Previously on…": the style's tune over the night's music, logged and in the
## stats, handed back on the title card's theme; never taking back a tune that isn't its own.
func test_the_recap_has_music_under_it() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	scene._music.back("the test")
	DebugLog.everything_to_console = true
	DebugLog.printed = []
	scene._next_episode.recap_music_in("melodrama")
	DebugLog.everything_to_console = false
	assert_str(scene._music.over_tune).is_equal("canon")
	assert_str(str(scene._before_night["recap_music"])).is_equal("canon (melodrama)")
	assert_bool(DebugLog.printed.any(func(l): return str(l).contains("music under the melodrama recap: canon"))).is_true()
	scene._next_episode.recap_sting("theme", false)  # (the title card)
	assert_str(scene._music.over_tune).is_equal("")
	scene._music.over("nocturne", "the PD's pick")
	scene._next_episode.recap_music_out("Previously on… ended")
	assert_str(scene._music.over_tune).is_equal("nocturne")  # (not the recap's: left playing)
	scene._music.back("the test")


func test_waits_belong_to_the_tent_and_stop_when_the_bar_closes() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	assert_bool(scene._closed()).is_false()
	# A pause is the tent's own timer (gone with the tent, so the wait can't come back to it).
	var timers_before: int = scene.get_children().filter(func(c): return c is Timer).size()
	var timer: Timer = scene._timer(60.0)
	assert_object(timer.get_parent()).is_same(scene)
	assert_int(scene.get_children().filter(func(c): return c is Timer).size()).is_equal(timers_before + 1)
	timer.stop()
	timer.queue_free()
	# Closing the bar: anything that was waiting sees it, and stops.
	scene._stopped = true
	assert_bool(scene._closed()).is_true()
	scene._stopped = false


func test_the_autopilot_pd_plays_a_card_when_its_due() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	assert_object(scene._autopilot).is_null()  # (a player's at the desk: no autopilot)
	scene._autopilot = Autopilot.new("a test night")
	scene._pd.hand = ["power_goes", "rain", "phone"]
	scene._autopilot.plan(["power_goes"], scene._clock)
	scene._autopilot.schedule[0]["at"] = scene._clock  # (due now)
	scene._autopilot_tick()
	assert_bool(scene._pd.played.has("power_goes")).is_true()
	assert_str(_transcript(runner)).contains("(Autopilot PD plays The power goes.)\n\nThe tent's lights go out")  # (said first, then what happens)
	assert_int(int(scene._stats.autopilot["cards"])).is_equal(1)
	assert_str(scene._stats.panel_text(0, 0)).contains("Autopilot PD (an autoplay batch): cards played 1")
	assert_array(scene._autopilot.schedule).is_empty()  # (played: not again)
	# A card nobody's here for isn't played (or said to be), and is tried again later.
	scene._autopilot.plan(["phone"], scene._clock)
	scene._autopilot.schedule[0]["at"] = scene._clock
	scene._autopilot_tick()
	assert_bool(scene._pd.played.has("phone")).is_false()
	assert_str(_transcript(runner)).not_contains("Autopilot PD plays A phone rings")
	assert_float(float(scene._autopilot.schedule[0]["at"])).is_greater(scene._clock)


## The crew pins a big moment's line as it happens, once (3 Dec: pinning at random, its cut never
## beat the writers').
func test_the_autopilot_pd_pins_a_big_moment() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	scene._autopilot = Autopilot.new("a test night")
	var k: int = scene._said_line("Kim Ji-ho", "I quit my job today. I'm opening a bakery.")
	scene._event("big_moment", {"who": "Kim Ji-ho", "mood": "shock", "said": "I quit my job today. I'm opening a bakery."})
	await await_idle_frame()
	assert_bool(scene._pd.pins.any(func(p): return int(p["id"]) == k)).is_true()
	assert_str(_transcript(runner)).contains("Autopilot PD pins Ji-ho's big moment")
	# The same again (a second check of it) doesn't unpin it.
	scene._event("big_moment", {"who": "Kim Ji-ho", "mood": "shock", "said": "I quit my job today. I'm opening a bakery."})
	await await_idle_frame()
	assert_bool(scene._pd.pins.any(func(p): return int(p["id"]) == k)).is_true()


## Someone's moment for a card: now, or waiting its turn ("" if neither).
func _moment_for(guest: Variant, card: String) -> String:
	if guest.plant_card == card and guest.plant_moment != "":
		return guest.plant_moment
	for entry in guest.plant_queue:
		if str(entry["card"]) == card:
			return str(entry["moment"])
	return ""


func test_whoever_a_card_just_happened_to_gets_the_next_turn() -> void:
	# 19 Nov: 0 of 5 texts taken up (a newcomer arrived first, and the moment had gone).
	var runner := await _open_bar()
	var scene = runner.scene()
	Hooks.stay_minutes_override = 600
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 1)).is_true()
	var guest = scene._guests[0]
	assert_object(scene._struck_by_card()).is_null()
	guest.plant_moment = "Their phone's just buzzed: a text from a number that isn't in their phone."
	guest.card_turn = false
	assert_object(scene._struck_by_card()).is_same(guest)
	guest.card_turn = true  # (turned to once: not again for the same card)
	assert_object(scene._struck_by_card()).is_null()
	scene._plant_on(guest, "text", "A text.", "a text")
	assert_int(guest.plant_queue.size()).is_equal(1)  # (waiting behind the first: 26 Nov, it wiped it out)
	assert_str(guest.plant_moment).contains("isn't in their phone")
	assert_int(int(scene._stats.cards_waited.get("text", 0))).is_equal(1)
	assert_str(CardSlots.use_plant(guest)).is_equal("text")
	assert_bool(guest.card_turn).is_false()  # (a new card: a new turn)
	assert_object(scene._struck_by_card()).is_same(guest)
	CardSlots.use_plant(guest)


func test_a_cards_line_is_in_the_notes() -> void:
	# 22 Nov: whether a card was taken up could only be worked out from the transcripts.
	var runner := await _open_bar()
	var scene = runner.scene()
	DebugLog.everything_to_console = true
	DebugLog.printed = []
	scene._log_card_line("Hwang Ji-yoon", "plant_ex_walks_past", false, "I'll get you a glass, how's your beer?", "in a chat with Kang Tae-oh")
	scene._log_card_line("Hwang Ji-yoon", "pour", true, "Here, let me top you up.", "in a chat with Kang Tae-oh")  # (not a card: no note)
	DebugLog.everything_to_console = false
	var notes: Array = DebugLog.printed.filter(func(l): return str(l).begins_with("Plants:"))
	DebugLog.printed = []
	assert_int(notes.size()).is_equal(1)
	assert_str(str(notes[0])).contains("Hwang Ji-yoon's line on the ex_walks_past card, in a chat with Kang Tae-oh: not taken up").contains("how's your beer")


func test_a_worn_phrase_is_let_through_after_two_tries() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	for i in 3:
		scene._stats.record_line("I'm here to drown my sorrows.")
	var offline: bool = scene._ai.offline
	scene._ai.offline = false
	var line := {"line": "Drowning my sorrows again, then."}
	assert_str(scene._validate_line(line, "Kim", "", [], [], {})).contains("said a lot tonight")
	assert_str(scene._validate_line(line, "Kim", "", [], [], {})).contains("said a lot tonight")
	assert_str(scene._validate_line(line, "Kim", "", [], [], {})).is_empty()  # (third time: better said again than the chat given up)
	assert_int(scene._stats.worn_let_through).is_equal(1)
	assert_str(scene._validate_line(line, "Kim", "", [], [], {})).contains("said a lot tonight")  # (and counting again from there)
	scene._ai.offline = offline


func test_the_owner_works_the_stove_and_talks_from_there() -> void:
	# 19 Nov: they walked over to whoever they talked to, every time, and never stirred the pot.
	var runner := await _open_bar()
	var scene = runner.scene()
	Hooks.stay_minutes_override = 600
	_crowd(scene, 2)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 2 and scene._guests.all(func(g): return not g.walk.is_running()))).is_true()
	var guest = scene._guests[0]
	scene._errands = {}
	scene._kitchen_part.queue.clear()
	# Nothing to cook or carry: over to whoever they're talking to.
	scene._attending = guest
	scene._place_owner()
	assert_str(scene._owner_why).is_equal("talk")
	assert_float(scene._owner_heading).is_equal(scene._beside(guest))
	# Something on the stove: they stay at it, and talk from there (told once, till they come over).
	scene._kitchen_part.put_on(guest, ["tteokbokki"], scene._clock)
	scene._place_owner()
	assert_str(scene._owner_why).is_equal("stove")
	assert_float(scene._owner_heading).is_equal(scene.OWNER_HOME_X)
	guest.heard_from_stove = false
	scene._attend(guest, false)
	scene._attend(guest, false)
	assert_int(guest.transcript.filter(func(e): return str(e.get("action", "")).contains("talks to you from there")).size()).is_equal(1)
	assert_float(scene._owner_heading).is_equal(scene.OWNER_HOME_X)  # (still at the stove)
	# Their hands first: a dish carried over, then back to the stove.
	scene._errand(guest, "carry")
	assert_float(scene._owner_heading).is_equal(scene._beside(guest))
	assert_str(scene._owner_why).is_equal("carry")
	scene._errand_done("carry")
	assert_float(scene._owner_heading).is_equal(scene.OWNER_HOME_X)
	# A pour is over and back in a moment; settling up outranks talk but not a dish.
	scene._errand(scene._guests[1], "pour", 0.05)
	assert_float(scene._owner_heading).is_equal(scene._beside(scene._guests[1]))
	scene._count_owner(0.1)
	scene._place_owner()
	assert_float(scene._owner_heading).is_equal(scene.OWNER_HOME_X)
	scene._errand(scene._guests[1], "settle")
	scene._errand(guest, "carry")
	assert_str(scene._owner_spot()[1]).is_equal("carry")
	scene._errand_done("carry")
	assert_str(scene._owner_spot()[1]).is_equal("settle")
	scene._errand_done("settle")
	# Counted, and in the stats.
	assert_int(int(scene._stats.owner_trips.get("carry", 0))).is_greater_equal(2)
	assert_int(int(scene._stats.owner_trips.get("talk", 0))).is_greater_equal(1)
	assert_int(scene._stats.from_the_stove).is_greater_equal(1)
	assert_str(scene._stats.panel_text(0, 0)).contains("The owner: at the stove")
	scene._kitchen_part.queue.clear()


func test_a_regular_is_asked_how_it_went_and_what_they_said_is_known_by_who_heard() -> void:
	Hooks.memories = true
	var runner := await _open_bar()
	var scene = runner.scene()
	var regular := _a_regular()
	Memories.add_thread(regular, "a job interview on Monday", scene._night_number - 3)
	Game.bar["regulars"] = [regular]
	# Coming in: the owner has it on their mind (once), and it's counted.
	var guest := Visit.Guest.new()
	guest.arrived = "9:00pm"
	var customer: Dictionary = await scene._regulars_here.regular_tonight(regular, guest)
	assert_str(guest.thread_moment).contains("a job interview on Monday").contains("3 nights ago")
	assert_int(int(Memories.open_thread(regular)["asked"])).is_equal(1)
	assert_int(int(scene._stats.threads.get("asked", 0))).is_equal(1)
	# Leaving: how it went (said to the owner) closes it; something new (said only in a chat) opens
	# another, and what they said there is known only by whoever was in the chat.
	guest.customer = customer
	guest.first_order = ["soju"]
	guest.arrived_minutes = int(scene._clock)
	guest.transcript = [{"speaker": "Choi Hye-rin", "text": "The interview went well, I start next week!"}]
	guest.chat_lines = [{"speaker": "Choi Hye-rin", "text": "Between us, my dentist appointment on Friday has me dreading it.", "heard_by": ["kang-da-eun-1"]}]
	CannedAi.scripted = [{"owner_remembers": "She got the job.", "they_remember": "The owner cheered.", "night": "loved it", "towards_owner": "warmer",
		"followed_up": "the interview went well", "coming_up": "a dentist appointment on Friday", "worry": "dreading the dentist"}]
	await scene._regulars_here.after_visit(guest)
	var threads: Array = regular["threads"]
	assert_bool(bool(threads[0]["open"])).is_false()
	assert_str(str(threads[0]["outcome"])).is_equal("the interview went well")
	assert_str(str(Memories.open_thread(regular)["text"])).is_equal("a dentist appointment on Friday")
	assert_array(regular["facts"]["worry"]["known_by"]).is_equal(["kang-da-eun-1"])  # (not the owner: she said it in a chat)
	assert_bool(scene._regular_facts(regular)["facts"].has("worry")).is_false()  # (so the owner's prompt doesn't know it)
	assert_int(int(Bonds.with_owner(Game.bar, str(regular["id"]))["warmth"])).is_equal(1)
	assert_str(scene._stats.memory_text()).contains("heard how it went 1").contains("opened 1").contains("worry 1").contains("in a chat 1")


func test_a_line_that_contradicts_what_they_have_said_is_sent_back() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	var owner_name := str(scene._owner["name"])
	var family := str(scene._owner["family"])
	scene._owner["family"] = "widowed young; a grown daughter in Daejeon"
	var offline: bool = scene._ai.offline
	scene._ai.offline = true  # (the worn-out phrases aside)
	assert_str(scene._validate_line({"line": "My husband's picking me up later."}, owner_name, "", [], [], {})).contains("is widowed")
	assert_str(scene._validate_line({"line": "My husband used to sit right there."}, owner_name, "", [], [], {})).is_empty()
	scene._ai.offline = offline
	scene._owner["family"] = family


func test_regulars_who_chatted_remember_each_other_at_closing() -> void:
	Hooks.memories = true
	var runner := await _open_bar()
	var scene = runner.scene()
	var first := _a_regular()
	var second := _a_regular()
	second.merge({"id": "older", "name": "Kang Da-eun", "hangul": "강다은", "age": 33}, true)
	Game.bar["regulars"] = [first, second]
	var a := Visit.Guest.new()
	a.customer = {"name": "Choi Hye-rin", "regular_id": str(first["id"])}
	var b := Visit.Guest.new()
	b.customer = {"name": "Kang Da-eun", "regular_id": "older"}
	var chat := Visit.Chat.new()
	chat.people = [a, b]
	chat.transcript = [{"speaker": "Choi Hye-rin", "text": "My sister's wedding is next month, I'm the one making the speech."},
		{"speaker": "Kang Da-eun", "text": "My dog Bori would eat the wedding cake."}]
	scene._remember_chat(chat, "My dog Bori would eat the wedding cake.")
	scene._remember_chat(chat, "My dog Bori would eat the wedding cake.")  # (the same chat again: kept once, as it is now)
	assert_int(scene._night_chats.size()).is_equal(1)
	CannedAi.scripted = [{"first_remembers": "Da-eun's dog would eat the cake.", "second_remembers": "Hye-rin's making a wedding speech.",
		"first_fact_kind": "family", "first_fact": "her sister's getting married", "second_fact_kind": "pet", "second_fact": "a dog called Bori",
		"first_coming_up": "her sister's wedding next month", "second_coming_up": ""}]
	await scene._regulars_here.regulars_remember_each_other()
	var bond := Bonds.find(Game.bar, str(first["id"]), "older")
	assert_str(str(Bonds.memories_by(bond, "older")[0]["text"])).contains("wedding speech")
	assert_array(second["facts"]["pet"]["known_by"]).is_equal([str(first["id"])])
	assert_str(str(Memories.open_thread(first, "older")["text"])).contains("wedding")
	assert_str(scene._stats.memory_text()).contains("regulars remembered each other 1").contains("and 1 to another regular")


func test_a_line_is_told_who_the_speaker_knows_here_from_their_side() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	var first := _a_regular()
	var second := _a_regular()
	second.merge({"id": "older", "name": "Kang Da-eun", "hangul": "강다은", "age": 33}, true)
	Game.bar["regulars"] = [first, second]
	Memories.learn_fact(first, "family", "widowed last year", 2, [Bonds.OWNER])
	var bond := Bonds.between(Game.bar, str(first["id"]), "older")
	Bonds.meet(bond, 2)
	Bonds.learn_name(bond, str(first["id"]))
	var a := Visit.Guest.new()
	a.customer = {"name": "Choi Hye-rin", "regular_id": str(first["id"])}
	var b := Visit.Guest.new()
	b.customer = {"name": "Kang Da-eun", "regular_id": "older"}
	var told: String = scene._who_you_know(a, [a, b])
	assert_str(told).contains("What Choi Hye-rin has said about themselves before (keep to it): family: widowed last year.")
	assert_str(told).contains("WHO CHOI HYE-RIN KNOWS HERE").contains("Kang Da-eun: acquaintance")
	assert_str(scene._who_you_know(b, [a, b])).contains("the pharmacist (name not known)")  # (her side: she never heard his name)
	assert_str(scene._who_you_know(Visit.Guest.new(), [a, b])).is_empty()  # (someone new knows nobody)
	assert_int(scene._stats.who_you_know).is_equal(2)


func test_close_regulars_sit_together_wave_each_other_over_and_get_the_last_odeng() -> void:
	Hooks.stay_minutes_override = 600
	var runner := await _open_bar()
	var scene = runner.scene()
	var first := _a_regular()
	var second := _a_regular()
	second.merge({"id": "older", "name": "Kang Da-eun", "hangul": "강다은", "age": 33}, true)
	Game.bar["regulars"] = [first, second]
	var bond := Bonds.between(Game.bar, str(first["id"]), "older")
	bond["meetings"] = 5
	bond["close"] = true
	Bonds.learn_name(bond, str(first["id"]))
	Bonds.between(Game.bar, Bonds.OWNER, "older")["meetings"] = Bonds.OWNER_CLOSE  # (close with the owner too)
	scene._arrive(scene._clock, str(first["id"]))
	assert_bool(await _wait_until(func(): return scene._guests.size() == 1)).is_true()
	scene._arrive(scene._clock, "older")
	assert_bool(await _wait_until(func(): return scene._guests.size() == 2)).override_failure_message("she never sat down").is_true()
	var a = scene._guest_named("Choi Hye-rin")
	var b = scene._guest_named("Kang Da-eun")
	assert_int(absi(int(a.seat) - int(b.seat))).is_equal(1)  # the stool next to her friend
	assert_str(_transcript(runner)).contains("Choi Hye-rin spots Kang Da-eun ducking in and waves Da-eun over.")
	assert_bool(b.transcript.any(func(e): return str(e.get("action", "")).contains("waves you over"))).is_true()
	assert_int(int(scene._stats.closeness.get("sat_by_a_friend", 0))).is_equal(1)
	assert_int(int(scene._stats.closeness.get("waved_over", 0))).is_equal(1)
	# The owner's kept the last of the odeng back for a close regular (now and then): on the house.
	var bill: int = Orders.bill(b.order)
	for _try in 40:
		if int(scene._stats.closeness.get("saved_for_them", 0)) > 0:
			break
		scene._saved_for_them(b)
	assert_int(int(scene._stats.closeness.get("saved_for_them", 0))).is_greater_equal(1)
	assert_bool(b.served.has("odeng")).is_true()
	assert_int(Orders.bill(b.order)).is_equal(bill)
	assert_str(_transcript(runner)).contains("the last of the pot, kept back for them. On the house.")
	scene._saved_for_them(a)  # (not close with the owner: never)
	assert_bool(a.served.has("odeng") and not a.order.has("odeng")).is_false()
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


func test_two_people_come_in_together_sit_together_talk_and_settle_the_bill() -> void:
	Hooks.stay_minutes_override = 600
	Hooks.order_together_roll = 0.0  # (one orders for both)
	var runner := await _open_bar()
	var scene = runner.scene()
	scene._arrive_together(scene._clock, "couple")
	assert_int(scene._seats_for_next()).is_equal(2)  # (they wait for two stools)
	assert_bool(await _wait_until(func(): return scene._guests.size() >= 1)).override_failure_message("nobody sat down").is_true()
	assert_int(scene._guests.size()).is_equal(2)  # (both at once: they walk in side by side, 19 Nov)
	assert_bool(await _wait_until(func(): return not scene._greeting)).is_true()
	var a = scene._guests[0]
	var b = scene._guests[1]
	assert_int(absi(int(a.seat) - int(b.seat))).is_equal(1)  # side by side
	assert_bool(scene._came_together(a, b)).is_true()
	assert_bool(scene._close(a, b)).is_true()  # (a couple: close)
	# Greeted and ordering together: one welcome, one line ordering for both, both served.
	assert_bool(await _wait_until(func(): return not a.order.is_empty() and not b.order.is_empty())).override_failure_message("not both served").is_true()
	assert_int(int(scene._stats.groups.get("welcomed_together", 0))).is_equal(1)
	assert_int(int(scene._stats.groups.get("ordered_together", 0))).is_equal(1)
	assert_bool(b.transcript.any(func(e): return str(e.get("action", "")).contains("ordered for both of them"))).is_true()
	assert_bool(b.transcript.any(func(e): return str(e.get("action", "")).contains("welcomed them in together"))).is_true()
	assert_str(scene._stats.groups_text()).contains("welcomed together 1, one ordered for all 1")
	assert_str(_transcript(runner)).contains("Two people duck under the tarp together.").contains("a couple out together")
	assert_bool(a.transcript.any(func(e): return str(e.get("action", "")).contains("came in with %s, their partner" % b.customer["name"]))).is_true()
	assert_int(int(scene._stats.captions.get("couple", 0))).is_equal(1)  # 커플 등장! on TV
	assert_str(scene._chat_notes(_chat_of(a, b))).contains("came in together")
	# Talking: they get talking to each other first.
	var spell: Dictionary = scene._counter_chats.choose_spell([a, b, ], null, null)
	if spell["chat"] != null and bool(spell["started"]):
		assert_bool(spell["chat"].people.has(a) and spell["chat"].people.has(b)).is_true()
	# The bill: a fight, kawi-bawi-bo, the loser pays for both; together it's both bills.
	a.order = ["soju"]
	b.order = ["beer", "tteokbokki"]
	a.together["pay"] = "fight"
	var both: int = Orders.bill(a.order) + Orders.bill(b.order)
	var first: int = scene._bill_for(a)
	var second: int = scene._bill_for(b)
	assert_int(first + second).is_equal(both)  # (whoever loses the fight: 19 Nov, on GitHub, the loser was the second to go, and paid the first one's twice)
	assert_bool(first == 0 or second == 0).is_true()
	for loser in 2:  # (both ways round, whoever goes first)
		var group := {"kind": "couple", "pay": "fight", "names": [str(a.customer["name"]), str(b.customer["name"])], "settled": true, "payer": str([a, b][loser].customer["name"])}
		a.together = group
		b.together = group
		assert_int(scene._bill_for(a) + scene._bill_for(b)).override_failure_message("%s paid" % group["payer"]).is_equal(both)
	assert_str(_transcript(runner)).contains("The bill fight! Kawi, bawi, bo")
	assert_int(int(scene._stats.groups.get("paid_fight", 0))).is_equal(1)
	assert_int(int(scene._stats.captions.get("bill_fight", 0))).is_equal(1)
	assert_str(scene._stats.groups_text()).contains("couple 1").contains("a bill fight 1")
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


## Stage 7 (the owner's the bottleneck): someone new isn't kept waiting for the owner's chat to
## finish. They're welcomed, sit down and order alongside it; the owner stays where they are, still
## busy with their chat, and comes over for a first proper word later.
func test_someone_new_is_greeted_alongside_the_owners_chat() -> void:
	Hooks.greet_alongside = true
	Hooks.stay_minutes_override = 600
	var runner := await _open_bar()
	var scene = runner.scene()
	assert_bool(await _wait_until(func(): return not scene._owner_working)).is_true()
	scene._owner_working = true  # (the owner's busy: in a chat, say)
	var busy_with = scene._attending
	scene._arrive(scene._clock)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 1 and not scene._guests[0].order.is_empty() and not scene._greeting_alongside)).override_failure_message("not greeted alongside").is_true()
	var guest = scene._guests[0]
	assert_int(scene._stats.greeted_alongside).is_equal(1)
	assert_bool(scene._owner_working).is_true()  # (still the chat's: nothing ended it)
	assert_object(scene._attending).is_same(busy_with)  # (the owner never went over)
	assert_bool(guest.quick_greeting).is_true()  # (their first proper word comes later)
	assert_str(scene._stats.panel_text(0, 0)).contains("greeted alongside a chat 1")
	# The owner's free again: over they come.
	scene._owner_working = false
	assert_bool(await _wait_until(func(): return scene._attending == guest)).override_failure_message("the owner never came over").is_true()
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


## Stage 7 again (6 Dec): someone greeted alongside frees the door as they sit down, not once
## they've ordered, so the next one in isn't kept waiting on the first's AI calls; and the owner
## doesn't go over to them while their order's still coming.
func test_the_door_is_free_while_someone_greeted_alongside_orders() -> void:
	Hooks.greet_alongside = true
	Hooks.stay_minutes_override = 600
	var runner := await _open_bar()
	var scene = runner.scene()
	assert_bool(await _wait_until(func(): return not scene._owner_working)).is_true()
	scene._owner_working = true  # (the owner's busy: in a chat, say)
	Ai.canned_think_seconds = 0.3  # (their order takes a while)
	scene._arrive(scene._clock)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 1)).override_failure_message("never sat down").is_true()
	var guest = scene._guests[0]
	assert_array(guest.first_order).is_empty()  # (still ordering)
	assert_bool(scene._greeting_alongside).is_false()  # (the door's free for the next one)
	assert_object(scene._left_alone_longest()).is_null()  # (nobody for the owner to go over to yet)
	Ai.canned_think_seconds = 0.0
	assert_bool(await _wait_until(func(): return not guest.first_order.is_empty())).override_failure_message("never ordered").is_true()
	assert_object(scene._left_alone_longest()).is_same(guest)
	_time_up(scene)
	scene._owner_working = false
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


## Threes (5 Dec; no fours, with five stools): only when there's room for three now, or they walk on
## (no clogging); then side by side, welcomed together, one ordering for all, and the bill adding up
## whoever goes first.
func test_three_come_in_together_only_with_room_for_three() -> void:
	Hooks.stay_minutes_override = 600
	Hooks.order_together_roll = 0.0
	var runner := await _open_bar()
	var scene = runner.scene()
	assert_bool(await _wait_until(func(): return not scene._owner_working)).is_true()
	scene._greeting = true  # (someone's being greeted: no room to wait)
	scene._arrive_together(scene._clock, "nurses")
	scene._greeting = false
	assert_bool(scene._waiting.is_empty()).is_true()
	assert_str(_transcript(runner)).contains("no room for three together, and walk on")
	scene._arrive_together(scene._clock, "nurses")
	assert_int(scene._seats_for_next()).is_equal(3)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 3 and scene._guests.all(func(g): return not g.order.is_empty()))).override_failure_message("the three never settled in").is_true()
	var seats: Array = scene._guests.map(func(g): return int(g.seat))
	seats.sort()
	assert_int(seats[2] - seats[0]).is_equal(2)  # (side by side)
	assert_bool(scene._came_together(scene._guests[0], scene._guests[2])).is_true()
	assert_int(int(scene._stats.groups.get("welcomed_together", 0))).is_equal(1)
	assert_int(int(scene._stats.groups.get("ordered_together", 0))).is_equal(1)
	assert_str(scene._stats.groups_text()).contains("nurses 1").contains("threes walked on (no room) 1")
	# The bill: a fight, three ways; whoever goes first, it all adds up.
	var all: Array = scene._guests.duplicate()
	var names: Array = all.map(func(g): return str(g.customer["name"]))
	assert_int(names.filter(func(n): return names.count(n) > 1).size()).override_failure_message(str(names)).is_equal(0)  # (three names: the third never gets the second's)
	var total := 0
	for each in all:
		total += Orders.bill(each.order)
	for first_out in 3:
		var group := {"kind": "nurses", "pay": "fight", "names": names.duplicate(), "settled": false, "payer": "", "size": 3}
		for each in all:
			each.together = group
		var paid := 0
		for k in 3:
			paid += scene._bill_for(all[(first_out + k) % 3])
		assert_int(paid).override_failure_message("%s went first, %s paid" % [names[first_out], group["payer"]]).is_equal(total)
	assert_str(_transcript(runner)).contains("all grab for the bill")
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


func test_regression_the_second_of_a_pair_never_gets_the_firsts_name() -> void:
	# On GitHub (26 Nov) a couple were both invented before either sat down, and only the names
	# at the counter were taken, so the second could get the first's: then each was the payer,
	# and each paid their own.
	var runner := await _open_bar()
	var scene = runner.scene()
	var with := {"kind": "couple", "name": "Kim Seo-yeon", "gender": "woman", "age_range": "20s"}
	var taken: Array = scene._names_taken(with)
	assert_bool(taken.has("Kim Seo-yeon")).is_true()
	assert_bool(taken.has(str(scene._owner["name"]))).is_true()
	assert_int(taken.count("Kim Seo-yeon")).is_equal(1)
	assert_bool(scene._names_taken().has("Kim Seo-yeon")).is_false()  # (someone on their own: only who's here)


func _chat_of(a, b):
	var chat := Visit.Chat.new()
	chat.people = [a, b]
	return chat


func test_two_who_came_in_together_wait_for_two_stools_and_split_or_carry_the_bill() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	Hooks.run_clock = false
	# Waiting: two stools needed for the first, one for the second.
	var group := {"kind": "colleagues", "pay": "one_pays", "names": [], "seated": 0, "settled": false, "payer": ""}
	scene._waiting = [scene._clock, scene._clock]
	scene._waiting_who = ["", ""]
	scene._waiting_group = [group, group]
	assert_int(scene._seats_for_next()).is_equal(2)
	group["called"] = 1
	assert_int(scene._seats_for_next()).is_equal(1)
	scene._waiting.clear()
	scene._waiting_who.clear()
	scene._waiting_group.clear()
	# One pays for both, whoever goes first: the other's bill is carried to the payer.
	var a := Visit.Guest.new()
	a.customer = {"name": "Kim Ji-ho"}
	a.order = ["soju"]
	var b := Visit.Guest.new()
	b.customer = {"name": "Park Min-su"}
	b.order = ["beer"]
	var paying := {"kind": "sunbae", "pay": "one_pays", "names": ["Kim Ji-ho", "Park Min-su"], "settled": false, "payer": ""}
	a.together = paying
	b.together = paying
	assert_int(scene._bill_for(b)).is_equal(0)  # (Min-su goes first: the sunbae, Ji-ho, pays)
	assert_str(str(paying["payer"])).is_equal("Kim Ji-ho")
	assert_int(scene._bill_for(a)).is_equal(Orders.bill(["soju"]) + Orders.bill(["beer"]))
	assert_str(_transcript(runner)).contains("Kim Ji-ho pays for both of them.")
	var splitting := {"kind": "couple", "pay": "split", "names": ["Kim Ji-ho", "Park Min-su"], "settled": false, "payer": ""}
	a.together = splitting
	b.together = splitting
	assert_int(scene._bill_for(a)).is_equal(Orders.bill(["soju"]))
	assert_int(scene._bill_for(b)).is_equal(Orders.bill(["beer"]))
	assert_str(_transcript(runner)).contains("split the bill")
	Hooks.run_clock = true


func test_close_regulars_come_in_as_a_pair_and_new_pairs_who_both_stay_on_come_in_together_again() -> void:
	Hooks.stay_minutes_override = 600
	Hooks.groups = true
	var runner := await _open_bar()
	var scene = runner.scene()
	var first := _a_regular()
	var second := _a_regular()
	second.merge({"id": "older", "name": "Kang Da-eun", "hangul": "강다은", "age": 33}, true)
	Game.bar["regulars"] = [first, second]
	scene._regulars_due = [{"time": scene._clock, "id": str(first["id"])}, {"time": scene._clock + 5.0, "id": "older", "with": str(first["id"])}]
	scene._regulars_arrive()
	assert_bool(await _wait_until(func(): return scene._guests.size() == 2 and not scene._greeting)).override_failure_message("they never both sat down").is_true()
	assert_bool(scene._came_together(scene._guests[0], scene._guests[1])).is_true()
	assert_str(_transcript(runner)).contains("Kang Da-eun comes in with them.")
	# At closing: they're bonded as coming in together (and close).
	Bonds.forget(Game.bar, "older")
	scene._bond_tonights_pairs()
	var bond := Bonds.find(Game.bar, str(first["id"]), "older")
	assert_bool(bool(bond.get("together", false))).is_true()
	assert_bool(bool(bond.get("close", false))).is_true()  # (two regulars who are friends: close)
	assert_str(str(bond["how"])).contains("came in together")
	Hooks.groups = false
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


func test_the_crew_run_it_from_the_menu_locked_until_its_stopped_and_handed_back() -> void:
	Autoplay.folder = "user://test_crew_visit/"
	var runner := await _open_bar()
	var scene = runner.scene()
	var badge: Button = runner.find_child("CrewBadge", true, false)
	assert_bool(badge.visible).is_false()  # (nobody's running it: no badge)
	scene._options_button.button_pressed = true  # the menu
	assert_bool((runner.find_child("CrewStart", true, false) as Button).disabled).is_false()  # (the night's open: they can take over)
	assert_str((runner.find_child("CrewLabel", true, false) as Label).text).contains("Let the crew run it")
	scene._on_crew_start(2)
	assert_object(Game.autoplay).is_not_null()
	assert_bool(Game.autoplay.from_command_line).is_false()
	assert_bool(scene._options_button.button_pressed).is_false()  # (the menu closes)
	# The badge, and what's locked while they're running it.
	assert_bool(badge.visible).is_true()
	assert_str(badge.text).contains("CREW RUNNING").contains("NIGHT 1 OF 2")
	# Every hover of theirs is a card (3 Dec: as the top bar's and the desk's), and counted.
	assert_str(str(badge.card["title"])).is_equal("The crew are running it")
	assert_str(str(badge.card["subtitle"])).is_equal("Night 1 of 2.")
	assert_str(str(badge.card["note"])).is_equal("Click to stop them.")
	for id in ["CrewLabel", "CrewNights", "CrewStart", "CrewStop"]:
		assert_bool(runner.find_child(id, true, false).card.is_empty()).override_failure_message(id + " has no card").is_false()
	assert_object(badge._make_custom_tooltip("")).is_not_null()
	assert_object(runner.find_child("CrewNights", true, false)._make_custom_tooltip("")).is_not_null()
	assert_str(scene._stats.top_bar_text()).contains("the crew's 1 (their menu row 1)")
	assert_object(scene._autopilot).is_not_null()  # (the desk's theirs: what's left of tonight's hand, from now)
	for planned in scene._autopilot.schedule:
		assert_float(float(planned["at"])).is_greater(scene._clock)
	assert_bool(scene._pd.crew_running).is_true()
	assert_bool(scene._leave_button.visible).is_false()
	assert_bool(scene._reading_toggle.disabled).is_true()
	var card := str(scene._pd.hand[0])
	scene._pd.press(card)  # (a click on a card: nothing)
	assert_bool(scene._pd.played.has(card)).is_false()
	assert_str(_transcript(runner)).contains("(The crew take over for 2 nights, at ")
	assert_str(scene._stats.panel_text(0, 0)).contains("The crew ran it (from the menu): night 1 of 2 · took over at ")
	# Closing the bar asks how to stop them; keeping going changes nothing.
	scene._on_leave_pressed()
	assert_bool((runner.find_child("CrewStopDialog", true, false) as AcceptDialog).visible).is_true()
	scene._crew.choose(&"")
	assert_object(Game.autoplay).is_not_null()
	assert_bool(scene._closing_early).is_false()
	# After tonight: still running, its last night.
	scene._crew.choose(&"after_tonight")
	assert_object(Game.autoplay).is_not_null()
	assert_str(badge.text).contains("LAST NIGHT")
	# Now: tonight's the player's from here.
	var auto = Game.autoplay
	scene._crew.choose(&"now")
	assert_object(Game.autoplay).is_null()
	assert_bool(badge.visible).is_false()
	assert_object(scene._autopilot).is_null()
	assert_bool(scene._pd.crew_running).is_false()
	assert_bool(scene._leave_button.visible).is_true()
	assert_bool(scene._reading_toggle.disabled).is_false()
	assert_str(_transcript(runner)).contains("(The crew hand the bar back: stopped by hand, after night")
	assert_str(scene._stats.panel_text(0, 0)).contains(" · stopped: taken over at ").contains(" · handed back at ")
	assert_int(auto.played.size()).is_equal(0)
	var summaries := DirAccess.get_files_at(Autoplay.folder)
	assert_int(summaries.size()).is_equal(1)
	assert_str(FileAccess.get_file_as_string(Autoplay.folder + summaries[0])).contains("from the menu. 0 of 2 nights played, stopped early: stopped by hand")
	assert_bool(FileAccess.file_exists(Autoplay.running_path())).is_false()  # (not the phone helper's: no running file)
	for file_name in summaries:
		DirAccess.remove_absolute(Autoplay.folder + file_name)
	Autoplay.folder = ""


func test_quitting_while_the_crew_run_it_asks_first() -> void:
	Autoplay.folder = "user://test_crew_quit/"
	var runner := await _open_bar()
	var scene = runner.scene()
	scene._on_crew_start(3)
	# 3 Dec: quitting just quit, and could end a long run by accident. Now it asks, as Stop does.
	scene._notification(NOTIFICATION_WM_CLOSE_REQUEST)
	var dialog := runner.find_child("CrewQuitDialog", true, false) as AcceptDialog
	assert_bool(dialog.visible).is_true()
	assert_str(dialog.dialog_text).contains("Quit after tonight").contains("tonight won't count")
	assert_bool(scene._crew._quit_after_button.visible).is_true()
	assert_bool((runner.find_child("ExitDialog", true, false) == null)).is_true()  # (not the bar's own question)
	scene._crew.choose_quit(&"")  # Keep going: nothing changes
	assert_str(str(Game.requested_scene)).is_not_equal("quit")
	assert_object(Game.autoplay).is_not_null()
	assert_str(Game.autoplay.stop_reason).is_empty()
	# After tonight: their last night, then the game quits (see _autoplay_next).
	(runner.find_child("QuitButton") as Button).pressed.emit()
	assert_bool(dialog.visible).is_true()
	scene._crew.choose_quit(&"quit_after_tonight")
	assert_bool(scene._quit_after_closing).is_true()
	assert_str(Game.autoplay.stop_reason).contains("quit by hand")
	assert_str((runner.find_child("CrewBadge", true, false) as Button).text).contains("LAST NIGHT")
	assert_str(str(Game.requested_scene)).is_not_equal("quit")
	# Quit now: the run's stopped, its summary written, and the game quits.
	scene._quit_after_closing = false
	scene._notification(NOTIFICATION_WM_CLOSE_REQUEST)
	scene._crew.choose_quit(&"quit_now")
	assert_str(str(Game.requested_scene)).is_equal("quit")
	assert_int(int(scene._stats.quit_asked["asked"])).is_equal(3)
	assert_int(int(scene._stats.quit_asked["kept_playing"])).is_equal(1)
	assert_int(int(scene._stats.quit_asked["quit_after_tonight"])).is_equal(1)
	assert_int(int(scene._stats.quit_asked["quit_now"])).is_equal(1)
	assert_str(scene._stats.panel_text(0, 0)).contains(" · stopped: quit at ")
	var summaries := DirAccess.get_files_at(Autoplay.folder)
	assert_int(summaries.size()).is_greater_equal(1)
	for file_name in summaries:
		DirAccess.remove_absolute(Autoplay.folder + file_name)
	Autoplay.folder = ""
	Game.end_autoplay()


func test_the_transcripts_toolbar_in_the_bar() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	# Over the transcript: search, All/Talk/Events, text size and Compact (transcript_view.gd).
	for id in ["TranscriptSearch", "TranscriptShow_all", "TranscriptShow_talk", "TranscriptShow_events", "TranscriptSmaller", "TranscriptBigger", "TranscriptCompact"]:
		assert_object(runner.find_child(id, true, false)).override_failure_message(id).is_not_null()
	assert_object(runner.find_child("TranscriptCatchUp", true, false)).is_not_null()
	# Each chunk knows when it was said (Compact shows it), and a line said is Talk.
	scene._show("[b]Owner:[/b] Another round?\n\n", scene._said_line("Owner", "Another round?"))
	var last: Dictionary = scene._transcript_view.chunks.back()
	assert_int(int(last["at"])).is_equal(int(scene._clock))
	assert_int(int(last["pin"])).is_greater_equal(0)
	scene._transcript_view.set_filter("talk")
	await scene._transcript_view.redraw()
	assert_str(_transcript(runner)).contains("Another round?").not_contains("opens up")
	# Used: counted in the stats (THE PD) and logged.
	assert_int(int(scene._stats.transcript_use.get("talk", 0))).is_equal(1)
	assert_str(scene._stats.panel_text(0, 0)).contains("Transcript: searched 0 (went through matches 0) · showed Talk 1, Events 0, All 0 · caught up 0 (0 new lines) · text 15")
	scene._transcript_view.set_filter("all")


func test_the_pds_camera_can_follow_the_owner() -> void:
	Hooks.stay_minutes_override = 600
	var runner := await _open_bar()
	var scene = runner.scene()
	var hover := scene._owner_node.get_node("Hover") as Control
	assert_str(hover.tooltip_text).contains("the owner of").contains("Click to follow them with the camera")
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	scene._on_owner_clicked(press)
	assert_bool(scene._camera.on_owner).is_true()
	assert_object(scene._owner_node.get_node_or_null("CameraBadge")).is_not_null()
	assert_str((runner.find_child("CameraRec") as Label).text).contains("(the owner)")
	assert_str((runner.find_child("PdDeskText") as RichTextLabel).get_parsed_text()).contains("● REC %s, the owner" % scene._owner_display())  # (the desk says so too)
	assert_str(hover.tooltip_text).contains("The camera's on them")
	assert_str(_transcript(runner)).contains("The camera follows %s, the owner." % scene._owner_display())
	assert_str(scene._owner_camera_moment).contains("noticed")  # (their moment, for their next line)
	# Their next line: they notice (once).
	var direction: String = scene._owner_on_camera("Say hello.", null)
	assert_str(direction).contains("noticed").contains("Say hello.")
	assert_str(scene._owner_camera_moment).is_empty()
	assert_int(int(scene._stats.event_counts.get("owner_noticed_camera", 0))).is_equal(1)
	# The owner's lines on camera; customers chat among themselves half as often.
	assert_bool(scene._camera.on_camera([], true)).is_true()
	assert_float(scene._camera.chat_share()).is_equal(PdCamera.OWNER_CHATS)
	assert_str(scene._stats.panel_text(0, 0)).contains("On the owner: noticed yes")
	# Clicked again, it stops; following a customer turns it off the owner.
	scene._on_owner_clicked(press)
	assert_bool(scene._camera.on_owner).is_false()
	assert_object(scene._owner_node.get_node_or_null("CameraBadge")).is_null()
	scene._on_owner_clicked(press)
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return not scene._guests.is_empty())).is_true()
	var guest = scene._guests[0]
	scene._camera_on(guest)
	assert_bool(scene._camera.on_owner).is_false()
	assert_object(scene._owner_node.get_node_or_null("CameraBadge")).is_null()
	assert_str(scene._owner_on_camera("Pour.", guest)).is_equal("Pour.")  # (off them: nothing added)


func test_the_cat_on_a_lap_keeps_them_a_bit_feeds_from_a_plate_and_hears_its_name() -> void:
	Hooks.stay_minutes_override = 600
	Hooks.cat_wanders = false
	var runner := await _open_bar()
	var scene = runner.scene()
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return not scene._guests.is_empty() and scene._guests[0].line >= 2)).is_true()
	var guest = scene._guests[0]
	var cat_name := str(Game.bar["cat"]["name"])
	# On their lap when their time's up: they can't get up yet (once).
	scene._cat_spot = "lap"
	scene._cat_with = guest
	guest.stay_left = 0.0
	assert_bool(scene._cat_keeps(guest)).is_true()
	assert_float(guest.stay_left).is_greater(0.0)
	assert_str(guest.cat_moment).contains(cat_name).contains("can't get up")
	assert_str(_transcript(runner)).contains("%s is fast asleep on their lap" % cat_name)
	assert_float(scene._cat_next).is_less_equal(CatRules.LAP_KEEPS_MINUTES)  # (it gets up before they have to)
	guest.stay_left = 0.0
	assert_bool(scene._cat_keeps(guest)).is_false()  # (once a visit)
	# A bit from their plate.
	guest.served.append("pajeon")
	scene._cat_fed(guest)
	assert_str(_transcript(runner)).contains("slips %s a bit of their" % cat_name)
	assert_str(guest.cat_moment).contains("You've just slipped %s a bit" % cat_name)
	assert_str(scene._owner_cat_moment).contains("under the counter")
	assert_bool(guest.served.has("pajeon")).is_true()  # (still theirs: a bit)
	# Its name: answered (야옹, explained on hover) or ignored, not more than once in a while.
	scene._cat_spot = "counter"
	var heard_before: int = int(scene._stats.event_counts.get("cat_answered", 0)) + int(scene._stats.event_counts.get("cat_ignored", 0))
	seed(1)
	for k in 30:
		scene._cat_heard_at = -999.0
		scene._cat_hears("%s, you rascal!" % cat_name, guest.transcript)
	var heard_after: int = int(scene._stats.event_counts.get("cat_answered", 0)) + int(scene._stats.event_counts.get("cat_ignored", 0))
	assert_int(heard_after).is_greater(heard_before)
	assert_int(heard_after - heard_before).is_less(30)  # (mostly, nothing to see)
	scene._cat_heard_at = scene._clock  # (as if it's just heard it: the loop's last call may not have; 29 Nov, a flaky 17 for 16)
	scene._cat_hears("%s!" % cat_name, guest.transcript)  # (just now: not again yet)
	assert_int(int(scene._stats.event_counts.get("cat_answered", 0)) + int(scene._stats.event_counts.get("cat_ignored", 0))).is_equal(heard_after)
	assert_str(scene._stats.panel_text(0, 0)).contains("The cat: ").contains("kept someone on their lap 1 · fed from a plate 1")
	assert_str(scene._stats.panel_text(0, 0)).contains("couldn't leave: the cat asleep on their lap").contains("slipped the cat some")


func test_the_owner_can_be_clicked_behind_the_counters_rows() -> void:
	# Regression (20 Nov): the empty drinks and food rows on the counter, and the stove's row,
	# caught the clicks on the owner's chest (standing beside a stool, or at the stove).
	var runner := await _open_bar()
	var scene = runner.scene()
	for row in scene._drinks_rows + scene._food_rows + [scene._kitchen_part.stove_row]:
		assert_int((row as Control).mouse_filter).override_failure_message(str(row.name)).is_equal(Control.MOUSE_FILTER_IGNORE)
	var area := scene._owner_node.get_node("Hover") as Control
	assert_int(area.mouse_filter).is_equal(Control.MOUSE_FILTER_STOP)


func test_a_card_is_kept_in_mind_stayed_with_asked_about_later_and_said_goodbye_to() -> void:
	# 28 Nov: events getting forgotten: tonight so far in every prompt, the owner staying with it,
	# asking about it later, their goodbye; and the power cut dark for a few lines.
	var runner := await _open_bar()
	var scene = runner.scene()
	Hooks.stay_minutes_override = 600
	Hooks.recall_roll = 0.0  # (asked about half an hour on)
	_crowd(scene, 1)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 1)).is_true()
	var guest = scene._guests[0]
	assert_bool(scene._moment_now(guest).has("so_far")).is_false()
	scene._card_happens("ex_walks_past", "", [guest], "walking a dog")
	var played: Array = scene._events.of_kind("plant_played")
	assert_str(str(played[-1]["happened"])).contains("walking a dog")
	assert_str(str(scene._moment_now(guest).get("so_far", ""))).contains("TONIGHT SO FAR").contains("walking a dog")
	assert_int(scene._stats.so_far_prompts).is_greater(0)
	# Theirs tonight, and asked about once, half an hour on.
	assert_int(guest.own_cards.size()).is_equal(1)
	assert_bool(scene._recall_due(guest).is_empty()).is_true()
	scene._clock += TonightSoFar.RECALL_FROM + 1
	assert_bool(scene._recall_due(guest).is_empty()).is_false()
	var moment: String = guest.plant_moment
	guest.plant_moment = ""  # (not over a card that's just happened)
	scene._ready_recall(guest)
	guest.plant_moment = moment
	assert_str(guest.recall_moment).contains("walking a dog").contains("once")
	assert_bool(scene._recall_due(guest).is_empty()).is_true()  # (once)
	scene._recall_said(guest, "So... that ex of yours, earlier. You all right?")
	assert_array(scene._stats.recalls["ex_walks_past"]).is_equal([1, 1])
	guest.recall_moment = ""
	# The owner stays with whoever a card's just happened to, after their line on it (in the night's own
	# turns: 28 Nov, calling _talk here as well raced them on the PC).
	assert_bool(await _wait_until(func(): return not scene._stats.card_stays.is_empty())).override_failure_message("never stayed: her line %d, card %s" % [guest.line, guest.plant_card]).is_true()
	assert_int(int(scene._stats.card_stays[0])).override_failure_message("stays %s" % [scene._stats.card_stays]).is_greater_equal(1)
	# The power: dark until three lines have been said, then back on, and everyone's told.
	scene._card_happens("power_goes", "", [], "the fryer and the heater were on at once")
	assert_int(scene._lights_lines).is_equal(scene.LIGHTS_OUT_LINES)
	assert_str(str(scene._events.of_kind("plant_played")[-1]["happened"])).not_contains("back on")
	for _k in scene.LIGHTS_OUT_LINES:
		scene._line_in_the_dark()
	assert_int(scene._lights_lines).is_equal(0)
	assert_int(scene._stats.dark_lines).is_equal(scene.LIGHTS_OUT_LINES)
	assert_str(_transcript(runner)).contains("come back on")
	_time_up(scene)
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


func test_the_minute_ratings_in_the_top_bar() -> void:
	var runner := await _open_bar()
	var scene = runner.scene()
	Hooks.stay_minutes_override = 600
	var graph := runner.find_child("TopMinutesGraph") as Control
	assert_object(graph).is_not_null()
	scene._show_minutes()
	assert_bool(graph.visible).is_true()
	assert_str(graph.tooltip_text).contains(MinuteRatings.word(scene._rung()))  # (its figures on the hover: one number in the top bar, the 시청률's)
	var card := graph._make_custom_tooltip(graph.tooltip_text) as Control  # (its hover a card, with the line again, big)
	assert_object(card.find_child("HoverCardGraph", true, false)).is_not_null()
	assert_int(int(scene._stats.top_bar.get("graph", 0))).is_equal(1)
	card.free()
	assert_int(scene._minutes.samples.size()).is_greater_equal(1)
	_crowd(scene, 2)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 2)).is_true()
	var followed = scene._guests[0]
	var other = scene._guests[1]
	_click_person(scene, followed)
	# A big moment on whoever the camera's on: a bigger bump than one it isn't on.
	scene._event("big_moment", {"who": str(followed.customer["name"]), "mood": "funny", "ai_mood": "funny", "size": 4})
	scene._event("big_moment", {"who": str(other.customer["name"]), "mood": "sad", "ai_mood": "sad", "size": 4})
	var bumps: Array = scene._minutes.bumps.filter(func(b): return str(b["kind"]) == "moment")
	assert_int(bumps.size()).is_equal(2)
	assert_bool(bool(bumps[0]["camera"])).is_true()
	assert_bool(bool(bumps[1]["camera"])).is_false()
	assert_float(float(bumps[0]["height"])).is_greater(float(bumps[1]["height"]))
	# A card taken up bumps it once; one not taken up doesn't.
	scene._log_card_line(str(other.customer["name"]), "plant_phone", true, "Who's calling at this hour?", "to the owner")
	scene._log_card_line(str(other.customer["name"]), "plant_phone", true, "Still ringing.", "to the owner")
	scene._log_card_line(str(followed.customer["name"]), "plant_text", false, "More soju, please.", "to the owner")
	assert_int(scene._minutes.bumps.filter(func(b): return str(b["kind"]) == "card").size()).is_equal(1)
	# The minutes go by: the line's sampled, and the peak's the camera's moment.
	scene._clock += 3.0
	scene._tick_minutes()
	assert_str(str(scene._minutes.peak().get("why", ""))).contains("big moment")
	assert_str(graph.tooltip_text).contains("peak")
	# At 3am the peak's part of the score, and in the stats.
	scene._three_am.rate_night()
	assert_bool(scene._three_am.night_ratings["parts"].any(func(p): return str(p[0]).begins_with("the peak minute"))).is_true()
	assert_str(scene._stats.minute_ratings_text()).contains("bumps 3")


## The leak (6 Dec: every batch's memory climbed night after night, about 650 objects a night alive
## from outside the scene): once the tent's scene is gone, nothing it made is still alive: its
## parts, tonight's Night, the guests. (Resources are left out: the art's caches keep those.)
func test_a_closed_bar_leaves_nothing_behind() -> void:
	Hooks.stay_minutes_override = 600
	var scene = (load(SCENE) as PackedScene).instantiate()
	add_child(scene)
	assert_bool(await _wait_until(func(): return not scene.busy and not scene._owner.is_empty())).override_failure_message("the owner never arrived").is_true()
	scene._arrive(scene._clock)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 1 and not scene._guests[0].first_order.is_empty())).override_failure_message("nobody came in").is_true()
	var alive := {}
	for property in scene.get_property_list():
		var value = scene.get(str(property["name"]))
		if str(property["name"]) == "multiplayer":  # (the tree's own)
			continue
		if value is RefCounted and not value is Resource:
			alive[str(property["name"])] = weakref(value)
		elif value is Array:
			for k in value.size():
				if value[k] is RefCounted and not value[k] is Resource:
					alive["%s[%d]" % [property["name"], k]] = weakref(value[k])
	assert_int(alive.size()).is_greater(10)
	remove_child(scene)
	scene.queue_free()
	scene = null
	for _frame in 5:
		await get_tree().process_frame
	var kept: Array = alive.keys().filter(func(key): return alive[key].get_ref() != null)
	assert_int(PeopleArt.pictures_kept()).is_equal(0)  # (tonight's looks' pictures forgotten too)
	assert_array(kept).override_failure_message("still alive after the scene went: %s" % ", ".join(PackedStringArray(kept))).is_empty()
