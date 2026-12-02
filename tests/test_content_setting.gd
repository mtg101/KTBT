extends GdUnitTestSuite
## Tests for scripts/rules/content_setting.gd: the show's content setting (Family 12, Standard
## 15, Late night 19): what the AI's told, what the checks and the write-ins let through, and that
## Standard is the game as it was.

const ContentSetting = preload("res://scripts/rules/content_setting.gd")
const Talk = preload("res://scripts/rules/talk.gd")
const Plants = preload("res://scripts/rules/plants.gd")
const Prompts = preload("res://scripts/ai/prompts.gd")
const Hangul = preload("res://scripts/rules/hangul.gd")


func after_test() -> void:
	ContentSetting.level = ContentSetting.DEFAULT


func test_levels_badges_and_unknowns() -> void:
	assert_array(ContentSetting.ORDER).is_equal(["family", "standard", "late_night"])
	assert_str(ContentSetting.badge("family")).is_equal("12세+")
	assert_str(ContentSetting.badge("standard")).is_equal("15세+")
	assert_str(ContentSetting.badge("late_night")).is_equal("19세+")
	assert_str(ContentSetting.name_of("late_night")).is_equal("Late night (19+)")
	assert_str(ContentSetting.of("x-rated")).is_equal("standard")  # (anything else: the default)
	assert_str(ContentSetting.of_show({})).is_equal("standard")  # (an older bar's)
	assert_str(ContentSetting.of_show({"content": "family"})).is_equal("family")
	assert_bool(Hangul.MEANINGS.has("세")).is_true()  # (the badge's Hangul, explained on hover)
	assert_str(ContentSetting.hover("family")).contains("12 and over")


## Standard tells the AI nothing new (the game as it was); the others each have their note,
## added to the writers' room guide every prompt starts with.
func test_what_the_ai_is_told() -> void:
	ContentSetting.level = "standard"
	assert_str(Prompts.style_guide()).is_equal(Prompts.STYLE_GUIDE)
	ContentSetting.level = "family"
	assert_str(Prompts.style_guide()).contains("no swearing at all")
	assert_str(Prompts.style_guide()).starts_with(Prompts.STYLE_GUIDE)
	ContentSetting.level = "late_night"
	assert_str(Prompts.style_guide()).contains("never anything explicit")
	var messages := Prompts.owner_messages("woman")
	assert_str(str(messages[0]["content"])).contains("Late night")


## Swearing's refused in a line at Family only; frank talk of sex gets through at Late night only;
## bodies, looks and harassment are refused at every level.
func test_what_the_checks_let_through() -> void:
	var swearing := "Oh, damn it, the ramyeon's boiled over."
	var frank := "We haven't had sex in a year, and I don't even miss it."
	var body := "Nice legs, by the way."
	for level in ContentSetting.ORDER:
		ContentSetting.level = level
		assert_bool(ContentSetting.line_problem(swearing) != "").override_failure_message(level).is_equal(level == "family")
		assert_bool(Talk.crosses_line(frank) == "").override_failure_message(level).is_equal(level == "late_night")
		assert_str(Talk.crosses_line(body)).override_failure_message(level).is_not_empty()
	assert_str(ContentSetting.line_problem(swearing, "family")).contains("Family")
	assert_str(ContentSetting.line_problem("Hello there, how was work?", "family")).is_empty()  # ("hell" is a word, not a part of one)


## The PD's write-ins: frank talk through at Late night; self-harm never.
func test_the_write_ins_hard_limits() -> void:
	ContentSetting.level = "standard"
	assert_str(str(Plants.check_written("cue_card", "the worst sex of their life")["problem"])).is_not_empty()
	ContentSetting.level = "late_night"
	assert_str(str(Plants.check_written("cue_card", "the worst sex of their life")["problem"])).is_empty()
	assert_str(str(Plants.check_written("cue_card", "wanting to kill myself")["problem"])).is_not_empty()
	assert_bool(Plants.hard_limits().has("suicide")).is_true()
