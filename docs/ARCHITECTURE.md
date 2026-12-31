# How the foundation fits together

## One tick

```
BrawlMatch.step()                       rounds: countdown, fight, round end, match end
  SimWorld.step()                       tick += 1
    every Fighter.gather_input()        InputSource.sample() -> 5 wire bytes -> InputRecord
    every Fighter.sim_step()            buffer presses, run the move or walk, take knockback, collide
    fighters pushed apart
    every SimEntity.sim_step()          projectiles fly and hit, cover crumbles or returns
    nodes copied from simulation state  so the renderer can draw and interpolate
```

In a running game `BrawlMatch._physics_process` calls `step()` 60 times a second. Tests and bot soaks
call it directly, several thousand times a second, with no window.

### Rules that keep it repeatable

- The simulation never reads the clock, the renderer, the Input singleton or an unseeded random number.
- Time is whole ticks. Use `Sim.ticks(seconds)`.
- Everything a fighter does comes from its `InputRecord`. If a bot or the network needs to do something,
  it presses a button.
- Drawing code reads the simulation and never changes it. Effects and sound hear about things through
  `SimWorld.combat_event` and `SimWorld.cue`.

`SimWorld.state_hash()` turns the whole state into one number. Two runs that agree on it every tick are
the same match; the replay and network tests are built on that.

## The shared interfaces (`game/shared/`)

| File | What it is | Who uses it |
|---|---|---|
| `sim.gd` | Tick rate, pose clock, the six slot names | Everyone |
| `input_record.gd` | One fighter's input for one tick, five bytes on the wire | Players, bot, replays, network |
| `input_source.gd` | Anything that can drive a fighter | Same |
| `fighter_state.gd` | Snapshot of a fighter: position, health, breath, focus, move, tick | Replays, hashes, network snapshots |
| `move_data.gd` | A move as data: timing, damage, reach, cost, pose, effect | Elements, bot, HUD |
| `element_def.gd` | A trade: names, palette, walk speed, its moves | Elements, creator, menus |
| `combat_event.gd` | Hit, guard, guard break, knockout, cover changed, round and match over | HUD, effects, audio, bot, network |
| `look_record.gd` | The creator's part numbers, as bytes and as a share code | Creator, lobby |
| `transport.gd`, `local_transport.gd` | Send, receive, join, leave; and an in-memory version with delay and loss | Network, tests |
| `graphics_tier.gd` | One quality level | Effects, settings |
| `game_info.gd` | The title | Menus |

## Adding things

### A move

1. Copy a file in `game/elements/<id>/moves/` and edit it. `slot` is one of light, heavy, ranged, guard,
   mobility, signature. An element's move for a slot replaces the default in
   `game/core/combat/moves/defaults/`.
2. If the generic behaviour for the slot is enough (`StrikeMove`, `ProjectileMove`, `DashMove`), leave
   `behaviour` empty. Otherwise write one script that extends `MoveBehaviour` and point `behaviour` at
   it. `game/elements/earth/stomp_and_send.gd` is the worked example: two presses, something left behind
   between them, and a different cost for each.
3. For a drawn effect, write a `Node3D` script with `setup(element, move_data)` and point `effect` at it.
4. Set `pose` to a pose family the rig knows. A test fails if the rig does not know it.
5. Give an attack at least 5 ticks of `startup`, so that there is something to see before it lands. A test
   checks that too. It need not be a multiple of 5 any more: bodies are drawn on every frame.

Nothing else needs editing. `ElementRegistry` finds the file.

How a move joins on to others is in its data too: `string` holds the later blows of a chain as changes to
the first, `slips` the ticks a dodge cannot be hit in, `stands` the blow it shrugs off. `MoveBehaviour` answers when another move may begin: `settles_at()` for the
same button, `opens_at(slot)` and `leads_to(slot)` for others, `drives()` while the move itself carries
the body. `Fighter` keeps the early press and asks. `tests/unit/test_flow.gd` shows each rule at work.

### An element

Add `game/elements/<id>/element.tres` (an `ElementDef`) and a `moves/` folder. It appears in the menu.

### A drawn effect for a move

Set the move's `effect` to a script. For a close attack (`StrikeMove`), extend `SwingEffect`: build the
shapes in `_build()` along -Z from the fighter's feet, and change them in `_show(age)`. `age` counts
drawings of 5 ticks and is asked for on every frame, for the very moment the frame shows: look values up
with `Stepped.along([...], age)`, which runs through them without a corner, and compare with `<`, never
`==`. Turn things by `Stepped.since(born)`, let them sway by `Stepped.picture()`, and never use either as a
random seed: at every frame that is noise. A trail behind something is a `Traced`; a number the rules change
once a tick is shown through `Shown`. The strike fires the cue `swing` with `{data, facing, slot}` on its
first active tick and `VfxDirector` places the effect. For a thrown thing (`ProjectileMove`), the effect is
the body of the projectile: a `Node3D` with `setup(element, data)`, centred at chest height.
A thing that was already to be seen before it is thrown must be the thing that flies: the sent rock takes the
standing one's own drawing over, and the thrown cobble is built from the number of the one that hung there.
Whatever such a thing leaves on the floor goes there with `MoveFx.leave()` and not on the thing itself, or
the floor closes the moment the thing is gone.
`VfxDirector.prewarm()` shows one of every move's effect behind the loading curtain, so a new effect needs
no registration there either.

