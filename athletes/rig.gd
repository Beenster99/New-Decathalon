class_name AthleteRig
extends RefCounted
## Turns a list of body angles into bone rotations. Every bone in the models rests unturned, so sums stay simple.
## Angles are degrees from standing straight with the arms down and the palms in. Plus bends a hip or shoulder forward, a knee or
## elbow shut, a limb out to the side, and the back or head backward.

enum {
	HIP_X, HIP_Y, HIP_Z,                  # hips: metres to the right, height as a share of standing, metres forward
	PITCH, YAW, ROLL,                     # hips: back, left, left side down
	BACK, TWIST, SIDE,                    # spine: back, left, left
	HEAD, LOOK, TILT,                     # neck and head
	L_HIP, L_OUT, L_TURN, L_KNEE, L_FOOT, L_TOES,
	R_HIP, R_OUT, R_TURN, R_KNEE, R_FOOT, R_TOES,
	L_ARM, L_WIDE, L_ROLL, L_ELBOW, L_PALM, L_WRIST,
	R_ARM, R_WIDE, R_ROLL, R_ELBOW, R_PALM, R_WRIST,
	L_GRIP, R_GRIP,                       # 0 open, 1 a fist
	GROUND,                               # 1 puts the lowest foot on the ground whatever HIP_Y says
	EFFORT, JOY,                          # the face, 0 to 1
	COUNT}

const NAMES := {
	"x": HIP_X, "y": HIP_Y, "z": HIP_Z, "pitch": PITCH, "yaw": YAW, "roll": ROLL, "back": BACK, "twist": TWIST, "side": SIDE,
	"head": HEAD, "look": LOOK, "tilt": TILT,
	"l_hip": L_HIP, "l_out": L_OUT, "l_turn": L_TURN, "l_knee": L_KNEE, "l_foot": L_FOOT, "l_toes": L_TOES,
	"r_hip": R_HIP, "r_out": R_OUT, "r_turn": R_TURN, "r_knee": R_KNEE, "r_foot": R_FOOT, "r_toes": R_TOES,
	"l_arm": L_ARM, "l_wide": L_WIDE, "l_roll": L_ROLL, "l_elbow": L_ELBOW, "l_palm": L_PALM, "l_wrist": L_WRIST,
	"r_arm": R_ARM, "r_wide": R_WIDE, "r_roll": R_ROLL, "r_elbow": R_ELBOW, "r_palm": R_PALM, "r_wrist": R_WRIST,
	"l_grip": L_GRIP, "r_grip": R_GRIP, "ground": GROUND, "effort": EFFORT, "joy": JOY}
const FINGERS := ["thumb", "index", "middle", "ring", "pinky"]
const LEG := L_TOES - L_HIP + 1
const ARM := L_WRIST - L_ARM + 1

var skeleton: Skeleton3D
var stand_height := 0.95          ## hips above the ground when standing straight
var thigh_length := 0.45
var shin_length := 0.42
var ankle_height := 0.09
var ball_from_ankle := Vector3(0, -0.07, -0.13)
var hip_at := [Vector3(), Vector3()]     # from the hips, left and right
## How this athlete runs, a little unlike anyone else: stride, arm swing, elbows out, elbows bent, lean.
var stride_style := 1.0
var arm_style := 1.0
var wide_style := 0.0
var elbow_style := 0.0
var lean_style := 0.0
var _bones := {}
var _rest := {}                   # bone name -> its place in the model
var _frames := {}                 # limb bone name -> inverse of its frame at rest
var _finger_axes := []            # [[bone, axis, share], ...] for each side
var _grips := [-1.0, -1.0]
var _last := PackedInt32Array()
var rotations: Array[Quaternion] = []     # of the moving bones, by index in MOVING
var hips_place := Vector3()

const MOVING := ["hips", "spine", "belly", "chest", "neck", "head", "thigh_l", "shin_l", "foot_l", "toes_l", "thigh_r", "shin_r", "foot_r",
	"toes_r", "collar_l", "arm_l", "forearm_l", "hand_l", "collar_r", "arm_r", "forearm_r", "hand_r"]


