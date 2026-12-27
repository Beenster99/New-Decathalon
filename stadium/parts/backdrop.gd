class_name Backdrop
extends Node2D
## Everything behind the ground: sky, town, stands, roof and sponsor boards. The painted strips come from stadium/art/paint.py
## and repeat sideways for ever. The farther a strip, the less it moves with the view and the less it grows.

const PLACES := "res://stadium/textures/places.json"
const STANDS := 0.72            ## the size of the stands' strips at the usual view
const FLAG := Vector2(98, 56)   ## the most room for one; each keeps its own true proportions
const STAIRS := 320.0           ## the middle of the first stairs; between two stairs is a block, 640 wide
const BLOCK := 640.0

var words: Array = []           ## the big screens': a title and rows
var fine := true
var _places: Dictionary
var _strips := {}
var _flags: Array[Texture2D] = []
var _light := {}
var _clock := 0.0
var _calm_at := 0.0             ## the crowd's clock when it sits down again
var _level := 0.0
var _clap_until := 0.0
var _wave_at := -100.0

# This frame's view.
var _size := Vector2()
var _middle := 0.0              ## the anchor on the picture, in pixels from the left
var _along := 0.0               ## pixels moved at the usual view
var _foot := 0.0                ## the foot of the stands on the picture
var _ground_scale := 1.0
var _scale := 1.0

var _sky := _layer(_draw_sky, 0.0)
var _clouds := _layer(_draw_clouds, 0.8)
var _town := _layer(_draw_town, 1.0)
var _windows := _layer(_draw_windows, 0.0)
var _stands := _layer(_draw_stands, 0.55)
var _roof := _layer(_draw_roof, 0.55)
var _glow := _layer(_draw_glow, 0.0)
var _boards := _layer(_draw_boards, 0.4)
var _halo := GradientTexture2D.new()


func _init() -> void:
	_places = JSON.parse_string(FileAccess.get_file_as_string(PLACES))
	for strip: String in _places.strips:
		_strips[strip] = load("res://stadium/textures/%s.png" % strip)
	show_nations([])
	_halo.gradient = Gradient.new()
	_halo.gradient.colors = [Color(1, 0.97, 0.84, 0.62), Color(1, 0.97, 0.84, 0.16), Color(1, 0.97, 0.84, 0.0)]
	_halo.gradient.offsets = [0.0, 0.35, 1.0]
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(0.5, 0.5)
	_halo.fill_to = Vector2(1.0, 0.5)
	_halo.width = 128
	_halo.height = 128
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add


## Whose flags fly: these three-letter codes first, as often as each other, or the rivals' nations when there are none.
func show_nations(codes: Array) -> void:
	_flags.clear()
	if codes.is_empty():
		codes = JSON.parse_string(FileAccess.get_file_as_string("res://athletes/rivals.json")).map(func(row: Dictionary) -> String: return row.country)
	var seen := {}
	for code: String in codes:
		var flag := Flags.of(code)
		if flag != null and not seen.has(code):
			seen[code] = true
			_flags.append(flag)


## share: how much of the hour's tint falls on this layer.
func _layer(painter: Callable, share: float) -> Node2D:
	var out := Node2D.new()
	out.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	out.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if share > 0.0:
		var tint := ShaderMaterial.new()
		tint.shader = load("res://stadium/textures/tint.gdshader")
		out.material = tint
		out.set_meta("share", share)
	out.draw.connect(painter)
	add_child(out)
	return out


func set_light(now: Dictionary) -> void:
	_light = now
	for layer: Node2D in get_children():
		if layer.has_meta("share"):
			var tint: Color = now.tint
			tint.a *= layer.get_meta("share")
			(layer.material as ShaderMaterial).set_shader_parameter("tint", tint)


# The crowd --------------------------------------------------------------------------------------------------------

func excite(level: float, seconds: float) -> void:
	_level = level
	_calm_at = _clock + seconds
	if level <= 0.0:
		_clap_until = 0.0


func clap(seconds: float) -> void:
	_clap_until = _clock + seconds


func start_wave() -> void:
	_wave_at = _clock


