class_name GroundRules
extends Resource
## Every number behind "the fight changes the arena": how big the marks on
## the floor are, how long they stay, what they do, and which attack leaves
## or stirs what. The one copy is game/core/ground/rules.tres. The design
## bible owns the values. Times are in ticks at 60 a second, lengths in metres.

@export_group("Raised stone")
@export var stone_ticks: int = 720
@export var stone_durability: float = 30.0
## Raised stone is never lower than this, so that it stops shots. They fly
## at chest height, 1.1 m.
@export var stone_least_height: float = 1.3
## A slab is this wide and this thick.
@export var slab_size := Vector2(2.0, 0.6)
@export var stones_per_fighter: int = 3
@export var stones_in_arena: int = 8
## Water turns a raised stone to mud once: this share of its durability and
## of the time it had left remains.
@export var mud_share: float = 0.5

@export_group("Wet ground")
@export var wet_radius: float = 2.0
@export var wet_ticks: int = 480
@export var wet_per_fighter: int = 2
@export var wet_in_arena: int = 6
@export var wet_trade: StringName = &"water"
## For the trade at home on it.
@export var wet_walk: float = 1.15
@export var wet_breath: float = 0.75
## How far everyone else slides when they stop walking, and who does not.
@export var wet_slide: float = 1.0
@export var wet_never_slides: StringName = &"air"

@export_group("Burning ground")
@export var fire_radius: float = 1.5
@export var fire_ticks: int = 300
@export var fires_per_fighter: int = 2
@export var fires_in_arena: int = 6
## Damage each time it burns, and how often: 1 every 20 ticks is 3 a second.
@export var burn_damage: float = 1.0
@export var burn_every: int = 20
## Wind feeds a fire once: its new size, the time it gains, and a new owner.
@export var fed_radius: float = 2.25
@export var fed_ticks: int = 300

@export_group("Steam")
@export var steam_radius: float = 3.0
@export var steam_ticks: int = 240
@export var steam_in_arena: int = 3
## Closer than this a fighter in steam is made out all the same.
@export var steam_reveal: float = 1.5
## Attacking or being hit shows a fighter in steam for this long.
@export var steam_shown_ticks: int = 60
## How much of the cloud, out from its middle, blocks a line of sight that
## only passes through. The edge is thin.
@export var steam_blocks: float = 0.75

@export_group("Glowing stone")
@export var glow_ticks: int = 360
## Heat takes this long to sink in; until then a hit does not burst it, so
## one volley of sparks cannot both light a stone and break it.
@export var glow_arm_ticks: int = 30
@export var burst_radius: float = 2.0
@export var burst_damage: float = 8.0
@export var burst_knockback: float = 8.0
## Extra damage when a glowing stone is sent.
@export var glow_sent_damage: float = 6.0

@export_group("Attacks")
## "<element>/<slot>" -> what the attack touches on the floor:
##   where "front": a circle `at` metres ahead, as the strike goes active
##   where "start": where a dash begins
##   where "end":   where the shot stops
##   where "path":  every `spacing` metres the shot flies, and where it stops
##   radius:        the size of the circle that reacts with what is there
##   leaves:        true if it leaves its element's mark (at the end of a path)
##   feeds:         true if it is strong enough to feed a fire
## An attack that is not listed leaves the floor alone.
@export var touches: Dictionary[StringName, Dictionary] = {}


## Anything wrong with the file, in plain words. Empty when all is well.
func problems() -> PackedStringArray:
	var out := PackedStringArray()
	for key: StringName in touches:
		var t: Dictionary = touches[key]
		if String(t.get("where", "")) not in ["front", "start", "end", "path"]:
			out.append("%s: where must be front, start, end or path" % key)
		if float(t.get("radius", 0.0)) <= 0.0:
			out.append("%s: radius must be above 0" % key)
		if t.get("where") == "path" and float(t.get("spacing", 0.0)) <= 0.0:
			out.append("%s: a path needs a spacing above 0" % key)
	return out
