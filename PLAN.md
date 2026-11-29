# KTBT: Plan

What's left to build for [KTBT](CONCEPT.md). Only what's left goes here: when something's built, it moves to [DEVLOG.md](DEVLOG.md) (and how it works, to CONCEPT.md), and a part-built item keeps only what's still to do. AI quirks are in [LLM-TUNING.md](LLM-TUNING.md).

## Next stages

### Sound

**The focus: the PD's mixing desk** (29 Nov). Steps 1 to 3 are the shortest road to it; the rest of the sound catch-up waits until after.

- **How sounds are made:** working from [SOUND.md](SOUND.md)'s checklist (what's silent or borrows a sting, and the sound each wants, by step). How: each sound a recipe of the kit (`sound/synth.gd`) in its own file (`opening_sounds.gd`, `card_sounds.gd`, `tv_sounds.gd`...), listed in `sound/sound_list.gd`, mixed in the cue table (`sound/cues.gd`: a new card, caption, reaction or night event can't come in without a sound), and checked by its numbers (`tools/export_sounds.gd`, then `tools/check_sounds.py`: Claude can't hear the VM). No listening rounds (29 Nov): you flag any that sound wrong while playing. Still made in code; recordings later (Future ideas). Every step: tests, stats, every sound logged, docs, any Hangul on screen explained on hover.
  1. **Enough music to pick from** (the start of varying the music): there's Arirang under the night and three songs as reactions (Happy Birthday, the Can-can, the Mountain King: `sound/tunes.gd`, played with `Music.over`). Each tune gets a `mood` in TUNES (the desk groups its picks by it; the three already there tagged too: birthday, chaos, sneaky), and ten new moods, a public-domain tune for each, arranged in code (in batches, a few tunes a chat):
     - **sad:** Saeya saeya (folk lament), for a confession
     - **warm:** Doraji taryeong (folk), a cosy moment, a regular back
     - **late night:** Chopin's Nocturne Op. 9 No. 2, the 2am lull
     - **rush:** Flight of the Bumblebee (Rimsky-Korsakov), the cat's theft, a kitchen panic
     - **bright:** Spring from Vivaldi's Four Seasons, a pair hitting it off
     - **tense:** Danse macabre (Saint-Saëns), a standoff, a secret about to come out
     - **heartfelt:** Pachelbel's Canon in D, a reunion, a proposal, the tearful bit
     - **showdown:** Mars from Holst's The Planets (1914–16; public domain in the UK and EU since 2005, published 1921), the bill fight, a rival walking in
     - **triumphant:** the William Tell overture's finale (Rossini), a win, the ratings' peak
     - **lullaby:** Brahms' Lullaby, someone dozing face-down on the counter
  2. **The soundboard's missing sounds:** the sad trombone (also wanted by the ladder, later), and boing remade as the 띠용 spring. The crow's 까악, the ding and the old boing are already there.
  3. **The PD at the mixing desk:**
    - **Picking the music (BGM 선곡):** the music under a moment chosen from the desk (sad piano under a confession, a comic tune under the cat's theft).
    - **The soundboard (효과음):** a few buttons on the desk for K-TV's effects (a crow's 까악 for an awkward silence, a ding, a boing, a sad trombone), over the moment, the counter now and then noticing.

**After the desk** (the rest of the catch-up, in this order):

