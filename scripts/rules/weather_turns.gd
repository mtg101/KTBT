extends RefCounted
## Weather that changes in the night (Stage 2 of the 5 Dec low-hanging fruit; the user: "it could
## change during the night (rain setting in after midnight), the sound and visuals fading across"):
## about one night in TURN_CHANCE turns, once at most, mostly into or out of rain or snow, from
## the turns its season has for tonight's kind of weather. Pure: bar/weather_turns.gd plans and
## plays it. Also the rain card's weather below freezing (card_weather): sleet, not a downpour.

const NightRules = preload("res://scripts/rules/night_rules.gd")

const TURN_CHANCE := 0.25  # (the user, 5 Dec: "that sounds like a good place to start")
const AFTER_OPEN := 90  # game minutes after opening before it can turn (the night's set first)
const BEFORE_CLOSE := 60  # ...and before closing (long enough to be seen)

## Each season's turns: from tonight's kinds (NightRules.weather_kind; "" a clear night) to new
## words (as the prompts and the transcript say it; its kind, "kind", checked by the tests), what's
## narrated as it turns, and how likely among those that fit.
const TURNS := {
	"winter": [
		{"from": ["", "cold"], "to": "snow starting to fall on the tarp", "kind": "snow", "said": "Snow starts to fall, settling on the tarp.", "weight": 3.0},
		{"from": ["snow"], "to": "the flurries stopping, the night cold and still", "kind": "cold", "said": "The snow stops. The night goes cold and still.", "weight": 2.0},
		{"from": ["fog"], "to": "the air clearing, bitterly cold", "kind": "cold", "said": "The fog lifts. Bitterly cold, and clear.", "weight": 2.0},
		{"from": ["cold", "fog"], "to": "sleet coming down, half rain, half snow", "kind": "drizzle", "said": "Sleet starts coming down, half rain, half snow.", "weight": 1.0},
	],
	"spring": [
		{"from": ["", "breeze"], "to": "light rain setting in", "kind": "drizzle", "said": "A light rain sets in, pattering on the tarp.", "weight": 3.0},
		{"from": ["drizzle"], "to": "the sky clearing to a mild night", "kind": "", "said": "The drizzle stops; the sky clears.", "weight": 2.0},
		{"from": ["fog"], "to": "a warm breeze clearing the air", "kind": "breeze", "said": "A warm breeze blows the yellow dust away.", "weight": 1.0},
	],
	"monsoon": [
		{"from": ["drizzle", "muggy"], "to": "monsoon downpour: heavy rain hammering the tarp", "kind": "rain", "said": "The monsoon opens up: rain hammering the tarp.", "weight": 3.0},
		{"from": ["rain"], "to": "easing to a light drizzle", "kind": "drizzle", "said": "The downpour eases to a drizzle.", "weight": 2.0},
	],
	"summer": [
		{"from": ["", "muggy"], "to": "a summer storm: heavy rain drumming on the tarp", "kind": "rain", "said": "Thunder, then a summer storm: rain drumming on the tarp.", "weight": 2.0},
		{"from": ["rain"], "to": "the storm passed, the street steaming", "kind": "", "said": "The storm passes. The street steams.", "weight": 2.0},
	],
	"autumn": [
		{"from": ["", "breeze"], "to": "a cold autumn rain setting in", "kind": "drizzle", "said": "A cold autumn rain sets in.", "weight": 2.0},
		{"from": ["fog"], "to": "crisp, clear air as the mist lifts", "kind": "", "said": "The fog lifts: crisp, clear air.", "weight": 1.0},
		{"from": ["drizzle"], "to": "the sky clearing, crisp and cool", "kind": "", "said": "The drizzle stops. Crisp and cool.", "weight": 1.0},
	],
}

## The rain card below freezing (a winter night, cold, snowing or foggy): sleet, not a downpour.
const FREEZING_CARD := "a sudden burst of sleet, half rain, half snow"
const FREEZING_CARD_SAID := "Out of nowhere, sleet: half rain, half snow, rattling on the tarp."


## The turns that fit tonight's weather this season (snowed: whether it's snowed yet this winter;
## if not, never into snow: the first snow's a moment of its own, at 6pm, Seasons.FIRST_SNOW).
static func fits(season: String, weather: String, snowed: bool = true) -> Array:
	var kind := NightRules.weather_kind(weather)
	return TURNS.get(season, []).filter(func(turn): return (turn["from"] as Array).has(kind) and str(turn["to"]) != weather and (snowed or str(turn["kind"]) != "snow"))


## Tonight's turn, or {} for none: {"from", "to", "kind", "said", "at" (game minutes)}. roll:
## whether it turns (under TURN_CHANCE); pick: which of the turns that fit; when: where between
## AFTER_OPEN and BEFORE_CLOSE (0 to 1). open_at, close_at: tonight's hours, game minutes. snowed: as fits.
static func plan(season: String, weather: String, open_at: int, close_at: int, roll: float, pick: float, when: float, snowed: bool = true) -> Dictionary:
	if roll >= TURN_CHANCE:
		return {}
	var choices := fits(season, weather, snowed)
	var first := open_at + AFTER_OPEN
	var last := close_at - BEFORE_CLOSE
	if choices.is_empty() or last <= first:
		return {}
	var total := 0.0
	for turn in choices:
		total += float(turn["weight"])
	var at := clampf(pick, 0.0, 0.9999) * total
	var picked: Dictionary = choices[-1]
	for turn in choices:
		at -= float(turn["weight"])
		if at < 0.0:
			picked = turn
			break
	return {"from": weather, "to": picked["to"], "kind": picked["kind"], "said": picked["said"], "at": first + roundi(clampf(when, 0.0, 1.0) * (last - first))}


## The rain card's weather tonight (base: the card's own, "a sudden downpour"): below freezing,
## sleet instead (the 30 Nov run: "the rain card in midwinter freezing fog gave 'a sudden downpour'").
static func card_weather(base: String, season: String, weather: String) -> String:
	return FREEZING_CARD if freezing(season, weather) else base


## Whether it's below freezing tonight: winter, and cold, snowing or foggy (or the words say so).
static func freezing(season: String, weather: String) -> bool:
	var w := weather.to_lower()
	return (season == "winter" and NightRules.weather_kind(weather) in ["cold", "snow", "fog"]) or w.contains("freezing") or w.contains("bitterly")
