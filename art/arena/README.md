# How the Quarrelstone is made

Every stone, roof and cloud in the arena is made by the Python in this folder. Nothing is downloaded,
scanned or generated from another game's art. Godot never reads this folder (`.gdignore`); it loads the
two results, which are checked in:

| Made by | Result | What it is |
|---|---|---|
| `build_quarrelstone.py` (with `dragon.py` and `buildings.py`), then `tools/pack_arena.gd` | `game/arena/models/quarrelstone.res` | All 101 meshes |
| `paint_textures.py` (with `crowd_figures.py`) | `game/arena/paint/*.webp` | Brush strokes, clouds, the marks on the sand, dried plaster, the people in the stands |

The look follows the picture Mitch chose on 2026-12-30. Its shapes and its banner mark are not copied: the
dragons, the buildings, the bowls and the three balanced stones on the cloth are our own.

## Change something

```
python3 -m venv /tmp/art && /tmp/art/bin/pip install numpy scipy trimesh embreex pillow shapely mapbox_earcut
/tmp/art/bin/python art/arena/build_quarrelstone.py /tmp/quarrelstone.glb
godot --headless --path . -s tools/pack_arena.gd -- /tmp/quarrelstone.glb
/tmp/art/bin/python art/arena/paint_textures.py game/arena/paint      # add a name to redo one, e.g. floor
godot --headless --path . --import
godot --path . --fixed-fps 60 -s tools/arena_shots.gd -- /tmp/shots tier=ultra
```

`arena_shots.gd` has a view called `picture`, from where the chosen picture was drawn: set the two side by
side after any change. The build takes about 12 seconds on four cores.

The same input always builds the same stones: every random number comes from a fixed seed. Colours are not
in the models. To recolour a surface, edit its recipe in `game/arena/arena_paint.gd` and just run the game.

The models are plain files in git, not Git LFS: a computer without git-lfs would check out a text pointer
and show an empty arena.

## What each corner of a mesh carries

The shaders paint from these, so a new model needs all of them. `stonekit.py` fills them in.

| Channel | Meaning |
|---|---|
| `COLOR.r` | Tone of this stone, dark to pale |
| `COLOR.g` | Edge light: 0.5 is a face, above it a chamfer that catches light, below it one that falls away |
| `COLOR.b` | How open to the sky this spot is, baked by shooting rays |
| `COLOR.a` | How likely moss is to grow here. On the dragons: where scales are carved |
| `UV` | Brush coordinates in metres |
| `UV2.x` | Distance in from the stone's rim. On cloth: how free it is to move. On grass: height |
| `UV2.y` | A number for this one stone |

`floor.webp` holds distances, not colours: 0.5 is the edge of a skid mark or a stone, and the sand's shader
cuts it there, so edges stay sharp with the camera on the ground. The black and white disc is worked out in
the shader.

## Rules the arena keeps

- The layout and collision live in `game/arena/quarrelstone.gd`. Nothing here may change them.
- The fighting floor is flat at y = 0. Nothing drawn on the sand rises above it unless it is a `Cover`, or players would dodge behind things that stop nothing. A test checks every corner.
- Everything has a thin ink line: a second mesh called `<name>Line`, hung under its piece as `Line`. Mud and
  heat are painted over cover by skipping meshes with that name. Cover has the widest line, the rim a finer
  one and the town the finest, so what stops a rock is drawn in front of what does not. A test compares them.
- The stands, the wall and the town stay darker and duller than the sand, and nothing behind the fight is as
  bright as a fighter. The sand is as light as the picture allows, because the Stonewright wears ochre.
- One tint shades everything: `SHADE_TINT` in `paint/shade.gdshaderinc`, repeated in `game/vfx/painted.gdshader`
  for the marks on the floor. A test keeps the two equal.
- Anything that moves does so twelve times a second (`DRAWING`), like the fighters.
