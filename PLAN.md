# KTBT: Plan

What's left to build for [KTBT](CONCEPT.md). Only what's left goes here: when something's built, it moves to [DEVLOG.md](DEVLOG.md) (and how it works, to CONCEPT.md), and a part-built item keeps only what's still to do. AI quirks are in [LLM-TUNING.md](LLM-TUNING.md).

## Next stages

**The long run** (below, in Checks waiting on a long run, parked), once the user's answered its three questions (Q1 to Q3). Tonight, before bed (the user, 5 Dec).

## Future ideas and improvements

### Issues
(none currently)

#### Potential issues
- **pics of people sometimes have 'dotted outlines'?:**
  - in the bar it's ok I think
  - I noticed it around shoulders on the intro to the night screens I think
  - And maybe it was before proper faces ad been made?
  - Need to find examples before we can fix...
  - can we make them more cartoony? fix them in post? :)

### Checks waiting on a long run, parked

Parked by the user on 3 Dec: no batch just for any one of these; when the user's ready, one long run (or two: the last needs embeddings off) checks them all, so fit it to them: real AI, carrying on a bar with regulars (Jeong-hee-ne Pocha has them), whole seasons for the ratings, `--faces=off --quick-screens`.

**Reviewed 5 Dec, after PD controls 2-6, the voices, the refactor and the replays: all still to check, none overtaken.** The bar is `jeong-hee-ne-pocha-1796317382` (39 nights, 6 regulars; two newer bars share its name with 1 and 4 nights). Nothing built since feeds the ratings (a replay isn't one of `rules/ratings.gd`'s events), the callback line is still 0.38 (`rules/moments.gd`), picking again isn't built, and `embed_model` still turns embeddings off. Autoplay leaves Reading pauses off unless `--reading-pauses`, so the voices don't change the run. A minimized run draws nothing, so the recorder gets no frames: no replays or films in it (they're counted "no frames", harmless), and they aren't what it checks. The questions before it runs:
- **Q2: how long?** Recommended: 16 whole nights (two seasons) with the real AI, overnight, minimized, then the embeddings-off run as 8 short nights (`--hours=21-24`) on the same bar. Whole nights for the ratings and the owner's waits; two seasons so a crew season shows.
- **Q3: Stage 3's casting-photo check (in the 30 Nov stage 5) left out?** Recommended: yes. It needs faces on, which would make the run hours longer; the faces have been reworked since (the portrait split, faces of their own), so it wants its own short faces-on check if it's still wanted.

- **Stage 6's ratings.** Stage 6 (ratings that mean something) is built (DEVLOG, 3 Dec). A first reading, from 8 real-AI nights run for threads (3 Dec, nights 21 to 28 of Jeong-hee-ne Pocha): 7.2, 8.5, 8.7, 6.7, 7.1, 8.0, 7.8 and 5.3%, an average of 7.4%, over the 6.5% aimed for, no hit; season 3 went up to the video channel (8.8%), season 4 stayed (7.1%). Too few to move the weights on; one more long run will say. The weights were set by re-scoring one real-AI season (10 nights, one bar). To see: an average about 6 to 6.5%, a hit (10%+) about one night in seven to ten, and a crew season off the phone stream in one (the views just over the 1,000 it needs, so a so-so season won't).
- **The callback line (regulars who remember).** The 0.38 meaning line came from 34 callbacks read by hand; read the run's (the notes say each one's score, and the ones turned down) and move it if real ones are being turned down or wrong ones still count. The same run shows the 3 Dec memory work at work: the Moments line's "the same again" and "too alike to offer", facts "the same fact reworded", threads "turned down" (and their notes, for what the words still miss).
- **Picking again later in the visit (regulars who remember, the last feature left; the memory book, picking, callbacks, the same moment not kept twice, facts and threads are in: DEVLOG, 3 Dec).** Moments are picked as a regular sits down; a card played on them or a big moment could pick again, so a card about an ex brings back the break-up mid-visit. Read from the run's notes whether the picks have gone stale by the time the talk gets there; only built if they have.
- **Picking by words against by meaning (regulars who remember).** Its own run, with `embed_model=""`, to see what embeddings add; callbacks are counted by the word alone in that one, so compare the moments picked, not the callbacks.

### The 30 Nov run's stages 4-8, parked

