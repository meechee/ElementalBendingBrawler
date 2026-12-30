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
| 5 | Shared moves | Light, heavy and mobility are one generic strike, heavy strike and dash for all four trades. | The elements lane replaces them per trade. Any slot an element fills overrides the default. |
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
| 16 | Git LFS | Set up for binaries under `game/`. Nothing uses it yet. | The first binary asset will need `git lfs install`. |

## Built in part

- **Guard:** cuts damage from the front by 70%, costs breath, breaks to a heavy or when breath runs out.
  Perfect guard and each trade's own guard effect are not built.
- **Focus:** fills from damage dealt and taken. It buys nothing; the signature slot is empty.
- **Stomp and Send:** two presses, the rock is cover, loose boulders can be sent. Posing and effects are
  placeholders.
- **Skipping Stones:** three discs. No ricochet, no slow on the third.
- **Bent Reed:** bends with the stick and can reach round a narrow pillar. No special handling of cover.
- **Spark Volley:** four darts on one press. The fourth does not burst.
- **Cover:** durability and three drawn states. Boulders do not roll or get pushed. Broken boulders
  return after 30 seconds, and wait if a fighter stands on the spot.
- **Brazier and channel:** drawn. The brazier is unbreakable cover. Neither gives a bonus.
- **Network:** only the path is proven. Two copies of the simulation stay identical trading inputs with
  a fixed input delay. Host authority, prediction, snapshots and correction are the lobby lane's work,
  and one test is written to fail on purpose once snapshots exist, as a reminder.
- **Bot:** one placeholder level that chases, strafes, strikes, shoots and sometimes guards. It does not
  use cover on purpose.

## Not built

Knockdown and get-up invulnerability. Element interactions (steam, mud, embers, glowing rock). Spectator
pebbles. Teams in the menu (the core supports them and they are tested). A pause menu, key rebinding and
any setting besides the graphics tier. Sound. Real characters, faces, hair, clothing and animation. The
character creator. Lobbies and codes.

## Things to check first on real hardware

1. The Windows build starts and holds frame rate at each tier.
2. Shadows: edges are hard by design, but the software renderer showed stair-stepping on the floor.
3. Mouse look and soft lock feel right. The camera rises when squeezed against the cistern wall; that
   was only checked in screenshots.
4. Above 60 fps, movement is interpolated between ticks by Godot's physics interpolation and the camera
   updates every frame. That was not seen on a high-refresh display.