func _init(of: Skeleton3D) -> void:
	skeleton = of
	for i in skeleton.get_bone_count():
		var bone := skeleton.get_bone_name(i)
		_bones[bone] = i
		var parent := skeleton.get_bone_parent(i)
		_rest[bone] = skeleton.get_bone_rest(i).origin + (_rest[skeleton.get_bone_name(parent)] if parent >= 0 else Vector3())
	for bone: String in MOVING:
		_last.append(_bones[bone])
		rotations.append(Quaternion())
	for k in 2:
		var s: String = ["_l", "_r"][k]
		hip_at[k] = _rest["thigh" + s] - _rest.hips
		_frames["thigh" + s] = _frame(_rest["thigh" + s] - _rest["shin" + s], Vector3.RIGHT)
		_frames["shin" + s] = _frame(_rest["shin" + s] - _rest["foot" + s], Vector3.RIGHT)
		# The arms rest slightly bent, and the bend shows which way the elbow hinges.
		var upper: Vector3 = _rest["arm" + s] - _rest["forearm" + s]
		var fore: Vector3 = _rest["forearm" + s] - _rest["hand" + s]
		var hinge := upper.cross(fore).normalized()
		_frames["arm" + s] = _frame(upper, hinge)
		_frames["forearm" + s] = _frame(fore, hinge)
		var across: Vector3 = _rest["index1" + s] - _rest["pinky1" + s]
		var along: Vector3 = _rest["hand" + s] - _rest["middle1" + s]
		_frames["hand" + s] = _frame(along, along.cross(-across))
		var axes := []
		var palm := (along.normalized().cross(across.normalized())) * (1.0 if k == 0 else -1.0)
		for finger: String in FINGERS:
			for joint in [1, 2, 3]:
				var bone := "%s%d%s" % [finger, joint, s]
				var next: Vector3 = _rest["%s%d%s" % [finger, joint + 1, s]] if joint < 3 else _rest[bone] * 2.0 - _rest["%s%d%s" % [finger, 2, s]]
				var way: Vector3 = (next - _rest[bone]).normalized()
				axes.append([_bones[bone], way.cross(palm).normalized(), (0.55 if finger == "thumb" else [1.15, 1.45, 0.9][joint - 1])])
		_finger_axes.append(axes)
	thigh_length = (_rest.shin_l - _rest.thigh_l).length()
	shin_length = (_rest.foot_l - _rest.shin_l).length()
	ankle_height = _rest.foot_l.y
	ball_from_ankle = _rest.toes_l - _rest.foot_l
	ball_from_ankle.x = 0.0
	stand_height = ankle_height + thigh_length + shin_length - hip_at[0].y - 0.004


static func _frame(up: Vector3, hinge: Vector3) -> Basis:
	var y := up.normalized()
	var x := (hinge - y * hinge.dot(y)).normalized()
	return Basis(x, y, x.cross(y)).transposed()


static func empty() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(COUNT)
	out[HIP_Y] = 1.0
	for at: int in [L_WIDE, R_WIDE]:
		out[at] = 7.0
	for at: int in [L_ELBOW, R_ELBOW]:
		out[at] = 14.0
	for at: int in [L_GRIP, R_GRIP]:
		out[at] = 0.3
	return out


## The leg angles that put an ankle at a place measured from its hip joint, in the frame of the hips. Gives [hip, out, knee].
func reach(ankle: Vector3) -> Vector3:
	var out := asin(clampf(ankle.x / maxf(ankle.length(), 0.01), -1.0, 1.0))
	var far := clampf(ankle.length(), 0.15, (thigh_length + shin_length) * 0.9985)
	var knee := PI - acos(clampf((thigh_length * thigh_length + shin_length * shin_length - far * far) / (2.0 * thigh_length * shin_length), -1.0, 1.0))
	var inner := acos(clampf((thigh_length * thigh_length + far * far - shin_length * shin_length) / (2.0 * thigh_length * far), -1.0, 1.0))
	return Vector3(rad_to_deg(atan2(-ankle.z, -ankle.y) + inner), rad_to_deg(out), rad_to_deg(knee))


