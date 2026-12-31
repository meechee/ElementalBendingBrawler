class_name ElementDef
extends Resource
## One of the four trades. Lives at game/elements/<id>/element.tres; its moves
## are every MoveData under game/elements/<id>/moves/. ElementRegistry finds
## both by scanning, so adding a move never edits a shared file.

@export var id: StringName
## The element in plain words, for menus ("Earth").
@export var element_name: String = ""
## The trade that fights with it ("Stonewright").
@export var trade_name: String = ""
@export_multiline var blurb: String = ""
## What its effects are painted with: the body, the bright and the dark.
@export var main: Color = Color.WHITE
@export var accent: Color = Color.WHITE
@export var shadow: Color = Color.BLACK
## What it is known by on bars, cards and menus.
@export var badge: Color = Color.WHITE
@export var walk_speed_scale: float = 1.0
## Script extending Links: how its moves join up. Null for the plain way.
@export var links: Script

## Filled by ElementRegistry: slot -> MoveData.
var moves: Dictionary[StringName, MoveData] = {}
