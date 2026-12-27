class_name Look
extends RefCounted
## Colours, type and small drawing helpers shared by every screen. The look is a running track: rows are lanes,
## parted by chalk lines, and whatever is chosen is a runner's stripe that shoots down its lane.

const INK := Color("0b1322")          ## night blue, behind everything
const DEEP := Color("142036")
const CHALK := Color("f5f2e9")
const QUIET := Color("aab6c8")
const LINE := Color(0.96, 0.95, 0.91, 0.2)
const AMBER := Color("ffa62b")        ## what is chosen, and nothing else
const GOOD := Color("5fd38d")
const BAD := Color("ff6f61")
const SLANT := 0.22                   ## how far every slanted edge leans

const PLAYER_KIT: Array[Color] = [Color("f2592a"), Color("2f8fe0"), Color("38b06a"), Color("e5c22f"), Color("b565d8"), Color("e8e4da"), Color("24b8b0"), Color("e0558c")]
const EVENT_NAMES := {
	"100m": "100 metres", "long_jump": "Long jump", "shot_put": "Shot put", "high_jump": "High jump", "400m": "400 metres",
	"110m_hurdles": "110 m hurdles", "discus": "Discus", "pole_vault": "Pole vault", "javelin": "Javelin", "1500m": "1500 metres"}

static var _fonts := {}
static var _theme: Theme


## weight is "text", "strong" or "display". Digits all have the same width, so that clocks and columns stand still.
static func font(weight := "text") -> Font:
	if not _fonts.has(weight):
		var file: String = {"text": "500-normal", "strong": "600-normal", "display": "800-italic"}[weight]
		var base: FontFile = load("res://ui/fonts/barlow-condensed-latin-%s.woff2" % file)
		var out := FontVariation.new()
		out.base_font = base
		out.fallbacks = [load("res://ui/fonts/barlow-condensed-latin-ext-%s.woff2" % file)]
		out.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("tnum"): 1}
		_fonts[weight] = out
	return _fonts[weight]


static func theme() -> Theme:
	if _theme != null:
		return _theme
	_theme = Theme.new()
	_theme.default_font = font("text")
	_theme.default_font_size = 30
	_theme.set_color("font_color", "Label", CHALK)
	var field := box(Color(0, 0, 0, 0.35))
	field.border_color = Color(CHALK, 0.45)
	field.border_width_bottom = 3
	field.content_margin_left = 20
	field.content_margin_right = 20
	var field_on := field.duplicate() as StyleBoxFlat
	field_on.border_color = AMBER
	_theme.set_stylebox("normal", "LineEdit", field)
	_theme.set_stylebox("focus", "LineEdit", field_on)
	_theme.set_color("font_color", "LineEdit", CHALK)
	_theme.set_color("font_placeholder_color", "LineEdit", Color(QUIET, 0.7))
	_theme.set_color("caret_color", "LineEdit", AMBER)
	return _theme


static func box(colour: Color) -> StyleBoxFlat:
	var out := StyleBoxFlat.new()
	out.bg_color = colour
	return out


static func label(text: String, size := 30, weight := "text", colour := CHALK) -> Label:
	var out := Label.new()
	out.text = text
	out.add_theme_font_override("font", font(weight))
	out.add_theme_font_size_override("font_size", size)
	out.add_theme_color_override("font_color", colour)
	return out


## A line that wraps instead of widening its column.
static func note(text: String, width := 0.0, size := 28, colour := QUIET) -> Label:
	var out := label(text, size, "text", colour)
	out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	out.custom_minimum_size.x = width
	return out


## Shortens a name that does not fit.
static func fit(text: String, in_font: Font, size: int, width: float) -> String:
	if in_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= width:
		return text
	var cut := text
	while cut.length() > 1 and in_font.get_string_size(cut + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		cut = cut.left(-1)
	return cut.strip_edges() + "…"


## Draws text with its middle on y. Returns its width.
static func write(on: CanvasItem, text: String, x: float, middle: float, size: int, colour: Color, weight := "text", align := HORIZONTAL_ALIGNMENT_LEFT) -> float:
	var f := font(weight)
	var wide := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var left := x
	if align == HORIZONTAL_ALIGNMENT_RIGHT:
		left -= wide
	elif align == HORIZONTAL_ALIGNMENT_CENTER:
		left -= wide / 2.0
	on.draw_string(f, Vector2(left, middle + (f.get_ascent(size) - f.get_descent(size)) / 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)
	return wide


## A bar with the slanted ends of a stripe on a kit.
static func stripe(on: CanvasItem, rect: Rect2, colour: Color, slant_left := true) -> void:
	if rect.size.x <= 0.0:
		return
	var lean := minf(rect.size.y * SLANT, rect.size.x)
	on.draw_colored_polygon(PackedVector2Array([
		rect.position + Vector2(lean if slant_left else 0.0, 0), rect.position + Vector2(rect.size.x + lean, 0),
		rect.position + rect.size, rect.position + Vector2(0, rect.size.y)]), colour)


## An athlete's kit colour. Dark kits get a chalk edge, or they would vanish on a dark board.
static func kit_mark(on: CanvasItem, rect: Rect2, colour: Color, fade := 1.0) -> void:
	if colour.get_luminance() < 0.2:
		stripe(on, rect.grow_individual(2, 2, 2, 2), Color(CHALK, 0.7 * fade))
	stripe(on, rect, Color(colour, fade * colour.a))


static func event_name(event_id: String) -> String:
	return EVENT_NAMES.get(event_id, event_id.capitalize())


## 1st, 2nd, 3rd, 4th, 11th, 21st.
static func place(number: int) -> String:
	if number % 100 in [11, 12, 13]:
		return "%dth" % number
	return "%d%s" % [number, {1: "st", 2: "nd", 3: "rd"}.get(number % 10, "th")]


## 8,214
static func thousands(number: int) -> String:
	return "%d,%03d" % [int(number / 1000.0), number % 1000] if number >= 1000 else str(number)
