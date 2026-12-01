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
## A picture that's stuck (none in PICTURE_SECONDS) or whose ComfyUI's gone (its process, or no
## answer: noticed at once) has ComfyUI restarted, once; again, and the shoot's ended (ended), so
## a broken ComfyUI costs one wait, not one a picture (30 Nov: 9 x 180s). The PC's memory is noted
## as it starts, and each start's log kept in logs/comfyui/.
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
## ComfyUI keeps the last 150 nodes' results (Stage 3b; the bench, tools/bench_text_encoder.py, 1
## Dec): a prompt encoded once is reused when it comes again (a mood's prompt, the second face's:
## 3.7s, not 22s). Its default cache and --cache-classic keep only the last prompt's. It counts
## nodes, not prompts (comfy_execution/caching.py LRUCache), and a mood picture adds about 9 (the
## encode, the seed and everything after them), so the bench's 50 kept about 4 pictures back and a
## face's mood was gone before the next face's same mood, 7 pictures on (1 Dec, Job B's first
## night): 150 keeps about 15.
const CACHE_SWITCHES := ["--cache-lru", "150"]
## The CPU threads ComfyUI's PyTorch is given (OMP_NUM_THREADS and MKL_NUM_THREADS, as it starts):
## 4 encode as fast as 8 (22.3s, 21.6 to 23.1; memory's the limit, not the maths) at half the
## CPU, leaving the rest to the game and Ollama (the bench, 1 Dec).
const CPU_THREADS := 4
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
## Free on the GPU (GB) as the pictures start for the text encoder to go on the card beside the
## image model: what the card's trial used (Stage 3b, 1 Dec, the 12 GB card: 10.8 GB free once
## Ollama had let go, 1.2 at the lowest while the faces were made, so 9.6; ComfyUI swaps weights
## between the card and RAM to fit, with the 1.5 it keeps back: MEMORY_SWITCHES), and GPU_LOW_GB
## more, so Windows never spills. With less, the text encoder runs on the CPU (its loader's
## "device"), so only the image model's on the card. (It was 13.5, the 8-bit text encoder as
## ComfyUI counts it, 7.7 GB, and the image model, 3.9, both whole on the card, after Stage 1's
## batch, when a shoot on this card stuck twice with the text encoder loaded and the image model
## never; since then ComfyUI starts with MEMORY_SWITCHES and the cache, and on the trial both
## shoots ran through, under 3 minutes, no stalls or stutter.)
const CARD_NEEDS_GB := 9.6
const BOTH_ON_CARD_GB := CARD_NEEDS_GB + GPU_LOW_GB
const PICTURE_SECONDS := 180  # one picture at most (the first loads the model: about 5 seconds each after)
## After a restart (_recover), the next picture's wait (seconds): a fresh ComfyUI's first picture,
## the model loading, took 15 to 18s on 30 Nov (once 157s, the PC crawling).
const RESTART_PICTURE_SECONDS := 90
## Requests in a row ComfyUI doesn't answer at all (no HTTP reply) while a picture's waited for,
## before it counts as gone (30 Nov, night 47: it crashed loading the text encoder, "Windows
## fatal exception: access violation", and its process can hang on in Windows' crash handling).
const ANSWER_MISSES := 3
## Each start's ComfyUI logs kept in logs/comfyui/ (the newest this many), before the next start
## overwrites them (30 Nov: only night 47's crash survived).
const KEEP_LOGS := 40
## Less than this free (GB) in the PC's RAM, or its commit (RAM and the pagefile), as ComfyUI
## starts is noted as LOW: loading the weights is where a short PC crashes (night 47).
const MEMORY_LOW_GB := 8.0
## Windows' own figures (PowerShell): free and total RAM and commit (KB), and each pagefile's
## size, use and peak (MB). Run on a thread (about a second), Windows only.
const MEMORY_SCRIPT := "$o = Get-CimInstance Win32_OperatingSystem; 'ram {0} {1}' -f $o.FreePhysicalMemory, $o.TotalVisibleMemorySize; 'commit {0} {1}' -f $o.FreeVirtualMemory, $o.TotalVirtualMemorySize; foreach ($f in @(Get-CimInstance Win32_PageFileUsage)) { 'pagefile {0} {1} {2}' -f $f.AllocatedBaseSize, $f.CurrentUsage, $f.PeakUsage }"
## ComfyUI's Python's RAM (its working set, bytes), a line each ("comfy <bytes>"): found by its
## command line (ComfyUI's main.py), so one already running counts too. Run on a thread after
## each picture (about a second), Windows only: whether the cache (CACHE_SWITCHES) makes it climb.
const COMFY_RAM_SCRIPT := "foreach ($p in @(Get-CimInstance Win32_Process | Where-Object { $_.Name -eq 'python.exe' -and $_.CommandLine -like '*ComfyUI*main.py*' })) { 'comfy {0}' -f $p.WorkingSetSize }"
const POLL_SECONDS := 0.25  # how often a picture's asked after (it was a second: half a second lost a picture)
const WIDTH := PortraitSplit.W * PortraitSplit.SAMPLE  # 768 x 960, as the library's
const HEIGHT := PortraitSplit.H * PortraitSplit.SAMPLE

