class_name RaceNotes
extends Node2D
## Small slips at the edges of the picture for runners who are off it: who they are and how many metres away.
## On the right the next one ahead of the player and the leader, on the left the next one behind.

const TALL := 46.0
const GAP := 8.0
const BOARD_BOTTOM := 350.0     ## the display's table ends above this
const LOWEST := 860.0           ## and the meters begin below this

var event: RaceEvent
var _was := {}                  # "ahead", "leader", "behind" -> the height it is drawn at, moving gently


func _init(for_event: RaceEvent) -> void:
	event = for_event
	z_as_relative = false
	z_index = 3950
	process_priority = 110
	add_to_group(&"not_in_replay")


func _process(_delta: float) -> void:
	queue_redraw()


## {ahead, leader, behind}: runners off the picture. An empty key means there is nobody to tell about.
func wanted() -> Dictionary:
	var out := {}
	var me := event._watched()
	var view := FlatView.now
	if me == null or view == null or event.clock_s < 1.0 or me.done:
		return out
	var wide := get_viewport_rect().size.x
	var ranked := event._running_order.filter(func(r: RaceRunner) -> bool: return r != me and not r.done)
	ranked.sort_custom(func(a: RaceRunner, b: RaceRunner) -> bool: return a.distance > b.distance)
	for runner: RaceRunner in ranked:
		# By the metres between them, not by place: someone a whole lap ahead would be back on the picture.
		var x: float = view.point(me.figure.global_position).x + (runner.distance - me.distance) * view.scale()
		if x > wide - 10.0:
			if not out.has("leader"):
				out.leader = runner
			out.ahead = runner
		elif x < 10.0 and not out.has("behind"):
			out.behind = runner
	if out.has("leader") and out.leader == out.ahead:
		out.erase("ahead")
	return out


func _draw() -> void:
	var view := FlatView.now
	var me := event._watched()
	var told := wanted()
	var wide := get_viewport_rect().size.x
	for key: String in _was.keys():
		if not told.has(key):
			_was.erase(key)
	var taken := -INF
	for key: String in ["leader", "ahead", "behind"]:
		if not told.has(key):
			continue
		var runner: RaceRunner = told[key]
		var y := clampf(view.point(runner.figure.global_position).y - view.scale() * 2.3, BOARD_BOTTOM + TALL, LOWEST)
		_was[key] = lerpf(_was.get(key, y), y, 0.08)
		y = _was[key]
		if key == "ahead" and absf(y - taken) < TALL + GAP:
			y = taken - TALL - GAP   # upwards, clear of the runners
		if key == "leader":
			taken = y
		_slip(runner, absf(runner.distance - me.distance), key, y, wide)


func _slip(runner: RaceRunner, metres: float, key: String, y: float, wide: float) -> void:
	var called := runner.name.get_slice(" ", runner.name.get_slice_count(" ") - 1)
	var text := "%s  %d m" % [Look.fit(called, Look.font("strong"), 28, 260), roundi(metres)]
	if key == "leader":
		text = "1st  " + text
	var long := Look.font("strong").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 78.0
	var right := key != "behind"
	var x := wide - long + 14.0 if right else -14.0
	Look.sheet(self, Look.slanted(Rect2(x, y - TALL / 2.0, long, TALL)), hash(key), Look.PAPER, 4.0)
	var tip := wide - 12.0 if right else 12.0
	var back := -13.0 if right else 13.0
	draw_colored_polygon(PackedVector2Array([Vector2(tip, y), Vector2(tip + back, y - 10), Vector2(tip + back, y + 10)]), Look.CORAL)
	var from := x + 20.0 if right else 34.0
	Look.kit_mark(self, Rect2(from, y - 12, 9, 24), runner.kit, 1.0)
	Look.write(self, text, from + 20.0, y, 28, Look.INK, "strong")
