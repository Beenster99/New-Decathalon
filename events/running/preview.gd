extends SceneTree
## Pictures of a race at chosen moments, without waiting for it. For whoever works on the races; the game never loads it.
## xvfb-run -a godot --windowed --resolution 1280x720 --audio-driver Dummy --script res://events/running/preview.gd -- \
##   --event=400m --rivals=7 --at=-3,5,20.5,49 --out=/tmp/400


func _initialize() -> void:
	await process_frame
	var told := {"event": "100m", "rivals": "7", "at": "2", "out": "/tmp/race", "seed": "1"}
	for arg in OS.get_cmdline_user_args():
		told[arg.get_slice("=", 0).trim_prefix("--")] = arg.get_slice("=", 1)
	var game: GDScript = load("res://core/game.gd")   # not earlier: it needs the autoloads
	root.add_child(load("res://stadium/stadium.tscn").instantiate())
	var eye := Camera3D.new()
	root.add_child(eye)
	eye.make_current()
	var event: SportEvent = load(game.EVENTS[told.event]).new()
	root.add_child(event)
	var contest := Contest.create([{"id": 1, "name": "You", "kind": "local", "look": {}}], int(told.rivals), int(told.seed))
	event.setup(contest.field_for(told.event), contest.options_for(told.event))
	event.start_at(-4.0)
	for when: String in told.at.split(","):
		var count := 0
		while event.clock_s < float(when):
			event.autoplay(1)
			event.advance(1.0 / 120.0)
			count += 1
			if count % 20 == 0:
				await physics_frame   # lets knocked hurdles fall
		var wanted := event.camera()
		eye.look_at_from_position(wanted.position, wanted.look_at)
		eye.fov = wanted.fov
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s_%s.png" % [told.out, when])
		print(when, " ", event.hud(1))
	quit()
