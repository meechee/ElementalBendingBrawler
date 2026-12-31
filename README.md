# Elemental Combat

An original four-element martial arts arena brawler, built with **Godot 4.8 stable**.
Two to six fighters, one arena with cover, four trades: Stonewright (earth), Tidewright (water),
Galewright (air) and Emberwright (fire). Its world, names and art are its own.

![Third-person view](docs/screenshots/follow.png)
![Shared view of the whole arena](docs/screenshots/overview.png)

*Screenshots are from a software renderer in CI, not a real graphics card. Fighters are placeholder
mannequins.*

## What this is today

This is the **foundation**, not the game. It is the part every later piece of work stands on:

- A simulation that runs at 60 ticks a second with no graphics, so it can be tested and replayed exactly.
- One arena, the Quarrelstone: a 36 m cistern with an open middle around a brazier. Every fighter starts
  behind a low wall of their own; between neighbours stands a pillar or a boulder, by turns, so every
  start mirrors the next. Cover blocks movement and shots. Walls and boulders crack and break.
- Fighters with movement, health, breath, guard, knockback, hit pause and knockouts.
- An element interface. Every attack button is the trade's own element, and damage climbs light, heavy,
  special, signature:

  | Trade | Light (free) | Heavy (15 breath) | Special (30 breath) |
  |---|---|---|---|
  | Stonewright | **Mason's Three:** a cobble sent 2.5 m, 4 | **Heave the Lintel:** a slab erupts 2 m ahead, launches, and stays 4 s as cover, 14 | **Stomp and Send:** press to raise a rock (real cover), press again to send it, 22 |
  | Tidewright | **Running Line:** a 3.5 m ribbon whip, 3 | **Sluice Gate:** a wave that rolls 6 m and pushes, 12 | **Skipping Stones:** three discs, 6 each |
  | Galewright | **Threading Palms:** a puff that steps you 30 degrees round the target, 3 | **Mill Turn:** a 3 m ring of wind all round, 10 | **Bent Reed:** a crescent that bends with the stick, 16 |
  | Emberwright | **Bellows Combo:** a 2 m flame jet, 5 | **Kiln Door:** a wide flame crescent that hangs for three drawings, 16 | **Spark Volley:** four darts, 6 each |

  The signature button has one shared placeholder for now, **Focus Burst** (28, needs full focus).
  These are simple first versions: effects are flat drawn shapes, and each light press is one hit.
- Rounds and matches for 2 to 6 fighters, with a placeholder practice bot.
- The first pass of the look: two-tone cel shading, inverted-hull outlines, poses held at 12 drawings a
  second, a painted backdrop without lines, and four graphics tiers.
- 189 automated tests, a 200-match bot soak, a render check, and Windows and macOS builds on every pull
  request.

What it is **not** yet: no real character art or animation, no sound, no character creator, no lobbies
or online play, and no real signature moves. See [docs/DECISIONS.md](docs/DECISIONS.md) for every
gap and every call that was made.

## Run it

### On Windows (first target)

1. Install [Godot 4.8 stable](https://godotengine.org/download/archive/4.8-stable/) (the standard build,
   not .NET). The exact version is pinned in `.godot-version`.
2. Clone this repo, open Godot, choose **Import**, pick `project.godot`, then press **F5**.

Or from a terminal in the repo folder:

```
godot --path .
godot --path . -- --demo              # skip the menu, watch six bots
godot --path . -- --tier=ultra        # ultra, high, medium or low
godot --path . --windowed --resolution 1920x1080     # the engine's own window switches win for that run
```

The game opens **fullscreen at the screen's own resolution**. The menu's **Display** choice (borderless
fullscreen, exclusive fullscreen, window) and **F11** change that, and the choice is remembered.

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
| Back to menu | Esc | |

With one local player, a panel in the bottom right corner lists these buttons with the names of your own
trade's moves and what each costs. A move you cannot afford right now is dimmed.

With one local player the camera sits behind that fighter and aim soft-locks to whoever is near the
middle of the view. With two or more local players, or bots only, everyone shares one view of the floor.

## Test it

```
tools/run_tests.sh            # everything; ends with ALL CHECKS PASSED or CHECKS FAILED
tools/run_tests.sh fighter    # only tests with "fighter" in the name
tools/export.sh               # build Windows, macOS and Linux, self-check the packed build
xvfb-run -a -s "-screen 0 2560x1080x24" tools/capture.sh    # screenshots, needs a Vulkan driver
godot --headless --path . -s tools/soak.gd -- matches=200   # long bot soak
godot --path . --windowed --resolution 1920x1080 --fixed-fps 60 -s tools/move_shots.gd -- out   # every attack, from the player's camera
godot --path . --windowed --resolution 2560x1440 -s tools/closeups.gd -- out tier=ultra         # close views of shadow edges and outlines
```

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

## What has and has not been verified

Verified in a Linux cloud container with Godot 4.8 stable:

- All 189 tests pass. 200 six-bot matches finished cleanly on the first version of this work; the soak
  runs again in CI on every push.
- The game renders with a software Vulkan driver and the frames were looked at, including every attack
  from the player's camera and close views of shadow edges and outlines.
- Windows, macOS and Linux builds export. The packed Linux build boots, finds its data and plays 300
  ticks of a six-bot match.

Not verified, because the container has no graphics card, no Windows and no Mac:

- That the macOS app starts at all. The Windows build was run on an RTX 5080 at commit 9d11475; what
  that found is fixed here but has not been rechecked there.
- Whether the short loading curtain removes the stall in the first seconds of a match. It cannot be
  timed without a graphics card.
- Fullscreen at the screen's own resolution on a real display, and the Display choice.
- Balance. The new light and heavy attacks have had no tuning pass.
- How the controls and the third-person camera feel with real hands on a mouse or gamepad. Input
  mapping is tested with injected events only.
- Sound. There is none.

## Repo layout

```
project.godot          engine settings; only the integration thread edits this
export_presets.cfg     Windows, macOS and Linux (smoke test) builds
.godot-version         the pinned engine version, read by scripts and CI
game/
  shared/              interfaces every lane depends on (change-controlled)
  core/                simulation: fighter, combat, cover, rounds, input sources
  arena/               the Quarrelstone: layout and placeholder dressing
  camera/              third-person and shared cameras
  elements/<id>/       element.tres, moves/*.tres, and that element's scripts
  vfx/                 toon, outline and painted shaders, graphics tiers, drawn effects
  characters/          the rig interface and the placeholder mannequin
  bot/                 placeholder sparring bot
  ui/                  menus/ hud/ creator/ lobby/
  audio/ net/          empty, owned by later lanes
services/lobby/        empty, for the lobby code service
tests/                 unit/ replay/ sim/ net/ visual/, plus the test runner
tools/                 test, export, capture and soak scripts
platform/              macos/ windows/ notes on signing and shipping
docs/                  ARCHITECTURE.md, DECISIONS.md, screenshots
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
