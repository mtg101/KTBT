# The itch.io page: what goes in each field

For the itch.io page (PLAN: pretending to release it). Each heading is a field on the page's **Edit game** screen, in the order itch shows them. The description is also in [page.html](page.html): open it in a browser, select all, copy, and paste into itch's description box, and the headings and lists come across.

## Title

Korean Tent Bar Tropes

## Short description or tagline

A Korean tent bar at night, as a reality show. An AI on your own PC invents every customer; you're the show's producer.

## Classification · Kind of project · Release status

Games · Downloadable · In development

## Pricing

No payments. (Free; "No payments" keeps the download button plain. Donations can be switched on later.)

## Uploads

Done by `tools/release.py` (the `windows` channel). Tick **Windows** if itch hasn't.

## Description

*(As in page.html. The same words here, to review.)*

**Made with AI, and played with AI: please read this first.**
Everyone in the bar, and everything they say, is written as you play by an AI model running on your own PC (through Ollama, free: nothing is sent anywhere). To play it as it's meant you need to install Ollama and download about 6 GB of models, and a graphics card with about 10 GB of memory helps. Without them, it runs in offline mode with pre-written customers: playable anywhere, but the lesser game.
AI was used to make it too: the code was written with an AI coding assistant (Claude Code), including the code that makes the sounds and plays the music (arrangements of public-domain pieces); the faces and some of the art came from an image model, pixelated.

**Every night is an episode.**
It's 6pm on a Seoul side street. The tarp goes up, the odeng pot steams, and a pojangmacha (포장마차, a Korean tent bar) opens for the night. Salarymen fleeing a company dinner, nurses off a night shift, someone newly dumped drinking alone, maybe a chaebol heir in disguise: they duck in under the plastic, order soju and tteokbokki, and pour their hearts out to the owner, an ajumma or ajusshi who has seen it all.

You don't run the bar. You're the PD of the reality show filming it.

**What you do**
- **Point the camera.** Whoever you follow gets the airtime: a customer, the owner, or the cat.
- **Play plant cards.** A regular rung and asked down, a sudden downpour, the power going out, a word from the show's made-up sponsor, and watch the night bend around them.
- **Write in.** Two a night: a cue card, an interview question, a text someone gets. The AI answers in character.
- **Score it.** Put music under the moment from the mixing desk, fire sound effects, pin the lines that matter.
- **Cut the episode.** At 3am, choose the big moments, give the captions their spin, and see how the ratings land.

**What makes it a show**
- Customers invented fresh every night, each with a look, a Korean name and a reason to be there.
- Regulars who come back as themselves, remember what was said last time, and get to know each other.
- Korean TV captions popping up over the big moments ("충격!"), faces slapped on, stings and all.
- Instant replays with K-TV's camera tropes: the slow-motion first bite, the freeze frame, the reaction box.
- The owner's 3am diary, and the customers' posts about their night.
- Seasons of eight episodes, from a phone stream up to network TV, if the ratings hold.
- Every Korean word explained on hover: the menu, the terms of address (oppa, eonni, imo…), the captions.

**Download and install**
It takes about ten minutes, most of it the AI's download.
1. **Download KTBT** for Windows (below) and unzip it anywhere. Keep KTBT.exe, KTBT.pck and the ffmpeg folder together.
2. **Install Ollama** from ollama.com (free). It runs in the background, with an icon by the clock.
3. **Get the two AI models:** open Command Prompt and type `ollama pull llama3.1:8b` (about 5 GB), then `ollama pull embeddinggemma` (about 0.6 GB).
4. **Run KTBT.exe.** Windows may say "Windows protected your PC", as the game isn't signed by a company: click **More info**, then **Run anyway**.
5. **Start a new bar** on the title screen. The AI invents its owner, and the first night opens.
If Ollama isn't running, the game plays in offline mode, and says so in the top bar. Your bars, settings and the game's notes (for when something goes wrong) are in %APPDATA%\Godot\app_userdata\KTBT.

**What your PC needs**
- Windows 10 or 11, 64-bit.
- With the AI: an NVIDIA graphics card with about 10 GB of memory, 16 GB of RAM, and about 7 GB of disk (the game and the models).
- Offline mode: any PC that runs Godot 4 games.
*(About: still to be measured on other PCs.)*

**Open source**
The code is GPL 3 and the art, sounds and writing CC BY-SA 4.0: the whole game is on GitHub (link below), to read, change and share.

**About this version**
A first look, still being tuned. Windows only for now.

## Genre

Simulation

## Tags

simulation, management, pixel-art, korean, ai, procedural-generation, narrative, cozy, singleplayer, godot

## AI generation disclosure

**Yes.** Ticked: **Graphics** (the faces and some art from an image model), **Text and dialogue** (the AI writes the characters' talk as you play), **Code** (written with an AI coding assistant). Not sound or music: no audio AI made any of it. The sounds are recipes in code and the music arrangements of public-domain pieces in code; that code was written with the AI assistant, which **Code** covers, and the description says so. *(Claude's understanding of the form: check the boxes as itch shows them.)*

## App store links · Custom noun

Leave empty.

## Community

Comments: on (players will hit setup problems: they'll say so there).

## Visibility & access

**Draft.** Leave it.

## Details (the right-hand column)

- **Cover image:** `docs/release/cover.png` (630 × 500). *(To make, from the full-size screenshots.)*
- **The page's look** (**Edit theme**, at the top of the page when you view it): **Banner** `docs/release/banner.png`; **Background** `docs/release/background.png`, not repeated, fixed, at the bottom; **colours** (a late-night bar, dark): BG #0f1020 (the night), BG 2 #1a1b33 (the text's column, the tent in shadow), Text #efe6d2 (the speech bubbles' paper), Link #f2c14a (the sign's yellow); under More options, Button #c8443a (the tarp's red), Button text #fff5e6, Border #2a2b45; font Lato at Medium (the banner carries the pixel title); Screenshots in the Sidebar. Both made by `tools/art/itch_art.py` from a still of a real night (the banner's to be remade from a full-size one).
- **Gameplay video or trailer:** the trailer's YouTube link. *(To make.)*
- **Screenshots:** `docs/release/screenshots/`. *(To make.)*

## Links (at the end of the description)

- Source code: the GitHub repository.
- Setting up Ollama: https://ollama.com
