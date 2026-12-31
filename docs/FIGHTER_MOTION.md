# Building a fighter's moves

How the fighters move, and how to write the clips for one. Read this before
writing or changing anything in `game/characters/rig/clips/`.

## How it works

The simulation decides everything that matters: where a fighter is, which
move it is in, how many ticks into it. The rig only watches and draws.

| File | What it does |
| --- | --- |
| `rig_pose.gd` | One pose, the way an animator would say it: hips, trunk, hands, feet. No joints. |
| `rig_clip.gd` | A move: key poses on the move's beats, and the effects the body sets off. |
| `rig_track.gd` | Lays a clip on the clock for one use, starting from the pose and the speed the body really has. |
| `rig_motion.gd` | The one body that never stops: clips, running, leaning, being hit, all joined up. |
| `rig_feet.gd`, `rig_stride.gd` | Feet that are planted on the floor and stay there, and the numbers of a walk. |
| `rig_solver.gd` | From a pose to 21 joints. |
| `rig_body.gd` | From joints to a picture: skin, cloth, hair, paint. It can be swapped without touching a clip. See [FIGHTER_BODIES.md](FIGHTER_BODIES.md). |

A pose is solved once a tick and drawn at whatever rate the screen runs.

Four rules hold everywhere, so that a clip never has to think about them:

- **Feet stand on the floor, not on the body.** A foot that is down stays
  where it is in the arena while the body goes over it, in a run and in a
  clip alike. When the body has left it behind, or the clip wants it
  somewhere else, it is lifted, carried and put down. Each foot keeps its own
  time, so a run can start out of any pose. A foot that waits for a clip to
  need it waits only where a leg can reach it, and one that would be dragged
  along the floor (`RigMotion.DRAG`) is picked up at once. The exceptions
  ride along with the body on purpose (`RigMotion.skating`): a dash, a hard
  shove, and anything faster than legs can go. Behind a dash the feet trail.
- **No step is longer than the legs.** The hips stay where the pose has them.
- **A knee and an elbow keep their side.** The clip says where they should
  point; they get there over a few ticks and never flip across.
- **Hands swing round the shoulder.** Between two keys a hand never goes
  straight across: it keeps the arm's length and comes round in front of its
  own side (`RigPose.EASY`). In a spin it goes round with the chest. A key
  half way is only needed for a way round that is meant to be another one.

Four more things are the body's own business and not a clip's:

- **It breathes**, more slowly at the start of a round than after a long
  exchange. Below 40% health the breath gets short and deep and the shoulders
  hang (`RigMotion.weary`); a clip that plays keeps about a third of that.
- **A last pose is not a photograph.** When a scene's clip is over, its last
  pose is held but goes on breathing and looks round a little. Hands that
  rest on a hip or a knee stay on it.
- **Thrown bodies tumble.** Off the floor with nothing to push against
  (`RigMotion.adrift`) the whole body rolls over in the air, and is the right
  way up again when it lands.
- **Nobody lies inside a wall.** On its back a body is twice as long as the
  circle the rules know it by. With a wall or a stone behind it the whole body
  is moved over (`FighterRig._make_room`), and comes back under its own feet
  while it gets up.

You write **clips**. You never write a transition: a clip starts from
wherever the body is, whatever it was doing, and what comes after it starts
from wherever your clip was cut off. Whatever was moving goes on moving: the
hands, the hips, a foot in the air. A body that is hit is at its fastest as
the blow lands. An attack is on the clock of the rules, so its gather is cut
short when the hands have far to come; a guard or a landing may take up to
`RigTrack.LATER` ticks longer instead. Only a new round is a cut. A light can be cut by the next light
just after it lands, and any attack by a dodge. So the pose at the blow and
the way into it matter most, and the settle may never be seen.

## What a trade needs

One file, `game/characters/rig/clips/<trade>_clips.gd`, extending `ClipSet`.
It is found by its name; nothing has to be registered.

```gdscript
class_name WaterClips
extends ClipSet

static func ready() -> RigPose:            # the stance
static func build() -> Dictionary[StringName, RigClip]:
static func stride() -> RigStride:         # how it walks and runs
```

`build()` returns, by name:

