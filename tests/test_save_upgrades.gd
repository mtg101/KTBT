extends GdUnitTestSuite
## Tests for scripts/save/save_upgrades.gd (older bars brought up to date in one place) and the
## diary's cap in scripts/save/save_store.gd.

const SaveUpgrades = preload("res://scripts/save/save_upgrades.gd")
const SaveStore = preload("res://scripts/save/save_store.gd")
const CatRules = preload("res://scripts/rules/cat_rules.gd")
const ShowSeasons = preload("res://scripts/rules/show_seasons.gd")

const OLD_OWNER := {"name": "Kim Sung-ho", "age": 58, "gender": "man", "title": "Ajusshi"}


func test_an_old_bar_gets_what_the_game_can_fill_in_once() -> void:
	var bar := {"id": "old-pocha", "name": "Old Pocha", "owner": OLD_OWNER.duplicate()}
	var changed := SaveUpgrades.upgrade(bar)
	assert_array(changed).contains(["owner_look", "owner_life", "show", "hours"])
	assert_dict(bar["hours"]).is_equal({"open": 18 * 60, "close": 27 * 60})  # (a bar from before its own hours: 6pm to 3am, as every night was)
	assert_dict(bar["show"]).is_equal(ShowSeasons.fresh("network"))  # (a bar from before seasons: season 1 starts next night, on network TV, where its show always was)
	var before_ladder := {"id": "ladder-pocha", "owner": bar["owner"], "cat": bar.get("cat", {}), "show": {"season": 2, "aired": 3}, "hours": bar["hours"]}  # (a bar from before the ladder: on cable)
	assert_array(SaveUpgrades.upgrade(before_ladder)).contains(["rung", "version 1 to 2"])
	assert_str(str(before_ladder["show"]["rung"])).is_equal("network")
	var retired := {"id": "cable-pocha", "owner": bar["owner"], "cat": bar.get("cat", {}), "show": {"season": 1, "aired": 2, "rung": "cable"}, "hours": bar["hours"]}  # (a rung there was for a day)
	assert_array(SaveUpgrades.upgrade(retired)).contains(["rung", "version 1 to 2"])
	assert_str(str(retired["show"]["rung"])).is_equal("network")
	assert_str(str(SaveStore.new_bar("New Pocha", "", OLD_OWNER)["show"]["rung"])).is_equal("phone")  # (a new bar starts on the phone stream)
	assert_dict(SaveStore.new_bar("New Pocha", "", OLD_OWNER)["hours"]).is_equal({"open": 18 * 60, "close": 27 * 60})  # (and opens 6pm to 3am)
	assert_bool(bar["owner"].has("look")).is_true()
	assert_str(str(bar["owner"].get("family", ""))).is_not_empty()
	assert_array(SaveUpgrades.upgrade(bar)).is_empty()  # (once: next time, nothing to do)
	# A cat from before nicknames gets one (the old name kept), once.
	var with_cat := {"id": "cat-pocha", "owner": bar["owner"], "cat": {"name": "Ji-eun", "coat": "black", "personality": "lazy", "hangul": "지은"}, "hours": bar["hours"]}
	assert_array(SaveUpgrades.upgrade(with_cat)).contains(["cat_nickname", "show", "version 1 to 2"])
	assert_bool(CatRules.nicknames_for("black").has(str(with_cat["cat"]["name"]))).is_true()
	assert_str(str(with_cat["cat"]["former_name"])).is_equal("Ji-eun")
	assert_str(str(with_cat["cat"]["hangul"])).is_equal(str(CatRules.CAT_NICKNAMES[with_cat["cat"]["name"]]["hangul"]))
	assert_array(SaveUpgrades.upgrade(with_cat)).is_empty()
	# A bar from when takings were kept: they go (the ratings are the score, 19 Nov), once.
	var with_takings := {"id": "rich-pocha", "owner": bar["owner"], "takings": 412000, "night_log": [{"night": 1, "customers": 9, "takings": 98000}], "hours": bar["hours"]}
	assert_array(SaveUpgrades.upgrade(with_takings)).contains(["takings", "show", "version 1 to 2"])
	assert_bool(with_takings.has("takings")).is_false()
	assert_dict(with_takings["night_log"][0]).is_equal({"night": 1, "customers": 9})
	assert_array(SaveUpgrades.upgrade(with_takings)).is_empty()


func test_what_an_old_bar_still_needs_the_ai_for() -> void:
	var bar := {"owner": OLD_OWNER.duplicate(), "cat": {"name": "Nabi", "hangul": "나비"}, "menu": [{"id": "soju"}]}
	assert_array(SaveUpgrades.ai_needs(bar)).contains_exactly(["hangul", "founding_regulars", "signatures"])
	bar["owner"]["hangul"] = "김성호"
	bar["regulars"] = []
	bar["signatures_by"] = "game"
	assert_array(SaveUpgrades.ai_needs(bar)).is_empty()
	bar.erase("regulars")
	assert_array(SaveUpgrades.ai_needs(bar, true, false)).is_empty()  # (founding regulars off, in a test)
	assert_array(SaveUpgrades.ai_needs({"owner": {"hangul": "김성호"}, "cat": {"name": "Nabi", "hangul": "나비"}, "regulars": []})).is_empty()  # (the classic menu: no signatures to make)
	assert_array(SaveUpgrades.ai_needs({"owner": {"hangul": "김성호"}, "regulars": []})).is_equal(["cat"])  # (a bar from before cats: one now)


