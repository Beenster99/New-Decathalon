class_name JumpInk
extends RefCounted
## How the jumping events draw their own things: inked by hand, flat colours, one shaded tone. See INTERFACES.md, "The picture".


## A small steady wobble in metres, so that a line looks drawn and does not shiver from frame to frame.
static func wobble(seed_value: int, i: int) -> float:
	return sin(i * 2.7 + seed_value * 1.9) * 0.5 + sin(i * 1.13 + seed_value * 4.1) * 0.5


## A rod through these places on the picture. broad is its thickness in metres. shades below the middle on its lower side.
static func rod(on: Flat, points: PackedVector2Array, broad: float, colour: Color) -> void:
	var ink := on.px(FlatStyle.CONTOUR_M)
	var wide := on.px(broad)
	on.draw_polyline(points, FlatStyle.INK, wide + ink * 2.0, true)
	for end: Vector2 in [points[0], points[-1]]:
		on.draw_circle(end, wide / 2.0 + ink, FlatStyle.INK, true, -1.0, true)
	on.draw_polyline(points, colour, wide, true)
	for end: Vector2 in [points[0], points[-1]]:
		on.draw_circle(end, wide / 2.0, colour, true, -1.0, true)
	var low := PackedVector2Array()
	for i in points.size():
		var way := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var side := way.orthogonal()
		# The light comes from the upper right.
		if side.dot(Vector2(-0.5, 1.0)) < 0.0:
			side = -side
		low.append(points[i] + side * wide * 0.28)
	on.draw_polyline(low, FlatStyle.shade(colour), wide * 0.44, true)


## The same between two places, with the slight bend of a drawn line.
static func straight(on: Flat, a: Vector2, b: Vector2, broad: float, colour: Color, seed_value := 0) -> void:
	rod(on, drawn_line(on, a, b, seed_value), broad, colour)


static func drawn_line(on: Flat, a: Vector2, b: Vector2, seed_value := 0) -> PackedVector2Array:
	var out := PackedVector2Array()
	var pieces := clampi(int(a.distance_to(b) / 40.0), 1, 14)
	var side := (b - a).normalized().orthogonal() * on.px(0.006)
	for i in pieces + 1:
		var bend := 0.0 if i == 0 or i == pieces else wobble(seed_value, i)
		out.append(a.lerp(b, float(i) / pieces) + side * bend)
	return out


## A filled shape with an ink edge.
static func shape(on: Flat, points: PackedVector2Array, colour: Color, edge := 1.0) -> void:
	on.draw_colored_polygon(points, colour)
	if edge > 0.0:
		var closed := points.duplicate()
		closed.append(points[0])
		closed.append(points[1])
		on.draw_polyline(closed, FlatStyle.INK, on.px(FlatStyle.CONTOUR_M) * edge, true)


## A round patch lying on the ground: middle and half sizes in metres, along z and across x.
static func patch(on: Flat, middle: Vector3, long: float, wide: float, seed_value := 0, pieces := 22) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in pieces:
		var a := TAU * i / pieces
		var r := 1.0 + 0.09 * wobble(seed_value, i)
		out.append(on.at(middle + Vector3(sin(a) * wide * r, 0, cos(a) * long * r)))
	return out


## Lettering, with its middle at this place on the picture. high is the size of the letters in metres.
static func words(on: Flat, text: String, middle: Vector2, high: float, colour: Color, weight := "text") -> void:
	var size := maxi(8, roundi(on.px(high) * 1.35))
	var font := Look.font(weight)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	on.draw_string(font, middle + Vector2(-wide / 2.0, size * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)


## Where a child is within its parent, between two steps of the simulation, for a smooth picture at any screen rate.
static func smooth(child: Node3D) -> Transform3D:
	return child.get_parent_node_3d().get_global_transform_interpolated().affine_inverse() * child.get_global_transform_interpolated()


## Puts a node somewhere. A leap, such as back to the start, is no movement and must not be drawn as one.
static func put(node: Node3D, to: Transform3D) -> void:
	var leap := node.position.distance_to(to.origin) > 0.8
	node.transform = to
	if leap:
		node.reset_physics_interpolation()
