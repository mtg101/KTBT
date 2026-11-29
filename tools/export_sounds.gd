extends SceneTree
## Every sound written out as a WAV (sound step 1a), so they can be played in Windows and
## checked by their numbers (tools/check_sounds.py: length, loudness, pitch, rhythm, gaps).
## Run it headless from the project's folder:
##   godot --headless --path . -s res://tools/export_sounds.gd [-- --out <folder>] [-- --only <name>,<name>]
## (tools/export_sounds.bat does that on Windows). Writes <name>.wav for each sound in
## sound/sound_list.gd, and sounds.json (each one's group, what it's for, length, level, and
## what it should measure), into reports/sounds/ unless --out says otherwise.
## With --game, into the game's own sounds/ (sound/sound_files.gd: what the game plays, read
## rather than made at each launch), each with an .import that keeps it uncompressed, and
## sounds/recipes.json (the recipe scripts' MD5s). Run it again after changing a recipe (the
## tests say which): in parts with --only if one call can't take it all, then import in Godot.

const SoundList = preload("res://scripts/sound/sound_list.gd")
const Synth = preload("res://scripts/sound/synth.gd")
const SoundFiles = preload("res://scripts/sound/sound_files.gd")
## An exported sound's import settings: uncompressed (Godot's default, QOA, isn't the recipe's
## samples exactly); Godot fills in the rest when it imports it.
const IMPORT := "[remap]\n\nimporter=\"wav\"\ntype=\"AudioStreamWAV\"\n\n[params]\n\ncompress/mode=0\n"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := ProjectSettings.globalize_path("res://reports/sounds")
	var only := PackedStringArray()
	var game := args.has("--game")
	if game:
		folder = ProjectSettings.globalize_path(SoundFiles.FOLDER)
	for i in args.size():
		if args[i] == "--out" and i + 1 < args.size():
			folder = args[i + 1]
		elif args[i] == "--only" and i + 1 < args.size():
			only = args[i + 1].split(",", false)
	DirAccess.make_dir_recursive_absolute(folder)
	var listing := []
	var started := Time.get_ticks_msec()
	for sound in SoundList.all():
		if not only.is_empty() and not only.has(sound):
			continue
		var stream := SoundList.make_fresh(sound)  # (the recipe's, never a file's)
		var path := folder.path_join(str(sound) + ".wav")
		var error := stream.save_to_wav(path)
		if game and not FileAccess.file_exists(path + ".import"):
			var settings := FileAccess.open(path + ".import", FileAccess.WRITE)
			settings.store_string(IMPORT)
			settings.close()
		var group := SoundList.group_of(sound)
		listing.append({"name": sound, "file": str(sound) + ".wav", "group": group[0], "bus": group[2],
			"about": SoundList.ABOUT.get(sound, ""), "used_by": Array(SoundList.used_by(sound)), "seconds": stream.get_length(),
			"loop": SoundList.is_loop(sound), "level_db": SoundList.level(sound), "rate": Synth.RATE,
			"expect": SoundList.expect(sound), "written": error == OK})
		print("%s %s (%.2fs)" % ["wrote" if error == OK else "COULDN'T WRITE", path, stream.get_length()])
	if game:
		var recipes := FileAccess.open(folder.path_join("recipes.json"), FileAccess.WRITE)
		recipes.store_string(JSON.stringify({"recipes": SoundFiles.recipe_sums()}, "\t"))
		recipes.close()
		print("%d sounds into the game's %s (%.1fs)" % [listing.size(), folder, (Time.get_ticks_msec() - started) / 1000.0])
		quit(0)
		return
	var file := FileAccess.open(folder.path_join("sounds.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"sounds": listing, "made_in_ms": Time.get_ticks_msec() - started}, "\t"))
	file.close()
	print("%d sounds in %s (%.1fs)" % [listing.size(), folder, (Time.get_ticks_msec() - started) / 1000.0])
	quit(0)
