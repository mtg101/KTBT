extends RefCounted
## What's remembered after a visit: the AI's memory and verdict, checked; the things that stick
## about a person (and who knows them: the owner, if they said it to the owner; whoever was in
## the chat, if they said it there); lines checked against those (a widower doesn't mention his
## wife's nagging); and threads, something coming up they mentioned, for the owner to ask about
## next time. Who's who to whom (the memories of each other) is bonds.gd.
## (Part of the game's rules: pure functions and the tables they use, with any dice rolls
## passed in, so they can be tested on their own. See ARCHITECTURE.md.)

const Text = preload("res://scripts/rules/text.gd")


## The verdict on a visit, as the AI may put it -> the game's word for it.
const NIGHT_VERDICTS := {"loved it": "loved", "loved": "loved", "enjoyed it": "enjoyed", "enjoyed": "enjoyed",
	"it was fine": "fine", "fine": "fine", "didn't enjoy it": "didnt", "did not enjoy it": "didnt", "didnt": "didnt"}


const OWNER_FEELINGS := {"warmer": "warmer", "the same": "same", "about the same": "same", "same": "same", "cooler": "cooler"}


## The things that stick, as the prompt asks for them.
const STICKING := {"job": "their job or what they do", "family": "family (married, widowed, divorced or single; children, parents...)",
	"home": "where they live or come from", "pet": "a pet of their own at home (not the tent's cat)", "worry": "something in their life worrying them (not just tonight's mood)",
	"hope": "something in their life they're hoping for or working towards (not just tonight)",
	"other": "one other fact about their life that would stick (a hobby, a habit, something they own): not how they seemed tonight"}
## Words that make a "fact" an impression of tonight rather than something about their life
## (19 Nov: "seems friendly", "getting through the rest of the night"): dropped.
const NOT_FACTS := ["tonight", "seem", "chatting", "the rest of the night", "this evening", "other customers"]
## How each is put in a prompt or a hover ("job: nurse").
const FACT_LABELS := {"job": "job", "family": "family", "home": "from", "pet": "pet", "worry": "worried about", "hope": "hoping for", "other": "and"}


const MAX_MEMORY := 260


const SHORT_WORDS := ["that", "this", "with", "from", "they", "their", "have", "about", "just", "been", "were", "what", "when", "some", "into", "really", "very", "much", "only"]


## The after-visit memory. said: everything the customer themselves said tonight (lower
## case), which the things that stick must come from: one that isn't backed by it is dropped
## (left empty), not rejected, so a made-up "she has two kids" never sticks.
static func validate_memory(data: Variant, said: String, not_facts: Array = []) -> String:
	var problem := Text.check_fields(data, ["owner_remembers", "they_remember", "night", "towards_owner"])
	if problem != "":
		return problem
	var night := Text.tidy_text(data["night"]).to_lower()
	if not NIGHT_VERDICTS.has(night):
		return "\"night\" must be one of: loved it, enjoyed it, it was fine, didn't enjoy it"
	var feeling := Text.tidy_text(data["towards_owner"]).to_lower()
	if not OWNER_FEELINGS.has(feeling):
		return "\"towards_owner\" must be one of: warmer, the same, cooler"
	for key in ["owner_remembers", "they_remember"]:
		var text := Text.tidy_text(data[key])
		if text.length() > MAX_MEMORY:
			return "\"%s\" is too long: a sentence or two" % key
		data[key] = text
	data["night"] = NIGHT_VERDICTS[night]
	data["towards_owner"] = OWNER_FEELINGS[feeling]
	for key in STICKING:
		data[key] = sticks(str(data.get(key, "")), said)
		if is_not_a_fact(str(data[key]), not_facts):
			data[key] = ""
	for key in ["coming_up", "followed_up"]:  # (threads: also only from what they said)
		data[key] = sticks(str(data.get(key, "")), said)
		if is_not_a_fact(str(data[key]), not_facts):
			data[key] = ""
	return ""


## Whether a "fact" is really an impression of tonight, or about the show or the tent's cat
## (extra: words for this bar: the PD, its cat's name).
static func is_not_a_fact(text: String, extra: Array = []) -> bool:
	var t := " " + text.to_lower() + " "
	for word in NOT_FACTS + extra:
		if str(word) != "" and t.contains(" " + str(word)):  # (at the start of a word: "seem" is "seems", "seemed")
			return true
	return false


