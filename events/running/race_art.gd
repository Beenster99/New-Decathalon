class_name RaceArt
extends RefCounted
## What the races draw themselves: hurdles, starting blocks, the player's ring and the take-off strip. Inked like the rest.
## Local places are in metres. For a runner +x is towards us and -z is ahead, to the right on the picture.

const HURDLE_HALF_M := 0.56
const HURDLE_SLANT := 0.5
const BLOCK_METAL := Color("c9ccd1")


## A bar with an ink edge, from one place to another.
static func bar(on: Flat, a: Vector3, b: Vector3, broad: float, colour: Color) -> void:
	var from := on.at(a)
	var to := on.at(b)
	var along := (to - from).normalized() * on.px(FlatStyle.CONTOUR_M)
	on.draw_line(from - along, to + along, FlatStyle.INK, on.px(broad + FlatStyle.CONTOUR_M * 2.0), true)
	on.draw_line(from, to, colour, on.px(broad), true)


static func outlined(on: Flat, corners: Array, colour: Color) -> void:
	var shape := PackedVector2Array()
	for corner: Vector3 in corners:
		shape.append(on.at(corner))
	on.draw_colored_polygon(shape, colour)
	shape.append(shape[0])
	on.draw_polyline(shape, FlatStyle.INK, on.px(FlatStyle.CONTOUR_M), true)


## A hurdle is drawn in two halves, so that a runner goes between them: the far post behind, the near one in front.
static func hurdle(body: Node3D, height: float) -> void:
	Flat.of(body, func(on: Flat) -> void: _half_hurdle(on, -1.0, height), -14)
	Flat.of(body, func(on: Flat) -> void: _half_hurdle(on, 1.0, height), 11)


## The near end is drawn a little farther back than the far end. Seen dead level, a row of hurdles would be one tall pole.
static func _half_hurdle(on: Flat, side: float, height: float) -> void:
	var metal := FlatStyle.shade(BLOCK_METAL) if side < 0.0 else BLOCK_METAL
	var white := FlatStyle.shade(FlatStyle.LINE) if side < 0.0 else FlatStyle.LINE
	var post := side * 0.5
	var back := post * HURDLE_SLANT
	bar(on, Vector3(post, 0.035, back), Vector3(post, 0.035, back + 0.6), 0.06, metal)
	bar(on, Vector3(post, 0.03, back), Vector3(post, height - 0.03, back), 0.05, metal)
	var top := height - 0.05
	bar(on, Vector3(0, top, 0), Vector3(side * HURDLE_HALF_M, top, side * HURDLE_HALF_M * HURDLE_SLANT), 0.1, white)
	on.draw_line(on.at(Vector3(side * 0.18, top, side * 0.18 * HURDLE_SLANT)), on.at(Vector3(side * 0.4, top, side * 0.4 * HURDLE_SLANT)), FlatStyle.CORAL, on.px(0.1), true)


static func blocks(on: Flat) -> void:
	bar(on, Vector3(0, 0.03, -0.38), Vector3(0, 0.03, 0.55), 0.05, BLOCK_METAL)
	for foot: Array in [[-0.12, -0.12, FlatStyle.shade(FlatStyle.CORAL)], [0.12, 0.2, FlatStyle.CORAL]]:
		var x: float = foot[0]
		var z: float = foot[1]
		outlined(on, [Vector3(x, 0.04, z - 0.07), Vector3(x, 0.22, z + 0.13), Vector3(x, 0.2, z + 0.2), Vector3(x, 0.04, z + 0.17)], foot[2])


static func ring(on: Flat) -> void:
	var line := PackedVector2Array()
	for i in 41:
		line.append(on.at(Vector3(cos(i * TAU / 40.0) * 0.62, 0.0, sin(i * TAU / 40.0) * 0.62)))
	on.draw_polyline(line, FlatStyle.INK, on.px(0.1), true)
	on.draw_polyline(line, FlatStyle.SUN, on.px(0.055), true)


## Where to take off for the next hurdle: half_m each way along the lane.
static func strip(on: Flat, half_m: float) -> void:
	outlined(on, [Vector3(-0.5, 0, -half_m), Vector3(0.5, 0, -half_m), Vector3(0.5, 0, half_m), Vector3(-0.5, 0, half_m)], FlatStyle.SUN)
