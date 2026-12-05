extends RefCounted
## The PD's plant cards: four at opening and more as the night goes, dealt from a pack (and a
## few because of what's happening), each one a thing that happens at the
## tent, never the words. A **situation** card is something that happens to someone (or two
## people, or the whole tent): they're told it in whichever conversation they speak in next,
## as what just happened, and as a moment for their line; whether anything comes of it is the
## AI's. A **fact** card also changes something the game owns (the weather, an arrival, a
## bottle on someone's bill), made true when it's played (see the tent's _on_plant_pressed).
## The stats count whether they're taken up (see Talk.HINT_TELLS, "plant_<card>"). Cards are
## data, so more can be added (and, later, written by players: see PLAN.md).

const Names = preload("res://scripts/rules/names.gd")
const Talk = preload("res://scripts/rules/talk.gd")
const Text = preload("res://scripts/rules/text.gd")
const ContentSetting = preload("res://scripts/rules/content_setting.gd")

## The opening hand, as the night opens: two events, a write-in and, always, a word from our
## sponsor (the PPL card).
const EVENTS := 2
const WRITES := 1
const HAND := EVENTS + WRITES + 1
const ALWAYS := "ppl"

## Then a card now and then (game minutes): the first an hour and a half after opening (7:30pm
## on the usual hours), one about every hour and a quarter, none in the last hour and a half
## (after 1:30am); not while this many are still waiting to be played (they never expire: only
## the night's end takes them). About a third of them write-ins.
const FIRST_DEAL := 19 * 60 + 30
const DEAL_EVERY := 75.0
const LAST_DEAL := 25 * 60 + 30
const FIRST_DEAL_AFTER := FIRST_DEAL - 18 * 60  # after opening
const LAST_DEAL_BEFORE := 27 * 60 - LAST_DEAL  # before closing


## The first card dealt after the opening hand, for a night that opens then.
static func first_deal(open: int) -> int:
	return open + FIRST_DEAL_AFTER


## The last time a card's dealt, for a night that closes then.
static func last_deal(close: int) -> int:
	return close - LAST_DEAL_BEFORE
const HAND_MAX := 6
const WRITE_SHARE := 0.34

## And a card because of what's happening ("alone and it's raining: send in a blind date?"):
## looked for every SITUATION_CHECK game minutes, at most SITUATIONS_MAX a night, each kind once,
## none already in the hand (a full hand doesn't stop them). when: what the tent tells it
## (see situations); why: on the card's hover ({who}, {other}: names; {weather}: "raining").
const SITUATION_CHECK := 10.0
const SITUATIONS_MAX := 2
const SITUATIONS := [
	{"card": "blind_date", "when": "alone_wet", "why": "{who}'s drinking alone, and it's {weather} out: send in a blind date?"},
	{"card": "penalty", "when": "getting_on", "why": "{who} and {other} are getting on: a game, and the loser takes a penalty?"},
	{"card": "hidden_camera", "when": "late_quiet", "why": "A quiet one after midnight: time for a hidden camera?"},
	{"card": "mission", "when": "full_house", "why": "A full house: give someone a secret mission?"},
]

## The show's sponsors, for the PPL card (a word from our sponsor): our own, made up, never a
## real brand or a near-copy (see CONCEPT.md). what: as it's put on someone's table; spellings:
## how lines might say it (so it's known, not made-up Korean, and explains itself on hover); ad:
## its line in the break (잠시 후 공개: bar/replays.gd).
const SPONSORS := {
	"haejang_hero": {"name": "Haejang Hero", "hangul": "해장 히어로", "colour": "a0522d", "spellings": ["haejang hero", "haejang"],
		"means": "the show's sponsor: a hangover drink (해장, haejang: curing a hangover)",
		"what": "a little brown bottle of Haejang Hero, the hangover drink", "ad": "The morning after? Not with a hero."},
	"glow_up": {"name": "Glow Up Mist", "hangul": "글로우업 미스트", "colour": "ff9ec7", "spellings": ["glow up mist", "glow up"],
		"means": "the show's sponsor: a face mist, \"for that 2am skin\"",
		"what": "a can of Glow Up Mist face spray", "ad": "For that 2am skin. Spray, and glow."},
	"kkul_ginseng": {"name": "Kkul Ginseng Sticks", "hangul": "꿀 인삼 스틱", "colour": "c0392b", "spellings": ["kkul ginseng sticks", "kkul ginseng", "kkul"],
		"means": "the show's sponsor: honey red-ginseng sticks, for stamina (꿀, kkul: honey)",
		"what": "a box of Kkul Ginseng Sticks", "ad": "One stick, and the night's still young."},
	"banjjak": {"name": "Banjjak 9", "hangul": "반짝 9", "colour": "7fd8ff", "spellings": ["banjjak 9", "banjjak"],
		"means": "the show's sponsor: a phone (반짝, banjjak: sparkle)",
		"what": "a shiny new Banjjak 9 phone, still in its box", "ad": "Every night out, in sparkling detail."},
	"dalbit_taxi": {"name": "Dalbit Taxi", "hangul": "달빛 택시", "colour": "ffd23f", "spellings": ["dalbit taxi", "dalbit"],
		"means": "the show's sponsor: a taxi app (달빛, dalbit: moonlight)",
		"what": "a Dalbit Taxi keyring and a voucher for a ride home", "ad": "However late it gets, home by moonlight."},
}


