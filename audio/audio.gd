extends Node
## Autoload "Audio". Plays what happens. Events, screens and the game call cue(name, data) and need not know what sounds
## exist: an unknown name is silent. open(event) and close() bracket an event, for the crowd and footsteps.
## Sounds in audio/licensed/ are not in git and may be missing. Those in audio/own/ always exist and stand in where they can.

signal cued(cue: StringName, data: Dictionary)
signal footstep(id: int, side: int)      ## a step is heard: side is 0 for the left foot

const BUSES := {"Effects": "audio/effects", "Crowd": "audio/crowd", "Voices": "audio/voices", "Music": "audio/music"}
## What each cue plays: {sound, db, bus, spread (how far the pitch may wander), delay}. "Effects" unless bus says otherwise.
const CUES := {
	"ui_move": [{"sound": "ui_move", "db": -6.0}], "ui_choose": [{"sound": "ui_choose", "db": -4.0}], "ui_back": [{"sound": "ui_back", "db": -4.0}],
	"marks": [{"sound": "starter_marks", "bus": "Voices"}], "set": [{"sound": "starter_set", "bus": "Voices"}],
	"gun": [{"sound": "gun", "db": 0.0}],
	"release": [{"sound": "throw", "db": -4.0, "spread": 0.08}],
	"bar_down": [{"sound": "bar_down"}], "hurdle_down": [{"sound": "hurdle_down", "db": -2.0, "spread": 0.08}],
	"record": [{"sound": "crowd_roar", "db": -3.0, "bus": "Crowd"}],
	"bell": [{"sound": "bell"}, {"sound": "bell", "delay": 0.28}, {"sound": "bell", "delay": 0.56}, {"sound": "bell", "delay": 0.84}, {"sound": "bell", "delay": 1.12}, {"sound": "bell", "delay": 1.4}]}
## Moments that sound different in each event: what is landed on, and what the last foot or the pole is planted on.
const BY_EVENT := {
	"landing": {"long_jump": "land_sand", "high_jump": "land_mat", "pole_vault": "land_mat", "shot_put": "land_heavy", "discus": "land_heavy", "javelin": "land_stick"},
	"plant": {"long_jump": "take_off", "high_jump": "take_off", "pole_vault": "plant"}}
const LOOPS := ["crowd_calm", "crowd_excited", "crowd_clap", "rain"]
const MUSIC := ["music_title", "music_results", "music_day_two", "music_podium"]
const VOICES_AT_ONCE := 24
const FEET_HEARD := 3            ## rivals whose steps are heard

var _players: Array[AudioStreamPlayer] = []
var _loops := {}
var _sounds := {}
var speech := Speech.new()
var _music := {}
var _left_at := {}             ## tune -> where it was when it faded out, so that it does not begin the same way each time
var _tune := ""                ## which music should be heard, or none
var _rain := 0.0
var _event: SportEvent
var _heat := 0.0              ## 0 calm to 1 roaring, falling back towards what the event deserves
var _rest_heat := 0.0
var _clapping := 0.0
var _feet := {}               ## entrant id -> {d, half}
var _pat := 0
var _closest_shown := false
var deaf := DisplayServer.get_name() == "headless"   ## checks run faster than real time, and sounds would only pile up


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus: String in BUSES:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	# Many sounds at once must never crackle.
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, limiter)
	for i in VOICES_AT_ONCE:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	add_child(speech)
	for loop_name: String in LOOPS + MUSIC:
		var player := AudioStreamPlayer.new()
		player.bus = "Music" if loop_name in MUSIC else ("Effects" if loop_name == "rain" else "Crowd")
		player.volume_db = -80.0
		var stream := sound(loop_name)
		if stream != null:
			stream = stream.duplicate()
			stream.loop = true
			player.stream = stream
		add_child(player)
		_loops[loop_name] = player
	Settings.changed.connect(func(key: String, _value: Variant) -> void:
		if key.begins_with("audio/"):
			_set_volumes())
	_set_volumes()


## Sounds still playing when the game closes would be reported as leaks.
func _exit_tree() -> void:
	for player: AudioStreamPlayer in _players + _loops.values() + [speech._mouth]:
		player.stop()
		player.stream = null
	_sounds.clear()


func _set_volumes() -> void:
	_set_bus(0, Settings.get_value("audio/everything"))
	for bus: String in BUSES:
		_set_bus(AudioServer.get_bus_index(bus), Settings.get_value(BUSES[bus]))


func _set_bus(at: int, value: int) -> void:
	AudioServer.set_bus_mute(at, value <= 0)
	# 8 is as the sounds were made. Each step is about 3 dB near the top and more near the bottom.
	AudioServer.set_bus_volume_db(at, linear_to_db(pow(clampf(value / 8.0, 0.01, 1.25), 1.6)))


