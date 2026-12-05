extends RefCounted
## Voices: babble (with Reading pauses off; PLAN's Voices), and each person's AI voice (with them on). Animal Crossing-style syllables as each line comes
## up, a voice for each person from the facts the game owns: gender and age set the pitch, their
## speech style ("quick and teasing", "dry, tired") the pace and how breathy or loud, a roll from
## their name (or regular's id) a little of their own; tonight's mood and drink shift it. A
## line's words set its rhythm: a syllable for each vowel sound, a gap between words, a pause at
## a comma and a longer one at a full stop, and up at a question mark. Who's heard: the camera
## decides, as it decides what airs (the user's call, 3 Dec): the people on camera at full, the
## wide shot (nobody followed) a little under, everyone else a murmur.
## The sound's made and played by sound/babble.gd, from one syllable per vowel
## (sound/voice_sounds.gd), pitched to each voice. The AI voice (sound/spoken.gd, MOSS-TTS-Nano):
## one of the clips in voices/clips/ it copies, from the same facts and roll (spoken), kept in the
## same voice (a regular's saved with them), its speed the Voice speed setting nudged by the
## babble's pace tonight (spoken_speed), and every
## line said, the camera deciding only how loud (spoken_db: never a murmur, the user's -8dB).
## (Part of the game's rules: pure functions and the tables they use, with any dice rolls
## passed in, so they can be tested on their own. See ARCHITECTURE.md.)

## The syllables' own pitch (Hz): a voice plays them faster or slower to reach its own.
const REFERENCE_HZ := 160.0
## A speaking voice's pitch (Hz) by gender: a man's, a woman's, anyone else's in between.
const PITCH := {"man": 118.0, "woman": 210.0}
const PITCH_OTHER := 160.0
## Age: the young a little higher, the old lower (a woman's drops more), from these ages.
const YOUNG_UNDER := 25
const YOUNG_LIFT := 1.06
const OLD_FROM := 60
const OLD_DROP := {"man": 0.9, "woman": 0.86}
## A person's own: up to this much either way, from their roll.
const OWN_PITCH := 0.08
const OWN_PACE := 0.06
## Syllables a second, ordinary talk; the old a little slower.
const PACE := 7.0
const OLD_PACE := 0.88
## Speech styles' words (the AI's and the game's: "quick and teasing", "gruff, few words") and
## what they do: quicker or slower, louder or softer (dB).
const QUICK := ["quick", "fast", "teasing", "chatty", "excited", "bubbly", "energetic", "rapid", "brisk", "breathless", "lively", "cheerful", "loud", "nervous"]
const SLOW := ["slow", "tired", "calm", "gruff", "measured", "gentle", "deliberate", "drawl", "drawling", "patient", "dry", "few words", "quiet", "soft", "weary", "sleepy"]
const LOUD := ["loud", "booming", "brash", "boisterous", "bold"]
const SOFT := ["soft", "quiet", "gentle", "whisper", "murmur", "shy", "timid"]
const QUICKER := 1.18
const SLOWER := 0.86
const LOUDER := 2.5
const SOFTER := -3.0
## Tonight: a mood's words that hurry a voice and lift it, or slow and lower it.
const UP_MOODS := ["nervous", "anxious", "excited", "happy", "giddy", "thrilled", "jittery", "restless", "elated", "celebrating"]
const DOWN_MOODS := ["sad", "tired", "worn", "down", "gloomy", "heartbroken", "exhausted", "low", "defeated", "glum", "lonely", "grieving"]
const UP := {"pace": 1.1, "pitch": 1.04}
const DOWN := {"pace": 0.88, "pitch": 0.95}
## Drink: from TIPSY drinks, each one more a little slower and wobblier, to a point.
const TIPSY := 2
const DRINK_PACE := 0.96
const DRINK_WOBBLE := 0.03
const WOBBLE := 0.04  # how far each syllable's pitch strays either way, sober
const WOBBLE_MOST := 0.14
## A line's rhythm, in syllable lengths: a word's gap after it, a comma's pause, a full stop's.
const WORD_GAP := 0.35
const COMMA_PAUSE := 2.5
const STOP_PAUSE := 3.5
const QUESTION_LIFT := 1.18  # the last syllable before a question mark, up
const STRESS_DB := 2.0  # a word's first syllable, a little louder
const WORD_MOST := 3  # syllables a word, at most
const MOST := 20  # syllables a line, at most: a long line's babble stops (its bubble carries on)
## How loud, by the camera (dB): on camera, the wide shot (nobody followed), off camera.
const ON_CAMERA_DB := 0.0
const WIDE_DB := -5.0
const MURMUR_DB := -16.0
## The AI voices: the clips (voices/clips/, made by tools/make_voice_clips.py) MOSS-TTS-Nano copies a
## person's voice from, by gender and age (young under SPOKEN_MID_FROM, old from SPOKEN_OLD_FROM: the
## old clips lowered a little), and a soft or shy speech style a breathier one.
const SPOKEN := {
	"woman": {"young": ["woman_young_1", "woman_young_2"], "mid": ["woman_mid_1", "woman_mid_2", "woman_mid_3"], "old": ["woman_old_1", "woman_old_2"]},
	"man": {"young": ["man_young_1", "man_young_2"], "mid": ["man_mid_1", "man_mid_2", "man_mid_3"], "old": ["man_old_1", "man_old_2"]},
}
const SPOKEN_SOFT := {"woman": "woman_young_soft", "man": "man_young_soft"}  # (not for the old: their clips are lowered)
const SPOKEN_MID_FROM := 35
const SPOKEN_OLD_FROM := 55
const SPOKEN_PACE := [0.9, 1.1]  # a person's own pace on the Voice speed, at least and at most
## The Voice speed setting (Options, Sound), as a podcast app has it; the user's, 1.5×, the default.
const VOICE_SPEEDS := [1.0, 1.25, 1.5]  # (2x went, 5 Dec: the user didn't like it, and MOSS can't keep up with it on this PC)
const VOICE_SPEED := 1.5
## How loud an AI voice is off camera (dB): every line's said, so it's turned down, never a murmur.
const SPOKEN_OFF_CAMERA_DB := -8.0
## The vowels the syllables come in (sound/voice_sounds.gd, one each: Synth.VOWELS).
const VOWELS := ["a", "e", "i", "o", "u", "eo", "eu"]


