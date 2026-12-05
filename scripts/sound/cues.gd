class_name SoundCues
## The cue table: which sound goes with what happens, and how it's mixed. Every sound is
## made in code (`Ambience.make`), on one of two sliders: the tent's (Ambience.SOUNDS: the
## scene's one-offs, under the weather's muffling) or Effects (Ambience.STINGS: the TV's
## stings, the reactions and the desk's clicks, straight to the speakers). What happens names
## its sound in its own table: a caption kind's "sound" (Captions.CAPTIONS, a PD card's in its
## `plant_<card>` caption), a reaction's (Captions.REACTIONS), a night event's here (EVENTS).
## A new sound is an entry here (how it's mixed) and one in `Ambience.make` (how it's made).
## The game says what happened (Ambience.cue); this decides whether it's heard and how.

const Captions = preload("res://scripts/rules/captions.gd")
const Plants = preload("res://scripts/rules/plants.gd")
const CardSounds = preload("res://scripts/sound/card_sounds.gd")

## Each Effects sound: its place in the pecking order (rank: a sound never cuts in over a
## louder-ranked one still playing, and cuts off a lower-ranked one), and how far the tent
## and the music dip under it while it plays (duck, dB). 3: the big moments (an emergency, a
## shock, thunder); 2: the reactions; 1: the captions' stings; 0: the desk's clicks and the
## show's theme (outside the pecking order: always heard, never cutting anything off).
const MIX := {
	"siren": {"rank": 3, "duck": 9.0}, "dun": {"rank": 3, "duck": 9.0}, "thunder": {"rank": 3, "duck": 9.0},
	"sad": {"rank": 2, "duck": 7.0}, "boing": {"rank": 2, "duck": 6.0},
	"ding": {"rank": 1, "duck": 4.0}, "sparkle": {"rank": 1, "duck": 4.0}, "whoosh": {"rank": 1, "duck": 4.0},
	"pop": {"rank": 1, "duck": 4.0}, "nyang": {"rank": 1, "duck": 4.0},
	"click": {"rank": 0, "duck": 0.0},
	"card_slap": {"rank": 0, "duck": 0.0},
	# The TV pops (sound/tv_sounds.gd): the captions' own stings, and the reactions' (rank 2).
	"tv_bustle": {"rank": 1, "duck": 4.0}, "tv_cricket": {"rank": 1, "duck": 8.0}, "tv_bell": {"rank": 1, "duck": 4.0},
	"tv_curious": {"rank": 1, "duck": 4.0}, "tv_shutter_down": {"rank": 1, "duck": 4.0}, "tv_piano": {"rank": 1, "duck": 5.0},
	"tv_heartbeat": {"rank": 1, "duck": 5.0}, "tv_tiptoe": {"rank": 1, "duck": 4.0}, "tv_kaching": {"rank": 1, "duck": 4.0},
	"tv_levelup": {"rank": 1, "duck": 4.0}, "tv_mic": {"rank": 1, "duck": 4.0}, "tv_fanfare": {"rank": 1, "duck": 5.0},
	"tv_handbell": {"rank": 1, "duck": 4.0}, "tv_fanfare_big": {"rank": 2, "duck": 6.0}, "tv_munch": {"rank": 1, "duck": 4.0},
	"tv_coins": {"rank": 1, "duck": 4.0}, "tv_claps": {"rank": 1, "duck": 4.0}, "tv_owl": {"rank": 1, "duck": 5.0},
	"tv_lonely": {"rank": 1, "duck": 5.0}, "tv_cheers": {"rank": 1, "duck": 4.0}, "tv_cap": {"rank": 1, "duck": 4.0},
	"tv_slaps": {"rank": 1, "duck": 4.0}, "tv_titanic": {"rank": 1, "duck": 4.0}, "tv_tick": {"rank": 1, "duck": 4.0}, "tv_bleep": {"rank": 1, "duck": 6.0},
	"tv_dugeun": {"rank": 2, "duck": 6.0}, "tv_harp": {"rank": 2, "duck": 6.0}, "tv_caw": {"rank": 2, "duck": 8.0}, "tv_thwack": {"rank": 2, "duck": 6.0},  # (the desk's, as the click)
	"tv_trombone": {"rank": 2, "duck": 7.0},
	# The screens' (SCREENS): outside the pecking order, as the clicks, the big ones dipping the rest.
	"screen_rung_up": {"rank": 0, "duck": 6.0}, "screen_drumroll": {"rank": 0, "duck": 5.0}, "screen_reveal": {"rank": 0, "duck": 6.0},
	"screen_bump": {"rank": 0, "duck": 0.0}, "screen_peak": {"rank": 0, "duck": 3.0}, "screen_page": {"rank": 0, "duck": 0.0},
	"screen_stamp": {"rank": 0, "duck": 0.0}, "screen_shutter": {"rank": 0, "duck": 0.0}, "screen_post": {"rank": 0, "duck": 0.0},
	"screen_comment": {"rank": 0, "duck": 0.0}, "screen_tape": {"rank": 0, "duck": 0.0}, "screen_clock": {"rank": 0, "duck": 2.0},
	"screen_pin": {"rank": 0, "duck": 0.0}, "screen_refused": {"rank": 0, "duck": 0.0},
	"theme": {"rank": 0, "duck": 6.0}, "bumper": {"rank": 0, "duck": 6.0},  # (music: under the stings, never cutting one off)
}

