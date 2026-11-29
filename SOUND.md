# KTBT: Sound

What a night sounds like, and what it doesn't yet: the checklist for PLAN.md's sound catch-up. Every sound is made in code (`scripts/sound/`: `ambience.gd`, `music.gd`), from the kit's building blocks (`synth.gd`), and listed by group in `sound_list.gd` (the Sound test's list). The record of which sound goes with what is the cue table (`scripts/sound/cues.gd`, with the captions' and reactions' own "sound" in `rules/captions.gd`, a PD card's in its `plant_<card>` caption), and `test_sound_cues.gd` checks every card, caption kind, reaction and night event has one; the **Now** columns below are a snapshot of it. This page is the checklist of what each still **wants**, and `test_code.gd` checks it names every one of them too, so nothing new comes in without its sound thought about.

**Marks:** 🔇 silent · ↻ a borrowed sting (one of the six that 66 captions share, which doesn't say what happened) · ✅ a sound that fits. **Wants** is the sound to give it; the number is PLAN.md's sound step that does it (1: sounds that sound like what they are, the opening, the cards and the TV pops; 2: the background; 3 and 4: the music); "desk" is the PD's mixing desk. "—" wants nothing of its own (its caption or reaction is its sound).

## What's heard now

- **The tent** (Sound's slider and tick box): loops faded up and down to the scene (the city's hum, drizzle, rain, wind, the odeng pot simmering, sizzling, the murmur at the counter, cicadas; snow and fog muffle the lot), and one-offs (cars and trucks on the overpass, a delivery scooter, the subway until 1am, a glass's clink, a pour, a stool's scrape, the cash tin, a meow).
- **The show's sounds** (Effects' slider and tick box, straight to the speakers): siren, whoosh, ding, sparkle, nyang, pop (the captions); dun, sad, boing (the reactions); thunder (the stormy "Previously on…"); a soft click for every button on the bar's screen.
- **The Sound test** (Options → Sound test…): every sound by group with a play button, what it's for and what plays it on its hover, heard at its level whatever the sliders (the start of the PD's soundboard, desk); each played logged and counted. The kit's try-outs are there too (a gayageum's pluck, a ding-dong, a gong, an "oh?", a gasp, a crow's caw, whispers, a shutter, the tarp, a phone buzzing on the counter, a jingle dry, through a phone, on a TV, across the street and in the tent), not in a night yet. **Checked by numbers:** `tools/export_sounds.gd` writes every sound as a WAV into `reports/sounds/`, and `tools/check_sounds.py` measures each (length, peak, loudness; pitch, notes on the beat, pulses, a place's band, loops with no gaps or clicks). As of 29 Nov all pass but the cicadas, whose loop swells to near silence (exempted; step 2 remakes it).
- **Music:** Arirang now and then, on the title screen and through the night (Music's slider and tick box).
- **The mix** (`SoundCues.MIX`): the tent and the music dip under a sting while it plays (a shock or siren most, a caption's least, a click not at all) and come back up over half a second; a pecking order (the big moments 3, the reactions 2, the captions 1: a smaller sting under a bigger one still playing is dropped, a bigger one cuts a smaller off); two of a size a quarter of a second apart at least (or dropped, if it would wait over 0.6s); the same sting again within 0.9s dropped. Clicks are outside it.
- **Logged and counted:** every cue in the night's notes ("Sound: dun (a reaction), the tent and music down 9dB", "tent: clink (dish_served)", what was dropped and why, not heard with Effects off or no sound device, as in autoplay), and the night stats' Sound line (cues by sound, not heard, ducked, cut off, waited, dropped, and the events with no sound yet, the most first). The cars, the scooter and the subway going by are the background, not cues, and aren't logged.

## The PD's cards

Playing a card makes no sound on the desk (🔇: wants a card slapped down, 1). Then the card's moment in the scene is silent: its caption's sting is all there is.

| Card | Its caption | Now | Wants |
|---|---|---|---|
| `phone` | `plant_phone` | ↻ ding | a phone ringing on the counter, then picked up (1) |
| `text` | `plant_text` | ↻ ding | a text's buzz on the table (1) |
| `text_from` | `plant_text_from` | ↻ ding | a message's double buzz (1) |
| `regular_in` | `plant_regular_in` | ↻ ding | a phone dialling out, ringing at the other end (1) |
| `rain` | `plant_rain` | ↻ whoosh; ✅ the rain fading in | a gust and the first heavy drops on the tarp (1) |
| `first_snow` | `first_snow` | ✅ sparkle; the wind's loop | a soft chime as it starts (1) |
| `wild_weather` | `plant_wild_weather` | ↻ whoosh | thunder, and the tarp snapping in the wind (1) |
| `power_goes` | `plant_power_goes` | ↻ whoosh; the hum and sizzle carry on in the dark | a clunk, the hum and sizzle cut; the lights' flicker buzzing back on (1) |
| `noraebang` | `plant_noraebang` | ↻ sparkle | a ballad drifting across the street (1, then a real tune in 3) |
| `ex_walks_past` | `plant_ex_walks_past` | ↻ whoosh | the K-drama freeze: one heavy piano chord (1) |
| `round_on` | `plant_round_on` | ↻ sparkle | bottles set down along the counter (1) |
| `small_world` | `plant_small_world` | ↻ pop | a double ding (1) |
| `ppl` | `plant_ppl` | ↻ ding | a made-up advert's jingle (1) |
| `cue_card` | `plant_cue_card` | ↻ pop | a card flicked (1) |
| `interview` | `plant_interview` | ↻ sparkle | the room dropping away, a camera's click (1) |
| `chaebol` | `plant_chaebol` | ↻ whoosh | a big car's horn down the street, and a dun-dun (1) |
| `joseon` | `plant_joseon` | ↻ whoosh | a gayageum's pluck and a time-slip swirl (1) |
| `gossip` | `plant_gossip` | ↻ pop | a gasp and a whisper (1) |
| `breaking_news` | `plant_breaking_news` | ↻ ding | a news bulletin's jingle (1) |
| `quiz` | `plant_quiz` | ↻ ding | a quiz show's ding-dong and a clock ticking (1) |
| `hidden_camera` | `plant_hidden_camera` | ↻ whoosh | a sneaky pizzicato (1) |
| `penalty` | `plant_penalty` | ↻ pop | a gong (1) |
| `blind_date` | `plant_blind_date` | ↻ sparkle | a heartbeat's flutter (1) |
| `mission` | `plant_mission` | ↻ pop | a spy film's sting (1) |

## The TV captions

Every kind has a sting (`Captions.CAPTIONS`' "sound"), but only six between them: siren 4, whoosh 15, sparkle 15, ding 14, pop 15, nyang 3. The PD's cards' captions are in the table above.

| Caption | Now | Wants |
|---|---|---|
| `full_house` | ✅ siren | — |
| `stove` | ✅ siren | (pans clattering under it: 2) |
| `cliffhanger` | ✅ siren | — |
| `cat_thief` | ✅ siren (and a meow) | — |
| `rush` | ↻ whoosh | a crowd's bustle swelling (1) |
| `multitask` | ✅ whoosh | — |
| `quiet` | ↻ whoosh | the variety show's silence: one cricket (1) |
| `bill_fight` | ↻ whoosh | a boxing bell (1) |
| `chat_start` | ↻ whoosh | a curious "oh?" pluck (1) |
| `owner_joins` | ↻ whoosh | a boxing bell, the owner's way in (1) |
| `closing_early` | ↻ whoosh | a shutter rattling down (1) |
| `closing_reason` | ↻ whoosh | a shutter rattling down (1) |
| `dawn` | ↻ sparkle | one slow piano note (1) |
| `jjin_chin` | ✅ sparkle | — |
| `couple` | ↻ sparkle | a heartbeat's flutter (1) |
| `hoesik_escape` | ↻ sparkle | tiptoeing pizzicato (1) |
| `sunbae_treat` | ↻ sparkle | a till's ka-ching (1) |
| `friendlier` | ↻ sparkle | a level-up chime (1) |
| `new_regular` | ✅ sparkle | — |
| `game_spoon_mic` | ↻ sparkle | a mic's squeal, then a tambourine (1) |
| `game_love_shot` | ↻ sparkle | a heartbeat (1) |
| `hwaiting` | ↻ sparkle | a brass fanfare (1) |
| `first_snow` | ✅ sparkle | (with its card, above) |
| `last_orders` | ↻ ding | a handbell (1) |
| `regular_back` | ✅ ding | — |
| `founding` | ↻ ding | a bigger fanfare than a regular's (1) |
| `order_up` | ✅ ding | — |
| `eating` | ↻ ding | a munch (1) |
| `big_spender` | ↻ ding | coins pouring (1) |
| `game_369` | ↻ ding | claps (1) |
| `new_face` | ✅ pop | — |
| `late_guest` | ↻ pop | an owl (1) |
| `solo` | ↻ pop | one lonely pluck (1) |
| `cheers` | ↻ pop | glasses clinking, and a bright ding (1) |
| `another_round` | ↻ pop | a bottle cap popping off (1) |
| `joins` | ✅ pop | — |
| `bill` | ↻ pop | a till's ka-ching (1) |
| `game_apartment` | ↻ pop | hands slapping as they stack (1) |
| `game_titanic` | ↻ pop | a glug and a ship's horn sinking (1) |
| `game_nunchi` | ↻ pop | tense ticking (1) |
| `cat_lap` | ✅ nyang | (a purr: 2) |
| `cat_out` | ✅ nyang | — |
| `cat_back` | ✅ nyang | — |

## The TV reactions

| Reaction | Now | Wants |
|---|---|---|
| `shock` | ✅ dun | — |
| `sad` | ✅ sad | — |
| `funny` | ✅ boing | — |
| `sweet` | ↻ sparkle | a heartbeat (두근두근) (1) |
| `warm` | ↻ ding | a warm harp's sweep (1) |
| `awkward` | ↻ pop | the crow's caw for an awkward silence (1; on the PD's soundboard too) |
| `roast` | ↻ boing (the same as funny) | a punch's thwack (1) |

**The edit** (five seconds to pick a big moment's spin): 🔇 popping up, counting down and picking. Wants a ticking clock and a click (1).

## The night's events

What each event in `bar/night_events.gd` sounds like in the tent itself (any caption it gets is above).

| Event | Now | Wants |
|---|---|---|
| `arrived` | 🔇 | footsteps; an umbrella shaken off (2) |
| `walked_on` | 🔇 | footsteps going by (2) |
| `sat_down` | ✅ a stool's scrape | — |
| `greeted` | 🔇 | — (voices: PLAN.md's Future ideas) |
| `ordered` | 🔇 | a pen on the owner's pad (2) |
| `drinks_poured` | ✅ a pour and a clink | — |
| `stove_backed` | 🔇 | pans clattering (2) |
| `dish_served` | ✅ a clink | — |
| `paid` | ✅ the cash tin and a stool | — |
| `left` | 🔇 | a stool, footsteps, the tarp's flap (2) |
| `chat_started` | 🔇 | — |
| `chat_continued` | 🔇 | — |
| `joined_chat` | 🔇 | — |
| `owner_joined` | 🔇 | — |
| `cat_moved` | ✅ a meow, now and then | paws landing (2) |
| `cat_kept` | 🔇 | a purr (2) |
| `cat_fed` | 🔇 | a happy chirp (2) |
| `cat_answered` | ✅ a meow | — |
| `cat_ignored` | 🔇 | — (the cat ignoring them is the joke) |
| `cat_stole` | ✅ a meow | — |
| `became_regular` | 🔇 | — |
| `friendlier` | 🔇 | — |
| `big_moment` | ✅ its reaction's sting | — |
| `dawn` | 🔇 | — |
| `last_orders` | 🔇 | — |
| `closed_early` | 🔇 | — |
| `first_snow` | ✅ the wind's loop | — |
| `cheered_on` | 🔇 | the counter clapping along (2) |
| `table_game` | 🔇 | — |
| `table_game_offered` | 🔇 | — |
| `cliffhanger_answered` | 🔇 | — |
| `bill_fight` | 🔇 | — |
| `menu_changed` | 🔇 | chalk on the board (2) |
| `saved_for_them` | 🔇 | a ladle in the pot (2) |
| `camera_on` | 🔇 | the camera's beep for REC (1) |
| `camera_off` | 🔇 | the beep off (1) |
| `owner_noticed_camera` | 🔇 | a startled pop (1) |
| `owner_on_camera` | 🔇 | — |
| `plant_played` | 🔇 | the card slapped down (1) |

## The rest of the night, and the screens

| What | Now | Wants |
|---|---|---|
| The tent going up (the loading screen) | 🔇 | the tarp unrolled, poles, stools, the generator, the bulbs clicking on, the gas ring, the pot coming to the boil, the neon; the crew's captions (1) |
| The series opener, the 3am screens | 🔇 | the show's own theme, and a bumper of it (1) |
| The weather changing (the rain card) | ✅ the loops fade across | — |
| The lights back on after the power cut | 🔇 | a flicker's buzz (1) |
| Pinning a line; a write-in typed, refused or played | 🔇 | a click, a stamp (desk) |
| The minute ratings: a bump, the night's peak | 🔇 | a rising blip for a bump, a chime at the peak (1) |
| The ratings at 3am | 🔇 | a drumroll and the reveal (1) |
| The ladder: up a rung, or down | 🔇 | a fanfare; a sad trombone (1) |
| The season's finale and its page | ↻ sparkle | a finale's fanfare (1) |
| The Dalbam posts at 3am | 🔇 | each post's notification blip, made up (1) |
| The viewers' comments | 🔇 | a soft tick as they scroll in (1) |
| The 3am diary (the book, the pages, the polaroids, the stamp, the end card) | 🔇 | a page turning, a stamp's thunk, a camera's click for each polaroid (1) |
| The edit suite (stepping in) | 🔇 | a tape deck's clicks (desk) |
| Casting photos (the owner's, recasting a regular) | 🔇 | a camera's click per photo (1) |
| "Previously on…" | ✅ a whoosh in, the style's sting on each beat (whoosh, dun, pop, sad, thunder), dun or boing on the teaser, sparkle on the title | music under it (3) |
| Closing up at 3am (stools stacked, the tarp down) | 🔇 | stools stacking, the tarp coming down (2) |
| The title screen | ✅ Arirang | — |
| Buttons and menus (the desk, Esc, Options) | ✅ a soft click (Effects) | — |
