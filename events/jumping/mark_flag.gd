class_name MarkFlag
extends Node3D
## A line across the sand at a mark, with a small flag that names it. Its text follows from its place, so nothing else is kept.

var colour := FlatStyle.SUN
var flag_above := 0.55


func _init(with_colour: Color, high: float) -> void:
	colour = with_colour
	flag_above = high
	visible = false
	Flat.of(self, _paint_line, -40)
	Flat.of(self, _paint_flag, -38)


func put(mark: float) -> void:
	visible = mark > 2.0
	position = Vector3(0, 0, -mark)
	reset_physics_interpolation()


func _paint_line(on: Flat) -> void:
	var line := JumpInk.drawn_line(on, on.at(Vector3(1.42, 0, 0)), on.at(Vector3(-1.42, 0, 0)), 3)
	on.draw_polyline(line, FlatStyle.INK, on.px(0.075), true)
	on.draw_polyline(line, colour, on.px(0.035), true)


func _paint_flag(on: Flat) -> void:
	var foot := Vector3(-1.75, 0, 0)
	var top := foot + Vector3(0, flag_above + 0.36, 0)
	JumpInk.straight(on, on.at(foot), on.at(top), 0.025, FlatStyle.LINE, 5)
	var a := on.at(top)
	var w := on.px(0.78)
	var h := on.px(0.34)
	JumpInk.shape(on, PackedVector2Array([a, a + Vector2(w, h * 0.06), a + Vector2(w * 0.93, h * 0.52), a + Vector2(w, h), a + Vector2(0, h * 0.95)]), colour)
	JumpInk.words(on, "%.2f" % -position.z, a + Vector2(w * 0.46, h * 0.5), 0.22, FlatStyle.INK, "strong")
