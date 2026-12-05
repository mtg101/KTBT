extends "res://tests/support/bar_test.gd"
## Tests for weather that changes in the night: the turns (scripts/rules/weather_turns.gd: each
## season's, when and how often, the rain card below freezing), the night's part that plays one
## (scripts/bar/weather_turns.gd), and a turn in the tent (visit.gd: the picture faded across, the
## street, the AI told, the diary's both weathers).

const WeatherTurns = preload("res://scripts/rules/weather_turns.gd")
const WeatherTurnsPart = preload("res://scripts/bar/weather_turns.gd")
const NightRules = preload("res://scripts/rules/night_rules.gd")
const Night = preload("res://scripts/bar/night.gd")
const NightEvents = preload("res://scripts/bar/night_events.gd")
const NightStats = preload("res://scripts/bar/night_stats.gd")
const Seasons = preload("res://scripts/rules/seasons.gd")

const SCENE := "res://scenes/visit.tscn"
const TEST_SAVES := "user://test_saves_weather_turns/"
const TEST_STATS := "user://test_stats_weather_turns/"
const TEST_TRANSCRIPTS := "user://test_transcripts_weather_turns/"


func _setup() -> void:
	Hooks.random_seed = 9753
	Hooks.run_clock = false  # (the clock held: a slow machine ran the whole night out before anything happened, GitHub 5 Dec)

const OPEN := 18 * 60
const CLOSE := 27 * 60


func test_each_turn_becomes_the_weather_it_says() -> void:
	for season in WeatherTurns.TURNS:
		assert_bool(Seasons.SEASONS.has(season)).override_failure_message(season).is_true()
		for turn in WeatherTurns.TURNS[season]:
			assert_str(NightRules.weather_kind(str(turn["to"]))).override_failure_message("%s: \"%s\"" % [season, turn["to"]]).is_equal(str(turn["kind"]))
			assert_bool((turn["from"] as Array).has(str(turn["kind"]))).override_failure_message("%s turns to what it was" % turn["to"]).is_false()
	# Every season's weather has somewhere to go, most of it into or out of rain or snow.
	for season in Seasons.WEATHER:
		var some := 0
		for option in Seasons.WEATHER[season]:
			if not WeatherTurns.fits(season, str(option["text"])).is_empty():
				some += 1
		assert_int(some).override_failure_message(season).is_greater(0)


func test_about_one_night_in_four_once_between_its_hours() -> void:
	assert_float(WeatherTurns.TURN_CHANCE).is_equal(0.25)
	assert_dict(WeatherTurns.plan("winter", "clear, bitterly cold air", OPEN, CLOSE, 0.3, 0.0, 0.5)).is_empty()  # (three nights in four: none)
	var turn := WeatherTurns.plan("winter", "clear, bitterly cold air", OPEN, CLOSE, 0.1, 0.0, 0.0)
	assert_str(str(turn["to"])).is_equal("snow starting to fall on the tarp")  # (the likeliest first)
	assert_int(int(turn["at"])).is_equal(OPEN + WeatherTurns.AFTER_OPEN)
	assert_int(int(WeatherTurns.plan("winter", "clear, bitterly cold air", OPEN, CLOSE, 0.1, 0.0, 1.0)["at"])).is_equal(CLOSE - WeatherTurns.BEFORE_CLOSE)
	assert_str(str(WeatherTurns.plan("winter", "clear, bitterly cold air", OPEN, CLOSE, 0.1, 0.99, 0.5)["to"])).contains("sleet")
	assert_str(str(WeatherTurns.plan("winter", "clear, bitterly cold air", OPEN, CLOSE, 0.1, 0.0, 0.5, false)["to"])).contains("sleet")  # (not snowed yet this winter: never into snow)
	assert_dict(WeatherTurns.plan("winter", "clear, bitterly cold air", OPEN, OPEN + 120, 0.1, 0.0, 0.5)).is_empty()  # (too short a night)
	assert_dict(WeatherTurns.plan("summer", "a warm spring breeze", OPEN, CLOSE, 0.1, 0.0, 0.5)).is_empty()  # (nothing that fits)
	assert_str(str(WeatherTurns.plan("monsoon", "light drizzle", OPEN, CLOSE, 0.0, 0.0, 0.5)["kind"])).is_equal("rain")


