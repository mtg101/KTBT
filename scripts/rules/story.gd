extends RefCounted
## The night as a story: the owner's diary at 3am and "Previously on...".
## (Part of the game's rules: pure functions and the tables they use, with any dice rolls
## passed in, so they can be tested on their own. See ARCHITECTURE.md.)

const Menu = preload("res://scripts/rules/menu.gd")
const Names = preload("res://scripts/rules/names.gd")
const People = preload("res://scripts/rules/people.gd")
const Groups = preload("res://scripts/rules/groups.gd")
const Drinking = preload("res://scripts/rules/drinking.gd")
const NightRules = preload("res://scripts/rules/night_rules.gd")
const Orders = preload("res://scripts/rules/orders.gd")
const Talk = preload("res://scripts/rules/talk.gd")
const Text = preload("res://scripts/rules/text.gd")
const Plants = preload("res://scripts/rules/plants.gd")
const Hangul = preload("res://scripts/rules/hangul.gd")
const Socials = preload("res://scripts/rules/socials.gd")
const Viewers = preload("res://scripts/rules/viewers.gd")
const NextTime = preload("res://scripts/rules/next_time.gd")


## Each night is an episode; at 3am the owner writes it up in their diary, from facts the game
## picks (see visit.gd _diary_facts): the AI writes the entry, the game checks it keeps to them,
## and stitches one together itself if it can't. Entries are kept with the bar, with the facts
## they were written from, for the diary book and "Previously on…".
const DAY_HANGUL := {"Monday": "월요일", "Tuesday": "화요일", "Wednesday": "수요일", "Thursday": "목요일",
	"Friday": "금요일", "Saturday": "토요일", "Sunday": "일요일"}


const MIN_DIARY := 120  # characters: a few sentences...


const MAX_DIARY := 560  # ...but no more than the diary page holds (11 ruled lines: diary_page.gd; 900 ran off the page)


## The stamp in the corner of a diary page, from what happened: the teacher's "참 잘했어요"
## (well done!) for a good night, the cat's paw print, a star for a new regular, and so on.
const DIARY_STAMPS := {
	"well_done": {"hangul": "참 잘했어요", "english": "WELL DONE!", "colour": "e8263a"},
	"star": {"hangul": "단골", "english": "A NEW REGULAR", "colour": "e8a33a"},
	"paw": {"hangul": "냥", "english": "THE CAT WAS HERE", "colour": "8a5a33"},
	"heart": {"hangul": "정", "english": "JEONG: WARM HEARTS", "colour": "e85a8a"},
	"full": {"hangul": "만석", "english": "FULL HOUSE", "colour": "e8263a"},
	"snow": {"hangul": "눈", "english": "SNOW", "colour": "5a8ae8"},
	"rain": {"hangul": "비", "english": "RAIN", "colour": "5a8ae8"},
	"soju": {"hangul": "소주", "english": "ANOTHER NIGHT", "colour": "3f9e5a"},
	"thief": {"hangul": "도둑냥", "english": "CAT BURGLAR!", "colour": "8a5a33"},
	"storm": {"hangul": "폭풍", "english": "WHAT A STORM", "colour": "3a4ab8"},
	"laugh": {"hangul": "빵", "english": "WHAT A LAUGH", "colour": "e8a33a"},
	"early": {"hangul": "조기 마감", "english": "CLOSED EARLY", "colour": "ff9a4f"},
}


## How busy tonight was (customers) against the bar's last few nights: "" for its first night.
## (Takings aren't kept: the game's score is the ratings, 19 Nov.)
static func busy_word(tonight: int, before: Array) -> String:
	if before.is_empty():
		return ""
	var total := 0
	var best := 0
	for amount in before:
		total += int(amount)
		best = maxi(best, int(amount))
	var usual := float(total) / before.size()
	if tonight > best and before.size() >= 3:
		return "the busiest night yet"
	if tonight > usual * 1.2:
		return "busier than usual"
	if tonight < usual * 0.8:
		return "quieter than usual"
	return "about usual"


## The stamp for a diary page, from the night's facts: the most notable thing, in this order.
static func diary_stamp(facts: Dictionary) -> String:
	if not facts.get("cat_thefts", []).is_empty():
		return "thief"  # (nothing tops the cat making off with a fish cake)
	if str(facts.get("closed_early", "")) != "":
		return "early"
	if str(facts.get("busy_vs_usual", "")) in ["the busiest night yet", "busier than usual"]:
		return "well_done"
	if not facts.get("new_regulars", []).is_empty():
		return "star"
	if not facts.get("friendlier", []).is_empty() or facts.get("moments", []).any(func(m): return str(m.get("mood", "")) in ["warm", "sweet"]):
		return "heart"
	if facts.get("moments", []).any(func(m): return str(m.get("mood", "")) == "funny"):
		return "laugh"
	if int(facts.get("walked_on", 0)) > 0:
		return "full"
	if not facts.get("cat_laps", []).is_empty():
		return "paw"
	var weather := str(facts.get("weather", "")).to_lower()
	if weather.contains("heavy rain") or weather.contains("storm"):
		return "storm"
	if weather.contains("snow"):
		return "snow"
	if weather.contains("rain") or weather.contains("drizzle") or weather.contains("shower"):
		return "rain"
	return "soju"


## A teaser that runs on (Stage 4: 8 sent back on 30 Nov, "not one short question"): its last
## question, if it's a few sentences and that fits; otherwise as it was.
static func last_question(teaser: String) -> String:
	if teaser.length() <= MAX_RECAP_TEASER and teaser.count("?") <= 1:
		return teaser
	var found := RegEx.create_from_string("[^.?!]*[?]").search_all(teaser)
	for k in range(found.size() - 1, -1, -1):
		var question := found[k].get_string().strip_edges()
		if question.length() >= 10 and question.length() <= MAX_RECAP_TEASER:
			return question
	return teaser


## A title that's too long (Stage 4: 6 sent back on 30 Nov): its part before a colon or a dash, if
## that's a title on its own; otherwise as it was.
static func short_title(english: String) -> String:
	if english.length() <= TITLE_MOST:
		return english
	for mark in [": ", " – ", " — ", " - "]:
		var first := english.get_slice(mark, 0).strip_edges()
		if english.contains(mark) and first.length() >= 3 and first.length() <= TITLE_MOST:
			return first
	return english


## Checks the AI's diary entry {"entry"} against the night's facts: the right length, nobody
## named who wasn't there (of the people the game knows: tonight's customers, the regulars, and
## any it says didn't come), no number the facts don't have, no food nobody ordered, no made-up
## Korean. Tidies it.
static func validate_diary(data: Variant, facts: Dictionary) -> String:
	var problem := Text.check_fields(data, ["entry"])
	if problem != "":
		return problem
	var entry := Text.unquote(Text.tidy_text(data["entry"]))
	if entry.length() < MIN_DIARY:
		return "the diary entry is too short: write four or five sentences"
	if entry.length() > MAX_DIARY:
		return "the diary entry is too long for the page: four or five short sentences"
	var opening := entry.left(70).to_lower()
	if opening.contains("diary") or opening.contains("entry") or opening.begins_with("wrote") or opening.begins_with("writing"):
		return "the diary entry talks about writing the diary: start straight in with the night itself"
	var here: Array = facts.get("people", []).map(func(p): return str(p["name"])) + facts.get("missing", [])
	here.append(str(facts.get("owner", "")))
	for person in facts.get("not_here", []):
		if _names_person(entry, str(person)) and not here.has(person):
			return "the diary mentions %s, who wasn't at the tent tonight" % person
	var allowed := {}
	for number in Text.numbers_in(JSON.stringify(facts)):
		allowed[number] = true
	for number in Text.numbers_in(entry, true):
		if not allowed.has(number):
			return "the diary has a number (%s) that isn't in tonight's facts" % number
	if Talk.real_brand(entry) != "":
		return "the diary names a real brand (%s): describe it instead" % Talk.real_brand(entry)
	var mention := Orders.unordered_mention(entry, facts.get("ordered", []) + facts.get("specials", []) + ([facts["menu_change"]["in"]] if not facts.get("menu_change", {}).is_empty() else []))  # (specials and a new dish: on all night)
	if mention != "":
		return "the diary mentions %s, but nobody ordered that tonight" % mention
	var names: Array = here.duplicate()
	names.append(str(facts.get("cat", "")))
	if not Talk.romanised_korean(entry, names).is_empty():
		return "the diary has Korean phrases in it, real or made up: write it in English, with at most the odd Korean word"
	data["entry"] = entry
	return ""


