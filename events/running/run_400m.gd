class_name Run400m
extends RaceEvent
## The 400 metres: one lap in lanes with a limited store of energy. Go off too hard and the last bend hurts.


func _init() -> void:
	length_m = 400.0
	top_speed = 10.0
	best_rate = 5.0
	time_limit_s = 100.0
	chute = false
	uses_energy = true
	steady_speed = 8.95
	drain_power = 4.0
	tired_speed = 0.45
	auto_rate = 3.95
	how_to = "One lap of {step_left} and {step_right}. Keep your energy inside the marked range, and dip with {action}"


func event_id() -> String:
	return "400m"


func _build() -> void:
	_build_blocks()


func _pose_of(runner: RaceRunner) -> Array:
	var out := super(runner)
	if out[0] == &"run" and not runner.done and runner.kind == "local" and runner.energy < 0.05:
		out[0] = _known(&"tired_run", &"run")
	return out
