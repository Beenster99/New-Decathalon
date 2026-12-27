extends Node
## Pictures of the stadium alone, for checking it by eye:
##   xvfb-run -a godot --windowed --audio-driver Dummy res://stadium/preview.tscn -- --to=/tmp/folder [--only=discus]

const T := preload("res://stadium/track_plan.gd")
## name: [event, time, grey, rain, view]
var _shots := {
	"title": ["100m", &"morning", 0, 0, {"look_at": Vector3(0, 0, -88), "anchor": Vector2(0.5, 0.82)}],
	"finish": ["100m", &"morning", 0, 0, {"look_at": Vector3(0, 0, -99), "anchor": Vector2(0.42, 0.72)}],
	"hurdles": ["110m_hurdles", &"morning", 0.4, 0, {"look_at": Vector3(0, 0, 10), "anchor": Vector2(0.42, 0.72)}],
	"stagger": ["400m", &"dusk", 0, 0, {"look_at": T.on_lane(1, 385) * Vector3(4.27, 0, 0), "anchor": Vector2(0.42, 0.72), "course": &"track"}],
	"night": ["1500m", &"night", 0, 0, {"look_at": T.on_track(4.88, 296).origin, "anchor": Vector2(0.42, 0.72), "course": &"track"}],
	"long_jump": ["long_jump", &"day", 0, 0, {"look_at": T.LONG_JUMP * Vector3(0, 1, -4)}],
	"high_jump": ["high_jump", &"golden", 0, 0, {"look_at": T.HIGH_JUMP * Vector3(0, 1, 1)}],
	"vault": ["pole_vault", &"golden", 0, 0, {"look_at": T.POLE_VAULT * Vector3(0, 3.5, 0)}],
	"vault_run": ["pole_vault", &"golden", 1, 0.9, {"look_at": T.POLE_VAULT * Vector3(0, 1, 30)}],
	"shot": ["shot_put", &"day", 0, 0, {"look_at": T.SHOT_CIRCLE + Vector3(0, 0, -3)}],
	"shot_far": ["shot_put", &"day", 0, 0, {"look_at": T.SHOT_CIRCLE + Vector3(0, 1, -13), "width": 32.0}],
	"discus": ["discus", &"day", 0, 0, {"look_at": T.DISCUS_CIRCLE + Vector3(0, 1, -2)}],
	"discus_far": ["discus", &"day", 0, 0, {"look_at": T.DISCUS_CIRCLE + Vector3(0, 6, -42), "width": 100.0}],
	"javelin": ["javelin", &"dusk", 0, 0, {"look_at": T.JAVELIN_LINE + Vector3(0, 1, 3)}],
	"javelin_far": ["javelin", &"dusk", 0, 0, {"look_at": T.JAVELIN_LINE + Vector3(0, 6, -45), "width": 110.0}]}


func _ready() -> void:
	var to := "/tmp"
	var only := ""
	for word in OS.get_cmdline_user_args():
		if word.begins_with("--to="):
			to = word.trim_prefix("--to=")
		if word.begins_with("--only="):
			only = word.trim_prefix("--only=")
	var view := FlatView.new()
	add_child(view)
	var stadium: Node2D = (load("res://stadium/stadium.tscn") as PackedScene).instantiate()
	add_child(stadium)
	stadium.show_on_screen("Long jump", ["1  Verhaegen  7.41", "2  Wolnik  7.18", "3  Arrizaga  7.02", "4  Eichwald  6.95"])
	for shot: String in _shots:
		if only != "" and not shot.contains(only):
			continue
		var set_up: Array = _shots[shot]
		stadium.set_ground(set_up[0])
		stadium.set_time(set_up[1])
		stadium.set_weather(set_up[2], set_up[3])
		stadium.excite(1.0, 5.0)
		view.aim(set_up[4], 1.0, get_viewport().get_visible_rect().size)
		view.width = set_up[4].get("width", 17.5)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(to.path_join(shot + ".png"))
	get_tree().quit()
