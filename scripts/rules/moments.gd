extends RefCounted
## Regulars who remember: each regular's memory book of moments, things from past nights worth
## bringing back (her sister's wedding speech, the row with Ji-ho, the night the owner fed her
## for nothing), kept for a season, and the few that fit tonight picked for their prompts, so a
## line can call back to them (a callback, which a reality show lives on).
##
## Keeping: the after-visit memory (and the pair memory at closing) asks the AI for up to three
## moments; each is checked against what was said (nothing made up), tagged by the game (the
## people in it, its own words, tonight's card and weather) and kept in the regular's book (and,
## with two regulars in it, in both books). At most BOOK; when it's full the one least worth
## keeping goes (small and old first).
##
## Picking (retrieval: finding the few worth bringing up): each moment scored for tonight: how big
## it was, plus how well it fits what's going on (its tags shared with tonight's, or with an
## embedding, how close its meaning is: see Stage B below), less a little for each night since,
## and nothing brought up in the last few nights. The best PICK go in.
##
## Embeddings (Stage B): an embedding model turns a text into a list of numbers (a vector), so
## that texts meaning similar things get similar numbers; how similar two are is their cosine
## similarity, from about 0 (unrelated) to 1 (the same meaning). A moment's vector is worked out
## once, when it's kept, and saved with it ("vector", packed); tonight's when someone sits down.
## Without vectors (offline, or Ollama has no embedding model) the tags do the picking.
## (Part of the game's rules: pure functions and the tables they use, with any dice rolls
## passed in, so they can be tested on their own. See ARCHITECTURE.md.)

const Text = preload("res://scripts/rules/text.gd")
const Memories = preload("res://scripts/rules/memories.gd")

## The kinds of moment, as the prompt asks for them.
const KINDS := {"news": "news about their life (something coming up, or that's happened)", "joke": "a joke or a laugh that landed",
	"row": "a row, a sore point or a falling-out", "confession": "something they confided or admitted",
	"kindness": "a kindness done or received", "food": "something about the food or drink they'll remember", "other": "anything else worth bringing back"}
const BOOK := 30  # moments kept per regular
const PER_VISIT := 3  # the most kept from one visit
const PICK := 3  # the most offered for tonight
const MOST_TEXT := 160  # a moment's words, at most
const RESTING := 3  # nights after being brought up that a moment rests
const AGE_COST := 0.08  # a moment's score, less this a night since
const TAG_FIT := 1.5  # ...plus this for each tag it shares with tonight
const MEANING_FIT := 10.0  # ...or this times how far its meaning's closer than unrelated (Stage B)
## Cosine similarity at or below this is no closer than chance, by the model the vectors are from
## (each model spreads its numbers differently; 3 Dec, the same sentences tried on this PC):
## embeddinggemma's unrelated pairs 0.06 to 0.31, related 0.30 to 0.56; nomic-embed-text's
## unrelated 0.43 to 0.59, related 0.48 to 0.76. A model not listed: UNRELATED.
const UNRELATED_BY_MODEL := {"embeddinggemma": 0.25, "nomic-embed-text": 0.5}
const UNRELATED := 0.5
const CALLBACK_WORDS := 1  # telling words a line must share with a moment to be a callback (see is_callback)
## ...and, with this model's vectors, how close in meaning the line must come to the moment too
## (by_meaning). Measured on the 3 Dec batch's 34 callbacks, read by hand: real ones 0.23 to 0.68
## (0.42 on average), wrong ones 0.10 to 0.66 (0.34); over 0.38 kept 10 of 15 real and 2 of 15
## wrong. A model not here goes by the word alone (its numbers spread differently: UNRELATED_BY_MODEL).
const CALLBACK_MEANING_BY_MODEL := {"embeddinggemma": 0.38}
## Two moments in one book this close in meaning are the same one, kept again in other words (or a
## callback's line kept as a moment of its own: "Do you remember last time? ..."): it refreshes
## the one kept instead (same_as). Measured on the saved books (3 Dec, 161 moments, 1,938 pairs,
## read by hand; the LLM as judge called nearly every pair the same): 0.84 and over, every pair
## the same; 0.80 to 0.83 mixed ("his breakup" and "his exam stress" 0.80).
const SAME_MOMENT_BY_MODEL := {"embeddinggemma": 0.84}
## ...and this close, the same story on another night (Min-jae's writing, ten times): only one
## of them offered on a night (pick), so the book's other stories get their turn.
const ALIKE_BY_MODEL := {"embeddinggemma": 0.75}
## Words said at the bar every night, which say nothing about a past one (with Text.ORDINARY_WORDS,
## and the names and menu the tent passes in).
const EVERY_NIGHT := ["ajumma", "ajusshi", "imo", "samchon", "sajangnim", "owner", "tent", "night", "nights", "tonight", "rain", "raining", "cold",
	"weather", "drink", "drinks", "drinking", "food", "order", "bowl", "glass", "bottle", "counter", "stool", "work", "home", "today", "yesterday",
	"week", "last", "remember", "said", "told", "talk", "talked", "laugh", "laughed", "nice", "great", "lovely", "feel", "feeling", "tired",
	"happy", "sorry", "friend", "friends", "everyone", "people", "something", "nothing", "thing", "things", "place", "come", "came", "coming",
	"went", "look", "looks", "looked", "says", "tell", "sounds", "better", "love", "loved", "hard", "long", "days", "eating", "drank", "worried",
	"person", "working", "trying", "mean", "guess", "kind", "getting", "thinking", "figure", "being", "made", "makes", "doing", "done", "first",
	"other", "pretty", "seems", "funny", "story", "whole", "while", "around", "over", "after", "before", "next", "year", "years", "best", "life"]  # (the last row from the 3 Dec check: "Who was that person?" isn't a callback)
