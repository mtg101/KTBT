# KTBT: Plan

What's left to build for [KTBT](CONCEPT.md). Only what's left goes here: when something's built, it moves to [DEVLOG.md](DEVLOG.md) (and how it works, to CONCEPT.md), and a part-built item keeps only what's still to do. AI quirks are in [LLM-TUNING.md](LLM-TUNING.md).

## Next stages

### Fixing what the 30 Nov run showed, stage by stage

From Claude's review of the Haneul Pocha batch (30 Nov, 46 of 64 nights, ~1,000 customers, 14,400 AI calls). Each stage has its baseline from that run, so the next batch can show whether it worked. One stage per chat.

- **Stage 3b: the faces after closing 4 minutes faster on this PC** (planned 1 Dec; one Claude Code job left: auto choosing the card on this PC). **Baseline** (1 Dec notes, Sarang Pocha nights 3-5, text encoder on the CPU, 8-bit): a picture with a new prompt about 24.5s (about 20s of it the encode), the same prompt again 2.2s, the first picture 29-30s (the model loading); a shoot of 2 regulars' casting photos and moods about 6½ minutes. **Target: under 3 minutes**, nothing more on the card. What's known:
  - **the moods' prompts are the same for everyone:** `PortraitRules.react_prompt(mood, glasses)` depends only on the mood and glasses, so there are 14 in the game, and the edit workflow's `CLIPTextEncode` takes only the text and the loader; but today each regular's moods are encoded again. Moods are about 14 of a shoot's 20 pictures
  - **the format isn't the cost** (the bench, `tools/bench_text_encoder.py`, TOOLCHAIN 6b; DEVLOG 1 Dec; its report in `logs/bench_text_encoder/2026-12-01_1507/`): every format switch (8-bit, bf16, fp32, none) with either file, 16 to 22s a new prompt, within the run-to-run spread, and the same faces. RAM went with the file (peak 13.1 GB 8-bit, 16.5 full), not the switch, even at fp32, so ComfyUI seems to keep the weights as the file stores them and convert as it computes; the earlier idea that the 8-bit switch made this CPU convert every layer on every encode, and so was the slow part, was wrong. **Decided (user, 1 Dec): the 8-bit file and `--fp8_e4m3fn-text-enc` stay** (`MEMORY_SWITCHES`); no format choice in the game
  - **`--cache-lru 50` keeps an encode for reuse** (A's encode after B: 3.7s, not 22s); the default cache and `--cache-classic` don't. **Decided (user, 1 Dec): turn it on.** The 14 mood prompts encoded once a night take about 2 minutes off a 2-regular shoot (about 4½ minutes, still over 3); what's left is mostly prompts that really are new (casting photos, each mood's first use)
  - **the switches are fixed when ComfyUI starts, the device chosen after** (`open()`: `_choose_device()` after `_start()`, from the GPU's free memory once Ollama's let go; `launch()` starts it early, while Ollama still has the GPU). So the device has to be planned before the start
  - **the CPU threads** (the bench's `--threads`; DEVLOG 1 Dec; reports in `logs/bench_text_encoder/2026-12-01_1548/` and `_1559/`): PyTorch uses 8 by default (the cores; 12 or 16 through `OMP_NUM_THREADS` are capped back to 8). A new prompt: 1 thread 44s, 2 28s, 4 22.3s, 8 21.6 to 23.1s; the same again 3.6s and RAM 13.1 GB at every count. 4 threads is as fast as 8 at half the CPU (the PC 34% busy, not 62 to 66%); memory, not maths, is the limit, so threads won't take the encode below about 22s. **Decided (user, 1 Dec): 4 threads** in the game's ComfyUI
  - **after Job B** (DEVLOG 1 Dec; Bae-deul Pocha nights 2-4, the text encoder on the CPU by auto): a shoot of 1 or 2 regulars' casting photos and 2 faces' moods takes 267 to 278s (about 4½ minutes, from about 6½), still over 3. Where it goes: ComfyUI's start and the model loading (about 40s), each new prompt's encode (about 21s a casting photo's; 23 to 27s each of the first face's 7 moods, about 2¾ minutes); the second face's moods reused (4.1s each, when the two faces' glasses match: the moods' prompts differ with glasses). ComfyUI's RAM 9.5 GB at the start of every shoot and 10.0 at the end (no climb from night to night), the GPU's lowest free 6.8 GB, the PC 29 GB free. Stutter in Netflix or Chrome not checked (the user's to watch)
  - **the card meets the target** (the trial, DEVLOG 1 Dec; Bae-deul Pocha nights 6-8, `text_encoder="card"`, now back to `auto`): both shoots under 3 minutes (10 pictures 130s, 20 pictures 174s, from 228 and 269 to 278 on the CPU); a new mood prompt about 12s, not 24; no stalls or errors. The card's nearly full while the faces are made (lowest free 1.2 GB, from 6.8 on the CPU) and ComfyUI's RAM peaks about 12.8 GB, from 10, as it swaps weights between card and RAM. The user watched Netflix through both shoots: no stutter. **Decided (user, 1 Dec): keep the card on this PC**
  - **Last job: auto chooses the card on this PC.** Today auto puts the text encoder on the CPU below `BOTH_ON_CARD_GB` (13.5) and this card's 12 GB; change the rule so a card like this one (12 GB total, about 10.8 free once Ollama's let go, as in the trial) gets the card, by lowering `BOTH_ON_CARD_GB` or a card-size rule, from what the trial showed it needs; the free-memory check after Ollama lets go stays and can still move it to the CPU, and smaller cards (8 GB) stay on the CPU. Logged (auto's reason, as now), counted (the Faces line's "(auto)"), tests (`test_portrait_maker.gd`: auto's choice at 8, 12 and 16 GB, and the free check moving it to the CPU), docs (DEVLOG, TESTS, ARCHITECTURE, TOOLCHAIN, README if the setting's described; Future ideas' faces bullets, which say the text encoder's on the CPU below 13.5). Checked: 2 autoplay nights on `auto`: the notes say the card, a shoot under 3 minutes, no stalls. Then Stage 3b comes out of PLAN (DEVLOG has its story)
