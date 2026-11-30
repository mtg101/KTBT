extends Node
## Faces of their own (PLAN.md, Next stages): Godot driving the image model, FLUX.2 Klein 4B in
## ComfyUI on this PC, as the helper does for the art (tools/autoplay_mcp.ps1): starting ComfyUI
## from its folder (the faces settings, ai/ai_settings.gd, or tools/comfyui_path.txt), filling
## tools/art/klein_api.json's prompt, seed and size, queueing it (/prompt), waiting for it
## (/history) and fetching the picture (/view), which rules/portrait_split.gd splits into a
## portrait (on a worker thread: about 2.5 seconds a picture). Only in the gaps when the GPU's
## free (visit.gd lets Ollama go first, Ai.let_go): open(), make() as many as wanted, close().
## redraw() makes a face's TV moods from its calm picture, as the library's reaction faces were
## (tools/art/portraits.py): the picture sent up (/upload/image), tools/art/klein_edit_api.json
## queued with its Load Image set to it, each picture split into a close-up (react_split) and the
## best seed of each mood picked against the calm one's (react_score, best()).
## A ComfyUI that was already running is used and left running; one started here is stopped.
## Anything going wrong is said in last_error and the notes, and the caller keeps the library's
## face. Tests hand it pictures (Hooks.fake_comfy) instead of ComfyUI.

