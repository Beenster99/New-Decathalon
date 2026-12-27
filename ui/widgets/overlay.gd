class_name Overlay
extends Control
## A sheet over a page that takes every key and button while it is open: a grid of cells to move through and press.

signal closed

var cells: Array[Rect2] = []             ## filled while drawing, for the mouse
var at := 0


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP


func _ready() -> void:
	if Pads.now != null:
		Pads.now.changed.connect(queue_redraw)


## Where a push of the D-pad leads from the present cell.
func next(_way: Vector2i) -> int:
	return at


func press_cell(_cell: int) -> void:
	pass


## A letter from the keyboard, or "\b".
func typed(_letter: String) -> void:
	pass


## "remove", "shift", "done", "earlier" or "later".
func button(_what: String) -> void:
	pass


func cancel() -> void:
	close()


func close() -> void:
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if is_queued_for_deletion():
		return
	# Pads reads triggers and sticks itself and sends them as actions.
	if event is InputEventJoypadMotion:
		return
	var way := Vector2i.ZERO
	for pair: Array in [["ui_left", Vector2i.LEFT], ["ui_right", Vector2i.RIGHT], ["ui_up", Vector2i.UP], ["ui_down", Vector2i.DOWN]]:
		if event.is_action_pressed(pair[0], true):
			way = pair[1]
	if way != Vector2i.ZERO:
		var to := next(way)
		if to != at:
			at = to
			Audio.cue(&"ui_move")
	elif event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_A:
				press_cell(at)
			JOY_BUTTON_B:
				Audio.cue(&"ui_back")
				cancel()
			JOY_BUTTON_X:
				button("remove")
			JOY_BUTTON_Y:
				button("shift")
			JOY_BUTTON_START:
				button("done")
			JOY_BUTTON_LEFT_SHOULDER:
				button("earlier")
			JOY_BUTTON_RIGHT_SHOULDER:
				button("later")
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_ESCAPE:
				cancel()
			KEY_ENTER, KEY_KP_ENTER:
				press_cell(at)
			KEY_BACKSPACE, KEY_DELETE:
				typed("\b")
			_:
				if event.unicode >= 32:
					typed(char(event.unicode))
	elif event is InputEventMouse:
		for i in cells.size():
			if cells[i].has_point(event.position):
				if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
					at = i
					press_cell(i)
				elif event is InputEventMouseMotion:
					at = i
	queue_redraw()
	if is_inside_tree():
		get_viewport().set_input_as_handled()
