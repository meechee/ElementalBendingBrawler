class_name GraphicsTier
extends Resource
## One visual quality level. Every tier runs the same 60-tick simulation and
## keeps outlines, two-tone shading and stepped poses; tiers only change how
## much the renderer spends. Effects lanes read the current tier (through
## GraphicsSettings.current) to decide things like debris.

@export var id: StringName
@export var display_name: String = ""
## What this tier is tuned for. Informational: the game never forces a
## window size.
@export var target_resolution: Vector2i = Vector2i(1920, 1080)
@export var target_fps: int = 60
## 0, 2, 4 or 8 samples.
@export var msaa: int = 2
## 3D render scale, 1.0 = native.
@export var render_scale: float = 1.0
## Post-process anti-aliasing, for tiers that run without MSAA.
@export var fxaa: bool = false
@export var shadow_size: int = 4096
## 1, 2 or 4 cascades for the sun.
@export var shadow_splits: int = 4
## The furthest the sun's shadows are ever drawn, in metres. A scene uses
## less when its camera never sees that far: the shorter the reach, the
## finer the shadow.
@export var shadow_distance: float = 60.0
## How many samples smooth a shadow edge: 1 (cheapest) to 5 (best), as
## RenderingServer.ShadowQuality.
@export var shadow_filter: int = 3
## Blend between cascades so the seams between them do not show.
@export var shadow_blend: bool = false
## How many lights besides the sun may cast shadows.
@export var extra_shadow_lights: int = 0
## Harmless physics debris and other optional extras.
@export var debris: bool = true
## Big blows light up what is around them.
@export var blast_lights: bool = true
## Frame cap. 0 leaves it to v-sync.
@export var max_fps: int = 0