## Real seconds at least between two Effects sounds (a second one within it waits the rest,
## as captions wait their gap, unless it outranks the first).
const EFFECT_GAP := 0.25
## Real seconds at least before the same sound again (the same sting twice in a row is noise).
const SAME_GAP := 0.9
## Longest a sound waits for its gap before it's dropped instead.
const MOST_WAIT := 0.6
## How long the tent and music take to come back up after a sting (real seconds).
const DUCK_RELEASE := 0.5

## Each night event's sound in the tent (bar/night_events.gd KINDS): the one-offs it plays,
## each with its pitch, its delay (real seconds) and how often (chance); [] for none (yet:
## SOUND.md has what each wants). Its TV caption, if it gets one, has its own sting.
const EVENTS := {
	"arrived": [{"sound": "steps"}], "walked_on": [],  # (walking up: in the wet, an umbrella shaken off too, Ambience)
	"sat_down": [{"sound": "scrape", "delay": 1.0}],  # pulling up a stool
	"greeted": [], "ordered": [{"sound": "ladle", "delay": 1.5, "chance": 0.35}],  # (now and then, the ladle in the odeng pot)
	"drinks_poured": [{"sound": "pour"}, {"sound": "clink", "delay": 0.8}],
	"stove_backed": [{"sound": "pan", "delay": 0.3}],  # (a pan on the ring)
	"dish_served": [{"sound": "clink", "pitch": 0.55}, {"sound": "chopsticks", "delay": 0.7, "chance": 0.6}],  # a bowl set down, the chopsticks picked up
	"paid": [{"sound": "cash"}, {"sound": "scrape", "pitch": 0.9, "delay": 0.5}],
	"left": [{"sound": "steps", "pitch": 0.95, "delay": 0.6}],  # (walking off)
	"chat_started": [], "chat_continued": [], "joined_chat": [], "owner_joined": [],
	"cat_moved": [{"sound": "meow", "chance": 0.2}, {"sound": "chirp", "chance": 0.15}],
	"became_regular": [], "friendlier": [], "big_moment": [], "dawn": [], "last_orders": [],
	"cat_stole": [{"sound": "meow"}],
	"closed_early": [], "first_snow": [], "cheered_on": [], "table_game": [], "table_game_offered": [],
	"cliffhanger_answered": [], "guest_revealed": [], "request_followed": [], "callback": [], "replay": [], "weather_turned": [], "menu_changed": [], "camera_on": [], "camera_off": [], "plant_played": [],
	"saved_for_them": [], "bill_fight": [], "dozed_off": [], "drunk_call": [], "piggyback": [], "owner_noticed_camera": [], "owner_on_camera": [],
	"cat_kept": [{"sound": "purr", "delay": 0.5}], "cat_fed": [{"sound": "purr", "delay": 1.0}],
	"cat_answered": [{"sound": "meow"}],
	"cat_ignored": [],  # (the cat ignoring them is the joke)
}

## Songs as reactions: a night event that brings its own tune in over the night's music
## (Music.over, a tune in sound/tunes.gd), the music handing back when it's done. A PD's card
## by "card:<card>" (its plant_played event); "when": only if what it's about says so (the
## round's variant). "why" is for the log.
## The PD's soundboard (효과음, hyogwaeum: sound effects): K-TV's effects the PD can fire over
## the moment from the mixing desk (sound step 2 puts the buttons there): the crow's caw for an
## awkward silence, a ding, 띠용's spring, the sad trombone.
const SOUNDBOARD := ["tv_caw", "ding", "boing", "tv_trombone"]

## The screens' sounds (Ambience.screen): what plays each, for the sound list and the log.
const SCREENS := {
	"screen_rung_up": "the season's page, when the show moves up a rung",
	"tv_trombone": "the season's page, when the show goes down a rung; the NG reel at 3am (and the PD's soundboard)",
	"tv_fanfare_big": "the season's page, when the show stays where it is",
	"screen_drumroll": "the ratings coming at 3am, as the diary page opens",
	"screen_reveal": "the ratings revealed at 3am",
	"screen_bump": "the desk's minute ratings: a bump",
	"screen_peak": "the desk's minute ratings: the night's peak so far",
	"screen_page": "the diary: a page turning (the book's pages, the 3am page)",
	"screen_stamp": "the diary: its stamp thunked down; a replay's freeze (정지) and the NG reel's NG",
	"screen_shutter": "the diary's polaroids, a click each; the casting photos (recasting a regular)",
	"screen_post": "the Dalbam posts at 3am: a blip for each",
	"screen_comment": "the viewers' comments at 3am: a tick as each scrolls in",
	"screen_tape": "the edit suite: the tape deck's keys (opening it, each pick, the cut)",
	"screen_clock": "the edit waiting on the PD: \"the PD could step in\"",
	"screen_pin": "pinning a line for the episode; a write-in kept for later",
	"screen_refused": "a write-in the show won't air",
	"card_slap": "a write-in played: the card slapped down (as any card)",
	"tv_bleep": "a sworn word bleeped on air (삐—), as its bubble goes up",
}

