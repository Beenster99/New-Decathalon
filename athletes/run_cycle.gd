class_name RunCycle
extends RefCounted
## Running, from a walk to a full sprint. How the body moves is measured on real runners (AthleteStrides); how long a step is and how
## long a foot stays down follows the speed. While a foot is down it stays exactly where it landed, and the leg follows.

## speed: metres in a stride (two steps), share of the stride a foot is down, how far ahead of the hips it lands,
## height of the hips as a share of standing
const GAITS := [
	[0.0, 0.80, 0.68, 0.22, 0.970],
	[1.3, 1.40, 0.62, 0.32, 0.945],
	[2.6, 2.00, 0.375, 0.345, 0.915],
	[4.0, 2.75, 0.298, 0.37, 0.915],
	[5.5, 3.40, 0.248, 0.39, 0.918],
	[7.5, 4.02, 0.216, 0.405, 0.926],
	[9.5, 4.42, 0.203, 0.41, 0.938],
	[11.7, 4.80, 0.186, 0.41, 0.940]]
## Which measured stride belongs to which speed. Between two of them the body moves in between.
const MEASURED := [[1.3, AthleteStrides.WALK], [2.8, AthleteStrides.JOG], [5.5, AthleteStrides.RUN], [9.5, AthleteStrides.SPRINT]]
enum {F, Y, FOOT, BOUNCE, PITCH, YAW, ROLL, BACK, TWIST, SIDE, HEAD, LOOK, ARM, WIDE, SWIVEL, ELBOW}

static var _tables: Array[PackedFloat32Array] = []      # the measured strides in order, and last the one that leans into a start


static func gait(speed: float) -> PackedFloat32Array:
	var at := 0
	while at < GAITS.size() - 2 and speed > GAITS[at + 1][0]:
		at += 1
	var low: Array = GAITS[at]
	var high: Array = GAITS[at + 1]
	var t := clampf((speed - low[0]) / (high[0] - low[0]), 0.0, 1.0)
	var out := PackedFloat32Array()
	for i in low.size():
		out.append(lerpf(low[i], high[i], t))
	return out


static func stride(speed: float) -> float:
	return gait(speed)[1]


static func _hermite(p0: float, m0: float, p1: float, m1: float, t: float) -> float:
	var u := t * t
	var w := u * t
	return (2 * w - 3 * u + 1) * p0 + (w - 2 * u + t) * m0 + (3 * u - 2 * w) * p1 + (w - u) * m1


static func _load() -> void:
	var rows := []
	for one: Array in MEASURED:
		rows.append(one[1])
	rows.append(AthleteStrides.DRIVE)
	for table: Array in rows:
		var out := PackedFloat32Array()
		for i in table.size():
			var c := i % AthleteStrides.WIDE
			out.append(table[i] * (0.001 if c in [F, Y, BOUNCE] else 0.1))
		_tables.append(out)


## The measured body at a moment of the stride, for this speed; drive is how much of it is leaning into a start.
static func _measured(phase: float, speed: float, drive: float) -> PackedFloat32Array:
	if _tables.is_empty():
		_load()
	var at := 0
	while at < MEASURED.size() - 2 and speed > MEASURED[at + 1][0]:
		at += 1
	var t := clampf((speed - MEASURED[at][0]) / (MEASURED[at + 1][0] - MEASURED[at][0]), 0.0, 1.0)
	var row := fposmod(phase, 1.0) * AthleteStrides.ROWS
	var i := (int(row) % AthleteStrides.ROWS) * AthleteStrides.WIDE
	var j := ((int(row) + 1) % AthleteStrides.ROWS) * AthleteStrides.WIDE
	var u := row - floorf(row)
	var one := _tables[at]
	var two := _tables[at + 1]
	var out := PackedFloat32Array()
	out.resize(AthleteStrides.WIDE)
	for c in AthleteStrides.WIDE:
		out[c] = lerpf(lerpf(one[i + c], one[j + c], u), lerpf(two[i + c], two[j + c], u), t)
	if drive > 0.0:
		var push := _tables[-1]
		for c in AthleteStrides.WIDE:
			out[c] = lerpf(out[c], lerpf(push[i + c], push[j + c], u), drive)
	return out


## Where a foot stands: x is how far ahead of the hips it lands, y the metres the body moves in a stride, z the share of it a foot is down.
static func footing(rig: AthleteRig, speed: float, lean: float) -> Vector3:
	var g := gait(speed)
	var drive := clampf((lean - 6.0) / 36.0, 0.0, 1.0) * (1.0 - smoothstep(4.0, 7.0, speed))
	return Vector3(lerpf(g[3], 0.30, drive) * rig.stand_height / 0.95, g[1] * rig.stride_style, g[2])


