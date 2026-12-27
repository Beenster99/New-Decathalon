class_name Bowl
extends Node3D
## The stands. One row of stations goes right round the infield's middle line, and every step, seat and rib is placed
## outwards from a station. The bowl is deep along the straights and low at the ends, where the hills show.

const FRONT := TrackPlan.WALL_RADIUS
const WALL_H := 1.25
const ROW_DEPTH := 0.82
const ROWS := 20
const END_ROWS := 11
const UPPER_FROM := 13.6          ## metres behind the front wall
const UPPER_BASE := 12.4
const UPPER_ROWS := 14
const UPPER_RISE := 0.52
const STAIRS_EVERY := 4           ## stations
const CONCRETE := Color(0.62, 0.61, 0.58)
const STEEL := Color(0.93, 0.93, 0.91)

## Each: {c: middle, n: outwards, side: 1 at the home stand to -1 opposite, s: metres round at the front wall}
var stations: Array[Dictionary] = []
var cloth := ShaderMaterial.new()     ## the roof's
## Every seat: [position, outwards, shade 0..1, station]. The crowd sits here.
var seats: Array = []


func build() -> void:
	_lay_stations()
	var solid := MeshMaker.new()
	var chairs := MeshMaker.new()
	for i in stations.size():
		_block(i, solid, chairs)
	solid.add_to(self, MeshMaker.painted(0.9, 0.0, true)).layers = Daylight.STANDS
	var seat_material := ShaderMaterial.new()
	seat_material.shader = load("res://stadium/shaders/seats.gdshader")
	chairs.add_to(self, seat_material, false)
	_canopy()
	_wall()


func point(i: int, out: float, y: float) -> Vector3:
	var st: Dictionary = stations[posmod(i, stations.size())]
	return st.c + st.n * out + Vector3(0, y, 0)


func _lay_stations() -> void:
	var on_straight := 20
	var on_bend := 44
	for part in 4:
		var count := on_bend if part % 2 else on_straight
		for i in count:
			var t := float(i) / count
			var angle: float = [0.0, t * PI, PI, PI + t * PI][part]
			var z: float = [lerpf(TrackPlan.SOUTH_Z, TrackPlan.FINISH_Z, t), TrackPlan.FINISH_Z,
				lerpf(TrackPlan.FINISH_Z, TrackPlan.SOUTH_Z, t), TrackPlan.SOUTH_Z][part]
			var n := Vector3(cos(angle), 0, -sin(angle))
			stations.append({"c": Vector3(TrackPlan.CENTRE_X, 0, z), "n": n, "side": n.x})
	var along := 0.0
	for i in stations.size():
		stations[i].s = along
		along += point(i, FRONT, 0).distance_to(point(i + 1, FRONT, 0))


func rows(i: int) -> int:
	var side := maxf(absf(_between(i)), 0.0)
	return roundi(lerpf(END_ROWS, ROWS, smoothstep(0.15, 0.62, side)))


func has_upper(i: int) -> bool:
	return _between(i) > 0.80


## The side value in the middle of the block that starts at station i.
func _between(i: int) -> float:
	return (stations[posmod(i, stations.size())].side + stations[posmod(i + 1, stations.size())].side) / 2.0


static func row_height(row: int) -> float:
	return WALL_H - 0.25 + row * (0.34 + row * 0.006)


## How much sky a place in the stands sees, for shading: less under the roof and the upper tier.
func _open_sky(i: int, out: float, y: float) -> float:
	var roof := canopy_at(i)
	var under := smoothstep(roof.front + 4.0, roof.front + 22.0, out) if roof.depth > 4.0 else 0.0
	var open := 1.0 - 0.55 * under
	if has_upper(i) and y < UPPER_BASE:
		open *= 1.0 - 0.6 * smoothstep(FRONT + UPPER_FROM - 3.0, FRONT + UPPER_FROM + 2.0, out)
	return open


