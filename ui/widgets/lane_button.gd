class_name LaneButton
extends Button
## One lane of a menu: a number, a name, and a stripe that runs down the lane while it is chosen.

var number := 0
var size_px := 44
var _run := 0.0


func _init(shown := "", lane := 0, text_size := 44) -> void:
	text = shown
	number = lane
	size_px = text_size
	flat = true
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(maxf(240, Look.font("strong").get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x + (150 if lane > 0 else 80)), text_size * 1.75)
	# The button keeps its text for screen readers and tests, but this script draws it.
	for state: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color", "font_hover_pressed_color"]:
		add_theme_color_override(state, Color.TRANSPARENT)
	clip_text = true
	mouse_entered.connect(func() -> void:
		if not disabled:
			grab_focus())
	focus_entered.connect(func() -> void: Audio.cue(&"ui_move"))
	pressed.connect(func() -> void: Audio.cue(&"ui_choose"))


func _process(delta: float) -> void:
	var to := 1.0 if has_focus() else 0.0
	if _run != to:
		_run = move_toward(_run, to, delta * (6.0 if to > 0.0 else 9.0))
		queue_redraw()


func _draw() -> void:
	draw_line(Vector2(0, size.y - 1), Vector2(size.x, size.y - 1), Look.LINE, 2.0)
	var reach := 1.0 - pow(1.0 - _run, 3.0)
	if reach > 0.02:
		var bar := Rect2(4, 5, (size.x - size.y * Look.SLANT - 8) * reach, size.y - 12)
		Look.inked(self, Look.slanted(bar, false), Look.SUN, 11)
	var colour := Color(Look.QUIET, 0.6) if disabled else Look.INK
	var x := 26.0
	if number > 0:
		Look.write(self, str(number), 44, size.y / 2.0, int(size_px * 1.05), Look.INK if reach > 0.35 else Look.CORAL, "display", HORIZONTAL_ALIGNMENT_CENTER)
		x = 92.0
	Look.write(self, text, x + 8.0 * reach, size.y / 2.0, size_px, colour, "strong")
