extends GdUnitTestSuite
## Tests for scripts/rules/korean_sounds.gd (the AI voices): Korean words read from their
## spelling into sounds an American voice says, which words in a line are Korean (the ones the
## game knows, and the names it's told), and the line in pieces for the voice.

const KoreanSounds = preload("res://scripts/rules/korean_sounds.gd")


## A word's syllables: onset, vowel and ending, longest spellings first; "ng" before a vowel ends
## its syllable; a word that doesn't read as Korean has none.
func test_syllables_from_the_spelling() -> void:
	assert_array(KoreanSounds.syllables("tteokbokki")).is_equal([["tt", "eo", "k"], ["b", "o", ""], ["kk", "i", ""]])  # (bo-kki: a tense k starting the last, as 볶이 is said)
	assert_array(KoreanSounds.syllables("kimchi")).is_equal([["k", "i", "m"], ["ch", "i", ""]])
	assert_array(KoreanSounds.syllables("odeng")).is_equal([["", "o", ""], ["d", "e", "ng"]])
	assert_array(KoreanSounds.syllables("golbaengi")).is_equal([["g", "o", "l"], ["b", "ae", "ng"], ["", "i", ""]])  # (골뱅이)
	assert_array(KoreanSounds.syllables("street")).is_empty()
	assert_array(KoreanSounds.syllables("")).is_empty()


## The sounds: American vowels near the Korean ("eo" the u in "sun", "ae" the e in "bed"), tense
## consonants plain, the stress on the first syllable, a nasal before n and m, an American r to
## start, and the looser spellings from OVERRIDES.
func test_a_words_sounds() -> void:
	assert_str(KoreanSounds.sounds("jjigae")).is_equal("dʒˈiːɡɛ")
	assert_str(KoreanSounds.sounds("tteokbokki")).is_equal("tˈʌkboʊkiː")
	assert_str(KoreanSounds.sounds("Seo-yeon")).is_equal("sˈʌjʌn")
	assert_str(KoreanSounds.sounds("Jeong-hee")).is_equal("dʒˈʌŋhiː")
	assert_str(KoreanSounds.sounds("maknae")).is_equal("mˈɑːŋnɛ")  # (막내: k before n, ng)
	assert_str(KoreanSounds.sounds("ramyeon")).is_equal("ɹˈɑːmjʌn")
	assert_str(KoreanSounds.sounds("saranghae")).is_equal("sˈɑːɾɑːŋhɛ")  # (an r between vowels, a flap)
	assert_str(KoreanSounds.sounds("sunbae")).is_equal(KoreanSounds.OVERRIDES["sunbae"])
	assert_str(KoreanSounds.sounds("Park")).is_equal("")


## The words the game knows: the glossary's, the terms of address', the dishes' (each part of a
## hyphenated name too), but not the English ones.
func test_the_words_the_game_knows() -> void:
	var known := KoreanSounds.words()
	for word in ["anju", "aigoo", "ajumma", "eonni", "tteokbokki", "kimchi", "jjigae", "pajeon", "soju", "gochujang"]:
		assert_bool(known.has(word)).override_failure_message(word + " should be known").is_true()
	for word in ["one-shot", "cheese", "beer", "fighting"]:
		assert_bool(known.has(word)).override_failure_message(word + " is English").is_false()


## A line in pieces: the English left as it is, the Korean words as their sounds (a possessive's
## s kept), names' given names Korean (the family name left to the English voice), and a
## hyphenated word with a known part ("Jeong-hee-ne").
func test_a_line_in_pieces() -> void:
	var known := KoreanSounds.words()
	var pieces := KoreanSounds.pieces("Welcome to Jeong-hee-ne Pocha. Anju's on the board, and the kimchi jjigae's fresh.", known, ["Lee Jeong-hee"])
	assert_array(pieces).is_equal([["en", "Welcome to "], ["ko", "dʒˈʌŋhiːnɛ"], ["en", " "], ["ko", "pˈoʊtʃɑː"], ["en", ". "], ["ko", "ˈɑːndʒuːz"],
		["en", " on the board, and the "], ["ko", "kˈiːmtʃiː"], ["en", " "], ["ko", "dʒˈiːɡɛz"], ["en", " fresh."]])
	# Without the name, "Jeong-hee" is nobody the game knows: left to the English voice.
	assert_array(KoreanSounds.pieces("Jeong-hee! You came back.", known)).is_equal([["en", "Jeong-hee! You came back."]])
	assert_array(KoreanSounds.pieces("Jeong-hee! You came back.", known, ["Lee Jeong-hee"])).is_equal([["ko", "dʒˈʌŋhiː"], ["en", "! You came back."]])
	# The family name stays English; plain English stays whole.
	assert_array(KoreanSounds.pieces("Ms Lee is here.", known, ["Lee Jeong-hee"])).is_equal([["en", "Ms Lee is here."]])
	assert_array(KoreanSounds.pieces("Another bottle, please.", known)).is_equal([["en", "Another bottle, please."]])