const SONGS := {
	"cat_stole": {"tune": "can_can", "why": "the cat's theft"},
	"card:hidden_camera": {"tune": "mountain_king", "why": "the hidden-camera prank"},
	"card:round_on": {"tune": "happy_birthday", "when": "birthday", "why": "a round for a birthday"},
}


## A night event's song (SONGS), {} for none.
static func song_for(kind: String, facts: Dictionary = {}) -> Dictionary:
	var key := ("card:" + str(facts.get("card", ""))) if kind == "plant_played" else kind
	var song: Dictionary = SONGS.get(key, {})
	if song.has("when") and not str(facts.get("what", "")).contains(str(song["when"])):
		return {}
	return song


## A caption kind's sting.
static func for_caption(kind: String) -> String:
	return str(Captions.CAPTIONS.get(kind, {}).get("sound", ""))


## A reaction's sting (Captions.REACTIONS' mood).
static func for_reaction(mood: String) -> String:
	return str(Captions.REACTIONS.get(mood, {}).get("sound", ""))


## A PD card's sound: its caption's (the first snow has its own caption, as it falls).
static func for_card(card: String) -> String:
	return for_caption("plant_" + card) if Captions.CAPTIONS.has("plant_" + card) else for_caption(card)


## A PD card's own sound in the scene as it's played (its "sound" in Plants.CARDS; the
## sponsor's card: that sponsor's jingle, from what's on the table), "" for none.
static func card_sound(card: String, what: String = "") -> String:
	var sound := str(Plants.CARDS.get(card, {}).get("sound", ""))
	if sound != "sponsor":
		return sound
	for id in Plants.SPONSORS:
		if str(Plants.SPONSORS[id]["what"]) == what:
			return CardSounds.for_card(card, str(id))
	return CardSounds.for_card(card, str(Plants.SPONSORS.keys()[0]))


## Whether an Effects sound is heard now, and when. now: real seconds; playing: the Effects
## sounds still sounding [{"sound", "rank", "at", "until"}]; last_at: each sound's last start.
## Returns {"play": bool, "why": "" | "busy" (a louder-ranked one's playing) | "repeat" (the
## same again too soon) | "gap" (it would have waited too long), "delay": seconds to wait,
## "cut": the indices in playing it cuts off (lower-ranked)}.
static func admit(sound: String, now: float, playing: Array, last_at: Dictionary) -> Dictionary:
	var rank := int(MIX.get(sound, {}).get("rank", 1))
	if rank == 0:
		return {"play": true, "why": "", "delay": 0.0, "cut": []}  # (a click's never held up or dropped)
	if rank > 0 and last_at.has(sound) and now - float(last_at[sound]) < SAME_GAP:
		return {"play": false, "why": "repeat", "delay": 0.0, "cut": []}
	var cut: Array = []
	var latest := -INF
	for i in playing.size():
		var other: Dictionary = playing[i]
		if float(other["until"]) <= now:
			continue
		var theirs := int(other["rank"])
		if theirs > rank:
			return {"play": false, "why": "busy", "delay": 0.0, "cut": []}
		if theirs < rank:
			cut.append(i)
		else:
			latest = maxf(latest, float(other["at"]))
	var delay := maxf(0.0, latest + EFFECT_GAP - now) if rank > 0 else 0.0
	if delay > MOST_WAIT:
		return {"play": false, "why": "gap", "delay": 0.0, "cut": []}
	return {"play": true, "why": "", "delay": delay, "cut": cut}


## How far down (dB, 0 or less) the tent and music are now, under a sting that ducks them by
## depth until `until` (real seconds), coming back up over DUCK_RELEASE after.
static func duck_db(now: float, until: float, depth: float) -> float:
	if depth <= 0.0 or now >= until + DUCK_RELEASE:
		return 0.0
	if now <= until:
		return -depth
	return -depth * (1.0 - (now - until) / DUCK_RELEASE)


## The bus the tent and the music both play into, so a sting can dip them together. Made
## before either's own (a bus only sends to one before it in Godot's list).
static func under_bus() -> int:
	return bus("Under", "Master", [], 1)


## A bus by its name: found, or made (at the end of Godot's list, or at `at`), sending into
## send_to, with its effects added as it's made (each [effect, on]). Every sound's bus is made
## this way: the tent's, the effects', the music's, the voices'.
static func bus(bus_name: String, send_to: String, effects: Array = [], at: int = -1) -> int:
	var index := AudioServer.get_bus_index(bus_name)
	if index == -1:
		AudioServer.add_bus(at)
		index = at if at >= 0 else AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, send_to)
		for each in effects:
			AudioServer.add_bus_effect(index, each[0])
			AudioServer.set_bus_effect_enabled(index, AudioServer.get_bus_effect_count(index) - 1, bool(each[1]))
	return index
