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
	_status.text = ""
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
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.position = Vector2(-160, -120)
	box.size = Vector2(320, 240)
	_root.add_child(box)
	var title := Label.new()
	title.text = "Электрощит"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var row := HBoxContainer.new()
	box.add_child(row)
	for i in range(LEVER_NAMES.size()):
		var b := Button.new()
		b.toggle_mode = true
		b.text = "%s: вниз" % LEVER_NAMES[i]
		b.custom_minimum_size = Vector2(72, 48)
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
	actions.add_child(ok)
	var cancel := Button.new()
	cancel.text = "Закрыть"
	cancel.pressed.connect(func() -> void:
		close())
	actions.add_child(cancel)