const AiSettings = preload("res://scripts/ai/ai_settings.gd")
const PortraitSplit = preload("res://scripts/rules/portrait_split.gd")
const PortraitRules = preload("res://scripts/rules/portraits.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const Hooks = preload("res://scripts/test_hooks.gd")

const URL := "http://127.0.0.1:8188"
const WORKFLOW := "res://tools/art/klein_api.json"
const EDIT_WORKFLOW := "res://tools/art/klein_edit_api.json"  # (the moods: a picture redrawn)
const MOOD_SEEDS_APART := 10  # a mood's seeds from the last mood's, as portraits.py's jobs
const PATH_FILE := "res://tools/comfyui_path.txt"  # (this PC's own, as the helper's: not in git)
const START_SECONDS := 90  # ComfyUI takes 10 to 30 seconds to start
## ComfyUI's start-up switches so it fits beside everything else on a 12 GB card (29 Nov: the
## text encoder at full size, 7.7 GB, and the image model, 3.9 GB, filled it, so every mood's new
## prompt swapped them in and out: 7 to 71s a picture, three given up on; and it pinned 19.6 GB
## of the PC's RAM): the text encoder kept at 8 bits (about 3.9 GB), and no RAM pinned. Since
## ComfyUI 0.45's "dynamic VRAM" loader (on by default) the 8-bit switch is ignored (29 Nov: the
## text encoder staged at 7.7 GB again, 11.7 GB on a card with 10.8 free, 1-2 GB spilled into the
## PC's RAM and the PC crawled), so that loader's turned off, and 1.5 GB is kept back for the game
## and Windows. One its version doesn't know stops it at once ("unrecognized arguments"): started
## again without just those (kept_switches).
const MEMORY_SWITCHES := ["--disable-dynamic-vram", "--fp8_e4m3fn-text-enc", "--disable-pinned-memory", "--reserve-vram", "1.5"]
## The faces' text encoder (ComfyUI's models/text_encoders), as the workflows name it: the 8-bit
## copy tools/make_small_text_encoder.bat makes from the full-size one (about 4.4 GB, not 8) when
## it's there, else the full one (29 Nov: even with the old loader the full one left the PC
## crawling and never finished a picture). The helper picks it the same way.
const TEXT_ENCODER := "qwen_3_4b.safetensors"
const SMALL_TEXT_ENCODER := "qwen_3_4b_fp8.safetensors"
## The dynamic VRAM loader stays off with the 8-bit copy too (29 Nov, night 23: left on with it,
## the GPU down to 1.4 GB free and the second picture 37s setting up, 42s in all, where with it
## off the night before every picture was about 13s and the GPU never under 6.8 GB free).
## A text encoder loaded bigger than this (MB) is the full-size one, unless ComfyUI's log says it
## loaded it at 8 bits (its "dtype: torch.float8_e4m3fn": ComfyUI counts the 8-bit one at 7.7 GB
## too, 29 Nov).
const TEXT_ENCODER_MAX_MB := 5000
## Less than this free on the GPU while making (GB) and Windows spills into the PC's RAM.
const GPU_LOW_GB := 1.0
const PICTURE_SECONDS := 180  # one picture at most (the first loads the model: about 5 seconds each after)
const POLL_SECONDS := 0.25  # how often a picture's asked after (it was a second: half a second lost a picture)
const WIDTH := PortraitSplit.W * PortraitSplit.SAMPLE  # 768 x 960, as the library's
const HEIGHT := PortraitSplit.H * PortraitSplit.SAMPLE

var last_error := ""
## After each picture asked for, made or not (make() and redraw()): for the PD's backstage note.
signal picture_done
## Each picture that came out (make() and redraw()), as ComfyUI made it, before it's split: for
## the summary page, so the PD can watch the shoot (person: as given; mood: "" for a casting photo).
signal picture_made(picture: Image, person: String, mood: String)
## What it did, for the night's stats: "started" and "stopped" (ComfyUI, by us), "already" (it was
## running), "made", "failed" (pictures), "seconds" (open to close).
var counts := {}
var _pid := -1
var _logs := ""  # (where ComfyUI's logs go, once it's started here)
var _started := false
var _opened_at := 0
var _workflow := {}
var _edit := {}
var _text_encoder := ""  # (the file the workflows are given: text_encoder_in, once ComfyUI's folder is known)
var _launch := ""  # launch(): "" (not used), "starting", "done"
var _launched_problem := ""  # launch()'s start: "" when ComfyUI answered, otherwise why not
## When launch()'s start is done (answering or not).
signal launched
## The edit workflow redraw() reads (tests point it somewhere else).
var edit_workflow := EDIT_WORKFLOW
## "Do it another time" (stop_soon): the picture being made is finished and handed back, and no
## more are asked for (make() and redraw() return what they've done).
var stopping := false
## With Hooks.fake_comfy: each workflow that would have been queued, in turn, for the tests.
var sent: Array = []
## With Hooks.fake_comfy: what happened, in turn ("ask <seed>", "split"), for the tests: each
## picture's asked for before the last one's split.
var order: Array = []


## The ComfyUI folder to start: the setting, else tools/comfyui_path.txt's line; "" if neither
## names a folder with ComfyUI's own Python in it.
static func comfy_folder() -> String:
	var chosen := str(AiSettings.load_settings().get("comfyui", ""))
	if chosen.strip_edges() == "" and FileAccess.file_exists(PATH_FILE):
		chosen = FileAccess.get_file_as_string(PATH_FILE)
	chosen = clean_path(chosen)
	if chosen == "" or not FileAccess.file_exists(chosen.path_join("python_embeded/python.exe")):
		return ""
	return chosen


## The text encoder file to use in this ComfyUI folder: the 8-bit copy if it's there, else the
## full-size one.
static func text_encoder_in(folder: String) -> String:
	if folder != "" and FileAccess.file_exists(_encoders(folder).path_join(SMALL_TEXT_ENCODER)):
		return SMALL_TEXT_ENCODER
	return TEXT_ENCODER


static func _encoders(folder: String) -> String:
	return folder.path_join("ComfyUI/models/text_encoders")


## For the notes: which text encoder file, and its size on disk ("qwen_3_4b_fp8.safetensors, the
## 8-bit copy, 4.4 GB").
static func text_encoder_note(folder: String, file: String) -> String:
	var text := file + (", the 8-bit copy" if file == SMALL_TEXT_ENCODER else ", FULL SIZE (no 8-bit copy yet: tools/make_small_text_encoder.bat makes one)")
	if folder == "":
		return text
	var reader := FileAccess.open(_encoders(folder).path_join(file), FileAccess.READ)
	if reader != null:
		text += ", %.1f GB" % (reader.get_length() / 1073741824.0)
		reader.close()
	return text


## A copy of a workflow with its text encoder loader (CLIPLoader) given this file; unchanged if
## file is "".
static func with_text_encoder(workflow: Dictionary, file: String) -> Dictionary:
	var out: Dictionary = workflow.duplicate(true)
	if file == "":
		return out
	for id in out:
		var node = out[id]
		if node is Dictionary and str(node.get("class_type", "")) == "CLIPLoader" and node.get("inputs") is Dictionary and (node["inputs"] as Dictionary).has("clip_name"):
			node["inputs"]["clip_name"] = file
	return out


## ComfyUI's start-up switches for this text encoder file: all of MEMORY_SWITCHES, for the 8-bit
## copy as for the full-size one (the dynamic loader off for both: see TEXT_ENCODER_MAX_MB).
static func switches_for(_file: String) -> Array:
	return MEMORY_SWITCHES.duplicate()


## A folder as written in a file or a setting: its first line, without quotes or a trailing slash.
static func clean_path(text: String) -> String:
	var line := text.strip_edges().split("\n", false)
	if line.is_empty():
		return ""
	return line[0].strip_edges().trim_prefix("\"").trim_suffix("\"").rstrip("\\/")


## The workflow to queue for one picture: a copy of the exported one with the prompt in its
## (first, not negative) text box, the seed, the size (the Klein template's Width and Height
## boxes) and where it's saved; its whole numbers as whole numbers (JSON gives floats). reference:
## the picture an edit workflow redraws (its Load Image's, as ComfyUI named it when it was sent
## up), and its Scale To Total Pixels set to width x height (the picture's own size, not 1 megapixel).
## {} if it has no prompt box, or a reference and no Load Image.
static func workflow_for(base: Dictionary, prompt: String, pic_seed: int, width: int, height: int, prefix: String, reference: String = "") -> Dictionary:
	var workflow: Dictionary = _whole(base.duplicate(true))
	var prompted := false
	var loaded := reference == ""
	for id in workflow:
		var node = workflow[id]
		if not node is Dictionary or not (node as Dictionary).get("inputs") is Dictionary:
			continue
		var inputs: Dictionary = node["inputs"]
		var type := str(node.get("class_type", ""))
		var meta = node.get("_meta", {})
		var title := str(meta.get("title", "")) if meta is Dictionary else ""
		if type.begins_with("CLIPTextEncode") and inputs.has("text") and not "Negative" in title and not prompted:
			inputs["text"] = prompt
			prompted = true
		for field in ["seed", "noise_seed"]:
			if inputs.has(field) and not inputs[field] is Array:
				inputs[field] = pic_seed
		if inputs.has("width") and inputs.has("height") and not inputs["width"] is Array:
			inputs["width"] = width
			inputs["height"] = height
		if type == "PrimitiveInt" and title == "Width":
			inputs["value"] = width
		if type == "PrimitiveInt" and title == "Height":
			inputs["value"] = height
		if type == "SaveImage":
			inputs["filename_prefix"] = prefix
		if type == "ImageScaleToTotalPixels" and reference != "" and inputs.has("megapixels"):
			inputs["megapixels"] = width * height / 1000000.0  # (the face's own size: the exported 1 megapixel made each mood ~1.36 times the pixels, for nothing)
		if type == "LoadImage" and reference != "" and inputs.has("image"):
			inputs["image"] = reference
			loaded = true
	return workflow if prompted and loaded else {}


static func _whole(value: Variant) -> Variant:
	if value is Dictionary:
		for key in value:
			value[key] = _whole(value[key])
	elif value is Array:
		for k in (value as Array).size():
			value[k] = _whole(value[k])
	elif value is float and is_equal_approx(value, roundf(value)) and absf(value) < 9.0e15:
		return int(value)
	return value


## No more pictures after the one being made (the PD's "Do it another time" on the summary page):
## make() and redraw() finish it, keep it, and hand back what they've done. Noted once.
func stop_soon() -> void:
	if stopping:
		return
	stopping = true
	counts["stopped_early"] = true
	DebugLog.say("Faces", "asked to stop: the picture being made is finished, no more asked for")


## Gets ComfyUI answering: already running (used, and left running), or started from its folder
## and waited for. "" when it's answering, otherwise why not (in last_error too). After launch(),
## it waits for that start instead (counts "early", and "waited_ms": how long it still had to).
func open() -> String:
	_opened_at = Time.get_ticks_msec()
	if _launch == "":
		counts = {"made": 0, "failed": 0}
		var problem := await _start()
		if problem == "":
			await _note_gpu()
		return problem
	counts["early"] = true
	var since := Time.get_ticks_msec()
	if _launch == "starting":
		await launched
	counts["waited_ms"] = Time.get_ticks_msec() - since
	DebugLog.say("Faces", "ComfyUI was started early, while the bar was made: %s" % ("ready, %.1fs still to wait for it" % (int(counts["waited_ms"]) / 1000.0) if _launched_problem == "" else "it failed (%s)" % _launched_problem))
	if _launched_problem == "":
		await _note_gpu()
	return _launched_problem


## Starts ComfyUI (or finds it running) without waiting, so its start-up (no GPU needed: the model
## loads with the first picture) overlaps the AI making the bar; open() then waits for it. Once.
func launch() -> void:
	if _launch != "":
		return
	_launch = "starting"
	counts = {"made": 0, "failed": 0}
	DebugLog.say("Faces", "starting ComfyUI early, while the AI makes the bar")
	_launched_problem = await _start()
	_launch = "done"
	launched.emit()


## open()'s work: the workflow read, then ComfyUI found running or started and waited for.
func _start() -> String:
	if not Hooks.fake_comfy.is_empty():
		counts["fake"] = true
		return ""
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(WORKFLOW)) if FileAccess.file_exists(WORKFLOW) else null
	if not parsed is Dictionary:
		return _fail("no workflow at %s (ComfyUI's Workflow > Export (API))" % WORKFLOW)
	var folder := comfy_folder()
	_text_encoder = text_encoder_in(folder)
	counts["te_file"] = "8-bit" if _text_encoder == SMALL_TEXT_ENCODER else "full"
	DebugLog.say("Faces", "text encoder: " + text_encoder_note(folder, _text_encoder))
	_workflow = with_text_encoder(parsed, _text_encoder)
	if await _answers():
		counts["already"] = true
		DebugLog.say("Faces", "ComfyUI's already running: using it (and leaving it running)")
		return ""
	if OS.get_name() != "Windows":
		return _fail("ComfyUI isn't running, and it's only started on Windows")
	if folder == "":
		return _fail("can't find ComfyUI: its folder goes in ai_settings.cfg's comfyui, or on one line in tools/comfyui_path.txt")
	var logs := ProjectSettings.globalize_path("res://logs/" if OS.has_feature("editor") else "user://logs/")
	DirAccess.make_dir_recursive_absolute(logs)
	var switches: Array = switches_for(_text_encoder)
	var problem := _run_comfy(folder, logs, switches)
	if problem != "":
		return problem
	var since := Time.get_ticks_msec()  # (by the clock: counting the waits missed each check's own time, up to 3s: night 1's "14 seconds" was 34)
	while Time.get_ticks_msec() - since < START_SECONDS * 1000:
		await get_tree().create_timer(0.5).timeout
		if not is_inside_tree():
			return _fail("closed while ComfyUI was starting")
		if await _answers():
			counts["start_ms"] = Time.get_ticks_msec() - since
			counts["switches"] = "refused" if switches.is_empty() else ("some" if counts.has("refused") else "on")
			DebugLog.say("Faces", "ComfyUI answering after %.1f seconds (%s)" % [int(counts["start_ms"]) / 1000.0,
				("its memory switches on: " + " ".join(PackedStringArray(switches))) if not switches.is_empty() else "without its memory switches"])
			return ""
		if not OS.is_process_running(_pid):
			_started = false
			var errors := FileAccess.get_file_as_string(logs + "comfyui_errors.log")
			if switches.is_empty() or refused_switches(errors) == "":
				return _fail("ComfyUI stopped while starting (see logs/comfyui_errors.log)")
			var refused := refused_switches(errors)
			switches = kept_switches(switches, refused)
			counts["refused"] = refused
			DebugLog.say("Faces", "ComfyUI doesn't know some of its memory switches (%s): starting it again with %s" % [refused, ("just " + " ".join(PackedStringArray(switches))) if not switches.is_empty() else "none"])
			problem = _run_comfy(folder, logs, switches)
			if problem != "":
				return problem
	close()
	return _fail("ComfyUI didn't answer within %d seconds (see logs/comfyui_errors.log)" % START_SECONDS)


