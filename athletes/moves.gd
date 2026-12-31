class_name AthleteMoves
extends RefCounted
## Every move that is not running, as a few key shapes each. A key is [when, {angle: value}]; angles are named in rig.gd.
## Later keys keep what the key before them said. "l" and "r" are the athlete's own left and right.

const STEPS := 48
const CLIPS := {
	&"stand": [[0.0, {"l_out": 3, "r_out": 3, "ground": 1, "l_palm": 10, "r_palm": 10, "l_elbow": 22, "r_elbow": 18, "l_arm": -4, "r_arm": -2, "l_wide": 10, "r_wide": 10, "l_hip": 3, "l_knee": 4, "r_hip": -2}]],

	# ---- races
	&"marks": [[0.0, {"y": 0.52, "z": 0.1, "pitch": -52, "back": -34, "head": -6, "l_hip": 136, "l_knee": 126, "l_foot": 12, "r_hip": 58, "r_knee": 98,
		"r_foot": 18, "r_toes": 45, "l_arm": 72, "r_arm": 72, "l_elbow": 28, "r_elbow": 28, "l_wide": 10, "r_wide": 10, "l_grip": 0.1, "r_grip": 0.1, "l_wrist": 0}]],
	&"set": [[0.0, {"y": 0.81, "z": 0.2, "pitch": -76, "back": -40, "head": 16, "l_hip": 116, "l_knee": 86, "l_foot": 4, "r_hip": 66, "r_knee": 56,
		"r_foot": -6, "r_toes": 45, "l_toes": 20, "l_arm": 104, "r_arm": 104, "l_elbow": 2, "r_elbow": 2, "l_wide": 8, "r_wide": 8, "l_grip": 0.1, "r_grip": 0.1, "effort": 0.2}]],
	&"stand_start": [[0.0, {"ground": 1, "pitch": -24, "back": -14, "head": 26, "l_hip": 58, "l_knee": 40, "l_foot": 6, "r_hip": 4, "r_knee": 34, "r_foot": -6, "r_toes": 24,
		"l_arm": -34, "l_elbow": 62, "r_arm": 42, "r_elbow": 82, "l_wide": 12, "r_wide": 8}]],
	&"hurdle": [
		[0.0, {"y": 1.03, "pitch": -14, "back": -8, "head": 14, "l_hip": 92, "l_knee": 88, "l_foot": 6, "r_hip": -18, "r_knee": 8, "r_foot": -38, "r_toes": 20,
			"r_arm": 72, "r_elbow": 40, "l_arm": -30, "l_elbow": 80, "r_wide": 4, "l_wide": 18, "effort": 0.6}],
		[0.28, {"y": 1.0, "pitch": -26, "back": -20, "head": 28, "l_hip": 108, "l_knee": 22, "l_foot": 12, "r_hip": 14, "r_out": 38, "r_turn": -20, "r_knee": 74, "r_foot": 4, "r_toes": 0,
			"r_arm": 92, "r_elbow": 12, "l_arm": -36, "l_elbow": 88}],
		[0.55, {"pitch": -26, "back": -18, "l_hip": 84, "l_knee": 8, "l_foot": 0, "r_hip": 62, "r_out": 72, "r_turn": -30, "r_knee": 112, "r_foot": 16,
			"r_arm": 58, "r_wide": 22, "r_elbow": 30, "l_arm": 0, "l_elbow": 90}],
		[0.8, {"y": 0.99, "pitch": -18, "back": -10, "head": 18, "l_hip": 38, "l_knee": 4, "l_foot": -24, "r_hip": 96, "r_out": 36, "r_turn": 0, "r_knee": 108, "r_foot": 4,
			"r_arm": -20, "r_wide": 26, "r_elbow": 78, "l_arm": 38, "l_elbow": 92}],
		[1.0, {"y": 0.975, "pitch": -10, "back": -6, "head": 8, "l_hip": 14, "l_knee": 4, "l_foot": -14, "r_hip": 88, "r_out": 4, "r_knee": 96,
			"r_arm": -44, "r_wide": 16, "r_elbow": 86, "l_arm": 48, "l_elbow": 104, "l_wide": 10}]],
	&"celebrate": [
		[0.0, {"ground": 1, "l_arm": 20, "r_arm": 20, "l_elbow": 60, "r_elbow": 60, "l_out": 3, "r_out": 3}],
		[0.16, {"pitch": -4, "back": -10, "l_hip": 34, "r_hip": 30, "l_knee": 48, "r_knee": 44, "l_foot": 18, "r_foot": 18, "r_arm": 60, "r_elbow": 120, "l_arm": 10, "l_elbow": 80, "r_grip": 1, "l_grip": 1, "joy": 0.6}],
		[0.3, {"pitch": 2, "back": 12, "head": 8, "l_hip": 2, "r_hip": -4, "l_knee": 6, "r_knee": 8, "l_foot": -8, "r_foot": -8, "r_arm": 172, "r_elbow": 14, "r_wide": 14, "l_arm": 150, "l_elbow": 40, "l_wide": 24, "joy": 1.0}],
		[0.5, {"back": 8, "l_hip": 2, "r_hip": 2, "l_knee": 4, "r_knee": 4, "l_foot": 2, "r_foot": 2, "l_arm": 158, "l_elbow": 10, "l_wide": 28, "r_arm": 158, "r_wide": 28}],
		[0.7, {"back": 10, "head": 16, "l_arm": 150, "r_arm": 150, "l_elbow": 24, "r_elbow": 24, "l_wide": 34, "r_wide": 34, "look": 12}],
		[0.85, {"look": -14, "l_elbow": 12, "r_elbow": 12}],
		[1.0, {"look": 0, "l_elbow": 20, "r_elbow": 20}]],
	&"spent": [
		[0.0, {"ground": 1, "l_out": 4, "r_out": 4, "effort": 0.8}],
		[1.0, {"pitch": -38, "back": -34, "head": 22, "l_hip": 62, "r_hip": 62, "l_knee": 36, "r_knee": 36, "l_foot": 12, "r_foot": 12, "l_out": 8, "r_out": 8,
			"l_arm": 58, "r_arm": 58, "l_elbow": 14, "r_elbow": 14, "l_wide": 12, "r_wide": 12, "l_grip": 0.5, "r_grip": 0.5, "effort": 0.7}]],
	&"cheer": [
		[0.0, {"ground": 1, "l_out": 2, "r_out": 2}],
		[0.22, {"pitch": -8, "back": -16, "l_hip": 46, "r_hip": 46, "l_knee": 62, "r_knee": 62, "l_foot": 24, "r_foot": 24, "l_arm": -30, "r_arm": -30, "l_elbow": 70, "r_elbow": 70, "l_grip": 1, "r_grip": 1, "joy": 0.5}],
		[0.5, {"pitch": 2, "back": 14, "head": 10, "l_hip": -4, "r_hip": -4, "l_knee": 4, "r_knee": 4, "l_foot": -22, "r_foot": -22, "l_toes": 22, "r_toes": 22, "l_arm": 165, "r_arm": 165, "l_elbow": 14, "r_elbow": 14, "l_wide": 22, "r_wide": 22, "joy": 1.0}],
		[0.7, {"l_foot": 0, "r_foot": 0, "l_toes": 0, "r_toes": 0, "l_hip": 0, "r_hip": 0}],
		[1.0, {"back": 6, "l_elbow": 40, "r_elbow": 40, "l_wide": 30, "r_wide": 30}]],
	&"slump": [
		[0.0, {"ground": 1, "l_out": 2, "r_out": 2}],
		[0.45, {"head": 18, "back": 6, "l_arm": 120, "r_arm": 120, "l_elbow": 138, "r_elbow": 138, "l_wide": 46, "r_wide": 46, "l_roll": 60, "r_roll": 60, "effort": 0.5}],
		[1.0, {"pitch": -6, "back": -22, "head": -26, "l_arm": -12, "r_arm": -12, "l_elbow": 72, "r_elbow": 72, "l_wide": 44, "r_wide": 44, "l_roll": -48, "r_roll": -48, "l_hip": 8, "r_hip": 2, "l_knee": 4, "r_knee": 0, "effort": 0.2}]],

	# ---- jumps. The event moves and turns the whole figure about the hips.
	&"lj_flight": [
		[0.0, {"pitch": 2, "back": 2, "head": 6, "l_hip": -26, "l_knee": 8, "l_foot": -40, "l_toes": 20, "r_hip": 82, "r_knee": 92, "l_arm": 74, "l_elbow": 78, "r_arm": -36, "r_elbow": 70, "r_wide": 22, "effort": 0.6}],
		[0.28, {"back": 12, "head": 12, "l_hip": -20, "l_knee": 42, "l_foot": -30, "r_hip": 22, "r_knee": 48, "r_foot": -20, "l_arm": 128, "l_elbow": 40, "r_arm": 60, "r_wide": 60, "r_elbow": 30}],
		[0.5, {"back": 26, "head": 10, "l_hip": -16, "l_knee": 74, "r_hip": -12, "r_knee": 70, "r_foot": -30, "l_arm": 168, "r_arm": 168, "l_wide": 18, "r_wide": 18, "l_elbow": 16, "r_elbow": 16}],
		[0.75, {"back": -18, "head": 4, "l_hip": 72, "l_knee": 78, "r_hip": 72, "r_knee": 78, "l_foot": 6, "r_foot": 6, "l_arm": 128, "r_arm": 128}],
		[1.0, {"pitch": 8, "back": -44, "head": 8, "l_hip": 98, "l_knee": 14, "r_hip": 98, "r_knee": 14, "l_foot": 12, "r_foot": 12, "l_toes": 0, "l_arm": 62, "r_arm": 62, "l_elbow": 6, "r_elbow": 6, "l_wide": 14, "r_wide": 14, "effort": 0.9}]],
	&"lj_land": [
		[0.0, {"ground": 1, "pitch": 8, "back": -44, "head": 8, "l_hip": 98, "l_knee": 14, "r_hip": 98, "r_knee": 14, "l_foot": 12, "r_foot": 12, "l_arm": 62, "r_arm": 62, "l_elbow": 6, "r_elbow": 6, "l_wide": 14, "r_wide": 14, "effort": 0.9}],
		[0.3, {"pitch": -14, "back": -44, "l_hip": 122, "l_knee": 104, "r_hip": 122, "r_knee": 104, "l_foot": 12, "r_foot": 12, "l_out": 8, "r_out": 8, "l_arm": 74, "r_arm": 74, "l_elbow": 24, "r_elbow": 24}],
		[0.5, {"pitch": -34, "back": -34, "l_hip": 130, "l_knee": 128, "r_hip": 130, "r_knee": 128, "l_foot": 30, "r_foot": 30, "l_arm": 70, "r_arm": 70}],
		[0.78, {"pitch": -28, "back": -20, "l_hip": 70, "l_knee": 66, "r_hip": 70, "r_knee": 66, "l_foot": 22, "r_foot": 22, "l_arm": 24, "r_arm": 24, "effort": 0.3}],
		[1.0, {"pitch": 0, "back": 0, "head": 0, "l_hip": 0, "l_knee": 0, "r_hip": 0, "r_knee": 0, "l_foot": 0, "r_foot": 0, "l_out": 2, "r_out": 2, "l_arm": 0, "r_arm": 0, "l_wide": 8, "r_wide": 8, "l_elbow": 14, "r_elbow": 14, "effort": 0}]],
	&"hj_flight": [
		[0.0, {"pitch": 4, "back": 4, "l_hip": -10, "l_knee": 4, "l_foot": -40, "l_toes": 20, "r_hip": 84, "r_knee": 102, "l_arm": 140, "r_arm": 150, "l_elbow": 50, "r_elbow": 40, "l_wide": 14, "r_wide": 14, "effort": 0.6}],
		[0.25, {"back": 22, "head": 18, "l_hip": -14, "l_knee": 40, "r_hip": 24, "r_knee": 88, "l_arm": 70, "r_arm": 150, "l_elbow": 30, "r_elbow": 20, "l_foot": -30, "r_foot": -20}],
		[0.5, {"back": 48, "head": 34, "l_hip": -26, "l_knee": 86, "r_hip": -26, "r_knee": 86, "l_out": 12, "r_out": 12, "l_arm": -14, "r_arm": -10, "l_wide": 24, "r_wide": 26, "l_elbow": 12, "r_elbow": 12, "effort": 0.8}],
		[0.75, {"back": 4, "head": -16, "l_hip": 44, "l_knee": 50, "r_hip": 44, "r_knee": 50, "l_out": 6, "r_out": 6, "l_arm": 30, "r_arm": 30, "l_wide": 40, "r_wide": 40}],
		[1.0, {"back": -26, "head": -30, "l_hip": 92, "l_knee": 12, "r_hip": 92, "r_knee": 12, "l_foot": 0, "r_foot": 0, "l_toes": 0, "l_arm": 30, "r_arm": 30, "l_wide": 58, "r_wide": 58}]],
	&"hj_land": [
		[0.0, {"back": -26, "head": -30, "l_hip": 92, "l_knee": 12, "r_hip": 92, "r_knee": 12, "l_arm": 30, "r_arm": 30, "l_wide": 58, "r_wide": 58, "l_out": 6, "r_out": 6}],
		[0.4, {"back": -34, "l_hip": 118, "l_knee": 60, "r_hip": 112, "r_knee": 70, "l_wide": 70, "r_wide": 70}],
		[1.0, {"back": 0, "head": -8, "l_hip": 6, "l_knee": 10, "r_hip": 34, "r_knee": 62, "l_out": 12, "r_out": 8, "l_foot": -24, "r_foot": -10, "l_arm": 4, "r_arm": 8, "l_wide": 58, "r_wide": 52, "l_elbow": 20, "r_elbow": 26, "joy": 0.3}]],
	&"pv_plant": [
		[0.0, {"y": 0.96, "pitch": -6, "back": -2, "l_hip": -6, "l_knee": 18, "r_hip": 40, "r_knee": 80, "l_foot": -10, "r_arm": -36, "r_elbow": 86, "r_wide": 16, "l_arm": 46, "l_elbow": 10, "l_wide": -8, "l_roll": 21, "l_grip": 1, "r_grip": 1, "effort": 0.5}],
		[0.45, {"pitch": -2, "l_hip": -8, "l_knee": 12, "l_foot": -18, "r_hip": 56, "r_knee": 88, "r_foot": -6, "r_arm": 62, "r_elbow": 132, "r_wide": 24, "l_arm": 97, "l_elbow": 6, "l_wide": -21, "l_roll": -10}],
		[0.72, {"r_arm": 126, "r_elbow": 84, "r_wide": 6, "l_arm": 110, "l_elbow": 22, "l_wide": -22, "l_roll": -12}],
		[1.0, {"y": 1.03, "pitch": 4, "back": 8, "head": 14, "l_hip": -20, "l_knee": 4, "l_foot": -40, "l_toes": 22, "r_hip": 74, "r_knee": 86, "r_foot": 0, "r_arm": 161, "r_elbow": 31, "r_wide": -11, "l_arm": 84, "l_elbow": 91, "l_wide": -7, "l_roll": -35, "effort": 0.9}]],
	&"pv_swing": [
		[0.0, {"pitch": 4, "back": 20, "head": 8, "l_hip": -34, "l_knee": 10, "l_foot": -36, "r_hip": 50, "r_knee": 70, "r_foot": -14, "r_arm": 177, "r_elbow": 2, "r_wide": -9, "r_roll": 13, "l_arm": 91, "l_elbow": 101, "l_wide": -6, "l_roll": -39, "l_grip": 1, "r_grip": 1, "effort": 0.9}],
		[0.25, {"back": -10, "head": 0, "l_hip": 54, "l_knee": 6, "r_hip": 74, "r_knee": 74, "r_arm": 152, "l_arm": 104, "l_elbow": 64, "l_roll": -20}],
		[0.5, {"back": -46, "head": -6, "l_hip": 128, "l_knee": 52, "r_hip": 128, "r_knee": 70, "r_arm": 96, "l_arm": 62, "l_elbow": 40, "l_roll": 0, "r_roll": 0, "r_wide": 4, "r_elbow": 4}],
		[0.75, {"back": -20, "l_hip": 88, "l_knee": 14, "r_hip": 88, "r_knee": 18, "r_arm": 44, "l_arm": 24, "r_elbow": 26, "l_elbow": 70, "l_grip": 0.9, "l_foot": -30, "r_foot": -30}],
		[1.0, {"back": 6, "l_hip": 0, "l_knee": 2, "r_hip": 0, "r_knee": 2, "l_foot": -40, "r_foot": -40, "r_arm": 14, "l_arm": 20, "r_elbow": 20, "l_elbow": 100, "l_wide": 30, "l_grip": 0.2, "r_wide": 8}]],
	&"pv_clear": [
		[0.0, {"back": -4, "l_hip": 14, "r_hip": 14, "l_knee": 4, "r_knee": 4, "l_foot": -36, "r_foot": -36, "r_arm": 16, "r_elbow": 14, "l_arm": 30, "l_elbow": 90, "effort": 0.8, "r_grip": 1, "l_grip": 0.4}],
		[0.4, {"back": -38, "head": 8, "l_hip": 92, "r_hip": 92, "l_knee": 6, "r_knee": 6, "r_arm": 60, "l_arm": 66, "r_elbow": 20, "l_elbow": 40, "r_grip": 0.2, "l_grip": 0.2}],
		[0.75, {"back": 14, "head": 24, "l_hip": 34, "r_hip": 34, "l_knee": 22, "r_knee": 22, "r_arm": 150, "l_arm": 150, "r_wide": 26, "l_wide": 26, "r_elbow": 40, "l_elbow": 40}],
		[1.0, {"back": 10, "head": 10, "l_hip": 40, "r_hip": 34, "l_knee": 40, "r_knee": 34, "r_arm": 170, "l_arm": 165, "r_wide": 40, "l_wide": 40, "r_elbow": 16, "l_elbow": 16, "joy": 0.6}]],
	&"pv_land": [
		[0.0, {"back": -30, "head": -28, "l_hip": 84, "l_knee": 34, "r_hip": 84, "r_knee": 34, "l_arm": 60, "r_arm": 60, "l_wide": 60, "r_wide": 60}],
		[0.4, {"back": -34, "l_hip": 112, "l_knee": 70, "r_hip": 108, "r_knee": 78, "l_arm": 20, "r_arm": 20, "l_wide": 76, "r_wide": 76}],
		[1.0, {"back": 0, "head": -8, "l_hip": 30, "l_knee": 58, "r_hip": 6, "r_knee": 10, "l_out": 8, "r_out": 12, "l_foot": -10, "r_foot": -24, "l_arm": 8, "r_arm": 4, "l_wide": 56, "r_wide": 60, "l_elbow": 24, "r_elbow": 18, "joy": 0.4}]],

	# ---- throws, right-handed. The event turns the whole figure.
	&"shot_ready": [
		[0.0, {"ground": 1, "l_out": 3, "r_out": 3, "r_arm": 42, "r_wide": 82, "r_roll": 26, "r_elbow": 154, "r_wrist": 0, "r_palm": -30, "r_grip": 0.55, "l_arm": 118, "l_elbow": 24, "l_wide": 6, "head": 4, "tilt": 6}],
		[1.0, {"pitch": -46, "back": -32, "head": 26, "r_hip": 92, "r_knee": 88, "r_foot": 28, "l_hip": 26, "l_knee": 62, "l_foot": -24, "l_toes": 20, "l_arm": 62, "l_elbow": 20}]],
	&"shot_glide": [
		[0.0, {"ground": 1, "pitch": -46, "back": -32, "head": 26, "tilt": 6, "r_hip": 92, "r_knee": 88, "r_foot": 28, "l_hip": 26, "l_knee": 62, "l_foot": -24, "l_toes": 20, "l_out": 3, "r_out": 3, "r_arm": 42, "r_wide": 82, "r_roll": 26, "r_elbow": 154, "r_palm": -30, "r_grip": 0.55, "l_arm": 62, "l_elbow": 20, "l_wide": 6, "effort": 0.4}],
		[0.45, {"pitch": -50, "back": -26, "r_hip": 58, "r_knee": 40, "r_foot": 14, "l_hip": -22, "l_knee": 10, "l_foot": 0, "l_toes": 0, "l_out": 10, "l_arm": 72, "l_wide": -8}],
		[1.0, {"pitch": -24, "back": -20, "twist": -34, "head": 14, "look": -10, "r_hip": 56, "r_knee": 72, "r_foot": 24, "r_out": 4, "l_hip": -14, "l_knee": 14, "l_foot": -8, "l_out": 16, "l_arm": 60, "l_wide": 10}]],
	&"shot_put": [
		[0.0, {"ground": 1, "pitch": -24, "back": -20, "twist": -34, "head": 14, "look": -10, "tilt": 6, "r_hip": 56, "r_knee": 72, "r_foot": 24, "r_out": 4, "l_hip": -14, "l_knee": 14, "l_foot": -8, "l_out": 16, "r_arm": 42, "r_wide": 82, "r_roll": 26, "r_elbow": 154, "r_palm": -30, "r_grip": 0.55, "l_arm": 60, "l_wide": 10, "l_elbow": 20, "effort": 0.6}],
		[0.28, {"pitch": -6, "back": 6, "twist": -8, "r_hip": 26, "r_knee": 40, "r_foot": -8, "l_hip": 14, "l_knee": 16, "l_foot": 4, "l_arm": 80, "l_wide": 60, "r_arm": 62, "r_wide": 70, "r_elbow": 140, "look": 6}],
		[0.5, {"pitch": -4, "back": 10, "twist": 30, "side": 8, "head": 14, "look": 0, "tilt": 0, "r_hip": -12, "r_knee": 6, "r_foot": -36, "r_toes": 24, "l_hip": 10, "l_knee": 2, "l_foot": -18, "l_toes": 14, "l_out": 10, "r_arm": 132, "r_wide": 14, "r_roll": 10, "r_elbow": 2, "r_palm": -40, "r_wrist": 0, "r_grip": 0.1, "l_arm": 6, "l_wide": 34, "l_elbow": 96, "effort": 1.0}],
		[0.68, {"pitch": -22, "back": -12, "twist": 42, "side": 0, "r_hip": 40, "r_knee": 36, "r_foot": 8, "r_toes": 0, "l_hip": -8, "l_knee": 30, "l_foot": -20, "r_arm": 104, "r_wide": -4, "r_elbow": 18, "l_arm": -30, "l_wide": 50, "l_elbow": 50}],
		[0.84, {"pitch": -34, "back": -14, "twist": 24, "head": 24, "r_hip": 56, "r_knee": 44, "r_foot": 14, "l_hip": -30, "l_knee": 22, "r_arm": 60, "r_wide": 20, "l_arm": -10, "l_wide": 60, "effort": 0.5}],
		[1.0, {"pitch": -14, "back": -6, "twist": 6, "head": 12, "r_hip": 26, "r_knee": 24, "r_foot": 12, "l_hip": -4, "l_knee": 20, "l_foot": -6, "l_toes": 0, "l_out": 4, "r_arm": 24, "r_elbow": 26, "r_palm": 0, "l_arm": 10, "l_wide": 26, "effort": 0.1}]],
	&"discus_throw": [
		[0.0, {"ground": 1, "pitch": -10, "back": -8, "twist": -58, "head": 6, "look": -14, "r_hip": 46, "r_knee": 58, "r_foot": 14, "r_out": 6, "l_hip": -8, "l_knee": 14, "l_out": 18, "r_arm": -26, "r_wide": 58, "r_elbow": 4, "r_palm": 70, "r_grip": 0.45, "l_arm": 70, "l_wide": 10, "l_elbow": 40, "effort": 0.7}],
		[0.3, {"pitch": -4, "back": 6, "twist": -34, "look": 10, "r_hip": 20, "r_knee": 40, "r_foot": -10, "l_hip": 10, "l_knee": 14, "l_arm": 60, "l_wide": 60, "r_wide": 78, "r_arm": -30}],
		[0.5, {"pitch": -2, "back": 10, "twist": 26, "side": 8, "head": 10, "look": 0, "r_hip": -8, "r_knee": 8, "r_foot": -34, "r_toes": 22, "l_hip": 8, "l_knee": 2, "l_foot": -12, "l_toes": 10, "r_arm": 28, "r_wide": 86, "r_palm": 60, "r_grip": 0.2, "l_arm": 0, "l_wide": 36, "l_elbow": 90, "effort": 1.0}],
		[0.72, {"pitch": -12, "back": -8, "twist": 62, "side": 0, "r_hip": 34, "r_knee": 34, "r_foot": 6, "r_toes": 0, "l_hip": -14, "l_knee": 26, "l_foot": -16, "r_arm": 100, "r_wide": 20, "r_elbow": 30, "l_arm": -30, "l_wide": 50}],
		[1.0, {"pitch": -10, "back": -4, "twist": 10, "head": 10, "r_hip": 20, "r_knee": 20, "r_foot": 10, "l_hip": 0, "l_knee": 16, "l_foot": 0, "l_toes": 0, "l_out": 6, "r_arm": 20, "r_palm": 0, "l_arm": 10, "l_wide": 24, "l_elbow": 40, "effort": 0.1}]],
	&"javelin_throw": [
		[0.0, {"ground": 1, "yaw": -28, "pitch": 14, "back": 6, "twist": -50, "look": 62, "head": -8, "r_hip": 18, "r_knee": 50, "r_foot": 12, "r_turn": 20, "l_hip": 48, "l_knee": 6, "l_foot": 6, "r_arm": 0, "r_wide": 104, "r_elbow": 6, "r_palm": 100, "r_grip": 0.9, "l_arm": 80, "l_wide": -6, "l_elbow": 50, "effort": 0.7}],
		[0.25, {"yaw": -8, "pitch": 12, "back": 18, "twist": -30, "look": 34, "r_hip": -6, "r_knee": 44, "r_foot": -20, "r_toes": 20, "l_hip": 38, "l_knee": 2, "l_foot": -8, "r_arm": 20, "r_wide": 96, "r_roll": 60, "r_elbow": 50, "l_arm": 60, "l_wide": 50}],
		[0.4, {"yaw": 0, "pitch": 6, "back": 22, "twist": 4, "look": 0, "r_hip": -20, "r_knee": 40, "r_arm": 80, "r_wide": 62, "r_roll": 74, "r_elbow": 86, "l_arm": 10, "l_wide": 44, "l_elbow": 90}],
		[0.5, {"pitch": -2, "back": 6, "twist": 24, "side": 12, "r_hip": -22, "r_knee": 34, "l_hip": 22, "l_knee": 2, "r_arm": 152, "r_wide": 12, "r_roll": 30, "r_elbow": 14, "r_palm": 60, "r_grip": 0.3, "effort": 1.0}],
		[0.66, {"pitch": -24, "back": -26, "twist": 44, "side": 0, "head": 24, "r_hip": 30, "r_knee": 60, "r_foot": 0, "r_toes": 0, "r_turn": 0, "l_hip": 24, "l_knee": 8, "r_arm": 70, "r_wide": -6, "r_roll": 0, "r_elbow": 26, "l_arm": -30, "l_wide": 40}],
		[0.84, {"pitch": -30, "back": -18, "twist": 24, "head": 26, "r_hip": 68, "r_knee": 40, "r_foot": 8, "l_hip": -16, "l_knee": 30, "l_foot": -10, "r_arm": 30, "r_wide": 14, "l_arm": 0, "l_wide": 50, "effort": 0.5}],
		[1.0, {"pitch": -12, "back": -6, "twist": 0, "head": 12, "r_hip": 34, "r_knee": 28, "r_foot": 6, "l_hip": -8, "l_knee": 16, "l_foot": -8, "r_arm": 14, "r_elbow": 40, "r_palm": 0, "l_arm": 10, "l_wide": 24, "l_elbow": 50, "effort": 0.2}]],
}

