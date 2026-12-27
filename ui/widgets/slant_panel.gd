class_name SlantPanel
extends Control
## A flat panel whose right edge leans like the letters of the headings.

var colour := Look.INK
var lean := 90.0


func _ready() -> void:
	resized.connect(queue_redraw)


func _draw() -> void:
	if anchor_right >= 1.0 and anchor_left <= 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), colour)
		return
	draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x - lean, size.y), Vector2(0, size.y)]), colour)
	draw_colored_polygon(PackedVector2Array([Vector2(size.x + 10, 0), Vector2(size.x + 18, 0), Vector2(size.x - lean + 18, size.y), Vector2(size.x - lean + 10, size.y)]), Color(Look.CHALK, 0.75))
