extends GdUnitTestSuite
## Tests for the casting reveals while a new bar's made (docs/mockups/making-a-bar.html): each
## card's words from what was made (scripts/rules/cast_cards.gd), the board (scripts/ui/cast_board.gd:
## slammed in one at a time, onto their slots, the cast met again in the long wait, a slot hovered),
## the loading screen's captions keyed to the step (ui/loading_screen.gd working_on), and the stats.

const CastCards = preload("res://scripts/rules/cast_cards.gd")
const CastBoard = preload("res://scripts/ui/cast_board.gd")
const CatRules = preload("res://scripts/rules/cat_rules.gd")
const NightStats = preload("res://scripts/bar/night_stats.gd")

const OWNER := {"name": "Park Ji-hyun", "hangul": "박지현", "age": "45", "archetype": "Warm and Parental Ajumma", "title": "Ajumma",
	"before": "Used to run a humble noodle shop near the university. She met her late husband there.", "look": {}}
const MENU := [
	{"id": "soju", "name": "Soju", "kind": "drink"},
	{"id": "dakbal", "name": "Dakbal", "kind": "food", "signature": true},
	{"id": "gyeranmari", "name": "Gyeranmari", "kind": "food", "signature": true},
	{"id": "eomuktang", "name": "Eomuktang", "kind": "food"},
]


func _board() -> CastBoard:
	var board: CastBoard = auto_free(CastBoard.new())
	add_child(board)
	board.hold = 0.05
	board.again_hold = 0.05
	board.idle = 0.15
	board.set_slots(CastCards.slots_for(true, 2, false))
	return board


func _wait(done: Callable, seconds: float = 3.0) -> bool:
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		if done.call():
			return true
		await get_tree().process_frame
	return done.call()


func test_each_card_s_words_from_what_was_made() -> void:
	var owner_card := CastCards.owner_card(OWNER)
	assert_str(str(owner_card["tag"])).is_equal("사장님 공개!")
	assert_str(str(owner_card["facts"])).is_equal("40S · WARM AND PARENTAL AJUMMA")
	assert_str(str(owner_card["line"])).is_equal("Used to run a humble noodle shop near the university.")  # (its first sentence)
	assert_str(str(owner_card["short"])).is_equal("40s · Ajumma")
	var regular := CastCards.regular_card({"name": "Kim Sung-joon", "hangul": "김성준", "age": 55.0, "job": "Lawyer", "founding": true, "gender": "man",
		"appearance": "He stands tall, his grey hair combed over.", "usual": ["soju", "eomuktang"]}, MENU)
	assert_str(str(regular["facts"])).is_equal("50S · LAWYER · FOUNDING REGULAR")
	assert_str(str(regular["extra"])).is_equal("His usual: Soju and Eomuktang")
	var sign_card := CastCards.sign_card({"name": "Saeun Pocha", "name_meaning": "Warmth from the Sun", "look": {"hangul": "새운포차", "sign": "banner", "tarp": "striped"}})
	assert_str(str(sign_card["big"])).is_equal("새운포차")
	assert_str(str(sign_card["facts"])).is_equal("A BANNER SIGN · A STRIPED TARP")
	assert_str(str(sign_card["line"])).is_equal("“Warmth from the Sun”")
	var cat := CastCards.cat_card({"name": "Gamja", "hangul": "감자", "coat": "black", "personality": "lazy"}, CatRules.CAT_PERSONALITIES)
	assert_str(str(cat["line"])).is_equal("Lazy: sleeps most of the night.")
	assert_str(str(cat["short"])).is_equal("a black cat")
	var menu := CastCards.menu_card(MENU, "Park Ji-hyun")
	assert_str(str(menu["line"])).is_equal("Park Ji-hyun's own: Dakbal and Gyeranmari.")
	assert_str(str(CastCards.menu_card(MENU.filter(func(i): return not i.has("signature")), "")["name"])).is_equal("On the menu")  # (none yet: the first dishes)
	assert_str(CastCards.decade("x")).is_equal("")
	assert_int(CastCards.short_line("word ".repeat(60)).length()).is_less_equal(CastCards.LINE_MOST + 1)


