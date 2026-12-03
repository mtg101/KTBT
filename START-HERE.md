# KTBT: Start here

The short version, for Claude Code picking the project up (it gets this through CLAUDE.md). Read this and PLAN.md's **Next stages**; open anything else only for the part you're touching. It's kept short on purpose: add a gotcha when one bites, and nothing else.

## What it is

A Korean tent bar (pojangmacha) at night, as a reality show: the night runs itself (Godot 4.7.2, GDScript; customers, owner and talk from a local LLM through Ollama, or the canned AI offline), and the player is the show's PD (camera, plant cards, write-ins, pins, the edit). Pixel art drawn in code (`tools/art/*.py`) or from an image model, lit by a shader. See CONCEPT.md only if you need the design.

## Where things are

- `scripts/visit.gd`: the tent scene, ~7,300 lines. **Never read it whole**: grep its `# ---` section headers (The owner, The night, The edit, Let the crew run it, Tasks, Customers chatting, The cat, The PD's camera, The PD's plant cards, Building the screen, Regulars…) and read the section.
- `scripts/rules/`: pure rules and checks, no scene (talk, captions, cat_rules, hangul meanings, glossary, menu, ratings, ladder…). `scripts/ai/`: the AI (prompts, `canned_ai.gd`). `scripts/bar/`: parts of the tent (camera, pd_desk, night_stats, night_events, kitchen, street…). `scripts/ui/`: drawn things (people_art, pixel_light, transcript_view, crew_controls…). `scripts/save/`, `scripts/sound/` (every sound a recipe from the kit, `synth.gd`, listed in `sound_list.gd`; nobody listens: check a new one by its numbers, `tools/export_sounds.gd` headless into a folder, then `python tools/check_sounds.py <folder>`, and give it an EXPECT).
- `scripts/game.gd`: the autoload (`Game`): the open bar, saves, autoplay. `scripts/autoplay.gd`: batches and the crew. `scripts/debug_log.gd`: notes. `scripts/test_hooks.gd`: every test switch (`Hooks.*`).
- `tests/`: GdUnit4; scene tests extend `tests/support/bar_test.gd`. `tools/art/`: the art in Python (`people.py`, `tent.py`, `cat.py`, `light_preview.py` to look without Godot).
- **Logs:** Godot's in `%APPDATA%\Godot\app_userdata\KTBT\logs\godot.log`, ComfyUI's in `logs/comfyui_errors.log` (earlier starts' in `logs/comfyui/`), test results in `reports/report_N/results.xml`, each night's notes in `logs/debug/`, transcripts in `logs/transcripts/`.
- The full map of files is ARCHITECTURE.md's "The files, by job": look up the one row you need.

## Gotchas (each cost a crash or a round trip)

- **Warnings are errors** (project.godot): a local or parameter that shadows a member, a base class's method or a global (`log`, `crew`, GdUnit's `before`/`after`, `owner`), an unused variable or parameter (prefix `_`), a `/` between two whole numbers (`@warning_ignore("integer_division")` on the line before when a whole number's meant, as the Python's `//`), a ternary whose two sides are different types (`x if ok else null`: write the `if`), and a `const X = preload(...)` named like a global `class_name` (`Ambience`, `Music`, `Bubble`, `Caption`, `LoadingScreen`: use them directly).
- **A PD's card on someone (or a chat, or the owner)** goes through `bar/card_slots.gd` (`CardSlots.plant`, `steer`, `owner_plant`; `use_plant`/`use_steer` when a line's given it), never by setting `plant_moment` or `pd_topic` directly: that wipes out a card still to come.
- **A new night event kind** goes in `scripts/bar/night_events.gd` KINDS, or `_event()` asserts and the game stops.
- **Sounds are pre-rendered** (`sounds/*.wav`, read by `sound/sound_files.gd`): change a sound's recipe and re-run `tools/export_sounds.gd --game` headless (all 168 take under a minute; `--only` for some), then import (`tools\import.bat`) before the tests, or they hear the old one. `test_sound_files.gd` fails until you do. A new `.wav` needs its `.import` with `compress/mode=0` (the export writes it): Godot's default, QOA, isn't the recipe's samples.
- **Notes:** `DebugLog.say("Kind", "...")`, never `print` (console kinds: `debug_log.gd` CONSOLE).
- **Hovers** go through `Text.tip`; **Hangul on screen** needs its meaning in `rules/hangul.gd` MEANINGS (or the glossary). The check reads a run of Hangul only across spaces and digits: "까악… 까악…" is two runs of "까악", so keep punctuation out of the middle of a key.
- **Clicks:** stage containers that only hold things (rows, layers) are `MOUSE_FILTER_IGNORE`, or they swallow clicks on whoever's behind them.
- **Tests:** a test file's count and the total are checked against TESTS.md and the README (`test_code.gd`); every script must appear in ARCHITECTURE.md or the README, every test file in TESTS.md. TESTS.md's line must read "All N tests pass".
- **Timing in scene tests:** the night carries on while a test awaits; don't assert on which exact line got something.
- **`_regulars()` fills the bar's list in** (RegularsTonight.all): reading it while a saved bar opens, before its upgrades, made an older bar look as if it had its founding regulars. Read `Game.bar.get("regulars", [])` there.
- **gdUnit's `assert_array().contains()` on a big array** (a portrait's grid) takes seconds: `assert_bool(array.has(x))` instead.
- **Freeing a child you'll look for again this frame:** `remove_child` before `queue_free`.
- **The helper (`tools/autoplay_mcp.ps1`):** one parse error takes all its tools down until the desktop app restarts, so check it parses (PowerShell's own parser) before calling it done. In a string, `$name:` reads as a drive (`$env:`-style): write `$($name):`. `ConvertFrom-Json` in Windows PowerShell 5.1 hands a JSON list back as one item (and `@(...)` round it doesn't help): store it, then `@($parsed | ForEach-Object { $_ })`. Never name a variable after one of PowerShell's own (`$input`, `$args`, `$matches`, `$error`, `$host`...).
- **A new script's `.uid`:** Godot gives every script a `<name>.gd.uid` file when it imports the project, and they're committed (every test file has one). The tests' runner doesn't make it, so after adding a script, run Godot's `--headless --import` in the project (`tools\import.bat`) so its `.uid` is part of the change (1 Dec: `test_opening_hours.gd.uid` turned up a commit late).

