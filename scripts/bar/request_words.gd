extends RefCounted
## The viewers' requests in their own words (rules/leads.gd): the game picks what a viewer asks the
## PD to show, and words it; the AI is asked to write it as that viewer would (Prompts.request_messages),
## and the request goes up with the AI's line if it passes the checks (Leads.validate_words), the
## game's if not, or offline. Counted in tonight's stats' requests: "words_ai", "words_game",
## "ai_turned_down".

const Night = preload("res://scripts/bar/night.gd")
const Leads = preload("res://scripts/rules/leads.gd")
const Prompts = preload("res://scripts/ai/prompts.gd")
const Hooks = preload("res://scripts/test_hooks.gd")
const DebugLog = preload("res://scripts/debug_log.gd")

var night: Night


func _init(the_night: Night) -> void:
	night = the_night


## The request (Leads.request's) with its words: the AI's if they'll do, the game's if not.
## extra: as Leads.words_facts'.
func word(asked: Dictionary, extra: Dictionary) -> Dictionary:
	if not Hooks.request_words or night.ai == null or night.ai.offline:
		_count("words_game")
		return asked
	var facts := Leads.words_facts(asked, extra)
	var reply: Dictionary = await night.ai.ask_json(Prompts.request_messages(facts), Leads.validate_words.bind(facts), {"temperature": 0.9},
		{"purpose": "request", "facts": facts, "tries": 2})
	if reply.is_empty():
		_count("ai_turned_down")
		_count("words_game")
		DebugLog.say("Leads", "the AI's request couldn't be used (%s): the game's words" % night.ai.last_error)
		return asked
	asked["text"] = str(reply["text"])
	asked["by"] = "ai"
	_count("words_ai")
	return asked


func _count(key: String) -> void:
	night.stats.requests[key] = int(night.stats.requests.get(key, 0)) + 1
