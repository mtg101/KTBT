# KTBT: Plan

What's left to build for [KTBT](CONCEPT.md). Only what's left goes here: when something's built, it moves to [DEVLOG.md](DEVLOG.md) (and how it works, to CONCEPT.md), and a part-built item keeps only what's still to do. AI quirks are in [LLM-TUNING.md](LLM-TUNING.md).

## Next stages

**What the overnight run found** (6 Dec, 03:13 to 14:12; Claude's reading, for the user to decide on). 13 batches, 299 nights, no crash, no error, no hang, no freeze. The summaries are `logs/autoplay/2026-12-06_*` (each ends with "THE BATCH, ADDED UP"), the stills `logs/stills/2026-12-06_05-32-45/`. Most important first:

1. **Memory leaks every night.** In every batch RAM climbs about 4.5 MB a night and video memory about 9.5 MB, steadily from first night to last (30 nights: +130 MB RAM, +290 MB video), with the real AI or the canned, faces on or off; each batch is a new game, starting again at about 360 and 180. Something made each night (likely textures: portraits, stickers, the TV cards, the replays' frames) is never freed, and a player who plays a season in one sitting carries it all. Also: the soak's slow frames grew batch by batch (53 to 190 per 30 nights) as the bar aged (night 14 to 230): still under 0.1%, but something grows with a bar's history (its save?).
2. **The owner's the bottleneck, worse than 30 Nov** (Stage 7): greeted after 17.6 game minutes on average (longest 96) and a first drink after 40 (longest 120), against 6.8 and 11 then; the new bar's season the same (20.7 and 44.5). Waiting on the owner's voice is down (41% to 26%), so it's not the lines: about 19 customers a night, more than one owner serves.
3. **More of the AI's lines thrown away, all "said too often"** (Stage 4): 16.7% of calls (30 Nov 6.7%); "said too often" 12.8% of calls on whole nights but 3 to 4.5% on short ones, so it grows as the night goes on. The 30 Nov problems are nearly gone: food that wasn't ordered 1.0% to 0.7%, Korean phrases 1.0% to 0.2%, food already served 0.6% to 0.1%.
4. **The ratings run high with the real AI** (Stage 6): 10.4% on average over 16 nights with 8 hits (aim: 6 to 6.5%, a hit one night in 7 to 10); the new bar's first season 10.2%, 5 hits in 8; seasons go straight up (Jeong-hee-ne Pocha's 7 to the network, 8 "top"). The canned AI's nights sit at 4.4 to 6%.
5. **The TV screens** (the stills, 2 nights at `--quick-screens`):
   - the end card "오늘의 명장면" (tonight's best scene): its title's cut off behind the panel, and the page stays blank the whole time it's up ("The crew are running it") before the outtakes come (check at normal pace too);
   - "Previously on…": the portrait sticker covers the caption's first letters ("K…ung-hee's"), and the reaction sticker the end of the quote;
   - in the tent, speech bubbles at the top overlap when several talk at once (a full bar at 1-2am): hard to read.
6. **The casting photos scored low** (Stage 3, faces on, 3 nights, a new bar): every regular's best 0.04 to 0.19, none over the 0.30 that's clean enough (1 Dec: 4 of 8 over 0.30). Look at the pictures before the next faces work.
7. **The callback line holds at 0.38:** 19 callbacks kept, 35 turned down; every score over 0.40 kept, under 0.35 turned down. Of the 7 nearest the line, read by hand, one turned down was fair (0.35: an audit, then "the meeting was a disaster") and one kept was a word echo (0.42: "still going strong"). Leave it.
8. **Embeddings earn their keep:** with them off, 25 callbacks in 8 short nights (against 10 in 16 whole ones with them), mostly one word echoed ("drown", "running", "at least"). Keep them on.
- **Running well:** the AI 1.7 to 2.3 seconds a call, steady all night (the slowest once 69); 74 slow frames in 274,000, no hitches; every minimized night stayed off the screen.

**Questions for the user:**
- **Q1, what first?** Recommended: the leak (1), then the TV screens (5): both are bugs a player would meet; then Stage 7 (2), the biggest change to how a night plays.
- **Q2, the leak:** find it by adding the live object and texture counts (Godot's `Performance` monitors) to each night's stats, then halving the suspects on short canned nights. Recommended: yes, as it's cheap and the soak shows it at once.
- **Q3, "said too often":** read the late-night lines it throws away, then either let the check forget older lines (if the lines are fine) or tell the AI what's been said (if it really repeats). Recommended: read first, a night's notes.
- **Q4, the ratings:** scale the real AI's down about a third, set by re-scoring these 24 real-AI nights. Recommended: yes, as the real AI is what players get; the canned AI's numbers don't count.
- **Q5, the casting photos:** look at the pictures and the scores before deciding. Recommended: after Q1 to Q4, as faces are off by default.

## Future ideas and improvements

### Issues
(none currently)

### Checks waiting on a long run, parked

The overnight run (6 Dec) read the ratings, the callback line and picking by words: their findings are in Next stages. Still to read from its notes (`logs/debug/2026-12-06_*`):
- **Picking again later in the visit (regulars who remember).** Moments are picked as a regular sits down; a card played on them or a big moment could pick again, so a card about an ex brings back the break-up mid-visit. Read whether the picks have gone stale by the time the talk gets there; only built if they have.

### The 30 Nov run's stages 4-8, parked

Parked from Next stages on 2 Dec while the user decides what's next. From Claude's review of the Haneul Pocha batch (30 Nov, 46 of 64 nights, ~1,000 customers, 14,400 AI calls); each keeps its baseline from that run, so the next batch can show whether it worked. One stage per chat.

The overnight run (6 Dec) gave Stage 4 and Stage 7 fresh numbers (Next stages, 2 and 3): those are the baselines now.

- **Stage 4: fewer AI lines thrown away** (baseline: 6.7% rejected, 963 of 14,439; 39 given up on). Its prompt fixes are in (DEVLOG, 5 Dec): the long run reads the rejections against the 30 Nov baseline (said too often 214, food not ordered 148, Korean phrases 138, food already served 80, someone else's line new, and the smaller three: the teaser 8, the diary's names 7, titles 6; the stats' "wished for, then ordered" new).
- **Stage 7: the owner's the bottleneck:**
  - a customer waits 6.8 minutes on average to be greeted (longest 32) and 11 for a first drink (longest 35); the owner's waiting on lines 41% of the night, and 16 of 20 greetings are quick ones
  - to look at: pouring and greeting not waiting on a line, a helper (a part-timer?) when it's busy (to see in the long run: someone new greeted alongside the owner's chat, a group welcomed once, one ordering for all; "greeted alongside a chat" in the stats)



### Pretending to release it

- **Less than 12gb gpu ram:**
  - we've been tuning for my 12gig 3080ti, but not everyone has that
  - we can say 'min 10 gigs' or something reasonable (this is an AI driven game)
  - but it also has to not stutter things while running in the bg watching netflix on that 10gig card
  - the voices run on the CPU (Kokoro), so they cost the card nothing; on this PC they cost the game nothing (the trial, 3 Dec: 2.8× real time with Ollama writing, frame times unchanged, about 900 MB of RAM); a slower CPU still to see
  - the faces' text encoder on a smaller card: on the CPU below 10.6 GB (`BOTH_ON_CARD_GB`: the card's size, then its free memory once Ollama's let go; DEVLOG 1 Dec), and what it costs  a slower PC in time and RAM (below)
  - **The LLM inside the game: NobodyWho** (the user heard of it, 4 Dec): a Godot plugin that runs the model in the game itself through llama.cpp (GGUF models, as Ollama's are), so players wouldn't install and run Ollama alongside. It has embeddings too (the regulars' memories use Ollama's now). Licence EUPL-1.2, a weak copyleft: changes to the plugin itself must be shared, which sits with the game's GPL-3. To look at: whether it keeps up with what Ollama gives us (llama3.1:8b and the embeddings model on the GPU, a reply given up on and asked again, the warm-up as the title opens, the faces taking turns with it for the GPU), how it'd fit `ai/ollama_client.gd` (one client swapped for another, the canned AI still offline), and what a player's download becomes (the game plus a model file, no Ollama).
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