func _block(i: int, solid: MeshMaker, chairs: MeshMaker) -> void:
	var count := rows(i)
	var before := rows(i - 1)
	for row in count:
		_row(i, FRONT + row * ROW_DEPTH, row_height(row), row_height(row - 1) if row else 0.0, float(row) / ROWS, solid, chairs)
	# Where the next block is lower, close the side.
	for pair: Array in [[i, before], [i + 1, rows(i + 1)]]:
		for row in range(pair[1], count):
			var o := FRONT + row * ROW_DEPTH
			solid.quad(point(pair[0], o, 0), point(pair[0], o + ROW_DEPTH, 0), point(pair[0], o + ROW_DEPTH, row_height(row) + 1.0),
				point(pair[0], o, row_height(row) + 1.0), CONCRETE.darkened(0.15))
	var back := FRONT + count * ROW_DEPTH
	var top := row_height(count - 1)
	if has_upper(i):
		_upper(i, solid, chairs)
		solid.quad(point(i, back, top), point(i + 1, back, top), point(i + 1, back, UPPER_BASE), point(i, back, UPPER_BASE), Color(0.10, 0.12, 0.15))
	else:
		# A walkway behind the last row, a rail, and the outside wall.
		solid.quad(point(i, back, top), point(i + 1, back, top), point(i + 1, back + 3.5, top), point(i, back + 3.5, top), CONCRETE.darkened(0.2))
		solid.quad(point(i, back + 3.5, 0), point(i + 1, back + 3.5, 0), point(i + 1, back + 3.5, top + 1.15), point(i, back + 3.5, top + 1.15), Color(0.80, 0.77, 0.70))
		solid.box(Transform3D(_facing(i), (point(i, back + 3.5, top + 1.2) + point(i + 1, back + 3.5, top + 1.2)) / 2.0),
			Vector3(point(i, back + 3.5, 0).distance_to(point(i + 1, back + 3.5, 0)) + 0.1, 0.12, 0.35), Color(0.86, 0.42, 0.27))


func _upper(i: int, solid: MeshMaker, chairs: MeshMaker) -> void:
	var from := FRONT + UPPER_FROM
	solid.quad(point(i, from - 0.2, UPPER_BASE - 1.5), point(i + 1, from - 0.2, UPPER_BASE - 1.5), point(i + 1, from + 6, UPPER_BASE - 1.0), point(i, from + 6, UPPER_BASE - 1.0), Color(0.36, 0.36, 0.36))
	for row in UPPER_ROWS:
		var y := UPPER_BASE + row * UPPER_RISE
		_row(i, from + row * ROW_DEPTH, y, y - UPPER_RISE if row else UPPER_BASE - 0.4, 0.25 + 0.75 * row / UPPER_ROWS, solid, chairs)
	var back := from + UPPER_ROWS * ROW_DEPTH
	var top := UPPER_BASE + UPPER_ROWS * UPPER_RISE
	solid.quad(point(i, back + 2.0, 0), point(i + 1, back + 2.0, 0), point(i + 1, back + 2.0, top + 2.5), point(i, back + 2.0, top + 2.5), Color(0.80, 0.77, 0.70))
	solid.quad(point(i, back, top - 0.5), point(i + 1, back, top - 0.5), point(i + 1, back + 2.0, top - 0.5), point(i, back + 2.0, top - 0.5), CONCRETE.darkened(0.2))
	for pair: Array in [[i, i - 1], [i + 1, i + 1]]:
		if not has_upper(pair[1]):
			var k: int = pair[0]
			solid.quad(point(k, from - 0.2, UPPER_BASE - 1.5), point(k, back + 2.0, UPPER_BASE - 1.5), point(k, back + 2.0, top + 2.5), point(k, from - 0.2, UPPER_BASE + 1.0), Color(0.80, 0.77, 0.70))
			solid.quad(point(k, FRONT + ROWS * ROW_DEPTH, 0), point(k, back + 2.0, 0), point(k, back + 2.0, UPPER_BASE), point(k, FRONT + ROWS * ROW_DEPTH, UPPER_BASE), Color(0.70, 0.67, 0.61))


