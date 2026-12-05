extends RefCounted
## Tonight's weather turning (rules/weather_turns.gd): planned as the night opens (whether, when and
## to what), and when the clock gets there handed to the tent (turn: visit.gd's _change_weather,
## which fades the picture across), narrated. Once a night at most. Counted (night.stats.story
## "weather_turn"), logged, and a night event ("weather_turned").

const Night = preload("res://scripts/bar/night.gd")
const WeatherTurns = preload("res://scripts/rules/weather_turns.gd")
const DebugLog = preload("res://scripts/debug_log.gd")

var night: Night
var turn: Callable  # (weather words) -> void: the tent's weather changed, faded across (and how the night ends, for tomorrow's)
var narrate: Callable  # (text) -> void
var on := true  # (off for the tests' nights: Hooks.weather_turns)
var planned := {}  # tonight's turn ({} for none): WeatherTurns.plan's
var turned := false


## A new night (its season, weather and hours, game minutes): whether and when it turns, rolled.
## snowed: whether it's snowed yet this winter (if not, it never turns to snow).
func new_night(season: String, weather: String, open_at: int, close_at: int, dice: RandomNumberGenerator, snowed: bool = true) -> void:
	turned = false
	planned = WeatherTurns.plan(season, weather, open_at, close_at, dice.randf(), dice.randf(), dice.randf(), snowed) if on else {}
	if not planned.is_empty():
		DebugLog.say("Weather", "tonight turns at %d: \"%s\" to \"%s\"" % [int(planned["at"]), weather, planned["to"]])


## The clock's moved on (game minutes): the weather turns once it's time.
func tick(clock: float) -> void:
	if turned or planned.is_empty() or clock < float(planned["at"]):
		return
	turned = true
	var from := night.weather
	turn.call(str(planned["to"]))
	narrate.call(str(planned["said"]))
	night.stats.story["weather_turn"] = {"from": from, "to": planned["to"], "at": int(clock)}
	if night.events != null:
		night.events.emit_event("weather_turned", clock, {"from": from, "to": planned["to"]})
	DebugLog.say("Weather", "turned at %d: \"%s\" to \"%s\"" % [int(clock), from, planned["to"]])
