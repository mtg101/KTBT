extends RefCounted
## Text helpers the rules share: tidying the AI's text, splitting words, checking a reply has
## its fields, and sorting rejected replies into kinds for the stats.
## (Part of the game's rules: pure functions and the tables they use, with any dice rolls
## passed in, so they can be tested on their own. See ARCHITECTURE.md.)

static func pick_weighted(weights: Dictionary, roll: float, skip: String) -> String:
	var total := 0.0
	for key in weights:
		if key != skip:
			total += float(weights[key])
	var target := clampf(roll, 0.0, 0.9999) * total
	var choice := ""
	for key in weights:
		if key == skip or float(weights[key]) <= 0.0:
			continue
		choice = key
		target -= float(weights[key])
		if target < 0.0:
			return key
	return choice


## What kind of problem a validator found, for the stats: the AI's rejected replies,
## grouped so the most common mistakes stand out.
static func problem_kind(problem: String) -> String:
	var p := problem.to_lower()
	if p.contains("is still on its way, but it's already on the table"):
		return "food already served"
	if p.contains("said a lot tonight"):
		return "said too often"
	if p.contains("content setting is"):
		return "the content setting"  # (swearing on a Family show, say: "other" until 6 Dec)
	if p.contains("it doesn't say who"):
		return "viewer requests"
	if p.contains("keep to what they've said"):
		return "contradicts what they've said"
	if p.contains("never how they look"):
		return "teasing that crossed the line"
	if p.begins_with("the signature dish"):
		return "signature dishes"
	if p.contains("sold out tonight"):
		return "sold out"
	if p.contains("the caption"):
		return "TV reactions"
	if p.contains("korean phrases") or p.contains("made-up korean"):
		return "Korean phrases"  # (romanised Korean beyond the odd known word: the check can't tell real from made up; "made-up Korean" before 18 Nov)
	if p.contains("the line calls"):
		return "address rules"
	if p.contains("already at the counter") or p.contains("already called"):
		return "same name"
	if p.contains("isn't in the catalogue"):
		return "menu ids"
	if p.contains("the cat") and not p.contains("the catalogue"):  # (18 Nov: "isn't in the catalogue" counted as the cat)
		return "the cat"
	if p.contains("hangul") or p.contains("\"tarp\"") or p.contains("\"sign\"") or p.contains("\"shape\"") or p.contains("touches"):
		return "the bar's look"
	if p.contains("in brackets"):
		return "brackets (translations, asides)"
	if p.contains("only just met"):
		return "oppa, hyung, nuna or eonni"
	if p.contains("write only what"):
		return "someone else's line"
	if p.contains("isn't on the table") or p.contains("isn't in \"items\"") or p.contains("asks for more"):
		return "food that wasn't ordered"
	if p.contains("isn't on the menu"):
		return "not on the menu"
	if p.contains("real brand"):
		return "real brands"
	if p.contains("too dark a turn of phrase"):
		return "dark turns of phrase"
	if p.contains("gives something away"):
		return "giving things away"
	if p.contains("doesn't ask for it"):
		return "line doesn't match the order"
	if p.contains("sounds like a first order"):
		return "later order sounded like a first one"
	if p.contains("json") or p.contains("didn't include") or p.contains("left out") or p.contains("was empty") or p.contains("wasn't a list"):
		return "missing or broken JSON"
	if p.contains("gender"):
		return "name format"
	if p.contains("age"):
		return "age"
	if p.contains("archetype"):
		return "owner's gendered words"
	if p.contains("name"):
		return "name format"
	if p.contains("drink") or p.contains("food") or p.contains("main") or p.contains("order") or p.contains("bokkeumbap"):
		return "order rules"
	if p.contains("too long"):
		return "too long"
	return "other"


## Checks every field is present and that text fields aren't empty. Tidies text in place.
static func check_fields(data: Variant, fields: Array) -> String:
	if typeof(data) != TYPE_DICTIONARY:
		return "it wasn't a JSON object"
	for field in fields:
		if not data.has(field):
			return "it left out \"%s\"" % field
		if field == "age":
			continue
		var text := tidy_text(data[field])
		if text == "":
			return "\"%s\" was empty" % field
		data[field] = text
	return ""


## Text fields sometimes come back as lists: join them up.
static func tidy_text(value: Variant) -> String:
	if typeof(value) == TYPE_ARRAY:
		var parts := PackedStringArray()
		for part in value:
			parts.append(str(part).strip_edges())
		return ", ".join(parts)
	return str(value).strip_edges()


## "\"Hello\"" -> "Hello" (straight, curly or single quotes)
static func unquote(text: String) -> String:
	for pair in [["\"", "\""], ["“", "”"], ["'", "'"]]:
		if text.length() >= 2 and text.begins_with(pair[0]) and text.ends_with(pair[1]):
			return text.substr(1, text.length() - 2).strip_edges()
	return text


