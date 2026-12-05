extends RefCounted
## The autopilot PD: plays the PD's desk in an autoplay batch, so a test night tries the PD's
## parts too (the cards, the camera, pins, the edit, stepping in to cut the episode), not just
## the night itself. It only decides: visit.gd does what it decides through the same calls a
## player's clicks use (so what's tested is what a player gets). From its own dice, seeded from
## the bar and the night, so it never shifts anything else's rolls, and everything it does is
## marked as the autopilot's in the transcript and counted in the night's stats.

const Plants = preload("res://scripts/rules/plants.gd")
const Tunes = preload("res://scripts/sound/tunes.gd")
const SetupChoices = preload("res://scripts/rules/setup_choices.gd")
const ContentSetting = preload("res://scripts/rules/content_setting.gd")
const NextTime = preload("res://scripts/rules/next_time.gd")
const Guests = preload("res://scripts/rules/guests.gd")

## On the usual hours (6pm to 3am): tonight's move with tonight's hours (set_hours).
const FIRST_CARD := 19 * 60  # 7pm, an hour after opening: no card before (the tent needs people in)
const LAST_CARD := 25 * 60  # 1am, two hours before closing: every card's been tried by then
const RETRY_MINUTES := 20.0  # a card that can't be played yet (nobody with time left, already raining): again this much later
const GIVE_UP_AT := 27 * 60  # and not after closing
const CAMERA_EVERY := 40.0  # game minutes between thoughts about the camera
const CAMERA_CHANCE := 0.6  # ... that it does something (follows someone, or stops)
const STOP_CHANCE := 0.3  # ... that it's to stop, if it's following someone
const REQUEST_CHANCE := 0.6  # a camera move to follow someone: the viewers' request, if one's up...
const LEAD_CHANCE := 0.4  # ... or else one of the desk's leads (rules/leads.gd), if there are any
## Pins, as a PD would: lines worth keeping (rules/pin_cut.gd: on camera, or taking up a card)
## now and then, a big moment's line always (pins_moment), an ordinary one hardly ever. It pinned
## 5% of all lines at random, so at most one was worth keeping and its cut never paid (3 Dec).
const PIN_WORTH_CHANCE := 0.4  # each line worth keeping: kept for the episode (0.12 pinned nothing in 3 short nights: 2 to 6 lines on camera a night)
const PIN_ORDINARY_CHANCE := 0.01  # ...each ordinary one
const MOST_PINS := 5  # (a fourth drops the oldest: a couple of those happen too)
const SPIN_CHANCE := 0.6  # an edit offered: a spin picked (otherwise the AI's goes out)
const STEP_IN_CHANCE := 0.6  # the next day: steps in to cut the episode
const SCENES_CHANCE := 0.5  # ... and chooses the scenes (the recap's rewritten from them)
const STRIP_CHANCE := 0.5  # ... ticking them from the night's strip (or else the list)
const FILTER_CHANCE := 0.3  # ... showing one kind of scene first (a filter)
const FILTERS := ["pin", "moment", "post", "comment"]
const MUSIC_EVERY := 45.0  # game minutes between thoughts about the BGM (from FIRST_CARD to GIVE_UP_AT)
const MUSIC_CHANCE := 0.35  # ... that it puts a tune under what's happening
const SFX_EVERY := 30.0  # game minutes between thoughts about the soundboard (from FIRST_CARD to GIVE_UP_AT)
const SFX_CHANCE := 0.3  # ... that it fires one of its effects
const REPLAY_EVERY := 45.0  # game minutes between thoughts about the desk's replay button
const REPLAY_CHANCE := 0.25  # ... that it presses it (bar/replays.gd)
const MENU_EVERY := 60.0  # game minutes between thoughts about the menu board (from FIRST_CARD to GIVE_UP_AT)
const MENU_CHANCE := 0.3  # ... that it opens it, as a player reading the menu would (0 in 46 nights before, 5 Dec)
const MENU_OPEN_SECONDS := 3.0  # and how long it's left open, in real seconds
const SETUP_CHANCE := 0.5  # the production meeting: each choice changed from the game's pick (or left)
const CONTENT_WEIGHTS := {"family": 0.25, "standard": 0.5, "late_night": 0.25}  # ... the content setting, when it's changed or not
const AHEAD_CHANCE := 0.5  # a write-in dealt: written ahead there and then (and played later, as written)
const DEALT_SOONEST := 5  # a card dealt later: played this many game minutes on, at the soonest...
const DEALT_LATEST := 60  # ... and at the latest
const BOOK_CHANCE := 0.5  # in the edit suite before the night: books a guest (rules/guests.gd)...
const STAR_CHANCE := 0.4  # ... a star, when one's allowed (otherwise a regular, if there are any)
const OWN_STAR_CHANCE := 0.25  # ... and of those, its own, written in
const OWN_STARS := [["Yeo Bo-ram", "the voice of a cartoon rabbit every child knows", "woman"], ["Coach Dok Gu-tae", "the gym coach from a late-night fitness show", "man"]]