var last_error := ""
## Why the shoot was ended (_recover: ComfyUI stuck or gone again after its one restart, or once
## when it wasn't started here): "" while it carries on. make() and redraw() hand back what they've
## done, and do nothing more once it's set (the caller says so in the notes).
var ended := ""
var _broken := ""  # the last picture's failure: "stuck" (none in time), "gone" (its process gone, or no answer), else ""
var _restarted := false
var _next_wait := PICTURE_SECONDS  # the next picture's wait (RESTART_PICTURE_SECONDS just after a restart)
var _folder := ""  # (ComfyUI's folder and switches, once started here: for a restart)
var _switches: Array = []
var _memory_thread: Thread = null
var _ram_thread: Thread = null  # (ComfyUI's RAM looked at after a picture: _look_at_ram)
var _ram_output: Array = []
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
var _te_device := ""  # (where the text encoder runs, each picture's workflow given it: text_encoder_device, once open)
## The GPU's free memory (GB) as the pictures start, -1.0 until ComfyUI says (tests set it, with
## fake_comfy): where the text encoder runs is picked from it.
var start_free_gb := -1.0
## ai_settings.cfg's text_encoder ("auto", "cpu", "card"), read as ComfyUI starts ("" until then;
## tests set it), and the card's total memory (GB) auto reads (-1.0 until it does; tests set it).
var te_setting := ""
var card_total_gb := -1.0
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


## Where the text encoder runs with this much free on the GPU (GB; -1.0, not known): "default"
## (the card) when it fits beside the image model (BOTH_ON_CARD_GB), else "cpu".
static func text_encoder_device(free_gb: float) -> String:
	return "default" if free_gb >= BOTH_ON_CARD_GB else "cpu"


## A copy of a workflow with its text encoder loader (CLIPLoader) run on this device ("default" or
## "cpu"); unchanged if device is "".
static func with_text_encoder_device(workflow: Dictionary, device: String) -> Dictionary:
	var out: Dictionary = workflow.duplicate(true)
	if device == "":
		return out
	for id in out:
		var node = out[id]
		if node is Dictionary and str(node.get("class_type", "")) == "CLIPLoader" and node.get("inputs") is Dictionary:
			node["inputs"]["device"] = device
	return out


## Where the text encoder runs ({"device": "default" (the card) or "cpu", "why"}) for the
## setting (ai_settings.cfg's text_encoder: "auto", "cpu" or "card"), the card's total memory
## (GB, nvidia-smi's before ComfyUI starts) and its free memory as the pictures start (GB, after
## Ollama's let go); -1.0 for either, not known. "cpu" and "card" are as set (the card with too
## little free said so, for the card's trial: Stage 3b). "auto": the CPU on a card too small to
## hold both (BOTH_ON_CARD_GB); on a big enough card (or one whose size isn't known) the free
## memory decides, as text_encoder_device, so it can only move it to the CPU.
static func device_for(setting: String, total_gb: float, free_gb: float) -> Dictionary:
	var free := ("%.1f GB free on the GPU" % free_gb) if free_gb >= 0.0 else "the GPU's free memory not known"
	if setting == "cpu":
		return {"device": "cpu", "why": "set to CPU"}
	if setting == "card":
		var short := (", though only %.1f GB free on the GPU, both need %.1f" % [free_gb, BOTH_ON_CARD_GB]) if free_gb >= 0.0 and free_gb < BOTH_ON_CARD_GB else ""
		return {"device": "default", "why": "set to card" + short}
	var card := ("a %.1f GB card, " % total_gb) if total_gb >= 0.0 else ""
	if total_gb >= 0.0 and total_gb < BOTH_ON_CARD_GB:
		return {"device": "cpu", "why": "auto: %sboth need %.1f" % [card, BOTH_ON_CARD_GB]}
	return {"device": text_encoder_device(free_gb), "why": "auto: %s%s, both need %.1f" % [card, free, BOTH_ON_CARD_GB]}


## The card's total memory in GB from nvidia-smi's "--query-gpu=memory.total
## --format=csv,noheader,nounits" (MiB, a line a card: the first's), -1.0 if it didn't say.
static func card_total_from(output: String) -> float:
	for raw in output.replace("\r", "\n").split("\n", false):
		var line := str(raw).strip_edges()
		if line.is_valid_float():
			return float(line) / 1024.0
		if line != "":
			return -1.0
	return -1.0