## Whether text names someone (their full name, or their given name on its own).
static func _names_person(text: String, full: String) -> bool:
	var lower := text.to_lower()
	if lower.contains(full.to_lower()):
		return true
	var given := Names.given_name(full).to_lower()
	if given == "" or given == full.to_lower():
		return false
	var at := lower.find(given)
	while at != -1:
		var before := lower.substr(at - 1, 1) if at > 0 else " "
		var after := lower.substr(at + given.length(), 1)
		if not (before >= "a" and before <= "z") and before != "-" and not (after >= "a" and after <= "z") and after != "-":
			return true
		at = lower.find(given, at + 1)
	return false


## A diary entry the game writes itself (offline mode, or when the AI's won't do), from the same
## facts: plain, but in the owner's voice and true.
static func stitched_diary(facts: Dictionary) -> String:
	var sentences := PackedStringArray()
	var weather := str(facts.get("weather", "")).strip_edges()
	sentences.append("%s, and %s." % [str(facts.get("day", "Tonight")), weather if weather != "" else "a quiet sky"])
	var people: Array = facts.get("people", [])
	if people.is_empty():
		sentences.append("Nobody came in at all. I cleaned the pots twice.")
	else:
		var busiest := str(facts.get("busiest", ""))
		var count := int(facts.get("customers", people.size()))
		sentences.append("%d %s came in%s." % [count, "customer" if count == 1 else "customers", (", busiest " + busiest) if busiest != "" else ""])
	for moment in facts.get("moments", []).slice(0, 2):
		var said := str(moment.get("said", ""))
		sentences.append("%s%s" % [Names.given_name(str(moment["who"])), (" said \"%s\", and I haven't stopped thinking about it." % said) if said != "" else " gave me something to think about."])
	for pair in facts.get("friendlier", []).slice(0, 1):
		sentences.append("%s. About time." % str(pair))
	for name in facts.get("new_regulars", []).slice(0, 1):
		sentences.append("I think %s will be back." % Names.given_name(str(name)))
	var laps: Array = facts.get("cat_laps", [])
	if not laps.is_empty():
		sentences.append("%s spent a while on %s's lap." % [str(facts.get("cat", "The cat")), Names.given_name(str(laps[0]))])
	if int(facts.get("walked_on", 0)) > 0:
		sentences.append("We were full, and someone had to walk on. I hate that.")
	var word := str(facts.get("busy_vs_usual", ""))
	var served := int(facts.get("customers", 0))
	sentences.append(("%d customers, %s." % [served, word]) if word != "" else ("%d %s tonight." % [served, "customer" if served == 1 else "customers"]))
	if str(facts.get("closed_early", "")) != "":
		sentences.append("I closed up early, at %s. Some nights you just know when to stop." % facts["closed_early"])
	sentences.append("Another night under the overpass. Tomorrow, the same again.")
	return " ".join(sentences)


## Opening a bar from the title screen plays a K-drama recap of last time before the night
## starts: two or three beats and a teaser, in a TV narrator's voice, from the last diary's
## facts and the regulars (see bar/next_episode.gd recap_facts); a new bar's first night gets a series
## opener instead. The AI writes it, the game checks it and stitches one if it can't.
const MAX_RECAP_BEAT := 160


const MAX_RECAP_TEASER := 120
## Example teasers for the recap prompt, one picked each time: given just one, Llama 3.1 8B
## copied it ("Will they come back, now that…"). No names, so none can be copied in.
const RECAP_TEASER_EXAMPLES := ["Will the empty stool stay empty?", "Who will duck under the tarp tonight?",
	"Will the rain keep them away?", "Can a secret last one more night?", "Who's buying the next round?",
	"Is this the night someone finally says it?", "Will the cat behave itself?", "What did that look mean?"]


## Checks the AI's recap {"beats": [two or three sentences], "teaser": "a question"}: the right
## lengths, nobody named the game doesn't know, no number not in the facts, no made-up Korean.
## Tidies it (a teaser ends with a question mark).
static func validate_recap(data: Variant, facts: Dictionary) -> String:
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("beats")) != TYPE_ARRAY or not data.has("teaser"):
		return "it didn't include \"beats\" (a list) and \"teaser\""
	var beats: Array = []
	for beat in data["beats"]:
		var text := Text.unquote(Text.tidy_text(beat))
		if text != "":
			beats.append(text)
	var scenes: Array = facts.get("scenes", [])
	if scenes.is_empty() and (beats.size() < 2 or beats.size() > 3):
		return "the recap needs two or three beats"
	if not scenes.is_empty():
		var off := scenes_problem(beats, scenes)
		if off != "":
			return off
	var online: Dictionary = facts.get("online", {})
	if scenes.is_empty() and not online.is_empty() and not beat_keeps_to(str(beats[-1]), online):
		return "the last beat should cut to what went online (%s), like \"The internet had opinions…\"" % scene_text(online).left(80)
	for beat in beats:
		if beat.length() > MAX_RECAP_BEAT:
			return "a beat of the recap is too long: one short sentence each"
	var teaser := last_question(Text.unquote(Text.tidy_text(data["teaser"])))
	if teaser == "" or teaser.length() > MAX_RECAP_TEASER:
		return "the teaser should be one short question"
	if not teaser.ends_with("?"):
		teaser = teaser.trim_suffix(".") + "?"
	var all := " ".join(PackedStringArray(beats)) + " " + teaser
	if Talk.real_brand(all) != "":
		return "the recap names a real brand (%s): describe it instead" % Talk.real_brand(all)
	# (The cat's and the bar's names too: night 34's recap was sent back twice for "Nyang-i", and
	# 18 Nov's gave up on "Bae-da", from Bae-da-pocha.)
	var known: Array = facts.get("names", []) + [str(facts.get("cat", "")), str(facts.get("bar", ""))]
	var invented := unknown_name(all, known)
	if invented != "":
		return "the recap mentions %s, who isn't in the story: only the people in the facts" % invented
	var allowed := {}
	for number in Text.numbers_in(JSON.stringify(facts)):
		allowed[number] = true
	for number in Text.numbers_in(all, true):
		if not allowed.has(number):
			return "the recap has a number (%s) that isn't in the facts" % number
	if not Talk.romanised_korean(all, known + [str(facts.get("bar", "")), str(facts.get("cat", ""))]).is_empty():
		return "the recap has Korean phrases in it, real or made up: write it in English"
	data["beats"] = beats
	data["teaser"] = teaser
	data["cliffhanger"] = tidy_cliffhanger(data.get("cliffhanger", {}), known)
	var preview: Dictionary = facts.get("last", {}).get("next_time", {})  # (last time's next-episode teaser: paid off or owned up to, rules/next_time.gd)
	if not preview.get("clips", []).is_empty():
		var payoff := NextTime.tidy_payoff(data.get("payoff", ""))
		if payoff != "" and unknown_name(payoff, known) != "":
			payoff = ""
		data["payoff"] = payoff if payoff != "" else NextTime.stitched_payoff(preview)
		data["payoff_by"] = "ai" if payoff != "" else "game"
	return ""


# --- The cliffhanger ------------------------------------------------------------------

## What a recap's teaser can ask, that the game can tell has happened (from the night's events):
## how many people it's about, and what it means (for the prompt). "other": anything else.
const CLIFFHANGERS := {
	"comes_back": {"who": 1, "means": "whether someone comes (back) in tonight"},
	"stays_away": {"who": 1, "means": "whether someone stays away again"},
	"closer": {"who": 2, "means": "whether two people get closer, and call each other something friendlier"},
	"becomes_regular": {"who": 1, "means": "whether someone becomes a regular"},
	"meet_again": {"who": 2, "means": "whether two people meet again and talk"},
	"cat_chooses": {"who": 0, "means": "who the cat will choose (a lap)"},
	"cat_strikes": {"who": 0, "means": "whether the cat will steal again"},
	"tears": {"who": 0, "means": "whether there'll be tears again"},
	"shock": {"who": 0, "means": "whether there'll be another shock"},
	"full_house": {"who": 0, "means": "whether every stool will be taken again"},
	"other": {"who": 0, "means": "anything else"},
}

