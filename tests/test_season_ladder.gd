extends GdUnitTestSuite
## Tests for finishing the basics of Seasons and the platform ladder (5 Dec): the niece or nephew
## going up with the show (rules/channels.gd camera_crew, pd_job), the channels' history told
## (history_text for the diary and the show's panel, before_text for the title screen, the
## channel on "Previously on…"'s card), and the season on TV: a new season's premiere recapping
## the whole of last season (ShowSeasons.last_season, the prompt, the game's own, 지난 시즌 on the
## title card), and each ended season's page in the diary book after its last episode.

const Channels = preload("res://scripts/rules/channels.gd")
const ShowSeasons = preload("res://scripts/rules/show_seasons.gd")
const Story = preload("res://scripts/rules/story.gd")
const StoryKeeper = preload("res://scripts/bar/story_keeper.gd")
const Prompts = preload("res://scripts/ai/prompts.gd")
const DiaryBook = preload("res://scripts/ui/diary_book.gd")
const RecapScreen = preload("res://scripts/ui/recap_screen.gd")

const NIECE := {"name": "Kim Ji-woo", "handle": "jiwoo_pocha_live", "relation": "niece"}


## A show three seasons in: S1 on the phone stream, S2 on a channel, S3 (tonight) on TV.
func _climbed() -> Dictionary:
	var show := {"rung": "phone", "season": 1, "pd": NIECE.duplicate()}
	Channels.book(show, "phone", Channels.stream_channel(NIECE), 1)
	show["rung"] = "video"
	Channels.book(show, "video", {"hangul": "포차로그", "english": "Pocha Log", "meaning": "a pocha's video diary"}, 2)
	show["rung"] = "network"
	Channels.book(show, "network", {"hangul": "달빛TV", "english": "Moonlight TV", "meaning": "moonlight"}, 3)
	show["season"] = 3
	return show


func test_the_niece_goes_up_with_the_show() -> void:
	var show := {"rung": "phone", "pd": NIECE.duplicate()}
	assert_str(Channels.pd_job(show)).contains("own phone stream (@jiwoo_pocha_live)")
	show["rung"] = "video"
	assert_str(Channels.camera_crew(show)).contains("a junior PD at the channel now")
	assert_str(Channels.pd_job(show)).starts_with("A junior PD at the channel now")
	show["rung"] = "network"
	assert_str(Channels.camera_crew(show)).is_equal("The show's camera crew, with Ji-woo, the owner's niece (now the show's PD)")
	assert_str(Channels.pd_job(show)).starts_with("The show's PD on TV now")
	assert_str(Channels.pd_job({"rung": "network"})).is_empty()  # (a bar from before them)


func test_the_channels_history_told() -> void:
	var show := _climbed()
	var runs := Channels.seasons_on(show)
	assert_array(runs.map(func(r): return [int(r["from"]), int(r["to"])])).is_equal([[1, 1], [2, 2], [3, 3]])
	var told := Channels.history_text(show)
	assert_str(told).starts_with("season 1 on @jiwoo_pocha_live (a phone stream), then season 2 on 포차로그 (Pocha Log, an online video channel)")
	assert_str(told).ends_with("now season 3, on 달빛TV (Moonlight TV, network TV)")
	assert_str(Channels.before_text(show)).is_equal("before: @jiwoo_pocha_live (S1), Pocha Log (S2)")
	# Two seasons on one channel.
	show["season"] = 4
	assert_str(Channels.history_text(show)).ends_with("now season 4, on 달빛TV (Moonlight TV, network TV)")
	# On its first channel: nothing to tell.
	var first := {"rung": "phone", "season": 2, "pd": NIECE.duplicate()}
	Channels.book(first, "phone", Channels.stream_channel(NIECE), 1)
	assert_str(Channels.history_text(first)).is_empty()
	assert_str(Channels.before_text(first)).is_empty()
	# The diary's told it, when there's a story to tell.
	assert_str(Prompts.diary_facts_text({"day": "Friday", "weather": "rain", "show_story": told})).contains("The show's story so far").contains("Moonlight TV")
	assert_str(Prompts.diary_facts_text({"day": "Friday", "weather": "rain"})).not_contains("story so far")


