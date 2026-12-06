extends GdUnitTestSuite
## Tests for scripts/ai/ai.gd: every AI reply is checked, and a rejected one is sent back with
## the reason so the AI can try again. Uses a fake Ollama (tests/support/fake_ollama.gd), so
## the real retry loop runs without a network.

const Ai = preload("res://scripts/ai/ai.gd")
const AiSettings = preload("res://scripts/ai/ai_settings.gd")
const FakeOllama = preload("res://tests/support/fake_ollama.gd")
const DebugLog = preload("res://scripts/debug_log.gd")

const MESSAGES := [{"role": "system", "content": "You are a test."}, {"role": "user", "content": "Say 2."}]

var _answers: Array = []  # what each answered signal said
var _rejected: Array = []  # what each rejected signal said


func before_test() -> void:
	AiSettings.override = {"backend": "ollama"}  # (no "are you there?" check, no fallback)
	_answers = []
	_rejected = []
	DebugLog._file = null  # (the notes wait for a night's file: read them there)
	DebugLog._waiting = []


func after_test() -> void:
	AiSettings.override = {}
	DebugLog._waiting = []


## The notes about the AI taken so far.
func _ai_notes() -> Array:
	return DebugLog._waiting.filter(func(line): return "  AI: " in str(line))


## An Ai talking to a fake Ollama with these replies.
func _ai_with(replies: Array) -> Array:
	var ai: Ai = auto_free(Ai.new())
	add_child(ai)
	var fake: FakeOllama = FakeOllama.new()
	fake.replies = replies
	ai._client.queue_free()
	ai._client = fake
	ai.add_child(fake)
	ai.answered.connect(func(purpose, seconds, problems, ok): _answers.append([purpose, seconds, problems, ok]))
	ai.rejected.connect(func(purpose, problem, reply, _about): _rejected.append([purpose, problem, reply]))
	return [ai, fake]


## Wants {"x": 2}.
func _wants_two(data: Variant) -> String:
	if typeof(data) != TYPE_DICTIONARY:
		return "it wasn't a JSON object"
	if int(data.get("x", 0)) != 2:
		return "\"x\" must be 2"
	return ""


func test_a_good_reply_is_used_straight_away() -> void:
	var made := _ai_with([[true, "{\"x\": 2}"]])
	var reply: Dictionary = await made[0].ask_json(MESSAGES, _wants_two, {}, {"purpose": "test"})
	assert_int(int(reply["x"])).is_equal(2)
	assert_int(made[1].asked.size()).is_equal(1)
	assert_str(made[0].last_error).is_empty()
	assert_array(_answers[0][2]).is_empty()
	assert_bool(_answers[0][3]).is_true()


## Two asking at once (a greeting alongside the owner's chat, 5 Dec): the second waits its turn
## and each gets its own reply (Ollama's client takes one at a time).
func test_two_asking_at_once_take_turns() -> void:
	var made := _ai_with([[true, "{\"x\": 2, \"who\": \"a\"}"], [true, "{\"x\": 2, \"who\": \"b\"}"]])
	var got := {}
	var ask := func(tag: String) -> void:
		var reply: Dictionary = await made[0].ask_json(MESSAGES, _wants_two, {}, {"purpose": tag})
		got[tag] = str(reply.get("who", "none"))
	ask.call("first")
	ask.call("second")
	var start := Time.get_ticks_msec()
	while got.size() < 2 and Time.get_ticks_msec() - start < 3000:
		await get_tree().process_frame
	assert_dict(got).is_equal({"first": "a", "second": "b"})
	assert_int(made[1].asked.size()).is_equal(2)


