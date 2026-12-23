class_name MainMenu
extends CanvasLayer

signal start_requested
signal resume_requested
signal replay_requested(id: String)
signal quit_requested
var settings: ShiftSettings
var in_game := false
var _root: Control
var _column: VBoxContainer
var _outer: VBoxContainer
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
		if _page == "home" and settings.values.menu_motion:
			var snow := MenuSnow.new()
			snow.photo = photo
			_root.add_child(snow)
		var fade := GradientTexture2D.new()
		fade.gradient = Gradient.new()
		fade.gradient.colors = PackedColorArray([Color("051015ec"),Color("08151a00")])
		fade.fill_to = Vector2(0.62,0)
		var vignette := TextureRect.new()
		vignette.texture = fade
		vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(vignette)
		vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.018, 0.025, 0.028, (0.77 if in_game else 0.12) if _page == "home" else 0.88)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["top","bottom","left","right"]:
		margin.add_theme_constant_override("margin_" + side, 32 if side in ["top","bottom"] else 68)
	_root.add_child(margin)
	var outer := VBoxContainer.new()
	_outer = outer
	outer.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	outer.custom_minimum_size.x = 390 if _page == "home" else 730
	outer.add_theme_constant_override("separation", 8 if _page == "home" else 13)
	margin.add_child(outer)
	if _page == "home" and not in_game:
		_label(outer, "17 ФЕВРАЛЯ  2026     /     ЗАПОЛЯРЬЕ", 15, Color(0.78,0.69,0.49))
		_label(outer, "SHIFT", 70, Color(0.91,0.93,0.92))
		_label(outer, "03:17", 49, Color(0.82,0.71,0.48))
		_label(outer, "Смена приостановлена" if in_game else "Ночная смена   ·   23:00", 18, Color(0.71,0.76,0.76))
	elif _page == "home" and in_game:
		_label(outer, "СМЕНА ПРИОСТАНОВЛЕНА", 15, Color(0.78,0.69,0.49))
		_label(outer, "Пауза", 68, Color(0.91,0.93,0.92))
		_label(outer, Game.clock_for_chapter(Game.chapter) + "   /   Станция № 17", 21, Color(0.71,0.76,0.76))
		_label(outer, ShiftGuide.goal(), 18, Color(0.82,0.84,0.81))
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
	_column.add_theme_constant_override("separation", 6 if _page == "home" else 10)
	scroll.add_child(_column)

func _theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 18
	for kind in ["Button", "OptionButton", "CheckButton"]:
		theme.set_color("font_color", kind, Color(0.82,0.87,0.85))
		theme.set_color("font_hover_color", kind, Color(0.95,0.96,0.93))
		theme.set_color("font_pressed_color", kind, Color(0.90,0.94,0.91))
		for pair in [["focus", Color(0.12,0.15,0.14,0.0)], ["normal", Color(0.045,0.068,0.073,0.91)], ["hover", Color(0.19,0.19,0.15)], ["pressed", Color(0.26,0.23,0.15)], ["disabled", Color(0.07,0.09,0.10)]]:
			var box := StyleBoxFlat.new()
			box.bg_color = pair[1]
			box.border_color = Color(0.35,0.38,0.36,0.9)
			box.set_border_width_all(1)
			box.set_corner_radius_all(2)
			if _page == "home":
				box.set_border_width_all(0)
				box.border_width_left = 3
				if pair[0] == "normal": box.bg_color = Color("101e24b0")
			if pair[0] == "focus":
				box.border_color = Color(0.75,0.66,0.45,0.9)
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
	if not in_game:
		var record := ShiftRecord.read_slot()
		if not record.is_empty():
			_button(_column,"Продолжить   ·   "+Game.clock_for_chapter(record.game.chapter),func(): resume_requested.emit())
	_button(_column, "Вернуться к смене" if in_game else "Начать смену", _start_or_confirm)
	if in_game:
		_button(_column,"Сохранить смену",_save_game)
		if get_tree().current_scene == get_parent():
			_button(_column,"Главное меню",_confirm_menu)
	else:
		_button(_column,"Кинозал   ·   %d / 3" % ShiftRecord.endings().size(),_gallery)
	_button(_column, "Настройки", _options)
	_button(_column, "Управление", _controls)
	if not in_game:
		_button(_column, "Авторы", _credits)
	_button(_column, "Выйти из игры", _confirm_exit)
	(_column.get_child(0) as Button).grab_focus()

func _start_or_confirm() -> void:
	if in_game or ShiftRecord.read_slot().is_empty():
		start_requested.emit()
		return
	_page = "restart"
	_layout("Начать заново?", "Новое сохранение заменит текущую смену. Открытые финалы останутся в кинозале.")
	_button(_column,"Назад",_home)
	_button(_column,"Начать новую смену",func(): start_requested.emit())
	(_column.get_child(0) as Button).grab_focus()

func _gallery() -> void:
	_page = "gallery"
	_layout("Кинозал","Завершите смену, чтобы открыть новые финалы.")
	_button(_column,"Пролог",func(): replay_requested.emit("intro"))
	var seen := ShiftRecord.endings()
	for id: String in ["leave","answer","0317"]:
		if seen.has(id): _button(_column,NightFilm.TITLES[id],_watch.bind(id))
	_button(_column,"Назад",_home)

