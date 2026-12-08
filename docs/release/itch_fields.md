# The itch.io page's wording, field by field

The wording for KTBT's itch.io page, one section per field of itch's **Edit game** page, in its order: where the words are edited. `python tools/release.py --page` writes each field that's pasted into a file of its own in `docs/release/itch/`; everything else about the release, with the page piece by piece, is [RELEASE.md](RELEASE.md). Each heading's bracket says what kind of field it is: [text] plain, [rich] formatted, [set] a choice, [image] a picture. `{source}` becomes the GitHub link.

## Title [text]

Korean Tent Bar Tropes

## Short description or tagline [text]

A Korean tent bar at night, as a reality show. An AI on your own PC invents every customer; you're the show's producer.

## Classification, kind, release status, pricing [set]

- Classification: **Games**
- Kind of project: **Downloadable**
- Release status: **In development**
- Pricing: **$0 or Donate** (payments set up on the account, 8 Dec: collected by itch.io, paid out to PayPal)

## Uploads: the Windows file's display name [text]

Korean Tent Bar Tropes for Windows (64-bit)

## Uploads: its settings [set]

- Click the pencil by the upload (it came from butler, the `windows` channel) and paste the display name above.
- Tick **Windows** if it isn't already.

## Download & install instructions [rich]

**Before you play: set up the AI** (about ten minutes, most of it downloading)
1. **Install Ollama** from [ollama.com](https://ollama.com). It's free, and runs quietly in the background.
2. **Get the two AI models:** open Command Prompt and type `ollama pull llama3.1:8b` (about 5 GB), then `ollama pull embeddinggemma` (about 0.6 GB).
3. **Download the game** below and unzip it anywhere. Keep everything in the folder together.
4. **Run KTBT.exe.** Windows may say "Windows protected your PC", because the game isn't signed by a company: click **More info**, then **Run anyway**.
5. **Start a new bar** on the title screen. The AI invents its owner, and the first night opens.

**No suitable graphics card, or no Ollama?** The game plays in offline mode, with pre-written customers, and says so at the top of the screen.
**Something not working?** Tell us in the comments. The game's notes are in %APPDATA%\Godot\app_userdata\KTBT\logs.

## Description [rich]

**Made with AI, played with AI.** Everyone in the bar, and everything they say, is written as you play by an AI running on your own PC: you'll need to install Ollama (free) and download about 6 GB of AI models (the steps are just above the download button). Nothing is sent anywhere. AI helped make it too: the code was written with an AI coding assistant, the faces and some of the art came from an image model, and the voices from text-to-speech models.

**Every night is an episode.**
It's 6pm on a Seoul side street. The tarp goes up, the odeng pot steams, and a pojangmacha (포장마차, a Korean tent bar) opens for the night. Salarymen fleeing a company dinner, nurses off a night shift, someone newly dumped drinking alone, maybe a chaebol heir in disguise: they duck in under the plastic, order soju and tteokbokki, and pour their hearts out to the owner, an ajumma or ajusshi who has seen it all.

You don't run the bar. You're the PD of the reality show filming it.

**What you do**
- **Point the camera.** Whoever you follow gets the airtime: a customer, the owner, or the cat.
- **Play plant cards.** A regular rung and asked down, a sudden downpour, the power going out, a word from the show's made-up sponsor: then watch the night bend around them.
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

**What your PC needs**
- **Minimum:** Windows 10 or 11 (64-bit), a 4-core processor, 16 GB of RAM, an NVIDIA graphics card with 10 GB of video memory (an RTX 3080 or similar), and 7 GB of disk (the game 0.3 GB, the AI models 6 GB).
- **Recommended:** an 8-core processor, 32 GB of RAM, an NVIDIA graphics card with 12 GB (an RTX 3080 Ti, 4070 or better), and an SSD. Tested on an i9-9900K, 48 GB and an RTX 3080 Ti.
- **Offline mode** (pre-written customers, no AI): any 64-bit Windows PC with 4 GB of RAM and a graphics card that runs Vulkan or DirectX 12.
- **Faces of their own** (optional, off at first): ComfyUI and 9 GB more disk; on a card under 12 GB, about 8 GB more RAM while they're made.

**Open source**
The code is GPL 3, and the art, sounds and writing are CC BY-SA 4.0: [the whole game is on GitHub]({source}), to read, change and share. The music is our own arrangements of public-domain pieces, and the sound effects are made in code. Made with [Godot](https://godotengine.org); the AI runs on [Ollama](https://ollama.com).

**About this version**
A first look, still being tuned. Windows only for now.

## Genre [set]

Simulation (not Other)

## Tags [text]

management, pixel-art, korean, procedural-generation, narrative, cozy, singleplayer, godot, reality-tv, atmospheric

## AI generation disclosure [set]

- Does it contain the results of generative AI? **Yes**
- Tick all four: **Graphics** (the faces and some art), **Sounds** (the voices: text-to-speech models), **Text & Dialog** (the AI writes the characters as you play), **Code** (written with an AI coding assistant).
- Statement of AI usage: see the next field.

## Statement of AI usage [text]

Made deliberately with AI, to learn how it works. The code was vibe-coded with Claude Code. As you play, a local LLM (Llama 3.1 8B, through Ollama) writes every customer and everything they say, with local embeddings for what the regulars remember. The faces and some of the art came from a local image model (FLUX.2 Klein), then pixelated; the voices from local text-to-speech (Kokoro and MOSS-TTS-Nano). It all runs on your own PC: nothing is sent anywhere.

## Community, visibility [set]

- Community: **Comments** (players stuck on setup will say so there).
- Visibility & access: **Draft**, until it's for real.

## Cover image [image]

itch/cover.png | 630 × 500 | The title screen.

## Gameplay video or trailer [text]

https://youtu.be/qlis-Cl-lgQ

## Screenshots [image]

itch/screenshot_1.png to screenshot_5.png | 1920 × 1080 | From a new bar's first night, full size (7 Dec): what each shows is in RELEASE.md.

## Theme: colours [set]

Click **Edit theme** at the top of the page (when viewing it), then:
- BG: `#0f1020` (the night)
- BG 2: `#1a1b33` (the text's column: the tent in shadow)
- Text: `#efe6d2` (the speech bubbles' paper)
- Link: `#f2c14a` (the sign's yellow)
- Under the colours' More options: Headers `#f2c14a` (the sign's yellow, as the links), Buttons `#c8443a` (the tarp's red), BG2 Alpha left full. (No button text or border colour on itch's form.)
- Font: **Lato**, size **Large**. Screenshots: **Auto**.

## Theme: banner [image]

itch/banner.png | 960 × 329 | The title, smooth, over a real night at the bar (made by tools/art/itch_art.py). Align: Center.

## Theme: background [image]

itch/background.png | 1920 × 1080 | The street at night, dimmed, its edges fading into the BG colour (#0f1020). Repeat: off. Align: Center. Fixed: ticked.