## How many lines after a card's moment it stays on their minds ("lingers": the ex walking
## past is still there a few lines on, 17 Nov), so the talk can come back to it; 0 for most.
static func lingers(card: String) -> int:
	return int(CARDS.get(card, {}).get("lingers", 0))


## The sponsor's name for what was put on the table ("a little brown bottle of Haejang Hero…"
## is "Haejang Hero"), or "" if it isn't a sponsor's.
static func sponsor_name(what: String) -> String:
	for id in SPONSORS:
		if str(SPONSORS[id]["what"]) == what:
			return str(SPONSORS[id]["name"])
	return ""


## Write-in cards ("write"): the PD types what happens. label: what the box asks; hint: an
## example in the empty box; max: how long; steers: lines it stays the conversation's topic
## after the first (a cue card); from: what the PD's told before typing, for a card with
## variants ("a text from {what}": who it's from, picked before you write it, not after); {text}: what was typed, in the moment and what happened;
## shown: what the screen says, if not what happened (a text's words are only for its reader).

## title: on the card; about: its hover; for: who it happens to ("someone": whoever the
## camera's on, or someone picked; "pair": them and who they're chatting with; "tent":
## everyone; "nobody": a fact with nobody in particular); fact: what the tent's code makes true
## (none: a situation); moment: the situation given to whoever it happens to, for their next
## line ({who}: their given name; {other}: the other of a pair); happened: what happened, as
## it goes in the conversation they say it in, and on screen ({who}, {other}: full names);
## others: for "someone" cards, what everyone else at the counter's told ({who}: theirs);
## weather: what tonight becomes; winter: dealt only in winter, before its first snow;
## variants: what it is this time ({what}), one picked as it's played, so a card isn't the
## same every time (later, perhaps, the PD's to write: see PLAN.md).
## (A moment in the direction alone was ignored, as the table games' was: what happened, in
## the conversation, is what gets a reply.)
## Each card: its "sound" in the scene as it's played (sound/card_sounds.gd; "sponsor": the
## sponsor's own jingle), besides its caption's sting.
const CARDS := {
	"regular_in": {"sound": "card_regular_in", "title": "Send in a regular", "for": "nobody", "fact": "regular_in",
		"about": "Ring one of the bar's regulars who isn't here tonight, and ask them to come down.",
		"moment": "{who} is only here tonight because the show's PD rang them this evening and asked them to come down to the tent.",
		"happened": "{who} got a call from the show's PD this evening, asking them to come down to the tent tonight."},
	"rain": {"sound": "card_rain", "title": "Make it rain", "for": "tent", "lingers": 2, "fact": "weather", "weather": "a sudden downpour",
		"about": "Out of nowhere, a downpour: everyone at the counter's staying put for a while.",
		"moment": "Out of nowhere it's started pouring down outside: the rain's drumming on the tarp.",
		"happened": "Out of nowhere, it's started pouring down outside."},
	"first_snow": {"sound": "card_first_snow", "title": "The first snow", "for": "tent", "lingers": 3, "fact": "first_snow", "winter": true,
		"about": "The first snow of winter starts to fall: they say if you're with someone when it does, it's meant to be.",
		"moment": "It's just started to snow outside: the first snow of winter.",
		"happened": "It's started to snow outside: the first snow of winter."},
	"phone": {"sound": "card_phone", "title": "A phone rings", "for": "someone", "lingers": 2,
		"about": "Someone's phone rings at the counter: their mum, an unknown number, the boss at this hour…",
		"variants": ["their mum", "an unknown number", "a number they deleted months ago", "their boss, at this hour",
			"an old friend they haven't heard from in years", "their ex", "their little brother, who only calls when he needs money"],
		"moment": "{who}'s phone has just started ringing: it's {what}.",
		"happened": "{who}'s phone starts ringing: it's {what}."},
	"text": {"sound": "card_text", "title": "A text that changes everything", "for": "someone", "lingers": 3,
		"about": "Someone gets a text: just a few words, and their face changes. What it said is theirs to tell.",
		"variants": ["their ex", "their sister", "the bank", "their landlord", "a group chat that's suddenly going wild", "their mum", "a number that isn't in their phone"],
		"moment": "{who} has just read a text from {what}: only a few words, and their face has changed.",
		"happened": "{who}'s phone buzzes: a text from {what}. Only a few words, and their face changes."},
	"ex_walks_past": {"sound": "card_ex_walks_past", "title": "The ex walks past", "for": "someone", "lingers": 3,
		"about": "Someone sees their ex walk past outside the tarp.",
		"variants": ["arm in arm with someone new", "alone, and looking thinner", "carrying a bunch of flowers", "laughing into their phone",
			"dressed for a wedding", "walking a dog they always said they'd never get"],
		"moment": "{who} has just seen their ex walk past outside the tarp, {what}.",
		"happened": "Someone walks past outside the tarp, and {who} freezes: it's their ex, {what}."},
	"round_on": {"sound": "card_round_on", "title": "A round on them", "for": "someone", "lingers": 1, "fact": "round",
		"about": "Someone buys a bottle of soju for the whole counter (it goes on their bill).",
		"variants": ["they've just been promoted", "it's their birthday", "they've just quit their job", "they've won on a scratch card", "the night just feels right"],
		"moment": "{who} has just bought a bottle of soju for the whole counter, because {what}.",
		"others": "{who} has just bought a bottle of soju for the whole counter, everyone here included: it's only polite to thank them.",
		"happened": "{who} buys a bottle of soju for the whole counter: {what}."},
	"small_world": {"sound": "card_small_world", "title": "Small world", "for": "pair", "lingers": 3,
		"about": "Two people at the counter work out they're connected: the same school, the same old job, the same street growing up…",
		"variants": ["went to the same school", "worked at the same company years ago", "grew up three streets apart in Jeju",
			"grew up in the same apartment block in Busan", "had the same terrifying maths teacher", "go to the same bathhouse every Sunday",
			"were in the same cram school as kids", "had the same first boss", "lived in the same goshiwon when they first came to Seoul",
			"both nearly married the same person"],
		"moment": "{who} and {other} have just worked out that they {what}.",
		"happened": "{who} and {other} have just worked out that they {what}."},
	"noraebang": {"sound": "card_noraebang", "title": "A song from across the street", "for": "tent", "lingers": 2,
		"about": "A song drifts over from the noraebang across the street.",
		"variants": ["An old trot song", "A 90s ballad", "A K-drama theme everyone knows", "Someone murdering a love song", "A duet nobody can stop listening to"],
		"moment": "{what} has started drifting over from the noraebang across the street.",
		"happened": "{what} starts drifting over from the noraebang across the street."},
	"ppl": {"sound": "sponsor", "title": "A word from our sponsor", "for": "someone", "fact": "sponsor", "sponsors": true,
		"about": "The show's sponsor needs a mention: someone's suddenly got the sponsor's product on their table, label to the camera (free: the sponsor's paying).",
		"moment": "The show's sponsor needs a mention: {who} has suddenly got {what} on their table, label turned to the camera, and the crew are waiting. They can gush about it, plug it badly, or refuse with a look at the crew: theirs to choose.",
		"happened": "A crew member slips {what} onto {who}'s table, label turned to the camera."},
	"cue_card": {"sound": "card_cue_card", "title": "Cue card", "for": "someone",
		"write": {"label": "The conversation turns to…", "hint": "her first love", "max": 80, "steers": 3},
		"about": "Hold up a cue card behind the camera: the conversation turns to whatever you write (theirs to take up, or not).",
		"moment": "Behind the camera, the show's PD is holding up a cue card for {who}: «{text}». It's theirs to take up, or not.",
		"happened": "Behind the camera, the PD holds up a cue card for {who}: «{text}»."},
	"interview": {"sound": "card_interview", "title": "Interview cut", "for": "someone",
		"write": {"label": "The PD asks…", "hint": "Who do you wish was sitting next to you tonight?", "max": 120, "steers": 0},
		"about": "Ask someone a question from behind the camera: they answer it straight to camera, like a variety show's interview cut.",
		"moment": "The show's PD has just asked {who} a question, off camera: «{text}». {who} answers it straight to the camera, the way people do in a variety show's interview cut, knowing everyone at the counter can hear.",
		"happened": "Off camera, the PD asks {who}: «{text}»."},
	"text_from": {"sound": "card_text_from", "title": "A text from…", "for": "someone", "lingers": 2,
		"write": {"label": "The text says…", "hint": "we need to talk", "max": 80, "steers": 0, "from": "a text from {what}"},
		"variants": ["their ex", "their sister", "the bank", "their landlord", "their mum", "a number that isn't in their phone", "their boss"],
		"about": "Someone gets a text, and you write what it says (who it's from is the card's).",
		"moment": "{who}'s phone has just buzzed: a text from {what}. It says: «{text}». Their next line reacts to what it says (out loud, or to themselves).",
		"happened": "{who}'s phone buzzes: a text from {what}.",
		"shown": "{who}'s phone buzzes: a text from {what}. «{text}»"},
	"power_goes": {"sound": "card_power_goes", "title": "The power goes", "for": "tent", "lingers": 2, "fact": "lights",
		"about": "The tent's lights run off a long extension lead from the shop next door: for a moment, they go out.",
		"variants": ["someone's tripped over the extension lead", "the fryer and the heater were on at once", "the shop next door's closing up and unplugged them",
			"the battery's run flat, and the owner's swapping it"],
		"moment": "The tent's power has just cut out ({what}): it's dark under the tarp, and nobody knows yet how long for.",
		"happened": "The tent's lights go out: {what}. It's dark under the tarp."},
	"wild_weather": {"sound": "card_wild_weather", "title": "Wild weather", "for": "tent", "lingers": 2, "fact": "weather",
		"about": "Out of nowhere the weather turns wild: a thunderstorm, hail or a howling gale, and the tarp's straining.",
		"variants": ["a thunderstorm, with heavy rain and lightning right overhead", "a hailstorm in heavy rain, rattling on the tarp like gravel",
			"a howling wind, the tarp tugging at its ropes"],
		"moment": "Out of nowhere the weather's turned wild: {what}.",
		"happened": "Out of nowhere, the weather turns wild: {what}."},
	"chaebol": {"sound": "card_chaebol", "title": "A chaebol in disguise?", "for": "someone", "lingers": 3,
		"about": "A black car pulls up, and a driver in white gloves bows low to someone at the counter. Secretly a chaebol heir, or the wrong person? Theirs to tell.",
		"variants": ["the chairman is waiting in the car", "your mother has been looking for you all night", "the board meets at eight tomorrow, shall I wait?",
			"your father says the cards are cancelled until you come home", "the other family are asking about the engagement dinner"],
		"moment": "A black car has just pulled up outside the tarp, and a driver in white gloves has come in, bowed low to {who} and said: «{what}». Whether {who}'s secretly from a chaebol family, or the driver's got the wrong person, is theirs to say.",
		"others": "A driver in white gloves has just come in and bowed low to {who}, as if {who} were a chaebol heir: everyone at the counter saw it.",
		"happened": "A black car pulls up outside the tarp. A driver in white gloves comes in, bows low to {who} and says: «{what}»."},
	"joseon": {"sound": "card_joseon", "title": "Lost in time", "for": "tent", "lingers": 2,
		"about": "Someone in Joseon-period hanbok ducks under the tarp, asks what year it is, and runs off. A time traveller, or an extra from a period drama shooting nearby?",
		"variants": ["A young scholar in a white hanbok and a black horsehair gat", "A court lady in layers of silk hanbok", "A palace guard with a wooden sword",
			"Someone in a king's red dragon robe", "A wandering swordsman with a straw hat pulled low"],
		"moment": "{what} has just ducked under the tarp, stared at the lights as if they'd never seen electricity, asked in old-fashioned palace speech what year it is, and hurried back out into the night.",
		"happened": "{what} ducks under the tarp, stares at the lights as if they've never seen electricity, asks in old-fashioned palace speech what year it is, and hurries back out into the night."},
	"gossip": {"sound": "card_gossip", "title": "Did you hear?", "for": "someone",
		"write": {"label": "The gossip is…", "hint": "the owner used to be a famous singer", "max": 100, "steers": 2},
		"about": "Someone at the next stall whispers some gossip to someone at the counter: you write what it is, and they can't keep it to themselves.",
		"moment": "{who} has just heard some gossip, whispered over from the next stall: «{text}». Their next line passes it on (\"did you hear?\"), or reacts to it.",
		"happened": "Someone from the next stall leans over and whispers some gossip to {who}.",
		"shown": "Someone from the next stall leans over and whispers to {who}: «{text}»"},
	"breaking_news": {"sound": "card_breaking_news", "title": "Breaking news", "for": "someone",
		"write": {"label": "The headline says…", "hint": "the subway's running all night from tomorrow", "max": 100, "steers": 2},
		"about": "A breaking-news alert lights up someone's phone, and they read it out to the counter: you write the headline.",
		"moment": "{who}'s phone has just lit up with a breaking-news alert, and they've read it out to the counter: «{text}». Their next line reacts to the news.",
		"others": "{who} has just read out a breaking-news alert from their phone: «{text}». Everyone here heard it.",
		"happened": "{who}'s phone lights up with a breaking-news alert, and they read it out: «{text}»."},
	"quiz": {"sound": "card_quiz", "title": "Pop quiz", "for": "someone",
		"write": {"label": "The question is…", "hint": "Name three dramas with a piggyback scene", "max": 100, "steers": 0, "from": "a pop quiz on {what}"},
		"variants": ["K-pop", "K-dramas", "Korean food", "Seoul", "the nineties", "school days", "variety shows"],
		"about": "A variety show's quiz corner: the crew hold up a board with a question on a theme (the card's), and you write the question.",
		"moment": "The show's crew have just held up a quiz board for {who}, variety-show style: a pop quiz on {what}. «{text}» {who} answers it, or guesses wildly, out loud for the counter.",
		"happened": "The crew hold up a quiz board for {who}: a pop quiz on {what}. «{text}»"},
	"hidden_camera": {"sound": "card_hidden_camera", "title": "Hidden camera", "for": "someone", "lingers": 3,
		"about": "A hidden-camera prank (molka): something strange happens to someone, and everyone else at the counter's in on it. They don't know yet.",
		"variants": ["the owner says, straight-faced, that tonight's bill has come to nine hundred thousand won", "their bottle of soju won't open, however hard they twist it",
			"a fortune teller at the next stall insists they'll marry someone at this counter before spring", "a crew member in a bad wig swears they're their long-lost cousin",
			"the owner insists they ordered live octopus, and it's on its way"],
		"moment": "Something strange is happening to {who}: {what}. Unknown to {who}, it's a hidden-camera prank for the show, and everyone else at the counter's in on it: {who} reacts as if it's real.",
		"others": "It's a hidden-camera prank on {who}, and everyone else at the counter's in on it: play along, straight-faced, until the crew hold up the sign.",
		"happened": "Something strange happens to {who}: {what}. (A hidden camera: the crew are filming from behind the next stall.)"},
	"penalty": {"sound": "card_penalty", "title": "Penalty game", "for": "pair", "lingers": 2,
		"about": "Two at the counter play a quick game, variety-show style, and the loser takes a penalty: a forehead flick, a bomb shot, aegyo for the camera…",
		"variants": ["a round of rock-paper-scissors, and the loser takes a forehead flick", "an arm wrestle on the counter, and the loser does aegyo for the camera",
			"a staring contest, and the loser sings the chorus of a trot song", "a game of chopstick-and-peanut, and the loser downs a soju-and-beer bomb shot",
			"a who-blinks-first contest, and the loser pays for the next plate of anju"],
		"moment": "The crew have challenged {who} and {other} to {what}: they play it, and someone loses.",
		"happened": "The crew challenge {who} and {other} to a penalty game: {what}."},
	"blind_date": {"sound": "card_blind_date", "title": "Blind date", "for": "someone", "lingers": 3, "fact": "blind_date", "alone": true,
		"about": "Someone drinking alone gets set up: their blind date is on the way, and it's whoever comes in next.",
		"variants": ["their mum", "their best friend", "a coworker who wouldn't take no for an answer", "their aunt, who's been planning this for months", "the show's PD, apparently"],
		"moment": "{who} has just found out that {what} has set them up on a blind date, tonight, here: whoever comes in next is the date.",
		"happened": "{who}'s phone buzzes: {what} has set them up on a blind date, and the date's on their way down to the tent.",
		"met": "{who} and {other} have just worked out that they're each other's blind date, set up for tonight: it's awkward, and the whole counter's watching."},
	"mission": {"sound": "card_mission", "title": "Secret mission", "for": "someone",
		"write": {"label": "The mission is…", "hint": "get the owner to tell you their real age", "max": 100, "steers": 3},
		"about": "Slip someone a secret mission card, variety-show style: you write the mission, and they try to pull it off without the others noticing (or not).",
		"moment": "The show's PD has just slipped {who} a secret mission card: «{text}». Nobody else at the counter knows: {who} tries to carry it out in their next few lines, subtly or hopelessly.",
		"happened": "A crew member slips {who} a folded card: a secret mission from the PD.",
		"shown": "A crew member slips {who} a folded card: a secret mission from the PD. «{text}»"},
}


