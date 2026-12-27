class_name TrackPlan
extends RefCounted
## Where things are. Events and the stadium both read this, so an athlete always stands where the lines are drawn.
## The start of the straight is z = 0 and athletes run towards -Z.

const LANES := 8
const LANE_WIDTH := 1.22


## Lanes are numbered from 1. The middle of the straight is x = 0.
static func lane_x(lane: int) -> float:
	return (lane - 0.5 - LANES / 2.0) * LANE_WIDTH
