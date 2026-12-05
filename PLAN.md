# KTBT: Plan

What's left to build for [KTBT](CONCEPT.md). Only what's left goes here: when something's built, it moves to [DEVLOG.md](DEVLOG.md) (and how it works, to CONCEPT.md), and a part-built item keeps only what's still to do. AI quirks are in [LLM-TUNING.md](LLM-TUNING.md).

## Next stages

**Low-hanging fruit, four stages** (the user's pick, 5 Dec, in this order; from Richer play; the first, making a bar, is in the DEVLOG). Each a part of its own in `scripts/bar/` or `scripts/ui/`, wired by visit.gd, with its own tests, counted and logged. The long run below waits till they're done.

**Stage 2: weather that changes** (the user: "one weather at 6pm today; it could change during the night (rain setting in after midnight), the sound and visuals fading across").
- Now: one weather a night, picked at 6pm (`Seasons.next_weather`). The rain card already changes it mid-night (`_change_weather` in visit.gd): the AI's told, and the sound follows (the ambience mixes to it each frame), but the picture swaps at once and the street's stars don't follow.
- Build (`bar/weather_turns.gd`): at 6pm, whether tonight turns, when, and to what, from a table of turns by season in `rules/seasons.gd` (rain setting in, easing off, snow starting, fog lifting, the monsoon's downpour); at its time the picture fades across (the rain or snow thinning in or out, the light, the stars), a line narrated ("Rain starts drumming on the tarp."), the top bar's icon, the AI told so people remark on it, a new night event kind (`night_events.gd` KINDS), and both weathers in the diary. The rain card fades the same way, and below freezing gives sleet or snow, not "a sudden downpour" (the 30 Nov run's Stage 8 item, done here).
- Decided (the user, 5 Dec): about one night in four, once at most, mostly into or out of rain or snow, to start with; it changes the look (the sound already follows, and the AI's told, as with the rain card), not who comes in or stays.

**Stage 3: older saves kept up to date.**
- Now: checked against the 18 bars saved on this PC (5 Dec): all at version 1 (`save_store.gd` VERSION, never read), and all have a cat (the "bars saved before cats have none" case is gone from this PC, but the code still allows it). What older bars lack against a new one (the owner's and regulars' voices, the owner's kind, the show's content setting and season length, the menu's changes, faces on bars made with faces off) is all read with a default or filled in the first time it's needed, so nothing's broken; the upgrades just go by what's missing, with no record of what a bar's been through.
- Build: upgrades by version (`save_upgrades.gd`: today's by-what's-missing becomes the step to version 2; each new upgrade a numbered step after it, the bar saved with its version); a cat for a bar without one (`ai_needs` "cat", as `_name_cat`); and a test that takes a bar as each past version left it (from the saves' shapes, nothing of their content) up to a new bar's keys.
- Decided (the user, 5 Dec): an owner with no face of their own (bars made with faces off, as autoplay's are) gets one after closing, with the regulars' (the summary page's shoot).

**Stage 4: chasing pins** (the user: "the transcript moves really fast, so if you want to pin a line you always have to scroll up and find it").
- Now: a line's pinned by its 📌 at its end in the transcript; the transcript follows the latest line, so a busy tent scrolls it away from under the mouse; Talk, search and "↓ new lines" help find it again.
- Build: pin from the stage: hover a speech bubble and its 📌 shows on it, click to pin (decided, the user, 5 Dec: "as you're looking at the bubble so it'll be easier"). Mockup first. Not now: the transcript holding still under the mouse, or a key to pin the last line.

## Future ideas and improvements

### Issues
(none currently)

#### Potential issues
- **floor over big popups?:**
  - when theres a big popups that goes outside the bar area on the screen
  - does a line from the floor show over the popup?
  - i only saw it once, hard to tell
- **pics of people sometimes have 'dotted outlines'?:**
  - in the bar it's ok I think
  - I noticed it around shoulders on the intro to the night screens I think
  - And maybe it was before proper faces ad been made?
  - Need to find examples before we can fix...
  - can we make them more cartoony? fix them in post? :)

### Checks waiting on a long run, parked

Parked by the user on 3 Dec: no batch just for any one of these; when the user's ready, one long run (or two: the last needs embeddings off) checks them all, so fit it to them: real AI, carrying on a bar with regulars (Jeong-hee-ne Pocha has them), whole seasons for the ratings, `--faces=off --quick-screens`.

**Reviewed 5 Dec, after PD controls 2-6, the voices, the refactor and the replays: all still to check, none overtaken.** The bar is `jeong-hee-ne-pocha-1796317382` (39 nights, 6 regulars; two newer bars share its name with 1 and 4 nights). Nothing built since feeds the ratings (a replay isn't one of `rules/ratings.gd`'s events), the callback line is still 0.38 (`rules/moments.gd`), picking again isn't built, and `embed_model` still turns embeddings off. Autoplay leaves Reading pauses off unless `--reading-pauses`, so the voices don't change the run. A minimized run draws nothing, so the recorder gets no frames: no replays or films in it (they're counted "no frames", harmless), and they aren't what it checks. The questions before it runs:
- **Q1: Stage 8's two fixes (below) before the run?** Recommended: yes. Neither needs a run to find, and the crew trying the menu board is then in the run to see. (The sleet's now in the weather stage above.)
- **Q2: how long?** Recommended: 16 whole nights (two seasons) with the real AI, overnight, minimized, then the embeddings-off run as 8 short nights (`--hours=21-24`) on the same bar. Whole nights for the ratings and the owner's waits; two seasons so a crew season shows.
- **Q3: Stage 3's casting-photo check (in the 30 Nov stage 5) left out?** Recommended: yes. It needs faces on, which would make the run hours longer; the faces have been reworked since (the portrait split, faces of their own), so it wants its own short faces-on check if it's still wanted.

- **Stage 6's ratings.** Stage 6 (ratings that mean something) is built (DEVLOG, 3 Dec). A first reading, from 8 real-AI nights run for threads (3 Dec, nights 21 to 28 of Jeong-hee-ne Pocha): 7.2, 8.5, 8.7, 6.7, 7.1, 8.0, 7.8 and 5.3%, an average of 7.4%, over the 6.5% aimed for, no hit; season 3 went up to the video channel (8.8%), season 4 stayed (7.1%). Too few to move the weights on; one more long run will say. The weights were set by re-scoring one real-AI season (10 nights, one bar). To see: an average about 6 to 6.5%, a hit (10%+) about one night in seven to ten, and a crew season off the phone stream in one (the views just over the 1,000 it needs, so a so-so season won't).
- **The callback line (regulars who remember).** The 0.38 meaning line came from 34 callbacks read by hand; read the run's (the notes say each one's score, and the ones turned down) and move it if real ones are being turned down or wrong ones still count. The same run shows the 3 Dec memory work at work: the Moments line's "the same again" and "too alike to offer", facts "the same fact reworded", threads "turned down" (and their notes, for what the words still miss).
- **Picking again later in the visit (regulars who remember, the last feature left; the memory book, picking, callbacks, the same moment not kept twice, facts and threads are in: DEVLOG, 3 Dec).** Moments are picked as a regular sits down; a card played on them or a big moment could pick again, so a card about an ex brings back the break-up mid-visit. Read from the run's notes whether the picks have gone stale by the time the talk gets there; only built if they have.
- **Picking by words against by meaning (regulars who remember).** Its own run, with `embed_model=""`, to see what embeddings add; callbacks are counted by the word alone in that one, so compare the moments picked, not the callbacks.

### The 30 Nov run's stages 4-8, parked

Parked from Next stages on 2 Dec while the user decides what's next. From Claude's review of the Haneul Pocha batch (30 Nov, 46 of 64 nights, ~1,000 customers, 14,400 AI calls); each keeps its baseline from that run, so the next batch can show whether it worked. One stage per chat.

Reviewed 5 Dec: all still open. The prompts have grown from what they were on 30 Nov (the PD's cards, leads, viewer requests), so the long run above gives Stage 4 and Stage 7 a fresh baseline first, and stands in for Stage 5's batch.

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
  - the rain card in midwinter freezing fog gave "a sudden downpour": below freezing, sleet (to go with Next stages, Stage 2: weather that changes)

### Ways of working

How we work on KTBT. Claude Code does everything: planning, mockups, art, checking and building (before, the chat planned, drew and checked and Code built: DEVLOG has how).


- **More Claude things:**
  - skills are an obvious one
  - connectors? MCPs? others?

### Tech

- **review what's LLM generated and what's not:**
  - eg for now the viewer requests are written by the game, but having them LLM too would be better
- **The LLM inside the game: NobodyWho** (the user heard of it, 4 Dec): a Godot plugin that runs the model in the game itself through llama.cpp (GGUF models, as Ollama's are), so players wouldn't install and run Ollama alongside. It has embeddings too (the regulars' memories use Ollama's now). Licence EUPL-1.2, a weak copyleft: changes to the plugin itself must be shared, which sits with the game's GPL-3. To look at: whether it keeps up with what Ollama gives us (llama3.1:8b and the embeddings model on the GPU, a reply given up on and asked again, the warm-up as the title opens, the faces taking turns with it for the GPU), how it'd fit `ai/ollama_client.gd` (one client swapped for another, the canned AI still offline), and what a player's download becomes (the game plus a model file, no Ollama).

### Richer play

- **Instant replays and videos, the rest of Stage 5** (put here for later by the user, 5 Dec; built so far: the recorder, the replays and their tropes, the films, Share ▸ with the night's own sound and ▶ Moments, DEVLOG 5 Dec). Clips and stills to share, branded (the user, "great viral promotion"):
  - **Stills from the rest:** the posts, the end card, the diary page, the season page, each with Share ▸.
  - **A promo:** the night's best bits cut together, up to about 30 seconds (Pretending to release's "A promo video").
  - **GIFs, maybe,** for wherever video isn't taken (MP4 may be enough).
  - **ffmpeg with the game when it's exported:** beside the game (`Share.ffmpeg_places` looks there first), its licence in LICENSE-ASSETS (GPL, as the game's code; `tools/get_ffmpeg.py` fetches BtbN's build for the editor).
- **Mouths moving while someone speaks** (once the AI voices are in): a simple open-and-shut on their portrait first; lip-sync from the audio, LivePortrait-style, only if the voices earn it.
- **People talking over each other, sometimes** (once the AI voices are in: they take turns now, as Reading pauses has every line in the tent wait for the one before): real talk overlaps, so look into letting it. Someone cutting in on the last second of a line; two people starting at once and one giving way; a heated or drunk chat where they talk across each other; the owner calling over a chat; a whole table laughing together. Which lines may overlap (the AI could mark an interruption, or a rule from mood and drinks), how much, and what it does to the bubbles, the transcript and the camera's one-at-a-time.
- **My fave tropes:** I'm creating a tropey Korean game... I know some tropes I want to hear!
  - repeating words: chijeu chijeu, gogi gogi, etc
  - ye jeon-ha / ma-ma (sarcasm in a tent bar :)
  - Drinking too much: past three or four bottles, someone dozes face-down on the counter (the owner drapes something over them), someone heartbroken makes the 2am call to an ex (술김에?! on TV), and one of a pair piggybacks the other home. Drunkenness played for drama, so alongside the content setting, which is there now: at Family it stays light (merry, never drunk), at Late night it can go further. The setting only changes what the AI's told for now, so this would be its first mechanic.
  - myers briggs (and other astrology ;)
  **Finishing basics of Seasons and the platform ladder:**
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
  - **The voices' last beat:** about half the lines wait 0.9 seconds for their voice (DEVLOG, 5 Dec), mostly the AI writing them. The next line could be written before this one's shown, so its voice starts sooner; but it risks a line that misses what just happened (a PD's card, someone at the door, the line before). Only if the pause starts to bother.
  - **English with a Korean accent** (the Korean words are said right now: DEVLOG, 5 Dec): accents need tuning: a Korean voice reading the English as written, the English written out in Hangul (Konglish), or rules swapping the sounds of an English voice (risks sounding like a caricature). Download, don't ship: players fetch the model themselves, as with Ollama's.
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
  - the voices run on the CPU (Kokoro), so they cost the card nothing; on this PC they cost the game nothing (the trial, 3 Dec: 2.8× real time with Ollama writing, frame times unchanged, about 900 MB of RAM); a slower CPU still to see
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
