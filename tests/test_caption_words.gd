extends GdUnitTestSuite
## Tests for the TV captions in the AI's words (rules/caption_bank.gd, bar/caption_words.gd;
## Prompts.caption_messages; Captions.caption_words' extra): a few kinds a night given new English,
## the Korean kept; the AI's checked (short, capitals, the template's own blanks only, no digits,
## Korean, brands or crude words) and picked among the game's; the game's alone offline or if
## none pass. Uses a fake Ollama (tests/support/fake_ollama.gd).

const CaptionBank = preload("res://scripts/rules/caption_bank.gd")
const Captions = preload("res://scripts/rules/captions.gd")
const Prompts = preload("res://scripts/ai/prompts.gd")
const Night = preload("res://scripts/bar/night.gd")
const CaptionWords = preload("res://scripts/bar/caption_words.gd")
const FakeOllama = preload("res://tests/support/fake_ollama.gd")
const Ai = preload("res://scripts/ai/ai.gd")
const AiSettings = preload("res://scripts/ai/ai_settings.gd")
const Hooks = preload("res://scripts/test_hooks.gd")


func before_test() -> void:
	AiSettings.override = {"backend": "ollama"}  # (no "are you there?" check, no fallback)
	Hooks.caption_words = true


func after_test() -> void:
	AiSettings.override = {}
	Hooks.caption_words = false


func _dice() -> RandomNumberGenerator:
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	return dice


## A night whose AI talks to a fake Ollama with these replies.
func _night_with(replies: Array) -> Night:
	var night := Night.new()
	var ai: Ai = auto_free(Ai.new())
	add_child(ai)
	var fake: FakeOllama = FakeOllama.new()
	fake.replies = replies
	ai._client.queue_free()
	ai._client = fake
	ai.add_child(fake)
	night.ai = ai
	return night


func test_a_few_kinds_a_night_and_what_the_ai_is_shown() -> void:
	var kinds := CaptionBank.pick_kinds(_dice())
	assert_int(kinds.size()).is_equal(CaptionBank.KINDS_A_NIGHT)
	assert_array(kinds).is_equal(CaptionBank.pick_kinds(_dice()))  # (the same dice, the same kinds)
	assert_bool(kinds.all(func(k): return Captions.CAPTIONS.has(k))).is_true()
	var asked := CaptionBank.asks(["hwaiting", "jjin_chin"])
	assert_str(str(asked[0]["id"])).is_equal("hwaiting:0")
	assert_str(str(asked[0]["english"])).contains("[GO FOR IT / YOU'VE GOT THIS")
	var friends: Dictionary = asked.filter(func(a): return str(a["id"]) == "jjin_chin:1")[0]
	assert_array(friends["blanks"]).contains_exactly(["name", "friend"])
	var prompt := str(Prompts.caption_messages(asked)[1]["content"])
	assert_str(prompt).contains("hwaiting:0").contains("화이팅!").contains("{friend}: their friend's given name")


func test_the_ais_words_are_checked() -> void:
	assert_str(CaptionBank.problem("THE WHOLE COUNTER'S BEHIND YOU!", [])).is_equal("")
	assert_str(CaptionBank.problem("{name} AND {friend}, AGAIN!", ["name", "friend"])).is_equal("")
	assert_str(CaptionBank.problem("{name} AND {owner}!", ["name", "friend"])).contains("isn't the caption's")
	assert_str(CaptionBank.problem("{name AND", ["name"])).contains("broken")
	assert_str(CaptionBank.problem("3 ROUNDS IN!", [])).contains("number")
	assert_str(CaptionBank.problem("화이팅 FOREVER", [])).contains("Korean")
	assert_str(CaptionBank.problem("A CHAMISUL TOAST!", [])).contains("brand")
	assert_str(CaptionBank.problem("GO [TEAM]!", [])).contains("[")
	assert_str(CaptionBank.problem("ONE TWO THREE FOUR FIVE SIX SEVEN EIGHT NINE", [])).contains("too long")
	# A reply: the good kept (capitals, the blanks' names as they were), the rest turned down.
	var asked := CaptionBank.asks(["hwaiting", "jjin_chin"])
	var reply := {"captions": [{"id": "hwaiting:0", "english": ["you've got this, go go go!", "3 cheers!"]},
		{"id": "jjin_chin:1", "english": ["{Name} & {Friend}: still besties"]}, {"id": "nonsense:0", "english": ["HI"]}]}
	assert_str(CaptionBank.validate(reply, asked)).is_equal("")
	assert_array(reply["bank"]["hwaiting"]).is_equal([["화이팅!", "YOU'VE GOT THIS, GO GO GO!"]])
	assert_array(reply["bank"]["jjin_chin"]).is_equal([["찐친 등장!", "{name} & {friend}: STILL BESTIES"]])
	assert_int((reply["turned_down"] as Array).size()).is_equal(2)
	assert_str(CaptionBank.validate({"captions": [{"id": "hwaiting:0", "english": ["1 2 3"]}]}, asked)).contains("none of the captions")
	# Picked among the game's: whose, said.
	var bank: Array = reply["bank"]["jjin_chin"]
	var seen := {}
	for k in 20:
		var said := Captions.caption_words("jjin_chin", {"name": "Kim Ji-ho", "friend": "Kang Da-eun"}, (k + 0.5) / 20.0, bank)
		seen[said["by"]] = true
		if said["by"] == "ai":
			assert_str(str(said["english"])).is_equal("JI-HO & DA-EUN: STILL BESTIES")
	assert_bool(seen.has("ai") and seen.has("game")).is_true()


func test_tonights_are_written_ahead_or_the_games_alone() -> void:
	var asked := CaptionBank.asks(CaptionBank.pick_kinds(_dice()))
	var written: Array = asked.map(func(a): return {"id": a["id"], "english": ["WHAT A MOMENT!", "NOBODY SAW THAT COMING!"]})
	var night := _night_with([[true, JSON.stringify({"captions": written})]])
	await CaptionWords.new(night).write(_dice())
	assert_int(night.caption_bank.size()).is_equal(CaptionBank.KINDS_A_NIGHT)
	assert_int(int(night.stats.caption_words.get("written", 0))).is_greater(CaptionBank.KINDS_A_NIGHT)
	assert_str(night.stats.panel_text(0, 0)).contains("Captions' words: the AI's")
	# None that pass: the game's alone.
	var bad: Array = asked.map(func(a): return {"id": a["id"], "english": ["1"]})
	night = _night_with([[true, JSON.stringify({"captions": bad})], [true, JSON.stringify({"captions": bad})]])
	await CaptionWords.new(night).write(_dice())
	assert_bool(night.caption_bank.is_empty()).is_true()
	# Offline: not asked.
	night = _night_with([])
	night.ai.offline = true
	await CaptionWords.new(night).write(_dice())
	assert_bool(night.caption_bank.is_empty()).is_true()
