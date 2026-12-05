extends RefCounted
## Which AI the game uses, set per machine in a small settings file, so the desktop (with a
## big GPU) and the laptop (without one) can share the same project.
##
## The file is user://ai_settings.cfg. On Windows that's
## %APPDATA%\Godot\app_userdata\KTBT\ai_settings.cfg. It's created with the defaults the
## first time the game runs; edit it in any text editor:
##
##   [ai]
##   backend="auto"                     ; "auto", "ollama" or "canned"
##   server="http://127.0.0.1:11434"    ; where Ollama is (another PC's address works too)
##   model="llama3.1:8b"                ; any model Ollama has pulled
##   faces="owner_and_regulars"         ; faces of their own: "off", "owner", "owner_and_regulars"
##   comfyui=""                         ; ComfyUI's folder (the portable one), "" for tools/comfyui_path.txt's
##   text_encoder="auto"                ; where the faces' text encoder runs: "auto", "cpu" or "card"
##   embed_model="embeddinggemma"       ; the embedding model, for regulars' memories; "" for none
##   voices="auto"                      ; the AI voices with Reading pauses on: "auto" or "off"
##   moss=""                            ; MOSS-TTS-Nano's folder (TOOLCHAIN 6d), "" for tools/moss_path.txt's
##
## backend: "ollama" always uses the local LLM; "canned" never does (offline mode: instant,
## pre-written characters, for machines without a suitable GPU); "auto" uses Ollama and
## switches to canned for the rest of the session if Ollama can't be reached.
##
## faces: whether the owner (and the regulars) get a face made for them by the image model in
## ComfyUI on this PC (ai/portrait_maker.gd), in the gaps when the GPU's free (making the bar,
## after closing); "off", offline, or without ComfyUI, everyone keeps a face from the library.
##
## embed_model: the embedding model Ollama runs (`ollama pull embeddinggemma` once) to pick
## which of a regular's past moments fit tonight by meaning (rules/moments.gd); "" (or a model
## that isn't pulled: said once in the notes) and they're picked by their words instead.
##
## voices: with Reading pauses on, every line's said by MOSS-TTS-Nano, a local voice model on the
## CPU that speaks Korean too (sound/spoken.gd starts it from its folder: its own Python, code and
## models); "auto" when it's
## found, babble when it isn't (or "off").
##
## text_encoder: where the faces' text encoder runs (ai/portrait_maker.gd device_for): "auto" puts
## it on the card when the card's big enough to hold it beside the image model and has the room
## free once Ollama's let go, else on the CPU; "cpu" and "card" are always there.

const PATH := "user://ai_settings.cfg"
const BACKENDS := ["auto", "ollama", "canned"]
const DEFAULTS := {
	"backend": "auto",
	"server": "http://127.0.0.1:11434",
	"model": "llama3.1:8b",
	"faces": "owner_and_regulars",
	"comfyui": "",
	"text_encoder": "auto",
	"embed_model": "embeddinggemma",
	"voices": "auto",
	"moss": "",
}
const FACES := ["off", "owner", "owner_and_regulars"]
const TEXT_ENCODER_PLACES := ["auto", "cpu", "card"]
const VOICES := ["auto", "off"]

## Tests set this (e.g. {"backend": "canned"}) to override the file without touching it.
static var override := {}


## The settings to use: the defaults, then the file, then any override.
static func load_settings() -> Dictionary:
	var settings := DEFAULTS.duplicate()
	var file := ConfigFile.new()
	if file.load(PATH) == OK:
		for key in DEFAULTS:
			settings[key] = str(file.get_value("ai", key, DEFAULTS[key]))
	else:
		# First run: write the defaults so there's a file to find and edit.
		for key in DEFAULTS:
			file.set_value("ai", key, DEFAULTS[key])
		file.save(PATH)
	settings.merge(override, true)
	if not (settings["backend"] in BACKENDS):
		push_warning("Unknown AI backend \"%s\" in %s; using \"auto\"." % [settings["backend"], PATH])
		settings["backend"] = "auto"
	if not (settings["faces"] in FACES):
		push_warning("Unknown faces setting \"%s\" in %s; using \"owner_and_regulars\"." % [settings["faces"], PATH])
		settings["faces"] = "owner_and_regulars"
	if not (settings["text_encoder"] in TEXT_ENCODER_PLACES):
		push_warning("Unknown text_encoder setting \"%s\" in %s; using \"auto\"." % [settings["text_encoder"], PATH])
		settings["text_encoder"] = "auto"
	if not (settings["voices"] in VOICES):
		push_warning("Unknown voices setting \"%s\" in %s; using \"auto\"." % [settings["voices"], PATH])
		settings["voices"] = "auto"
	return settings
