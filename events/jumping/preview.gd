extends SceneTree
## Pictures of a jumping event at chosen moments, for looking at. Not part of the game.
## xvfb-run -a godot --windowed --resolution 960x540 --fixed-fps 60 --script res://events/jumping/preview.gd -- <event> <folder> <skill> <rivals> <when>...
## Each <when> is attempt/phase/seconds, such as 1/AIR/0.4. Attempt 0 means a rival or player being watched, x any
## attempt that brings the bar down.

func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	root.disable_3d = true
	var view := FlatView.new()
	root.add_child(view)
	var stadium: Node = load("res://stadium/stadium.tscn").instantiate()
	root.add_child(stadium)
	stadium.set_ground(args[0])
	# No class that draws prompts is named here, or it would be compiled before Settings and Net exist.
	var phases: Dictionary = load("res://events/jumping/jumper.gd").Phase
	var event: Variant = load("res://events/jumping/%s.gd" % args[0]).new()
	root.add_child(event)
	var entrants := [{"id": 1, "name": "Player", "lane": 1, "kind": "local", "level": OS.get_environment("LEVEL")}]
	for rival: Dictionary in Rivals.pick(int(args[3]), 3):
		entrants.append({"id": rival.id, "name": rival.name, "country": rival.country, "lane": 1, "kind": "rival", "rival": rival})
	event.setup(entrants, {"seed": 3})
	event.start_at(-0.1)
	var hud: Node = load("res://ui/hud.gd").new()   # named here, it would be compiled before Net exists
	root.add_child(hud)
	for index in range(4, args.size()):
		var bits := args[index].split("/")
		var phase: int = phases[bits[1]]
		var limit: float = event.clock_s + 120.0
		var last := ""
		var asked_at: float = event.clock_s
		while event.clock_s < limit and event.results().is_empty():
			var j: Variant = event.shown
			var fallen: bool = bits[0] == "x" and event.bar.is_down()
			var right: bool = fallen if bits[0] == "x" else j != event.focus if bits[0] == "0" else j == event.focus and j.attempt == int(bits[0])
			if right and j.phase == phase and event.clock_s - j.phase_at >= float(bits[2]):
				break
			if right and j.phase > phase and j.phase_at >= asked_at:
				print("missed ", args[index])
				break
			event.autoplay(1, float(args[2]))
			event.advance(1.0 / 120.0)
			# Loose things need the engine's own steps; everything else can hurry.
			if j.phase in [phases.AIR, phases.DOWN]:
				event.autoplay(1, float(args[2]))
				event.advance(1.0 / 120.0)
				RenderingServer.render_loop_enabled = false   # needs --fixed-fps
				await process_frame
		RenderingServer.render_loop_enabled = true
		for j: Variant in event.jumpers.values():
			j.figure.settle()
		event._place(event.shown)
		var wanted: Dictionary = event.view()
		if OS.has_environment("CLOSE"):   # a nearer look at the body
			wanted = {"look_at": event.shown.pivot.global_transform * Vector3(0, 0.95, 0), "width": float(OS.get_environment("CLOSE")), "anchor": Vector2(0.5, 0.5)}
		view.aim(wanted, 1.0)
		hud.show_event(event.hud(1))
		for i in 2:
			await process_frame
		await RenderingServer.frame_post_draw
		last = args[1].path_join("%02d_%s.png" % [index - 3, args[index].replace("/", "_")])
		root.get_texture().get_image().save_png(last)
		print(last, "  ", event.hud(1))
	quit()