## Works out every bone for these angles, into rotations and hips_place. Nothing is drawn until show().
func solve(a: PackedFloat32Array) -> void:
	var hips := Basis(Vector3.UP, deg_to_rad(a[YAW])) * Basis(Vector3.RIGHT, deg_to_rad(a[PITCH])) * Basis(Vector3.BACK, deg_to_rad(a[ROLL]))
	var third := Basis.from_euler(Vector3(deg_to_rad(a[BACK] / 3.0), deg_to_rad(a[TWIST] / 3.0), deg_to_rad(a[SIDE] / 3.0)))
	var bend := third.get_rotation_quaternion()
	var chest := hips * third * third * third
	var half := Basis.from_euler(Vector3(deg_to_rad(a[HEAD] * 0.5), deg_to_rad(a[LOOK] * 0.5), deg_to_rad(a[TILT] * 0.5))).get_rotation_quaternion()
	rotations[0] = hips.get_rotation_quaternion()
	rotations[1] = bend
	rotations[2] = bend
	rotations[3] = bend
	rotations[4] = half
	rotations[5] = half
	var lowest := INF
	for k in 2:
		var s: String = "_l" if k == 0 else "_r"
		var side := -1.0 if k == 0 else 1.0
		var i := L_HIP + k * LEG
		var thigh := hips * Basis(Vector3.RIGHT, deg_to_rad(a[i])) * Basis(Vector3.BACK, side * deg_to_rad(a[i + 1])) * Basis(Vector3.UP, -side * deg_to_rad(a[i + 2]))
		var shin := thigh * Basis(Vector3.RIGHT, -deg_to_rad(a[i + 3]))
		var foot := shin * Basis(Vector3.RIGHT, deg_to_rad(a[i + 4]))
		var thigh_bone: Basis = thigh * _frames["thigh" + s]
		var shin_bone: Basis = shin * _frames["shin" + s]
		var at := 6 + k * 4
		rotations[at] = (hips.transposed() * thigh_bone).get_rotation_quaternion()
		rotations[at + 1] = (thigh_bone.transposed() * shin_bone).get_rotation_quaternion()
		rotations[at + 2] = (shin_bone.transposed() * foot).get_rotation_quaternion()
		rotations[at + 3] = Quaternion(Vector3.RIGHT, deg_to_rad(a[i + 5]))
		if a[GROUND] > 0.0:
			var ankle: Vector3 = hips * hip_at[k] - thigh.y * thigh_length - shin.y * shin_length
			var ball := ankle + foot * ball_from_ankle
			var heel := ankle + foot * Vector3(0, -ankle_height, 0.05)
			lowest = minf(lowest, minf(ball.y - ankle_height - ball_from_ankle.y, heel.y))
		# arms
		i = L_ARM + k * ARM
		var arm := chest * Basis(Vector3.RIGHT, deg_to_rad(a[i])) * Basis(Vector3.BACK, side * deg_to_rad(a[i + 1])) * Basis(Vector3.UP, -side * deg_to_rad(a[i + 2]))
		var fore := arm * Basis(Vector3.RIGHT, deg_to_rad(a[i + 3]))
		var palm := side * deg_to_rad(a[i + 4])
		var hand := fore * Basis(Vector3.UP, palm) * Basis(Vector3.BACK, side * deg_to_rad(a[i + 5]))
		# The collar bone lifts and swings with the arm, as a real one does.
		var way := chest.transposed() * -arm.y
		var lift := acos(clampf(-way.y, -1.0, 1.0))
		var collar := chest * Basis(Vector3.BACK, side * 0.32 * maxf(0.0, lift - 0.7)) * Basis(Vector3.UP, side * -0.16 * way.z * -1.0)
		var arm_bone: Basis = arm * _frames["arm" + s]
		var fore_bone: Basis = fore * Basis(Vector3.UP, palm * 0.5) * _frames["forearm" + s]
		at = 14 + k * 4
		rotations[at] = (chest.transposed() * collar).get_rotation_quaternion()
		rotations[at + 1] = (collar.transposed() * arm_bone).get_rotation_quaternion()
		rotations[at + 2] = (arm_bone.transposed() * fore_bone).get_rotation_quaternion()
		rotations[at + 3] = (fore_bone.transposed() * hand * _frames["hand" + s]).get_rotation_quaternion()
	var height := lerpf(a[HIP_Y] * stand_height, -lowest, a[GROUND]) if a[GROUND] > 0.0 else a[HIP_Y] * stand_height
	hips_place = Vector3(a[HIP_X], height, -a[HIP_Z])


func show(grip_l: float, grip_r: float) -> void:
	for i in _last.size():
		skeleton.set_bone_pose_rotation(_last[i], rotations[i])
	skeleton.set_bone_pose_position(_last[0], hips_place)
	for k in 2:
		var grip := grip_l if k == 0 else grip_r
		if absf(grip - _grips[k]) > 0.02:
			_grips[k] = grip
			for finger: Array in _finger_axes[k]:
				skeleton.set_bone_pose_rotation(finger[0], Quaternion(finger[1], grip * finger[2]))


## Where a hand holds things, in the skeleton's space: y runs along what is held, towards the thumb; -z leaves the palm.
func grip(k: int) -> Transform3D:
	var s: String = ["_l", "_r"][k]
	var hand := skeleton.get_bone_global_pose(_bones["hand" + s])
	var frame: Basis = hand.basis * _frames["hand" + s].transposed()
	var side := -1.0 if k == 0 else 1.0
	var length: float = (_rest["middle1" + s] - _rest["hand" + s]).length()
	return Transform3D(Basis(frame.y * side, -frame.z, -frame.x * side * -1.0).orthonormalized(), hand.origin - frame.y * length * 0.92 - frame.x * side * 0.028)


func set_style(id: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("style %d" % id)
	stride_style = rng.randf_range(0.96, 1.05)
	arm_style = rng.randf_range(0.85, 1.12)
	wide_style = rng.randf_range(-4.0, 7.0)
	elbow_style = rng.randf_range(-9.0, 9.0)
	lean_style = rng.randf_range(-1.5, 2.5)


## Lets tied hair hang and trail: it falls straight, blows back with speed and sways with the step.
func hang_tail(speed: float, phase: float) -> void:
	var head := skeleton.get_bone_global_pose(_bones.head).basis
	var fall := atan2(-head.y.z, head.y.y)
	var back := clampf(fall, -0.15, 1.3) + clampf(speed * 0.045, 0.0, 0.5) + 0.1 * sin(TAU * phase * 2.0) * clampf(speed / 6.0, 0.0, 1.0)
	set_tail(0.2 * sin(TAU * phase) * clampf(speed / 6.0, 0.0, 1.0), -back)


func place(bone: String) -> Vector3:
	return skeleton.get_bone_global_pose(_bones[bone]).origin


func set_tail(swing: float, lag: float) -> void:
	for i in 3:
		skeleton.set_bone_pose_rotation(_bones["tail%d" % (i + 1)], Quaternion.from_euler(Vector3(lag * (0.5 - 0.15 * i), 0.0, swing * (0.6 + 0.4 * i))))