## Whether a card could happen tonight at all (tonight: {"winter", "snowed" (this winter's
## first snow's been), "wet" (tonight's raining or snowing already)}). One that can't happen
## *yet* is dealt anyway (see why_not).
static func dealable(card: String, tonight: Dictionary) -> bool:
	var data: Dictionary = CARDS[card]
	if bool(data.get("winter", false)) and (not bool(tonight.get("winter", false)) or bool(tonight.get("snowed", false)) or bool(tonight.get("wet", false))):
		return false
	if str(data.get("fact", "")) == "weather" and bool(tonight.get("wet", false)):
		return false
	return true


## Tonight's opening hand: two events, a write-in (the PD's own words, every night) and the
## sponsor's card, all different and able to happen tonight, not last night's (unless there
## aren't enough without them), in the dice's order.
static func deal(dice: RandomNumberGenerator, tonight: Dictionary = {}, last: Array = []) -> Array:
	var possible: Array = CARDS.keys().filter(func(card): return dealable(card, tonight) and card != ALWAYS)
	var events := _pick(possible.filter(func(card): return not is_write(card)), last, dice, EVENTS)
	return events + _pick(possible.filter(func(card): return is_write(card)), last, dice, WRITES) + [ALWAYS]


## The rest of tonight's pack, for the cards dealt later: every card that could happen tonight
## and isn't dealt already (nor the sponsor's), last night's at the back, in the dice's order.
static func pack(dice: RandomNumberGenerator, tonight: Dictionary, last: Array, dealt: Array) -> Array:
	var left: Array = CARDS.keys().filter(func(card): return dealable(card, tonight) and card != ALWAYS and not dealt.has(card))
	return _pick(left, last, dice, left.size())


