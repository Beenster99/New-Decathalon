class_name Prompts
extends RefCounted
## Text with buttons in it: "Hold {action} at the board". The words in braces become drawn buttons of whatever the player
## used last: an Xbox, PlayStation or Nintendo gamepad, or the keyboard. Words: step_left, step_right, action, menu, accept,
## back, remove, shift.

## [shape, sign]. Shapes: "face" is a round button, "shoulder", "small" is a menu button, "cap" a key.
const SHOWN := {
	"xbox": {"step_left": ["shoulder", "LB"], "step_right": ["shoulder", "RB"], "action": ["face", "A"], "accept": ["face", "A"], "back": ["face", "B"],
		"remove": ["face", "X"], "shift": ["face", "Y"], "menu": ["small", "lines"]},
	"playstation": {"step_left": ["shoulder", "L1"], "step_right": ["shoulder", "R1"], "action": ["face", "cross"], "accept": ["face", "cross"], "back": ["face", "circle"],
		"remove": ["face", "square"], "shift": ["face", "triangle"], "menu": ["small", "lines"]},
	"nintendo": {"step_left": ["shoulder", "L"], "step_right": ["shoulder", "R"], "action": ["face", "B"], "accept": ["face", "B"], "back": ["face", "A"],
		"remove": ["face", "Y"], "shift": ["face", "X"], "menu": ["small", "plus"]},
	"keyboard": {"step_left": ["cap", "left"], "step_right": ["cap", "right"], "action": ["cap", "Space"], "accept": ["cap", "Enter"], "back": ["cap", "Esc"],
		"remove": ["cap", "Del"], "shift": ["cap", "Shift"], "menu": ["cap", "Esc"]}}
const COLOURS := {"xbox": {"A": Color("8fd06a"), "B": Color("ff8a70"), "X": Color("82bdf2"), "Y": Color("ffcf5c")},
	"playstation": {"cross": Color("9cc0f5"), "circle": Color("ff9285"), "square": Color("f0a6d2"), "triangle": Color("7fd8bd")}}


static func kind() -> String:
	return Pads.now.kind if Pads.now != null else "keyboard"