## Which picture a block of the crowd shows now.
func pose_of(block: int) -> String:
	var own := fposmod(sin(block * 12.9898) * 43758.5453, 1.0)
	if absf(fposmod(_clock - _wave_at, 100.0) - 0.5 - posmod(block, 6) * 0.35) < 0.4 and _clock - _wave_at < 4.0:
		return "cheering_a"
	var level := _level * clampf((_calm_at - _clock) / 1.5, 0.0, 1.0)
	if level > 0.45 + own * 0.3:
		return "cheering_a" if fposmod(_clock * 2.6 + own * 3.0, 1.0) < 0.5 else "cheering_b"
	if level > 0.2:
		return "clapping" if fposmod(_clock * 3.1 + own * 5.0, 1.0) < 0.5 else "sitting"
	if _clock < _clap_until:       # all together
		return "clapping" if fposmod(_clock * 2.0, 1.0) < 0.5 else "sitting"
	return "clapping" if fposmod(_clock * 0.11 + own, 1.0) < 0.08 else "sitting"


# Placing ----------------------------------------------------------------------------------------------------------

func show_view(view: FlatView, wall_far: float, delta: float) -> void:
	_clock += delta
	_size = get_viewport_rect().size
	_ground_scale = view.scale() / 110.0
	_scale = STANDS * pow(_ground_scale, 0.35)
	_middle = view.anchor.x * _size.x
	_along = view.look.x * 110.0
	_foot = view.place(Vector3(view.look.x, 0, wall_far)).y
	for layer: Node2D in get_children():
		layer.queue_redraw()


## A strip's own pixel that is at the left of the picture.
func _left(share: float, size: float) -> float:
	return fposmod(_along * share / STANDS - _middle / size, _places.width)


## Draws a strip right across the picture. share is how far it moves for each pixel that the ground moves.
func _strip(layer: Node2D, strip: String, share: float, size: float, foot: float) -> void:
	var texture: Texture2D = _strips[strip]
	var top: float = foot + (_places.strips[strip][0] - _places.base) * size
	# A pixel less at the top and bottom, or the far side of the strip shines through there.
	layer.draw_texture_rect_region(texture, Rect2(0, top + size, _size.x, (texture.get_height() - 2) * size),
		Rect2(_left(share, size), 1, _size.x / size, texture.get_height() - 2))


## Calls paint(foot on the picture, number) for each of the places on a strip that are in view, in every repeat.
func _each(list: Array, margin: float, paint: Callable) -> void:
	var left := _left(0.5, _scale)
	for i in list.size():
		var x := fposmod(list[i][0] - left + margin, _places.width) - margin
		while x < _size.x / _scale + margin:
			paint.call(Vector2(x * _scale, _foot + (list[i][1] - _places.base) * _scale), i)
			x += _places.width


# Painting ---------------------------------------------------------------------------------------------------------

func _town_foot() -> float:
	return lerpf(_size.y * 0.5, _foot, 0.55) + 14.0


func _draw_sky() -> void:
	var low := maxf(_town_foot() - 180.0, 60.0)
	var colours := PackedColorArray([_light.top, _light.top, _light.low, _light.low])
	_sky.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(_size.x, 0), Vector2(_size.x, low), Vector2(0, low)]), colours)
	_sky.draw_rect(Rect2(0, low, _size.x, _size.y), _light.low)
	if _light.stars > 0.0:
		_sky.draw_texture_rect_region(_strips.stars, Rect2(0, 0, _size.x, 420), Rect2(0, 0, _size.x, 420), Color(1, 1, 1, _light.stars))
	var orb: Color = _light.orb
	if orb.a > 0.0:
		var at := Vector2(_light.at) * _size
		_sky.draw_circle(at, _light.size * 1.7, Color(orb, orb.a * 0.2), true, -1.0, true)
		_sky.draw_circle(at, _light.size, orb, true, -1.0, true)


func _draw_clouds() -> void:
	_clouds.draw_texture_rect_region(_strips.clouds, Rect2(0, _town_foot() - 520.0, _size.x, 396),
		Rect2(fposmod(_along * 0.03 + _clock * 4.0, _places.width), 2, _size.x, 396))


func _draw_town() -> void:
	_strip(_town, "hills", 0.12, 0.8, _town_foot())
	_town.draw_rect(Rect2(0, _town_foot() + 100.0, _size.x, _size.y), Color("5f9160"))


func _draw_windows() -> void:
	if _light.lamps > 0.1:
		_windows.modulate.a = _light.lamps
		_strip(_windows, "windows", 0.12, 0.8, _town_foot())


