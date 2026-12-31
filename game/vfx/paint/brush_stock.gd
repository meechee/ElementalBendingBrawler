class_name BrushStock
extends RefCounted
## Every shape that brush strokes, cracks and dust are cut to in a fight, cut
## before it starts. Each is kept once cut, but the first of its kind takes a
## millisecond or more, and a hit wants half a dozen at once: that is a frame
## that comes late just when a blow lands. BrushList names them all; it is
## written by tools/stock_brushes.gd, which watches fights and notes what
## they ask for.

## While true, every shape asked for is written down in `noted`.
static var noting: bool = false
static var noted: Dictionary[String, Array] = {}


## Called by whatever cuts a shape, with everything it was asked for but which
## of its variants.
static func note(kind: StringName, with: Array) -> void:
	if noting:
		noted[var_to_str([kind, with])] = [kind, with]


## One short job for each shape. All of them together take a third of a second.
static func jobs() -> Array[Callable]:
	var out: Array[Callable] = []
	for one: Array in BrushList.ALL:
		var kind: StringName = one[0]
		var with: Array = one[1]
		for v: int in Paint.VARIANTS:
			match kind:
				&"splash":
					out.append(Paint.splash.bindv([v] + with))
				&"crown":
					out.append(Paint.crown.bindv([v] + with))
				&"crack":
					out.append(FxShapes.crack.bindv([v] + with))
				&"ring":
					out.append(FxShapes.crack_ring.bindv([v] + with))
				&"pit":
					out.append(FxShapes.pit.bindv([v] + with))
				&"swept":
					out.append(FxDust.swept.bindv([v] + with))
				&"handful":
					out.append(FxSand.handful.bindv([v] + with))
				&"crumbs":
					if v < ImpactBurst.CRUMBS:
						out.append(ImpactBurst.crumb_ring.bindv([v] + with))
	for v: int in Paint.VARIANTS:
		for cut: Callable in [FxSplash.rings, FxCobblePop.streak, FxPalmBurst.ring, FxPalmBurst.ahead]:
			out.append(cut.bind(v))
	return out


## All at once, for tools and tests.
static func fill() -> void:
	for job: Callable in jobs():
		job.call()


## How many shapes have been cut so far.
static func cut_so_far() -> int:
	return Paint.kept() + FxShapes.kept() + FxDust.kept() + FxSand.kept() + ImpactBurst.kept()
