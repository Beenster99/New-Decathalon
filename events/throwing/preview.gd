extends SceneTree
## A sheet of pictures from one throwing event, for checking by eye. Only the frames asked for are drawn. Use:
## xvfb-run -a godot --windowed --resolution 960x540 --audio-driver Dummy --script res://events/throwing/preview.gd -- \
##   --event=shot_put --rivals=9 --out=/tmp/sheet.png --at=mine.build.2,mine.go.0.4,watch.flight.0.8 [--skill=0.7] [--columns=2] [--stadium=no]
## Each stop is mode.phase.seconds, and stops are met in order.

var _event: ThrowEvent
var _camera := Camera3D.new()
var _hud: Hud


func _initialize() -> void:
	await process_frame
	var args := {}
	for arg in OS.get_cmdline_user_args():
		args[arg.get_slice("=", 0).trim_prefix("--")] = arg.get_slice("=", 1)
	if args.get("stadium", "yes") == "yes":
		root.add_child(load("res://stadium/stadium.tscn").instantiate())
	else:
		_plain_ground()
	root.add_child(_camera)
	_camera.current = true
	_hud = Hud.new()
	root.add_child(_hud)
	_event = load("res://events/throwing/%s.gd" % args.get("event", "shot_put")).new()
	root.add_child(_event)
	var entrants := [{"id": 1, "name": "Player", "lane": 1, "kind": "local"}]
	for rival: Dictionary in Rivals.pick(int(args.get("rivals", "9")), 1):
		entrants.append({"id": rival.id, "name": rival.name, "lane": 1, "kind": "rival", "rival": rival})
	_event.setup(entrants, {"seed": int(args.get("seed", "1"))})
	_event.start_at(-0.5)
	var shots: Array[Image] = []
	for stop: String in str(args.at).split(","):
		var want := stop.split(".", true, 2)
		var steps := 0
		while not (_event._mode == StringName(want[0]) and _event._shown.phase == StringName(want[1]) and _event._shown.t >= float(want[2])):
			_event.autoplay(1, float(args.get("skill", "0.7")))
			_event.advance(1.0 / 120.0)
			steps += 1
			if steps > 120 * 120:
				print("never reached ", stop)
				quit(1)
				return
		var view := _event.camera()
		_camera.position = view.position
		_camera.look_at(view.look_at)
		_camera.fov = view.fov
		_hud.show_event(_event.hud(1))
		# The athletes ease from move to move in real time, so let that finish.
		OS.delay_msec(350)
		_event._draw()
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


## Enough to judge a pose by, and much quicker to draw than the stadium.
func _plain_ground() -> void:
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	floor_mesh.mesh.size = Vector2(300, 300)
	floor_mesh.material_override = ThrowGround._paint(Color(0.35, 0.5, 0.4))
	root.add_child(floor_mesh)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Color(0.7, 0.8, 0.9)
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color(0.8, 0.85, 0.95)
	air.environment.ambient_light_energy = 0.6
	root.add_child(air)