Parked from Next stages on 2 Dec while the user decides what's next. From Claude's review of the Haneul Pocha batch (30 Nov, 46 of 64 nights, ~1,000 customers, 14,400 AI calls); each keeps its baseline from that run, so the next batch can show whether it worked. One stage per chat.

Reviewed 5 Dec: all still open. The prompts have grown from what they were on 30 Nov (the PD's cards, leads, viewer requests), so the long run above gives Stage 4 and Stage 7 a fresh baseline first, and stands in for Stage 5's batch.

- **Stage 4: fewer AI lines thrown away** (baseline: 6.7% rejected, 963 of 14,439; 39 given up on). Its prompt fixes are in (DEVLOG, 5 Dec): the long run reads the rejections against the 30 Nov baseline (said too often 214, food not ordered 148, Korean phrases 138, food already served 80, someone else's line new, and the smaller three: the teaser 8, the diary's names 7, titles 6; the stats' "wished for, then ordered" new).
- **Stage 5: an autoplay batch to check stages 1-4** (and the new logging: errors, the AI's failures, saves and freezes in the notes, HOW IT RAN in the stats) (overnight), compared against the baselines above (and Stage 3's: on 1 Dec 4 of 8 regulars' casting photos all scored over 0.30; the stats now give each one's best), before the balance stages
- **Stage 7: the owner's the bottleneck:**
  - a customer waits 6.8 minutes on average to be greeted (longest 32) and 11 for a first drink (longest 35); the owner's waiting on lines 41% of the night, and 16 of 20 greetings are quick ones
  - to look at: pouring and greeting not waiting on a line, a helper (a part-timer?) when it's busy (to see in the long run: someone new greeted alongside the owner's chat, a group welcomed once, one ordering for all; "greeted alongside a chat" in the stats)

### Ways of working

How we work on KTBT. Claude Code does everything: planning, mockups, art, checking and building (before, the chat planned, drew and checked and Code built: DEVLOG has how).


- **More Claude things:**
  - skills are an obvious one
  - connectors? MCPs? others?

### Tech

- **What's the AI's and what's the game's** (reviewed 5 Dec; offline, the canned AI stands in for all of the AI's, mostly from the game's own words):
  - **The AI's:** every spoken line (the owner's, each customer's, the chats'), the orders, the customers themselves (names, looks, why they came) and the owner, the bar's name and look, the cat's name, the menu and its changes and signatures, the memories and regulars, the Hangul for names, and at 3am the recap ("Previously on…"), the episode titles, the next-episode teaser, the diary, the customers' posts, the viewers' comments, the closing reason; and now the viewers' requests in the night.
  - **The game's, always:** the narration in the tent (arrivals, serving, paying, the cat, dozing, the call, the piggyback), the TV captions (CAPTIONS: Korean and English from templates, a name filled in), the PD's cards' moments and what happened, the leads on the desk, the 3am cheer, and a few set lines said aloud (the welcome to a pair or three, "Jal meogeosseumnida!" at the door, the counter's "Hwaiting!").
  - **Question: which next?** Recommended: the TV captions' English half, written by the AI for the moment (its Korean and the kind kept, the game's words when it's slow or its line fails the checks), as the requests now are. They're the biggest words on screen and the templates repeat over a season. The narration's the next most seen, but it's also the AI's facts (what happened), so it's safer as the game's.
