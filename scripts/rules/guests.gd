extends RefCounted
## Booking a guest (섭외, 특별출연): before the night, the PD asks someone to come down to the
## tent: a regular they'd like back, or a celebrity cameo in disguise. Their turning up is a game
## fact (the game brings them in, at a time it picks in the busier part of the night; the AI is
## only told why they're here). One booking a night; a star at most once every STAR_EVERY nights.
## The stars are the show's own, made up (CONCEPT.md, "Real people, brands and shows"): never a
## real person. The PD can write one in instead (a name, what they're famous for, and whether a
## man or a woman), checked as the edit suite's write-ins are (Story.check_typed): what they
## write is theirs.
## A star comes in a cap and a face mask (Looks: "mask"), and nobody knows them until someone
## clocks them partway through their visit (reveal_after): the mask comes off, a big caption
## (특별출연!), the ratings' bump, and the whole tent talking about it for a few lines.

const Text = preload("res://scripts/rules/text.gd")
const Story = preload("res://scripts/rules/story.gd")
const NightRules = preload("res://scripts/rules/night_rules.gd")
const Looks = preload("res://scripts/rules/looks.gd")

const STAR_EVERY := 7  # nights: a star at most once in this many (the first night's always free)
const STAR_ID := "star"  # who's waiting at the tarp, for a star (visit.gd _waiting_who; a regular's is their id)
const NAME_MOST := 30  # characters of a written-in star's name
const FAMOUS_MOST := 60  # ...and of what they're famous for
const STAR_STAYS_LEAST := 80  # game minutes: a star stays long enough to be found out
const REVEAL_SOONEST := 20  # game minutes after they sit down...
const REVEAL_LATEST := 50  # ...and at the latest
const REVEAL_LINES := 4  # the whole tent's talking about it for this many lines
const ARRIVE_FROM := 0.2  # the booked guest comes in this far through the night...
const ARRIVE_TO := 0.5  # ...to this far (the busier part: after the first quiet hour, before the late crowd)
const DISGUISE := "a black cap pulled low and a face mask"

## The show's own stars: made up, each with what they're famous for and how they talk.
const STARS := [
	{"id": "actor", "name": "Seon Woo-hyeok", "gender": "man", "age": 34, "age_range": "30s", "famous_for": "the leading man of the weekend drama everyone's watching",
		"speech_style": "soft-spoken and charming, slipping into his drama's lines when nervous", "clothes": "hoodie"},
	{"id": "trot", "name": "Bang Ok-sun", "gender": "woman", "age": 52, "age_range": "50s", "famous_for": "the queen of trot, whose new single plays in every taxi",
		"speech_style": "big-hearted and loud, humming between sentences", "clothes": "padded"},
	{"id": "pitcher", "name": "Tak Man-sik", "gender": "man", "age": 61, "age_range": "60s", "famous_for": "a legendary pitcher who threw the famous final out decades ago",
		"speech_style": "gruff, every story ending in a baseball metaphor", "clothes": "work_jacket"},
	{"id": "chef", "name": "Chef Yeom Dae-gu", "gender": "man", "age": 45, "age_range": "40s", "famous_for": "the TV chef with the cooking show everyone's mum watches",
		"speech_style": "can't stop judging the food out loud, then apologising", "clothes": "padded"},
	{"id": "idol", "name": "Ha Seul-bi", "gender": "woman", "age": 23, "age_range": "20s", "famous_for": "the main vocalist of a girl group at the top of the charts",
		"speech_style": "polite and bubbly, then suddenly very tired and honest", "clothes": "hoodie"},
	{"id": "comedian", "name": "Gong Chil-bok", "gender": "man", "age": 39, "age_range": "30s", "famous_for": "the comedian from the Sunday variety show",
		"speech_style": "can't help doing bits, even in disguise", "clothes": "tshirt"},
	{"id": "anchor", "name": "Moon Ga-ram", "gender": "woman", "age": 42, "age_range": "40s", "famous_for": "the anchor of the nine o'clock news",
		"speech_style": "crisp and precise, as if reading the news, loosening with every drink", "clothes": "trench"},
	{"id": "director", "name": "Director Pyo Jin-seong", "gender": "man", "age": 57, "age_range": "50s", "famous_for": "the film director whose last film won the big prize abroad",
		"speech_style": "watches everyone as if casting them, talks in camera angles", "clothes": "knit"},
]

const GENDERS := {"man": "A man", "woman": "A woman", "non-binary": "Non-binary"}


## A star by id ({} if there's none).
static func star(id: String) -> Dictionary:
	for one in STARS:
		if str(one["id"]) == id:
			return one.duplicate()
	return {}


## Whether a star can be booked for this night (night: its number), and if not, why: "" if they
## can. The bar keeps the night of its last star ("last_star_night").
static func star_wait(bar: Dictionary, night: int) -> String:
	var last := int(bar.get("last_star_night", 0))
	if last <= 0 or night - last >= STAR_EVERY:
		return ""
	var left := STAR_EVERY - (night - last)
	return "A star once every %d nights: the next in %d %s." % [STAR_EVERY, left, "night" if left == 1 else "nights"]