## The card's total memory (card_total_gb), from nvidia-smi before ComfyUI starts (a moment, and
## known while Ollama has the card): only for auto, and once.
func _read_card_total() -> void:
	if te_setting != "auto" or card_total_gb >= 0.0 or not Hooks.fake_comfy.is_empty():
		return
	var output: Array = []
	if OS.execute("nvidia-smi", ["--query-gpu=memory.total", "--format=csv,noheader,nounits"], output) == 0:
		card_total_gb = card_total_from("\n".join(PackedStringArray(output.map(func(each): return str(each)))))
	DebugLog.say("Faces", ("the card has %.1f GB (nvidia-smi)" % card_total_gb) if card_total_gb >= 0.0 else "the card's size not known (no answer from nvidia-smi): the free memory decides")


## Picks where the text encoder runs (device_for), notes it and counts it.
func _choose_device() -> void:
	var chosen := device_for(te_setting, card_total_gb, start_free_gb)
	_te_device = str(chosen["device"])
	counts["te_device"] = "cpu" if _te_device == "cpu" else "gpu"
	counts["te_setting"] = te_setting
	DebugLog.say("Faces", "text encoder on the %s (%s)" % ["CPU, only the image model on the card" if _te_device == "cpu" else "card, beside the image model", chosen["why"]])


## ComfyUI's own error for a picture from its history entry ("" if none): the failing node and its
## message, for the notes.
static func history_error(entry: Dictionary) -> String:
	var status = entry.get("status", {})
	if not status is Dictionary:
		return ""
	for message in status.get("messages", []):
		if message is Array and message.size() >= 2 and str(message[0]) == "execution_error" and message[1] is Dictionary:
			var error: Dictionary = message[1]
			return "%s: %s" % [str(error.get("node_type", "?")), str(error.get("exception_message", "?")).strip_edges().split("\n")[0]]
	return ""


## ComfyUI's start-up switches for this text encoder file: all of MEMORY_SWITCHES, for the 8-bit
## copy as for the full-size one (the dynamic loader off for both: see TEXT_ENCODER_MAX_MB), and
## the cache (CACHE_SWITCHES). The same on the CPU or the card.
static func switches_for(_file: String) -> Array:
	return MEMORY_SWITCHES + CACHE_SWITCHES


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
			_choose_device()
		return problem
	counts["early"] = true
	var since := Time.get_ticks_msec()
	if _launch == "starting":
		await launched
	counts["waited_ms"] = Time.get_ticks_msec() - since
	DebugLog.say("Faces", "ComfyUI was started early, while the bar was made: %s" % ("ready, %.1fs still to wait for it" % (int(counts["waited_ms"]) / 1000.0) if _launched_problem == "" else "it failed (%s)" % _launched_problem))
	if _launched_problem == "":
		await _note_gpu()
		_choose_device()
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
	if te_setting == "":
		te_setting = str(AiSettings.load_settings().get("text_encoder", "auto"))
	_read_card_total()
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
	_folder = folder
	_switches = switches_for(_text_encoder)
	return await _launch_and_wait(logs)


## Starts ComfyUI from _folder with _switches (the PC's memory noted first), and waits for it to
## answer: "" when it does, otherwise why not (it's stopped). A switch it doesn't know: started
## again without it. For open() and a restart (_recover).
func _launch_and_wait(logs: String) -> String:
	await _note_memory()
	if not is_inside_tree():
		return _fail("closed while ComfyUI was starting")
	var problem := _run_comfy(_folder, logs, _switches)
	if problem != "":
		return problem
	var since := Time.get_ticks_msec()  # (by the clock: counting the waits missed each check's own time, up to 3s: night 1's "14 seconds" was 34)
	while Time.get_ticks_msec() - since < START_SECONDS * 1000:
		await get_tree().create_timer(0.5).timeout
		if not is_inside_tree():
			return _fail("closed while ComfyUI was starting")
		if await _answers():
			counts["start_ms"] = Time.get_ticks_msec() - since
			counts["switches"] = "refused" if _switches.is_empty() else ("some" if counts.has("refused") else "on")
			DebugLog.say("Faces", "ComfyUI answering after %.1f seconds (%s)" % [int(counts["start_ms"]) / 1000.0,
				("its memory switches on: " + " ".join(PackedStringArray(_switches))) if not _switches.is_empty() else "without its memory switches"])
			return ""
		if not OS.is_process_running(_pid):
			_started = false
			var errors := FileAccess.get_file_as_string(logs + "comfyui_errors.log")
			if _switches.is_empty() or refused_switches(errors) == "":
				return _fail("ComfyUI stopped while starting%s (see logs/comfyui_errors.log)" % _crash_line())
			var refused := refused_switches(errors)
			_switches = kept_switches(_switches, refused)
			counts["refused"] = refused
			DebugLog.say("Faces", "ComfyUI doesn't know some of its memory switches (%s): starting it again with %s" % [refused, ("just " + " ".join(PackedStringArray(_switches))) if not _switches.is_empty() else "none"])
			problem = _run_comfy(_folder, logs, _switches)
			if problem != "":
				return problem
	_kill("stopped ComfyUI: it never answered")
	return _fail("ComfyUI didn't answer within %d seconds (see logs/comfyui_errors.log)" % START_SECONDS)