func test_upgrades_go_by_version() -> void:
	assert_int(SaveStore.VERSION).is_equal(2)
	assert_int(int(SaveStore.new_bar("New Pocha", "", OLD_OWNER)["version"])).is_equal(SaveStore.VERSION)
	assert_array(SaveUpgrades.upgrade(SaveStore.new_bar("New Pocha", "", OLD_OWNER))).is_empty()  # (a new bar: nothing to do)
	var old := {"id": "old-pocha", "name": "Old Pocha", "owner": OLD_OWNER.duplicate(), "version": 1}
	assert_array(SaveUpgrades.upgrade(old)).contains(["version 1 to 2"])
	assert_int(int(old["version"])).is_equal(2)
	var today := {"id": "new-pocha", "name": "New Pocha", "owner": OLD_OWNER.duplicate(), "version": 2}
	assert_array(SaveUpgrades.upgrade(today)).is_empty()  # (version 1's step not run on it: it's been through it)
	assert_bool(today.has("hours")).is_false()
	var newer := {"id": "later-pocha", "owner": OLD_OWNER.duplicate(), "version": 9}
	assert_array(SaveUpgrades.upgrade(newer)).is_empty()  # (from a newer game: left as it is)
	assert_int(int(newer["version"])).is_equal(9)


## The shapes older bars were saved in (as the bars saved on the PC were, 5 Dec, by their keys
## alone): the first, from before seasons and hours; 30 Nov's, before its own hours; a bar from
## before cats and regulars.
const PAST_SHAPES := [
	{"id": "first-pocha", "name": "First Pocha", "owner": {"name": "Kim Sung-ho", "age": 58, "gender": "man", "title": "Ajusshi"}},
	{"id": "nov-pocha", "name": "Nov Pocha", "name_meaning": "", "version": 1, "visits": 3, "nights": 47, "first_day": 2, "first_date": 300,
		"history": [], "night_log": [], "created": 1, "last_played": 2, "cat": {"name": "Gamja", "hangul": "감자", "coat": "black", "personality": "lazy", "sex": "he"},
		"show": {"season": 6, "aired": 3, "rung": "network"}, "owner": {"name": "Park Ji-hyun", "hangul": "박지현", "age": 45, "gender": "woman", "title": "Ajumma"},
		"regulars": [], "menu": [], "signatures_by": "game", "diary": []},
	{"id": "catless-pocha", "name": "Catless Pocha", "version": 1, "owner": {"name": "Lee Mi-ok", "hangul": "이미옥", "age": 61, "gender": "woman", "title": "Halmeoni"}},
]


func test_every_past_shape_comes_up_to_a_new_bar_s_keys() -> void:
	var fresh := SaveStore.new_bar("New Pocha", "", OLD_OWNER)
	for shape in PAST_SHAPES:
		var bar: Dictionary = (shape as Dictionary).duplicate(true)
		SaveUpgrades.upgrade(bar)
		for key in fresh:
			if key == "cat" and not bar.has("cat"):
				assert_array(SaveUpgrades.ai_needs(bar)).override_failure_message("%s: no cat, and none asked for" % bar["id"]).contains(["cat"])
				continue
			assert_bool(bar.has(key)).override_failure_message("%s lacks %s once it's upgraded" % [bar["id"], key]).is_true()
		assert_int(int(bar["version"])).is_equal(SaveStore.VERSION)
		assert_array(SaveUpgrades.upgrade(bar)).override_failure_message("%s: upgraded twice" % bar["id"]).is_empty()
	var kept := (PAST_SHAPES[1] as Dictionary).duplicate(true)
	SaveUpgrades.upgrade(kept)
	assert_int(int(kept["nights"])).is_equal(47)  # (what it had, kept)
	assert_str(str(kept["cat"]["name"])).is_equal("Gamja")


func test_a_bar_keeps_its_latest_diary_entries() -> void:
	var bar := {}
	for night in SaveStore.DIARY_LIMIT + 5:
		SaveStore.record_diary(bar, {"night": night + 1, "text": "Night %d." % (night + 1)})
	assert_int(bar["diary"].size()).is_equal(SaveStore.DIARY_LIMIT)
	assert_int(int(bar["diary"][0]["night"])).is_equal(6)  # (the oldest went)
	SaveStore.record_diary(bar, {"night": SaveStore.DIARY_LIMIT + 5, "text": "Written again."})  # (the same night: replaced)
	assert_int(bar["diary"].size()).is_equal(SaveStore.DIARY_LIMIT)
	assert_str(str(bar["diary"][-1]["text"])).is_equal("Written again.")
