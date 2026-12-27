class_name Ground
extends Node2D
## Everything fixed on the ground: grass, lanes and their lines, runways, pits, mats, circles, the cage and the landing sectors.
## All of it comes from TrackPlan, so it is drawn exactly where the events measure. Places here are along, up, far: see FlatView.

const HALF := TrackPlan.LANES * TrackPlan.LANE_WIDTH / 2.0
const RACES := ["100m", "110m_hurdles", "400m", "1500m"]
const MOWN := 8.0                     ## metres of grass in each shade
const BESIDE := 0.65                  ## how far behind the lanes the little boards stand
const APRON := Color("2b456f")        ## the dark surface round the runways
const CINDER := Color("c9a77c")
const CONCRETE := Color("d8d3c6")
## Arcs in a landing sector: the first, the last, every so many metres, and a number on every so many.
const ARCS := {&"shot": [6, 24, 1, 2], &"discus": [20, 80, 5, 10], &"javelin": [20, 100, 5, 10]}

var event_id := "100m"
var fine := true
var _view: FlatView
var _wall := 6.0
var _scale := 110.0
var _size := Vector2()
var _from := 0.0                      ## the picture's left and right edges, along
var _to := 0.0
var _tint := ShaderMaterial.new()
var _wet := 0.0
var _paper := Node2D.new()
var _sheets := {}                     ## kept here, or they would be gone before the picture is drawn


func _init() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_tint.shader = load("res://stadium/textures/tint.gdshader")
	material = _tint
	for sheet: String in ["paper", "brush", "tufts", "grains", "puddles"]:
		_sheets[sheet] = load("res://stadium/textures/%s.png" % sheet)
	add_child(_paper)
	_paper.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_paper.draw.connect(func() -> void:
		_paper.draw_texture_rect(_sheets.paper, Rect2(Vector2.ZERO, _size), true))


func set_light(now: Dictionary, rain: float) -> void:
	var tint: Color = now.tint
	tint.a *= 0.4
	_wet = clampf(rain * 1.6, 0.0, 1.0)
	_tint.set_shader_parameter("tint", tint.lerp(Color(0.10, 0.16, 0.26, maxf(tint.a, 0.25)), _wet))


func show_view(view: FlatView, wall_far: float) -> void:
	_view = view
	_wall = wall_far
	_scale = view.scale()
	var size := get_viewport_rect().size
	if size != _size:
		_size = size
		_paper.queue_redraw()
	_from = view.look.x - view.anchor.x * _size.x / _scale
	_to = _from + _size.x / _scale
	queue_redraw()


func _draw() -> void:
	if _view == null:
		return
	_grass()
	if _view.course == &"track" or event_id in RACES or _wall < 8.0:
		_track()
		_race_lines()
		_beside_track()
	else:
		_track()
		match event_id:
			"long_jump": _long_jump()
			"high_jump": _high_jump()
			"pole_vault": _pole_vault()
			"shot_put": _shot()
			"discus": _discus()
			"javelin": _javelin()
	draw_rect(Rect2(_across(_from, _wall), Vector2(_size.x, _px(0.09, 3.0))), Color(FlatStyle.INK, 0.35))      # the shadow of the boards
	if _wet > 0.0:
		_sheet("puddles", _at(_from, _wall), Vector2(_size.x, _size.y), 1.6, Color(1, 1, 1, _wet * 0.8))


# Tools ------------------------------------------------------------------------------------------------------------

## On the picture, for a place on the ground.
func _at(along: float, far: float, up := 0.0) -> Vector2:
	return _view.place(Vector3(along, up, far))


## The same without looking for the nearest lap, for what runs right across the picture.
func _across(along: float, far: float) -> Vector2:
	return Vector2((along - _from) * _scale, _at(_view.look.x, far).y)


func _px(metres: float, least := 0.0) -> float:
	return maxf(metres * _scale, least)