## Whether how it went says something new, not just the thing again ("exam looming" for "exam
## looming": 19 Nov): a word of its own that isn't in the thread.
static func says_how_it_went(outcome: String, thread: String) -> bool:
	var before := Text.words(thread)
	for word in Text.words(outcome):
		if word.length() >= 3 and not before.has(word) and not SHORT_WORDS.has(word):
			return true
	return false


## A thing that sticks, if what was said backs it up (one of its real words was said), or "".
static func sticks(fact: String, said: String) -> String:
	var text := Text.tidy_text(fact)
	if text == "" or text.to_lower() in ["none", "n/a", "unknown", "not mentioned", "nothing"]:
		return ""
	for word in Text.words(text):
		# (the start of a long word is enough: "pharmacist" is backed by "pharmacy")
		var stem := word if word.length() < 7 else word.substr(0, 6)
		if word.length() >= 4 and not SHORT_WORDS.has(word) and said.contains(stem):
			return text
	return ""


# --- Who calls whom what ---------------------------------------------------------------------
# The game decides which terms each pair may use, from what it knows (gender, who's older,
# owner or customer, and whether they're close), tells the AI, and rejects lines that break
# the rules: never "oppa" to someone younger, never "ajumma" to a young woman.


# --- The facts about a person, and who knows them ---------------------------------------------

## How many "other" facts are kept (the little things that make someone themselves, never wrong for
## being old: the user's choice, 3 Dec, as each new one pushed the last out): the newest in facts,
## the ones before it in "other_facts", newest first. Every other kind is one, as it is now.
const OTHER_KEPT := 3


## A fact learned: kept as {"text", "night", "known_by"} (who knows it: "owner", regulars' ids).
## The same fact heard again adds who's heard it: the same words, or the same fact in other words
## (same_fact_words, or same: the game found it the same by meaning, FACT_SAME_BY_MODEL), which
## takes the new words and is marked "reworded" with tonight's night. A new one replaces the old
## (3 Dec: a reworded fact did too, and who knew it started again from tonight's listeners: the
## owner "forgot" 114 things in the logs, 22 of them only reworded). True if it changed.
static func learn_fact(regular: Dictionary, key: String, text: String, night: int, known_by: Array, same: bool = false) -> bool:
	if text == "":
		return false
	var facts: Dictionary = regular.get("facts", {})
	var old: Variant = facts.get(key, null)
	if old is Dictionary and (str(old["text"]) == text or same or same_fact_words(str(old["text"]), text)):
		var heard: Array = old["known_by"]
		var grew := false
		for who in known_by:
			if not heard.has(who):
				heard.append(who)
				grew = true
		if str(old["text"]) != text:
			old["text"] = text
			old["night"] = night
			old["reworded"] = night
			return true
		return grew
	var heard_by := known_by.duplicate()
	if key == "other" and old is Dictionary:  # (the one before kept, OTHER_KEPT in all)
		var earlier: Array = regular.get("other_facts", [])
		for k in range(earlier.size() - 1, -1, -1):
			if str(earlier[k]["text"]) == text or same_fact_words(str(earlier[k]["text"]), text):  # (one of them again: back as the newest)
				for who in earlier[k]["known_by"]:
					if not heard_by.has(who):
						heard_by.append(who)
				earlier.remove_at(k)
		earlier.push_front(old)
		regular["other_facts"] = earlier.slice(0, OTHER_KEPT - 1)
	facts[key] = {"text": text, "night": night, "known_by": heard_by}
	regular["facts"] = facts
	return true


## Two wordings of one fact that are the same by meaning, with this model's vectors, at this or
## closer (same_fact_by_meaning). Measured on the logs' 755 facts replaced by another wording (3 Dec,
## read by hand): 0.80 and over the same fact ("passing exams", "getting through exams";
## "part-time delivery worker", "delivery guy"); under it, more and more a different one.
const FACT_SAME_BY_MODEL := {"embeddinggemma": 0.80}
## Words that turn a fact round ("married", "not married"; "a Seoul girl", "not a Seoul girl":
## 0.75 by meaning): one wording with one of these that the other hasn't is never the same.
const TURNED_ROUND := ["not", "no", "never", "ex", "former", "formerly", "used", "late", "isn't", "wasn't", "doesn't", "didn't", "don't", "anymore", "quit", "left"]
const FACT_FILLER := ["the", "a", "an", "and", "his", "her", "their", "is", "has", "in", "on", "of", "to", "with", "he", "she", "they", "he's", "she's", "they're", "been", "about", "who", "for", "at", "it", "that", "there", "lives", "was", "be"]


