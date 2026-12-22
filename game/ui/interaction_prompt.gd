extends CanvasLayer
## InteractionPrompt — ненавязчивая подсказка взаимодействия (W1.4).
## Маленькая строка под центром экрана, плавное появление/затухание,
## без рамок и панелей: атмосфера ночной смены не нарушается.
## Источник текста — EventBus.interactable_focused / interactable_unfocused.

const FADE_SPEED := 7.0
const KEY_HINT := "E"

var _label: Label
var _key: Label
var _root: Control
var _alpha: float = 0.0
var _want_visible: bool = false
var _blocked: bool = false
var _panel: PanelContainer

func _ready() -> void:
	layer = 5
	_build()
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.interactable_focused.connect(_on_focused)
		bus.interactable_unfocused.connect(_on_unfocused)
		bus.interaction_blocked.connect(_on_blocked)

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025,0.039,0.043,0.81)
	style.border_color = Color(0.36,0.48,0.45,0.72)
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	_panel.add_theme_stylebox_override("panel",style)
	_root.add_child(_panel)
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(box)
	_key = Label.new()
	_key.text = "[" + KEY_HINT + "]"
	_key.add_theme_font_size_override("font_size", 15)
	_key.add_theme_color_override("font_color", Color(0.80, 0.84, 0.90))
	_key.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_key.add_theme_constant_override("outline_size", 5)
	box.add_child(_key)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 15)
	_label.add_theme_color_override("font_color", Color(0.78, 0.82, 0.88))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_label.add_theme_constant_override("outline_size", 5)
	box.add_child(_label)
	_root.modulate.a = 0.0

func _process(delta: float) -> void:
	var target := 1.0 if _want_visible else 0.0
	_alpha = move_toward(_alpha, target, FADE_SPEED * delta)
	_panel.position = get_viewport().get_visible_rect().size * 0.5 + Vector2(-_panel.size.x*0.5,64)
	_root.modulate.a = _alpha
	_root.visible = _alpha > 0.01

func _on_focused(prompt: String) -> void:
	_label.text = prompt
	_panel.reset_size()
	_want_visible = prompt != ""
	_blocked = false
	_apply_tone()

func _on_unfocused() -> void:
	_want_visible = false

func _on_blocked(_target_id: String, _reason: String) -> void:
	_blocked = true
	_apply_tone()

## Отказ звучит тише и холоднее, доступное действие — чуть теплее.
func _apply_tone() -> void:
	var color := Color(0.62, 0.60, 0.62) if _blocked else Color(0.80, 0.84, 0.90)
	_label.add_theme_color_override("font_color", color)
	_key.modulate.a = 0.35 if _blocked else 1.0

func get_prompt_text() -> String:
	return _label.text

func is_shown() -> bool:
	return _alpha > 0.5
