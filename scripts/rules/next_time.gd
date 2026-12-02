extends RefCounted
## The next-episode teaser (다음 회 예고, PLAN's PD controls Stage 4). At 3am, once tonight's cut
## is picked (rules/pin_cut.gd), a few seconds of tonight cut down as a teaser for the episode
## that airs as tomorrow's "Previously on…" (ui/next_time_screen.gd): two or three clips from
## the cut (the writers' big moments, or the PD's pins), and the narrator's line over them (the
## AI's, or the game's own). Played straight, or as bait (낚시 예고): lines cut short, the
## narrator promising more than happened. The PD flips a switch on the cut screen; left alone
## (or with no screen), the writers bait now and then. Tomorrow's "Previously on…" pays it off
## or owns up (낚시 인정), the viewers call a bait out (낚였다), and tomorrow's rating gets a
## little for a straight one, more for bait, but less than nothing for baiting again so soon.
## (Part of the game's rules: pure functions and the tables they use, with any dice rolls passed
## in, so they can be tested on their own. See ARCHITECTURE.md.)

const Names = preload("res://scripts/rules/names.gd")
const Text = preload("res://scripts/rules/text.gd")

const WORD := "다음 회 예고"
const BAIT_WORD := "낚시"
const OWN_UP := "낚시 인정"
const AS_PROMISED := "예고 그대로"
const BAITED := "낚였다"

const CLIPS := 3  # the most clips a teaser has
const FEWEST := 2  # with fewer from the cut, it's topped up from the night's other lines (so there's always a teaser)
const CLIP_SECONDS := 2.8  # each clip, on screen
const LINE_SECONDS := 3.0  # the narrator's line, after the last clip
const LINE_MOST := 120  # characters of the narrator's line
const PAYOFF_MOST := 120  # characters of the recap's payoff line
const CLIP_MOST := 70  # characters of a clip's words, played straight
const BAIT_WORDS := 5  # a bait clip's line, cut to about this many words (only lines longer than it)

const STRAIGHT := 0.5  # tomorrow's rating: a straight teaser brings a few back...
const BAIT := 1.5  # ...bait more, out of curiosity...
const BAIT_AGAIN := -1.5  # ...unless it baited within the last BAIT_NIGHTS nights: they've learnt
const BAIT_NIGHTS := 3
const WRITERS_BAIT := 0.2  # how often the writers bait, left to them (and the autopilot flips the switch)

## The narrator's line, the game's own, when the AI hasn't one: {a} and {b} are the clips'
## people's given names ({b} is {a} again with one person).
const STRAIGHT_LINES := ["{a} and {b}: one night under the tarp, as it happened. Next time.", "What {a} said tonight, and what it meant. Don't miss it.",
	"{a}'s night, start to finish. Tomorrow, on {bar}."]
const BAIT_LINES := ["{a} finally says it… and nothing is the same again.", "One line from {a}, and the whole tent goes quiet…",
	"Was this the night {a} said goodbye for good?", "{a} and {b}. Nobody saw this coming…"]
## Tomorrow's "Previously on…", when the AI hasn't a payoff line.
const PAYOFF_LINES := {"straight": "As promised: {a}, word for word.", "bait": "We may have oversold that. {a}'s line had an ending, and it was a gentle one."}
## The viewers, the next night, calling a bait out (one of these on top of the board).
const BAIT_COMMENTS := ["낚였다! the preview got me again ㅋㅋㅋ", "낚였다… I stayed up for THAT?", "the preview lied and I'd watch it again. 낚였다"]


## The clips, from tonight's cut (PinCut.cut's): the PD's pins if theirs went out, else the
## writers' biggest moments (big_moment events with something said, the biggest first): up to
## CLIPS, in the order they happened. With fewer than FEWEST, topped up from fill (the night's
## other lines, best first: the pins, the line of the night, the latest said), none twice.
## Each {"speaker", "text", "at"}; none only on a night with nothing said.
static func clips(cut: Dictionary, moments: Array, fill: Array = []) -> Array:
	var picked: Array = []
	if str(cut.get("by", "writers")) == "pd":
		for pin in cut.get("pins", []):
			picked.append({"speaker": str(pin.get("speaker", "")), "text": str(pin.get("text", "")), "at": int(pin.get("at", -1))})
	else:
		var biggest: Array = moments.filter(func(m): return str(m.get("said", "")) != "" and str(m.get("who", "")) != "")
		biggest.sort_custom(func(a, b): return int(a.get("size", 0)) > int(b.get("size", 0)))
		for moment in biggest:
			picked.append({"speaker": str(moment["who"]), "text": str(moment["said"]), "at": int(moment.get("at", -1))})
	picked = picked.slice(0, CLIPS)
	for line in fill:
		if picked.size() >= FEWEST:
			break
		var text := str(line.get("text", "")).strip_edges()
		if text == "" or str(line.get("speaker", "")) == "" or picked.any(func(c): return str(c["text"]) == text):
			continue
		picked.append({"speaker": str(line["speaker"]), "text": text, "at": int(line.get("at", -1))})
	picked.sort_custom(func(a, b): return int(a["at"]) < int(b["at"]))
	return picked


