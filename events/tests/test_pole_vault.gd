extends RefCounted

const Shared := preload("res://events/tests/test_long_jump.gd")
const Bars := preload("res://events/tests/test_high_jump.gd")


static func reach(speed: float, toe_error: float, hold: float, push_error: float) -> float:
	var event := PoleVault.new()
	var j := Jumper.new()
	j.toe_d = event.ideal_toe(j) + toe_error
	j.plant_speed = speed
	j.hold = hold
	j.height = 1.0
	j.second = event.second_ideal(j) + push_error if push_error != INF else -1.0
	j.flight = event.launch(j)
	var out: float = 1.0 + j.flight.spare
	event.free()
	j.pivot.free()
	return out


func test_heights_reward_skill() -> String:
	var perfect := reach(10.0, 0, 0.4, 0)
	var good := reach(8.7, 0.3, 0.48, 0.07)
	var plain := reach(7.0, -0.6, 0.25, 0.15)
	print("  pole vault: perfect %.2f, good %.2f, plain %.2f; plant 1 m early %.2f, late %.2f, tap %.2f, no push %.2f, push 0.2 early %.2f, 0.4 early %.2f" % [perfect, good, plain,
		reach(10, -1, 0.4, 0), reach(10, 1, 0.4, 0), reach(10, 0, 0, 0), reach(10, 0, 0.4, INF), reach(10, 0, 0.4, -0.2), reach(10, 0, 0.4, -0.4)])
	if perfect < 5.5 or perfect > 6.0 or good < 4.2 or good > perfect - 0.3 or plain < 2.6 or plain > good - 0.4:
		return "perfect %.2f, good %.2f, plain %.2f" % [perfect, good, plain]
	for worse: float in [reach(10, -0.8, 0.4, 0), reach(10, 0.8, 0.4, 0), reach(10, 0, 0.1, 0), reach(10, 0, 0.7, 0), reach(10, 0, 0.4, -0.25), reach(10, 0, 0.4, 0.25)]:
		if worse > perfect - 0.1:
			return "a mistake costs nothing"
	return ""


## Nothing may jump about: the hips move smoothly from the plant to the mat.
func test_the_path_is_smooth() -> String:
	var event := PoleVault.new()
	var out := ""
	for speed: float in [6.0, 8.0, 10.0]:
		for push: float in [-1.0, 0.9, 1.2, 1.4]:
			var j := Jumper.new()
			j.toe_d = event.ideal_toe(j)
			j.plant_speed = speed
			j.hold = 0.35
			j.height = 4.0
			j.second = push
			j.flight = event.launch(j)
			var last: Vector3 = event.body(j.flight, 0.0).hips
			var t := 0.01
			while t < j.flight.end:
				var hips: Vector3 = event.body(j.flight, t).hips
				if hips.distance_to(last) > 0.14:
					out = "at %.1f m/s, push %.1f, the hips move %.2f m in a hundredth at %.2f s" % [speed, push, hips.distance_to(last), t]
				last = hips
				t += 0.01
			j.pivot.free()
	event.free()
	return out


func test_whole_contests() -> String:
	return Bars.whole(PoleVault, 3.0, 6.0)


func test_rivals_keep_to_their_cards() -> String:
	return Bars.cards(PoleVault)


func test_other_computer_sees_the_same_jump() -> String:
	return Shared.mirror(PoleVault)
