# Decisions and gaps in the foundation

The design bible decides most things. This lists where the foundation followed it only partly, where
the bible was silent and a call was made, and what is simply not built. Numbers are the bible's
starting values unless noted, and every one is there to be tuned.

## Calls made

| # | Area | What was done | Why |
|---|---|---|---|
| 1 | Collision | Hand-written: the arena is a circle, cover is circles and turned boxes with a height, fighters and shots are circles. No physics engine. | The bible rules physics out for gameplay. It also makes the simulation fast and exactly repeatable. |
| 2 | Camera | One local player gets the bible's third-person camera. Zero or several local players share one view of the whole floor. | The bible only describes third person, which cannot serve two people on one screen. Split screen is not built. |
| 3 | Shot height | Shots fly at chest height (1.1 m). Low walls (1.2 m) stop them. | There is no crouch or vault yet, so "hides a crouch" has nothing to hide from. |
| 4 | Time up | The side with the most health takes the round; a tie is a draw and is replayed. | The bible's crumbling outer floor is not built. |
| 5 | Shared moves | Mobility is one dash and the signature is one placeholder (Focus Burst, full focus) for all four trades. Light, heavy and special are each trade's own. | Every attack is elemental. Any slot an element fills overrides the default. |
| 6 | Test runner | A small runner in the repo (`tests/run_tests.gd`), no add-on. | The bible flagged gdUnit4 on 4.8 as unverified. It was not evaluated. |
| 7 | Bot soak | 200 six-fighter matches on every pull request, as a separate CI job. | Matches the bible. The 5,000-match nightly balance run is not set up. |
| 8 | Screenshots | Rendered and uploaded on every pull request in 16:9 and 21:9. Not compared with approved images. | There is no approved look yet, and a software renderer will not match a GPU pixel for pixel. |
| 9 | Input wire format | Five bytes: two for the stick, two for aim, one for buttons. Each stick axis is clamped on its own and the fighter limits the length. | Clamping the length inside the encoder changed the bytes on a second pass and made replays drift. The replay test caught it. |
| 10 | Hit pause | A pause set on a tick starts counting on the next tick. | Otherwise attacker and target froze for different lengths depending on slot order. |
| 11 | Per-fighter key light | Each fighter's light direction follows the camera (up and to one side). | The bible asks for a key light independent of the sun; it does not say where it sits. |
| 12 | Outline width | Constant in screen pixels, scaled with window height. | Follows the bible. Width from vertex colour and thicker lines on the shadow side are not done. |
| 13 | Graphics tiers | One `GraphicsTier` resource, four presets in `game/vfx/tiers/`. No tier sets a frame cap. Default is High, or Medium on a Mac. | Later effects read `GraphicsSettings.current`. |
| 14 | Title | "Elemental Combat" lives in `GameInfo.TITLE`. `project.godot` and `export_presets.cfg` repeat it and must be changed by hand. | A public release may need a subtitle. |
| 15 | `main` branch | Started with a short README and `.gitignore` so pull requests have a base. | The repo was empty. |
| 16 | Git LFS | Set up for binaries under `game/`. Nothing uses it yet; the arena's models stay out of it, see A2. | The first binary asset that does will need `git lfs install`. |
| 17 | Arena layout | 12 pieces of cover: six low walls 3 m in front of the starts, and a ring at 7.5 m with three pillars and three boulders by turns. Nothing within 6.5 m of the centre (there was a brazier until A14). | The first layout (19 pieces, two rings near the middle) left no open floor. Fairness is by mirror: a third of a turn and the mirror between neighbours both leave the arena unchanged, and a test checks it. |
| 18 | Follow camera | It comes after the fighter on a spring that never swings, so a dash gets about a metre and a half ahead of it. Cover never moves it (see 44). In an arena with a solid wall it tries a handful of boom angles and lengths each frame and keeps the cheapest. The view always tilts to keep the whole fighter in frame. | Measured over whole fights, stone, dashes and the wall made it jump up to 1.1 m from one frame to the next; now it is under 0.3 m. Tested at about 2,000 places on the floor in 16:9 and 21:9. |
| 19 | Shared camera and HUD | The clock and round line sit in the band of cards along the top. The shared camera fits everyone standing below that band. | They used to sit over the fighters. |
| 20 | Window | Fullscreen at the screen's own resolution by default; borderless, exclusive or a window from the menu, F11 to flip. The choice is saved twice: `settings.cfg` for the game, and `window.cfg`, which the engine itself reads at start-up (`project_settings_override`), so a saved window opens as a window with no flash of fullscreen. For one run: `-- --window=WxH` or `-- --display=<id>`. | Asked for after the first play test. The first version promised that the engine's `--windowed` and `--resolution` would win for a run. They cannot: the engine hides its own switches from scripts, `--windowed` does nothing in a running game (`main.cpp`: `if (init_windowed) { //do none..`), and `--resolution` is ignored when the project opens fullscreen. A real launch on Windows showed it; the unit test had fed the switches in by hand. `tools/check_display.sh` now launches the real game 13 ways. |
| 21 | Loading curtain | The first eight frames of a match are drawn behind a plain screen while one of every effect and the announcer's lettering are shown out of sight. | To move first-use shader and glyph work out of the fight. Not measured on a graphics card yet. |
| 22 | Sun shadows | Faces within about 9 degrees of edge-on to the sun are drawn as shade in the toon and painted shaders. Shadow filter quality and cascade blending are tier settings; the atlas is 8192 on Ultra and High. | A stretched shadow map on grazing faces showed as saw-teeth on a real graphics card. |
| 23 | Shots beside cover | A shot ignores cover it overlaps at launch, except for a thin core (0.1 m), until it has cleared it. The arena edge is treated the same way. | A wide shot (the 0.85 m wave, the 0.6 m crescent) died at launch when its caster stood beside a boulder, and hiding beside cover is the point of the arena. Cover in the lane still blocks, and a shot fired with the nose against cover still dies. `tests/unit/test_attacks_beside_cover.gd` fires every attack from against every kind of cover on the real arena. |
| 24 | Raised rock beside cover | Stomp and Send may raise its rock up to 0.6 m from the wished spot when cover is in the way. | It could not be raised at all alongside a low wall. |
| 25 | A stone sent is not a stone broken | Sending a raised rock or a boulder fires the cue `cover_sent` (a dust ring), not `cover_rubble` (a large star). | The star covered the caster on every send. |
| 26 | Effects face the player | Light and heavy effects are built upright (standing arches, walls, tongues of flame) or carried on a drawn lob, never flat on the floor or edge-on to the follow camera. A hit star grows with damage and is capped at a fifth of the screen height from the camera in use. | From behind and above, a flat or edge-on shape is a thin line, the fighter's own body hid anything at hand height, and a star close to the camera filled the screen. The old Kiln Door crescent was also drawn behind the fighter. `tests/unit/test_effects_readable.gd` pins size, uprightness and colour rules. |
| 27 | Palette rules in code | Earth's rock is warm grey with a malachite band and moss-tinted dust (`EarthStone`); every air shape has a lavender edge at least as heavy as its fill; fire's cores are peach-white and nothing in fire is yellow. | The bible's palette. The element colours themselves live in each `element.tres` and are pinned by a test. |
| 28 | Camera keeps the whole body | The follow camera's tilt limits are taken over feet, shoulders and head, a little in front of and behind the fighter's centre. | With the camera nearly overhead (back against tall cover) the part of the body nearest the bottom of the frame is the shoulders, not the feet. 249 of 93,985 frames over 24 bot fights lost them; none do now, on 16:9 and 21:9. |
| 29 | Screenshot tool steps in real frames | `tools/capture.gd` steps one tick per engine frame with drawing switched off between shots. | Drawn effects age on the engine's frame clock. Stepping the fight in a tight loop froze every hit star since the last shot into the picture, so earlier screenshots looked more cluttered than the game. |
| 30 | Marks are circles | What a fight leaves on the floor is a list of circles with timers, decided in the simulation. The painted edge wanders a little either side of the true one. | Cheap to hash, replay and send. Exact shapes would cost far more and nobody could tell in play. |
| 31 | Tidewright special leaves water | The last disc of Skipping Stones leaves a wet patch where it lands. | With marks from heavies and the dash only, six bots kept 1.5 marks on the floor and made 3 clouds a minute. This gives about 2.2 marks and 5 clouds. Giving the Emberwright's special fire too made it busier, and fire then won 29 of 48 matches. |
| 32 | Steam and sight | A fighter in steam is made out within 1.5 m, by anyone in the same cloud, by teammates, and for one second after attacking or being hit. A cloud also blocks a view that passes through it. Whoever stands inside sees out. | The drawn cloud is solid, so the rule matches the picture, and hiding has a price. |
| 33 | Close attacks wear stone | Light and heavy attacks damage raised stone and boulders within their reach. | Only shots did before, and a slab in your face that ignores blows reads as a fault. |
| 34 | Glow needs half a second | A stone lit by fire bursts on the next hit only after 30 ticks. Water puts a glow out. | Otherwise one Spark Volley both lights and bursts it, and nobody can react. |
| 35 | Steam and the player | Steam is opaque. A cloud the player stands in, or that comes between them and their camera, thins to a painted ring of mist on the floor. | The player must always see their own fighter and where the cloud ends. |
| 36 | A sent rock flies at whoever is faced | Stomp and Send aims from where the rock stands to the enemy within 15 degrees of the way the Stonewright faces, not along the facing. A fighter hidden by steam is not picked. | One of the two has nearly always moved since the rock came up, so a rock sent along the facing flew past. In 10 bot duels against fire, 5 of 85 presses landed and earth won none; after the fix, and with the bot no longer waiting to send a rock that costs nothing, earth won 10 of 30. |
| 37 | Raised stone is at least 1.3 m tall | The rules file sets a least height, and the slab uses it over its own number when that is lower. | At 1.1 m the top was exactly as high as a shot flies, so a slab stopped nothing. |
| 38 | Free movement | By default the body faces where it walks and comes round at 22% of what is left each tick, 4 to 16 degrees: about a third of a second for an about-turn. Attacks and the guard snap to the aim in the rules; the drawn body swings after them at 36 degrees a tick and stays square for 14 ticks. One bit of the input record (`squared`) holds the body to the aim instead, for the lock and for a second stick. | Asked for after the first clips. Being always square to the opponent made every step a sidestep. |
| 39 | Pace | 0.15 s to a walk, 0.1 s to stop. The same way for 24 ticks becomes a run, 36% faster. Being hit, guarding, a planted move or a throw over the shoulder ends it. A dash comes out running. | The design's feel targets ask for one second of running up; in a 36 m arena bots then hardly ever ran. |
| 40 | Thrown into stone | Knocked into cover or the arena wall at 7 m/s or more: 4 damage, off your feet, 12 ticks longer dazed, and the stone takes 18. | The arena should take part in every exchange. |
| 41 | Duel health 190 | Only in `MatchConfig.duel()`. | At 100 a round between good bots lasted under half a minute; the target is 40 to 60 s. It was 160 until strings and follow-ups made landed hits count for more, and 180 until the other three trades were ready (68). |
| 42 | Perfect guard | Raised 6 ticks or fewer before the blow: no damage, no breath, and the Stonewright's guard answers with a shoved wall. The guard must have been down for 20 ticks first. Heavies still break it. | So mashing the button does not earn one. |
| 43 | Aim help | None behind you. In front, whoever is within 22 degrees of the middle of the view at arm's length, narrowing to 7 at ten metres. In the open the aim meets the middle of the view 12 m ahead, because the camera looks over one shoulder. | Light help was asked for. The mark on the display shows exactly where a throw goes. |
| 44 | Glassy stone | No cover ever moves the follow camera. What stands between it and the fighter is drawn 80% see-through, more the nearer it is to the eye, and not at all while the eye is inside it. | With up to eight raised stones in a duel the camera spent much of it overhead, and looking over low walls and boulders made it bob. |
| 45 | Slow motion | `DuelDirector` lowers the physics tick rate for the knockout and always puts it back. The rules count ticks, so nothing in them changes. | `time_scale` would also slow the menus, the camera and the display. |
| 46 | Sound without files from outside | Noise, sines, struck-stone modes and plucked strings in numpy, packed as compressed `.res`. Not `.wav`, which this repository sends to Git LFS. | Everything stays our own, and a plain clone or zip has the sound in it. |
| 47 | Attacks flow | A press waits up to 10 ticks for its turn. After a blow has gone out, a light goes on to the next of its string or to another attack from 60% of its recovery, a stronger attack may follow a weaker one that landed, and a dodge may start from 35%. Holding light plays the string out. | Moves that must finish before the next one starts feel stiff however good they look. |
| 48 | A dodge slips blows | Ticks 2 to 10 of a dodge cannot be hit. A blow that passes through gives 6 focus and 15 breath back. | Dodging into an attack should be the brave answer and pay for itself. |
| 49 | Combos fade | From the fourth hit in a row each does 12% less, never under 40%, and lifts less. A volley counts once. A fallen fighter can roll up as they land with a dodge. | Long strings may look good and must not decide a round. |
| 50 | Planted moves shrug off small blows | Heave the Lintel, Stomp and Send and Quarry Day are not stopped by a blow of 7 or less until they have gone out. | Otherwise a light beats everything slow. |
| 51 | An answer cannot be answered | What a perfect guard throws back can be guarded but not perfectly. | Two good bots passed the same answer to and fro until the clock ran out. |
| 52 | Effects at 20 pictures a second | Effects are still timed in drawings of 5 ticks, and `Stepped.age()` shows them every 3 ticks, part of the way between two drawings. | Bodies now move on every frame, and effects at 12 looked like a different film beside them. |
| 53 | Give in the camera | `CameraFeel` adds a trail behind a fighter who sets off, a wider lens at speed, a knock along a blow for the two in it, and a closer lens while a signature gathers. It comes to rest by itself and Screen shake in the settings scales it. | Force has to be felt as well as seen. The old shake jumped from one place to the next. |
| 54 | Locked on, sideways goes round them | With the lock on, the stick is read from the line between the fighters, and close in the view swings 23 degrees aside. | At arm's length the player's own back hid the opponent. |
| 55 | Colours of the trades | Brown rock without ochre, sand dust, deep blue water, pale wind with a sky-blue edge, orange fire with a yellow and then nearly white heart. `ElementDef.badge` is the colour on bars and cards. Replaces 27. | They follow the reference pictures for the fighters. Fire and earth, and water and air, are told apart by lightness and shape, so rock stays dark and only fire glows. |
| 56 | Meshes for effects are made before the fight | Stones are cut once per kind and variant, a metre big, and shown at the scale wanted. Cracks grow and close in a shader, paints are shared, and `VfxDirector.prewarm()` makes one of each. CI times every frame of a duel and fails on one over 50 ms. | Cutting a stone to size took up to 9 ms, and a ring of pillars held the picture for 150 ms. |
| 57 | Each trade joins its moves its own way | `ElementDef.links` names a `Links` script that says when one move may cut another short. Earth keeps the first one: a landed blow opens the next. Water has `Flow`: any different move follows as soon as the blow is done, hit or miss, and the same move again waits. | Timing is what a trade feels like in the hands, more than damage. |
| 58 | Water rebuilt | Lights 4, 4, 5 at 5 m, the third draws them in. A wave of 14 that carries people 8 m. Three discs of 7 that glance off stone once and slow whoever takes all three. The guard sends a shot back, or leads a close blow past. The dodge bends 45 degrees. High Water falls 12 m down a lane. | It lost nearly every duel, and stood still to do it. |
| 59 | Flowing shapes are bent on the graphics card | `Bodies.along()` gives one shared mesh a line of up to 32 points; `flow.gdshaderinc` bends it, smooth between them. | Rebuilding them in script gave corners, and cost time on every drawing. |
| 60 | A sound per trade and button | The bank has `<trade>_<light, heavy, shot, gather, blast, dash, guard, hit>` for water, fire and air. | A fight should be told apart with the eyes shut. |
| 61 | Fire rebuilt | Every blow carries the body forward and no stick takes it back. `Press`: only a clean hit links, a miss or a guard plays the whole recovery. Punch, punch, kick at 3 m; the kick opens the Kiln Door; the dodge ends in a flying kick on a second press; the last dart bursts; a perfect guard burns whoever struck; Firing Day leaps 3 m and burns a 10 m cone. | It fought like everybody else, and won by firing its darts while running away. |
| 62 | What lies on the floor asks whether feet touch it | `Fighter.treads()`, and `MoveBehaviour.flies()` for a move that is off the floor without the rules lifting the body. | A Flue Jump crosses fire and water unharmed, and the hits still land where they are drawn. |
| 63 | Bots get out of a signature they cannot stop | They hit somebody winding up only when their light would interrupt it, and dodge away otherwise. | They walked into every Quarry Day. The middle earth round is 48 s with 69% in 40 to 60 s. |
| 64 | Air rebuilt | A Galewright is never where it was. Each palm steps round whoever is near, or weaves from side to side; the third lets the Mill Turn start part of the way round. The Bent Reed is thrown out to one side and comes back in to the aim, and finds a way round a stone by itself. The dodge circles whoever is marked, or goes straight up with the stick at rest, and `Turn` lets it out of any recovery. The guard turns shots aside, and a perfect one steps behind whoever struck. Tower Wind catches, carries and throws, and takes loose stones with it. | It stood still, waved, and lost every duel. |
| 65 | Updraft | 50 ticks in all and 3.4 m up, over most of what crosses the floor. Nobody lands on a pillar. | The brief's 5 m left the picture, and a fighter on a pillar cannot be reached by two of the trades. |
| 66 | Wind is painted silk | `wind.gdshader` draws broad see-through bands with white streaks and a bright line down each side, and opens them up near the eye. | It is how the picture of the air fighter shows it. Solid pale ribbons read as glass or metal, and hid the fight when they passed the camera. |
| 67 | No volley locks you in place | Between two shots of a volley there is a tick free of the first one's daze, and a guard held through it comes up at once, though never as a perfect one. Bots do it too. | One dart that landed brought the other three with it, so two trades decided rounds in under half a minute with one button. |
| 68 | The four trades against each other | Set by duels between hard bots, 28 to 60 matches a pairing. Duel health 190 (was 180). Fire's punches start in 8 ticks and carry 2.2 m, its kick does 8, its Kiln Door shrugs off blows of 5 or less. Water's lashes start in 8 and do 4, 5 and 6, its wave 15. Air's palms start in 6 and its Bent Reed does 12. Share of rounds won: earth 53 to water's 47, earth 54 to fire's 46, air 55 to earth's 45, water 52 to air's 48, fire 51 to air's 49, water 50 to fire's 50. The middle round lasts 28 s (fire against fire) to 51 s (earth against earth). A palm goes at whoever it was meant for, wherever the step has carried it. | Air had won 14 of 16 against fire and fire's special did most of its work. No person has played these numbers yet. |
| 69 | A hard landing | Whoever comes down at 7 m/s or more lies there for 16 ticks, where nothing can hit them. The dodge still rolls them up at once. | Someone thrown two metres up used to land on their feet with full control, which made the biggest hits feel soft. |
| 70 | A won round is over | Nothing still in the air or burning on the floor hurts anybody once the round is decided. | The winner could be hit, or even knocked out, by the loser's last shot. |
| 71 | Hard bots use a perfect guard | They know they have made one, drop the guard and strike back. | They stood behind it while the other fighter recovered. |
| 72 | Lashes end on whoever they hit | The first two swing a metre past the target and no further, and the third stays wrapped round them while they are drawn in. | At arm's length the water went on for metres past the fight. |
| 73 | Elements go round the whole body | Wind and water wind up round a fighter from the floor (`FxCoil`) and let go at the blow; their guards are hoops and a whirl as big as the fighter; High Water is five ropes that braid and then fan out. Always with gaps. | Small effects in front of the hands were hidden by the body from the player's camera, and solid ones hid the fight. |
| 74 | Flame is one drawing everywhere | `fire.gdshader` cuts hooked tongues out of a body by where it is across it as the eye sees it, and every colour inside follows the same outline. `ground_flame.gdshader` draws the same flame standing. Both fists burn through a string. | Straight spikes and flat petals did not look like the flame in the picture of the fire fighter. |
| 75 | The display keeps to the edges | Breath and focus stand in the lower corner on the player's side. Under each health bar its owner is told their hits in a row (blows within 0.85 s of each other, until they are hit back) and what they just did. Everything on it moves every frame. | The bars stood over the fighter's legs, and "Perfect guard" in small type was missed. |
| 76 | The limb that strikes burns | An Emberwright's fists keep a pilot light while a foot is the weapon or while they are near the chest, and the kicking foot carries the flame. | The fire of both fists hid the face in the wind-up an opponent has to read. |
| 77 | Wind shows who is in it | Wherever wind passes in front of the one it is wound round, as the camera sees it, it goes see-through (`before_them()` in `flow.gdshaderinc`). | The guard's hoops crossed the face and Mill Turn's ring hid the turning foot. |
| 78 | What the floor throws up | Feet, slides, falls and dodges raise dust on sand and stone and spray on wet ground (`FloorFx`). Broken stone is dust anywhere. | Sand dust rolled across the middle of a pool. |
| 79 | Behind the wall | The walk goes on under the stands as paved stone, in shade, and stone within two metres of the lens fades whether or not it stands before the fighter. | With the camera at the rim up to a third of the picture was near black, and a column passing the lens covered half of it. |
| 80 | Blows in the hands | A gamepad shakes for blows given, blows taken (lower and longer), guards, slams and the knockout, and only for that player's own. It can be turned down or off. | Every blow was seen and heard and none was felt. How it feels in a real pad is unverified. |
| 81 | Told when hidden | The corner says "Hidden in steam" while no opponent can make the player out. | Steam hides a fighter from the other side only, so the player had no way to know it was working. |
| 82 | The lock is on a spring | The locked view gathers speed after somebody who dashes past, on a critically damped spring with the same lag behind a steady turn as before. | It set off at full speed, up to 350 degrees a second, which was measured on the Windows machine. |
| 83 | Nothing fills the lens | Wind, water and fire thin out within a couple of metres of the lens, pennants over the rim make way with the rim, and a stone's ink goes before the stone as it fades. | White slabs, a red rag along the top and black flashes were the ugliest single frames in whole fights. |
| 84 | Played, not watched | Found by playing with keys and a free camera instead of watching bots (2026-12-31): the last blow lands in the player's own view for 0.15 s and then it is a cut to the side; whoever is held up by stone has the speed they really get on by; a press there is no breath or focus for is answered once, with the element fizzling out. | The swing to the side turned the view by up to 139 degrees in under 0.2 s. `vel` stayed at the wished speed against a wall, so the legs strode up to 0.8 m into the stone. The refusal was repeated on each of the 10 ticks a press is kept, and drawn as a hit star. |

