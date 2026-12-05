extends GdUnitTestSuite
## Tests for scripts/bar/regulars_here.gd: the regulars at the tent, on a made-up night (no tent):
## who's coming in tonight, the night's end (drifting away, narrated and counted), the regulars
## counted for the stats, and what the memory checks leave out. Their visits, memories and
## callbacks are played through a tent in test_visit.gd and test_regulars_remember.gd.

const RegularsHere = preload("res://scripts/bar/regulars_here.gd")
const Night = preload("res://scripts/bar/night.gd")
const NightEvents = preload("res://scripts/bar/night_events.gd")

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
