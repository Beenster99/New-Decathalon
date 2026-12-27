extends Node
## Pictures of the display over every event, some way into it: xvfb-run -a godot --windowed --resolution 1920x1080
## --audio-driver Dummy res://ui/tests/displays.tscn -- <folder> [event=seconds ...]. The events are played ahead without drawing.

const AFTER := {"100m": 5.0, "long_jump": 5.0, "shot_put": 4.0, "high_jump": 5.0, "400m": 20.0, "110m_hurdles": 7.0, "discus": 4.0, "pole_vault": 5.0,
	"javelin": 6.0, "1500m": 40.0}


func _ready() -> void:
	await get_tree().process_frame
	var args := OS.get_cmdline_user_args()
	var wanted := AFTER.duplicate()
	if args.size() > 1:
		wanted = {}
		for arg in args.slice(1):
			wanted[arg.get_slice("=", 0)] = arg.get_slice("=", 1).to_float() if "=" in arg else AFTER[arg]
	var game: Node = load("res://core/game.tscn").instantiate()
	get_tree().root.add_child(game)
	var screens: Screens = game._screens
	Pads.now.kind = "xbox"
	for id: String in wanted:
		screens.plan = {"rivals": 7, "difficulty": "normal", "seed": 7, "events": [id]}
		screens.solo = true
		screens.start_contest()
		while Net.get_state() != "in_event":
			await get_tree().process_frame
		game.set_physics_process(false)
		var event: SportEvent = game._event
		var steps := int(wanted[id] * 120.0)
		for i in steps:
			event.autoplay(1)
			event.advance(1.0 / 120.0)
			if i % 40 == 0:
				await get_tree().physics_frame      # for the Jolt bodies
		screens.hud.show_event(event.hud(1))
		for i in 4:
			game._aim(1.0)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(args[0].path_join(id + ".jpg"), 0.9)
		game.set_physics_process(true)
		screens.leave()
		await get_tree().process_frame
	get_tree().quit()
