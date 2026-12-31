extends SceneTree
## Pictures of a race at chosen moments, without waiting for it. For whoever works on the races; the game never loads it.
## xvfb-run -a godot --fixed-fps 60 --windowed --resolution 1280x720 --audio-driver Dummy --script res://events/running/preview.gd -- \
##   --event=400m --rivals=7 --at=-3,5,20.5,49 --out=/tmp/400
## --replay=1,3,5 shows the replay instead, so many seconds in. It works for every event.
## --ghost=/tmp/ghosts/ keeps and shows the best run in that folder. --skill=0 to 1 is how well the player taps, --level= the level of player and rivals.


func _initialize() -> void:
	await process_frame
	var told := {"event": "100m", "rivals": "7", "at": "2", "out": "/tmp/race", "seed": "1", "level": "normal"}
	for arg in OS.get_cmdline_user_args():
		told[arg.get_slice("=", 0).trim_prefix("--")] = arg.get_slice("=", 1)
	var game: GDScript = load("res://core/game.gd")   # not earlier: it needs the autoloads
	var arena: Node = load("res://stadium/stadium.tscn").instantiate()
	root.add_child(arena)
	arena.set_ground(told.event)
	root.disable_3d = true
	var eye := FlatView.new()
	root.add_child(eye)
	var event: SportEvent = load(game.EVENTS[told.event]).new()
	root.add_child(event)
	var contest := Contest.create([{"id": 1, "name": "You", "kind": "local", "look": {}, "level": told.level}], int(told.rivals), int(told.seed), told.level)
	event.setup(contest.field_for(told.event), contest.options_for(told.event))
	event.start_at(-4.0)
	if told.has("ghost"):
		Ghost.attach(event, 1, true, told.ghost).set_physics_process(false)
	if told.has("replay"):
		await _replay(event, eye, told)
		quit()
		return
	RenderingServer.render_loop_enabled = false   # only the pictures are drawn; needs --fixed-fps 60
	for when: String in told.at.split(","):
		var count := 0
		while event.clock_s < float(when):
			event.autoplay(1, float(told.get("skill", "0.7")))
			event.advance(1.0 / 120.0)
			for child in event.get_children():
				if child is Ghost:
					child.step()
			count += 1
			if count % 20 == 0:
				await physics_frame   # lets knocked hurdles fall
		var wanted := event.view()
		eye.aim(wanted, 1.0, root.get_visible_rect().size)
		await _drawn()
		root.get_texture().get_image().save_png("%s_%s.png" % [told.out, when])
		print(when, " ", event.hud(1))
	quit()


func _replay(event: SportEvent, eye: FlatView, told: Dictionary) -> void:
	var replay := Replay.attach(event, 1)
	replay.set_physics_process(false)
	replay.set_process(false)
	var left := 240
	var count := 0
	while left > 0:
		event.autoplay(1, 0.9)
		event.advance(1.0 / 120.0)
		replay.record()
		count += 1
		if count % 40 == 0:
			await physics_frame
		if event.results().size() == event.entrants.size():
			left -= 1
	replay.play()
	var shown := 0.0
	RenderingServer.render_loop_enabled = false
	for when: String in told.replay.split(","):
		while shown < float(when):
			replay.step(1.0 / 60.0)
			shown += 1.0 / 60.0
		var wanted := replay.view()
		eye.aim(wanted, 1.0, root.get_visible_rect().size)
		await _drawn()
		root.get_texture().get_image().save_png("%s_r%s.png" % [told.out, when])


func _drawn() -> void:
	RenderingServer.render_loop_enabled = true
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