## Moves shaped over the running legs, and those that go round and round: see special().
const SPECIAL := [&"run", &"tired_run", &"dip", &"stumble", &"pv_run", &"javelin_run", &"javelin_draw", &"discus_ready", &"discus_spin"]
## Moves whose progress is seconds, and how long they take to play.
const SECONDS := {&"celebrate": 3.2, &"spent": 1.3}

static var _tables := {}


static func has(move: StringName) -> bool:
	return CLIPS.has(move) or move in SPECIAL


static func sample(move: StringName, progress: float, into: PackedFloat32Array) -> void:
	if SECONDS.has(move):
		var t: float = progress / SECONDS[move]
		_read(move, t, into)
		if t > 1.0:      # still alive after the move is over: arms pump, or the chest heaves
			var beat := sin((progress - SECONDS[move]) * (4.4 if move == &"celebrate" else 5.0)) * minf(t - 1.0, 1.0)
			into[AthleteRig.BACK] += beat * 3.0
			into[AthleteRig.L_ELBOW] += beat * (14.0 if move == &"celebrate" else 3.0)
			into[AthleteRig.R_ELBOW] += beat * (14.0 if move == &"celebrate" else 3.0)
			into[AthleteRig.HEAD] -= beat * 2.0
	else:
		_read(move, progress, into)


