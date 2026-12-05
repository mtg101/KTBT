extends "res://tests/support/bar_test.gd"
## Tests for drinking too much (rules/drinking.gd, ui/dozing_look.gd): past four drinks someone
## nods off now and then, one at a time and twice a night at most; face-down on the counter (slumped,
## "z z z"), the owner draping a jacket over them; out of the talk while they sleep; waking after a
## while, their conversation told; counted, and in the night's story. And the 2am call: after 1am,
## someone a few drinks in (likelier heartbroken) rings their ex, once a night, their next line the
## call, 술김에?! on TV. And the piggyback home: the drunkest of a group carried out on the back of
## whoever had fewest, the first to go waiting for the other, 업어줄게! on TV.

const Drinking = preload("res://scripts/rules/drinking.gd")
const DozingLook = preload("res://scripts/ui/dozing_look.gd")
const Story = preload("res://scripts/rules/story.gd")
const Captions = preload("res://scripts/rules/captions.gd")
const Menu = preload("res://scripts/rules/menu.gd")
const SCENE := "res://scenes/visit.tscn"
const TEST_SAVES := "user://test_saves_drinking/"
const TEST_STATS := "user://test_stats_drinking/"
const TEST_TRANSCRIPTS := "user://test_transcripts_drinking/"


func _setup() -> void:
	Hooks.random_seed = 2468
	Hooks.run_clock = false  # (the clock held: a slow machine ran the whole night out before anything happened, GitHub 5 Dec)


func test_who_nods_off_and_for_how_long() -> void:
	assert_bool(Drinking.dozes_off(Drinking.DOZE_FROM - 1, 0.0, 0, false)).is_false()  # (not had enough)
	assert_bool(Drinking.dozes_off(Drinking.DOZE_FROM, 0.0, 0, false)).is_true()
	assert_bool(Drinking.dozes_off(Drinking.DOZE_FROM, Drinking.DOZE_CHANCE, 0, false)).is_false()  # (now and then)
	assert_bool(Drinking.dozes_off(9, 0.0, 0, true)).is_false()  # (one at a time)
	assert_bool(Drinking.dozes_off(9, 0.0, Drinking.MOST_A_NIGHT, false)).is_false()  # (twice a night at most)
	assert_bool(Drinking.dozes_off(9, 0.0, 0, false, "family")).is_false()  # (Family: merry, never drunk)
	assert_bool(Drinking.dozes_off(9, 0.0, 0, false, "late_night")).is_true()
	assert_float(Drinking.doze_minutes(0.0)).is_equal(Drinking.DOZE_MINUTES.x)
	assert_float(Drinking.doze_minutes(1.0)).is_equal(Drinking.DOZE_MINUTES.y)
	# In the night's story.
	var facts := Story.diary_facts([{"kind": "dozed_off", "name": "Kim Min-ji", "at": 1400}], {"day": "Friday", "weather": "rain"})
	assert_bool(facts["happenings"].any(func(h): return str(h["text"]).contains("Kim Min-ji had one too many and dozed off"))).is_true()


func test_someone_nods_off_on_the_counter_and_wakes() -> void:
	Hooks.stay_minutes_override = 600
	var runner := scene_runner(SCENE)
	var scene = runner.scene()
	assert_bool(await _wait_until(func(): return not scene.busy and not scene._owner.is_empty())).is_true()
	scene._arrive(scene._clock)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 1 and not scene._guests[0].order.is_empty())).override_failure_message("nobody came in").is_true()
	var guest = scene._guests[0]
	scene._dozes(guest)
	assert_bool(DozingLook.is_dozing(guest.node)).is_true()
	assert_bool(guest.dozing_until > scene._clock).is_true()
	assert_object(scene._left_alone_longest()).is_null()  # (out of the owner's turns...)
	assert_bool(scene._counter_chats.can_talk(guest)).is_false()  # (...and the chats)
	assert_str(_transcript(runner)).contains("nods off, face-down").contains("fetches a jacket").contains("drapes it over")
	assert_str(scene._stats.panel_text(0, 0)).contains("dozed off on the counter 1")
	# A while later: awake, and their conversation knows.
	guest.dozing_until = scene._clock - 1.0
	assert_bool(await _wait_until(func(): return not DozingLook.is_dozing(guest.node))).override_failure_message("never woke").is_true()
	assert_float(guest.dozing_until).is_equal(0.0)
	assert_bool(guest.transcript.any(func(e): return str(e.get("action", "")).contains("You dozed off face-down"))).is_true()
	assert_str(_transcript(runner)).contains("wakes with a start")
	for each in scene._guests:
		each.stay_left = 0.0
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


