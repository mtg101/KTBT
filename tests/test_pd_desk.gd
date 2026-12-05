extends GdUnitTestSuite
## Tests for scripts/bar/pd_desk.gd: the PD's desk on its own, without a night (stand-ins for
## the tent's guests, and the tent's side of a card played or a spin aired recorded here).

const PdDesk = preload("res://scripts/bar/pd_desk.gd")
const PdCamera = preload("res://scripts/bar/camera.gd")
const Night = preload("res://scripts/bar/night.gd")
const Plants = preload("res://scripts/rules/plants.gd")


## Just what the desk (and the camera) look at.
class Someone:
	extends RefCounted
	var customer := {"name": "Kim Ji-ho", "gender": "female"}
	var camera_moment := ""
	var stay_left := 60.0


var _seated: Array = []
var _online := true
var _happened: Array = []  # [card, text, aimed, what] for each card the tent was told to make happen
var _aired: Array = []  # k for each spin that went out


func before_test() -> void:
	_seated = []
	_online = true
	_happened = []
	_aired = []


func _someone(named: String, stay := 60.0) -> Someone:
	var made := Someone.new()
	made.customer = {"name": named, "gender": "female"}
	made.stay_left = stay
	return made


## A desk built into a panel in the test's scene, wired to this test's stand-ins.
func _desk() -> PdDesk:
	var desk := PdDesk.new(Night.new())
	desk.now = func(): return {"open": true, "online": _online, "seated": _seated.size(), "pairable": _seated.size() >= 2, "regulars_away": 1, "weather_kind": "clear"}
	desk.guests = func(): return _seated
	desk.pair_partner = func(g): return _seated.filter(func(o): return o != g).front() if _seated.size() >= 2 else null
	desk.cat = func(): return {"name": "Nabi"}
	desk.happens = func(card, text, aimed, what): _happened.append([card, text, aimed, what])
	desk.airs = func(k, _spins, _reply, _lines, _names, _roll): _aired.append(k)
	desk.camera = PdCamera.new()
	var panel: PanelContainer = auto_free(PanelContainer.new())
	add_child(panel)
	desk.build(panel)
	var stage: Control = auto_free(Control.new())
	add_child(stage)
	desk.build_rec(stage)
	return desk


func test_a_hand_is_dealt_the_same_for_the_same_night() -> void:
	var desk := _desk()
	var hand := desk.deal("bar-1 night 3", {}, [])
	assert_int(hand.size()).is_equal(Plants.HAND)
	assert_array(_desk().deal("bar-1 night 3", {}, [])).is_equal(hand)  # (its own dice: the same night, the same hand)
	assert_array(desk.played).is_empty()
	for card in hand:
		assert_bool(desk.card_what.has(card)).is_true()  # (each card's variant, picked as it's dealt)
	assert_bool(hand.any(func(card): return Plants.is_write(card))).is_true()


func test_a_card_is_aimed_at_whoever_the_camera_is_on() -> void:
	var desk := _desk()
	var ji_ho := _someone("Kim Ji-ho")
	var min_jun := _someone("Lee Min-jun")
	_seated = [ji_ho, min_jun]
	desk.camera.follow(min_jun)
	assert_array(desk.target("phone")).is_equal([min_jun])
	assert_str(desk.aim_text("phone")).contains("Lee Min-jun").contains("the camera's on them")
	desk.camera.stop()
	var picked: Array = desk.target("phone")
	assert_array(desk.target("phone")).is_equal(picked)  # (with nobody followed, the game picks someone, and keeps to them)
	assert_str(desk.aim_text("phone")).contains("picked")
	assert_array(desk.target("rain")).is_empty()  # (the tent's: for everyone)
	assert_int(desk.target("small_world").size()).is_equal(2)  # (a pair: them and who they'd chat with)
	ji_ho.stay_left = 5.0
	min_jun.stay_left = 5.0
	assert_array(desk.target("phone")).is_empty()  # (nobody with time left for it)


