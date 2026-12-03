extends RefCounted
## Korean words in an English line, said the way an American who knows them would, for the AI
## voices (sound/spoken.gd). Kokoro, the voice model, reads English through espeak's guesses,
## which mangle Korean ("jjigae" comes out "jay-jiggy"), so a line goes to it in pieces: the
## English as it is, and each Korean word as its sounds (IPA, in espeak's American set, which
## Kokoro's voices know). Which words are Korean: the ones the game knows (the glossary, the terms
## of address, the dishes) and the given names it's told; how they sound: from their spelling, as
## the Revised Romanization the AI writes is spelt as it's said (a syllable is an onset, a vowel
## and an ending), with OVERRIDES for the looser spellings. Tried first as tools/korean_sounds.py
## (the voices' trial, 3 Dec); the user: "much better, not good, enough to start".
## (Part of the game's rules: pure functions and the tables they use, with any dice rolls
## passed in, so they can be tested on their own. See ARCHITECTURE.md.)

const Glossary = preload("res://scripts/rules/glossary.gd")
const Address = preload("res://scripts/rules/address.gd")
const Catalogue = preload("res://scripts/rules/catalogue.gd")

## A syllable's start, longest first (so "kk" before "k").
const ONSETS := [["ssh", "ʃ"], ["kk", "k"], ["tt", "t"], ["pp", "p"], ["ss", "s"], ["jj", "dʒ"], ["zz", "dʒ"], ["ch", "tʃ"], ["sh", "ʃ"],
	["g", "ɡ"], ["k", "k"], ["n", "n"], ["d", "d"], ["t", "t"], ["r", "ɾ"], ["l", "l"], ["m", "m"], ["b", "b"], ["p", "p"],
	["s", "s"], ["j", "dʒ"], ["h", "h"], ["", ""]]
## Its vowel, longest first; American vowels near the Korean ("eo" the u in "sun").
const VOWELS := [["yeo", "jʌ"], ["yae", "jɛ"], ["wae", "wɛ"], ["ya", "jɑː"], ["ye", "jɛ"], ["yo", "joʊ"], ["yu", "juː"], ["wa", "wɑː"],
	["we", "wɛ"], ["wo", "wʌ"], ["wi", "wiː"], ["eo", "ʌ"], ["eu", "ʊ"], ["ae", "ɛ"], ["oe", "wɛ"], ["ui", "iː"],
	["ee", "iː"], ["oo", "uː"], ["ai", "aɪ"], ["a", "ɑː"], ["e", "ɛ"], ["i", "iː"], ["o", "oʊ"], ["u", "uː"]]
## Its ending, shortest first: a consonant starts the next syllable if it can (but see "ng").
const CODAS := [["", ""], ["k", "k"], ["n", "n"], ["t", "t"], ["l", "l"], ["m", "m"], ["p", "p"], ["ng", "ŋ"]]
## Looser spellings, said as Koreans say them.
const OVERRIDES := {
	"sunbae": "sˈʌnbɛ", "sunbaenim": "sˈʌnbɛniːm", "hoobae": "hˈuːbɛ", "gunbae": "ɡˈʌnbɛ", "kunbae": "kˈʌnbɛ",
	"ajusshi": "ˈɑːdʒuːʃiː", "ajussi": "ˈɑːdʒuːʃiː", "ahjussi": "ˈɑːdʒuːʃiː", "umma": "ˈʌmmɑː", "unni": "ˈʌnniː",
	"hyung": "hjˈʌŋ", "mweo": "mwˈʌ", "mwoh": "mwˈʌ", "aygo": "ˈaɪɡoʊ",
}
## Words the game knows that are English (said the Korean way, but English): left to espeak.
const ENGLISH := ["one-shot", "love shot", "loveshot", "fighting", "hwaiting", "service", "skinship", "cheese", "ing", "beer"]
const STRESS := "ˈ"

static var _known: Dictionary = {}  # (words(): made once)


## A word's syllables, [onset, vowel, ending] each (ONSETS' and so on's spellings), or [] if it
## doesn't read as Korean. "ng" before a vowel ends its syllable (골뱅이 gol-baeng-i).
static func syllables(word: String) -> Array:
	var lower := word.to_lower()
	if lower == "":
		return []
	var found: Variant = _parse(lower, 0, {})
	return found if found is Array else []


static func _parse(word: String, at: int, memo: Dictionary) -> Variant:
	if at == word.length():
		return []
	if memo.has(at):
		return memo[at]
	var found: Variant = null
	for onset in ONSETS:
		if not _at(word, at, onset[0]):
			continue
		var v_at := at + str(onset[0]).length()
		for vowel in VOWELS:
			if not _at(word, v_at, vowel[0]):
				continue
			var c_at := v_at + str(vowel[0]).length()
			var codas := CODAS.duplicate()
			if _at(word, c_at, "ng") and c_at + 2 < word.length() and "aeiouwy".contains(word[c_at + 2]):
				codas.push_front(["ng", "ŋ"])
			for coda in codas:
				if not _at(word, c_at, coda[0]):
					continue
				var rest: Variant = _parse(word, c_at + str(coda[0]).length(), memo)
				if rest is Array:
					found = [[onset[0], vowel[0], coda[0]]] + rest
					break
			if found != null:
				break
		if found != null:
			break
	memo[at] = found
	return found


