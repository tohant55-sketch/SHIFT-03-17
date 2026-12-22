class_name MainMenu
extends CanvasLayer
## V6 visual overhaul: главное меню SHIFT 03:17.
## Показывается только когда main.tscn — корневая сцена обычного запуска
## (F5 / EXE / приёмочный снимок); тесты и capture-сцены, где main вложен
## в инструментальный узел, меню не получают и поведение не меняют.
## Меню держит дерево на паузе: сюжетные часы не тикают за спиной игрока.

signal start_requested
signal quit_requested

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 50
	_build()

func _build() -> void:
	var root := Control.new()
	root.name = "MenuRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var bg := ColorRect.new()
	bg.name = "Background"
	bg.color = Color(0.015, 0.022, 0.030, 0.86)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var vbox := VBoxContainer.new()
	vbox.name = "Column"
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 14)
	root.add_child(vbox)
	var title := Label.new()
	title.text = "SHIFT 03:17"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 68)
	title.add_theme_color_override("font_color", Color(0.84, 0.90, 0.94))
	vbox.add_child(title)
	var sub := Label.new()
	sub.text = "полярная метеостанция · смена 23:00 — 04:00"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", Color(0.55, 0.64, 0.70))
	vbox.add_child(sub)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 26)
	vbox.add_child(spacer)
	_add_button(vbox, "Начать смену", true, func() -> void: start_requested.emit())
	_add_button(vbox, "Продолжить (сохранения — W4.2)", false, func() -> void: pass)
	_add_button(vbox, "Выйти", true, func() -> void: quit_requested.emit())
	var tail := Control.new()
	tail.custom_minimum_size = Vector2(0, 30)
	vbox.add_child(tail)
	var ver := Label.new()
	ver.text = "Godot 4.7.2 · визуальная переработка V6"
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ver.add_theme_font_size_override("font_size", 13)
	ver.add_theme_color_override("font_color", Color(0.38, 0.45, 0.50))
	vbox.add_child(ver)

func _add_button(parent: Control, text: String, enabled: bool, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.disabled = not enabled
	b.custom_minimum_size = Vector2(360, 44)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", Color(0.86, 0.92, 0.95))
	b.add_theme_color_override("font_disabled_color", Color(0.35, 0.40, 0.44))
	b.pressed.connect(cb)
	parent.add_child(b)