func test_who_rings_their_ex() -> void:
	var late := float(Drinking.CALL_AFTER)
	assert_bool(Drinking.calls_ex(Drinking.CALL_FROM, late, 0.0, false, false)).is_true()
	assert_bool(Drinking.calls_ex(Drinking.CALL_FROM - 1, late, 0.0, true, false)).is_false()  # (not had enough)
	assert_bool(Drinking.calls_ex(9, late - 1.0, 0.0, true, false)).is_false()  # (not before 1am)
	assert_bool(Drinking.calls_ex(9, late, 0.0, true, true)).is_false()  # (once a night)
	assert_bool(Drinking.calls_ex(9, late, 0.0, true, false, "family")).is_false()
	var roll := (Drinking.CALL_CHANCE + Drinking.HEARTBROKEN_CHANCE) / 2.0
	assert_bool(Drinking.calls_ex(9, late, roll, true, false)).is_true()  # (heartbroken: likelier)
	assert_bool(Drinking.calls_ex(9, late, roll, false, false)).is_false()
	assert_bool(Drinking.heartbroken({"mood": "wrecked", "reason": "Her boyfriend dumped her by text."})).is_true()
	assert_bool(Drinking.heartbroken({"mood": "low", "reason": "He saw his ex at a friend's wedding."})).is_true()
	assert_bool(Drinking.heartbroken({"mood": "tired", "reason": "Her exams finished today."})).is_false()  # (not "ex")
	assert_str(Drinking.call_moment(0.99)).contains("rung your ex")
	var caption := Captions.for_event("drunk_call", {"name": "Kim Min-ji"})
	assert_str(str(caption.get("kind", ""))).is_equal("drunk_call")
	var facts := Story.diary_facts([{"kind": "drunk_call", "name": "Kim Min-ji", "at": 1530}], {"day": "Friday", "weather": "rain"})
	assert_bool(facts["happenings"].any(func(h): return str(h["text"]).contains("Kim Min-ji, a few drinks in, rang their ex"))).is_true()


func test_someone_rings_their_ex_from_the_counter() -> void:
	Hooks.stay_minutes_override = 600
	var runner := scene_runner(SCENE)
	var scene = runner.scene()
	assert_bool(await _wait_until(func(): return not scene.busy and not scene._owner.is_empty())).is_true()
	scene._arrive(scene._clock)
	assert_bool(await _wait_until(func(): return scene._guests.size() == 1 and not scene._guests[0].order.is_empty())).override_failure_message("nobody came in").is_true()
	var guest = scene._guests[0]
	scene._calls_ex(guest)
	assert_bool(str(guest.plant_moment).contains("rung your ex") or guest.plant_queue.any(func(e): return str(e["moment"]).contains("rung your ex"))).is_true()
	assert_str(_transcript(runner)).contains("presses call")
	assert_str(scene._stats.panel_text(0, 0)).contains("rang an ex 1")
	assert_bool(scene._called_ex).is_true()
	for each in scene._guests:
		each.stay_left = 0.0
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()


func test_who_carries_whom_home() -> void:
	var most := Drinking.CARRY_FROM
	assert_object(Drinking.piggyback({"Kim Ji-ho": most, "Lee Min-su": 1})).is_equal({"carried": "Kim Ji-ho", "carrier": "Lee Min-su"})
	assert_object(Drinking.piggyback({"Kim Ji-ho": most - 1, "Lee Min-su": 0})).is_equal({})  # (not drunk enough)
	assert_object(Drinking.piggyback({"Kim Ji-ho": most, "Lee Min-su": most})).is_equal({})  # (both as bad: nobody carries)
	assert_object(Drinking.piggyback({"Kim Ji-ho": most, "Lee Min-su": 1}, "family")).is_equal({})
	assert_object(Drinking.piggyback({"Kim Ji-ho": most})).is_equal({})  # (on their own: no)
	assert_object(Drinking.piggyback({"A Ji": 2, "B Su": most + 2, "C Ho": 1})).is_equal({"carried": "B Su", "carrier": "C Ho"})  # (a three: the soberest carries)
	var caption := Captions.for_event("piggyback", {"name": "Kim Ji-ho", "carrier": "Lee Min-su"})
	assert_str(str(caption.get("kind", ""))).is_equal("piggyback")
	var facts := Story.diary_facts([{"kind": "piggyback", "name": "Kim Ji-ho", "carrier": "Lee Min-su", "at": 1550}], {"day": "Friday", "weather": "rain"})
	assert_bool(facts["happenings"].any(func(h): return str(h["text"]).contains("Kim Ji-ho, a few too many in, was piggybacked home by Lee Min-su"))).is_true()


func test_one_of_a_pair_carries_the_other_home() -> void:
	Hooks.stay_minutes_override = 600
	Hooks.order_together_roll = 0.0
	var runner := scene_runner(SCENE)
	var scene = runner.scene()
	assert_bool(await _wait_until(func(): return not scene.busy and not scene._owner.is_empty())).is_true()
	scene._arrive_together(scene._clock, "couple")
	assert_bool(await _wait_until(func(): return scene._guests.size() == 2 and not scene._greeting)).override_failure_message("they never sat down").is_true()
	var a = scene._guests[0]
	var b = scene._guests[1]
	assert_bool(await _wait_until(func(): return not a.order.is_empty() and not b.order.is_empty())).override_failure_message("not served").is_true()
	for _i in Drinking.CARRY_FROM:
		a.order.append("soju")
	b.order = b.order.filter(func(id): return Menu.find(id).get("kind", "") != "drink")
	var a_node: Control = a.node
	var b_node: Control = b.node
	a.stay_left = 0.0
	assert_bool(await _wait_until(func(): return scene._stats.piggybacks == 1, 30000)).override_failure_message("nobody was carried").is_true()
	assert_str(_transcript(runner)).contains("crouches down").contains("climbs onto %s's back" % b.customer["name"])
	assert_bool(is_instance_valid(a_node) and DozingLook.is_dozing(a_node)).is_true()  # (asleep on their back)
	assert_str(scene._stats.panel_text(0, 0)).contains("piggybacked home 1")
	assert_bool(await _wait_until(func(): return not is_instance_valid(a_node) and not is_instance_valid(b_node), 20000)).override_failure_message("they never left").is_true()
	assert_bool(await _wait_until(func(): return not scene.busy)).is_true()
	Hooks.order_together_roll = -1.0
