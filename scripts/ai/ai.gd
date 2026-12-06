extends Node
## Asks the AI for a JSON reply, checks it, and retries with feedback if it's wrong.
##
## The game owns the facts: nothing the AI says is used until a validator approves it.
## A validator is a Callable that takes the parsed reply and returns "" if it's usable,
## or a short description of the problem (which is fed back to the AI on the retry).
## Validators may tidy the data in place (trim text, fix types).
##
## Two backends, chosen by scripts/ai/ai_settings.gd: the local LLM via Ollama, or the canned
## AI (offline mode). In "auto" mode it uses Ollama, and switches to canned for the rest of
## the session if Ollama fails, emitting offline_started so the game can say so.

signal offline_started(reason: String)

const OllamaClient = preload("res://scripts/ai/ollama_client.gd")
const CannedAi = preload("res://scripts/ai/canned_ai.gd")
const AiSettings = preload("res://scripts/ai/ai_settings.gd")
const DebugLog = preload("res://scripts/debug_log.gd")

@export var max_attempts := 3
## In "auto" mode, how long to wait for Ollama to answer "are you there?" before going offline.
const SERVER_CHECK_SECONDS := 3.0
## An urgent ask (a newcomer's way in) that waited this long for its turn is noted (_turn).
const SLOW_TURN_SECONDS := 3.0
## A reason in the notes is cut to this many characters.
const NOTE_MOST := 200
## What some embedding models want before each text, by what it is: the task marks each was trained
## with and picks better with, one for what's being looked for ("query") and one for what's
## searched ("document"): embeddinggemma's from Google's model card, nomic-embed-text's its own
## (3 Dec, tried on this PC).
const EMBED_PREFIXES := {
	"embeddinggemma": {"query": "task: search result | query: ", "document": "title: none | text: "},
	"nomic-embed-text": {"query": "search_query: ", "document": "search_document: "},
}
const EMBED_SECONDS := 20.0  # an embedding request's wait (the first loads the model: a few seconds)
const LET_GO_SECONDS := 10  # let_go: how long Ollama's given to unload the model before the faces go ahead anyway

## Test hook: behave as if Ollama can't be reached, instantly. Leave alone otherwise.
static var simulate_unreachable := false
## Test hook: how long the canned AI "thinks" before each reply (0: just a frame), so tests
## can check what the game does while it waits for the AI.
static var canned_think_seconds := 0.0

## Why the last ask_json() call failed, in plain words.
var last_error := ""
## The last let_go: whether Ollama really unloaded the model, and how long it took.
var last_let_go := {}
## True when replies come from the canned AI rather than the LLM.
var offline := false
## Why we're offline: chosen in the settings, or why Ollama failed.
var offline_reason := ""
var settings := {}

var _client: OllamaClient
var _canned := CannedAi.new()
var _auto_fallback := false
var _checking_server := false
var embed_off := ""  # why embeddings are off for this session ("" while they're on: see embed)
var _embedded := false  # the embedding model's been used (so let_go unloads it too)
var _calls := 0  # (each call to Ollama numbered, for what's being waited on: DebugLog.waiting)
var _queue: Array = []  # asks waiting for Ollama's turn: [0 urgent or 1 not, _ticket] (_turn)
var _ticket := 0

signal _server_checked
## Every frame, while this node's alive. Waits are on it rather than on the scene tree, so a wait
## that's going on when the bar closes (the scene freed, in a test) is simply dropped, rather
## than resuming in a node that's gone (Godot's "class instance is gone" error).
signal _frame
## After every ask_json(), for the stats: what it was for, how long it took (retries
## included), the problems with any replies that were rejected, and whether it got a
## usable reply in the end.
signal answered(purpose: String, seconds: float, problems: Array, ok: bool)
## Each reply that was rejected, with what it said, for the logs (so a rejection can be checked
## afterwards: was the reply wrong, or the check?).
## Each call to Ollama as its turn comes, for the stats: how long it waited behind the others,
## and whether it was urgent (a newcomer's way in: _turn).
signal queued(purpose: String, seconds: float, urgent: bool)
signal rejected(purpose: String, problem: String, reply: String, about: String)  # (about: whoever the reply was for, the request's "who": the NG reel's)


func _process(_delta: float) -> void:
	_frame.emit()


func _ready() -> void:
	settings = AiSettings.load_settings()
	_client = OllamaClient.new()
	_client.base_url = str(settings["server"])
	_client.model = str(settings["model"])
	add_child(_client)
	_auto_fallback = settings["backend"] == "auto"
	if settings["backend"] == "canned":
		offline = true
		offline_reason = "chosen in the AI settings"
	elif _auto_fallback:
		_check_server()


