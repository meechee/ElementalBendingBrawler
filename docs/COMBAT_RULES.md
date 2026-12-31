# The rules of the fight

Everything that makes the fight what it is, apart from how it looks: movement, blows, timings, the four
trades, the floor, the arena and the balance. It is written so that the same fight can be built again in
another engine. The numbers are in [`rules/rules.json`](rules/rules.json), and the tables at the end of this
page show the same ones. Both are written by `tools/write_rules.gd` out of the files the game runs on.

Why a rule is the way it is stands in [DECISIONS.md](DECISIONS.md), mostly in rows 36 to 72 and 89. The code is
short and is the last word: `game/core/fighter/fighter.gd`, `game/core/combat/`, `game/core/ground/ground.gd`
and one small script for each move in `game/elements/<element>/`.

## What it is measured in

- Time is in ticks, 60 a second. The rules move one whole tick at a time and never look at a clock, so the
  same buttons always give the same fight. Drawing runs at whatever rate the screen has, between the ticks.
- Lengths are metres and speeds metres a second. Seen from above, x runs to the right and z towards the
  bottom of the page. For an engine that measures in centimetres with Z up and Y to the right of X, such as
  Unreal, (x, z) times 100 is (X, Y), and angles keep their sense.
- No physics engine takes part. A fighter is a circle of 0.45 m, 1.8 m tall. Shots are circles that fly at
  1.1 m, chest height. Cover is circles and turned boxes with a height; whatever is lower than a shot flies
  does not stop it.

One tick, in this order: every fighter's buttons are read, every fighter takes a step, fighters who overlap
are pushed apart by half each, everything thrown moves and hits, then the floor counts down and burns.

What one player sends in a tick is five bytes: the stick (two), the aim (two) and one for six buttons, plus
one bit for "stay square to the aim". Player, bot, replay and network all go through it.

## Moving

- Walking speed is 6 m/s times the trade's own share. It takes 37 m/s² to get going and 55 to stop.
- 24 ticks in one direction turn a walk into a run, 36% faster. A dash comes out running. A blow taken, the
  guard, a planted move or turning about ends it. A run into a planted move ends in a skid (30 m/s²).
- The body faces where it walks and comes round by 22% of what is left each tick, at least 4 and at most 16
  degrees. An attack or the guard faces the aim at once in the rules; the drawn body swings after it at 36
  degrees a tick. For 14 ticks after an attack the body stays square to the aim.
- With the lock on, or a second stick held, the body stays square to the aim and the feet go any way.
- Bursts (dashes, lunges, side steps) reach full speed over three ticks and run out over the last ones. See
  `Stride`: distance and time are the move's, only the spread over its ticks changes.
- Gravity is 30 m/s².

## Buttons, and how moves join

Six buttons: light, heavy, special (`ranged`), guard, dodge (`mobility`) and signature. When two go down on
the same tick the later one in that list wins.

- A press waits up to 10 ticks for its turn. One made after the move's own blow has gone out waits until that
  move opens up. Presses during a hit pause count.
- Lights make a string of three. Another light within 24 ticks of the last one's full length is the next blow
  of it. Holding the button plays the string out.
- An attack may follow a weaker one: light, heavy, special, signature. Nothing cuts into a signature.

When the next move may cut in is what a trade feels like in the hands, more than damage is. "Settles" is the
tick the move's recovery begins.

| Next | Earth, `Links` | Water, `Flow` | Fire, `Press` | Air, `Turn` |
|---|---|---|---|---|
| Next light, or something stronger, after a hit | settles + 3 | see below | only after a clean hit: settles + 3 | settles + 3 |
| The same after a miss | 60% of the recovery | see below | never | when it is over |
| A different move | by strength, as above | settles, hit or miss | a heavy only after the third light | by strength, as above |
| The same move again | light only | light: settles + 3; others when over | light only | light only |
| Dodge after a hit | as the blow goes out | as the blow goes out | startup + 3, towards them only | as the blow goes out |
| Dodge after a miss | 35% of the recovery | settles | when it is over | settles |
| Guard | 60% of the recovery | 60% | 60%, after a clean hit | 60% |
| Walk off | 50% of the recovery | 50% | 50%, after a clean hit | 50% |

