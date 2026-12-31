class_name ArenaDetail
extends RefCounted
## What the arena spends at each graphics tier. Only background life changes:
## the layout, the light and everything a player can read a fight by are the
## same on all of them.

## How full the stands are, 0 to 1.
var crowd: float = 1.0
var crowd_moves: bool = true
## Motes of dust in the sun.
var dust: int = 0


static func for_tier(tier: GraphicsTier) -> ArenaDetail:
	var d := ArenaDetail.new()
	match tier.id if tier != null else &"medium":
		&"ultra":
			d.dust = 260
		&"high":
			d.dust = 140
		&"medium":
			d.crowd = 0.75
		_:
			d.crowd = 0.5
			d.crowd_moves = false
	return d