## A fact's telling words: lower case, without filler or a plural's s ("Passing exams" -> passing, exam).
static func fact_words(text: String) -> Dictionary:
	var out := {}
	var regex := RegEx.create_from_string("[a-z0-9']+")
	for found in regex.search_all(text.to_lower()):
		var word := found.get_string()
		if not FACT_FILLER.has(word):
			out[word.trim_suffix("s") if word.length() > 3 else word] = true
	return out


## Whether two wordings are one fact by their words: the same words ("data analyst", "Data
## Analyst"), or one's all in the other ("Busan", "Busan (hometown)"), unless what's extra turns
## it round (TURNED_ROUND).
static func same_fact_words(old: String, fresh: String) -> bool:
	var a := fact_words(old)
	var b := fact_words(fresh)
	if a.is_empty() or b.is_empty() or turned_round(old, fresh):
		return false
	return a.keys().all(func(w): return b.has(w)) or b.keys().all(func(w): return a.has(w))


## Whether one wording has a word turning it round (TURNED_ROUND) that the other hasn't.
static func turned_round(old: String, fresh: String) -> bool:
	var a := fact_words(old)
	var b := fact_words(fresh)
	return TURNED_ROUND.any(func(w): return a.has(w) != b.has(w))


## The meaning line for facts with this model's vectors (FACT_SAME_BY_MODEL; ":latest" ignored),
## or -1.0: none measured, the words alone.
static func fact_meaning(model: String) -> float:
	return float(FACT_SAME_BY_MODEL.get(model.trim_suffix(":latest"), -1.0))


## Whether two wordings are one fact by meaning: their vectors' closeness at the model's line or
## over, and not turned round.
static func same_fact_by_meaning(old: String, fresh: String, closeness: float, model: String) -> bool:
	var line := fact_meaning(model)
	return line >= 0.0 and closeness >= line and not turned_round(old, fresh)


## A fact's words (a fact from before who-knows-what is just its words).
static func fact_text(fact: Variant) -> String:
	return str(fact["text"]) if fact is Dictionary else str(fact)


## The facts about someone that who knows ({key: text}); "" for all of them (what they know
## about themselves). The "other" facts who knows go in one, newest first ("a karaoke fan; has a
## faint scruff of stubble").
static func facts_known_by(regular: Dictionary, who: String = "") -> Dictionary:
	var known := {}
	var facts: Dictionary = regular.get("facts", {})
	for key in facts:
		var fact: Variant = facts[key]
		if who == "" or not (fact is Dictionary) or fact["known_by"].has(who):
			known[key] = fact_text(fact)
	var others: Array = [known["other"]] if known.has("other") else []
	for fact in regular.get("other_facts", []):
		if who == "" or fact["known_by"].has(who):
			others.append(str(fact["text"]))
	if not others.is_empty():
		known["other"] = "; ".join(PackedStringArray(others))
	return known


## Who heard a fact said: everyone in each heard ({"text": what was said there, lower case,
## "by": [who heard it]}) where the fact's words were said.
static func who_heard(fact: String, heard: Array) -> Array:
	var who: Array = []
	for place in heard:
		if sticks(fact, str(place["text"])) != "":
			for person in place["by"]:
				if not who.has(person):
					who.append(person)
	return who


## A regular from before who-knows-what: their facts were all said to the owner. True if any.
static func upgrade_facts(regular: Dictionary) -> bool:
	var facts: Dictionary = regular.get("facts", {})
	var changed := false
	for key in facts:
		if not (facts[key] is Dictionary):
			facts[key] = {"text": str(facts[key]), "night": int(regular.get("last_night", 0)), "known_by": ["owner"]}
			changed = true
	return changed


# --- Lines that contradict what's known ------------------------------------------------------

const WIDOWED := ["widow", "late wife", "late husband", "wife died", "husband died", "wife passed", "husband passed", "lost his wife", "lost her husband", "lost my wife", "lost my husband"]
const DIVORCED := ["divorc", "ex-wife", "ex-husband", "separated"]
const SINGLE := ["never married", "not married", "unmarried", "single"]
const MARRIED := ["married", "wife", "husband"]
const NO_KIDS := ["no kids", "no children", "childless", "never had kids", "never had children"]
const KIDS := ["son", "daughter", "kids", "children", "grandchild", "grandson", "granddaughter"]
## Words that put a spouse in the past ("my wife used to say...": a widower remembering her).
## (Padded with spaces, as the line is: " late " isn't "later".)
const PAST := [" used to", " passed", " died", " miss ", " missed", " was ", " late ", " before ", " back when", " remember", " ex-", " ex ", " would have", " funeral", " grave"]