## The next card off the pack (a write-in about a third of the time, if there's one left; an
## event otherwise), taken off it; "" when it's empty.
static func next_from(pack_left: Array, dice: RandomNumberGenerator) -> String:
	if pack_left.is_empty():
		return ""
	var want_write := dice.randf() < WRITE_SHARE
	var of_kind: Array = pack_left.filter(func(c): return is_write(c) == want_write)
	var card := str(of_kind[0] if not of_kind.is_empty() else pack_left[0])
	pack_left.erase(card)
	return card


## The cards what's happening right now suggests, in SITUATIONS' order: [{"card", "why",
## "who" (the name it's for, or ""), "other"}]. scene: {"alone_wet": the name of someone drinking
## alone when it's wet out (or ""), "weather": "raining" or "snowing", "getting_on": two
## strangers' names who've been chatting a while (or []), "late_quiet": after midnight with
## only one or two in, "full_house": every stool taken}.
static func situations(scene: Dictionary) -> Array:
	var found: Array = []
	for situation in SITUATIONS:
		var who := ""
		var other := ""
		match str(situation["when"]):
			"alone_wet":
				who = str(scene.get("alone_wet", ""))
				if who == "":
					continue
			"getting_on":
				var two: Array = scene.get("getting_on", [])
				if two.size() < 2:
					continue
				who = str(two[0])
				other = str(two[1])
			"late_quiet":
				if not bool(scene.get("late_quiet", false)):
					continue
			"full_house":
				if not bool(scene.get("full_house", false)):
					continue
		var why := str(situation["why"]).replace("{who}", who).replace("{other}", other).replace("{weather}", str(scene.get("weather", "raining")))
		found.append({"card": str(situation["card"]), "why": why, "who": who, "other": other})
	return found