## Going round: the wind-up swings and turns of the discus. The event turns the figure; feet step under it.
static func whirl(move: StringName, progress: float, a: PackedFloat32Array) -> void:
	a.fill(0.0)
	a[AthleteRig.GROUND] = 1.0
	a[AthleteRig.HIP_Y] = 1.0
	a[AthleteRig.R_GRIP] = 0.45
	a[AthleteRig.L_GRIP] = 0.3
	a[AthleteRig.R_ELBOW] = 4.0
	a[AthleteRig.R_PALM] = 70.0
	if move == &"discus_ready":
		var s := -cos(TAU * progress)            # -1 in front to the left, 1 wound right back
		a[AthleteRig.TWIST] = -14.0 - 44.0 * s
		a[AthleteRig.YAW] = -12.0 * s
		a[AthleteRig.LOOK] = 20.0 * s
		a[AthleteRig.BACK] = -6.0
		a[AthleteRig.PITCH] = -6.0
		a[AthleteRig.R_ARM] = 12.0 - 40.0 * s
		a[AthleteRig.R_WIDE] = 44.0 + 14.0 * s
		a[AthleteRig.L_ARM] = 40.0 + 24.0 * s
		a[AthleteRig.L_WIDE] = 34.0 - 30.0 * s
		a[AthleteRig.L_ELBOW] = 40.0 + 20.0 * s
		for i: int in [AthleteRig.L_HIP, AthleteRig.R_HIP]:
			var bend := 26.0 + 8.0 * s * (1.0 if i == AthleteRig.R_HIP else -1.0)
			a[i] = bend + 6.0
			a[i + 1] = 15.0
			a[i + 3] = bend * 1.7
			a[i + 4] = bend * 0.7
	else:
		# One turn: off the right foot, round on the left, a low hop, down on the right, then the left reaches out.
		var u := fposmod(progress, 1.0)
		var lift_r := _hump(u, 0.12, 0.62)
		var lift_l := _hump(u, 0.45, 0.95)
		a[AthleteRig.TWIST] = -46.0
		a[AthleteRig.LOOK] = 24.0
		a[AthleteRig.BACK] = -8.0
		a[AthleteRig.PITCH] = -8.0
		a[AthleteRig.R_ARM] = -28.0
		a[AthleteRig.R_WIDE] = 58.0
		a[AthleteRig.L_ARM] = 62.0
		a[AthleteRig.L_WIDE] = 36.0
		a[AthleteRig.L_ELBOW] = 30.0
		a[AthleteRig.EFFORT] = 0.5
		var parts := [[AthleteRig.L_HIP, lift_l], [AthleteRig.R_HIP, lift_r]]
		for part: Array in parts:
			var i: int = part[0]
			var up: float = part[1]
			a[i] = 34.0 + 34.0 * up
			a[i + 1] = 12.0 + 10.0 * up
			a[i + 3] = 46.0 + 30.0 * up
			a[i + 4] = 12.0 - 22.0 * up


