# KTBT: Plan

What's left to build for [KTBT](CONCEPT.md). Only what's left goes here: when something's built, it moves to [DEVLOG.md](DEVLOG.md) (and how it works, to CONCEPT.md), and a part-built item keeps only what's still to do. AI quirks are in [LLM-TUNING.md](LLM-TUNING.md).

## Next stages

From the overnight run (6 Dec, 13 batches, 299 nights, no crash, error, hang or freeze; the summaries in `logs/autoplay/2026-12-06_*`). For its three biggest findings (the owner's bottleneck, the leak, the ratings running high) see the DEVLOG, 6 Dec. What's left, in order:

1. **Fewer AI lines thrown away: "said too often"** (Stage 4; Q3 below). 16.7% of the real AI's calls were thrown away overnight (30 Nov: 6.7%), nearly all "said too often": 12.8% of calls on whole nights but 3 to 4.5% on short ones, so it grows as the night goes on. The rest are down from 30 Nov (food that wasn't ordered 1.0% to 0.7%, Korean phrases 1.0% to 0.2%, food already served 0.6% to 0.1%). The batch's summary keeps 30 Nov's numbers as the baseline (said too often 214, food not ordered 148, Korean phrases 138, food already served 80, of 14,439 calls).
2. **Name tags run into each other** (the overnight stills): two people side by side (the owner behind the bar, a customer on the stool in front of her) get their tags on top of each other ("Choi 김성희 Kim Sung-hee"). To look at: tags stepping aside, as the bubbles do.
3. **The casting photos scored low** (Stage 3; Q5 below): with faces on, every regular's best 0.04 to 0.19, none over the 0.30 that's clean enough (1 Dec: 4 of 8 over 0.30). Look at the pictures before the next faces work.
4. **The next long run's checks** (each batch's summary adds them up night by night):
   - **The ratings, stepped down** (Stage 6): aim 6 to 6.5% on average with a hit one night in 7 to 10, and seasons not going straight up the ladder (overnight: 10.4% with 8 hits in 16; Jeong-hee-ne Pocha's season 7 to the network). Re-scored, the 40 real-AI nights came to 6.4% with 4 hits; the audience carried over from last nights falls with them, so a little under that.
   - **What's left of the leak:** resources loaded from files still climbed about 10 a night (413 to 808 in 12 short canned nights) and memory as the night opens 2 to 3 MB a night (242 to 300 MB): do they level off (art and sounds loaded the first time something new happens)? And the soak's slow frames grew batch by batch (53 to 190 per 30 nights) as the bar aged (night 14 to 230): still under 0.1%, but something grows with a bar's history (its save?).
   - **Customers invented ahead, thrown away** (Stage 7's leftover): 14 of 41 in 3 real-AI nights, too old (an hour) or their name taken.
   - **Picking again later in the visit** (regulars who remember): moments are picked as a regular sits down; a card played on them or a big moment could pick again, so a card about an ex brings back the break-up mid-visit. Read whether the picks have gone stale by the time the talk gets there; only built if they have.
- **Settled, nothing to do:** the callback line holds at 0.38 (every score over 0.40 kept, under 0.35 turned down; of the 7 nearest, read by hand, one turned down was fair and one kept was a word echo); embeddings earn their keep (with them off, callbacks were mostly one word echoed); the AI 1.7 to 2.3 seconds a call all night; every minimized night stayed off the screen.

**Questions for the user:**
- **Q3, "said too often":** read the late-night lines it throws away, then either let the check forget older lines (if the lines are fine) or tell the AI what's been said (if it really repeats). Recommended: read first, a night's notes, as the fix depends on which it is.
- **Q5, the casting photos:** look at the pictures and the scores before deciding. Recommended: after 1 and 2, as faces are off by default.
- **The next long run:** when to run it (overnight, `tools/overnight.sh` with its blocks brought up to date for 4's checks). Recommended: after 1, so it reads Stage 4's fix too.

## Future ideas and improvements

### Issues
(none currently)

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
