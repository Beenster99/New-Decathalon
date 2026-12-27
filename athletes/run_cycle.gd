class_name RunCycle
extends RefCounted
## Running worked out from the ground up: while a foot is down it stays exactly where it landed, and the rest of the leg follows.
## Drawn from biomechanics (contact share, step length, knee height by speed), from a walk to a full sprint.

## speed: metres in a stride (two steps), share of the stride a foot is down, how far ahead of the hips it lands,
## height of the hips as a share of standing, bounce in metres, knee height, heel height behind, arm swing, elbow
const GAITS := [
	[0.0, 0.90, 0.62, 0.20, 0.985, 0.015, 0.10, 0.10, 14.0, 22.0],
	[1.6, 1.50, 0.60, 0.33, 0.975, 0.020, 0.14, 0.16, 22.0, 28.0],
	[3.0, 2.15, 0.38, 0.30, 0.955, 0.035, 0.24, 0.34, 28.0, 82.0],
	[5.0, 3.00, 0.31, 0.32, 0.950, 0.042, 0.34, 0.50, 34.0, 92.0],
	[7.0, 3.75, 0.265, 0.34, 0.952, 0.040, 0.44, 0.66, 42.0, 94.0],
	[9.0, 4.25, 0.235, 0.35, 0.955, 0.034, 0.54, 0.78, 52.0, 94.0],
	[11.7, 4.70, 0.212, 0.35, 0.958, 0.030, 0.62, 0.86, 60.0, 95.0]]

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


## Fills a with the body at this phase (0 to 1 is one stride; the left foot lands at 0). lean is degrees forward; tired is 0 to 1.
static func fill(a: PackedFloat32Array, rig: AthleteRig, phase: float, speed: float, lean: float, tired := 0.0, arms := true) -> void:
	var g := gait(speed)
	var size := rig.stand_height / 0.95
	var length := g[1] * rig.stride_style
	var down := g[2]
	var fast := clampf(speed / 10.5, 0.0, 1.0)
	var drive := clampf((lean - 6.0) / 36.0, 0.0, 1.0)      # pushing away from the start
	var ahead := lerpf(g[3], -0.02, drive) * size
	var turn := TAU * phase
	# The hips are lowest in the middle of each contact and highest between them.
	var bounce := -cos(2.0 * TAU * (phase - down * 0.5)) * g[5] * 0.5 * (1.0 - 0.4 * drive)
	var hips := (g[4] - 0.05 * drive - 0.03 * tired) * rig.stand_height + bounce
	a[AthleteRig.HIP_Y] = hips / rig.stand_height
	var hip_yaw := lerpf(5.0, 9.0, fast) * -sin(turn + 0.5)
	a[AthleteRig.YAW] = hip_yaw
	a[AthleteRig.PITCH] = -lean * 0.62 - 3.0 * fast
	a[AthleteRig.ROLL] = 3.0 * cos(turn - TAU * down * 0.5) * (1.0 - 0.4 * fast)
	a[AthleteRig.BACK] = -lean * 0.38 + 2.0 - 5.0 * tired
	a[AthleteRig.TWIST] = -hip_yaw * 2.1
	a[AthleteRig.SIDE] = -a[AthleteRig.ROLL] * 1.1
	a[AthleteRig.HEAD] = lean * 0.62 + 2.0 - 3.0 * fast + 12.0 * tired
	a[AthleteRig.LOOK] = hip_yaw * 1.0
	a[AthleteRig.TILT] = tired * 5.0 * sin(turn)
	a[AthleteRig.EFFORT] = clampf((speed - 7.0) / 4.0, 0.0, 1.0) * 0.75 + tired * 0.7
	var turned := Basis(Vector3.UP, deg_to_rad(a[AthleteRig.YAW])) * Basis(Vector3.RIGHT, deg_to_rad(a[AthleteRig.PITCH])) * Basis(Vector3.BACK, deg_to_rad(a[AthleteRig.ROLL]))
	var ball := rig.ball_from_ankle
	var flat := rig.ankle_height
	var leg := rig.thigh_length + rig.shin_length
	var feet := [Vector3(), Vector3()]      # forward, height, pitch
	for k in 2:
		var p := fposmod(phase + 0.5 * k, 1.0)
		# In the space of the hips' travel: x right, y up from the ground, f forward of the hips. pitch: plus is toes up.
		var land_pitch := lerpf(14.0, -7.0, clampf((speed - 1.6) / 5.0, 0.0, 1.0)) - 14.0 * drive
		var off_pitch := lerpf(-38.0, -62.0, clampf(speed / 7.0, 0.0, 1.0))
		var ball_f := ahead + 0.02
		var y := 0.0
		var f := 0.0
		var pitch := 0.0
		if p < down:
			var t := p / down
			pitch = _stance_pitch(t, land_pitch, off_pitch)
			var foot := _ankle_over_ball(ball, flat, pitch)
			y = foot.x
			f = ball_f - p * length + foot.y
		else:
			var t := (p - down) / (1.0 - down)
			var off := _ankle_over_ball(ball, flat, off_pitch)
			var land := _ankle_over_ball(ball, flat, land_pitch)
			var swing := 1.0 - down
			var from := Vector2(ball_f - down * length + off.y, off.x)
			var to := Vector2(ball_f + land.y, land.x)
			var heel := g[7] * leg * 0.72 + flat
			var knee := g[6]
			var out_f := leg * (0.13 + 0.62 * knee) * (1.0 - 0.2 * drive)
			# keys: time, forward, height
			var keys := [
				[0.0, from.x, from.y, -length * swing * 0.55, 1.1 * fast + 0.5],
				[0.30, lerpf(from.x, 0.0, 0.42) - 0.10 * fast, heel, 0.0, 0.0],
				[0.52, 0.10 * leg * (0.4 + knee), heel * lerpf(0.72, 0.93, fast), 0.0, 0.0],
				[0.76, out_f + 0.05 * leg * fast, flat + leg * (0.05 + 0.44 * knee * knee * 1.4), 0.0, 0.0],
				[1.0, to.x, to.y, -length * swing * 0.8, -0.9 * fast - 0.2]]
			var at := 0
			while at < 3 and t > keys[at + 1][0]:
				at += 1
			var one: Array = keys[at]
			var two: Array = keys[at + 1]
			var gap: float = two[0] - one[0]
			var slopes := []
			for j in [at, at + 1]:
				if j == 0 or j == 4:
					slopes.append(Vector2(keys[j][3], keys[j][4]))
				else:
					var wide: float = keys[j + 1][0] - keys[j - 1][0]
					slopes.append(Vector2(keys[j + 1][1] - keys[j - 1][1], keys[j + 1][2] - keys[j - 1][2]) / wide)
			var s: float = (t - one[0]) / gap
			f = _hermite(one[1], slopes[0].x * gap, two[1], slopes[1].x * gap, s)
			y = maxf(_hermite(one[2], slopes[0].y * gap, two[2], slopes[1].y * gap, s), flat * 0.8)
			var tuck := lerpf(-45.0, -78.0, fast)
			if t < 0.3:
				pitch = lerpf(off_pitch, tuck, smoothstep(0.0, 0.3, t))
			elif t < 0.8:
				pitch = lerpf(tuck, 6.0, smoothstep(0.3, 0.8, t))
			else:
				pitch = lerpf(6.0, land_pitch, smoothstep(0.8, 1.0, t))
		feet[k] = Vector3(f, y, pitch)
		if p < down:      # never so high that the standing foot would be pulled off the ground
			var hip: Vector3 = turned * rig.hip_at[k]
			var far := Vector2(_across(k, fast, size) - hip.x, -f - hip.z).length()
			hips = minf(hips, y - hip.y + sqrt(maxf(leg * leg * 0.995 - far * far, 0.01)))
	a[AthleteRig.HIP_Y] = hips / rig.stand_height
	for k in 2:
		var side := -1.0 if k == 0 else 1.0
		var p := fposmod(phase + 0.5 * k, 1.0)
		var pitch: float = feet[k].z
		var joint: Vector3 = turned * rig.hip_at[k]
		var ankle := Vector3(_across(k, fast, size), feet[k].y - hips, -feet[k].x) - joint
		var angles := rig.reach(turned.transposed() * ankle)
		var i := AthleteRig.L_HIP + k * AthleteRig.LEG
		a[i] = angles.x
		a[i + 1] = angles.y * side
		a[i + 2] = 0.0
		a[i + 3] = angles.z
		# The foot keeps its own pitch to the ground whatever the leg does.
		a[i + 4] = pitch - (a[AthleteRig.PITCH] + angles.x - angles.z)
		a[i + 5] = clampf(-pitch - 12.0, 0.0, 48.0) if p < down else clampf(-pitch - 12.0, 0.0, 48.0) * maxf(0.0, 1.0 - (p - down) * 7.0)
	if arms:
		swing_arms(a, phase, g, fast, drive, tired)
		for k in 2:
			var i := AthleteRig.L_ARM + k * AthleteRig.ARM
			a[i] *= rig.arm_style
			a[i + 1] += rig.wide_style
			a[i + 3] += rig.elbow_style