## The write-ins' words: what a PD might type (checked like a player's, before it's played).
const WRITE_INS := {
	"cue_card": ["her first love", "the worst job they ever had", "what they'd do with a week off", "the last time they cried at a film",
		"a promise they never kept"],
	"interview": ["Who do you wish was sitting next to you tonight?", "What's the best thing that happened to you this week?",
		"What would you never say to their face?", "What are you really celebrating tonight?"],
	"text_from": ["we need to talk", "are you still up?", "I saw you today", "can I call you?", "you left your scarf here"],
	"gossip": ["the owner used to be a famous singer", "the shop next door's closing down", "someone on this street won the lottery last month",
		"the noraebang across the road is haunted"],
	"breaking_news": ["the subway's running all night from tomorrow", "it's going to snow all weekend", "soju's going up by 500 won",
		"a famous actor's opening a pocha down the road"],
	"quiz": ["Name three dramas with a piggyback scene", "What's the spiciest thing you've ever finished?", "Which song do you always sing at noraebang?",
		"Where in Seoul would you take someone on a first date?"],
	"mission": ["get the owner to tell you their real age", "work the word 'pineapple' into every sentence", "get someone to pour you a drink without asking",
		"make the person next to you laugh"],
}

var first_card := FIRST_CARD  # tonight's (set_hours)
var last_card := LAST_CARD
var give_up_at := GIVE_UP_AT
var dice := RandomNumberGenerator.new()
var schedule: Array = []  # tonight's cards and when to play them: [{"card", "at"}], soonest first
var music_dice := RandomNumberGenerator.new()  # the BGM picks' own (so they never shift the cards' or the camera's)
var music_next := float(FIRST_CARD)  # game minutes: when it next thinks about the BGM
var lead_dice := RandomNumberGenerator.new()  # the leads' own (so following one never shifts the camera's other rolls)
var sfx_dice := RandomNumberGenerator.new()  # the soundboard's own (so it never shifts the cards', the camera's or the BGM's)
var setup_dice := RandomNumberGenerator.new()  # the production meeting's own (so its picks never shift the night's)
var teaser_dice := RandomNumberGenerator.new()  # the next-episode teaser's own (so its flips never shift the night's)
var booking_dice := RandomNumberGenerator.new()  # booking a guest's own (so it never shifts the edit's picks)
var menu_dice := RandomNumberGenerator.new()  # the menu board's own (so it never shifts anything else's)
var menu_next := float(FIRST_CARD)  # game minutes: when it next thinks about the menu board
var sfx_next := float(FIRST_CARD)  # game minutes: when it next thinks about the soundboard
var replay_next := float(FIRST_CARD)  # ... and the replay button (its dice: sfx_dice)
var camera_next := 0.0  # game minutes: when it next thinks about the camera
## What it's done tonight, for the stats: how many cards played, camera moves, pins, spins
## picked, and whether it stepped in (and how) the next day.
var counts := {"cards": 0, "camera": 0, "pins": 0, "spins": 0, "music": 0, "sfx": 0, "replays": 0, "menu": 0, "leads": 0, "stepped_in": "", "cut": {}}


## seed_text: the bar and night ("bar-1 night 3"), for its own dice.
func _init(seed_text: String = "") -> void:
	dice.seed = hash("autopilot " + seed_text)
	music_dice.seed = hash("autopilot music " + seed_text)
	sfx_dice.seed = hash("autopilot sfx " + seed_text)
	lead_dice.seed = hash("autopilot leads " + seed_text)
	setup_dice.seed = hash("autopilot setup " + seed_text)
	teaser_dice.seed = hash("autopilot teaser " + seed_text)
	booking_dice.seed = hash("autopilot booking " + seed_text)
	menu_dice.seed = hash("autopilot menu " + seed_text)


