extends "res://tests/support/bar_test.gd"
## Tests for regulars who remember, in the tent (visit.gd's "Regulars who remember", with
## rules/moments.gd): a regular with a memory book comes in with tonight's picks in their prompt,
## a line bringing one back is a callback (counted, noted, a night event, the moment resting),
## and what they keep after the visit goes in their book.

const Regulars = preload("res://scripts/rules/regulars.gd")
const Looks = preload("res://scripts/rules/looks.gd")
const Moments = preload("res://scripts/rules/moments.gd")
const Prompts = preload("res://scripts/ai/prompts.gd")

const SCENE := "res://scenes/visit.tscn"
const TEST_SAVES := "user://test_saves_remember/"
const TEST_TRANSCRIPTS := "user://test_transcripts_remember/"
const TEST_STATS := "user://test_stats_remember/"


func _setup() -> void:
	Hooks.random_seed = 4321
	Hooks.run_clock = false  # (this test brings them in itself)
	Hooks.stay_minutes_override = 600


func test_a_regular_brings_back_a_past_night() -> void:
	var runner := scene_runner(SCENE)
	var scene = runner.scene()
	assert_bool(await _wait_until(func(): return not scene.busy and not scene._owner.is_empty() and scene._night_open)).is_true()
	var customer := {"name": "Lee Hee-seung", "hangul": "이희승", "gender": "woman", "age": 34, "job": "nurse", "speech_style": "warm", "appearance": "A green scarf."}
	var regular := Regulars.new_regular(customer, Looks.pick_look("woman", "30s", ""), ["soju"], 1, 0, 21 * 60, 0.5)
	var id := str(regular["id"])
	Moments.keep(regular, {"text": "Her sister's wedding is in May, and she's dreading giving the speech.", "kind": "news", "weight": 3}, 1, [id])
	Game.bar["regulars"] = Game.bar.get("regulars", []) + [regular]
	scene._night_number = 4
	scene._regulars_due = [{"id": id, "time": scene._clock}]
	scene._regulars_arrive()
	assert_bool(await _wait_until(func(): return scene._guests.any(func(g): return str(g.customer.get("regular_id", "")) == id))).is_true()
	var guest = scene._guests.filter(func(g): return str(g.customer.get("regular_id", "")) == id)[0]
	assert_int(guest.offered.size()).is_equal(1)
	assert_str(" ".join(PackedStringArray(guest.customer["regular"].get("moments_tonight", [])))).contains("wedding")
	assert_str(Prompts.describe_relationship(scene._owner, guest.customer)).contains("things that might come up tonight").contains("dreading giving the speech")
	assert_bool(scene._lead_facts()["callbacks"].any(func(c): return str(c["who"]) == "Lee Hee-seung")).is_true()
	# The owner asks after it: a callback.
	scene._regulars_here.check_callback(guest, "So, how did the speech at your sister's wedding go?", true, guest.offered, true)
	assert_int(int(scene._stats.moment_counts.get("called_back", 0))).is_equal(1)
	assert_int(int(scene._stats.moment_counts.get("by_owner", 0))).is_equal(1)
	assert_int(scene._events.of_kind("callback").size()).is_equal(1)
	assert_int(int(regular["moments"][0]["recalled"])).is_equal(4)  # (it rests now)
	assert_bool(guest.called_back).is_true()
	assert_bool(scene._lead_facts()["callbacks"].any(func(c): return str(c["who"]) == "Lee Hee-seung")).is_false()
	assert_str(scene._stats.memory_text()).contains("called back 1")
	# What she keeps from tonight goes in her book.
	var memory := {"owner_remembers": "The speech went well.", "they_remember": "Kind words.", "night": "loved it", "towards_owner": "warmer",
		"moments": [{"text": "She said the wedding speech made everyone cry, in a good way.", "kind": "news", "weight": 2}]}
	assert_str(scene._regulars_here.validate_memory(memory, "the wedding speech made everyone cry, in a good way", [], "the wedding speech made everyone cry, in a good way")).is_empty()
	assert_int(memory["moments"].size()).is_equal(1)
