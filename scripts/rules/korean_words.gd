extends RefCounted
## Korean words in an English line, in Hangul, for the AI voices (sound/spoken.gd): MOSS-TTS-Nano, the
## voice model, speaks Korean as well as English, so a line goes to it with its Korean words in Korean
## letters ("Gamsahamnida, that was delicious." as "감사합니다, that was delicious.") and says them as a
## Korean would. Which words: the ones the game knows with their Hangul (the glossary, the terms of
## address, the dishes and drinks, each part of a dish's name too) and the names of the people here.
## Longest first ("kimchi jjigae" one word, 김치찌개). Replaces the guessed sounds Kokoro needed (it
## spoke only English: the user, 4 Dec, "jarringly bad").
## (Part of the game's rules: pure functions and the tables they use, so they can be tested on their
## own. See ARCHITECTURE.md.)

const Glossary = preload("res://scripts/rules/glossary.gd")
const Address = preload("res://scripts/rules/address.gd")
const Catalogue = preload("res://scripts/rules/catalogue.gd")

## Spellings that are their entry's word with another ending, or another word (the glossary groups
## them for the hovers; a voice must say what was written).
const SPELLED := {
	"pojangmacha": "포장마차", "pocha": "포차", "aigoo-ya": "아이고야", "omona": "어머나", "eomeona": "어머나",
	"annyeong": "안녕", "annyeonghaseyo": "안녕하세요", "annyeonghasimnikka": "안녕하십니까",
	"gamsahaeyo": "감사해요", "gamsahabnida": "감사합니다", "kamsahabnida": "감사합니다",
	"gomawoyo": "고마워요", "gomapseumnida": "고맙습니다",
	"mianhaeyo": "미안해요", "mianhamnida": "미안합니다", "joesonghamnida": "죄송합니다", "joesonghabnida": "죄송합니다",
	"gwaenchanayo": "괜찮아요", "gwenchanayo": "괜찮아요", "kwenchanayo": "괜찮아요", "kenchanayo": "괜찮아요",
	"saranghaeyo": "사랑해요", "wasseoyo": "왔어요", "kyaa": "캬아", "kyaaa": "캬아아", "mwoya": "뭐야", "mwo-ya": "뭐야",
	"yeogiyo": "여기요", "sunbaenim": "선배님", "orabeoni": "오라버니", "ajumeoni": "아주머니",
	"mashita": "맛있다", "mashisseo": "맛있어",
}
## Spellings left to the voice's English: words the game knows that are English, or Konglish
## best said as written.
const ENGLISH := ["one-shot", "corn", "love shot", "loveshot", "fighting", "service", "skinship", "cheese", "beer", "sogaeting-ing", "ing"]
## A name's ending that makes it "hers" or "his family's" (Jeong-hee-ne Pocha: Jeong-hee's tent).
const NE := "네"

static var _known: Dictionary = {}  # (words(): made once)


## Every Korean word the game knows: {spelling (lower case, a hyphen or spaces as one space): Hangul}.
static func words() -> Dictionary:
	if not _known.is_empty():
		return _known
	for entry in Glossary.WORDS.values() + Address.TERMS.values():
		var hangul := _clean(str(entry.get("hangul", "")))
		for spelling in entry.get("spellings", []):
			_add(_known, str(spelling), str(SPELLED.get(str(spelling).to_lower(), hangul)))
	for item in Catalogue.all():
		_add(_known, str(item.get("name", "")), _clean(str(item.get("hangul", ""))))
	for menu_key in Glossary.MENU_SPELLINGS:
		var hangul: String = _known.get(_key(str(menu_key)), "")
		for other in Glossary.MENU_SPELLINGS[menu_key]:
			_add(_known, str(other), hangul)
	return _known