## Starts ComfyUI from its folder with these switches (a batch file: cmd's quoting, and its
## output into the logs). "" once it's started (not answering yet), otherwise why not.
func _run_comfy(folder: String, logs: String, switches: Array) -> String:
	var starter := ProjectSettings.globalize_path("user://start_comfyui.bat")
	var file := FileAccess.open(starter, FileAccess.WRITE)
	if file == null:
		return _fail("couldn't write %s" % starter)
	file.store_string(start_line(folder, logs, switches))
	file.close()
	_pid = OS.create_process("cmd.exe", ["/c", starter.replace("/", "\\")])
	if _pid <= 0:
		return _fail("couldn't start ComfyUI from %s" % folder)
	_started = true
	_logs = logs
	counts["started"] = true
	DebugLog.say("Faces", "started ComfyUI (from its folder, process %d)" % _pid)
	return ""


## The batch file that starts ComfyUI: its folder, its own Python, the switches, the logs.
static func start_line(folder: String, logs: String, switches: Array) -> String:
	return "@echo off\r\ncd /d \"%s\"\r\n\"%s\" -s ComfyUI\\main.py --windows-standalone-build --disable-auto-launch%s > \"%s\" 2> \"%s\"\r\n" % [
		folder, folder.path_join("python_embeded/python.exe").replace("/", "\\"), "".join(PackedStringArray(switches.map(func(each): return " " + str(each)))),
		(logs + "comfyui.log").replace("/", "\\"), (logs + "comfyui_errors.log").replace("/", "\\")]


## The switches ComfyUI's error log says it doesn't know ("main.py: error: unrecognized
## arguments: --x --y"), or "" if it doesn't say that.
static func refused_switches(errors: String) -> String:
	var at := errors.find("unrecognized arguments:")
	if at == -1:
		return ""
	return errors.substr(at + "unrecognized arguments:".length()).get_slice("\n", 0).strip_edges()


## The switches less those ComfyUI refused ("--x --y", as refused_switches): a refused switch's
## value goes with it ("--reserve-vram 1.5" refused is both words).
static func kept_switches(switches: Array, refused: String) -> Array:
	var gone := Array(refused.split(" ", false))
	var kept := []
	for i in switches.size():
		var each := str(switches[i])
		if gone.has(each) and not each.begins_with("--") and i > 0 and gone.has(str(switches[i - 1])):
			continue  # (a refused switch's value)
		if gone.has(each) and each.begins_with("--"):
			continue
		kept.append(each)
	return kept