## The moment for a blind date's two, as the date sits down (who, other: full names).
static func met_moment(who: String, other: String) -> String:
	return str(CARDS["blind_date"]["met"]).replace("{who}", Names.given_name(who)).replace("{other}", Names.given_name(other))


## What happened, as the date sits down (full names).
static func met_happened(who: String, other: String) -> String:
	return "%s sits down, looks around, and realises: %s is the blind date. So does %s." % [other, who, Names.given_name(who)]


static func _pick(cards: Array, last: Array, dice: RandomNumberGenerator, count: int) -> Array:
	var fresh: Array = _shuffled(cards.filter(func(card): return not last.has(card)), dice)
	var again: Array = _shuffled(cards.filter(func(card): return last.has(card)), dice)
	return (fresh + again).slice(0, count)


## What kind of card it is, as the desk shows it: "event" (something happens), "write" (the
## PD writes what happens) or "sponsor" (a word from our sponsor, every night).
static func kind_of(card: String) -> String:
	if bool(CARDS.get(card, {}).get("sponsors", false)):
		return "sponsor"
	return "write" if is_write(card) else "event"


## Each kind's tag on the desk, and the first line of its hover.
const KINDS := {
	"event": {"tag": "EVENT", "about": "An event: something happens, and whoever it happens to takes it up, or doesn't."},
	"write": {"tag": "WRITE-IN", "about": "A write-in: you write what happens, and the AI answers your words."},
	"sponsor": {"tag": "SPONSOR", "about": "The sponsor's card, every night: a word from our sponsor."},
}