## Use with await. request says what's being asked, for the canned AI: {"purpose": ...,
## plus context}; the LLM ignores it and reads the messages instead. Returns the approved
## Dictionary, or {} if it couldn't get a usable reply (see last_error).
func ask_json(messages: Array, validator: Callable, options: Dictionary = {}, request: Dictionary = {}) -> Dictionary:
	var started := Time.get_ticks_msec()
	var problems: Array = []
	var result: Dictionary = await _ask(messages, validator, options, request, problems)
	if result.is_empty():  # (in the night's notes, with its time: the stats only count them)
		DebugLog.say("AI", "gave up on %s after %.1fs and %d turned down: %s" % [_purpose(request), (Time.get_ticks_msec() - started) / 1000.0, problems.size(), last_error.left(NOTE_MOST)])
	answered.emit(str(request.get("purpose", "")), (Time.get_ticks_msec() - started) / 1000.0, problems, not result.is_empty())
	return result


func _ask(messages: Array, validator: Callable, options: Dictionary, request: Dictionary, problems: Array) -> Dictionary:
	if _checking_server:
		await _server_checked
	if offline:
		return await _ask_canned(validator, request, problems)
	last_error = ""
	var convo := messages.duplicate()
	var tries := int(request.get("tries", max_attempts))
	var stopped := 0  # replies Ollama gave up on part-way (see below)
	for attempt in tries:
		var reply: Array
		_calls += 1
		var waiting := "the AI (%s, call %d)" % [_purpose(request), _calls]
		var asked_at := Time.get_ticks_msec()
		DebugLog.waiting(waiting)  # (what a freeze note says it was waiting on: watchdog.gd)
		if simulate_unreachable:
			await _frame
			reply = [false, "Can't reach Ollama (simulated for a test)."]
		else:
			await _turn(request)  # (another's reply still coming: one at a time, the urgent first)
			_client.chat(convo, true, options)
			reply = await _client.finished
		DebugLog.done(waiting)
		if not reply[0]:
			DebugLog.say("AI", "no answer for %s (try %d) after %.1fs: %s" % [_purpose(request), attempt + 1, (Time.get_ticks_msec() - asked_at) / 1000.0, str(reply[1]).left(NOTE_MOST)])
		if not reply[0] and OllamaClient.stopped_mid_reply(str(reply[1])) and stopped + 1 < tries:
			# Ollama's there, but gave up on this reply (stuck repeating itself, say): a bad
			# reply like any other, asked for again afresh (there's nothing to correct). Only
			# if every try goes that way is it treated as Ollama not answering.
			stopped += 1
			var stopped_why := "Ollama stopped the reply part-way (%s)" % str(reply[1])
			problems.append(stopped_why)
			rejected.emit(str(request.get("purpose", "")), stopped_why, "", str(request.get("who", "")))
			last_error = "the AI's reply was rejected %d times (last time because %s)" % [attempt + 1, stopped_why]
			convo = messages.duplicate()
			continue
		if not reply[0]:
			# Ollama didn't answer at all: retrying straight away won't help.
			if _auto_fallback:
				_go_offline(str(reply[1]))
				return await _ask_canned(validator, request, problems)
			last_error = str(reply[1])
			return {}
		var content := str(reply[1])
		var json := JSON.new()  # (quietly: a reply that isn't JSON is retried like any other bad reply)
		var data = json.data if json.parse(content) == OK else null
		var problem: String = validator.call(data)
		if problem == "":
			return data
		problems.append(problem)
		rejected.emit(str(request.get("purpose", "")), problem, content, str(request.get("who", "")))
		DebugLog.say("AI", "turned down %s (try %d): %s" % [_purpose(request), attempt + 1, problem.left(NOTE_MOST)])
		last_error = "the AI's reply was rejected %d times (last time because %s)" % [attempt + 1, problem]
		convo = messages.duplicate()
		convo.append({"role": "assistant", "content": content})
		convo.append({"role": "user", "content": "That reply can't be used because %s. Try again, replying with only the JSON object." % problem})
	return {}


## Waits for Ollama's turn: one reply at a time, and while one's coming the others queue, the
## urgent (request "urgent": someone at the tarp being invented, or waiting on their order) ahead
## of the rest, otherwise in the order they asked. (Stage 7, 6 Dec: whoever's frame came first got
## it, so a newcomer's order waited behind chat lines and their retries: greeted after 17.6 game
## minutes, a first drink after 40, against 4 and 11 with the canned AI.) Emits queued.
func _turn(request: Dictionary) -> void:
	var urgent := bool(request.get("urgent", false))
	var asked := Time.get_ticks_msec()
	if _client.busy or not _queue.is_empty():
		_ticket += 1
		var mine := [0 if urgent else 1, _ticket]
		_queue.append(mine)
		while _client.busy or _next_in_queue() != mine:
			await _frame
		_queue.erase(mine)
	var waited := (Time.get_ticks_msec() - asked) / 1000.0
	if urgent and waited >= SLOW_TURN_SECONDS:
		DebugLog.say("AI", "%s waited %.1fs for its turn (%d still queued)" % [_purpose(request), waited, _queue.size()])
	queued.emit(_purpose(request), waited, urgent)


