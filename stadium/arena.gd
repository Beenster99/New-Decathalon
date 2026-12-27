extends Node2D
## The flat stadium. A stand-in until the painted layers are here: plain bands, the ground body for Jolt and the calls that
## others use: show_on_screen, set_time, set_weather, set_quality.

func _ready() -> void:
	add_to_group("stadium")
	z_as_relative = false
	z_index = -4000
	process_priority = 90
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(400, 1, 400)
	body.add_child(shape)
	body.position = Vector3(TrackPlan.CENTRE_X, -0.5, (TrackPlan.FINISH_Z + TrackPlan.SOUTH_Z) / 2.0)
	add_child(body)


func show_on_screen(_title: String, _rows: Array = []) -> void:
	pass


func set_time(_time: StringName) -> void:
	pass


func set_weather(_grey: float, rain: float) -> void:
	Audio.cue(&"rain", {"level": rain})


func set_quality(_level: int) -> void:
	pass


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var view := FlatView.now
	if view == null:
		return
	var size := get_viewport_rect().size
	var half := TrackPlan.LANES * TrackPlan.LANE_WIDTH / 2.0
	var y := func(far: float) -> float: return view.place(Vector3(view.look.x, 0, far)).y
	draw_rect(Rect2(Vector2.ZERO, size), FlatStyle.SKY)
	draw_rect(Rect2(0, y.call(half + 3.0), size.x, size.y), FlatStyle.GRASS)
	draw_rect(Rect2(0, y.call(half), size.x, y.call(-half) - y.call(half)), FlatStyle.TRACK)
	for lane in TrackPlan.LANES + 1:
		draw_line(Vector2(0, y.call(half - lane * TrackPlan.LANE_WIDTH)), Vector2(size.x, y.call(half - lane * TrackPlan.LANE_WIDTH)), FlatStyle.LINE, 5.0)
	var finish := 0.0 if view.course == &"track" else -TrackPlan.FINISH_Z
	draw_line(view.place(Vector3(finish, 0, -half)), view.place(Vector3(finish, 0, half)), FlatStyle.LINE, 8.0)
