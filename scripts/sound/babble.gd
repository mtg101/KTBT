extends Node
## Voices, stage 1: the babble played (the rules, each person's voice and a line's syllables, are
## rules/voices.gd; the syllables' sounds sound/voice_sounds.gd). Each speaker babbles their line
## at their own pitch and pace, through the Voices bus (its own tick box and slider: settings.gd,
## ui/options_menu.gd); a speaker's new line cuts their last one short, and several speakers
## babble at once, each as loud as the camera says (Voices.camera_db). Nothing's ducked for it.
## The tent makes one (visit.gd) and says each line through it.

const Voices = preload("res://scripts/rules/voices.gd")
const VoiceSounds = preload("res://scripts/sound/voice_sounds.gd")
const SoundFiles = preload("res://scripts/sound/sound_files.gd")
const Synth = preload("res://scripts/sound/synth.gd")
const Settings = preload("res://scripts/settings.gd")

const BUS := "Voices"

## Test hook (as Ambience.make_sound): false plays nothing (the lines are still counted).
static var make_sound := true

## Tonight's: "lines" babbled, "syllables", "cut" (a line cut short by the speaker's next), and
## by how they were heard ("on camera", "the wide shot", "murmured"); "voices": the people given
## one. The tent points it at its night's stats (NightStats.sound["voices"]).
var counts := {}
var _streams := {}  # vowel -> its syllable's sound
var _speaking := {}  # speaker's key -> {"player", "syllables", "at" (the next's time), "voice", "db"}
var _dice := RandomNumberGenerator.new()


func _ready() -> void:
	apply_voices(Settings.flag("voices/on"), Settings.level("voices/volume"))


## The Voices bus (its tick box and slider): muted (off, or all the way down), or at its level.
static func apply_voices(on: bool, level: float) -> void:
	if not make_sound:
		return
	AudioServer.set_bus_mute(_bus(), not on or level <= 0.0)
	AudioServer.set_bus_volume_db(_bus(), linear_to_db(maxf(level, 0.001)))


## Babbles a line: key, whose (one line at a time each: a new one cuts the last short); voice,
## theirs tonight (Voices.of, Voices.tonight); db, as the camera says (Voices.camera_db). Returns
## the seconds it takes.
func say(key: String, voice: Dictionary, text: String, db: float) -> float:
	var syllables := Voices.syllables(text)
	if syllables.is_empty():
		return 0.0
	if _speaking.has(key) and not (_speaking[key]["syllables"] as Array).is_empty():
		counts["cut"] = int(counts.get("cut", 0)) + 1
	counts["lines"] = int(counts.get("lines", 0)) + 1
	counts["syllables"] = int(counts.get("syllables", 0)) + syllables.size()
	var heard := Voices.heard_as(db)
	counts[heard] = int(counts.get(heard, 0)) + 1
	var step := 1.0 / maxf(float(voice.get("pace", Voices.PACE)), 1.0)
	var seconds := 0.0
	for each in syllables:
		seconds += float(each["after"]) * step
	var entry: Dictionary = _speaking.get(key, {})
	if entry.is_empty() and make_sound:
		var player := AudioStreamPlayer.new()
		player.name = "Voice_" + key.validate_node_name()
		player.bus = BUS
		player.max_polyphony = 2  # (a syllable's tail under the next's start)
		add_child(player)
		entry["player"] = player
	entry["syllables"] = syllables
	entry["voice"] = voice
	entry["db"] = db
	entry["at"] = Time.get_ticks_msec() / 1000.0
	_speaking[key] = entry
	return seconds


## Whether someone's babbling now.
func speaking(key: String) -> bool:
	return _speaking.has(key) and not (_speaking[key]["syllables"] as Array).is_empty()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for key in _speaking:
		var entry: Dictionary = _speaking[key]
		var left: Array = entry["syllables"]
		while not left.is_empty() and now >= float(entry["at"]):
			var syllable: Dictionary = left.pop_front()
			var voice: Dictionary = entry["voice"]
			_play(entry.get("player", null), syllable, voice, float(entry["db"]))
			entry["at"] = float(entry["at"]) + float(syllable["after"]) / maxf(float(voice.get("pace", Voices.PACE)), 1.0)


## One syllable: its vowel's sound, played to the voice's pitch (lifted before a question mark,
## wobbling a little), as loud as the voice, the camera and its stress say.
func _play(player: Variant, syllable: Dictionary, voice: Dictionary, db: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var sound := VoiceSounds.name_of(str(syllable["vowel"]))
	if not _streams.has(sound):
		_streams[sound] = SoundFiles.read_or_make(sound, func(): return Synth.finish(VoiceSounds.make(sound), false))
	var wobble := float(voice.get("wobble", Voices.WOBBLE))
	(player as AudioStreamPlayer).stream = _streams[sound]
	(player as AudioStreamPlayer).pitch_scale = float(voice["pitch"]) / Voices.REFERENCE_HZ * float(syllable["lift"]) * (1.0 + _dice.randf_range(-wobble, wobble))
	(player as AudioStreamPlayer).volume_db = float(VoiceSounds.SOUNDS[sound]) + float(voice.get("db", 0.0)) + db + float(syllable["db"])
	(player as AudioStreamPlayer).play()


## The Voices bus: every voice plays through it (its own tick box and slider), never muffled or
## ducked.
static func _bus() -> int:
	var index := AudioServer.get_bus_index(BUS)
	if index == -1:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, BUS)
		AudioServer.set_bus_send(index, "Master")
	return index