func _row(i: int, out: float, y: float, below: float, height: float, solid: MeshMaker, chairs: MeshMaker) -> void:
	# Seen from the infield the next station is to the left, so faces go from i + 1 to i.
	var a := point(i, out, y)
	var b := point(i + 1, out, y)
	var shade := _open_sky(i, out, y)
	var tone := CONCRETE * Color(1, 1, 1) * lerpf(0.72, 1.0, shade)
	tone.a = 1.0
	solid.quad(Vector3(b.x, below, b.z), Vector3(a.x, below, a.z), a, b, tone.darkened(0.12))
	solid.quad(b, a, point(i, out + ROW_DEPTH, y), point(i + 1, out + ROW_DEPTH, y), tone)
	var wide := a.distance_to(b)
	var stairs := [_from_stairs(i) * wide, _from_stairs(i + 1) * wide]
	# Seats: a pan and a backrest.
	var start := float(posmod(i, STAIRS_EVERY)) * wide
	var colour := Color(fposmod(height * 7.31 + i / STAIRS_EVERY * 0.173, 1.0), height, 0, shade)
	var uv2 := PackedVector2Array([Vector2(stairs[1], 0), Vector2(stairs[0], 0), Vector2(stairs[0], 0), Vector2(stairs[1], 0)])
	var edge := [point(i, out + 0.34, y + 0.42), point(i + 1, out + 0.34, y + 0.42), point(i + 1, out + 0.72, y + 0.40), point(i, out + 0.72, y + 0.40),
		point(i + 1, out + 0.80, y + 0.80), point(i, out + 0.80, y + 0.80)]
	chairs.quad(edge[1], edge[0], edge[3], edge[2], colour, PackedVector2Array([Vector2(start + wide, 0.3), Vector2(start, 0.3), Vector2(start, 0.1), Vector2(start + wide, 0.1)]), uv2)
	chairs.quad(edge[2], edge[3], edge[5], edge[4], colour, PackedVector2Array([Vector2(start + wide, 0.3), Vector2(start, 0.3), Vector2(start, 1), Vector2(start + wide, 1)]), uv2)
	# Stairs: half steps between rows, with a pale edge.
	if _from_stairs(i) == 0:
		var st: Dictionary = stations[i]
		solid.box(Transform3D(Basis(st.n.cross(Vector3.UP), Vector3.UP, -st.n), point(i, out + 0.62, y + 0.1)), Vector3(1.15, 0.2, 0.42), Color(0.82, 0.80, 0.72))
	# Places to sit, on the seat grid that the chair shader draws.
	for n in range(ceili(start / 0.55 - 0.5), ceili((start + wide) / 0.55 - 0.5)):
		var t := ((n + 0.5) * 0.55 - start) / wide
		if lerpf(stairs[0], stairs[1], t) > 0.85:
			seats.append([a.lerp(b, t) + (stations[i].n as Vector3) * 0.42, stations[i].n, shade, i])


func _from_stairs(i: int) -> int:
	var n := posmod(i, STAIRS_EVERY)
	return mini(n, STAIRS_EVERY - n)


func _facing(i: int) -> Basis:
	var along := (point(i + 1, FRONT, 0) - point(i, FRONT, 0)).normalized()
	return Basis(along, Vector3.UP, along.cross(Vector3.UP))


func _wall() -> void:
	var wall := MeshMaker.new()
	var cap := MeshMaker.new()
	for i in stations.size():
		var from: float = stations[i].s
		var to := from + point(i, FRONT, 0).distance_to(point(i + 1, FRONT, 0))
		wall.quad(point(i + 1, FRONT - 0.12, 0.08), point(i, FRONT - 0.12, 0.08), point(i, FRONT - 0.12, WALL_H - 0.12), point(i + 1, FRONT - 0.12, WALL_H - 0.12),
			Color.WHITE, PackedVector2Array([Vector2(-to, 1), Vector2(-from, 1), Vector2(-from, 0), Vector2(-to, 0)]))
		var mid := (point(i, FRONT - 0.06, 0) + point(i + 1, FRONT - 0.06, 0)) / 2.0
		cap.box(Transform3D(_facing(i), mid + Vector3(0, WALL_H - 0.06, 0)), Vector3(to - from + 0.05, 0.12, 0.3), Color(0.90, 0.88, 0.83))
		cap.box(Transform3D(_facing(i), mid + Vector3(0, 0.04, 0)), Vector3(to - from + 0.05, 0.08, 0.2), Color(0.2, 0.2, 0.22))
		cap.bar(point(i, FRONT + 0.05, WALL_H + 0.38), point(i + 1, FRONT + 0.05, WALL_H + 0.38), 0.025, STEEL, 5)
		cap.bar(point(i, FRONT + 0.05, WALL_H), point(i, FRONT + 0.05, WALL_H + 0.38), 0.02, STEEL, 5)
		if has_upper(i):
			var o := FRONT + UPPER_FROM - 0.25
			var y := UPPER_BASE - 1.35
			wall.quad(point(i + 1, o, y), point(i, o, y), point(i, o, y + 1.1), point(i + 1, o, y + 1.1), Color.WHITE,
				PackedVector2Array([Vector2(40 - to, 1), Vector2(40 - from, 1), Vector2(40 - from, 0), Vector2(40 - to, 0)]))
			cap.bar(point(i, o, y + 2.0), point(i + 1, o, y + 2.0), 0.03, STEEL, 5)
			cap.quad(point(i, o, y + 1.1), point(i + 1, o, y + 1.1), point(i + 1, o + 0.4, y + 1.1), point(i, o + 0.4, y + 1.1), CONCRETE)
	var material := ShaderMaterial.new()
	material.shader = load("res://stadium/shaders/boards.gdshader")
	material.set_shader_parameter("boards", load("res://stadium/textures/boards.png"))
	wall.add_to(self, material, false).name = "Boards"
	cap.add_to(self, MeshMaker.painted(0.6))