## Tonight's hours ({"open", "close"}: NightRules): the cards, the BGM and the soundboard from
## an hour after opening, every card tried by two hours before closing, nothing after closing.
## Before plan.
func set_hours(hours: Dictionary) -> void:
	var open := int(hours.get("open", 18 * 60))
	give_up_at = int(hours.get("close", GIVE_UP_AT))
	first_card = open + (FIRST_CARD - 18 * 60)
	last_card = maxi(first_card, give_up_at - (GIVE_UP_AT - LAST_CARD))
	music_next = float(first_card)
	sfx_next = float(first_card)
	replay_next = float(first_card)
	menu_next = float(first_card)


## The night's opening: when to play each card in the hand, spread over the evening (or, when
## the crew take over part-way through a night, over what's left of it: never in the past).
func plan(hand: Array, now_minutes: float) -> void:
	schedule = []
	var earliest := maxi(first_card, ceili(now_minutes) + 5)
	var latest := maxi(last_card, mini(earliest + 60, give_up_at - 1))
	for card in hand:
		schedule.append({"card": str(card), "at": float(dice.randi_range(earliest, latest))})
	schedule.sort_custom(func(a, b): return float(a["at"]) < float(b["at"]))
	camera_next = maxf(now_minutes, first_card - 30) + dice.randf_range(0.0, CAMERA_EVERY)


## The card that's due now: {"card", "text"} (the words, for a write-in), or {}.
func card_due(minutes: float) -> Dictionary:
	if schedule.is_empty() or minutes < float(schedule[0]["at"]):
		return {}
	var card := str(schedule[0]["card"])
	return {"card": card, "text": words_for(card)}


## What it'd write on a write-in ("" for any other card).
func words_for(card: String) -> String:
	if not WRITE_INS.has(card):
		return ""
	var words: Array = WRITE_INS[card]
	return str(words[dice.randi_range(0, words.size() - 1)])


## A card dealt after the opening (see PdDesk.tick): played a little later (never after closing).
func dealt(card: String, now_minutes: float) -> void:
	var at := minf(now_minutes + dice.randi_range(DEALT_SOONEST, DEALT_LATEST), give_up_at - 1)
	schedule.append({"card": card, "at": at})
	schedule.sort_custom(func(a, b): return float(a["at"]) < float(b["at"]))


## Whether it writes a write-in ahead as it's dealt.
func writes_ahead() -> bool:
	return dice.randf() < AHEAD_CHANCE


## A due card was tried: played (it's done), or not (again later, until it's too late).
func card_tried(card: String, played: bool, minutes: float) -> void:
	for item in schedule.duplicate():
		if str(item["card"]) != card:
			continue
		if played or minutes + RETRY_MINUTES > give_up_at:
			schedule.erase(item)
		else:
			item["at"] = minutes + RETRY_MINUTES
	schedule.sort_custom(func(a, b): return float(a["at"]) < float(b["at"]))
	if played:
		counts["cards"] = int(counts["cards"]) + 1


## The camera, now and then: {"do": "follow", "who": k (of the people here)}, {"do": "stop"}, or {}.
func camera_due(minutes: float, people: int, following: bool) -> Dictionary:
	if minutes < camera_next:
		return {}
	camera_next = minutes + CAMERA_EVERY
	if dice.randf() >= CAMERA_CHANCE:
		return {}
	if following and dice.randf() < STOP_CHANCE:
		counts["camera"] = int(counts["camera"]) + 1
		return {"do": "stop"}
	if people == 0:
		return {}
	counts["camera"] = int(counts["camera"]) + 1
	return {"do": "follow", "who": dice.randi_range(0, people - 1)}


## A camera move to follow someone: the viewers' request (-1), one of the desk's leads (its
## number), or anyone (-2, camera_due's pick). leads: how many; request_up: whether one is.
func lead_pick(leads: int, request_up: bool) -> int:
	if request_up and lead_dice.randf() < REQUEST_CHANCE:
		counts["leads"] = int(counts.get("leads", 0)) + 1
		return -1
	if leads > 0 and lead_dice.randf() < LEAD_CHANCE:
		counts["leads"] = int(counts.get("leads", 0)) + 1
		return lead_dice.randi_range(0, leads - 1)
	return -2


