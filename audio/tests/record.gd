extends Node
## Records what a player hears in an event, faster than drawing it, with taps as uneven as a real hand's:
## xvfb-run -a godot --windowed --resolution 64x36 --disable-vsync --write-movie out.avi --fixed-fps 60
## res://audio/tests/record.tscn -- event=100m rivals=7 taps=8 uneven=0.2 seconds=16 [only=Effects]
## only leaves one of the buses Effects, Crowd, Voices and Music. Prints each sound, and each time a foot of the player lands.

var _args := {"event": "100m", "rivals": "7", "taps": "8", "uneven": "0.2", "seconds": "16", "only": ""}
var _game: Node
var _next := 0.3
var _left := false
var _rng := RandomNumberGenerator.new()
var _told := 0
var _phase := -1.0
var _begun := false


func _ready() -> void:
	_rng.seed = 3
	for arg in OS.get_cmdline_user_args():
		_args[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	Audio.cued.connect(func(cue: StringName, data: Dictionary) -> void: print("CUE %.3f %s %s" % [_now(), cue, data]))
	if Audio.has_signal("footstep"):
		Audio.connect("footstep", func(id: int, _side: int) -> void: print("STEP %.3f %d" % [_now(), id]))
	_game = load("res://core/game.tscn").instantiate()
	await get_tree().process_frame
	get_tree().root.add_child(_game)
	for bus: String in Audio.BUSES:
		if _args.only != "" and bus != _args.only:
			AudioServer.set_bus_mute(AudioServer.get_bus_index(bus), true)
	_game._screens.plan = {"rivals": int(_args.rivals), "difficulty": "normal", "seed": 7, "events": [_args.event]}
	_game._screens.start_contest()


func _now() -> float:
	return Engine.get_process_frames() / 60.0


func _process(_delta: float) -> void:
	for i in range(_told, Audio.speech.spoken.size()):
		print("SAID %.2f %s" % [_now(), Audio.speech.spoken[i]])
	_told = Audio.speech.spoken.size()
	var event: SportEvent = _game._event if _game != null else null
	if event == null or Net.get_state() != "in_event":
		if _begun:
			get_tree().quit()
		return
	_begun = true
	if event is RaceEvent:
		var figure: Athlete = (event as RaceEvent)._runners[1].figure
		var phase := figure._phase
		if figure._move == &"run" and _phase >= 0.0 and floori(phase * 2.0) != floori(_phase * 2.0):
			print("FOOT %.3f" % _now())
		_phase = phase
	while event.clock_s >= _next:
		_left = not _left
		for down: bool in [true, false]:
			var tap := InputEventAction.new()
			tap.action = "step_left" if _left else "step_right"
			tap.pressed = down
			Input.parse_input_event(tap)
		_next += maxf(1.0 / float(_args.taps) * (1.0 + _rng.randfn(0.0, float(_args.uneven))), 0.04)
	if event.clock_s > float(_args.seconds):
		get_tree().quit()
