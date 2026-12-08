extends RefCounted
## The show's content setting: how far it goes, chosen in the production meeting (and in Options,
## any time), kept with the bar's show as "content". Three levels, shown as Korean TV shows its
## age rating, a badge in the corner: Family (12+), Standard (15+, the default: the game as it was
## before the setting) and Late night (19+). A level changes only what the AI's told (prompt_note,
## added to the writers' room guide), what the checks let through (Talk.crosses_line, the line
## check's swearing at Family) and what the PD's write-ins may say (hard_limits); never the
## ratings. At every level: CONCEPT's "Cheeky, not bants", no real people or brands, and
## self-harm never played for drama.
## (Part of the game's rules: pure functions and the tables they use. See ARCHITECTURE.md.)

const Text = preload("res://scripts/rules/text.gd")

const DEFAULT := "standard"
const LEVELS := {
	"family": {"name": "Family", "age": 12, "about": "Gentle: no swearing, drinking stays light, romance stays shy."},
	"standard": {"name": "Standard", "age": 15, "about": "As the show's always been: a bit of mild swearing, tipsy honesty, flirting, old heartbreak."},
	"late_night": {"name": "Late night", "age": 19, "about": "For grown-ups: stronger swearing, getting properly drunk, frank talk about sex and relationships, darker subjects taken seriously. Frank, never explicit."},
}
const ORDER := ["family", "standard", "late_night"]
## The badge's Hangul ("12세+": rated for 12 and over), explained on hover (Hangul.MEANINGS).
const BADGE_HANGUL := "세"

## Tonight's level: set as a night opens and when it's changed (Options), read by the checks.
static var level := DEFAULT

## What the AI's told, by level (nothing at Standard: the game as it was).
const NOTES := {
	"family": "Content setting: Family (rated 12). Keep it gentle: no swearing at all, not even mild. Drinking stays light: people get merry, never drunk. Romance stays shy: glances, blushing, a hand nearly touched. Sad things can be sad, but nothing dark.",
	"late_night": "Content setting: Late night (rated 19, for grown-ups). People can swear when it suits them, get properly drunk (slurring, too honest, nodding off), and talk frankly about sex and relationships when they want to; darker things (debt, grief, loneliness, a marriage ending) can come up, handled seriously, not for laughs. Frank talk only, never anything explicit. Teasing is still only between friends, about what someone did, never their body or looks, and never anything sexual aimed at someone.",
}

## Swearing, refused in a line at Family (words as Text.find_phrase reads them).
const SWEARING := ["fuck", "fucking", "fucked", "shit", "shitty", "damn", "dammit", "damn it", "goddamn", "bastard", "bastards", "crap", "hell",
	"bloody", "piss", "pissed", "arse", "asshole", "son of a", "screw you", "sibal", "ssibal", "shibal", "gaesaekki", "jiral", "byeongsin"]

## Words of frank talk the checks let through at Late night (still refused at the other two):
## from Talk.CROSSES_THE_LINE and the write-ins' hard limits. Everything about bodies, looks and
## harassment stays refused at every level.
const LATE_NIGHT_ALLOWS := ["sex", "sexy", "sexual"]


## A level's id, or the default for anything else (an older bar has none).
static func of(id: Variant) -> String:
	return str(id) if LEVELS.has(str(id)) else DEFAULT


## A show's level (kept with the bar: show["content"]).
static func of_show(show: Dictionary) -> String:
	return of(show.get("content", DEFAULT))


## "Family (12+)".
static func name_of(id: String) -> String:
	var data: Dictionary = LEVELS[of(id)]
	return "%s (%d+)" % [data["name"], int(data["age"])]


## The badge's text: "12세+" (for 12 and over).
static func badge(id: String) -> String:
	return "%d%s+" % [int(LEVELS[of(id)]["age"]), BADGE_HANGUL]


## The badge's hover card (ui/hover_card.gd): the rating, the setting and what it means.
static func card(id: String) -> Dictionary:
	var data: Dictionary = LEVELS[of(id)]
	return {"title": "%s · %s" % [badge(id), data["name"]], "subtitle": "Korean TV's age rating, in the corner", "stripe": {"family": "mint", "standard": "yellow", "late_night": "pink"}.get(of(id), "yellow"),
		"rows": [["Rated", "for %d and over (세, se: years old)" % int(data["age"])], ["Setting", "the show's content setting, %s" % data["name"]]],
		"note": str(data["about"])}


## The badge's hover as one line (the setting's drop-down list's items).
static func hover(id: String) -> String:
	var data: Dictionary = LEVELS[of(id)]
	return "%s: rated for %d and over, as Korean TV shows it in the corner. The show's content setting is %s. %s" % [badge(id), int(data["age"]), data["name"], data["about"]]


## What the AI's told at this level ("" at Standard), added to the writers' room guide.
static func prompt_note(id: String = level) -> String:
	return str(NOTES.get(of(id), ""))


## A line's problem at this level, or "": swearing at Family.
static func line_problem(text: String, id: String = level) -> String:
	if of(id) != "family":
		return ""
	var word := Text.find_phrase(text, SWEARING)
	if word == "":
		return ""
	return "the line says \"%s\": the show's content setting is Family, so no swearing at all, not even mild: say it another way" % word


## Phrases with this level's allowances taken out (Late night lets frank talk through).
static func allowed(phrases: Array, id: String = level) -> Array:
	if of(id) != "late_night":
		return phrases
	return phrases.filter(func(phrase): return not LATE_NIGHT_ALLOWS.has(phrase))
