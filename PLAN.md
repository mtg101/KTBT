# KTBT: Plan

What's left to build for [KTBT](CONCEPT.md). Only what's left goes here: when something's built, it moves to [DEVLOG.md](DEVLOG.md) (and how it works, to CONCEPT.md), and a part-built item keeps only what's still to do. AI quirks are in [LLM-TUNING.md](LLM-TUNING.md).

## Next stages

### Voices (the user's pick, 3 Dec)

Characters speak their lines; stage 1, babble, is in (DEVLOG, 3 Dec). A setting chooses **off**, **babble** or (later) **AI voices**, straight to Kokoro, with no system voices in between: the game's about local AI (the user, 3 Dec), and each person's voice comes from facts the game owns: gender, age, personality, tonight's mood, and for a regular the same voice every visit. The user only speaks English, so the lines stay English, spoken in American English (as most Koreans who learnt it from TV speak it); the Korean feel comes from the Korean words in the lines. Korean voices are for later (Future ideas, More local AI).

How lines work now, which shapes it: several chats run at once beside the owner's talk, each line pops up as a bubble over its speaker, and lines don't wait to be read unless "Reading pauses" is on. So everyone speaking aloud at once would be a din: **the camera decides what's heard**, as it decides what airs. The people on camera speak; everyone else is a murmur under the tent's sound.

