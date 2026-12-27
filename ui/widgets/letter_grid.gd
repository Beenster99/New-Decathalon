class_name LetterGrid
extends Overlay
## Writing with a gamepad: a grid of letters, and a last row of wide keys. done gets the text when the player is ready.

const NAME_ROWS := ["abcdefghij", "klmnopqrst", "uvwxyz-'.&", "0123456789", "åäöæøéèüñç"]
const KEY := Vector2(92, 82)

var title := ""
var text := ""
var most := 16
var rows: Array = NAME_ROWS
var is_code := false
var done: Callable
var _capital := true
var _wide: Array = []


## A room code: only the letters that codes are made of.
static func for_code(start: String, then: Callable) -> LetterGrid:
	var out := LetterGrid.new()
	out.title = "Room code"
	out.is_code = true
	out.most = RoomCode.LENGTH
	out.rows = []
	for i in range(0, RoomCode.ALPHABET.length(), 8):
		out.rows.append(RoomCode.ALPHABET.substr(i, 8))
	for letter in start.to_upper():
		if letter in RoomCode.ALPHABET and out.text.length() < out.most:
			out.text += letter
	out.done = then
	return out


static func for_name(start: String, longest: int, then: Callable) -> LetterGrid:
	var out := LetterGrid.new()
	out.title = "Your name"
	out.text = start
	out.most = longest
	out.done = then
	return out


func _ready() -> void:
	super()
	_wide = ["Paste" if is_code else "Space", "Delete", "Done"]
	_next_capital()
	if is_code and text.length() == most:
		at = _letters() + 2


func _letters() -> int:
	return rows.size() * _columns()


func _columns() -> int:
	return rows[0].length()


func next(way: Vector2i) -> int:
	var many := _columns()
	if at < _letters():
		var x := posmod(at % many + way.x, many)
		@warning_ignore("integer_division")
		var y := at / many + way.y
		if y < 0 or y >= rows.size():
			return _letters() + mini(x * 3 / many, 2)
		return y * many + x
	var wide := at - _letters()
	if way.x != 0:
		return _letters() + posmod(wide + way.x, 3)
	var column := int((wide + 0.5) * many / 3.0)
	return (rows.size() - 1) * many + column if way.y < 0 else column


func _letter(cell: int) -> String:
	@warning_ignore("integer_division")
	var out: String = rows[cell / _columns()][cell % _columns()]
	return out.to_upper() if _capital else out


func press_cell(cell: int) -> void:
	if cell < _letters():
		_add(_letter(cell))
		return
	match _wide[cell - _letters()]:
		"Space":
			_add(" ")
		"Paste":
			var found := for_code(DisplayServer.clipboard_get(), done)
			if found.text != "":
				text = found.text
				at = _letters() + 2
			found.free()
		"Delete":
			button("remove")
		"Done":
			button("done")


func typed(letter: String) -> void:
	if letter == "\b":
		button("remove")
	elif not is_code:
		_add(letter)
	elif letter.to_upper() in RoomCode.ALPHABET:
		_add(letter.to_upper())


func button(what: String) -> void:
	match what:
		"remove":
			Audio.cue(&"ui_back")
			text = text.left(-1)
			_next_capital()
		"shift":
			if not is_code:
				_capital = not _capital
		"done":
			Audio.cue(&"ui_choose")
			done.call(text.strip_edges())
			close()


func _add(letter: String) -> void:
	if text.length() >= most or letter == " " and (text == "" or text.ends_with(" ")):
		return
	Audio.cue(&"ui_choose")
	text += letter
	_next_capital()
	if is_code and text.length() == most:
		at = _letters() + 2


## A name's first letters are capitals without asking.
func _next_capital() -> void:
	_capital = is_code or text == "" or text.right(1) in [" ", "-", "'"]


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(Look.INK, 0.55))
	var many := _columns()
	var wide := maxf(many * KEY.x, 760.0) + 120.0
	var tall := rows.size() * KEY.y + 430.0
	var left := (size.x - wide) / 2.0
	var top := (size.y - tall) / 2.0
	Look.sheet(self, Look.squared(Rect2(left, top, wide, tall)), 71)
	Look.write(self, title, left + 60, top + 52, 40, Look.INK, "strong")
	draw_rect(Rect2(left + 60, top + 88, wide - 120, 84), Color.WHITE)
	draw_rect(Rect2(left + 60, top + 88, wide - 120, 84), Look.INK, false, 3.0)
	var shown := text
	if is_code:
		shown = text.rpad(most, "_")
		shown = shown.left(5) + "-" + shown.substr(5)
	elif text.length() < most:
		shown += "_"
	Look.write(self, shown, left + 84, top + 131, 56, Look.INK, "strong")
	cells.clear()
	var from := Vector2(size.x / 2.0 - many * KEY.x / 2.0, top + 196)
	for i in _letters():
		@warning_ignore("integer_division")
		_key(Rect2(from + Vector2(i % many, i / many) * KEY, KEY), _letter(i), i)
	var each := (wide - 120.0) / 3.0
	for i in 3:
		_key(Rect2(left + 60 + i * each, from.y + rows.size() * KEY.y + 12, each, KEY.y), _wide[i], _letters() + i)
	Prompts.write(self, "{accept} choose   {remove} delete   {menu} done   {back} cancel" if is_code else "{accept} choose   {remove} delete   {shift} capitals   {menu} done   {back} cancel",
		size.x / 2.0, top + tall - 46, 28, Look.INK, "text", HORIZONTAL_ALIGNMENT_CENTER)


func _key(rect: Rect2, sign: String, cell: int) -> void:
	cells.append(rect)
	Look.inked(self, Look.squared(rect.grow(-6)), Look.SUN if cell == at else Color.WHITE, 80 + cell, 4.0 if cell == at else 2.5)
	Look.write(self, sign, rect.get_center().x, rect.get_center().y, 42 if sign.length() == 1 else 34, Look.INK, "strong", HORIZONTAL_ALIGNMENT_CENTER)
