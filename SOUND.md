# KTBT: Sound

What a night sounds like, and what it doesn't yet: the checklist for PLAN.md's sound catch-up. Every sound is made in code (`scripts/sound/`: `ambience.gd`, `music.gd`). When the cue table (the catch-up's step 1) is in, it takes over from the lists below as the record of which sound goes with what; until then `test_code.gd` checks this page names every PD card, TV caption kind, TV reaction and night event, so nothing new comes in unlisted.

**Marks:** 🔇 silent · ↻ a borrowed sting (one of the six that 66 captions share, which doesn't say what happened) · ✅ a sound that fits. **Wants** is the sound to give it; the number is the catch-up's step that does it (2: cards and TV pops; 3: the background; 4 and 5: the music; 6: the PD's desk). "—" wants nothing of its own (its caption or reaction is its sound).

## What's heard now

- **The tent** (Sound's slider and tick box): loops faded up and down to the scene (the city's hum, drizzle, rain, wind, the odeng pot simmering, sizzling, the murmur at the counter, cicadas; snow and fog muffle the lot), and one-offs (cars and trucks on the overpass, a delivery scooter, the subway until 1am, a glass's clink, a pour, a stool's scrape, the cash tin, a meow).
- **The TV stings** (straight to the speakers, at Sound's volume; no slider of their own): siren, whoosh, ding, sparkle, nyang, pop (the captions); dun, sad, boing (the reactions); thunder (the stormy "Previously on…").
- **Music:** Arirang now and then, on the title screen and through the night (Music's slider and tick box).
- **Not yet:** nothing ducks under anything, stings pile up as they come, and no sound is logged or counted (autoplay has no audio device, so nothing can be checked).

## The PD's cards

Playing a card makes no sound on the desk (🔇: wants a card slapped down, 2). Then the card's moment in the scene is silent: its caption's sting is all there is.

| Card | Its caption | Now | Wants |
|---|---|---|---|
| `phone` | `plant_phone` | ↻ ding | a phone ringing on the counter, then picked up (2) |
| `text` | `plant_text` | ↻ ding | a text's buzz on the table (2) |
| `text_from` | `plant_text_from` | ↻ ding | a message's double buzz (2) |
| `regular_in` | `plant_regular_in` | ↻ ding | a phone dialling out, ringing at the other end (2) |
| `rain` | `plant_rain` | ↻ whoosh; ✅ the rain fading in | a gust and the first heavy drops on the tarp (2) |
| `first_snow` | `first_snow` | ✅ sparkle; the wind's loop | a soft chime as it starts (2) |
| `wild_weather` | `plant_wild_weather` | ↻ whoosh | thunder, and the tarp snapping in the wind (2) |
| `power_goes` | `plant_power_goes` | ↻ whoosh; the hum and sizzle carry on in the dark | a clunk, the hum and sizzle cut; the lights' flicker buzzing back on (2) |
| `noraebang` | `plant_noraebang` | ↻ sparkle | a ballad drifting across the street (2, then a real tune in 4) |
| `ex_walks_past` | `plant_ex_walks_past` | ↻ whoosh | the K-drama freeze: one heavy piano chord (2) |
| `round_on` | `plant_round_on` | ↻ sparkle | bottles set down along the counter (2) |
| `small_world` | `plant_small_world` | ↻ pop | a double ding (2) |
| `ppl` | `plant_ppl` | ↻ ding | a made-up advert's jingle (2) |
| `cue_card` | `plant_cue_card` | ↻ pop | a card flicked (2) |
| `interview` | `plant_interview` | ↻ sparkle | the room dropping away, a camera's click (2) |
| `chaebol` | `plant_chaebol` | ↻ whoosh | a big car's horn down the street, and a dun-dun (2) |
| `joseon` | `plant_joseon` | ↻ whoosh | a gayageum's pluck and a time-slip swirl (2) |
| `gossip` | `plant_gossip` | ↻ pop | a gasp and a whisper (2) |
| `breaking_news` | `plant_breaking_news` | ↻ ding | a news bulletin's jingle (2) |
| `quiz` | `plant_quiz` | ↻ ding | a quiz show's ding-dong and a clock ticking (2) |
| `hidden_camera` | `plant_hidden_camera` | ↻ whoosh | a sneaky pizzicato (2) |
| `penalty` | `plant_penalty` | ↻ pop | a gong (2) |
| `blind_date` | `plant_blind_date` | ↻ sparkle | a heartbeat's flutter (2) |
| `mission` | `plant_mission` | ↻ pop | a spy film's sting (2) |

## The TV captions

Every kind has a sting (`Captions.CAPTIONS`' "sound"), but only six between them: siren 4, whoosh 15, sparkle 15, ding 14, pop 15, nyang 3. The PD's cards' captions are in the table above.

| Caption | Now | Wants |
|---|---|---|
| `full_house` | ✅ siren | — |
| `stove` | ✅ siren | (pans clattering under it: 3) |
| `cliffhanger` | ✅ siren | — |
| `cat_thief` | ✅ siren (and a meow) | — |
| `rush` | ↻ whoosh | a crowd's bustle swelling (2) |
| `multitask` | ✅ whoosh | — |
| `quiet` | ↻ whoosh | the variety show's silence: one cricket (2) |
| `bill_fight` | ↻ whoosh | a boxing bell (2) |
| `chat_start` | ↻ whoosh | a curious "oh?" pluck (2) |
| `owner_joins` | ↻ whoosh | a boxing bell, the owner's way in (2) |
| `closing_early` | ↻ whoosh | a shutter rattling down (2) |
| `closing_reason` | ↻ whoosh | a shutter rattling down (2) |
| `dawn` | ↻ sparkle | one slow piano note (2) |
| `jjin_chin` | ✅ sparkle | — |
| `couple` | ↻ sparkle | a heartbeat's flutter (2) |
| `hoesik_escape` | ↻ sparkle | tiptoeing pizzicato (2) |
| `sunbae_treat` | ↻ sparkle | a till's ka-ching (2) |
| `friendlier` | ↻ sparkle | a level-up chime (2) |
| `new_regular` | ✅ sparkle | — |
| `game_spoon_mic` | ↻ sparkle | a mic's squeal, then a tambourine (2) |
| `game_love_shot` | ↻ sparkle | a heartbeat (2) |
| `hwaiting` | ↻ sparkle | a brass fanfare (2) |
| `first_snow` | ✅ sparkle | (with its card, above) |
| `last_orders` | ↻ ding | a handbell (2) |
| `regular_back` | ✅ ding | — |
| `founding` | ↻ ding | a bigger fanfare than a regular's (2) |
| `order_up` | ✅ ding | — |
| `eating` | ↻ ding | a munch (2) |
| `big_spender` | ↻ ding | coins pouring (2) |
| `game_369` | ↻ ding | claps (2) |
| `new_face` | ✅ pop | — |
| `late_guest` | ↻ pop | an owl (2) |
| `solo` | ↻ pop | one lonely pluck (2) |
| `cheers` | ↻ pop | glasses clinking, and a bright ding (2) |
| `another_round` | ↻ pop | a bottle cap popping off (2) |
| `joins` | ✅ pop | — |
| `bill` | ↻ pop | a till's ka-ching (2) |
| `game_apartment` | ↻ pop | hands slapping as they stack (2) |
| `game_titanic` | ↻ pop | a glug and a ship's horn sinking (2) |
| `game_nunchi` | ↻ pop | tense ticking (2) |
| `cat_lap` | ✅ nyang | (a purr: 3) |
| `cat_out` | ✅ nyang | — |
| `cat_back` | ✅ nyang | — |

## The TV reactions

| Reaction | Now | Wants |
|---|---|---|
| `shock` | ✅ dun | — |
| `sad` | ✅ sad | — |
| `funny` | ✅ boing | — |
| `sweet` | ↻ sparkle | a heartbeat (두근두근) (2) |
| `warm` | ↻ ding | a warm harp's sweep (2) |
| `awkward` | ↻ pop | the crow's caw for an awkward silence (2; on the soundboard too, 6) |
| `roast` | ↻ boing (the same as funny) | a punch's thwack (2) |

**The edit** (five seconds to pick a big moment's spin): 🔇 popping up, counting down and picking. Wants a ticking clock and a click (2).

## The night's events

What each event in `bar/night_events.gd` sounds like in the tent itself (any caption it gets is above).

| Event | Now | Wants |
|---|---|---|
| `arrived` | 🔇 | footsteps; an umbrella shaken off (3) |
| `walked_on` | 🔇 | footsteps going by (3) |
| `sat_down` | ✅ a stool's scrape | — |
| `greeted` | 🔇 | — (voices: PLAN.md's Future ideas) |
| `ordered` | 🔇 | a pen on the owner's pad (3) |
| `drinks_poured` | ✅ a pour and a clink | — |
| `stove_backed` | 🔇 | pans clattering (3) |
| `dish_served` | ✅ a clink | — |
| `paid` | ✅ the cash tin and a stool | — |
| `left` | 🔇 | a stool, footsteps, the tarp's flap (3) |
| `chat_started` | 🔇 | — |
| `chat_continued` | 🔇 | — |
| `joined_chat` | 🔇 | — |
| `owner_joined` | 🔇 | — |
| `cat_moved` | ✅ a meow, now and then | paws landing (3) |
| `cat_kept` | 🔇 | a purr (3) |
| `cat_fed` | 🔇 | a happy chirp (3) |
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
| `cheered_on` | 🔇 | the counter clapping along (3) |
| `table_game` | 🔇 | — |
| `table_game_offered` | 🔇 | — |
| `cliffhanger_answered` | 🔇 | — |
| `bill_fight` | 🔇 | — |
| `menu_changed` | 🔇 | chalk on the board (3) |
| `saved_for_them` | 🔇 | a ladle in the pot (3) |
| `camera_on` | 🔇 | the camera's beep for REC (2) |
| `camera_off` | 🔇 | the beep off (2) |
| `owner_noticed_camera` | 🔇 | a startled pop (2) |
| `owner_on_camera` | 🔇 | — |
| `plant_played` | 🔇 | the card slapped down (2) |

## The rest of the night, and the screens

| What | Now | Wants |
|---|---|---|
| The tent going up (the loading screen) | 🔇 | the tarp's flap, the bulbs clicking on (3) |
| The weather changing (the rain card) | ✅ the loops fade across | — |
| The lights back on after the power cut | 🔇 | a flicker's buzz (2) |
| Pinning a line; a write-in typed, refused or played | 🔇 | a click, a stamp (6) |
| The minute ratings: a bump, the night's peak | 🔇 | a rising blip for a bump, a chime at the peak (2) |
| The ratings at 3am | 🔇 | a drumroll and the reveal (2) |
| The ladder: up a rung, or down | 🔇 | a fanfare; a sad trombone (2) |
| The season's finale and its page | ↻ sparkle | a finale's fanfare (2) |
| The Dalbam posts at 3am | 🔇 | each post's notification blip, made up (2) |
| The viewers' comments | 🔇 | a soft tick as they scroll in (2) |
| The 3am diary (the book, the pages, the polaroids, the stamp, the end card) | 🔇 | a page turning, a stamp's thunk, a camera's click for each polaroid (2) |
| The edit suite (stepping in) | 🔇 | a tape deck's clicks (6) |
| Casting photos (the owner's, recasting a regular) | 🔇 | a camera's click per photo (2) |
| "Previously on…" | ✅ a whoosh in, the style's sting on each beat (whoosh, dun, pop, sad, thunder), dun or boing on the teaser, sparkle on the title | music under it (4) |
| Closing up at 3am (stools stacked, the tarp down) | 🔇 | stools stacking, the tarp coming down (3) |
| The title screen | ✅ Arirang | — |
| Buttons and menus (the desk, Esc, Options) | 🔇 | a soft click, on the Effects slider (1) |