## What ComfyUI's log says it put on the GPU, by model, in MB: {"Flux2TEModel_": 3836, ...}, the
## biggest each time, from "Requested to load X" then "loaded completely; ... N MB loaded" (or
## "loaded partially"), or the dynamic loader's "Model X prepared for dynamic VRAM loading. N MB
## Staged"; "dynamic": true when that loader was on; and "te_dtype", the text encoder's dtype
## ("float8_e4m3fn") from "CLIP/text encoder model load device: ..., dtype: torch.X". So the notes can tell when a model loaded
## at full size (29 Nov: the 8-bit switch ignored) without anyone watching Task Manager.
static func loaded_models(log_text: String) -> Dictionary:
	var out := {}
	var models := {}
	var asked := ""
	var mb := RegEx.create_from_string("([0-9.]+) ?MB (?:loaded|Staged)")
	for raw in log_text.replace("\r", "\n").split("\n"):
		var line := str(raw)
		if line.contains("DynamicVRAM support detected and enabled"):
			out["dynamic"] = true
		if line.contains("text encoder model load device") and line.contains("dtype: torch."):
			out["te_dtype"] = line.substr(line.find("dtype: torch.") + "dtype: torch.".length()).strip_edges().split(",")[0]
		var at := line.find("Requested to load ")
		if at != -1:
			asked = line.substr(at + "Requested to load ".length()).strip_edges()
			continue
		var model := asked
		var dyn := line.find("prepared for dynamic VRAM loading")
		if dyn != -1:
			var model_at := line.find("Model ")
			model = line.substr(model_at + 6, dyn - model_at - 7).strip_edges() if model_at != -1 and model_at < dyn else ""
		elif not line.contains("loaded completely") and not line.contains("loaded partially"):
			continue
		var found := mb.search(line)
		if model == "" or found == null:
			continue
		models[model] = maxi(int(models.get(model, 0)), roundi(float(found.get_string(1))))
		if line.contains("loaded partially"):
			out["partial"] = true
	out["models"] = models
	return out


## The text encoder's size from loaded_models (MB), 0 if it wasn't in the log.
static func text_encoder_mb(loaded: Dictionary) -> int:
	var models: Dictionary = loaded.get("models", {})
	for model in models:
		if str(model).contains("TEModel") or str(model).to_lower().contains("clip"):
			return int(models[model])
	return 0


## Whether the text encoder loaded at full size: bigger than TEXT_ENCODER_MAX_MB, and not loaded
## at 8 bits by its dtype.
static func text_encoder_full(loaded: Dictionary) -> bool:
	return text_encoder_mb(loaded) > TEXT_ENCODER_MAX_MB and not str(loaded.get("te_dtype", "")).begins_with("float8")


## For the notes: "Flux2TEModel_ 3836 MB, Flux2 3882 MB, AutoencoderKL 160 MB", with what's wrong.
static func loaded_text(loaded: Dictionary, small_file: bool = false) -> String:
	var models: Dictionary = loaded.get("models", {})
	if models.is_empty():
		return ""
	var parts := PackedStringArray()
	for model in models:
		parts.append("%s %d MB" % [model, int(models[model])])
	var text := ", ".join(parts)
	if loaded.has("te_dtype"):
		text += " (the text encoder at %s)" % str(loaded["te_dtype"])
	if bool(loaded.get("dynamic", false)):
		text += " (its DYNAMIC VRAM loader ON: --disable-dynamic-vram didn't take)" if small_file else " (its dynamic VRAM loader ON: the 8-bit text encoder switch is ignored)"
	if text_encoder_full(loaded):
		text += " (TEXT ENCODER AT FULL SIZE)"
	if bool(loaded.get("partial", false)):
		text += " (some only partly on the GPU)"
	return text


## Stops ComfyUI if it was started here (the GPU back for Ollama); one already running is left
## running, its models unloaded. Use with await (the unloading's a request).
func close() -> void:
	if not counts.has("seconds") and _opened_at > 0:
		counts["seconds"] = roundi((Time.get_ticks_msec() - _opened_at) / 1000.0)
		DebugLog.say("Faces", "ComfyUI's time: " + time_text(counts))
	if not _started:
		if bool(counts.get("already", false)) and not bool(counts.get("freed", false)) and is_inside_tree():
			await _free_gpu()  # (one already running is left running, but without the model on the GPU)
		return
	_started = false
	OS.execute("taskkill", ["/PID", str(_pid), "/T", "/F"])  # (the batch file and ComfyUI's Python under it)
	counts["stopped"] = true
	DebugLog.say("Faces", "stopped ComfyUI: the GPU's Ollama's again")
	_note_loaded()


## Notes what ComfyUI's log says it loaded (after it's stopped: its log's then closed), and keeps
## the text encoder's size and whether the dynamic loader was on for the night stats.
func _note_loaded() -> void:
	if _logs == "" or not FileAccess.file_exists(_logs + "comfyui_errors.log"):
		return
	var loaded := loaded_models(FileAccess.get_file_as_string(_logs + "comfyui_errors.log"))
	var text := loaded_text(loaded, _text_encoder == SMALL_TEXT_ENCODER)
	if text == "":
		DebugLog.say("Faces", "ComfyUI's log doesn't say what it loaded")
		return
	counts["te_mb"] = text_encoder_mb(loaded)
	counts["dynamic"] = bool(loaded.get("dynamic", false))
	if loaded.has("te_dtype"):
		counts["te_dtype"] = str(loaded["te_dtype"])
	DebugLog.say("Faces", "ComfyUI loaded: " + text)


## Asks a ComfyUI that was already running to unload its models (/free), so Ollama gets the
## GPU back without stopping it. Use with await.
func _free_gpu() -> void:
	counts["freed"] = true
	var reply := await _request(URL + "/free", HTTPClient.METHOD_POST, JSON.stringify({"unload_models": true, "free_memory": true}), 5.0)
	counts["unloaded"] = bool(reply[0])
	DebugLog.say("Faces", "ComfyUI (left running) unloaded its models: the GPU's Ollama's again" if reply[0] else "ComfyUI (left running) didn't unload its models (HTTP %d)" % int(reply[1]))


