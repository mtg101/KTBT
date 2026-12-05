extends RefCounted
## Leads: things worth watching tonight, on the PD's desk, from what the game already knows
## (last episode's cliffhanger due, a card of the PD's playing out, a pair hitting it off, a
## regular's thread, a regular with a moment from past nights to bring back), as hints for the camera and the cards; never goals. And the viewers'
## requests: the live chat (on the phone stream) or the comments and board (higher up) asking
## for something now and then ("show the cat!!"), a lead in the viewers' words, in the game's own
## words (no AI); one followed (the camera, or a card, on them soon after) gets the viewers'
## cheer in the 3am comments. The tent's scene gathers the facts, shows them and follows them.
## (Part of the game's rules: pure functions and the tables they use, with any dice rolls
## passed in, so they can be tested on their own. See ARCHITECTURE.md.)

const Names = preload("res://scripts/rules/names.gd")
const NightRules = preload("res://scripts/rules/night_rules.gd")
const Text = preload("res://scripts/rules/text.gd")
const Viewers = preload("res://scripts/rules/viewers.gd")

const MOST := 3  # leads on the desk at once (a viewer request among them)
const EVERY := 15.0  # game minutes between looks for leads
const WORDS_MOST := 34  # a lead's words, cut short: one line on the desk
const THREAD_MOST := 40  # a thread's words in a lead's hover

## Each kind of lead: its tag on the desk, the tag's colour, and what it is (on the LEADS hover).
## Their order is the desk's: the cliffhanger first.
const KINDS := {
	"cliffhanger": {"tag": "CLIFFHANGER", "colour": "ffd27f"},
	"card": {"tag": "CARD", "colour": "e8833a"},
	"pair": {"tag": "PAIR", "colour": "ff7eb6"},
	"thread": {"tag": "THREAD", "colour": "7ee8c8"},
	"callback": {"tag": "CALLBACK", "colour": "b8a4ff"},
}
## A cliffhanger lead with nobody here to follow (its people not in yet, or it's about nobody), by
## its kind (Story.CLIFFHANGERS): something to watch for. It went up only with its people at the
## counter, and the commonest kinds come true as they sit down, are about nobody, or have failed
## once they're here: 0 cliffhanger leads in 20 nights, 3 Dec, though most came true.
const WATCH_FOR := {"comes_back": "will {who} come back?", "stays_away": "will {who} stay away?",
	"full_house": "every stool taken again?", "tears": "tears again?", "shock": "another shock?"}
const MEANS :="Leads: things worth watching tonight, from what's going on at the counter (and what the viewers are asking for). Hints, never goals: follow one with the camera (click it), or don't."

## The viewers' requests: the first not before this long after opening, then about one an hour;
## followed within FOLLOW_SECONDS (the camera on them, or a card played on them), or let go.
const REQUEST_FIRST := 45.0
const REQUEST_EVERY := 60.0
const REQUEST_SPREAD := 15.0  # (each a little earlier or later, so they don't come on the hour)
## Real seconds a request stays up (counted while the night runs, not paused): long enough to read
## and click. It was 20 game minutes, which is 11 real seconds in a full bar and 2 to 6 in a quiet
## one (the clock runs 2x and 6x then): 66 of 79 let go 3 to 12 seconds after they came up (3 Dec).
const FOLLOW_SECONDS := 45.0
## Fewest people in for a request to be asked: with fewer the clock runs fast (NightRules.TIME_SPEEDS)
## and there's hardly anyone to show.
const REQUEST_FEWEST := 2
## Game minutes of their stay someone needs left to be asked about (a card needs PdDesk.STAY_LEFT,
## 20; a request more, to be read first): 3 Dec, three asked about someone who started to go 4 to
## 13 seconds later.
const ASK_STAY_LEFT := 30.0
## The most a request's words can be (the AI's: the game's are shorter), to read on the desk at a glance.
const REQUEST_CHARS := 80

## A request's words, by what it's about ({who}, {other}, {owner}, {cat}: given names). Korean
## only from Viewers.KOREAN (each explained on hover).
const ASKS := {
	"cat": ["show the cat!!", "where's {cat}?? i need the cat", "more {cat} pls ㅋㅋㅋ"],
	"owner": ["more of {owner} pls", "camera on {owner}!! the real star"],
	"pair": ["{who} and {other}!! show them", "are {who} and {other} a thing?? camera pls"],
	"thread": ["ask {who} how it went!!", "{who} said something last time... ask!!"],
	"cliffhanger": ["{who}!!! last time's cliffhanger", "is it happening?? watch {who}"],
	"food": ["what's {who} eating, it looks so good", "show {who}'s food pls 대박"],
	"card": ["what's going on with {who}?? 헐", "{who}!! show us"],
	"callback": ["{who} is back!! remember last time??", "watch {who}, it's a whole story"],
}
## The 3am cheer from whoever asked, when it was followed.
const CHEERS := ["they actually listened ㅋㅋㅋ", "the pd read my comment!! thank you", "asked for {who}, got {who}. best pd ever"]


