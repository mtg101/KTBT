extends GdUnitTestSuite
## Tests for scripts/rules/moments.gd: regulars who remember. Moments from a memory reply checked
## against what was said; kept in a regular's book (tagged, at most BOOK, the least worth keeping
## going first); the ones that fit tonight picked (by tags, or by meaning with vectors), resting
## after they've been brought up; a line spotted calling one back; vectors packed for the save.

const Moments = preload("res://scripts/rules/moments.gd")
const NightStats = preload("res://scripts/bar/night_stats.gd")

const SAID := "my sister's wedding is in may and i have to give the speech. i'm dreading it. the soup was lovely."


func test_moments_are_checked_against_what_was_said() -> void:
	var reply := [
		{"text": "Her sister's wedding is in May, and she's dreading giving the speech.", "kind": "news", "weight": 3},
		{"text": "She has twins at university.", "kind": "news", "weight": 2},  # (never said: dropped)
		{"text": "She seemed tired tonight.", "kind": "other", "weight": 1},  # (an impression of tonight: dropped)
		{"text": "The owner's soup was lovely.", "kind": "dinner", "weight": 7},  # (an unknown kind and weight: tidied)
		{"text": "Another wedding speech mention.", "kind": "news"},
	]
	var kept := Moments.checked(reply, SAID)
	assert_int(kept.size()).is_equal(Moments.PER_VISIT)
	assert_str(str(kept[0]["text"])).contains("wedding")
	assert_str(str(kept[1]["text"])).contains("soup")
	assert_str(str(kept[1]["kind"])).is_equal("other")
	assert_int(int(kept[1]["weight"])).is_equal(3)
	assert_array(Moments.checked("not a list", SAID)).is_empty()
	assert_array(Moments.checked([{"text": "the PD set it up"}], "the pd set it up", ["pd"])).is_empty()  # (about the show: not theirs)


func test_a_book_keeps_thirty_the_least_worth_keeping_going_first() -> void:
	var regular := {"id": "hee-seung-2"}
	var kept := Moments.keep(regular, {"text": "Her sister's wedding speech, in May.", "kind": "news", "weight": 3}, 4, ["hee-seung-2"], ["rain"])
	assert_array(kept["tags"]).contains(["sister", "weddin", "speech", "hee-seung-2", "rain"])
	assert_int(int(kept["recalled"])).is_equal(0)
	assert_bool(kept.has("vector")).is_false()  # (no embedding: words only)
	for k in Moments.BOOK:
		Moments.keep(regular, {"text": "Small talk number %d about the weather." % k, "kind": "other", "weight": 1}, 5 + k, ["hee-seung-2"])
	assert_int(regular["moments"].size()).is_equal(Moments.BOOK)
	assert_bool(regular["moments"].any(func(m): return str(m["text"]).contains("wedding"))).is_true()  # (a big one lasts)
	assert_bool(regular["moments"].any(func(m): return str(m["text"]).contains("number 0 "))).is_false()  # (the oldest small one went)


func test_tonights_picks_fit_tonight_and_rest_after_being_brought_up() -> void:
	var regular := {"id": "hee-seung-2"}
	Moments.keep(regular, {"text": "Her sister's wedding speech, in May.", "kind": "news", "weight": 2}, 3, ["hee-seung-2"])
	Moments.keep(regular, {"text": "Ji-ho teased her about her terrible singing.", "kind": "joke", "weight": 1}, 4, ["hee-seung-2", "ji-ho-1"])
	Moments.keep(regular, {"text": "The owner gave her free odeng when it rained.", "kind": "kindness", "weight": 1}, 5, ["hee-seung-2"])
	Moments.keep(regular, {"text": "Tonight's own moment.", "kind": "other", "weight": 3}, 9, ["hee-seung-2"])
	# Ji-ho's here tonight: their moment comes before the bigger one about the wedding.
	var tags := Moments.tonight_tags(["ji-ho-1"], ["Kim Ji-ho", "clear"])
	var picked := Moments.pick(regular, tags, 9)
	assert_int(picked.size()).is_equal(3)
	assert_str(str(picked[0]["text"])).contains("singing")
	assert_bool(picked.any(func(m): return str(m["text"]).begins_with("Tonight"))).is_false()  # (not from tonight)
	# Brought back: it rests a few nights, then can come again.
	Moments.brought_back(picked[0], 9)
	assert_bool(Moments.pick(regular, tags, 10).any(func(m): return str(m["text"]).contains("singing"))).is_false()
	assert_bool(Moments.pick(regular, tags, 9 + Moments.RESTING).any(func(m): return str(m["text"]).contains("singing"))).is_true()
	assert_int(Moments.pick(regular, tags, 9, [], 1).size()).is_equal(1)
	assert_array(Moments.pick({"id": "new"}, tags, 9)).is_empty()  # (an empty book)


