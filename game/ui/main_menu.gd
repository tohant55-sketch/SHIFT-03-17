class_name MainMenu
extends CanvasLayer

signal start_requested
signal quit_requested
var settings: ShiftSettings
var in_game := false
var _root: Control
var _column: VBoxContainer
var _status: Label
var _page := "home"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 50
	if settings == null:
		settings = ShiftSettings.new()
		settings.read()
	_home()

func _layout(heading: String, subtitle: String) -> void:
	if _root != null:
		remove_child(_root)
		_root.queue_free()
	_root = Control.new()
	_root.name = "MenuRoot"
	_root.theme = _theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	if not in_game:
		var photo := TextureRect.new()
		photo.texture = preload("res://assets/ui/menu_winter.jpg")
		photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		photo.set_anchors_preset(Control.PRESET_FULL_RECT)
		photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(photo)
	var shade := ColorRect.new()
	shade.color = Color(0.018, 0.025, 0.028, (0.77 if in_game else 0.12) if _page == "home" else 0.88)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["top","bottom","left","right"]:
		margin.add_theme_constant_override("margin_" + side, 52 if side in ["top","bottom"] else 68)
	_root.add_child(margin)
	var outer := VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	outer.custom_minimum_size.x = 390 if _page == "home" else 730
	outer.add_theme_constant_override("separation", 13)
	margin.add_child(outer)
	if _page == "home":
		_label(outer, "МЕТЕОСТАНЦИЯ  /  17", 15, Color(0.78,0.69,0.49))
		_label(outer, "SHIFT", 89, Color(0.91,0.93,0.92))
		_label(outer, "03:17", 60, Color(0.82,0.71,0.48))
		_label(outer, "Смена приостановлена" if in_game else "Ночная смена   ·   23:00", 18, Color(0.71,0.76,0.76))
	else:
		_label(outer, heading, 46, Color(0.92,0.94,0.92))
		_label(outer, subtitle, 16, Color(0.70,0.75,0.73))
	var line := HSeparator.new()
	outer.add_child(line)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	_column = VBoxContainer.new()
	_column.name = "Column"
	_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_column.add_theme_constant_override("separation", 10)
	scroll.add_child(_column)

func _theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 18
	for kind in ["Button", "OptionButton", "CheckButton"]:
		theme.set_color("font_color", kind, Color(0.82,0.87,0.85))
		theme.set_color("font_hover_color", kind, Color(0.95,0.96,0.93))
		theme.set_color("font_pressed_color", kind, Color(0.90,0.94,0.91))
		for pair in [["normal", Color(0.045,0.068,0.073,0.91)], ["hover", Color(0.19,0.19,0.15)], ["pressed", Color(0.26,0.23,0.15)], ["disabled", Color(0.07,0.09,0.10)]]:
			var box := StyleBoxFlat.new()
			box.bg_color = pair[1]
			box.border_color = Color(0.35,0.38,0.36,0.9)
			box.set_border_width_all(1)
			box.set_corner_radius_all(2)
			if pair[0] == "hover":
				box.border_color = Color(0.8,0.69,0.46)
				box.border_width_left = 4
			box.content_margin_left = 16
			box.content_margin_right = 16
			box.content_margin_top = 8
			box.content_margin_bottom = 8
			theme.set_stylebox(pair[0], kind, box)
	return theme