## The queue (Stage 7, 6 Dec): while one reply's coming, an urgent ask (a newcomer's order) goes
## ahead of those that asked before it, and the rest keep the order they asked in; each turn's
## wait is told (queued), for the stats.
func test_an_urgent_ask_goes_ahead_in_the_queue() -> void:
	var made := _ai_with([[true, "{\"x\": 2, \"who\": \"a\"}"], [true, "{\"x\": 2, \"who\": \"b\"}"], [true, "{\"x\": 2, \"who\": \"c\"}"], [true, "{\"x\": 2, \"who\": \"d\"}"]])
	var waits: Array = []
	made[0].queued.connect(func(purpose, seconds, urgent): waits.append([purpose, seconds, urgent]))
	var got: Array = []
	var ask := func(tag: String, urgent: bool) -> void:
		var reply: Dictionary = await made[0].ask_json(MESSAGES, _wants_two, {}, {"purpose": tag, "urgent": urgent})
		got.append([tag, str(reply.get("who", "none"))])
	ask.call("chat", false)  # (its reply's coming: the others queue)
	ask.call("chat 2", false)
	ask.call("chat 3", false)
	ask.call("order", true)
	assert_array(made[0].queue_order()).is_equal([[1, 1], [1, 2], [0, 3]])
	var start := Time.get_ticks_msec()
	while got.size() < 4 and Time.get_ticks_msec() - start < 3000:
		await get_tree().process_frame
	assert_array(got).is_equal([["chat", "a"], ["order", "b"], ["chat 2", "c"], ["chat 3", "d"]])
	assert_array(made[0].queue_order()).is_empty()
	assert_int(waits.size()).is_equal(4)
	assert_str(str(waits[1][0])).is_equal("order")
	assert_bool(waits[1][2]).is_true()
	assert_bool(waits[0][2]).is_false()


func test_a_rejected_reply_goes_back_with_the_reason() -> void:
	var made := _ai_with([[true, "not json at all"], [true, "{\"x\": 1}"], [true, "{\"x\": 2}"]])
	var reply: Dictionary = await made[0].ask_json(MESSAGES, _wants_two, {}, {"purpose": "test"})
	assert_int(int(reply["x"])).is_equal(2)
	var asked: Array = made[1].asked
	assert_int(asked.size()).is_equal(3)
	assert_array(asked[0]).is_equal(MESSAGES)
	# Each retry: the original messages, the bad reply, and why it can't be used. Only the
	# latest mistake: they don't pile up.
	for i in [1, 2]:
		assert_int(asked[i].size()).is_equal(MESSAGES.size() + 2)
		assert_str(str(asked[i][-2]["role"])).is_equal("assistant")
	assert_str(str(asked[1][-2]["content"])).is_equal("not json at all")
	assert_str(str(asked[1][-1]["content"])).contains("it wasn't a JSON object")
	assert_str(str(asked[2][-2]["content"])).is_equal("{\"x\": 1}")
	assert_str(str(asked[2][-1]["content"])).contains("\"x\" must be 2")
	# The stats hear about both problems, and that it worked in the end.
	assert_array(_answers[0][2]).is_equal(["it wasn't a JSON object", "\"x\" must be 2"])
	assert_bool(_answers[0][3]).is_true()
	assert_str(str(_answers[0][0])).is_equal("test")
	# And the logs hear what each rejected reply said, not just why.
	assert_array(_rejected).is_equal([["test", "it wasn't a JSON object", "not json at all"], ["test", "\"x\" must be 2", "{\"x\": 1}"]])


func test_it_gives_up_after_max_attempts() -> void:
	var made := _ai_with([[true, "{\"x\": 1}"], [true, "{\"x\": 3}"], [true, "{\"x\": 4}"], [true, "{\"x\": 2}"]])
	var reply: Dictionary = await made[0].ask_json(MESSAGES, _wants_two)
	assert_dict(reply).is_empty()
	assert_int(made[1].asked.size()).is_equal(made[0].max_attempts)  # (the 4th, good reply is never asked for)
	assert_str(made[0].last_error).contains("rejected 3 times")
	assert_str(made[0].last_error).contains("\"x\" must be 2")
	assert_bool(_answers[0][3]).is_false()
	assert_int(_answers[0][2].size()).is_equal(3)
	# The night's notes say each turn-down and the give-up, as they happen (the stats only count them).
	var notes := _ai_notes()
	assert_int(notes.size()).is_equal(4)
	assert_str(str(notes[0])).contains("AI: turned down other (try 1): \"x\" must be 2")
	assert_str(str(notes[3])).contains("AI: gave up on other after").contains("and 3 turned down: the AI's reply was rejected 3 times")
	# (nothing of the AI's still marked as waited on; only its own: a ComfyUI request an earlier test
	# left can still be waiting on the PC, 1 Dec)
	assert_bool(DebugLog.waiting_on.keys().any(func(what: String) -> bool: return what.begins_with("the AI"))).is_false()


