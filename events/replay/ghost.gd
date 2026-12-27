class_name Ghost
extends Node
## The player's own best race, run again beside them as a pale figure. It takes no part: no lane, no result, no place.
## Runs are kept on this computer only, one for each race.
##
##   Ghost.attach(event, Net.local_entrant_id())     # does nothing for field events

const FOLDER := "user://ghosts/"
const SAMPLE_S := 0.1
const FORMAT := 1

var event: RaceEvent
var entrant_id := 0
var shown := true               ## false: keep new bests, but draw nothing
var folder := FOLDER

var _best := {}                 # {format, mark, rows: [[t, d, v, out, air_from, air_m, dip_at]]}
var _rows: Array = []
var _next := 0.0
var _saved := false
var _runner: RaceRunner
var _i := 0


static func attach(to: SportEvent, for_entrant: int, draw := true, in_folder := FOLDER) -> Ghost:
	if not to is RaceEvent:
		return null
	var out := Ghost.new()
	out.event = to
	out.entrant_id = for_entrant
	out.shown = draw
	out.folder = in_folder
	to.add_child(out)
	return out


## The mark to beat, or 0.
func mark() -> float:
	return _best.get("mark", 0.0)


func _ready() -> void:
	_best = _load()
	var mine: RaceRunner = event._runners.get(entrant_id)
	if _best.is_empty() or not shown or mine == null:
		return
	_runner = RaceRunner.new()
	_runner.kind = "ghost"
	_runner.id = -1
	_runner.lane = mine.lane
	_runner.out_m = mine.out_m
	_runner.figure = load("res://athletes/athlete.tscn").instantiate()
	event.add_child(_runner.figure)
	_runner.figure.set_look({"skin": Color(0.75, 0.88, 1.0), "kit": Color(0.55, 0.78, 1.0), "trim": Color(1, 1, 1)})
	_fade(_runner.figure)
	event._draw(_runner, 0.0)


func _physics_process(_delta: float) -> void:
	step()


func step() -> void:
	var t := event.clock_s
	var mine: RaceRunner = event._runners.get(entrant_id)
	if mine != null and mine.kind == "local" and not _saved:
		if t >= _next and t >= 0.0:
			_next = t + SAMPLE_S
			_rows.append(_row(mine, t))
		if mine.done:
			_saved = true
			_rows.append(_row(mine, t))
			if mine.status == SportEvent.OK and (_best.is_empty() or mine.mark < _best.mark):
				_save({"format": FORMAT, "mark": mine.mark, "rows": _rows})
	if _runner != null:
		_move(t)


static func _row(runner: RaceRunner, t: float) -> Array:
	return [snappedf(t, 0.001), snappedf(runner.distance, 0.001), snappedf(runner.speed, 0.01), snappedf(runner.out_m, 0.01),
		snappedf(maxf(runner.air_from, -99.0), 0.01), snappedf(runner.air_m, 0.01), snappedf(minf(runner.dip_at, 9999.0), 0.001)]


func _move(t: float) -> void:
	var rows: Array = _best.rows
	while _i < rows.size() - 2 and rows[_i + 1][0] <= t:
		_i += 1
	var a: Array = rows[_i]
	var b: Array = rows[mini(_i + 1, rows.size() - 1)]
	if t > b[0]:
		# Over the line: ease off and fade away.
		var after: float = t - b[0]
		_runner.done = true
		var coasted := RivalPace.coasted(b[2], after)
		_runner.speed = coasted.y
		_runner.distance = b[1] + coasted.x
		_runner.figure.visible = after < 1.5
	else:
		var share := clampf((t - a[0]) / maxf(b[0] - a[0], 0.001), 0.0, 1.0)
		_runner.distance = lerpf(a[1], b[1], share)
		_runner.speed = lerpf(a[2], b[2], share)
		_runner.out_m = lerpf(a[3], b[3], share)
	_runner.air_from = b[4]
	_runner.air_m = b[5]
	_runner.dip_at = b[6]
	event._draw(_runner, 0.0)


## Its flat picture is see-through, and drawn behind the player's own.
static func _fade(figure: Node3D) -> void:
	for child in figure.find_children("*", "Node2D", true, false):
		(child as CanvasItem).modulate = Color(1, 1, 1, 0.38)
		if child is Flat:
			child.layer_shift -= 6


func _path() -> String:
	return folder.path_join(event.event_id() + ".json")


func _load() -> Dictionary:
	if not FileAccess.file_exists(_path()):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(_path())) != OK:
		return {}
	var read: Variant = json.data
	if not read is Dictionary or read.get("format") != FORMAT or not read.get("mark") is float \
			or not read.get("rows") is Array or read.rows.size() < 2:
		return {}
	for row: Variant in read.rows:
		if not row is Array or row.size() != 7 or row.any(func(x: Variant) -> bool: return not x is float):
			return {}
	return read


func _save(run: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var file := FileAccess.open(_path(), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(run))
