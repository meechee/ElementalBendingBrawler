class_name Quarrelstone
extends Arena
## The Quarrelstone: a round floor of packed sand, 36 m across, with full
## stands about it. The middle is open fighting floor around a great fire
## bowl; the cover stands in two rings outside it.
##
## Every fighter starts 3 m behind a low wall of their own. Between each pair
## of neighbours stands one piece of tall cover, by turns a pillar (never
## breaks) and a boulder (breaks, comes back). So each start has a pillar to
## one side and a boulder to the other, and every start is the mirror image
## of its neighbours: no starting place is better than another.

const WEDGES: int = 6
const SPAWN_RADIUS: float = 13.5
## Pillars and boulders share one ring; nothing but the brazier is inside it.
const STONE_RING: float = 7.5
const PILLAR_RADIUS: float = 0.75
const PILLAR_HEIGHT: float = 4.0
const WALL_RING: float = 10.5
const WALL_HALF := Vector2(2.0, 0.4)
const WALL_HEIGHT: float = 1.2
const WALL_TOUGHNESS: float = 60.0
const WALL_CRACKS_AT: float = 30.0
const BOULDER_RADIUS: float = 0.95
const BOULDER_HEIGHT: float = 1.8
const BOULDER_TOUGHNESS: float = 40.0
const BOULDER_CRACKS_AT: float = 20.0
const BOULDER_RESPAWN: int = 30 * Sim.TICK_RATE
const BRAZIER_RADIUS: float = 0.9
const BRAZIER_HEIGHT: float = 1.3

## Which wedges are used for each head count, spread as evenly as six allow.
const SPAWN_WEDGES: Dictionary[int, Array] = {
	2: [0, 3], 3: [0, 2, 4], 4: [0, 1, 3, 4], 5: [0, 1, 2, 3, 4], 6: [0, 1, 2, 3, 4, 5],
}


func _init() -> void:
	radius = 18.0
	name = "Quarrelstone"


func spawn_points(count: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var wedges: Array = SPAWN_WEDGES.get(count, [])
	for w: int in wedges:
		var p: Vector2 = _polar(SPAWN_RADIUS, w * TAU / WEDGES)
		out.append({"position": p, "facing": -p.normalized()})
	return out


func _build_cover(with_visuals: bool) -> void:
	var brazier: Cover = add_round_cover(Cover.Kind.PILLAR, Vector2.ZERO, BRAZIER_RADIUS, BRAZIER_HEIGHT)
	brazier.name = "Brazier"
	var stone: ShaderMaterial = ArenaPaint.cover_stone() if with_visuals else null
	var lacquer: ShaderMaterial = ArenaPaint.lacquer() if with_visuals else null
	if with_visuals:
		ArenaDressing.brazier(brazier)
	for w: int in WEDGES:
		# `a` is the direction of this wedge's starting place.
		var a: float = w * TAU / WEDGES
		var mid: float = a + TAU / WEDGES * 0.5
		# Turned to lie across the line from the start to the centre.
		var wall: Cover = add_box_cover(Cover.Kind.LOW_WALL, _polar(WALL_RING, a), WALL_HALF,
			-a, WALL_HEIGHT, WALL_TOUGHNESS, WALL_CRACKS_AT)
		wall.name = "Wall%d" % w
		if with_visuals:
			ArenaDressing.low_wall(wall, w % 3, w, stone)
		if w % 2 == 0:
			var pillar: Cover = add_round_cover(Cover.Kind.PILLAR, _polar(STONE_RING, mid),
				PILLAR_RADIUS, PILLAR_HEIGHT)
			pillar.name = "Pillar%d" % w
			if with_visuals:
				ArenaDressing.pillar(pillar, w / 2, stone, lacquer)
		else:
			var boulder: Cover = add_round_cover(Cover.Kind.BOULDER, _polar(STONE_RING, mid),
				BOULDER_RADIUS, BOULDER_HEIGHT, BOULDER_TOUGHNESS, BOULDER_CRACKS_AT, BOULDER_RESPAWN)
			boulder.name = "Boulder%d" % w
			if with_visuals:
				ArenaDressing.boulder(boulder, w / 2, stone)


func _build_scenery() -> void:
	var detail: ArenaDetail = ArenaDetail.for_tier(GraphicsSettings.current)
	ArenaDressing.light_and_sky(self)
	ArenaDressing.ground(self, radius)
	ArenaDressing.rim(self, detail)
	ArenaDressing.skyline(self, radius)
	ArenaDressing.air(self, detail)
	var life := ArenaLife.new()
	life.name = "Life"
	add_child(life)
	life.attach(world, self)


static func _polar(r: float, angle: float) -> Vector2:
	return Vector2(sin(angle), cos(angle)) * r
