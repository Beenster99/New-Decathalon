class_name Look
extends RefCounted
## Colours, type and small drawing helpers shared by every screen. Everything is drawn on sheets of paper with a pen, like
## the stadium (see FlatStyle): cream paper, a slightly wobbly ink line, and flat colour. Rows are lanes, parted by thin
## lines, and whatever is chosen is a sunny stripe that shoots down its lane.

const INK := FlatStyle.INK              ## text and contours
const PAPER := FlatStyle.LINE           ## sheets, and text on dark colours
const QUIET := Color("566076")          ## text that can wait. 5.5 to 1 on the paper
const LINE := Color(0.114, 0.141, 0.2, 0.22)
const SUN := FlatStyle.SUN              ## what is chosen, and nothing else
const CORAL := FlatStyle.CORAL
const GOOD := Color("2f8a55")
const BAD := Color("c23a22")
const SLANT := 0.22                     ## how far every slanted edge leans
const CONTOUR := 3.0

const PLAYER_KIT: Array[Color] = [Color("f2592a"), Color("2f8fe0"), Color("38b06a"), Color("e5c22f"), Color("b565d8"), Color("e8e4da"), Color("24b8b0"), Color("e0558c")]
const EVENT_NAMES := {
	"100m": "100 metres", "long_jump": "Long jump", "shot_put": "Shot put", "high_jump": "High jump", "400m": "400 metres",
	"110m_hurdles": "110 m hurdles", "discus": "Discus", "pole_vault": "Pole vault", "javelin": "Javelin", "1500m": "1500 metres"}


static var _fonts := {}
static var _flags := {}
static var _theme: Theme
static var _grain: Texture2D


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
	_theme.set_color("font_color", "Label", INK)
	var field := box(Color(1, 1, 1, 0.75))
	field.border_color = INK
	field.set_border_width_all(2)
	field.content_margin_left = 20
	field.content_margin_right = 20
	var field_on := field.duplicate() as StyleBoxFlat
	field_on.border_color = CORAL
	field_on.set_border_width_all(4)
	_theme.set_stylebox("normal", "LineEdit", field)
	_theme.set_stylebox("focus", "LineEdit", field_on)
	_theme.set_color("font_color", "LineEdit", INK)
	_theme.set_color("font_placeholder_color", "LineEdit", Color(QUIET, 0.7))
	_theme.set_color("caret_color", "LineEdit", CORAL)
	return _theme


static func box(colour: Color) -> StyleBoxFlat:
	var out := StyleBoxFlat.new()
	out.bg_color = colour
	return out


static func label(text: String, size := 30, weight := "text", colour := INK) -> Label:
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


## A bar with the slanted ends of a stripe on a kit, without a contour.
static func stripe(on: CanvasItem, rect: Rect2, colour: Color, slant_left := true) -> void:
	if rect.size.x > 0.0:
		on.draw_colored_polygon(slanted(rect, slant_left), colour)


## The points of a shape whose edges a hand has drawn: they stray by a pixel or two, always in the same way for one seed.
static func by_hand(points: PackedVector2Array, seed_value := 1, stray := 1.6) -> PackedVector2Array:
	var out := PackedVector2Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in points.size():
		var from := points[i]
		var to := points[(i + 1) % points.size()]
		var parts := maxi(int(from.distance_to(to) / 46.0), 1)
		var across := (to - from).normalized().orthogonal()
		for k in parts:
			var away := rng.randf_range(-stray, stray) if k > 0 else rng.randf_range(-stray, stray) * 0.5
			out.append(from.lerp(to, k / float(parts)) + across * away)
	return out


## A filled shape with an ink contour.
static func inked(on: CanvasItem, points: PackedVector2Array, fill: Color, seed_value := 1, contour := CONTOUR) -> void:
	var drawn := by_hand(points, seed_value)
	on.draw_colored_polygon(drawn, fill)
	drawn.append(drawn[0])
	on.draw_polyline(drawn, INK, contour, true)


static func slanted(rect: Rect2, slant_left := true) -> PackedVector2Array:
	var lean := minf(rect.size.y * SLANT, rect.size.x)
	return PackedVector2Array([rect.position + Vector2(lean if slant_left else 0.0, 0), rect.position + Vector2(rect.size.x + lean, 0),
		rect.end, rect.position + Vector2(0, rect.size.y)])


static func squared(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])


## A sheet of paper with a flat shadow below it to the left, because the light comes from the upper right.
static func sheet(on: CanvasItem, points: PackedVector2Array, seed_value := 1, fill := PAPER, drop := 7.0) -> void:
	if drop > 0.0:
		var under := by_hand(points, seed_value)
		for i in under.size():
			under[i] += Vector2(-drop, drop)
		on.draw_colored_polygon(under, Color(INK, 0.35))
	inked(on, points, fill, seed_value)


## Fibres and specks of paper, to be tiled faintly over a large sheet.
static func grain() -> Texture2D:
	if _grain == null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var image := Image.create_empty(256, 256, false, Image.FORMAT_LA8)
		for i in 5200:
			image.set_pixel(rng.randi_range(0, 255), rng.randi_range(0, 255), Color(0.35, 0.3, 0.25, rng.randf_range(0.03, 0.13)))
		_grain = ImageTexture.create_from_image(image)
	return _grain


## The stripe of an athlete's kit colour.
static func kit_mark(on: CanvasItem, rect: Rect2, colour: Color, fade := 1.0) -> void:
	stripe(on, rect.grow(2), Color(INK, fade))
	stripe(on, rect, Color(colour, fade))


## Kept here, because a picture that nobody holds on to is gone, and white, before it reaches the screen.
static func flag_of(code: String) -> Texture2D:
	if not _flags.has(code):
		_flags[code] = Flags.of(code)
	return _flags[code]


## A nation's real flag, whole, with an ink edge. tall is its height; the width follows from the flag. Returns that width,
## or 0 if there is no such nation.
static func flag(on: CanvasItem, code: String, left: float, middle: float, tall: float, fade := 1.0) -> float:
	var picture := flag_of(code)
	if picture == null:
		return 0.0
	var wide := roundf(tall * picture.get_width() / picture.get_height())
	var rect := Rect2(roundf(left), roundf(middle - tall / 2.0), wide, tall)
	if code == "NPL":
		for way: Vector2 in [Vector2(-1.5, 0), Vector2(1.5, 0), Vector2(0, -1.5), Vector2(0, 1.5)]:      # follows its two pennants
			on.draw_texture_rect(picture, Rect2(rect.position + way, rect.size), false, Color(0, 0, 0, fade))
	else:
		on.draw_rect(rect.grow(1.5), Color(INK, fade))
	on.draw_texture_rect(picture, rect, false, Color(1, 1, 1, fade))
	return wide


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