## "Gruff-but-soft Ajumma!" -> ["gruff", "but", "soft", "ajumma"]
static func words(text: String) -> PackedStringArray:
	var letters := ""
	for c in text.to_lower():
		letters += c if (c >= "a" and c <= "z") else " "
	return letters.split(" ", false)


## Words too ordinary to make a phrase stand out (see phrases_in).
const ORDINARY_WORDS := ["a", "an", "the", "i", "m", "s", "t", "ll", "ve", "re", "d", "you", "your", "it", "its", "my", "me", "we", "our", "us",
	"he", "she", "his", "her", "him", "they", "them", "their", "to", "of", "in", "on", "at", "for", "with", "from", "by", "up", "out", "off",
	"and", "or", "but", "so", "if", "is", "am", "are", "was", "were", "be", "been", "do", "does", "did", "don", "can", "could", "would",
	"will", "should", "have", "has", "had", "get", "got", "go", "going", "just", "not", "no", "yes", "now", "too", "very", "really", "all",
	"one", "this", "that", "these", "those", "what", "when", "where", "how", "why", "who", "here", "there", "some", "any", "more", "little",
	"bit", "about", "like", "know", "think", "well", "oh", "okay", "ok", "right", "yeah", "then", "than", "as", "into", "back", "still",
	"tonight", "time", "good", "let", "make", "take", "want", "need", "maybe", "much", "many", "again", "always", "never", "only", "even",
	"im", "ill", "id", "ive", "youre", "youll", "dont", "cant", "its", "thats", "whats", "isnt", "wont", "didnt", "doesnt", "sure", "please",
	"thanks", "thank", "lets", "theres", "heres"]


## Whose doesn't matter to a turn of phrase: "drowning your sorrows" is "drowning my sorrows".
const WHOSE := ["your", "his", "her", "their", "our"]


## A word's stem, roughly, so a turn of phrase is the same however it's said: "drowning" and
## "drown", "sorrows" and "sorrow".
static func stem(word: String) -> String:
	if word in WHOSE:
		return "my"
	if word.length() > 5 and word.ends_with("ing"):
		return word.left(word.length() - 3)
	if word.length() > 4 and word.ends_with("ed"):
		return word.left(word.length() - 2)
	if word.length() > 3 and word.ends_with("s") and not word.ends_with("ss"):
		return word.left(word.length() - 1)
	return word


## The three-word phrases in a line that could be a turn of phrase ("drowning my sorrows"): at
## least two of their words aren't ordinary. skip: words that don't count (names, the menu,
## the Korean the game knows), so "the halmeoni bbanguk" isn't one. Each comes back stemmed
## ("drown my sorrow"), so the different ways of saying it count together.
static func phrases_in(line: String, skip: Dictionary = {}) -> Array:
	var said := words(line.replace("'", "").replace("’", ""))
	var found: Array = []
	for i in range(said.size() - 2):
		var three := [said[i], said[i + 1], said[i + 2]]
		if three.any(func(word): return skip.has(word)):
			continue
		if three.filter(func(word): return not ORDINARY_WORDS.has(word)).size() >= 2:
			var phrase := " ".join(PackedStringArray(three.map(func(word): return stem(str(word)))))
			if not found.has(phrase):
				found.append(phrase)
	return found


## The first of phrases the text says, as whole words ("free" isn't in "freedom"), or "".
## Case, punctuation and hyphens don't count, and apostrophes are taken out, so "you're" is
## "youre" in both. (The checks on what's said: real brands, dark idioms, freebies, teasing
## that crosses the line, the PD's hard limits.)
static func find_phrase(text: String, phrases: Array) -> String:
	var said := " %s " % " ".join(words(text.replace("'", "").replace("’", "")))
	for phrase in phrases:
		if said.contains(" %s " % " ".join(words(str(phrase).replace("'", "").replace("’", "")))):
			return str(phrase)
	return ""


## "a messy bob" -> "A messy bob."
static func as_sentence(text: String) -> String:
	var result := sentence_case(text.strip_edges())
	if result != "" and not (result.ends_with(".") or result.ends_with("!") or result.ends_with("?")):
		result += "."
	return result


## "light drizzle" -> "Light drizzle"
static func sentence_case(text: String) -> String:
	if text == "":
		return text
	return text.substr(0, 1).to_upper() + text.substr(1)


## The numbers written in digits in text, without their commas ("₩412,000" -> "412000").
static func numbers_in(text: String, not_times: bool = false) -> Array:
	if not_times:  # (a time of night, "3 am", "11:30pm": the game's clock, not a made-up fact; 18 Nov)
		text = RegEx.create_from_string("(?i)\\b\\d{1,2}(:\\d{2})?\\s*(am|pm|a\\.m\\.|p\\.m\\.|o'clock)").sub(text, " ", true)
	var found: Array = []
	var digits := ""
	for c in text + " ":
		if c >= "0" and c <= "9":
			digits += c
		elif c == "," and digits != "":
			continue
		else:
			if digits != "":
				found.append(digits)
			digits = ""
	return found