## A person's voice, from their facts: person {"gender", "age" (or "age_range": "30s"),
## "speech_style"}; roll from 0 to 1, their own (Voices.roll_for). Returns {"pitch" (Hz),
## "pace" (syllables a second), "db", "wobble", "kind" (in words, for the notes)}.
static func of(person: Dictionary, roll: float) -> Dictionary:
	var gender := str(person.get("gender", ""))
	var age := age_of(person)
	var hz := float(PITCH.get(gender, PITCH_OTHER))
	var pace := PACE
	if age > 0 and age < YOUNG_UNDER:
		hz *= YOUNG_LIFT
	elif age >= OLD_FROM:
		hz *= float(OLD_DROP.get(gender, 0.88))
		pace *= OLD_PACE
	var style := str(person.get("speech_style", "")).to_lower()
	var quick := _has_any(style, QUICK)
	var slow := _has_any(style, SLOW)
	if quick and not slow:
		pace *= QUICKER
	elif slow and not quick:
		pace *= SLOWER
	var db := 0.0
	if _has_any(style, LOUD):
		db += LOUDER
	elif _has_any(style, SOFT):
		db += SOFTER
	# Their own: the roll spread both ways, pitch and pace from different ends of it.
	hz *= 1.0 + OWN_PITCH * (roll * 2.0 - 1.0)
	pace *= 1.0 + OWN_PACE * (fmod(roll * 7.0, 1.0) * 2.0 - 1.0)
	var words := PackedStringArray([gender if gender != "" else "someone", ("%ds" % (int(age / 10.0) * 10)) if age > 0 else ""])
	if quick != slow:
		words.append("quick" if quick else "slow")
	return {"pitch": snappedf(hz, 0.1), "pace": snappedf(pace, 0.01), "db": db, "wobble": WOBBLE,
		"kind": " ".join(Array(words).filter(func(w): return w != "")), "spoken": spoken(person, roll)}


