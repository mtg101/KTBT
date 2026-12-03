extends GdUnitTestSuite
## Tests for scripts/rules/memories.gd: the facts about a person and who knows them, lines that
## contradict them, and threads (something coming up, for the owner to ask about next time).

const Memories = preload("res://scripts/rules/memories.gd")
const Text = preload("res://scripts/rules/text.gd")


func test_facts_know_who_heard_them() -> void:
	var regular := {}
	var heard := [{"text": "double shift at the hospital again", "by": ["owner"]}, {"text": "my cat mochi hates the rain", "by": ["da-eun"]}]
	assert_array(Memories.who_heard("a nurse at the hospital", heard)).is_equal(["owner"])
	assert_array(Memories.who_heard("a cat called Mochi", heard)).is_equal(["da-eun"])  # (said in a chat: the owner wasn't there)
	assert_bool(Memories.learn_fact(regular, "job", "nurse at the hospital", 4, ["owner"])).is_true()
	assert_bool(Memories.learn_fact(regular, "pet", "a cat called Mochi", 4, ["da-eun"])).is_true()
	assert_dict(Memories.facts_known_by(regular, "owner")).is_equal({"job": "nurse at the hospital"})
	assert_dict(Memories.facts_known_by(regular, "da-eun")).is_equal({"pet": "a cat called Mochi"})
	assert_dict(Memories.facts_known_by(regular)).is_equal({"job": "nurse at the hospital", "pet": "a cat called Mochi"})  # (they know their own)
	assert_bool(Memories.learn_fact(regular, "pet", "a cat called Mochi", 6, ["owner"])).is_true()  # (said again, to the owner this time)
	assert_array(regular["facts"]["pet"]["known_by"]).is_equal(["da-eun", "owner"])
	assert_bool(Memories.learn_fact(regular, "pet", "a cat called Mochi", 7, ["owner"])).is_false()  # (nothing new)
	assert_bool(Memories.learn_fact(regular, "job", "", 7, ["owner"])).is_false()
	assert_str(Memories.fact_text("old-style words")).is_equal("old-style words")


## 3 Dec: a fact said again in other words replaced the old, and who'd heard it started again: the
## owner "forgot" a data analyst's job when she said "Data Analyst" to someone else.
func test_the_same_fact_in_other_words_keeps_who_heard_it() -> void:
	var regular := {}
	Memories.learn_fact(regular, "job", "data analyst", 38, ["owner"])
	assert_bool(Memories.learn_fact(regular, "job", "Data Analyst", 47, ["sung-min"])).is_true()
	assert_array(regular["facts"]["job"]["known_by"]).is_equal(["owner", "sung-min"])
	assert_str(str(regular["facts"]["job"]["text"])).is_equal("Data Analyst")  # (the new words)
	assert_int(int(regular["facts"]["job"]["reworded"])).is_equal(47)
	# By the words: the same, or one's all in the other; a plural's the same.
	assert_bool(Memories.same_fact_words("Busan", "Busan (hometown)")).is_true()
	assert_bool(Memories.same_fact_words("part-time delivery worker", "part-time delivery worker, university student")).is_true()
	assert_bool(Memories.same_fact_words("passing exam", "Passing exams")).is_true()
	assert_bool(Memories.same_fact_words("Busan", "Itaewon")).is_false()
	# ...but never turned round.
	assert_bool(Memories.same_fact_words("married", "not married")).is_false()
	assert_bool(Memories.same_fact_words("an opera singer", "a former opera singer")).is_false()
	# By meaning: at the model's line or over (the game works the closeness out), not turned round.
	var line := Memories.fact_meaning("embeddinggemma:latest")
	assert_float(line).is_equal(Memories.FACT_SAME_BY_MODEL["embeddinggemma"])
	assert_bool(Memories.same_fact_by_meaning("part-time delivery worker", "delivery guy", line + 0.03, "embeddinggemma")).is_true()
	assert_bool(Memories.same_fact_by_meaning("passing exams", "getting over the breakup", line - 0.1, "embeddinggemma")).is_false()
	assert_bool(Memories.same_fact_by_meaning("She's a Seoul girl", "She's not a Seoul girl", line + 0.1, "embeddinggemma")).is_false()
	assert_bool(Memories.same_fact_by_meaning("a", "b", 0.99, "nomic-embed-text")).is_false()  # (no line measured: the words alone)
	Memories.learn_fact(regular, "hope", "passing exams", 2, ["owner"])
	Memories.learn_fact(regular, "hope", "getting through exams", 4, ["chang-seok"], true)  # (the game found it the same)
	assert_array(regular["facts"]["hope"]["known_by"]).is_equal(["owner", "chang-seok"])
	# A different fact still replaces it, known by who heard it.
	Memories.learn_fact(regular, "hope", "getting over the breakup", 5, ["chang-seok"])
	assert_array(regular["facts"]["hope"]["known_by"]).is_equal(["chang-seok"])
	assert_bool(regular["facts"]["hope"].has("reworded")).is_false()

