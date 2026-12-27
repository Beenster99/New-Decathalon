extends RefCounted


## Marks and points known from the published tables.
func test_known_points() -> String:
	for case: Array in [["100m", 10.0, 1096], ["high_jump", 2.0, 803], ["pole_vault", 5.0, 910], ["400m", 48.0, 909],
			["long_jump", 8.0, 1061], ["100m", 20.0, 0], ["javelin", 5.0, 0]]:
		var got := Scoring.points(case[0], case[1])
		if got != case[2]:
			return "%s %s gave %d, not %d" % [case[0], case[1], got, case[2]]
	return "" if Scoring.ORDER.size() == 10 and Scoring.TABLE.size() == 10 else "there should be ten events"


func test_rounding_and_words() -> String:
	if Scoring.rounded("100m", 10.001) != 10.01 or Scoring.rounded("100m", 10.0) != 10.0:
		return "race times must round up"
	if Scoring.rounded("long_jump", 7.129) != 7.12 or Scoring.rounded("long_jump", 7.12) != 7.12:
		return "field marks must round down"
	if Scoring.mark_text("1500m", 245.5) != "4:05.50":
		return Scoring.mark_text("1500m", 245.5)
	return ""
