extends RefCounted
## Each line heard: with Reading pauses on, said in the speaker's AI voice (MOSS-TTS-Nano, a local
## voice model that speaks Korean too, through sound/spoken.gd), the camera deciding only how loud
## (Voices.spoken_db: off camera turned down, never a murmur); else babbled (sound/babble.gd) in
## their voice tonight, as loud as the camera says (Voices.camera_db). The tent takes turns already
## (its _wait_for_reader), so voices never talk over each other: a line's voice is asked for while
## it waits its turn (voice_ahead), waited for a moment once its turn comes (voice_ready), and said
## with its bubble (babble_line); the next line waits till it's said. Babbled when the voices aren't
## on, aren't ready, or a line isn't made in time. Each person's voice tonight is made the first
## time they speak (a regular's and the owner's kept for good). The tent's scene says the lines and
## paces them; this is how they sound, counted and logged.
## (Part 13 of splitting visit.gd: see DEVLOG.md, 5 December 2026.)

const Night = preload("res://scripts/bar/night.gd")
const RegularsTonight = preload("res://scripts/bar/regulars_tonight.gd")
const Babble = preload("res://scripts/sound/babble.gd")
const Spoken = preload("res://scripts/sound/spoken.gd")
const Voices = preload("res://scripts/rules/voices.gd")
const KoreanWords = preload("res://scripts/rules/korean_words.gd")
const Settings = preload("res://scripts/settings.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const VOICE_WAIT := 6.0  # a line whose turn's come waits this long (real seconds) for its voice at most, then babbles (the 3 Dec night: at 1.5, lines behind others in a busy tent babbled)
const VOICE_WAIT_NOW := 3.0  # the same for a line that doesn't wait its turn (asked for then, made next)
const VOICE_GAP := 0.25  # after a line's said, before the next (real seconds)
const VOICE_DUCK_DB := 4.0  # the tent and music under a voice

var night: Night  # tonight (the owner)
var voices := {}  # each speaker's voice tonight, by their key (Voices.of: the owner's "owner", a regular's id, anyone else's name); cleared each night
var spoken_who := {}  # speaker key -> [who, who they're talking to], for their voice to follow the camera
var voice_awaited := {}  # line keys a line's waiting on (_speak_when_made): an identical line at once doesn't take its voice away

# The scene's sound, handed over once it's made.
var babble: Babble
var spoken: Spoken
var ambience: Ambience

# The scene's live state and doings (Callables, as the PD's desk has them). A guest is the tent's Guest.
var camera: Callable  # () -> PdCamera: the PD's camera (a new one each night)
var owner_node: Callable  # () -> Control: the owner on stage
var guests: Callable  # () -> Array: whoever's on a stool
var reading_on: Callable  # () -> bool: Reading pauses on (the AI voices with them)
var in_tree: Callable  # () -> bool: the tent's still up
var drinks_had: Callable  # (guest) -> int: how many drinks they've had tonight
var talking: Callable  # (node: Control, on: bool): someone's mouth moving, or not (people_view.gd talking)


func _init(the_night: Night) -> void:
	night = the_night

## A line heard: with Reading pauses on, said in the speaker's AI voice (speak_line: MOSS,
## sound/spoken.gd), else babbled (voices stage 1) in their voice tonight, as loud as the camera
## says (Voices.camera_db: the people on camera at full, the wide shot a little under, everyone
## else a murmur). speaker / listener: the owner's node or a guest's (anything else: not a
## person, silent).
func babble_line(speaker: Variant, listener: Variant, text: String) -> void:
	if babble == null or speaker == null or not is_instance_valid(speaker):
		return
	var who := speaker_for(speaker)
	if who.is_empty():
		return
	var key := str(who["key"])
	voice_for(who)
	var listened := speaker_for(listener) if listener != null and is_instance_valid(listener) else {}
	if _voicing():
		speak_line(who, listened, text)
		return
	babble.say(key, voices[key], text, Voices.camera_db(_on_camera_now(who), _on_camera_now(listened), _camera_on_anyone()))


## Someone's voice tonight (_voice_tonight), made the first time they speak: counted and noted.
func voice_for(who: Dictionary) -> Dictionary:
	var key := str(who["key"])
	if not voices.has(key):
		voices[key] = _voice_tonight(who)
		babble.counts["voices"] = int(babble.counts.get("voices", 0)) + 1
		var voice: Dictionary = voices[key]
		DebugLog.say("Voices", "%s: %s, %.0fHz, %.1f syllables a second%s; AI voice %s at %.2fx" % [who["name"], voice["kind"], float(voice["pitch"]), float(voice["pace"]),
			", tipsy" if float(voice["wobble"]) > Voices.WOBBLE else "", str(voice.get("spoken", "")), _spoken_speed(voice)])
	return voices[key]


## Whether the camera's on anyone (not the wide shot).
func _camera_on_anyone() -> bool:
	return camera.call().following != null or camera.call().on_cat or camera.call().on_owner


## The AI voices started now (they take about 10 seconds to load: lines babble till then), so
## they're ready when the talk starts: as the tent opens with Reading pauses on, or when they're
## turned on. Once; later calls do nothing.
func start_voices() -> void:
	if spoken != null and spoken.state == "off":
		spoken.start()


## Whether lines are said in AI voices now: Reading pauses on, and MOSS answering (started the
## first time it's wanted: lines babble till it answers).
func _voicing() -> bool:
	if spoken == null or not reading_on.call():
		return false
	if spoken.state == "off":
		spoken.start()
	return spoken.state == "ready"


## A line's key for its voice: whose, and the line.
func line_key(who: Dictionary, text: String) -> String:
	return "%s:%d" % [who["key"], text.hash()]


## Asks for a line's voice: its words for the voice (the Korean ones in Hangul:
## KoreanWords.for_voice, with the names here) in the speaker's AI voice and speed tonight.
func _ask_voice(who: Dictionary, text: String, soon := false) -> void:
	var voice := voice_for(who)
	spoken.counts["speed"] = Voices.speed_offered(Settings.read("voices/speed"))
	var said := KoreanWords.for_voice(text, KoreanWords.with_names(KoreanWords.words(), _hangul_names_here()))
	spoken.ask(line_key(who, text), said, str(voice.get("spoken", "")), _spoken_speed(voice), soon)


## The AI voice's speed for someone tonight: the Voice speed setting, nudged by their pace.
func _spoken_speed(voice: Dictionary) -> float:
	return Voices.spoken_speed(voice, Voices.speed_offered(Settings.read("voices/speed")))


## The names of the people here with their Hangul ([[name, hangul]]), for the AI voices.
func _hangul_names_here() -> Array:
	var out: Array = [[str(night.owner.get("name", "")), str(night.owner.get("hangul", ""))]]
	for guest in guests.call():
		out.append([str(guest.customer["name"]), str(guest.customer.get("hangul", ""))])
	return out


## A line's voice asked for while it waits its turn.
func voice_ahead(speaker: Variant, text: String) -> void:
	if not _voicing() or speaker == null or not is_instance_valid(speaker):
		return
	var who := speaker_for(speaker)
	if not who.is_empty():
		_ask_voice(who, text)


## Its turn's come: a moment's wait for its voice (VOICE_WAIT at most) if it isn't made yet.
func voice_ready(speaker: Variant, text: String) -> void:
	if not _voicing() or speaker == null or not is_instance_valid(speaker):
		return
	var who := speaker_for(speaker)
	if who.is_empty():
		return
	var key_of_line := line_key(who, text)
	if spoken.asked(key_of_line) and not spoken.made(key_of_line):
		await spoken.wait_for(key_of_line, VOICE_WAIT)


## A line said in the speaker's AI voice: made, it's said now; asked for and not made in time, it's
## babbled; not asked for (a welcome at the door, the chorus: lines that don't wait their turn),
## it's asked for now, made next, and said as soon as it's made (VOICE_WAIT_NOW at most, else babbled).
func speak_line(who: Dictionary, listened: Dictionary, text: String) -> void:
	var key_of_line := line_key(who, text)
	if not spoken.asked(key_of_line):
		_ask_voice(who, text, true)
		if not spoken.made(key_of_line):
			_speak_when_made(who, listened, text, key_of_line)
			return
	if not spoken.made(key_of_line):
		if not voice_awaited.has(key_of_line):  # (the same line from them already waiting for it, a second welcome at once: that one keeps it)
			spoken.drop(key_of_line)
		_babble_late(who, listened, text)
		return
	_play_spoken(who, listened, key_of_line)


func _speak_when_made(who: Dictionary, listened: Dictionary, text: String, key_of_line: String) -> void:
	voice_awaited[key_of_line] = true
	var made_in_time: bool = await spoken.wait_for(key_of_line, VOICE_WAIT_NOW)
	voice_awaited.erase(key_of_line)
	if made_in_time and in_tree.call():
		_play_spoken(who, listened, key_of_line)
	elif in_tree.call():
		spoken.drop(key_of_line)
		_babble_late(who, listened, text)


## A line whose voice wasn't made in time: babbled instead (counted, "late").
func _babble_late(who: Dictionary, listened: Dictionary, text: String) -> void:
	spoken.counts["late"] = int(spoken.counts.get("late", 0)) + 1
	DebugLog.say("Voices", "%s's line not made in time (%d waiting to be made): babbled «%s»" % [who["name"], spoken.queued(), text.left(60)])
	babble.say(str(who["key"]), voices[str(who["key"])], text, Voices.camera_db(_on_camera_now(who), _on_camera_now(listened), _camera_on_anyone()))


## Plays a made line, as loud as the camera says (and their speech style: Voices.of's db), the
## tent and music dipped under it.
func _play_spoken(who: Dictionary, listened: Dictionary, key_of_line: String) -> void:
	var key := str(who["key"])
	var db := Voices.spoken_db(_on_camera_now(who), _on_camera_now(listened), _camera_on_anyone())
	var heard := "on camera" if db >= Voices.ON_CAMERA_DB else ("the wide shot" if db >= Voices.WIDE_DB else "off camera")
	var seconds := spoken.play(key, key_of_line, db + float(voices[key].get("db", 0.0)), heard)
	if seconds > 0.0:
		spoken_who[key] = [who, listened]
		ambience.duck_under(seconds, VOICE_DUCK_DB)


## Each frame: a voice being heard turned up or down as the camera moves (it finishes its line),
## and the tent kept dipped under it (its length known only as its sound comes in).
func spoken_follow_camera() -> void:
	if spoken == null:
		return
	for key in spoken.speakers():
		ambience.duck_under(spoken.seconds_left_of(key), VOICE_DUCK_DB)
		var pair: Array = spoken_who.get(key, [])
		if pair.size() == 2 and voices.has(key):
			spoken.set_db(key, Voices.spoken_db(_on_camera_now(pair[0]), _on_camera_now(pair[1]), _camera_on_anyone()) + float(voices[key].get("db", 0.0)))


## Each frame: whoever's heard now (their voice, or their babble) talking, their mouth moving
## (facing us) or their head bobbing (from behind); everyone else still.
func mouths() -> void:
	if not talking.is_valid():
		return
	var owner_at: Variant = owner_node.call()
	if owner_at is Control and is_instance_valid(owner_at):
		talking.call(owner_at, _heard("owner"))
	for guest in guests.call():
		if is_instance_valid(guest.node):
			var id := str(guest.customer.get("regular_id", ""))
			talking.call(guest.node, _heard(id if id != "" else str(guest.customer.get("name", ""))))


func _heard(key: String) -> bool:
	return (spoken != null and spoken.speaking(key)) or (babble != null and babble.speaking(key))


## Who a speech bubble's node is: {"key", "name", "person" (their facts), "guest" (a Guest, or
## null for the owner)}, or {} if it's no one's.
func speaker_for(node: Variant) -> Dictionary:
	if node == owner_node.call():
		return {"key": "owner", "name": str(night.owner.get("name", "the owner")), "person": night.owner, "guest": null}
	for guest in guests.call():
		if guest.node == node:
			var id := str(guest.customer.get("regular_id", ""))
			return {"key": id if id != "" else str(guest.customer.get("name", "")), "name": str(guest.customer.get("name", "")), "person": guest.customer, "guest": guest}
	return {}


## Whether the camera's on someone (as speaker_for gives them) right now: followed, or whoever
## the followed cat's with; the owner, when they're followed.
func _on_camera_now(who: Dictionary) -> bool:
	if who.is_empty():
		return false
	if who["guest"] == null:
		return camera.call().on_owner
	return camera.call().subject() == who["guest"]


## Someone's voice tonight: a regular's kept with them (made once, the first time they speak:
## the same voice every visit), anyone else's from their facts and name; then tonight's mood and
## drinks on it (Voices.tonight).
func _voice_tonight(who: Dictionary) -> Dictionary:
	var person: Dictionary = who["person"]
	var guest: Variant = who["guest"]
	# Whose record keeps it: the owner's, or a regular's (a passing customer's isn't kept).
	var keeper: Dictionary = Game.bar.get("owner", {}) if guest == null else RegularsTonight.find(Game.bar, str(person.get("regular_id", "")))  # (the bar's own record: night.owner's a copy)
	var voice: Variant = keeper.get("voice", {})
	if not (voice is Dictionary) or (voice as Dictionary).is_empty():
		voice = Voices.of(person, Voices.roll_for(str(who["key"])))
		if not keeper.is_empty():
			keeper["voice"] = voice  # (kept for good: saved with the bar)
	elif not (voice as Dictionary).has("spoken"):  # (kept before the AI voices, or Kokoro's: theirs added, and kept)
		voice["spoken"] = Voices.spoken(person, Voices.roll_for(str(who["key"])))
		(voice as Dictionary).erase("blend")
	return Voices.tonight(voice, str(person.get("mood", "")), drinks_had.call(guest) if guest != null else 0)
