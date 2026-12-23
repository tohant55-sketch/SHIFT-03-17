class_name PuzzlePower
extends Puzzle
## PuzzlePower — головоломка 1 «восстановление питания» (GDD §5.1, W2.4).
## part3 (блекаут): предохранитель установлен (инвентарь ИЛИ открытая
## workshop_panel W1.6 — единая цепочка без тупика) + верная комбинация
## переключателей щита (data/puzzles.json). Успех: power_state_changed(true),
## puzzle_solved("power"), request_autosave (база Puzzle); переход part3→finale
## выполняет QuestSystem (W2.3) по puzzle_solved.
## W3.1: головоломка доступна только ПОСЛЕ сюжетного отключения — источник
## истины флаг blackout_part3 (его ставит EventSystem после естественного
## завершения реплики 03:17), а не факт входа в part3.

const DATA_PATH := "res://data/puzzles.json"
const DEFAULT_SWITCHES := [false, true, true, false]
const FUSE_DEFAULT := "spare_fuse"
const PANEL_ID := "workshop_panel"
## Флаг сюжетного отключения (W3.1). Совпадает с part3_sequence.blackout_flag
## в data/story.json; расхождение ловит валидация EventSystem.
const BLACKOUT_FLAG := "blackout_part3"

var _target: Array = []
var _fuse_id: String = FUSE_DEFAULT
var _solved: bool = false
var _switches: Array = []


func _ready() -> void:
	puzzle_id = "power"
	_load()
	_switches.fill(false)


func _load() -> void:
	_target = DEFAULT_SWITCHES.duplicate()
	_fuse_id = FUSE_DEFAULT
	if FileAccess.file_exists(DATA_PATH):
		var f := FileAccess.open(DATA_PATH, FileAccess.READ)
		if f:
			var data: Variant = JSON.parse_string(f.get_as_text())
			if typeof(data) == TYPE_DICTIONARY:
				var pw: Variant = (data as Dictionary).get("power", {})
				if typeof(pw) == TYPE_DICTIONARY:
					var d: Dictionary = pw as Dictionary
					var fid := str(d.get("fuse", ""))
					if fid != "":
						_fuse_id = fid
					var sv: Variant = d.get("switches", [])
					if typeof(sv) == TYPE_ARRAY and not (sv as Array).is_empty():
						var norm: Array = []
						for e: Variant in (sv as Array):
							norm.append(_to_bool(e))
						_target = norm
	_switches = _target.duplicate()


static func _to_bool(v: Variant) -> bool:
	match typeof(v):
		TYPE_BOOL:
			return v as bool
		TYPE_INT, TYPE_FLOAT:
			return float(v) != 0.0
		TYPE_STRING:
			return (v as String).to_lower() in ["1", "true", "on", "вкл"]
		_:
			return v != null


func is_solved() -> bool:
	return _solved


## W3.1: блекаут активен — сюжетное отключение произошло и питание ещё не
## восстановлено. Флаг означает «отключение произошло», а не «питания нет»:
## после решения головоломки он остаётся в Game.story_flags как факт сюжета.
func is_blackout_active() -> bool:
	if _solved:
		return false
	var game := get_node_or_null("/root/Game")
	return game != null and game.has_flag(BLACKOUT_FLAG)


func get_switches() -> Array:
	return _switches.duplicate()


func get_lever_count() -> int:
	return _target.size()


## Позиция тумблера i (UI щита); до решения хранится в состоянии.
func set_switch(i: int, value: bool) -> void:
	if _solved or i < 0 or i >= _switches.size():
		return
	_switches[i] = value


func get_state() -> Dictionary:
	return {"solved": _solved, "switches": _switches.duplicate()}


func set_state(data: Dictionary) -> void:
	_solved = _to_bool(data.get("solved", false))
	var sv: Variant = data.get("switches", [])
	var norm: Array = []
	if typeof(sv) == TYPE_ARRAY:
		for e: Variant in (sv as Array):
			norm.append(_to_bool(e))
	while norm.size() < _target.size():
		norm.append(false)
	_switches = norm.slice(0, _target.size())
	if _solved:
		# Синхронизация мира после загрузки; без puzzle_solved/автосейва.
		var bus := get_node_or_null("/root/EventBus")
		if bus:
			bus.power_state_changed.emit(true)


## Все предусловия решения одним предикатом (порядок проверок сохранён):
## ещё не решено, глава part3, сюжетное отключение активно (W3.1), комбинация
## верна, предохранитель готов.
func _solve_allowed(input: Dictionary) -> bool:
	if _solved:
		return false
	var game := get_node_or_null("/root/Game")
	if game == null or String(game.chapter) != "part3":
		return false
	if not is_blackout_active():
		# W3.1, двойная защита (вторая линия): прямой вызов try_solve в обход
		# SwitchboardUI до сюжетного отключения отклоняется — предохранитель не
		# расходуется, power_state_changed/puzzle_solved не эмитятся, finale
		# недостижима раньше критической сцены 03:17.
		return false
	if not _input_matches(input):
		return false
	return _fuse_ready()


func try_solve(input: Dictionary) -> bool:
	if not _solve_allowed(input):
		return false
	var inv := _inventory()
	if inv != null and inv.has_item(_fuse_id):
		# Атомарность W1.6: расход только после успешного действия.
		if not inv.use_item(_fuse_id, Callable(self, "_spend_guard")):
			return false
	_solved = true
	_switches = _target.duplicate()
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.power_state_changed.emit(true)
	_announce_solved()
	return true


func _input_matches(input: Dictionary) -> bool:
	var sv: Variant = input.get("switches", [])
	if typeof(sv) != TYPE_ARRAY:
		return false
	var arr: Array = sv as Array
	if arr.size() != _target.size():
		return false
	for i in range(arr.size()):
		if _to_bool(arr[i]) != _target[i]:
			return false
	return true


func _spend_guard(_item_id: String) -> bool:
	return true


func has_fuse() -> bool:
	return _fuse_ready()

func _fuse_ready() -> bool:
	var inv := _inventory()
	if inv != null and inv.has_item(_fuse_id):
		return true
	for node: Node in get_tree().get_nodes_in_group("interactables"):
		if String(node.get("interactable_id")) == PANEL_ID:
			if node.has_method("is_open") and bool(node.is_open()):
				return true
	return false


func _inventory() -> Node:
	var nodes := get_tree().get_nodes_in_group("inventory_system")
	if nodes.is_empty():
		return null
	return nodes[0]