## Whose turn's next: the first urgent ask, or if none, the first ask.
func _next_in_queue() -> Array:
	var best: Array = []
	for one in _queue:
		if best.is_empty() or int(one[0]) < int(best[0]) or (int(one[0]) == int(best[0]) and int(one[1]) < int(best[1])):
			best = one
	return best


## The queue as it stands, for the tests: [0 urgent or 1 not, the order asked] for each waiting.
func queue_order() -> Array:
	return _queue.duplicate(true)


static func _purpose(request: Dictionary) -> String:
	var purpose := str(request.get("purpose", ""))
	return purpose if purpose != "" else "other"


func _ask_canned(validator: Callable, request: Dictionary, problems: Array) -> Dictionary:
	last_error = ""
	for attempt in int(request.get("tries", max_attempts)):
		# A frame's pause, so the game behaves the same as with a real (slower) AI.
		await _frame
		var thinking := canned_think_seconds
		while thinking > 0.0:
			thinking -= get_process_delta_time()
			await _frame
		var data = _canned.reply(request)
		var problem: String = validator.call(data)
		if problem == "":
			return data
		problems.append(problem)
		rejected.emit(str(request.get("purpose", "")), problem, JSON.stringify(data), str(request.get("who", "")))
		DebugLog.say("AI", "turned down %s from the canned AI (try %d): %s" % [_purpose(request), attempt + 1, problem.left(NOTE_MOST)])
		last_error = "the canned reply was rejected %d times (last time because %s)" % [attempt + 1, problem]
	return {}


## Auto mode: ask Ollama "are you there?" with a short time limit, and go offline straight
## away if it doesn't answer, rather than waiting for a full request to time out (which can
## take minutes when nothing's listening). Requests wait for this check to finish.
func _check_server() -> void:
	_checking_server = true
	# Wait a frame so the game has connected to offline_started before we might emit it.
	await _frame
	var reachable := false
	if not simulate_unreachable:
		var http := HTTPRequest.new()
		http.timeout = SERVER_CHECK_SECONDS
		add_child(http)
		if http.request(str(settings["server"]) + "/api/tags") == OK:
			var result: Array = await http.request_completed
			reachable = result[0] == HTTPRequest.RESULT_SUCCESS and result[1] == 200
		http.queue_free()
	_checking_server = false
	if not reachable:
		_go_offline("couldn't reach Ollama at %s" % settings["server"])
	_server_checked.emit()


func _go_offline(reason: String) -> void:
	offline = true
	offline_reason = reason
	offline_started.emit(reason)


## Warms the model up (the title screen, through Game.warm_up_ai): Ollama unloads it after
## keep_alive's idle minutes, and the first reply then waits up to a minute for it to load.
## Use with await. What happened: {"ok", "seconds", "why"} (why: the error, or "" if it loaded);
## {} if it wasn't sent because the AI's offline (offline_reason says why).
func warm_up() -> Dictionary:
	if _checking_server:
		await _server_checked
	if offline or simulate_unreachable:
		return {}
	var started := Time.get_ticks_msec()
	_client.warm_up()
	var result: Array = await _client.finished
	return {"ok": bool(result[0]), "seconds": (Time.get_ticks_msec() - started) / 1000.0, "why": "" if bool(result[0]) else str(result[1])}


## Lets the GPU go: asks Ollama to unload the model now (keep_alive 0), so the image model has
## the GPU to itself (ai/portrait_maker.gd); the next ask loads it again. Ollama says yes before
## it's unloaded, so its loaded models (/api/ps) are asked after until ours has gone, up to
## LET_GO_SECONDS (29 Nov: ComfyUI loading beside a model still there spilled into the PC's RAM).
## Whether Ollama said yes (false offline, or if it didn't answer); last_let_go says if it went
## ("ollama_gone", "ollama_ms", "others": other models still on the GPU), for the faces' stats.
## Use with await.
func let_go() -> bool:
	last_let_go = {}
	if offline or simulate_unreachable:
		return false
	var began := Time.get_ticks_msec()
	var model := str(settings["model"])
	var body := JSON.stringify({"model": model, "keep_alive": 0})
	var reply := await _ask_server("/api/generate", HTTPClient.METHOD_POST, body, SERVER_CHECK_SECONDS * 4.0)
	var done := bool(reply[0])
	if not done:
		return false
	if _embedded:  # (the embedding model too: it's small, but the faces want all the room there is)
		await _ask_server("/api/embed", HTTPClient.METHOD_POST, JSON.stringify({"model": str(settings["embed_model"]), "input": "", "keep_alive": 0}), SERVER_CHECK_SECONDS * 4.0)
		_embedded = false
	var loaded := {"ours": true, "others": []}
	while Time.get_ticks_msec() - began < LET_GO_SECONDS * 1000:
		var listing := await _ask_server("/api/ps", HTTPClient.METHOD_GET, "", SERVER_CHECK_SECONDS)
		if not bool(listing[0]):
			break
		loaded = still_loaded(listing[1], model)
		if not bool(loaded["ours"]) or not is_inside_tree():
			break
		await get_tree().create_timer(0.5).timeout
	last_let_go = {"ollama_gone": not bool(loaded["ours"]), "ollama_ms": Time.get_ticks_msec() - began, "others": loaded["others"]}
	DebugLog.say("AI", "Ollama %s%s" % [("let go of %s in %.1fs" % [model, int(last_let_go["ollama_ms"]) / 1000.0]) if bool(last_let_go["ollama_gone"]) else "STILL HAD %s on the GPU after %.0fs" % [model, int(last_let_go["ollama_ms"]) / 1000.0],
		(" · still on the GPU: " + ", ".join(PackedStringArray(loaded["others"]))) if not (loaded["others"] as Array).is_empty() else ""])
	return done


