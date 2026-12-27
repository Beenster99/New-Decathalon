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
			for q in one.rig.rotations:
				if not q.is_finite() or absf(q.length() - 1.0) > 0.01:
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
	for model: String in ["player_m", "player_f"]:
		var one := make({"model": model})
		var ball: float = one.rig._rest.toes_l.y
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
							where = "%s at %.0f m/s" % [model, speed]
					else:
						held[k] = INF
			if OS.has_environment("SLIDES"):
				print("%s %.1f worst so far %.3f" % [model, speed, worst])
		one.free()
	print("  feet slide at most %.1f cm (%s)" % [worst * 100.0, where])
	return "" if worst < 0.03 else "a foot slides %.0f cm: %s" % [worst * 100.0, where]


func test_looks() -> String:
	for row: Dictionary in Rivals.all():
		var one := make(row)
		var model := one._model_name
		var number := one._materials.size()
		one.free()
		if model != "rival_%d" % row.id:
			return "%s has no model of their own" % row.name
		if number < 3 or not ResourceLoader.exists("res://athletes/flags/%s.png" % row.country):
			return "%s lacks a part or a flag" % row.name
	var odd := make({"skin": Color.RED, "kit": "nonsense", "unknown": 3})
	odd.free()
	return ""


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
		if row.country not in codes:
			return "%s competes for %s, which is no nation" % [row.name, row.country]
	return ""
