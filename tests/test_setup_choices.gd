extends GdUnitTestSuite
## Tests for scripts/rules/setup_choices.gd: the production meeting's choices (who films it, the
## season's length, the content setting, the owner's kind, the bar's look), their defaults and
## putting them onto the bar; with the season's length in rules/show_seasons.gd and the
## autopilot's picks (bar/autopilot.gd).

const SetupChoices = preload("res://scripts/rules/setup_choices.gd")
const ShowSeasons = preload("res://scripts/rules/show_seasons.gd")
const Autopilot = preload("res://scripts/bar/autopilot.gd")
const BarLook = preload("res://scripts/rules/bar_look.gd")


func test_the_game_picks_and_tidying() -> void:
	var picks := SetupChoices.defaults()
	assert_int(int(picks["episodes"])).is_equal(8)
	assert_str(str(picks["content"])).is_equal("standard")
	assert_str(SetupChoices.changes_text(picks)).is_empty()  # (nothing changed)
	var tidied := SetupChoices.tidy({"rung": "video", "episodes": 5, "content": "nope", "relation": "cousin",
		"owner": {"gender": "robot", "age": "60s", "type": "gruff"}, "look": {"sign": "neon", "tarp": "purple"}})
	assert_str(str(tidied["rung"])).is_equal("video")
	assert_int(int(tidied["episodes"])).is_equal(8)  # (not one of the lengths)
	assert_str(str(tidied["content"])).is_equal("standard")
	assert_str(str(tidied["relation"])).is_equal("")
	assert_dict(tidied["owner"]).is_equal({"gender": "", "age": "60s", "type": "gruff"})
	assert_dict(tidied["look"]).is_equal({"sign": "neon", "shape": "", "tarp": "", "touch": ""})
	assert_array(SetupChoices.SEASON_LENGTHS).is_equal([4, 8, 12, 16])


func test_the_owner_picks() -> void:
	assert_dict(SetupChoices.owner_kind({"gender": "", "age": ""}, "woman", "50s")).is_equal({"gender": "woman", "age_range": "50s"})  # (Surprise me: the game's rolls)
	assert_dict(SetupChoices.owner_kind({"gender": "man", "age": "70s"}, "woman", "50s")).is_equal({"gender": "man", "age_range": "70s"})
	assert_str(SetupChoices.owner_type_prompt({"type": "gruff"})).contains("soft underneath")
	assert_str(SetupChoices.owner_type_prompt({"type": ""})).is_empty()
	var made := {"gender": "woman", "look": {"age_range": "60s"}, "kind": "warm"}
	assert_bool(SetupChoices.owner_fits(made, {"gender": "", "age": "", "type": ""})).is_true()
	assert_bool(SetupChoices.owner_fits(made, {"gender": "woman", "age": "60s", "type": ""})).is_true()
	assert_bool(SetupChoices.owner_fits(made, {"gender": "man", "age": "", "type": ""})).is_false()
	assert_bool(SetupChoices.owner_fits(made, {"gender": "", "age": "", "type": "chatty"})).is_false()
	assert_bool(SetupChoices.owner_fits({}, {"gender": "", "age": "", "type": ""})).is_false()  # (not made yet)
	assert_str(SetupChoices.owner_words({"gender": "man", "age": "40s", "type": "quiet"})).is_equal("a man in his 40s, quiet")
	assert_str(SetupChoices.owner_words({"gender": "", "age": "", "type": ""})).is_equal("Surprise me")


## The bar's look: the PD's picks laid over the AI's choice, a touch picked the bar's one touch,
## and every choice one the tent can draw.
func test_the_bar_look_picks() -> void:
	var ai := {"hangul": "하늘포차", "tarp": "orange", "sign": "wood", "shape": "classic", "touches": ["radio", "plants"]}
	assert_dict(SetupChoices.with_look(ai, {"sign": "", "shape": "", "tarp": "", "touch": ""})).is_equal(ai)
	var picked := SetupChoices.with_look(ai, {"sign": "neon", "shape": "", "tarp": "blue_stripes", "touch": "lanterns"})
	assert_str(str(picked["sign"])).is_equal("neon")
	assert_str(str(picked["shape"])).is_equal("classic")
	assert_str(str(picked["tarp"])).is_equal("blue_stripes")
	assert_array(picked["touches"]).is_equal(["lanterns"])
	assert_str(BarLook.validate_bar_look(picked)).is_empty()  # (still a look the game takes)
	assert_str(SetupChoices.changes_text(SetupChoices.tidy({"episodes": 4, "content": "late_night", "relation": "nephew",
		"look": {"sign": "neon", "touch": "lanterns"}}))).is_equal("a 4-night season; Late night (19+); the nephew filming; the bar: neon sign, lanterns")


## A season's length is the show's own (8 for an older bar): tonight's episode, the finale.
func test_a_season_as_long_as_chosen() -> void:
	var show := ShowSeasons.fresh()
	assert_int(ShowSeasons.episodes(show)).is_equal(8)
	show["episodes"] = 4
	assert_dict(ShowSeasons.tonight(show)).is_equal({"season": 1, "episode": 1, "of": 4, "finale": false})
	assert_bool(ShowSeasons.record(show, 1, 6.0)).is_false()
	assert_bool(ShowSeasons.record(show, 2, 6.0)).is_false()
	assert_bool(ShowSeasons.record(show, 3, 6.0)).is_false()
	assert_bool(ShowSeasons.tonight(show)["finale"]).is_true()
	assert_bool(ShowSeasons.record(show, 4, 6.0)).is_true()  # (the finale: the verdict comes after it)
	show["episodes"] = 3  # (no longer one of the meeting's: 4 is the quick season)
	assert_int(ShowSeasons.episodes(show)).is_equal(8)
	show["episodes"] = 7
	assert_int(ShowSeasons.episodes(show)).is_equal(8)  # (not one of the meeting's: the show's own)


## In a batch the crew set the show up: the same picks for the same bar, always from the
## meeting's choices, the show always starting on the phone stream.
func test_the_autopilot_sets_the_show_up() -> void:
	var picks: Dictionary = Autopilot.new("bar-1 nights 0").setup_choices()
	assert_dict(picks).is_equal(Autopilot.new("bar-1 nights 0").setup_choices())
	assert_dict(SetupChoices.tidy(picks)).is_equal(picks)  # (every pick a real choice)
	assert_str(str(picks["rung"])).is_equal("phone")
	var lengths := {}
	var levels := {}
	for k in 40:
		var season: Dictionary = Autopilot.new("bar-%d nights 8" % k).season_choices()
		lengths[int(season["episodes"])] = true
		levels[str(season["content"])] = true
	assert_int(lengths.size()).is_greater(1)  # (a batch tries them)
	assert_int(levels.size()).is_equal(3)
