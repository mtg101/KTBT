extends GdUnitTestSuite
## Tests for scripts/bar/regulars_here.gd: the regulars at the tent, on a made-up night (no tent):
## who's coming in tonight, the night's end (drifting away, narrated and counted), the regulars
## counted for the stats, and what the memory checks leave out. Their visits, memories and
## callbacks are played through a tent in test_visit.gd and test_regulars_remember.gd.

const RegularsHere = preload("res://scripts/bar/regulars_here.gd")
const Night = preload("res://scripts/bar/night.gd")
const NightEvents = preload("res://scripts/bar/night_events.gd")
const Moments = preload("res://scripts/rules/moments.gd")

var _bar_before := {}
var _narrated: Array = []
var _due: Array = []


func before_test() -> void:
	_bar_before = Game.bar
	Game.bar = {"id": "regulars-here-test", "regulars": [
		{"id": "kim-ji-ho-1", "name": "Kim Ji-ho", "gender": "woman", "pull": 0.6, "visits": 3, "last_night": 5, "usual_hour": 21 * 60, "favourite_days": []},
		{"id": "choi-young-ja-founding", "name": "Choi Young-ja", "gender": "woman", "founding": true, "introduced": false, "pull": 0.9, "usual_hour": 20 * 60},
		{"id": "lee-drifting-1", "name": "Lee Drifting", "gender": "man", "pull": 0.0001, "visits": 1, "last_night": 1, "usual_hour": 22 * 60, "favourite_days": []},
	]}
	_narrated = []
	_due = []


func after_test() -> void:
	Game.bar = _bar_before


func _part() -> RegularsHere:
	var night := Night.new()
	night.events = NightEvents.new()
	night.number = 6
	night.day = "Friday"
	var part := RegularsHere.new(night, RandomNumberGenerator.new())
	part.narrate = func(text): _narrated.append(text)
	part.regulars_due = func(): return _due
	part.cliffhanger = func(): return {}
	part.hours = func(): return {}
	part.cat = func(): return {"name": "Mandu"}
	return part


## Who's coming in tonight: a founding regular's first night always, soonest first, into the
## tent's own list (filled in, not replaced); the regulars counted for the stats.
func test_who_comes_in_tonight() -> void:
	var part := _part()
	var list := _due
	part.plan_regulars_tonight()
	assert_bool(is_same(_due, list)).is_true()
	assert_bool(_due.any(func(d): return d["id"] == "choi-young-ja-founding")).is_true()
	for i in _due.size() - 1:
		assert_float(float(_due[i]["time"])).is_less_equal(float(_due[i + 1]["time"]))
	part.count_regulars()
	assert_int(part.night.stats.founding_regulars).is_equal(1)
	assert_int((part.night.stats.regular_pulls as Dictionary).size()).is_equal(3)


## The night's end: one who's drifted too far isn't a regular any more: narrated and counted.
func test_drifting_away() -> void:
	var part := _part()
	part.fade_regulars()
	assert_int(part.night.stats.faded_regulars).is_equal(1)
	assert_int(_narrated.size()).is_equal(1)
	assert_str(str(_narrated[0])).contains("Lee Drifting")
	assert_bool(Game.bar["regulars"].any(func(r): return r["id"] == "lee-drifting-1")).is_false()


## A memory's moments come only from what was said; the show and the tent's cat are never facts.
func test_what_memories_leave_out() -> void:
	var part := _part()
	var not_facts: Array = part._not_facts()
	assert_bool(not_facts.has("pd") and not_facts.has("mandu")).is_true()


## A callback judged by meaning leaves its score in the stats, kept or turned down, with the
## moment and the line, for the batch's rollup to read near the line (rules/batch_rollup.gd).
func test_a_callbacks_score_by_meaning_is_kept_for_the_rollup() -> void:
	var part := _part()
	var ai: EmbedStub = auto_free(EmbedStub.new())
	ai.settings = {"embed_model": "embeddinggemma"}
	part.night.ai = ai
	part.night.owner = {"name": "Kim Sung-ho"}
	part.guests = func(): return []
	part.is_closed = func(): return false
	part.event = func(_kind, _facts, _about): pass
	var guest := Guest.new()
	var exam := {"text": "He confided about his exam worries.", "night": 2, "vector": Moments.pack(PackedFloat32Array([0, 1])), "vector_model": "embeddinggemma"}
	ai.vector = PackedFloat32Array([0.3, -0.954])  # (far from it in meaning: turned down)
	await part.check_callback(guest, "Your exam, how did it go?", false, [exam], false)
	ai.vector = PackedFloat32Array([0.2, 0.98])  # (close: kept)
	await part.check_callback(guest, "Your exam, how did it go?", false, [exam], false)
	var scores: Array = part.night.stats.callback_scores
	assert_int(scores.size()).is_equal(2)
	assert_bool(scores[0]["kept"]).is_false()
	assert_float(float(scores[0]["score"])).is_less(Moments.callback_meaning("embeddinggemma"))
	assert_bool(scores[1]["kept"]).is_true()
	assert_str(str(scores[1]["moment"])).contains("exam worries")
	assert_str(str(scores[1]["line"])).contains("how did it go")


## The AI, with embeddings that are whatever the test says.
class EmbedStub extends "res://scripts/ai/ai.gd":
	var vector := PackedFloat32Array()

	func embed(_texts: Array, _kind: String = "") -> Array:
		return [vector]


## Someone at the counter, as much as a callback needs.
class Guest:
	var customer := {"name": "Lee Min-su", "regular_id": ""}
	var called_back := false
	var node: Control = null