const KEEP_AGE := 0.15  # which moment goes when the book's full: weight, less this a night since


## The moments from an after-visit (or pair) memory reply, checked: a list of
## {"text", "kind", "weight"} (weight 1 to 3), up to PER_VISIT, each backed by what was said
## tonight (said: lower case) and not an impression of tonight (Memories.is_not_a_fact). Anything
## else is dropped, never rejected: the rest of the memory still stands.
static func checked(data: Variant, said: String, not_facts: Array = []) -> Array:
	var out: Array = []
	if not (data is Array):
		return out
	for item in data:
		if not (item is Dictionary) or out.size() >= PER_VISIT:
			continue
		var text := Text.tidy_text(str(item.get("text", "")))
		if text.length() > MOST_TEXT:
			text = text.left(MOST_TEXT).strip_edges()
		if Memories.sticks(text, said) == "" or Memories.is_not_a_fact(text, not_facts):
			continue
		var kind := str(item.get("kind", "other")).to_lower()
		out.append({"text": text, "kind": kind if KINDS.has(kind) else "other", "weight": clampi(int(item.get("weight", 1)), 1, 3)})
	return out


## The words a text is tagged by: its real words (four letters or more, not ordinary ones), each
## as its first six letters, so "wedding" and "weddings" match. Sorted, no repeats.
static func tags_of(text: String) -> Array:
	var tags := {}
	for word in Text.words(text):
		if word.length() >= 4 and not Memories.SHORT_WORDS.has(word):
			tags[word.left(6)] = true
	var out := tags.keys()
	out.sort()
	return out