# Roof -------------------------------------------------------------------------------------------------------------

## The roof is one long wave: high over the home stand, lower opposite, and gone at the ends.
func canopy_at(i: int) -> Dictionary:
	var side: float = stations[posmod(i, stations.size())].side
	var home := smoothstep(0.12, 0.92, side)
	var away := smoothstep(0.30, 0.95, -side)
	var share := maxf(home, away)
	var tall := home > away
	var full_back := FRONT + (UPPER_FROM + UPPER_ROWS * ROW_DEPTH + 3.0 if tall else ROWS * ROW_DEPTH + 4.5)
	var depth := share * (full_back - FRONT + (0.5 if tall else -1.0))
	return {"back": full_back, "front": full_back - depth, "depth": depth,
		"y": lerpf(9.5, 23.5, home) if tall else lerpf(9.0, 14.0, away), "rise": share * (5.0 if tall else 4.0)}


func _canopy_point(i: int, t: float) -> Vector3:
	var roof := canopy_at(i)
	# Up quickly from the back, over, and gently down to the front edge.
	var y: float = roof.y + roof.rise * sin(pow(t, 0.72) * PI * 0.80) + 0.5 * roof.rise * t
	return point(i, lerpf(roof.back, roof.front, t), y)


func _canopy() -> void:
	var cover := MeshMaker.new()
	var frame := MeshMaker.new()
	const PARTS := 10
	for i in stations.size():
		var here: float = canopy_at(i).depth
		var next: float = canopy_at(i + 1).depth
		if here < 0.5 and next < 0.5:
			continue
		var from: float = i * 4.22
		for p in PARTS:
			var t0 := float(p) / PARTS
			var t1 := float(p + 1) / PARTS
			var a := _canopy_point(i, t0)
			var b := _canopy_point(i + 1, t0)
			var c := _canopy_point(i + 1, t1)
			var d := _canopy_point(i, t1)
			cover.quad(b, a, d, c, Color.WHITE, PackedVector2Array([Vector2(from + 4.22, t0 * 20), Vector2(from, t0 * 20), Vector2(from, t1 * 20), Vector2(from + 4.22, t1 * 20)]),
				PackedVector2Array([Vector2(t0, 0), Vector2(t0, 0), Vector2(t1, 0), Vector2(t1, 0)]))
		frame.bar(_canopy_point(i, 1.0), _canopy_point(i + 1, 1.0), 0.16, STEEL, 6, -1.0, false)
		if i % 2 == 0 and here > 1.0:
			var before := _canopy_point(i, 0.0)
			for p in range(1, PARTS + 1):
				var t := float(p) / PARTS
				var now := _canopy_point(i, t)
				var thick := lerpf(0.34, 0.12, t)
				frame.bar(before - Vector3(0, thick, 0), now - Vector3(0, lerpf(0.34, 0.12, t), 0), thick, STEEL, 6, -1.0, false)
				before = now
			var foot := point(i, canopy_at(i).back + 0.6, 0)
			frame.bar(foot, _canopy_point(i, 0.0), 0.42, STEEL, 8, 0.3)
	cloth.shader = load("res://stadium/shaders/canopy.gdshader")
	cover.add_to(self, cloth).layers = Daylight.OUTSIDE
	frame.add_to(self, MeshMaker.painted(0.45, 0.1)).layers = Daylight.STANDS


## Where flagpoles stand behind the last row of the low ends.
func flag_places() -> Array:
	var out := []
	for i in range(0, stations.size(), 2):
		if canopy_at(i).depth < 3.0:
			out.append(point(i, FRONT + rows(i) * ROW_DEPTH + 3.5, row_height(rows(i) - 1) + 1.0))
	return out


## Places along the roof's front edge for floodlights: [position, inwards].
func light_places() -> Array:
	var out := []
	for i in range(0, stations.size(), 4):
		if canopy_at(i).depth > 9.0:
			out.append([_canopy_point(i, 0.985) - Vector3(0, 0.5, 0), -(stations[i].n as Vector3)])
	return out
