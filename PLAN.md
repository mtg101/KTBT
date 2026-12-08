# KTBT: Plan

What's left to build for [KTBT](CONCEPT.md). Only what's left goes here: when something's built, it moves to [DEVLOG.md](DEVLOG.md) (and how it works, to CONCEPT.md), and a part-built item keeps only what's still to do. AI quirks are in [LLM-TUNING.md](LLM-TUNING.md).

## Releasing it: what's left

Pretending to release it on itch.io, done as if for real short of making it public. Everything about it as it stands (the page and its link, every piece on it, the download, the trailer, the socials) is in [docs/release/RELEASE.md](docs/release/RELEASE.md); what's done, in the DEVLOG (6 and 7 Dec: the test export, the page filled in on the draft, the first build up with butler, the trailer on YouTube, the screenshots at full size, the PC requirements listed).

1. [The AI on a player's PC](#1-the-ai-on-a-players-pc): a screen that checks for Ollama; the voices and faces in an export.
2. [PC requirements, measured](#2-pc-requirements-measured): the listed numbers checked on a smaller card.
3. [The licences](#3-the-licences): each model's, ffmpeg's and the fonts' in the download.
4. [Putting out v0.1.0](#4-putting-out-v010): its GitHub release, the build on itch as 0.1.0, a devlog post, and payments for donations.
5. [The itch page's look](#5-the-itch-pages-look): the banner's title, the background that repeats as you scroll, the theme's colours; done with v0.1.0.
6. [Social media](#6-social-media): the posts drafted, not posted.
7. [The release checklist](#7-the-release-checklist): gone through once for real.
8. [A first night for someone new](#8-a-first-night-for-someone-new): a guided first episode.

After it: [the tuning loop](#the-tuning-loop) and [future ideas](#future-ideas-and-improvements).

### 1. The AI on a player's PC

- **A screen before the first night** that checks for Ollama and the model, and says plainly what to install and pull if they're missing, with offline mode one click away (the download's README and the page's install instructions say the same already).
- **The voices won't start in an export:** MOSS is found through `res://tools/moss_path.txt` and started with `res://tools/voices_server.py`, and neither is in the pack (nor would be on a player's PC). Not seen in the test export's night, as voices only speak with Reading pauses on. Ship the server beside the game and find MOSS as Ollama is found, or say the voices need it.
- **The faces the same:** ComfyUI's path is `res://tools/comfyui_path.txt` (the workflows are in the pack). Off by default.
- **Tried still:** the exported game on a PC without the tools; the binary tokens (on) against plain scripts for load time; a video made by the exported game (ffmpeg beside it).
- **NobodyWho** (the model inside the game) a trial of its own after, as it'd change what a player downloads (notes below).

### 2. PC requirements, measured

The minimum and recommended specs are listed (RELEASE.md's page, the download's README, the GitHub README: 16 GB and a 10 GB NVIDIA card, or 32 GB and 12 GB), worked out from the night stats and this PC (i9-9900K, 48 GB, RTX 3080 Ti). Left: a night's peak RAM and video memory with Ollama loaded (a release build reads the RAM as 0: Performance's static memory is only counted in debug builds, so the process's own memory instead, or a debug export), the game on a 10 GB card or with the model squeezed (Ollama's `num_gpu`) to see 10 GB holds without stutter, and on 4 cores. Then the numbers corrected wherever they're written, and the page's files remade (`python tools/release.py --page`).

### 3. The licences

Each model's own (Llama 3.1's Community License: "Built with Llama" and its licence alongside; Ollama MIT; the faces' models thought Apache 2.0), ffmpeg's (GPL), the fonts', in LICENSE-ASSETS and the download.

### 4. Putting out v0.1.0

The version's in the game (8 Dec: the title screen and the menu, from project.godot) with its notes in CHANGELOG.md. Held (the user, 8 Dec: "not yet - I've got some more bits to fix this morning"): fixes before it goes out go into v0.1.0's notes, and its `RELEASED` day becomes the day it does. Then, each changing something outside the repo, so on the user's say-so:
- **The GitHub release:** a tag `v0.1.0` on the commit that has it, and a release with CHANGELOG's notes (`gh release create v0.1.0 --title "v0.1.0: early access" --notes-file <the entry>`); the game's version links to it, and it 404s until it's there.
- **The build on itch as 0.1.0:** `python tools/release.py` pushes it, butler's version `0.1.0` (the one there now is `2026-12-06-ec753da+changes`).
- **itch's release status:** "In development" now; itch's own list has no "early access", so it stays, with the version saying it.
- **A devlog post on itch** for the release (the user, 8 Dec): itch's own Devlog tab on the page, drafted from CHANGELOG's v0.1.0 notes and `docs/release/posts.md`'s launch post; posted when the release is.
- **Payments, for donations** (the user, 8 Dec): "$0 or donate" needs payments set up on the account first (RELEASE.md). itch's account settings: Payment, a PayPal or Stripe account to be paid out to, and itch's tax form; then the page's pricing from "No payments" to "$0 or donate", and itch's revenue share (10% by default, any amount down to 0) chosen. **Question:** collected by itch and paid out later, or paid straight to you? *Recommended: collected by itch, paid out to PayPal*: the simplest to set up, and itch handles the sales tax; yours to do, as it's your account and your details.

### 5. The itch page's look

Seen on the draft (8 Dec, the user), to put right when v0.1.0 goes out:
- **The banner's title is blocky:** `tools/art/itch_art.py` draws it in the pixel font (Galmuri) and scales it up, as the trailer's cards were. **Question:** redraw it smooth, as the trailer's cards now are (Malgun Gothic, gold, a soft shadow)? *Recommended: yes*: it matches the game's own screens and the trailer, and the pixel look stays in the picture under it.
- **The background repeats as you scroll:** its Repeat is set to Both, so it tiles down the page, the street over and over. itch's theme editor has Repeat, Align and a **Fixed** box (the user's screenshot, 8 Dec): Fixed keeps it still behind the page as it scrolls. **Question:** Repeat off and Fixed ticked, with the picture remade so its edges fade into the page's colour? *Recommended: yes*: the street stays put at the screen's foot as you read, as on a 1080-high screen it fills it; on a taller one the faded edge meets the plain colour with no seam. (`itch_art.py` makes it; RELEASE.md's step 23 then says which settings.)
- **The theme's colours aren't RELEASE.md's:** the editor shows BG `#5a0f0f`, BG 2 `#000000`, Text `#ffffff`, Link `#0484d1` (itch's own, it seems), not step 20's navy, cream and gold. Set them again (and the More options ones) and save. The font's Lato now (the user, 8 Dec).
- **If wanted, with it:** real moving footage of a night for the trailer (ffmpeg's window capture sees Godot's Vulkan window as black, so the desktop captured at the window's place instead).

### 6. Social media

Drafted, not posted (`docs/release/posts.md`): an itch devlog post for the launch; a thread for Bluesky and Mastodon (#gamedev #godot #ScreenshotSaturday); Reddit (r/godot's showcase, r/IndieDev, r/pixelart for the art; each one's AI rules first); short vertical clips for TikTok, YouTube Shorts and Instagram. A plan for the weeks around a launch: a few teasers before (a clip a week), launch day, a devlog after with what changed. Each post shows the AI line, or links to it. The accounts go in RELEASE.md's table as they're made.

### 7. The release checklist

`docs/release/checklist.md`, gone through once for real: the tests pass, the export runs on this PC, the download's README and licences are in, the page reads right in the draft preview (desktop and phone), the screenshots and cover are in, the AI disclosure is set, the links work, a restricted key tried from a second account or browser (restricted: download keys, never in itch's search). The last box, "make it public", stays unticked.

### 8. A first night for someone new

A guided first episode, the producer explaining one control per beat (the desk, cards, pins, spins, the edit suite). Mocked up first; before the page goes public, or sooner if a tester's to play it.

### Notes for the release

- **Less than 12gb gpu ram:**
  - we've been tuning for my 12gig 3080ti, but not everyone has that
  - we can say 'min 10 gigs' or something reasonable (this is an AI driven game)
  - but it also has to not stutter things while running in the bg watching netflix on that 10gig card
  - the voices run on the CPU (Kokoro), so they cost the card nothing; on this PC they cost the game nothing (the trial, 3 Dec: 2.8× real time with Ollama writing, frame times unchanged, about 900 MB of RAM); a slower CPU still to see
  - the faces' text encoder on a smaller card: on the CPU below 10.6 GB (`BOTH_ON_CARD_GB`: the card's size, then its free memory once Ollama's let go; DEVLOG 1 Dec), and what it costs  a slower PC in time and RAM (below)
  - **The LLM inside the game: NobodyWho** (the user heard of it, 4 Dec): a Godot plugin that runs the model in the game itself through llama.cpp (GGUF models, as Ollama's are), so players wouldn't install and run Ollama alongside. It has embeddings too (the regulars' memories use Ollama's now). Licence EUPL-1.2, a weak copyleft: changes to the plugin itself must be shared, which sits with the game's GPL-3. To look at: whether it keeps up with what Ollama gives us (llama3.1:8b and the embeddings model on the GPU, a reply given up on and asked again, the warm-up as the title opens, the faces taking turns with it for the GPU), how it'd fit `ai/ollama_client.gd` (one client swapped for another, the canned AI still offline), and what a player's download becomes (the game plus a model file, no Ollama).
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

## Where it's at

The main game is built. From here it's tuning: a long run (`tools/overnight.sh`), its numbers read, small fixes, and again, until new ideas come. Alongside, pretending to release it (above).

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

## Future ideas and improvements

### Issues
(none currently)

### The title screen
- **Its backdrop in the style of the real bars** (the user, 8 Dec: "in the future we should consider making the opening screen gfx in the style of the real in-game bars"). The title screen and the loading screen draw their own simple tent in code (`ui/loading_screen.gd`: flat shapes, rays, sparkles), not the pixel art of the bars you play (`tools/art/tent.py`, the street, the people, lit by the light shader). Draw it as a real bar instead: a tent and street in the game's pixel art, perhaps the last bar played or a made-up one, its bulbs lit, people at the counter, keeping the layout as it is now (the logo top left, the pitch lower left, New bar and Your bars lower right, the TV captions above the tent).

### The download
- **The songs compressed** (the user, 8 Dec: compression's fine for a game). About 30 MB of the 49 MB pack is the songs (Arirang, Doraji, the classical pieces) as plain WAV samples; compressed they'd be a few MB. They're rendered from recipes like every sound (`tools/export_sounds.gd`), so either import the songs compressed (Godot's QOA) or render them to Ogg Vorbis, and `test_sound_files.gd` then checks them against the recipe within a tolerance rather than sample for sample. The short sounds stay plain WAV. ffmpeg stays the full build (the user, 8 Dec).
- **An installer** in place of the zip, one day: one that puts the game in place, adds a Start menu entry and an uninstaller, and could help set up Ollama and its model (today the players' README walks them through it).
