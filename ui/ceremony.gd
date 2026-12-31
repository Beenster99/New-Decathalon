class_name Ceremony
extends Node3D
## The podium on the straight after the last event. The three best are called up from third to first, each under the real
## flag of their nation. Drawn flat, facing us, with second on the left and third on the right.

const PLACE := Vector3(-3.0, 0, -55.0)       ## between two distance boards
const STEPS := [[0.0, 0.95], [-1.75, 0.65], [1.75, 0.42]]      ## for 1st, 2nd and 3rd: metres to the right, and height
const CALLED_AT := [4.6, 2.8, 1.0]             ## seconds, for 1st, 2nd and 3rd
const WIDE := 1.7                              ## of one step
const DEEP := 0.55                             ## from the middle of the podium to its front
const POLE := [3.85, 3.5, 3.25]                ## height of the three flagpoles
const FLAG_TALL := 0.56
const PAPERS := 150

var clock := 0.0
var figures := {}            ## place from 0 -> Athlete
var _codes := []
var _heard := 0


## best: up to three rows of Contest.standings(). looks: entrant id -> what Athlete.set_look takes.
func build(best: Array, looks: Dictionary) -> void:
	position = PLACE
	Flat.of(self, _paint_podium, -30)
	Flat.of(self, _paint_flags, -60)
	Flat.of(self, _paint_papers, 60)
	for place in mini(best.size(), STEPS.size()):
		var figure: Athlete = load("res://athletes/athlete.tscn").instantiate()
		figure.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # moved once a picture
		add_child(figure)
		figure.set_look(looks.get(int(best[place].id), {}))
		figure.position = _spot(STEPS[place][0], STEPS[place][1])
		figure.rotation.y = -PI / 2.0          # towards us
		figures[place] = figure
		_codes.append(str(best[place].get("country", "")))
		figure.set_meta("entrant", int(best[place].id))
	_pose()


## right and up in metres, and how much nearer to us than the middle of the podium.
static func _spot(right: float, up: float, near := 0.0) -> Vector3:
	return Vector3(near, up, -right)


func called(place: int) -> bool:
	return clock >= CALLED_AT[place]


func _process(delta: float) -> void:
	clock += delta
	for place: int in [2, 1, 0]:
		if called(place) and _heard & (1 << place) == 0:
			_heard |= 1 << place
			if figures.has(place):
				Audio.cue(&"podium", {"place": place + 1, "id": figures[place].get_meta("entrant")})
	_pose()


func _pose() -> void:
	for place: int in figures:
		var since: float = clock - CALLED_AT[place]
		var move := &"stand"
		var part := 0.0
		if since >= 0.0:
			move = &"celebrate" if place == 0 and Athlete.has_move(&"celebrate") else &"cheer"
			part = fmod(since / 2.6, 1.0) if place == 0 else minf(since / 2.2, 1.0)
			if place > 0 and since > 2.6:
				move = &"stand"
		figures[place].pose(move, part, 0.0)


## A slow move in towards the podium.
func view() -> Dictionary:
	return {"look_at": PLACE, "width": lerpf(13.4, 11.4, smoothstep(0.0, 7.0, clock)), "anchor": Vector2(0.5, 0.715), "course": &"straight", "cut": clock < 0.1}


func _outlined(on: Flat, points: PackedVector2Array, fill: Color, seed_value: int) -> void:
	Look.inked(on, points, fill, seed_value, on.px(FlatStyle.CONTOUR_M))


func _paint_podium(on: Flat) -> void:
	# A mat on the track, then the steps: from behind to the front, so that each covers what it hides.
	var mat := PackedVector2Array()
	for corner: Vector2 in [Vector2(-3.3, -1.0), Vector2(3.3, -1.0), Vector2(3.3, 1.35), Vector2(-3.3, 1.35)]:
		mat.append(on.at(_spot(corner.x, 0.0, corner.y)))
	_outlined(on, mat, FlatStyle.CORAL, 3)
	for place: int in [2, 1, 0]:
		var right: float = STEPS[place][0]
		var tall: float = STEPS[place][1]
		var l := right - WIDE / 2.0
		var r := right + WIDE / 2.0
		_outlined(on, PackedVector2Array([on.at(_spot(l, tall, -DEEP)), on.at(_spot(r, tall, -DEEP)), on.at(_spot(r, tall, DEEP)), on.at(_spot(l, tall, DEEP))]), FlatStyle.LINE, 11 + place)
		_outlined(on, PackedVector2Array([on.at(_spot(l, tall, DEEP)), on.at(_spot(r, tall, DEEP)), on.at(_spot(r, 0.0, DEEP)), on.at(_spot(l, 0.0, DEEP))]), FlatStyle.CANOPY, 21 + place)
		_outlined(on, PackedVector2Array([on.at(_spot(l, tall, DEEP)), on.at(_spot(r, tall, DEEP)), on.at(_spot(r, tall - 0.09, DEEP)), on.at(_spot(l, tall - 0.09, DEEP))]),
			FlatStyle.SUN if place == 0 else FlatStyle.TEAL, 31 + place)
		var middle := on.at(_spot(right, (tall - 0.09) / 2.0, DEEP))
		Look.write(on, str(place + 1), middle.x, middle.y, int(on.px(minf(tall * 0.7, 0.5))), FlatStyle.INK, "display", HORIZONTAL_ALIGNMENT_CENTER)


