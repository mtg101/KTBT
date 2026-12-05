extends GdUnitTestSuite
## Tests for scripts/bar/three_am.gd: 3am at the tent, on a made-up night (no tent): how tonight
## goes out with no pins, tonight's rating and its clips, and a new night clearing them. The
## screens, the diary and its posts are played through whole nights in test_night.gd and test_bars.gd.

const ThreeAm = preload("res://scripts/bar/three_am.gd")
const Night = preload("res://scripts/bar/night.gd")
const NightEvents = preload("res://scripts/bar/night_events.gd")

var _bar_before := {}
var _shown: Array = []


func before_test() -> void:
	_bar_before = Game.bar
	Game.bar = {"id": "three-am-test", "night_log": [], "show": {}}
	_shown = []


func after_test() -> void:
	Game.bar = _bar_before


func _part() -> ThreeAm:
	var night := Night.new()
	night.events = NightEvents.new()
	night.number = 3
	var part := ThreeAm.new(night)
	part.ratings_dice = RandomNumberGenerator.new()
	part.autopilot = func(): return null
	part.is_closed = func(): return false
	part.show_text = func(text): _shown.append(text)
	part.show_rung = func(): return "phone"
	part.update_ratings = func(): pass
	part.minutes_at_3am = func(): return {"points": 0.0, "peak_words": "", "peak": {}, "on_camera": 0, "highest": 0.0}
	return part


## No pins: the writers' cut goes out, nothing to ask and nothing in the transcript; counted.
func test_no_pins_the_writers_cut() -> void:
	var part := _part()
	await part.pick_cut()
	assert_str(str(part.night_cut["by"])).is_equal("writers")
	assert_str(str(part.night.stats.night_cut["how"])).is_equal("none")
	assert_int(int(part.night.stats.night_cut["pins"])).is_equal(0)
	assert_array(_shown).is_empty()


## Tonight's rating: in the rung's units, how it went out, in the stats' story; its clips made
## (none with no pins); a new night clears it all.
func test_the_night_rated_and_cleared() -> void:
	var part := _part()
	await part.pick_cut()
	part.rate_night()
	assert_str(str(part.night_ratings["rung"])).is_equal("phone")
	assert_str(str(part.night_ratings["cut"])).is_equal("writers")
	assert_float(float(part.night.stats.story["ratings"])).is_equal(float(part.night_ratings["rating"]))
	assert_str(str(part.night.stats.story["ratings_shown"])).contains(" on ")
	assert_array(part.night_clips).is_empty()
	part.teaser_switch = "bait"
	part.new_night()
	assert_dict(part.night_ratings).is_empty()
	assert_dict(part.night_cut).is_empty()
	assert_str(part.teaser_switch).is_equal("")