- `idle` (a loop of 80 ticks or so), `run` (a loop of 40) and `guard`.
- how it takes a blow. Start with `var c := reactions(ready())`, which fills
  all of these, and replace what should look like nobody else's:

  | Clip | When |
  | --- | --- |
  | `hit`, `hit_heavy` | A blow, and one of 10 damage or more. Played as long as the daze lasts. |
  | `hit_back` | A blow that pushes them the way they face. |
  | `flung`, `land` | Thrown up a little: through the air, and down on the feet. |
  | `flung_down`, `crash` | Thrown hard (they will come down at `Fighter.HARD_LANDING` or faster): on the back through the air, flat on the floor, and up behind a hand. Control comes back at tick `Fighter.FLOORED` of the 30, and a dodge can cut in at any tick. |
  | `knockdown` | The last blow, standing. |
  | `flung_down`, `down` | The last blow, thrown. |

  The arms of someone who is struck are slack: they keep swinging on their
  own weight for the first ticks, whatever the clip says. A stagger is cut
  short by a short daze, never squeezed into it. Two blows with one free tick
  between them are drawn as one long stagger.

  A clip for the air is not played at one tick a tick. It is read off how fast
  they still go up or already come down, so its last pose is there when the
  floor is, however high the throw.
- one clip for every move, named after the move's `id` in
  `game/elements/<trade>/`. Lights are a string: `<id>`, `<id>:2`, `<id>:3`.
  A move that changes pose part way adds `<id>:<pose>`.
- `intro`, `win`, `lose` if it has them.

Until every one of these exists the trade is drawn by the mannequin.
`RigFactory.missing(&"water")` says what is still missing.

`EarthClips` is the worked example.

## Writing a pose

`p(base, {...})` copies a pose and changes some fields.

- Metres and degrees. x is the fighter's right, y up, **z forward**.
- `hip`: the middle of the hips. Standing is 0.90; the earth stance is 0.60.
- `hip_rot`, `trunk`, `look`: x leans forward, y turns **left**, z tips right.
  `trunk` is on top of the hips. `look` is measured from the fighter's front.
- `hand_l`, `hand_r`: from that hand's **own shoulder**. A straight arm is
  0.51 long: `v(0, 0, 0.5)`. Nothing can reach further; asking for more only
  straightens the arm.
- `elbow_*`, `knee_*`: which way the joint points.
- `aim_*`, `face_*`: which way the fingers point and the palm looks. Leave
  them out and the hand follows the forearm.
- `foot_l`, `foot_r`: on the floor, from the fighter's centre. y is height.
- `step_*`: x lifts the heel (negative lifts the toes), y turns the toes
  left, z rolls the foot.
- `grip_*`: `loose`, `fist`, `palm`, `spread`, `claw`.
- `expression`: `calm`, `fierce`, `grit`, `shout`, `pain`, `out`.

Nothing in a pose can change the size of a hand or the length of a limb, and
nothing should try to.

## Writing a clip

A move is written on beats, so it follows the data file if the timing is
retuned: 0 to 1 is the gather, 1 is the tick the blow can land, 1 to 2 is the
strike, 2 to 3 the settle.

```gdscript
c[&"water_x"] = RigClip.move(&"water_x") \
    .key(0, gather).key(0.5, coil) \
    .key(1, blow, HIT) \
    .key(1.7, carried_on).home(r, 0.6) \
    .event(0.5, &"dust", {"bone": &"foot_l"})
```

- `FLOW` (the default) passes through a key. `HIT` gains speed all the way to
  it: blows, stamps, falls. `SLOW` comes to rest on it, so use it only for a
  scene's last pose.
- Give every strike **two gathering poses at most**. The gather before a blow
  is ten ticks or so. When there is not time to go through them all the
  corners are cut for you, so the second blow of a string grows out of the
  first.
- Put the whole body into it: the hips turn first, then the trunk, then the
  arm. The hips and trunk already run a little ahead of the hands.
- End with `.home(ready, 0.6)`, so that the body is on its way back and still
  moving when the clip lets go.
- One key at beat 1 is the picture people remember. Make it readable as a
  black shape.
- A spin may end a whole circle away from where it began: `turn` -360 for
  the whole body, or `hip_rot.y` and `look.y` 360 over planted feet. The body
  forgets whole circles when the clip ends, so it never unwinds.
- A light thrown on the run borrows the legs of the run. Where the legs are
  the move (a kick, a lunge) add `.with_legs()` and they stay the clip's. A
  clip whose hips go round by more than half a circle keeps its own legs
  without being asked (`RigClip.spins()`).
- Keep feet that are planted in the same place from key to key. A foot that
  has to go somewhere steps there by itself; both at once is a hop. If the
  move carries the body forwards, leave the feet where they belong under the
  body: they stay down and step after it.
- Reach the full move with the feet as well: a move the player can throw
  while running (`move_scale` above 0.2) keeps its arms and trunk and borrows
  the legs of the run.