## Where a gap's time went, for the notes: "31 pictures, 300.2s on the GPU (the first 30.1s: the
## model loading) · splits 55.8s, alongside the next picture · ComfyUI started in 12.0s · 340s in all".
static func time_text(faces: Dictionary) -> String:
	var parts := PackedStringArray()
	var pictures := "%d pictures" % (int(faces.get("made", 0)) + int(faces.get("failed", 0)))
	if faces.has("gpu_ms"):
		pictures += ", %.1fs on the GPU" % (int(faces["gpu_ms"]) / 1000.0)
		if faces.has("first_ms"):
			pictures += " (the first %.1fs: the model loading)" % (int(faces["first_ms"]) / 1000.0)
	parts.append(pictures)
	if int(faces.get("cancelled", 0)) > 0:
		parts.append("%d given up on and taken off ComfyUI" % int(faces["cancelled"]))
	if int(faces.get("split_ms", 0)) > 0:
		parts.append("splits %.1fs, alongside the next picture" % (int(faces["split_ms"]) / 1000.0))
	if faces.has("start_ms"):
		parts.append("ComfyUI started in %.1fs" % (int(faces["start_ms"]) / 1000.0))
	if bool(faces.get("early", false)):
		parts.append("started early, %.1fs waited for it" % (int(faces.get("waited_ms", 0)) / 1000.0))
	parts.append("%ds in all" % int(faces.get("seconds", 0)))
	return " · ".join(parts)


func _exit_tree() -> void:
	close()  # (the game closing mid-casting never leaves ComfyUI running)


## count pictures of prompt (seeds from first_seed up), each split into a portrait:
## [{"seed", "picture" (the model's), "split" (rules/portrait_split.gd), "score"}], the ones that
## came out (a picture that fails is counted and noted, and the rest carry on). After open().
## split_name: what the split scores them as (PortraitRules.split_name: balding, glasses), else person.
## Each picture's split while ComfyUI makes the next (it's asked for first), so the GPU's never
## left waiting on the CPU.
func make(prompt: String, person: String, count: int, first_seed: int, split_name: String = "") -> Array:
	var made: Array = []
	var prefix := "ktbt/faces/%s" % person
	var ticket := {}
	var asked := 0  # (pictures asked for: once stopping, no more, and the loop ends after the last)
	if count > 0:
		ticket = await _ask(_workflow, prompt, first_seed, 0, prefix)
		asked = 1
	for k in count:
		if k >= asked:  # (stop_soon: this one never asked for)
			break
		var pic_seed := first_seed + k
		var picture: Image = await _collect(ticket)
		if not is_inside_tree():
			return made
		var why := last_error
		var took := _took(ticket)
		if k + 1 < count and not stopping:
			ticket = await _ask(_workflow, prompt, pic_seed + 1, k + 1, prefix)  # (the next one made while this one's split)
			asked += 1
			if not is_inside_tree():
				return made
		if picture == null:
			counts["failed"] = int(counts.get("failed", 0)) + 1
			DebugLog.say("Faces", "%s, seed %d: no picture (%s)" % [person, pic_seed, why])
			picture_done.emit()
			continue
		var split := await _split(picture, split_name if split_name != "" else person)
		if not is_inside_tree():
			return made
		counts["made"] = int(counts.get("made", 0)) + 1
		picture_made.emit(picture, person, "")
		picture_done.emit()
		await _note_gpu(true)
		if not is_inside_tree():
			return made
		var shares: Dictionary = split.get("shares", {})
		DebugLog.say("Faces", "%s, seed %d: made in %.1fs, split in %.1fs%s, score %.3f (hair %d%%, skin %d%%, cloth %d%%, lines %d%%)" % [person, pic_seed, took,
			int(split.get("ms", 0)) / 1000.0, " (the test's picture's split, kept)" if split.get("kept", false) else " (%d at once)" % int(split.get("pieces", 1)), float(split.get("score", 99.0)), roundi(float(shares.get("hair", 0)) * 100), roundi(float(shares.get("skin", 0)) * 100),
			roundi(float(shares.get("cloth", 0)) * 100), roundi(float(shares.get("lines", 0)) * 100)])
		made.append({"seed": pic_seed, "picture": picture, "split": split, "score": float(split.get("score", 99.0))})
	return made