## 3 Dec, the user's choice: three "other" facts kept, as each new one pushed the last out ("has a
## faint scruff of stubble" gone for "a karaoke fan").
func test_three_other_facts_are_kept_each_known_by_who_heard_it() -> void:
	var regular := {}
	Memories.learn_fact(regular, "other", "has a faint scruff of stubble", 1, ["owner"])
	Memories.learn_fact(regular, "other", "a karaoke fan", 2, ["da-eun"])
	Memories.learn_fact(regular, "other", "collects old records", 3, ["owner"])
	assert_str(str(Memories.facts_known_by(regular)["other"])).is_equal("collects old records; a karaoke fan; has a faint scruff of stubble")
	assert_str(str(Memories.facts_known_by(regular, "owner")["other"])).is_equal("collects old records; has a faint scruff of stubble")
	assert_str(str(Memories.facts_known_by(regular, "da-eun")["other"])).is_equal("a karaoke fan")
	# A fourth: the oldest goes.
	Memories.learn_fact(regular, "other", "grows chillies on the roof", 4, ["owner"])
	assert_str(str(Memories.facts_known_by(regular)["other"])).is_equal("grows chillies on the roof; collects old records; a karaoke fan")
	# One of them again: back as the newest, not kept twice, everyone who'd heard it kept.
	Memories.learn_fact(regular, "other", "A karaoke fan", 5, ["owner"])
	assert_str(str(Memories.facts_known_by(regular)["other"])).is_equal("A karaoke fan; grows chillies on the roof; collects old records")
	assert_array(regular["facts"]["other"]["known_by"]).contains_exactly_in_any_order(["owner", "da-eun"])
	# Every other kind is still one.
	Memories.learn_fact(regular, "job", "nurse", 1, ["owner"])
	Memories.learn_fact(regular, "job", "barista", 2, ["owner"])
	assert_str(str(Memories.facts_known_by(regular)["job"])).is_equal("barista")