func test_with_embeddings_the_closest_in_meaning_is_picked() -> void:
	# Three "meanings" as tiny vectors (a real model's have 768 numbers): a break-up, food, work.
	var regular := {"id": "hee-seung-2"}
	Moments.keep(regular, {"text": "She cried about her break-up with Min-jun.", "kind": "confession", "weight": 1}, 3, ["hee-seung-2"], [], PackedFloat32Array([0.9, 0.1, 0.1]))
	Moments.keep(regular, {"text": "She loved the pajeon.", "kind": "food", "weight": 2}, 4, ["hee-seung-2"], [], PackedFloat32Array([0.1, 0.95, 0.1]))
	Moments.keep(regular, {"text": "Her boss shouted at her.", "kind": "news", "weight": 2}, 5, ["hee-seung-2"], [], PackedFloat32Array([0.1, 0.1, 0.95]))
	# Tonight's card: the ex walks past. No words in common, but close in meaning to the break-up.
	var tonight := [PackedFloat32Array([0.85, 0.2, 0.15]), PackedFloat32Array([0.3, 0.3, 0.3])]  # (the card, and the weather)
	var picked := Moments.pick(regular, Moments.tonight_tags([], ["the ex walks past"]), 8, tonight, 1)
	assert_str(str(picked[0]["text"])).contains("break-up")
	# Without tonight's vector, the words (none in common) leave it to weight and age.
	assert_str(str(Moments.pick(regular, Moments.tonight_tags([], ["the ex walks past"]), 8, [], 1)[0]["text"])).not_contains("break-up")
	assert_float(Moments.cosine(PackedFloat32Array([1, 0]), PackedFloat32Array([1, 0]))).is_equal_approx(1.0, 0.0001)
	assert_float(Moments.cosine(PackedFloat32Array([1, 0]), PackedFloat32Array([0, 1]))).is_equal_approx(0.0, 0.0001)
	assert_float(Moments.cosine(PackedFloat32Array([1, 0]), PackedFloat32Array([1, 0, 0]))).is_equal(0.0)  # (different models' vectors: no match)
	# Each model spreads its numbers its own way: 0.35 is close for embeddinggemma, chance for nomic.
	assert_float(Moments.unrelated_for("embeddinggemma:latest")).is_less(Moments.unrelated_for("nomic-embed-text"))
	assert_float(Moments.unrelated_for("some-other-model")).is_equal(Moments.UNRELATED)
	var close := PackedFloat32Array([0.35, sqrt(1.0 - 0.35 * 0.35)])
	var gemma := {"text": "a", "weight": 1, "night": 1, "vector": Moments.pack(PackedFloat32Array([1, 0])), "vector_model": "embeddinggemma"}
	assert_float(Moments.score(gemma, [], 2, [close])).is_greater(1.0)
	gemma["vector_model"] = "nomic-embed-text"
	assert_float(Moments.score(gemma, [], 2, [close])).is_less(1.0)


func test_vectors_pack_for_the_save_and_back() -> void:
	var vector := PackedFloat32Array([0.25, -0.5, 0.125])
	var packed := Moments.pack(vector)
	assert_str(packed).is_not_empty()
	assert_array(Array(Moments.unpack(packed))).is_equal(Array(vector))
	assert_bool(Moments.unpack("").is_empty()).is_true()
	# A vector knows its model: moments without one from tonight's model are worked out again.
	var regular := {"id": "r"}
	Moments.keep(regular, {"text": "Kept offline."}, 1, ["r"])
	Moments.keep(regular, {"text": "Kept with nomic."}, 2, ["r"], [], vector, "nomic-embed-text")
	Moments.keep(regular, {"text": "Kept with another model."}, 3, ["r"], [], vector, "embeddinggemma")
	assert_array(Moments.needing_vectors(regular, "nomic-embed-text").map(func(m): return str(m["text"]))).is_equal(["Kept offline.", "Kept with another model."])
	Moments.set_vector(regular["moments"][0], vector, "nomic-embed-text")
	assert_int(Moments.needing_vectors(regular, "nomic-embed-text").size()).is_equal(1)
	assert_bool(JSON.parse_string(JSON.stringify({"vector": packed}))["vector"] == packed).is_true()  # (survives the save's JSON)