func test_a_request_can_ask_for_fewer_tries() -> void:
	var made := _ai_with([[true, "{\"x\": 1}"], [true, "{\"x\": 2}"]])
	var reply: Dictionary = await made[0].ask_json(MESSAGES, _wants_two, {}, {"purpose": "reaction", "tries": 1})
	assert_dict(reply).is_empty()  # one go only (reactions: a miss just means no caption)
	assert_int(made[1].asked.size()).is_equal(1)


func test_no_answer_from_ollama_isnt_retried() -> void:
	var made := _ai_with([[false, "Can't reach Ollama"], [true, "{\"x\": 2}"]])
	var reply: Dictionary = await made[0].ask_json(MESSAGES, _wants_two)
	assert_dict(reply).is_empty()
	assert_int(made[1].asked.size()).is_equal(1)  # retrying straight away won't help
	assert_str(made[0].last_error).is_equal("Can't reach Ollama")
	assert_bool(made[0].offline).is_false()  # ("ollama" chosen: no falling back to canned)
	var notes := _ai_notes()  # (no answer, then given up: both noted, with the reason)
	assert_str(str(notes[0])).contains("AI: no answer for other (try 1) after").contains(": Can't reach Ollama")
	assert_str(str(notes[1])).contains("AI: gave up on other")


func test_auto_mode_falls_back_to_canned_for_the_rest_of_the_session() -> void:
	var made := _ai_with([[false, "Can't reach Ollama"]])
	var ai: Ai = made[0]
	ai._auto_fallback = true  # (as "auto" sets it, without the start-up "are you there?" check)
	var reasons: Array = []
	ai.offline_started.connect(func(reason): reasons.append(reason))
	var takes_any_reply := func(data: Variant) -> String: return "" if typeof(data) == TYPE_DICTIONARY else "not an object"
	var reply: Dictionary = await ai.ask_json(MESSAGES, takes_any_reply, {}, {"purpose": "line", "owner_speaks": true, "first": true, "last": false, "title": "Imo"})
	assert_dict(reply).is_not_empty()  # the canned AI answered instead
	assert_bool(ai.offline).is_true()
	assert_array(reasons).is_equal(["Can't reach Ollama"])
	await ai.ask_json(MESSAGES, takes_any_reply, {}, {"purpose": "line", "owner_speaks": true, "first": true, "last": false, "title": "Imo"})
	assert_int(made[1].asked.size()).is_equal(1)  # Ollama isn't asked again
	assert_array(reasons).has_size(1)


const STOPPED := "Ollama said no (HTTP 500): prediction aborted, token repeat limit reached"


func test_a_reply_ollama_stopped_part_way_is_asked_for_again_afresh() -> void:
	# Ollama's there but gave up on one reply (the model stuck repeating itself): like a bad
	# reply, it's asked for again (not the end of the AI for the night, as it was).
	var made := _ai_with([[false, STOPPED], [true, "{\"x\": 2}"]])
	var ai: Ai = made[0]
	ai._auto_fallback = true
	var reply: Dictionary = await ai.ask_json(MESSAGES, _wants_two, {}, {"purpose": "line"})
	assert_int(int(reply["x"])).is_equal(2)
	assert_bool(ai.offline).is_false()
	var asked: Array = made[1].asked
	assert_int(asked.size()).is_equal(2)
	assert_array(asked[1]).is_equal(MESSAGES)  # afresh: there's nothing to correct
	assert_str(str(_answers[0][2][0])).contains("stopped the reply part-way")
	assert_str(str(_rejected[0][1])).contains("token repeat limit")


