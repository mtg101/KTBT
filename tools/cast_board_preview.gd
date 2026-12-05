extends SceneTree
## A look at a new bar's cast board (ui/cast_board.gd, docs/mockups/making-a-bar.html) without
## making a bar: the loading screen with made-up cards revealed as the steps would, the window
## saved as a card lands, once the board's filled, and while the cast's met again, into
## logs/preview/ (cast_<name>.png). Needs a window (it draws):
##   godot --path . --script tools/cast_board_preview.gd

const CastCards = preload("res://scripts/rules/cast_cards.gd")
const CastBoard = preload("res://scripts/ui/cast_board.gd")
const CatRules = preload("res://scripts/rules/cat_rules.gd")
const Looks = preload("res://scripts/rules/looks.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://logs/preview"))
	var loading := LoadingScreen.new()
	root.add_child(loading)
	var board := CastBoard.new()
	loading.add_child(board)
	board.idle = 2.0
	board.set_slots(CastCards.slots_for(true, 2, false))
	var menu := [{"id": "soju", "name": "Soju", "kind": "drink"}, {"id": "dakbal", "name": "Dakbal", "kind": "food", "signature": true},
		{"id": "gyeranmari", "name": "Gyeranmari", "kind": "food", "signature": true}, {"id": "eomuktang", "name": "Eomuktang", "kind": "food"}]
	var owner := {"name": "Lee Eun-young", "hangul": "이은영", "age": "52", "archetype": "Sharp-tongued Ajumma", "title": "Ajumma",
		"before": "Ran a kitchen in Busan for twenty years before her knees gave out. She still shouts orders at nobody.", "look": Looks.pick_look("woman", "50s", "", true)}
	var bar := {"name": "Byeolbit Pocha", "name_meaning": "Starlight", "look": {"hangul": "별빛포차", "sign": "banner", "tarp": "striped"}}
	board.reveal(CastCards.owner_card(owner))
	loading.working_on("sign")
	await _wait(0.12)
	await _shot("owner")
	board.reveal(CastCards.cat_card({"name": "Nabi", "hangul": "나비", "coat": "tabby", "personality": "lazy"}, CatRules.CAT_PERSONALITIES))
	board.reveal(CastCards.sign_card(bar))
	board.reveal(CastCards.menu_card(menu, "Lee Eun-young"))
	loading.working_on("regulars")
	for regular in [{"name": "Kim Jo-hyun", "hangul": "김조현", "age": 34, "job": "Office worker", "founding": true, "gender": "man",
			"appearance": "Comes in after overtime, loosens his tie at the door. Always orders the fish cake soup he never finishes.", "usual": ["eomuktang", "soju"],
			"look": Looks.pick_look("man", "30s", "")},
			{"name": "Choi Mi-rae", "hangul": "최미래", "age": 27, "job": "Nurse", "founding": true, "gender": "woman",
			"appearance": "Still in her scrubs under a long coat, eats standing up as if her break might end.", "usual": ["dakbal"], "look": Looks.pick_look("woman", "20s", "")}]:
		board.reveal(CastCards.regular_card(regular, menu))
	while board.busy() and int(board.counts.get("revealed", 0)) < 5:
		await process_frame
	await _wait(0.2)
	await _shot("regular")
	while board.busy():
		await process_frame
	await _wait(0.6)
	await _shot("board")
	while int(board.counts.get("again", 0)) < 1:
		await process_frame
	await _wait(0.4)
	await _shot("again")
	print("cast board preview: logs/preview/cast_*.png")
	quit()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(what: String) -> void:
	await process_frame
	await process_frame
	var path := ProjectSettings.globalize_path("res://logs/preview/cast_%s.png" % what)
	root.get_texture().get_image().save_png(path)
	print("saved ", path)