## The licensed sound, or our own of that name, or null.
func sound(sound_name: String) -> AudioStream:
	if not _sounds.has(sound_name):
		_sounds[sound_name] = null
		for folder: String in ["licensed", "own"]:
			var path := "res://audio/%s/%s.ogg" % [folder, sound_name]
			if ResourceLoader.exists(path):
				_sounds[sound_name] = load(path)
				break
	return _sounds[sound_name]


# ---------------------------------------------------------------- What the others call

## Every event moment arrives here by its own name, such as "gun" or "finish", and the screens add ui_ cues.
func cue(cue_name: StringName, data := {}) -> void:
	cued.emit(cue_name, data)
	if data.get("shown", true) and not _is_distant(cue_name, data):
		for part: Dictionary in CUES.get(String(cue_name), []):
			play(part.sound, part.get("db", 0.0), part.get("bus", "Effects"), part.get("spread", 0.0), part.get("delay", 0.0))
		if _event != null and BY_EVENT.get(String(cue_name), {}).has(_event.event_id()):
			play(BY_EVENT[String(cue_name)][_event.event_id()], 0.0, "Effects", 0.05)
	if cue_name == &"rain":
		_rain = clampf(data.get("level", 0.0), 0.0, 1.0)
	_crowd_hears(cue_name, data)
	speech.hear(cue_name, data, int(data.get("id", -1)) == Net.local_entrant_id())


## An event is set up.
func open(event: SportEvent) -> void:
	_event = event
	_feet = {}
	_clapping = 0.0
	_closest_shown = false
	_rest_heat = 0.12
	for loop_name: String in LOOPS:
		_start(loop_name, true)
	speech.open(event)


## The event is over: the crowd settles behind the results, and the speakers sum up and name the next event.
func close(contest: Contest = null) -> void:
	_event = null
	_clapping = 0.0
	_rest_heat = 0.05
	speech.close(contest, Net.local_entrant_id())


## Music for the menus. "" fades it out.
func music(tune: String) -> void:
	if tune == _tune:
		return
	_tune = tune
	if tune != "":
		_start(tune, false)


func _start(loop_name: String, anywhere: bool) -> void:
	var player: AudioStreamPlayer = _loops[loop_name]
	if player.stream != null and not deaf and (not player.playing or not anywhere):
		player.play(randf() * player.stream.get_length() if anywhere else float(_left_at.get(loop_name, 0.0)))


## Back at the title: the stadium empties slowly.
func leave() -> void:
	close()
	speech.clear()
	_rain = 0.0
	_rest_heat = 0.0
	_heat = 0.0


func play(sound_name: String, db := 0.0, bus := "Effects", spread := 0.0, delay := 0.0) -> void:
	var stream := sound(sound_name)
	if stream == null or deaf:
		return
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	var player := _free_player()
	player.stream = stream
	player.volume_db = db
	player.bus = bus
	player.pitch_scale = 1.0 + randf_range(-spread, spread)
	player.play()


## A silent player, or the one that has been going longest.
func _free_player() -> AudioStreamPlayer:
	var oldest := _players[0]
	for player in _players:
		if not player.playing:
			return player
		if player.get_playback_position() > oldest.get_playback_position():
			oldest = player
	return oldest


# ---------------------------------------------------------------- The crowd and feet

## Rivals jump, throw and hit hurdles all the time. Only what is on show or belongs to this player is heard.
func _is_distant(cue_name: StringName, data: Dictionary) -> bool:
	if _event == null or not data.has("id") or data.has("shown"):
		return false
	if Scoring.is_race(_event.event_id()):   # the step over a hurdle is a footfall like any other
		return cue_name == &"take_off" or cue_name in [&"hurdle_down", &"false_start"] and int(data.id) != Net.local_entrant_id()
	return cue_name in [&"take_off", &"release", &"plant", &"bar_down"] and int(data.id) != Net.local_entrant_id()


func _crowd_hears(cue_name: StringName, data: Dictionary) -> void:
	var mine: bool = int(data.get("id", -1)) == Net.local_entrant_id()
	var seen: bool = data.get("shown", mine)
	if _event != null and Scoring.is_race(_event.event_id()):
		if cue_name in [&"clearance", &"take_off"]:
			return
		if cue_name in [&"lead_change", &"bell", &"kick"]:
			_heat = maxf(_heat, 0.85)
			return
	match cue_name:
		&"marks", &"set":
			_heat = 0.0
			_rest_heat = 0.0
		&"gun":
			_heat = 0.7
			_rest_heat = 0.62
		&"finish":
			if not _closest_shown:
				_closest_shown = true
				_heat = 1.0
				play("crowd_roar", 0.0, "Crowd")
				_rest_heat = 0.3
		&"attempt_start":
			_rest_heat = 0.12
			_clapping = 1.0 if mine else 0.0
		&"take_off", &"release":
			if mine:
				_clapping = 0.0
				_heat = maxf(_heat, 0.45)
		&"landing", &"clearance":
			if seen:
				_clapping = 0.0
				_heat = maxf(_heat, 0.5)
				play("crowd_applause", 0.0 if mine else -6.0, "Crowd", 0.03, 0.15)
		&"foul", &"bar_down", &"false_start":
			if seen:
				_clapping = 0.0
				play("crowd_groan", 0.0 if mine else -6.0, "Crowd", 0.03, 0.2)
		&"lead_change":
			_heat = 1.0
			play("crowd_roar", -5.0, "Crowd", 0.03, 0.2)