## Now and then (every MUSIC_EVERY game minutes, at MUSIC_CHANCE): a tune to put under what's
## happening (the desk's BGM 선곡, bar/bgm_desk.gd), "" for none; never while one's playing.
func music_due(minutes: float, playing: bool) -> String:
	if minutes < music_next or minutes >= give_up_at:
		return ""
	music_next = minutes + MUSIC_EVERY
	if playing or music_dice.randf() >= MUSIC_CHANCE:
		return ""
	var tunes := Tunes.TUNES.keys()
	tunes.sort()
	counts["music"] = int(counts["music"]) + 1
	return str(tunes[music_dice.randi_range(0, tunes.size() - 1)])


## Now and then (every SFX_EVERY game minutes, at SFX_CHANCE): one of the soundboard's effects
## to fire over what's happening (bar/soundboard.gd, SoundCues.SOUNDBOARD), "" for none.
func sfx_due(minutes: float) -> String:
	if minutes < sfx_next or minutes >= give_up_at:
		return ""
	sfx_next = minutes + SFX_EVERY
	if sfx_dice.randf() >= SFX_CHANCE:
		return ""
	counts["sfx"] = int(counts["sfx"]) + 1
	return str(SoundCues.SOUNDBOARD[sfx_dice.randi_range(0, SoundCues.SOUNDBOARD.size() - 1)])


## Now and then (every REPLAY_EVERY game minutes, at REPLAY_CHANCE): whether to press the desk's
## replay button (bar/replays.gd).
func replay_due(minutes: float) -> bool:
	if minutes < replay_next or minutes >= give_up_at:
		return false
	replay_next = minutes + REPLAY_EVERY
	if sfx_dice.randf() >= REPLAY_CHANCE:
		return false
	counts["replays"] = int(counts["replays"]) + 1
	return true


## Now and then (every MENU_EVERY game minutes, at MENU_CHANCE): whether to open the menu board
## (ui/menu_board.gd), as a player clicking it would. Counted.
func menu_due(minutes: float) -> bool:
	if minutes < menu_next or minutes >= give_up_at:
		return false
	menu_next = minutes + MENU_EVERY
	if menu_dice.randf() >= MENU_CHANCE:
		return false
	counts["menu"] = int(counts["menu"]) + 1
	return true


## A line's just been said: whether to pin it (worth: worth keeping, PinCut.worth_keeping).
func pins_it(worth: bool = false) -> bool:
	if int(counts["pins"]) >= MOST_PINS or dice.randf() >= (PIN_WORTH_CHANCE if worth else PIN_ORDINARY_CHANCE):
		return false
	counts["pins"] = int(counts["pins"]) + 1
	return true


## A big moment's line: always pinned, past MOST_PINS too (the desk keeps three, the oldest
## dropping), as it's the best a cut can have. Counted.
func pins_moment() -> bool:
	counts["pins"] = int(counts["pins"]) + 1
	return true


## 3am: the next-episode teaser's switch (rules/next_time.gd): bait about as often as the
## writers would, played straight otherwise. Counted.
func teaser_switch() -> String:
	var flipped := "bait" if teaser_dice.randf() < NextTime.WRITERS_BAIT else "straight"
	counts["teaser"] = flipped
	return flipped


## An edit's offered (spins: how many): the spin to air (0 is the AI's own), or -1 to leave it.
func spin_for(spins: int) -> int:
	if spins <= 0 or dice.randf() >= SPIN_CHANCE:
		return -1
	counts["spins"] = int(counts["spins"]) + 1
	return dice.randi_range(0, spins - 1)


## A new bar's production meeting (rules/setup_choices.gd): each choice left as the game's pick
## or, half the time, one of the others; the show always starts on the phone stream (a batch
## climbs the ladder). The owner's kind's picked before they're invented, so they're never recast.
func setup_choices() -> Dictionary:
	var chosen := SetupChoices.defaults()
	chosen["relation"] = _maybe(SetupChoices.RELATIONS.keys(), "")
	chosen["owner"]["gender"] = _maybe(SetupChoices.OWNER_GENDERS.keys(), "")
	chosen["owner"]["age"] = _maybe([""] + SetupChoices.OWNER_AGE_BANDS, "")
	chosen["owner"]["type"] = _maybe([""] + SetupChoices.OWNER_TYPES.keys(), "")
	for part in SetupChoices.LOOK_PARTS:
		chosen["look"][part] = _maybe([""] + SetupChoices.look_options(part), "")
	var season := season_choices()
	chosen["episodes"] = season["episodes"]
	chosen["content"] = season["content"]
	return chosen


