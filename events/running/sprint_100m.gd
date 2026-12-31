class_name Sprint100m
extends RaceEvent
## The 100 metres: react to the gun, build an even rhythm, dip at the line.


func _init() -> void:
	how_to = "Tap {step_left} and {step_right} in turn. An even rhythm is a fast one. Press {action} to dip at the line"
	how_to_helped = "Tap {step_left} and {step_right} to run, and press {action} to dip at the line"


func event_id() -> String:
	return "100m"


func _build() -> void:
	_build_blocks()
