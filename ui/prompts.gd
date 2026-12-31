class_name Prompts
extends RefCounted
## Text with buttons in it: "Hold {action} at the board". The words in braces become drawn buttons of whatever the player
## used last: an Xbox, PlayStation or Nintendo gamepad, or the keyboard. Words: step_left, step_right, action and menu show the
## buttons that the player has chosen; accept, back, remove and shift are for the menus and always the same. "#" and a number
## is that very button, numbered as in Settings.

## [shape, sign] of each gamepad button by its number. Shapes: "face" is a round button, "shoulder" and "shoulder_right" are on
## top, "small" is a menu button, "pad" the D-pad, "cap" a key.
const SIGNS := {
	"xbox": {0: ["face", "A"], 1: ["face", "B"], 2: ["face", "X"], 3: ["face", "Y"], 4: ["small", "windows"], 6: ["small", "lines"],
		9: ["shoulder", "LB"], 10: ["shoulder_right", "RB"], 104: ["shoulder", "LT"], 105: ["shoulder_right", "RT"]},
	"playstation": {0: ["face", "cross"], 1: ["face", "circle"], 2: ["face", "square"], 3: ["face", "triangle"], 4: ["small", "create"], 6: ["small", "lines"],
		7: ["face", "L3"], 8: ["face", "R3"], 9: ["shoulder", "L1"], 10: ["shoulder_right", "R1"], 104: ["shoulder", "L2"], 105: ["shoulder_right", "R2"]},
	"nintendo": {0: ["face", "B"], 1: ["face", "A"], 2: ["face", "Y"], 3: ["face", "X"], 4: ["small", "minus"], 6: ["small", "plus"],
		9: ["shoulder", "L"], 10: ["shoulder_right", "R"], 104: ["shoulder", "ZL"], 105: ["shoulder_right", "ZR"]}}
const OTHERS := {7: ["face", "LS"], 8: ["face", "RS"], 11: ["pad", "up"], 12: ["pad", "down"], 13: ["pad", "left"], 14: ["pad", "right"]}
const IN_MENUS := {"accept": [JOY_BUTTON_A, KEY_ENTER], "back": [JOY_BUTTON_B, KEY_ESCAPE], "remove": [JOY_BUTTON_X, KEY_DELETE], "shift": [JOY_BUTTON_Y, KEY_SHIFT]}
const KEY_SIGNS := {KEY_LEFT: "left", KEY_RIGHT: "right", KEY_UP: "up", KEY_DOWN: "down", KEY_ESCAPE: "Esc", KEY_DELETE: "Del", KEY_ENTER: "Enter", KEY_KP_ENTER: "Enter"}
const COLOURS := {"xbox": {"A": Color("8fd06a"), "B": Color("ff8a70"), "X": Color("82bdf2"), "Y": Color("ffcf5c")},
	"playstation": {"cross": Color("9cc0f5"), "circle": Color("ff9285"), "square": Color("f0a6d2"), "triangle": Color("7fd8bd")}}


static var _as := ""                    # draws for this device instead, for a moment


static func kind() -> String:
	if _as != "":
		return _as
	return Pads.now.kind if Pads.now != null else "keyboard"


static func is_word(word: String) -> bool:
	return IN_MENUS.has(word) or Settings.PAD.has(word) or word.begins_with("#") and word.substr(1).is_valid_int()


## [shape, sign] of a word for the device in use.
static func shown(word: String) -> Array:
	var on_keys := kind() == "keyboard"
	if word.begins_with("#"):
		return sign_of(int(word.substr(1)))
	if IN_MENUS.has(word):
		return sign_of(IN_MENUS[word][1 if on_keys else 0])
	return sign_of(Settings.buttons("keys" if on_keys else "pad", word)[0])


## [shape, sign] of a button's or a key's number.
static func sign_of(code: int) -> Array:
	if kind() != "keyboard":
		return SIGNS[kind()].get(code, OTHERS.get(code, ["face", str(code)]))
	if KEY_SIGNS.has(code):
		return ["cap", KEY_SIGNS[code]]
	# Keys are kept by their place, and an A is somewhere else on a French keyboard.
	var here := DisplayServer.keyboard_get_keycode_from_physical(code as Key) if DisplayServer.get_name() != "headless" else code
	return ["cap", OS.get_keycode_string(here)]


