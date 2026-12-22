extends CanvasLayer
## SwitchboardUI — интерфейс щита головоломки питания (W2.4): 4 тумблера,
## «Применить», «Закрыть», строка статуса. Обратная связь подбора без сюжета:
## «Комбинация неверна.» / «Питание восстановлено.» Решение принимает
## PuzzlePower.try_solve; UI логику не дублирует.

const LEVER_NAMES := ["I", "II", "III", "IV"]

var _player: Node
var _puzzle: Node
var _root: Control
var _levers: Array = []
var _status: Label


func _ready() -> void:
	layer = 7
	_build()
	visible = false


func is_open() -> bool:
	return visible


func open_with(player: Node, puzzle: Node) -> void:
	_player = player
	_puzzle = puzzle
	_sync_levers()
	_status.text = "Предохранитель на месте" if puzzle.has_fuse() else "Нужен предохранитель с верстака в мастерской № 05."
	visible = true
	if _player != null and _player.has_method("set_active"):
		_player.set_active(false)


func close() -> void:
	visible = false
	if _player != null and _player.has_method("set_active"):
		_player.set_active(true)


func set_lever(i: int, value: bool) -> void:
	if i < 0 or i >= _levers.size():
		return
	(_levers[i] as Button).button_pressed = value
	if _puzzle != null and _puzzle.has_method("set_switch"):
		_puzzle.set_switch(i, value)


func get_status() -> String:
	return _status.text


func confirm() -> bool:
	if _puzzle == null:
		return false
	if not _puzzle.has_fuse():
		_status.text = "Сначала возьмите предохранитель в мастерской № 05."
		return false
	var cur: Array = []
	for lever: Variant in _levers:
		cur.append((lever as Button).button_pressed)
	var ok := bool(_puzzle.try_solve({"switches": cur}))
	if ok:
		_status.text = "Питание восстановлено."
		close()
	else:
		_status.text = "Комбинация неверна."
	return ok


func _sync_levers() -> void:
	if _puzzle == null or not _puzzle.has_method("get_switches"):
		return
	var sw: Array = _puzzle.get_switches()
	for i in range(mini(sw.size(), _levers.size())):
		(_levers[i] as Button).button_pressed = bool(sw[i])


func _build() -> void:
	_root = Control.new()
	_root.name = "SwitchboardRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var shade := ColorRect.new()
	shade.color = Color(0.01,0.02,0.023,0.86)
	_root.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("192727")
	style.border_color = Color("ad9567")
	style.border_width_top = 3
	style.set_content_margin_all(30)
	panel.add_theme_stylebox_override("panel",style)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation",19)
	panel.add_child(box)
	var title := Label.new()
	title.text = "Электрощит"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",27)
	box.add_child(title)
	var diagram := Label.new()
	diagram.text = "Аварийный пуск   /   схема под крышкой\nВнешние линии отключить. Обе внутренние подать на резерв."
	diagram.modulate = Color("d5bd8b")
	box.add_child(diagram)
	var row := HBoxContainer.new()
	box.add_child(row)
	for i in range(LEVER_NAMES.size()):
		var b := Button.new()
		b.toggle_mode = true
		b.text = "%s: вниз" % LEVER_NAMES[i]
		b.custom_minimum_size = Vector2(116, 68)
		var idx := i
		b.toggled.connect(func(pressed: bool) -> void:
			if _puzzle != null and _puzzle.has_method("set_switch"):
				_puzzle.set_switch(idx, pressed)
			b.text = "%s: %s" % [LEVER_NAMES[idx],
					"вверх" if pressed else "вниз"])
		row.add_child(b)
		_levers.append(b)
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_status)
	var actions := HBoxContainer.new()
	box.add_child(actions)
	var ok := Button.new()
	ok.text = "Применить"
	ok.pressed.connect(func() -> void:
		confirm())
	ok.custom_minimum_size = Vector2(228,48)
	actions.add_child(ok)
	var cancel := Button.new()
	cancel.text = "Закрыть"
	cancel.pressed.connect(func() -> void:
		close())
	cancel.custom_minimum_size = Vector2(228,48)
	actions.add_child(cancel)

func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()
