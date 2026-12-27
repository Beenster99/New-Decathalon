class_name AthleteRig
extends RefCounted
## Turns a list of body angles into the places and turns of an athlete's joints, in the figure's own space.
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
	TAIL_LAG, TAIL_SWING,                 # tied hair: blown back, and to the left
	COUNT}

const NAMES := {
	"x": HIP_X, "y": HIP_Y, "z": HIP_Z, "pitch": PITCH, "yaw": YAW, "roll": ROLL, "back": BACK, "twist": TWIST, "side": SIDE,
	"head": HEAD, "look": LOOK, "tilt": TILT,
	"l_hip": L_HIP, "l_out": L_OUT, "l_turn": L_TURN, "l_knee": L_KNEE, "l_foot": L_FOOT, "l_toes": L_TOES,
	"r_hip": R_HIP, "r_out": R_OUT, "r_turn": R_TURN, "r_knee": R_KNEE, "r_foot": R_FOOT, "r_toes": R_TOES,
	"l_arm": L_ARM, "l_wide": L_WIDE, "l_roll": L_ROLL, "l_elbow": L_ELBOW, "l_palm": L_PALM, "l_wrist": L_WRIST,
	"r_arm": R_ARM, "r_wide": R_WIDE, "r_roll": R_ROLL, "r_elbow": R_ELBOW, "r_palm": R_PALM, "r_wrist": R_WRIST,
	"l_grip": L_GRIP, "r_grip": R_GRIP, "ground": GROUND, "effort": EFFORT, "joy": JOY}
const LEG := L_TOES - L_HIP + 1
const ARM := L_WRIST - L_ARM + 1

## Where the joints of a man of 1.88 m and a woman of 1.74 m are when standing straight. Left side; the right mirrors it.
const REST := {
	"m": {"tall": 1.876, "hips": Vector3(0, 1.02, 0.044), "spine": Vector3(0, 1.108, 0.06), "belly": Vector3(0, 1.173, 0.06), "chest": Vector3(0, 1.237, 0.06),
		"neck": Vector3(0, 1.585, 0.036), "head": Vector3(0, 1.69, 0.012), "collar": Vector3(-0.024, 1.524, 0.023), "arm": Vector3(-0.208, 1.494, 0.03),
		"upper": 0.272, "fore": 0.262, "thigh": Vector3(-0.1, 1.011, 0.05), "thigh_long": 0.458, "shin_long": 0.472, "ankle": 0.088, "ball": Vector3(0, -0.068, -0.136), "hand": 0.095},
	"f": {"tall": 1.738, "hips": Vector3(0, 0.936, 0.04), "spine": Vector3(0, 1.01, 0.06), "belly": Vector3(0, 1.075, 0.058), "chest": Vector3(0, 1.165, 0.052),
		"neck": Vector3(0, 1.47, 0.045), "head": Vector3(0, 1.572, 0.02), "collar": Vector3(-0.026, 1.408, 0.036), "arm": Vector3(-0.165, 1.391, 0.037),
		"upper": 0.258, "fore": 0.236, "thigh": Vector3(-0.092, 0.922, 0.044), "thigh_long": 0.408, "shin_long": 0.436, "ankle": 0.083, "ball": Vector3(0, -0.061, -0.114), "hand": 0.085}}

var size := 1.0                   ## metres here for one metre of REST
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

## The result of solve(): places by name, and the turn of each part. In the order hips, belly, chest, neck, head; then left and right.
var places := {}
var hips_place := Vector3()
var hips := Basis()
var waist := Basis()
var chest := Basis()
var head := Basis()
var thighs := [Basis(), Basis()]
var shins := [Basis(), Basis()]
var feet := [Basis(), Basis()]
var toes := [Basis(), Basis()]
var arms := [Basis(), Basis()]
var fores := [Basis(), Basis()]
var hands := [Basis(), Basis()]
var grips := [0.3, 0.3]
var angles := PackedFloat32Array()

var _steps := {}                  # from each joint to the next, standing straight
var _upper := 0.27
var _fore := 0.26
var _hand := 0.095


func _init(figure := "m", height := 0.0, broad := 1.0) -> void:
	var rest: Dictionary = REST[figure]
	size = height / rest.tall if height > 0.5 else 1.0
	var from := "hips"
	for to: String in ["spine", "belly", "chest", "neck", "head"]:
		_steps[to] = (rest[to] - rest[from]) * size
		from = to
	_steps.collar = [(rest.collar - rest.chest) * size, (rest.collar - rest.chest) * size * Vector3(-1, 1, 1)]
	var arm: Vector3 = (rest.arm - rest.collar) * size * Vector3(broad, 1, 1)
	_steps.arm = [arm, arm * Vector3(-1, 1, 1)]
	_upper = rest.upper * size
	_fore = rest.fore * size
	_hand = rest.hand * size
	var hip: Vector3 = (rest.thigh - rest.hips) * size
	hip_at = [hip, hip * Vector3(-1, 1, 1)]
	thigh_length = rest.thigh_long * size
	shin_length = rest.shin_long * size
	ankle_height = rest.ankle * size
	ball_from_ankle = rest.ball * size
	stand_height = ankle_height + thigh_length + shin_length - hip.y - 0.004
	solve(empty())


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