static func _hump(u: float, from: float, to: float) -> float:
	return pow(sin(PI * clampf((u - from) / (to - from), 0.0, 1.0)), 2.0)


static func _read(move: StringName, progress: float, into: PackedFloat32Array) -> void:
	if not _tables.has(move):
		_tables[move] = _bake(CLIPS[move])
	var table: PackedFloat32Array = _tables[move]
	var at := clampf(progress, 0.0, 1.0) * STEPS
	var one := mini(int(at), STEPS - 1)
	var t := at - one
	var a := one * AthleteRig.COUNT
	var b := a + AthleteRig.COUNT
	for i in AthleteRig.COUNT:
		into[i] = table[a + i] + (table[b + i] - table[a + i]) * t


static func _bake(keys: Array) -> PackedFloat32Array:
	var full := []
	var when := PackedFloat32Array()
	var held := AthleteRig.empty()
	for key: Array in keys:
		held = held.duplicate()
		for angle: String in key[1]:
			held[AthleteRig.NAMES[angle]] = key[1][angle]
		full.append(held)
		when.append(key[0])
	var out := PackedFloat32Array()
	for s in STEPS + 1:
		var t := float(s) / STEPS
		var k := 0
		while k < when.size() - 2 and t > when[k + 1]:
			k += 1
		var next := mini(k + 1, when.size() - 1)
		var gap := maxf(when[next] - when[k], 1e-4)
		var u := clampf((t - when[k]) / gap, 0.0, 1.0)
		for i in AthleteRig.COUNT:
			var p0: float = full[k][i]
			var p1: float = full[next][i]
			out.append(RunCycle._hermite(p0, _slope(full, when, k, i) * gap, p1, _slope(full, when, next, i) * gap, u) if next != k else p0)
	return out


## A slope that never makes a curve overshoot its keys.
static func _slope(full: Array, when: PackedFloat32Array, k: int, i: int) -> float:
	if k == 0 or k == when.size() - 1:
		return 0.0
	var before: float = (full[k][i] - full[k - 1][i]) / maxf(when[k] - when[k - 1], 1e-4)
	var after: float = (full[k + 1][i] - full[k][i]) / maxf(when[k + 1] - when[k], 1e-4)
	return 0.0 if before * after <= 0.0 else 2.0 * before * after / (before + after)