## Tonight's leads, at most MOST, one a person, in KINDS' order. facts:
## "cliffhanger": {"kind", "who" (names), "teaser"} if last episode's is still to be answered ({}
## if not; a lead from opening, worded to watch for when its people aren't here: WATCH_FOR); "seated":
## how many are on the stools (for a full house); "cards": [{"who", "card" (its title)}] (a card playing out for someone);
## "pairs": [{"a", "b", "why"}] (two at the counter hitting it off); "threads": [{"who", "text"}]
## (a regular's thread, to ask about); "callbacks": [{"who", "text"}] (a regular with a big moment
## from past nights that may come up: rules/moments.gd); "here": who's here (names). Each lead:
## {"kind", "who" (whom a click follows: a name, "cat", or "" for nobody), "words", "why"}.
## One of each kind comes before a second of any (3 Dec: cards filled the places, 62 to 0 threads).
static func gather(facts: Dictionary, most: int = MOST) -> Array:
	var found: Array = []
	var here: Array = facts.get("here", [])
	var cliff: Dictionary = facts.get("cliffhanger", {})
	if not cliff.is_empty():
		var who: Array = cliff.get("who", []).filter(func(p): return here.has(str(p)))
		var teaser := str(cliff.get("teaser", ""))
		var why := "Last episode's cliffhanger%s: tonight can answer it." % ((": «%s»" % teaser) if teaser != "" else "")
		var kind := str(cliff.get("kind", ""))
		if kind == "stays_away" and not who.is_empty():
			pass  # (they came: it won't come true tonight)
		elif not who.is_empty():
			var named := " & ".join(PackedStringArray(who.map(func(p): return Names.given_name(str(p)))))
			found.append({"kind": "cliffhanger", "who": str(who[0]), "words": "%s: last time's cliffhanger" % named, "why": why})
		elif kind.begins_with("cat_"):
			found.append({"kind": "cliffhanger", "who": "cat", "words": "the cat: last time's cliffhanger", "why": why})
		else:  # (nobody here to follow yet, or it's about nobody: something to watch for, from opening)
			var everyone := " & ".join(PackedStringArray(cliff.get("who", []).map(func(p): return Names.given_name(str(p)))))
			var words := str(WATCH_FOR.get(kind, "waiting for {who}")).replace("{who}", everyone)
			if kind == "full_house":
				why += " %d of %d stools taken now." % [int(facts.get("seated", 0)), NightRules.SEATS]
			found.append({"kind": "cliffhanger", "who": "", "words": words, "why": why})
	for card in facts.get("cards", []):
		found.append({"kind": "card", "who": str(card["who"]), "words": "%s: %s" % [Names.given_name(str(card["who"])), str(card["card"]).to_lower()],
			"why": "Your card (%s) is playing out for %s: their next lines take it up." % [str(card["card"]), Names.given_name(str(card["who"]))]})
	for pair in facts.get("pairs", []):
		found.append({"kind": "pair", "who": str(pair["a"]), "other": str(pair["b"]),
			"words": "%s & %s hitting it off" % [Names.given_name(str(pair["a"])), Names.given_name(str(pair["b"]))], "why": str(pair.get("why", ""))})
	for thread in facts.get("threads", []):
		found.append({"kind": "thread", "who": str(thread["who"]), "words": "%s: last time's news" % Names.given_name(str(thread["who"])),
			"why": "Last time %s mentioned %s: the owner may ask how it went." % [Names.given_name(str(thread["who"])), Text.shorten(str(thread["text"]), THREAD_MOST)]})
	for callback in facts.get("callbacks", []):
		found.append({"kind": "callback", "who": str(callback["who"]), "words": "%s: a story from before" % Names.given_name(str(callback["who"])),
			"why": "%s may bring back something from a past night: %s" % [Names.given_name(str(callback["who"])), Text.shorten(str(callback["text"]), THREAD_MOST)]})
	var firsts: Array = []  # (one of each kind first, in KINDS' order; then the rest)
	var rest: Array = []
	var kinds_seen := {}
	for lead in found:
		if kinds_seen.has(lead["kind"]):
			rest.append(lead)
		else:
			kinds_seen[lead["kind"]] = true
			firsts.append(lead)
	var leads: Array = []
	var seen := {}
	for lead in firsts + rest:
		if leads.size() >= most:
			break
		if seen.has(lead["who"]) or (lead.has("other") and seen.has(lead["other"])):
			continue
		seen[lead["who"]] = true
		if lead.has("other"):
			seen[lead["other"]] = true
		lead["words"] = Text.shorten(str(lead["words"]), WORDS_MOST)
		leads.append(lead)
	return leads