## The names of the people here, for a line: [[their name, its Hangul]] ("Kim Ji-ho", "김지호"): the
## whole name, the given name and the family name (when the Hangul's syllables match), and the given
## name with -ne ("Ji-ho-ne": hers). Added to words() for one line.
static func with_names(known: Dictionary, names: Array) -> Dictionary:
	var out := known.duplicate()
	for pair in names:
		var name := str(pair[0]).strip_edges()
		var hangul := str(pair[1]).replace(" ", "")
		if name == "" or hangul == "":
			continue
		var parts := name.split(" ", false)
		_add(out, name, hangul)
		if parts.size() < 2:
			continue
		var given := " ".join(parts.slice(1))
		var given_syllables := syllable_count(given)
		if given_syllables > 0 and given_syllables < hangul.length():
			var given_hangul := hangul.right(given_syllables)
			var family_hangul := hangul.left(hangul.length() - given_syllables)
			_add(out, given, given_hangul)
			_add(out, given + "-ne", given_hangul + NE)
			if syllable_count(parts[0]) == family_hangul.length():
				_add(out, parts[0], family_hangul)
	return out


## A line for the voice: each Korean word the game knows (known: words(), or with_names()) in Hangul,
## the longest run of words first; a possessive's 's left after it; everything else as written.
static func for_voice(text: String, known: Dictionary) -> String:
	var tokens := RegEx.create_from_string("[A-Za-z]+").search_all(text)
	var out := ""
	var at := 0
	var i := 0
	while i < tokens.size():
		var matched := 0
		for n in [4, 3, 2, 1]:
			if i + n > tokens.size() or not _joined(text, tokens, i, n):
				continue
			var words_here: Array = []
			for k in n:
				words_here.append(tokens[i + k].get_string().to_lower())
			var key := " ".join(words_here)
			if known.has(key):
				out += text.substr(at, tokens[i].get_start() - at) + str(known[key])
				at = tokens[i + n - 1].get_end()
				matched = n
				break
		i += maxi(matched, 1)
	return out + text.substr(at)


## How many syllables a romanised word has (each run of vowel letters one: "jjigae" 2, "tteokbokki" 3);
## a hyphen or space between parts; 0 for nothing.
static func syllable_count(spelling: String) -> int:
	return RegEx.create_from_string("[aeiou]+").search_all(spelling.to_lower()).size()


## Adds a spelling (and, if it's hyphenated or spaced, each part, when the parts' syllables match the
## Hangul's: "Kimchi-jjigae" 김치찌개 gives "jjigae" 찌개 too; parts already known keep theirs).
static func _add(into: Dictionary, spelling: String, hangul: String) -> void:
	var key := _key(spelling)
	if key == "" or hangul == "" or key in ENGLISH or spelling.to_lower() in ENGLISH:
		return
	into[key] = hangul
	var parts := key.split(" ", false)
	var plain := hangul.replace(" ", "")
	if parts.size() < 2:
		return
	var counts: Array = []
	var total := 0
	for part in parts:
		counts.append(syllable_count(part))
		total += int(counts[-1])
	if total != plain.length():
		return
	var from := 0
	for k in parts.size():
		var part: String = parts[k]
		if not into.has(part) and not part in ENGLISH:
			into[part] = plain.substr(from, int(counts[k]))
		from += int(counts[k])


## Lower case, a hyphen or spaces as one space.
static func _key(spelling: String) -> String:
	return " ".join(spelling.to_lower().replace("-", " ").split(" ", false))


## Hangul without a note in brackets ("안녕(하세요)": 안녕).
static func _clean(hangul: String) -> String:
	var at := hangul.find("(")
	return (hangul.left(at) if at >= 0 else hangul).strip_edges()


## Whether n words from i are one run: only a hyphen or a space between each.
static func _joined(text: String, tokens: Array, i: int, n: int) -> bool:
	for k in range(i, i + n - 1):
		var between := text.substr(tokens[k].get_end(), tokens[k + 1].get_start() - tokens[k].get_end())
		if between != " " and between != "-":
			return false
	return true
