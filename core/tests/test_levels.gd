extends RefCounted


func test_every_step_up_asks_more() -> String:
	for i in range(1, Levels.ALL.size()):
		var a: String = Levels.ALL[i - 1]
		var b: String = Levels.ALL[i]
		if Levels.taps(a) >= Levels.taps(b) or absf(Levels.eased(a, 0.2)) >= absf(Levels.eased(b, 0.2)) or Levels.late_m(a) <= Levels.late_m(b) \
				or Levels.RIVALS[a] >= Levels.RIVALS[b]:
			return "%s is not easier than %s" % [a, b]
		if not Levels.NAMES.has(b) or not Levels.ABOUT.has(b):
			return "%s has no name or description" % b
	return "" if Levels.eased("hard", -0.2) == -0.2 else "hard changes a press"


func test_odd_levels_are_the_usual_one() -> String:
	for odd: Variant in [null, 3, "", "expert", {}]:
		if Levels.of({"level": odd}) != Levels.UNSAID:
			return "%s was taken for a level" % [odd]
	return "" if Levels.of({}) == Levels.UNSAID and Levels.of({"level": "easy"}) == "easy" else "a level is not read"