## Calls made for the arena's look

| # | Area | Call | Why |
|---|---|---|---|
| A1 | Models from code | The stonework is modelled by Python in `art/arena/` and painted by shaders. No image generator, no downloaded models, no paid tools. | Every stone can be changed and rebuilt in a minute, and there is no question about who owns it. |
| A2 | No Git LFS for the models | The packed meshes (about 6 MB) are a plain file in git. | A computer without git-lfs checks out a text pointer, and the arena would be empty. Revisit if the file starts changing every week. |
| A3 | A new look | Mitch replaced the sandstone cistern with a picture on 2026-12-30: packed sand, a black and white disc, fire bowls, full stands, red dragon columns, torn banners, green roofs, blue sky. | "Use this as the baseline for our premium arena now." |
| A4 | Same fight | Size, starts, cover spots and collision did not change, but for the middle (A14). The pillars became red column stumps, the low walls lengths of broken rim. | The duel was tuned on this layout. |
| A5 | Fire bowls in the wall | The picture stands its six bowls on the sand. Ours stand in alcoves in the rim. | On the sand each would be a new piece of cover. |
| A6 | Our own marks | Banners carry three balanced stones. The picture's emblem, and anything from a show or another game, stays out. | The game must be original. |
| A7 | Sun | Higher than before (56 degrees), from the side of the first start. One warm shade tint, `SHADE_TINT` in `game/arena/paint/shade.gdshaderinc`, the same in `game/vfx/painted.gdshader`. | The picture is lit so, and the sand stays clear of the rim's shadow. |
| A8 | Sand | The picture's ochre in soft patches and out by the kerb, a step paler where most of the fighting is. | Fighters have to stand out on it. In the open the Stonewright's darker ochre is 2.2 to 1, white 2.2, wine red 4.7 and navy 5.4, for colour-blind eyes too (simulated). By the kerb, in firelight, ochre and rock fall to 1.5. |
| A9 | Nothing solid without cover | Rubble and tufts stay at the foot of the wall. The stones round the disc, the skids and the scorches are painted flat. | Players would hide behind them. A test checks every corner of every mesh. |
| A10 | Ink on everything | Cover has the widest line (1.6 pixels at 1080p), the rim a finer one (0.9) that thins to a third with distance, the town the finest (0.8). | The picture is drawn that way, and the order still says what stops a rock. At 2.0 and 1.2 the brickwork was busier than the fight. |
| A11 | Crowd | About 1,000 painted cut-outs in one draw, darker towards the back, on the 12-a-second clock. A few are restless; they jump for a big hit and roar at a knockout, and the fires leap with them. | Full stands, quieter than the fight and cheap. |
| A12 | What the tiers change | Only how full the stands are, whether they move, and the dust. | Two players on different settings must see the same fight. |
| A13 | No light shafts, fog volumes or reflections | Left out on purpose. | They would lay soft gradients over a look made of hard-edged paint, and cost the most on weak machines. |
| A14 | Nothing in the middle | The fire bowl on the disc, which had been the brazier, is gone. | Mitch asked for an open middle and the picture has one. The bowl also hid the player for half a second whenever they ran behind it. Over 60 duels between hard bots a round still lasts 45 seconds (46 before), and 68% fall in the 40 to 60 second target (63% before). |
| A15 | The camera backs into the stands | With the back to the rim the follow camera goes on back past the wall, up to 4.4 m, and whatever of the rim lies between it and the ring is left out of that camera's picture (`paint/opening.gdshaderinc`). It goes less far the more it looks along the wall. | It used to climb to 4.9 m and look 64 degrees down, turning up to 23 degrees in one frame as a fighter was thrown at the wall. Now the view does not change at all there. An arena with `camera_room` 0 keeps the old way. |
| A16 | Dark stands, warm rim | The stands and the crowd are darker towards the top and duller in colour, the bowls throw firelight 9.5 m, on to the sand, and the cracks in the rim glow on the edges of the slabs and in the air over them. | Beside the picture ours was evenly lit, the sand paler and the crowd bluer. Now the floor is the brightest place, and the fight is on it. |
| A17 | Few embers on the disc | The black half has a handful of cracks with fire in them and no pale flakes. | The flakes looked like a fault. More embers would look like hot floor, which is something the fight makes. |
| A18 | Dark behind the wall | Looking along the wall from inside the stands (A15), the seats, the crowd and the ground near the camera sink into the dark. | The seats are hollow. In daylight they looked like boxes hanging in the air. |

