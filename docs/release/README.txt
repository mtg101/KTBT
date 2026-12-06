KOREAN TENT BAR TROPES (KTBT)
Version {version}

A Korean tent bar (pojangmacha) at night, as a reality show. The night runs
itself; you're the show's PD: the camera, the cards you plant, the edit.


ABOUT THE AI: PLEASE READ FIRST
-------------------------------

1. You need AI tools to play it as it's meant.
   The customers, the owner and their talk are written as you play by an AI
   model running on your own PC, through Ollama (free, ollama.com). Nothing is
   sent anywhere: it all stays on your machine. It wants a graphics card with
   about 10 GB of memory (NVIDIA tested), and about 6 GB of disk for the
   models.

   Without them, the game runs in offline mode: pre-written customers and
   talk, no AI. It works on any PC, but it's the lesser game.

2. AI was used to make it.
   The code was written with an AI coding assistant (Claude Code). Some of
   the art (the faces, and backgrounds before they were pixelated) came from an
   image model. In the game, an AI writes what everyone says.


WHAT YOUR PC NEEDS
------------------

Minimum:      Windows 10 or 11 (64-bit), a 4-core processor, 16 GB of RAM,
              an NVIDIA graphics card with 10 GB of video memory (an RTX 3080
              or similar), 7 GB of disk (the game 0.3 GB, the AI models 6 GB).
Recommended:  an 8-core processor, 32 GB of RAM, an NVIDIA graphics card with
              12 GB (an RTX 3080 Ti, 4070 or better), an SSD.
              (Tested on an i9-9900K, 48 GB and an RTX 3080 Ti.)
Offline mode: any 64-bit Windows PC with 4 GB of RAM and a graphics card that
              runs Vulkan or DirectX 12.
Faces (optional): ComfyUI and 9 GB more disk; on a card under 12 GB, about
              8 GB more RAM while they're made.


SETTING UP THE AI
-----------------

1. Install Ollama from https://ollama.com and start it.
2. In a terminal (Command Prompt), get the two models:
       ollama pull llama3.1:8b
       ollama pull embeddinggemma
   (about 5 GB and 0.6 GB.)
3. Start KTBT.exe. The game finds Ollama by itself; if it doesn't answer,
   the night plays in offline mode, and the game's notes say why.

Optional extras (only for those who want to tinker; the game is complete
without them): faces drawn for each customer (ComfyUI and about 9 GB of
models), and spoken voices (MOSS-TTS-Nano). Setting these up isn't covered
in this version.


PLAYING
-------

Run KTBT.exe. Keep KTBT.pck and the ffmpeg folder beside it (ffmpeg makes the
clips you can share). Your bars, notes and settings are kept in
%APPDATA%\Godot\app_userdata\KTBT.


LICENCES
--------

The code is GPL 3 (LICENSE.txt). The art, sounds and writing are CC BY-SA 4.0
(LICENSE-ASSETS.md, which lists every asset and where it came from).
ffmpeg is GPL (ffmpeg\LICENSE.txt). Built with Godot (MIT).
The AI models aren't included: each comes with its own licence when you pull
it (Llama 3.1: the Llama 3.1 Community License; "Built with Llama").

The source: {source}