func test_playing_a_card_tells_the_tent_once() -> void:
	var desk := _desk()
	desk.deal("bar-1 night 1", {}, [])
	desk.hand = ["phone", "rain", "cue_card"]
	desk.refresh()
	_seated = [_someone("Kim Ji-ho")]
	desk.refresh()
	assert_int(desk.cards.get_children().filter(func(n): return str(n.name).begins_with("Plant_")).size()).is_equal(3)
	assert_object(desk.cards.get_child(desk.cards.get_child_count() - 1)).is_same(desk.played_chip)  # (the grid's last place: "✓ Played")
	assert_str(str(desk.cards.get_node("Plant_cue_card").get_meta("kind"))).is_equal("write")  # (its stripe's colour; the kind on its hover)
	assert_str(desk.cards.get_node("Plant_cue_card").tooltip_text).contains("WRITE-IN")
	(desk.cards.get_node("Plant_phone") as Button).pressed.emit()
	assert_int(_happened.size()).is_equal(1)
	assert_str(str(_happened[0][0])).is_equal("phone")
	assert_array(_happened[0][2]).is_equal([_seated[0]])
	desk.press("phone")  # (played: not again)
	assert_int(_happened.size()).is_equal(1)
	assert_object(desk.cards.get_node_or_null("Plant_phone")).is_null()  # (played: folded into "Played")
	assert_bool(desk.played_chip.visible).is_true()
	assert_str(desk.played_chip.text).contains("Played: 1")


func test_a_write_in_is_typed_on_the_desk_and_checked() -> void:
	var desk := _desk()
	desk.deal("bar-1 night 1", {}, [])
	desk.hand = ["cue_card", "phone", "rain"]
	_seated = [_someone("Kim Ji-ho")]
	desk.press("cue_card")
	assert_bool(desk.writing_box.visible).is_true()
	assert_bool(desk.card_area.is_ancestor_of(desk.writing_box)).is_true()  # (over the cards, so they don't move)
	assert_str(desk.writing_label.text).contains("The conversation turns to").contains("Kim Ji-ho")
	assert_array(_happened).is_empty()  # (nothing yet: it's being written)
	desk.written("hi")
	assert_str(desk.writing_problem.text).contains("a few words")
	assert_int(desk.night.stats.written_refused).is_equal(1)
	desk.written("her first love")
	assert_bool(desk.writing_box.visible).is_false()
	assert_array(_happened[0].slice(0, 2)).is_equal(["cue_card", "her first love"])
	# Offline, a write-in can't be played (the canned lines can't answer it).
	_online = false
	desk.hand = ["interview", "phone", "rain"]
	desk.refresh()
	assert_bool((desk.cards.get_node("Plant_interview") as Button).disabled).is_true()


func test_the_edit_airs_the_spin_picked_or_the_ais() -> void:
	var desk := _desk()
	var spins := [{"mood": "sad", "caption": "A LONG DAY"}, {"mood": "warm", "caption": "SHE'S GOT THIS"}, {"mood": "roast", "caption": "THE CONFIDENCE, THOUGH"}]
	desk.offer_edit(spins, {"who": "Kim Ji-ho"}, [], ["Kim Ji-ho"], 0.0)
	assert_bool(desk.edit_up()).is_true()
	assert_bool(desk.edit_box.visible).is_true()
	assert_int(desk.edit_buttons.get_child_count()).is_equal(3)
	(desk.edit_buttons.get_node("Edit_3") as Button).pressed.emit()
	assert_array(_aired).is_equal([2])
	assert_bool(desk.edit_up()).is_false()
	assert_dict(desk.night.stats.edits_made).is_equal({"sad→roast": 1})
	# A second one while one's up: the first goes out as the AI had it.
	desk.offer_edit(spins, {"who": "Kim Ji-ho"}, [], ["Kim Ji-ho"], 0.0)
	desk.offer_edit(spins, {"who": "Kim Ji-ho"}, [], ["Kim Ji-ho"], 0.0)
	assert_array(_aired).is_equal([2, 0])
	assert_int(desk.night.stats.edits_offered).is_equal(3)


