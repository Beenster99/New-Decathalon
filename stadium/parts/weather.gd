class_name Weather
extends Node2D
## Rain in front of everything. It changes only what is seen and heard: marks are the same in any weather.

const DROPS := 340

var level := 0.0
var _clock := 0.0


func _init() -> void:
	z_as_relative = false
	z_index = 4090


## What an event gets, from the contest's own seed, so that friends playing together see the same sky.
## Returns [how grey, how much rain].
static func pick(contest_seed: int, event_id: String) -> Array:
	var roll := absi(hash("%d sky %s" % [contest_seed, event_id])) % 100
	if roll < 12:
		return [1.0, 0.9]
	if roll < 20:
		return [0.75, 0.3]
	return [0.4, 0.0] if roll < 35 else [0.0, 0.0]


func _process(delta: float) -> void:
	visible = level > 0.0
	if visible:
		_clock += delta
		queue_redraw()


func _draw() -> void:
	var size := get_viewport_rect().size
	var view := FlatView.now
	var slide := 0.0 if view == null else view.look.x * view.scale()     # the drops stay behind when the view runs along
	var lines := PackedVector2Array()
	for i in int(DROPS * level):
		var a := _share(i, 1)
		var long := lerpf(26.0, 62.0, _share(i, 2))
		var y := fposmod(a * 1300.0 + _clock * long * 32.0, size.y + 160.0) - 80.0
		var x := fposmod(_share(i, 3) * 4000.0 - y * 0.22 - slide, size.x + 120.0) - 60.0
		lines.append(Vector2(x, y))
		lines.append(Vector2(x - long * 0.22, y + long))
	if lines.size() > 0:
		draw_multiline(lines, Color(0.9, 0.95, 0.97, 0.5), 2.2)


static func _share(i: int, salt: int) -> float:
	return fposmod(sin(i * 12.9898 + salt * 78.233) * 43758.5453, 1.0)
