class_name ThrowTrail
extends Flat
## The way a thrown thing has just come. It belongs to a node that is only visible while the thing is in the air, so it
## works the same in play and in a replay: it remembers where that node was, and forgets when it is hidden.

const LONGEST := 90
const STEP_M := 0.12

var _places := PackedVector3Array()


func _process(delta: float) -> void:
	super(delta)
	note()


func note() -> void:
	var thing := get_parent() as Node3D
	if not thing.is_visible_in_tree():
		_places.clear()
		return
	var now := thing.get_global_transform_interpolated().origin
	if not _places.is_empty():
		var moved := _places[-1].distance_to(now)
		if moved < STEP_M:
			return
		if moved > 8.0:
			_places.clear()
	_places.append(now)
	if _places.size() > LONGEST:
		_places = _places.slice(_places.size() - LONGEST)


func _paint() -> void:
	if _places.size() < 3:
		return
	var points := PackedVector2Array()
	for place in _places:
		points.append(FlatView.now.point(place))
	var broad := clampf(px(0.09), 10.0, 15.0)
	for coat in 2:
		for i in range(1, points.size()):
			var share := float(i) / points.size()
			var thick := broad * (0.25 + 0.75 * share) + (7.0 if coat == 0 else 0.0)
			draw_line(points[i - 1], points[i], Color(FlatStyle.INK, minf(share * 1.6, 1.0)) if coat == 0 else Color(FlatStyle.LINE.lerp(FlatStyle.SUN, share), minf(share * 2.5, 1.0)), thick)