Build no mesh while the fight runs if it can be helped: cutting one in script takes milliseconds, and a
dozen on one frame is a stutter. Keep a few variants in a static dictionary, a metre big, and scale the
node (`Facets`, `FxShapes`, `Paint.splash`). `tools/frame_times.gd` prints the slowest frames of a duel
with what was put into the scene on each.

Cues in use: `swing`, `launch`, `impact`, `impact_cover`, `fade`, `stomp`, `rock_raised`, `dash`,
`no_breath`, `no_focus`, `cover_cracked`, `cover_rubble`, `cover_sent` (a stone thrown whole). From the
floor: `splash`, `fire_laid`, `steam`, `steam_cleared`, `fire_fed`, `burned`, `stone_muddied`,
`stone_glows`, `stone_burst`. From the body: `skid`, `land`, `tech` (a roll-up), `near_miss` (a dodge
that slipped a blow), `shrugged` (a planted move that took one), `slam`. From the Tidewright: `skip` (a
disc off a stone), `slowed`, `turned` (a shot sent back), `led_past`, `column_rises`, `column_falls`,
`column_lands`. From the Emberwright: `flying_kick`, `dart_bursts`, `backdraft`, `breath_in`, `cone`.
From the Galewright: `updraft`, `slips_behind`, `wind_gathers`, `tower_rises`, `stone_whirled`, `tower_throws`.
`ArenaSound.CUES` says what each sounds like; one that is not there is silent.

For anything that runs like a ribbon, take `Paint.node(null, paint)` with a shader that includes
`flow.gdshaderinc`, and call `Bodies.along(node, points, radii, foam)` in `_show()`. `WaterFx`, `FireFx` and
`WindFx` hold each trade's paints and shapes; `FxFlame` is the ready-made flash, jet or burst. `FxHandTrail` lays
one behind each hand during every attack of a trade that has a style for it.

### How a trade's moves join up

Extend `Links` (`game/core/combat/links.gd`), override `opens_at()` and `leads_to()`, and name the script
in the trade's `element.tres`. `flows_from_a_miss()` tells the bots.

### A character rig

Extend `FighterVisual`, build the body in `bind()`, and read `pose_family()` and `pose_phase()` each
frame. `Mannequin` is the placeholder and shows the 12-a-second stepping and the hit flash. Swap the
class created in `MatchScene.start()`.

### An input source

Extend `InputSource` and return an `InputRecord` from `sample()`. Read the world, never change it.
`SparringBot`, `ReplayInputSource` and `RemoteInputSource` are examples. Put it on
`CombatantConfig.input_source`, or teach `MatchScene` a new `controller` name.

### An arena

Extend `Arena`, register cover in `_build_cover()` with `add_round_cover` and `add_box_cover`, and
return spawn marks from `spawn_points()`. Draw cover as child nodes named `Whole`, `Cracked` and
`Rubble`; `Cover` shows the right one. Ink lines are meshes named `Line` under the piece they outline.

The Quarrelstone's own parts, all in `game/arena/`: `quarrelstone.gd` is the layout and collision,
`arena_dressing.gd` puts models on it, `arena_paint.gd` is the colour of every surface, `arena_detail.gd`
is what each graphics tier spends, `arena_life.gd` makes the crowd and the fires answer the fight.
The models and brush strokes are made in `art/arena/`; its README says how to change them.

### A test

Add `tests/<layer>/test_*.gd` extending `TestCase`. Every `test_*` method is a test with a fresh
instance. `make_world`, `add_fighter`, `script_of`, `step`, `make_match` and `bot_config` set things up.
A test that makes no checks fails.

## Collision

`CollisionWorld` holds the arena radius and a list of obstacles (circle or turned box, each with a
height). `move_circle` slides a fighter, `sweep_circle` finds what a shot meets first, `segment_clear`
answers "can A see B". A shot that starts out overlapping cover (its caster is standing beside it)
hands `sweep_circle` that cover as `grazed`, and only its thin core can hit it until the shot is clear. An obstacle only blocks things lower than its height, so a shot above a low wall
would pass.

## The floor

`SimWorld.ground` (`Ground`) is a short list of marks: circles with a kind (wet, burning, steam), an
owner and the ticks they have left. Raised stone is `Cover`, which also knows whether it is muddy or
glowing. `GroundRules` (`game/core/ground/rules.tres`) holds every number, and its `touches` table says
what each attack does to the floor, by `<element>/<slot>`. A new attack needs a line there and no code.

- Attacks reach the floor in four places: `strike()` as a close attack goes active, `dash()`,
  `shot_moved()` and `shot_ended()`. Each leads to `_touch()`, where the elements react.
- Limits are enforced as a mark is added: the fighter's own oldest goes first, then the arena's oldest.
- `hides(target, viewer)` is the one rule for steam. Bots, the soft lock, the follow camera and
  `GroundView` all ask it, so nobody is told where a hidden fighter is.