## Fills a with the body at this phase (0 to 1 is one stride; the left foot lands at 0). lean is degrees forward; tired is 0 to 1.
## slip is how many metres ahead of its usual place each foot landed, because the speed has changed since.
static func fill(a: PackedFloat32Array, rig: AthleteRig, phase: float, speed: float, lean: float, tired := 0.0, slip := Vector2.ZERO) -> void:
	var g := gait(speed)
	var size := rig.stand_height / 0.95
	var length := g[1] * rig.stride_style
	var down := g[2]
	var fast := clampf(speed / 10.5, 0.0, 1.0)
	var drive := clampf((lean - 6.0) / 36.0, 0.0, 1.0)      # pushing away from the start
	var ahead := footing(rig, speed, lean).x
	var leg := rig.thigh_length + rig.shin_length
	var body := [_measured(phase, speed, drive), _measured(phase + 0.5, speed, drive)]
	var now: PackedFloat32Array = body[0]
	a[AthleteRig.YAW] = now[YAW]
	a[AthleteRig.PITCH] = -lean * 0.62 - 3.0 * fast + now[PITCH]
	a[AthleteRig.ROLL] = now[ROLL]
	a[AthleteRig.BACK] = -lean * 0.38 - 2.0 * fast - 6.0 * tired + now[BACK]
	a[AthleteRig.TWIST] = now[TWIST]
	a[AthleteRig.SIDE] = now[SIDE]
	# Eyes stay ahead: the head takes back most of what the trunk does.
	a[AthleteRig.HEAD] = lean * 0.62 + 2.0 + 2.0 * fast + 12.0 * tired - 0.7 * (now[PITCH] + now[BACK])
	a[AthleteRig.LOOK] = -0.8 * (now[YAW] + now[TWIST])
	a[AthleteRig.TILT] = -0.6 * (now[ROLL] + now[SIDE]) + tired * 5.0 * sin(TAU * phase)
	a[AthleteRig.EFFORT] = clampf((speed - 7.0) / 4.0, 0.0, 1.0) * 0.75 + tired * 0.7
	var turned := Basis(Vector3.UP, deg_to_rad(a[AthleteRig.YAW])) * Basis(Vector3.RIGHT, deg_to_rad(a[AthleteRig.PITCH])) * Basis(Vector3.BACK, deg_to_rad(a[AthleteRig.ROLL]))
	var rise := leg * (1.0 - 0.3 * tired)
	var hips := (g[4] - 0.08 * drive - 0.03 * tired) * rig.stand_height + now[BOUNCE] * rise
	# Never so high that a foot on the ground would be pulled off it.
	for k in 2:
		var p := fposmod(phase + 0.5 * k, 1.0)
		var past := maxf(0.0, p - down) if p < 0.5 + down * 0.5 else 1.0 - p
		if past < 0.1:
			var foot := _standing(rig, minf(p, down) if p < 0.5 + down * 0.5 else 0.0, _pitch(body[k][FOOT]), ahead + slip[k], length)
			var hip: Vector3 = turned * rig.hip_at[k]
			var far := Vector2(_across(k, fast, size) - hip.x, -foot.x - hip.z).length()
			var most := foot.y - hip.y + sqrt(maxf(leg * leg * 0.972 - far * far, 0.01)) + past * 5.0
			most = maxf(most, hips - 0.12)      # rather let a foot slip than drop the body
			var room := clampf(0.5 + 0.5 * (most - hips) / 0.03, 0.0, 1.0)
			hips = lerpf(most, hips, room) - 0.03 * room * (1.0 - room)
	a[AthleteRig.HIP_Y] = hips / rig.stand_height
	for k in 2:
		var side := -1.0 if k == 0 else 1.0
		var p := fposmod(phase + 0.5 * k, 1.0)
		var pitch := _pitch(body[k][FOOT])
		var joint: Vector3 = turned * rig.hip_at[k]
		var spot := Vector2()      # the ankle: ahead of the hips, above the ground
		if p < down:
			spot = _standing(rig, p, pitch, ahead + slip[k], length)
		else:
			# In the air it goes the measured way, bent a little so that it leaves and meets the ground where the foot stands.
			var high := hips + joint.y
			var leaves := _strayed(rig, down, down, speed, drive, ahead + slip[k], length, high - rise * now[BOUNCE], rise, leg, -1.0)
			var lands := _strayed(rig, 0.0, 0.0, speed, drive, ahead + slip[k], length, high - rise * now[BOUNCE], rise, leg, 1.0)
			var gap := 1.0 - down
			var off := gap * 0.42
			var on := gap * 0.4
			var t := minf((p - down) / off, 1.0)
			var u := maxf((p - 1.0) / on + 1.0, 0.0)
			spot = Vector2(body[k][F] * leg, high + body[k][Y] * leg)
			spot.x += _hermite(leaves.x, leaves.z * off, 0.0, 0.0, t) + _hermite(0.0, 0.0, lands.x, lands.z * on, u)
			spot.y += _hermite(leaves.y, leaves.w * off, 0.0, 0.0, t) + _hermite(0.0, 0.0, lands.y, lands.w * on, u)
			spot.y = maxf(spot.y, rig.ankle_height * 0.8)
		var ankle := Vector3(_across(k, fast, size), spot.y - hips, -spot.x) - joint
		if p > down:      # a leg in the air never snaps straight
			var far := ankle.length() / leg
			var free := smoothstep(0.0, 0.07, minf(p - down, 1.0 - p))
			if far > 0.93:
				ankle *= lerpf(1.0, (0.93 + 0.05 * tanh((far - 0.93) / 0.05)) / far, free)
		var angles := rig.reach(turned.transposed() * ankle)
		var i := AthleteRig.L_HIP + k * AthleteRig.LEG
		a[i] = angles.x
		a[i + 1] = angles.y * side
		a[i + 2] = 0.0
		a[i + 3] = angles.z
		# The foot keeps its own pitch to the ground whatever the leg does.
		a[i + 4] = pitch - (a[AthleteRig.PITCH] + angles.x - angles.z)
		a[i + 5] = clampf(-pitch - 12.0, 0.0, 48.0) * (1.0 if p < down else 1.0 - smoothstep(0.0, 0.16, p - down))
		i = AthleteRig.L_ARM + k * AthleteRig.ARM
		var arm: PackedFloat32Array = body[k]
		a[i] = -8.0 + (arm[ARM] + 8.0) * rig.arm_style * (1.0 - 0.3 * tired)
		a[i + 1] = arm[WIDE] + rig.wide_style + 10.0 * tired
		a[i + 2] = arm[SWIVEL]
		a[i + 3] = arm[ELBOW] + rig.elbow_style
		a[i + 4] = 8.0
		a[i + 5] = 0.0
		a[AthleteRig.L_GRIP + k] = lerpf(0.45, 0.28, fast)


