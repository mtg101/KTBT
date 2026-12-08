# KTBT: Korean Tent Bar Tropes

![Korean Tent Bar Tropes](docs/release/itch/banner.png)

**A Korean tent bar at night, as a reality show.** An AI on your own PC invents every customer and writes everything they say; you're the producer of the show filming it.

[**Preview the itch.io page**](https://mtg101.itch.io/ktbt?secret=aX1S2afsqir5sNKy0IPLVxUT8rU) (a draft for now: this is its preview link) · [**Watch the trailer**](https://youtu.be/_BlR9lDSKo4) · [**Everything in detail**](ABOUT.md)

[![The trailer](https://img.youtube.com/vi/_BlR9lDSKo4/hqdefault.jpg)](https://youtu.be/_BlR9lDSKo4)

## Made with AI, played with AI

- **Playing it:** a local language model (Llama 3.1 8B through [Ollama](https://ollama.com), free) writes the customers, the owner and every line as you play, on your own PC; nothing is sent anywhere. It wants a graphics card with about 10 GB. Without one, offline mode plays with pre-written customers.
- **Making it:** the code was vibe-coded with [Claude](https://claude.ai); the faces and some of the art came from a local image model, pixelated; the voices from local text-to-speech. How, in [ABOUT.md](ABOUT.md#ai-usage).

## What you do

It's 6pm on a Seoul side street. The tarp goes up, and a pojangmacha (포장마차) opens for the night: salarymen fleeing a company dinner, nurses off a night shift, someone newly dumped drinking alone. You don't run the bar: you're the PD.

- **Point the camera:** whoever you follow gets the airtime.
- **Play plant cards:** a regular rung and asked down, a downpour, the power going out.
- **Write in:** a cue card or an interview question, answered in character.
- **Score it:** music under the moment, sound effects, pins on the lines that matter.
- **Cut the episode** at 3am, and see how the ratings land, season by season.

| | |
|---|---|
| ![A big moment: the owner's caption and face](docs/release/itch/screenshot_1.png) | ![A regular buys the whole counter a round](docs/release/itch/screenshot_2.png) |
| ![The first bite, replayed](docs/release/itch/screenshot_3.png) | ![The owner's 3am diary](docs/release/itch/screenshot_5.png) |

## Playing it

| | Minimum | Recommended |
|---|---|---|
| **System** | Windows 10 or 11, 64-bit | the same |
| **Processor** | 4 cores | 8 cores |
| **Memory** | 16 GB | 32 GB |
| **Graphics** | NVIDIA, 10 GB (RTX 3080 or similar) | NVIDIA, 12 GB (RTX 3080 Ti, 4070 or better) |
| **Disk** | 7 GB (the game 0.3 GB, the AI models 6 GB) | the same, on an SSD |

Offline mode (pre-written customers, no AI) runs on any 64-bit Windows PC with 4 GB and a Vulkan or DirectX 12 card. The faces are optional: ComfyUI and 9 GB more.

Download it from [itch.io](https://mtg101.itch.io/ktbt?secret=aX1S2afsqir5sNKy0IPLVxUT8rU) (Windows; the page is a draft, so through its preview link for now), install Ollama, and pull the two models (`ollama pull llama3.1:8b`, `ollama pull embeddinggemma`): the page's install instructions go step by step.

## Building it

Godot 4.7, GDScript. Set up the toolchain with [TOOLCHAIN.md](TOOLCHAIN.md), open the project in Godot and press F5; [ABOUT.md](ABOUT.md#running-it) has the rest (offline mode, the AI settings, autoplay). There are 1416 automated tests: `python tools/run_tests.py` ([TESTS.md](TESTS.md)).

## Documents

| File | What's in it |
|---|---|
| [ABOUT.md](ABOUT.md) | Everything in detail: what's in the game, running it, the files, the AI usage, the credits |
| [CONCEPT.md](CONCEPT.md) | The game concept, characters, K-drama style guide, saving and loading |
| [CHANGELOG.md](CHANGELOG.md) | Every version, with its release notes |
| [PLAN.md](PLAN.md) | What's next |
| [docs/release/RELEASE.md](docs/release/RELEASE.md) | The release in one place: the itch.io page and everything on it, the download, the trailer, the socials |
| [DEVLOG.md](DEVLOG.md) | A dated record of what's been done and why |
| [ARCHITECTURE.md](ARCHITECTURE.md) | How the code is laid out, and which file does what |
| [TOOLCHAIN.md](TOOLCHAIN.md) | Setting up Godot, Ollama and the local model on Windows |
| [TESTS.md](TESTS.md) | How it's tested |
| [LLM-TUNING.md](LLM-TUNING.md) | The local model's quirks, and how they're handled |
| [ART.md](ART.md) · [SOUND.md](SOUND.md) | The art direction, and the sound |

## Licence

Free and open source: the code is [GPL 3](LICENSE), the art, sound, writing and docs [CC BY-SA 4.0](LICENSE-ASSETS.md). Made with [Godot](https://godotengine.org) (MIT).