## Married, widowed, divorced or single, from what's known of someone's family ("" if it doesn't say).
static func family_state(family: String) -> String:
	var t := family.to_lower()
	for kind in [["widowed", WIDOWED], ["divorced", DIVORCED], ["single", SINGLE], ["married", MARRIED]]:
		if kind[1].any(func(w): return t.contains(w)):
			return kind[0]
	return ""


## Whether someone has children: "none", "some" or "" (it doesn't say).
static func kids_state(family: String) -> String:
	var t := family.to_lower()
	if NO_KIDS.any(func(w): return t.contains(w)):
		return "none"
	for word in Text.words(t):
		if KIDS.has(word) or KIDS.has(word.trim_suffix("s")) or word.begins_with("grandchild") or word.begins_with("grandson") or word.begins_with("granddaughter"):
			return "some"
	return ""


## Whether a line someone says about themselves contradicts what's known about their family:
## the problem, or "". who: their name; family: what's known ("" if nothing).
static func contradiction(line: String, who: String, family: String) -> String:
	if family == "":
		return ""
	var t := " " + line.to_lower() + " "
	var state := family_state(family)
	var spouse := ""
	for word in ["wife", "husband"]:
		if t.contains("my " + word + " ") or t.contains("my " + word + "'") or t.contains("my " + word + ",") or t.contains("my " + word + ".") or t.contains("my " + word + "?") or t.contains("my " + word + "!"):
			spouse = word
	if spouse != "" and ["widowed", "divorced", "single"].has(state) and not PAST.any(func(w): return t.contains(w)):
		return "%s is %s (as they've said before: \"%s\"), so the line can't talk about their %s as if they're at home now: keep to what they've said" % [who, state, family, spouse]
	var claims_single := [" i'm single", " i'm not married", " i never married", " never been married"].any(func(w): return t.contains(w))
	if claims_single and state == "married":
		return "%s is married (as they've said before: \"%s\"), so the line can't say they're single: keep to what they've said" % [who, family]
	var kids := kids_state(family)
	var claims_kids := false
	for word in ["son", "daughter", "kids", "children", "grandkids", "grandson", "granddaughter"]:
		if t.contains("my " + word + " ") or t.contains("my " + word + "'") or t.contains("my " + word + ",") or t.contains("my " + word + "."):
			claims_kids = true
	if claims_kids and kids == "none":
		return "%s has no children (as they've said before: \"%s\"), so the line can't mention theirs: keep to what they've said" % [who, family]
	var claims_none := [" i don't have kids", " i don't have children", " i have no kids", " i have no children", " no kids of my own"].any(func(w): return t.contains(w))
	if claims_none and kids == "some":
		return "%s has children (as they've said before: \"%s\"), so the line can't say they haven't: keep to what they've said" % [who, family]
	return ""


# --- Threads: something coming up, for next time ---------------------------------------------

const THREADS_KEPT := 4
const THREAD_STALE := 21  # nights: too long ago to ask about
const THREAD_ASKS := 2  # visits the owner's had it on their mind without hearing how it went


## What makes something a thread: an event that's coming up (an interview, a wedding, an exam,
## moving house) or a when (tomorrow, Monday, next week). Not something over, or still going on,
## or tonight's (19 Nov: "friend's stories to share", "heading home to think about her troubles",
## "daughter's exams are over", "still looking for a new job").
const THREAD_EVENTS := ["interview", "date", "wedding", "exam", "exams", "test", "trip", "moving", "move", "appointment", "check", "surgery", "operation",
	"hospital", "birthday", "audition", "deadline", "presentation", "match", "concert", "results", "funeral", "graduation", "holiday", "visit", "flight",
	"launch", "opening", "competition", "tournament", "recital", "hearing", "scan", "meeting", "party", "anniversary", "week", "off", "start", "starts", "starting", "leaving", "trial",
	# 3 Dec: the words turned down two of five in a real-AI batch, both real ("Visiting his family's
	# farm in Jeju", "TV show appearance"): word forms, not meaning (embeddings were weighed, and
	# can't tell "an interview tomorrow" from "had an interview this morning", which is a thread's
	# whole question), so the forms and kinds the AI uses for what's coming up.
	"visiting", "visits", "appearance", "show", "performance", "gig", "shift", "class", "reunion", "interviews", "meetings", "appointments", "auditions", "shoot", "festival", "ceremony"]