## A cliffhanger about someone coming in nudges their chance of coming tonight: TV makes sure
## the cliffhanger pays off, often enough.
const CLIFFHANGER_NUDGE := 0.5


## The recap's cliffhanger, checked: {"kind", "who": [full names]}. Anything the game can't
## follow (a kind not on the list, people it doesn't know, too few of them) is "other", and
## the recap stands (it's only the game's chance to notice).
static func tidy_cliffhanger(raw: Variant, names: Array) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY or not CLIFFHANGERS.has(str(raw.get("kind", ""))):
		return {"kind": "other", "who": []}
	var kind := str(raw["kind"])
	var who: Array = []
	for person in (raw.get("who", []) if typeof(raw.get("who", [])) == TYPE_ARRAY else []):
		for known in names:
			if str(known).to_lower() == str(person).strip_edges().to_lower() and not who.has(str(known)):
				who.append(str(known))
	if who.size() < int(CLIFFHANGERS[kind]["who"]):
		return {"kind": "other", "who": []}
	return {"kind": kind, "who": who.slice(0, maxi(1, int(CLIFFHANGERS[kind]["who"])))}


## Whether a night event answers the cliffhanger ({"kind", "who"}): someone it's about sitting
## down, becoming a regular, getting friendlier or chatting with the other, the cat choosing a
## lap or stealing, tears or a shock on TV, the counter full. (Staying away is answered at
## closing: see visit.gd.)
static func cliffhanger_answered(cliff: Dictionary, kind: String, facts: Dictionary) -> bool:
	var who: Array = cliff.get("who", [])
	var pair := func(a: String, b: String) -> bool: return who.size() >= 2 and who.has(a) and who.has(b)
	match str(cliff.get("kind", "")):
		"comes_back", "stays_away":
			return kind == "sat_down" and who.has(str(facts.get("name", "")))
		"becomes_regular":
			return kind == "became_regular" and who.has(str(facts.get("name", "")))
		"closer":
			return kind == "friendlier" and pair.call(str(facts.get("a", "")), str(facts.get("b", "")))
		"meet_again":
			return kind == "chat_started" and pair.call(str(facts.get("name", "")), str(facts.get("friend", "")))
		"cat_chooses":
			return kind == "cat_moved" and bool(facts.get("new_lap", false))
		"cat_strikes":
			return kind == "cat_stole"
		"tears":
			return kind == "big_moment" and str(facts.get("mood", "")) == "sad"
		"shock":
			return kind == "big_moment" and str(facts.get("mood", "")) == "shock"
		"full_house":
			return kind == "sat_down" and int(facts.get("seated", 0)) >= NightRules.SEATS
	return false


## The kinds, as the prompt lists them.
static func cliffhanger_kinds_text() -> String:
	return "; ".join(PackedStringArray(CLIFFHANGERS.keys().map(func(k): return "%s (%s%s)" % [k, CLIFFHANGERS[k]["means"],
		(", about %d %s" % [int(CLIFFHANGERS[k]["who"]), "person" if int(CLIFFHANGERS[k]["who"]) == 1 else "people"]) if int(CLIFFHANGERS[k]["who"]) > 0 else ""])))


## A Korean-looking given name ("Ji-ho", "Tae-oh") in text that isn't part of any of names, or "".
static func unknown_name(text: String, names: Array) -> String:
	var parts := {}
	for person in names:
		for part in str(person).to_lower().split(" ", false):
			parts[part] = true
			var pieces := part.split("-", false)  # (and the runs within it: "Bae-da" in "Bae-da-pocha")
			for first in pieces.size():
				for last in range(first + 2, pieces.size() + 1):
					parts["-".join(pieces.slice(first, last))] = true
	var regex := RegEx.new()
	regex.compile("\\b[A-Z][a-z]{1,4}-[A-Za-z]{1,4}\\b")  # (short, like romanised syllables: "Ji-ho", not "Late-night")
	for found in regex.search_all(text):
		var found_name := found.get_string()
		if not parts.has(found_name.to_lower()):
			return found_name
	return ""


## The game's own recap, from the same facts: {"beats", "teaser"}.
## A new season's premiere, the game's own: last season's best-rated episodes, two or three beats
## (their titles, or their quotes), and a teaser for the new season.
static func season_recap(last_season: Dictionary) -> Dictionary:
	var rows: Array = last_season.get("rows", []).duplicate()
	rows.sort_custom(func(a, b): return float(a.get("rating", 0.0)) > float(b.get("rating", 0.0)))
	var beats: Array = []
	for row in rows:
		if beats.size() >= 3:
			break
		var quote: Dictionary = row.get("quote", {})
		var beat := ""
		if not quote.is_empty():
			beat = "%s said it: \"%s\"" % [Names.given_name(str(quote.get("speaker", ""))), str(quote.get("text", "")).left(MAX_RECAP_BEAT - 30)]
		elif str(row.get("title", "")) != "":
			beat = "Episode %d: %s." % [int(row["episode"]), str(row["title"]).left(MAX_RECAP_BEAT - 20)]
		if beat != "":
			beats.append(beat)
	if beats.size() < 2:
		beats.append("A whole season under the overpass: the pots kept on, the soju went round.")
	if beats.size() < 2:
		beats.append("Season %d ended, and the tarp came down for the last time that season." % int(last_season.get("season", 1)))
	return {"beats": beats, "teaser": "A new season: who'll duck under the tarp first?", "cliffhanger": {"kind": "other", "who": []}}


static func stitched_recap(facts: Dictionary) -> Dictionary:
	if not facts.get("last_season", {}).is_empty() and facts.get("scenes", []).is_empty():
		return season_recap(facts["last_season"])
	if int(facts.get("episode", 1)) <= 1 or facts.get("last", {}).is_empty():
		return series_opener(facts)
	var last: Dictionary = facts["last"]
	var beats: Array = scene_beats(facts.get("scenes", []))  # (the PD's scenes, if they chose any)
	for moment in ([] if not beats.is_empty() else last.get("moments", []).slice(0, 2)):
		var said := str(moment.get("said", ""))
		beats.append(("%s said it out loud: \"%s\"" % [Names.given_name(str(moment["who"])), said]) if said != "" else "%s had a night to remember." % Names.given_name(str(moment["who"])))
	for pair in ([] if not facts.get("scenes", []).is_empty() else last.get("friendlier", []).slice(0, 1)):
		beats.append("%s." % str(pair))
	for name in ([] if not facts.get("scenes", []).is_empty() else last.get("new_regulars", []).slice(0, 1)):
		beats.append("%s found somewhere to belong." % Names.given_name(str(name)))
	var line: Dictionary = last.get("line", {})
	if beats.size() < 2 and not line.is_empty() and facts.get("scenes", []).is_empty():
		beats.append("\"%s\"" % str(line["text"]).left(MAX_RECAP_BEAT - 2))
	if beats.size() < 2 and int(last.get("walked_on", 0)) > 0 and facts.get("scenes", []).is_empty():
		beats.append("Every stool was taken, and someone walked on into the night.")
	if beats.size() < 2 and facts.get("scenes", []).is_empty():
		beats.append("Under the overpass, %s kept the pots on." % Names.given_name(str(facts.get("owner", "the owner"))))
	if beats.size() < 2 and facts.get("scenes", []).is_empty():
		beats.append("The bulbs swung in the wind, and the soju went round.")
	var teaser := "Who will duck under the tarp tonight?"
	var cliff := {"kind": "other", "who": []}
	if not last.get("new_regulars", []).is_empty():
		teaser = "Will %s come back?" % Names.given_name(str(last["new_regulars"][0]))
		cliff = {"kind": "comes_back", "who": [str(last["new_regulars"][0])]}
	elif not last.get("missing", []).is_empty():
		teaser = "Will %s be back tonight?" % Names.given_name(str(last["missing"][0]))
		cliff = {"kind": "comes_back", "who": [str(last["missing"][0])]}
	elif not last.get("moments", []).is_empty():
		teaser = "What will %s do now?" % Names.given_name(str(last["moments"][0]["who"]))
	var online: Dictionary = facts.get("online", {})
	if facts.get("scenes", []).is_empty() and not online.is_empty():  # (the writers' cut ends on what went online)
		beats = beats.slice(0, 2) + [online_beat(online)]
	var made := {"beats": beats.slice(0, 3), "teaser": teaser, "cliffhanger": cliff}
	if not last.get("next_time", {}).get("clips", []).is_empty():  # (last time's next-episode teaser, paid off or owned up to)
		made["payoff"] = NextTime.stitched_payoff(last["next_time"])
		made["payoff_by"] = "game"
	return made