## The regulars the PD could book, in the bar's order: [{"id", "name", "due"}], due if they're
## coming tonight anyway (RegularsTonight.plan's).
static func regulars_to_book(regulars: Array, due_ids: Array) -> Array:
	var out: Array = []
	for regular in regulars:
		out.append({"id": str(regular["id"]), "name": str(regular["name"]), "due": due_ids.has(str(regular["id"]))})
	return out


## A star the PD wrote in: {"star", "problem"} ("" if it's fine). Checked as the edit suite's
## write-ins are; a real person by name is the PD's own doing.
static func own_star(star_name: String, famous_for: String, gender: String) -> Dictionary:
	var named := Story.check_typed(star_name, NAME_MOST, false)
	if str(named["problem"]) != "":
		return {"star": {}, "problem": "The star's name: " + str(named["problem"])}
	var famous := Story.check_typed(famous_for, FAMOUS_MOST, false)
	if str(famous["problem"]) != "":
		return {"star": {}, "problem": "What they're famous for: " + str(famous["problem"])}
	if not GENDERS.has(gender):
		gender = "woman"
	var what := str(famous["text"]).rstrip(".!")
	return {"problem": "", "star": {"id": "own", "name": str(named["text"]).rstrip(".!"), "gender": gender, "age": 35, "age_range": "30s",
		"famous_for": what.left(1).to_lower() + what.substr(1) if not what.left(2) == what.left(2).to_upper() else what,
		"speech_style": "careful at first, trying not to be recognised", "clothes": "hoodie"}}


## When the booked guest comes in (game minutes): somewhere in the busier part of tonight's
## hours ({"open", "close"}), roll 0 to 1.
static func arrival_at(hours: Dictionary, roll: float) -> float:
	var open := float(hours["open"])
	var latest := float(NightRules.last_arrival(int(hours["close"])))
	var span := latest - open
	return open + span * lerpf(ARRIVE_FROM, ARRIVE_TO, clampf(roll, 0.0, 1.0))


## How long after a star sits down they're found out (game minutes): partway through their
## stay (stay: how long they'll be here), roll 0 to 1.
static func reveal_after(stay: float, roll: float) -> float:
	var latest := minf(REVEAL_LATEST, maxf(REVEAL_SOONEST, stay * 0.6))
	return lerpf(REVEAL_SOONEST, latest, clampf(roll, 0.0, 1.0))


## A star's look: the usual for their age (the weather's clothes), their own clothes, a cap and
## a face mask over it all; the mask comes off when they're found out.
static func star_look(one: Dictionary, weather: String) -> Dictionary:
	var look := Looks.pick_look(str(one["gender"]), str(one["age_range"]), weather)
	look["clothes"] = str(one.get("clothes", look["clothes"]))
	look["hat"] = "cap"
	look["mask"] = true
	look["colour"] = "black"
	look["bag"] = ""
	look["lanyard"] = false
	return look


## A star as a customer (who the prompts are told they are): famous, and here in disguise because
## the show's PD booked them.
static func customer(one: Dictionary, look: Dictionary) -> Dictionary:
	return {"name": str(one["name"]), "hangul": "", "gender": str(one["gender"]), "age": int(one.get("age", 35)),
		"job": "%s (here in disguise)" % str(one["famous_for"]), "mood": "nervous, then glad of a quiet drink",
		"reason": "The show's PD booked them for a secret cameo: they've come in %s, hoping nobody at the counter recognises them." % DISGUISE,
		"speech_style": str(one.get("speech_style", "careful")), "appearance": "%s, the cap pulled low and the mask up." % Text.sentence_case(Looks.look_text(look)),
		"look": look, "star": str(one["id"])}


## The moment a booked regular's given as they come in (CardSlots.plant, card "booked").
static func booked_moment(who: String) -> String:
	return "%s is here tonight because the show's PD rang them yesterday and asked them to come down to the tent." % who


static func booked_happened(who: String) -> String:
	return "%s came down tonight because the show's PD booked them." % who


## The star's own moment when they're found out (card "cameo").
static func revealed_moment(one: Dictionary) -> String:
	return "Someone's just recognised you: the mask's off, and the whole tent knows you're %s, %s." % [str(one["name"]), str(one["famous_for"])]


## What everyone else is told: the masked customer was a star all along.
static func revealed_happened(one: Dictionary) -> String:
	return "Everyone's just realised the customer in the cap and mask is %s, %s!" % [str(one["name"]), str(one["famous_for"])]


## The booking in a few words, for the transcript, the notes and the stats: "a regular, Kim Ji-ho"
## or "a star, Bang Ok-sun (the queen of trot…)" ({} or no kind: nobody).
static func words(booking: Dictionary) -> String:
	match str(booking.get("kind", "")):
		"regular":
			return "a regular, %s" % str(booking.get("name", ""))
		"star":
			var one: Dictionary = booking.get("star", {})
			return "a star%s, %s (%s)" % [" of the PD's own" if str(one.get("id", "")) == "own" else "", str(one.get("name", "")), str(one.get("famous_for", ""))]
	return "nobody"