## When the first request comes (game minutes): opening, plus REQUEST_FIRST, a little either way.
static func first_request(open: float, dice: RandomNumberGenerator) -> float:
	return open + REQUEST_FIRST + dice.randf_range(-REQUEST_SPREAD, REQUEST_SPREAD)


## When the next comes after one at "at".
static func next_request(at: float, dice: RandomNumberGenerator) -> float:
	return at + REQUEST_EVERY + dice.randf_range(-REQUEST_SPREAD, REQUEST_SPREAD)


## A viewer's request now, or {} if there's nothing to ask for. leads: tonight's (gather's);
## extra: "cat" (its name, "" if none), "owner" (their name), "eating" (names with a dish in
## front of them), "going" (names paying up, leaving or about to, under ASK_STAY_LEFT: never asked
## about, as they can't be followed: 3 Dec, Hee-seo's food asked for 12 seconds after she'd paid); rung: the show's (where
## they ask: Viewers.place_of); at: the clock.
## {"viewer", "about", "who" (whom following it means: a name, "cat" or "owner"), "text", "place",
## "hangul", "english" (where they're asking), "at", "waited" (real seconds up: FOLLOW_SECONDS)}.
static func request(leads: Array, extra: Dictionary, rung: String, at: float, dice: RandomNumberGenerator) -> Dictionary:
	var going: Array = extra.get("going", [])
	var options: Array = []
	for lead in leads:
		if str(lead["who"]) != "" and str(lead["who"]) != "cat" and not going.has(str(lead["who"])) and not going.has(str(lead.get("other", ""))):
			var gist := str(lead["words"]) + ((": " + str(lead["why"])) if str(lead.get("why", "")) != "" else "")
			options.append({"about": str(lead["kind"]), "who": str(lead["who"]), "other": str(lead.get("other", "")), "gist": gist})
	if str(extra.get("cat", "")) != "":
		options.append({"about": "cat", "who": "cat", "gist": "the bar's cat, %s" % extra["cat"]})
	if str(extra.get("owner", "")) != "":
		options.append({"about": "owner", "who": "owner", "gist": "the owner, %s, behind the counter" % extra["owner"]})
	for eating in extra.get("eating", []):
		if not going.has(str(eating)):
			var dishes: Array = extra.get("dishes", {}).get(str(eating), [])
			options.append({"about": "food", "who": str(eating), "gist": "%s has %s in front of them" % [Names.given_name(str(eating)),
				", ".join(PackedStringArray(dishes)) if not dishes.is_empty() else "food"]})
	if options.is_empty():
		return {}
	var picked: Dictionary = options[dice.randi() % options.size()]
	var words: Array = ASKS[picked["about"]]
	var text := str(words[dice.randi() % words.size()])
	text = text.replace("{who}", Names.given_name(str(picked["who"]))).replace("{other}", Names.given_name(str(picked.get("other", "")))) \
		.replace("{owner}", Names.given_name(str(extra.get("owner", "")))).replace("{cat}", str(extra.get("cat", "the cat")))
	var place := Viewers.place_of(rung)
	return {"viewer": str(Viewers.HANDLES[dice.randi() % Viewers.HANDLES.size()]), "about": str(picked["about"]), "who": str(picked["who"]),
		"other": str(picked.get("other", "")), "gist": str(picked.get("gist", "")), "by": "game", "text": text, "place": str(place["place"]), "hangul": str(place["hangul"]), "english": str(place["english"]), "at": at, "waited": 0.0}


## What the AI words a request from (Prompts.request_messages): the game's pick, nothing else.
## asked: request()'s; extra: as request()'s, with "here" (everyone in: names), "dishes" (name ->
## what's on their table: names) and "show_on" (the show's rung's name). "whom": the word their
## line must have, so the PD knows who's meant (a given name, the cat's, or "owner").
static func words_facts(asked: Dictionary, extra: Dictionary) -> Dictionary:
	var who := str(asked.get("who", ""))
	var whom := Names.given_name(who)
	if who == "cat":
		whom = str(extra.get("cat", "")) if str(extra.get("cat", "")) != "" else "cat"
	elif who == "owner":
		whom = Names.given_name(str(extra.get("owner", "")))
	var known: Array = (extra.get("here", []) as Array).duplicate()
	for named in [str(extra.get("owner", "")), str(extra.get("cat", ""))]:
		if named != "" and not known.has(named):
			known.append(named)
	var served: Array = []
	for eater in extra.get("dishes", {}):
		for dish in extra["dishes"][eater]:
			if not served.has(dish):
				served.append(dish)
	return {"viewer": str(asked.get("viewer", "")), "place": str(asked.get("english", "")), "show_on": str(extra.get("show_on", "")),
		"about": str(asked.get("about", "")), "gist": str(asked.get("gist", "")), "said": str(asked.get("text", "")), "whom": whom,
		"known": known, "served": served, "figure": ""}