## Whether the PD writes this card (see "write").
static func is_write(card: String) -> bool:
	return CARDS.has(card) and CARDS[card].has("write")


static func _shuffled(cards: Array, dice: RandomNumberGenerator) -> Array:
	var out := cards.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := dice.randi_range(0, i)
		var swap: Variant = out[i]
		out[i] = out[j]
		out[j] = swap
	return out


## Why a card can't be played right now ("" if it can). now: {"open" (the night's on and
## nobody's closing up), "seated" (people at the counter), "pairable" (two who could chat:
## already, or getting talking),
## "regulars_away" (regulars who aren't here or on their way), "weather_kind" (tonight's)}.
static func why_not(card: String, now: Dictionary) -> String:
	if not bool(now.get("open", false)):
		return "Not now: the tent's not open for the night."
	var data: Dictionary = CARDS[card]
	if data.has("write") and not bool(now.get("online", true)):
		return "Needs the AI: offline, the pre-written lines can't answer what you write."
	if card == "regular_in" and int(now.get("regulars_away", 0)) == 0:
		return "No regulars to ring: they're all here, or on their way."
	if bool(data.get("alone", false)) and int(now.get("alone", 1)) == 0:
		return "Nobody drinking alone at the counter (not chatting, not with anyone)."
	if str(data.get("fact", "")) == "blind_date" and int(now.get("free_stools", 1)) == 0:
		return "No free stool for the date."
	if str(data.get("fact", "")) == "blind_date" and bool(now.get("date_coming", false)):
		return "A blind date's already on the way."
	if str(data.get("fact", "")) == "weather" and ["rain", "drizzle", "snow"].has(str(now.get("weather_kind", ""))):
		return "It's already wet out."
	if card == "first_snow" and str(now.get("weather_kind", "")) == "snow":
		return "It's already snowing."
	match str(data["for"]):
		"someone":
			if int(now.get("seated", 0)) < (2 if str(data.get("fact", "")) == "round" else 1):
				return "Nobody at the counter." if int(now.get("seated", 0)) == 0 else "Nobody else at the counter to buy for."
		"pair":
			if not bool(now.get("pairable", false)):
				return "Not two at the counter who'd chat (with time left for it)."
		"tent":
			if int(now.get("seated", 0)) == 0 and str(data.get("fact", "")) == "":
				return "Nobody at the counter."
	return ""