## The meeting at a new season (3am after a finale), or a new bar's: the season's length and
## the content setting.
func season_choices() -> Dictionary:
	var content := ContentSetting.DEFAULT
	var roll := setup_dice.randf()
	for level in ContentSetting.ORDER:
		roll -= float(CONTENT_WEIGHTS[level])
		if roll < 0.0:
			content = level
			break
	return {"episodes": _maybe(SetupChoices.SEASON_LENGTHS, SetupChoices.DEFAULT_LENGTH), "content": content}


## One of choices half the time (SETUP_CHANCE), otherwise the game's pick (kept).
func _maybe(choices: Array, kept: Variant) -> Variant:
	if setup_dice.randf() >= SETUP_CHANCE:
		return kept
	return choices[setup_dice.randi_range(0, choices.size() - 1)]


## In the edit suite before the night: who to book (offer: visit.gd _booking_offer), as the
## booking panel's key ("" nobody, "regular:<id>", "star:<id>", "own"), and for its own star
## [name, famous for, gender]. A regular not likely in anyway first. Counted.
func booking_choice(offer: Dictionary) -> Dictionary:
	var chosen := {"key": "", "own": []}
	if booking_dice.randf() < BOOK_CHANCE:
		var regulars: Array = offer.get("regulars", [])
		var stars_ok := str(offer.get("star_wait", "")) == ""
		if stars_ok and (regulars.is_empty() or booking_dice.randf() < STAR_CHANCE):
			if booking_dice.randf() < OWN_STAR_CHANCE:
				chosen["key"] = "own"
				chosen["own"] = OWN_STARS[booking_dice.randi_range(0, OWN_STARS.size() - 1)]
			else:
				var stars: Array = offer.get("stars", Guests.STARS)
				chosen["key"] = "star:%s" % str(stars[booking_dice.randi_range(0, stars.size() - 1)]["id"])
		elif not regulars.is_empty():
			var away: Array = regulars.filter(func(r): return not bool(r.get("due", false)))
			var from: Array = away if not away.is_empty() else regulars
			chosen["key"] = "regular:%s" % str(from[booking_dice.randi_range(0, from.size() - 1)]["id"])
	counts["booked"] = str(chosen["key"]).get_slice(":", 0)
	return chosen


## The next day, as the bar opens: whether to step in and cut last night's episode.
func steps_in() -> bool:
	return dice.randf() < STEP_IN_CHANCE


## In the edit suite: what to pick. titles: how many the writers drafted (0: none to pick
## from); options: the cliffhangers the night can answer; scenes: how many could be ticked.
## {"title": k or -1 (leave it), "cliffhanger": k (0: the writers', then the game's), "scenes": [k...],
## "from": "strip" or "list" (where it ticks them), "filter": a kind of scene to show first, or ""}.
## Never its own words (a player's own title or teaser can't be checked against the night).
func cut_choices(titles: int, options: int, scenes: int) -> Dictionary:
	var chosen := {"title": dice.randi_range(0, titles - 1) if titles > 0 else -1, "cliffhanger": dice.randi_range(0, options), "scenes": []}
	if scenes > 0 and dice.randf() < SCENES_CHANCE:
		var all: Array = range(scenes)
		for _k in mini(dice.randi_range(1, 3), scenes):
			chosen["scenes"].append(all.pop_at(dice.randi_range(0, all.size() - 1)))
	chosen["from"] = "strip" if dice.randf() < STRIP_CHANCE else "list"
	chosen["filter"] = FILTERS[dice.randi_range(0, FILTERS.size() - 1)] if scenes > 0 and dice.randf() < FILTER_CHANCE else ""
	counts["cut"] = {"title": chosen["title"], "cliffhanger": chosen["cliffhanger"], "scenes": chosen["scenes"].size(), "from": chosen["from"], "filter": chosen["filter"]}
	return chosen