## A person's AI voice: the clip it's copied from (SPOKEN, by gender and age band; a soft or shy
## speaker under SPOKEN_OLD_FROM the soft one; anyone else a woman's or a man's by the roll), the
## same every time for the same roll. (An age unknown counts as mid.)
static func spoken(person: Dictionary, roll: float) -> String:
	var gender := str(person.get("gender", ""))
	if not SPOKEN.has(gender):
		gender = "woman" if fmod(roll * 13.0, 1.0) < 0.5 else "man"
	var age := age_of(person)
	var band := "mid"
	if age > 0 and age < SPOKEN_MID_FROM:
		band = "young"
	elif age >= SPOKEN_OLD_FROM:
		band = "old"
	if band != "old" and _has_any(str(person.get("speech_style", "")).to_lower(), SOFT):
		return SPOKEN_SOFT[gender]
	var clips: Array = SPOKEN[gender][band]
	return clips[int(roll * clips.size()) % clips.size()]


## Every clip a voice can be copied from (for the check that each is made).
static func spoken_clips() -> Array:
	var out: Array = SPOKEN_SOFT.values()
	for gender in SPOKEN:
		for band in SPOKEN[gender]:
			out += SPOKEN[gender][band]
	return out


## The Voice speed setting as one of VOICE_SPEEDS: the nearest (a 2x saved before it went: 1.5x).
static func speed_offered(setting: Variant) -> float:
	var best := VOICE_SPEED
	for speed in VOICE_SPEEDS:
		if absf(float(speed) - float(setting)) < absf(best - float(setting)):
			best = float(speed)
	return best


## The AI voice's speed: the Voice speed setting, nudged by their own pace tonight (the babble's:
## their style, age, mood and drink, Voices.tonight) against ordinary talk, within SPOKEN_PACE.
static func spoken_speed(voice_tonight: Dictionary, voice_speed: float = VOICE_SPEED) -> float:
	var own := clampf(float(voice_tonight.get("pace", PACE)) / PACE, SPOKEN_PACE[0], SPOKEN_PACE[1])
	return snappedf(voice_speed * own, 0.01)


## How loud an AI voice is (dB), by the camera: as camera_db, but off camera SPOKEN_OFF_CAMERA_DB.
static func spoken_db(speaker_on: bool, listener_on: bool, anyone: bool) -> float:
	var db := camera_db(speaker_on, listener_on, anyone)
	return SPOKEN_OFF_CAMERA_DB if db == MURMUR_DB else db


## A person's age: "age", or the start of "age_range" ("30s": 30), or 0 if neither says.
static func age_of(person: Dictionary) -> int:
	if person.has("age"):
		return int(person["age"])
	var range_text := str(person.get("age_range", ""))
	return int(range_text.to_int()) if range_text.to_int() > 0 else 0


## Their own roll, from 0 to 1: the same every time for the same key (a regular's id, or a name).
static func roll_for(key: String) -> float:
	return float(absi(hash(key)) % 10000) / 10000.0


## A voice tonight: mood (their mood's words, "worn out") hurrying or slowing it, and drinks (how
## many they've had) slowing it and making it wobble.
static func tonight(voice: Dictionary, mood: String, drinks: int) -> Dictionary:
	var out := voice.duplicate()
	var said := mood.to_lower()
	var shift: Dictionary = UP if _has_any(said, UP_MOODS) else (DOWN if _has_any(said, DOWN_MOODS) else {})
	if not shift.is_empty():
		out["pitch"] = snappedf(float(out["pitch"]) * float(shift["pitch"]), 0.1)
		out["pace"] = snappedf(float(out["pace"]) * float(shift["pace"]), 0.01)
	var over := maxi(drinks - TIPSY + 1, 0)
	if over > 0:
		out["pace"] = snappedf(float(out["pace"]) * pow(DRINK_PACE, mini(over, 4)), 0.01)
		out["wobble"] = minf(float(out["wobble"]) + DRINK_WOBBLE * over, WOBBLE_MOST)
	return out