## The ink line's thickness: never so thin that it is lost, nor so thick that it shouts.
func _ink() -> float:
	return clampf(FlatStyle.CONTOUR_M * _scale, 1.4, 5.0)


## A hand's unsteadiness, always the same at the same place.
static func _unsteady(k: float) -> float:
	return fposmod(sin(k * 91.7) * 47453.5453, 1.0) - 0.5


## A line between two places on the picture, drawn by a hand that is not quite steady.
func _stroke(a: Vector2, b: Vector2, thick: float, colour: Color, seed := 1.0) -> void:
	var parts := clampi(int(a.distance_to(b) / 90.0), 1, 24)
	var side := (b - a).orthogonal().normalized() * clampf(_scale / 110.0, 0.4, 1.4)
	var points := PackedVector2Array()
	for k in parts + 1:
		points.append(a.lerp(b, k / float(parts)) + side * (_unsteady(seed + k) * 1.8 if k > 0 and k < parts else 0.0))
	draw_polyline(points, colour, thick)


## A line painted on the ground right across the picture.
func _long_line(far: float, wide: float, colour: Color, least := 1.5, limit_a := -INF, limit_b := INF) -> void:
	var a := maxf(_from - 1.0, limit_a)
	var b := minf(_to + 1.0, limit_b)
	if a >= b:
		return
	const STEP := 1.7                 # the unsteady places stay with the ground as it goes by
	var step := STEP * maxf(1.0, roundf(40.0 / _scale))
	var points := PackedVector2Array([_across(a, far)])
	var k := ceili(a / step)
	while k * step < b:
		if k * step > a:
			points.append(_across(k * step, far) + Vector2(0, _unsteady(k + far * 3.1) * _scale * 0.018))
		k += 1
	points.append(_across(b, far))
	draw_polyline(points, colour, _px(wide, least))


func _band(far_a: float, far_b: float, colour: Color, along_a := -INF, along_b := INF) -> Rect2:
	var a := _across(maxf(_from, along_a), maxf(far_a, far_b))
	var b := _across(minf(_to, along_b), minf(far_a, far_b))
	var box := Rect2(a, b - a)
	if box.size.x > 0.0:
		draw_rect(box, colour)
	return box


## A small sheet of brush marks or tufts laid over a place, fixed to the ground.
func _sheet(sheet: String, from: Vector2, size: Vector2, grow := 1.0, tint := Color.WHITE) -> void:
	if not fine or size.x <= 0.0 or size.y <= 0.0:
		return
	var texture: Texture2D = _sheets[sheet]
	var one := _scale / 110.0 * grow
	var origin := Vector2(fposmod(_from * _scale + from.x, texture.get_width() * one), fposmod(from.y - _at(_view.look.x, 0.0).y, texture.get_height() * one)) / one
	draw_texture_rect_region(texture, Rect2(from, size), Rect2(origin, size / one), tint)


func _shape(points: PackedVector2Array, colour: Color, ink := true) -> void:
	draw_colored_polygon(points, colour)
	if ink:
		var rim := points.duplicate()
		rim.append(points[0])
		rim.append(points[1])
		draw_polyline(rim, FlatStyle.INK, _ink())


func _box_points(along_a: float, along_b: float, far_a: float, far_b: float, up := 0.0) -> PackedVector2Array:
	return PackedVector2Array([_at(along_a, far_b, up), _at(along_b, far_b, up), _at(along_b, far_a, up), _at(along_a, far_a, up)])


## A block standing on the ground: its near side and its top.
func _block(along_a: float, along_b: float, far_a: float, far_b: float, high: float, top: Color, side: Color) -> void:
	_shape(_box_points(along_a, along_b, far_a, far_b, high), top)
	_shape(PackedVector2Array([_at(along_a, far_a, high), _at(along_b, far_a, high), _at(along_b, far_a), _at(along_a, far_a)]), side)