func test_ollama_stopping_every_try_still_goes_offline_in_auto_mode() -> void:
	var made := _ai_with([[false, STOPPED], [false, STOPPED], [false, STOPPED]])
	var ai: Ai = made[0]
	ai._auto_fallback = true
	var takes_any_reply := func(data: Variant) -> String: return "" if typeof(data) == TYPE_DICTIONARY else "not an object"
	var reply: Dictionary = await ai.ask_json(MESSAGES, takes_any_reply, {}, {"purpose": "line", "owner_speaks": true, "first": true, "last": false, "title": "Imo"})
	assert_int(made[1].asked.size()).is_equal(ai.max_attempts)
	assert_bool(ai.offline).is_true()  # (something's properly wrong: the canned AI takes over)
	assert_dict(reply).is_not_empty()
	assert_bool(_stopped("Can't reach Ollama")).is_false()


# The title screen's warm-up of the model (Game.warm_up_ai): loads it, without asking anything.
func test_warming_the_model_up_loads_it_without_asking_anything() -> void:
	var made := _ai_with([[true, ""]])
	var warm: Dictionary = await made[0].warm_up()
	assert_bool(bool(warm["ok"])).is_true()
	assert_str(str(warm["why"])).is_empty()
	assert_int(made[1].warmed).is_equal(1)
	assert_array(made[1].asked).is_empty()  # (no chat: nothing's asked)
	assert_array(_answers).is_empty()  # (not an ask: nothing for the stats' AI calls)


func test_a_failed_warm_up_says_why() -> void:
	var made := _ai_with([[false, "Can't reach Ollama at 127.0.0.1"]])
	var warm: Dictionary = await made[0].warm_up()
	assert_bool(bool(warm["ok"])).is_false()
	assert_str(str(warm["why"])).contains("Can't reach Ollama")


func test_no_warm_up_when_offline() -> void:
	var made := _ai_with([[true, ""]])
	made[0].offline = true
	assert_dict(await made[0].warm_up()).is_empty()
	assert_int(made[1].warmed).is_equal(0)


func _stopped(error: String) -> bool:
	return preload("res://scripts/ai/ollama_client.gd").stopped_mid_reply(error)


## Letting the GPU go waits for Ollama to really unload the model: its loaded models (/api/ps)
## read for ours (with or without ":latest"), and any other model still on the GPU named.
func test_letting_go_reads_ollama_s_loaded_models() -> void:
	var ps := {"models": [{"name": "qwen3:8b", "size_vram": 6000000000}, {"name": "nomic-embed-text:latest", "size_vram": 300000000}, {"name": "llama3:latest", "size_vram": 0}]}
	assert_dict(Ai.still_loaded(ps, "qwen3:8b")).is_equal({"ours": true, "others": ["nomic-embed-text:latest"]})
	assert_dict(Ai.still_loaded({"models": [{"model": "gemma3:latest", "size_vram": 1}]}, "gemma3")).is_equal({"ours": true, "others": []})
	assert_dict(Ai.still_loaded({"models": []}, "qwen3:8b")).is_equal({"ours": false, "others": []})
	assert_dict(Ai.still_loaded(null, "qwen3:8b")).is_equal({"ours": false, "others": []})


## Embeddings (regulars who remember: rules/moments.gd): Ollama's /api/embed reply read as one
## vector a text; offline, or with no embedding model, there are none (the moments are picked by
## their words instead).
func test_embeddings_are_read_from_ollama_s_reply_and_none_offline() -> void:
	var vectors := Ai.embeddings_of({"model": "nomic-embed-text", "embeddings": [[0.5, -0.25], [0.0, 1.0]]})
	assert_int(vectors.size()).is_equal(2)
	assert_array(Array(vectors[0])).is_equal([0.5, -0.25])
	assert_array(Ai.embeddings_of({"error": "model \"nomic-embed-text\" not found, try pulling it first"})).is_empty()
	assert_array(Ai.embeddings_of({"embeddings": [[]]})).is_empty()
	assert_array(Ai.embeddings_of(null)).is_empty()
	AiSettings.override = {"backend": "canned"}
	var ai: Ai = auto_free(Ai.new())
	add_child(ai)
	assert_array(await ai.embed(["a wedding in the family"])).is_empty()  # (offline)
	assert_str(str(AiSettings.load_settings()["embed_model"])).is_equal("embeddinggemma")  # (the default)
	assert_bool(Ai.EMBED_PREFIXES.has("embeddinggemma")).is_true()  # (its task marks, or it picks worse)
