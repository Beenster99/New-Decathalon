class_name ChoiceRow
extends Control
## A setting in its lane: a name, and a value that Left and Right change. With pips it shows an amount as filled marks.

signal picked(index: int)

var title := ""
var choices: Array = []
var index := 0
var pips := false
var disabled := false:
	set(to):
		disabled = to
		focus_mode = FOCUS_NONE if to else FOCUS_ALL
		queue_redraw()

const VALUE_AT := 0.42


func _init(shown := "", options: Array = [], at := 0, as_pips := false) -> void:
	title = shown
	choices = options
	index = clampi(at, 0, maxi(options.size() - 1, 0))
	pips = as_pips
	focus_mode = FOCUS_ALL
	custom_minimum_size = Vector2(620, 66)
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_entered.connect(func() -> void:
		if not disabled:
			grab_focus())
	focus_entered.connect(func() -> void:
		Audio.cue(&"ui_move")
		queue_redraw())
	focus_exited.connect(queue_redraw)


func pick(to: int) -> void:
	to = clampi(to, 0, choices.size() - 1) if pips else posmod(to, maxi(choices.size(), 1))
	if to == index or disabled:
		return
	index = to
	Audio.cue(&"ui_move")
	queue_redraw()
	picked.emit(index)


func _gui_input(event: InputEvent) -> void:
	if disabled:
		return
	if event.is_action_pressed("ui_left", true):
		pick(index - 1)
		accept_event()
	elif event.is_action_pressed("ui_right", true):
		pick(index + 1)
		accept_event()
	elif event.is_action_pressed("ui_accept") and not pips:
		pick(index + 1)
		accept_event()
	elif event is InputEventMouse:
		var from := size.x * VALUE_AT + 54.0
		var held: bool = event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT
		if not held and not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			return
		if pips and event.position.x > from - 14 and event.position.x < _pips_end() + 14:
			pick(roundi((event.position.x - from) / maxf(_pips_end() - from, 1.0) * (choices.size() - 1)))
		elif not held and event.position.x > size.x * VALUE_AT:
			pick(index + (-1 if event.position.x < (from if pips else size.x * (VALUE_AT + 1.0) / 2.0) else 1))
		accept_event()


func _pips_end() -> float:
	return size.x - 130.0


func _draw() -> void:
	var on := has_focus()
	var middle := size.y / 2.0
	draw_line(Vector2(0, size.y - 1), Vector2(size.x, size.y - 1), Look.LINE, 2.0)
	if on:
		Look.stripe(self, Rect2(0, 6, 8, size.y - 13), Look.AMBER)
	var fade := 0.45 if disabled else 1.0
	Look.write(self, title, 28, middle, 32, Color(Look.CHALK if on else Look.QUIET, fade))
	if choices.is_empty():
		return
	var left := size.x * VALUE_AT
	var arrow := Color(Look.AMBER if on else Look.QUIET, 0.0 if disabled else 1.0)
	if not disabled:
		_arrow(Vector2(left + 18, middle), -1.0, arrow)
		_arrow(Vector2(size.x - 18, middle), 1.0, arrow)
	if pips:
		var from := left + 54.0
		var step := (_pips_end() - from) / maxf(choices.size() - 1, 1)
		for i in choices.size() - 1:
			var full := i < index
			Look.stripe(self, Rect2(from + i * step, middle - 13, step - 5, 26), Color((Look.AMBER if on else Look.CHALK) if full else Look.LINE, fade if full else 0.2))
		Look.write(self, str(choices[index]), size.x - 44, middle, 38, Color(Look.CHALK, fade), "strong", HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		Look.write(self, Look.fit(str(choices[index]), Look.font("strong"), 34, size.x - left - 90), (left + size.x) / 2.0, middle, 34, Color(Look.CHALK, fade), "strong", HORIZONTAL_ALIGNMENT_CENTER)


func _arrow(at: Vector2, way: float, colour: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(way * 8, 0), at + Vector2(-way * 6, -11), at + Vector2(-way * 6, 11)]), colour)