## "Hold {action} now" -> ["Hold ", "{action}", " now"]. A word that is no button stays as it is.
static func parts(text: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var from := 0
	while from < text.length():
		var open := text.find("{", from)
		var shut := text.find("}", open) if open >= 0 else -1
		if shut < 0:
			break
		if is_word(text.substr(open + 1, shut - open - 1)):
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
	return part.begins_with("{") and is_word(part.trim_prefix("{").trim_suffix("}"))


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
	var look := shown(what)
	match look[0]:
		"face", "small", "pad":
			return tall
		"shoulder", "shoulder_right":
			return tall * 1.45
	if look[1] in ["left", "right", "up", "down"]:
		return tall
	return maxf(tall, Look.font("strong").get_string_size(look[1], HORIZONTAL_ALIGNMENT_LEFT, -1, int(tall * 0.6)).x + tall * 0.6)


## The same for one button of the "pad" or the "keys", whichever is in use.
static func device_button(on: CanvasItem, device: String, code: int, x: float, middle: float, tall: float) -> void:
	_as = _kind_for(device)
	button(on, "#%d" % code, x, middle, tall)
	_as = ""


static func device_button_width(device: String, code: int, tall: float) -> float:
	_as = _kind_for(device)
	var wide := button_width("#%d" % code, tall)
	_as = ""
	return wide


static func _kind_for(device: String) -> String:
	if device == "keys":
		return "keyboard"
	return kind() if kind() != "keyboard" else "xbox"


## Draws one button with its left edge at x. Returns its width.
static func button(on: CanvasItem, what: String, x: float, middle: float, tall: float, down := false) -> float:
	var look := shown(what)
	var wide := button_width(what, tall)
	var line := maxf(2.0, tall * 0.055)
	var centre := Vector2(x + wide / 2.0, middle)
	match look[0]:
		"face":
			on.draw_circle(centre, tall * 0.47, Look.INK, true, -1.0, true)
			if down:
				on.draw_arc(centre, tall * 0.55, 0, TAU, 40, Look.CORAL, line * 1.6, true)
			_sign(on, look[1], centre, tall, COLOURS.get(kind(), {}).get(look[1], Color.WHITE))
		"small":
			on.draw_circle(centre, tall * 0.42, Look.INK, true, -1.0, true)
			_sign(on, look[1], centre, tall * 0.8, Color.WHITE)
		"pad":
			var arm := tall * 0.17
			for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				var lit: bool = way == {"up": Vector2.UP, "down": Vector2.DOWN, "left": Vector2.LEFT, "right": Vector2.RIGHT}[look[1]]
				on.draw_rect(Rect2(centre + way * arm * 1.7 - Vector2(arm, arm), Vector2(arm, arm) * 2.0).grow(line * 0.5), Look.INK)
				if lit:
					on.draw_rect(Rect2(centre + way * arm * 1.75 - Vector2(arm, arm) * 0.72, Vector2(arm, arm) * 1.44), Look.SUN)
			on.draw_rect(Rect2(centre - Vector2(arm, arm), Vector2(arm, arm) * 2.0), Look.INK)
		"shoulder", "shoulder_right":
			var l := x + tall * 0.06
			var r := x + wide - tall * 0.06
			var top := middle - tall * 0.36
			var low := middle + tall * 0.36
			var cut := tall * 0.3
			var points := PackedVector2Array([Vector2(l, low), Vector2(l, top + cut), Vector2(l + cut, top), Vector2(r, top), Vector2(r, low)])
			if look[0] == "shoulder_right":
				points = PackedVector2Array([Vector2(l, low), Vector2(l, top), Vector2(r - cut, top), Vector2(r, top + cut), Vector2(r, low)])
			Look.inked(on, points, Look.INK, 7, line)
			Look.write(on, look[1], centre.x, centre.y + tall * 0.02, int(tall * 0.56), Color.WHITE, "strong", HORIZONTAL_ALIGNMENT_CENTER)
		"cap":
			var rect := Rect2(x + 2, middle - tall * 0.46, wide - 4, tall * 0.8)
			if down:
				rect.position.y += tall * 0.1
			else:
				Look.inked(on, Look.squared(Rect2(rect.position + Vector2(0, tall * 0.12), rect.size)), FlatStyle.shade(Look.PAPER), 5, line)
			Look.inked(on, Look.squared(rect), Look.SUN if down else Color.WHITE, 5, line)
			_sign(on, look[1], rect.get_center(), tall * 0.95, Look.INK)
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
		"minus":
			on.draw_line(c + Vector2(-s * 1.2, 0), c + Vector2(s * 1.2, 0), colour, line * 1.3, true)
		"windows":
			for i in [-1, 1]:
				on.draw_rect(Rect2(c + Vector2(i * s * 0.35 - s * 0.8, i * s * 0.35 - s * 0.6), Vector2(s * 1.6, s * 1.2)), colour, false, line * 0.8, true)
		"create":
			for i in [-1, 0, 1]:
				on.draw_line(c + Vector2(i * s * 0.55, s * 0.7), c + Vector2(i * s * 1.1, -s * 0.9), colour, line, true)
		"left", "right", "up", "down":
			var turn: float = {"right": 0.0, "down": PI / 2.0, "left": PI, "up": -PI / 2.0}[what]
			var points := PackedVector2Array()
			for point: Vector2 in [Vector2(s * 1.1, 0), Vector2(-s * 0.8, -s * 1.1), Vector2(-s * 0.8, s * 1.1)]:
				points.append(c + point.rotated(turn))
			on.draw_colored_polygon(points, colour)
		_:
			Look.write(on, what, c.x, c.y, int(tall * 0.6), colour, "strong", HORIZONTAL_ALIGNMENT_CENTER)