func _label(parent: Control, content: String, px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = content
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

func _home() -> void:
	_page = "home"
	_layout("SHIFT 03:17", "Метеостанция № 17     /     " + ("Смена приостановлена" if in_game else "Ночная смена · 23:00"))
	_button(_column, "Вернуться к смене" if in_game else "Начать смену", func(): start_requested.emit())
	_button(_column, "Настройки", _options)
	_button(_column, "Управление", _controls)
	_button(_column, "Авторы", _credits)
	_button(_column, "Выйти из игры", _confirm_exit)
	(_column.get_child(0) as Button).grab_focus()

func _options() -> void:
	_page = "settings"
	_layout("Настройки", "Изменения применяются сразу и сохраняются при нажатии «Сохранить»")
	_choice("Режим экрана", "window", ["Оконный", "Полноэкранный"])
	_choice("Разрешение окна (полный экран — родное)", "resolution", ["1280 × 720", "1600 × 900", "1920 × 1080", "2560 × 1440", "3840 × 2160"])
	_choice("Ограничение FPS", "fps", ["30", "60", "120", "144", "Без ограничения"])
	_choice("Качество графики", "quality", ["Низкое · 75%", "Среднее · 90%", "Высокое · 100% / TAA"])
	var sync := CheckButton.new()
	sync.text = "Вертикальная синхронизация (VSync)"
	sync.button_pressed = settings.values["vsync"]
	sync.toggled.connect(func(on: bool): _change("vsync", on))
	_column.add_child(sync)
	_slider("Яркость", "brightness", 0.65, 1.25, 0.05)
	_slider("Поле зрения", "fov", 65, 100, 1)
	_slider("Чувствительность мыши", "mouse", 0.5, 4, 0.1)
	_slider("Общая громкость", "volume", 0, 1, 0.05)
	_slider("Громкость речи", "voice", 0, 1, 0.05)
	_status = _label(_column, "", 14, Color(0.74,0.83,0.76))
	_button(_column, "Сохранить и вернуться", _save_back)
	_button(_column, "Вернуть стандартные настройки", func():
		settings.values = ShiftSettings.DEFAULTS.duplicate()
		settings.apply(get_parent())
		_options())

func _choice(title: String, key: String, choices: Array) -> void:
	var row := HBoxContainer.new()
	_column.add_child(row)
	var l := _label(row, title, 18, Color(0.81,0.85,0.83))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var field := OptionButton.new()
	field.custom_minimum_size.x = 280
	for option: String in choices:
		field.add_item(option)
	field.selected = settings.values[key]
	field.item_selected.connect(func(i: int): _change(key, i))
	row.add_child(field)

func _slider(title: String, key: String, low: float, high: float, step: float) -> void:
	var row := HBoxContainer.new()
	_column.add_child(row)
	var l := _label(row, title, 18, Color(0.81,0.85,0.83))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var field := HSlider.new()
	field.custom_minimum_size.x = 220
	field.min_value = low
	field.max_value = high
	field.step = step
	field.value = settings.values[key]
	row.add_child(field)
	var number := _label(row, "%.2f" % field.value, 16, Color(0.81,0.85,0.83))
	number.custom_minimum_size.x = 60
	field.value_changed.connect(func(v: float):
		number.text = "%.2f" % v
		_change(key, v))

func _change(key: String, value: Variant) -> void:
	settings.values[key] = value
	settings.apply(get_parent(), key in ["resolution","window","vsync","fps"])

func _save_back() -> void:
	if settings.save() == OK:
		_home()
	else:
		_status.text = "Не удалось записать настройки. Повторите попытку."

func _controls() -> void:
	_page = "controls"
	_layout("Управление", "")
	_label(_column, "WASD — движение\nМышь — обзор\nShift — бег   /   Ctrl или C — присесть\nE — взаимодействие\nF — вкл./выкл. фонарь\n1 — взять фонарь   /   2 — блокнот\nR — питание радио   /   T — частота\nJ / Tab — журнал\nEsc — меню паузы", 21, Color(0.82,0.86,0.83))
	_button(_column, "Назад", _home)

func _credits() -> void:
	_page = "credits"
	_layout("Авторы", "")
	_label(_column, "SHIFT 03:17 · оригинальный проект\nGodot Engine · MIT\nМодели и материалы Poly Haven · CC0\nРусская нейросетевая озвучка · Piper / SOVA (CC BY 4.0)\nПолный список источников находится в README сборки.", 21, Color(0.82,0.86,0.83))
	_button(_column, "Назад", _home)

func _confirm_exit() -> void:
	_page = "exit"
	_layout("Завершить игру?", "Текущий прогресс смены будет потерян.")
	_button(_column, "Выйти", func(): quit_requested.emit())
	_button(_column, "Назад", _home)

func _button(parent: Control, caption: String, callback: Callable) -> void:
	var b := Button.new()
	b.text = caption
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(354, 49)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(callback)
	parent.add_child(b)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if _page == "settings":
			_save_back()
		elif _page != "home":
			_home()
		elif in_game:
			start_requested.emit()
		get_viewport().set_input_as_handled()
