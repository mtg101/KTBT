extends RefCounted
## The user's fave tropes (5 Dec: "I'm creating a tropey Korean game... I know some tropes I want
## to hear!"), the ways people talk in a pocha: MBTI and the rest (blood types, the year's animal,
## a saju reading), the royal titles said in sarcasm (예, 전하; 저하 for a pompous older man, a rank
## down; 마마, 대비마마, 대왕대비마마), age (꼰대, 아재 개그, "oppa? more like samchon") and doubled words
## ("Gogi gogi!"). Pure: who's what (each customer's MBTI, kept with a regular, and their 띠 from
## their age), the doubled words' moment as food arrives, spotting each in a line said (for the
## night's stats, as censor.gd spots a sworn word), and the canned AI's lines for each.
## The topics themselves are rules/talk.gd's ("mbti", "age_gap"; the titles are part of teasing).

const Menu = preload("res://scripts/rules/menu.gd")

## The sixteen types, weighted roughly as Korea's surveys have them (the I-N-F-Ps and E-N-F-Ps
## the most), each with how it shows, for the AI (talk true to it if it comes up).
const MBTI := {
	"INFP": {"weight": 1.3, "shows": "dreamy and soft, feels everything, a bit of a homebody"},
	"ENFP": {"weight": 1.3, "shows": "warm and chatty, all over the place, friends with everyone in a minute"},
	"ISFJ": {"weight": 1.2, "shows": "quietly looks after everyone, remembers everything"},
	"ISTJ": {"weight": 1.1, "shows": "careful, punctual, plans everything, says what they mean"},
	"ISFP": {"weight": 1.1, "shows": "easy-going and gentle, lives in the moment"},
	"ESFJ": {"weight": 1.0, "shows": "the one who makes sure everyone's glass is full"},
	"INFJ": {"weight": 0.9, "shows": "quiet, reads people too well, a little mysterious"},
	"ESTJ": {"weight": 0.9, "shows": "bossy in a useful way, organises everyone"},
	"ENFJ": {"weight": 0.8, "shows": "everyone's cheerleader, gives speeches"},
	"INTP": {"weight": 0.8, "shows": "lost in thought, asks odd questions"},
	"ESFP": {"weight": 0.8, "shows": "the life of the party, first to sing"},
	"ISTP": {"weight": 0.8, "shows": "cool and practical, few words"},
	"INTJ": {"weight": 0.7, "shows": "has a plan for everything, quietly judging"},
	"ENTP": {"weight": 0.6, "shows": "argues for fun, loves a debate"},
	"ESTP": {"weight": 0.5, "shows": "bold, does first and thinks later"},
	"ENTJ": {"weight": 0.5, "shows": "a born boss, very competitive"},
}

## The year's animals (띠), from the rat on: a year's animal is ANIMALS[posmod(year - 2020, 12)].
const ANIMALS := [
	{"id": "rat", "hangul": "쥐띠"}, {"id": "ox", "hangul": "소띠"}, {"id": "tiger", "hangul": "호랑이띠"},
	{"id": "rabbit", "hangul": "토끼띠"}, {"id": "dragon", "hangul": "용띠"}, {"id": "snake", "hangul": "뱀띠"},
	{"id": "horse", "hangul": "말띠"}, {"id": "sheep", "hangul": "양띠"}, {"id": "monkey", "hangul": "원숭이띠"},
	{"id": "rooster", "hangul": "닭띠"}, {"id": "dog", "hangul": "개띠"}, {"id": "pig", "hangul": "돼지띠"},
]

## Doubled words, as food arrives (the user: "chijeu chijeu, gogi gogi, etc"): now and then
## (DOUBLED_CHANCE), when no other moment's been given, the line after something's served.
const DOUBLED_CHANCE := 0.2
const DOUBLED_LEAD := "Something they're happy about has just arrived"
const DOUBLED_ANY := ["Daebak daebak!", "Mashita mashita!", "Jinjja jinjja!"]
## What makes a dish meat, by its id, name or description ("Gogi gogi!").
const MEAT := ["galbi", "gogi", "dak", "samgyeop", "gopchang", "bulgogi", "kkochi", "sausage", "pork", "beef", "chicken", "jokbal", "bossam"]

## The kinds of trope spotted in a line, for the night's stats.
const KINDS := ["mbti", "royal", "age", "doubled"]
## The words each is spotted by (whole words, any case; MBTI's four letters spotted on their own).
const SPOTTED := {
	"mbti": ["mbti", "blood type", "a-type", "b-type", "o-type", "ab-type", "saju", "year of the"],
	"royal": ["jeonha", "jeoha", "mama", "jungjeon", "daebi", "daewang"],
	"age": ["kkondae", "ajae", "samchon", "back in my day", "mz generation", "mz"],
}
## Words people double that aren't a trope ("no no", "bye bye", "very very").
const NOT_DOUBLED := ["no", "bye", "very", "so", "now", "there", "come", "yes", "ha", "hey", "well", "okay", "ok", "go", "oh", "ah", "ne", "aigo", "eo", "really", "please", "that", "the", "and", "had", "far", "more", "little", "slowly"]

## The canned AI's lines, by topic (the royal titles go in teasing: "ribbing"). %s: the owner's title.
const CANNED := {
	"mbti": [
		"Wait, what's your MBTI? No, let me guess... you're such a T.",
		"I knew it, an ENFP. Nobody else talks this much before the food comes.",
		"My mum says it's because I'm an A-type. Blood types explain everything.",
		"Year of the tiger, aren't you? Of course you are. Look at you.",
		"I had my saju read last week. It says I'll meet someone this year. So, any day now.",
	],
	"age_gap": [
		"Back in my day we didn't have phones at the table. We had conversation. And soju.",
		"Listen to you, such a kkondae already. You're not even forty.",
		"Here's an ajae gag: why did the soju bottle go to school? For a little shot of education. No? Nobody?",
		"You MZ lot and your highballs. In my day it was soju, and we were grateful.",
		"Back in my day the youngest poured. So who's the youngest here?",
	],
	"ribbing": [
		"Ye, jeonha. Your banchan, Your Majesty.",
		"Another bottle? Ye, mama. Right away, mama.",
	],
}