Events set off effects from the body on the tick they belong to. The kinds
are in `game/vfx/moves/move_fx.gd`.

Whatever the effect of a move does, the body does something for it. A move
that throws three rings of stone has an effort for each of them; one pose
held while the effect goes on looks as if somebody else had done it.
`motion_check.gd` prints how long a clip stands still (`held`).

## Entrances, wins and losses

`intro`, `win` and `lose` are clips on ticks, `RigClip.timed(&"win", 200.0)`,
and nobody steers the body while they play. `FighterRig.perform(&"win")`
starts one. An entrance starts at once, because the camera cuts to it; a win
or a loss waits until the fighter is done with the last blow and stands, so
write its first key as a plain stance. A second player of the same trade gets
`intro:second` and `win:second` where they exist.

The fighter's element has to be in it. It is part of the scene and not of a
move, so it is put on with an event:

| Event | What it does |
| --- | --- |
| `element_on` | `bones`, `for` ticks, `size`: a flame that sits on the fist or streams off the leg, wind drawn along behind the hands, a cord of water that swings after each palm. The hand lets go of the water `drop` ticks before the end (24), and it falls. |
| `element_round` | `for` ticks, `size`, `high`, `turns`: water or wind wound round the body. |
| `splash` | `ahead`, `side`, `size`: water coming down on the floor. |
| `sand` | `bone`, `size`: grains that fall from a hand to the floor. |
| `puff` | `bone`, `size`: a little dust off a hand. `"blown": true` sends it ahead, like smoke off a breath. |

Keep the element off the face, and let it be gone before the stance is taken.
Both go by themselves when the scene is cut short.

A scene is heard as well. The rig says what it shows (`FighterRig.showed`), and
`ArenaSound.SHOWN` has the sound for each kind of event: a heel, a block that is
set down, water on the floor. The element itself sounds by itself.

## Looking at it

There is no substitute for looking at the frames, in this order:

```sh
# numbers first: sliding feet, pops, dead holds
godot --headless --path . -s tools/rig/motion_check.gd -- water light heavy

# a whole duel between two bots: every jump, shake and slide, worst first,
# with the move it happens in and the moment
godot --headless --path . -s tools/rig/match_check.gd -- pair=water,air seed=1

# the jumps of one tick only, in a duel put on the screen the way the game does it
godot --headless --path . --fixed-fps 60 -s tools/rig/fight_jumps.gd -- trades=air,earth

# a moment of match_check as a strip, to see whether it is a fault or a good fast blow
xvfb-run -a godot --path . --fixed-fps 60 -s tools/rig/match_check.gd -- --window=640x360 \
    pair=water,air seed=1 at=1:812:0 out=build/x.png

# a strip of one clip's keys
xvfb-run -a godot --path . --resolution 1920x1080 -s tools/rig/pose_sheet.gd -- \
    build/x.png water water_x

# the real take on one sheet, over a floor with a line every half metre
xvfb-run -a godot --path . --fixed-fps 60 -s tools/rig/take_strip.gd -- --window=640x360 \
    build/x.png trade=water take=light every=2 yaw=90

# every second tick of a take, from the side, in the arena
xvfb-run -a godot --path . --windowed --resolution 768x432 --fixed-fps 60 \
    -s tools/viewer_shots.gd -- build/shots/x trade=water take=light every=2 view=side
```

With `slow=3` the last of these films at a third of the speed and still at
sixty pictures a second, as the move viewer shows slow motion. The stones and
the dust are the same on every run (`seed=1`), so a part of a take can be
filmed again and fits the rest.

For a clip, the same tool gives a take its sound, tick for tick. It takes no
pictures then; `SOUND` in its output says at which frame the take begins:

```sh
xvfb-run -a godot --path . --windowed --resolution 64x64 --fixed-fps 60 \
    --write-movie build/m.avi -s tools/viewer_shots.gd -- build trade=water take=light sound=1
ffmpeg -i build/m.avi -vn build/m.wav
```

The picture tools need a graphics driver; lavapipe will do. On a machine
with a screen, leave out `xvfb-run -a`. `take_strip.gd` with `take=list`
prints the takes; the last tool with `drawings=12` holds every pose for five
ticks, as a drawn film does. The game does not: motion is smooth.

Then play it in the move viewer (main menu, Move viewer) at quarter speed.

What to look for: a planted foot that creeps; a hand or a knee that jumps
from one frame to the next (`kick` over about 0.3 that is not a blow); a pose
that freezes; an arm through the body; a blow that would not read as a black
shape at the size it has from the player's camera.
