extends StrikeMove
## Mill Turn: a coil that goes on drifting, then one whole turn on the spot
## with a ring of wind round it.


func move_scale() -> float:
	return data.move_scale if t < data.startup else 0.0
