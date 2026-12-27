class_name Hud
extends CanvasLayer
## Stage 0 stand-in: one large line, one small line and a speed bar. Owned by the screens and sound thread.

var _big := Label.new()
var _small := Label.new()
var _bar := ProgressBar.new()


func _ready() -> void:
	var frame := Control.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	for label: Label in [_big, _small]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.12, 0.9))
		label.add_theme_constant_override("outline_size", 14)
		label.set_anchors_preset(Control.PRESET_TOP_WIDE)
		frame.add_child(label)
	_big.offset_top = 90
	_big.add_theme_font_size_override("font_size", 104)
	_small.offset_top = 240
	_small.add_theme_font_size_override("font_size", 38)
	_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_bar.offset_left = -320
	_bar.offset_right = 320
	_bar.offset_top = -100
	_bar.offset_bottom = -64
	_bar.max_value = 1.0
	_bar.step = 0.001
	_bar.show_percentage = false
	_bar.visible = false
	frame.add_child(_bar)


func say(big: String, small := "") -> void:
	_big.text = big
	_small.text = small


## Draws SportEvent.hud(). This stand-in shows the title, the hint and the first meter.
func show_event(told: Dictionary) -> void:
	say(told.get("title", ""), told.get("hint", ""))
	var meters: Array = told.get("meters", [])
	_bar.visible = not meters.is_empty()
	if _bar.visible:
		_bar.value = meters[0].value