func test_a_line_that_brings_a_moment_back_is_a_callback() -> void:
	var moment := {"text": "Her sister's wedding is in May, and she's dreading the speech.", "night": 3}
	assert_bool(Moments.is_callback("So how did the speech at your sister's wedding go?", moment)).is_true()
	assert_bool(Moments.is_callback("Weddings, eh?", moment)).is_true()  # (one telling word is enough)
	assert_bool(Moments.is_callback("Another soju, please, it's a cold night.", moment)).is_false()
	# The real ones the first try missed (3 Dec): one telling word each.
	var exam := {"text": "He confided in Kim Jung-hyun about his exam worries.", "night": 1}
	assert_bool(Moments.is_callback("How's your head after that exam? Did you study well?", exam)).is_true()
	assert_bool(Moments.is_callback("Kim Jung-hyun, you remember everything!", exam, ["kim", "jung", "hyun"])).is_false()  # (a name's not a callback)
	assert_bool(Moments.is_callback("Ajumma, who was that person?", {"text": "He confessed to being a dip-it-in-the-sauce kind of person."})).is_false()  # (3 Dec's false one)
	assert_bool(Moments.is_callback("Another makgeolli for me.", {"text": "He spilled makgeolli on a chef."}, ["makgeolli"])).is_false()  # (nor the menu)
	assert_dict(Moments.called_back("the speech went fine, my sister cried", [{"text": "a dog called Bori"}, moment])).is_equal(moment)
	assert_dict(Moments.called_back("lovely night", [moment])).is_empty()
	# Once a night: brought back tonight, it's not called back again (3 Dec batch: 4 times for one).
	Moments.brought_back(moment, 5)
	assert_dict(Moments.called_back("the speech went fine", [moment], [], 5)).is_empty()
	assert_dict(Moments.called_back("the speech went fine", [moment], [], 8)).is_equal(moment)  # (another night's fine)


## With embeddings, a shared word isn't enough: the line's meaning must come close to the moment's
## (3 Dec batch: "surprised" brought a hangover drink back with a line about the lottery).
func test_with_embeddings_a_callback_must_be_close_in_meaning_too() -> void:
	var gemma := "embeddinggemma"
	var drink := {"text": "The owner brought him a surprise hangover drink.", "night": 3, "vector": Moments.pack(PackedFloat32Array([1, 0])), "vector_model": gemma}
	var exam := {"text": "He confided about his exam worries.", "night": 2, "vector": Moments.pack(PackedFloat32Array([0, 1])), "vector_model": gemma}
	var offline := {"text": "His exam is on Friday.", "night": 1}  # (kept offline: no vector)
	assert_array(Moments.callback_candidates("Your exam, how did it go? I was surprised.", [drink, exam, offline])).has_size(3)  # (each shares a word)
	assert_float(Moments.callback_meaning("embeddinggemma:latest")).is_equal(Moments.CALLBACK_MEANING_BY_MODEL["embeddinggemma"])
	assert_float(Moments.callback_meaning("nomic-embed-text")).is_less(0.0)  # (not measured: the word alone)
	# Close to the exam: that one, by meaning.
	var found := Moments.by_meaning(PackedFloat32Array([0.2, 0.98]), [drink, exam], gemma)
	assert_dict(found["moment"]).is_equal(exam)
	assert_bool(found["by_meaning"]).is_true()
	# Close to neither (0.30 at best, under the line): not a callback.
	found = Moments.by_meaning(PackedFloat32Array([0.3, -0.954]), [drink, exam], gemma)
	assert_dict(found["moment"]).is_empty()
	assert_float(float(found["score"])).is_less(Moments.callback_meaning(gemma))
	# ...unless one couldn't be checked (no vector from this model): it goes by its word.
	assert_dict(Moments.by_meaning(PackedFloat32Array([0.3, -0.954]), [drink, offline], gemma)["moment"]).is_equal(offline)
	# No line vector (offline), or a model with no line measured: the word alone, as before.
	assert_dict(Moments.by_meaning(PackedFloat32Array(), [drink, exam], gemma)["moment"]).is_equal(drink)
	assert_bool(Moments.by_meaning(PackedFloat32Array([0.0, 1.0]), [drink], "nomic-embed-text")["by_meaning"]).is_false()
	# Counted for the night's stats.
	var stats := NightStats.new()
	assert_str(stats.moments_text()).not_contains("callbacks by meaning")  # (none checked: nothing said)
	stats.count_moment("callback_by_meaning", 3)
	stats.count_moment("not_by_meaning", 2)
	assert_str(stats.moments_text()).contains("callbacks by meaning 3, turned down 2")


