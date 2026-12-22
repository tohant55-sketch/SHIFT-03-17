extends Node
## InputDefaults — регистрирует действия ввода по умолчанию (GDD §4.1, §10.2).
## Ребинд клавиш и сохранение раскладки выполняет SettingsSystem (W4.5).
## Программная регистрация надёжнее ручной сериализации InputEvent в project.godot.

const DEFAULTS := {
	"move_forward": [KEY_W],
	"move_back": [KEY_S],
	"move_left": [KEY_A],
	"move_right": [KEY_D],
	"run": [KEY_SHIFT],
	"crouch": [KEY_CTRL, KEY_C],
	"interact": [KEY_E],
	"flashlight": [KEY_F],
	"equip_flashlight": [KEY_1],
	"equip_notebook": [KEY_2],
	"journal": [KEY_J, KEY_TAB],
	"station_map": [KEY_M],
	"radio": [KEY_R],
	"radio_tune": [KEY_T],
	"pause": [KEY_ESCAPE],
}

func _ready() -> void:
	register_defaults()

func register_defaults() -> void:
	for action: String in DEFAULTS.keys():
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for keycode: int in DEFAULTS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = keycode
			InputMap.action_add_event(action, ev)
