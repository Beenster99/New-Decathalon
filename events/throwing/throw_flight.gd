class_name ThrowFlight
extends RefCounted
## How a shot, discus or javelin flies. Our own sums, the same on every computer, so that a mark depends on the throw
## and never on the physics engine. Positions are metres from the middle of the circle, and throws go towards -Z.

const STEP_S := 1.0 / 60.0
const G := 9.81
## drag and lift are a metre of air's effect on a thing of this mass. follow is how fast the nose turns into the flight:
## 0 for a discus, which spins and keeps its tilt.
const KINDS := {
	"shot_put": {"drag": 0.0, "lift": 0.0, "induced": 0.0, "stall": 1.0, "follow": 0.0, "tilt": 0.0},
	"discus": {"drag": 0.0011, "lift": 0.026, "induced": 0.03, "stall": 0.5, "follow": 0.0, "tilt": -0.12},
	"javelin": {"drag": 0.0007, "lift": 0.013, "induced": 0.022, "stall": 0.45, "follow": 1.1, "tilt": 0.0},
}


## up and side are degrees, side positive to the right. Returns {points, tilts, time, land}: a point for each STEP_S.
static func fly(kind: String, speed: float, up: float, side: float, from: Vector3) -> Dictionary:
	var air: Dictionary = KINDS[kind]
	var ahead := Vector2(sin(deg_to_rad(side)), -cos(deg_to_rad(side)))
	var at := Vector2(0.0, from.y)                              # metres out and up
	var going := Vector2.from_angle(deg_to_rad(up)) * speed
	var tilt: float = deg_to_rad(up) + air.tilt
	var points := PackedVector3Array([from])
	var tilts := PackedFloat32Array([tilt])
	while at.y > 0.0 and points.size() < 900:
		var path := going.angle()
		var attack := tilt - path
		var v2 := going.length_squared()
		var bite := clampf(attack, -air.stall, air.stall)
		var push := going.normalized()
		var pull: Vector2 = -push * v2 * (air.drag + air.induced * attack * attack) + push.orthogonal() * -v2 * air.lift * bite
		pull.y -= G
		var before := at
		at += going * STEP_S + pull * STEP_S * STEP_S * 0.5
		going += pull * STEP_S
		tilt += (path - tilt) * air.follow * STEP_S
		if at.y <= 0.0:                                          # the ground lies between two steps
			at = before.lerp(at, before.y / (before.y - at.y))
		points.append(from + Vector3(ahead.x * at.x, at.y - from.y, ahead.y * at.x))
		tilts.append(tilt)
	return {"points": points, "tilts": tilts, "time": (points.size() - 1) * STEP_S, "land": points[-1]}


## The speed that lands a throw on this mark. ground is a ThrowGround.
static func speed_for(kind: String, mark: float, up: float, side: float, from: Vector3, ground: ThrowGround) -> float:
	var low := 3.0
	var high := 45.0
	for i in 22:
		var middle := (low + high) / 2.0
		if ground.measure(fly(kind, middle, up, side, from).land) < mark:
			low = middle
		else:
			high = middle
	return high


static func point_at(flight: Dictionary, t: float) -> Vector3:
	var points: PackedVector3Array = flight.points
	var i := clampf(t / STEP_S, 0.0, points.size() - 1.0)
	return points[int(i)].lerp(points[mini(int(i) + 1, points.size() - 1)], fmod(i, 1.0))


static func tilt_at(flight: Dictionary, t: float) -> float:
	return flight.tilts[clampi(int(t / STEP_S), 0, flight.tilts.size() - 1)]