## A line's syllables, in order: each {"vowel" (VOWELS), "after" (syllable lengths till the next:
## 1, more after a word, a comma or a full stop), "lift" (its pitch, times: up before a question
## mark), "db" (louder on a word's first)}. A syllable for each run of vowels in a word (Hangul:
## each block), WORD_MOST a word and MOST a line at most.
static func syllables(text: String) -> Array:
	var out: Array = []
	var regex := RegEx.create_from_string("[A-Za-z']+|[\\x{AC00}-\\x{D7A3}]+|[,;:\\x{2014}-]|[.!?\\x{2026}]+")
	for found in regex.search_all(text):
		var token := found.get_string()
		if token in [",", ";", ":", "-", "—"]:
			if not out.is_empty():
				out[-1]["after"] = float(out[-1]["after"]) + COMMA_PAUSE
			continue
		if token[0] in [".", "!", "?", "…"]:
			if not out.is_empty():
				out[-1]["after"] = float(out[-1]["after"]) + STOP_PAUSE
				if token.contains("?"):
					out[-1]["lift"] = QUESTION_LIFT
			continue
		if out.size() >= MOST:
			break
		var vowels := _vowels_of(token)
		for k in vowels.size():
			if out.size() >= MOST:
				break
			out.append({"vowel": vowels[k], "after": 1.0 + (WORD_GAP if k == vowels.size() - 1 else 0.0), "lift": 1.0, "db": STRESS_DB if k == 0 else 0.0})
	return out


## A word's syllables' vowels (VOWELS): each run of vowels in it ("eo" and "eu" as themselves,
## y as i; a silent e at the end not one), or for Hangul one a block, picked from the block;
## WORD_MOST at most, one at least.
static func _vowels_of(word: String) -> Array:
	var vowels: Array = []
	if word.unicode_at(0) >= 0xAC00:
		for k in mini(word.length(), WORD_MOST):
			@warning_ignore("integer_division")
			var vowel_jamo := (word.unicode_at(k) - 0xAC00) / 28 % 21  # (a block's vowel, 0 to 20)
			vowels.append(VOWELS[vowel_jamo % VOWELS.size()])
		return vowels
	var lower := word.to_lower()
	if lower.length() > 1 and lower.begins_with("y"):
		lower = lower.substr(1)  # (a y before a vowel's a consonant: "you", "yes")
	var regex := RegEx.create_from_string("[aeiouy]+")
	var runs := regex.search_all(lower)
	if runs.size() > 1 and lower.ends_with("e") and runs[-1].get_string() == "e":
		runs.remove_at(runs.size() - 1)  # (a silent e: "are", "fine", "pipe")
	for found in runs:
		var run := found.get_string()
		if run.begins_with("eo"):
			vowels.append("eo")
		elif run.begins_with("eu"):
			vowels.append("eu")
		else:
			vowels.append({"a": "a", "e": "e", "i": "i", "y": "i", "o": "o", "u": "u"}[run[0]])
		if vowels.size() >= WORD_MOST:
			break
	if vowels.is_empty():
		vowels.append("eu")  # (a word with no vowels: "hmm", "pss")
	return vowels


## How loud a line's babble is (dB), by the camera: speaker_on / listener_on (the camera's on
## them: followed, or whoever the followed cat's with, or the owner when followed), and anyone
## (the camera's on someone at all; not: the wide shot).
static func camera_db(speaker_on: bool, listener_on: bool, anyone: bool) -> float:
	if speaker_on or listener_on:
		return ON_CAMERA_DB
	return MURMUR_DB if anyone else WIDE_DB


## Which: "on camera", "the wide shot" or "murmured" (for the counts), from camera_db's.
static func heard_as(db: float) -> String:
	if db >= ON_CAMERA_DB:
		return "on camera"
	return "the wide shot" if db >= WIDE_DB else "murmured"


static func _has_any(text: String, words: Array) -> bool:
	return words.any(func(w): return text.contains(str(w)))
