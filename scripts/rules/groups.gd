extends RefCounted
## Customers coming in together: the game decides it (now and then a new customer comes in with
## someone; two close regulars come in as a pair), what they are to each other, and how they'll
## pay (one for both, a fight over the bill settled by kawi-bawi-bo, or split). The AI only
## invents who they are, told how they know each other. Pairs, and now and then three (THREES):
## no fours, with five stools.
## (Part of the game's rules: pure functions with any dice rolls passed in, so they can be
## tested on their own. See ARCHITECTURE.md.)

const Menu = preload("res://scripts/rules/menu.gd")

const PAIR_CHANCE := 0.2  # a new customer comes in with someone

## What two people coming in together can be to each other: how likely, whether they're close
## (friendly terms, teasing, talking casually), how the prompt and the transcript put it, what
## the second one is to the first, and how they pay (the chance of each).
const KINDS := {
	"couple": {"chance": 0.3, "close": true, "text": "a couple out together", "is": "partner",
		"pay": {"one_pays": 0.6, "fight": 0.15, "split": 0.25}, "order_together": 0.6},
	"colleagues": {"chance": 0.25, "close": false, "text": "two colleagues who've slipped away from a hoesik (a work dinner) for a quieter drink", "is": "colleague",
		"pay": {"one_pays": 0.2, "fight": 0.45, "split": 0.35}, "order_together": 0.35},
	"school_friends": {"chance": 0.25, "close": true, "text": "old school friends catching up", "is": "old school friend",
		"pay": {"one_pays": 0.2, "fight": 0.6, "split": 0.2}, "order_together": 0.5},
	"sunbae": {"chance": 0.2, "close": false, "text": "a sunbae (a senior from work or school) taking their hoobae (junior) out", "is": "hoobae (junior)",
		"pay": {"one_pays": 0.85, "fight": 0.15, "split": 0.0}, "order_together": 0.8},
}
## Threes (5 Dec): now and then (THREE_CHANCE) a group's three, not two. A three comes in only if
## three stools are free and nobody's waiting, or they peek in and walk on (they'd clog the tent:
## the user, "we don't want to get clogged up"). Each kind's chance of the three, as KINDS.
const THREE_CHANCE := 0.3
const THREES := {
	"nurses": {"chance": 0.35, "close": true, "text": "three nurses just off a night shift", "is": "fellow nurse",
		"pay": {"one_pays": 0.1, "fight": 0.3, "split": 0.6}, "order_together": 0.6, "size": 3},
	"team": {"chance": 0.35, "close": false, "text": "a team who've escaped a hoesik (a work dinner) together", "is": "teammate",
		"pay": {"one_pays": 0.15, "fight": 0.45, "split": 0.4}, "order_together": 0.4, "size": 3},
	"old_friends": {"chance": 0.3, "close": true, "text": "three old friends, out like they used to be", "is": "old friend",
		"pay": {"one_pays": 0.1, "fight": 0.6, "split": 0.3}, "order_together": 0.5, "size": 3},
}

## Two close regulars coming in together (not decided here: they're friends already).
const REGULARS := {"close": true, "text": "two regulars who are friends, coming in together", "is": "friend from the counter",
	"pay": {"one_pays": 0.3, "fight": 0.5, "split": 0.2}, "order_together": 0.5}
const SAME_SEX_COUPLE := 0.1
const AGE_ORDER := ["20s", "30s", "40s", "50s", "60s", "70s"]


## What a pair is, by the dice.
static func pick(roll: float) -> String:
	var total := 0.0
	for kind in KINDS:
		total += float(KINDS[kind]["chance"])
		if roll < total:
			return kind
	return KINDS.keys()[-1]


## A three's kind, from a roll between 0 and 1.
static func pick_three(roll: float) -> String:
	var total := 0.0
	for kind in THREES:
		total += float(THREES[kind]["chance"])
		if roll < total:
			return kind
	return THREES.keys()[-1]


## A group's facts ({} for a kind there isn't): KINDS's, THREES's, or REGULARS's.
static func info(kind: String) -> Dictionary:
	if kind == "regulars":
		return REGULARS
	return KINDS.get(kind, THREES.get(kind, {}))


## How many come in together: 2, or 3 for a three.
static func size_of(kind: String) -> int:
	return int(info(kind).get("size", 2))


## Their names said together: "Ji-ho and Min-ji", "Ji-ho, Min-ji and Seo-yeon".
static func names_text(names: Array) -> String:
	if names.size() <= 1:
		return str(names[0]) if names.size() == 1 else ""
	return ", ".join(PackedStringArray(names.slice(0, -1).map(func(n): return str(n)))) + " and " + str(names[-1])