- **The LLM inside the game: NobodyWho** (the user heard of it, 4 Dec): a Godot plugin that runs the model in the game itself through llama.cpp (GGUF models, as Ollama's are), so players wouldn't install and run Ollama alongside. It has embeddings too (the regulars' memories use Ollama's now). Licence EUPL-1.2, a weak copyleft: changes to the plugin itself must be shared, which sits with the game's GPL-3. To look at: whether it keeps up with what Ollama gives us (llama3.1:8b and the embeddings model on the GPU, a reply given up on and asked again, the warm-up as the title opens, the faces taking turns with it for the GPU), how it'd fit `ai/ollama_client.gd` (one client swapped for another, the canned AI still offline), and what a player's download becomes (the game plus a model file, no Ollama).

### Richer play

- **Instant replays and videos, the rest of Stage 5** (put here for later by the user, 5 Dec; built so far: the recorder, the replays and their tropes, the films, Share ▸ with the night's own sound and ▶ Moments, DEVLOG 5 Dec). Clips and stills to share, branded (the user, "great viral promotion"):
  - **Stills from the rest:** the posts, the end card, the diary page, the season page, each with Share ▸.
  - **A promo:** the night's best bits cut together, up to about 30 seconds (Pretending to release's "A promo video").
  - **GIFs, maybe,** for wherever video isn't taken (MP4 may be enough).
- **People talking over each other, sometimes** (once the AI voices are in: they take turns now, as Reading pauses has every line in the tent wait for the one before): real talk overlaps, so look into letting it. Someone cutting in on the last second of a line; two people starting at once and one giving way; a heated or drunk chat where they talk across each other; the owner calling over a chat; a whole table laughing together. Which lines may overlap (the AI could mark an interruption, or a rule from mood and drinks), how much, and what it does to the bubbles, the transcript and the camera's one-at-a-time.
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
- **ffmpeg with the game when it's exported:** beside the game (`Share.ffmpeg_places` looks there first), its licence in LICENSE-ASSETS (GPL, as the game's code; `tools/get_ffmpeg.py` fetches BtbN's build for the editor).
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
- **How we'd make the release files** (the user's questions, answered 5 Dec; what's left is making the export itself):
  - **Packing it up:** Godot's own export (Project › Export). Install the export templates for 4.7.2 (one download, the engine built without the editor), add a "Windows Desktop" preset, and export: out comes `KTBT.exe` and `KTBT.pck`, the pack holding every script, scene, picture and sound (or one .exe with the pack inside). Linux and Mac are presets of their own. Nothing to install for the player but what the game itself needs beside it (Ollama and its model, ComfyUI for faces, ffmpeg for videos: see "Local AI" above).
  - **Compiled or scripts?** Scripts. GDScript isn't compiled to machine code: the export keeps it as text, or as "binary tokens" (pre-parsed, smaller and quicker to load, an option on the preset's Script tab), which a free tool (gdsdecomp) turns back into readable scripts. The pack can be encrypted with a key, but only by building Godot's export templates yourself, and the key's inside the .exe, so it slows a copier down rather than stops them.
  - **Protecting it, if it weren't open:** mostly you can't, technically (that goes for Unity and Unreal games too: they're decompiled all the time). What protects a game is the law and the store: copyright is yours automatically, a store takes down a copy on a DMCA notice, and the name and look can be a trade mark. People mostly don't copy because it's yours that gets the updates, the reviews and the community.
  - **Being open, as KTBT is:** the code's GPL 3 and the art and writing CC BY-SA 4.0, so anyone may copy it, change it and even sell it, as long as they keep the same licences, say where it came from, and share their source. That's the deal, and it can't be taken back for what's already out. What stays yours: the name KTBT (licences don't grant trade marks), being the original, and anything you write later under another licence (as the copyright holder you can always release your own work differently too).
  - **For a store:** itch.io and Steam both take GPL games. Steam's own SDK (achievements, the overlay) isn't GPL, so a GPL game using it needs an exception written into its licence (several do): KTBT doesn't need it. Ship the source beside the game (the GitHub repo, linked) and the licence files in the download.
  - **Still to do:** an export preset (`export_presets.cfg`), a first test export and a run of it on this PC, with the binary-tokens option tried; ffmpeg beside it (above); each AI model's own licence checked for bundling (Ollama's MIT, the faces' models Apache 2.0, Llama 3.1's own Community License: it allows giving the model away, with "Built with Llama" and its licence alongside).
- **A store page, as if for real:**
  - **The overview:** a one-line pitch ("Coffee Talk with soju: a Korean tent bar where every customer is invented by an AI, and every night is an episode"), short and long descriptions, features as bullets (AI customers with memories, regulars who come back, Korean TV captions, the owner's diary, Hangul names, offline mode), tags.
  - **Screenshots:** five or six moments at full resolution: a full house in the rain, a TV caption mid-pop, a reaction ("충격!"), the 3am diary, the "Previously on…" card, the title screen; perhaps a screenshot mode with the panels hidden.
  - **A promo video:** a 30–60 second K-drama-teaser cut: the tarp going up, customers ducking in, captions popping, a big moment, the diary, the title card; Arirang (or another of our arrangements) under it, and the game's stings.
  - **The rest:** a cover and a banner (from the title and loading art), a GIF or two, system requirements (an NVIDIA GPU with about 10GB, or offline mode), what the AI does and doesn't do (it runs on your machine; nothing's sent anywhere), credits, licences, a press kit.
  - **Being open about the AI:** the page says plainly that a local AI model writes the characters and the game was built with AI help.