- **Stage 3c: a night's own opening hours** (planned 1 Dec, for Claude Code; before Stage 4, so testing gets quicker). Today every night runs 6pm to 3am in real time, so an autoplay night to check the faces after closing takes the whole night. Each night gets its own hours instead, set by autoplay, by the bar, and by the PD for tonight:
  - **the hours as data, not constants:** `NightRules.OPEN_MINUTES` and `CLOSE_MINUTES` (18 * 60, 27 * 60) are used in about 20 places across 8 files (`visit.gd`, `bar/autopilot.gd` `GIVE_UP_AT`, `bar/minute_line.gd`, `rules/regulars.gd`, `sound/ambience.gd`, `ui/minute_graph.gd`, `ui/pixel_light.gd`); each reads tonight's hours. What hangs off 3am moves with closing: the last arrival 30 minutes before (today `LAST_ARRIVAL_MINUTES`, 2:30am), the last card dealt 90 minutes before (today 1:30am), the autopilot giving up at closing; and the prompts that say "the usual 3am" (`ai/prompts.gd`: the diary's and the closing-up reason) say tonight's closing time
  - **the arrivals stay on the clock:** `ARRIVALS_PER_HOUR` is by the hour, so a night that opens later skips the quiet evening and one that closes earlier loses the stragglers (realistic, and a real choice for the PD). Hours outside the table (5pm, 3am to 5am) get a trickle
  - **the limits:** opening 5pm to 9pm, closing midnight to 5am, and at least 4 hours a night
  - **closing early is against tonight's hours:** a night that closes at its own time isn't "closed early" (no reason, no 조기 마감 stamp); Close the bar before then still is (decided, user, 1 Dec)
  - **autoplay:** `--hours=21-24` (open-close, on the clock, 24 = midnight; checked against the limits, a bad one said in the log and the batch not started), for every night of the batch; the phone helper's start can pass it too (`tools/autoplay_mcp.ps1`). 9pm to midnight catches the rush, so the regulars come in and chat, and the faces after closing have someone to shoot, in about a third of the night
  - **the bar's usual hours:** set when the bar's created (6pm to 3am by default), saved with the bar; old saves get 6pm to 3am
  - **tonight's hours:** as the night opens, the PD's step-in can change tonight's (only before the usual opening time passes; once the bar's open, Close the bar is the way to end it early); while the crew's running it, the run's hours or the bar's
  - **on screen:** the top bar's hover card gives tonight's hours (time to closing already counts down to tonight's), and the step-in's hours control has its Korean (영업시간 opening hours) explained on hover
  - **done means:** tests (the hours' limits, closing early against tonight's, what moves with closing, old saves); tonight's hours, and whether they were the bar's usual, in the night's stats and the log; README, CONCEPT (Nights, Closing up early), ARCHITECTURE and TESTS up to date
- **Stage 4: fewer AI lines thrown away** (baseline: 6.7% rejected, 963 of 14,439; 39 given up on). The checks are working (a rejection costs a retry, about a second), so this is about the prompts; read LLM-TUNING.md's entries first, as some of these already have a prompt rule the model ignores:
  - said too often (214): mostly "you look like you've…" (41), "a long day" (24), "try to eat" (20); the prompt already warns once a phrase is in three lines (LLM-TUNING, "Saying the same thing all night"), so warn sooner, or list the model's known stock openers from the start of the night
  - food that wasn't ordered (148): mostly Soju (31) and Ramyeon (27); some are natural ("we should get soju"), so let a wish through and turn it into an extra order
  - Korean phrases (138): romanised grammar (jigeum, hamnida, juseyo, eotteon) still caught by the made-up-Korean check (LLM-TUNING, "Made-up Korean"); try a few bad examples in the rule
  - food already served (80): say what's on the table right beside the order in the prompt
  - the recap's teaser not one short question (8), the diary naming people who weren't there (7), a title too long (6)
- **Stage 5: an autoplay batch to check stages 1-4** (and the new logging: errors, the AI's failures, saves and freezes in the notes, HOW IT RAN in the stats) (overnight), compared against the baselines above (and Stage 3's: on 1 Dec 4 of 8 regulars' casting photos all scored over 0.30; the stats now give each one's best), before the balance stages
- **Stage 6: ratings that mean something:**
  - five of the bonuses fire almost every night (cards taken up, the peak minute, a full house, regulars back: 46 of 46; big moments 43), so 7-16% is mostly big moments and luck, and what the PD does barely moves it
  - every season was 대박, on the phone and on network TV alike: the bar for a hit rising with each channel, and the bonuses scaled by how well it went, not on or off
  - ratings go down too: it's cosy and you can't 'die', but it's not all upward; higher levels are harder (easy to go from phone to streamer, harder to get on TV, much easier to fail on TV than streaming)
  - this stage tunes what's there; the PD's choices counting for more comes later, with Pins and the edit paying off on the night and the camera deciding what airs (Future ideas: finish up PD controls)
- **Stage 7: the owner's the bottleneck:**
  - a customer waits 6.8 minutes on average to be greeted (longest 32) and 11 for a first drink (longest 35); the owner's waiting on lines 41% of the night, and 16 of 20 greetings are quick ones
  - to look at: pouring and greeting not waiting on a line, a helper (a part-timer?) when it's busy, or bringing forward "Greeted and ordering together, sometimes" (Future ideas: Customers coming in together), one welcome for a pair
- **Stage 8: smaller things:**
  - the autoplay crew never opens the menu board (0 in 46 nights), so it's never tried in a batch
  - the rain card in midwinter freezing fog gave "a sudden downpour": below freezing, sleet (the weather changing on its own through the night stays in Future ideas: Weather that changes)


### Tooling

- **VM disk full keeps costing us time:** still happening 
  - (29 Nov: the session disk `/sessions` 100% full, 82 MB free of 9.8 GB). It's 57 old chats' session folders, which belong to another user in the VM, so Claude can't read or delete them from inside. The VM's main disk (`/tmp`) still had 2.9 GB free, which is why START-HERE's keep-it-in-`/tmp` rule keeps the tests running. The fix is on the PC, between chats: quit Claude, delete the VM's session-data disk file (`sessiondata.vhdx` on Windows, according to other users' GitHub reports, not an official page; some needed a PC restart too), then restart. Your project folders aren't touched. No setting or reset button for it found yet.


### Ways of working

How we work on KTBT between the chat (planning, art, checking) and Claude Code (building), which share nothing but this repo.

- **The time from a hook in Claude Code, not typed:**
  - a hook (or the status line) puts the UK time on each reply or each step, so the stamps can't drift the way typed ones did in the chat
  - then CLAUDE.md's "`[HH:MM]` from `date`" rule and the Code project's instruction about it go
  - a small job for Code: it can set the hook up and test it itself
- **More GitHub for Claude Code, once the user's used to how it works:** it reads GitHub through `gh` (the tests' runs, a failure's log), and CLAUDE.md says it never changes anything there. Each of these would loosen that rule a little, one at a time:
  - **issues:** Code (or the chat, through the files) writes up a bug from a batch or a playtest as a GitHub issue, with the log lines, and works from one later. To decide: issues or PLAN.md as the one list of what's left (two lists drift)
  - **pull requests:** Code puts each change on a branch as a pull request; GitHub runs the tests on it before anything's merged, and the user reads the diff and merges on GitHub, in place of committing from VS Code
  - **a habit for now, no new access:** after each push, ask Code to check that push's run on GitHub and fix what failed (it reads the log; the user still commits the fix)
  - **cloud threads from the repo:** Code working on GitHub's copy in the cloud while the PC's off: docs, rules and the tests (offline and headless, as GitHub's own run does), but never the Windows Godot, ComfyUI or Ollama
  - **releases:** the release files built and kept on GitHub (ties in with Pretending to release it: how do we make the release files?)


## Future ideas and improvements


### Richer play

- **crew are running it:**
  - hover: would be good in the new top-bar hover card style
  - quit in crew mode just quits: need a confirmation to stop accidentally quitting a long running test

- **Creating a bar - more visuals:**
  - it is going to take time to create bars, no matter how efficient we are
  - so let's make it more interesting while we wait
  - eg show info of what's created "the owner is ajjuma lee eu-yong", "here's what regular kim jo-hyun looks like"
  - plus other tropey sayings and popups
- **Older saves kept up to date** (in `scripts/save/save_upgrades.gd`): upgrade by the save's `version` (`save_store.gd`'s VERSION has been 1 since the start, and nothing reads it) rather than by what's missing. And fill in whatever a new feature needs: a bar from before the cat still has none (`visit.gd`: "bars saved before cats have none, for now").
- **finish up PD controls**
  - **PD's setup & stepping in screens** Both are just a list of stuff now
    - **A better layout for both:** laid out as an edit bay and a production meeting rather than a list, the choices grouped, what's picked at a glance.
    - **More of the show's setup:** choosing more than the rung: the niece or nephew, the season's length, the content setting, perhaps the owner's kind or the bar's look (good for sandbox play, and makes testing a feature easier).
    - **Booking a guest (섭외, 특별출연):** before the night (on the step-in screen, and a new bar's setup), the PD asks someone to come: a regular they'd like back, or a made-up celebrity cameo in disguise. Their turning up is a game fact; never a real person.
    - **Pins and the edit paying off on the night:** a pinned line a small bump on the ratings and a "clip"; at 3am a one-click choice of the editors' cut or yours, before the full suite the next day.
    - **The next-episode teaser (다음 회 예고):** at 3am, a teaser cut from tonight (the writers' or the PD's pick of moments, a line of the AI's over it), now and then a bait teaser (낚시 예고) that misleads on purpose; the next night's "Previously on…" pays it off or owns up to the troll.
  - **PD: the camera deciding what airs, and leads.** A big moment the camera's on gets the full caption, TV box and bump; off camera it still happens, "caught on the B-cam", a little smaller (doing nothing stays fine). Leads on the desk: things worth watching, from what the game already knows (a card in play, a regular's thread, a pair hitting it off, last night's cliffhanger due), as hints for the camera and the cards. **Viewer requests:** the live chat (on the phone stream) or the comments and board (higher up) ask for things during the night ("show the cat!!", "ask her about the ring"), as leads to follow or ignore, never goals; one followed gets the viewers' cheer in the 3am comments.
- **Weather that changes:** 
  - one weather at 6pm today; it could change during the night (rain setting in after midnight), the sound and visuals fading across.
- **Videos:**
  - if we can take pics... why not a video clip?
  - can be social media or the TV show using it
- **My fave tropes:** I'm creating a tropey Korean game... I know some tropes I want to hear!
  - repeating words: chijeu chijeu, gogi gogi, etc
  - ye jeon-ha / ma-ma (sarcasm in a tent bar :)
  - **Drinking too much:** past three or four bottles, someone dozes face-down on the counter (the owner drapes something over them), someone heartbroken makes the 2am call to an ex (술김에?! on TV), and one of a pair piggybacks the other home. Drunkenness played for drama, so alongside 
  - myers briggs (and other astrology ;)
  - everyone is welcome - Midnight Diner style - doesn't matter who you are what you do, everyone is welcome
  - probably all similar updates so wait until I've got a list not just a few items before asking for it
- **Finishing basics of Seasons and the platform ladder:**
  - **The niece or nephew, higher up:** they film the phone stream (in the prompts as who's behind the camera); when the show moves up they go with it, a junior PD at the channel, then the show's PD on TV, and the prompts should say so (on the channel and TV, it's "the channel's camera" and "the show's camera crew" for now).
  - **The channels' history, told:** the side panel's The show lists every channel the show's been on; the diary, "Previously on…" and the title screen could tell it too ("three seasons on 달빛TV"), and "Previously on…"'s card could show the channel (the loading screen does).
  - **The season on TV:** the new season's premiere opening with "Previously on…" over the whole last season (the AI's, from the season page's rows), and the seasons in the diary book (each season's page between its episodes).
- **Finishing basics of Customers coming in together:**
  - **Threes and fours:** three nurses off a night shift, a team after a hoesik; waiting for three stools or squeezing in; a three-way bill fight.
  - **Greeted and ordering together, sometimes:** the owner greets a pair with one welcome ("two of you tonight?"), and one orders for both ("two somaek and the pajeon to share", one line, both served), the game deciding when; the sharing moments (pouring for each other, ssam) made for them.
  - **The story:** who came in with whom in the diary and "Previously on…".
    - hmm doesn't this already happen?
  - **Speaking for the right person:** in a three- or four-way chat, small models are likelier to write someone else's line, or a whole exchange: the checks that strip "Name:" and cut off second lines should know every name in the chat.
- **Recordings instead of made-in-code sounds** 
  - (once the made-in-code ones have settled how the sounds work, sound step 1's kit): CC0 recordings and real arrangements of the public-domain tunes (Kenney's packs, Musopen), each cue using a recording when there is one and its made-in-code sound otherwise; every file in LICENSE-ASSETS.md.
- **Instant replay (리플레이):** a moment played again slowed and zoomed, "다시 보기" on screen, as variety shows do with a great reaction.
  - and the classic triple-mwoya moments
**popout windows** 
  - be able to popout chat or who's here or other info windows into their own windows you can resize
  - let's the PD set up their control desk how they like :)
- **Voices:** characters speak their lines, a setting choosing **off**, **babble**, **system voices** or **AI voices**; the game picks each voice from facts it owns (gender, age, mood).
  - **Babble (first):** Animal Crossing-style syllables per word, pitched and paced per character (deeper and slower for an old ajusshi, quicker when nervous), from a few CC0 sounds. No AI, runs anywhere.
  - **System voices:** Godot's built-in text-to-speech with Windows' voices: robotic, but no setup; a quick test of whether speech adds anything, and a fallback.
  - **AI voices:** a local text-to-speech service beside Ollama, on the CPU so it doesn't fight the LLM: **Kokoro** (82M, Apache-2.0, good quality) or **Piper** (fast, GPL-3.0 engine, voices with their own licences). Check first how they say Korean names and words.
    - if we're going to the bother of AI voices, we should also try adding accents here
    - while dialog is in ENglish (as that's all I speak) having Korean accents would be good for the feel of the game



### Pretending to release it

- **Less than 12gb gpu ram:**
  - we've been tuning for my 12gig 3080ti, but not everyone has that
  - we can say 'min 10 gigs' or something reasonable (this is an AI driven game)
  - but it also has to not stutter things while running in the bg watching netflix on that 10gig card
  - the faces' text encoder on a smaller card: see Stage 3b (on the CPU below 13.5 GB free, `BOTH_ON_CARD_GB`), and what it costs a slower PC in time and RAM (below)
- **required system specs:**
  - as well as GPU we're also using lots of memory so we'll need to list that
  - plus the normal sort of required/recommended specs you see on Steam
- **A store page we never make public?**
  - can we sign up for Steam or itch.io and make a game page, and preview it
  - then never actually publish?
  - or maybe do for free?
  - do stores allow GPL- & CC-based games?
  - work out our options to start with
- **Local AI**
  - You need a GFX card to play this game - just you need it for AI not raytracing
  - Can we include the local AI models as part of the install?
    - Or we have to explain it in docs with fallback modes?
    - Ollama plus model... COmfyUI plus model... I mena.. ti's all opensource?
  - **Faces on other people's PCs:** players won't change driver settings (NVIDIA's Sysmem Fallback Policy only helps on the user's own PC), so the faces have to fit on the card by themselves, or not be tried
    - **the CPU path faster** (for cards that keep the text encoder on the CPU; ideas from Stage 3b, 1 Dec): the moods encoded during the night (ComfyUI already starts early, `launch()`; the regulars and their glasses are known before closing, so their mood prompts could be encoded while the bar's open; first check how to have ComfyUI encode without making a picture, and what it costs the game's CPU at 4 threads), or the moods' prompts the same with or without glasses (`PortraitRules.react_prompt`: the glasses are already in the calm picture being edited; check a sheet that the glasses don't come or go)
    - **the card's swapping on other PCs:** on this PC the text encoder and image model don't both fit on the 12 GB card, and ComfyUI swaps their weights with RAM without stalling (the 1 Dec trial); check that holds on a PC with the driver's default Sysmem Fallback Policy before auto picks the card there
    - ship the small files ready-made: the 8-bit text encoder downloaded or bundled, not made by a .bat on the player's PC (check Qwen3's and Klein 4B's licences allow it: both thought to be Apache 2.0)
    - check the card before starting ComfyUI: too little free even for the image model alone (about 4 GB with room spare, the text encoder going on the CPU below `BOTH_ON_CARD_GB`) and the library faces are used, said in the notes and the night stats
    - smaller cards (8 GB): the text encoder already runs on the CPU there (`portrait_maker.gd` text_encoder_device); check the image model alone makes pictures on one without spilling
    - the helper's art (`tools/autoplay_mcp.ps1` generate_art) still puts the text encoder on the card: give it the same choice (`portrait_maker.gd` text_encoder_device) if it stalls or the PC stutters while it runs
    - the text encoder on the CPU costs the PC's RAM instead (about 8 GB while the faces are made) and time (about 20s a new prompt on this PC's CPU): check both on a slower PC with 16 GB, and say the faces' needs (card, RAM) beside the AI's in the requirements
    - faces of their own as an optional extra in the settings, for PCs that can: the library faces and offline mode already cover the rest
    - is ComfyUI plus about 9 GB of models too much to ship with a game? Perhaps found if it's installed, as Ollama is, rather than bundled
- **A first night for someone new:** a guided first episode, the producer explaining one control per beat (the desk, cards, pins, spins, the edit suite).
- **how do we make the release files?**
  - I guess Godot has a way of packing things up?
    - is it complied or still scripts on the gamers laptop?
  - if this wasn't all opensource copyleft - how would I protect myself from someone downloading my car?
- **A store page, as if for real:**
  - **The overview:** a one-line pitch ("Coffee Talk with soju: a Korean tent bar where every customer is invented by an AI, and every night is an episode"), short and long descriptions, features as bullets (AI customers with memories, regulars who come back, Korean TV captions, the owner's diary, Hangul names, offline mode), tags.
  - **Screenshots:** five or six moments at full resolution: a full house in the rain, a TV caption mid-pop, a reaction ("충격!"), the 3am diary, the "Previously on…" card, the title screen; perhaps a screenshot mode with the panels hidden.
  - **A promo video:** a 30–60 second K-drama-teaser cut: the tarp going up, customers ducking in, captions popping, a big moment, the diary, the title card; Arirang (or another of our arrangements) under it, and the game's stings.
  - **The rest:** a cover and a banner (from the title and loading art), a GIF or two, system requirements (an NVIDIA GPU with about 10GB, or offline mode), what the AI does and doesn't do (it runs on your machine; nothing's sent anywhere), credits, licences, a press kit.
  - **Being open about the AI:** the page says plainly that a local AI model writes the characters and the game was built with AI help.