## A customer's MBTI, from a roll between 0 and 1 (weighted as MBTI's are).
static func pick_mbti(roll: float) -> String:
	var total := 0.0
	for type in MBTI:
		total += float(MBTI[type]["weight"])
	var at := clampf(roll, 0.0, 0.9999) * total
	for type in MBTI:
		at -= float(MBTI[type]["weight"])
		if at < 0.0:
			return type
	return MBTI.keys()[-1]


## The year's animal someone was born in, from their age and this year: {"id", "hangul"}
## ({} for an age that isn't a number). (Their birthday's not known, so it's this year less their age.)
static func animal(age: Variant, year: int) -> Dictionary:
	var years := str(age).to_int()
	if years <= 0:
		return {}
	return ANIMALS[posmod(year - years - 2020, 12)]


## What a customer's type and animal say, for the AI ("" if they have neither): it's how they
## are, if MBTI or the zodiac comes up.
static func prompt_text(customer: Dictionary) -> String:
	var type := str(customer.get("mbti", ""))
	var text := ""
	if MBTI.has(type):
		text = "Their MBTI is %s (%s): if it comes up, they say so, and it shows." % [type, MBTI[type]["shows"]]
	var tti := str(customer.get("tti", ""))
	if tti != "":
		text += " Born in the year of the %s." % tti
	return text.strip_edges()


## What a customer's hover card says of them ("" if nothing): "ENFP · 호랑이띠, the tiger".
static func card_text(customer: Dictionary) -> String:
	var parts := PackedStringArray()
	if str(customer.get("mbti", "")) != "":
		parts.append(str(customer["mbti"]))
	var tti := str(customer.get("tti", ""))
	for one in ANIMALS:
		if str(one["id"]) == tti:
			parts.append("%s, the %s" % [one["hangul"], tti])
	return " · ".join(parts)


## Fills in a customer's type and animal if they haven't got them (a new customer, or a regular
## from before these). year: this year. Returns whether anything was added.
static func fill_in(customer: Dictionary, roll: float, year: int) -> bool:
	var added := false
	if not MBTI.has(str(customer.get("mbti", ""))):
		customer["mbti"] = pick_mbti(roll)
		added = true
	if str(customer.get("tti", "")) == "":
		var born := animal(customer.get("age", ""), year)
		if not born.is_empty():
			customer["tti"] = str(born["id"])
			added = true
	return added


## The doubled word that fits what's just arrived: meat's "Gogi gogi!" (MEAT), cheese "Chijeu chijeu!",
## anything else one of DOUBLED_ANY (which: 0 to 1).
static func doubled_word(ids: Array, which: float) -> String:
	for id in ids:
		var item := Menu.find(str(id))
		var named := (str(id) + " " + str(item.get("name", "")) + " " + str(item.get("desc", ""))).to_lower()
		if named.contains("cheese"):
			return "Chijeu chijeu!"
		if MEAT.any(func(word): return named.contains(word)):
			return "Gogi gogi!"
	return str(DOUBLED_ANY[mini(int(clampf(which, 0.0, 0.9999) * DOUBLED_ANY.size()), DOUBLED_ANY.size() - 1)])


## Now and then (DOUBLED_CHANCE), the line after food's served: they're so happy it's here they
## say a word twice, as Koreans do ("" for none, or only drinks).
static func doubled_moment(ids: Array, roll: float, which: float) -> String:
	if roll >= DOUBLED_CHANCE or not ids.any(func(id): return str(Menu.find(str(id)).get("kind", "")) == "food"):
		return ""
	return "%s: so pleased, they say a word twice, as Koreans do when they're excited (like \"%s\")." % [DOUBLED_LEAD, doubled_word(ids, which)]


## The tropes in a line said: some of KINDS, each once.
static func spot(line: String) -> Array:
	var lower := " " + line.to_lower().replace("'", "") + " "
	var found: Array = []
	for kind in SPOTTED:
		for word in SPOTTED[kind]:
			if RegEx.create_from_string("(?<![a-z])%s(?![a-z])" % word).search(lower) != null:
				found.append(kind)
				break
	if not found.has("mbti") and RegEx.create_from_string("\\b[ei][ns][tf][jp]\\b").search(lower) != null:
		found.append("mbti")
	if doubled(line) != "":
		found.append("doubled")
	return found


## The word said twice running in a line ("gogi" in "Gogi gogi!"), or "" (not "no no" or "bye bye").
## A run of Hangul said twice counts too.
static func doubled(line: String) -> String:
	for found in RegEx.create_from_string("(?i)\\b([a-z]{3,})[,!~.]* +\\1\\b").search_all(line):
		var word := found.get_string(1).to_lower()
		if not NOT_DOUBLED.has(word):
			return word
	var hangul := RegEx.create_from_string("([\\x{ac00}-\\x{d7a3}]{2,})[,!~.]* +\\1").search(line)  # (Hangul syllables)
	return hangul.get_string(1) if hangul != null else ""


## A canned line for a topic, if it has any ("" if not). which: 0 to 1.
static func canned_line(topic: String, which: float) -> String:
	var lines: Array = CANNED.get(topic, [])
	if lines.is_empty():
		return ""
	return str(lines[mini(int(clampf(which, 0.0, 0.9999) * lines.size()), lines.size() - 1)])
