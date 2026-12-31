class_name ChoiceRow
extends Control
## A setting in its lane: a name, and a value that Left and Right change. With pips it shows an amount as filled marks.

signal picked(index: int)
signal asked                    ## the main button on a long list, which opens a sheet with all of it

var title := ""
var choices: Array = []
var index := 0
var pips := false
var flags: Array = []           ## nation codes beside the choices, if they are nations
var disabled := false:
	set(to):
		disabled = to
		focus_mode = FOCUS_NONE if to else FOCUS_ALL
		queue_redraw()

var big := false:                ## for the choice that matters most on a page
	set(to):
		big = to
		custom_minimum_size.y = 92 if to else 66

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
		if flags.is_empty():
			pick(index + 1)
		else:
			asked.emit()
		accept_event()
	elif event is InputEventKey and event.pressed and not flags.is_empty() and event.unicode > 32:
		_go_to_letter(char(event.unicode).to_upper())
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


## In a long list a letter leads to the next choice that begins with it.
func _go_to_letter(letter: String) -> void:
	for step in range(1, choices.size()):
		var at := (index + step) % choices.size()
		if str(choices[at]).left(1).to_upper() == letter:
			pick(at)
			return


func _pips_end() -> float:
	return size.x - 144.0


func _draw() -> void:
	var on := has_focus()
	var middle := size.y / 2.0
	draw_line(Vector2(0, size.y - 1), Vector2(size.x, size.y - 1), Look.LINE, 2.0)
	if on:
		Look.inked(self, Look.slanted(Rect2(4, 5, size.x - size.y * Look.SLANT - 8, size.y - 12), false), Look.SUN, 11)
	var fade := 0.45 if disabled else 1.0
	Look.write(self, title, 28, middle, 44 if big else 32, Color(Look.INK, fade))
	if choices.is_empty():
		return
	var left := size.x * VALUE_AT
	var arrow := Color(Look.INK if on else Look.QUIET, 0.0 if disabled else 1.0)
	if not disabled:
		_arrow(Vector2(left + 18, middle), -1.0, arrow)
		_arrow(Vector2(size.x - 34, middle), 1.0, arrow)
	if pips:
		var from := left + 54.0
		var step := (_pips_end() - from) / maxf(choices.size() - 1, 1)
		for i in choices.size() - 1:
			var full := i < index
			Look.stripe(self, Rect2(from + i * step, middle - 13, step - 5, 26), Color(Look.INK if on else Look.CORAL, fade) if full else Look.LINE)
		Look.write(self, str(choices[index]), size.x - 58, middle, 38, Color(Look.INK, fade), "strong", HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		var px := 50 if big else 34
		var code: String = flags[index] if index < flags.size() else ""
		var wide := Look.flag(self, code, left + 48, middle, 34)
		var free := left + 48 + wide + 14 if wide > 0.0 else left + 40
		Look.write(self, Look.fit(str(choices[index]), Look.font("strong"), px, size.x - free - 40), (free + size.x - 40) / 2.0, middle, px, Color(Look.INK, fade), "strong", HORIZONTAL_ALIGNMENT_CENTER)


func _arrow(at: Vector2, way: float, colour: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(way * 8, 0), at + Vector2(-way * 6, -11), at + Vector2(-way * 6, 11)]), colour)
