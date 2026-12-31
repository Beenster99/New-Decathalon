extends RefCounted

const MOVES := [&"stand", &"marks", &"set", &"run", &"dip", &"hurdle", &"stumble", &"tired_run", &"stand_start", &"celebrate", &"spent", &"cheer",
	&"slump", &"lj_flight", &"lj_land", &"hj_flight", &"hj_land", &"pv_run", &"pv_plant", &"pv_swing", &"pv_clear", &"pv_land", &"shot_ready",
	&"shot_glide", &"shot_put", &"discus_ready", &"discus_spin", &"discus_throw", &"javelin_run", &"javelin_draw", &"javelin_throw"]


static func make(look := {}) -> Athlete:
	var out := Athlete.new()
	out.set_look(look)
	(Engine.get_main_loop() as SceneTree).root.add_child(out)
	return out


func test_every_move_shapes_a_body() -> String:
	var one := make()
	var wrong := ""
	for move: StringName in MOVES:
		if not Athlete.has_move(move):
			wrong = "%s is missing" % move
		for i in 9:
			one.pose(move, i / 8.0, 6.0)
			one.settle()
			one.pose(move, i / 8.0, 6.0)
			for joint: Vector3 in one.rig.places.values():
				if not joint.is_finite() or joint.distance_to(one.rig.hips_place) > 1.6:
					wrong = "%s breaks at %.2f" % [move, i / 8.0]
			var lowest := minf(one.rig.place("foot_l").y, one.rig.place("foot_r").y) - one.rig.ankle_height
			if lowest < -0.06:
				wrong = "%s puts a foot %.2f m under the ground at %.2f" % [move, -lowest, i / 8.0]
	if Athlete.has_move(&"no such move"):
		wrong = "an unknown move is said to exist"
	one.pose(&"no such move", 0.0, 0.0)
	one.free()
	return wrong


## A foot on the track must stay where it landed while the body passes over it.
func test_feet_do_not_slide() -> String:
	var worst := 0.0
	var where := ""
	for height: float in [1.76, 1.96]:
		var one := make({"height_m": height})
		var ball: float = one.rig.ankle_height + one.rig.ball_from_ankle.y
		for speed: float in [2.0, 4.0, 6.0, 8.0, 10.0, 11.5]:
			one.pose(&"run", 60.0, speed)
			one.settle()
			var held := [INF, INF]
			var down := RunCycle.gait(speed)[2]
			for i in 240:
				var at := 60.0 + i * 0.04
				one.pose(&"run", at, speed)
				for k in 2:
					var foot := one.rig.place(["toes_l", "toes_r"][k])
					var p := fposmod(one._phase + 0.5 * k, 1.0)
					if p > down * 0.04 and p < down * 0.96:
						var z := foot.z - at
						if held[k] == INF:
							held[k] = z
						var slip := maxf(absf(z - held[k]), absf(foot.y - ball))
						if slip > worst:
							worst = slip
							where = "%.2f m tall at %.0f m/s" % [height, speed]
					else:
						held[k] = INF
			if OS.has_environment("SLIDES"):
				print("%.2f %.1f worst so far %.3f" % [height, speed, worst])
		one.free()
	print("  feet slide at most %.1f cm (%s)" % [worst * 100.0, where])
	return "" if worst < 0.03 else "a foot slides %.0f cm: %s" % [worst * 100.0, where]


## Uneven taps make the speed jump. The body must not: no joint may change its speed by much in one step, and each landing is told once.
func test_run_is_smooth() -> String:
	var one := make()
	var landings := [0]
	var wrong := ""
	one.foot_down.connect(func(_side: int) -> void: landings[0] += 1)
	for rate: float in [4.0, 7.0, 11.0]:
		var drive := RunDrive.new()
		one.pose(&"set", 0.0, 0.0)
		one.settle()
		one.pose(&"set", 0.0, 0.0)
		landings[0] = 0
		var was := {}
		var pace := {}
		var worst := 0.0
		var tap := 0
		var next := 0.05
		for i in 720:
			var now := i / 120.0
			while now >= next:
				drive.step([&"l", &"r"][tap % 2], next)
				tap += 1
				next += (1.0 + 0.4 * sin(tap * 2.3)) / rate
			drive.advance(1.0 / 120.0, now)
			one.pose(&"run", drive.distance, drive.speed)
			one.settle()
			if now > 0.5:
				for joint: String in ["hips", "head", "hand_l", "foot_l"]:
					var at := one.rig.place(joint)
					if was.has(joint):
						var speed: Vector3 = (at - was[joint]) * 120.0
						if pace.has(joint):
							worst = maxf(worst, (speed - pace[joint]).length() * (0.2 if joint == "foot_l" else 1.0))
						pace[joint] = speed
					was[joint] = at
		var steps := drive.distance / RunCycle.stride(drive.speed) * 2.0
		if worst > 4.0:
			wrong = "at %.0f taps a second a joint jumps by %.1f m/s in one step" % [rate, worst]
		if landings[0] < steps * 0.9 or landings[0] > steps * 2.0:
			wrong = "%d landings told in %.0f m" % [landings[0], drive.distance]
	one.free()
	return wrong


