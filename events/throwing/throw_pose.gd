class_name ThrowPose
extends RefCounted
## Asks the athlete for a throwing move. Until the finished athletes know these moves, it bends the plain figure itself.
## Every table is a list of [progress, {joint: rotation}]. "y" is the height of the hips.

const D := PI / 180.0
const REST := {"y": 0.95, "chest": Vector3.ZERO, "hip_l": Vector3(0, 0, -4), "hip_r": Vector3(0, 0, 4), "knee_l": Vector3.ZERO, "knee_r": Vector3.ZERO,
	"shoulder_l": Vector3(0, 0, -8), "shoulder_r": Vector3(0, 0, 8), "elbow_l": Vector3(8, 0, 0), "elbow_r": Vector3(8, 0, 0)}
const NECK := {"shoulder_r": Vector3(20, 0, 78), "elbow_r": Vector3(0, 0, 142)}
const MOVES := {
	&"shot_ready": [
		[0.0, {"shoulder_l": Vector3(120, 0, -10), "elbow_l": Vector3(20, 0, 0)}],
		[1.0, {"y": 0.72, "chest": Vector3(-62, 0, 0), "hip_r": Vector3(62, 0, 4), "knee_r": Vector3(-88, 0, 0), "hip_l": Vector3(-8, 0, -4), "knee_l": Vector3(-62, 0, 0),
			"shoulder_l": Vector3(75, 0, -8), "elbow_l": Vector3(15, 0, 0)}]],
	&"shot_glide": [
		[0.0, {"y": 0.7, "chest": Vector3(-66, 0, 0), "hip_r": Vector3(66, 0, 4), "knee_r": Vector3(-92, 0, 0), "hip_l": Vector3(20, 0, -4), "knee_l": Vector3(-80, 0, 0),
			"shoulder_l": Vector3(70, 0, -8)}],
		[0.5, {"y": 0.76, "chest": Vector3(-58, 0, 0), "hip_r": Vector3(25, 0, 4), "knee_r": Vector3(-30, 0, 0), "hip_l": Vector3(-62, 0, -6), "knee_l": Vector3(-8, 0, 0),
			"shoulder_l": Vector3(70, 0, -8)}],
		[1.0, {"y": 0.74, "chest": Vector3(-25, -25, 22), "hip_r": Vector3(48, 0, 22), "knee_r": Vector3(-78, 0, 0), "hip_l": Vector3(5, 0, -40), "knee_l": Vector3(-8, 0, 0),
			"shoulder_l": Vector3(40, 0, -70)}]],
	&"shot_put": [
		[0.0, {"y": 0.74, "chest": Vector3(-25, -25, 22), "hip_r": Vector3(48, 0, 22), "knee_r": Vector3(-78, 0, 0), "hip_l": Vector3(5, 0, -40), "knee_l": Vector3(-8, 0, 0),
			"shoulder_l": Vector3(40, 0, -70)}],
		[0.28, {"y": 0.88, "chest": Vector3(6, -18, 8), "hip_r": Vector3(-8, 0, 12), "knee_r": Vector3(-42, 0, 0), "hip_l": Vector3(20, 0, -18),
			"shoulder_l": Vector3(70, 0, -70), "elbow_l": Vector3(30, 0, 0)}],
		[0.5, {"y": 0.99, "chest": Vector3(-4, 18, 4), "hip_r": Vector3(-24, 0, 6), "knee_r": Vector3(-18, 0, 0), "hip_l": Vector3(14, 0, -8),
			"shoulder_l": Vector3(-20, 0, -40), "elbow_l": Vector3(80, 0, 0), "shoulder_r": Vector3(138, 0, 4), "elbow_r": Vector3(4, 0, 0)}],
		[0.72, {"y": 0.84, "chest": Vector3(-34, 40, 0), "hip_r": Vector3(38, 0, 4), "knee_r": Vector3(-48, 0, 0), "hip_l": Vector3(-34, 0, -6), "knee_l": Vector3(-20, 0, 0),
			"shoulder_l": Vector3(-50, 0, -30), "elbow_l": Vector3(60, 0, 0), "shoulder_r": Vector3(95, 0, -10), "elbow_r": Vector3(12, 0, 0)}],
		[1.0, {"y": 0.91, "chest": Vector3(-12, 10, 0), "hip_r": Vector3(16, 0, 4), "knee_r": Vector3(-24, 0, 0), "hip_l": Vector3(-8, 0, -6), "knee_l": Vector3(-14, 0, 0),
			"shoulder_l": Vector3(20, 0, -30), "elbow_l": Vector3(40, 0, 0), "shoulder_r": Vector3(40, 0, 20), "elbow_r": Vector3(40, 0, 0)}]],
	&"cheer": [
		[0.0, {}],
		[0.4, {"y": 0.97, "chest": Vector3(8, 0, 0), "shoulder_l": Vector3(165, 0, -22), "shoulder_r": Vector3(165, 0, 22), "elbow_l": Vector3(12, 0, 0), "elbow_r": Vector3(12, 0, 0)}],
		[1.0, {"y": 0.95, "chest": Vector3(6, 0, 0), "shoulder_l": Vector3(150, 0, -30), "shoulder_r": Vector3(150, 0, 30), "elbow_l": Vector3(40, 0, 0), "elbow_r": Vector3(40, 0, 0)}]],
	&"slump": [
		[0.0, {}],
		[1.0, {"y": 0.93, "chest": Vector3(-30, 0, 0), "hip_l": Vector3(12, 0, -5), "knee_l": Vector3(-18, 0, 0), "hip_r": Vector3(12, 0, 5), "knee_r": Vector3(-18, 0, 0),
			"shoulder_l": Vector3(35, 0, -8), "shoulder_r": Vector3(35, 0, 8), "elbow_l": Vector3(20, 0, 0), "elbow_r": Vector3(20, 0, 0)}]],
}


static func apply(figure: Athlete, move: StringName, progress: float, speed: float) -> void:
	if not MOVES.has(move) or figure.has_method("has_move") and figure.call("has_move", move):
		figure.pose(move, progress, speed)
		return
	var joints: Variant = figure.get("_joints")
	if joints == null or (joints as Dictionary).is_empty():
		figure.pose(&"stand", 0.0, 0.0)
		return
	var keys: Array = MOVES[move]
	var i := 0
	while i < keys.size() - 2 and progress > keys[i + 1][0]:
		i += 1
	var share := smoothstep(keys[i][0], keys[i + 1][0], progress)
	var base := REST.duplicate()
	if move in [&"shot_ready", &"shot_glide", &"shot_put"]:
		base.merge(NECK, true)
	for joint: String in base:
		var from: Variant = keys[i][1].get(joint, base[joint])
		var to: Variant = keys[i + 1][1].get(joint, base[joint])
		if joint == "y":
			figure._hips.position.y = lerpf(from, to, share)
		elif joint == "chest":
			figure._chest.rotation = (from as Vector3).lerp(to, share) * D
		else:
			joints[joint].rotation = (from as Vector3).lerp(to, share) * D


## The global place of the grip, after the last pose.
static func hand(figure: Athlete, side: StringName) -> Transform3D:
	if figure.has_method("hand"):
		return figure.call("hand", side)
	var joints: Dictionary = figure.get("_joints")
	return (joints["elbow_" + side] as Node3D).global_transform * Transform3D(Basis(), Vector3(0, -0.34, 0))
