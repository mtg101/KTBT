extends GdUnitTestSuite
## Tests for scripts/ui/top_bar.gd: the top bar, built on its own: its pieces in order (the
## offline badge, the ratings, the graph and Try again hidden till wanted), its hovers counted
## through one signal, a click on the ratings, and Try again.

const TopBar = preload("res://scripts/ui/top_bar.gd")


func _bar() -> TopBar:
	var bar: TopBar = auto_free(TopBar.new())
	bar.build(Vector2(1920, 1080))
	return bar


## Its pieces in order, across the window's top; hidden till wanted but the name and the moment.
func test_its_pieces() -> void:
	var bar := _bar()
	var order: Array = bar.get_children().map(func(c): return str(c.name))
	assert_array(order).is_equal(["BarName", "ModeLabel", "CameraSlot", "MomentLabel", "RatingsLabel", "TopMinutesGraph", "TryAgainButton", "MenuButtonRoom"])
	assert_vector(bar.position).is_equal(Vector2(24, 10))
	assert_str(bar.title_label.text).contains("KTBT")
	for hidden in [bar.mode_label, bar.ratings_label, bar.minutes_graph, bar.try_again]:
		assert_bool(hidden.visible).is_false()
	assert_vector(bar.minutes_graph.custom_minimum_size).is_equal(TopBar.GRAPH_SIZE)


## Its hovers through one signal (the stats count them); a left click on the ratings; Try again.
func test_its_signals() -> void:
	var bar := _bar()
	var heard: Array = []
	bar.hovered.connect(func(what): heard.append(what))
	bar.ratings_clicked.connect(func(): heard.append("clicked"))
	bar.try_again_pressed.connect(func(): heard.append("again"))
	bar.moment_label.shown.emit()
	bar.ratings_label.shown.emit()
	bar.minutes_graph.shown.emit()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	bar.ratings_label.gui_input.emit(click)
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	bar.ratings_label.gui_input.emit(right)
	bar.try_again.pressed.emit()
	assert_array(heard).is_equal(["moment", "ratings", "graph", "clicked", "again"])