## An event may put a runner somewhere a little different as the flight begins: the picture goes on smoothly, and soon gets there.
func test_a_take_off_does_not_jerk() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var one := make()
	var was := Vector3()
	var pace := Vector3()
	var worst := 0.0
	var late := 0.0
	for i in 120:
		await tree.physics_frame
		var t := i / 120.0
		var up := 0.0
		if i < 60:
			one.position = Vector3(0, 0, -9.0 * t)
			one.pose(&"run", 9.0 * t, 9.0)
		else:      # 12 cm higher and 5 cm on in one step, and rising
			up = t - 0.5
			one.position = Vector3(0, 0.12 + 3.0 * up - 4.9 * up * up, -9.0 * t - 0.05)
			one.pose(&"lj_flight", up, 0.0)
		var at := one.to_global(one.rig.place("hips"))
		if i > 40:
			var speed := (at - was) * 120.0
			if i > 41:
				worst = maxf(worst, (speed - pace).length())
			pace = speed
		was = at
		if i > 100:
			late = maxf(late, one._off.length())
	one.free()
	if worst > 3.0:
		return "the hips jump by %.1f m/s in one step" % worst
	return "" if late < 0.03 else "still %.0f cm from the path a third of a second later" % (late * 100.0)


func test_looks() -> String:
	var seen := {}
	for row: Dictionary in Rivals.all():
		var one := make(row)
		var height: float = one.rig.places.head.y
		var parts := one.figure.parts
		one.free()
		for other: Dictionary in seen.values():
			if other == parts:
				return "%s is drawn from the same parts as somebody else" % row.name
		seen[row.id] = parts
		for part: String in ["body", "head", "arm0", "arm1", "leg0", "leg1"]:
			if not parts.has(part):
				return "%s has no %s" % [row.name, part]
		if absf(height / row.height_m - 0.9) > 0.03:
			return "%s is drawn too tall or too short" % row.name
	var odd := make({"skin": Color.RED, "kit": "nonsense", "hair": "nonsense", "unknown": 3})
	odd.free()
	var chosen := make({"country": "KEN"})
	var kit: Vector4 = chosen.figure._colours[2]
	chosen.free()
	var wanted := Color(str(Flags.colours("KEN").kit))
	return "" if Vector3(kit.x, kit.y, kit.z).distance_to(Vector3(wanted.r, wanted.g, wanted.b)) < 0.01 else "a player who picks Kenya does not wear its colours"


## A replay keeps shapes and blends them; the same body must come back.
func test_shape_comes_back() -> String:
	var one := make()
	one.pose(&"hurdle", 0.4, 7.0)
	one.settle()
	one.pose(&"hurdle", 0.4, 7.0)
	var kept := one.shape()
	var was := one.rig.places.duplicate()
	one.pose(&"stand", 0.0, 0.0)
	one.show_shape(kept)
	var off := 0.0
	for joint: String in was:
		off = maxf(off, (was[joint] as Vector3).distance_to(one.rig.places[joint]))
	one.free()
	return "" if off < 0.005 else "a shape comes back %.3f m off" % off


func test_hands_hold() -> String:
	var one := make()
	one.pose(&"shot_ready", 0.0, 0.0)
	one.settle()
	one.pose(&"shot_ready", 0.0, 0.0)
	var neck := one.rig.place("head")
	var hand := one.hand_position(&"r")
	one.pose(&"shot_put", 0.5, 0.0)
	one.settle()
	one.pose(&"shot_put", 0.5, 0.0)
	var high := one.hand_position(&"r").y
	one.free()
	if neck.distance_to(hand) > 0.24:
		return "the shot is held %.2f m from the neck" % neck.distance_to(hand)
	return "" if high > 1.95 and high < 2.5 else "the shot leaves the hand at %.2f m" % high


func test_speed() -> String:
	var one := make()
	var from := Time.get_ticks_usec()
	for i in 500:
		one.pose(&"run", i * 0.09, 10.0)
	var each := (Time.get_ticks_usec() - from) / 500.0
	one.free()
	print("  a pose takes %.0f microseconds" % each)
	return "" if each < 1500.0 else "a pose takes %.0f microseconds" % each


func test_nations() -> String:
	var codes := Flags.codes()
	if codes.size() < 200:
		return "only %d nations" % codes.size()
	var seen := {}
	for code: String in codes:
		if Flags.of(code) == null or Flags.of(code).get_height() != 144:
			return "%s has no proper flag" % code
		if Flags.name_of(code).length() < 3 or seen.has(Flags.name_of(code)):
			return "%s has no name of its own" % code
		seen[Flags.name_of(code)] = true
		if Flags.colours(code).size() != 4:
			return "%s has no colours" % code
	if Flags.of("XXX") != null or Flags.name_of("XXX") != "XXX" or not Flags.colours("XXX").is_empty():
		return "an unknown code is said to be a nation"
	for row: Dictionary in Rivals.all():
		if row.figure != "m":
			return "%s is no man, and this is a men's competition" % row.name
		if row.country not in codes:
			return "%s competes for %s, which is no nation" % [row.name, row.country]
	return ""