func _paint_flags(on: Flat) -> void:
	for place in _codes.size():
		var picture := Look.flag_of(_codes[place])
		if picture == null:
			continue
		var wide := FLAG_TALL * picture.get_width() / picture.get_height()
		var left: float = STEPS[place][0] - wide / 2.0
		var top: float = POLE[place]
		on.draw_line(on.at(_spot(left, 0.0, -DEEP - 0.3)), on.at(_spot(left, top + 0.08, -DEEP - 0.3)), FlatStyle.INK, on.px(0.1))
		on.draw_line(on.at(_spot(left, 0.0, -DEEP - 0.3)), on.at(_spot(left, top + 0.08, -DEEP - 0.3)), FlatStyle.CANOPY, on.px(0.055))
		on.draw_circle(on.at(_spot(left, top + 0.1, -DEEP - 0.3)), on.px(0.075), FlatStyle.INK)
		on.draw_circle(on.at(_spot(left, top + 0.1, -DEEP - 0.3)), on.px(0.048), FlatStyle.SUN)
		var hoisted := smoothstep(0.2, 2.6, clock - CALLED_AT[place])
		if hoisted <= 0.0:
			continue
		var head := lerpf(1.2, top, hoisted)
		# The whole flag in upright strips, each a little higher or lower than the last.
		var upper := PackedVector2Array()
		var lower := PackedVector2Array()
		var strips := 14
		for i in strips + 1:
			var along := float(i) / strips
			var lift := sin(along * 7.0 - clock * 5.0 + place) * 0.035 * along
			upper.append(on.at(_spot(left + wide * along, head + lift, -DEEP - 0.3)))
			lower.append(on.at(_spot(left + wide * along, head + lift - FLAG_TALL, -DEEP - 0.3)))
		for i in strips:
			var a := float(i) / strips
			var b := float(i + 1) / strips
			on.draw_polygon(PackedVector2Array([upper[i], upper[i + 1], lower[i + 1], lower[i]]), PackedColorArray([Color.WHITE]),
				PackedVector2Array([Vector2(a, 0), Vector2(b, 0), Vector2(b, 1), Vector2(a, 1)]), picture)
		if _codes[place] == "NPL":
			continue                               # its two pennants have their own blue edge
		var rim := upper.duplicate()
		lower.reverse()
		rim.append_array(lower)
		rim.append(upper[0])
		on.draw_polyline(rim, FlatStyle.INK, on.px(FlatStyle.CONTOUR_M), true)


## Cut paper falling after the winner is called.
func _paint_papers(on: Flat) -> void:
	var since: float = clock - CALLED_AT[0]
	if since <= 0.0:
		return
	var colours := [FlatStyle.SUN, FlatStyle.CORAL, FlatStyle.TEAL, FlatStyle.LINE]
	for i in PAPERS:
		var a := fposmod(i * 0.61803, 1.0)
		var b := fposmod(i * 0.41421 + 0.3, 1.0)
		var age := since - b * 5.0
		if age < 0.0:
			continue
		var up := 5.6 - fposmod(age * (0.75 + a * 0.5), 5.6)
		var right := (a - 0.5) * 12.0 + sin(age * 1.7 + i) * 0.25
		var middle := on.at(_spot(right, up, (b - 0.3) * 1.6))
		var turn := age * (2.0 + b * 3.0) + i
		var along := Vector2.from_angle(turn) * on.px(0.055)
		var across := along.orthogonal() * 0.6 * sin(age * 6.0 + i)
		on.draw_primitive(PackedVector2Array([middle - along - across, middle + along - across, middle + along + across, middle - along + across]),
			PackedColorArray([colours[i % 4]]), PackedVector2Array())
