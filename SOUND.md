# KTBT: Sound

What a night sounds like, and what it doesn't yet: the checklist for PLAN.md's sound catch-up. Every sound is made in code (`scripts/sound/`: `ambience.gd`, `music.gd`), from the kit's building blocks (`synth.gd`), and listed by group in `sound_list.gd` (for the export and its checks). The record of which sound goes with what is the cue table (`scripts/sound/cues.gd`, with the captions' and reactions' own "sound" in `rules/captions.gd`, a PD card's in its `plant_<card>` caption), and `test_sound_cues.gd` checks every card, caption kind, reaction and night event has one; the **Now** columns below are a snapshot of it. This page is the checklist of what each still **wants**, and `test_code.gd` checks it names every one of them too, so nothing new comes in without its sound thought about.

**Marks:** 🔇 silent · ↻ a borrowed sting (one of the six that 66 captions share, which doesn't say what happened) · ✅ a sound that fits. **Wants** is the sound to give it; the number is the sound job that does it (1: sounds that sound like what they are, the opening, the cards and the TV pops; 2: the background; 3 and 4: the music). Since 29 Nov PLAN.md does the music first, on the way to the desk (3, its first step, is done: a tune over the night, songs as reactions; 4's first part, a tune for each of the desk's moods, is done too, and so is picking them from the desk, BGM 선곡: `bar/bgm_desk.gd`), and 1 and 2 after the desk; "desk" is the PD's mixing desk. "—" wants nothing of its own (its caption or reaction is its sound).

## How sounds are made

Work from the checklist below (what's silent or borrows a sting, and the sound each wants, by step). Each sound a recipe of the kit (`sound/synth.gd`) in its own file (`opening_sounds.gd`, `card_sounds.gd`, `tv_sounds.gd`...), listed in `sound/sound_list.gd`, mixed in the cue table (`sound/cues.gd`: a new card, caption, reaction or night event can't come in without a sound), and checked by its numbers (`tools/export_sounds.gd`, then `tools/check_sounds.py`: Claude can't hear the VM). No listening rounds (29 Nov): the user flags any that sound wrong while playing. Still made in code; recordings later (Future ideas). Every step: tests, stats, every sound logged, docs, any Hangul on screen explained on hover.

## What's heard now

- **The tent** (Sound's slider and tick box): loops faded up and down to the scene (the city's hum; drizzle ticking on the tarp, a downpour drumming on it and the run-off splashing off its edge, wind gusting and whistling, snow's hush; the odeng pot simmering, sizzling, the murmur at the counter, cicadas; snow and fog muffle the lot), and one-offs (cars and trucks on the overpass, a delivery scooter, the subway until 1am, a glass's clink, a pour, a stool's scrape, the cash tin, a meow). **The busier night** (`sound/night_sounds.gd`): footsteps arriving and leaving, an umbrella shaken off in the wet, the tarp flapping when it's windy or raining, people going by talking, chopsticks with a dish, the ladle in the odeng pot now and then with an order, a pan on the ring, the cat's purr (fed, kept) and chirp, and at 3am the stools stacked and the tarp coming down.
- **Voices** (Voices' slider and tick box, `sound/babble.gd`, voices stage 1): every line babbled as it's said, in the speaker's own voice (`rules/voices.gd`: pitch from gender and age, pace and loudness from their speech style, a little of their own, tonight's mood and drinks), a syllable for each vowel sound (`voice_sounds.gd`, one per vowel at 160Hz, played faster or slower to each voice), the camera's people at full, the wide shot a little under, everyone else a murmur; a speaker's new line cuts their last short; never ducks the tent.
- **The show's sounds** (Effects' slider and tick box, straight to the speakers): siren, whoosh, ding, sparkle, nyang, pop (the captions); dun, sad, boing (the reactions; boing remade as 띠용, a doorstop spring twanged, rising and wobbling); thunder (the stormy "Previously on…"); a soft click for every button on the bar's screen. The six old shared ones remade in K-TV's way (29 Nov, `sound/tv_sounds.gd`): dun-dun-DUN as an orchestra hit (brass and strings stabbing down, timpani, a crash on the last), the siren a warbling 삐뽀삐뽀, ding a 딩동댕 xylophone, sparkle a celesta run, whoosh with a swoop under it, pop a 뿅 blip, nyang a cartoon cat's nya-ang. **The screens' sounds** (`SoundCues.SCREENS`, played from any screen through `Ambience.screen`): see the table below.
- **The PD's soundboard (효과음)** (`SoundCues.SOUNDBOARD`): the crow's caw, a ding, 띠용's spring (boing) and the sad trombone (`tv_trombone`: wah, wah, wah, waaah, G3 down a semitone at a time to a long, wobbling E3), each made and in the sound list, its words saying it's on the soundboard, and each a button on the PD's desk (`bar/soundboard.gd`, under the BGM picks), fired over the moment; now and then the counter hears one (or a BGM pick) and plays along.
- **The sound list** (`sound/sound_list.gd`): every sound by group, what it's for and what plays it. (Its Sound test, Menu → Testing, went on 3 Dec, the user's call: it felt wrong in the game's menu.) The kit's try-outs are listed too (a gayageum's pluck, a ding-dong, a gong, an "oh?", a gasp, a crow's caw, whispers, a shutter, the tarp, a phone buzzing on the counter, a jingle dry, through a phone, on a TV, across the street and in the tent), not in a night yet. **Checked by numbers:** `tools/export_sounds.gd` writes every sound as a WAV into `reports/sounds/`, and `tools/check_sounds.py` measures each (length, peak, loudness; pitch, notes on the beat, pulses, a place's band, loops with no gaps or clicks). As of 29 Nov all pass, the cicadas too (remade: their swell no longer dies away).
- **Opening the bar** (`opening_sounds.gd`, the Sound slider): the tent going up under the loading screen as a scene in sound (a new bar's tarp, poles, stools, generator, bulbs, gas ring, broth, boil and neon; a reopening's shorter one), stopping when the loading screen goes, and the crew's captions' sounds (a shutter, a meow, typing). **The show's theme** (Effects): an original fanfare, brass and drums, under the series opener and "Previously on…"'s title card, and its bumper in and out of the 3am screens; outside the pecking order (never cutting a sting off), the tent and music dipping under it.
- **Music:** Arirang now and then, on the title screen and through the night (Music's slider and tick box). **A tune over it** (`Music.over`, the tunes in `sound/tunes.gd`): the night's music fades down (Arirang paused where it was, or its quiet spell held), the tune plays and the music fades back; one at a time, a new one cutting the last short. **Music under "Previously on…"** (each style's tune, `Story.RECAP_STYLES` "music", in as it starts and handing to the theme on its title card). **Songs as reactions** (the cue table's SONGS): the Can-can for the cat's theft, In the Hall of the Mountain King for the hidden-camera prank, Happy Birthday for a round on a birthday. **Every tune has a mood** (Tunes.TUNES' "mood", for the PD's desk to group its picks by): birthday, chaos, sneaky, and four more for the desk, played by nothing in a night yet: Pachelbel's Canon (heartfelt), Holst's Mars (showdown), Saeya saeya (sad), Flight of the Bumblebee (rush); and (29 Nov) Beethoven's Fifth (shock), Für Elise (wistful), Eine kleine Nachtmusik (posh), the Bridal Chorus (romance), the Turkish March (comic); and three folk songs from their scores: Miryang Arirang (cheeky), Jindo Arirang (sing-along), Ganggang-sullae (together, twice round, faster the second time). A tune the PD (or the crew) picks on the desk plays 8dB over its own level (`Music.PICK_BOOST`), so a pick's heard over the tent. Each logged ("Music: can_can over the night (the cat's theft), Arirang paused at 41.2s, back in 12.4s") and counted (the Sound line's "music: over the night").
- **The mix** (`SoundCues.MIX`): the tent and the music dip under a sting while it plays (a shock or siren most, a caption's least, a click not at all) and come back up over half a second; a pecking order (the big moments 3, the reactions 2, the captions 1: a smaller sting under a bigger one still playing is dropped, a bigger one cuts a smaller off); two of a size a quarter of a second apart at least (or dropped, if it would wait over 0.6s); the same sting again within 0.9s dropped. Clicks are outside it.
- **Logged and counted:** every cue in the night's notes ("Sound: dun (a reaction), the tent and music down 9dB", "tent: clink (dish_served)", what was dropped and why, not heard with Effects off or no sound device, as in autoplay), and the night stats' Sound line (cues by sound, not heard, ducked, cut off, waited, dropped, and the events with no sound yet, the most first). The cars, the scooter and the subway going by are the background, not cues, and aren't logged.

## The PD's cards

Playing a card slaps it down on the desk (✅ `card_slap`, Effects) and plays its own sound in the scene a moment later (✅ its `"sound"` in `rules/plants.gd`, made in `sound/card_sounds.gd`), as well as its caption's sting.

| Card | Its caption | Now | Wants |
|---|---|---|---|
| `phone` | `plant_phone` | ↻ ding; ✅ a phone buzzing, a made-up ringtone through its speaker, ringing every 2.4s until their line on it picks it up (the clack), or ringing out after eight | — |
| `text` | `plant_text` | ↻ ding; ✅ a double buzz on the table and a made-up chime | — |
| `text_from` | `plant_text_from` | ↻ ding; ✅ the double buzz and a different chime | — |
| `regular_in` | `plant_regular_in` | ↻ ding; ✅ the keys dialled, the ringback's long tones, answered | — |
| `rain` | `plant_rain` | ↻ whoosh; ✅ a gust and the first heavy drops on the tarp, the rain fading in | — |
| `first_snow` | `first_snow` | ✅ sparkle; the wind's loop; ✅ a soft slow chime and the street hushing | — |
| `wild_weather` | `plant_wild_weather` | ↻ whoosh; ✅ a thunder crack and roll, the tarp snapping, the sign rattling | — |
| `power_goes` | `plant_power_goes` | ↻ whoosh; the hum and sizzle carry on in the dark; ✅ the breaker's clunk and the hum dying away; real silence while it's dark (the hum and sizzle cut dead); back on, the bulbs' tink and buzz and the fridge shuddering into life | — |
| `noraebang` | `plant_noraebang` | ↻ sparkle; ✅ the booth's door across the street opening three times through the moment, louder each time: Doraji taryeong sung tipsy and off-key over a cheap backing, two lines at a time, the last with the score's fanfare and a cheer | — |
| `ex_walks_past` | `plant_ex_walks_past` | ↻ whoosh; ✅ one heavy piano chord and a heartbeat | — |
| `round_on` | `plant_round_on` | ↻ sparkle; ✅ bottles set down along the counter, caps popping | — |
| `small_world` | `plant_small_world` | ↻ pop; ✅ a bright double ding | — |
| `ppl` | `plant_ppl` | ↻ ding; ✅ the sponsor's own made-up jingle (one each) | — |
| `cue_card` | `plant_cue_card` | ↻ pop; ✅ a flick and a marker's squeak | — |
| `interview` | `plant_interview` | ↻ sparkle; ✅ the tent falling away, the camera's beep | — |
| `chaebol` | `plant_chaebol` | ↻ whoosh; ✅ a big car's deep horn, its engine pulling up, the door's thunk | — |
| `joseon` | `plant_joseon` | ↻ whoosh; ✅ a gayageum's sweep and a gong | — |
| `gossip` | `plant_gossip` | ↻ pop; ✅ a gasp, then whispers | — |
| `breaking_news` | `plant_breaking_news` | ↻ ding; ✅ a made-up bulletin's timpani and brass stab, a teletype, on a TV | — |
| `quiz` | `plant_quiz` | ↻ ding; ✅ a ding-dong and a clock ticking | — |
| `hidden_camera` | `plant_hidden_camera` | ↻ whoosh; ✅ sneaky pizzicato | — |
| `penalty` | `plant_penalty` | ↻ pop; ✅ a gong and a forehead flick's ttak! | — |
| `blind_date` | `plant_blind_date` | ↻ sparkle; ✅ a heartbeat's flutter and a harp | — |
| `mission` | `plant_mission` | ↻ pop; ✅ a made-up spy riff | — |

## The TV captions

Every kind has a sting (`Captions.CAPTIONS`' "sound"): the six shared ones where they fit (siren, whoosh, sparkle, ding, pop, nyang), and each of the rest its own TV pop (`sound/tv_sounds.gd`, step 1c), as the reactions' four are. The PD's cards' captions are in the table above.

| Caption | Now | Wants |
|---|---|---|
| `full_house` | ✅ siren | — |
| `stove` | ✅ siren | (pans clattering under it: 2) |
| `cliffhanger` | ✅ siren | — |
| `cameo` | ✅ the big fanfare (tv_fanfare_big) | (a gasp round the counter: 2) |
| `cat_thief` | ✅ siren (and a meow) | — |
| `rush` | ✅ a crowd's bustle swelling | — |
| `multitask` | ✅ whoosh | — |
| `quiet` | ✅ one cricket | — |
| `bill_fight` | ✅ a boxing bell | — |
| `chat_start` | ✅ a curious "oh?" pluck | — |
| `owner_joins` | ✅ a boxing bell | — |
| `closing_early` | ✅ a shutter rattling down | — |
| `closing_reason` | ✅ a shutter rattling down | — |
| `dawn` | ✅ one slow piano note | — |
| `jjin_chin` | ✅ sparkle | — |
| `couple` | ✅ a heartbeat | — |
| `hoesik_escape` | ✅ tiptoeing pizzicato | — |
| `sunbae_treat` | ✅ a till's ka-ching | — |
| `friendlier` | ✅ a level-up chime | — |
| `new_regular` | ✅ sparkle | — |
| `game_spoon_mic` | ✅ a mic's squeal, then a tambourine | — |
| `game_love_shot` | ✅ a heartbeat | — |
| `hwaiting` | ✅ a brass fanfare | — |
| `first_snow` | ✅ sparkle | (with its card, above) |
| `last_orders` | ✅ a handbell | — |
| `regular_back` | ✅ ding | — |
| `founding` | ✅ a bigger fanfare, with drums | — |
| `order_up` | ✅ ding | — |
| `eating` | ✅ a munch | — |
| `big_spender` | ✅ coins pouring | — |
| `game_369` | ✅ claps | — |
| `new_face` | ✅ pop | — |
| `late_guest` | ✅ an owl | — |
| `solo` | ✅ one lonely pluck | — |
| `cheers` | ✅ glasses clinking and a bright ding | — |
| `another_round` | ✅ a bottle cap popping off | — |
| `joins` | ✅ pop | — |
| `bill` | ✅ a till's ka-ching | — |
| `game_apartment` | ✅ hands slapping as they stack | — |
| `game_titanic` | ✅ a glug and a ship's horn sinking | — |
| `game_nunchi` | ✅ tense ticking | — |
| `cat_lap` | ✅ nyang | (a purr: 2) |
| `cat_out` | ✅ nyang | — |
| `cat_back` | ✅ nyang | — |

## The TV reactions

| Reaction | Now | Wants |
|---|---|---|
| `shock` | ✅ dun | — |
| `sad` | ✅ sad | — |
| `funny` | ✅ boing | — |
| `sweet` | ✅ a heartbeat (두근두근) | — |
| `warm` | ✅ a warm harp's sweep | — |
| `awkward` | ✅ the crow's caw (on the PD's soundboard too) | — |
| `roast` | ✅ a punch's thwack | — |

**The edit** (five seconds to pick a big moment's spin): 🔇 popping up, counting down and picking. Wants a ticking clock and a click (1).

## The night's events

What each event in `bar/night_events.gd` sounds like in the tent itself (any caption it gets is above).

| Event | Now | Wants |
|---|---|---|
| `arrived` | 🔇 | footsteps; an umbrella shaken off (2) |
| `walked_on` | 🔇 | footsteps going by (2) |
| `sat_down` | ✅ a stool's scrape | — |
| `greeted` | 🔇 | — (the welcome's babbled as it's said: voices, `sound/babble.gd`) |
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
| `guest_revealed` | 🔇 (its caption's fanfare) | — |
| `request_followed` | 🔇 (the minute line's bump chime) | maybe a little chat ping, the live chat cheering |
| `callback` | 🔇 | a regular bringing back a past night: maybe a soft "aww" from the crew, or the show's memory chime |
| `replay` | 🔇 (the replay plays its own whoosh as it starts: bar/replays.gd) | the moment's own sting again, slowed down with it, or a tape-rewind zip before it |
| `weather_turned` | ✅ the weather's own loops, mixing across to the new weather (the ambience follows the weather each frame) | a roll of thunder as a summer storm comes in |
| `bill_fight` | 🔇 | — |
| `dozed_off` | 🔇 | a soft snore under the tent's noise while they sleep (2), a startled snort as they wake |
| `drunk_call` | 🔇 | a phone's ringing tone, small and tinny, under the counter's hush (the caption's heartbeat sting carries it on TV) |
| `piggyback` | 🔇 | a grunt as they're hoisted up, then slow, heavy footsteps off into the street |
| `menu_changed` | 🔇 | chalk on the board (2) |
| `saved_for_them` | 🔇 | a ladle in the pot (2) |
| `camera_on` | 🔇 | the camera's beep for REC (1) |
| `camera_off` | 🔇 | the beep off (1) |
| `owner_noticed_camera` | 🔇 | a startled pop (1) |
| `owner_on_camera` | 🔇 | — |
| `plant_played` | ✅ the card slapped down, and the card's own sound | — |

## The rest of the night, and the screens

| What | Now | Wants |
|---|---|---|
| The tent going up (the loading screen) | ✅ a new bar: the tarp unrolled and snapping taut, the poles, the stools, the generator pulled into life, four bulbs, the gas ring, the broth poured, the boil, the neon (about 17s); reopening: unzipped, three bulbs, the gas, the boil, the neon (about 7s); stopped when the loading screen goes (`sound/opening_sounds.gd`) · the crew's captions: a shutter (casting the owner), a meow (the cat auditions), typing (the subtitle team) | — |
| The series opener, the 3am screens | ✅ the show's theme (an original fanfare, brass and drums, about 6s) under the series opener; its two-second bumper on the opener's title card, and in and out of the 3am screens | — |
| The weather changing (the rain card) | ✅ the loops fade across | — |
| The lights back on after the power cut | ✅ two bulbs' tink and buzz, the fridge shuddering on, the hum and sizzle fading back up | — |
| Pinning a line; a write-in kept, refused or played | ✅ a pin's click (`screen_pin`; unpinned, a click); kept, the pin's click; refused, a dull bup-bup (`screen_refused`); played, the card slapped down | — |
| The minute ratings: a bump, the night's peak | ✅ a rising blip (`screen_bump`); a three-note chime at a new peak (`screen_peak`) | — |
| The ratings at 3am | ✅ a snare roll swelling as the diary page comes up, then the reveal: a crash and a brass chord (`screen_drumroll`, `screen_reveal`) | — |
| The ladder: up a rung, or down | ✅ on the season's page: the brass climbing (`screen_rung_up`); down, the sad trombone; staying, the big fanfare | — |
| The season's finale and its page | ✅ the big fanfare, with drums (the founding regulars' too) | — |
| The Dalbam posts at 3am | ✅ a made-up app's two-note blip for each (`screen_post`) | — |
| The viewers' comments | ✅ a soft tick for each of the first eight (`screen_comment`) | — |
| The 3am diary (the book, the pages, the polaroids, the stamp, the end card) | ✅ the book's pages turning (`screen_page`), the stamp thunked down as it lands (`screen_stamp`), a camera's click for each polaroid (`screen_shutter`) | — |
| The edit suite (stepping in) | ✅ the tape deck's keys opening it, for each pick and scene, and the cut (`screen_tape`); "the PD could step in", a clock ticking (`screen_clock`) | — |
| Casting photos (the owner's, recasting a regular) | ✅ the owner's: the crew's shutter on the loading screen; recasting: a camera's click per photo as they come in (`screen_shutter`) | — |
| "Previously on…" | ✅ a whoosh in, the style's sting on each beat (whoosh, dun, pop, sad, thunder), dun or boing on the teaser, sparkle and the show's theme on the title card; music under the beats and teaser, a desk tune for each style (melodrama: the Canon, makjang: Danse macabre, variety: the William Tell galop, nostalgic: the Nocturne, stormy: Mars; `Story.RECAP_STYLES` "music"), handing to the theme on the title card | — |
| Closing up at 3am (stools stacked, the tarp down) | ✅ three stools stacked, the tarp pulled down (`sound/night_sounds.gd`) | — |
| The title screen | ✅ Arirang | — |
| Buttons and menus (the desk, Esc, Options) | ✅ a soft click (Effects) | — |