- `encode()` and `decode()` carry the whole list, 5 bytes and 19 more for each mark. It is part of the state hash, so
  replays cover it, and it is ready to go into a network snapshot.
- `GroundView` (`game/vfx/ground/`) draws it all and changes nothing. In an online match the host must
  not send the position of a hidden fighter at all; hiding the drawing is enough only on one machine.

## Rendering

- `toon.gdshader`: base colour and a painted shadow colour with a hard edge. The sun only decides which
  side of the edge a pixel is on. Fighters use their own key light. Rim band and hit flash are uniforms.
- `outline.gdshader`: inverted hull pushed out in screen space, so the line is a fixed number of pixels
  at 1080p and scales with window height. Faceted meshes need `Shapes.smooth_hull()`.
- `game/arena/paint/`: the arena. `stone.gdshader` lays brushwork over what each model corner carries
  (tone, edge light, openness to the sky, moss); `sand.gdshader` cuts the floor's marks and draws the disc;
  the rest are the bed under the flagstones, roofs, cloth, crowd, sky, flame, grass and small drifting
  things. Cover has the widest ink line, scenery a finer one. `shade.gdshaderinc` holds the one shade tint.
- `painted.gdshader`: painted surfaces outside the arena's own, with the same shade tint.
- `Stepped.drawing()` is the 12-a-second clock drawn effects are timed in. Fighters and stone move
  smoothly (`Stepped.part()`, `Stepped.flow()`).
- `GraphicsSettings.apply()` sets MSAA, render scale, post-process AA, shadow size and shadow filter
  from the tier; `apply_to_sun()` sets the cascades, their blending and how far shadows reach for the
  camera in use.
- A face nearly edge-on to the sun is drawn as shade (`sun_graze` in the toon and painted shaders), so
  it never shows a stretched shadow map.
- The outline hull is lifted in depth where it would sink under the floor, which draws the line where
  cover stands on the ground.
- `DisplaySettings` owns the window. The project opens fullscreen. A choice from the menu is saved to
  `user://settings.cfg` and mirrored to `user://window.cfg`, which the engine reads before it opens the
  window (`application/config/project_settings_override`). `-- --window=WxH` and `-- --display=<id>`
  apply to one run. The engine's own `--windowed` and `--resolution` cannot reach a script and do not
  work on a project that opens fullscreen; see call 20 in DECISIONS.md.
- Drawn effects are placed with local -Z along the fighter's facing and are looked at from behind and
  above. Build them upright or lifted: a shape flat on the floor or in the plane of the shot reads as a
  line from the follow camera. Capture tools must step one tick per engine frame, or effects never age.

## Cameras

- `FollowCamera` (one local player): a boom behind the fighter. Each frame it scores a few boom angles
  and lengths against the cover behind the fighter and keeps the cheapest, then tilts the view so the
  fighter's feet and head are inside the frame. `frame_point()` says where a world point lands on a
  screen of a given shape; the tests use it.
  Cover is left out of that: `in_the_way()` lists the stones to draw glassy instead. The rim of the
  Quarrelstone opens up round the eye (`camera_room`), or the eye slides along the inside of it.
  With the back to the rim the eye goes past the wall by up to `CollisionWorld.camera_room` metres, and
  the arena's shaders leave out what would stand in its way (`game/arena/paint/opening.gdshaderinc`).
  `lock` turns the view to the opponent and makes `LocalInputSource` hold the body square.
- `CameraFeel` is the give in the follow camera: trail, lens, knocks and shake, added to whatever
  `FollowCamera` works out.
- `DuelDirector` takes the follow camera over for the introductions, the knockout and the winner, through
  its `stage` share, and gives it back.
- `OverviewCamera` (everyone else): fixed direction, and the nearest eye position from which every
  standing fighter fits below the HUD band (`Hud.BAND_HEIGHT`) and inside the other edges.

## Sound

- `ArenaSound` (one per match) listens to the same cues and events the effects are drawn from and plays
  each where it happened. A new cue needs a line in `CUES`, or a case in `_on_cue`, and a level.
- `HouseSound` (one, in `main.gd`) has the music and the menu sounds and outlives every screen. A mood is
  how loud each of the theme's four layers is; `ArenaSound` asks for moods and for the music to make room.
- `SoundBank` finds every file in `game/audio/bank/` by name. `hit_light_1` to `_4` are takes of
  `hit_light`, and no take plays twice running.
- To change a sound: edit `tools/sound/build_sounds.py` or `build_music.py`, run it, then
  `tools/sound/pack_sounds.gd`. The same script always makes the same sound.
- Buses: `Effects` and `Music` under `Master`, made in code by `PlayerSettings`, with a limiter on `Master`.

## Screens

`main.gd` owns which screen is up: `TitleScreen`, `SetupMenu` (custom match), `MatchScene`, `MoveViewer`,
and over a match `PauseMenu` or `DuelResult`. Each only emits what was asked for. `UiKit` has the fonts,
colours and torn-paper shapes they share. `tools/menu_shots.gd` takes a picture of every one.
