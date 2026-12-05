---
name: finish-feature
description: KTBT's definition of done, as a checklist to run before saying a feature, change or fix is finished, or before suggesting a commit. Use whenever a piece of KTBT work (a new behaviour, event, screen, AI call, rule, sound or fix) is about to be called done.
---

# Finishing a KTBT feature

ARCHITECTURE.md's "Definition of done" is the source; this is it as a checklist, with the gotchas that have bitten. Go through every line; say in the reply which ones didn't apply. A **quick fix** ("quick fix" in the ask) needs only: the fix, a regression test if it can break again, a line in DEVLOG.

## The code

- [ ] **Where it lives:** nothing new grew `scripts/visit.gd` beyond wiring (a new part goes in `scripts/bar/`: the `new-bar-part` skill). visit.gd under 8,200 lines, any other script under 2,500 (`test_code.gd` fails past them).
- [ ] **New scripts have their `.uid`:** run `tools\import.bat` (Godot `--headless --import`) so `<name>.gd.uid` exists and is part of the change.
- [ ] **A new night event kind:** in `scripts/bar/night_events.gd` KINDS (or `_event()` asserts), `sound/cues.gd` EVENTS, a row in SOUND.md; a caption in `rules/captions.gd` if it's on TV (its FACES and `for_event` mapping), a happening in `rules/story.gd` for the night's story, a bump in `minute_ratings` BUMPS and `_minute_bump` if it moves the ratings.
- [ ] **A PD card on someone** went through `bar/card_slots.gd` (`CardSlots.plant`, `steer`, `owner_plant`), never by setting `plant_moment` or `pd_topic`.
- [ ] **A changed sound recipe:** re-exported (`tools/export_sounds.gd --game`, `--only` for some) and imported before the tests; a new sound has an EXPECT and is checked with `tools/check_sounds.py`.
- [ ] **An AI call:** checked by a validator, skipped offline (`night.ai.offline`) and behind a Hook that the tests' reset blocks turn off (`scripts/test_hooks.gd`); the canned AI (`ai/canned_ai.gd`) answers its purpose; the game's own words when it can't; whose words were used counted.

## Tests

- [ ] New behaviour has tests: rules in their own file or `tests/test_rules.gd`, scenes extending `tests/support/bar_test.gd`. A new scene suite copies test_visit's `_setup()` (`Hooks.run_clock = false`, a seed of its own) and has its own TEST_SAVES/STATS/TRANSCRIPTS.
- [ ] No asserts on timing or on which exact line got something (GitHub's machine is slower: the night carries on while a test awaits). Anything the test depends on is pinned with a Hook, not left to the seed.
- [ ] The full run passes: `python tools/run_tests.py` (in the background; about 90 s). Failures: `sed 's/\x1b\[[0-9;]*m//g' reports/shard_*/output.txt | grep -A6 " FAILED "`.

## Counted, logged, on screen

- [ ] **Stats:** anything that happens in a night is counted in `scripts/bar/night_stats.gd`, on the debug panel in its section (HIGHLIGHTS for the rare, then TONIGHT, PEOPLE, TALK, POCHA LIFE, FOOD AND THE MENU, REGULARS, THE STORY, TV CAPTIONS, AI, HOW IT RAN) and in the saved JSON.
- [ ] **Logged:** in the night's transcript (said and done, with the time) and noted with `DebugLog.say("Kind", "...")`, never `print`.
- [ ] **Korean on screen:** each Hangul run has its meaning in `rules/hangul.gd` MEANINGS (or the glossary); no punctuation inside a key. Hovers go through `Text.tip`.
- [ ] **Clicks:** containers that only hold things are `MOUSE_FILTER_IGNORE`.

## Docs (checked by `test_code.gd`)

- [ ] **DEVLOG.md:** an entry under today's date (top of the day), what and why, the user's words that asked for it, **with the new test count**.
- [ ] **PLAN.md:** only what's left. Take out anything built, even part of an item; never write "done", "(fixed", "built 5 Dec" and the like (the check fails). Anything left for later goes in; a question for the user goes in with a recommendation and a one-line reason.
- [ ] **TESTS.md:** the new tests in their file's row, each file's count, and the line "All N tests pass".
- [ ] **README.md:** the same total count.
- [ ] **ARCHITECTURE.md:** a row or mention for every new file (every script must appear here or in the README).
- [ ] CONCEPT.md if how the game works changed; LLM-TUNING.md if how the AI behaves did.
- [ ] **Safe to share:** no real people, brands or shows by name; no private names, paths, accounts or session links anywhere, commit messages included.

## Then

- Say it's done only after the full run passes; report the count.
- Commit and push only when the user says (CLAUDE.md's git rules).