func test_the_board_has_a_slot_for_each_thing_that_ll_be_made() -> void:
	assert_array(CastCards.slots_for(true, 2, true)).is_equal(CastCards.SLOTS)
	assert_array(CastCards.slots_for(false, 0, false)).is_equal(["owner", "sign", "cat"])  # (no menus, no regulars, no faces)
	var board := _board()
	assert_int(board.find_child("CastSlots", true, false).get_child_count()).is_equal(6)
	var slot := board.find_child("CastSlot5", true, false)
	var waiting := slot.find_child("SlotWaiting", true, false) as Label
	assert_str(waiting.text).contains("섭외 중")
	# A slot still waiting stands on a ground of its own, words readable (8 Dec: the tent's counter showed through)
	var ground := ((slot as Control).get_theme_stylebox("panel") as StyleBoxFlat).bg_color
	assert_float(ground.a).is_greater(0.9)
	assert_bool(waiting.get_theme_color("font_color") == CastBoard.Ktv.MUTED).is_true()


## 8 Dec (the user: a row over the tent's counter looked off, words ran out of the boxes).
func test_the_board_stands_clear_of_the_tent_its_words_in_their_slots() -> void:
	var board := _board()
	board.set_slots(CastCards.slots_for(true, 2, true))  # (the most: seven)
	await get_tree().process_frame
	for slot in board.find_child("CastSlots", true, false).get_children():
		var at := Rect2((slot as Control).global_position, (slot as Control).size)
		assert_float(at.end.x).is_less(540.0)  # (the tent's roof starts at 558)
		assert_float(at.end.y).is_less(960.0)  # (the status band)
		assert_bool(CastBoard.SLOTS_AREA.grow(1).encloses(at)).is_true()
		assert_bool((slot as Control).clip_contents).is_true()
		assert_int((slot as Control).mouse_filter).is_equal(Control.MOUSE_FILTER_STOP)  # (hovered, a slot shows its card)
	board.reveal(CastCards.regular_card({"name": "Kim Dae-ho", "age": 44, "job": "a very senior finance and operations manager", "look": {}}, MENU))
	assert_bool(await _wait(func(): return not board.busy())).is_true()
	await get_tree().create_timer(CastBoard.SHRINK + 0.1).timeout
	var short := board.find_child("CastSlot4", true, false).find_child("SlotShort", true, false) as Label
	assert_int(short.text_overrun_behavior).is_equal(TextServer.OVERRUN_TRIM_ELLIPSIS)
	# The bar opening: the slots let the mouse through to the left panel under them (8 Dec: a click
	# on the stats panel's PEOPLE landed on a slot as the loading screen went)
	board.stand_down()
	for slot in board.find_child("CastSlots", true, false).get_children():
		assert_int((slot as Control).mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)
	assert_float(short.size.x).is_less_equal(CastBoard.SLOT_SIZE.x - 8)  # (its trim set before its size: after, it kept the text's whole width and cut nothing; 8 Dec's stills)
	# The loading screen's captions keep off the board (its left area goes; the right and the top stay)
	var loading: LoadingScreen = auto_free(LoadingScreen.new())
	add_child(loading)
	var reel := loading.find_child("CaptionReel", true, false)
	loading.keep_clear(CastBoard.SLOTS_AREA)
	assert_int(reel.areas.size()).is_equal(2)
	for spot in reel.areas:
		assert_bool((spot as Rect2).intersects(CastBoard.SLOTS_AREA)).is_false()
	# Step in (the PD sets up the show) in the band at the foot, right of the tent, the status line clear of it
	var step_in := loading.show_step_in("📋  The PD sets up the show…  (Enter)", "LoadingSetUp")
	await get_tree().process_frame
	var button := Rect2(step_in.position, step_in.size)
	assert_float(button.position.x).is_greater(1370.0)  # (the tent ends at 1370)
	assert_float(button.position.y).is_greater(960.0)  # (the floor's edge)
	assert_bool(Rect2(Vector2.ZERO, LoadingScreen.SIZE).encloses(button)).is_true()
	var status := loading.find_child("LoadingStatus", true, false) as Control
	assert_bool(Rect2(status.position, status.size).intersects(button)).is_false()
	var long_one := loading.show_step_in("✂  The writers are cutting Episode 12…  Step in as the PD (Enter)")
	await get_tree().process_frame
	assert_float(long_one.position.y + long_one.size.y).is_less_equal(LoadingScreen.SIZE.y)  # (two lines, still on the screen)


