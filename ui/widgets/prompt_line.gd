class_name PromptLine
extends Control
## One line of text with drawn buttons. It changes by itself when the player takes up another device.

var text := "":
	set(to):
		text = to
		queue_redraw()
var px := 26
var colour := Look.QUIET


func _init(shown := "", size_px := 26, ink := Look.QUIET) -> void:
	text = shown
	px = size_px
	colour = ink
	custom_minimum_size = Vector2(0, size_px * 1.6)
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	if Pads.now != null:
		Pads.now.changed.connect(queue_redraw)


func _draw() -> void:
	Prompts.write(self, text, 0, size.y / 2.0, px, colour)