func _process(delta: float) -> void:
	_heat = lerpf(_heat, _rest_heat, 1.0 - exp(-delta * 0.55))
	var held := get_tree().paused
	# The crowd and the music make room for whoever is speaking.
	var room := 0.6 if speech.speaking() else 1.0
	var murmur := clampf(0.55 + _rest_heat * 2.0, 0.0, 1.0) if _event != null or _rest_heat > 0.0 else 0.3
	_mix("crowd_calm", 0.35 if held else murmur * room, delta)
	_mix("crowd_excited", 0.0 if held else _heat * 0.7 * room, delta)
	_mix("crowd_clap", 0.0 if held else _clapping * 0.5 * room, delta)
	_mix("rain", _rain * (0.3 if held or _event == null else 0.8), delta)
	for tune: String in MUSIC:
		_mix(tune, 0.7 * room if tune == _tune else 0.0, delta * 0.6)
	if held:
		return
	if _event != null and is_instance_valid(_event):
		_hear_feet()


func _mix(loop_name: String, loudness: float, delta: float) -> void:
	var player: AudioStreamPlayer = _loops[loop_name]
	var now := db_to_linear(player.volume_db)
	now = lerpf(now, loudness, 1.0 - exp(-delta * 4.0))
	player.volume_db = linear_to_db(maxf(now, 0.0001))
	if loop_name in MUSIC and loudness == 0.0 and now < 0.002 and player.playing:
		_left_at[loop_name] = player.get_playback_position()
		player.stop()


## A step sounds when a foot lands in the picture: the player's, and those of the nearest rivals in a race, far quieter.
func _hear_feet() -> void:
	var race := Scoring.is_race(_event.event_id())
	var places := {}
	var mine := -1
	for entrant: Dictionary in _event.entrants:
		if entrant.kind == "local":
			mine = entrant.id
		elif not race:
			continue
		var state := _event.entrant_state(entrant.id)
		if state.has("d"):
			places[entrant.id] = state
		else:
			_feet.erase(entrant.id)
	var near := places.keys()
	if places.has(mine):
		near.sort_custom(func(a: int, b: int) -> bool: return absf(places[a].d - places[mine].d) < absf(places[b].d - places[mine].d))
	for id: int in near.slice(0, FEET_HEARD + 1):
		var figure := figure_of(_event, id)
		if figure == null:
			continue
		if figure.has_signal("foot_down"):
			if not figure.has_meta("heard"):
				figure.set_meta("heard", true)
				figure.connect("foot_down", func(side: int) -> void: _step(id, side))
			continue
		var side := landing(_feet, id, places[id].d, figure._phase if figure._move in Athlete.RUNS else -1.0)
		if side >= 0:
			_step(id, side)


func _step(id: int, side: int) -> void:
	if _event == null or not is_instance_valid(_event):
		return
	var mine := id == Net.local_entrant_id()
	var speed := float(_event.entrant_state(id).get("v", 0.0))
	if speed < 0.4:
		return
	# Four pats for each foot, never the same one twice running.
	_pat = (_pat + randi_range(1, 3)) % 4
	footstep.emit(id, side)
	play("foot_%d" % (_pat * 2 + 1 + side), lerpf(-11.0, -5.0, clampf(speed / 9.0, 0.0, 1.0)) - (0.0 if mine else 13.0), "Effects", 0.03)


## Whoever draws this entrant, in any of the events.
static func figure_of(event: SportEvent, id: int) -> Athlete:
	for all: String in ["_runners", "jumpers", "_throwers"]:
		var table: Variant = event.get(all)
		if table is Dictionary and table.has(id):
			return table[id].figure
	return null


## 0 when the left foot has just landed, 1 for the right one, and otherwise -1. phase is where the legs are in their stride,
## which is 0 as the left foot lands and 0.5 as the right one does, or -1 when they don't run.
static func landing(feet: Dictionary, id: int, d: float, phase: float) -> int:
	var before: Dictionary = feet.get(id, {})
	var half := floori(phase * 2.0) if phase >= 0.0 else -1
	feet[id] = {"d": d, "half": half}
	if before.is_empty() or half < 0 or before.half < 0 or half == before.half:
		return -1
	var gone: float = d - before.d
	return half if gone > 0.0 and gone < 3.0 else -1      # not when put back at the start for another attempt