## What a card is this time (one of its variants, or for the PPL card, a sponsor's product),
## or "" for a card without them.
static func variant(card: String, dice: RandomNumberGenerator) -> String:
	var variants: Array = CARDS[card].get("variants", [])
	if bool(CARDS[card].get("sponsors", false)):
		variants = SPONSORS.values().map(func(s): return str(s["what"]))
	return str(variants[dice.randi_range(0, variants.size() - 1)]) if not variants.is_empty() else ""


## The moment for whoever a card happens to (who: their full name; other: the other of a pair;
## what: this time's variant; gender: theirs, for a card about one person, so it's "her ex",
## not "their ex").
static func moment(card: String, who: String = "", other: String = "", what: String = "", gender: String = "", text: String = "") -> String:
	return gendered(str(CARDS[card]["moment"]).replace("{who}", Names.given_name(who)).replace("{other}", Names.given_name(other)).replace("{what}", what), gender).replace("{text}", text)


## What everyone else at the counter's told, for a card that happens to one person (who: theirs;
## text: what the PD wrote, for a write-in everyone hears, like the breaking news).
static func others_moment(card: String, who: String, text: String = "") -> String:
	return str(CARDS[card].get("others", "")).replace("{who}", Names.given_name(who)).replace("{text}", text)


## What happened, for the conversation they speak in next, and the screen (full names).
static func happened(card: String, who: String = "", other: String = "", what: String = "", gender: String = "", text: String = "") -> String:
	return gendered(str(CARDS[card]["happened"]).replace("{who}", who).replace("{other}", other).replace("{what}", what), gender).replace("{text}", text)


