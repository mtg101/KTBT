extends RefCounted
## The NG outtakes' rules (NG 모음: bar/outtakes.gd plays them at 3am, after the end card, on
## ui/ng_screen.gd): which of tonight's lines the AI wrote and the checks threw out make a blooper
## (a line someone would have said, turned down for something a viewer would get), why it was cut
## in a few plain words, and which few are shown (Stage 3 of the instant replays:
## docs/mockups/replay-tropes.html).

const Text = preload("res://scripts/rules/text.gd")

const MOST := 3  # outtakes shown a night (none, none)
const KEEP := 12  # turned-down lines kept a night to pick from
const LINE_MOST := 140  # characters of an outtake's line (longer, cut at a word, with …)
const PURPOSES := ["line", "chat_line"]  # the AI's replies that are someone's line
const TITLE := "NG 모음 ▸ OUTTAKES"
const STAMP := "NG"
const MEANS := "NG 모음 (NG moeum): the NG reel: the takes that went wrong (NG, \"no good\"), shown after the show as Korean variety does."
const CARD_SECONDS := 3.4  # each outtake on screen
## Why a line was cut, in a viewer's words, by its problem's kind (Text.problem_kind); a kind not
## here isn't a blooper (broken JSON, menu ids...).
const WHY := {
	"real brands": "a real brand",
	"contradicts what they've said": "it didn't match what they'd said",
	"food already served": "the food was already there",
	"said too often": "said once too often",
	"teasing that crossed the line": "too mean",
	"the cat": "the cat, got wrong",
	"Korean phrases": "Korean nobody's heard of",
	"address rules": "called them the wrong thing",
	"oppa, hyung, nuna or eonni": "too familiar, too soon",
	"dark turns of phrase": "too dark",
	"giving things away": "giving the food away",
	"food that wasn't ordered": "food nobody ordered",
	"brackets (translations, asides)": "an aside in brackets",
	"same name": "the wrong name",
	"sold out": "it's sold out",
	"too long": "far too long",
	"someone else's line": "said someone else's line",
}


## A turned-down reply as an outtake ({"who", "line", "why", "kind", "at"}), or {} if it isn't one:
## not someone's line, nobody to say it, nothing said, or cut for something only the code cares about.
static func take(purpose: String, problem: String, reply: String, who: String, at: float) -> Dictionary:
	if not PURPOSES.has(purpose) or who == "" or reply == "":
		return {}
	var kind := Text.problem_kind(problem)
	if not WHY.has(kind):
		return {}
	var data = JSON.parse_string(reply)
	if not data is Dictionary or not (data as Dictionary).has("line"):
		return {}
	var line := Text.tidy_text(data["line"])
	if line == "":
		return {}
	return {"who": who, "line": short(line), "why": str(WHY[kind]), "kind": kind, "at": at}


## The outtakes shown, from tonight's kept (in order): up to MOST, someone new and a reason new
## first, then whatever's left, in the night's order.
static func pick(kept: Array) -> Array:
	var chosen := []
	var whos := {}
	var kinds := {}
	for each in kept:  # (a new speaker with a new reason first)
		if chosen.size() < MOST and not whos.has(each["who"]) and not kinds.has(each["kind"]):
			chosen.append(each)
			whos[each["who"]] = true
			kinds[each["kind"]] = true
	for each in kept:
		if chosen.size() < MOST and not chosen.has(each):
			chosen.append(each)
	chosen.sort_custom(func(a, b): return float(a["at"]) < float(b["at"]))
	return chosen


## A line cut to LINE_MOST, at a word, with ….
static func short(text: String) -> String:
	if text.length() <= LINE_MOST:
		return text
	var cut := text.left(LINE_MOST - 1)
	var space := cut.rfind(" ")
	return (cut.left(space) if space > LINE_MOST / 2.0 else cut).rstrip(" ,.;:") + "…"
