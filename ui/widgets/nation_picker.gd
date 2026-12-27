class_name NationPicker
extends Overlay
## Every nation with its flag, in three columns. The shoulder buttons jump to the next letter.

const COLUMNS := 3
const ROWS := 10
const CELL := Vector2(520, 72)

var codes: Array = []
var picked: Callable
var _names: Array = []
var _top := 0                            ## the first row in sight


func _init(chosen: String, then: Callable) -> void:
	super()
	codes = Flags.codes()
	_names = codes.map(Flags.name_of)
	picked = then
	at = maxi(codes.find(chosen), 0)
	_follow()


func next(way: Vector2i) -> int:
	if way.x != 0:
		return posmod(at + way.x, codes.size())
	if way.y < 0:
		return at - COLUMNS if at >= COLUMNS else codes.size() - 1
	return 0 if at == codes.size() - 1 else mini(at + COLUMNS, codes.size() - 1)


func press_cell(cell: int) -> void:
	Audio.cue(&"ui_choose")
	picked.call(cell)
	close()


func typed(letter: String) -> void:
	for step in range(1, codes.size()):
		var to := (at + step) % codes.size()
		if _names[to].left(1).to_upper() == letter.to_upper():
			at = to
			return


func button(what: String) -> void:
	if what == "done":
		press_cell(at)
	elif what in ["earlier", "later"]:
		var way := 1 if what == "later" else -1
		var letter: String = _names[at].left(1)
		var to := at
		while _names[to].left(1) == letter:
			to = posmod(to + way, codes.size())
		# Going back stops at the first nation of a letter, not the last.
		while way < 0 and to > 0 and _names[to - 1].left(1) == _names[to].left(1):
			to -= 1
		at = to
		Audio.cue(&"ui_move")


func _follow() -> void:
	@warning_ignore("integer_division")
	var row := at / COLUMNS
	_top = clampi(_top, row - ROWS + 2, row - 1)
	@warning_ignore("integer_division")
	_top = clampi(_top, 0, maxi((codes.size() - 1) / COLUMNS - ROWS + 1, 0))


func _draw() -> void:
	_follow()
	draw_rect(Rect2(Vector2.ZERO, size), Color(Look.INK, 0.55))
	var wide := COLUMNS * CELL.x + 100.0
	var tall := ROWS * CELL.y + 210.0
	var corner := Vector2((size.x - wide) / 2.0, (size.y - tall) / 2.0)
	Look.sheet(self, Look.squared(Rect2(corner, Vector2(wide, tall))), 72)
	Look.write(self, "Your nation", corner.x + 56, corner.y + 56, 48, Look.INK, "display")
	Look.write(self, "%d of %d" % [at + 1, codes.size()], corner.x + wide - 56, corner.y + 56, 30, Look.QUIET, "text", HORIZONTAL_ALIGNMENT_RIGHT)
	for i in range(_top * COLUMNS, mini((_top + ROWS) * COLUMNS, codes.size())):
		@warning_ignore("integer_division")
		var rect := Rect2(corner + Vector2(50 + (i % COLUMNS) * CELL.x, 104 + (i / COLUMNS - _top) * CELL.y), CELL)
		if i == at:
			Look.inked(self, Look.slanted(Rect2(rect.position + Vector2(4, 4), rect.size - Vector2(28, 10)), false), Look.SUN, 73)
		var middle := rect.get_center().y
		var flag_wide := Look.flag(self, codes[i], rect.position.x + 24, middle, 36)
		Look.write(self, Look.fit(_names[i], Look.font("strong"), 32, CELL.x - 176), rect.position.x + 24 + maxf(flag_wide, 72) + 20, middle, 32, Look.INK, "strong")
	Prompts.write(self, "{accept} choose   {step_left}{step_right} next letter   {back} cancel" if Prompts.kind() != "keyboard" else "{accept} choose   A letter jumps to it   {back} cancel",
		size.x / 2.0, corner.y + tall - 48, 28, Look.INK, "text", HORIZONTAL_ALIGNMENT_CENTER)
	cells.clear()


## Only the nations in sight have a place on the sheet, so the mouse is worked out here.
func _input(event: InputEvent) -> void:
	if event is InputEventMouse and not is_queued_for_deletion():
		var corner := Vector2((size.x - COLUMNS * CELL.x) / 2.0, (size.y - ROWS * CELL.y - 210.0) / 2.0 + 104)
		var spot: Vector2 = (event.position - corner) / CELL
		var to := (_top + int(spot.y)) * COLUMNS + int(spot.x)
		if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
			at = clampi(at + (COLUMNS if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -COLUMNS), 0, codes.size() - 1)
		elif spot.x >= 0 and spot.x < COLUMNS and spot.y >= 0 and spot.y < ROWS and to < codes.size():
			at = to
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				press_cell(to)
		queue_redraw()
		get_viewport().set_input_as_handled()
		return
	super(event)
