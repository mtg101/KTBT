extends GdUnitTestSuite
## Tests for scripts/rules/minute_ratings.gd and scripts/bar/minute_line.gd: the minute-by-minute
## ratings (분당 시청률) on the PD's desk: never falling when nothing's done, bumps fading back to
## the level, the camera making them bigger, the peak, the rung's units and the Hangul explained.

const MinuteRatings = preload("res://scripts/rules/minute_ratings.gd")
const MinuteLine = preload("res://scripts/bar/minute_line.gd")
const NightRules = preload("res://scripts/rules/night_rules.gd")
const Hangul = preload("res://scripts/rules/hangul.gd")
const Ladder = preload("res://scripts/rules/ladder.gd")
const Text = preload("res://scripts/rules/text.gd")

const OPEN := float(NightRules.OPEN_MINUTES)


func test_doing_nothing_never_makes_it_fall() -> void:
	var line := MinuteLine.new()
	var level := 1.5
	var last := 0.0
	for minute in 200:  # (the night's own life: the level only ever climbs)
		if minute % 40 == 0:
			level += 0.3
		line.tick(OPEN + minute, level)
	for one in line.samples:
		assert_float(float(one["level"])).is_greater_equal(last)
		assert_float(float(one["level"])).is_equal_approx(float(one["base"]), 0.001)  # (nothing aired: no bumps)
		last = float(one["level"])
	assert_dict(line.peak()).is_empty()
	assert_float(MinuteRatings.peak_points(line.peak())).is_equal(0.0)


func test_a_bump_fades_back_to_the_level_never_below() -> void:
	var bumps := [MinuteRatings.bump("moment", OPEN + 10, "Ji-ho's big moment", false, 4)]
	assert_float(float(bumps[0]["height"])).is_equal_approx(MinuteRatings.BUMPS["moment"] + MinuteRatings.MOMENT_PER_SIZE, 0.001)
	assert_float(MinuteRatings.level(2.0, bumps, OPEN + 9)).is_equal_approx(2.0, 0.001)  # (before it)
	assert_float(MinuteRatings.level(2.0, bumps, OPEN + 10)).is_equal_approx(2.0 + float(bumps[0]["height"]), 0.001)
	assert_float(MinuteRatings.lift(bumps, OPEN + 10 + MinuteRatings.HALF_LIFE)).is_equal_approx(float(bumps[0]["height"]) / 2.0, 0.001)
	assert_float(MinuteRatings.level(2.0, bumps, OPEN + 200)).is_equal_approx(2.0, 0.001)  # (settled back: never under the level)


func test_the_camera_on_them_makes_a_bigger_bump() -> void:
	var off := MinuteRatings.bump("card", OPEN, "a phone rings, on Ji-ho")
	var on := MinuteRatings.bump("card", OPEN, "a phone rings, on Ji-ho", true)
	assert_float(float(on["height"])).is_equal_approx(float(off["height"]) * MinuteRatings.ON_CAMERA, 0.01)
	assert_float(float(MinuteRatings.bump("nothing_much", OPEN, "")["height"])).is_equal(0.0)


func test_a_moment_caught_on_the_b_cam_makes_a_smaller_bump() -> void:
	var wide := MinuteRatings.bump("moment", OPEN, "Ji-ho's big moment", false, 3)
	var b_cam := MinuteRatings.bump("moment", OPEN, "Ji-ho's big moment", false, 3, true)
	assert_float(float(b_cam["height"])).is_equal_approx(float(wide["height"]) * MinuteRatings.B_CAM, 0.01)
	assert_bool(bool(b_cam["b_cam"])).is_true()
	assert_bool(bool(wide["b_cam"])).is_false()
	assert_str(MinuteRatings.log_text(b_cam, 2.0)).contains("(on the B-cam)")
	var line := MinuteLine.new()
	line.add("moment", OPEN, "Ji-ho's big moment", false, 3, "", true)
	assert_int(int(line.counts()["b_cam"])).is_equal(1)