## A BBCode hover tip around some (already BBCode) text. The tip is made safe to sit inside
## the tag: no square brackets, no newlines, and curly quotes in place of straight ones
## (a straight ' in "ma'am" made Godot read the rest as a quoted value, and the whole tag
## showed as raw text).
static func hint(tip_words: String, inner: String) -> String:
	var safe := tip_words.replace("[", "(").replace("]", ")").replace("\n", " ").replace("'", "’").replace("\"", "”")
	return "[hint=%s]%s[/hint]" % [tip(safe), inner]


## The widest a hover (tooltip) gets, in characters a line: Godot's tooltips don't wrap, so a
## long one runs right across the screen.
const TIP_WIDTH := 48


## Why a wait's taking a while, in the show's own words (never "the AI"): the casting photos
## (photos: the image model, the first picture loading it) or the writers (lines: the local AI,
## which can take a minute to load back after it's been idle, after the photos especially), a
## new excuse every WAIT_ASIDE_SECONDS.
static func wait_aside(photos: bool, waited: int) -> String:
	var asides: Array = WAIT_PHOTOS if photos else WAIT_LINES
	@warning_ignore("integer_division")
	return str(asides[(maxi(0, waited) / WAIT_ASIDE_SECONDS) % asides.size()])


const WAIT_PHOTOS := ["retaking a few shots", "the photographer's changing lenses", "fixing it in post", "the lighting's being reset"]
const WAIT_LINES := ["retaking some lines", "the writers are rewriting a scene", "the cast are running their lines", "the script's being rewritten"]
const WAIT_ASIDE_SECONDS := 10


## Anything the AI (or a player) wrote, safe to show as BBCode: its "[" can't start a tag. Every
## line written that goes into a RichTextLabel goes through this.
static func esc(value: Variant) -> String:
	return str(value).replace("[", "[lb]")


## Hover text, wrapped to TIP_WIDTH (each line of it, keeping any line breaks it has). Every
## tooltip in the game goes through this.
static func tip(text: String, width: int = TIP_WIDTH) -> String:
	var lines := PackedStringArray()
	for each in text.split("\n"):
		lines.append(_wrap_line(each, width))
	return "\n".join(lines)


## Text.tip's wrapping undone (a hover card wraps its words itself), its own line breaks kept: a
## break is tip's when the next word wouldn't have fitted on the line before it.
static func unwrap(text: String, width: int = TIP_WIDTH) -> String:
	var lines := text.split("
")
	var out := ""
	for k in lines.size():
		if k == 0:
			out = lines[k]
			continue
		var before := lines[k - 1]
		var first_word := lines[k].split(" ", false)[0] if lines[k].strip_edges() != "" else ""
		var wrapped := first_word != "" and before.length() + 1 + first_word.length() > width
		out += (" " if wrapped else "
") + lines[k]
	return out


## Text broken onto lines of at most this many characters, at spaces (a word longer than that
## gets a line of its own). For tooltips, which don't wrap by themselves.
static func wrap(text: String, width: int) -> String:
	return _wrap_line(text, width)


## (wrap's work, under a name of its own: called from inside this script, wrap() is taken
## for Godot's maths wrap(value, min, max).)
static func _wrap_line(text: String, width: int) -> String:
	var lines := PackedStringArray()
	var line := ""
	for word in text.split(" ", false):
		if line != "" and line.length() + 1 + word.length() > width:
			lines.append(line)
			line = word
		else:
			line = word if line == "" else line + " " + word
	if line != "":
		lines.append(line)
	return "\n".join(lines)


## Text cut to at most this many characters, at a word, with "…" if anything went.
static func shorten(text: String, most: int) -> String:
	var clean := text.strip_edges()
	if clean.length() <= most:
		return clean
	var cut := clean.left(most - 1)
	if cut.rfind(" ") > most / 2.0:  # (at a space only past halfway, or too much would go)
		cut = cut.left(cut.rfind(" "))
	return cut.rstrip(" ,.;:·") + "…"


## A hover card (ui/hover_card.gd) as plain words: its heading, the line under it, each row
## ("Weather: ☂ light drizzle"), its bar's words and its note. The card's tooltip_text (what the
## tests and the crew read; and the plain hover, wherever a card can't be drawn).
## card: {"title", "subtitle", "rows": [[label, value]], "bar": {"label", "fraction", "text"}, "note"}.
static func card_text(card: Dictionary) -> String:
	var lines := PackedStringArray()
	for key in ["title", "subtitle"]:
		if str(card.get(key, "")) != "":
			lines.append(str(card[key]))
	for row in card.get("rows", []):
		lines.append("%s: %s" % [row[0], row[1]])
	var bar: Dictionary = card.get("bar", {})
	if not bar.is_empty():
		lines.append("%s: %s" % [bar.get("label", ""), bar.get("text", "")])
	if str(card.get("note", "")) != "":
		lines.append(str(card["note"]))
	return "\n".join(lines)
