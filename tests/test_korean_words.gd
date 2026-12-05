extends GdUnitTestSuite
## Tests for scripts/rules/korean_words.gd (the AI voices): the Korean words in a line put in Hangul for
## the voice model, which speaks Korean as well as English: the words the game knows, the names of the
## people here, and the line as the voice is given it.

const KoreanWords = preload("res://scripts/rules/korean_words.gd")


## The words the game knows, in Hangul: the glossary's (a spelling that's another word or ending said
## as written, not as its entry: joesonghamnida isn't 미안해), the dishes' (each part of a hyphenated
## name too, when its syllables match), the brackets of a note left out; the English ones not.
func test_the_words_the_game_knows() -> void:
	var known := KoreanWords.words()
	var expected := {"kimchi": "김치", "tteokbokki": "떡볶이", "kimchi jjigae": "김치찌개", "jjigae": "찌개", "gyeran mari": "계란말이",
		"gamsahamnida": "감사합니다", "gamsahabnida": "감사합니다", "gamsahaeyo": "감사해요", "joesonghamnida": "죄송합니다",
		"joesonghabnida": "죄송합니다", "mianhae": "미안해", "annyeong": "안녕", "annyeonghaseyo": "안녕하세요", "jjajangmyeon": "짜장면",
		"jeonha": "전하", "ajumma": "아줌마", "soju": "소주", "sundae": "순대", "ramen": "라면", "corn cheese": "콘치즈"}
	for word in expected:
		assert_str(str(known.get(word, ""))).override_failure_message("%s should be %s, is %s" % [word, expected[word], known.get(word, "nothing")]).is_equal(expected[word])
	for word in ["beer", "cheese", "one shot", "fighting", "the", "corn"]:
		assert_bool(known.has(word)).override_failure_message(word + " is English").is_false()


## The people here: the whole name, the given name, the family name, and the given name with -ne
## (hers), from their Hangul; a name whose syllables don't match is only known whole.
func test_the_names_of_the_people_here() -> void:
	var known := KoreanWords.with_names({}, [["Kim Ji-ho", "김지호"], ["Lee Jeong-hee", "이정희"], ["Namgung Min", "남궁민"]])
	assert_str(str(known.get("kim ji ho", ""))).is_equal("김지호")
	assert_str(str(known.get("ji ho", ""))).is_equal("지호")
	assert_str(str(known.get("kim", ""))).is_equal("김")
	assert_str(str(known.get("jeong hee ne", ""))).is_equal("정희네")
	assert_str(str(known.get("namgung", ""))).is_equal("남궁")
	assert_str(str(known.get("min", ""))).is_equal("민")
	assert_int(KoreanWords.syllable_count("tteokbokki")).is_equal(3)
	assert_int(KoreanWords.syllable_count("Jeong-hee")).is_equal(2)


## A line for the voice: the Korean words in Hangul, the longest run first, a possessive's 's left
## after it, the English as written.
func test_a_line_for_the_voice() -> void:
	var known := KoreanWords.with_names(KoreanWords.words(), [["Lee Jeong-hee", "이정희"]])
	assert_str(KoreanWords.for_voice("Gamsahabnida, that was delicious.", known)).is_equal("감사합니다, that was delicious.")
	assert_str(KoreanWords.for_voice("Welcome to Jeong-hee-ne Pocha. Anju's on the board, and the kimchi jjigae's fresh.", known)) \
		.is_equal("Welcome to 정희네 포차. 안주's on the board, and the 김치찌개's fresh.")
	assert_str(KoreanWords.for_voice("Ye, Jeonha! Your soju, as you command.", known)).is_equal("Ye, 전하! Your 소주, as you command.")
	assert_str(KoreanWords.for_voice("Ms Lee, another beer?", known)).is_equal("Ms 이, another beer?")
	assert_str(KoreanWords.for_voice("Another bottle, please.", known)).is_equal("Another bottle, please.")
