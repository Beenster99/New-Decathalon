extends Node
## Records what an event sounds like, faster than drawing it: the 3D picture is off.
## xvfb-run -a godot --windowed --resolution 64x36 --disable-vsync --write-movie out.avi --fixed-fps 30 --quit-after 560
## res://audio/tests/record.tscn -- --auto --rivals=7 --event=100m

var _told := 0


func _ready() -> void:
	get_viewport().disable_3d = true
	Audio.cued.connect(func(cue: StringName, data: Dictionary) -> void:
		print("CUE %.2f %s %s" % [Engine.get_process_frames() / 30.0, cue, data]))
	get_tree().root.add_child.call_deferred(load("res://core/game.tscn").instantiate())


func _process(_delta: float) -> void:
	for i in range(_told, Audio.speech.spoken.size()):
		print("SAID %.2f %s" % [Engine.get_process_frames() / 30.0, Audio.speech.spoken[i]])
	_told = Audio.speech.spoken.size()
