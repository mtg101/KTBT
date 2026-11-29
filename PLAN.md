# KTBT: Plan

What's left to build for [KTBT](CONCEPT.md). Only what's left goes here: when something's built, it moves to [DEVLOG.md](DEVLOG.md) (and how it works, to CONCEPT.md), and a part-built item keeps only what's still to do. AI quirks are in [LLM-TUNING.md](LLM-TUNING.md).

## Next stages

### Small things

- **Timestamps on Claude's replies in chat,** and more frequent progress updates.
- **No stats button at the end of the night:** it's not needed; take it out.

### Sound

- **Sound has fallen behind: the catch-up.** In this order, working down [SOUND.md](SOUND.md)'s checklist (what's silent, what borrows a sting, and the sound each wants, by step), on top of the cue table and the mix (`scripts/sound/cues.gd`: a new sound is an entry there and one made in `Ambience.make`; a new card, caption, reaction or night event can't come in without one); step 1 first, and the rest is mostly content; then the PD's mixing desk (under The PD, below) is built on it. Still made in code (recordings later, under Future ideas). Every step: tests, stats, every sound logged, docs; any Hangul on screen explained on hover.
  1. **Sounds that sound like what they are.** Tonight's are blips (a ding for a phone call, a whoosh for the power cut), and even the new click is a tick. Each wants to be recognisable with your eyes shut, as the cars going past already are. In this order:
     - **a. A kit, and a way to listen.** (1) Making moves out of `ambience.gd` (664 lines, and set to treble) into `scripts/sound/synth.gd`: the building blocks real sounds are made of, so each new one is a short recipe: a plucked string (Karplus-Strong: the gayageum, pizzicato, a harp), bells and chimes (FM: phones, a till, a gong, a quiz's ding-dong), a voice's vowels (formants: a gasp, an "oh?", a crow's 까악, a tipsy singer), noise shaped and filtered (rain, a shutter, a tarp snapping, whispers), a buzzing motor (a phone vibrating on wood), a little sequencer (notes to a tune, for ringtones and jingles), and places to hear it from: through a phone's speaker, on a TV, across the street, in the tent. (2) **A sound test** (Options → Sound test, the start of the PD's soundboard at the mixing desk): every sound by group with a play button, what it's for and its Hangul explained on hover, so you can listen to them all in a minute. (3) **Every sound written out as a WAV** (`tools/export_sounds`, Godot headless, into `reports/sounds/`), so you can play them in Windows, and Claude, who can't hear the VM, checks each one's length, loudness, pitch and rhythm in Python against what it's meant to be (a phone's buzz at about 200Hz in 0.4s pulses, rain with no gaps, a jingle's notes in time). A round of you listening and saying what's off, after each of b to d. Everything stays made in code while we work out how the sounds work (decided 29 Nov); recordings come later (Future ideas), so each sound is found by its name alone, and a recording can take its place without anything else changing.
     - **b. Opening the bar** (the first thing you hear): the loading screen as a scene in sound under its captions. A new bar: the tarp unrolled and snapping taut, the poles clanking, the plastic stools set out, the generator pulled into life and humming, the bulbs clicking on one by one (each a tink and a buzz), the gas ring's click-click-whoomp, the broth poured into the odeng pot and coming to the boil, the sign's neon buzzing on; the crew's captions too (a camera's shutter for each casting photo, meows for the cat auditions, typing for the subtitle team). Reopening: shorter (the tarp unzipped, the lights, the pot on). Then **the show's own theme** (an original jingle of about six seconds, brass and drums, the same every night so it's the show's) under the series opener and "Previously on…"'s title card; a two-second bumper of it in and out of the 3am screens.
     - **c. The PD's cards,** each its own sound in the scene, besides its caption's sting (a `"sound"` on its entry in `rules/plants.gd`, played as it's played), and the card slapped down on the desk: **a phone** ringing (a made-up ringtone through a phone's speaker, the phone buzzing on the counter, until their line picks it up: then the clack of it answered); **a text** (a double buzz on the table and a made-up message chime; **a text from…** the same, a different chime); **send in a regular** (a dial, the ringback's long tones, answered); **make it rain** (a gust, the first heavy drops on the tarp, then the rain); **wild weather** (a thunder crack and its roll, the tarp snapping, the sign rattling); **the power** (a breaker's clunk and the hum, fridge and sizzle cut dead: real silence; then the bulbs' flicker buzzing back and the fridge shuddering on); **noraebang** (a song drifting across the street: a public-domain tune on a cheap karaoke backing, a tipsy voice singing it off-key in vowels, muffled by the distance, louder each time their door opens, the karaoke machine's score fanfare and a cheer at the end); **breaking news** (the bulletin's dum-de-dum: timpani and a brass stab, an original motif on a TV's speaker, a teletype ticking under it); the ex walking past (one heavy piano chord, a heartbeat, time slowing), the chaebol (a big car's deep horn, its engine pulling up, the door's thunk), Joseon (a gayageum's sweep and a gong), gossip (a gasp, whispers), the quiz (a ding-dong, a ticking clock), the hidden camera (sneaky pizzicato), the penalty (a gong, a forehead flick's ttak!), the blind date (a heartbeat's flutter, a harp), the mission (a spy riff), the round (bottles set down along the counter, caps popping), small world (a double ding), the cue card (a flick, a marker's squeak), the interview (the tent falling away, a camera's beep), the first snow (a soft chime, the street hushing), and the sponsor (a made-up jingle for each of the five sponsors). Nothing that's anyone's real ringtone, message sound, news theme or jingle.
     - **d. The TV pops:** the captions' and reactions' stings (SOUND.md's "wants"), made with the same kit in K-TV's way: the dun-dun-DUN as an orchestra hit, the 띠용 spring, a heartbeat for 두근두근, a crow's 까악 for an awkward silence, a punch's thwack for a roast, a harp for warm, one cricket for the quiet, a boxing bell for a bill fight, a shutter for closing, a till's ka-ching, a handbell for last orders, fanfares (a regular's, a bigger founding one, the ladder's, a sad trombone down a rung), the ratings' drumroll at 3am.
  2. **Background sounds updated:** rain that sounds like rain (the weather's loops remade with the kit: drizzle, a downpour drumming on the tarp and running off its edge, wind gusting, snow's hush), and a busier night (footsteps arriving and leaving, an umbrella shaken off, the tarp's flap, people going by talking; chopsticks, glasses, a ladle in the pot, pans; the cat's purr and chirp; closing up at 3am: stools stacked, the tarp coming down).
  3. **Music that can be interrupted:** the music under the night can stop for another tune and hand back after (a crossfade), as one system for songs as reactions and the PD's picks.
     - **Songs as reactions:** an event cueing its own tune, not just a change of background: Happy Birthday, something sinister, the Can-can.
  4. **Varying the music:** more public-domain tunes Korean TV uses, arranged in code: folk songs (Doraji taryeong, Milyang and Jindo Arirang, Ganggang-sullae, Saeya saeya) and the classical pieces variety shows love (Flight of the Bumblebee for a rush, a Chopin nocturne at 2am, Vivaldi, the Can-can). Only compositions in the public domain, arranged by us: never a show's own music or anyone's recording.

### The PD

- **PD's screens (stepping in and the setup).** Both are just a list of stuff now; neither gets opened (the edit suite never, 26–28 Nov).
  - **A better layout for both:** laid out as an edit bay and a production meeting rather than a list, the choices grouped, what's picked at a glance.
  - **More of the show's setup:** choosing more than the rung: the niece or nephew, the season's length, the content setting, perhaps the owner's kind or the bar's look (good for sandbox play, and makes testing a feature easier).
  - **Booking a guest (섭외, 특별출연):** before the night (on the step-in screen, and a new bar's setup), the PD asks someone to come: a regular they'd like back, or a made-up celebrity cameo in disguise. Their turning up is a game fact; never a real person.
  - **Pins and the edit paying off on the night:** a pinned line a small bump on the ratings and a "clip"; at 3am a one-click choice of the editors' cut or yours, before the full suite the next day.
  - **The next-episode teaser (다음 회 예고):** at 3am, a teaser cut from tonight (the writers' or the PD's pick of moments, a line of the AI's over it), now and then a bait teaser (낚시 예고) that misleads on purpose; the next night's "Previously on…" pays it off or owns up to the troll.
- **PD: the camera deciding what airs, and leads.** A big moment the camera's on gets the full caption, TV box and bump; off camera it still happens, "caught on the B-cam", a little smaller (doing nothing stays fine). Leads on the desk: things worth watching, from what the game already knows (a card in play, a regular's thread, a pair hitting it off, last night's cliffhanger due), as hints for the camera and the cards. **Viewer requests:** the live chat (on the phone stream) or the comments and board (higher up) ask for things during the night ("show the cat!!", "ask her about the ring"), as leads to follow or ignore, never goals; one followed gets the viewers' cheer in the 3am comments.
- **The PD at the mixing desk** (after sound steps 1 to 4):
  - **Picking the music (BGM 선곡):** the music under a moment chosen from the desk (sad piano under a confession, a comic tune under the cat's theft).
  - **The soundboard (효과음):** a few buttons on the desk for K-TV's effects (a crow's 까악 for an awkward silence, a ding, a boing, a sad trombone), over the moment, the counter now and then noticing.

### Tooling

- **VM disk full keeps costing us time:**
  - How do I fix that? Setting in the desktop app? Get it to clean up? Give it more space? SOme fle or folder I can delete manually?

## Future ideas and improvements

### Richer play

- **Weather that changes:** one weather at 6pm today; it could change during the night (rain setting in after midnight), the sound and visuals fading across.
- **Videos:**
  - if we can take pics... why not a video clip?
  - can be social media or the TV show using it
- **My fave tropes:** I'm creating a tropey Korean game... I know some tropes I want to hear!
  - repeating words: chijeu chijeu, gogi gogi gogi, etc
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
  - **Speaking for the right person:** in a three- or four-way chat, small models are likelier to write someone else's line, or a whole exchange: the checks that strip "Name:" and cut off second lines should know every name in the chat.
- **Story and people:**
  - **Drama incidents and story arcs:** K-drama beats: a confession at the counter, a drunk sent home in a taxi, a breakup at the next table, the owner's secret slowly coming out, redevelopers threatening to tear the tent down. A light **drama director** picks a beat for the night (a game fact) and the AI writes it. Over many nights, **long-term relationships**: a regular moving away, a romance at the counter, an old friend falling out with the owner.
  - **Cliffhangers the night can answer, more often:** the first recaps ended on questions no night can answer ("other"). Watch HIGHLIGHTS and THE STORY; if it persists, steer the recap prompt to the kinds on the list.
  - **Cliffhangers about what's said (a stage of its own):** "will she finally confess?", "will he quit?", "is the secret out?": the AI judges after a conversation whether it was answered (like the TV reaction check), with a check and tests for each kind.
  - **Drinking too much (with a content setting first):** past three or four bottles, someone dozes face-down on the counter (the owner drapes something over them), someone heartbroken makes the 2am call to an ex (술김에?! on TV), and one of a pair piggybacks the other home. Drunkenness played for drama, so alongside 
  - **Calendar, holidays and events:** Korean occasions from the date (`rules/seasons.gd`: Seollal, Chuseok, Christmas, 11/11...) as game facts shaping who turns up, what they order and what they talk about; and any occasion a line mentions checked against tonight's date (19 Nov: Chuseok came up in November).
  - **Types of people:**
    - **Where people are from:** a home town as a game fact (Seoul, Busan, Daegu, Jeju, a village in Jeolla…) shaping how they talk: Busan's blunt, warm Gyeongsang satoori as flavour in fluent English (the odd "mwo-kko?", a gruffer rhythm), not broken English. Ties into the things that stick.
    - **Non-Korean visitors:** tourists and expats, naturally using Western name order (see LLM-TUNING.md).
- **Tuning the seasons/ladder:** going down the ladder nearly never happens. We want it cozy, but we already have it so you can't 'die' in the game. So we should have shows having bad runs and being able to drop down. Can use simulated runs but real testing mean leaving the GPU spinning for hours...
  - also meh - your tent gets popular, that's fine, don't get much dopamine from tuning and I'm just here to learn to vibe...

### Presentation

- **Recordings instead of made-in-code sounds** (once the made-in-code ones have settled how the sounds work, sound step 1's kit): CC0 recordings and real arrangements of the public-domain tunes (Kenney's packs, Musopen), each cue using a recording when there is one and its made-in-code sound otherwise; every file in LICENSE-ASSETS.md.
- **Instant replay (리플레이):** a moment played again slowed and zoomed, "다시 보기" on screen, as variety shows do with a great reaction.
- **Voices:** characters speak their lines, a setting choosing **off**, **babble**, **system voices** or **AI voices**; the game picks each voice from facts it owns (gender, age, mood).
  - **Babble (first):** Animal Crossing-style syllables per word, pitched and paced per character (deeper and slower for an old ajusshi, quicker when nervous), from a few CC0 sounds. No AI, runs anywhere.
  - **System voices:** Godot's built-in text-to-speech with Windows' voices: robotic, but no setup; a quick test of whether speech adds anything, and a fallback.
  - **AI voices:** a local text-to-speech service beside Ollama, on the CPU so it doesn't fight the LLM: **Kokoro** (82M, Apache-2.0, good quality) or **Piper** (fast, GPL-3.0 engine, voices with their own licences). Check first how they say Korean names and words.
**popout windows** 
  - be able to popout chat or who's here or other info windows into their own windows you can resize
  - let's the PD set up their control desk how they like :)


### Technical

- **Optimise: only when noticed:** you'd think 10 local LLM calls with big prompts would take ages... but I'm not noticing delays yet - optimize when we need to!
  - **Watching AI quality over time:** autoplay writes the batch review we do by hand (rejections by kind, give-ups, facts and threads that went wrong, lines misusing what they were told) and compares it with the last batch; a small model reading transcripts could flag what the checks can't see (19 Nov: "that husband… he's a good kid").
  - **Prompt length:** every feature adds context (who you know, facts, threads, notes), and with an 8B model length costs speed and obedience. Measure prompt size and reply time per call in the stats, set a budget, and try a newer or Korean-fluent local model then: a better model may fix more than any single check.
  - **Speed and waiting:** each visit is 10+ AI calls:
    - **A second voice:** the owner's AI voice is busy about 98% of the night (first drinks took 11–19 minutes; chats got 8–21% of lines) because one request runs at a time. Customer chats on a second voice, alongside (`OLLAMA_NUM_PARALLEL`), each slower on one GPU:
      1. **Measure first:** a button in the pipeline test (`scenes/pipeline_test.tscn`) timing one request, then two at once, on the desktop and the laptop. Go on only if two take much less than twice as long.
      2. **Then build it:** a second AI object for chats that never wait for the owner, bubbles and transcript coping with two at once, and each voice's share in the stats.
    - **The odd slow mood picture:** most of a face's mood pictures take 6 to 9s, but now and then one (or three in a row) takes about 15s, ComfyUI's own log showing the sampling itself about 3 times slower, not loading. The text encoder (7.7 GB) and Klein (3.9 GB) only just fit the 12 GB card, so anything else on the GPU likely pushes part of them out (a guess). Only worth chasing if the wait after closing is noticed again (two people's moods, about 2½ minutes).
- **The tests in the VM (Claude's runs):** the VM's session disk is shared by every Cowork session on the PC and fills up with old ones (26 Nov: 9.3 of 9.8 GB, 40 old sessions, none of it ours to delete), and `tools/run_tests.py` puts its shards' copies on it (Python's temp folder, `$TMPDIR`), so a run with three shards ran out of space. `/tmp` is on another disk with room, but a fixed `/tmp/ktbt_test_shards` left by an old session can't be written to. Fix the runner: its shards' copies in a new folder of its own beside the scratch copy (or `mktemp -d` under `/tmp`), cleared when the run ends, and a clear message (how much is free, and where) instead of a Python traceback when there's no room. Until then, Claude runs it with `TMPDIR=$(mktemp -d /tmp/shards.XXXX)` (START-HERE).
- **Older saves kept up to date:** upgrade by the save's `version` rather than by what's missing (`scripts/save/save_upgrades.gd`), filling in whatever a new feature needs (a bar from before the cat still has none).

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
