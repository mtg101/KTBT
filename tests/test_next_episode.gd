extends GdUnitTestSuite
## Tests for scripts/bar/next_episode.gd: last night's episode, on a made-up night (no tent): the
## PD's chance to step in (offered, taken once, not when it's over or the suite's open), the
## writers' title and the episode in words, and titles drafted for an episode that hasn't any (the
## game's own, kept with its entry, counted). "Previously on…" played, the edit suite and the
## recap's music are played through a tent in test_bars.gd and test_visit.gd.

const NextEpisode = preload("res://scripts/bar/next_episode.gd")
const Night = preload("res://scripts/bar/night.gd")
const Hooks = preload("res://scripts/test_hooks.gd")

var _bar_before := {}
var _titles_before := true


func before_test() -> void:
	_bar_before = Game.bar
	_titles_before = Hooks.titles
	Game.bar = {"id": "next-episode-test", "diary": [{"night": 4, "facts": {"night": 4}, "show": {"season": 1, "episode": 4},
		"titles": [{"english": "She Quit?!", "hangul": ""}, {"english": "Soju at Midnight", "hangul": ""}]}]}


func after_test() -> void:
	Game.bar = _bar_before
	Hooks.titles = _titles_before


func _part() -> NextEpisode:
	var part := NextEpisode.new(Night.new())
	part.autopilot = func(): return null
	part.is_closed = func(): return false
	return part


## Stepping in: nothing till it's offered; once offered, taken once (before the recap: "loading");
## not while the suite's open, and not once it's aired.
func test_stepping_in() -> void:
	var part := _part()
	part.step_in()
	assert_bool(part.step_in_wanted).is_false()
	part.offer_step_in()
	assert_bool(part.step_in_open).is_true()
	part.step_in()
	assert_bool(part.step_in_wanted).is_true()
	assert_str(part.step_in_when).is_equal("loading")
	part.step_in_when = ""
	part.step_in()  # (already wanted: nothing)
	assert_str(part.step_in_when).is_equal("")
	part.offer_step_in()
	assert_bool(part.step_in_wanted).is_false()
	part.editing = true
	part.step_in()
	assert_bool(part.step_in_wanted).is_false()
	part.editing = false
	part.step_in_open = false  # (it's aired)
	part.step_in()
	assert_bool(part.step_in_wanted).is_false()


## The writers' title is the first drafted, and the episode in words; with no diary, none.
func test_the_writers_title() -> void:
	var part := _part()
	assert_str(str(part._writers_title()["english"])).is_equal("She Quit?!")
	assert_str(part._last_episode_words()).is_not_equal("last night's episode")
	Game.bar["diary"] = []
	assert_dict(part._writers_title()).is_empty()
	assert_str(part._last_episode_words()).is_equal("last night's episode")


## An episode with no titles yet gets them (the game's own, with the AI's turned off): kept with
## its entry, the first its title, counted in the stats; one that has them keeps them.
func test_titles_drafted_when_missing() -> void:
	Hooks.titles = false
	var part := _part()
	await part.ensure_titles()
	assert_int((Game.bar["diary"][-1]["titles"] as Array).size()).is_equal(2)  # (it had them: left alone)
	Game.bar["diary"].append({"night": 5, "facts": {"night": 5}, "show": {"season": 1, "episode": 5}})
	await part.ensure_titles()
	var entry: Dictionary = Game.bar["diary"][-1]
	assert_bool((entry.get("titles", []) as Array).is_empty()).is_false()
	assert_dict(entry["title"]).is_equal(entry["titles"][0])
	assert_str(str(part.night.stats.story["titles"]["by"])).is_equal("game")
	assert_bool(part.titles_drafting).is_false()
