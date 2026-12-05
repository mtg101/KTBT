extends RefCounted
## Tonight's TV captions in the AI's words (rules/caption_bank.gd): as the night opens, one call,
## not awaited, writes new English for a few kinds of caption (the Korean kept), and tonight they're
## picked among the game's own (night.caption_bank, Captions.caption_words' extra). Until it
## answers, or if it can't, or offline, the game's words alone. Counted in tonight's stats'
## caption_words ("written", "turned_down"; the captions shown count whose words they were).

const Night = preload("res://scripts/bar/night.gd")
const CaptionBank = preload("res://scripts/rules/caption_bank.gd")
const Prompts = preload("res://scripts/ai/prompts.gd")
const Hooks = preload("res://scripts/test_hooks.gd")
const DebugLog = preload("res://scripts/debug_log.gd")

var night: Night


func _init(the_night: Night) -> void:
	night = the_night


## Asks for tonight's (dice: which kinds; a new one each night by default).
func write(dice: RandomNumberGenerator = null) -> void:
	night.caption_bank = {}
	if not Hooks.caption_words or night.ai == null or night.ai.offline:
		return
	if dice == null:
		dice = RandomNumberGenerator.new()
	var asked := CaptionBank.asks(CaptionBank.pick_kinds(dice))
	var stats := night.stats  # (tonight's: if the night's over before it answers, it isn't the next's)
	var reply: Dictionary = await night.ai.ask_json(Prompts.caption_messages(asked), CaptionBank.validate.bind(asked), {"temperature": 0.9},
		{"purpose": "captions", "tries": 2})
	if stats != night.stats:
		return
	for why in reply.get("turned_down", []):
		DebugLog.say("Captions", "the AI's caption turned down: %s" % why)
	if reply.is_empty():
		DebugLog.say("Captions", "the AI's captions couldn't be used (%s): the game's own words tonight" % night.ai.last_error)
		stats.caption_words["turned_down"] = int(stats.caption_words.get("turned_down", 0)) + asked.size() * CaptionBank.NEW_EACH
		return
	night.caption_bank = reply["bank"]
	var written := 0
	for kind in night.caption_bank:
		written += (night.caption_bank[kind] as Array).size()
	stats.caption_words["written"] = written
	stats.caption_words["turned_down"] = (reply.get("turned_down", []) as Array).size()
	DebugLog.say("Captions", "%d written ahead by the AI, for %s" % [written, ", ".join(PackedStringArray(night.caption_bank.keys()))])