## A new bar's first night: the series opener.
static func series_opener(facts: Dictionary) -> Dictionary:
	var beats: Array = ["Under a Seoul overpass, a tarp goes up and the first pots go on."]
	beats.append("%s, %s, opens %s for the night." % [str(facts.get("owner", "The owner")), str(facts.get("archetype", "who's seen it all")), str(facts.get("bar", "the tent"))])
	var regulars: Array = facts.get("regulars", [])
	if regulars.size() >= 2:
		beats.append("%s and %s have been coming for years." % [Names.given_name(str(regulars[0])), Names.given_name(str(regulars[1]))])
	return {"beats": beats, "teaser": "Who will duck under the tarp tonight?"}


## How a recap's played: a different K-TV style each time, from what happened last time.
## Each: the title card, the colours (sky, rays, title, tags, ribbons), what drifts down, how
## beats come on ("slam", "slide", "typewriter" or "caption"), the last beat ("zoom" for the
## dramatic triple zoom, or as the rest), the stings, the teaser ("heartbeat", "glitch" or
## "bounce"), an overlay ("" or "sepia"), and the music under it (a tune of Tunes.TUNES: the
## night's music fades under it for the beats and the teaser, handing to the show's theme on
## the title card; the series opener has only the theme).
const RECAP_STYLES := {
	"melodrama": {"title": "지난 이야기 · PREVIOUSLY ON…", "sky": ["0d0b24", "2a1a40"], "rays": ["ff7eb6", "b48cff"], "pill": "ff7eb6", "tag": "7ee8c8",
		"teaser_colour": "ffd27f", "ribbons": ["ff7eb6", "ffd27f", "7ee8c8"], "drift": "petals", "beats": "slide", "last": "zoom",
		"sting": "whoosh", "teaser": "heartbeat", "overlay": "", "music": "canon"},
	"makjang": {"title": "지난 이야기 · LAST TIME…", "sky": ["050208", "3a0a14"], "rays": ["ff2a3a", "2a0a10"], "pill": "ff2a3a", "tag": "ffffff",
		"teaser_colour": "ff4f4f", "ribbons": ["ff2a3a", "1a1a1a", "ffffff"], "drift": "none", "beats": "slam", "last": "zoom",
		"sting": "dun", "teaser": "glitch", "overlay": "", "music": "danse_macabre"},
	"variety": {"title": "지난 방송 · LAST TIME ON KTBT!", "sky": ["1a2a6a", "4a2a8a"], "rays": ["ffd23f", "4fd2ff"], "pill": "ffd23f", "tag": "ff7eb6",
		"teaser_colour": "8cf05a", "ribbons": ["ffd23f", "4fd2ff", "ff7eb6"], "drift": "sparks", "beats": "caption", "last": "slam",
		"sting": "pop", "teaser": "bounce", "overlay": "", "music": "william_tell"},
	"nostalgic": {"title": "그날 밤 · THAT NIGHT…", "sky": ["1a140c", "3a2a18"], "rays": ["ffc46b", "8a6a3a"], "pill": "e8c88a", "tag": "e8c88a",
		"teaser_colour": "fff4e0", "ribbons": ["e8c88a", "8a5a33", "fff4e0"], "drift": "dust", "beats": "typewriter", "last": "typewriter",
		"sting": "sad", "teaser": "heartbeat", "overlay": "sepia", "music": "nocturne"},
	# Only after a night of heavy rain (never picked at random): a horror-drama storm, with
	# rain streaking down, lightning and thunder.
	"stormy": {"title": "폭풍의 밤 · THAT STORMY NIGHT…", "sky": ["020308", "121a2c"], "rays": ["8aa8ff", "0a1020"], "pill": "8aa8ff", "tag": "ffffff",
		"teaser_colour": "c8d8ff", "ribbons": ["8aa8ff", "1a1a2a", "ffffff"], "drift": "rain", "beats": "slam", "last": "zoom",
		"sting": "thunder", "teaser": "glitch", "overlay": "storm", "weather": true, "music": "mars"},
}


## The style for tonight's recap: from last time's biggest moment (a shock is a makjang
## cliffhanger, a laugh a variety show, something sad or sweet a melodrama, a quiet night
## nostalgic), never the same as the last recap's; a roll picks when nothing decides.
static func pick_recap_style(last: Dictionary, previous: String, roll: float) -> String:
	var moods: Array = last.get("moments", []).map(func(m): return str(m.get("mood", "")))
	var wanted := ""
	if moods.has("shock"):
		wanted = "makjang"
	elif moods.has("funny"):
		wanted = "variety"
	elif moods.has("sad") or moods.has("sweet") or moods.has("warm") or not last.get("friendlier", []).is_empty():
		wanted = "melodrama"
	elif int(last.get("customers", 0)) <= 8 and not last.is_empty():
		wanted = "nostalgic"
	var weather := str(last.get("weather", "")).to_lower()
	if previous != "stormy" and (weather.contains("heavy rain") or weather.contains("storm") or weather.contains("thunder")):
		return "stormy"  # (the weather wins: it's only ever for a stormy night)
	var styles: Array = RECAP_STYLES.keys().filter(func(key): return not bool(RECAP_STYLES[key].get("weather", false)))
	if wanted == "" or wanted == previous:
		var others: Array = styles.filter(func(s): return s != previous and s != wanted) if wanted == previous else styles.filter(func(s): return s != previous)
		wanted = str(others[clampi(floori(roll * others.size()), 0, others.size() - 1)])
	return wanted