## A face of someone's own in TV moods (moods: captions.gd REACTIONS's), redrawn from its calm
## picture (the model's, kept with the bar: the face's "picture"), as the library's reaction faces
## were (tools/art/portraits.py): the picture sent up to ComfyUI (/upload/image, so one that was
## already running has it too), then for each mood seeds pictures (seeds from first_seed, each mood
## MOOD_SEEDS_APART on) by the edit workflow, its prompt PortraitRules.react_prompt (glasses said
## outright), each split into its close-up on a worker thread (react_split) and scored against the
## calm one's (react_score); each mood's best seed (PortraitSplit.best). After open(). As make(),
## each picture's split while ComfyUI makes the next, from one mood to the next.
## retry_over: one picture a mood, the next seed (up to seeds) only while the mood's best scores
## worse than it (or none came out): the seeds of a mood were never more than 0.03 apart, so the
## second was mostly time (about 90s a face). Below 0 (the default), every seed, as the library's.
## {mood: {"seed", "picture", "split", "score", "scores": {seed: score}}}, a mood none of whose
## pictures came out {"failed": why}; {} if nothing could be tried (no edit workflow, no calm
## picture, the upload refused: why in last_error and the notes), so the calm face is kept.
## person: who (for the notes and the pictures' names: "owner", a regular's tag).
func redraw(calm: Image, person: String, glasses: bool, moods: Array, seeds: int, first_seed: int, retry_over: float = -1.0) -> Dictionary:
	var out := {}
	if calm == null or calm.is_empty():
		_fail_redraw(person, "no calm picture to redraw")
		return out
	if _edit.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(edit_workflow)) if FileAccess.file_exists(edit_workflow) else null
		if not parsed is Dictionary:
			_fail_redraw(person, "no edit workflow at %s (ComfyUI's Workflow > Export (API))" % edit_workflow)
			return out
		_edit = with_text_encoder(parsed, _text_encoder)
	var reference := await _upload(calm, "ktbt_%s_calm.png" % person)
	if not is_inside_tree():
		return out
	if reference == "":
		_fail_redraw(person, last_error)
		return out
	# Every picture to make, in turn: [mood, seed, prompt, which mood, which seed]. A mood with no
	# face is said at once. With retry_over, a mood's next seed is added at the end when it's needed.
	var jobs: Array = []
	var left := {}  # a mood's pictures still to come
	for m in moods.size():
		var mood := str(moods[m])
		var prompt := PortraitRules.react_prompt(mood, glasses)
		out[mood] = {}  # (keeps the moods in the order asked)
		if prompt == "":
			out[mood] = {"failed": "there's no face for the mood %s" % mood}
			DebugLog.say("Faces", "%s, %s: %s" % [person, mood, out[mood]["failed"]])
			continue
		var first_go := seeds if retry_over < 0.0 else mini(1, seeds)
		left[mood] = first_go
		for n in first_go:
			jobs.append([mood, first_seed + MOOD_SEEDS_APART * m + n, prompt, m, n])
	var tried := {}
	var why := {}
	var ticket := {}
	if not jobs.is_empty():
		ticket = await _ask(_edit, jobs[0][2], jobs[0][1], 0, "ktbt/faces/%s_%s" % [person, jobs[0][0]], reference)
		if not is_inside_tree():
			return _only_done(out)
	var calm_split := await _split(calm, person, true)  # (while the first picture's made)
	if not is_inside_tree():
		return _only_done(out)
	var asked_for := 0  # (which job the ticket's for)
	var k := 0
	while k < jobs.size():
		var mood: String = jobs[k][0]
		var pic_seed: int = jobs[k][1]
		if asked_for != k and stopping:  # (stop_soon: this one never asked for)
			break
		if asked_for != k:  # (a retry added after the last job: not asked for yet)
			ticket = await _ask(_edit, jobs[k][2], pic_seed, k, "ktbt/faces/%s_%s" % [person, mood], reference)
			asked_for = k
			if not is_inside_tree():
				return _only_done(out)
		var picture: Image = await _collect(ticket)
		if not is_inside_tree():
			return _only_done(out)
		var failed_why := last_error
		var took := _took(ticket)
		if k + 1 < jobs.size() and not stopping:
			var next: Array = jobs[k + 1]
			ticket = await _ask(_edit, next[2], next[1], k + 1, "ktbt/faces/%s_%s" % [person, next[0]], reference)  # (the next one made while this one's split)
			asked_for = k + 1
			if not is_inside_tree():
				return _only_done(out)
		if picture == null:
			counts["failed"] = int(counts.get("failed", 0)) + 1
			why[mood] = failed_why
			DebugLog.say("Faces", "%s, %s, seed %d: no picture (%s)" % [person, mood, pic_seed, failed_why])
			picture_done.emit()
		else:
			var split := await _split(picture, person, true)
			if not is_inside_tree():
				return _only_done(out)
			counts["made"] = int(counts.get("made", 0)) + 1
			picture_made.emit(picture, person, mood)
			picture_done.emit()
			await _note_gpu(true)
			if not is_inside_tree():
				return _only_done(out)
			var score := PortraitSplit.react_score(split["part"], calm_split["part"], mood)
			var shown := PortraitSplit.colours(split["part"])
			DebugLog.say("Faces", "%s, %s, seed %d: made in %.1fs, split in %.1fs%s, score %.3f (whites %d, tears %d, blush %d)" % [person, mood, pic_seed, took,
				int(split.get("ms", 0)) / 1000.0, " (the test's picture's split, kept)" if split.get("kept", false) else " (%d at once)" % int(split.get("pieces", 1)), score,
				int(shown["white"]), int(shown["tear"]), int(shown["blush"])])
			if not tried.has(mood):
				tried[mood] = []
			tried[mood].append({"seed": pic_seed, "picture": picture, "split": split, "score": score})
		left[mood] = int(left[mood]) - 1
		var n: int = jobs[k][4]
		if retry_over >= 0.0 and int(left[mood]) == 0 and n + 1 < seeds:
			var at := PortraitSplit.best(tried.get(mood, []))
			var best_score: float = float(tried[mood][at]["score"]) if at >= 0 else INF
			if best_score > retry_over:
				var again := first_seed + MOOD_SEEDS_APART * int(jobs[k][3]) + n + 1
				jobs.append([mood, again, jobs[k][2], jobs[k][3], n + 1])
				left[mood] = 1
				counts["retries"] = int(counts.get("retries", 0)) + 1
				DebugLog.say("Faces", "%s, %s: %s, so seed %d too" % [person, mood, "scored %.3f, over %.2f" % [best_score, retry_over] if at >= 0 else "no picture", again])
		if int(left[mood]) == 0:
			out[mood] = _pick(person, mood, tried.get(mood, []), str(why.get(mood, "")))
		k += 1
	if not stopping:
		return out
	for mood in tried:  # (stopped part-way through a mood: its best of those made, kept)
		if (out.get(mood, {}) as Dictionary).is_empty():
			out[mood] = _pick(person, mood, tried[mood], str(why.get(mood, "")))
	return _only_done(out)  # (the moods never reached left out: still wanted)


## A mood's best seed of those tried, with every seed's score, or {"failed": why} if none came out.
func _pick(person: String, mood: String, tried: Array, why: String) -> Dictionary:
	var at := PortraitSplit.best(tried)
	if at < 0:
		DebugLog.say("Faces", "%s, %s: no picture came out (%s)" % [person, mood, why])
		return {"failed": why}
	var pick: Dictionary = tried[at]
	var scores := {}
	for each in tried:
		scores[int(each["seed"])] = snappedf(float(each["score"]), 0.001)
	pick["scores"] = scores
	DebugLog.say("Faces", "%s, %s: seed %d picked, score %.3f (of %s)" % [person, mood, int(pick["seed"]), float(pick["score"]), str(scores)])
	return pick


## redraw()'s answer when it's stopped early: only the moods it finished.
static func _only_done(out: Dictionary) -> Dictionary:
	var done := {}
	for mood in out:
		if not (out[mood] as Dictionary).is_empty():
			done[mood] = out[mood]
	return done


## Sends a picture up to ComfyUI's input folder (/upload/image, a form), for an edit workflow's
## Load Image: its name as ComfyUI has it ("ktbt/<file>"), or "" (why in last_error).
func _upload(picture: Image, file: String) -> String:
	counts["uploads"] = int(counts.get("uploads", 0)) + 1
	if not Hooks.fake_comfy.is_empty():
		await get_tree().process_frame
		if Hooks.fake_upload_refused:
			last_error = "ComfyUI refused the calm picture (the test's)"
			return ""
		DebugLog.say("Faces", "the calm picture sent up as ktbt/%s (the test's: nothing sent)" % file)
		return "ktbt/" + file
	var boundary := "ktbt%d" % Time.get_ticks_usec()
	var body := ("--%s\r\nContent-Disposition: form-data; name=\"image\"; filename=\"%s\"\r\nContent-Type: image/png\r\n\r\n" % [boundary, file]).to_utf8_buffer()
	body.append_array(picture.save_png_to_buffer())
	body.append_array(("\r\n--%s\r\nContent-Disposition: form-data; name=\"subfolder\"\r\n\r\nktbt\r\n--%s\r\nContent-Disposition: form-data; name=\"overwrite\"\r\n\r\ntrue\r\n--%s--\r\n" % [boundary, boundary, boundary]).to_utf8_buffer())
	var reply := await _request(URL + "/upload/image", HTTPClient.METHOD_POST, body, 30.0, "multipart/form-data; boundary=" + boundary)
	var answer = JSON.parse_string((reply[2] as PackedByteArray).get_string_from_utf8()) if reply[0] else null
	if not answer is Dictionary or str(answer.get("name", "")) == "":
		last_error = "ComfyUI refused the calm picture (HTTP %d)" % int(reply[1])
		return ""
	var named := str(answer["name"])
	var folder := str(answer.get("subfolder", ""))
	var reference := folder + "/" + named if folder != "" else named
	DebugLog.say("Faces", "the calm picture sent up to ComfyUI as %s (%d KB)" % [reference, roundi(body.size() / 1024.0)])
	return reference