func test_the_peak_is_the_biggest_bump_and_counts_a_little() -> void:
	var line := MinuteLine.new()
	line.tick(OPEN, 1.5)
	line.add("card", OPEN + 20, "a phone rings, on Ji-ho")
	line.tick(OPEN + 60, 2.0)
	line.add("moment", OPEN + 90, "Min-jun's big moment", true, 5)
	line.tick(OPEN + 120, 3.0)
	var top := line.peak()
	assert_float(float(top["at"])).is_equal(OPEN + 90)
	assert_str(str(top["why"])).is_equal("Min-jun's big moment")
	assert_str(MinuteRatings.peak_words(top)).is_equal("the peak minute, 7:30pm: Min-jun's big moment")
	assert_float(MinuteRatings.peak_points(top)).is_equal_approx(snappedf((1.0 + 2 * MinuteRatings.MOMENT_PER_SIZE) * MinuteRatings.ON_CAMERA * MinuteRatings.PEAK_SHARE, 0.1), 0.001)
	# Once a night where it should be: the same card on the same person, the first snow.
	assert_dict(line.add("card", OPEN + 130, "again", false, 0, "card:phone:Ji-ho")).is_not_empty()
	assert_dict(line.add("card", OPEN + 131, "again", false, 0, "card:phone:Ji-ho")).is_empty()
	var counts := line.counts()
	assert_int(int(counts["bumps"]["card"])).is_equal(2)
	assert_int(int(counts["on_camera"])).is_equal(1)
	assert_float(float(counts["points"])).is_less_equal(MinuteRatings.PEAK_MOST)
	# No samples past 3am.
	line.tick(float(NightRules.CLOSE_MINUTES) + 30, 3.0)
	assert_float(float(line.samples[-1]["at"])).is_equal(float(NightRules.CLOSE_MINUTES))


func test_on_every_rung_it_says_what_the_top_bar_does_at_rest_and_more_when_bumped() -> void:
	var channel_total := 8240
	for score in [1.5, 2.0, 3.7, 6.4, 10.0, 14.2]:
		# At rest, the top bar's own number (Ladder.short, as its label shows it).
		assert_str(MinuteRatings.figure(score, "phone")).is_equal(Ladder.short(score, "phone") + " views")
		assert_str(MinuteRatings.figure(score, "video", -1.0, channel_total)).is_equal(Ladder.short(score, "video", Ladder.subscribers_after(channel_total, score, "video")) + " subscribers")
		assert_str(MinuteRatings.figure(score, "network")).is_equal(Ladder.short(score, "network"))
		# Bumped, always more than at rest (the views' little spread never makes a bump read lower).
		for bump in [0.1, 0.8, 1.6]:
			assert_int(_number(MinuteRatings.figure(score + bump, "phone", score))).is_greater_equal(_number(MinuteRatings.figure(score, "phone")))
			assert_int(_number(MinuteRatings.figure(score + bump, "video", score, channel_total))).is_greater_equal(_number(MinuteRatings.figure(score, "video", score, channel_total)))
			assert_float(float(MinuteRatings.figure(score + bump, "network", score).trim_suffix("%"))).is_greater(score - 0.05)
	assert_str(MinuteRatings.word("phone")).is_equal(MinuteRatings.VIEWS_WORD)
	assert_str(MinuteRatings.word("video")).is_equal("구독자")
	assert_str(MinuteRatings.word("network")).is_equal(MinuteRatings.WORD)


## "1.2K views" -> 1200, "12.4K subscribers" -> 12400.
func _number(shown: String) -> int:
	var figure := shown.get_slice(" ", 0)
	return roundi(float(figure.trim_suffix("K")) * 1000.0) if figure.ends_with("K") else int(figure)


func test_its_units_by_rung_and_its_hangul_explained() -> void:
	assert_str(MinuteRatings.figure(4.2, "network")).is_equal("4.2%")
	for word in [MinuteRatings.WORD, MinuteRatings.VIEWS_WORD, "분당 최고"]:
		assert_bool(Hangul.MEANINGS.has(word)).is_true()
	# Its hover card: the word with its English beside it (a hover can't have a hover), now, the peak and why.
	var card := MinuteRatings.card(4.2, {"at": OPEN + 30, "level": 5.0, "base": 4.0, "why": "the cat's theft"}, "network")
	assert_str(str(card["title"])).is_equal("분당 시청률 · minute-by-minute ratings")
	assert_str(str(MinuteRatings.card(4.2, {}, "phone")["title"])).is_equal("분당 조회수 · minute-by-minute views")
	var words := Text.card_text(card)
	assert_str(words).contains("Now: 4.2%").contains("Peak: 5.0% at 6:30pm · the cat's theft").contains("never falls because you did nothing")
	assert_str(Text.card_text(MinuteRatings.card(4.2, {}, "network"))).contains("Peak: none yet")