## Bait or straight: switch is the PD's ("bait", "straight", or "" left alone); roll, 0 to 1,
## for the writers when it's left. {"bait": bool, "by": "pd" or "writers"}.
static func decide(switch: String, roll: float) -> Dictionary:
	if switch == "bait" or switch == "straight":
		return {"bait": switch == "bait", "by": "pd"}
	return {"bait": roll < WRITERS_BAIT, "by": "writers"}


## A clip's words as the teaser plays them: whole (shortened to CLIP_MOST) when straight; cut
## off after about BAIT_WORDS words when bait (a short line's left whole: there's nothing to cut).
static func clip_words(text: String, bait: bool) -> String:
	var clean := text.strip_edges()
	if not bait:
		return Text.shorten(clean, CLIP_MOST)
	var words := clean.split(" ", false)
	if words.size() <= BAIT_WORDS:
		return Text.shorten(clean, CLIP_MOST)
	return " ".join(words.slice(0, BAIT_WORDS)).rstrip(" ,.;:!?·") + "…"


## The narrator's line, the game's own: picked by roll (0 to 1) from STRAIGHT_LINES or BAIT_LINES.
static func stitched_line(made: Array, bait: bool, bar_name: String, roll: float) -> String:
	var from: Array = BAIT_LINES if bait else STRAIGHT_LINES
	return _fill(str(from[clampi(int(roll * from.size()), 0, from.size() - 1)]), made, bar_name)


## The recap's payoff line, the game's own.
static func stitched_payoff(teaser: Dictionary) -> String:
	return _fill(str(PAYOFF_LINES["bait" if bool(teaser.get("bait", false)) else "straight"]), teaser.get("clips", []), "")


static func _fill(template: String, made: Array, bar_name: String) -> String:
	var people: Array = []
	for clip in made:
		var given := Names.given_name(str(clip.get("speaker", "")))
		if given != "" and not people.has(given):
			people.append(given)
	if people.is_empty():
		people = ["The owner"]
	var a := str(people[0])
	var b := str(people[1]) if people.size() > 1 else a
	return template.replace("{a}", a).replace("{b}", b).replace("{bar}", bar_name if bar_name != "" else "the show")


## Checks the AI's narrator line {"line": "..."}: one short line, no new lines, nobody named
## but the clips' people (and the bar). known: the names it may use. Tidies it.
static func validate_line(data: Variant, known: Array, unknown_name: Callable) -> String:
	if typeof(data) != TYPE_DICTIONARY or not data.has("line"):
		return "it didn't include \"line\""
	var line := Text.unquote(Text.tidy_text(data["line"])).replace("\n", " ").strip_edges()
	if line.length() < 8:
		return "the line is empty: one short line for the narrator"
	if line.length() > LINE_MOST:
		return "the line is too long: one short sentence, %d characters at most" % LINE_MOST
	var invented := str(unknown_name.call(line, known))
	if invented != "":
		return "the line names %s, who isn't in the clips: only the people in them" % invented
	data["line"] = line
	return ""


## The recap's payoff line, checked (it's optional: "" when it's missing or won't do, and the
## game's own goes in). Tidied.
static func tidy_payoff(raw: Variant) -> String:
	var line := Text.unquote(Text.tidy_text(raw if typeof(raw) == TYPE_STRING else "")).replace("\n", " ").strip_edges()
	if line.length() < 8 or line.length() > PAYOFF_MOST:
		return ""
	return line


## What last night's teaser does for tonight's rating, from the night log (each night's
## "teaser": "bait", "straight", or none): {"points", "words"} ("points" 0 and "words" "" for none).
static func points(night_log: Array) -> Dictionary:
	if night_log.is_empty():
		return {"points": 0.0, "words": ""}
	var last := str(night_log[-1].get("teaser", ""))
	if last == "straight":
		return {"points": STRAIGHT, "words": "last time's teaser"}
	if last != "bait":
		return {"points": 0.0, "words": ""}
	var before := night_log.slice(maxi(night_log.size() - 1 - BAIT_NIGHTS, 0), night_log.size() - 1)
	if before.any(func(n): return str(n.get("teaser", "")) == "bait"):
		return {"points": BAIT_AGAIN, "words": "baited again: the viewers have learnt (%s)" % BAITED}
	return {"points": BAIT, "words": "last time's bait teaser (%s)" % BAIT_WORD}


## A viewer calling the bait out, picked by roll (0 to 1).
static func bait_comment(roll: float) -> String:
	return BAIT_COMMENTS[clampi(int(roll * BAIT_COMMENTS.size()), 0, BAIT_COMMENTS.size() - 1)]


## For the log and the stats: "bait (the PD's) · Soo-ah, Ji-woo · «One line from Soo-ah…» (the AI's)".
static func log_text(teaser: Dictionary) -> String:
	var people := ", ".join(PackedStringArray(teaser.get("clips", []).map(func(c): return Names.given_name(str(c.get("speaker", ""))))))
	return "%s (%s) · %s · «%s» (%s)" % ["bait" if bool(teaser.get("bait", false)) else "straight", "the PD's" if str(teaser.get("by", "")) == "pd" else "the writers'",
		people if people != "" else "no clips", Text.shorten(str(teaser.get("line", "")), 60), "the AI's" if str(teaser.get("line_by", "")) == "ai" else "the game's"]