## Built in part

- **Guard:** cuts damage from the front by 70%, costs breath, breaks to a heavy or when breath runs out.
  The Stonewright's perfect guard answers with a shoved wall.
- **Focus:** fills from damage dealt and taken. A full bar buys the shared placeholder signature, Focus
  Burst. Each trade's own signature is not built.
- **Light attacks:** one hit per press. The bible's three-hit strings are not built.
- **Heave the Lintel:** the slab is the hitbox, so someone pressed right against the Stonewright or
  behind them is safe. If cover already stands where the slab would rise, the hit still happens and no
  slab is left.
- **Sluice Gate:** rolls 6 m and pushes. The bible's extra 4 damage for pushing someone into a wall is
  not built.
- **Threading Palms:** steps 30 degrees round the target on a hit, the way the stick leans, and is
  stopped by cover.
- **Kiln Door:** the crescent stays dangerous for its whole 15 active ticks.
- **Stomp and Send:** two presses, the rock is cover, loose boulders can be sent. Posing and effects are
  placeholders.
- **Skipping Stones:** three discs. No ricochet, no slow on the third.
- **Bent Reed:** bends with the stick and can reach round a narrow pillar. No special handling of cover.
- **Spark Volley:** four darts on one press. The fourth does not burst.
- **Cover:** durability and three drawn states. Boulders do not roll or get pushed. Broken boulders
  return after 30 seconds, and wait if a fighter stands on the spot.