- **The rest of sounds that sound like what they are** (the opening, the theme, every card and every caption and reaction have their own now):
   - **Two cards that want more than a one-off:** the phone ringing until their line picks it up (it rings three times now, whenever they answer); the noraebang louder each time their door opens (a few plays through the moment), on a real public-domain tune (with varying the music).
   - **The old shared stings remade** in K-TV's way: the dun-dun-DUN as an orchestra hit (boing's 띠용 comes with the desk; and the other four shared ones looked at again: siren, whoosh, sparkle, ding, pop, nyang).
   - **The screens' sounds** (SOUND.md, "The rest of the night"): the ladder (a fanfare up a rung, a sad trombone down one), the ratings at 3am (a drumroll and the reveal), the minute ratings (a rising blip for a bump, a chime at the night's peak), the diary (a page turning, the stamp's thunk, a click for each polaroid), the Dalbam posts' notification blips, the viewers' comments' tick, the casting photos' clicks, the edit's ticking clock and click, the edit suite's tape-deck clicks, pinning a line and the write-ins (a click, a stamp).
- **Background sounds updated:** rain that sounds like rain (the weather's loops remade with the kit: drizzle, a downpour drumming on the tarp and running off its edge, wind gusting, snow's hush), and a busier night (footsteps arriving and leaving, an umbrella shaken off, the tarp's flap, people going by talking; chopsticks, glasses, a ladle in the pot, pans; the cat's purr and chirp; closing up at 3am: stools stacked, the tarp coming down).
- **Varying the music:** the rest of the public-domain tunes Korean TV uses (step 1 makes the first few), arranged in code: folk songs (Doraji taryeong, Milyang and Jindo Arirang, Ganggang-sullae, Saeya saeya) and the classical pieces variety shows love (Flight of the Bumblebee for a rush, a Chopin nocturne at 2am, Vivaldi). Only compositions in the public domain, arranged by us: never a show's own music or anyone's recording.
  - **sound test**
    - need a new menu for testing liek this

### Saves

- **Older saves kept up to date, the rest of it:** the refactor's step 6 put every upgrade in one place (`scripts/save/save_upgrades.gd`), but two things are left. Upgrade by the save's `version` (`save_store.gd`'s VERSION has been 1 since the start, and nothing reads it) rather than by what's missing. And fill in whatever a new feature needs: a bar from before the cat still has none (`visit.gd`: "bars saved before cats have none, for now").

### The PD

(The PD's mixing desk is under Sound, as the end of its steps 1 to 3.)

- **PD's screens (stepping in and the setup).** Both are just a list of stuff now; neither gets opened (the edit suite never, 26–28 Nov).
  - **A better layout for both:** laid out as an edit bay and a production meeting rather than a list, the choices grouped, what's picked at a glance.
  - **More of the show's setup:** choosing more than the rung: the niece or nephew, the season's length, the content setting, perhaps the owner's kind or the bar's look (good for sandbox play, and makes testing a feature easier).
  - **Booking a guest (섭외, 특별출연):** before the night (on the step-in screen, and a new bar's setup), the PD asks someone to come: a regular they'd like back, or a made-up celebrity cameo in disguise. Their turning up is a game fact; never a real person.
  - **Pins and the edit paying off on the night:** a pinned line a small bump on the ratings and a "clip"; at 3am a one-click choice of the editors' cut or yours, before the full suite the next day.
  - **The next-episode teaser (다음 회 예고):** at 3am, a teaser cut from tonight (the writers' or the PD's pick of moments, a line of the AI's over it), now and then a bait teaser (낚시 예고) that misleads on purpose; the next night's "Previously on…" pays it off or owns up to the troll.
- **PD: the camera deciding what airs, and leads.** A big moment the camera's on gets the full caption, TV box and bump; off camera it still happens, "caught on the B-cam", a little smaller (doing nothing stays fine). Leads on the desk: things worth watching, from what the game already knows (a card in play, a regular's thread, a pair hitting it off, last night's cliffhanger due), as hints for the camera and the cards. **Viewer requests:** the live chat (on the phone stream) or the comments and board (higher up) ask for things during the night ("show the cat!!", "ask her about the ring"), as leads to follow or ignore, never goals; one followed gets the viewers' cheer in the 3am comments.

### Tooling

- **VM disk full keeps costing us time:** still happening (29 Nov: the session disk `/sessions` 100% full, 82 MB free of 9.8 GB). It's 57 old chats' session folders, which belong to another user in the VM, so Claude can't read or delete them from inside. The VM's main disk (`/tmp`) still had 2.9 GB free, which is why START-HERE's keep-it-in-`/tmp` rule keeps the tests running. The fix is on the PC, between chats: quit Claude, delete the VM's session-data disk file (`sessiondata.vhdx` on Windows, according to other users' GitHub reports, not an official page; some needed a PC restart too), then restart. Your project folders aren't touched. No setting or reset button for it found yet.

## Future ideas and improvements

### Richer play

- **Weather that changes:** one weather at 6pm today; it could change during the night (rain setting in after midnight), the sound and visuals fading across.
- **Videos:**
  - if we can take pics... why not a video clip?
  - can be social media or the TV show using it
- **My fave tropes:** I'm creating a tropey Korean game... I know some tropes I want to hear!
  - repeating words: chijeu chijeu, gogi gogi, etc
  - ye jeon-ha / ma-ma (sarcasm in a tent bar :)
  - myers briggs (and other astrology ;)
  - everyone is welcome - Midnight Diner style - doesn't matter who you are what you do, everyone is welcome
  - probably all similar updates so wait until I've got a list not just a few items before asking for it
- **Finishing basics of Seasons and the platform ladder:**
  - **The niece or nephew, higher up:** they film the phone stream (in the prompts as who's behind the camera); when the show moves up they go with it, a junior PD at the channel, then the show's PD on TV, and the prompts should say so (on the channel and TV, it's "the channel's camera" and "the show's camera crew" for now).
  - **The channels' history, told:** the side panel's The show lists every channel the show's been on; the diary, "Previously on…" and the title screen could tell it too ("three seasons on 달빛TV"), and "Previously on…"'s card could show the channel (the loading screen does).
  - **The season on TV:** the new season's premiere opening with "Previously on…" over the whole last season (the AI's, from the season page's rows), and the seasons in the diary book (each season's page between its episodes).
- **Finishing basics of Customers coming in together:**
  - **Threes and fours:** three nurses off a night shift, a team after a hoesik; waiting for three stools or squeezing in; a three-way bill fight.
  - **Greeted and ordering together, sometimes:** the owner greets a pair with one welcome ("two of you tonight?"), and one orders for both ("two somaek and the pajeon to share", one line, both served), the game deciding when; the sharing moments (pouring for each other, ssam) made for them.
  - **The story:** who came in with whom in the diary and "Previously on…".
    - hmm doesn't this already happen?
  - **Speaking for the right person:** in a three- or four-way chat, small models are likelier to write someone else's line, or a whole exchange: the checks that strip "Name:" and cut off second lines should know every name in the chat.
  - **Drinking too much:** past three or four bottles, someone dozes face-down on the counter (the owner drapes something over them), someone heartbroken makes the 2am call to an ex (술김에?! on TV), and one of a pair piggybacks the other home. Drunkenness played for drama, so alongside 
- **Tuning the seasons/ladder:** going down the ladder nearly never happens. We want it cozy, but we already have it so you can't 'die' in the game. So we should have shows having bad runs and being able to drop down. Can use simulated runs but real testing mean leaving the GPU spinning for hours...

### Presentation

- **Recordings instead of made-in-code sounds** (once the made-in-code ones have settled how the sounds work, sound step 1's kit): CC0 recordings and real arrangements of the public-domain tunes (Kenney's packs, Musopen), each cue using a recording when there is one and its made-in-code sound otherwise; every file in LICENSE-ASSETS.md.
- **Instant replay (리플레이):** a moment played again slowed and zoomed, "다시 보기" on screen, as variety shows do with a great reaction.
  - and the classic triple-mwoya moments
- **Voices:** characters speak their lines, a setting choosing **off**, **babble**, **system voices** or **AI voices**; the game picks each voice from facts it owns (gender, age, mood).
  - **Babble (first):** Animal Crossing-style syllables per word, pitched and paced per character (deeper and slower for an old ajusshi, quicker when nervous), from a few CC0 sounds. No AI, runs anywhere.
  - **System voices:** Godot's built-in text-to-speech with Windows' voices: robotic, but no setup; a quick test of whether speech adds anything, and a fallback.
  - **AI voices:** a local text-to-speech service beside Ollama, on the CPU so it doesn't fight the LLM: **Kokoro** (82M, Apache-2.0, good quality) or **Piper** (fast, GPL-3.0 engine, voices with their own licences). Check first how they say Korean names and words.
**popout windows** 
  - be able to popout chat or who's here or other info windows into their own windows you can resize
  - let's the PD set up their control desk how they like :)



### Pretending to release it

- **Local AI**
  - You need a GFX card to play this game - just you need it for AI not raytracing
  - Can we include the local AI models as part of the install?
    - Or we have to explain it in docs with fallback modes?
    - Ollama plus model... COmfyUI plus model... I mena.. ti's all opensource?
- **A first night for someone new:** a guided first episode, the producer explaining one control per beat (the desk, cards, pins, spins, the edit suite).
- **how do we make the release files?**
  - I guess Godot has a way of packing things up?
    - is it complied or still scripts on the gamers laptop?
  - if this wasn't all opensource copyleft - how would I protect myself from someone downloading my car?
- **A store page, as if for real:**
  - **The overview:** a one-line pitch ("Coffee Talk with soju: a Korean tent bar where every customer is invented by an AI, and every night is an episode"), short and long descriptions, features as bullets (AI customers with memories, regulars who come back, Korean TV captions, the owner's diary, Hangul names, offline mode), tags.
  - **Screenshots:** five or six moments at full resolution: a full house in the rain, a TV caption mid-pop, a reaction ("충격!"), the 3am diary, the "Previously on…" card, the title screen; perhaps a screenshot mode with the panels hidden.
  - **A promo video:** a 30–60 second K-drama-teaser cut: the tarp going up, customers ducking in, captions popping, a big moment, the diary, the title card; Arirang (or another of our arrangements) under it, and the game's stings.
  - **The rest:** a cover and a banner (from the title and loading art), a GIF or two, system requirements (an NVIDIA GPU with about 10GB, or offline mode), what the AI does and doesn't do (it runs on your machine; nothing's sent anywhere), credits, licences, a press kit.
  - **Being open about the AI:** the page says plainly that a local AI model writes the characters and the game was built with AI help.
- **A store page we never make public?**
  - can we sign up for Steam or itch.io and make a game page, and preview it
  - then never actually publish?
  - or maybe do for free?
