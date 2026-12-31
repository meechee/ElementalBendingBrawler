# How the Quarrelstone is made

Every stone, plank and cloud in the arena is made by the Python in this folder. Nothing is downloaded,
scanned or generated from another game's art. Godot never reads this folder (`.gdignore`); it loads the
two results, which are checked in:

| Made by | Result | What it is |
|---|---|---|
| `build_quarrelstone.py`, then `tools/pack_arena.gd` | `game/arena/models/quarrelstone.res` | All 68 meshes |
| `paint_textures.py` | `game/arena/paint/brush.webp`, `clouds.webp` | Brush strokes and clouds |

## Change something

```
python3 -m venv /tmp/art && /tmp/art/bin/pip install numpy scipy trimesh embreex pillow shapely mapbox_earcut
/tmp/art/bin/python art/arena/build_quarrelstone.py /tmp/quarrelstone.glb
godot --headless --path . -s tools/pack_arena.gd -- /tmp/quarrelstone.glb
/tmp/art/bin/python art/arena/paint_textures.py game/arena/paint      # only when the strokes change
godot --headless --path . --import
godot --path . --fixed-fps 60 -s tools/arena_shots.gd -- /tmp/shots tier=ultra fighters
```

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
| `COLOR.a` | How likely moss is to grow here |
| `UV` | Brush coordinates in metres |
| `UV2.x` | Distance in from the stone's rim. On cloth: how free it is to move. On grass: height |
| `UV2.y` | A number for this one stone |

## Rules the arena keeps

- The layout and collision live in `game/arena/quarrelstone.gd`. Nothing here may change them.
- The fighting floor is flat at y = 0. Nothing drawn inside the water channel rises above it unless it is a
  `Cover`, or players would dodge behind things that stop nothing. A test checks every corner.
- Walls, floor and backdrop have no ink line. Cover does: a second mesh called `<name>Line`, hung under its
  piece as `Line`. Mud and heat are painted over cover by skipping meshes with that name.
- One tint shades everything: `SHADE_TINT` in `paint/shade.gdshaderinc`, repeated in `game/vfx/painted.gdshader`
  for the marks on the floor. A test keeps the two equal.
- Anything that moves does so twelve times a second (`DRAWING`), like the fighters.
