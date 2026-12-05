extends GdUnitTestSuite
## Tests for the viewers' requests in their own words (bar/request_words.gd, rules/leads.gd's
## words_facts, check_words, validate_words; Prompts.request_messages): the AI writes the request
## the game picked, as that viewer would; its line is used if it's short, says who, and passes the
## viewers' checks (no strangers, numbers, brands or unknown Korean, only food someone has), the
## game's words if not, or offline; counted. Uses a fake Ollama (tests/support/fake_ollama.gd).

const Leads = preload("res://scripts/rules/leads.gd")
const Prompts = preload("res://scripts/ai/prompts.gd")
const Night = preload("res://scripts/bar/night.gd")
const RequestWords = preload("res://scripts/bar/request_words.gd")
const FakeOllama = preload("res://tests/support/fake_ollama.gd")
const Ai = preload("res://scripts/ai/ai.gd")
const AiSettings = preload("res://scripts/ai/ai_settings.gd")
const Hooks = preload("res://scripts/test_hooks.gd")

const EXTRA := {"cat": "Nabi", "owner": "Park Mi-ok", "going": [], "eating": ["Kim Ji-ho"], "here": ["Kim Ji-ho", "Lee Min-su"],
	"dishes": {"Kim Ji-ho": ["tteokbokki"], "Lee Min-su": []}, "show_on": "a phone stream"}


func before_test() -> void:
	AiSettings.override = {"backend": "ollama"}  # (no "are you there?" check, no fallback)
	Hooks.request_words = true


func after_test() -> void:
	AiSettings.override = {}
	Hooks.request_words = false


## A request about Ji-ho's food, as the game picks it.
func _asked() -> Dictionary:
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	var extra := EXTRA.duplicate(true)
	extra["cat"] = ""
	extra["owner"] = ""
	var asked := Leads.request([], extra, "", 1300.0, dice)
	assert_str(str(asked["about"])).is_equal("food")
	return asked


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


func test_the_ai_is_told_what_the_game_picked_and_its_line_checked() -> void:
	var asked := _asked()
	assert_str(str(asked["gist"])).contains("Ji-ho has tteokbokki in front of them")
	assert_str(str(asked["by"])).is_equal("game")
	var facts := Leads.words_facts(asked, EXTRA)
	assert_str(str(facts["whom"])).is_equal("Ji-ho")
	var prompt := str(Prompts.request_messages(facts)[1]["content"])
	assert_str(prompt).contains("tteokbokki").contains(str(asked["viewer"])).contains("Ji-ho, Min-su")
	assert_str(Leads.check_words("ji-ho's tteokbokki looks sooo good, show us pls", facts)).is_equal("")
	assert_str(Leads.check_words("show us the food pls", facts)).contains("doesn't say who")
	assert_str(Leads.check_words("ji-ho and Soo-ah!! show them", facts)).contains("someone not in the facts")
	assert_str(Leads.check_words("ji-ho ate 3 plates already", facts)).contains("number")
	assert_str(Leads.check_words("ji-ho 뿌잉뿌잉 omg", facts)).contains("Korean")
	assert_str(Leads.check_words("ji-ho's dakgalbi looks so good", facts)).contains("food nobody had")
	assert_str(Leads.check_words("ji-ho " + "so good ".repeat(12), facts)).contains("too long")
	# The cat and the owner: "cat" and "owner" will do.
	var cat_facts := Leads.words_facts({"who": "cat", "about": "cat", "viewer": "cat_police"}, EXTRA)
	assert_str(Leads.check_words("where's the cat?? show the cat", cat_facts)).is_equal("")
	var owner_facts := Leads.words_facts({"who": "owner", "about": "owner", "viewer": "cat_police"}, EXTRA)
	assert_str(str(owner_facts["whom"])).is_equal("Mi-ok")
	assert_str(Leads.check_words("more of the owner pls", owner_facts)).is_equal("")
	# Their handle on the front comes off.
	var reply := {"text": "@%s: ji-ho!! the tteokbokki!! 대박" % asked["viewer"]}
	assert_str(Leads.validate_words(reply, facts)).is_equal("")
	assert_str(str(reply["text"])).is_equal("ji-ho!! the tteokbokki!! 대박")


func test_the_request_has_the_ais_words_if_theyll_do_and_the_games_if_not() -> void:
	var line := "ji-ho's tteokbokki looks unreal, camera on it pls"
	var night := _night_with([[true, JSON.stringify({"text": line})]])
	var asked: Dictionary = await RequestWords.new(night).word(_asked(), EXTRA)
	assert_str(str(asked["text"])).is_equal(line)
	assert_str(str(asked["by"])).is_equal("ai")
	assert_int(int(night.stats.requests.get("words_ai", 0))).is_equal(1)
	# Turned down twice (no name, then a stranger): the game's own words.
	night = _night_with([[true, JSON.stringify({"text": "show the food"})], [true, JSON.stringify({"text": "ji-ho and Soo-ah!!"})]])
	var game := _asked()
	var said := str(game["text"])
	asked = await RequestWords.new(night).word(game, EXTRA)
	assert_str(str(asked["text"])).is_equal(said)
	assert_str(str(asked["by"])).is_equal("game")
	assert_int(int(night.stats.requests.get("ai_turned_down", 0))).is_equal(1)
	assert_int(int(night.stats.requests.get("words_game", 0))).is_equal(1)
	# Offline, or switched off: the game's, without asking.
	night = _night_with([])
	night.ai.offline = true
	asked = await RequestWords.new(night).word(_asked(), EXTRA)
	assert_str(str(asked["by"])).is_equal("game")
	assert_str(night.stats.panel_text(0, 0)).contains("words: the AI's 0, the game's 1 (0 turned down)")
