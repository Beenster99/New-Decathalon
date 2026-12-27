extends RefCounted
## What can be known about sound without ears: that it exists, that it is asked for, and that missing sounds do no harm.


func test_own_sounds_exist() -> String:
	for sound_name: String in ["ui_move", "ui_choose", "ui_back", "throw", "crowd_clap", "gun", "step"]:
		if Audio.sound(sound_name) == null:
			return "%s is missing" % sound_name
	return "" if Audio.sound("no_such_sound") == null else "A sound that does not exist was found"


## Every sound the table names is either ours or on the list that make_licensed.py works from.
func test_every_cue_can_be_made() -> String:
	var listed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://audio/sounds.json"))
	var known: Array = listed.effects.keys()
	for who: String in listed.voices:
		known += listed.voices[who].lines.keys().map(func(line: String) -> String: return who + "_" + line)
	var wanted: Array = Audio.BY_EVENT.landing.values() + Audio.BY_EVENT.plant.values() + Audio.LOOPS + Audio.MUSIC + ["step_1", "step_2", "crowd_roar", "crowd_applause", "crowd_groan"]
	for parts: Array in Audio.CUES.values():
		wanted += parts.map(func(part: Dictionary) -> String: return part.sound)
	for event_id: String in Scoring.ORDER:
		wanted.append("announcer_event_" + event_id)
		wanted.append("commentator_start_" + event_id)
	for group: String in ["gun", "field", "race_great", "race_good", "race_poor", "field_great", "field_good", "field_poor", "foul", "clear", "miss", "hurdle",
			"bell", "kick", "me_lead", "me_win", "total_first", "total_close", "total_mid", "total_last", "champion"]:
		wanted.append("commentator_%s_1" % group)
	for sound_name: String in wanted:
		if sound_name not in known and not ResourceLoader.exists("res://audio/own/%s.ogg" % sound_name):
			return "Nothing makes " + sound_name
	return ""


func test_steps_match_the_pace() -> String:
	var feet := {}
	var steps := 0
	var d := 0.0
	for i in 600:   # five seconds at 11 metres a second
		d += 11.0 / 120.0
		steps += 1 if Audio.footfall(feet, 1, d, 11.0) else 0
	if steps < 23 or steps > 26:
		return "55 metres at full speed made %d steps" % steps
	return "" if not Audio.footfall(feet, 1, 0.0, 0.0) else "Going back to the start made a step"


func test_crowd_rises_and_falls() -> String:
	Audio.leave()
	Audio.cue(&"gun")
	var loud: float = Audio._heat
	Audio.leave()
	return "" if loud > 0.6 and Audio._heat == 0.0 else "The gun left the crowd at %.2f" % loud


func test_options_change_the_loudness() -> String:
	var before: int = Settings.get_value("audio/crowd")
	var bus := AudioServer.get_bus_index("Crowd")
	Settings.set_value("audio/crowd", 0)
	var silent := AudioServer.is_bus_mute(bus)
	Settings.set_value("audio/crowd", 8)
	var normal := AudioServer.get_bus_volume_db(bus)
	Settings.set_value("audio/crowd", 3)
	var low := AudioServer.get_bus_volume_db(bus)
	Settings.set_value("audio/crowd", before)
	return "" if silent and absf(normal) < 0.01 and low < -8.0 and not AudioServer.is_bus_mute(bus) else "Crowd volume: silent %s, 8 is %.1f dB, 3 is %.1f dB" % [silent, normal, low]


## A made-up race: the lead changes hands, a rival wins, and the player is judged after that, not over it.
func test_commentary_takes_turns() -> String:
	if Audio.sound("commentator_gun_1") == null:
		return ""       # the voices are not on this machine
	var speech := Speech.new()
	var event := SprintLike.new()
	speech.open(event)
	speech.hear(&"gun", {}, false)
	_wait(speech, 4.0)
	event.clock_s = 4.0
	speech.hear(&"lead_change", {"id": 103}, false)
	_wait(speech, 4.0)
	speech.hear(&"finish", {"id": 103, "mark": 10.5}, false)
	speech.hear(&"finish", {"id": 104, "mark": 10.6}, false)
	speech.hear(&"finish", {"id": 1, "mark": 10.7}, true)
	_wait(speech, 6.0)
	var said := speech.spoken.duplicate()
	event.free()
	speech.free()
	var good: bool = said.size() == 4 and said[0].begins_with("commentator_gun") and said[1] == "commentator_lead_103" and said[2] == "commentator_win_103" and said[3].begins_with("commentator_race_great")
	return "" if good else "It went: %s" % [said]


func _wait(speech: Speech, seconds: float) -> void:
	for i in int(seconds * 30):
		speech.step(1.0 / 30.0)


class SprintLike extends SportEvent:
	func event_id() -> String:
		return "100m"