static func _turn(back: float, left: float, side: float) -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(back), deg_to_rad(left), deg_to_rad(side)))


static func _bend(degrees: float) -> Basis:
	return Basis(Vector3.RIGHT, deg_to_rad(degrees))


## Works out every joint for these angles.
func solve(a: PackedFloat32Array) -> void:
	angles = a.duplicate()
	hips = _bend(a[PITCH]).rotated(Vector3.UP, deg_to_rad(a[YAW])) * Basis(Vector3.BACK, deg_to_rad(a[ROLL]))
	var third := _turn(a[BACK] / 3.0, a[TWIST] / 3.0, a[SIDE] / 3.0)
	var low := hips * third
	waist = low * third
	chest = waist * third
	var half := _turn(a[HEAD] * 0.5, a[LOOK] * 0.5, a[TILT] * 0.5)
	var neck := chest * half
	head = neck * half
	var lowest := INF
	for k in 2:
		var side := -1.0 if k == 0 else 1.0
		var i := L_HIP + k * LEG
		var thigh := hips * _bend(a[i]) * Basis(Vector3.BACK, side * deg_to_rad(a[i + 1])) * Basis(Vector3.UP, -side * deg_to_rad(a[i + 2]))
		var shin := thigh * _bend(-a[i + 3])
		var foot := shin * _bend(a[i + 4])
		thighs[k] = thigh
		shins[k] = shin
		feet[k] = foot
		toes[k] = foot * _bend(a[i + 5])
		if a[GROUND] > 0.0:
			var ankle: Vector3 = hips * hip_at[k] - thigh.y * thigh_length - shin.y * shin_length
			var ball := ankle + foot * ball_from_ankle
			var heel := ankle + foot * Vector3(0, -ankle_height, 0.05)
			lowest = minf(lowest, minf(ball.y - ankle_height - ball_from_ankle.y, heel.y))
	var height := a[HIP_Y] * stand_height
	if a[GROUND] > 0.0:
		height = lerpf(height, -lowest, a[GROUND])
	hips_place = Vector3(a[HIP_X], height, -a[HIP_Z])
	var spine: Vector3 = hips_place + hips * _steps.spine
	var belly: Vector3 = spine + low * _steps.belly
	var ribs: Vector3 = belly + waist * _steps.chest
	var nape: Vector3 = ribs + chest * _steps.neck
	places = {"hips": hips_place, "belly": belly, "chest": ribs, "neck": nape, "head": nape + neck * _steps.head}
	for k in 2:
		var side := -1.0 if k == 0 else 1.0
		var s: String = "_l" if k == 0 else "_r"
		var hip: Vector3 = hips_place + hips * hip_at[k]
		var knee: Vector3 = hip - thighs[k].y * thigh_length
		var ankle: Vector3 = knee - shins[k].y * shin_length
		places["thigh" + s] = hip
		places["shin" + s] = knee
		places["foot" + s] = ankle
		places["toes" + s] = ankle + feet[k] * ball_from_ankle
		var i := L_ARM + k * ARM
		var arm := chest * _bend(a[i]) * Basis(Vector3.BACK, side * deg_to_rad(a[i + 1])) * Basis(Vector3.UP, -side * deg_to_rad(a[i + 2]))
		var fore := arm * _bend(a[i + 3])
		arms[k] = arm
		fores[k] = fore
		hands[k] = fore * Basis(Vector3.UP, side * deg_to_rad(a[i + 4])) * Basis(Vector3.BACK, side * deg_to_rad(a[i + 5]))
		grips[k] = a[L_GRIP + k]
		# The collar bone lifts and swings with the arm, as a real one does.
		var way := -(chest.transposed() * arm.y)
		var lift := acos(clampf(-way.y, -1.0, 1.0))
		var collar := chest * Basis(Vector3.BACK, side * 0.32 * maxf(0.0, lift - 0.7)) * Basis(Vector3.UP, side * 0.16 * way.z)
		var shoulder: Vector3 = ribs + chest * _steps.collar[k] + collar * _steps.arm[k]
		var elbow := shoulder - arm.y * _upper
		places["arm" + s] = shoulder
		places["forearm" + s] = elbow
		places["hand" + s] = elbow - fore.y * _fore


## Where a hand holds things: y runs along what is held, towards the thumb; -z leaves the palm.
func grip(k: int) -> Transform3D:
	var hand: Basis = hands[k]
	var side := -1.0 if k == 0 else 1.0
	return Transform3D(Basis(hand.y * side, -hand.z, hand.x * side), places["hand_l" if k == 0 else "hand_r"] - hand.y * _hand * 0.92 - hand.x * side * 0.028)


func place(joint: String) -> Vector3:
	return places[joint]


func set_style(id: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("style %d" % id)
	stride_style = rng.randf_range(0.96, 1.05)
	arm_style = rng.randf_range(0.85, 1.12)
	wide_style = rng.randf_range(-4.0, 7.0)
	elbow_style = rng.randf_range(-9.0, 9.0)
	lean_style = rng.randf_range(-1.5, 2.5)