## A bar whose season 1 (nights 1 to 3) has ended: tonight's season 2's premiere.
func _bar_at_premiere() -> Dictionary:
	var show := {"rung": "phone", "season": 2, "aired": 0, "nights": [], "ratings": [],
		"seasons": [{"season": 1, "nights": [1, 2, 3], "ratings": [5.1, 7.4, 6.0], "words": "A steady first season.", "stamp": "재계약", "rung": "phone"}]}
	var diary := []
	var people := ["Kim Ji-ho", "Park Min-seo", "Lee Do-yun"]
	for k in 3:
		diary.append({"night": k + 1, "text": "Night %d." % (k + 1), "title": {"hangul": "", "english": "Episode title %d" % (k + 1)},
			"facts": {"people": [{"name": people[k], "hangul": ""}], "pinned": [{"speaker": people[k], "text": "Line %d, kept." % (k + 1)}]}})
	return {"id": "test", "name": "Golmok Pocha", "nights": 3, "show": show, "diary": diary}


func test_a_new_season_opens_on_the_whole_of_the_last() -> void:
	var bar := _bar_at_premiere()
	var season_before := ShowSeasons.last_season(bar["show"], bar["diary"])
	assert_int(int(season_before["season"])).is_equal(1)
	assert_int((season_before["rows"] as Array).size()).is_equal(3)
	var text := ShowSeasons.last_season_text(season_before)
	assert_str(text).contains("Episode 2, «Episode title 2»: Park Min-seo said «Line 2, kept.»").contains("A steady first season.")
	# Only on a premiere.
	var later: Dictionary = bar["show"].duplicate(true)
	later["aired"] = 1
	assert_dict(ShowSeasons.last_season(later, bar["diary"])).is_empty()
	# The recap's facts, and everyone in the season may be named.
	var owner_data := {"name": "Park Mi-sook", "age": 58, "title": "Imo", "archetype": "a gruff ajumma", "appearance": "short grey perm", "personality": "blunt", "speech_style": "short", "secret": "a son abroad"}
	var facts := StoryKeeper.recap_facts(bar, owner_data, [], RandomNumberGenerator.new())
	assert_array(facts["names"]).contains(["Kim Ji-ho", "Park Min-seo", "Lee Do-yun"])
	var prompt := str(Prompts.recap_messages(facts)[1]["content"])
	assert_str(prompt).contains("the whole of last season (season 1)").contains("Last season, episode by episode")
	# The game's own (offline): the best-rated first, and it passes the recap's check.
	var own := Story.stitched_recap(facts)
	assert_str(str(own["beats"][0])).contains("Line 2, kept.")
	assert_str(Story.validate_recap(own, facts)).is_empty()


func test_the_premiere_card_says_last_season_and_the_channel() -> void:
	var screen := RecapScreen.new()
	screen.time_scale = 0.02
	add_child(screen)
	screen.play(["Ji-ho quits.", "Min-seo laughs."], "A new season?", 1, "Golmok Pocha", false,
		{"people": {}, "place": {"season": 2, "episode": 1}, "premiere": true, "channel": "on 달빛TV"})
	assert_str(((screen.find_child("RecapTitle", true, false) as Control).get_child(0) as Label).text).is_equal(RecapScreen.SEASON_TITLE)
	assert_str(screen._episode_en.text).contains("on 달빛TV")
	await screen.finished


func test_each_season_s_page_in_the_diary_book() -> void:
	var bar := _bar_at_premiere()
	bar["diary"].append({"night": 4, "text": "The new season's first."})
	var pages := DiaryBook.with_seasons(bar["diary"], bar["show"]["seasons"])
	assert_array(pages.map(func(p): return "S" if p.has("season_page") else str(p["night"]))).is_equal(["1", "2", "3", "S", "4"])
	var book: DiaryBook = auto_free(DiaryBook.new())
	add_child(book)
	book.open(bar["diary"], "Mi-sook's diary", 3, "", bar["show"]["seasons"], "Golmok Pocha")
	assert_int(book.showing_season()).is_equal(0)
	book._flip(1)
	assert_int(book.showing_season()).is_equal(1)
	assert_bool((book.find_child("BookSeasonPage", true, false) as Control).visible).is_true()
	assert_int(book._season.rows_shown()).is_equal(3)
	book._flip(1)
	assert_int(book.showing_night()).is_equal(4)
	assert_bool((book.find_child("BookSeasonPage", true, false) as Control).visible).is_false()
