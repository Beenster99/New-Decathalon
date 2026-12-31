class_name Flat
extends Node2D
## The flat picture of one thing. Add it as a child of the Node3D that the simulation moves: it follows that node's place,
## turn, size and visibility by itself. Extend it and override _paint(), or give it a painter with Flat.of().
##
## Draw in pixels, with at() for every place. at() takes metres in the parent's own space, so a javelin that turns in the
## world turns on the picture, and a hurdle that falls over falls over.

var painter: Callable                   ## called with this node, in place of _paint()
var layer_shift := 0                    ## added to the drawing order, for something held in front of or behind a body
var _view: FlatView
var _middle := Vector2()
var _turn := Basis()


static func of(thing: Node3D, paint: Callable, shift := 0) -> Flat:
	var out := Flat.new()
	out.painter = paint
	out.layer_shift = shift
	thing.add_child(out)
	return out


func _init() -> void:
	z_as_relative = false
	process_priority = 100              # after the event has moved things and the view is set


func _process(_delta: float) -> void:
	_view = FlatView.now
	var thing := get_parent() as Node3D
	visible = _view != null and thing != null and thing.is_visible_in_tree()
	if visible:
		var world := thing.get_global_transform_interpolated()   # smooth at any screen rate
		_middle = _view.point(world.origin)
		_turn = _view.axes(world.origin).transposed() * world.basis
		z_index = FlatView.layer(_view.flat(world.origin).z) + layer_shift
		queue_redraw()


func _draw() -> void:
	if _view == null:
		return
	if painter.is_valid():
		painter.call(self)
	else:
		_paint()


## Override this.
func _paint() -> void:
	pass


## Pixels for a place in the parent's own space, in metres.
func at(local: Vector3) -> Vector2:
	var out := _turn * local
	return _middle + Vector2(out.x, -out.y - out.z * FlatView.LIFT) * _view.scale()


## How far from us a local place is compared with the parent's own, for sorting parts of one body.
func depth(local: Vector3) -> float:
	return (_turn * local).z


## Pixels for a length in metres.
func px(metres: float) -> float:
	return metres * _view.scale()


## A picture stretched from one place to another, as a limb or a pole is: the texture's top middle goes to a and its bottom
## middle to b. broad is its width in metres.
func draw_part(texture: Texture2D, a: Vector3, b: Vector3, broad: float, tint := Color.WHITE) -> void:
	var from := at(a)
	var line := at(b) - from
	draw_set_transform(from, line.angle() - PI / 2.0)
	draw_texture_rect(texture, Rect2(-px(broad) / 2.0, 0, px(broad), line.length()), false, tint)
	draw_set_transform(Vector2.ZERO)
