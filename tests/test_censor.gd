extends GdUnitTestSuite
## Tests for the show censoring its own guests (scripts/rules/censor.gd): the bleep over a sworn
## word on air (a bubble, a caption, a post) and the mosaic over the drinks' labels
## (rules/dish_art.gd, bar/kitchen.gd's hover). After the break is in test_replays.gd.

const Censor = preload("res://scripts/rules/censor.gd")
const DishArt = preload("res://scripts/rules/dish_art.gd")
const Kitchen = preload("res://scripts/bar/kitchen.gd")
const Glossary = preload("res://scripts/rules/glossary.gd")
const ContentSetting = preload("res://scripts/rules/content_setting.gd")


func test_sworn_words_found_whole() -> void:
	var found := Censor.sworn("That damn boss. Damn it, what the HELL. Hello, shellfish.")
	assert_array(found.map(func(w): return str(w["word"]))).is_equal(["damn", "Damn it", "HELL"])  # (whole words, the longest first; "hello" isn't "hell")
	assert_array(Censor.sworn("A quiet night, nothing said.")).is_empty()
	for word in ContentSetting.SWEARING:
		assert_int(Censor.sworn("well %s then" % word).size()).is_equal(1)


func test_bleeped_on_air() -> void:
	assert_str(Censor.bleeped("That damn boss of mine, I swear…")).is_equal("That 삐— boss of mine, I swear…")
	assert_str(Censor.bleeped("Son of a gun! Screw you!")).is_equal("삐— gun! 삐—!")
	assert_str(Censor.bleeped("Nothing to bleep.")).is_equal("Nothing to bleep.")


func test_the_bubble_s_block_escaped() -> void:
	var code := Censor.bleeped_bbcode("[aside] That damn boss")
	assert_str(code).starts_with("[lb]aside] That ").contains("[bgcolor=#%s][color=#%s] 삐— [/color]" % [Censor.BLOCK, Censor.PINK]).ends_with(" boss")
	assert_str(code).not_contains("damn")


func test_a_bubble_bleeps_it_and_says_why() -> void:
	var host := Control.new()
	add_child(host)
	auto_free(host)
	var speaker := Control.new()
	host.add_child(speaker)
	var bubble := Bubble.new()
	bubble.speaker = speaker
	host.add_child(bubble)
	bubble.setup("→ the owner", Color.WHITE)
	bubble.show_page("That damn boss of mine.")
	assert_str(bubble.shown_text()).is_equal("That  삐—  boss of mine.")
	var body := bubble.find_child("Body", true, false) as RichTextLabel
	assert_str(body.tooltip_text).contains("삐 (ppi)")
	assert_int(body.mouse_filter).is_equal(Control.MOUSE_FILTER_PASS)
	bubble.show_page("A quiet line.")
	assert_str(bubble.shown_text()).is_equal("A quiet line.")
	assert_int(body.mouse_filter).is_equal(Control.MOUSE_FILTER_IGNORE)  # (no bleep: clicks go through)


func test_the_bottles_labels_blurred() -> void:
	var shapes := DishArt.shapes({"vessel": "bottle"}, Color("3f8f58"), "soju")
	var label := Rect2(Vector2(1, 19), Vector2(12, 7))
	var blocks := shapes.filter(func(shape): return label.encloses(Rect2(shape["pos"], shape["size"])))
	assert_int(blocks.size()).is_equal(DishArt.MOSAIC_BLOCKS.size())
	var colours := {}
	for block in blocks:
		colours[block["colour"]] = true
	assert_int(colours.size()).is_greater(4)  # (blocks, not one label)
	var again := DishArt.shapes({"vessel": "bottle"}, Color("3f8f58"), "soju")
	assert_str(str(again)).is_equal(str(shapes))  # (the same every time)


func test_a_bottle_s_hover_says_why_it_s_blurred() -> void:
	var kitchen := Kitchen.new()
	kitchen.stove_row = auto_free(HBoxContainer.new())
	var bottle: Control = auto_free(kitchen.dish_shape("soju"))
	assert_str(bottle.tooltip_text).contains("모자이크 (mojaikeu)")
	var dish: Control = auto_free(kitchen.dish_shape("pajeon"))
	assert_str(dish.tooltip_text).not_contains("모자이크")


func test_their_korean_explained() -> void:
	for words in [Censor.BLEEP, "모자이크"]:
		assert_str(Glossary.hangul_tips(words)).not_contains("Korean, in Hangul")
