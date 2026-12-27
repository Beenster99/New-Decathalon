class_name TrackPlan
extends RefCounted
## Where things are. Events and the stadium both read this, so an athlete always stands where the lines are drawn.
## The start of the straight is z = 0 and athletes run towards -Z. The infield is on their left, towards -X.
##
## A 400 m track: two straights and two half circles. Laps are run anticlockwise. The finish, z = -100, is where the
## home straight ends and the first bend begins.
##
## Every field event also goes towards -Z. Jumps are given as a Transform3D, throws as the middle of a circle or line.

const LANES := 8
const LANE_WIDTH := 1.22
const LINE := 0.05

const FINISH_Z := -100.0
const BEND_RADIUS := 36.5           ## from the middle of a bend to the inside edge of lane 1
const STRAIGHT := 84.3894           ## makes lane 1 exactly 400 m, measured 0.30 m out from the kerb
const LAP := 400.0
const CENTRE_X := -LANES * LANE_WIDTH / 2.0 - BEND_RADIUS
const SOUTH_Z := FINISH_Z + STRAIGHT   ## where the last bend ends and the home straight begins
const OUTER_RADIUS := BEND_RADIUS + LANES * LANE_WIDTH
const CHUTE_END_Z := 16.0           ## the straight's surface behind the 110 m hurdles start
const RUN_OFF_Z := -122.0           ## and beyond the finish
const WALL_RADIUS := 57.5           ## the wall in front of the stands, from the middle line of the infield

const HURDLES := 10
const HURDLES_START_Z := 10.0
const FIRST_HURDLE_M := 13.72
const HURDLE_GAP_M := 9.14
const HURDLE_HEIGHT := 1.067

## The three jumps. LONG_JUMP: the middle of the take-off line, the far edge of the board. HIGH_JUMP: the ground below
## the middle of the bar. POLE_VAULT: the back of the box, at ground level. Local z in the comments below.
const LONG_JUMP := Transform3D(Basis.IDENTITY, Vector3(-10.2, 0, -84))
const HIGH_JUMP := Transform3D(Basis.IDENTITY, Vector3(CENTRE_X, 0, -127))
const POLE_VAULT := Transform3D(Basis.IDENTITY, Vector3(-71, 0, -88))
const RUNWAY_WIDTH := 1.22
const JUMP_RUNWAY_M := 45.0         ## long jump z 0 to 45, vault z 1 to 46
const BOARD_M := 0.2                ## z 0 to 0.2
const SAND := Rect2(-1.5, -11, 3, 9)            ## x and z, surface at y = 0
const HIGH_JUMP_MAT := Rect2(-3, -4.2, 6, 4)    ## x and z
const HIGH_JUMP_MAT_TOP := 0.7
const VAULT_BOX_M := 1.0            ## z 0 to 1
const VAULT_BOX_DEPTH := 0.2
const VAULT_MAT := Rect2(-3, -6.6, 6, 6)        ## x and z, with side pieces beside the box
const VAULT_MAT_TOP := 0.8

## The three throws, all towards -Z. The stadium draws circles, cage and runway; the events draw sectors and distances.
const SHOT_CIRCLE := Vector3(-24, 0, -14.2)
const SHOT_RADIUS := 1.0675
const DISCUS_CIRCLE := Vector3(-52, 0, -4)
const DISCUS_RADIUS := 1.25
const JAVELIN_LINE := Vector3(CENTRE_X, 0, -14)  ## the middle of the arc, where it bulges furthest to -Z
const JAVELIN_ARC_RADIUS := 8.0                  ## measured from the point this far behind the line
const JAVELIN_RUNWAY_M := 33.5
const JAVELIN_RUNWAY_WIDTH := 4.0
const SECTOR_DEGREES := {&"shot": 34.92, &"discus": 34.92, &"javelin": 28.96}   ## the full angle


## Lanes are numbered from 1. The middle of the straight is x = 0.
static func lane_x(lane: int) -> float:
	return (lane - 0.5 - LANES / 2.0) * LANE_WIDTH


# Races ------------------------------------------------------------------------------------------------------------

## The radius at which a lane is measured: 0.30 m out from the kerb in lane 1, 0.20 m from the line in the others.
static func measured_radius(lane: int) -> float:
	return BEND_RADIUS + (0.3 if lane == 1 else (lane - 1) * LANE_WIDTH + 0.2)


static func lap_length(lane: int) -> float:
	return 2.0 * STRAIGHT + TAU * measured_radius(lane)


## Where an athlete in the middle of a lane is with this many metres still to run, facing the way they run.
## Works for any number of laps and for races that start behind the bend, so a 400 m starts at on_lane(lane, 400).
## Negative values carry on past the finish into the first bend.
static func on_lane(lane: int, to_finish_m: float) -> Transform3D:
	return _around(BEND_RADIUS + (lane - 0.5) * LANE_WIDTH, measured_radius(lane), -to_finish_m)


## The same for races not run in lanes: from_kerb_m is how far out from the inside edge the athlete is.
## Distance always counts along the inside line, so someone out wide has to run further to keep level: see wide_cost().
static func on_track(from_kerb_m: float, to_finish_m: float) -> Transform3D:
	return _around(BEND_RADIUS + from_kerb_m, measured_radius(1), -to_finish_m)