func _seen(along: float, margin: float) -> bool:
	if _view.course == &"track":
		var off := fposmod(along - _view.look.x + TrackPlan.LAP / 2.0, TrackPlan.LAP) - TrackPlan.LAP / 2.0
		return off > _from - _view.look.x - margin and off < _to - _view.look.x + margin
	return along > _from - margin and along < _to + margin


## Part of a circle on the ground. Degrees count from straight ahead, towards us.
func _arc(middle: Vector3, radius: float, from_deg: float, to_deg: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var parts := clampi(int(absf(to_deg - from_deg) / 180.0 * PI * radius * _scale / 14.0), 6, 72)
	for k in parts + 1:
		var a := deg_to_rad(lerpf(from_deg, to_deg, k / float(parts)))
		out.append(_at(middle.x + cos(a) * radius, middle.z - sin(a) * radius))
	return out


## A little board on two legs with words on it. high is the board's own height.
func _plate(along: float, far: float, words: String, high: float, ground: Color, fore: Color, least := 24.0) -> void:
	if not _seen(along, 3.0):
		return
	var tall := _px(high, least)
	var font := Look.font("strong")
	var size := int(tall * 0.86)
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + tall * 0.5
	var foot := _at(along, far)
	var ink := maxf(_ink() * 0.8, 1.4)
	for side: float in [-0.32, 0.32]:
		draw_line(foot + Vector2(side * wide, 0), foot + Vector2(side * wide, -tall * 0.5), FlatStyle.INK, ink * 1.4)
	var box := Rect2(foot + Vector2(-wide / 2.0, -tall * 1.4), Vector2(wide, tall))
	draw_rect(box, ground)
	draw_rect(box, FlatStyle.INK, false, ink)
	draw_string(font, box.position + Vector2(tall * 0.25, tall * 0.81), words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, fore)


## Words painted flat on the ground.
func _painted(along: float, far: float, words: String, high: float, colour: Color) -> void:
	if not _seen(along, 4.0):
		return
	var font := Look.font("strong")
	const SIZE := 64
	var one := high * _scale / (SIZE * 0.7)
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
	draw_set_transform(_at(along, far - high / 2.0), 0.0, Vector2(one, one * FlatView.LIFT * 1.25))
	draw_string(font, Vector2(-wide / 2.0, 0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, colour)
	draw_set_transform(Vector2.ZERO)


# Grass and track --------------------------------------------------------------------------------------------------

func _grass() -> void:
	var top := _at(_view.look.x, _wall).y
	draw_rect(Rect2(0, top, _size.x, _size.y - top), FlatStyle.GRASS)
	var k := floori(_from / MOWN)
	while k * MOWN < _to:
		if posmod(k, 2) == 0:
			var x := (k * MOWN - _from) * _scale
			draw_rect(Rect2(x, top, MOWN * _scale, _size.y - top), FlatStyle.GRASS_SHADE)
		k += 1
	_sheet("tufts", Vector2(0, top), Vector2(_size.x, _size.y - top))


func _track() -> void:
	if _at(_view.look.x, HALF).y > _size.y:
		return
	var box := _band(-HALF, HALF, FlatStyle.TRACK)
	for lane in range(1, TrackPlan.LANES, 2):
		_band(HALF - lane * TrackPlan.LANE_WIDTH, HALF - (lane + 1) * TrackPlan.LANE_WIDTH, FlatStyle.TRACK.lerp(FlatStyle.TRACK_SHADE, 0.45))
	_sheet("brush", box.position, box.size)
	_long_line(HALF + 0.05, 0.05, FlatStyle.INK, 2.0)
	_long_line(-HALF - 0.05, 0.05, FlatStyle.INK, 2.0)
	for lane in TrackPlan.LANES + 1:
		_long_line(HALF - lane * TrackPlan.LANE_WIDTH, TrackPlan.LINE, FlatStyle.LINE)


func _line_across(a: Vector3, b: Vector3, wide := 0.05) -> void:
	if _seen(a.x, 3.0):
		_stroke(_view.place(a), _view.place(b), _px(wide, 2.0), FlatStyle.LINE, a.x)


func _race_lines() -> void:
	var on := _view.course
	var finish := 0.0 if on == &"track" else -TrackPlan.FINISH_Z
	var is_long := event_id == "400m" or event_id == "1500m"
	_line_across(Vector3(finish, 0, -HALF), Vector3(finish, 0, HALF), 0.09)
	for step in 4:     # a checked strip, so that the finish is seen from afar
		for lane in TrackPlan.LANES * 2:
			if (step + lane) % 2 == 0 and _seen(finish, 4.0):
				var far := HALF - lane * TrackPlan.LANE_WIDTH / 2.0
				draw_colored_polygon(_box_points(finish + 0.2 + step * 0.3, finish + 0.5 + step * 0.3, far - TrackPlan.LANE_WIDTH / 2.0, far), Color(FlatStyle.LINE, 0.9))
	if event_id == "1500m":
		var last := Vector3.INF
		for i in 13:
			var out := lerpf(0.0, TrackPlan.LANES * TrackPlan.LANE_WIDTH, i / 12.0)
			var here := FlatView.flat_on(TrackPlan.on_track(out, 300.0 - TrackPlan.mass_start_shift(out)).origin, &"track")
			if last != Vector3.INF:
				_line_across(last, here)
			last = here
		return
	for lane in range(1, TrackPlan.LANES + 1):
		var far := HALF - (lane - 0.5) * TrackPlan.LANE_WIDTH
		var start := finish - 100.0
		if event_id == "110m_hurdles":
			start = finish - 110.0
		elif event_id == "400m":
			start = finish      # one lap, and all level: on the unrolled lap a stagger would show gaps that are not there
		_line_across(Vector3(start, 0, far - TrackPlan.LANE_WIDTH / 2.0), Vector3(start, 0, far + TrackPlan.LANE_WIDTH / 2.0))
		_painted(start - 1.5, far, str(lane), 0.75, FlatStyle.LINE)
		if not is_long:
			_painted(finish + 2.3, far, str(lane), 0.75, FlatStyle.LINE)


## Metres still to run, on little boards, and the finish flag.
func _beside_track() -> void:
	var far := HALF + BESIDE
	if _view.course == &"track":
		for past in range(50, 400, 50):
			_plate(past, far, "%d m" % (400 - past), 0.42, FlatStyle.CANOPY, FlatStyle.INK)
		_finish_flag(0.0, far)
	else:
		for left in range(10, 100, 10):
			_plate(-TrackPlan.FINISH_Z - left, far, "%d m" % left, 0.42, FlatStyle.CANOPY, FlatStyle.INK)
		_finish_flag(-TrackPlan.FINISH_Z, far)


func _finish_flag(along: float, far: float) -> void:
	if not _seen(along, 3.0):
		return
	var sway := sin(Time.get_ticks_msec() / 700.0) * 0.05
	var cloth := PackedVector2Array([_at(along, far, 3.1), _at(along + 0.4, far, 3.2), _at(along + 0.78 + sway, far, 2.8), _at(along + 0.74 + sway * 1.6, far, 0.75), _at(along, far, 0.6)])
	draw_line(_at(along, far), _at(along, far, 3.15), FlatStyle.INK, _px(0.09))
	_shape(cloth, FlatStyle.CORAL)
	var size := int(_px(0.52))
	draw_set_transform(_at(along + 0.56 + sway, far, 0.85), -PI / 2.0)
	draw_string(Look.font("display"), Vector2.ZERO, "FINISH", HORIZONTAL_ALIGNMENT_LEFT, -1, size, FlatStyle.LINE)
	draw_set_transform(Vector2.ZERO)


# Jumps ------------------------------------------------------------------------------------------------------------

## A jumping event's own x and z, as along and far.
static func _in(place: Transform3D, x: float, z: float) -> Vector2:
	var world := place * Vector3(x, 0, z)
	return Vector2(-world.z, -world.x)


func _rect(place: Transform3D, rect: Rect2, up := 0.0) -> PackedVector2Array:
	var a := _in(place, rect.end.x, rect.end.y)
	var b := _in(place, rect.position.x, rect.position.y)
	return _box_points(a.x, b.x, a.y, b.y, up)


func _runway(place: Transform3D, length: float, from := 0.0) -> void:
	var a := _in(place, 0, length)
	var b := _in(place, 0, from)
	var half := TrackPlan.RUNWAY_WIDTH / 2.0
	_band(a.y - half - 0.5, a.y + half + 0.5, APRON, a.x - 0.8, b.x)
	var box := _band(a.y - half, a.y + half, FlatStyle.TRACK, a.x, b.x)
	_sheet("brush", box.position, box.size)
	for side: float in [-half, half]:
		_long_line(a.y + side, TrackPlan.LINE, FlatStyle.LINE, 1.5, a.x, b.x)
	for side: float in [-half - 0.5, half + 0.5]:
		_long_line(a.y + side, FlatStyle.CONTOUR_M, FlatStyle.INK, 1.4, a.x - 0.8, b.x)
	for metres in range(5, int(length), 5):       # for finding the run-up
		var x := a.x + length - metres
		_painted(x, a.y - half - 0.24, str(metres), 0.3, Color(FlatStyle.LINE, 0.8))
		_stroke(_at(x + 0.35, a.y - half - 0.1), _at(x + 0.35, a.y - half - 0.42), _px(0.04, 1.5), FlatStyle.LINE)


func _mat(place: Transform3D, rect: Rect2, top: float, colour: Color) -> void:
	var a := _in(place, rect.end.x, rect.end.y)
	var b := _in(place, rect.position.x, rect.position.y)
	if not _seen((a.x + b.x) / 2.0, 6.0):
		return
	_block(a.x, b.x, a.y, b.y, top, colour, FlatStyle.TEAL)
	var words := "Snoutley" if place == TrackPlan.POLE_VAULT else "fizzwick"
	if b.x - a.x > 3.0:
		var font := Look.font("display")
		var size := int(_px(0.42, 6.0))
		var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		draw_string(font, _at((a.x + b.x) / 2.0, a.y, top * 0.5 - 0.16) - Vector2(wide / 2.0, 0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, FlatStyle.LINE)
	var in_by := 0.22
	draw_polyline(_box_points(a.x + in_by, b.x - in_by, a.y + in_by * 2.0, b.y - in_by * 2.0, top), FlatStyle.light(colour), _px(0.06, 1.5))


func _long_jump() -> void:
	var place := TrackPlan.LONG_JUMP
	_runway(place, TrackPlan.JUMP_RUNWAY_M, TrackPlan.SAND.end.y)
	var edge := TrackPlan.SAND.grow(0.14)
	_shape(_rect(place, edge), FlatStyle.CANOPY)
	var sand := _rect(place, TrackPlan.SAND)
	draw_colored_polygon(sand, FlatStyle.SAND)
	_sheet("grains", sand[0], sand[2] - sand[0])
	draw_colored_polygon(PackedVector2Array([sand[0], sand[1], sand[1] + Vector2(0, _px(0.08)), sand[0] + Vector2(0, _px(0.08))]), FlatStyle.shade(FlatStyle.SAND))
	sand.append(sand[0])
	draw_polyline(sand, FlatStyle.INK, _ink() * 0.8)
	var half := TrackPlan.RUNWAY_WIDTH / 2.0
	_shape(_rect(place, Rect2(-half, 0, half * 2.0, TrackPlan.BOARD_M)), FlatStyle.LINE)
	_shape(_rect(place, Rect2(-half, -0.1, half * 2.0, 0.1)), FlatStyle.CORAL)
	for metres in range(3, 11):
		var at := _in(place, TrackPlan.SAND.position.x - 0.45, -metres)
		_plate(at.x, at.y, str(metres), 0.3, FlatStyle.CANOPY, FlatStyle.INK, 20.0)
	# Somebody has to level it again.
	var rake := _in(place, TrackPlan.SAND.position.x - 0.9, -11.9)
	draw_line(_at(rake.x, rake.y), _at(rake.x + 0.5, rake.y, 1.5), FlatStyle.INK, _px(0.07))
	draw_line(_at(rake.x, rake.y), _at(rake.x + 0.5, rake.y, 1.5), Color("b98d5c"), _px(0.035))
	draw_line(_at(rake.x + 0.2, rake.y, 1.55), _at(rake.x + 0.8, rake.y, 1.42), FlatStyle.INK, _px(0.09))


func _high_jump() -> void:
	var place := TrackPlan.HIGH_JUMP
	var bar := _in(place, 0, 0)
	# The whole half circle at this end is laid with the track's surface.
	var box := _band(HALF, _wall, FlatStyle.TRACK.lerp(FlatStyle.TRACK_SHADE, 0.25), -TrackPlan.FINISH_Z + 2.0, bar.x + 9.0)
	_sheet("brush", box.position, box.size, 1.3)
	for x: float in [-TrackPlan.FINISH_Z + 2.0, bar.x + 9.0]:
		_stroke(_at(x, _wall), _at(x, HALF), _px(TrackPlan.LINE, 2.0), FlatStyle.LINE, x)
	# The line that the bar must be cleared beyond.
	_stroke(_at(bar.x, bar.y - 5.0), _at(bar.x, bar.y + 5.0), _px(TrackPlan.LINE, 2.0), FlatStyle.LINE)
	for metres in range(5, 20, 5):
		draw_polyline(_arc(Vector3(bar.x, 0, bar.y), metres, 180.0, 90.0), Color(FlatStyle.LINE, 0.22), _px(0.04, 1.5))
	_mat(place, TrackPlan.HIGH_JUMP_MAT, TrackPlan.HIGH_JUMP_MAT_TOP, FlatStyle.CORAL)


func _pole_vault() -> void:
	var place := TrackPlan.POLE_VAULT
	_runway(place, TrackPlan.JUMP_RUNWAY_M + TrackPlan.VAULT_BOX_M, -0.6)
	_mat(place, TrackPlan.VAULT_MAT, TrackPlan.VAULT_MAT_TOP, FlatStyle.CORAL)
	var far_piece: Rect2 = Solids.VAULT_SIDES[0]
	var near_piece: Rect2 = Solids.VAULT_SIDES[1]
	_mat(place, far_piece, TrackPlan.VAULT_MAT_TOP, FlatStyle.CORAL)
	# The box: steel, deepest at its far end.
	var a := _in(place, 0, TrackPlan.VAULT_BOX_M)
	var b := _in(place, 0, 0)
	_shape(PackedVector2Array([_at(a.x, a.y + 0.3), _at(b.x, b.y + 0.21), _at(b.x, b.y - 0.21), _at(a.x, a.y - 0.3)]), Color("aeb6bd"))
	draw_colored_polygon(PackedVector2Array([_at(b.x - 0.28, b.y + 0.2), _at(b.x, b.y + 0.2), _at(b.x, b.y - 0.2), _at(b.x - 0.28, b.y - 0.2)]), Color("5d6872"))
	_mat(place, near_piece, TrackPlan.VAULT_MAT_TOP, FlatStyle.CORAL)


# Throws -----------------------------------------------------------------------------------------------------------

func _sector(throw: StringName, surface: Color) -> void:
	var middle := FlatView.flat_on(TrackPlan.throw_centre(throw), &"straight")
	var radius := TrackPlan.throw_radius(throw)
	var half: float = TrackPlan.SECTOR_DEGREES[throw] / 2.0
	var arcs: Array = ARCS[throw]
	var reach: float = radius + arcs[1] + arcs[2] * 0.6
	if surface.a > 0.0:
		var field := _arc(middle, reach, -half, half)
		var back := _arc(middle, radius, half, -half)
		field.append_array(back)
		draw_colored_polygon(field, surface)
	for metres in range(arcs[0], arcs[1] + 1, arcs[2]):
		if not _seen(middle.x + radius + metres, radius + metres * 0.1 + 2.0):
			continue
		var numbered: bool = metres % int(arcs[3]) == 0
		draw_polyline(_arc(middle, radius + metres, -half, half), Color(FlatStyle.LINE, 0.95 if numbered else 0.5), _px(0.05, 2.0 if numbered else 1.3))
	for side: float in [-half, half]:
		var way := Vector2(cos(deg_to_rad(side)), -sin(deg_to_rad(side)))
		var a := Vector2(middle.x, middle.z) + way * radius
		var b := Vector2(middle.x, middle.z) + way * reach
		_stroke(_at(a.x, a.y), _at(b.x, b.y), _px(0.05, 2.5), FlatStyle.LINE)
	for metres in range(arcs[0], arcs[1] + 1, arcs[2]):
		if metres % int(arcs[3]) == 0:
			var out := deg_to_rad(half)
			var at := Vector2(middle.x + cos(out) * (radius + metres), middle.z - sin(out) * (radius + metres) - maxf(0.5, 26.0 / _scale / FlatView.LIFT))
			_plate(at.x, at.y, str(metres), 0.42, FlatStyle.CANOPY, FlatStyle.INK, 26.0)


func _circle(place: Vector3, radius: float) -> void:
	var at := FlatView.flat_on(place, &"straight")
	if not _seen(at.x, 8.0):
		return
	_shape(_arc(at, radius + 1.0, 0, 360), APRON)
	var rim := _arc(at, radius + 0.07, 0, 360)
	_shape(rim, FlatStyle.LINE)
	draw_colored_polygon(_arc(at, radius, 0, 360), CONCRETE)
	draw_polyline(_arc(at, radius, 0, 360), FlatStyle.INK, _ink() * 0.7)
	# The line at each side that a thrower must leave behind.
	for side: float in [-1.0, 1.0]:
		_stroke(_at(at.x, at.z + side * (radius + 0.07)), _at(at.x, at.z + side * (radius + 0.82)), _px(0.05, 2.0), FlatStyle.LINE)


func _shot() -> void:
	_sector(&"shot", CINDER)
	_circle(TrackPlan.SHOT_CIRCLE, TrackPlan.SHOT_RADIUS)
	var at := FlatView.flat_on(TrackPlan.SHOT_CIRCLE, &"straight")
	const HIGH := 0.1
	var wide := Solids.STOP_BOARD_DEGREES
	var inner := _arc(at, TrackPlan.SHOT_RADIUS, wide, -wide)
	var board := _arc(at, TrackPlan.SHOT_RADIUS + Solids.STOP_BOARD_M, -wide, wide)
	board.append_array(inner)
	_shape(board, FlatStyle.shade(FlatStyle.LINE))
	for i in board.size():
		board[i].y -= _px(HIGH)
	_shape(board, FlatStyle.LINE)


func _discus() -> void:
	_sector(&"discus", Color(0, 0, 0, 0))
	var at := FlatView.flat_on(TrackPlan.DISCUS_CIRCLE, &"straight")
	if _seen(at.x, 9.0):
		_cage(at)
	_circle(TrackPlan.DISCUS_CIRCLE, TrackPlan.DISCUS_RADIUS)


## Only the far half stands, so that nothing hides the thrower. The near half shows as its posts' feet.
func _cage(at: Vector3) -> void:
	const HIGH := Solids.CAGE_HEIGHT
	var feet: Array[Vector2] = []
	for corner: Vector3 in Solids.CAGE:
		feet.append(Vector2(at.x - corner.z, at.z - corner.x))
	var net := Color(FlatStyle.LINE, 0.55)
	for i in 4:
		var a := feet[i]
		var b := feet[i + 1]
		var parts := maxi(int(a.distance_to(b) / (0.45 if _scale > 40.0 else 1.2)), 1)
		var lines := PackedVector2Array()
		for k in parts + 1:
			var c := a.lerp(b, k / float(parts))
			lines.append_array([_at(c.x, c.y), _at(c.x, c.y, HIGH)])
		var rows := int(HIGH / (0.45 if _scale > 40.0 else 1.2))
		for k in rows + 1:
			var up := HIGH * k / rows
			lines.append_array([_at(a.x, a.y, up), _at(b.x, b.y, up)])
		draw_multiline(lines, net, maxf(_ink() * 0.45, 1.0))
	for i in 5:
		var foot := _at(feet[i].x, feet[i].y)
		var top := _at(feet[i].x, feet[i].y, HIGH)
		draw_line(foot, top, FlatStyle.INK, _px(0.17, 3.0))
		draw_line(foot, top, FlatStyle.TEAL, _px(0.11, 1.6))
	for i in range(4, 8):
		draw_dashed_line(_at(feet[i].x, feet[i].y), _at(feet[i + 1].x, feet[i + 1].y), Color(FlatStyle.LINE, 0.8), _px(0.05, 1.5), _px(0.3, 4.0))
		var foot := _at(feet[i + 1].x, feet[i + 1].y)
		draw_line(foot, foot - Vector2(0, _px(0.35)), FlatStyle.INK, _px(0.17, 3.0))
		draw_line(foot - Vector2(0, _px(0.03)), foot - Vector2(0, _px(0.32)), FlatStyle.TEAL, _px(0.11, 1.6))


func _javelin() -> void:
	_sector(&"javelin", Color(0, 0, 0, 0))
	var line := FlatView.flat_on(TrackPlan.JAVELIN_LINE, &"straight")
	var half := TrackPlan.JAVELIN_RUNWAY_WIDTH / 2.0
	var middle := Vector3(line.x - TrackPlan.JAVELIN_ARC_RADIUS, 0, line.z)
	var angle := rad_to_deg(asin(half / TrackPlan.JAVELIN_ARC_RADIUS))
	var nose := middle.x + cos(deg_to_rad(angle)) * TrackPlan.JAVELIN_ARC_RADIUS
	var start := line.x - TrackPlan.JAVELIN_RUNWAY_M
	# The runway ends in the arc.
	var from := maxf(start, _from - 1.0)
	if from < nose:
		var arc := _arc(middle, TrackPlan.JAVELIN_ARC_RADIUS, -angle, angle)
		var runway := PackedVector2Array([_at(from, line.z - half)])
		var bend := arc.duplicate()
		# _arc counts towards us, so its first point is on the far side.
		bend.reverse()
		runway.append_array(bend)
		runway.append(_at(from, line.z + half))
		draw_colored_polygon(runway, FlatStyle.TRACK)
		var box := Rect2(_across(from, line.z + half), Vector2((minf(nose, _to) - from) * _scale, half * 2.0 * FlatView.LIFT * _scale))
		_sheet("brush", box.position, box.size)
		for side: float in [-half, half]:
			_long_line(line.z + side, TrackPlan.LINE, FlatStyle.LINE, 1.5, start, nose)
			_long_line(line.z + side * 1.035, FlatStyle.CONTOUR_M, FlatStyle.INK, 1.4, start, nose)
		for metres in range(5, int(TrackPlan.JAVELIN_RUNWAY_M), 5):
			_painted(line.x - metres, line.z - half + 0.35, str(metres), 0.4, Color(FlatStyle.LINE, 0.8))
		draw_polyline(arc, FlatStyle.LINE, _px(0.07, 3.0))
		for side: float in [-1.0, 1.0]:
			_stroke(_at(nose, line.z + side * half), _at(nose, line.z + side * (half + 0.75)), _px(0.07, 3.0), FlatStyle.LINE)