static func _pitch(measured: float) -> float:
	return minf(measured, 5.0)


## Where the ankle is while the ball of the foot (or the heel, before the foot is flat) rests on the ground.
static func _standing(rig: AthleteRig, p: float, pitch: float, ahead: float, length: float) -> Vector2:
	var over := _ankle_over_ball(rig.ball_from_ankle, rig.ankle_height, pitch)
	return Vector2(ahead + 0.02 - p * length + over.y, over.x)


## How far the standing foot is from the measured one as it leaves (way -1) or meets (way 1) the ground, and how fast that changes.
static func _strayed(rig: AthleteRig, p: float, phase: float, speed: float, drive: float, ahead: float, length: float, high: float, rise: float, leg: float, way: float) -> Vector4:
	var out := [Vector2(), Vector2()]
	for i in 2:
		var off := i * 0.0125 * way
		var there := _measured(phase + off, speed, drive)
		out[i] = _standing(rig, p + off, _pitch(there[FOOT]), ahead, length) - Vector2(there[F] * leg, high + there[BOUNCE] * rise + there[Y] * leg)
	var change: Vector2 = (out[1] - out[0]) / (0.0125 * way)
	return Vector4(out[0].x, out[0].y, change.x, change.y * (0.2 if way > 0.0 else 0.6))      # a foot meets the ground with a small bump


## How far to the side of the middle line a foot lands.
static func _across(k: int, fast: float, size: float) -> float:
	return (-1.0 if k == 0 else 1.0) * lerpf(0.075, 0.035, fast) * size


## Height of the ankle, and how far it is ahead of the ball, when the ball of the foot rests on the ground at this pitch.
static func _ankle_over_ball(ball: Vector3, flat: float, pitch: float) -> Vector2:
	var back := Basis(Vector3.RIGHT, deg_to_rad(pitch)) * -ball
	return Vector2(back.y + flat + ball.y, -back.z)
