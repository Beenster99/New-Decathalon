extends Node
## Autoload "Audio". Silent until stage 1, and owned by the screens and sound thread. Callers may use it already.

signal cued(cue: StringName, data: Dictionary)


## Every event moment arrives here by its own name, such as "gun" or "finish".
func cue(cue_name: StringName, data := {}) -> void:
	cued.emit(cue_name, data)