func test_cards_slammed_in_one_at_a_time_then_onto_their_slots() -> void:
	var board := _board()
	board.reveal(CastCards.owner_card(OWNER))
	board.reveal(CastCards.cat_card({"name": "Gamja", "coat": "black", "personality": "lazy"}, CatRules.CAT_PERSONALITIES))
	board.reveal(CastCards.menu_card(MENU, "Park Ji-hyun"))
	await get_tree().process_frame
	assert_int(board.get_children().filter(func(c): return c.name.begins_with("CastCard")).size()).is_equal(1)  # (one at a time)
	assert_int(int(board.counts["queued_most"])).is_equal(3)
	assert_bool(await _wait(func(): return not board.busy())).is_true()
	await get_tree().create_timer(CastBoard.SHRINK + 0.1).timeout
	assert_str((board.find_child("CastSlot0", true, false).find_child("SlotName", true, false) as Label).text).is_equal("Park Ji-hyun")
	assert_str((board.find_child("CastSlot2", true, false).find_child("SlotName", true, false) as Label).text).is_equal("Gamja")  # (its own slot, the sign's still to come)
	assert_object(board.find_child("CastSlot1", true, false).find_child("SlotName", true, false)).is_null()
	assert_int(int(board.counts["revealed"])).is_equal(3)
	board.reveal(CastCards.owner_card(OWNER))  # (no slot left for a second owner: not shown)
	assert_bool(board.busy()).is_false()


func test_the_cast_met_again_in_the_long_wait() -> void:
	var board := _board()
	board.again_hold = 2.0
	board.reveal(CastCards.owner_card(OWNER))
	board.reveal(CastCards.menu_card(MENU, "Park Ji-hyun"))
	assert_bool(await _wait(func(): return int(board.counts.get("again", 0)) >= 1)).override_failure_message("never met the cast again").is_true()
	assert_object(board._showing).is_not_null()
	var tag := board._showing.find_child("CastTag", true, false)
	assert_str((tag.get_child(0) as Label).text).is_equal("출연진 소개 · MEET THE CAST")
	assert_object(board._showing.find_child("CastStamp", true, false)).is_null()  # (no stamp: it's booked already)


func test_a_slot_hovered_shows_its_card_again() -> void:
	var board := _board()
	board.reveal(CastCards.owner_card(OWNER))
	assert_bool(await _wait(func(): return not board.busy())).is_true()
	board.idle = 100.0
	board._hover(0, true)
	assert_object(board.find_child("CastHover", true, false)).is_not_null()
	board._hover(0, false)
	await get_tree().process_frame
	assert_object(board.find_child("CastHover", true, false)).is_null()
	board._hover(4, true)  # (a slot still waiting: nothing)
	assert_object(board.find_child("CastHover", true, false)).is_null()
	assert_int(int(board.counts["hovered"])).is_equal(1)


func test_the_crew_s_captions_say_what_it_s_on() -> void:
	var loading: LoadingScreen = auto_free(LoadingScreen.new())
	add_child(loading)
	loading.working_on("regulars")
	var reel := loading.find_child("CaptionReel", true, false)
	assert_bool(reel.lines.has(LoadingScreen.STEP_LINES["regulars"])).is_true()
	loading.working_on("")
	assert_bool(reel.lines.has(LoadingScreen.STEP_LINES["regulars"])).is_false()


func test_counted_in_the_stats() -> void:
	var stats := NightStats.new()
	stats.story["opening_steps"] = {"owner": 2.6}
	stats.story["cast_board"] = {"revealed": 7, "again": 5, "hovered": 2, "queued_most": 3}
	assert_str(NightStats.cast_board_text(stats.story["cast_board"])).is_equal("7 cards revealed, 5 shown again (meeting the cast), 2 hovered, 3 waiting at once at most")