func test_the_edit_pops_up_big_and_counts_time_running_out() -> void:
	var desk := _desk()
	var spins := [{"mood": "sad", "caption": "A LONG DAY"}, {"mood": "roast", "caption": "THE CONFIDENCE, THOUGH"}]
	desk.offer_edit(spins, {"who": "Kim Ji-ho"}, [], ["Kim Ji-ho"], 0.0)
	# Over the cards (nothing under it moves), framed in the camera's red, pulsing, with the seconds left.
	assert_bool(desk.card_area.is_ancestor_of(desk.edit_box)).is_true()
	assert_int(desk.edit_box.get_index()).is_equal(desk.card_area.get_child_count() - 1)  # (on top of the cards and the write-in)
	var frame := desk.edit_box.get_theme_stylebox("panel") as StyleBoxFlat
	assert_object(frame.border_color).is_equal(PdDesk.CAMERA_RED)
	assert_int(frame.border_width_top).is_greater_equal(3)
	assert_bool(desk.edit_pulse.is_running()).is_true()
	assert_str(desk.edit_count.text).ends_with("s")
	assert_float(desk.edit_bar.custom_minimum_size.y).is_greater_equal(10.0)
	var button := desk.edit_buttons.get_node("Edit_1") as Button
	assert_float(button.custom_minimum_size.y).is_greater_equal(34.0)
	assert_int(button.get_theme_font_size("font_size")).is_greater_equal(18)
	assert_bool(button.clip_text).is_true()  # (one line: a long caption never makes the desk taller)
	assert_str(button.tooltip_text).contains(str(spins[0]["caption"]).left(10))  # (... the whole of it on its hover)
	assert_str(desk.edit_box.tooltip_text).is_not_empty()
	# Time runs out: the AI's goes out, counted as missed (and the pulse stops).
	desk.air_edit(0, true)
	assert_array(_aired).is_equal([0])
	assert_bool(desk.edit_box.visible).is_false()
	assert_bool(desk.edit_pulse.is_valid()).is_false()
	assert_int(desk.night.stats.edits_missed).is_equal(1)
	assert_bool(desk.night.stats.edit_log[-1]["missed"]).is_true()
	# Picked by the PD: not missed.
	desk.offer_edit(spins, {"who": "Kim Ji-ho"}, [], ["Kim Ji-ho"], 0.0)
	desk.air_edit(1)
	assert_int(desk.night.stats.edits_missed).is_equal(1)
	assert_bool(desk.night.stats.edit_log[-1]["missed"]).is_false()
	assert_str(desk.night.stats.panel_text(0, 0)).contains("time ran out 1")


func test_the_rec_corner_and_the_viewfinder() -> void:
	var desk := _desk()
	desk.show_rec("Kim Ji-ho", "")
	assert_bool(desk.rec.visible).is_true()
	assert_str(desk.rec.text).contains("REC").contains("Kim Ji-ho")
	desk.show_rec("", "")
	assert_bool(desk.rec.visible).is_true()  # (always up: the wide shot's "● REC" alone, ▶ 리플레이 beside it)
	assert_str(desk.rec.text).is_equal("● REC")
	var person: Control = auto_free(Control.new())
	PdDesk.viewfinder(person, Rect2(0, 0, 80, 160))
	PdDesk.viewfinder(person, Rect2(0, 0, 80, 160))  # (once only)
	assert_int(person.get_children().filter(func(n): return n.name == "CameraBadge").size()).is_equal(1)
	PdDesk.viewfinder_off(person)
	await get_tree().process_frame
	assert_object(person.get_node_or_null("CameraBadge")).is_null()


func test_the_desk_says_who_the_camera_is_on() -> void:
	var desk := _desk()
	desk.refresh()
	assert_str(desk.text.get_parsed_text()).contains("PD").contains("not on anyone").contains("PLANTS")
	var ji_ho := _someone("Kim Ji-ho")
	_seated = [ji_ho]
	desk.camera.follow(ji_ho)
	desk.refresh()
	assert_str(desk.text.text).contains("Kim Ji-ho")