## 3 Dec: one regular's book had his writing struggles ten times over, and callbacks kept again as
## moments of their own ("Do you remember last time? ...").
func test_the_same_moment_isnt_kept_twice_and_one_story_is_offered_once_a_night() -> void:
	var gemma := "embeddinggemma"
	var regular := {"id": "min-jae-3"}
	var first := Moments.keep(regular, {"text": "Min-jae confided he's stuck on his writing deadline.", "kind": "confession", "weight": 1}, 3, ["min-jae-3"], ["rain"], PackedFloat32Array([1, 0, 0]), gemma)
	# The same again in other words (0.90 close): the first refreshed, not a second kept.
	var again := Moments.keep(regular, {"text": "Min-jae was still struggling with his writing deadline", "kind": "news", "weight": 2}, 5, ["min-jae-3", "sang-ho-1"], ["snow"], PackedFloat32Array([0.9, 0.436, 0]), gemma)
	assert_dict(again).is_same(first)
	assert_array(regular["moments"]).has_size(1)
	assert_str(str(first["text"])).contains("stuck on his writing")  # (its words kept)
	assert_int(int(first["night"])).is_equal(5)
	assert_int(int(first["weight"])).is_equal(2)
	assert_bool(first["who"].has("sang-ho-1") and first["tags"].has("snow") and first["tags"].has("rain")).is_true()
	assert_int(int(first["again"])).is_equal(5)
	# The same story but not the same moment (0.80): kept, as its own.
	var other := Moments.keep(regular, {"text": "Min-jae shared his writing struggles with Sang-ho.", "kind": "confession", "weight": 1}, 6, ["min-jae-3"], [], PackedFloat32Array([0.8, 0.6, 0]), gemma)
	assert_dict(other).is_not_same(first)
	assert_array(regular["moments"]).has_size(2)
	# No line for the model, or no vector: kept as its own, as before.
	Moments.keep(regular, {"text": "Writing, again.", "weight": 1}, 6, ["min-jae-3"], [], PackedFloat32Array([1, 0, 0]), "nomic-embed-text")
	Moments.keep(regular, {"text": "Writing, offline.", "weight": 1}, 6, ["min-jae-3"])
	assert_array(regular["moments"]).has_size(4)
	assert_dict(Moments.same_as(regular["moments"], PackedFloat32Array(), gemma)).is_empty()
	# Tonight's picks: the two writing ones are the same story (0.80, over ALIKE): only the one fitting
	# tonight best offered; his move to Hongdae, far from them, offered too.
	var book := {"id": "min-jae-3"}
	Moments.keep(book, {"text": "His writing deadline.", "weight": 3}, 3, [], [], PackedFloat32Array([1, 0, 0]), gemma)
	Moments.keep(book, {"text": "His writing struggles.", "weight": 2}, 4, [], [], PackedFloat32Array([0.8, 0.6, 0]), gemma)
	Moments.keep(book, {"text": "He moved to Hongdae.", "weight": 1}, 4, [], [], PackedFloat32Array([0, 0, 1]), gemma)
	var left_out: Array = []
	var picked := Moments.pick(book, [], 8, [PackedFloat32Array([0.6, 0, 0.8])], 3, left_out)  # (closest to Hongdae, then the deadline)
	assert_array(picked.map(func(m): return m["text"])).contains_exactly(["He moved to Hongdae.", "His writing deadline."])
	assert_array(left_out.map(func(m): return m["text"])).contains_exactly(["His writing struggles."])
	# By the words (no vectors tonight), all three, as before.
	assert_array(Moments.pick(book, [], 8, [], 3)).has_size(3)
	# Counted for the night's stats.
	var stats := NightStats.new()
	assert_str(stats.moments_text()).not_contains("the same again")
	stats.count_moment("again", 2)
	stats.count_moment("too_alike", 3)
	assert_str(stats.moments_text()).contains("the same again 2, too alike to offer 3")

func test_tonights_picks_as_the_prompt_and_tonight_as_lines() -> void:
	var lines := Moments.prompt_lines([{"text": "Ji-ho teased her singing.", "night": 8}, {"text": "Her sister's wedding speech.", "night": 3}], 9)
	assert_array(Array(lines)).is_equal(["(6 nights ago) Her sister's wedding speech.", "(last time) Ji-ho teased her singing."])
	assert_array(Moments.tonight_queries(["Kim Ji-ho"], "heavy rain", ["The ex walks past"], "soju")).is_equal(["Kim Ji-ho is here", "The ex walks past", "heavy rain", "having soju"])
	assert_array(Moments.tonight_queries([], "", [], "")).is_empty()
