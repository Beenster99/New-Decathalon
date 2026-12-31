extends SceneTree
## A sheet of pictures from one throwing event, for checking by eye. Only the frames asked for are drawn. Use:
## xvfb-run -a godot --windowed --resolution 960x540 --audio-driver Dummy --script res://events/throwing/preview.gd -- \
##   --event=shot_put --rivals=9 --out=/tmp/sheet.png --at=mine.build.2,mine.go.0.4,watch.flight.0.8 [--skill=0.7] [--level=beginner] [--columns=2]
## Each stop is mode.phase.seconds, and stops are met in order.

var _event: ThrowEvent
var _flat := FlatView.new()
var _hud: Node                 # loaded late, because it needs the autoloads


func _initialize() -> void:
	await process_frame
	var args := {}
	for arg in OS.get_cmdline_user_args():
		args[arg.get_slice("=", 0).trim_prefix("--")] = arg.get_slice("=", 1)
	root.disable_3d = true
	root.add_child(_flat)
	var stadium: Node = load("res://stadium/stadium.tscn").instantiate()
	root.add_child(stadium)
	stadium.set_ground(args.get("event", "shot_put"))
	_hud = load("res://ui/hud.gd").new()
	root.add_child(_hud)
	_event = load("res://events/throwing/%s.gd" % args.get("event", "shot_put")).new()
	root.add_child(_event)
	var entrants := [{"id": 1, "country": "GBR", "name": "Player", "lane": 1, "kind": "local", "level": args.get("level", "normal")}]
	for rival: Dictionary in Rivals.pick(int(args.get("rivals", "9")), 1):
		entrants.append({"id": rival.id, "country": rival.country, "name": rival.name, "lane": 1, "kind": "rival", "rival": rival})
	_event.setup(entrants, {"seed": int(args.get("seed", "1"))})
	_event.start_at(-0.5)
	var shots: Array[Image] = []
	for stop: String in str(args.at).split(","):
		var want := stop.split(".", true, 2)
		var steps := 0
		while not (_event._mode == StringName(want[0]) and _event._shown.phase == StringName(want[1]) and _event._shown.t >= float(want[2])):
			_event.autoplay(1, float(args.get("skill", "0.7")))
			_event.advance(1.0 / 120.0)
			_event._trail.note()
			steps += 1
			if steps > 120 * 120:
				print("never reached ", stop)
				quit(1)
				return
		_hud.show_event(_event.hud(1))
		# The athletes ease from move to move in real time, so let that finish.
		OS.delay_msec(350)
		_event._draw()
		_flat.aim(_event.view(), 1.0, root.get_visible_rect().size)
		for i in 2:
			await process_frame
		await RenderingServer.frame_post_draw
		shots.append(root.get_texture().get_image())
	var columns := int(args.get("columns", "2"))
	var size := shots[0].get_size()
	var sheet := Image.create(size.x * columns, size.y * ceili(float(shots.size()) / columns), false, shots[0].get_format())
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, size), Vector2i(i % columns, i / columns) * size)
	sheet.save_png(args.get("out", "/tmp/sheet.png"))
	print("saved ", args.get("out"))
	quit()