static func in_bend(to_finish_m: float) -> bool:
	return fposmod(-to_finish_m, LAP / 2.0) < PI * measured_radius(1)


## Metres really run for each metre of progress. 1 on the straights and at the inside, about 1.2 in the outer lanes.
static func wide_cost(from_kerb_m: float, to_finish_m: float) -> float:
	return maxf(1.0, (BEND_RADIUS + from_kerb_m) / measured_radius(1)) if in_bend(to_finish_m) else 1.0


## Where an athlete lines up for the 1500 m, which starts on a curved line so that nobody has further to run.
## index counts from 0 at the inside. Fourteen stand on the line and the rest in a second row behind.
static func mass_start(index: int, count: int) -> Transform3D:
	var front := ceili(count / 2.0) if count > 14 else count
	var row := 0 if index < front else 1
	var in_row := front if row == 0 else count - front
	var gap := minf(1.1, (LANES * LANE_WIDTH - 0.8) / maxf(in_row, 1.0))
	var from_kerb := 0.5 + gap * (index if row == 0 else index - front)
	return on_track(from_kerb, 300.0 - mass_start_shift(from_kerb) + row * 1.5)


## How far forward of the inside the 1500 m start line lies, in metres of progress, at this distance from the kerb.
static func mass_start_shift(from_kerb_m: float) -> float:
	var r := measured_radius(1)
	var out := BEND_RADIUS + maxf(from_kerb_m, 0.3)
	var goal := 300.0
	var low := 0.0
	var high := 14.0
	for i in 30:
		var shift := (low + high) / 2.0
		if _shortest_to_finish(out, 100.0 + shift, r) > goal:
			low = shift
		else:
			high = shift
	return (low + high) / 2.0


static func _shortest_to_finish(out: float, past_finish: float, r: float) -> float:
	var angle := past_finish / r
	var tangent := sqrt(out * out - r * r)
	var touch := angle + atan2(tangent, r)
	if touch <= PI:   # straight to the inside of this bend, then around it
		return tangent + (PI - touch) * r + STRAIGHT + PI * r + STRAIGHT
	# Or straight to where the next bend begins.
	var at := Vector2(cos(angle), -sin(angle)) * out
	return at.distance_to(Vector2(-r, STRAIGHT)) + PI * r + STRAIGHT


static func _around(drawn_radius: float, measured: float, past_finish: float) -> Transform3D:
	var bend := PI * measured
	var d := fposmod(past_finish, 2.0 * (bend + STRAIGHT))
	var at: Vector3
	var yaw: float
	if d < bend or (d >= bend + STRAIGHT and d < 2.0 * bend + STRAIGHT):
		var first := d < bend
		yaw = d / measured if first else PI + (d - bend - STRAIGHT) / measured
		at = Vector3(CENTRE_X + drawn_radius * cos(yaw), 0, (FINISH_Z if first else SOUTH_Z) - drawn_radius * sin(yaw))
	elif d < bend + STRAIGHT:
		yaw = PI
		at = Vector3(CENTRE_X - drawn_radius, 0, FINISH_Z + d - bend)
	else:
		yaw = 0.0
		at = Vector3(CENTRE_X + drawn_radius, 0, SOUTH_Z - (d - 2.0 * bend - STRAIGHT))
	return Transform3D(Basis(Vector3.UP, yaw), at)


## Hurdles are numbered from 1.
static func hurdle_z(number: int) -> float:
	return HURDLES_START_Z - FIRST_HURDLE_M - (number - 1) * HURDLE_GAP_M


# Field events -----------------------------------------------------------------------------------------------------

## The mark for a long jump whose nearest trace in the sand is at this place in the world.
static func jump_mark(landing: Vector3) -> float:
	return -(LONG_JUMP.affine_inverse() * landing).z


## The point a throw is measured from, and how far out from it the mark begins. event is shot, discus or javelin.
static func throw_centre(event: StringName) -> Vector3:
	match event:
		&"shot": return SHOT_CIRCLE
		&"discus": return DISCUS_CIRCLE
	return JAVELIN_LINE + Vector3(0, 0, JAVELIN_ARC_RADIUS)


static func throw_radius(event: StringName) -> float:
	return {&"shot": SHOT_RADIUS, &"discus": DISCUS_RADIUS, &"javelin": JAVELIN_ARC_RADIUS}[event]


## The mark for a throw that came down at this place in the world. Check in_sector() as well.
static func throw_mark(event: StringName, landing: Vector3) -> float:
	var out := landing - throw_centre(event)
	return Vector2(out.x, out.z).length() - throw_radius(event)


static func in_sector(event: StringName, landing: Vector3) -> bool:
	var out := landing - throw_centre(event)
	return out.z < 0.0 and absf(rad_to_deg(atan2(out.x, -out.z))) < SECTOR_DEGREES[event] / 2.0


## How far a place is from the middle line of the infield. Under BEND_RADIUS is infield, then the lanes, then the
## surround up to WALL_RADIUS.
static func from_middle(at: Vector3) -> float:
	return Vector2(at.x - CENTRE_X, at.z - clampf(at.z, FINISH_Z, SOUTH_Z)).length()