## How to work

- **Definition of done** (ARCHITECTURE.md has it in full): tests; counted in `night_stats.gd` (in its section); logged; docs (DEVLOG entry with the test count; PLAN.md only ever what's left; TESTS.md; ARCHITECTURE/README if a file or feature is new); Korean explained on hover; nothing private or branded.
- **A quick fix** ("quick fix" in the ask): the fix, a regression test if it can break again, a line in DEVLOG. No docs sweep.
- **Keep it consistent:** before mocking up or building a screen or a control, find the nearest one like it and match how it works, its words and its look; say in the questions where it differs, and why. The PD's choices all work alike: a clock that runs down to the writers' and never waits, Enter (or clicking anything on it) steps in and stops the clock, a click only lights a choice, and Cut it (Enter) sends it (the edit suite, the 3am cut). The show's TV moments all look alike: letterboxed, a title card slammed in, one thing at a time, playing itself with Skip ▸ ("Previously on…", the next-episode teaser). (2 Dec: the 3am cut and the teaser were built their own way, and took three rounds to match.)
- **Read little:** grep first, read the lines around the hit. DEVLOG is long: search it, never read it whole.
- **Art changes:** edit `tools/art/*.py`, run it (it writes `art/`, the manifest and LICENSE-ASSETS), check with `tools/art/light_preview.py`; then import.
- **Autoplay batches:** fit the batch to what it's checking, and say in the ask what that is and which options were chosen. Short nights (`--hours=21-24`) unless the whole night is what's checked; carry on a bar (`--autoplay-bar`) unless making one is; as few nights as show it (a season's ending needs a season; a screen needs 2 or 3). Faces only when faces are the point (`--faces=off`); the canned AI (`--ai=canned`) when it's the game's own rules or screens, not the writing; `--quick-screens` unless the TV screens are what's checked; and always `--why="..."`, so the summary says what it was for. The phone helper's `start_autoplay` takes them all. (3 Dec: 10 full nights with faces to check the PD controls took 67 minutes.)
- **Mockups:** a screen to be built is drawn first, for the user to react to, straight into `docs/mockups/`: the page as plain HTML (in the game's colours, hover for the Korean) and a 1920 x 1080 picture of it. Once it's settled, PLAN points there and it's built from that.
- **Commits:** CLAUDE.md has the rules (only when the user says; docs first; nothing private in the message).