func test_the_rain_card_below_freezing_is_sleet() -> void:
	assert_str(WeatherTurns.card_weather("a sudden downpour", "winter", "freezing fog")).is_equal(WeatherTurns.FREEZING_CARD)
	assert_str(WeatherTurns.card_weather("a sudden downpour", "winter", "a raw, cold wind off the river")).is_equal(WeatherTurns.FREEZING_CARD)
	assert_str(WeatherTurns.card_weather("a sudden downpour", "autumn", "clear, bitterly cold air")).is_equal(WeatherTurns.FREEZING_CARD)
	assert_str(WeatherTurns.card_weather("a sudden downpour", "summer", "a muggy summer heat")).is_equal("a sudden downpour")
	assert_str(NightRules.weather_kind(WeatherTurns.FREEZING_CARD)).is_equal("drizzle")  # (it falls as rain does, lighter)


func _part(turned: Array) -> WeatherTurnsPart:
	var part := WeatherTurnsPart.new()
	part.night = Night.new()
	part.night.events = NightEvents.new()
	part.night.weather = "clear, bitterly cold air"
	part.turn = func(weather: String): turned.append(weather)
	part.narrate = func(text: String): turned.append(text)
	return part


func test_the_night_s_turn_played_once_when_its_time_comes() -> void:
	var turned: Array = []
	var part := _part(turned)
	part.planned = WeatherTurns.plan("winter", part.night.weather, OPEN, CLOSE, 0.0, 0.0, 0.0)
	part.tick(OPEN + 30)
	assert_array(turned).is_empty()
	part.tick(OPEN + WeatherTurns.AFTER_OPEN + 1)
	assert_array(turned).is_equal(["snow starting to fall on the tarp", "Snow starts to fall, settling on the tarp."])
	part.tick(OPEN + 300)
	assert_int(turned.size()).is_equal(2)  # (once)
	assert_str(str(part.night.stats.story["weather_turn"]["to"])).is_equal("snow starting to fall on the tarp")
	assert_int(part.night.events.of_kind("weather_turned").size()).is_equal(1)
	assert_str(NightStats.weather_turn_text(part.night.stats.story["weather_turn"])).is_equal("The weather turned at 7:31pm: snow starting to fall on the tarp")
	# Off (the tests' nights): none planned.
	part.on = false
	part.new_night("winter", part.night.weather, OPEN, CLOSE, RandomNumberGenerator.new())
	assert_dict(part.planned).is_empty()


func test_a_turn_in_the_tent() -> void:
	var runner := scene_runner(SCENE)
	var scene = runner.scene()
	assert_bool(await _wait_until(func(): return not scene.busy and not scene._owner.is_empty())).is_true()
	scene._night_weather = "a mild, clear evening"
	scene._weather_turns.planned = {"from": scene._night_weather, "to": "light rain setting in", "kind": "drizzle", "said": "A light rain sets in, pattering on the tarp.", "at": int(scene._clock)}
	scene._weather_turns.turned = false
	assert_bool(await _wait_until(func(): return scene._weather_turns.turned)).override_failure_message("never turned").is_true()
	assert_str(scene._weather_kind).is_equal("drizzle")
	assert_str(scene._night_weather).is_equal("light rain setting in")
	assert_bool(scene._street_lights.reflecting).is_true()  # (the road wet)
	assert_str(str(Game.bar["last_weather"])).is_equal("light rain setting in")  # (tomorrow follows on from it)
	assert_str(_transcript(runner)).contains("A light rain sets in")
	assert_str(str(scene._night.stats.story["weather_turn"]["to"])).is_equal("light rain setting in")