func _fail_redraw(person: String, why: String) -> void:
	last_error = why
	counts["redraws_failed"] = int(counts.get("redraws_failed", 0)) + 1
	DebugLog.say("Faces", "%s's moods not made: %s (the calm face kept)" % [person, why])

## Asks ComfyUI for a picture (queued, not waited for): a ticket for _collect, {"id", "asked"}
## (or with Hooks.fake_comfy {"fake": k, "asked"}), or {"error": why}.
func _ask(base: Dictionary, prompt: String, pic_seed: int, k: int, prefix: String, reference: String = "") -> Dictionary:
	var asked := Time.get_ticks_msec()
	if not Hooks.fake_comfy.is_empty():
		if not base.is_empty():
			sent.append(workflow_for(base, prompt, pic_seed, WIDTH, HEIGHT, prefix, reference))
		order.append("ask %d" % pic_seed)
		return {"fake": k, "asked": asked}
	var workflow := workflow_for(base, prompt, pic_seed, WIDTH, HEIGHT, prefix, reference)
	if workflow.is_empty():
		return {"error": "the workflow has no prompt box" + (" or Load Image" if reference != "" else "")}
	var queued := await _request(URL + "/prompt", HTTPClient.METHOD_POST, JSON.stringify({"prompt": workflow, "client_id": "ktbt-game"}), 15.0)
	var answer = JSON.parse_string((queued[2] as PackedByteArray).get_string_from_utf8()) if queued[0] else null
	if not answer is Dictionary or str(answer.get("prompt_id", "")) == "":
		return {"error": "ComfyUI didn't take the picture (HTTP %d)" % int(queued[1])}
	return {"id": str(answer["prompt_id"]), "asked": asked}


## Waits for a picture _ask asked for and fetches it: the picture, or null (why in last_error).
## ComfyUI's own time making it (its history's start and finish) goes in the ticket ("ms") and
## the counts ("gpu_ms", and "first_ms" for the first since open(): the model loading).
func _collect(ticket: Dictionary) -> Image:
	if ticket.has("error"):
		last_error = str(ticket["error"])
		return null
	if ticket.has("fake"):
		await get_tree().process_frame
		var fake = Hooks.fake_comfy[int(ticket["fake"]) % Hooks.fake_comfy.size()]
		if fake is Image:
			return (fake as Image).duplicate() as Image
		last_error = "the test's picture wasn't one"
		return null
	var id := str(ticket.get("id", ""))
	var deadline := int(ticket.get("asked", Time.get_ticks_msec())) + PICTURE_SECONDS * 1000
	while Time.get_ticks_msec() < deadline:
		await get_tree().create_timer(POLL_SECONDS).timeout
		if not is_inside_tree():
			return null
		var history := await _request(URL + "/history/" + id, HTTPClient.METHOD_GET, "", 5.0)
		var entries = JSON.parse_string((history[2] as PackedByteArray).get_string_from_utf8()) if history[0] else null
		if not entries is Dictionary or not entries.has(id):
			continue
		var ms := comfy_ms(entries[id])
		if ms >= 0:
			ticket["ms"] = ms
			counts["gpu_ms"] = int(counts.get("gpu_ms", 0)) + ms
			if not counts.has("first_ms"):
				counts["first_ms"] = ms
		for node in entries[id].get("outputs", {}).values():
			for image in node.get("images", []):
				var query := "filename=%s&subfolder=%s&type=%s" % [str(image.get("filename", "")).uri_encode(), str(image.get("subfolder", "")).uri_encode(), str(image.get("type", "output"))]
				var fetched := await _request(URL + "/view?" + query, HTTPClient.METHOD_GET, "", 30.0)
				var picture := Image.new()
				if fetched[0] and picture.load_png_from_buffer(fetched[2]) == OK:
					return picture
				last_error = "couldn't fetch the picture from ComfyUI"
				return null
		last_error = "ComfyUI finished without a picture"
		return null
	last_error = "no picture after %d seconds" % PICTURE_SECONDS
	await _cancel(id)
	return null


## Takes a picture we gave up on off ComfyUI (26 Nov: left queued, each next one waited behind
## the abandoned ones, and the faces after closing took 20 minutes): deleted if it's still
## waiting, interrupted if it's being made. Use with await.
func _cancel(id: String) -> void:
	var queue := await _request(URL + "/queue", HTTPClient.METHOD_GET, "", 5.0)
	var parsed = JSON.parse_string((queue[2] as PackedByteArray).get_string_from_utf8()) if queue[0] else null
	var where := queue_place(parsed if parsed is Dictionary else {}, id)
	var done := false
	if where == "waiting":
		done = (await _request(URL + "/queue", HTTPClient.METHOD_POST, JSON.stringify({"delete": [id]}), 5.0))[0]
	elif where == "running":
		done = (await _request(URL + "/interrupt", HTTPClient.METHOD_POST, JSON.stringify({"prompt_id": id}), 5.0))[0]
	if done:
		counts["cancelled"] = int(counts.get("cancelled", 0)) + 1
	DebugLog.say("Faces", "the picture given up on (%s): %s" % [id.left(8), {"waiting": "taken off ComfyUI's queue", "running": "interrupted"}.get(where, "not in ComfyUI's queue any more") + ("" if done or where == "" else " (ComfyUI said no)")])


## Where a picture is in ComfyUI's /queue: "running", "waiting" or "" (gone, or couldn't tell).
## Each entry's [number, prompt id, ...].
static func queue_place(queue: Dictionary, id: String) -> String:
	for place in [["queue_running", "running"], ["queue_pending", "waiting"]]:
		var entries = queue.get(place[0], [])
		if not entries is Array:
			continue
		for entry in entries:
			if entry is Array and entry.size() > 1 and str(entry[1]) == id:
				return place[1]
	return ""


