# How the fighters are built

Read this before changing how a fighter looks, or making a new one. How they
move is in [FIGHTER_MOTION.md](FIGHTER_MOTION.md); the two never touch each
other's files.

## From a picture to a fighter

The four fighters come from four pictures Mitch chose. Each went the same way:

| Step | What happens | With |
| --- | --- | --- |
| 1. Sheet | The person in the picture, drawn from the front, the left and the back, arms 45 degrees out and fingers spread | an image model |
| 2. Model | One dense mesh with a picture stretched over it | a 3D model generator |
| 3. Faces | The model's own head, drawn with six expressions | an image model |
| 4. Figure | Everything the game needs, worked out from the mesh | `tools/rig/figure.py` |
| 5. Pack | One file the game loads | `tools/rig/pack_models.gd` |

Steps 1 to 3 cost money and are done once. Steps 4 and 5 are ours, cost
nothing, and take about a minute: every change of look goes through them, or
only through the palette.

What comes in looks like a photo. What goes out is a drawing: every part is
one flat colour that can be changed, one crisp shadow, and lines that are as
thin close up as across the arena. The generator's own picture is only read,
to find out what is skin, cloth or hair and where the folds run. It is not in
the game.

## What is in the game

`game/characters/rig/models/<trade>.res` is a `RigModel`: about 60,000
triangles of body plus its cloth and hair, the bones, and three small sheets.

- `pairs` and `field` say which part every spot belongs to, how far it is
  from the next one, and how far from the nearest fold. `painted_body.gdshader`
  draws colours and lines from those. No colour is stored.
- `faces` holds the six expressions as white, iris, mouth and ink.

| File | What it does |
| --- | --- |
| `rig_body.gd` | Stands the model up, paints it, shows the moment between two ticks. |
| `rig_flesh.gd` | Fingers, and the helper bones that keep a folded elbow round. |
| `rig_cloth.gd` | Skirts, sash ends and hair: strands that lag, swing and stay off the legs. |
| `rig_palette.gd` | The colour of every part of every outfit, and the default looks. |
| `seat_looks.gd` | What the second and later fighter of a trade wears. |

A fighter costs 0.6 to 0.8 ms of processor time a tick, mostly its cloth,
measured without a window on a cloud machine.

## Changing something

**A colour.** `RigPalette.OUTFITS`, or `SeatLooks.KITS` for the second outfit.
Nothing has to be rebuilt. `RigBody.set_colour(&"tunic", Color(...))` does it
while the game runs, which is what a character creator needs.

**What counts as which part.** The `regions` of the fighter in
`tools/rig/figures.py`: colours the part has in the generator's picture, and
roughly where it is. Then steps 4 and 5.

**Skirts, sash ends, hair.** `<trade>_cloth()` in `figures.py`, made of the
pieces in `drape.py`: how long, how wide, how many strands, how many pleats.
They are built here and not generated, because a generated model is one skin,
and cloth that is part of a leg cannot fly. Then steps 4 and 5.

**A face.** Redraw the sheet of six expressions, then steps 4 and 5.

```sh
pip install numpy scipy numba scikit-image pillow libigl pymeshlab xatlas
python3 tools/rig/figure.py earth <earth_model_raw.glb>
godot --headless --path . -s tools/rig/pack_models.gd -- earth
```

The generated models, the sheets and the faces are not in the repo, because
they are 200 MB. They are in the project's shared files under
`animation/model3d/`. Put a copy anywhere and point `FIGHTER_ART` at it.

## Making another fighter

1. A picture of the whole person. Then the sheet: the same person from the
   front, the left and the back on a plain ground, standing straight, arms 45
   degrees out, fingers spread. Ask for the shirt tucked into the belt, no
   skirt, and the hair cut off behind its tie: those are built in step 4.
2. `python3 tools/rig/sheets.py views <sheet.png> <folder>` cuts it into three
   squares. They go to the generator as front, left and back: quads, 100,000
   faces, no pose of its own, no skeleton.
3. Add the fighter to `PLANS` in `figures.py` with its `regions`, run steps 4
   and 5, and look at it. Its joints are measured on the mesh, which is why
   the sheet has to have the arms out and the fingers spread.
4. Its head from the front, `python3 tools/rig/sheets.py faces` to lay it out
   six times, and the six expressions drawn on it: calm, fierce, shout in the
   first row, grit, pain, out in the second. A place on that sheet is a place
   on the head, so the drawing must not move the features.
   ```sh
   godot --path . -s tools/rig/figure_sheet.gd -- --window=1812x1530 head.png \
       trade=earth poses=rest yaw=0 size=0.30 y=1.605 tilt=0 hide=tail,temple,nape flat=1
   ```

On 2026-12-31 a fighter took 15.25 Higgsfield credits: sheet 2, model 12.5
(Rodin Gen-2.5, Extreme High), faces 0.75 (Nano Banana). A sheet that has to
be corrected costs 2 more.

## Looking at it

```sh
# a row of poses from any side; the options are at the top of the file
godot --path . -s tools/rig/figure_sheet.gd -- --window=1920x1080 out.png \
    trade=earth poses=rest,idle:0,guard:10 yaw=30,120
godot --path . -s tools/rig/hand_sheet.gd -- --window=400x360 out.png trade=earth
godot --path . --windowed --resolution 1920x1080 -s tools/rig/face_sheet.gd -- out.png earth
```

Two test files hold what went wrong once and must not again: limbs that stay
round when they fold, cloth that lags, keeps its length and comes to rest,
hair that streams instead of standing on end, skirts that hang in every clip,
and a colour and a drawing for every part and expression. Run them after every
rebuild:

```sh
godot --headless --path . --fixed-fps 60 -s tests/run_tests.gd -- test_fighter_bodies
godot --headless --path . --fixed-fps 60 -s tests/run_tests.gd -- test_bodies_in_a_fight
```

What no test sees is whether it looks right. Put it beside the picture.