## What the screen says a card did (for a text, its words too: only its reader sees them).
static func shown(card: String, who: String = "", what: String = "", gender: String = "", text: String = "") -> String:
	return gendered(str(CARDS[card].get("shown", CARDS[card]["happened"])).replace("{who}", who).replace("{what}", what), gender).replace("{text}", text)


## The sponsor whose product a PPL card put on the table (what: Plants.variant's), or {}.
static func sponsor_of(what: String) -> Dictionary:
	for id in SPONSORS:
		if str(SPONSORS[id]["what"]) == what:
			return SPONSORS[id]
	return {}


## What the PD's typed, tidied and checked: {"text", "problem"} ("" if it's fine). The game's
## own checks; the tent adds the real-brands one (Talk.real_brand). Never instructions to the
## AI: it goes into the scene as what happened, and every line written back is checked as ever.
static func check_written(card: String, typed: String) -> Dictionary:
	var text := " ".join(typed.replace("\n", " ").split(" ", false)).strip_edges()
	while text.length() > 0 and "\"'«»“”‘’()[]{}".contains(text.left(1)):
		text = text.substr(1)
	while text.length() > 0 and "\"'«»“”‘’()[]{}".contains(text.right(1)):
		text = text.left(text.length() - 1)
	text = text.replace("«", "").replace("»", "").replace("{", "(").replace("}", ")").strip_edges()
	var most := int(CARDS[card].get("write", {}).get("max", 80))
	if text.length() < 3:
		return {"text": text, "problem": "Write a few words first."}
	if text.length() > most:
		return {"text": text, "problem": "Too long: %d characters at most." % most}
	if Text.find_phrase(text, hard_limits()) != "":
		return {"text": text, "problem": "That's not something the show can put on air."}
	if Talk.crosses_line(text) != "":
		return {"text": text, "problem": "Teasing's fine, but not about looks, bodies or anything crude."}
	return {"text": text, "problem": ""}


## Hard limits on what the PD can write: nothing sexual, and nothing about self-harm or suicide
## (the night isn't set up to treat those with the care they need). The content setting's Late
## night lets frank talk of sex through (hard_limits); self-harm stays out at every level.
const HARD_LIMITS := ["sex", "sexual", "naked", "nude", "porn", "orgasm", "rape", "suicide", "suicidal", "kill myself", "kill yourself",
	"kill themselves", "self-harm", "self harm", "cut myself"]

## The hard limits at the content setting's level (ContentSetting.allowed).
static func hard_limits() -> Array:
	return ContentSetting.allowed(HARD_LIMITS)


## Words too common to show a written card was taken up.
const COMMON_WORDS := ["the", "and", "about", "their", "they", "them", "that", "this", "with", "your", "what", "when", "where", "which",
	"would", "could", "should", "have", "from", "just", "like", "been", "were", "there", "here", "into", "some", "tonight", "really"]


## The words that show a line took up something the PD wrote: its longer words, not the
## commonest ("her first love": first, love).
static func written_tells(text: String) -> Array:
	var found: Array = []
	for word in text.to_lower().split(" ", false):
		var bare := ""
		for c in word:
			if (c >= "a" and c <= "z") or c == "'" or (c.unicode_at(0) >= 0xAC00 and c.unicode_at(0) <= 0xD7A3):  # (Hangul too, if that's what the PD wrote)
				bare += c
		if bare.length() >= 4 and not COMMON_WORDS.has(bare) and not found.has(bare):
			found.append(bare)
	return found


## "their" and "they" made "her" and "she" (or "his", "he"), for something about one woman
## (or man); anyone else, or "", keeps "they".
static func gendered(text: String, gender: String) -> String:
	if gender != "woman" and gender != "man":
		return text
	var she := gender == "woman"
	var words := {"they've": "she's" if she else "he's", "they're": "she's" if she else "he's", "they'd": "she'd" if she else "he'd",
		"they": "she" if she else "he", "their": "her" if she else "his", "them": "her" if she else "him", "themselves": "herself" if she else "himself"}
	var out := text
	for word in words:
		out = RegEx.create_from_string("\\b%s\\b" % word).sub(out, str(words[word]), true)
		var capital := str(word).capitalize()
		out = RegEx.create_from_string("\\b%s\\b" % capital).sub(out, str(words[word]).capitalize(), true)
	return out
