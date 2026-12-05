---
name: new-bar-part
description: How to add a new feature to KTBT's tent scene as a part of its own in scripts/bar/ (a RefCounted holding night, wired into visit.gd by a _wire_<part>() function, with its own test on a made-up night), instead of growing scripts/visit.gd. Use whenever new behaviour for the night in the tent is about to be written.
---

# A new part of the tent

`scripts/visit.gd` is ~7,800 lines and was split twice after growing back; `test_code.gd` fails past 8,200. **A new feature never goes in it:** it goes in a part of its own, and visit.gd only wires it in. Examples to copy: `scripts/bar/piggyback.gd` (small, with doings handed over), `bar/caption_words.gd` (an AI call), `bar/three_am.gd` and `bar/next_episode.gd` (bigger).

## 1. The part: `scripts/bar/<part>.gd`

```gdscript
extends RefCounted
## What it is, in a few plain lines: what happens, when, what it's counted as, where it shows.

const Night = preload("res://scripts/bar/night.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
# (preload the rules it uses; never a const named like a global class_name:
#  Ambience, Music, Bubble, Caption, LoadingScreen are used directly)

var night: Night
var narrate: Callable  # (text): said in the tent's transcript
var event: Callable  # (kind, facts, node): tonight's event (captions, the story)


func _init(the_night: Night) -> void:
	night = the_night
```

- **Tonight's shared state** is `night` (`bar/night.gd`: `night.stats`, `night.ai`, `night.events`, `night.is_open`, `night.owner`...). If the part needs a new piece of shared state, it goes in `night.gd`, not in visit.gd.
- **The scene's doings** (narrate, event, scaled, content, the people view...) come in as `Callable` vars, set by visit.gd; the part never reaches into the scene.
- **Pure rules** (who, when, how likely, the words) go in `scripts/rules/` as static functions with no scene, so they're tested on their own (as `rules/drinking.gd` for the piggyback).
- Warnings are errors: no local or parameter shadowing a member or a global (`log`, `owner`, `crew`...), unused ones prefixed `_`, `@warning_ignore("integer_division")` where `/` between whole numbers is meant, no ternary with two types.
- Counted in `night.stats` (`bar/night_stats.gd`), noted with `DebugLog.say("Kind", "...")`.

## 2. Wiring it in: visit.gd, three small places

```gdscript
const MyPart = preload("res://scripts/bar/my_part.gd")             # with the other preloads
var _my_part := MyPart.new(_night)  # what it is (scripts/bar/my_part.gd)   # with the other parts

## The <part> (bar/my_part.gd) handed the scene's doings.
func _wire_my_part() -> void:
	_my_part.narrate = _narrate
	_my_part.event = _event
```

Call `_wire_my_part()` beside the other `_wire_*()` calls (grep `_wire_piggyback()`), then call the part from the one place in visit.gd where it happens (grep the section headers `# ---` and read only that section; never read visit.gd whole).

## 3. Its test: `tests/test_<part>.gd`

- **Rules and the part on a made-up night** (fast, no scene): `var night := Night.new()`, set what it needs, call the part, assert on `night.stats` and what it handed back. An AI part uses a fake Ollama (`tests/support/fake_ollama.gd`; see `tests/test_caption_words.gd`: `AiSettings.override = {"backend": "ollama"}`, the Hook on in `before_test`, off in `after_test`).
- **One scene test** only if it has to be seen happening: extend `tests/support/bar_test.gd`, copy test_visit's `_setup()` (`Hooks.run_clock = false`, a seed of its own) and its own TEST_SAVES/STATS/TRANSCRIPTS consts; no asserts on timing or on which exact line got something.

## 4. Then

- `tools\import.bat` so the new scripts get their `.gd.uid` files.
- Run its tests (`python tools/run_tests.py tests/test_<part>.gd`), then finish with the `finish-feature` skill (stats, log, Hangul, DEVLOG, PLAN, TESTS, ARCHITECTURE rows for the part and its test).