func test_three_lines_pinned_a_fourth_drops_the_oldest() -> void:
	var desk := _desk()
	var lines: Array = []
	for k in 4:
		lines.append({"id": k, "speaker": "Kim Ji-ho", "text": "Line %d." % k, "at": 1200 + k})
	assert_dict(desk.pin(lines[0])).is_equal({"pinned": lines[0]})
	desk.pin(lines[1])
	desk.pin(lines[2])
	assert_str(desk.pins_text.get_parsed_text()).contains("Pinned 3/3")
	var row: Button = desk.pin_rows[2]
	assert_str(row.text).contains("Line 2.")
	assert_str(row.tooltip_text).contains("Line 2.").contains("Kim Ji-ho").contains("let it go")  # (the whole line, who and when, on its hover)
	var clicked: Array = []
	desk.link = func(meta): clicked.append(meta)
	row.pressed.emit()  # (a pinned line on the desk: click to let it go)
	assert_array(clicked).is_equal(["pin:2"])
	var fourth := desk.pin(lines[3])
	assert_int(int(fourth["dropped"]["id"])).is_equal(0)  # (three a night: the oldest goes)
	assert_array(desk.pins.map(func(p): return int(p["id"]))).is_equal([1, 2, 3])
	assert_dict(desk.pin(lines[2])).contains_keys(["unpinned"])  # (clicked again: let go)
	assert_array(desk.pins.map(func(p): return int(p["id"]))).is_equal([1, 3])
	assert_int(desk.night.stats.pins_made).is_equal(4)
	assert_int(desk.night.stats.pins_dropped).is_equal(1)
	assert_array(desk.night.stats.pinned).is_equal([{"speaker": "Kim Ji-ho", "text": "Line 1."}, {"speaker": "Kim Ji-ho", "text": "Line 3."}])
	assert_str(desk.night.stats.panel_text(0, 0)).contains("Pinned: 4 (1 dropped").contains("kept 2")
	desk.deal("bar-1 night 2", {}, [])
	assert_array(desk.pins).is_empty()  # (a new night, new pins)


func test_cards_are_dealt_across_the_night() -> void:
	var desk := _desk()
	var hand := desk.deal("bar-1 night 4", {}, []).duplicate()
	assert_int(hand.size()).is_equal(Plants.HAND)
	assert_array(desk.tick(Plants.FIRST_DEAL - 1, {})).is_empty()  # (not yet)
	var dealt: Array = desk.tick(Plants.FIRST_DEAL, {})
	assert_int(dealt.size()).is_equal(1)
	var card := str(dealt[0]["card"])
	assert_bool(hand.has(card)).is_false()
	assert_bool(desk.hand.has(card)).is_true()
	assert_str(desk.cards.get_node("Plant_" + card).text).contains("✦ new")
	assert_array(desk.tick(Plants.FIRST_DEAL + 10, {})).is_empty()  # (the next's an hour and a quarter on)
	desk.tick(Plants.FIRST_DEAL + Plants.DEAL_EVERY + 40, {})
	assert_str(desk.cards.get_node("Plant_" + card).text).not_contains("✦ new")  # (new for half an hour)
	# A full hand: no more until some are played.
	while desk.waiting().size() < Plants.HAND_MAX:
		desk.hand.append(desk.pack.pop_front())
	var skipped: Array = desk.tick(desk.next_deal, {})
	assert_str(str(skipped[0]["skipped"])).is_equal("full")
	assert_array(desk.tick(Plants.LAST_DEAL + 1, {})).is_empty()  # (none after 1:30am)


