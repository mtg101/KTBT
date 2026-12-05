extends GdUnitTestSuite
## Tests for scripts/bar/wind_down.gd: 3am at the tent, worked out on its own: the ratings in the
## rung's units, the cut's rows and faces, a short teaser topped up, the faces kept, and which
## posts and viewers' comments go up.

const WindDown = preload("res://scripts/bar/wind_down.gd")
const Ladder = preload("res://scripts/rules/ladder.gd")
const Socials = preload("res://scripts/rules/socials.gd")


class FakeGuest:
	var customer: Dictionary
	var served: Array

	func _init(guest_name: String, dishes: Array) -> void:
		customer = {"name": guest_name}
		served = dishes


## The ratings in the rung's units: band, banner and record, how it went out; subscribers only on
## a rung that counts them, from the total before tonight. The story's lines from them.
func test_the_night_rated() -> void:
	var inputs := {"cards_taken_up": 1, "peak_points": 0.0, "peak_words": "", "cut_points": 0.0, "cut_words": "", "teaser_points": 0.0, "teaser_words": "", "recent": []}
	var phone := WindDown.rated([], inputs, 0.5, "phone", 0, "pd")
	assert_str(str(phone["rung"])).is_equal("phone")
	assert_str(str(phone["cut"])).is_equal("pd")
	assert_bool(phone.has("band") and phone.has("banner") and phone.has("record")).is_true()
	assert_bool(phone.has("subscribers")).is_false()
	var video := WindDown.rated([], inputs, 0.5, "video", 1000, "writers")
	assert_bool(Ladder.counts_subscribers("video")).is_true()
	assert_int(int(video["subscribers"])).is_equal(Ladder.subscribers_after(1000, float(video["rating"]), "video"))
	var story := WindDown.ratings_story(video)
	assert_float(float(story["ratings"])).is_equal(float(video["rating"]))
	assert_str(str(story["ratings_shown"])).ends_with(" on " + str(Ladder.rung("video")["name"]))


## The cut's choice: the cards taken up; pins with faces (copies); the writers' three biggest
## moments, the owner by name.
func test_the_cut_offered() -> void:
	assert_array(WindDown.taken_cards({"a": [0, 0, 2], "b": [0, 0, 0]})).is_equal(["a"])
	var pins := [{"speaker": "Kim", "text": "hi"}]
	var shown := WindDown.with_faces(pins, func(who): return "face of " + who)
	assert_str(str(shown[0]["face"])).is_equal("face of Kim")
	assert_bool(pins[0].has("face")).is_false()
	var moments := [{"who": "a", "caption": "small", "size": 1}, {"who": "owner", "caption": "big", "size": 9, "mood": "warm"},
		{"who": "b", "caption": "mid", "size": 5}, {"who": "c", "caption": "least", "size": 0}]
	var rows := WindDown.writers_rows(moments, func(who): return "the owner" if who == "owner" else who.to_upper())
	assert_int(rows.size()).is_equal(3)
	assert_str(str(rows[0]["text"])).is_equal("The owner: big")
	assert_str(str(rows[0]["mood"])).is_equal("warm")
	assert_str(str(rows[1]["text"])).is_equal("B: mid")


## A short teaser's fill: what it's given first, then the night's last lines with words enough,
## the latest first, no further back than the last 30.
func test_a_teaser_topped_up() -> void:
	var said: Array = []
	for k in 40:
		said.append({"text": ("line %d has four words" % k) if k % 2 == 0 else "too short"})
	var fill := WindDown.teaser_fill([{"text": "the quote"}], said)
	assert_str(str(fill[0]["text"])).is_equal("the quote")
	assert_str(str(fill[1]["text"])).is_equal("line 38 has four words")
	assert_int(fill.size()).is_equal(1 + 15)


