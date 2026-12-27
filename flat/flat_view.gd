class_name FlatView
extends Node
## Turns places in the simulated world into places on the flat picture. Everything drawn goes through this one node, so
## athletes, equipment and stadium always line up. The game still runs in 3D metres; only the picture is flat.
##
## Seen from the side, runners go from left to right. "along" is metres to the right, "up" is height and "far" is metres
## away from us. Far things sit a little higher on the picture, by LIFT, and are never smaller.

const LIFT := 0.4                       ## how far up the picture one metre of depth goes, in metres
const SCREEN := Vector2(1920, 1080)     ## the picture's size; a wider window shows more at the sides
const NEAR_Z := 3000                    ## z_index of things at depth 0. Farther is lower, 20 for each metre
const START := {"look_at": Vector3(0, 0, -8), "width": 17.5, "anchor": Vector2(0.5, 0.7), "course": &"straight"}

static var now: FlatView                ## the one in use

var course := &"straight"               ## "straight": along is -z. "track": the lap unrolled into one long straight
var look := Vector3()                   ## the place in view: along, up, far
var width := 17.5                       ## metres across the picture
var anchor := Vector2(0.5, 0.7)         ## where on the picture the place in view is, 0 to 1
var _pixels := SCREEN


func _enter_tree() -> void:
	now = self


func _exit_tree() -> void:
	if now == self:
		now = null


## Pixels for each metre.
func scale() -> float:
	return SCREEN.x / width


## A world place as along, up, far.
func flat(world: Vector3) -> Vector3:
	return flat_on(world, course)


static func flat_on(world: Vector3, on: StringName) -> Vector3:
	if on == &"track":
		return Vector3(_round_track(world), world.y, TrackPlan.BEND_RADIUS + TrackPlan.LANES * TrackPlan.LANE_WIDTH / 2.0 - TrackPlan.from_middle(world))
	return Vector3(-world.z, world.y, -world.x)


## Which way along, up and far point at a world place. On a bend they turn with the track.
func axes(world: Vector3) -> Basis:
	var yaw := 0.0
	if course == &"track":
		if world.z < TrackPlan.FINISH_Z:
			yaw = atan2(-(world.z - TrackPlan.FINISH_Z), world.x - TrackPlan.CENTRE_X)
		elif world.z > TrackPlan.SOUTH_Z:
			yaw = atan2(-(world.z - TrackPlan.SOUTH_Z), world.x - TrackPlan.CENTRE_X)
		elif world.x < TrackPlan.CENTRE_X:
			yaw = PI
	return Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(-1, 0, 0)).rotated(Vector3.UP, yaw)


## A world place on the picture.
func point(world: Vector3) -> Vector2:
	return place(flat(world))


## The same from along, up and far. On the track the nearest lap is meant.
func place(at: Vector3) -> Vector2:
	var along := at.x - look.x
	if course == &"track":
		along = fposmod(along + TrackPlan.LAP / 2.0, TrackPlan.LAP) - TrackPlan.LAP / 2.0
	return anchor * _pixels + Vector2(along, look.y - at.y + (look.z - at.z) * LIFT) * scale()


static func layer(far: float) -> int:
	return NEAR_Z - clampi(roundi(far * 20.0), -900, 4000)


## Moves towards a view {look_at, width, anchor, course, cut}. look_at is a world place. share is 1 to jump there.
func aim(wanted: Dictionary, share: float, pixels := SCREEN) -> void:
	_pixels = pixels
	var on: StringName = wanted.get("course", &"straight")
	if on != course or wanted.get("cut", false):
		share = 1.0
	course = on
	var to := flat(wanted.look_at)
	if course == &"track":
		to.x = look.x + fposmod(to.x - look.x + TrackPlan.LAP / 2.0, TrackPlan.LAP) - TrackPlan.LAP / 2.0
	look = look.lerp(to, share)
	# In proportion, so that going in feels like going out.
	width = exp(lerpf(log(width), log(float(wanted.get("width", 17.5))), share))
	anchor = anchor.lerp(wanted.get("anchor", Vector2(0.5, 0.7)), share)


## Metres past the finish along the inside line, 0 to 400.
static func _round_track(world: Vector3) -> float:
	var bend := TrackPlan.LAP / 2.0 - TrackPlan.STRAIGHT
	var x := world.x - TrackPlan.CENTRE_X
	if world.z < TrackPlan.FINISH_Z:
		return clampf(atan2(TrackPlan.FINISH_Z - world.z, x) / PI, 0.0, 1.0) * bend
	if world.z > TrackPlan.SOUTH_Z:
		return TrackPlan.LAP / 2.0 + clampf(atan2(world.z - TrackPlan.SOUTH_Z, -x) / PI, 0.0, 1.0) * bend
	if x < 0.0:
		return bend + world.z - TrackPlan.FINISH_Z
	return TrackPlan.LAP / 2.0 + bend + TrackPlan.SOUTH_Z - world.z
