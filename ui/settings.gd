extends Node
## Autoload "Settings". Every input action and every option. Owned by the screens and sound thread.

signal changed(key: String, value: Variant)

const KEYS := {
	"step_left": [KEY_LEFT, KEY_A], "step_right": [KEY_RIGHT, KEY_D], "action": [KEY_SPACE],
	"start": [KEY_ENTER, KEY_KP_ENTER], "menu": [KEY_ESCAPE]}
const PAD := {
	"step_left": JOY_BUTTON_X, "step_right": JOY_BUTTON_B, "action": JOY_BUTTON_A, "start": JOY_BUTTON_START, "menu": JOY_BUTTON_BACK}

var _values := {"multiplayer/player_name": "Player", "multiplayer/host_port": 24652}


func _ready() -> void:
	for action: String in KEYS:
		InputMap.add_action(action)
		for key: Key in KEYS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)
		var button := InputEventJoypadButton.new()
		button.device = -1
		button.button_index = PAD[action]
		InputMap.action_add_event(action, button)


func get_value(key: String) -> Variant:
	return _values.get(key)


func set_value(key: String, value: Variant) -> void:
	if _values.get(key) != value:
		_values[key] = value
		changed.emit(key, value)