## The faces kept with the entry: the owner's and whoever sat down, copies; nobody else's.
func test_the_faces_kept() -> void:
	var kept_faces := {"Owner": {"key": "o", "look": {"hair": 1}}, "Kim": {"key": "k", "look": {}}, "Gone": {"key": "g", "look": {}}}
	var timeline := [{"kind": "sat_down", "name": "Kim", "at": 10}]
	var kept := WindDown.kept_faces(timeline, kept_faces, 100, "Owner")
	assert_array((kept["faces"] as Dictionary).keys()).contains_exactly_in_any_order(["Owner", "Kim"])
	kept["faces"]["Owner"]["look"]["hair"] = 2
	assert_int(int(kept_faces["Owner"]["look"]["hair"])).is_equal(1)
	assert_array(WindDown.posters({"Kim": {}}, timeline + [{"kind": "sat_down", "name": "Lee"}])).is_equal(["Kim", "Lee"])
	var tables := WindDown.still_in([FakeGuest.new("Park", ["soju"])])
	assert_array(tables["Park"]).is_equal(["soju"])


## The posts: the AI's words where it wrote them, the game's elsewhere; one that fails the check
## isn't posted; a snapshot kept is its picture, a selfie without one is drawn, text is words.
func test_the_posts_that_go_up() -> void:
	var poster := "Kim Ji-ho"
	var posts := [
		{"poster": poster, "handle": Socials.handle(poster), "shot": "selfie", "text": "Good night out", "tags": [], "picture": "", "snap": "a", "what": "x"},
		{"poster": poster, "handle": "@nobody", "shot": "text", "text": "", "tags": [], "picture": "", "snap": "", "what": ""},
		{"poster": poster, "handle": Socials.handle(poster), "shot": "text", "text": "Still here", "tags": [], "picture": "", "snap": "", "what": ""},
	]
	var counts := {"posts": 0, "pictures": 0, "drawn": 0, "text": 0, "dropped": 0, "words_ai": 0, "words_game": 0}
	WindDown.put_words(posts, {Socials.handle(poster): {"text": "Warm soup, warm people", "tags": []}}, "ai", counts)
	assert_str(str(posts[0]["text"])).is_equal("Warm soup, warm people")
	assert_str(str(posts[0]["by"])).is_equal("ai")
	assert_str(str(posts[1]["by"])).is_equal("game")
	var kept := WindDown.kept_posts(posts, {"posters": [poster]}, counts, func(_post, _k): return "")
	assert_int(kept.size()).is_equal(2)
	assert_int(int(counts["dropped"])).is_equal(1)
	assert_int(int(counts["drawn"])).is_equal(1)
	assert_int(int(counts["text"])).is_equal(1)
	assert_bool(kept[0].has("snap") or kept[0].has("what")).is_false()
	var pictured := [posts[0].duplicate()]
	pictured[0]["picture"] = ""
	WindDown.kept_posts(pictured, {"posters": [poster]}, counts, func(_post, k): return "night1_%d.png" % k)
	assert_str(str(pictured[0]["picture"])).is_equal("night1_0.png")
	assert_int(int(counts["pictures"])).is_equal(1)


## The comments: the AI's words where it wrote them; one that fails the check isn't shown; after
## a bait teaser, someone calls it out second from the top.
func test_the_comments_shown() -> void:
	var board := {"place": "comments", "comments": [
		{"viewer": "night_owl", "about": "ratings", "text": "game words", "by": "game", "likes": 100, "said": "x"},
		{"viewer": "not_a_viewer", "about": "ratings", "text": "who am I", "by": "game", "likes": 5},
		{"viewer": "cat_police", "about": "cat", "text": "the cat!", "by": "game", "likes": 50},
	]}
	var counts := {"words_ai": 0, "words_game": 0, "dropped": 0}
	var kept := WindDown.kept_comments(board, {"night_owl": "ai words"}, "ai", {"figure": ""}, counts, true, 0.5)
	assert_int(kept.size()).is_equal(3)
	assert_str(str(kept[0]["text"])).is_equal("ai words")
	assert_bool(kept[0].has("said")).is_false()
	assert_str(str(kept[1]["viewer"])).is_equal("fished_again")
	assert_int(int(kept[1]["likes"])).is_equal(90)
	assert_int(int(counts["dropped"])).is_equal(1)
	assert_int(int(counts["words_ai"])).is_equal(1)
	assert_int(int(counts["words_game"])).is_equal(2)
	var plain := WindDown.kept_comments({"place": "comments", "comments": [{"viewer": "night_owl", "text": "ok", "by": "game"}]}, {}, "game", {}, counts, false, 0.5)
	assert_int(plain.size()).is_equal(1)