## Keeps a moment in a regular's book: {"text", "kind", "weight", "night", "who" (the regulars'
## ids in it), "tags" (its words, the people, and extra: tonight's card, the weather...), and
## "recalled" (the night it was last brought up, 0 never)}. A vector (Stage B), if given, as well,
## with the model it's from ("vector", "vector_model": another model's numbers don't compare).
## The same moment as one in the book (same_as) isn't kept twice: that one's refreshed (tonight's
## night, its people and tags added, the bigger weight; its words and its "recalled" kept), and
## marked "again" with tonight's night.
## When the book's over BOOK, the one least worth keeping goes. Returns the moment kept.
static func keep(regular: Dictionary, moment: Dictionary, night: int, who: Array, extra_tags: Array = [], vector: PackedFloat32Array = PackedFloat32Array(), vector_model: String = "") -> Dictionary:
	var book: Array = regular.get("moments", [])
	var tags := tags_of(str(moment["text"]))
	for tag in who + extra_tags:
		if str(tag) != "" and not tags.has(str(tag)):
			tags.append(str(tag))
	var same := same_as(book, vector, vector_model)
	if not same.is_empty():
		same["night"] = night
		same["weight"] = maxi(int(same.get("weight", 1)), int(moment.get("weight", 1)))
		for each in [["who", who], ["tags", tags]]:
			var into: Array = same.get(each[0], [])
			for item in each[1]:
				if not into.has(item):
					into.append(item)
			same[each[0]] = into
		same["again"] = night
		return same
	var kept := {"text": str(moment["text"]), "kind": str(moment.get("kind", "other")), "weight": int(moment.get("weight", 1)),
		"night": night, "who": who.duplicate(), "tags": tags, "recalled": 0}
	if not vector.is_empty():
		set_vector(kept, vector, vector_model)
	book.append(kept)
	while book.size() > BOOK:
		var least := 0
		for k in book.size():
			if keep_score(book[k], night) < keep_score(book[least], night):
				least = k
		book.remove_at(least)
	regular["moments"] = book
	return kept


## The moment in a book that's the same as one with this vector (SAME_MOMENT_BY_MODEL: the
## closest at or over the line), or {}: none, no vector, or no line for the model.
static func same_as(book: Array, vector: PackedFloat32Array, model: String) -> Dictionary:
	var line := float(SAME_MOMENT_BY_MODEL.get(model.trim_suffix(":latest"), -1.0))
	if vector.is_empty() or line < 0.0:
		return {}
	var best := {}
	var closest := line
	for moment in book:
		if str(moment.get("vector_model", "")) != model:
			continue
		var close := cosine(vector, unpack(str(moment.get("vector", ""))))
		if close >= closest:
			closest = close
			best = moment
	return best


## How much a moment's worth keeping: how big it was, less a little for each night since.
static func keep_score(moment: Dictionary, night: int) -> float:
	return float(moment.get("weight", 1)) - KEEP_AGE * float(night - int(moment.get("night", night)))


## Tonight's tags, from what's going on: who's here (ids: the regulars' ids, as they are), and
## things: their names, tonight's card, the weather, what they're ordering (words or phrases).
static func tonight_tags(ids: Array, things: Array) -> Array:
	var tags := {}
	for id in ids:
		if str(id) != "":
			tags[str(id)] = true
	for thing in things:
		for tag in tags_of(str(thing)):
			tags[tag] = true
	return tags.keys()


## How well a moment fits tonight: weight, plus TAG_FIT for each tag shared with tonight's (or,
## with its vector and tonight's, MEANING_FIT for how much closer in meaning than unrelated it is
## to the closest of tonight's things: tonight_queries), less AGE_COST a night since; -INF while
## it's resting (brought up in the last RESTING nights) or from tonight.
static func score(moment: Dictionary, tags: Array, night: int, tonight: Array = []) -> float:
	var recalled := int(moment.get("recalled", 0))
	if (recalled > 0 and night - recalled < RESTING) or int(moment.get("night", 0)) >= night:
		return -INF
	var fit := 0.0
	var vector := unpack(str(moment.get("vector", "")))
	var closest := -1.0
	for each in tonight:
		if (each as PackedFloat32Array).size() == vector.size() and not vector.is_empty():
			closest = maxf(closest, cosine(vector, each))
	if closest > -1.0:
		fit = MEANING_FIT * maxf(closest - unrelated_for(str(moment.get("vector_model", ""))), 0.0)
	else:
		for tag in moment.get("tags", []):
			if tags.has(tag):
				fit += TAG_FIT
	return float(moment.get("weight", 1)) + fit - AGE_COST * float(night - int(moment.get("night", night)))


