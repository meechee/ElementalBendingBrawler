extends DashMove
## Ground Swell: the Stonewright rides a ripple of paving, through low walls
## and through raised stone. Cover never fully stops them. Their feet stay on
## the floor, and arena boulders and pillars still do.
##
## The move's id is "dash" because the rig finds the clip by that name.


func passes_stone() -> bool:
	return t >= data.startup and t < data.startup + data.active
