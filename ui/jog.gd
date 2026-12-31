class_name Jog
extends Node3D
## The picture behind the menus: a few athletes warming up on an endless lap, drawn by the same figures as the sport itself.

const PACE := 4.6              ## metres a second
const PACK := [[1.4, 1.0], [2.7, 2.5], [3.9, -1.7], [5.1, 0.7], [6.6, -1.1], [7.9, 1.9]]    ## metres from the kerb, and ahead of the middle

var _gone := 0.0
var _runners: Array[Athlete] = []


func _ready() -> void:
	var field := Rivals.pick(PACK.size(), Screens.new_seed())
	for rival: Dictionary in field:
		var runner: Athlete = load("res://athletes/athlete.tscn").instantiate()
		runner.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # moved once a picture
		add_child(runner)
		runner.set_look(rival)
		_runners.append(runner)
	_place()


func _process(delta: float) -> void:
	_gone = fposmod(_gone + PACE * delta, TrackPlan.LAP)
	_place()


func _place() -> void:
	for i in _runners.size():
		_runners[i].global_transform = TrackPlan.on_track(PACK[i][0], _to_finish(PACK[i][1]))
		# Everybody has a stride of their own.
		_runners[i].pose(&"run", _gone + i * 1.37, PACE)


func _to_finish(ahead: float) -> float:
	return fposmod(-_gone - ahead, TrackPlan.LAP)


func view() -> Dictionary:
	return {"look_at": TrackPlan.on_track(4.5, _to_finish(0.0)).origin, "width": 14.0, "anchor": Vector2(0.72, 0.7), "course": &"track"}