## How far to the side of the middle line a foot lands.
static func _across(k: int, fast: float, size: float) -> float:
	return (-1.0 if k == 0 else 1.0) * lerpf(0.075, 0.035, fast) * size


static func swing_arms(a: PackedFloat32Array, phase: float, g: PackedFloat32Array, fast: float, drive: float, tired: float) -> void:
	for k in 2:
		# Each arm goes forward with the other leg.
		var s := sin(TAU * (phase + 0.5 * k) - 0.55)
		var i := AthleteRig.L_ARM + k * AthleteRig.ARM
		var forward := -s
		a[i] = -6.0 - 8.0 * fast + forward * g[8] * (1.0 + 0.2 * drive) * (1.0 - 0.3 * tired)
		a[i + 1] = lerpf(8.0, 13.0, fast) + 7.0 * maxf(0.0, -forward) + 10.0 * tired
		a[i + 2] = 16.0 * maxf(0.0, forward) - 6.0
		a[i + 3] = g[9] + (20.0 * forward * fast) + 16.0 * maxf(0.0, forward)
		a[i + 4] = 8.0
		a[i + 5] = 0.0
		a[AthleteRig.L_GRIP + k] = lerpf(0.45, 0.28, fast)


static func _stance_pitch(t: float, land: float, off: float) -> float:
	if t < 0.3:
		return lerpf(land, 0.0 if land > 0.0 else land * 0.5, smoothstep(0.0, 0.3, t))
	return lerpf(0.0 if land > 0.0 else land * 0.5, off, pow(clampf((t - 0.3) / 0.7, 0.0, 1.0), 1.7))


## Height of the ankle, and how far it is ahead of the ball, when the ball of the foot rests on the ground at this pitch.
static func _ankle_over_ball(ball: Vector3, flat: float, pitch: float) -> Vector2:
	var back := Basis(Vector3.RIGHT, deg_to_rad(pitch)) * -ball
	return Vector2(back.y + flat + ball.y, -back.z)
