# KTBT: Plan

What's left to build for [KTBT](CONCEPT.md). Only what's left goes here: when something's built, it moves to [DEVLOG.md](DEVLOG.md) (and how it works, to CONCEPT.md), and a part-built item keeps only what's still to do. AI quirks are in [LLM-TUNING.md](LLM-TUNING.md).

## Next stages

(Nothing yet: the user decides what's next. The memories plan is first in Future ideas.)

## Future ideas and improvements

### Regulars who remember: the plan (3 Dec)

Planned 3 Dec, no code yet. The user asked: character voices or memories through embeddings first? **Memories first**: regulars bringing back past nights is what makes recurring storylines and callbacks, which a reality show lives on, and the 3 Dec batch found 0 thread leads in 10 nights. Voices make each line nicer; memories make the season better. Voices stay where they are, in Richer play below. Start with a plain keyword memory (Stage A), then add embeddings (Stage B): the user wants embeddings either way, to learn how they work (3 Dec). Embeddings don't replace the memory system: they replace one step of it, the picking. What's remembered (the 3 visits, the facts, the threads, Stage A's moments) stays as it is; embeddings need those notes to search through. Stage A's keyword picking stays too, as the fallback offline and as the thing to compare Stage B against.

#### The words, in plain English

- **Memory (in the game):** a short note the game keeps about something that happened, like "Hee-seung said her sister's wedding is in May and she's dreading the speech". The AI doesn't remember anything itself between calls: every time it writes a line it only knows what the game puts in the request (the **prompt**). So "memory" means the game choosing which notes to paste into the prompt.
- **Context (the context window):** how much text the AI can read in one go. Pasting every note ever would make prompts long, slow and confusing for an 8B model, so the game has to pick a few.
- **Retrieval:** that picking. Given what's going on tonight, find the few notes most worth bringing up. Everything below is about retrieval.
- **Keyword or tag matching:** retrieval by shared words. Tonight's card is about a wedding; a note tagged `wedding` gets picked. Fast, predictable, easy to test, but blind to meaning: "her sister getting married" doesn't match "wedding" unless someone tagged it.
- **Embedding:** a small AI model (separate from the chat one) that turns a piece of text into a list of numbers, the same length every time (768 numbers for the model recommended below). Texts that mean similar things get similar lists, even with no words in common: "her sister's getting married" and "a wedding in the family" come out close; "the fryer broke" comes out far away. That list of numbers is also called a **vector**: think of it as the note's position on a map of meanings, with 768 directions instead of 2.
- **Similarity (cosine similarity):** how close two of those positions are, one number from about 0 (unrelated) to 1 (the same meaning). The sum is quick (768 multiplications), so comparing tonight against every note a regular has takes well under a millisecond.
- **Embedding retrieval:** embed each note once when it's made and keep its vector in the save; when a regular sits down, embed "what's going on tonight" and pick the notes whose vectors are closest. It's what's usually called RAG (retrieval-augmented generation): look things up, then put them in the prompt.
- **Callback:** a line that brings back something from an earlier night ("Did your sister's speech go all right?"). The thing we want more of.

#### What's there now (so this builds on it, not beside it)

- After each visit the AI writes a memory for the owner and the regular (`rules/memories.gd`, `rules/bonds.gd`). Only the last **3 visits** are kept as written (`RECENT_MEMORIES`); older ones blur into a one-paragraph impression (320 characters, first sentences only). So anything from 4 or more visits back is mostly gone.
- **Facts that stick:** one per kind (job, family, home, pet, worry, hope, other), a new one replacing the old, with who knows it.
- **Threads:** something coming up (an interview, a wedding), only if it has an event word from a fixed list, 4 kept, dropped after 21 nights. These feed the THREAD lead. In 10 nights: 0 thread leads, partly because cards crowd the leads line (the parked "leads are nearly all cards" item above), partly because few things pass the word list.
- All of it goes into the regular's prompt every time, whatever's happening tonight. Nothing picks.

#### Stage A: a memory book per regular, keyword picking (no new AI)

- **Moments:** the after-visit memory prompt (already asked; no new call) also asks for up to 3 **moments** from tonight worth bringing back: something said, done or shared. Each kept as `{text, night, who (the people in it), tags, kind (news, joke, row, confession, card, food, cat), weight (how big: 1 to 3)}`, checked like the facts are (backed by what was said, nothing made up). Tags are the game's own: the people's ids, words from the THREAD_EVENTS list and the card that played, the menu items, the weather.
- **Kept for longer:** up to 30 moments per regular; when full, the lowest-scoring old one goes (small and old first, a big one stays for a whole season). The 3-visit memories and the impression stay as they are.
- **Picking (retrieval):** when a regular sits down, and again when a card or a big moment involves them, the game scores each moment: weight, plus a bonus for each tag that matches tonight (who's here, the card, the weather, what they ordered), minus a little per night since, minus a lot if it was brought up in the last 3 nights (so the same story doesn't come up every visit). The best 2 or 3 go into their prompt as "Things they might bring up tonight, if it fits", and the owner's prompt gets "Things you could ask them about".
- **Threads opened up:** a moment of kind "news" about something coming up becomes a thread even without a listed event word, so more pass. And the parked leads fix comes with this (one of each kind before a second card, looked for as someone sits down), or callbacks still won't reach the leads line.
- **Spotting a callback:** a line counts as one if it shares 2 or more real words with an offered moment (the same check `sticks()` uses). Counted in `night_stats.gd` (callbacks offered, said, by whom), noted (`DebugLog` "Memory"), and a small ratings bump for the first callback on camera each night (viewers like a long-running story). A CALLBACK lead kind ("Hee-seung: the speech") when a regular with a strong moment is in.
- **Canned AI (offline):** picks the same way; its canned lines get a few "Last time you said…" templates filled from the picked moment.
- **Gameplay:** regulars start feeling like they have a life that carries on between nights: the wedding comes up again, the row with Ji-ho is still a sore point, the owner asks after the sister. More THREAD and CALLBACK leads to point the camera at, and more to build a season around. Risk: the 8B model may over-use them ("as I said last time…" every line); the prompt says "if it fits", at most one per visit, and the tests watch for it.
- **Performance:** no new AI call. The leaving prompt asks for a little more (maybe half a second more per leaving regular); the arriving prompt grows by about 100 to 150 words. The picking is a few dozen sums. The save grows by about 6 KB per regular (30 short moments).
- **Cost:** nothing. All on the PC, as now.
- **Testing it:** unit tests on the scoring and the callback check; a scene test that a regular with a matching moment gets it in their prompt; then a 10-night autoplay against the 3 Dec batch's baseline (0 thread leads; callbacks not counted then, so the new count is the baseline for Stage B).

#### Stage B: embeddings for the picking

Straight after Stage A. It swaps the scoring's "tags that match" for "how close in meaning", and Stage A's batch is the baseline it's measured against (are the picks more apt?).

- **Other jobs embeddings could do later, once they're in** (each small, each a chance to learn more): spotting a callback by meaning rather than shared words (a line close to an offered moment); spotting a fact or moment that's the same as one already kept ("works at a hospital" and "she's a nurse"), so it isn't stored twice; and spotting a thread by meaning (close to "something coming up") rather than the fixed list of event words.

- **Which model:** Ollama, which already runs the talk, also runs embedding models through its `/api/embed` endpoint, so **no new program to install**: one `ollama pull`. Recommend **nomic-embed-text** (137M parameters, a 274 MB download, 768 numbers per note, Apache-2.0, the most used). Others to try if it's poor at Korean words: **embeddinggemma** (300M, ~620 MB, Google's, good across languages) or **qwen3-embedding:0.6b** (~640 MB, strong multilingual). The bigger 4B and 8B qwen ones (2.5 to 4.7 GB) are too big to sit beside the chat model.
- **How it'd work:** each moment is embedded once, when it's kept, and its 768 numbers saved with it (compactly, as Godot's packed numbers in base64, about 4 KB each). When a regular sits down, the game writes one line about tonight ("Hee-seung, with Ji-ho at the counter; raining; card: a wedding invitation; ordering soju and pajeon"), embeds it, and scores each moment by similarity, still adding weight and recency and still skipping ones brought up lately. Keywords stay as the fallback whenever Ollama's out (canned, or it's down).
- **Gameplay:** better picks where the words differ: a "the ex walks past" card brings back the night she cried about her break-up, though no word matches. More callbacks that feel apt, fewer that miss. It won't change what regulars remember (that's Stage A), only which memory comes up when.
- **Performance:** one embedding takes a few tens of milliseconds on the 3080 Ti (a few hundred on a CPU), once per moment kept and once per regular sitting down: a few dozen a night, nothing next to the chat calls (each a second or more). The model takes about 0.3 to 0.6 GB of the card's 12 GB beside llama3.1:8b (about 6 GB), so both fit; but `ai.gd`'s let go before the faces must unload it too, or ComfyUI has less room (the 29 Nov spill into RAM). Saves grow by about 120 KB per regular with 30 moments.
- **Cost, local:** nothing; a one-off 274 MB download, and one more line in `ai_settings.cfg` (`embed_model`).
- **Cost, through an online service instead (not recommended):** OpenAI's text-embedding-3-small is $0.02 per million tokens; a whole season's moments and lookups is perhaps 50,000 tokens, a tenth of a penny. Cheap, but it needs an account, a key in the game, the internet during play, and it sends the game's text off the PC; every lookup adds a round trip (100 to 300 ms); and the offline and laptop setups would behave differently. The game's whole AI is local now, and the local model is free and faster here, so it should stay local.
- **Testing it:** a small set of moment and tonight pairs where the right pick is known (in a test fixture, with vectors saved so the tests don't need Ollama), checking the similarity picks it; then a batch compared with Stage A's: callbacks said, and a read of 20 of them to judge whether they fit.

#### Questions for the user (each with Claude's recommendation)

1. **Stage A before embeddings?** (Embeddings are happening either way: the user, 3 Dec.) Recommend yes, A first: it's where the regulars gain the moments that embeddings search, and its batch is the baseline that shows what embeddings add.
2. **How long they remember:** recommend 30 moments per regular, big ones lasting a season. Enough for a 16-night season of callbacks while keeping prompts and saves small.
3. **Memories of each other too?** Recommend yes, in Stage A: a moment with two regulars in it goes in both books (`who`), so a row or a friendship between regulars carries on. That's most of the recurring drama.
4. **Show callbacks to the player?** Recommend yes: a CALLBACK lead and a small ratings bump for the first one on camera, so the PD has a reason to watch for them.
5. **Embedding model (Stage B):** recommend nomic-embed-text through Ollama, local; try embeddinggemma if the Korean words come out badly. Not an online service.


### Issues
(none currently)

#### Potential issues
- **floor over big popups?:**
  - when theres a big popups that goes outside the bar area on the screen
  - does a line from the floor show over the popup?
  - i only saw it once, hard to tell
- **pics of people sometimes have 'dotted outlines'?:**
  - in the bar it's ok I think
  - I noticed it around shoulders on the intro to the night screens I think
  - And maybe it was before proper faces ad been made?
  - Need to find examples before we can fix...

### The 3 Dec batch's four, parked

From the 10-night batch that checked the PD controls (3 Dec, Saeun Pocha, DEVLOG); parked by the user, who can live with them for now. Each with Claude's recommendation.

- **Viewer requests go before anyone could follow them:** 20 game minutes is about 11 real seconds when the bar's full, 2 to 6 when it's quiet (the clock runs 2x and 6x then); 79 asked, 12 followed, 66 let go 3 to 12 seconds after they came up. Recommend: give a request 45 real seconds (not game minutes) and ask none while the bar's nearly empty, so a player has time to read it and click.
- **A request about someone leaving can't be followed:** night 3 asked to see Hee-seo's food 12 seconds after she'd paid; the crew clicked it, the camera didn't turn and nothing said why. Recommend: never ask about someone who's paid or going, and a click that can't turn the camera isn't counted as following it.
- **The leads are nearly all cards:** 62 card leads, 1 cliffhanger, 2 pairs, 0 threads in 10 nights. A cliffhanger comes true the moment its people walk in (nights 2, 3 and 7), so its lead never gets a look-in; a regular with news to ask about (Hee-seung, night 8) never showed, as cards come first and fill the two or three places. Recommend: one of each kind before a second card, and look for leads as someone sits down, not only every 15 minutes.
- **The crew's cut never pays off:** it picks its own every night (three pins kept), but pins 5% of lines at random, so at most one is worth keeping: a tie with the writers' (0.8) on 5 nights, a loss (0.3) on 5. Recommend: the crew pins mostly lines worth keeping (a card taken up, a big moment's line, on camera) and sends its cut only when it beats the writers', so a batch shows a PD's cut paying off.

### The 30 Nov run's stages 4-8, parked

Parked from Next stages on 2 Dec while the user decides what's next. From Claude's review of the Haneul Pocha batch (30 Nov, 46 of 64 nights, ~1,000 customers, 14,400 AI calls); each keeps its baseline from that run, so the next batch can show whether it worked. One stage per chat.

- **Stage 4: fewer AI lines thrown away** (baseline: 6.7% rejected, 963 of 14,439; 39 given up on). The checks are working (a rejection costs a retry, about a second), so this is about the prompts; read LLM-TUNING.md's entries first, as some of these already have a prompt rule the model ignores:
  - said too often (214): mostly "you look like you've…" (41), "a long day" (24), "try to eat" (20); the prompt already warns once a phrase is in three lines (LLM-TUNING, "Saying the same thing all night"), so warn sooner, or list the model's known stock openers from the start of the night
  - food that wasn't ordered (148): mostly Soju (31) and Ramyeon (27); some are natural ("we should get soju"), so let a wish through and turn it into an extra order
  - Korean phrases (138): romanised grammar (jigeum, hamnida, juseyo, eotteon) still caught by the made-up-Korean check (LLM-TUNING, "Made-up Korean"); try a few bad examples in the rule
  - food already served (80): say what's on the table right beside the order in the prompt
  - the recap's teaser not one short question (8), the diary naming people who weren't there (7), a title too long (6)
- **Stage 5: an autoplay batch to check stages 1-4** (and the new logging: errors, the AI's failures, saves and freezes in the notes, HOW IT RAN in the stats) (overnight), compared against the baselines above (and Stage 3's: on 1 Dec 4 of 8 regulars' casting photos all scored over 0.30; the stats now give each one's best), before the balance stages
- **Stage 6: ratings that mean something:**
  - five of the bonuses fire almost every night (cards taken up, the peak minute, a full house, regulars back: 46 of 46; big moments 43), so 7-16% is mostly big moments and luck, and what the PD does barely moves it
  - every season was 대박, on the phone and on network TV alike: the bar for a hit rising with each channel, and the bonuses scaled by how well it went, not on or off
  - ratings go down too: it's cosy and you can't 'die', but it's not all upward; higher levels are harder (easy to go from phone to streamer, harder to get on TV, much easier to fail on TV than streaming)
  - this stage tunes what's there; the PD's choices counting for more came with the basic PD controls (pins and the edit paying off on the night, the camera deciding what airs: done 2 Dec, DEVLOG)
- **Stage 7: the owner's the bottleneck:**
  - a customer waits 6.8 minutes on average to be greeted (longest 32) and 11 for a first drink (longest 35); the owner's waiting on lines 41% of the night, and 16 of 20 greetings are quick ones
  - to look at: pouring and greeting not waiting on a line, a helper (a part-timer?) when it's busy, or bringing forward "Greeted and ordering together, sometimes" (Future ideas: Customers coming in together), one welcome for a pair
- **Stage 8: smaller things:**
  - the autoplay crew never opens the menu board (0 in 46 nights), so it's never tried in a batch
  - the rain card in midwinter freezing fog gave "a sudden downpour": below freezing, sleet (the weather changing on its own through the night stays in Future ideas: Weather that changes)

### Ways of working

How we work on KTBT. Claude Code does everything: planning, mockups, art, checking and building (before, the chat planned, drew and checked and Code built: DEVLOG has how).


- **Code inside VS Code** (the extension) rather than Claude Desktop, so each project has its own Claude without finding the right project in Desktop
  - tried on other projects and it works
  - can popout so it can live in my desktop separately from VScode (so I can watch Netflix on the main screen :)
  - I just need to understand how threads work here vs desktop app
  - also wont' need the timestamp directive anymore?
- **The time from a hook in Claude Code, not typed:**
  - a hook (or the status line) puts the UK time on each reply or each step, so the stamps can't drift the way typed ones did in the chat
  - then CLAUDE.md's "`[HH:MM]` from `date`" rule and the Code project's instruction about it go
  - a small job for Code: it can set the hook up and test it itself
- **More GitHub for Claude Code, once the user's used to how it works:** it reads GitHub through `gh` (the tests' runs, a failure's log) and, from 2 Dec, commits and syncs `main` when the user says to; CLAUDE.md says it changes nothing else there. Each of these would loosen that rule a little, one at a time:
  - **issues:** Code (or the chat, through the files) writes up a bug from a batch or a playtest as a GitHub issue, with the log lines, and works from one later. To decide: issues or PLAN.md as the one list of what's left (two lists drift)
  - **pull requests:** Code puts each change on a branch as a pull request; GitHub runs the tests on it before anything's merged, and the user reads the diff and merges on GitHub, in place of committing straight to `main`
  - **a habit for now, no new access:** after each push, ask Code to check that push's run on GitHub and fix what failed (it reads the log, and commits the fix when the user says to)
  - **cloud threads from the repo:** Code working on GitHub's copy in the cloud while the PC's off: docs, rules and the tests (offline and headless, as GitHub's own run does), but never the Windows Godot, ComfyUI or Ollama
  - **releases:** the release files built and kept on GitHub (ties in with Pretending to release it: how do we make the release files?)
  - **More Claude things:**
    - skills are an obvious one
    - connectors? MCPs? others?

### Tech

- **Refactor check:**
  - We've been tower-of-Babeling this for a while
  - let's review code structure and see if we should refactor anything

### Richer play

- **Chasing pins:**
  - The transcript moves really fast, so if you want to pin a line you always have to scroll up and find it
  - No idea yet how to fix this... but it's a good QOL thing to fix
- **review what's LLM generated and what's not:**
  - eg for now the viewer requests are written by the game, but having them LLM too would be better
- **Creating a bar - more visuals:**
  - it is going to take time to create bars, no matter how efficient we are
  - so let's make it more interesting while we wait
  - eg show info of what's created "the owner is ajjuma lee eu-yong", "here's what regular kim jo-hyun looks like"
  - plus other tropey sayings and popups
- **Older saves kept up to date** (in `scripts/save/save_upgrades.gd`): upgrade by the save's `version` (`save_store.gd`'s VERSION has been 1 since the start, and nothing reads it) rather than by what's missing. And fill in whatever a new feature needs: a bar from before the cat still has none (`visit.gd`: "bars saved before cats have none, for now").
- **Weather that changes:** 
  - one weather at 6pm today; it could change during the night (rain setting in after midnight), the sound and visuals fading across.
- **Videos:**
  - if we can take pics... why not a video clip?
  - can be social media or the TV show using it
- **My fave tropes:** I'm creating a tropey Korean game... I know some tropes I want to hear!
  - repeating words: chijeu chijeu, gogi gogi, etc
  - ye jeon-ha / ma-ma (sarcasm in a tent bar :)
  - Drinking too much: past three or four bottles, someone dozes face-down on the counter (the owner drapes something over them), someone heartbroken makes the 2am call to an ex (술김에?! on TV), and one of a pair piggybacks the other home. Drunkenness played for drama, so alongside the content setting, which is there now: at Family it stays light (merry, never drunk), at Late night it can go further. The setting only changes what the AI's told for now, so this would be its first mechanic.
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
- **Recordings instead of made-in-code sounds** 
  - (once the made-in-code ones have settled how the sounds work, sound step 1's kit): CC0 recordings and real arrangements of the public-domain tunes (Kenney's packs, Musopen), each cue using a recording when there is one and its made-in-code sound otherwise; every file in LICENSE-ASSETS.md.
- **Instant replay (리플레이):** a moment played again slowed and zoomed, "다시 보기" on screen, as variety shows do with a great reaction.
  - and the classic triple-mwoya moments
**popout windows** 
  - be able to popout chat or who's here or other info windows into their own windows you can resize
  - let's the PD set up their control desk how they like :)
- **Voices:** characters speak their lines, a setting choosing **off**, **babble**, **system voices** or **AI voices**; the game picks each voice from facts it owns (gender, age, mood).
  - **Babble (first):** Animal Crossing-style syllables per word, pitched and paced per character (deeper and slower for an old ajusshi, quicker when nervous), from a few CC0 sounds. No AI, runs anywhere.
  - **System voices:** Godot's built-in text-to-speech with Windows' voices: robotic, but no setup; a quick test of whether speech adds anything, and a fallback.
    - babble used when the game doesn't wait for 'reading pauses'
    - real voices for when there are pauses (and they dictate the pause - so you get to hear every line)
- **More local AI:**
  - AI voices: 
    - a local text-to-speech service beside Ollama, on the CPU so it doesn't fight the LLM: **Kokoro** (82M, Apache-2.0, good quality) or **Piper** (fast, GPL-3.0 engine, voices with their own licences). Check first how they say Korean names and words.
    - if we're going to the bother of AI voices, we should also try adding accents here
    - while dialog is in ENglish (as that's all I speak) having Korean accents would be good for the feel of the game
  - Speech-to-text (Whisper, faster-whisper or whisper.cpp). The player could talk to NPCs out loud. It handles Korean as well as English, so it pairs well with the voice plan. It also helps with testing, because you can transcribe your own playthroughs.
  - Small classifiers for emotion or sentiment. Tag each NPC line with a mood so you can drive portrait expressions, music shifts or relationship stats. Your LLM can do this too, but a dedicated small model is much faster and gives the same answer every time.
  - Portrait animation (LivePortrait, SadTalker-style lip sync). Takes your ComfyUI portraits and makes them blink, nod or lip-sync to the TTS audio. Baking a few loops ahead of time is more practical than doing it live.
  - Music and ambience (Stable Audio Open, MusicGen). Generate rain on the tarp, street noise and soju-clink loops, or short mood stingers. Again, generate them ahead of time rather than during play.
  - Vision-language models (Qwen-VL, LLaVA via Ollama). These look at your generated images and check them: right number of fingers, no stray text or logos, matches the character sheet. That helps your "nothing private or branded" rule and could log a pass/fail per asset.
  - Translation (NLLB, or just your LLM). Useful for the Korean-on-hover explanations, though a Korean morphological analyser like Kiwi isn't AI-heavy and is more reliable for breaking words down.
  - Claude says: If I had to pick two, it'd be embeddings for NPC memory and a vision model for asset QA. Both are cheap to run and fill real gaps rather than adding features for their own sake.
    - I say yes to embeddings, not sure about asset quality (embeddings planned 3 Dec: "Regulars who remember", at the top of Future ideas) (but elsewhere I noticed face outlines are bad sometimes so maybe)
    - have yet to think about the other options


### Pretending to release it

- **Less than 12gb gpu ram:**
  - we've been tuning for my 12gig 3080ti, but not everyone has that
  - we can say 'min 10 gigs' or something reasonable (this is an AI driven game)
  - but it also has to not stutter things while running in the bg watching netflix on that 10gig card
  - the faces' text encoder on a smaller card: on the CPU below 10.6 GB (`BOTH_ON_CARD_GB`: the card's size, then its free memory once Ollama's let go; DEVLOG 1 Dec), and what it costs a slower PC in time and RAM (below)
- **required system specs:**
  - as well as GPU we're also using lots of memory so we'll need to list that
  - plus the normal sort of required/recommended specs you see on Steam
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