## The facts the owner's diary is written from, from tonight's events (NightEvents.timeline) and
## what else the game knows (context: "episode", "day", "weather", "owner", "customers",
## "before" (the last nights' customers), "regulars" ({"name", "founding"}),
## "cat", "line"). Kept with the entry, for the diary book and "Previously on…".
static func diary_facts(events: Array, context: Dictionary) -> Dictionary:
	var people: Array = []
	var ordered: Array = []
	var moments: Array = []
	var friendlier: Array = []
	var new_regulars: Array = []
	var laps: Array = []
	var thefts: Array = []  # whose odeng the cat stole
	var happenings: Array = []  # other things that happened, for the PD's "Previously on…" scenes: {"at", "text", "who"}
	var walked_on := 0
	var came_with := {}  # who came in with whom: {name: {"with": [names], "kind"}}
	var groups_in := {}  # each group, by its first one's name: {"names", "kind", "at"}
	var peak := 0
	var peak_at := -1
	for event in events:
		match str(event["kind"]):
			"paid":
				people.append({"name": str(event.get("name", "")), "hangul": str(event.get("hangul", "")), "job": str(event.get("job", "")),
					"regular": str(event.get("regular", "")), "ordered": str(event.get("ordered", "")), "order_ids": event.get("order_ids", []).duplicate(),
					"pronoun": People.pronoun(str(event.get("gender", "")))})
				for id in event.get("order_ids", []):
					if not ordered.has(id):
						ordered.append(id)
			"big_moment":
				# (the mood as the AI judged it: the owner's diary is sincere, whatever the edit aired)
				moments.append({"who": str(event.get("who", "")), "mood": str(event.get("ai_mood", event.get("mood", ""))), "caption": str(event.get("caption", "")), "said": str(event.get("said", "")),
					"at": int(event.get("at", -1)), "size": int(event.get("size", 0))})
			"friendlier":
				friendlier.append("%s and %s are on \"%s\" terms now" % [event.get("a", ""), event.get("b", ""), event.get("term", "")])
				happenings.append({"at": int(event.get("at", -1)), "text": "%s and %s are on \"%s\" terms now." % [event.get("a", ""), event.get("b", ""), event.get("term", "")],
					"who": [str(event.get("a", "")), str(event.get("b", ""))]})
			"became_regular":
				new_regulars.append(str(event.get("name", "")))
				happenings.append({"at": int(event.get("at", -1)), "text": "%s looks like becoming a regular." % event.get("name", ""), "who": [str(event.get("name", ""))]})
			"cat_stole":
				thefts.append(str(event.get("name", "")))
				happenings.append({"at": int(event.get("at", -1)), "text": "%s, the cat, stole a skewer of odeng off %s's plate." % [event.get("cat", "The cat"), event.get("name", "")], "who": [str(event.get("name", ""))]})
			"plant_played":
				var card := str(event.get("card", ""))
				if Plants.CARDS.has(card):
					var who := str(event.get("name", ""))
					happenings.append({"at": int(event.get("at", -1)), "text": Plants.happened(card, who, "", str(event.get("what", ""))), "who": [who] if who != "" and not who.contains(" and ") else []})
			"table_game":
				happenings.append({"at": int(event.get("at", -1)), "text": "A drinking game got going at the counter: %s." % GAME_NAMES.get(str(event.get("game", "")), "a table game"), "who": []})
			"first_snow":
				happenings.append({"at": int(event.get("at", -1)), "text": "The first snow of the winter fell on the tarp.", "who": []})
			"cheered_on":
				happenings.append({"at": int(event.get("at", -1)), "text": "The whole counter cheered someone on: hwaiting!", "who": []})
			"guest_revealed":
				happenings.append({"at": int(event.get("at", -1)), "text": "The customer in the cap and mask turned out to be %s, booked by the PD." % str(event.get("name", "a star")),
					"who": [str(event["name"])] if str(event.get("name", "")) != "" else []})
			"cliffhanger_answered":
				happenings.append({"at": int(event.get("at", -1)), "text": "Last time's cliffhanger came true%s." % ((": " + str(event.get("name", "")) + " came in") if str(event.get("name", "")) != "" else ""),
					"who": [str(event["name"])] if str(event.get("name", "")) != "" else []})
			"cat_moved":
				if str(event.get("spot", "")) == "lap" and bool(event.get("new_lap", false)) and not laps.has(str(event.get("with", ""))):
					laps.append(str(event.get("with", "")))
			"dozed_off":
				happenings.append({"at": int(event.get("at", -1)), "text": Drinking.STORY % str(event.get("name", "")), "who": [str(event.get("name", ""))]})
			"drunk_call":
				happenings.append({"at": int(event.get("at", -1)), "text": Drinking.CALL_STORY % str(event.get("name", "")), "who": [str(event.get("name", ""))]})
			"piggyback":
				happenings.append({"at": int(event.get("at", -1)), "text": Drinking.CARRY_STORY % [str(event.get("name", "")), str(event.get("carrier", ""))],
					"who": [str(event.get("name", "")), str(event.get("carrier", ""))]})
			"walked_on":
				walked_on += 1
			"sat_down":
				var with_whom := str(event.get("with", ""))
				if with_whom != "" and str(event.get("together", "")) != "":
					if not groups_in.has(with_whom):
						groups_in[with_whom] = {"names": [with_whom], "kind": str(event["together"]), "at": int(event.get("at", -1))}
					groups_in[with_whom]["names"].append(str(event.get("name", "")))
				if int(event.get("seated", 0)) > peak:
					peak = int(event["seated"])
					peak_at = int(event.get("at", 0))
	for first_one in groups_in:
		var group: Dictionary = groups_in[first_one]
		var names: Array = group["names"]
		for one in names:
			came_with[str(one)] = {"with": names.filter(func(n): return n != one), "kind": group["kind"]}
		happenings.append({"at": int(group["at"]), "text": Groups.story_text(str(group["kind"]), names), "who": names.duplicate()})
	for person in people:
		if came_with.has(str(person["name"])):
			person["came_with"] = Groups.names_text(came_with[str(person["name"])]["with"])
			person["together"] = str(came_with[str(person["name"])]["kind"])
	var here: Array = people.map(func(p): return str(p["name"]))
	var missing: Array = []
	var not_here: Array = []
	for regular in context.get("regulars", []):
		var regular_name := str(regular["name"])
		if here.has(regular_name):
			continue
		if bool(regular.get("founding", false)):
			missing.append(regular_name)  # the old regulars are missed when they don't come
		else:
			not_here.append(regular_name)
	if peak >= NightRules.SEATS:
		happenings.append({"at": peak_at, "text": "Every stool was taken.", "who": []})
	var before: Array = context.get("before", [])
	return {
		"episode": int(context.get("episode", 1)), "episode_label": str(context.get("episode_label", "a pilot episode")),
		"season": int(context.get("season", 1)), "season_episode": int(context.get("season_episode", context.get("episode", 1))), "day": str(context.get("day", "")), "date": str(context.get("date", "")), "weather": str(context.get("weather", "")), "owner": str(context.get("owner", "")),
		"customers": int(context.get("customers", 0)), "busy_vs_usual": busy_word(int(context.get("customers", 0)), before.slice(-7)),
		"busiest": ("%s, with %d at the counter" % [NightRules.clock_text(peak_at), peak]) if peak_at >= 0 else "",
		"people": people, "missing": missing, "not_here": not_here, "pronouns": _pronouns(context, people),
		"moments": moments, "friendlier": friendlier, "new_regulars": new_regulars,
		"cat": str(context.get("cat", "")), "cat_laps": laps, "cat_thefts": thefts, "walked_on": walked_on,
		"line": context.get("line", {}).duplicate(), "ordered": ordered,
		"show_story": str(context.get("show_story", "")),  # (where the show's been, once it's moved channel: Channels.history_text)
		"pinned": context.get("pinned", []).duplicate(true),  # the lines the PD kept for the episode ({"speaker", "text", "at"}), oldest first
		"next_time": context.get("next_time", {}).duplicate(true),  # the next-episode teaser at 3am ({"clips", "line", "bait", "by"}), for "Previously on…" to pay off (rules/next_time.gd)
		"cut": str(context.get("cut", "pd")),  # how tonight went out at 3am: "pd" (built on the pins) or "writers" (rules/pin_cut.gd, cut_pins)
		"happenings": happenings,  # other things that happened (for the PD's "Previously on…" scenes) "specials": context.get("specials", []).duplicate(),
		"closing": str(context.get("closing", "3am")),  # tonight's closing time, in words (NightRules.hour_text)
		"closed_early": str(context.get("closed_early", "")),  # the time, if the owner closed up early
		"closed_said": str(context.get("closed_said", "")),  # and what they told the counter, why
		"cliffhanger": context.get("cliffhanger", {}).duplicate(),  # last time's teaser, and whether it came true
		"menu_change": context.get("menu_change", {}).duplicate(),  # a dish off the board, and the new one (ids, and why)
	}


## The pinned lines "Previously on…" is built on, from last night's facts: the night's, if the
## PD's cut went out at 3am (or an entry from before the choice); none, if the writers' did
## (they pick the scenes). See rules/pin_cut.gd.
static func cut_pins(facts: Dictionary) -> Array:
	if str(facts.get("cut", "pd")) == "writers":
		return []
	return facts.get("pinned", [])


## How many of last time's pinned lines the recap's beats used ("2/3"): a line counts if a beat
## names whoever said it, or has a word of four letters or more from it (not the commonest).
static func pins_in_recap(pinned: Array, beats: Array) -> String:
	var said := " ".join(PackedStringArray(beats.map(func(b): return str(b)))).to_lower()
	var used := 0
	for line in pinned:
		var tells: Array = [Names.given_name(str(line.get("speaker", ""))).to_lower()]
		for word in Text.words(str(line.get("text", ""))):
			if word.length() >= 4 and not COMMON_WORDS.has(word):
				tells.append(word)
		if tells.any(func(t): return t != "" and said.contains(t)):
			used += 1
	return "%d/%d" % [used, pinned.size()]


## Words too common to show a beat used a pinned line.
const COMMON_WORDS := ["that", "this", "with", "have", "just", "like", "what", "your", "they", "them", "there", "here", "been", "were", "will",
	"would", "could", "about", "really", "know", "think", "tonight", "yeah", "okay", "well", "when", "then", "than", "some", "more"]


## Everyone the diary or recap might mention, and how to refer to them: {name: "she"}.
static func _pronouns(context: Dictionary, people: Array) -> Dictionary:
	var found := {}
	if str(context.get("owner", "")) != "":
		found[str(context["owner"])] = People.pronoun(str(context.get("owner_gender", "")))
	for regular in context.get("regulars", []):
		found[str(regular["name"])] = People.pronoun(str(regular.get("gender", "")))
	for person in people:
		found[str(person["name"])] = str(person.get("pronoun", "they"))
	return found