func test_a_line_that_contradicts_their_family_is_sent_back() -> void:
	assert_str(Memories.family_state("lost his wife three years ago; a son in Busan")).is_equal("widowed")
	assert_str(Memories.family_state("divorced, sees the kids at weekends")).is_equal("divorced")
	assert_str(Memories.family_state("never married")).is_equal("single")
	assert_str(Memories.family_state("married, two daughters")).is_equal("married")
	assert_str(Memories.family_state("her mum wants her to quit")).is_empty()
	assert_str(Memories.kids_state("lost his wife; a son in Busan")).is_equal("some")
	assert_str(Memories.kids_state("married, no kids")).is_equal("none")
	# 15 Nov: a widower's "my wife's nagging".
	var widower := "lost his wife three years ago"
	var problem := Memories.contradiction("My wife's nagging me to quit drinking again.", "Oh Sang-chul", widower)
	assert_str(problem).contains("Oh Sang-chul is widowed").contains(widower)
	assert_str(Text.problem_kind(problem)).is_equal("contradicts what they've said")
	assert_str(Memories.contradiction("My wife used to make this every winter.", "Oh Sang-chul", widower)).is_empty()  # (remembering her)
	assert_str(Memories.contradiction("I miss my wife on nights like this.", "Oh Sang-chul", widower)).is_empty()
	assert_str(Memories.contradiction("My wife says hello.", "Kim", "married, two daughters")).is_empty()
	assert_str(Memories.contradiction("I'm single, you know.", "Kim", "married, two daughters")).contains("is married")
	assert_str(Memories.contradiction("My son never calls.", "Lee", "married, no kids")).contains("has no children")
	assert_str(Memories.contradiction("I don't have kids, thank god.", "Lee", "married, two daughters")).contains("has children")
	assert_str(Memories.contradiction("My wife's nagging me.", "Someone new", "")).is_empty()  # (nothing known)


func test_threads_for_next_time() -> void:
	var regular := {}
	assert_dict(Memories.open_thread(regular)).is_empty()
	Memories.add_thread(regular, "a job interview on Monday", 4)
	var thread := Memories.open_thread(regular)
	assert_str(str(thread["text"])).is_equal("a job interview on Monday")
	assert_str(Memories.thread_note(thread, 7)).contains("3 nights ago").contains("a job interview on Monday").contains("asks how it went")
	assert_str(Memories.thread_note(thread, 5)).contains("last night")
	Memories.close_thread(thread, "got the job", 7)
	assert_dict(Memories.open_thread(regular)).is_empty()
	assert_str(str(regular["threads"][0]["outcome"])).is_equal("got the job")
	# Too long ago, or asked about twice with no answer: dropped.
	Memories.add_thread(regular, "moving house", 8)
	Memories.add_thread(regular, "a first date", 9)
	regular["threads"][2]["asked"] = Memories.THREAD_ASKS
	assert_int(Memories.drop_stale(regular, 12)).is_equal(1)
	assert_str(str(Memories.open_thread(regular)["text"])).is_equal("moving house")
	assert_int(Memories.drop_stale(regular, 8 + Memories.THREAD_STALE + 1)).is_equal(1)
	for i in 6:
		Memories.add_thread(regular, "a trip, number %d" % i, 40 + i)
	assert_int(regular["threads"].size()).is_equal(Memories.THREADS_KEPT)


func test_the_after_visit_memory_keeps_threads_only_if_said() -> void:
	var said := "my interview's on monday, wish me luck. the exam went fine in the end."
	var data := {"owner_remembers": "Nervous about Monday.", "they_remember": "Kind owner.", "night": "enjoyed it", "towards_owner": "warmer",
		"coming_up": "a job interview on Monday", "followed_up": "the exam went fine", "pet": "a dog called Bori"}
	assert_str(Memories.validate_memory(data, said)).is_empty()
	assert_str(str(data["coming_up"])).is_equal("a job interview on Monday")
	assert_str(str(data["followed_up"])).is_equal("the exam went fine")
	assert_str(str(data["pet"])).is_empty()  # (no dog was mentioned)


func test_impressions_the_show_and_the_tents_cat_are_not_facts() -> void:
	# 19 Nov: "seems friendly", "getting through the rest of the night", "a call from PD", the tent's cat as her pet.
	var said := "he's been chatting, seems friendly. i got a call from pd. kkamjang-i is so cute. my dog bori waits up for me. just getting through the rest of the night."
	var data := {"owner_remembers": "A nice one.", "they_remember": "Kind owner.", "night": "enjoyed it", "towards_owner": "the same",
		"other": "he's been chatting, seems friendly", "worry": "a call from PD", "pet": "Kkamjang-i, the cat", "hope": "getting through the rest of the night",
		"home": "a dog called Bori waits up for him"}
	assert_str(Memories.validate_memory(data, said, ["pd", "kkamjang-i"])).is_empty()
	for key in ["other", "worry", "pet", "hope"]:
		assert_str(str(data[key])).override_failure_message("%s kept: %s" % [key, data[key]]).is_empty()
	assert_str(str(data["home"])).is_not_empty()  # (a real one stays)
	assert_bool(Memories.is_not_a_fact("a part-time English tutor")).is_false()