- **Network:** only the path is proven. Two copies of the simulation stay identical trading inputs with
  a fixed input delay. Host authority, prediction, snapshots and correction are the lobby lane's work,
  and one test is written to fail on purpose once snapshots exist, as a reminder.
- **Bots:** `DuelistBot` (three levels) is for the Stonewright mirror: it sees late, fights in moods, hides
  behind stone and uses the signature. Custom matches use `SparringBot`, one simple level that does not
  use cover on purpose.

- **The fight changes the arena:** the marks, the reactions, a first drawing of each and bots that read
  them. Nothing on the HUD to say "you are hidden", and guards and signatures leave no marks
  until those moves are real. Six bots at the limits have been looked at from above; six players have not.

## Not built

Spectator pebbles. Teams in the menu (the core supports them and they are tested). Key rebinding. Drawn
fighters, signatures and duel rules for the other three trades. The character creator. Lobbies and codes.

## Things to check first on real hardware

Checked on an RTX 5080 at commit 5369965: the Windows build starts and holds its frame rate on Ultra,
shadows and floor outlines are clean, and no frame is over 30 ms after the loading curtain. Still open:

1. `tools\check_display.ps1`: the real game in every display choice on Windows. It has only been run
   with PowerShell 7 on Linux, where a bare X server cannot hold a window fullscreen, so the mode the
   system reports once the game is up has never been checked anywhere.
2. The redrawn light and heavy attacks from the player's camera, in motion: can the element be told
   from the hit star at a glance?
3. Attacks from beside cover on the real build (Sluice Gate from (-2.5, 5.5) was the failing case).
4. The follow camera with the back against a pillar or the rim, and at the start of a round.
5. Clean 1% lows with nothing else using the graphics card, and frame rate on High, Medium and Low.
6. Mouse look and soft lock feel right with real hands.
7. Frame rate with every mark at its limit (six wet, six burning, three clouds, eight stones). It has only
   been drawn on a software driver.