**Can several voices play at once?** (Checked 3 Dec, from Godot 4.7.2's own list of methods.) Babble: yes, as many as we like, each through Godot's mixer (its own volume, panned to where they sit, the tent ducking under it). AI voices: yes, the same (a line made into sound, played like any other); the limit is making them, not playing them. Godot's built-in text-to-speech: no, one at a time (one queue for the whole game: a new line waits or wipes it; one "speaking?", pause and stop), and it goes straight to Windows, past the mixer (no panning, its own volume only, nothing ducking under it).

**Stage 2: AI voices, tried first: Kokoro** (the user's pick, 3 Dec). Kokoro 82M (Apache-2.0, nothing attached) through kokoro-onnx, **on the CPU**: the GPU has no room for it (on the 12 GB card a night leaves about 4 GB free beside Ollama's 5.3 and the embeddings; on the release's 10 GB card about 2, 1 of it kept spare as for the faces), and a voice on the card would also slow the LLM's writing. American voices, ~20 of them, and blends of two or three (with pitch and speed) so each regular has their own. A morning's look before building: the install on Windows; speed while Ollama writes (aim for about 2× real time, so a line's ready before it's needed, with room for slower PCs); Godot's frame time steady with the voice service held to a few threads; how it says Korean names and words ("Jeong-hee", "Min-jae", "soju": an English speaker's way is fine); the blends. Samples saved for the user to listen to. (Compared 3 Dec, all on the CPU: Piper flatter; Kitten 8 voices, unclear licence; Supertonic and MeloTTS speak Korean too, but Supertonic has 10 voices, use rules and is no longer maintained, and MeloTTS one Korean voice and a fiddly old install: see Korean voices, below.)

**Stage 3: AI voices, built** (if stage 2 finds Kokoro worth it). A small local voice service beside Ollama; each person's voice from their facts (a blend, pitch and speed), a regular's saved with them; a line's audio made while the AI writes the next one, so it's ready when the line comes up, then played by Godot like the babble: overlapping, panned, through the Voices slider (not Godot's built-in text-to-speech, for the reasons above). **Only with Reading pauses on** (the user, 3 Dec): off, it's always babble, as lines come as fast as the AI writes them. On, the whole tent takes turns already (one reading clock, `_wait_for_reader`), so voices never talk over each other: a spoken line holds the next until it's finished (the wait is the longer of reading it and saying it; speech runs slower than the reading time). Only lines on camera are spoken (the people followed, the owner among them when on camera); the wide shot and everyone else babble. A line's audio is made while it waits its turn (the line before is still being said), checked against the camera again when it comes up: off camera by then, it babbles; on camera with no audio ready after a short wait, it babbles. The camera cutting away mid-line drops that voice to the murmur's level and lets it finish. The tent's sound ducks a few dB under a spoken line (the compressor's sidechain). Falling back to babble when the service isn't there; off in tests and headless. Counted (lines voiced, seconds made, the wait) and logged.

**Later, not in these stages:** mouths moving while someone speaks (a simple open-and-shut on their portrait first; lip-sync from the audio, LivePortrait-style, only if the voices earn it).

**Decided (the user took Claude's recommendations, 3 Dec):** the camera's people heard at full, everyone else a quiet murmur (and real voices only on camera); babble first; a regular's voice kept for good, saved with them; the setting in the options menu beside Reading pauses, and voices with their own volume slider beside music and the tent's sounds, from stage 1 (a Voices bus everything spoken goes through).

## Future ideas and improvements

### Issues
(none currently)

#### Potential issues
- **The graphics driver losing the screen (3 Dec, 19:34):** mid-batch the whole screen went black, no windows showing, and Godot crashed (Vulkan's `VK_ERROR_SURFACE_LOST_KHR`, then the device lost, in the NVIDIA driver); the user's seen it before, and thinks it's the graphics card's driver, not the game. The bar's save was fine up to the last finished night. If it keeps happening: a newer NVIDIA driver, or a batch with `--rendering-driver opengl3` to see if it's Vulkan's.
- **floor over big popups?:**
  - when theres a big popups that goes outside the bar area on the screen
  - does a line from the floor show over the popup?
  - i only saw it once, hard to tell
- **pics of people sometimes have 'dotted outlines'?:**
  - in the bar it's ok I think
  - I noticed it around shoulders on the intro to the night screens I think
  - And maybe it was before proper faces ad been made?
  - Need to find examples before we can fix...

### Checks waiting on a long run, parked

Parked by the user on 3 Dec: no batch just for any one of these; when the user's ready, one long run (or two: the last needs embeddings off) checks them all, so fit it to them: real AI, carrying on a bar with regulars (Jeong-hee-ne Pocha has them), whole seasons for the ratings, `--faces=off --quick-screens`.

- **Stage 6's ratings.** Stage 6 (ratings that mean something) is built (DEVLOG, 3 Dec). A first reading, from 8 real-AI nights run for threads (3 Dec, nights 21 to 28 of Jeong-hee-ne Pocha): 7.2, 8.5, 8.7, 6.7, 7.1, 8.0, 7.8 and 5.3%, an average of 7.4%, over the 6.5% aimed for, no hit; season 3 went up to the video channel (8.8%), season 4 stayed (7.1%). Too few to move the weights on; one more long run will say. The weights were set by re-scoring one real-AI season (10 nights, one bar). To see: an average about 6 to 6.5%, a hit (10%+) about one night in seven to ten, and a crew season off the phone stream in one (the views just over the 1,000 it needs, so a so-so season won't).
- **The callback line (regulars who remember).** The 0.38 meaning line came from 34 callbacks read by hand; read the run's (the notes say each one's score, and the ones turned down) and move it if real ones are being turned down or wrong ones still count. The same run shows the 3 Dec memory work at work: the Moments line's "the same again" and "too alike to offer", facts "the same fact reworded", threads "turned down" (and their notes, for what the words still miss).
- **Picking again later in the visit (regulars who remember, the last feature left; the memory book, picking, callbacks, the same moment not kept twice, facts and threads are in: DEVLOG, 3 Dec).** Moments are picked as a regular sits down; a card played on them or a big moment could pick again, so a card about an ex brings back the break-up mid-visit. Read from the run's notes whether the picks have gone stale by the time the talk gets there; only built if they have.
- **Picking by words against by meaning (regulars who remember).** Its own run, with `embed_model=""`, to see what embeddings add; callbacks are counted by the word alone in that one, so compare the moments picked, not the callbacks.

### The 30 Nov run's stages 4-8, parked

Parked from Next stages on 2 Dec while the user decides what's next. From Claude's review of the Haneul Pocha batch (30 Nov, 46 of 64 nights, ~1,000 customers, 14,400 AI calls); each keeps its baseline from that run, so the next batch can show whether it worked. One stage per chat.

- **Stage 4: fewer AI lines thrown away** (baseline: 6.7% rejected, 963 of 14,439; 39 given up on). The checks are working (a rejection costs a retry, about a second), so this is about the prompts; read LLM-TUNING.md's entries first, as some of these already have a prompt rule the model ignores:
  - said too often (214): mostly "you look like you've…" (41), "a long day" (24), "try to eat" (20); the prompt already warns once a phrase is in three lines (LLM-TUNING, "Saying the same thing all night"), so warn sooner, or list the model's known stock openers from the start of the night
  - food that wasn't ordered (148): mostly Soju (31) and Ramyeon (27); some are natural ("we should get soju"), so let a wish through and turn it into an extra order
  - Korean phrases (138): romanised grammar (jigeum, hamnida, juseyo, eotteon) still caught by the made-up-Korean check (LLM-TUNING, "Made-up Korean"); try a few bad examples in the rule
  - food already served (80): say what's on the table right beside the order in the prompt
  - the recap's teaser not one short question (8), the diary naming people who weren't there (7), a title too long (6)
- **Stage 5: an autoplay batch to check stages 1-4** (and the new logging: errors, the AI's failures, saves and freezes in the notes, HOW IT RAN in the stats) (overnight), compared against the baselines above (and Stage 3's: on 1 Dec 4 of 8 regulars' casting photos all scored over 0.30; the stats now give each one's best), before the balance stages
- **Stage 7: the owner's the bottleneck:**
  - a customer waits 6.8 minutes on average to be greeted (longest 32) and 11 for a first drink (longest 35); the owner's waiting on lines 41% of the night, and 16 of 20 greetings are quick ones
  - to look at: pouring and greeting not waiting on a line, a helper (a part-timer?) when it's busy, or bringing forward "Greeted and ordering together, sometimes" (Future ideas: Customers coming in together), one welcome for a pair
- **Stage 8: smaller things:**
  - the autoplay crew never opens the menu board (0 in 46 nights), so it's never tried in a batch
  - the rain card in midwinter freezing fog gave "a sudden downpour": below freezing, sleet (the weather changing on its own through the night stays in Future ideas: Weather that changes)

### Ways of working

How we work on KTBT. Claude Code does everything: planning, mockups, art, checking and building (before, the chat planned, drew and checked and Code built: DEVLOG has how).


- **More GitHub for Claude Code, once the user's used to how it works:** it reads GitHub through `gh` (the tests' runs, a failure's log) and, from 2 Dec, commits and syncs `main` when the user says to; CLAUDE.md says it changes nothing else there. Each of these would loosen that rule a little, one at a time:
  - **issues:** Code (or the chat, through the files) writes up a bug from a batch or a playtest as a GitHub issue, with the log lines, and works from one later. To decide: issues or PLAN.md as the one list of what's left (two lists drift)
  - **pull requests:** Code puts each change on a branch as a pull request; GitHub runs the tests on it before anything's merged, and the user reads the diff and merges on GitHub, in place of committing straight to `main`
  - **a habit for now, no new access:** after each push, ask Code to check that push's run on GitHub and fix what failed (it reads the log, and commits the fix when the user says to)
  - **cloud threads from the repo:** Code working on GitHub's copy in the cloud while the PC's off: docs, rules and the tests (offline and headless, as GitHub's own run does), but never the Windows Godot, ComfyUI or Ollama
  - **releases:** the release files built and kept on GitHub (ties in with Pretending to release it: how do we make the release files?)
- **More Claude things:**
  - skills are an obvious one
  - connectors? MCPs? others?

### Tech

- **Refactor check:**
  - We've been tower-of-Babeling this for a while
  - let's review code structure and see if we should refactor anything
- **review what's LLM generated and what's not:**
  - eg for now the viewer requests are written by the game, but having them LLM too would be better
- **tests length check:**
  - how long are tests taking now?
  - can we bring that down?

### Richer play

- **Instant replay (리플레이):** a moment played again slowed and zoomed, "다시 보기" on screen, as variety shows do with a great reaction.
  - and the classic triple-mwoya moments
- **Videos:**
  - if we can take pics... why not a video clip?
  - can be social media or the TV show using it (related to instant replay?)
- **Chasing pins:**
  - The transcript moves really fast, so if you want to pin a line you always have to scroll up and find it
  - No idea yet how to fix this... but it's a good QOL thing to fix
  - With reading pauses on it's probably fine...
- **Creating a bar - more visuals:**
  - it is going to take time to create bars, no matter how efficient we are
  - so let's make it more interesting while we wait
  - eg show info of what's created "the owner is ajjuma lee eu-yong", "here's what regular kim jo-hyun looks like"
  - plus other tropey sayings and popups
- **Older saves kept up to date** (in `scripts/save/save_upgrades.gd`): upgrade by the save's `version` (`save_store.gd`'s VERSION has been 1 since the start, and nothing reads it) rather than by what's missing. And fill in whatever a new feature needs: a bar from before the cat still has none (`visit.gd`: "bars saved before cats have none, for now").
- **People talking over each other, sometimes** (once the AI voices are in: they take turns now, as Reading pauses has every line in the tent wait for the one before): real talk overlaps, so look into letting it. Someone cutting in on the last second of a line; two people starting at once and one giving way; a heated or drunk chat where they talk across each other; the owner calling over a chat; a whole table laughing together. Which lines may overlap (the AI could mark an interruption, or a rule from mood and drinks), how much, and what it does to the bubbles, the transcript and the camera's one-at-a-time.
- **Weather that changes:** 
  - one weather at 6pm today; it could change during the night (rain setting in after midnight), the sound and visuals fading across.
- **My fave tropes:** I'm creating a tropey Korean game... I know some tropes I want to hear!
  - repeating words: chijeu chijeu, gogi gogi, etc
  - ye jeon-ha / ma-ma (sarcasm in a tent bar :)
  - Drinking too much: past three or four bottles, someone dozes face-down on the counter (the owner drapes something over them), someone heartbroken makes the 2am call to an ex (술김에?! on TV), and one of a pair piggybacks the other home. Drunkenness played for drama, so alongside the content setting, which is there now: at Family it stays light (merry, never drunk), at Late night it can go further. The setting only changes what the AI's told for now, so this would be its first mechanic.
  - myers briggs (and other astrology ;)
  - everyone is welcome - Midnight Diner style - doesn't matter who you are what you do, everyone is welcome
  - probably all similar updates so wait until I've got a list not just a few items before asking for it
- **Finishing basics of Seasons and the platform ladder:**
  - **The niece or nephew, higher up:** they film the phone stream (in the prompts as who's behind the camera); when the show moves up they go with it, a junior PD at the channel, then the show's PD on TV, and the prompts should say so (on the channel and TV, it's "the channel's camera" and "the show's camera crew" for now).
  - **The channels' history, told:** the side panel's The show lists every channel the show's been on; the diary, "Previously on…" and the title screen could tell it too ("three seasons on 달빛TV"), and "Previously on…"'s card could show the channel (the loading screen does).
  - **The season on TV:** the new season's premiere opening with "Previously on…" over the whole last season (the AI's, from the season page's rows), and the seasons in the diary book (each season's page between its episodes).
- **Finishing basics of Customers coming in together:**
  - **Threes and fours:** three nurses off a night shift, a team after a hoesik; waiting for three stools or squeezing in; a three-way bill fight.
    - but we don't want to get clogged up when a party of 4 wants to come and there are only 2 spaces at the bar
  - **Greeted and ordering together, sometimes:** the owner greets a pair with one welcome ("two of you tonight?"), and one orders for both ("two somaek and the pajeon to share", one line, both served), the game deciding when; the sharing moments (pouring for each other, ssam) made for them.
  - **The story:** who came in with whom in the diary and "Previously on…".
    - hmm doesn't this already happen?
  - **Speaking for the right person:** in a three- or four-way chat, small models are likelier to write someone else's line, or a whole exchange: the checks that strip "Name:" and cut off second lines should know every name in the chat.
- **Recordings instead of made-in-code sounds** 
  - (once the made-in-code ones have settled how the sounds work, sound step 1's kit): CC0 recordings and real arrangements of the public-domain tunes (Kenney's packs, Musopen), each cue using a recording when there is one and its made-in-code sound otherwise; every file in LICENSE-ASSETS.md.
**popout windows** 
  - be able to popout chat or who's here or other info windows into their own windows you can resize
  - let's the PD set up their control desk how they like :)
- **More local AI:**
  - **Korean voices** (after Kokoro, the voices' stages 2 and 3, has settled how voices work): Korean said properly, and maybe English with a Korean accent. On the CPU (no room on the GPU). Supertonic (the same 10 voices in English and Korean, ~8× real time, one ONNX package; weights OpenRAIL-M, whose use rules players accept when they download it; archived by Supertone, Sep 2026) and MeloTTS (MIT; one Korean voice; untouched since Dec 2024, old pinned libraries, MeCab on Windows, a 770 MB Japanese dictionary; its Korean helper LMkor asks for an agreement for commercial use, and its training data isn't stated) were the two found on 3 Dec. Accents need tuning, so they wait for this: a Korean voice reading the English as written, the English written out in Hangul (Konglish), or rules swapping the sounds of an English voice (risks sounding like a caricature). Download, don't ship: players fetch the model themselves, as with Ollama's.
  - Speech-to-text (Whisper, faster-whisper or whisper.cpp). The player could talk to NPCs out loud. It handles Korean as well as English, so it pairs well with the voice plan. It also helps with testing, because you can transcribe your own playthroughs.
  - Small classifiers for emotion or sentiment. Tag each NPC line with a mood so you can drive portrait expressions, music shifts or relationship stats. Your LLM can do this too, but a dedicated small model is much faster and gives the same answer every time.
  - Portrait animation (LivePortrait, SadTalker-style lip sync). Takes your ComfyUI portraits and makes them blink, nod or lip-sync to the TTS audio. Baking a few loops ahead of time is more practical than doing it live.
  - Music and ambience (Stable Audio Open, MusicGen). Generate rain on the tarp, street noise and soju-clink loops, or short mood stingers. Again, generate them ahead of time rather than during play.
  - Vision-language models (Qwen-VL, LLaVA via Ollama). These look at your generated images and check them: right number of fingers, no stray text or logos, matches the character sheet. That helps your "nothing private or branded" rule and could log a pass/fail per asset.
  - Translation (NLLB, or just your LLM). Useful for the Korean-on-hover explanations, though a Korean morphological analyser like Kiwi isn't AI-heavy and is more reliable for breaking words down.

### Pretending to release it

- **Less than 12gb gpu ram:**
  - we've been tuning for my 12gig 3080ti, but not everyone has that
  - we can say 'min 10 gigs' or something reasonable (this is an AI driven game)
  - but it also has to not stutter things while running in the bg watching netflix on that 10gig card
  - the voices run on the CPU (Kokoro), so they cost the card nothing; what they cost a slower CPU (Godot's frame time) is the voices' stage 2 to measure
  - the faces' text encoder on a smaller card: on the CPU below 10.6 GB (`BOTH_ON_CARD_GB`: the card's size, then its free memory once Ollama's let go; DEVLOG 1 Dec), and what it costs a slower PC in time and RAM (below)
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
  - **Faces on other people's PCs:** with the driver's settings as they come (players won't change them, and this PC doesn't either), so the faces have to fit on the card by themselves, or not be tried
    - **the CPU path faster** (for cards that keep the text encoder on the CPU; ideas from Stage 3b, 1 Dec): the moods encoded during the night (ComfyUI already starts early, `launch()`; the regulars and their glasses are known before closing, so their mood prompts could be encoded while the bar's open; first check how to have ComfyUI encode without making a picture, and what it costs the game's CPU at 4 threads), or the moods' prompts the same with or without glasses (`PortraitRules.react_prompt`: the glasses are already in the calm picture being edited; check a sheet that the glasses don't come or go)
    - **the card's swapping on other PCs:** on this PC the text encoder and image model don't both fit on the 12 GB card, and ComfyUI swaps their weights with RAM without stalling (the 1 Dec trial); auto now picks the card on any card with 10.6 GB free, so check that holds on other cards and PCs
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