func test_how_it_went_has_to_say_something_new() -> void:
	assert_bool(Memories.says_how_it_went("exam looming", "Exam looming")).is_false()  # (19 Nov: just the thing again)
	assert_bool(Memories.says_how_it_went("the exam went fine", "an exam on Friday")).is_true()


func test_two_regulars_closing_memory_is_checked() -> void:
	var first_said := "i've just started at the bakery on the corner. my sister's wedding is next month."
	var second_said := "seems quiet tonight, eh. i walk my dog bori every morning."
	var data := {"first_remembers": "Second's dog sounds lovely.", "second_remembers": "First just started at a bakery.",
		"first_fact_kind": "job", "first_fact": "works at the bakery on the corner", "second_fact_kind": "pet", "second_fact": "a dog called Bori",
		"first_coming_up": "her sister's wedding next month", "second_coming_up": "a trip to Jeju"}
	assert_str(Memories.validate_pair_memory(data, first_said, second_said)).is_empty()
	assert_str(str(data["first_fact"])).is_equal("works at the bakery on the corner")
	assert_str(str(data["second_fact"])).is_equal("a dog called Bori")
	assert_str(str(data["first_coming_up"])).is_equal("her sister's wedding next month")
	assert_str(str(data["second_coming_up"])).is_empty()  # (Jeju was never said)
	var bad := {"first_remembers": "x", "second_remembers": "y", "first_fact_kind": "star sign", "first_fact": "works at the bakery", "second_fact_kind": "other", "second_fact": "seems quiet tonight"}
	assert_str(Memories.validate_pair_memory(bad, first_said, second_said)).is_empty()
	assert_str(str(bad["first_fact"])).is_empty()  # (no such kind)
	assert_str(str(bad["second_fact"])).is_empty()  # (an impression of tonight)
	assert_str(Memories.validate_pair_memory({"first_remembers": "x"}, "", "")).is_not_empty()
	# A thread another regular heard about isn't the owner's to ask.
	var regular := {}
	Memories.add_thread(regular, "her sister's wedding", 3, ["da-eun"])
	assert_dict(Memories.open_thread(regular)).is_empty()
	assert_str(str(Memories.open_thread(regular, "da-eun")["text"])).is_equal("her sister's wedding")


func test_only_something_coming_up_is_a_thread() -> void:
	for kept in ["a job interview on Monday", "her sister's wedding next month", "moving house", "a dentist appointment on Friday", "exam tomorrow", "a week off"]:
		assert_bool(Memories.is_a_thread(kept)).override_failure_message(kept).is_true()
	# 3 Dec: real ones the words turned down in a real-AI batch.
	for kept in ["Visiting his family's farm in Jeju", "TV show appearance"]:
		assert_bool(Memories.is_a_thread(kept)).override_failure_message(kept).is_true()
	# 19 Nov: what the AI offered that isn't (and 3 Dec, two kept from the logs, already past).
	for dropped in ["friend's stories to share", "heading home to think about her troubles", "daughter's exams are over", "still looking for a new job", "research project", "",
			"retirement party was cancelled", "Oh Hyun-jin had a job interview this morning"]:
		assert_bool(Memories.is_a_thread(dropped)).override_failure_message(dropped).is_false()
	var regular := {}
	Memories.add_thread(regular, "research project", 3)
	assert_bool(regular.has("threads")).is_false()
