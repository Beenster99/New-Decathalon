class_name ThrowInk
extends RefCounted
## The shot, discus, javelin, flags and turf, drawn flat in the game's inked style. Each painter is given to Flat.of().
## Small things never get smaller than a set number of pixels, so that they can be followed when the view is wide.

const BRASS := Color("d9a441")
const STEEL := Color("c9d2dc")


static func contour(on: Flat) -> float:
	return clampf(on.px(FlatStyle.CONTOUR_M), 2.0, 6.0)


## How much larger than life a thing must be drawn to be at least this many pixels long.
static func grow(on: Flat, metres: float, least_px: float) -> float:
	return maxf(1.0, least_px / on.px(metres))


static func shot(on: Flat) -> void:
	var middle := on.at(Vector3.ZERO)
	var r := on.px(0.066) * grow(on, 0.132, 30.0)
	on.draw_circle(middle, r + contour(on) * 0.8, FlatStyle.INK)
	on.draw_circle(middle, r, FlatStyle.shade(BRASS))
	on.draw_circle(middle + Vector2(r * 0.16, -r * 0.16), r * 0.8, BRASS)
	on.draw_circle(middle + Vector2(r * 0.36, -r * 0.4), r * 0.2, FlatStyle.light(FlatStyle.light(BRASS)))


## A disc seen from whatever side it is turned to us.
static func discus(on: Flat) -> void:
	var big := grow(on, 0.22, 50.0)
	_disc(on, 0.11 * big, 0.022 * big, contour(on) * 1.8, FlatStyle.INK)
	_disc(on, 0.11 * big, 0.022 * big, 0.0, STEEL)
	_disc(on, 0.085 * big, 0.03 * big, 0.0, FlatStyle.CORAL)
	_disc(on, 0.035 * big, 0.034 * big, 0.0, FlatStyle.LINE)


static func _disc(on: Flat, r: float, thick: float, edge: float, colour: Color) -> void:
	var points := PackedVector2Array()
	for i in 20:
		var around := Vector3(cos(i * TAU / 20.0), 0, sin(i * TAU / 20.0)) * r
		points.append(on.at(around + Vector3(0, thick / 2.0, 0)))
		points.append(on.at(around - Vector3(0, thick / 2.0, 0)))
	var hull := Geometry2D.convex_hull(points)
	if hull.size() < 4:
		return
	on.draw_colored_polygon(hull.slice(1), colour)
	if edge > 0.0:
		on.draw_polyline(hull, colour, edge, true)


## The point is at -Z and the grip in the middle.
static func javelin(on: Flat) -> void:
	var half := Javelin.LENGTH / 2.0 * grow(on, Javelin.LENGTH, 124.0)
	var tail := on.at(Vector3(0, 0, half))
	var point := on.at(Vector3(0, 0, -half))
	var thick := maxf(on.px(0.034), 5.0)
	var line := contour(on)
	var along := point - tail
	if along.length() < 2.0:
		return
	var way := along.normalized()
	on.draw_line(tail - way * line, point - way * thick, FlatStyle.INK, thick + line * 1.6, true)
	on.draw_colored_polygon(PackedVector2Array([point + way * thick * 1.6, point - way * thick * 2.0 + way.orthogonal() * (thick * 0.5 + line * 0.8),
		point - way * thick * 2.0 - way.orthogonal() * (thick * 0.5 + line * 0.8)]), FlatStyle.INK)
	on.draw_line(tail, tail + along * 0.88, FlatStyle.LINE, thick, true)
	on.draw_line(tail + along * 0.88, point - way * thick, STEEL, thick, true)
	on.draw_line(tail + along * 0.455, tail + along * 0.545, FlatStyle.CORAL, thick * 1.25)
	on.draw_line(tail + along * 0.14, tail + along * 0.18, FlatStyle.CORAL, thick)
	on.draw_line(tail + along * 0.21, tail + along * 0.225, FlatStyle.TEAL, thick)