func _draw_stands() -> void:
	var left := _left(0.5, _scale)
	var block := floori((left - STAIRS) / BLOCK)
	var top: float = _foot + (_places.strips.sitting[0] - _places.base) * _scale
	var from := 0.0
	while from < _size.x:
		var to := (STAIRS + (block + 1) * BLOCK - left) * _scale
		var texture: Texture2D = _strips[pose_of(posmod(block, 6))]
		_stands.draw_texture_rect_region(texture, Rect2(from, top + _scale, to - from, (texture.get_height() - 2) * _scale),
			Rect2(left + from / _scale, 1, (to - from) / _scale, texture.get_height() - 2))
		from = to
		block += 1
	_each(_places.crowd_flags, 120.0, func(foot: Vector2, i: int) -> void: _flag(_stands, foot, i, 1.0))


func _draw_roof() -> void:
	_each(_places.roof_flags, 120.0, func(foot: Vector2, i: int) -> void: _flag(_roof, foot, i + 7, 0.9))
	_strip(_roof, "roof", 0.5, _scale, _foot)
	_each(_places.screens, 240.0, _screen)


func _draw_glow() -> void:
	if _light.lamps > 0.05:
		_each(_places.lamps, 200.0, func(at: Vector2, _i: int) -> void:
			var wide := 330.0 * _scale
			_glow.draw_texture_rect(_halo, Rect2(at - Vector2(wide, wide * 0.8) / 2.0, Vector2(wide, wide * 0.8)), false, Color(1, 1, 1, _light.lamps)))


func _draw_boards() -> void:
	var size := maxf(_ground_scale, 0.4)
	_strip(_boards, "boards", STANDS, size, _foot)


## A nation's flag on a pole, in the wind.
func _flag(on: Node2D, foot: Vector2, i: int, size: float) -> void:
	if _flags.is_empty():
		return
	const PARTS := 7
	var one := size * _scale
	var top := foot + Vector2(4, -100) * one
	on.draw_line(foot, top, FlatStyle.INK, 5.0 * one)
	var texture := _flags[i % _flags.size()]
	var cloth := texture.get_size() * minf(FLAG.x / texture.get_width(), FLAG.y / texture.get_height())
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colours := PackedColorArray()
	var order := PackedInt32Array()
	for k in PARTS + 1:
		var out := k / float(PARTS)
		var beat := _clock * 5.0 - out * 5.2 + i * 1.7
		var at := top + Vector2(out * cloth.x, 3.0 + sin(beat) * 6.0 * out + out * out * 5.0) * one
		points.append_array([at, at + Vector2(0, cloth.y * one)])
		uvs.append_array([Vector2(out, 0), Vector2(out, 1)])
		var tone := Color(0.86, 0.87, 0.92) if cos(beat) > 0.35 else Color(1, 1, 1)
		colours.append_array([tone, tone])
		if k > 0:
			var n := k * 2
			order.append_array([n - 2, n, n + 1, n - 2, n + 1, n - 1])
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), order, points, colours, uvs, PackedInt32Array(), PackedFloat32Array(), texture.get_rid())
	var rim := PackedVector2Array()
	for k in PARTS + 1:
		rim.append(points[k * 2])
	for k in range(PARTS, -1, -1):
		rim.append(points[k * 2 + 1])
	rim.append(points[0])
	on.draw_polyline(rim, FlatStyle.INK, 2.6 * one)


func _screen(at: Vector2, _i: int) -> void:
	var one := _scale
	var box := Rect2(at - Vector2(165, 0) * one, Vector2(330, 186) * one)
	for side: float in [-120.0, 120.0]:
		_roof.draw_line(at + Vector2(side, 180) * one, at + Vector2(side, 250) * one, FlatStyle.INK, 14.0 * one)
	_roof.draw_rect(box, FlatStyle.CANOPY)
	_roof.draw_rect(box, FlatStyle.INK, false, 3.6 * one)
	var glass := box.grow(-9.0 * one)
	_roof.draw_rect(glass, Color("20304f"))
	_roof.draw_rect(glass, FlatStyle.INK, false, 2.4 * one)
	_roof.draw_set_transform(glass.position, 0.0, Vector2.ONE * one)
	var wide := glass.size.x / one - 24.0
	for k in mini(words.size(), 5):
		var size := 34 if k == 0 else 27
		_roof.draw_string(Look.font("strong" if k == 0 else "text"), Vector2(12, 32 + k * 32), str(words[k]).to_upper() if k == 0 else str(words[k]),
			HORIZONTAL_ALIGNMENT_LEFT, wide, size, FlatStyle.SUN if k == 0 else FlatStyle.LINE)
	_roof.draw_set_transform(Vector2.ZERO)
