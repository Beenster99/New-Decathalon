class_name GhostLook
extends CanvasGroup
## How the ghost is drawn: a white outline that everything shows through, and "Your best" over its head. It wears no
## kit, so that it can't be taken for a rival from any nation. It borrows the athlete's own figure for the shape.

const SHADER := "
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

float there(vec2 uv) {
	return textureLod(screen_texture, uv, 0.0).a;
}

void fragment() {
	vec4 drawn = textureLod(screen_texture, SCREEN_UV, 0.0);
	vec2 off = SCREEN_PIXEL_SIZE * max(2.0, 0.0035 / SCREEN_PIXEL_SIZE.y);      // as broad in any window
	float inside = min(min(there(SCREEN_UV + vec2(off.x, 0.0)), there(SCREEN_UV - vec2(off.x, 0.0))),
		min(there(SCREEN_UV + vec2(0.0, off.y)), there(SCREEN_UV - vec2(0.0, off.y))));
	float edge = clamp(drawn.a - inside, 0.0, 1.0);
	COLOR = vec4(1.0, 1.0, 1.0, max(edge * 0.95, drawn.a * 0.16));
}
"
const TALL := 34.0

var _shape: Shape


## The athlete's picture, drawn into this group instead of straight onto the game's.
class Shape:
	extends Flat
	var athlete: Athlete

	func _process(_delta: float) -> void:
		_view = FlatView.now
		if _view == null:
			return
		var world := athlete.global_transform
		_middle = _view.point(world.origin)
		_turn = _view.axes(world.origin).transposed() * world.basis
		# Things in a group have to share its place in the drawing order.
		z_index = FlatView.layer(_view.flat(world.origin).z) - 6
		(get_parent() as CanvasGroup).z_index = z_index
		get_parent().visible = athlete.is_visible_in_tree()
		# The figure's shader puts its points in place, so only we can say which part of the picture the group covers.
		var room := Vector2(px(1.7), px(2.9))
		RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true, Rect2(_middle - room, room * Vector2(2.0, 1.25)))
		queue_redraw()

	func _paint() -> void:
		athlete._paint(self)


## apart says how many metres the ghost is from the player: with the two on one spot a label would name the wrong one.
static func put_on(athlete: Athlete, apart: Callable) -> void:
	for own in athlete.get_children():
		if own is Flat:
			own.painter = func(_on: Flat) -> void: pass
	var out := GhostLook.new()
	out.z_as_relative = false
	# In this order: a material that is given an empty shader first stays plain white.
	var shader := Shader.new()
	shader.code = SHADER
	var paint := ShaderMaterial.new()
	paint.shader = shader
	out.material = paint
	out._shape = Shape.new()
	out._shape.athlete = athlete
	out.add_child(out._shape)
	athlete.add_child(out)
	Flat.of(athlete, func(on: Flat) -> void: _label(on, smoothstep(0.5, 1.0, apart.call())), 30)


static func _label(on: Flat, strength: float) -> void:
	if strength <= 0.0:
		return
	var spot := on.at(Vector3(0, 2.15, 0))
	var long := Look.font("strong").get_string_size("Your best", HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 28.0
	on.draw_colored_polygon(Look.slanted(Rect2(spot.x - long / 2.0, spot.y - TALL, long, TALL)), Color(Look.INK, 0.8 * strength))
	Look.write(on, "Your best", spot.x, spot.y - TALL / 2.0, 24, Color(Look.PAPER, strength), "strong", HORIZONTAL_ALIGNMENT_CENTER)