# --- Closing up early ---------------------------------------------------------------------

## The longest TV caption for the owner's reason (it's a pill on screen, in capitals).
const MAX_CLOSING_CAPTION := 32

## When the AI can't give the owner's reason for closing early, the game picks one: what they
## tell the counter, and its TV caption. By the weather first (it's the likeliest reason), or
## one that fits any night.
const CLOSING_REASONS := {
	"rain": [{"line": "This rain's not letting up. Finish what you've got, but I'm not letting anyone else in tonight.", "caption": "THE RAIN WINS TONIGHT"},
		{"line": "Tarp's been dripping on me all night. You lot finish your drinks, then that's me done.", "caption": "DEFEATED BY THE DRIP"}],
	"snow": [{"line": "Snow's getting deep out there. You finish up, and I'll close up after you so we all get home.", "caption": "SNOWED OUT EARLY"}],
	"cold": [{"line": "My hands have gone stiff with this cold. Finish what you've got, but that's it for tonight.", "caption": "TOO COLD TO CARRY ON"}],
	"muggy": [{"line": "This heat's done me in. Finish your drinks, then I'm closing up.", "caption": "THE HEAT WINS"}],
	"any": [{"line": "My knees are telling me it's time. Finish your glasses, you're the last ones tonight.", "caption": "THE KNEES HAVE SPOKEN"},
		{"line": "I've a feeling tonight's done all it's going to. Finish up when you're ready, then I'm closing.", "caption": "A GUT FEELING"},
		{"line": "Early start tomorrow at the market. Finish up, you're the last ones in.", "caption": "MARKET CALLS AT DAWN"},
		{"line": "Family's calling me home tonight. Finish what you've got, then I'm off.", "caption": "FAMILY COMES FIRST"}],
}


## The game's reason for closing early tonight: {"line", "caption"}. weather: a weather kind
## (see NightRules.weather_kind). roll (0 to 1) picks one, the weather's own about half the time.
static func closing_reason(weather: String, roll: float) -> Dictionary:
	var drizzle := "rain" if weather == "drizzle" else weather
	var options: Array = CLOSING_REASONS["any"]
	if CLOSING_REASONS.has(drizzle) and roll < 0.5:
		options = CLOSING_REASONS[drizzle]
		roll *= 2.0
	elif CLOSING_REASONS.has(drizzle):
		roll = (roll - 0.5) * 2.0
	return options[clampi(floori(roll * options.size()), 0, options.size() - 1)].duplicate()


## Checks the AI's reason for closing early: what the owner says (like any line of theirs:
## see Talk.validate_line) and a short TV caption for it.
static func validate_closing(data: Variant, owner_name: String, title: String, names: Array, cat: Dictionary = {}) -> String:
	var problem := Talk.validate_line(data, owner_name, title, [], names, cat)
	if problem != "":
		return problem
	if not data.has("caption"):
		return "it didn't include \"caption\""
	var caption := Text.tidy_text(data["caption"]).to_upper()
	if caption.split(" ", false).size() < 2:
		return "the caption is too short: a few words for the TV"
	if caption.length() > MAX_CLOSING_CAPTION:
		return "the caption is too long (%d characters, at most %d)" % [caption.length(), MAX_CLOSING_CAPTION]
	if "[" in caption or "(" in caption or "{" in caption:
		return "the caption has brackets"
	var brand := Talk.real_brand(caption)
	if brand != "":
		return "the caption names a real brand (%s)" % brand
	for person in names:
		if str(person) == owner_name:
			continue  # (the owner's own name's fine: "MI-SOOK CALLS IT")
		for part in str(person).to_upper().split(" ", false):
			if part.length() > 2 and part in caption.split(" ", false):
				return "the caption names %s: it's about the owner's reason" % person
	data["caption"] = caption
	return ""


# --- The episode's title and the PD's cut (the edit suite) -----------------------------------

const TITLE_MOST := 40  # characters of a title's English
const TITLE_HANGUL_MOST := 12  # ...and of its Korean, if it has any
const TEASER_MOST := 120  # characters of a teaser the PD writes


## A title as shown: "짠한 밤 · A Bittersweet Night", or just the English.
static func title_text(title: Dictionary) -> String:
	var english := str(title.get("english", ""))
	var hangul := str(title.get("hangul", ""))
	return ("%s · %s" % [hangul, english]) if hangul != "" else english


## What's wrong with a title's Korean: "" if every word is one the game knows (Hangul.TITLE_WORDS,
## maybe with a particle on the end: 추억의 밤), or a name of someone who was there (their Hangul,
## or their given name in it: 민지와 지호); otherwise the first word that isn't. The local model
## sometimes writes Hangul that isn't Korean (할로하세실, 20 Nov), which nothing else would catch.
static func korean_title_problem(hangul: String, facts: Dictionary) -> String:
	var names: Array = []
	for person in facts.get("people", []):
		var full := str(person.get("hangul", ""))
		if full.length() >= 2:
			names.append(full)
			if full.length() == 3:
				names.append(full.substr(1))  # (the given name: 박민지 → 민지)
	for word in hangul.split(" ", false):
		var bare := word.strip_edges()
		while bare != "" and "!?…~.,·".contains(bare[-1]):
			bare = bare.left(-1)
		if bare == "" or _title_word(bare, names):
			continue
		var stem_known := false
		for ending in Hangul.TITLE_ENDINGS:
			if bare.length() > ending.length() and bare.ends_with(ending) and _title_word(bare.left(-ending.length()), names):
				stem_known = true
				break
		if not stem_known:
			return bare
	return ""


static func _title_word(word: String, names: Array) -> bool:
	return Hangul.TITLE_WORDS.has(word) or names.has(word)


## Whether text is Hangul (and spaces and a little punctuation) only.
static func _all_hangul(text: String) -> bool:
	for k in text.length():
		var c := text.unicode_at(k)
		if not ((c >= 0xAC00 and c <= 0xD7A3) or (c >= 0x3131 and c <= 0x318E) or " !?…~.".contains(text[k])):
			return false
	return text.strip_edges() != ""


## The AI's three titles for an episode, checked (and tidied in place): {"titles": [{"hangul"
## (may be ""), "english"}]}. Like a K-drama's episode titles: short, a little dramatic, about
## these people; Korean is welcome, with the English its meaning (its hover on screen).
static func validate_titles(data: Variant, facts: Dictionary) -> String:
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("titles")) != TYPE_ARRAY:
		return "it didn't include \"titles\""
	var names: Array = [str(facts.get("owner", "")), str(facts.get("cat", ""))]
	for person in facts.get("people", []):
		names.append(str(person.get("name", "")))
	names.append_array(facts.get("missing", []) + facts.get("not_here", []))
	var kept: Array = []
	for title in data["titles"]:
		if typeof(title) != TYPE_DICTIONARY:
			return "each title should be {\"hangul\", \"english\"}"
		var english := short_title(Text.unquote(Text.tidy_text(str(title.get("english", "")))))
		var hangul := Text.unquote(Text.tidy_text(str(title.get("hangul", ""))))
		if english.length() < 3 or english.length() > TITLE_MOST:
			return "a title's English should be a few words, %d characters at most (\"%s\")" % [TITLE_MOST, english]
		if hangul != "" and (not _all_hangul(hangul) or hangul.length() > TITLE_HANGUL_MOST):
			return "a title's \"hangul\" should be Korean only, %d characters at most, or \"\" (\"%s\")" % [TITLE_HANGUL_MOST, hangul]
		if hangul != "" and korean_title_problem(hangul, facts) != "":
			# (not Korean the game knows: the English title's still good, so it goes out
			# English only, and the Korean's noted for the logs and stats)
			if not data.has("dropped_hangul"):
				data["dropped_hangul"] = []
			data["dropped_hangul"].append(hangul)
			hangul = ""
		var problem := _typed_problem(english)
		if problem != "":
			return "a title %s (\"%s\")" % [problem, english]
		if not Talk.romanised_korean(english, names).is_empty():
			return "a title has romanised Korean in its English (\"%s\"): put Korean in \"hangul\", in Hangul" % english
		var stranger := unknown_name(english, names)
		if stranger != "":
			return "a title names %s, who wasn't there" % stranger
		if not kept.any(func(t): return str(t["english"]).to_lower() == english.to_lower()):
			kept.append({"hangul": hangul, "english": english})
	if kept.size() < 3:
		return "it needs three different titles"
	data["titles"] = kept.slice(0, 3)
	return ""


