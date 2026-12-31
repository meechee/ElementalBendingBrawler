# Elemental Combat

An original four-element martial arts arena brawler, built with **Godot 4.8 stable**.
Two to six fighters, one arena with cover, four trades: Stonewright (earth), Tidewright (water),
Galewright (air) and Emberwright (fire). Its world, names and art are its own.

![A Tidewright calls up High Water against an Emberwright hidden in steam](docs/screenshots/water_against_fire.jpg)
![A Stonewright's Quarry Day](docs/screenshots/earth_against_fire.jpg)
![A Galewright turns a kick of flame aside with a perfect guard](docs/screenshots/air_against_fire.jpg)

*Taken from duels between bots with a software renderer, not a real graphics card.*

## What this is today

The **proof of concept**: one arena and one fight, you against a bot, each with any of the four trades.
Start the game and choose **Fight**. Under it is the foundation every later piece of work stands on:

- **The duel.** First to three rounds of 90 seconds against one of three bots (Easy, Normal, Hard), with
  introductions, a slow-motion knockout, a result screen and a rematch. You move freely: the body faces
  where you walk, attacks and guard go where the camera aims, and Tab locks on if you want it to. Keep
  going the same way and the walk becomes a run; small stones and a loose rock are thrown on the run.
  Hard blows throw fighters, and being thrown into stone hurts more and cracks it. Guarding in the last
  tenth of a second takes no damage at all.
- **Sound and music**, every note and thud made by the scripts in `tools/sound/`: nothing is recorded or
  bought. The theme has four layers that come in as a duel heats up.
- A simulation that runs at 60 ticks a second with no graphics, so it can be tested and replayed exactly.
- One arena, the Quarrelstone: a 36 m ring of packed sand inside a broken stone rim, with six
  fire bowls in the rim and nothing standing on the black and white disc in the middle. Every fighter starts
  behind a low wall of their own; between neighbours stands a pillar or a boulder, by turns, so every
  start mirrors the next. Cover blocks movement and shots. Walls and boulders crack and break.
  Its stonework, dragon columns, banners, crowd and town are modelled and painted by scripts in `art/arena/`.
- Fighters with movement, health, breath, guard, knockback, hit pause and knockouts.
- An element interface. Every attack button is the trade's own element, and damage climbs light, heavy,
  special, signature:

  | Trade | Light (free) | Heavy (15 breath) | Special (30 breath) | Signature (full focus) |
  |---|---|---|---|---|
  | Stonewright | **Mason's Three:** cobbles struck out of the floor, 4 | **Heave the Lintel:** a slab erupts 2 m ahead, launches, and stays 12 s as cover, 14 | **Stomp and Send:** press to raise a rock (real cover), press again to send it, 22 | **Quarry Day:** the floor breaks open and stone pillars march out, 35 |
  | Tidewright | **Running Line:** three lashes of a water whip, 4 to 6, the last pulls | **Sluice Gate:** a wave that carries people off, 15 | **Skipping Stones:** three discs that skip over the floor, 7 each | **High Water:** a column of water that falls along a lane, 35 |
  | Galewright | **Threading Palms:** palms of wind, each a step round the target, 3 to 4 | **Mill Turn:** a ring of wind all round, 10 | **Bent Reed:** a crescent that bends with the stick, 12 | **Tower Wind:** a whirlwind that lifts, carries loose stone and throws, 28 |
  | Emberwright | **Bellows Combo:** two fists and a kick of flame, 5 | **Kiln Door:** a wide turning kick with a wall of flame, 16 | **Spark Volley:** darts of fire, 6 each | **Firing Day:** a breath in, two kicks and a cone of fire, 40 |

  Every trade also has a guard and a dodge of its own, and its own way of going from one move into the next.
- **The fight changes the arena.** What the elements do to the floor stays there and reacts:

  | Mark | Left by | What it does |
  |---|---|---|
  | Raised stone, 12 s | Stonewright heavy and special | Cover anyone can break, 30 durability |
  | Wet ground, 2 m, 8 s | Tidewright heavy, special and dash | Tidewrights are 15% faster and pay 25% less breath; Stonewrights and Emberwrights slide a metre when they stop |
  | Burning ground, 1.5 m, 5 s | Emberwright heavy | 3 damage a second to anyone but its owner |
  | Steam, 3 m, 4 s | Fire meeting water, either way round | Uses both up. Hides whoever stands in it and blocks the view through it, until they attack or are hit |

  Any wind clears steam. Mill Turn and Bent Reed feed a fire once: it grows, lasts longer and becomes the
  Galewright's. Water turns raised stone to mud, half as tough with half its time left. Fire makes stone
  glow for 6 s, and the next hit bursts it for 8 damage within 2 m. Every number is in
  `game/core/ground/rules.tres`.
- Rounds and matches for 2 to 6 fighters (**Custom match**), with a simpler practice bot.
- The look: drawn 3D fighters with ink lines and two-tone shade, bodies that move on every frame, painted
  effects drawn 20 times a second, and four graphics levels, picked in the menu and remembered.
- 507 automated tests, a 200-match bot soak, a render check, a launch of the real game in every
  display choice, and Windows and macOS builds on every pull request.

What it is **not** yet: there is no character creator, no team mode, no lobbies and no online play, and the
balance between the trades has only been measured with bots. Every rule, timing and balance number is in
[docs/COMBAT_RULES.md](docs/COMBAT_RULES.md). See [docs/DECISIONS.md](docs/DECISIONS.md) for every
gap and every call that was made.

## Run it

**Just want to play?** Download the newest Windows or Mac build from
[Releases](https://github.com/meechee/ElementalBendingBrawler/releases); its notes say how to open it the first
time. To publish a new one, open **Actions**, **Release**, **Run workflow** on GitHub and pick the branch. It tests
and builds the game, starts it on real Windows and Mac machines and then publishes it (`.github/workflows/release.yml`).

### On Windows (first target)

1. Install [Godot 4.8 stable](https://godotengine.org/download/archive/4.8-stable/) (the standard build,
   not .NET). The exact version is pinned in `.godot-version`.
2. Clone this repo, open Godot, choose **Import**, pick `project.godot`, then press **F5**.

Or from a terminal in the repo folder:

```
godot --path .
godot --path . -- --demo              # skip the menu, watch six bots
godot --path . -- --duel=normal       # straight into a duel: easy, normal or hard
godot --path . -- --duel=hard --trades=fire,water   # and who fights: yours first
godot --path . -- --tier=ultra        # ultra, high, medium or low
godot --path . -- --window=1920x1080  # a window of that size, for this run only
godot --path . -- --display=windowed  # fullscreen, exclusive or windowed, for this run only
```

The game opens **fullscreen at the screen's own resolution**. The menu's **Display** choice (borderless
fullscreen, exclusive fullscreen, window) and **F11** change that, and the choice is remembered. The
engine opens a remembered choice directly, so a saved window never flashes fullscreen first.

Godot's own `--windowed` and `--resolution` do **not** work on this game, and no script can make them:
the engine opens the window before any script runs, hides its own switches from scripts, treats
`--windowed` as "do nothing" in a running game, and ignores `--resolution` for a project that opens
fullscreen. Use the two arguments above, which go after the bare `--`. (`--fullscreen` and
`--maximized` do work, and with a saved Window choice so does `--resolution`.)

Every pull request also builds `ElementalCombat.exe`: open the pull request's **Checks**, pick the CI
run, and download the `ElementalCombat-windows` artifact. The file is not code-signed, so Windows
SmartScreen will warn; choose **More info**, then **Run anyway**.

### On macOS (second target)

The same steps work with Godot 4.8 for macOS. CI also builds a universal app (`ElementalCombat-macos`).
It is ad-hoc signed and not notarized, so Gatekeeper blocks it after download. Either approve it under
**System Settings, Privacy & Security, Open Anyway**, or run
`xattr -dr com.apple.quarantine "Elemental Combat.app"`. Sharing it with friends properly needs an Apple
Developer ID certificate and notarization.

### Controls

| | Keyboard and mouse | Gamepad |
|---|---|---|
| Move | W A S D | Left stick |
| Look / aim | Mouse | Right stick |
| Light | Left click or J | X |
| Heavy | Right click or K | Y |
| Special | E or L | Right trigger or RB |
| Signature (needs full focus) | Q | B |
| Guard | Shift | Left trigger or LB |
| Mobility (dash) | Space | A |
| Hide or show the controls panel | F1 | |
| Fullscreen or window | F11 | |
| Turn to the opponent and stay on them (lock) | Tab or middle click | Press the right stick |
| Pause: settings, start over, leave | Esc | Start |

Press early: a press is kept for a moment and used as soon as the fighter can. Light three times, or held,
is a string of three. A light or heavy that lands leads straight into a stronger attack, a dodge gets you
out of most things, and a dodge through a blow costs almost nothing. Dodge as you hit the floor to roll up.

With one local player, a panel in the bottom right corner lists these buttons with the names of your own
trade's moves and what each costs. A move you cannot afford right now is dimmed.

With one local player the camera sits behind that fighter, a small mark shows where a throw will go, and
the aim is helped a little onto whoever is near the middle of the view. Pillars and raised stone that get
in the way of the camera turn see-through. With two or more local players, or bots only, everyone shares one view of the floor.

## Test it

```
tools/run_tests.sh            # everything; ends with ALL CHECKS PASSED or CHECKS FAILED
tools/run_tests.sh fighter    # only tests with "fighter" in the name
tools/export.sh               # build Windows, macOS and Linux, self-check the packed build
xvfb-run -a -s "-screen 0 2560x1080x24" tools/capture.sh    # screenshots, needs a Vulkan driver
godot --headless --path . -s tools/soak.gd -- matches=200   # long bot soak
godot --headless --path . -s tools/soak.gd -- pair=earth,fire matches=100 moves   # one pairing, and what each attack did
godot --headless --path . --fixed-fps 60 -s tools/frame_times.gd -- seed=3 ticks=3600   # the slowest frames of a duel, and what was built on them
godot --headless --path . --fixed-fps 60 -s tools/stock_brushes.gd   # after changing an effect: which strokes the loading card has to cut
godot --path . --fixed-fps 60 -s tools/move_shots.gd -- out --window=1920x1080       # every attack, from the player's camera
godot --path . --fixed-fps 60 -s tools/ground_shots.gd -- out --window=1920x1080     # what a fight leaves on the floor
godot --path . -s tools/closeups.gd -- out tier=ultra --window=2560x1440             # close views of shadow edges and outlines
xvfb-run -a -s "-screen 0 1920x1080x24" tools/check_display.sh                       # launch the game in every display choice
```

`move_shots.gd` also fails if any attack deals no damage to a target standing in its lane. On a real
desktop run `SETTLED=1 tools/check_display.sh` (or `tools\check_display.ps1` on Windows) to also check
the mode the system reports once the game is up; windows open and close for about a minute, and the
player's own saved choice is never read or changed.

On Windows without a Unix shell use `powershell -ExecutionPolicy Bypass -File tools\run_tests.ps1`.
Both scripts stop a step that hangs (ten minutes for the import, three for the load check, fifteen for
the tests; set `IMPORT_TIMEOUT`, `CHECK_TIMEOUT` or `TEST_TIMEOUT` in seconds to change them). The
PowerShell script was run end to end with PowerShell 7 on Linux; on Windows its first run found the
load check hanging, which is fixed, and it has not been rerun there since.

Godot can exit with success after a script failed to compile or after no test ran. `run_tests.sh`
guards against that: it imports first, loads every script, shader, scene and resource, requires the
number of tests that ran to equal the number that exist, and scans the logs for engine errors.

| Layer | Folder | What it proves |
|---|---|---|
| Rules | `tests/unit` | Damage, breath, guard, timing, cover states, collision, match flow, menus |
| Replay | `tests/replay` | The same inputs give the same match, tick for tick |
| Bot matches | `tests/sim`, `tools/soak.gd` | Whole matches finish with no crash, stuck fighter or runaway state |
| Network path | `tests/net` | Two copies of the simulation stay in step trading inputs over the transport interface |
| Looks | `tools/capture.sh` | Shaders compile and frames render, in 16:9 and 21:9. Saved, not yet compared |
| Window | `tools/check_display.sh` | The real game, launched 13 ways, opens in the display choice it was given |

## What has and has not been verified

Verified in a Linux cloud container with Godot 4.8 stable:

- All 475 tests pass. 48 six-bot matches and 600 duels, 100 of each pairing, finished
  cleanly on the foundation; the 200-match soak runs in CI on every push.
- In 128 rounds between two Hard Stonewrights the middle round took 46 to 47 s, 63% took 40 to 60 s and
  none reached the clock. Hard beat Easy in 16 matches of 16.
- The game renders with a software Vulkan driver and the frames were looked at, including every attack
  from the player's camera and close views of shadow edges and outlines.
- The real game was launched 13 ways under a bare X server (first run, each saved choice, each
  argument, a settings file from the older build) and each time decided on, and was opened by the
  engine in, the display choice it was given.
- Windows, macOS and Linux builds export. The packed Linux build boots, finds its data and plays 300
  ticks of a six-bot match.

Verified on Windows with an RTX 5080 at 3440x1440, at commit 6b45b8b (the foundation as merged): 213 of
213 tests, all 13 ways of launching the game, F11, all 16 attacks from the player's camera, attacks
beside cover, and the follow camera. At 5369965:

- 189 of 189 tests, shadows, floor outlines, the brazier, the clock, fullscreen and the controls panel.
- No frame over 30 ms once the loading curtain lifts (worst 25.4 ms). On Ultra with v-sync, 158 to 159
  frames a second on average. The 1% lows (53 to 55) were taken while another game was using the card,
  so they are not a clean number.

Not verified:

- The marks on the floor, the steam and the reactions on a real graphics card: not how they look in
  motion, and not what they cost in frame time.
- A clean frame rate since 5369965.
- That the macOS app starts at all.
- Balance between people. Between two bots on Hard every pairing of different trades is inside 45 to 55
  rounds in 100 (16 to 20 matches a pairing, so the gaps left are inside the noise). Bots do not
  play the way people do.
- How the controls and the third-person camera feel with real hands on a mouse or gamepad. Input
  mapping is tested with injected events only.
- How the sound and music actually sound. They were made and checked by measurement only: pitch, harmony,
  loudness, seamless loops, no clipping. Nobody has listened yet.
- The duel on a real graphics card, and how it plays with hands on it.

## Repo layout

```
project.godot          engine settings; only the integration thread edits this
export_presets.cfg     Windows, macOS and Linux (smoke test) builds
.godot-version         the pinned engine version, read by scripts and CI
game/
  shared/              interfaces every lane depends on (change-controlled)
  core/                simulation: fighter, combat, cover, rounds, input sources
  arena/               the Quarrelstone: layout, cover, paint and models
  camera/              third-person and shared cameras
  elements/<id>/       element.tres, moves/*.tres, and that element's scripts
  vfx/                 toon, outline and painted shaders, graphics tiers, drawn effects
  characters/          the rig interface and the placeholder mannequin
  bot/                 the duellist (three levels) and the simpler sparring bot
  duel/                staged shots and the tally of a one-against-one match
  ui/                  menus/ hud/ creator/ lobby/
  audio/               what plays when, and the packed sounds (bank/)
  net/                 empty, owned by a later lane
services/lobby/        empty, for the lobby code service
tests/                 unit/ replay/ sim/ net/ visual/, plus the test runner
tools/                 test, export, capture and soak scripts
platform/              macos/ windows/ notes on signing and shipping
docs/                  ARCHITECTURE.md, COMBAT_RULES.md, DECISIONS.md, FIGHTER_BODIES.md, FIGHTER_MOTION.md, rules, screenshots
```

### Rules that keep parallel work from colliding

- A lane edits only its own folders. A change to `game/shared/` is its own small pull request, merged
  before anything that uses it.
- Only the integration thread edits `project.godot`, `export_presets.cfg` and `game/main.*`.
- New moves are a data file plus at most one script each. Elements, moves and graphics tiers are found
  by scanning folders, so adding one never edits a shared list.
- Main always runs. Nothing merges with a failing check.
- Every asset gets a line in `CREDITS.md`.

How the pieces fit, and how to add a move, an element, a rig or an input source, is in
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).