## "Hold {action} now" -> ["Hold ", "{action}", " now"]. A word that is no button stays as it is.
static func parts(text: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var from := 0
	while from < text.length():
		var open := text.find("{", from)
		var shut := text.find("}", open) if open >= 0 else -1
		if shut < 0:
			break
		if SHOWN.xbox.has(text.substr(open + 1, shut - open - 1)):
			if open > from:
				out.append(text.substr(from, open - from))
			out.append(text.substr(open, shut - open + 1))
			from = shut + 1
		else:
			out.append(text.substr(from, shut + 1 - from))
			from = shut + 1
	if from < text.length():
		out.append(text.substr(from))
	return out


static func _is_button(part: String) -> bool:
	return part.begins_with("{") and SHOWN.xbox.has(part.trim_prefix("{").trim_suffix("}"))


static func width(text: String, px: int, weight := "text") -> float:
	var out := 0.0
	for part in parts(text):
		out += button_width(part.substr(1, part.length() - 2), px * 1.25) if _is_button(part) else Look.font(weight).get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	return out


## Like Look.write(), with the buttons drawn. Returns the width.
static func write(on: CanvasItem, text: String, x: float, middle: float, px: int, colour: Color, weight := "text", align := HORIZONTAL_ALIGNMENT_LEFT) -> float:
	var wide := width(text, px, weight)
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		x -= wide / 2.0
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		x -= wide
	for part in parts(text):
		if _is_button(part):
			x += button(on, part.substr(1, part.length() - 2), x, middle, px * 1.25)
		else:
			Look.write(on, part, x, middle, px, colour, weight)
			x += Look.font(weight).get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	return wide


static func button_width(what: String, tall: float) -> float:
	var shown: Array = SHOWN[kind()][what]
	match shown[0]:
		"face", "small":
			return tall
		"shoulder":
			return tall * 1.45
	if shown[1] in ["left", "right"]:
		return tall
	return maxf(tall, Look.font("strong").get_string_size(shown[1], HORIZONTAL_ALIGNMENT_LEFT, -1, int(tall * 0.6)).x + tall * 0.6)


## Draws one button with its left edge at x. Returns its width.
static func button(on: CanvasItem, what: String, x: float, middle: float, tall: float, down := false) -> float:
	var shown: Array = SHOWN[kind()][what]
	var wide := button_width(what, tall)
	var line := maxf(2.0, tall * 0.055)
	var centre := Vector2(x + wide / 2.0, middle)
	match shown[0]:
		"face":
			on.draw_circle(centre, tall * 0.47, Look.INK, true, -1.0, true)
			if down:
				on.draw_arc(centre, tall * 0.55, 0, TAU, 40, Look.CORAL, line * 1.6, true)
			_sign(on, shown[1], centre, tall, COLOURS.get(kind(), {}).get(shown[1], Color.WHITE))
		"small":
			on.draw_circle(centre, tall * 0.42, Look.INK, true, -1.0, true)
			_sign(on, shown[1], centre, tall * 0.8, Color.WHITE)
		"shoulder":
			var l := x + tall * 0.06
			var r := x + wide - tall * 0.06
			var top := middle - tall * 0.36
			var low := middle + tall * 0.36
			var cut := tall * 0.3
			var points := PackedVector2Array([Vector2(l, low), Vector2(l, top + cut), Vector2(l + cut, top), Vector2(r, top), Vector2(r, low)])
			if what == "step_right":
				points = PackedVector2Array([Vector2(l, low), Vector2(l, top), Vector2(r - cut, top), Vector2(r, top + cut), Vector2(r, low)])
			Look.inked(on, points, Look.INK, 7, line)
			Look.write(on, shown[1], centre.x, centre.y + tall * 0.02, int(tall * 0.56), Color.WHITE, "strong", HORIZONTAL_ALIGNMENT_CENTER)
		"cap":
			var rect := Rect2(x + 2, middle - tall * 0.46, wide - 4, tall * 0.8)
			if down:
				rect.position.y += tall * 0.1
			else:
				Look.inked(on, Look.squared(Rect2(rect.position + Vector2(0, tall * 0.12), rect.size)), FlatStyle.shade(Look.PAPER), 5, line)
			Look.inked(on, Look.squared(rect), Look.SUN if down else Color.WHITE, 5, line)
			_sign(on, shown[1], rect.get_center(), tall * 0.95, Look.INK)
	return wide


static func _sign(on: CanvasItem, what: String, c: Vector2, tall: float, colour: Color) -> void:
	var s := tall * 0.2
	var line := maxf(2.0, tall * 0.085)
	match what:
		"cross":
			on.draw_line(c + Vector2(-s, -s), c + Vector2(s, s), colour, line, true)
			on.draw_line(c + Vector2(s, -s), c + Vector2(-s, s), colour, line, true)
		"circle":
			on.draw_arc(c, s * 1.15, 0, TAU, 32, colour, line, true)
		"square":
			on.draw_rect(Rect2(c - Vector2(s, s), Vector2(s, s) * 2.0), colour, false, line, true)
		"triangle":
			var top := c + Vector2(0, -s * 1.25)
			on.draw_polyline(PackedVector2Array([top, c + Vector2(s * 1.2, s * 0.85), c + Vector2(-s * 1.2, s * 0.85), top, c + Vector2(s * 1.2, s * 0.85)]), colour, line, true)
		"lines":
			for i in [-1, 0, 1]:
				on.draw_line(c + Vector2(-s * 1.1, i * s * 0.85), c + Vector2(s * 1.1, i * s * 0.85), colour, line, true)
		"plus":
			on.draw_line(c + Vector2(-s * 1.2, 0), c + Vector2(s * 1.2, 0), colour, line * 1.3, true)
			on.draw_line(c + Vector2(0, -s * 1.2), c + Vector2(0, s * 1.2), colour, line * 1.3, true)
		"left", "right":
			var way := -1.0 if what == "left" else 1.0
			on.draw_colored_polygon(PackedVector2Array([c + Vector2(way * s * 1.1, 0), c + Vector2(-way * s * 0.8, -s * 1.1), c + Vector2(-way * s * 0.8, s * 1.1)]), colour)
		_:
			Look.write(on, what, c.x, c.y, int(tall * 0.6), colour, "strong", HORIZONTAL_ALIGNMENT_CENTER)