## A stick in the turf with the thrower's flag. The local player's is taller and carries the distance.
static func flag(on: Flat, picture: Texture2D, colour: Color, text: String) -> void:
	var mine := text != ""
	var tall := (1.25 if mine else 0.75)
	tall *= grow(on, tall, 84.0 if mine else 46.0)
	var foot := on.at(Vector3.ZERO)
	var top := foot - Vector2(0, on.px(tall))
	var line := contour(on)
	var high := on.px(tall) * (0.36 if mine else 0.42)
	var broad := high * 1.5
	if picture != null:
		broad = high * picture.get_width() / picture.get_height()
	on.draw_line(foot + Vector2(-high * 0.12, 1), foot + Vector2(high * 0.75, 1), Color(FlatStyle.INK, 0.25), line * 1.4)
	on.draw_line(foot, top - Vector2(0, line), FlatStyle.INK, line * 2.2)
	on.draw_line(foot, top, FlatStyle.LINE, line * 0.8)
	var cloth := Rect2(top + Vector2(line * 0.8, line * 0.5), Vector2(broad, high))
	on.draw_rect(cloth.grow(line * 0.8), FlatStyle.INK)
	if picture != null:
		on.draw_texture_rect(picture, cloth, false)
	else:
		on.draw_rect(cloth, colour)
	if mine:
		words(on, text, top + Vector2(broad / 2.0, -line * 3.0), clampf(on.px(0.34), 30.0, 64.0), FlatStyle.LINE)


## Inked words, their middle standing on this place.
static func words(on: Flat, text: String, at: Vector2, size: float, colour: Color) -> void:
	var font := Look.font("strong")
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size)).x
	var from := at - Vector2(wide / 2.0, 0)
	on.draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size), int(size * 0.24), FlatStyle.INK)
	on.draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size), colour)


## Clods thrown up by a landing. age is in seconds.
static func turf(on: Flat, age: float) -> void:
	var fade := clampf(1.6 - age * 1.6, 0.0, 1.0)
	if fade <= 0.0:
		return
	for i in 11:
		var out := sin(i * 2.4) * 0.9 + 0.5
		var up := 1.6 + 1.5 * absf(sin(i * 5.1))
		var place := Vector3(cos(i * 3.3) * 0.2 * age, maxf(up * age - 4.9 * age * age, 0.0), -out * minf(age, 0.6))
		var r := maxf(on.px(0.035), 3.0) * (0.7 + 0.5 * absf(cos(i * 1.7))) * fade
		on.draw_circle(on.at(place), r + 1.5, FlatStyle.INK)
		on.draw_circle(on.at(place), r, FlatStyle.GRASS_SHADE if i % 3 else Color("8a6a45"))


## Where the throw would go if the hand opened now: a short dashed arrow along -Z.
static func guide(on: Flat, good: bool, from: float) -> void:
	var colour := FlatStyle.SUN if good else FlatStyle.LINE
	var line := maxf(on.px(0.045), 4.0)
	for coat in 2:
		for i in 3:
			var a := on.at(Vector3(0, 0, -from - i * 0.34))
			var b := on.at(Vector3(0, 0, -from - i * 0.34 - 0.2))
			on.draw_line(a, b, FlatStyle.INK if coat == 0 else colour, line + (line * 0.9 if coat == 0 else 0.0))
		var tip := on.at(Vector3(0, 0, -from - 1.2))
		var way := (tip - on.at(Vector3.ZERO)).normalized()
		var size := line * (2.9 if coat == 0 else 2.0)
		var middle := tip - way * line * 1.2
		on.draw_colored_polygon(PackedVector2Array([middle + way * size * 1.25, middle - way * size * 0.7 + way.orthogonal() * size,
			middle - way * size * 0.7 - way.orthogonal() * size]), FlatStyle.INK if coat == 0 else colour)