const THREAD_WHEN := ["tomorrow", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday", "weekend", "next", "soon", "month", "coming", "upcoming"]
const THREAD_NOT := ["over", "finished", "done", "still", "went", "ongoing", "tonight", "home", "already", "used", "cancelled", "had"]  # ("had", "cancelled": 3 Dec, kept from the logs, already past)


## Whether something's a thread worth asking about next time (see THREAD_EVENTS).
static func is_a_thread(text: String) -> bool:
	var said := Array(Text.words(text))
	if said.is_empty() or THREAD_NOT.any(func(w): return said.has(w)):
		return false
	return said.any(func(w): return THREAD_EVENTS.has(w) or THREAD_WHEN.has(w))


## Something coming up they mentioned (an interview, a date, moving house), for the owner to ask
## about next time. Only if it is one (is_a_thread).
static func add_thread(regular: Dictionary, text: String, night: int, heard_by: Array = ["owner"]) -> void:
	if text == "" or not is_a_thread(text):
		return
	var threads: Array = regular.get("threads", [])
	threads.append({"text": text, "night": night, "asked": 0, "open": true, "outcome": "", "heard_by": heard_by.duplicate()})
	regular["threads"] = threads.slice(-THREADS_KEPT)


## The latest thread still open that who heard about (the owner, or a regular's id), or {}.
static func open_thread(regular: Dictionary, who: String = "owner") -> Dictionary:
	for i in range(regular.get("threads", []).size() - 1, -1, -1):
		var thread: Dictionary = regular["threads"][i]
		if bool(thread["open"]) and thread.get("heard_by", ["owner"]).has(who):
			return thread
	return {}


## For the owner's line: what they mentioned last time, to ask about.
static func thread_note(thread: Dictionary, night: int) -> String:
	var ago := night - int(thread["night"])
	var when := "last night" if ago <= 1 else ("%d nights ago" % ago if ago < 7 else "a while ago")
	return "Last time they were in (%s), they mentioned %s. The owner remembers, and asks how it went (or is going)." % [when, Text.unquote(str(thread["text"]))]


## They said how it went: closed, with the outcome.
static func close_thread(thread: Dictionary, outcome: String, night: int) -> void:
	thread["open"] = false
	thread["outcome"] = outcome
	thread["closed_night"] = night


## Threads too old to ask about, or asked about too often without an answer, dropped. How many.
static func drop_stale(regular: Dictionary, night: int) -> int:
	var dropped := 0
	for thread in regular.get("threads", []):
		if bool(thread["open"]) and (night - int(thread["night"]) > THREAD_STALE or int(thread["asked"]) >= THREAD_ASKS):
			thread["open"] = false
			thread["dropped"] = true
			dropped += 1
	return dropped


# --- Two regulars remembering each other (at closing) ----------------------------------------

## What the closing call asks of two regulars who chatted tonight: for each, what they'll
## remember of the other, one thing the other said about their own life that would stick (and
## what kind), and anything coming up the other mentioned.
const PAIR_FIELDS := ["first_remembers", "second_remembers"]


## The closing memory of two regulars' chats, checked: each memory a sentence or two; each fact
## of a kind there is, said by that person (their own lines: first_said, second_said), and not an
## impression of tonight or about the show (not_facts); threads the same. A fact or thread that
## doesn't pass is dropped (left empty), not rejected.
static func validate_pair_memory(data: Variant, first_said: String, second_said: String, not_facts: Array = []) -> String:
	var problem := Text.check_fields(data, PAIR_FIELDS)
	if problem != "":
		return problem
	for key in PAIR_FIELDS:
		var text := Text.tidy_text(data[key])
		if text.length() > MAX_MEMORY:
			return "\"%s\" is too long: a sentence or two" % key
		data[key] = text
	for side in [["first", first_said], ["second", second_said]]:
		var kind := Text.tidy_text(data.get(side[0] + "_fact_kind", "")).to_lower()
		var fact := sticks(str(data.get(side[0] + "_fact", "")), side[1])
		if not STICKING.has(kind) or is_not_a_fact(fact, not_facts):
			fact = ""
		data[side[0] + "_fact_kind"] = kind if fact != "" else ""
		data[side[0] + "_fact"] = fact
		var coming := sticks(str(data.get(side[0] + "_coming_up", "")), side[1])
		data[side[0] + "_coming_up"] = "" if is_not_a_fact(coming, not_facts) else coming
	return ""