A clean hit is one that no guard was in the way of. The third palm of an air string that lands starts the Mill
Turn 5 ticks into its startup. A dodge turns into an attack from half way, or 3 ticks after it sets off if a
blow has just gone past.

## Health, breath and focus

- A duel starts with 190 health a round (a brawl of more with 100). First to three rounds of 90 seconds. When
  time is up the healthier one takes the round. Health and breath are full again each round, focus is kept.
- Breath is 100 and comes back at 20 a second, 30 ticks after it was last spent. Holding the guard costs 6 a
  second.
- Focus is 100 and pays for the signature. A point of damage dealt gives 1.25, a point taken 0.625.
- Nothing hurts anybody once a round is decided.

## Being hit

In this order:

1. Somebody getting up, or in the safe ticks of a dodge, is not hit. The first blow a dodge slips gives back 15
   breath and 6 focus and opens the dodge to an answer.
2. **Perfect guard**: the guard went up 6 ticks or fewer ago, had been down for 20, and the blow comes from
   the front and does not break guards. No damage, no breath, and the trade's own answer. An answer can be
   guarded but never perfectly.
3. **Guard**: from the front it takes off 70% of the damage and pays one breath for each point taken off. A
   quarter of the push stays. Heavies and signatures break it: full damage and push, and 45 ticks more daze.
   Running out of breath breaks it too, with the damage still reduced.
