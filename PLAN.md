# KTBT: Plan

What's left to build for [KTBT](CONCEPT.md). Only what's left goes here: when something's built, it moves to [DEVLOG.md](DEVLOG.md) (and how it works, to CONCEPT.md), and a part-built item keeps only what's still to do. AI quirks are in [LLM-TUNING.md](LLM-TUNING.md).

## Where it's at

The main game is built. From here it's tuning: a long run (`tools/overnight.sh`), its numbers read, small fixes, and again, until new ideas come. The next real work is pretending to release it (below).

## The tuning loop

What the last runs left to look at (the overnight run of 6 Dec, and the checks after it; what was fixed is in the DEVLOG):

- **One AI call running on for minutes** (6 Dec): a captions call (the TV captions written ahead) ran 120 seconds in Ollama before the game gave up, every call queued behind it waited up to 100 seconds, and the batch stopped as the AI had stopped answering (overnight, the slowest call was once 69 seconds). Look at that call's prompt and reply length; perhaps a cap on its reply's length (Ollama's num_predict), or a shorter wait for calls nobody's standing at the tarp for.
- **The name tags kept apart, to see on screen:** tested, but not yet looked at in the game: the next run with stills (it opens in front: when the user's away).
- **The casting photos scored low** (Stage 3): with faces on, every regular's best 0.04 to 0.19, none over the 0.30 that's clean enough (1 Dec: 4 of 8 over 0.30). Look at the pictures before the next faces work (faces are off by default).
- **The next long run's checks** (each batch's summary adds them up night by night):
   - **The ratings, stepped down** (Stage 6): aim 6 to 6.5% on average with a hit one night in 7 to 10, and seasons not going straight up the ladder (overnight: 10.4% with 8 hits in 16). Re-scored, the 40 real-AI nights came to 6.4% with 4 hits; the audience carried over falls with them, so a little under that.
   - **Lines thrown away** (Stage 4): 3 whole nights threw away 5.3% of calls, said too often 0.3% (overnight: 16.7% and 12.8%). Hold over many nights, and late in them?
   - **What's left of the leak:** resources loaded from files still climbed about 10 a night (413 to 808 in 12 short canned nights) and memory as the night opens 2 to 3 MB a night: do they level off? And the soak's slow frames grew as the bar aged (53 to 190 per 30 nights, still under 0.1%): something grows with a bar's history (its save?).
   - **Customers invented ahead, thrown away** (Stage 7): 14 of 41 in 3 real-AI nights, too old (an hour) or their name taken.
   - **Picking again later in the visit** (regulars who remember): a card played on a regular, or a big moment, could pick their moments again (a card about an ex bringing back the break-up mid-visit). Read whether the picks have gone stale by the time the talk gets there; only built if they have.
- **Settled, nothing to do:** the callback line holds at 0.38; embeddings earn their keep (with them off, callbacks were mostly one word echoed).

## Next: pretending to release it

On **itch.io** (the user's choice, 6 Dec): everything a real release needs, done as if for real, short of making it public. The page stays a **draft** (itch's default: only we and anyone with its secret link see it, and nobody can download it), or **restricted** if a tester or two should play it (download keys; never in itch's search or browse). Everything written for it lives in `docs/release/`, so it's reviewed like anything else.

**Open about the AI, both ways, everywhere** (the user, 6 Dec). Two things to say plainly, not tucked away:
- **Made with AI:** the code was written with an AI coding assistant (Claude Code), the faces and some art came from an image model, and an AI writes the customers' talk as you play. The pixel art drawn in code, the sounds (made from recipes) and the music arrangements to be checked one by one, so the page says only what's true of each.
- **It needs AI tools to play:** an AI runs on your own PC: Ollama and a model of about 5 GB to download (the faces optional: ComfyUI and about 9 GB more), a graphics card with about 10 GB, or offline mode with the canned talk. Nothing's sent anywhere.

Where it's said: the **first line** of the page's description (before any feature), itch's **Generative AI disclosure** (yes: graphics, text and dialogue, code; itch asks it of every project), the system requirements, the download's README, a game screen that checks for Ollama before the first night, every post (and each community's rules on AI read before posting: many subreddits ban AI-made work), and the trailer's end card.

### The stages

Claude's order, smallest and most telling first:

1. **A test export** (Windows): Godot 4.7.2's export templates, a preset (`export_presets.cfg`), the binary-tokens option tried, ffmpeg beside it; the exported game run on this PC through a short autoplay batch, minimized. It shows what breaks outside the editor (paths into `res://`, the tools the game calls, where the logs go).
2. **What a player's PC needs**, measured, not guessed: the game's memory and video memory from the night stats (about 400 MB and 200 MB), Ollama's model on the card (llama3.1 8B about 5.3 GB, the embeddings 0.7 GB), the voices on the CPU (about 900 MB), the faces (optional, ComfyUI and about 9 GB). Out of it, minimum and recommended specs, with offline mode as what runs anywhere.
3. **The AI on a player's PC:** a screen before the first night that checks for Ollama and the model, and says plainly what to install and pull if they're missing (with offline mode one click away); the download's README says the same. NobodyWho (the model inside the game) a trial of its own after, as it'd change what a player downloads.
4. **The licences for what ships:** each model's own (Llama 3.1's Community License: "Built with Llama" and its licence alongside; Ollama MIT; the faces' models thought Apache 2.0), ffmpeg's (GPL), the fonts', in LICENSE-ASSETS and the download; the source linked (GitHub).
5. **Screenshots and the cover:**
   - **A screenshot mode:** the PD's panels hidden at a key, so a still is just the tent.
   - **Six moments at 1920 × 1080:** a full house in the rain, a TV caption mid-pop, a reaction ("충격!"), the 3am diary, the "Previously on…" card, the PD's desk mid-choice (one with the controls showing, so it's clear what you do).
   - **The cover** at 630 × 500 (itch's 315:250; it's what shows in itch's lists, so the name readable at half size), and a banner for the page's top, from the title and loading art. Each image under 3 MB.
   - Taken with `--stills` and `--ai=canned` or a real-AI night: it opens in front, so asked first or kept for when the user's away.
6. **The videos:**
   - **A trailer, 45 to 60 seconds**, as a K-drama teaser (the show's TV moments' look: letterboxed, title cards slammed in): the tarp going up, customers ducking in, captions popping, a big moment, the diary, the title card; one of our own arrangements under it and the game's stings. Ends on two cards: "The customers are written by an AI running on your PC" and the title.
   - **Short clips, 10 to 20 seconds**, one moment each, also cut 9:16 for phones (the share video already makes clips: `bar/share.gd`, ffmpeg).
   - **Two or three GIFs** for the page and posts (under the page's width, a few MB).
   - Recorded from real nights (the recorder's frames need the window in front: asked first, or overnight), cut with ffmpeg by a script in `tools/` so it can be made again after the game changes. itch only embeds a video from YouTube or Vimeo, so for the pretend release the trailer stays a file (see the questions).
7. **The page's words** (`docs/release/page.md`), then the page itself:
   - **The pitch, one line**, the description opening with the AI (above), then what it is: a Korean tent bar at night, as a reality show; you're the PD, not the owner.
   - **What you do**, as bullets: the camera, plant cards, write-ins, pins, the edit; regulars who remember you; Korean TV captions; the owner's 3am diary; seasons and ratings; Hangul explained on hover.
   - **System requirements; how to install** (the game, then Ollama and the model, step by step); **offline mode**; **credits and licences** (GPL 3 code, CC BY-SA art and writing, the models'); **the source** on GitHub.
   - **itch's fields:** classification Game, kind Downloadable, Windows, genre Simulation, about 10 tags (simulation, management, pixel art, Korean, AI, procedural, narrative, cozy, reality TV, Godot), the AI disclosure, free with donations allowed (as a pretend), its custom colours in the game's palette.
   - First a mockup of the whole page (`docs/mockups/`, in itch's layout and the game's colours) to react to; then the real draft page on itch, filled in by the user (the account's theirs) from the reviewed words.
8. **The upload:** `butler` (itch's command-line uploader) pushing the export to a `windows` channel (`butler push <folder> <user>/<game>:windows --userversion <version>`), so each new build only sends what changed. A `tools/release.py` that exports, zips the README and licences in, checks the version and pushes; `--dry-run` first (`butler push-preview`). The version from the game (the title screen shows it). Logging butler in (an itch API key) is the user's, once.
9. **Social media, drafted not posted** (`docs/release/posts.md`): an itch devlog post for the launch; a thread for Bluesky and Mastodon (#gamedev #godot #ScreenshotSaturday); Reddit (r/godot's showcase, r/IndieDev, r/pixelart for the art; each one's AI rules first); short vertical clips for TikTok, YouTube Shorts and Instagram. A plan for the weeks around a launch: a few teasers before (a clip a week), launch day, a devlog after with what changed. Each post shows the AI line, or links to it.
10. **A release checklist** (`docs/release/checklist.md`), gone through once for real: the tests pass, the export runs on this PC, the download's README and licences are in, the page reads right in the draft preview (desktop and phone), the screenshots and cover are in, the AI disclosure is set, the links work, a restricted key tried from a second account or browser. The last box, "make it public", stays unticked.
11. **A first night for someone new** (after the page, or before if a tester's to play it): a guided first episode, the producer explaining one control per beat (the desk, cards, pins, spins, the edit suite). Mocked up first.

**Questions for the user:**
- **An itch account:** do you have one, and is the page to be under it? Recommended: yes, your own account, the page left as a draft: it costs nothing, and it's the only way to see itch's real preview. Claude writes everything; you paste it in and log butler in.
- **The name on the page:** "KTBT", "Korean Tent Bar Tropes", or a new one? Recommended: Korean Tent Bar Tropes, with KTBT as the short name: the letters alone say nothing in itch's lists.
- **The trailer on YouTube or Vimeo:** itch only embeds those. Recommended: keep it a file for the pretend release, and upload it (unlisted) only when it's for real: putting it on YouTube is already publishing.
- **Price:** recommended free with donations allowed: it's a pretend, and it suits an open-source game whose players have to install an AI.
- **Where to start:** recommended, the test export (1): it's the smallest, and the rest builds on it. The page's words (7) can be drafted alongside, as they don't need the export.

### Notes for the release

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
- **A store page we never make public?** Answered (6 Dec): itch.io, the page left a draft (see the stages above).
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

## Future ideas and improvements

### Issues
(none currently)