## Embeddings: each text turned into its vector (a list of numbers, close for texts that mean
## similar things: rules/moments.gd) by the embedding model (settings "embed_model") through
## Ollama's /api/embed. Use with await. One PackedFloat32Array a text, in order; [] if there's no
## embedding to be had: offline, no model set, or Ollama said no (a model not pulled: said once in
## the notes, and off for the rest of the session, so the game picks by words instead).
## kind: "query" (what's being looked for: tonight) or "document" (what's searched: the moments),
## for models that want each marked (EMBED_PREFIXES); "" for neither.
func embed(texts: Array, kind: String = "") -> Array:
	if texts.is_empty() or offline or simulate_unreachable or embed_off != "" or str(settings.get("embed_model", "")) == "":
		return []
	if _checking_server:
		await _server_checked
	var model := str(settings["embed_model"])
	var started := Time.get_ticks_msec()
	var prefix := str(EMBED_PREFIXES.get(model.trim_suffix(":latest"), {}).get(kind, ""))
	var reply := await _ask_server("/api/embed", HTTPClient.METHOD_POST, JSON.stringify({"model": model, "input": texts.map(func(t): return prefix + str(t)), "keep_alive": "30m"}), EMBED_SECONDS)
	var vectors: Array = embeddings_of(reply[1]) if bool(reply[0]) else []
	if vectors.size() != texts.size():
		embed_off = "Ollama gave no embeddings from %s (is it pulled? ollama pull %s)" % [model, model]
		DebugLog.say("AI", embed_off + ": picking regulars' moments by their words instead")
		return []
	_embedded = true
	DebugLog.say("AI", "embedded %d text%s with %s in %d ms" % [texts.size(), "" if texts.size() == 1 else "s", model, Time.get_ticks_msec() - started])
	return vectors


## The vectors in Ollama's /api/embed reply ({"embeddings": [[numbers]]}), each a
## PackedFloat32Array; [] if it isn't one.
static func embeddings_of(reply: Variant) -> Array:
	if not (reply is Dictionary) or not (reply.get("embeddings", null) is Array):
		return []
	var out: Array = []
	for each in reply["embeddings"]:
		if not (each is Array) or (each as Array).is_empty():
			return []
		out.append(PackedFloat32Array(each))
	return out


## From Ollama's /api/ps reply (its loaded models): whether this model's still loaded ("ours"),
## and the other models with something on the GPU ("others": their names).
static func still_loaded(ps: Variant, model: String) -> Dictionary:
	var ours := false
	var others := []
	var models = ps.get("models", []) if ps is Dictionary else []
	for each in (models if models is Array else []):
		if not each is Dictionary:
			continue
		var tag := str(each.get("name", each.get("model", "")))
		if tag == model or tag.trim_suffix(":latest") == model.trim_suffix(":latest"):
			ours = true
		elif int(each.get("size_vram", 0)) > 0:
			others.append(tag)
	return {"ours": ours, "others": others}


## A request to the Ollama server: [answered with 200, the reply's JSON (or null)]. Use with await.
func _ask_server(path: String, method: int, body: String, seconds: float) -> Array:
	var http := HTTPRequest.new()
	http.timeout = seconds
	add_child(http)
	var answer := [false, null]
	if http.request(str(settings["server"]) + path, PackedStringArray(["Content-Type: application/json"]), method, body) == OK:
		var result: Array = await http.request_completed
		if result[0] == HTTPRequest.RESULT_SUCCESS and result[1] == 200:
			answer = [true, JSON.parse_string((result[3] as PackedByteArray).get_string_from_utf8())]
	http.queue_free()
	return answer