4. **Standing through it**: some slow moves are not stopped by a small blow until they have gone out ("not
   stopped by" in the tables). It still hurts.
5. Otherwise the move in progress is lost. The push fades by 25 m/s² and the daze is counted in ticks.

- A close blow freezes both fighters for its pause, a thrown one only whoever it hits.
- The fourth blow in a row and each after it does 12% less, never under 40%. A volley counts as one.
- A blow with lift takes the target off their feet. In the air each next blow without lift of its own pops them
  up again, less each time (6.5 m/s less 0.8 for each blow in a row).
- Coming down at 7 m/s or faster they lie there for 16 ticks, where nothing can hit them. Getting up gives 20
  safe ticks, which end if they attack. Pressing the dodge as they land rolls them up at once.
- Pushed into stone or the wall at 7 m/s or faster: 4 damage, off their feet, 12 ticks more daze, and the
  stone takes 18.

## Aim

Attacks go where the camera looks, meeting the middle of the view 12 m ahead. In front only, whoever is within
22 degrees of the middle at 2.5 m, narrowing to 7 at 10 m, is aimed at instead. Nobody hidden by steam is.

## The four trades

Close attacks hit everyone within reach and width that no cover stands in front of. Lights that are thrown do
half damage from 4 m on.

**Earth, the Stonewright.** Planted, and makes its own cover.
- *Mason's Three*: three cobbles, the third harder.
- *Heave the Lintel*: a slab comes up 2 m ahead, throws whoever stands there and stays as cover, 2 by 0.6 m.
- *Stomp and Send*: the first press raises a rock 1.6 m ahead. The second sends it (10 ticks, then 12 of
  recovery, no breath) from where it stands to whoever is within 15 degrees of the facing. With no rock of its
  own it sends a boulder or somebody else's rock within 3 m. A sent rock breaks any raised stone it meets, and
  a glowing one does 6 more.
- *Terrace*: a perfect guard shoves a wall 3 m forwards.
- *Ground Swell*: the dodge goes through low walls and raised stone.
- *Quarry Day*: rings of pillars at 3, 6 and 9 m, 15 ticks apart, out from under the floor, so cover does not
  help and being in the air does. One ring at most catches a fighter. Three pillars stay as cover.

**Water, the Tidewright.** Never stops, and is quicker for whoever varies.
- *Running Line*: two lashes, and a third that reaches further and draws them in by 1.5 m, never closer than
  1.1.
- *Sluice Gate*: a wave that pushes hard and leaves water where it ends.
- *Skipping Stones*: three discs, 8 ticks apart, that glance off stone once. All three on the same fighter slow
  them to 70% for 60 ticks.
- *Turn the Current*: a perfect guard sends a shot back at its thrower, or leads a close attacker 1.5 m past and
  leaves them facing away for 26 ticks.
- *Slipstream*: the dodge can be bent by 45 degrees either way.
- *High Water*: a column that falls 12 m down a lane 3 m wide after 5 ticks, in 14, and leaves water at 4 and 9 m.
  Only the wall and pillars stop it.

**Fire, the Emberwright.** Only goes forwards, and pays in full for a miss.
- *Bellows Combo*: punch, punch, kick. Each carries the body up to 2.2 m, stopping 1.35 m from the target.
- *Kiln Door*: a wide kick that leaves fire on the floor.
- *Spark Volley*: four darts, 7 ticks apart, thrown walking in. The last bursts, 1 m across.
- *Backdraft*: a perfect guard burns whoever is within 2 m. An ordinary one takes only half off a sent rock.
- *Flue Jump*: the dodge flies over whatever is on the floor. A second press or a light makes it a kick, from
  tick 7 of the flight, and a kick that lands opens the first punch.
- *Firing Day*: a 3 m leap and a cone of 10 m that takes 12 ticks to get there. It leaves fire at 3.5 and 7.5 m.

**Air, the Galewright.** Never where it was.
- *Threading Palms*: each palm steps. Squared up to somebody within 6 m it goes round them by 30 degrees, the
  third by 60; otherwise a metre to the side. The stick picks the side.
- *Mill Turn*: one whole turn that hits all round.
- *Bent Reed*: with the stick to a side it sets out up to 60 degrees off and comes back in to the aim. Without,
  it goes straight, or finds its own way round a stone.
- *Weathervane*: an ordinary guard turns a shot 50 degrees aside, a perfect one a quarter circle. A close blow met
  perfectly finds the Galewright behind whoever threw it, 10 ticks later.
- *Circle Slip*: the dodge goes round whoever is marked within 14 m. With the stick at rest it is the *Updraft*,
  straight up 3.4 m and down again, 50 ticks in all.
- *Tower Wind*: a whirl that opens to 6 m in 14 ticks, breaks guards, lifts people and loose stones, carries them
  round at 2.7 m and throws them out at the end. 8 of the 28 damage comes with the catch. Stopping the Galewright
  drops everybody.

## The fight changes the arena

What a fight leaves behind is a list of circles with an owner and a time, and raised stones.

| Mark | Size and time | What it does |
|---|---|---|
| Raised stone | 12 s, 30 durability | Cover anyone can break. Three for each fighter and eight in all; the oldest goes first |
| Wet ground | 2 m, 8 s | Tidewrights walk 15% faster and pay 25% less breath. Earth and fire slide a metre when they stop |
| Burning ground | 1.5 m, 5 s | 1 damage every 20 ticks to all but its owner's side, with no daze |
| Steam | 3 m, 4 s | Hides whoever is in it from those outside, and blocks a view through the inner 75% of it |

- Fire and water use each other up and leave steam. Whoever attacks or is hit in steam shows for a second, and
  within 1.5 m, or in the same cloud, everybody is seen.
- Any wind clears steam. Mill Turn, Bent Reed and Tower Wind feed a fire once: 2.25 m, 5 s more, and it is theirs.
- Water on raised stone makes it mud: half as tough and half the time left. Once only.
- Fire makes raised stone and boulders glow for 6 s. From half a second later the next hit bursts the stone: 8
  damage within 2 m. Water puts the glow out.

Which attack touches the floor where, and how wide, is `floor.touches` in the JSON file.

## The arena

A circle of 18 m. Six starts at 13.5 m from the middle, each 3 m behind a low wall of its own, with a pillar to
one side and a boulder to the other. A sixth of a turn mirrors the next start, so no place is better than another. A
duel uses two that face each other. Nothing stands within 6.5 m of the middle. Stone within reach of a close
attack takes its damage too.

## Bots

Three levels: they see the other fighter 30, 18 or 11 ticks late and choose badly 35, 14 or 4% of the time.
Every number is under `bots` in the JSON file. They press the same buttons as a player and know nothing a player
could not see. They are what the balance was measured with, so they are worth carrying over before anything
is tuned again.

## Balance

Rounds won in 100 by the first of each pair, 120 matches a pairing (about 490 rounds) between hard bots,
2026-12-31:

| | Rounds |
|---|---:|
| Earth against water | 54 |
| Earth against fire | 55 |
| Air against earth | 52 |
| Water against air | **61** |
| Fire against water | 56 |
| Fire against air | **58** |

The aim is 45 to 55. **Air is too weak against water and fire** and has not been tuned since this was measured;
the other four are inside or within a point of it. With 60 matches two of these looked better than they are, so use at
least 120 (`tools/duel_stats.gd`). Between hard bots the middle round is 50 s for earth against earth, 42 for water against
air and 29 for fire against fire. Bots only: nobody has yet played enough rounds by hand to say whether people find the
same balance.

What was learnt on the way, and would be learnt again:

- A volley whose shots each daze for longer than the gap between them wins rounds with one button. There has to be a
  free tick between two shots.
- Two perfect guards that can answer each other never stop. An answer must not be answered perfectly.
- A sent rock has to fly at the target from where it stands. Sent along the facing it nearly always missed.
- Raised stone as tall as a shot flies stops nothing. It is 1.3 m, for shots at 1.1.
- A wide shot thrown from beside cover must not be stopped by that cover.
- Blows of 7 or less must not stop the slow earth moves, or a light beats everything.
- At 100 health a duel round was over in half a minute. At 190 most of them last 40 to 60 seconds between Stonewrights.
- Dashes that go from standing to full speed in one tick look like a cut in the film. Three ticks are enough.

<!-- Written by tools/write_rules.gd from here on. -->

## Every move

Startup, active and recovery are ticks; 60 are a second. "Lands" is the startup in seconds. A move with
several blows has a line for each. What the extras mean is under "The four trades" above.

### Stonewright, earth: walks 5.5 m/s, runs 7.48 m/s

| Move | Button | Startup | Active | Recovery | Lands | Damage | Push | Lift | Daze | Pause | Reach | Radius | Speed | Costs | Walk | Notes |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| Mason's Three 1 | light | 10 | 3 | 12 | 0.17 s | 4 | 3.5 |  | 17 | 4 | 10 | 0.16 | 20 |  | 0.75 | far_scale 0.5; far_from 4; count 1 |
| Mason's Three 2 | light | 10 | 3 | 12 | 0.17 s | 4 | 3.5 |  | 17 | 4 | 10 | 0.16 | 20 |  | 0.75 | far_scale 0.5; far_from 4; count 1 |
| Mason's Three 3 | light | 10 | 3 | 18 | 0.17 s | 6 | 10 |  | 22 | 6 | 10 | 0.22 | 24 |  | 0.75 | far_scale 0.5; far_from 4; count 1 |
| Heave the Lintel | heavy | 25 | 6 | 25 | 0.42 s | 14 | 12 | 11 | 26 | 6 | 2 | 0.75 |  | 15 breath | 0 | breaks a guard; not stopped by 7 or less; slab_height 1.3 |
| Stomp and Send | ranged | 15 | 1 | 4 | 0.25 s | 22 | 14 | 4 | 22 | 8 | 30 | 0.55 | 24 | 30 breath | 0 | not stopped by 7 or less; 5 ticks before the next; launch_move_scale 0.7; grab_range 3; launch_recovery 12; launch_startup 10; raise_distance 1.6; rock_height 1.3 |
| Terrace | guard |  |  |  |  | 8 | 11 |  | 20 | 6 | 3 | 0.8 | 15 |  |  |  |
| Ground Swell | mobility | 3 | 17 | 5 | 0.05 s |  |  |  |  |  | 6 |  |  | 20 breath | 0 | safe from tick 2 up to 11 |
| Quarry Day | signature | 40 | 45 | 40 | 0.67 s | 35 | 15 | 10 | 34 | 10 | 9 | 0.55 |  | 100 focus | 0 | breaks a guard; not stopped by 7 or less; band 1.3; heights 1, 1.4, 1.9; pillars 6, 9, 14; ring_gap 15; rings 3, 6, 9; standing 3; standing_lifetime 720; standing_toughness 30 |

### Tidewright, water: walks 6 m/s, runs 8.16 m/s

| Move | Button | Startup | Active | Recovery | Lands | Damage | Push | Lift | Daze | Pause | Reach | Radius | Speed | Costs | Walk | Notes |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| Running Line 1 | light | 8 | 4 | 10 | 0.13 s | 4 | 3.5 |  | 14 | 3 | 5 |  |  |  | 1 | 50° wide; lunge 0 |
| Running Line 2 | light | 8 | 4 | 10 | 0.13 s | 5 | 3.5 |  | 14 | 3 | 5 |  |  |  | 1 | 50° wide; lunge 0 |
| Running Line 3 | light | 8 | 4 | 14 | 0.13 s | 6 | 3.5 |  | 16 | 4 | 7 |  |  |  | 1 | 20° wide; lunge 0; pulls 1.5 |
| Sluice Gate | heavy | 20 | 12 | 20 | 0.33 s | 15 | 16 |  | 24 | 6 | 8 | 0.85 | 16 | 15 breath | 0.5 | breaks a guard; count 1 |
| Skipping Stones | ranged | 15 | 3 | 15 | 0.25 s | 7 | 4 |  | 5 | 2 | 22 | 0.4 | 26 | 30 breath | 1 | count 3; interval 8; last_hitstun 14; skips 1; slows 60 |
| Turn the Current | guard |  |  |  |  |  | 6 |  | 26 | 5 | 5.5 |  |  |  |  | aside 0.9; beyond 1.5 |
| Slipstream | mobility | 3 | 14 | 3 | 0.05 s |  |  |  |  |  | 7 |  |  | 20 breath | 0.25 | safe from tick 2 up to 10; steer 45 |
| High Water | signature | 45 | 30 | 35 | 0.75 s | 35 | 15 | 8 | 34 | 10 | 12 |  |  | 100 focus | 0.3 | breaks a guard; falls 14; hangs 5; pools 4, 9; width 3 |

### Galewright, air: walks 6.9 m/s, runs 9.38 m/s

| Move | Button | Startup | Active | Recovery | Lands | Damage | Push | Lift | Daze | Pause | Reach | Radius | Speed | Costs | Walk | Notes |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| Threading Palms 1 | light | 6 | 3 | 12 | 0.1 s | 3 | 3 |  | 12 | 3 | 8 | 0.3 | 26 |  | 1 | aside 1; far_from 4; far_scale 0.5; round_within 6; step_degrees 30; step_most 2; step_ticks 9 |
| Threading Palms 2 | light | 6 | 3 | 12 | 0.1 s | 3 | 3 |  | 12 | 3 | 8 | 0.3 | 26 |  | 1 | aside 1; far_from 4; far_scale 0.5; round_within 6; step_degrees 30; step_most 2; step_ticks 9 |
| Threading Palms 3 | light | 6 | 3 | 14 | 0.1 s | 4 | 3 |  | 16 | 3 | 8 | 0.3 | 26 |  | 1 | aside 1; far_from 4; far_scale 0.5; round_within 6; step_degrees 60; step_most 3.5; step_ticks 13 |
| Mill Turn | heavy | 20 | 8 | 25 | 0.33 s | 10 | 13 | 2 | 20 | 5 | 3 |  |  | 15 breath | 0.5 | breaks a guard; 360° wide; lunge 0 |
| Bent Reed | ranged | 15 | 3 | 15 | 0.25 s | 12 | 13 |  | 16 | 4 | 20 | 0.6 | 20 | 30 breath | 0.7 | ahead 12; bend_degrees 60 |
| Weathervane | guard |  |  |  |  |  | 6 |  | 18 | 3 | 5 |  |  |  |  | aside_degrees 50; behind 1.5; round_ticks 10 |
| Circle Slip | mobility | 2 | 12 | 4 | 0.03 s |  |  |  |  |  | 5 |  |  | 20 breath | 0.25 | safe from tick 2 up to 10; marks_within 14; steer 60 |
| Updraft (stick at rest) | mobility | 5 | 40 | 5 | 0.08 s |  |  |  |  |  | 3.4 |  |  | 20 breath | 0 | safe from tick 4 up to 12; hangs 14; rises 14 |
| Tower Wind | signature | 40 | 60 | 30 | 0.67 s | 28 | 15 | 10 | 34 | 10 | 6 |  |  | 100 focus | 1 | breaks a guard; carries 2.7; catches 8; lifts 1.7; opens 14 |

### Emberwright, fire: walks 6.3 m/s, runs 8.57 m/s

| Move | Button | Startup | Active | Recovery | Lands | Damage | Push | Lift | Daze | Pause | Reach | Radius | Speed | Costs | Walk | Notes |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| Bellows Combo 1 | light | 8 | 3 | 12 | 0.13 s | 5 | 5 |  | 14 | 4 | 3 |  |  |  | 0.5 | 50° wide; carries 2.2 |
| Bellows Combo 2 | light | 8 | 3 | 12 | 0.13 s | 5 | 5 |  | 14 | 4 | 3 |  |  |  | 0.5 | 50° wide; carries 1.5 |
| Bellows Combo 3 | light | 8 | 3 | 18 | 0.13 s | 8 | 9 |  | 16 | 5 | 3 |  |  |  | 0.5 | 30° wide; carries 2.2 |
| Kiln Door | heavy | 25 | 15 | 25 | 0.42 s | 16 | 10 | 3 | 24 | 7 | 3 |  |  | 15 breath | 0 | breaks a guard; not stopped by 5 or less; 150° wide; carries 1; carried_by 20 |
| Spark Volley | ranged | 10 | 3 | 20 | 0.17 s | 6 | 3 |  | 4 | 2 | 24 | 0.2 | 30 | 30 breath | 0.6 | burst 1; burst_knockback 8; count 4; interval 7; last_hitstun 12 |
| Backdraft | guard |  |  |  |  | 6 | 9 |  | 20 | 5 | 2 |  |  |  |  | 100° wide; rock_share 0.5 |
| Flue Jump | mobility | 3 | 17 | 5 | 0.05 s | 10 | 10 | 3 | 20 | 6 | 8 | 1.5 |  | 20 breath | 0.25 | safe from tick 2 up to 10; kick_from 7; kick_recovery 12 |
| Firing Day | signature | 40 | 25 | 45 | 0.67 s | 40 | 15 | 10 | 34 | 10 | 10 |  |  | 100 focus | 0.3 | breaks a guard; 60° wide; fires 3.5, 7.5; leaps 3; leaps_from 22; rolls 12 |

## The arena's cover

| Kind | At (x, z) | Size | Height | Durability | Cracks at | Comes back |
|---|---|---|---:|---:|---:|---|
| low wall | 0, 10.5 | 4 by 0.8, turned 0° | 1.2 | 60 | 30 | next round |
| pillar | 3.75, 6.5 | radius 0.75 | 4 | never breaks |  |  |
| low wall | 9.09, 5.25 | 4 by 0.8, turned -60° | 1.2 | 60 | 30 | next round |
| boulder | 7.5, 0 | radius 0.95 | 1.8 | 40 | 20 | after 30 s |
| low wall | 9.09, -5.25 | 4 by 0.8, turned -120° | 1.2 | 60 | 30 | next round |
| pillar | 3.75, -6.5 | radius 0.75 | 4 | never breaks |  |  |
| low wall | 0, -10.5 | 4 by 0.8, turned -180° | 1.2 | 60 | 30 | next round |
| boulder | -3.75, -6.5 | radius 0.95 | 1.8 | 40 | 20 | after 30 s |
| low wall | -9.09, -5.25 | 4 by 0.8, turned -240° | 1.2 | 60 | 30 | next round |
| pillar | -7.5, 0 | radius 0.75 | 4 | never breaks |  |  |
| low wall | -9.09, 5.25 | 4 by 0.8, turned -300° | 1.2 | 60 | 30 | next round |
| boulder | -3.75, 6.5 | radius 0.95 | 1.8 | 40 | 20 | after 30 s |