## How close two of this model's vectors come by chance (UNRELATED_BY_MODEL; ":latest" ignored).
static func unrelated_for(model: String) -> float:
	return float(UNRELATED_BY_MODEL.get(model.trim_suffix(":latest"), UNRELATED))


## The moments worth bringing up tonight, best first: at most PICK (fewer if the book's thin, or
## most are resting).
## tonight: tonight's vectors (one for each of tonight_queries), or [] to go by the tags.
## By meaning, none as close as ALIKE_BY_MODEL to one picked before it (the same story on
## another night): those go in left_out, if given.
static func pick(regular: Dictionary, tags: Array, night: int, tonight: Array = [], most: int = PICK, left_out: Array = []) -> Array:
	var scored: Array = []
	for moment in regular.get("moments", []):
		var s := score(moment, tags, night, tonight)
		if s > -INF:
			scored.append([s, moment])
	scored.sort_custom(func(a, b): return a[0] > b[0])
	var picked: Array = []
	for pair in scored:
		if picked.size() >= most:
			break
		if not tonight.is_empty() and picked.any(func(p): return alike(p, pair[1])):
			left_out.append(pair[1])
			continue
		picked.append(pair[1])
	return picked


## Whether two moments are the same story (ALIKE_BY_MODEL), by their vectors from one model.
static func alike(a: Dictionary, b: Dictionary) -> bool:
	var model := str(a.get("vector_model", ""))
	var line := float(ALIKE_BY_MODEL.get(model.trim_suffix(":latest"), -1.0))
	if line < 0.0 or model != str(b.get("vector_model", "")) or str(a.get("vector", "")) == "" or str(b.get("vector", "")) == "":
		return false
	return cosine(unpack(str(a["vector"])), unpack(str(b["vector"]))) >= line


## Whether a line calls back to a moment: it shares CALLBACK_WORDS of the moment's telling words
## (its own real words, not ones said at the bar every night, EVERY_NIGHT and Text.ORDINARY_WORDS,
## nor the words in ignore: everyone's names, the menu). Two shared words were asked for at
## first, and missed the real ones ("How's your head after that exam?" for "his exam worries",
## 3 Dec); embeddings couldn't tell them either (nomic-embed-text put both about as close as an
## order for makgeolli).
static func is_callback(line: String, moment: Dictionary, ignore: Array = []) -> bool:
	var said := tags_of(line)
	var plain := {}
	for word in EVERY_NIGHT + Text.ORDINARY_WORDS + ignore:
		plain[str(word).to_lower().left(6)] = true
	var shared := 0
	for tag in tags_of(str(moment.get("text", ""))):
		if said.has(tag) and not plain.has(tag):
			shared += 1
	return shared >= CALLBACK_WORDS


## The first of the offered moments a line calls back to, or {} (ignore: as is_callback's). One
## already brought back tonight (night) isn't again: it stayed on the list, and every later line
## with its word counted, up to 4 times a night (3 Dec batch).
static func called_back(line: String, offered: Array, ignore: Array = [], night: int = -1) -> Dictionary:
	var found := callback_candidates(line, offered, ignore, night)
	return {} if found.is_empty() else found[0]


## Every offered moment a line shares a telling word with (is_callback), not brought back tonight
## already: the ones its meaning's then checked against (by_meaning).
static func callback_candidates(line: String, offered: Array, ignore: Array = [], night: int = -1) -> Array:
	return offered.filter(func(moment): return not (night >= 0 and int(moment.get("recalled", -1)) == night) and is_callback(line, moment, ignore))


## How close in meaning a callback must come with this model's vectors (CALLBACK_MEANING_BY_MODEL;
## ":latest" ignored), or -1.0 for a model that goes by the word alone.
static func callback_meaning(model: String) -> float:
	return float(CALLBACK_MEANING_BY_MODEL.get(model.trim_suffix(":latest"), -1.0))