static func _at(word: String, at: int, piece: String) -> bool:
	return piece == "" or (at + piece.length() <= word.length() and word.substr(at, piece.length()) == piece)


## A Korean word's sounds (its parts, if hyphenated, run together), stressed on the first
## syllable; "" if it doesn't read as Korean.
static func sounds(word: String) -> String:
	var lower := word.to_lower()
	if OVERRIDES.has(lower):
		return OVERRIDES[lower]
	var out := ""
	var first := true
	for part in lower.split("-", false):
		var found := syllables(part)
		if found.is_empty():
			return ""
		for i in found.size():
			var onset: String = found[i][0]
			var said := _sound(ONSETS, onset)
			if onset == "r" and i == 0:
				said = "ɹ" if first else "ɾ"  # (an American r to start a word: "ramyeon")
			elif onset == "r" and found[i - 1][2] == "l":
				said = "l"
			var ending := _sound(CODAS, found[i][2])
			if ending in ["k", "t", "p"] and i + 1 < found.size() and found[i + 1][0] in ["n", "m"]:
				ending = {"k": "ŋ", "t": "n", "p": "m"}[ending]  # (nasal before n and m: 국물 gungmul)
			out += said + (STRESS if first and i == 0 else "") + _sound(VOWELS, found[i][1]) + ending
		first = false
	return out


static func _sound(table: Array, spelling: String) -> String:
	for each in table:
		if each[0] == spelling:
			return each[1]
	return ""


## Every Korean word the game knows (lower case, as a set): the glossary's spellings, the terms of
## address', the dishes' names and other spellings (each word of a phrase, each part of a
## hyphenated name: "jjigae" alone too), but the English ones.
static func words() -> Dictionary:
	if not _known.is_empty():
		return _known
	var spellings: Array = []
	for entry in Glossary.WORDS.values() + Address.TERMS.values():
		spellings += Array(entry.get("spellings", []))
	for others in Glossary.MENU_SPELLINGS.values():
		spellings += Array(others)
	for item in Catalogue.all():
		spellings.append(str(item.get("name", "")))
	for spelling in spellings:
		_add(_known, str(spelling))
	return _known


static func _add(into: Dictionary, spelling: String) -> void:
	var lower := spelling.to_lower()
	if lower == "" or lower in ENGLISH:
		return
	for part in [lower] + Array(lower.replace(" ", "-").split("-", false)):
		if part != "" and not part in ENGLISH and sounds(part) != "":
			into[part] = true


## A hyphenated word that's Korean though not known itself: every part reads as Korean and one
## is known ("Jeong-hee-ne": a name and "ne", hers).
static func _korean_compound(lower: String, korean: Dictionary) -> bool:
	if not lower.contains("-"):
		return false
	var parts := lower.split("-", false)
	return parts.size() > 1 and Array(parts).all(func(p): return sounds(p) != "") and Array(parts).any(func(p): return korean.has(p))


## A line in pieces for the voice: ["en", text] for espeak, ["ko", sounds] for a Korean word (a
## possessive's s kept: "anju's"). known: words(); names: the people's names in the line's company
## ("Kim Jeong-hee": the given name's Korean, the family name, Kim or Lee or Park, left to espeak,
## as English speakers say them).
static func pieces(text: String, known: Dictionary, names: Array = []) -> Array:
	var korean := known.duplicate()
	for name in names:
		var parts := str(name).split(" ", false)
		for k in range(1, parts.size()):
			_add(korean, parts[k])
	var out: Array = []
	var at := 0
	var regex := RegEx.create_from_string("[A-Za-z]+(?:-[A-Za-z]+)*(?:['\\x{2019}]s)?")
	for found in regex.search_all(text):
		var word := found.get_string()
		var possessive := word.length() > 2 and word.substr(word.length() - 2, 1) in ["'", "’"] and word.ends_with("s")
		var bare := word.substr(0, word.length() - 2) if possessive else word
		var lower := bare.to_lower()
		if not (korean.has(lower) or OVERRIDES.has(lower) or _korean_compound(lower, korean)):
			continue
		var said := sounds(bare)
		if said == "":
			continue
		if possessive:
			said += "s" if said.right(1) in ["k", "t", "p"] else "z"
		if found.get_start() > at:
			out.append(["en", text.substr(at, found.get_start() - at)])
		out.append(["ko", said])
		at = found.get_end()
	if at < text.length():
		out.append(["en", text.substr(at)])
	return out
