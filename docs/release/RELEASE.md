# Releasing KTBT: everything in one place

The release as it stands: where everything is, what's on the itch.io page and where each piece comes from, the download, the trailer and the socials. What's still to do is in [PLAN.md](../../PLAN.md#releasing-it-whats-left); what was done, and when, in the [DEVLOG](../../DEVLOG.md).

## Where it is

| What | Where |
|---|---|
| **The itch.io page** | https://mtg101.itch.io/ktbt: a **draft**, so at this address only you see it, logged in to itch; anyone else gets "not found" |
| **Its preview link** (itch's secret URL for a draft) | https://mtg101.itch.io/ktbt?secret=aX1S2afsqir5sNKy0IPLVxUT8rU: anyone with it sees the page; it's the link in the GitHub README |
| **Editing it** | itch.io › Dashboard › Korean Tent Bar Tropes › **Edit game** (the theme: **View page**, then **Edit theme**) |
| **The trailer** | https://youtu.be/qlis-Cl-lgQ, on your YouTube channel (public), shown on the itch page |
| **The source** | https://github.com/mtg101/KTBT |
| **The download on itch** | butler's `windows` channel: build #2620142, version `2026-12-06-ec753da+changes` (6 Dec; before versions: the next push is 0.1.0) |
| **butler** (itch's uploader) | `tools/butler/butler.exe`, logged in to your itch account once by hand; the page it uploads to in `tools/itch_target.txt` (neither is in git) |

## Versions

The version is project.godot's (`application/config/version`): **v0.1.0, early access** (8 December 2026). Every version's release notes are in [CHANGELOG.md](../../CHANGELOG.md), newest first, and each one's on GitHub's Releases page too (https://github.com/mtg101/KTBT/releases), its tag `v<number>`. The game shows its version under the title screen's bars and at the foot of the menu; hovering says when it was released, clicking opens its GitHub release. `tools/release.py` stamps it on the download (the README's "Version 0.1.0 (the day, the commit)") and gives butler the number.

**Numbering** (the user, 8 Dec): `0.minor.fix`. The first number stays 0 (probably for good); the second goes up when a version has new features (the third back to 0: 0.2.0); the third for a version that's only fixes (0.1.1). Until a version's put out, what's done goes into its notes as they stand (v0.1.0's take this morning's fixes), and `RELEASED` is the day it actually goes out. Once out, the next change starts the next number.

A new version: the number in project.godot, `RELEASED` and `STAGE` in `scripts/rules/version.gd`, its notes at the top of CHANGELOG.md (`test_version.gd` checks the three agree), then the GitHub release and the build pushed.

## Decided

- **Windows now, Linux later, no Mac** (8 Dec). Linux is a future item (PLAN's Future ideas: Other platforms). macOS is off the table: an app that isn't notarized by Apple opens only after a warning the player has to get past (right-click › Open), and notarizing needs a paid Apple Developer account ($99 a year); there's no Mac here to test on either. Godot could export it, so it can be looked at again if that changes.
- **itch.io, your own account**, the page a draft until it's for real. Claude writes everything; you paste it in and log butler in.
- **The name:** Korean Tent Bar Tropes, with KTBT as the short name; the page's address `ktbt`.
- **Free, with donations** (8 Dec): "$0 or Donate", the payments collected by itch.io and paid out to PayPal; itch's share left at 10%. Set up on the account (Publisher › Get started, the tax interview, Seller settings).
- **The trailer on your YouTube**, uploaded by you; itch shows it from there.
- **Open about the AI, both ways, everywhere:** that AI was used to make it (the code, the faces and some of the art, the voices), and that it needs AI tools on your own PC to play (Ollama and about 6 GB of models, or offline mode). It's said in the description's first line, itch's AI disclosure and statement, the PC requirements, the install instructions, the download's README, the trailer's end card, and every post.

## The itch page, piece by piece

Every field of itch's **Edit game** page, top to bottom, and what's in it. The words are edited in [itch_fields.md](itch_fields.md); `python tools/release.py --page` writes each field to be pasted into a file of its own in [itch/](itch/), linked below. To fill a field in again: for a **text file**, open it, Ctrl+A, Ctrl+C, and paste into the field; for an **.html file**, click the **`<>`** button at the left of itch's box toolbar first, paste, then click **`<>`** again.

### Edit game

1. **Title:** Korean Tent Bar Tropes.
2. **Short description or tagline:** [01_short_description.txt](itch/01_short_description.txt).
3. **Classification:** Games. **Kind of project:** Downloadable. **Release status:** In development.
4. **Pricing:** $0 or Donate.
5. **Uploads:** the `windows` channel's zip (from butler). Its display name (**Change display name**): [02_upload_display_name.txt](itch/02_upload_display_name.txt). Executable, Windows ticked.
6. **Cover image** (top right): [cover.png](itch/cover.png), 630 × 500: the title screen.
7. **Gameplay video or trailer:** [07_trailer_link.txt](itch/07_trailer_link.txt) (the YouTube link).
8. **Screenshots**, all five at 1920 × 1080, from a new bar's first night (7 Dec):
   - [screenshot_1.png](itch/screenshot_1.png): a big moment, the owner's caption and face ("비상!").
   - [screenshot_2.png](itch/screenshot_2.png): a regular buys the whole counter a round ("한 턱 쏜다!").
   - [screenshot_3.png](itch/screenshot_3.png): the first bite, replayed.
   - [screenshot_4.png](itch/screenshot_4.png): the outtakes.
   - [screenshot_5.png](itch/screenshot_5.png): the owner's 3am diary.
9. **Description:** [03_description.html](itch/03_description.html) (delete what's in the box first): the AI first, the pitch, what you do, what makes it a show, what your PC needs, open source, about this version.
10. **Genre:** Simulation.
11. **Tags:** [04_tags.txt](itch/04_tags.txt), each typed in, Enter after each.
12. **AI generation disclosure:** Yes, all four ticked: Graphics, Sounds, Text & Dialog, Code.
13. **Statement of AI usage:** [05_ai_statement.txt](itch/05_ai_statement.txt).
14. **App store links** and **Custom noun:** empty.
15. **Download & install instructions:** [06_download_install_instructions.html](itch/06_download_install_instructions.html): Ollama, the two models, offline mode.
16. **Community:** Comments.
17. **Visibility & access:** Draft.
18. **Save.**

### Edit theme

19. **View page**, then **Edit theme** at the top.
20. **Colours:** BG `#0f1020`, BG 2 `#1a1b33`, Text `#efe6d2`, Link `#f2c14a`. Under the colours' **More options…** (the form's fields, 8 Dec): Headers `#f2c14a`, Buttons `#c8443a`, BG2 Alpha left full. Under the text's **More options…**: Header font, Default font.
21. **Font:** Lato. **Size:** Large. **Screenshots:** Auto.
22. **Banner:** [banner.png](itch/banner.png), 960 × 329: the title (smooth, as the game's screens) over a rainy night at the bar. **Align:** Center.
23. **Background:** [background.png](itch/background.png), 1920 × 1080: the street at night, dimmed, its edges fading into the BG colour. **Repeat:** off (not Both). **Align:** Center. **Fixed:** ticked (it stays put as the page scrolls).
24. **Save.**

The pictures are made by `tools/art/itch_art.py` from the game's stills (`--still` for the banner, `--cover`, `--shots`; the autoplay crew's badge painted out); the GitHub README shows the banner and four of the screenshots too.

## The download

What a player gets, made by `python tools/release.py` (it exports the game headless, packs it and uploads it with butler; `--dry-run` packs without uploading):

- `KTBT.exe` and `KTBT.pck`: the game (Godot's "Windows Desktop" export, `export_presets.cfg`).
- `ffmpeg/`: for the clips players can share, with its licence.
- `README.txt`: [the players' README](README.txt): the AI first, what your PC needs, setting up Ollama, the licences, the source; the version filled in.
- `LICENSE.txt` and `LICENSE-ASSETS.md`.

A new build goes up on the same `windows` channel, so the page keeps its display name and settings; `butler status` (which release.py runs after) shows what's up.

## The trailer

49 seconds, `build/trailer/ktbt_trailer.mp4` (not in git), cut by `python tools/trailer.py` from a real night's full-size stills and two clips the game shared, the game's Ganggangsullae under it. On YouTube at the link above. Its sound was fixed on 8 Dec (the rain's hiss, the stings too loud, the music jumping back, brought to -14 LUFS): the new cut's to go up in place of the one there (PLAN).

## Socials

None posted yet: the posts are drafted first (PLAN), each carrying the AI line, and each community's rules on AI read before posting (many subreddits ban AI-made work).

| Where | Account | Plan |
|---|---|---|
| itch.io devlog | the page's own (its Devlog tab) | a launch post, then one with what changed |
| YouTube | your channel (the trailer's on it) | Shorts: short vertical clips |
| Bluesky, Mastodon | not chosen yet | a thread (#gamedev #godot #ScreenshotSaturday) |
| Reddit | not chosen yet | r/godot's showcase, r/IndieDev, r/pixelart (for the art) |
| TikTok, Instagram | not chosen yet | short vertical clips |

As accounts are made, their names go in this table.

## Background: how a Godot game is released (5 Dec)

- **Packing it up:** Godot's own export: the export templates for 4.7.2 (the engine built without the editor) and a "Windows Desktop" preset give `KTBT.exe` and `KTBT.pck`, the pack holding every script, scene, picture and sound. Linux and Mac are presets of their own. Nothing to install for the player but what the game itself needs beside it (Ollama and its model, ComfyUI for faces, ffmpeg for videos).
- **Compiled or scripts?** Scripts. GDScript isn't compiled to machine code: the export keeps it as text or as "binary tokens" (pre-parsed, smaller and quicker to load; KTBT's on), which a free tool (gdsdecomp) turns back into readable scripts. The pack can be encrypted, but only by building Godot's export templates yourself, and the key's inside the .exe, so it slows a copier down rather than stops them.
- **Protecting it, if it weren't open:** mostly you can't, technically (Unity and Unreal games are decompiled all the time too). What protects a game is the law and the store: copyright is yours automatically, a store takes down a copy on a DMCA notice, and the name and look can be a trade mark. People mostly don't copy because it's yours that gets the updates, the reviews and the community.
- **Being open, as KTBT is:** the code's GPL 3 and the art and writing CC BY-SA 4.0, so anyone may copy it, change it and even sell it, as long as they keep the same licences, say where it came from, and share their source. That can't be taken back for what's already out. What stays yours: the name KTBT (licences don't grant trade marks), being the original, and anything you write later under another licence.
- **For a store:** itch.io and Steam both take GPL games. Steam's own SDK (achievements, the overlay) isn't GPL, so a GPL game using it needs an exception written into its licence: KTBT doesn't need it. The source is linked (GitHub) and the licence files are in the download.