## How they'll pay: "one_pays", "fight" or "split".
static func pay_style(kind: String, roll: float) -> String:
	var total := 0.0
	var pay: Dictionary = info(kind).get("pay", {"split": 1.0})
	for style in pay:
		total += float(pay[style])
		if roll < total:
			return style
	return "split"


## The second one's gender: a couple's usually the other one's opposite; otherwise either.
static func second_gender(kind: String, first: String, roll: float, any_roll: float) -> String:
	if kind == "couple" and first in ["woman", "man"]:
		var other := "man" if first == "woman" else "woman"
		return first if roll < SAME_SEX_COUPLE else other
	return "woman" if any_roll < 0.5 else "man"


## The second one's age range: a hoobae a range younger than their sunbae (if there is one);
## a couple, colleagues and school friends about the same.
static func second_age_range(kind: String, first: String, roll: float) -> String:
	var at := AGE_ORDER.find(first)
	if at < 0:
		return first
	if kind == "sunbae":
		return AGE_ORDER[maxi(0, at - 1)]
	if kind == "colleagues" and roll < 0.4:  # (a colleague can be a little older or younger)
		return AGE_ORDER[clampi(at + (1 if roll < 0.2 else -1), 0, AGE_ORDER.size() - 1)]
	return first


## For the second one's prompt: who they came in with, and what they are to each other.
static func note(kind: String, with_name: String) -> String:
	return "They've come in with %s: %s, and they know each other well (by name)." % [with_name, info(kind).get("text", "together")]


## Ordering together, sometimes (the chance by kind, "order_together": a sunbae nearly always
## orders for their hoobae, colleagues mostly order their own): the first of the pair (the sunbae,
## for a sunbae and hoobae) orders for both in one line, and both are served. Up to these, for two.
const PAIR_MAX_ITEMS := 5
const PAIR_MAX_MAINS := 2
const PAIR_MAX_DRINKS := 2
## ...and for three.
const THREE_MAX_ITEMS := 7
const THREE_MAX_MAINS := 3
const THREE_MAX_DRINKS := 3


## The most a group's order may have: {"items", "mains", "drinks"}.
static func order_limits(size: int) -> Dictionary:
	if size >= 3:
		return {"items": THREE_MAX_ITEMS, "mains": THREE_MAX_MAINS, "drinks": THREE_MAX_DRINKS}
	return {"items": PAIR_MAX_ITEMS, "mains": PAIR_MAX_MAINS, "drinks": PAIR_MAX_DRINKS}


static func orders_together(kind: String, roll: float) -> bool:
	return roll < float(info(kind).get("order_together", 0.0))


## For the one ordering's prompt: they're ordering for all of them (with: the others' names).
static func for_two_note(kind: String, with: Array) -> String:
	var limits := order_limits(with.size() + 1)
	var all := "both of them" if with.size() == 1 else "all %d of them" % (with.size() + 1)
	return "They've come in with %s (%s), and they're ordering for %s, in one line: a drink each, or one to share, and food to share between them (like \"two somaek and the pajeon to share\"). Order between 3 and %d items: at most %d main dishes and %d drinks." % [
		names_text(with), info(kind).get("text", "together"), all, int(limits["items"]), int(limits["mains"]), int(limits["drinks"])]


## An order for a group, shared out (the one who ordered's first, then each other's): the drinks
## one each in turn (the one ordering first), the food from the last one back, so each has
## something in front of them (and pays for it, if they split the bill).
static func share_out(items: Array, size: int = 2) -> Array:
	var shares: Array = []
	for k in size:
		shares.append([])
	var drink_turn := 0
	var food_turn := size - 1
	for id in items:
		if str(Menu.find(str(id)).get("kind", "")) == "drink":
			shares[drink_turn].append(id)
			drink_turn = (drink_turn + 1) % size
		else:
			shares[food_turn].append(id)
			food_turn = posmod(food_turn - 1, size)
	return shares


## For the night's story (the diary, "Previously on…"): who came in with whom, and what they are.
static func story_text(kind: String, names: Array) -> String:
	return "%s came in together: %s." % [names_text(names), info(kind).get("text", "together")]


## For the transcript: what the second one is to the first.
static func is_to(kind: String) -> String:
	return str(info(kind).get("is", "companion"))


## Who pays when one pays for both: the sunbae (the first one), or for anyone else, by the dice.
static func payer(kind: String, roll: float, size: int = 2) -> int:
	if kind == "sunbae":
		return 0
	return mini(int(clampf(roll, 0.0, 0.9999) * size), size - 1)


## Kawi-bawi-bo (rock, paper, scissors): who loses, and pays for both.
static func bill_fight_loser(roll: float, size: int = 2) -> int:
	return mini(int(clampf(roll, 0.0, 0.9999) * size), size - 1)
