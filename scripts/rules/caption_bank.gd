extends RefCounted
## The TV captions' English, written by the AI ahead of time (bar/caption_words.gd): as each night
## opens, a few kinds of caption (KINDS_A_NIGHT, at random, so a season sees them all) get new
## English for their wordings, the Korean kept; tonight they're picked among the game's own
## (Captions.caption_words' extra). Written ahead, not as it happens: a caption pops the moment
## something does, and the AI would make it late. Checked here: short, in capitals, the template's
## own blanks and no others, no digits, brands, Korean or crude words; what fails is dropped, the
## game's words always there.
## (Part of the game's rules: pure functions and the tables they use, with any dice rolls
## passed in, so they can be tested on their own. See ARCHITECTURE.md.)

const Captions = preload("res://scripts/rules/captions.gd")
const Text = preload("res://scripts/rules/text.gd")
const Talk = preload("res://scripts/rules/talk.gd")

const KINDS_A_NIGHT := 10  # kinds of caption given new words each night
const WORDINGS_A_KIND := 2  # of each, its first this many wordings
const NEW_EACH := 2  # new English for each wording
const MOST_WORDS := 8
const MOST_CHARS := 48
## What each blank's filled with, for the AI.
const BLANKS := {"name": "a person's given name", "friend": "their friend's given name", "owner": "the owner's given name", "cat": "the cat's name",
	"seated": "how many are at the counter", "dishes": "how many dishes are waiting", "dish": "a dish", "drink": "a drink", "drinks": "how many drinks",
	"job": "their job", "reason": "why", "amount": "a sum of money", "they": "SHE'S, HE'S or THEY'RE", "term": "what they call someone",
	"term_hangul": "the Korean for that", "visit": "which visit", "years": "how many years", "weather": "the weather", "sponsor": "the sponsor's product"}


## Tonight's kinds, at random (dice: the night's).
static func pick_kinds(dice: RandomNumberGenerator) -> Array:
	var kinds: Array = Captions.CAPTIONS.keys()
	for i in range(kinds.size() - 1, 0, -1):  # (shuffled with the dice given, so a test's the same each time)
		var j := dice.randi_range(0, i)
		var kept: Variant = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = kept
	return kinds.slice(0, KINDS_A_NIGHT)


## What the AI's asked to write, a wording at a time: [{"id" ("kind:index"), "hangul", "english"
## (the game's, its <A|B> pieces as "A / B"), "blanks" (the names in it)}].
static func asks(kinds: Array) -> Array:
	var out: Array = []
	for kind in kinds:
		var words: Array = Captions.CAPTIONS.get(kind, {}).get("words", [])
		for i in mini(words.size(), WORDINGS_A_KIND):
			var english := str(words[i][1])
			out.append({"id": "%s:%d" % [kind, i], "hangul": str(words[i][0]), "english": english.replace("<", "[").replace(">", "]").replace("|", " / "),
				"blanks": blanks_in(english)})
	return out


static func blanks_in(text: String) -> Array:
	var found: Array = []
	for one in RegEx.create_from_string("\\{([a-z_]+)\\}").search_all(text):
		if not found.has(one.get_string(1)):
			found.append(one.get_string(1))
	return found


## What's wrong with one of the AI's English captions, or "": allowed, its blanks (the template's).
static func problem(english: String, allowed: Array) -> String:
	if english == "":
		return "empty"
	for mark in ["<", ">", "|", "(", "[", "\n"]:
		if english.contains(mark):
			return "it has %s in it" % mark
	if english.split(" ", false).size() > MOST_WORDS or english.length() > MOST_CHARS:
		return "too long"
	for blank in blanks_in(english):
		if not allowed.has(blank):
			return "a blank that isn't the caption's: {%s}" % blank
	var bare := RegEx.create_from_string("\\{[a-z_]+\\}").sub(english, "", true)
	if bare.contains("{") or bare.contains("}"):
		return "a broken blank"
	if not Text.numbers_in(english).is_empty():
		return "a number in it"
	if RegEx.create_from_string("[\\x{AC00}-\\x{D7A3}\\x{3131}-\\x{318E}]").search(english) != null:
		return "Korean in the English"
	if Talk.crosses_line(english) != "":
		return "crude: %s" % Talk.crosses_line(english)
	if Talk.real_brand(english) != "":
		return "a real brand: %s" % Talk.real_brand(english)
	return ""


## Checks the AI's captions (Prompts.caption_messages): "" if any will do. The ones that pass go
## in data["bank"] (kind -> [[hangul, english]], for Captions.caption_words' extra), the rest in
## data["turned_down"] ("id: why"). Turned down only if none pass.
static func validate(data: Variant, asked: Array) -> String:
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("captions")) != TYPE_ARRAY:
		return "it didn't include \"captions\""
	var by_id := {}
	for ask in asked:
		by_id[str(ask["id"])] = ask
	var bank := {}
	var turned_down: Array = []
	for written in data["captions"]:
		if typeof(written) != TYPE_DICTIONARY or not by_id.has(str(written.get("id", ""))):
			turned_down.append("not one asked for: %s" % str(written).left(60))
			continue
		var ask: Dictionary = by_id[str(written["id"])]
		var kind := str(ask["id"]).get_slice(":", 0)
		var news: Variant = written.get("english", [])
		if typeof(news) == TYPE_STRING:
			news = [news]
		if typeof(news) != TYPE_ARRAY:
			continue
		for each in (news as Array).slice(0, NEW_EACH):
			var english := Text.unquote(Text.tidy_text(each)).strip_edges().to_upper()
			english = _blanks_lower(english)
			var why := problem(english, ask["blanks"])
			if why != "":
				turned_down.append("%s: %s (\"%s\")" % [ask["id"], why, english])
				continue
			var kept: Array = bank.get(kind, [])
			kept.append([str(ask["hangul"]), english])
			bank[kind] = kept
	data["bank"] = bank
	data["turned_down"] = turned_down
	if bank.is_empty():
		return "none of the captions could be used: %s" % "; ".join(PackedStringArray(turned_down.slice(0, 4)))
	return ""


## Capitals everywhere but the blanks' names ("{NAME}" back to "{name}").
static func _blanks_lower(text: String) -> String:
	var out := text
	for one in RegEx.create_from_string("\\{([A-Z_]+)\\}").search_all(text):
		out = out.replace(one.get_string(), one.get_string().to_lower())
	return out