func _watch(id: String) -> void:
	replay_requested.emit(id)

func _save_game() -> void:
	var ok := ShiftRecord.save(get_parent())
	_page = "save"
	_layout("Смена сохранена" if ok else "Ошибка записи","При загрузке вы вернётесь к этой точке." if ok else "Проверьте свободное место.")
	_button(_column,"Назад",_home)

func _confirm_menu() -> void:
	_page = "return"
	_layout("В главное меню?","Несохранённые действия будут потеряны.")
	_button(_column,"В главное меню",func():
		get_tree().paused = false
		get_tree().reload_current_scene())
	_button(_column,"Назад",_home)

func _options() -> void:
	_page = "settings"
	_layout("Настройки", "Изменения применяются сразу и сохраняются при нажатии «Сохранить»")
	_section("ЭКРАН И ГРАФИКА")
	_choice("Режим экрана", "window", ["Оконный", "Полноэкранный"])
	_choice("Разрешение окна (полный экран — родное)", "resolution", ["1280 × 720", "1600 × 900", "1920 × 1080", "2560 × 1440", "3840 × 2160"])
	_choice("Ограничение FPS", "fps", ["30", "60", "120", "144", "Без ограничения"])
	_choice("Качество графики", "quality", ["Низкое · 75%", "Среднее · 90%", "Высокое · 100% / TAA"])
	_choice("Сглаживание", "antialias", ["Авто", "Выкл.", "FXAA", "TAA (Forward+)"])
	var sync := CheckButton.new()
	sync.text = "Вертикальная синхронизация (VSync)"
	sync.button_pressed = settings.values["vsync"]
	sync.toggled.connect(func(on: bool): _change("vsync", on))
	_column.add_child(sync)
	_slider("Яркость", "brightness", 0.65, 1.25, 0.05)
	_section("УПРАВЛЕНИЕ")
	_slider("Поле зрения", "fov", 65, 100, 1)
	_slider("Чувствительность мыши", "mouse", 0.5, 4, 0.1)
	_slider("Покачивание руки", "hand_motion", 0, 1, 0.1)
	_section("ЗВУК")
	_slider("Общая громкость", "volume", 0, 1, 0.05)
	_slider("Громкость речи", "voice", 0, 1, 0.05)
	_toggle("Реплики Максима", "thoughts")
	_section("ИНТЕРФЕЙС")
	_choice("HUD", "hud", ["Полный", "Компактный", "Скрытый"])
	_toggle("Субтитры", "subtitles")
	_slider("Размер субтитров", "subtitle_size", 16, 26, 1)
	_toggle("Точка прицеливания", "reticle")
	_toggle("Мини-карта и цель", "mini_map")
	_toggle("Анимация главного меню", "menu_motion")
	_toggle("Счётчик FPS", "fps_counter")
	# Always-visible footer; saving no longer requires scrolling through every setting.
	_status = _label(_outer, "", 14, Color(0.74,0.83,0.76))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation",12)
	_outer.add_child(actions)
	_button(actions, "Сохранить и вернуться", _save_back)
	var reset := Button.new()
	reset.text = "Сбросить"
	reset.custom_minimum_size = Vector2(180,50)
	reset.pressed.connect(func():
		settings.values = ShiftSettings.DEFAULTS.duplicate()
		settings.apply(get_parent())
		_options())
	actions.add_child(reset)

func _section(caption: String) -> void:
	var l := _label(_column,caption,14,Color(0.81,0.69,0.46))
	l.custom_minimum_size.y = 31

func _toggle(caption: String,key: String) -> void:
	var field := CheckButton.new()
	field.text = caption
	field.button_pressed = settings.values[key]
	field.toggled.connect(func(on: bool): _change(key,on))
	_column.add_child(field)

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
	_label(_column, "WASD — движение\nМышь — обзор\nShift — бег   /   Ctrl или C — присесть\nE — взаимодействие\nF — вкл./выкл. фонарь\n1 — взять фонарь   /   2 — блокнот\nR — питание радио   /   T — частота\nJ / Tab — журнал   /   M — карта\nEsc — меню паузы", 21, Color(0.82,0.86,0.83))
	_button(_column, "Назад", _home)

func _credits() -> void:
	_page = "credits"
	_layout("Авторы", "")
	_label(_column, "SHIFT 03:17 · оригинальный проект\nGodot Engine · MIT\nМодели и материалы Poly Haven · CC0\nРусская нейросетевая озвучка · Piper / SOVA (CC BY 4.0)\nПолный список источников находится в README сборки.", 21, Color(0.82,0.86,0.83))
	_button(_column, "Назад", _home)

func _confirm_exit() -> void:
	_page = "exit"
	_layout("Завершить игру?", "Несохранённые действия будут потеряны.")
	_button(_column, "Выйти", func(): quit_requested.emit())
	_button(_column, "Назад", _home)

func _button(parent: Control, caption: String, callback: Callable) -> void:
	var b := Button.new()
	b.text = caption
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(354, 44)
	if _page == "home": b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(callback)
	parent.add_child(b)

func _input(event: InputEvent) -> void:
	if not visible: return
	if event.is_action_pressed("pause"):
		if _page == "settings":
			_save_back()
		elif _page != "home":
			_home()
		elif in_game:
			start_requested.emit()
		get_viewport().set_input_as_handled()