## What's wrong with the AI's words for a request, or "" if nothing: short (REQUEST_CHARS), naming
## whom it's about ("owner" or the cat will do for them), and a viewer's comment by the board's
## checks (Viewers.check: no names but tonight's, no numbers, brands, mentions, food nobody had,
## or Korean the game doesn't know). facts: words_facts'.
static func check_words(text: String, facts: Dictionary) -> String:
	if text.length() > REQUEST_CHARS:
		return "too long (%d characters)" % text.length()
	var lowered := text.to_lower()
	var whom := str(facts.get("whom", "")).to_lower()
	var named := whom != "" and lowered.contains(whom)
	if str(facts.get("about", "")) == "cat":
		named = named or lowered.contains("cat")
	elif str(facts.get("about", "")) == "owner":
		named = named or lowered.contains("owner") or lowered.contains("imo") or lowered.contains("ajumma") or lowered.contains("ajusshi")
	if not named:
		return "it doesn't say who: %s" % facts.get("whom", "")
	return Viewers.check({"viewer": str(facts.get("viewer", "")), "text": text}, facts)


## Checks the AI's request (Prompts.request_messages): "" if it'll do, with its words tidied into
## data["text"]. facts: words_facts'.
static func validate_words(data: Variant, facts: Dictionary) -> String:
	if typeof(data) != TYPE_DICTIONARY or str(data.get("text", "")).strip_edges() == "":
		return "it didn't include \"text\""
	var text := Text.unquote(Text.tidy_text(str(data["text"])))
	var viewer := str(facts.get("viewer", ""))
	for front in ["@" + viewer, viewer]:  # (their own handle on the front: it's shown already)
		if viewer != "" and text.begins_with(front):
			text = text.trim_prefix(front).lstrip(": ").strip_edges()
	var problem := check_words(text, facts)
	if problem != "":
		return "%s (\"%s\")" % [problem, text]
	data["text"] = text
	return ""


## Whether a request can be asked now: enough people in (REQUEST_FEWEST).
static func can_ask(people_in: int) -> bool:
	return people_in >= REQUEST_FEWEST


## Whether a request's been followed: the camera on whom it's about (camera_on: a name, "cat",
## "owner" or ""), or a card played on them (carded: names), in time (FOLLOW_SECONDS).
static func followed(asked: Dictionary, camera_on: String, carded: Array) -> bool:
	if asked.is_empty() or lapsed(asked):
		return false
	var who := str(asked["who"])
	return camera_on == who or carded.has(who)


## Whether it's had its time (FOLLOW_SECONDS, real) without being followed: let go.
static func lapsed(asked: Dictionary) -> bool:
	return not asked.is_empty() and float(asked.get("waited", 0.0)) > FOLLOW_SECONDS


## Whether whoever it's about has gone, or is paying up (going: names), so it can't be followed:
## let go at once. The cat and the owner never go.
static func gone(asked: Dictionary, here: Array, going: Array) -> bool:
	if asked.is_empty():
		return false
	var who := str(asked["who"])
	if who == "cat" or who == "owner":
		return false
	return not here.has(who) or going.has(who)


## The 3am cheer from the viewer who asked (a comment for Viewers.pick's board).
static func cheer(asked: Dictionary, dice: RandomNumberGenerator) -> String:
	var who := str(asked.get("who", ""))
	var named := "the cat" if who == "cat" else ("the owner" if who == "owner" else Names.given_name(who))
	return str(CHEERS[dice.randi() % CHEERS.size()]).replace("{who}", named)


## A lead (or a request) for the notes: "pair: Ji-ho & Min-su hitting it off (Kim Ji-ho)".
static func log_text(lead: Dictionary) -> String:
	if lead.has("viewer"):
		return "%s in the %s: «%s» (%s)" % [lead["viewer"], lead["english"], lead["text"], lead["who"]]
	return "%s: %s (%s)" % [lead["kind"], lead["words"], lead["who"]]