func test_a_card_dealt_because_of_what_is_happening() -> void:
	var desk := _desk()
	var ji_ho := _someone("Kim Ji-ho")
	var min_jun := _someone("Lee Min-jun")
	_seated = [ji_ho, min_jun]
	desk.deal("bar-1 night 5", {}, [])
	desk.hand.erase("hidden_camera")
	desk.pack.erase("hidden_camera")
	desk.next_deal = 99999.0  # (just the situations, for this test)
	var dealt: Array = desk.tick(24 * 60 + 10, {"late_quiet": true})
	assert_str(str(dealt[0]["card"])).is_equal("hidden_camera")
	assert_str(str(desk.why["hidden_camera"])).contains("quiet")
	assert_str(desk.cards.get_node("Plant_hidden_camera").tooltip_text).contains("Dealt because")
	assert_array(desk.tick(24 * 60 + 12, {"late_quiet": true})).is_empty()  # (looked for every ten minutes)
	# For someone in particular: the card's picked for them.
	desk.hand.erase("penalty")
	var more: Array = desk.tick(24 * 60 + 30, {"getting_on": ["Lee Min-jun", "Kim Ji-ho"]})
	assert_str(str(more[0]["card"])).is_equal("penalty")
	assert_object(desk.picked["penalty"]).is_same(min_jun)
	# At most two a night.
	desk.hand.erase("mission")
	assert_array(desk.tick(24 * 60 + 50, {"full_house": true})).is_empty()


func test_a_write_in_written_ahead_is_played_later_with_one_click() -> void:
	var desk := _desk()
	desk.deal("bar-1 night 1", {}, [])
	desk.hand = ["breaking_news", "phone"]
	desk.refresh()
	assert_str(desk.cards.get_node("Plant_breaking_news").text).contains("[…]")  # (a write-in says so on its face: 3 Dec)
	assert_str(desk.cards.get_node("Plant_phone").text).not_contains("[…]")
	# Nobody at the counter yet: it can still be written, and kept.
	assert_bool((desk.cards.get_node("Plant_breaking_news") as Button).disabled).is_false()
	desk.press("breaking_news")
	assert_bool(desk.writing_box.visible).is_true()
	assert_str(desk.writing_problem.text).contains("keeps it for later")
	desk.written("the subway's running all night from tomorrow")
	assert_array(_happened).is_empty()  # (kept, not played)
	assert_str(str(desk.ahead["breaking_news"])).is_equal("the subway's running all night from tomorrow")
	assert_int(int(desk.night.stats.hand["written_ahead"])).is_equal(1)
	assert_str(desk.cards.get_node("Plant_breaking_news").text).contains("✎").not_contains("[…]")
	assert_str(desk.cards.get_node("Plant_breaking_news").tooltip_text).contains("the subway's running")
	# Someone comes in: one click, and it happens, as written.
	_seated = [_someone("Kim Ji-ho")]
	desk.refresh()
	desk.press("breaking_news")
	assert_array(_happened[0].slice(0, 2)).is_equal(["breaking_news", "the subway's running all night from tomorrow"])
	assert_int(int(desk.night.stats.hand["played_ahead"])).is_equal(1)
	assert_bool(desk.ahead.has("breaking_news")).is_false()


func test_a_write_in_kept_with_ctrl_enter_and_rewritten() -> void:
	var desk := _desk()
	desk.deal("bar-1 night 1", {}, [])
	desk.hand = ["gossip"]
	_seated = [_someone("Kim Ji-ho")]
	desk.refresh()
	desk.press("gossip")
	assert_str(desk.writing_problem.text).contains("Ctrl+Enter")
	desk.written("the owner used to be a famous singer", true)  # (Ctrl+Enter, or the button)
	assert_array(_happened).is_empty()
	assert_bool(desk.writing_box.visible).is_false()
	# Rewritten: the box opens with what was written.
	desk.open_writing("gossip")
	assert_str(desk.writing_text.text).is_equal("the owner used to be a famous singer")
	assert_str(desk.keep("gossip", "hi")).contains("a few words")  # (checked like playing it)
	assert_str(desk.keep("gossip", "the cat's secretly a landlord")).is_empty()
	assert_int(int(desk.night.stats.hand["rewritten"])).is_equal(1)
	desk.close_writing()
	desk.press("gossip")
	assert_str(str(_happened[0][1])).is_equal("the cat's secretly a landlord")
	assert_int(int(desk.night.stats.hand["played_ahead"])).is_equal(1)