## What's wrong with words that'll be on screen as the show's (a title, a teaser): "" if
## nothing. Real brands, the hard limits, and teasing that crosses the line.
static func _typed_problem(text: String) -> String:
	if Talk.real_brand(text) != "":
		return "names a real brand"
	if Text.find_phrase(text, Plants.hard_limits()) != "":
		return "isn't something the show can put on air"
	if Talk.crosses_line(text) != "":
		return "is about looks, bodies or something crude"
	return ""


## Titles from the episode's facts, when the AI can't (offline, or it gave up): three, the
## Korean ones with their English as their meaning.
static func stitched_titles(facts: Dictionary) -> Array:
	var made: Array = []
	var cliff: Dictionary = facts.get("cliffhanger", {})
	if bool(cliff.get("answered", false)) and str(cliff.get("kind", "")) == "comes_back" and not cliff.get("who", []).is_empty():
		made.append({"hangul": "", "english": "The Night %s Came Back" % Names.given_name(str(cliff["who"][0]))})
	for moment in facts.get("moments", []):
		var caption := str(moment.get("caption", ""))
		if caption.length() >= 3 and caption.length() <= TITLE_MOST:
			made.append({"hangul": "", "english": caption.capitalize() if caption == caption.to_upper() else caption})
			break
	if not facts.get("new_regulars", []).is_empty():
		made.append({"hangul": "단골 탄생?!", "english": "A Regular Is Born?!"})
	if not facts.get("cat_thefts", []).is_empty() and str(facts.get("cat", "")) != "":
		made.append({"hangul": "", "english": "%s Strikes Again" % facts["cat"]})
	if not facts.get("missing", []).is_empty():
		made.append({"hangul": "", "english": "The Empty Stool"})
	var weather := str(facts.get("weather", "")).to_lower()
	if weather.contains("snow"):
		made.append({"hangul": "눈 오는 밤", "english": "A Snowy Night"})
	elif weather.contains("rain") or weather.contains("drizzle"):
		made.append({"hangul": "비 오는 밤", "english": "A Rainy Night"})
	var moods: Array = facts.get("moments", []).map(func(m): return str(m.get("mood", "")))
	if moods.has("sad"):
		made.append({"hangul": "짠하다…", "english": "Heart-Rending"})
	if moods.has("warm") or moods.has("sweet"):
		made.append({"hangul": "훈훈", "english": "Heart-Warming"})
	for spare in [{"hangul": "", "english": "One More Bottle"}, {"hangul": "", "english": "Under the Tarp"}, {"hangul": "", "english": "Till the Last Bus"}]:
		made.append(spare)
	var titles: Array = []
	for title in made:
		if titles.size() < 3 and not titles.any(func(t): return str(t["english"]) == str(title["english"])):
			titles.append(title)
	return titles


## The cliffhangers last night can set up, for the PD to choose from: at most three, each
## {"kind", "who", "teaser"}, all kinds the next night can answer (so they nudge who comes in).
static func cliffhanger_options(facts: Dictionary) -> Array:
	var options: Array = []
	for name in facts.get("missing", []):
		options.append({"kind": "stays_away", "who": [str(name)], "teaser": "Will %s stay away again?" % Names.given_name(str(name))})
	for name in facts.get("new_regulars", []):
		options.append({"kind": "comes_back", "who": [str(name)], "teaser": "Will %s be back?" % Names.given_name(str(name))})
	for moment in facts.get("moments", []):
		var who := str(moment.get("who", ""))
		if who != "" and who != str(facts.get("owner", "")):
			options.append({"kind": "comes_back", "who": [who], "teaser": "Will %s come back tonight?" % Names.given_name(who)})
	if not facts.get("cat_thefts", []).is_empty():
		options.append({"kind": "cat_strikes", "who": [], "teaser": "Will %s strike again?" % (str(facts.get("cat", "")) if str(facts.get("cat", "")) != "" else "the cat")})
	if str(facts.get("busiest", "")).contains("with 5"):
		options.append({"kind": "full_house", "who": [], "teaser": "Will every stool be taken again?"})
	var kept: Array = []
	for option in options:
		if kept.size() < 3 and not kept.any(func(k): return str(k["teaser"]) == str(option["teaser"])):
			kept.append(option)
	return kept


## A title or teaser the PD typed, checked like a write-in: {"text", "problem"} ("" if fine).
## A teaser gets its question mark.
static func check_typed(typed: String, most: int, teaser: bool) -> Dictionary:
	var text := Text.unquote(Text.tidy_text(typed)).replace("\n", " ").strip_edges()
	if text.length() < 3:
		return {"text": text, "problem": "Write a few words first."}
	if text.length() > most:
		return {"text": text, "problem": "Too long: %d characters at most." % most}
	var problem := _typed_problem(text)
	if problem != "":
		return {"text": text, "problem": "That %s: not on this show." % problem}
	if teaser and not text.ends_with("?"):
		text = text.rstrip(".!") + "?"
	return {"text": text, "problem": ""}


## "Previously on…" with the PD's cut in it: their title, and the cliffhanger they chose (its
## kind and who, so it nudges who comes in) or wrote ("other": it nudges nobody). cut: {"title",
## "cliffhanger"}, either left out for the writers'.
static func apply_cut(recap: Dictionary, cut: Dictionary) -> Dictionary:
	var out := recap.duplicate(true)
	if cut.has("title"):
		out["title"] = cut["title"]
	if cut.has("cliffhanger"):
		var cliff: Dictionary = cut["cliffhanger"]
		out["teaser"] = str(cliff["teaser"])
		out["cliffhanger"] = {"kind": str(cliff.get("kind", "other")), "who": cliff.get("who", []).duplicate()}
	return out


# --- The PD's "Previously on…" scenes (the edit suite) -------------------------------------

const MAX_SCENES := 3  # "Previously on…" is three things
## The table games, by name (Talk.TABLE_GAMES), for the scenes.
const GAME_NAMES := {"spoon_mic": "the spoon-mic singalong", "apartment": "the apartment game", "titanic": "the Titanic",
	"nunchi": "the nunchi game", "369": "3-6-9", "love_shot": "a love shot"}


## Everything last night's "Previously on…" could be made of, for the PD to tick, in the order
## it happened: the lines they pinned, the big moments, what happened (a new regular, the cat,
## the cards they played), the customers' posts (when they happened), then the viewers'
## comments (at 3am) and a regular who didn't come, at the end. Each {"kind" ("pin", "moment",
## "happened", "post", "comment"), "at" (game minutes, or -1), "text" (as shown), "who", "quote"
## (a pin's {"speaker", "text"}), "caption" and "mood" (a big moment's), "post" or "comment"
## (post_scene, comment_scene)}. posts, viewers: the entry's "socials" and "viewers".
static func scene_options(facts: Dictionary, posts: Array = [], viewers: Dictionary = {}) -> Array:
	var scenes: Array = []
	for said in facts.get("pinned", []):
		scenes.append({"kind": "pin", "at": int(said.get("at", -1)), "text": "%s: «%s»" % [said.get("speaker", ""), said.get("text", "")],
			"who": [str(said.get("speaker", ""))], "quote": {"speaker": str(said.get("speaker", "")), "text": str(said.get("text", ""))}})
	for moment in facts.get("moments", []):
		scenes.append({"kind": "moment", "at": int(moment.get("at", -1)), "text": "%s: %s (%s)%s" % [moment.get("who", ""), moment.get("caption", ""), moment.get("mood", ""),
			(", \"%s\"" % moment["said"]) if str(moment.get("said", "")) != "" else ""], "who": [str(moment.get("who", ""))], "caption": str(moment.get("caption", "")),
			"mood": str(moment.get("mood", ""))})
	for happened in facts.get("happenings", []):
		scenes.append({"kind": "happened", "at": int(happened.get("at", -1)), "text": str(happened.get("text", "")), "who": happened.get("who", []).duplicate()})
	for post in posts:
		if post is Dictionary:
			scenes.append(post_scene(post))
	var timed := scenes.filter(func(s): return int(s["at"]) >= 0)
	timed.sort_custom(func(a, b): return int(a["at"]) < int(b["at"]))
	var untimed := scenes.filter(func(s): return int(s["at"]) < 0)
	for comment in viewers.get("comments", []):
		if comment is Dictionary:
			untimed.append(comment_scene(viewers, comment, str(facts.get("closing", "3am"))))
	for name in facts.get("missing", []):
		untimed.append({"kind": "happened", "at": -1, "text": "%s, a regular, didn't come in." % name, "who": [str(name)]})
	return timed + untimed


