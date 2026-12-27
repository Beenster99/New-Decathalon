class_name SlantPanel
extends Control
## A tall sheet of paper whose right edge leans like the letters of the headings, with a coral band along it. With lean 0 it
## is a plain sheet.

var colour := Look.PAPER
var lean := 90.0
var band := true


func _ready() -> void:
	resized.connect(queue_redraw)


func _draw() -> void:
	var out := 12.0          # its other edges lie outside the picture
	var whole := anchor_right >= 1.0 and anchor_left <= 0.0
	var sheet := Look.squared(Rect2(Vector2.ZERO, size))
	if lean > 0.0:
		sheet = PackedVector2Array([Vector2(-out, -out), Vector2(size.x, -out), Vector2(size.x - lean, size.y + out), Vector2(-out, size.y + out)])
	if whole:
		draw_rect(Rect2(Vector2.ZERO, size), colour)
	else:
		if band and lean > 0.0:
			var strip := sheet.duplicate()
			strip[1].x += 26
			strip[2].x += 26
			Look.inked(self, strip, Look.CORAL, 7)
		Look.sheet(self, sheet, 3, colour, 0.0 if lean > 0.0 else 8.0)
	var inside := Rect2(Vector2.ZERO, Vector2(size.x - lean if not whole else size.x, size.y))
	draw_texture_rect(Look.grain(), inside, true)
