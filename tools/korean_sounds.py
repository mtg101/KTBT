"""Korean words in an English line, said the way an American who knows them would (voices stage 2).

Kokoro reads a line through espeak's English guesses, which make "jjigae" "jay-jiggy". So the Korean
words are given as sounds (IPA, in espeak's American set, which Kokoro's voices were trained on)
and only the English goes to espeak. Which words: the glossary's and the terms of address' spellings (scripts/rules/glossary.gd, address.gd),
the dishes' names (scripts/rules/menu.gd, catalogue.gd), and names, hyphenated words whose every part reads as a Korean syllable ("Jeong-hee", "Min-jae").
How they sound: from the spelling, as the Revised Romanization the AI writes is spelt as it's said;
OVERRIDES for the looser spellings that don't follow it.

    python tools/korean_sounds.py            # every glossary spelling and its sounds, to check
    python tools/korean_sounds.py "a line"   # how a line splits
"""

import os
import re
import sys

ONSETS = {"ssh": "ʃ", "kk": "k", "tt": "t", "pp": "p", "ss": "s", "jj": "dʒ", "zz": "dʒ", "ch": "tʃ", "sh": "ʃ",
          "g": "ɡ", "k": "k", "n": "n", "d": "d", "t": "t", "r": "ɾ", "l": "l", "m": "m", "b": "b", "p": "p",
          "s": "s", "j": "dʒ", "h": "h", "": ""}
VOWELS = {"yeo": "jʌ", "yae": "jɛ", "wae": "wɛ", "ya": "jɑː", "ye": "jɛ", "yo": "joʊ", "yu": "juː", "wa": "wɑː",
          "we": "wɛ", "wo": "wʌ", "wi": "wiː", "eo": "ʌ", "eu": "ʊ", "ae": "ɛ", "oe": "wɛ", "ui": "iː",
          "ee": "iː", "oo": "uː", "ai": "aɪ", "a": "ɑː", "e": "ɛ", "i": "iː", "o": "oʊ", "u": "uː"}
CODAS = {"ng": "ŋ", "k": "k", "n": "n", "t": "t", "l": "l", "m": "m", "p": "p", "": "",
         "b": "p", "d": "t", "g": "k"}  # (b, d, g: spelt by the Korean letter, 합니다 "habnida", said p, t, k)

# Looser spellings, said as Koreans say them (the sounds checked by ear).
OVERRIDES = {
    "sunbae": "sˈʌnbɛ", "hoobae": "hˈuːbɛ", "gunbae": "ɡˈʌnbɛ", "kunbae": "kˈʌnbɛ",
    "sunbaenim": "sˈʌnbɛniːm", "ajusshi": "ˈɑːdʒuːʃiː", "ajussi": "ˈɑːdʒuːʃiː", "ahjussi": "ˈɑːdʒuːʃiː",
    "umma": "ˈʌmmɑː", "unni": "ˈʌnniː", "hyung": "hjˈʌŋ", "mweo": "mwˈʌ", "mwoh": "mwˈʌ", "aygo": "ˈaɪɡoʊ",
}
# Glossary words that are English said the Korean way: espeak says them as English.
ENGLISH = {"one-shot", "love shot", "loveshot", "fighting", "hwaiting", "service", "skinship", "cheese", "ing"}


def syllables(word):
    """The word's syllables as (onset, vowel, coda), or None if it doesn't read as Korean."""
    word = word.lower()
    best = {len(word): []}

    def parse(at):
        if at in best:
            return best[at]
        found = None
        for onset in sorted(ONSETS, key=len, reverse=True):
            if not word.startswith(onset, at):
                continue
            for vowel in sorted(VOWELS, key=len, reverse=True):
                v_at = at + len(onset)
                if not word.startswith(vowel, v_at):
                    continue
                c_at = v_at + len(vowel)
                # Shortest first (a consonant starts the next syllable if it can), but "ng" before a
                # vowel is one sound, ending the syllable (골뱅이 gol-baeng-i, 오징어 o-jing-eo).
                codas = sorted(CODAS, key=len)
                if word.startswith("ng", c_at) and c_at + 2 < len(word) and word[c_at + 2] in "aeiouwy":
                    codas = ["ng"] + codas
                for coda in codas:
                    if not word.startswith(coda, c_at):
                        continue
                    rest = parse(c_at + len(coda))
                    if rest is not None:
                        found = [(onset, vowel, coda)] + rest
                        break
                if found:
                    break
            if found:
                break
        best[at] = found
        return found

    return parse(0) if word else None