## The GPU's memory from ComfyUI's /system_stats, for the notes: "3.1 of 12.0 GB free on the GPU";
## "" if it didn't say. Little free means pictures spill into shared memory and crawl (26 Nov).
static func gpu_text(stats: Dictionary) -> String:
	var devices = stats.get("devices", [])
	if not devices is Array or devices.is_empty() or not devices[0] is Dictionary:
		return ""
	var device: Dictionary = devices[0]
	if not device.has("vram_total") or not device.has("vram_free"):
		return ""
	var gb := 1024.0 * 1024.0 * 1024.0
	return "%.1f of %.1f GB free on the GPU" % [float(device["vram_free"]) / gb, float(device["vram_total"]) / gb]


## The GPU's free memory in GB from /system_stats, -1.0 if it didn't say.
static func gpu_free_gb(stats: Dictionary) -> float:
	var devices = stats.get("devices", [])
	if not devices is Array or devices.is_empty() or not devices[0] is Dictionary or not devices[0].has("vram_free"):
		return -1.0
	return float(devices[0]["vram_free"]) / (1024.0 * 1024.0 * 1024.0)


## Notes the GPU's free memory as the pictures start (quiet: false), or after a picture (quiet:
## true, noted only when it's the lowest yet and under GPU_LOW_GB); keeps the lowest in counts
## "gpu_low_gb" for the night stats. Use with await.
func _note_gpu(quiet: bool = false) -> void:
	if not Hooks.fake_comfy.is_empty():
		return
	var reply := await _request(URL + "/system_stats", HTTPClient.METHOD_GET, "", 3.0)
	var parsed = JSON.parse_string((reply[2] as PackedByteArray).get_string_from_utf8()) if reply[0] else null
	var stats: Dictionary = parsed if parsed is Dictionary else {}
	var free_gb := gpu_free_gb(stats)
	var lowest := float(counts.get("gpu_low_gb", 999.0))
	if free_gb >= 0.0 and free_gb < lowest:
		counts["gpu_low_gb"] = snappedf(free_gb, 0.1)
		if quiet and free_gb < GPU_LOW_GB:
			DebugLog.say("Faces", "only %.1f GB free on the GPU after a picture: spilling into the PC's RAM" % free_gb)
	var text := gpu_text(stats)
	if text != "" and not quiet:
		DebugLog.say("Faces", text)


## How long a picture took to make, in seconds: ComfyUI's own time if it said, else from asking
## to fetching (which, now the next's asked for before a split, can include our split's wait).
static func _took(ticket: Dictionary) -> float:
	if ticket.has("ms"):
		return int(ticket["ms"]) / 1000.0
	return (Time.get_ticks_msec() - int(ticket.get("asked", Time.get_ticks_msec()))) / 1000.0


## ComfyUI's own time making a picture, in ms, from its /history entry's status messages
## (execution_start to execution_success, each with a timestamp in ms): -1 if it doesn't say.
static func comfy_ms(entry: Dictionary) -> int:
	var status = entry.get("status", {})
	if not status is Dictionary:
		return -1
	var start := -1.0
	var finish := -1.0
	for message in status.get("messages", []):
		if not message is Array or message.size() < 2 or not message[1] is Dictionary:
			continue
		var stamp := float(message[1].get("timestamp", -1))
		if str(message[0]) == "execution_start":
			start = stamp
		elif str(message[0]) == "execution_success":
			finish = stamp
	if start < 0 or finish < start:
		return -1
	return roundi(finish - start)


## The split on a worker thread, the game carrying on meanwhile. The test's pictures
## (Hooks.fake_comfy) are the same few over and over, so each one's split is kept the first time
## (Hooks.kept_splits, by the picture's pixels) and a copy handed back after, scored afresh for who
## it's for (the score's the only part that depends on them, and quick), marked "kept": about 2.5
## seconds a face saved, the split itself checked against the Python's by test_portrait_split.
## react: a mood's picture, split into its close-up (react_split: no score of its own, react_score
## is against the calm one's), checked by test_reaction_split.
func _split(picture: Image, person: String, react: bool = false) -> Dictionary:
	var key := ""
	if not Hooks.fake_comfy.is_empty():
		order.append("split")
		key = "%s%dx%d|%d" % ["react|" if react else "", picture.get_width(), picture.get_height(), hash(picture.get_data())]
		if Hooks.kept_splits.has(key):
			await get_tree().process_frame
			var kept := copy_split(Hooks.kept_splits[key])
			if not react:
				kept["score"] = PortraitSplit.score(kept["part"], person)
			kept["kept"] = true
			kept["ms"] = 0
			return kept
	var out := {}
	var task := WorkerThreadPool.add_task(func(): out.merge(PortraitSplit.react_split(picture) if react else PortraitSplit.split(picture, person)))
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	counts["split_ms"] = int(counts.get("split_ms", 0)) + int(out.get("ms", 0))  # (for the stats: how long the splits took, not the kept ones)
	if key != "":
		Hooks.kept_splits[key] = copy_split(out)
	return out


## A split nothing else shares: its layer and its parts copied, so changing one leaves the other.
static func copy_split(split: Dictionary) -> Dictionary:
	var copy := {}
	for k in split:
		var value = split[k]
		copy[k] = value.duplicate() if value is Image or typeof(value) >= TYPE_DICTIONARY else value
	return copy


func _answers() -> bool:
	var reply := await _request(URL + "/system_stats", HTTPClient.METHOD_GET, "", 3.0)
	return reply[0]


## [ok (HTTP 200), the HTTP code, the body]. body: text (JSON), or bytes sent as they are with
## content_type (the upload's form).
func _request(url: String, method: HTTPClient.Method, body: Variant, seconds: float, content_type: String = "application/json") -> Array:
	var http := HTTPRequest.new()
	http.timeout = seconds
	add_child(http)
	var headers := PackedStringArray(["Content-Type: " + content_type]) if method == HTTPClient.METHOD_POST else PackedStringArray()
	var asked: Error = http.request_raw(url, headers, method, body) if body is PackedByteArray else http.request(url, headers, method, str(body))
	if asked != OK:
		http.queue_free()
		return [false, 0, PackedByteArray()]
	var result: Array = await http.request_completed
	http.queue_free()
	return [result[0] == HTTPRequest.RESULT_SUCCESS and result[1] == 200, result[1], result[3]]


func _fail(why: String) -> String:
	last_error = why
	DebugLog.say("Faces", "no ComfyUI: %s" % why)
	return why