## A scene's line for the recap prompt: what happened, with who said what.
static func scene_text(scene: Dictionary) -> String:
	match str(scene.get("kind", "")):
		"pin":
			return "%s said: \"%s\"" % [scene["quote"]["speaker"], scene["quote"]["text"]]
		"moment":
			return str(scene["text"])
	return str(scene.get("text", ""))


## Whether a beat kept to its scene: it names someone in it, or has a telling word of its line.
static func beat_keeps_to(beat: String, scene: Dictionary) -> bool:
	var said := beat.to_lower()
	for person in scene.get("who", []):
		if str(person) != "" and (said.contains(Names.given_name(str(person)).to_lower()) or said.contains(str(person).to_lower())):
			return true
	var words := Text.words(str(scene.get("quote", {}).get("text", scene.get("caption", scene.get("post", scene.get("comment", {})).get("text", scene.get("text", ""))))))
	for word in words:
		if word.length() >= 4 and not COMMON_WORDS.has(word) and said.contains(word):
			return true
	if ONLINE_KINDS.has(str(scene.get("kind", ""))):  # (cutting to the internet: "the internet had opinions…")
		for word in Text.words(said):
			if ONLINE_WORDS.has(word):
				return true
	return false


## The recap's beats against the PD's scenes: "" if one each, in order, each keeping to its
## scene; otherwise what's wrong (for the recap check).
static func scenes_problem(beats: Array, scenes: Array) -> String:
	if beats.size() != scenes.size():
		return "the PD chose %d scene%s: write one beat for each, in order" % [scenes.size(), "" if scenes.size() == 1 else "s"]
	for k in scenes.size():
		if not beat_keeps_to(str(beats[k]), scenes[k]):
			return "beat %d should be the PD's scene %d (%s)" % [k + 1, k + 1, scene_text(scenes[k]).left(80)]
	return ""


## The recap's beats from the PD's scenes, by the game (offline, or the writers couldn't): one
## plain beat each.
static func scene_beats(scenes: Array) -> Array:
	var beats: Array = []
	for scene in scenes:
		match str(scene.get("kind", "")):
			"pin":
				beats.append(("%s says it: \"%s\"" % [Names.given_name(str(scene["quote"]["speaker"])), scene["quote"]["text"]]).left(MAX_RECAP_BEAT))
			"moment":
				beats.append(("%s: %s" % [Names.given_name(str(scene["who"][0])), str(scene["caption"]).capitalize()]).left(MAX_RECAP_BEAT))
			"post", "comment":
				beats.append(online_beat(scene))
			_:
				beats.append(str(scene.get("text", "")).left(MAX_RECAP_BEAT))
	return beats


## How many beats kept to their scenes ("2/3"), for the stats.
static func scenes_kept(beats: Array, scenes: Array) -> String:
	var kept := 0
	for k in mini(beats.size(), scenes.size()):
		if beat_keeps_to(str(beats[k]), scenes[k]):
			kept += 1
	return "%d/%d" % [kept, scenes.size()]


# --- The internet's say: posts and comments in "Previously on…" ----------------------------

const ONLINE_KINDS := ["post", "comment"]
const ONLINE_CHANCE := 0.6  # the writers' cut ends on what went online, this often (when anything did)
## Words a beat can cut to the internet with ("the internet had opinions…"), as well as a name
## or a word of the post or comment.
const ONLINE_WORDS := ["internet", "online", "posted", "post", "posts", "netizen", "netizens", "comment", "comments", "viewers",
	"chat", "dalbam", "feed", "hashtag", "hashtags", "selfie"]
## What a post shows, in its scene's words.
const SHOT_WORDS := {"selfie": "a selfie", "food": "a food pic", "cat": "a photo of the cat", "text": "words alone"}


## A customer's post (Socials.pick's, as the entry keeps it) as a scene: "minji_eats on 달밤
## Dalbam (a selfie): «…» #tentcat". Its time is when what it's about happened.
static func post_scene(post: Dictionary) -> Dictionary:
	var tags := " ".join(PackedStringArray(post.get("tags", [])))
	return {"kind": "post", "at": int(post.get("at", -1)), "who": [str(post.get("poster", ""))], "mood": str(post.get("mood", "calm")),
		"text": "%s on %s %s (%s): «%s»%s" % [post.get("handle", ""), Socials.APP, Socials.APP_ENGLISH, SHOT_WORDS.get(str(post.get("shot", "text")), "a post"),
			post.get("text", ""), (" " + tags) if tags != "" else ""], "post": post.duplicate(true)}


## A viewer's comment (Viewers.pick's) as a scene, at closing: "night_owl in the 실시간 채팅 live
## chat (♥ 12): «…»". board: where it was (the entry's "viewers"), kept without its comments;
## when: that night's closing time, in words (the facts' "closing").
static func comment_scene(board: Dictionary, comment: Dictionary, when: String = "3am") -> Dictionary:
	var data := Viewers.place_of(str(board.get("rung", "")))
	var where := {"rung": str(board.get("rung", "")), "place": str(board.get("place", "")), "crowd": str(board.get("crowd", "")), "figure": str(board.get("figure", ""))}
	return {"kind": "comment", "at": -1, "when": when, "who": [str(comment["who"])] if str(comment.get("who", "")) != "" else [],
		"text": "%s in the %s %s (%s): «%s»" % [comment.get("viewer", ""), data["hangul"], data["english"], Viewers.likes_text(board, comment), comment.get("text", "")],
		"comment": comment.duplicate(true), "board": where}


## Where a comment scene's comment was, with just it on the board (to show it on its own).
static func board_of(scene: Dictionary) -> Dictionary:
	var board: Dictionary = scene.get("board", {}).duplicate(true)
	board["comments"] = [scene.get("comment", {}).duplicate(true)]
	return board


## What the writers' "Previously on…" cuts to at its end, from last night's diary entry: one of
## its posts or viewers' comments (pick: which, as an index), or {} (nothing went online, the
## roll's over ONLINE_CHANCE, or the PD pinned three lines: the beats are those).
static func online_pick(entry: Dictionary, roll: float, pick: int) -> Dictionary:
	if roll >= ONLINE_CHANCE or cut_pins(entry.get("facts", {})).size() >= MAX_SCENES:
		return {}
	var all: Array = []
	for post in entry.get("socials", []):
		if post is Dictionary:
			all.append(post_scene(post))
	var board: Dictionary = entry.get("viewers", {})
	for comment in board.get("comments", []):
		if comment is Dictionary:
			all.append(comment_scene(board, comment))
	return {} if all.is_empty() else all[absi(pick) % all.size()]


## The game's own beat cutting to a post or comment.
static func online_beat(scene: Dictionary) -> String:
	if str(scene.get("kind", "")) == "post" and not scene.get("who", []).is_empty():
		return "And then %s posted it for the internet to see…" % Names.given_name(str(scene["who"][0]))
	return "And the internet had opinions…"


## The recap's beats, each with what it cuts to online (the scene, or {}): for the recap screen's
## cards. scenes: the PD's (theirs that are posts or comments); none: the writers', whose last
## beat is online's, if there is one.
static func online_beats(beats: Array, scenes: Array, online: Dictionary) -> Array:
	var out: Array = []
	for k in beats.size():
		if not scenes.is_empty():
			var scene: Dictionary = scenes[k] if k < scenes.size() else {}
			out.append(scene if ONLINE_KINDS.has(str(scene.get("kind", ""))) else {})
		else:
			out.append(online if k == beats.size() - 1 and not online.is_empty() else {})
	return out


## The scenes' kinds that went online, for the stats: "post 1, comment 1", or "".
static func online_counts(scenes: Array) -> String:
	var counts := {}
	for scene in scenes:
		var kind := str(scene.get("kind", ""))
		if ONLINE_KINDS.has(kind):
			counts[kind] = int(counts.get(kind, 0)) + 1
	return ", ".join(PackedStringArray(counts.keys().map(func(k): return "%s %d" % [k, counts[k]])))