## Starts ComfyUI from its folder with these switches (a batch file: cmd's quoting, and its
## output into the logs). "" once it's started (not answering yet), otherwise why not.
func _run_comfy(folder: String, logs: String, switches: Array) -> String:
	_keep_logs(logs)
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
	counts["threads"] = CPU_THREADS
	DebugLog.say("Faces", "started ComfyUI (from its folder, process %d, %d CPU threads)" % [_pid, CPU_THREADS])
	return ""


## The batch file that starts ComfyUI: its folder, its CPU threads (CPU_THREADS), its own Python,
## the switches, the logs.
static func start_line(folder: String, logs: String, switches: Array) -> String:
	return "@echo off\r\nset OMP_NUM_THREADS=%d\r\nset MKL_NUM_THREADS=%d\r\ncd /d \"%s\"\r\n\"%s\" -s ComfyUI\\main.py --windows-standalone-build --disable-auto-launch%s > \"%s\" 2> \"%s\"\r\n" % [
		CPU_THREADS, CPU_THREADS, folder, folder.path_join("python_embeded/python.exe").replace("/", "\\"), "".join(PackedStringArray(switches.map(func(each): return " " + str(each)))),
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
		if dyn == -1:
			asked = ""  # (one loaded line a request: another without its own isn't this model's, 30 Nov: "AutoencoderKL 7672 MB")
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
		_look_at_ram(true)
		if counts.has("comfy_ram_peak_gb"):
			DebugLog.say("Faces", "ComfyUI's RAM through the shoot: " + ram_text(counts))
	if not _started:
		if bool(counts.get("already", false)) and not bool(counts.get("freed", false)) and is_inside_tree():
			await _free_gpu()  # (one already running is left running, but without the model on the GPU)
		return
	_kill("stopped ComfyUI: the GPU's Ollama's again")
	_note_loaded()


## Stops a ComfyUI started here (the batch file and ComfyUI's Python under it), noted.
func _kill(note: String) -> void:
	if not _started:
		return
	_started = false
	if OS.get_name() == "Windows":
		OS.execute("taskkill", ["/PID", str(_pid), "/T", "/F"])
	counts["stopped"] = true
	DebugLog.say("Faces", note)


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
	DebugLog.say("Faces", "ComfyUI loaded: " + text + (" (the text encoder on the CPU, not the card)" if _te_device == "cpu" else ""))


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
	if int(faces.get("restarts", 0)) > 0:
		parts.append("restarted once")
	if str(faces.get("ended", "")) != "":
		parts.append("the shoot ended early")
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
	if _memory_thread != null:
		_memory_thread.wait_to_finish()
	if _ram_thread != null:
		_ram_thread.wait_to_finish()


## count pictures of prompt (seeds from first_seed up), each split into a portrait:
## [{"seed", "picture" (the model's), "split" (rules/portrait_split.gd), "score"}], the ones that
## came out (a picture that fails is counted and noted, and the rest carry on). After open().
## split_name: what the split scores them as (PortraitRules.split_name: balding, glasses), else person.
## Each picture's split while ComfyUI makes the next (it's asked for first), so the GPU's never
## left waiting on the CPU.
func make(prompt: String, person: String, count: int, first_seed: int, split_name: String = "") -> Array:
	var made: Array = []
	if ended != "":
		last_error = ended
		return made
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
		var encoded := encode_text(ticket)  # (before the next's asked for: ticket's then the next one's)
		if picture == null and _broken != "":  # (stuck or gone: restarted once before the next's asked for, or the shoot ends)
			counts["failed"] = int(counts.get("failed", 0)) + 1
			DebugLog.say("Faces", "%s, seed %d: no picture (%s)" % [person, pic_seed, why])
			picture_done.emit()
			if not await _recover() or not is_inside_tree():
				break
			if k + 1 < count and not stopping:
				ticket = await _ask(_workflow, prompt, pic_seed + 1, k + 1, prefix)
				asked += 1
			continue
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
		_look_at_ram()
		if not is_inside_tree():
			return made
		var shares: Dictionary = split.get("shares", {})
		DebugLog.say("Faces", "%s, seed %d: made in %.1fs%s, split in %.1fs%s, score %.3f (hair %d%%, skin %d%%, cloth %d%%, lines %d%%)" % [person, pic_seed, took, encoded,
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
	if ended != "":
		last_error = ended
		return out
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
		var encoded := encode_text(ticket)
		var broke := picture == null and _broken != ""  # (stuck or gone: _recover below, before the next's asked for)
		if k + 1 < jobs.size() and not stopping and not broke:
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
			_look_at_ram()
			if not is_inside_tree():
				return _only_done(out)
			var score := PortraitSplit.react_score(split["part"], calm_split["part"], mood)
			var shown := PortraitSplit.colours(split["part"])
			DebugLog.say("Faces", "%s, %s, seed %d: made in %.1fs%s, split in %.1fs%s, score %.3f (whites %d, tears %d, blush %d)" % [person, mood, pic_seed, took, encoded,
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
		if broke and not await _recover():
			break
		if not is_inside_tree():
			return _only_done(out)
		k += 1
	if not stopping and ended == "":
		return out
	for mood in tried:  # (stopped or ended part-way through a mood: its best of those made, kept)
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
			sent.append(with_text_encoder_device(workflow_for(base, prompt, pic_seed, WIDTH, HEIGHT, prefix, reference), _te_device))
		order.append("ask %d" % pic_seed)
		return {"fake": k, "asked": asked}
	var workflow := workflow_for(base, prompt, pic_seed, WIDTH, HEIGHT, prefix, reference)
	if workflow.is_empty():
		return {"error": "the workflow has no prompt box" + (" or Load Image" if reference != "" else "")}
	workflow = with_text_encoder_device(workflow, _te_device)
	var node := prompt_node(workflow)
	var queued := await _request(URL + "/prompt", HTTPClient.METHOD_POST, JSON.stringify({"prompt": workflow, "client_id": "ktbt-game"}), 15.0)
	var answer = JSON.parse_string((queued[2] as PackedByteArray).get_string_from_utf8()) if queued[0] else null
	if not answer is Dictionary or str(answer.get("prompt_id", "")) == "":
		return {"error": "ComfyUI didn't take the picture (HTTP %d)" % int(queued[1]), "gone": int(queued[1]) == 0}
	return {"id": str(answer["prompt_id"]), "asked": asked, "prompt_node": node}


## Waits for a picture _ask asked for and fetches it: the picture, or null (why in last_error).
## ComfyUI's own time making it (its history's start and finish) goes in the ticket ("ms") and
## the counts ("gpu_ms", and "first_ms" for the first since open(): the model loading).
func _collect(ticket: Dictionary) -> Image:
	_broken = ""
	var wait := _next_wait
	_next_wait = PICTURE_SECONDS
	if ticket.has("error"):
		last_error = str(ticket["error"])
		if bool(ticket.get("gone", false)):
			_broken = "gone"
		return null
	if ticket.has("fake"):
		await get_tree().process_frame
		var fake = Hooks.fake_comfy[int(ticket["fake"]) % Hooks.fake_comfy.size()]
		if fake is Image:
			return (fake as Image).duplicate() as Image
		if str(fake) in ["stuck", "gone"]:  # (the test's ComfyUI stuck, or its process gone)
			_broken = str(fake)
			counts[str(fake)] = int(counts.get(str(fake), 0)) + 1
			last_error = "no picture after %d seconds (the test's)" % wait if fake == "stuck" else "ComfyUI's process is gone (the test's)"
			return null
		last_error = "the test's picture wasn't one"
		return null
	var id := str(ticket.get("id", ""))
	var deadline := int(ticket.get("asked", Time.get_ticks_msec())) + wait * 1000
	var misses := 0  # (requests in a row with no answer at all)
	while Time.get_ticks_msec() < deadline:
		await get_tree().create_timer(POLL_SECONDS).timeout
		if not is_inside_tree():
			return null
		if _started and not OS.is_process_running(_pid):  # (crashed: said at once, not after the wait, 30 Nov night 47)
			_started = false
			_broken = "gone"
			counts["gone"] = int(counts.get("gone", 0)) + 1
			last_error = "ComfyUI's process is gone%s" % _crash_line()
			return null
		var history := await _request(URL + "/history/" + id, HTTPClient.METHOD_GET, "", 5.0)
		if not history[0] and int(history[1]) == 0:
			misses += 1
			if misses >= ANSWER_MISSES:
				_broken = "gone"
				counts["gone"] = int(counts.get("gone", 0)) + 1
				last_error = "ComfyUI stopped answering (%d asks in a row)%s" % [misses, _crash_line()]
				return null
			continue
		misses = 0
		var entries = JSON.parse_string((history[2] as PackedByteArray).get_string_from_utf8()) if history[0] else null
		if not entries is Dictionary or not entries.has(id):
			continue
		var ms := comfy_ms(entries[id])
		if ms >= 0:
			ticket["ms"] = ms
			counts["gpu_ms"] = int(counts.get("gpu_ms", 0)) + ms
			if not counts.has("first_ms"):
				counts["first_ms"] = ms
		var reused := prompt_reused(entries[id], str(ticket.get("prompt_node", "")))
		if reused >= 0:
			ticket["reused"] = reused == 1
			counts["reused" if reused == 1 else "encoded"] = int(counts.get("reused" if reused == 1 else "encoded", 0)) + 1
		for node in entries[id].get("outputs", {}).values():
			for image in node.get("images", []):
				var query := "filename=%s&subfolder=%s&type=%s" % [str(image.get("filename", "")).uri_encode(), str(image.get("subfolder", "")).uri_encode(), str(image.get("type", "output"))]
				var fetched := await _request(URL + "/view?" + query, HTTPClient.METHOD_GET, "", 30.0)
				var picture := Image.new()
				if fetched[0] and picture.load_png_from_buffer(fetched[2]) == OK:
					return picture
				last_error = "couldn't fetch the picture from ComfyUI"
				return null
		var why := history_error(entries[id])
		last_error = "ComfyUI finished without a picture" + ((" (%s)" % why) if why != "" else "")
		return null
	last_error = "no picture after %d seconds" % wait
	_broken = "stuck"
	counts["stuck"] = int(counts.get("stuck", 0)) + 1
	await _cancel(id)
	return null


## After a picture that's stuck or gone (_broken): a ComfyUI started here is restarted, once a
## shoot (stopped, its log kept, started again and waited for; the next picture's wait
## RESTART_PICTURE_SECONDS); again, or one that was already running (not ours to restart), and
## the shoot's ended (ended: why). true: carry on with the next picture; false: no more.
## Use with await.
func _recover() -> bool:
	var what := _broken
	_broken = ""
	if what == "":
		return true
	if ended != "":
		return false
	var said := "stuck (%s)" % last_error if what == "stuck" else "gone (%s)" % last_error
	if _restarted:
		return _end("ComfyUI %s again after its restart" % said)
	if bool(counts.get("already", false)):
		return _end("ComfyUI %s, and it was already running, so not ours to restart" % said)
	_restarted = true
	counts["restarts"] = int(counts.get("restarts", 0)) + 1
	DebugLog.say("Faces", "ComfyUI %s: restarting it, once" % said)
	if not Hooks.fake_comfy.is_empty():
		order.append("restart")
		_next_wait = RESTART_PICTURE_SECONDS
		return true
	if _folder == "":
		return _end("ComfyUI %s, and its folder isn't known to restart it" % said)
	_kill("stopped ComfyUI to restart it")
	var problem := await _launch_and_wait(_logs)
	if not is_inside_tree():
		return false
	if problem != "":
		return _end("ComfyUI didn't come back after its restart (%s)" % problem)
	_next_wait = RESTART_PICTURE_SECONDS
	await _note_gpu()
	return true


## The shoot's ended: why kept (ended, and the counts for the night stats) and noted. false.
func _end(why: String) -> bool:
	ended = why
	counts["ended"] = why
	DebugLog.say("Faces", "the shoot's ended, no more pictures this gap: %s" % why)
	return false


## For a note when ComfyUI's gone: what its log ended with (" (its log ends: Windows fatal
## exception: access violation)"), or "".
func _crash_line() -> String:
	if _logs == "" or not FileAccess.file_exists(_logs + "comfyui_errors.log"):
		return ""
	var words := last_words(FileAccess.get_file_as_string(_logs + "comfyui_errors.log"))
	return " (its log ends: %s)" % words if words != "" else ""


## The line of ComfyUI's log that says what went wrong: the last with "fatal" or "Error" in it
## (its own colour codes taken out), else its last line; "" for an empty log.
static func last_words(log_text: String) -> String:
	var colour := RegEx.create_from_string("\\x1b\\[[0-9;]*m")
	var last := ""
	var worst := ""
	for raw in log_text.replace("\r", "\n").split("\n"):
		var line := colour.sub(str(raw), "", true).strip_edges()
		if line == "":
			continue
		last = line
		if line.containsn("fatal") or line.contains("Error") or line.contains("Traceback"):
			worst = line
	return (worst if worst != "" else last).left(200)


## Before each start: the last start's logs moved into logs/comfyui/, named by when they were
## last written (comfyui_errors_2026-11-30_074149.log), and only the newest KEEP_LOGS kept.
func _keep_logs(logs: String) -> void:
	var kept := logs.path_join("comfyui")
	for each in ["comfyui_errors.log", "comfyui.log"]:
		var path: String = logs + str(each)
		if not FileAccess.file_exists(path):
			continue
		var file := FileAccess.open(path, FileAccess.READ)
		var bytes := file.get_length() if file != null else 0
		if file != null:
			file.close()
		if bytes == 0:
			continue
		DirAccess.make_dir_recursive_absolute(kept)
		var kept_name := archive_name(each, FileAccess.get_modified_time(path))
		if DirAccess.rename_absolute(path, kept.path_join(kept_name)) == OK:
			DebugLog.say("Faces", "ComfyUI's last log kept as logs/comfyui/%s" % kept_name)
	var old := Array(DirAccess.get_files_at(kept)) if DirAccess.dir_exists_absolute(kept) else []
	old.sort()
	for k in maxi(0, old.size() - KEEP_LOGS):  # (the names sort oldest first)
		DirAccess.remove_absolute(kept.path_join(str(old[k])))


## A kept log's name: its own name and when it was last written, in local time
## ("comfyui_errors.log" at 07:41:49 on 30 Nov: "comfyui_errors_2026-11-30_074149.log").
static func archive_name(file: String, modified_unix: int) -> String:
	var local := modified_unix + int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var stamp := Time.get_datetime_string_from_unix_time(local).replace(":", "").replace("T", "_")
	return "%s_%s.log" % [file.get_basename(), stamp]


## Notes the PC's memory as ComfyUI starts (a crash loading its weights is often memory running
## out: night 47): Windows' own figures (MEMORY_SCRIPT, on a thread), else Godot's; the least free
## RAM and commit kept in the counts for the night stats. Use with await.
func _note_memory() -> void:
	var output: Array = []
	if OS.get_name() == "Windows" and (_memory_thread == null or not _memory_thread.is_alive()):
		if _memory_thread != null:
			_memory_thread.wait_to_finish()
		_memory_thread = Thread.new()
		_memory_thread.start(func(): OS.execute("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", MEMORY_SCRIPT], output))
		var since := Time.get_ticks_msec()
		while _memory_thread.is_alive() and Time.get_ticks_msec() - since < 15000:
			await get_tree().process_frame
			if not is_inside_tree():
				return
		if not _memory_thread.is_alive():
			_memory_thread.wait_to_finish()
			_memory_thread = null
	var info := OS.get_memory_info()
	var memory := memory_from("\n".join(PackedStringArray(output.map(func(each): return str(each)))), int(info.get("available", -1)), int(info.get("physical", -1)))
	if memory.is_empty():
		DebugLog.say("Faces", "the PC's memory: couldn't tell")
		return
	for each in ["ram_free_gb", "commit_free_gb"]:
		if memory.has(each):
			counts[each] = minf(float(counts.get(each, INF)), float(memory[each]))
	if memory.has("pagefile_gb"):
		counts["pagefile_gb"] = float(memory["pagefile_gb"])
	DebugLog.say("Faces", "the PC's memory as ComfyUI starts: " + str(memory["text"]))


## The PC's memory from MEMORY_SCRIPT's output ("ram <free KB> <total KB>", "commit <free KB>
## <total KB>", "pagefile <MB> <used MB> <peak MB>" a line each), or from Godot's available and
## physical RAM (bytes, -1 if not known) without it: {"ram_free_gb", "ram_gb", "commit_free_gb",
## "commit_gb", "pagefile_gb", "text"}, the figures it had; {} for none.
## "21.3 of 47.9 GB RAM free · 30.2 of 63.9 GB commit free · pagefile 16.0 GB (1.2 used, peak 3.4)".
static func memory_from(output: String, available: int, physical: int) -> Dictionary:
	var out := {}
	var pagefile := Vector3.ZERO
	var pagefiles := 0
	for raw in output.replace("\r", "\n").split("\n"):
		var words := str(raw).strip_edges().split(" ", false)
		if words.size() == 3 and words[0] in ["ram", "commit"] and words[1].is_valid_int() and words[2].is_valid_int():
			out[words[0] + "_free_gb"] = int(words[1]) / 1048576.0
			out[words[0] + "_gb"] = int(words[2]) / 1048576.0
		elif words.size() == 4 and words[0] == "pagefile" and words[1].is_valid_int() and words[2].is_valid_int() and words[3].is_valid_int():
			pagefile += Vector3(int(words[1]), int(words[2]), int(words[3])) / 1024.0
			pagefiles += 1
	if not out.has("ram_free_gb") and available >= 0 and physical > 0:
		out["ram_free_gb"] = available / 1073741824.0
		out["ram_gb"] = physical / 1073741824.0
	var parts := PackedStringArray()
	if out.has("ram_free_gb"):
		parts.append("%.1f of %.1f GB RAM free%s" % [out["ram_free_gb"], out["ram_gb"], " (LOW)" if float(out["ram_free_gb"]) < MEMORY_LOW_GB else ""])
	if out.has("commit_free_gb"):
		parts.append("%.1f of %.1f GB commit free (RAM and pagefile)%s" % [out["commit_free_gb"], out["commit_gb"], " (LOW)" if float(out["commit_free_gb"]) < MEMORY_LOW_GB else ""])
	if pagefiles > 0:
		out["pagefile_gb"] = pagefile.x
		parts.append("pagefile %.1f GB (%.1f used, peak %.1f)" % [pagefile.x, pagefile.y, pagefile.z])
	elif out.has("commit_gb"):
		parts.append("no pagefile")
	if parts.is_empty():
		return {}
	out["text"] = " · ".join(parts)
	return out


## ComfyUI's RAM in GB from COMFY_RAM_SCRIPT's output (its processes' added up), -1.0 if none.
static func comfy_ram_from(output: String) -> float:
	var total := 0
	var found := false
	for raw in output.replace("
", "
").split("
"):
		var words := str(raw).strip_edges().split(" ", false)
		if words.size() == 2 and words[0] == "comfy" and words[1].is_valid_int():
			total += int(words[1])
			found = true
	return total / 1073741824.0 if found else -1.0


## ComfyUI's RAM through a shoot, for the notes and the night stats: "13.1 GB at the first look,
## 13.4 at the last, peak 13.6 (12 looks)"; "" without a look.
static func ram_text(faces: Dictionary) -> String:
	if not faces.has("comfy_ram_peak_gb"):
		return ""
	return "%.1f GB at the first look, %.1f at the last, peak %.1f (%d %s)" % [float(faces["comfy_ram_first_gb"]), float(faces["comfy_ram_last_gb"]),
		float(faces["comfy_ram_peak_gb"]), int(faces.get("comfy_ram_looks", 1)), "look" if int(faces.get("comfy_ram_looks", 1)) == 1 else "looks"]


## Kept in counts: ComfyUI's RAM (GB) at a look, the first, the last and the peak.
func _count_ram(gb: float) -> void:
	if gb < 0.0:
		return
	if not counts.has("comfy_ram_first_gb"):
		counts["comfy_ram_first_gb"] = snappedf(gb, 0.1)
		DebugLog.say("Faces", "ComfyUI's RAM after its first picture: %.1f GB" % gb)
	counts["comfy_ram_last_gb"] = snappedf(gb, 0.1)
	counts["comfy_ram_peak_gb"] = maxf(float(counts.get("comfy_ram_peak_gb", 0.0)), snappedf(gb, 0.1))
	counts["comfy_ram_looks"] = int(counts.get("comfy_ram_looks", 0)) + 1


## Looks at ComfyUI's RAM without holding the shoot up: the last look's answer counted if it's in,
## and a new look started on a thread (none while one's still going). last: only the answer, at
## close (its process is about to go). Windows only, not with the test's pictures.
func _look_at_ram(last: bool = false) -> void:
	if OS.get_name() != "Windows" or not Hooks.fake_comfy.is_empty():
		return
	if _ram_thread != null and not _ram_thread.is_alive():
		_ram_thread.wait_to_finish()
		_ram_thread = null
		_count_ram(comfy_ram_from("
".join(PackedStringArray(_ram_output.map(func(each): return str(each))))))
	if last or _ram_thread != null:
		return
	var output: Array = []
	_ram_output = output
	_ram_thread = Thread.new()
	_ram_thread.start(func(): OS.execute("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", COMFY_RAM_SCRIPT], output))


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
	if not quiet and free_gb >= 0.0:
		start_free_gb = free_gb
	var lowest := float(counts.get("gpu_low_gb", 999.0))
	if free_gb >= 0.0 and free_gb < lowest:
		counts["gpu_low_gb"] = snappedf(free_gb, 0.1)
		if quiet and free_gb < GPU_LOW_GB:
			DebugLog.say("Faces", "only %.1f GB free on the GPU after a picture: spilling into the PC's RAM" % free_gb)
	var text := gpu_text(stats)
	if text != "" and not quiet:
		DebugLog.say("Faces", text)


## A picture's prompt, for its note: " (prompt reused)" or " (prompt encoded)", "" if ComfyUI
## didn't say (prompt_reused, kept in the ticket by _collect).
static func encode_text(ticket: Dictionary) -> String:
	if not ticket.has("reused"):
		return ""
	return " (prompt reused)" if bool(ticket["reused"]) else " (prompt encoded)"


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


## The id of a workflow's prompt box (its first CLIPTextEncode not titled Negative, as
## workflow_for fills it), "" if it has none.
static func prompt_node(workflow: Dictionary) -> String:
	for id in workflow:
		var node = workflow[id]
		if not node is Dictionary or not (node as Dictionary).get("inputs") is Dictionary:
			continue
		var meta = node.get("_meta", {})
		var title := str(meta.get("title", "")) if meta is Dictionary else ""
		if str(node.get("class_type", "")).begins_with("CLIPTextEncode") and (node["inputs"] as Dictionary).has("text") and not "Negative" in title:
			return str(id)
	return ""


## Whether a picture's prompt was encoded anew or reused from ComfyUI's cache (CACHE_SWITCHES),
## from its /history entry: its status messages list the nodes ComfyUI didn't run again
## ("execution_cached", {"nodes": [...]}). 1: reused, 0: encoded, -1: it doesn't say (no node, or
## no status).
static func prompt_reused(entry: Dictionary, node: String) -> int:
	var status = entry.get("status", {})
	if node == "" or not status is Dictionary or (status.get("messages", []) as Array).is_empty():
		return -1
	for message in status.get("messages", []):
		if message is Array and message.size() >= 2 and str(message[0]) == "execution_cached" and message[1] is Dictionary:
			if (message[1].get("nodes", []) as Array).map(func(each): return str(each)).has(node):
				return 1
	return 0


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


var _requests := 0  # (each request numbered, for what's being waited on)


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
	_requests += 1
	var waiting := "ComfyUI (%s, request %d)" % [url.trim_prefix(URL), _requests]
	DebugLog.waiting(waiting)  # (what a freeze note says it was waiting on: watchdog.gd)
	var result: Array = await http.request_completed
	DebugLog.done(waiting)
	http.queue_free()
	return [result[0] == HTTPRequest.RESULT_SUCCESS and result[1] == 200, result[1], result[3]]


func _fail(why: String) -> String:
	last_error = why
	DebugLog.say("Faces", "no ComfyUI: %s" % why)
	return why
