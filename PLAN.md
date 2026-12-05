# KTBT: Plan

What's left to build for [KTBT](CONCEPT.md). Only what's left goes here: when something's built, it moves to [DEVLOG.md](DEVLOG.md) (and how it works, to CONCEPT.md), and a part-built item keeps only what's still to do. AI quirks are in [LLM-TUNING.md](LLM-TUNING.md).

## Next stages

**Instant replays and videos** (the user's pick, 5 Dec: "would be very impressive"; from Richer play's two ideas). The recorder's built (`bar/recorder.gd`, Stage 1, DEVLOG 5 Dec): the stage's last 8 seconds always held as frames, 624x127 (the art's own pixels), 24 a second, read back without the game waiting (it costs nothing measurable), about 46 MB. The replay's built too (Stage 2, DEVLOG 5 Dec): `bar/replays.gd`, the night held while it plays; Stage 3's tropes are the same frames played differently, so they go in it (or beside it), not in visit.gd (7,335 lines since the faces moved out, 5 Dec: room to wire it in). A video is some of the frames kept. **The mockups, agreed:** `docs/mockups/replay.html` (Stage 2), `replay-tropes.html` (Stage 3), `videos.html` (Stage 4), each with its 1920 x 1080 picture, drawn on real frames of the stage.

- **Stage 4: videos.** 3am's clips moving instead of still; "Previously on…" beats with last night's moment playing behind them; the next-episode teaser cut from real clips; a customer's post with a video in place of the snapshot. Kept beside the bar's save as small frame strips (a few a night).
- **Stage 5: clips and stills to share, branded** (the user, 5 Dec: no longer optional: "if this were a real game then providing video clips ready to be shared on socials, with the game's branding on them all, is great viral promotion"; stills too, the same way).
  - **What's shared:** the replays and every trope (the first bite, the freeze, 동공지진, CCTV, the NG reel, the cookie, after the break), 3am's clips, and the night's best bits cut as a promo (Pretending to release's "A promo video"); as stills: the snapshots and posts, a freeze frame, the end card, the diary page, the season page.
  - **Branded, every one:** the game's name and mark (KTBT: Korean Tent Bar Tropes) in a corner as a TV bug, beside the show's own (its channel, its title, the episode and night); the videos end on a second's card (the game's name, where to get it). Our own made-up names only, never a real brand or person.
  - **Made for socials:** MP4, and GIF for wherever video isn't taken; short (a trope's few seconds; a promo up to about 30); 16:9 as the show airs and 9:16 vertical (shorts, reels), cropped on whoever it's about; stills as PNG in both. The recorder's frames are the stage at its own pixels (624 x 127), so scaled up by whole pixels, crisp. With its sound where it has one: the recorder keeps none, so it's remade from the night's cues (the sounds are pre-rendered: their WAVs mixed in at their times).
  - **Where they go:** a folder of the bar's own (Shared, beside its save), and a Share ▸ on each (the replay screen, 3am's clips, the diary page) that saves it and opens the folder; an autoplay batch keeps a few to look at.
  - **What it needs:** ffmpeg beside the game for MP4 (its LGPL build, its licence with it, in LICENSE-ASSETS); stills and GIFs the game can write itself, so they work without it.
  - **To decide when it starts** (Claude's recommendations): *which first?* Stills, then GIFs of the replays, then MP4 with sound: stills need nothing new and settle the branding before anything moves. *The brand mark?* Mocked up first, as every screen is (the bug's place, size and words on a still, a vertical and a GIF's last frame). *Vertical from the start?* Yes: that's the shape clips travel in.

**Decided in Stage 3** (built: DEVLOG 5 Dec) (the user, 5 Dec: "i agree"): **the freeze** plays on the bill fight (at rock-paper-scissors) and a funny big moment, not the mockup's fall, spill or slammed glass, which the night doesn't have. Why: both are moments the night already has; spills and falls would be the night changing. **The pupil earthquake** (Claude's call, 5 Dec: say if not) is the owner's only: when they notice the camera, and an awkward big moment of theirs (ahead of the rewind). Why: the customers at the counter have their backs to the camera, so the owner's is the only face with eyes to zoom to; and the night has no "caught out" mood, which would mean changing what the AI writes. **Mosaic and bleep, and after the break** (the user, 5 Dec: "agree", on `docs/mockups/mosaic-and-break.html`): every sworn word on the content setting's list bleeped, at Standard and Late night alike; on air only (the transcript keeps the word); every bottle's label blurred all night but the sponsor's; the break once a night, on the first size-5 moment in place of its replay, the night held; tonight's sponsor's ad (the PPL card's, or one of the five before it's played).

**Decided before Stage 2** (the user, 5 Dec, with the mockups: "go with your recommendations"):
1. **The three mockups:** built as drawn. Why: each follows the TV moments' rule (letterboxed, a title card slammed in, one thing at a time, playing itself with Skip ▸), as the teaser and "Previously on…" do.
2. **The desk's replay button:** the last 4 seconds, on whoever the camera's following (or the last to speak), then a minute's wait. Why: 4 seconds holds a line and its reaction; aiming where the camera already is needs no second click; the wait keeps replays rare.
3. **How slow is slow:** half speed for a replay, a third for the first bite. Why: at 24 frames a second, half speed still plays 12 a second (smooth for pixel art), and a third's 8, a stutter that reads as the cooking shows' slow-mo.
4. **The recorder stays on every night** until Stage 2 uses it (about 46 MB, 0.3 ms per frame kept). Why: it costs nothing you'd notice, and every night it runs is a night checked before replays depend on it.

**Decided** (the user, 5 Dec: "go with your recommendations"):
1. **When does a replay play?** On its own, after the night's biggest moments only (the AI's reaction check calls them big: about 2 or 3 a night), and when the PD calls one from the desk (a button, once a minute at most). Why: rare is what makes them land; the PD's button makes it play.
2. **Does the night stop for it?** Yes, the few seconds it plays (about 6), as a TV moment does: the clock held, the talk waiting. Why: a replay with the scene carrying on behind it would show two things at once (the TV moments' rule: one thing at a time).
3. **Where do videos go first?** The show's own (3am's clips, "Previously on…", the teaser), then the posts. Why: the show's screens are seen every night; posts only when one's picked.
4. **How many are kept?** The night's clips and posts picked at 3am, about 5 a night, a second or two each, kept with the episode (about 1 MB a night); older seasons' thinned to their best. Why: the diary and season page can show them, without the save growing without end.
5. **Which tropes first?** The first bite (with the triple replay), slow motion and a freeze frame, the reaction box, rewind, and CCTV for the cat; then the NG outtakes and the cookie at 3am; mosaic and bleep and after the break last. Why: the first five are all the replay's frames played differently (one piece of work); the 3am ones are screens of their own; the last two need the night itself to change.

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


- **More Claude things:**
  - skills are an obvious one
  - connectors? MCPs? others?

### Tech

- **review what's LLM generated and what's not:**
  - eg for now the viewer requests are written by the game, but having them LLM too would be better
- **The LLM inside the game: NobodyWho** (the user heard of it, 4 Dec): a Godot plugin that runs the model in the game itself through llama.cpp (GGUF models, as Ollama's are), so players wouldn't install and run Ollama alongside. It has embeddings too (the regulars' memories use Ollama's now). Licence EUPL-1.2, a weak copyleft: changes to the plugin itself must be shared, which sits with the game's GPL-3. To look at: whether it keeps up with what Ollama gives us (llama3.1:8b and the embeddings model on the GPU, a reply given up on and asked again, the warm-up as the title opens, the faces taking turns with it for the GPU), how it'd fit `ai/ollama_client.gd` (one client swapped for another, the canned AI still offline), and what a player's download becomes (the game plus a model file, no Ollama).

### Richer play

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
- **Mouths moving while someone speaks** (once the AI voices are in): a simple open-and-shut on their portrait first; lip-sync from the audio, LivePortrait-style, only if the voices earn it.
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