## Which of the candidates (callback_candidates) the line really brings back, by meaning: the
## closest with a vector from this model, if it's over callback_meaning. A candidate with no
## vector from it (kept offline, or with another model) goes by its word, as does every one when
## there's no line vector (offline, no model) or the model has no line measured.
## {"moment" (or {}), "score" (the closest, -1.0 if none was checked), "by_meaning" (whether it was)}.
static func by_meaning(line_vector: PackedFloat32Array, candidates: Array, model: String) -> Dictionary:
	var line := callback_meaning(model)
	if candidates.is_empty() or line_vector.is_empty() or line < 0.0:
		return {"moment": {} if candidates.is_empty() else candidates[0], "score": -1.0, "by_meaning": false}
	var best := {}
	var best_score := -1.0
	var unchecked := {}
	for moment in candidates:
		var vector := unpack(str(moment.get("vector", "")))
		if str(moment.get("vector_model", "")) != model or vector.size() != line_vector.size():
			if unchecked.is_empty():
				unchecked = moment
			continue
		var close := cosine(line_vector, vector)
		if close > best_score:
			best_score = close
			best = moment
	if best_score >= line:
		return {"moment": best, "score": best_score, "by_meaning": true}
	return {"moment": unchecked, "score": best_score, "by_meaning": false}


## A moment brought up tonight: it rests for RESTING nights.
static func brought_back(moment: Dictionary, night: int) -> void:
	moment["recalled"] = night


## The offered moments, for a prompt: "night 4: Hee-seung's sister's wedding is in May..." as
## "(N nights ago) ...", oldest first.
static func prompt_lines(offered: Array, night: int) -> PackedStringArray:
	var sorted := offered.duplicate()
	sorted.sort_custom(func(a, b): return int(a["night"]) < int(b["night"]))
	var lines := PackedStringArray()
	for moment in sorted:
		var ago := night - int(moment["night"])
		lines.append("(%s) %s" % ["last time" if ago <= 1 else "%d nights ago" % ago, str(moment["text"])])
	return lines


# --- Embeddings (Stage B) ----------------------------------------------------------------------

## How alike two vectors are in direction: 1 the same meaning, about 0 unrelated (Ollama's are
## already unit length, but this doesn't count on it).
static func cosine(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	if a.size() != b.size() or a.is_empty():
		return 0.0
	var dot := 0.0
	var aa := 0.0
	var bb := 0.0
	for k in a.size():
		dot += a[k] * b[k]
		aa += a[k] * a[k]
		bb += b[k] * b[k]
	if aa <= 0.0 or bb <= 0.0:
		return 0.0
	return dot / sqrt(aa * bb)


## A moment's vector, from this model.
static func set_vector(moment: Dictionary, vector: PackedFloat32Array, model: String) -> void:
	moment["vector"] = pack(vector)
	moment["vector_model"] = model


## The moments in a book without a vector from this model (kept offline, before embeddings, or
## with another model): to be worked out before picking by meaning.
static func needing_vectors(regular: Dictionary, model: String) -> Array:
	return regular.get("moments", []).filter(func(m): return str(m.get("vector", "")) == "" or str(m.get("vector_model", "")) != model)


## A vector as text for the save (its numbers' bytes in base64: about 4 KB for 768).
static func pack(vector: PackedFloat32Array) -> String:
	return Marshalls.raw_to_base64(vector.to_byte_array())


static func unpack(text: String) -> PackedFloat32Array:
	if text == "":
		return PackedFloat32Array()
	return Marshalls.base64_to_raw(text).to_float32_array()


## Tonight, as the things a moment might be about, one line each, for their vectors: each
## other person here, each card played on them, the weather, what they're having. (One long line
## for all of it was tried: its meaning was a blur of everything, 3 Dec.)
static func tonight_queries(others: Array, weather: String, cards: Array, orders: String) -> Array:
	var lines: Array = []
	for other in others:
		lines.append("%s is here" % str(other))
	for card in cards:
		if str(card) != "":
			lines.append(str(card))
	for bit in [weather, ("having " + orders) if orders != "" else ""]:
		if str(bit) != "":
			lines.append(str(bit))
	return lines
