class_name Pads
extends Node
## What the player holds: which gamepad or keyboard was used last, so that prompts show the right buttons. Any connected
## gamepad works. Also turns triggers into presses, gives a held D-pad or stick a steady repeat in the menus, and shakes
## the gamepad at the moments that Audio.cue() tells of. Settings makes the one in use.

signal changed                           ## another kind of device is in use, or its buttons do something else
signal connection(text: String, lost: bool)

const REPEAT_AFTER_S := 0.38
const REPEAT_S := 0.085
const FAST_AFTER_S := 1.6                ## in a long list
const FAST_S := 0.035
const TRIGGERS := [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]
const WAYS := {"ui_left": [JOY_BUTTON_DPAD_LEFT, JOY_AXIS_LEFT_X, -1.0], "ui_right": [JOY_BUTTON_DPAD_RIGHT, JOY_AXIS_LEFT_X, 1.0],
	"ui_up": [JOY_BUTTON_DPAD_UP, JOY_AXIS_LEFT_Y, -1.0], "ui_down": [JOY_BUTTON_DPAD_DOWN, JOY_AXIS_LEFT_Y, 1.0]}
## Moment -> [light motor, heavy motor, seconds]. Moments with an entrant count only for the player.
const SHAKES := {"gun": [0.5, 0.7, 0.18], "take_off": [0.3, 0.7, 0.16], "plant": [0.5, 0.8, 0.22], "release": [0.6, 0.6, 0.16], "landing": [0.4, 1.0, 0.3],
	"clearance": [0.5, 0.0, 0.12], "hurdle_down": [0.7, 1.0, 0.28], "bar_down": [0.6, 0.7, 0.3], "foul": [0.2, 0.9, 0.45], "false_start": [0.2, 0.9, 0.45],
	"finish": [0.5, 0.8, 0.4], "kick": [0.6, 0.3, 0.25]}

static var now: Pads

var kind := "xbox"                       ## "xbox", "playstation", "nintendo" or "keyboard". Nobody has pressed anything yet, and this is a gamepad game
var device := -1                         ## the gamepad used last, or -1
var in_menus := true                     ## set by Screens
var last_shake := []                     ## for tests
var _pulled := {}                        ## triggers that are down
var _way := ""
var _way_s := 0.0
var _next_s := 0.0


func _init() -> void:
	now = self
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	# Before anything else sees them, because a page may keep an event to itself.
	get_tree().root.window_input.connect(_seen)
	# Godot leaves these two out, and its stick events come many times for one push.
	_add_button("ui_accept", JOY_BUTTON_A)
	_add_button("ui_cancel", JOY_BUTTON_B)
	for action: String in WAYS:
		for event in InputMap.action_get_events(action):
			if event is InputEventJoypadMotion:
				InputMap.action_erase_event(action, event)
	Input.joy_connection_changed.connect(_connection_changed)
	Settings.changed.connect(func(key: String, _value: Variant) -> void:
		if key.begins_with("controls/"):
			changed.emit())
	var here := Input.get_connected_joypads()
	if not here.is_empty():
		_use(brand(Input.get_joy_name(here[0])), here[0])
	# Audio is made after Settings.
	(func() -> void: Audio.cued.connect(_on_cue)).call_deferred()


static func _add_button(action: String, button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.device = -1
	event.button_index = button
	InputMap.action_add_event(action, event)


static func brand(joy_name: String) -> String:
	var called := joy_name.to_lower()
	for word: String in ["nintendo", "switch", "joy-con", "pro controller"]:
		if word in called:
			return "nintendo"
	for word: String in ["playstation", "dualshock", "dualsense", "sony", "ps3", "ps4", "ps5"]:
		if word in called:
			return "playstation"
	return "playstation" if called == "wireless controller" else "xbox"


func _use(new_kind: String, new_device: int) -> void:
	device = new_device
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if new_kind == "keyboard" else Input.MOUSE_MODE_HIDDEN
	if new_kind != kind:
		kind = new_kind
		changed.emit()


func _connection_changed(which: int, connected: bool) -> void:
	if connected:
		_use(brand(Input.get_joy_name(which)), which)
		if Time.get_ticks_msec() > 4000:      # at the start it was there all along
			connection.emit("Gamepad connected", false)
		return
	_pulled.clear()
	if which != device:
		return                               # nobody was playing with it
	var left := Array(Input.get_connected_joypads()).filter(func(id: int) -> bool: return id != which)
	if left.is_empty():
		_use("keyboard", -1)
	else:
		_use(brand(Input.get_joy_name(left[0])), left[0])
	connection.emit("Gamepad disconnected", true)


func _seen(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		_use(brand(Input.get_joy_name(event.device)), event.device)
	elif event is InputEventJoypadMotion:
		if absf(event.axis_value) > 0.5:
			_use(brand(Input.get_joy_name(event.device)), event.device)
		if event.axis in TRIGGERS:
			_pull([event.device, event.axis], event.axis_value)
	elif event is InputEventKey and event.pressed or event is InputEventMouseButton and event.pressed:
		_use("keyboard", -1)


## Down at half way and up again a little later, so that a trembling finger is one press.
func _pull(which: Array, value: float) -> void:
	var down: bool = _pulled.get(which, false)
	if value > (0.35 if down else 0.5) == down:
		return
	_pulled[which] = not down
	for action: String in Settings.PAD:
		if Settings.TRIGGER + int(which[1]) in Settings.buttons("pad", action):
			_send(action, not down)


func _send(action: String, down: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = down
	event.strength = 1.0 if down else 0.0
	Input.parse_input_event(event)


func _process(delta: float) -> void:
	var way := ""
	var by_stick := false
	if in_menus:
		for pad in Input.get_connected_joypads():
			for action: String in WAYS:
				if Input.is_joy_button_pressed(pad, WAYS[action][0]):
					way = action
				elif way == "" and Input.get_joy_axis(pad, WAYS[action][1]) * WAYS[action][2] > (0.4 if _way == action else 0.6):
					way = action
					by_stick = true
	if way != _way:
		_way = way
		_way_s = 0.0
		_next_s = REPEAT_AFTER_S
		if by_stick:
			_tap(way)
	elif way != "":
		_way_s += delta
		if _way_s >= _next_s:
			_next_s = _way_s + (FAST_S if _way_s > FAST_AFTER_S else REPEAT_S)
			_tap(way)


func _tap(action: String) -> void:
	_send(action, true)
	_send(action, false)


# ---------------------------------------------------------------- Shaking

func _on_cue(cue: StringName, data: Dictionary) -> void:
	if SHAKES.has(String(cue)) and not in_menus and (not data.has("id") or int(data.id) == Net.local_entrant_id()):
		shake(SHAKES[String(cue)])


func shake(how: Array) -> void:
	var level: float = Settings.get_value("gameplay/rumble") / 10.0
	if device < 0 or level <= 0.0:
		return
	last_shake = [how[0] * level, how[1] * level, how[2]]
	Input.start_joy_vibration(device, last_shake[0], last_shake[1], last_shake[2])