def sounds(word, stress="first"):
    """A Korean word's sounds (IPA), stress on the first syllable; None if it doesn't read as Korean.
    stress (to try by ear): "first", "even" (every syllable a light stress, as Korean's said evenly), "none"."""
    key = word.lower()
    if key in OVERRIDES:
        said = OVERRIDES[key]
        return said if stress == "first" else _restress(said, stress)
    parts = []
    for part in key.split("-"):
        found = syllables(part)
        if not found:
            return None
        said = []
        for i, (onset, vowel, coda) in enumerate(found):
            o = ONSETS[onset]
            if onset == "r" and i == 0:
                o = "ɹ" if parts == [] else "ɾ"  # (an American r to start a word: "ramyeon")
            elif onset == "r" and found[i - 1][2] == "l":
                o = "l"
            c = CODAS[coda]
            if c in ("k", "t", "p") and i + 1 < len(found) and found[i + 1][0] in ("n", "m"):
                c = {"k": "ŋ", "t": "n", "p": "m"}[c]  # (nasalised before n and m)
            mark = {"first": "ˈ" if i == 0 and not parts else "", "even": "ˌ", "none": ""}[stress]
            said.append(o + mark + VOWELS[vowel] + c)
        parts.append("".join(said))
    return "".join(parts)  # (the stress mark before the first vowel, where espeak puts it)


def _restress(said, stress):
    """An override's sounds with its stress changed: "none" takes the marks out; "even" puts a light
    one before each vowel (a run of vowel letters)."""
    bare = said.replace("ˈ", "").replace("ˌ", "")
    if stress == "none":
        return bare
    return re.sub(r"([aeiouɑɛɪʊʌɔæə][ːɪʊ]?)", r"ˌ\1", bare)


def korean_words(project):
    """Every Korean word the game knows (lower case): the glossary's and address.gd's spellings (each word of a
    phrase too) and the dishes' names (each part of a hyphenated one too: "jjigae" alone), but
    the English ones. Not the dishes' aliases: they're English as often as not ("omelette")."""
    words = set()

    def add(spelling):
        spelling = spelling.lower()
        if spelling in ENGLISH:
            return
        for part in [spelling] + re.split(r"[ -]", spelling):
            if part and part not in ENGLISH and sounds(part) is not None:
                words.add(part)

    rules = os.path.join(project, "scripts", "rules")
    text = "".join(open(os.path.join(rules, name), encoding="utf-8").read() for name in ("glossary.gd", "address.gd"))
    for spellings in re.findall(r'"spellings":\s*\[([^\]]*)\]', text):
        for spelling in re.findall(r'"([^"]+)"', spellings):
            add(spelling)
    for menu in ("menu.gd", "catalogue.gd"):
        text = open(os.path.join(rules, menu), encoding="utf-8").read()
        for name in re.findall(r'"hangul": "[^"]*", "name": "([^"]+)"', text):
            add(name)
    return words


WORD = re.compile(r"[A-Za-z]+(?:-[A-Za-z]+)*(?:'s)?")


def split_line(text, korean):
    """The line as pieces: ("en", text) for espeak, ("ko", sounds) for the Korean words."""
    pieces, at = [], 0
    for match in WORD.finditer(text):
        word = match.group(0)
        possessive = word.endswith("'s")
        bare = word[:-2] if possessive else word
        said = None
        if bare.lower() in korean or bare.lower() in OVERRIDES:
            said = sounds(bare)
        elif "-" in bare and bare.lower() not in ENGLISH:
            said = sounds(bare)  # (a name: every part a Korean syllable)
        if said is None:
            continue
        if possessive:
            said += "s" if said[-1] in "ktp" else "z"
        if match.start() > at:
            pieces.append(("en", text[at:match.start()]))
        pieces.append(("ko", said))
        at = match.end()
    if at < len(text):
        pieces.append(("en", text[at:]))
    return pieces


def line_sounds(text, korean, phonemize):
    """The whole line's sounds for Kokoro: espeak's for the English, ours for the Korean."""
    out = []
    for kind, piece in split_line(text, korean):
        if kind == "ko":
            out.append(piece)
        elif piece.strip():
            out.append(phonemize(piece).strip())
    return " ".join(p for p in out if p)


if __name__ == "__main__":
    here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    sys.stdout.reconfigure(encoding="utf-8")
    words = korean_words(here)
    if len(sys.argv) > 1:
        for piece in split_line(" ".join(sys.argv[1:]), words):
            print(piece)
    else:
        for word in sorted(words):
            print("%-16s %s" % (word, sounds(word)))
