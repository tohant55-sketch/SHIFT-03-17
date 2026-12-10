extends Node
## QuestSystem — задания, цели глав и переходы (W2.3, TASKS W2.3).
## Канон целей: дословные цитаты GDD §2.3 (совпадают с hud.gd::OBJECTIVES).
## Данные: res://data/quests.json; fallback — DEFAULT_QUESTS (план W2.3 §3).
## Контракты: EventBus W1.1 без новых сигналов; get_state()/set_state() для
## SaveSystem (W4.2); переходы глав в геймплее — единолично Game.set_chapter().
## Контракт W3.1: beat-флаги читает через Game.has_flag; сам EventSystem не
## вызывает; наружу — read-only API is_completed/get_completed/get_active_id.

const GameScript := preload("res://autoload/game.gd")
const DATA_PATH := "res://data/quests.json"

## Канон GDD §2.3 / hud.gd::OBJECTIVES — fallback при отсутствии/битом файле.
const DEFAULT_QUESTS := [
	{
		"id": "q_intro_prep",
		"chapter": "intro",
		"objective": "Необходимо проверить генератор, включить освещение, "
				+ "изучить инструкции и подготовить оборудование.",
		"conditions": [{"type": "flag", "id": "beat_part1"}],
		"completes_chapter": "part1",
	},
	{
		"id": "q_part1_signals",
		"chapter": "part1",
		"objective": "Игрок начинает получать странные радиосигналы.",
		"conditions": [{"type": "flag", "id": "beat_part2"}],
		"completes_chapter": "part2",
	},
	{
		"id": "q_part2_docs",
		"chapter": "part2",
		"objective": "Игрок обнаруживает старые документы и фотографии "
				+ "сотрудников, работавших на станции в 2016 году.",
		"conditions": [{"type": "flag", "id": "beat_part3"}],
		"completes_chapter": "part3",
	},
	{
		"id": "q_part3_power",
		"chapter": "part3",
		"objective": "Игрок должен самостоятельно восстановить питание и "
				+ "проверить состояние генератора.",
		"conditions": [{"type": "puzzle", "id": "power"}],
		"completes_chapter": "finale",
	},
	{
		"id": "q_finale_decision",
		"chapter": "finale",
		"objective": "Игрок должен решить, что делать с работающей "
				+ "радиосистемой.",
		"conditions": [{"type": "decision"}],
		"completes_chapter": "",
	},
]

var _quests: Array = []
var _by_chapter: Dictionary = {}
var _completed: Array = []
var _puzzles: Dictionary = {}
var _radio: Dictionary = {}
var _active_id: String = ""
var _applying: bool = false
var _prev_state: int = -1


func _ready() -> void:
	_load_data()
	var bus := _bus()
	if bus:
		bus.chapter_changed.connect(_on_chapter)
		bus.story_flag_set.connect(_on_flag)
		bus.puzzle_solved.connect(_on_puzzle)
		bus.item_added.connect(_on_item)
		bus.item_used.connect(_on_item_used)
		bus.document_found.connect(_on_doc)
		bus.radio_message_finished.connect(_on_radio)
	var game := _game()
	if game:
		_prev_state = int(game.state)
	_sync_active(true)


## Read-only API для будущих систем (W3.1 EventSystem, W3.5 EndingSystem).
func get_quest_count() -> int:
	return _quests.size()


func is_completed(quest_id: String) -> bool:
	return _completed.has(quest_id)


func get_completed() -> Array:
	return _completed.duplicate()


func get_active_id() -> String:
	return _active_id


func get_active_objective() -> String:
	if _active_id != "":
		return String(_quest_by_id(_active_id).get("objective", ""))
	return _canon_for(_chapter())


## Сброс прогресса нового прохождения (план W2.3 §2.5, правка G1).
func reset_for_new_playthrough() -> void:
	_completed = []
	_puzzles = {}
	_radio = {}
	_sync_active(true)


## Test-only: подмена реестра данных; null = перечитать файл (fallback DEFAULT).
func load_data_for_test(data: Variant) -> void:
	if data == null:
		_load_data()
	else:
		_quests = _parse_quests(data)
		_build_index()
	_sync_active(true)


## Состояние для SaveSystem (W4.2): только JSON-примитивы (план §6).
func get_state() -> Dictionary:
	return {
		"completed": _completed.duplicate(),
		"active": _active_id,
		"puzzles": _puzzles.keys(),
		"radio": _radio.keys(),
	}


func set_state(data: Dictionary) -> void:
	_completed = []
	var cv: Variant = data.get("completed", [])
	if typeof(cv) == TYPE_ARRAY:
		for entry: Variant in (cv as Array):
			var sid := str(entry)
			if sid == "" or _completed.has(sid):
				continue
			if _quest_by_id(sid).is_empty():
				continue
			_completed.append(sid)
	_puzzles = _str_set(data.get("puzzles", []))
	_radio = _str_set(data.get("radio", []))
	var game := _game()
	if game:
		_prev_state = int(game.state)
	_sync_active(true)


func _bus() -> Node:
	return get_node_or_null("/root/EventBus")


func _game() -> Node:
	return get_node_or_null("/root/Game")


func _chapter() -> String:
	var game := _game()
	return String(game.chapter) if game else ""


func _load_data() -> void:
	var data: Variant = null
	if FileAccess.file_exists(DATA_PATH):
		var f := FileAccess.open(DATA_PATH, FileAccess.READ)
		if f:
			data = JSON.parse_string(f.get_as_text())
	_quests = _parse_quests(data)
	_build_index()


func _parse_quests(data: Variant) -> Array:
	var src: Array = []
	if typeof(data) == TYPE_DICTIONARY:
		var qv: Variant = (data as Dictionary).get("quests", [])
		if typeof(qv) == TYPE_ARRAY:
			src = qv as Array
	if src.is_empty():
		src = DEFAULT_QUESTS
	var order: Array = ["intro", "part1", "part2", "part3", "finale"]
	var game := _game()
	if game:
		order = game.CHAPTER_ORDER
	var out: Array = []
	for entry: Variant in src:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = entry as Dictionary
		var qid := str(d.get("id", ""))
		var chapter := str(d.get("chapter", ""))
		var objective := str(d.get("objective", ""))
		if qid == "" or objective == "" or not order.has(chapter):
			continue
		var conditions: Array = []
		var cv: Variant = d.get("conditions", [])
		if typeof(cv) == TYPE_ARRAY:
			for c: Variant in (cv as Array):
				if typeof(c) == TYPE_DICTIONARY:
					conditions.append(c)
		out.append({
			"id": qid,
			"chapter": chapter,
			"objective": objective,
			"conditions": conditions,
			"completes_chapter": str(d.get("completes_chapter", "")),
		})
	if out.is_empty():
		out = DEFAULT_QUESTS.duplicate(true)
	return out


func _build_index() -> void:
	_by_chapter = {}
	for entry: Variant in _quests:
		var d: Dictionary = entry as Dictionary
		var chapter := String(d.get("chapter", ""))
		if not _by_chapter.has(chapter):
			_by_chapter[chapter] = []
		(_by_chapter[chapter] as Array).append(d)


func _quest_by_id(qid: String) -> Dictionary:
	for entry: Variant in _quests:
		var d: Dictionary = entry as Dictionary
		if String(d.get("id", "")) == qid:
			return d
	return {}


func _canon_for(chapter: String) -> String:
	var list: Array = _by_chapter.get(chapter, [])
	for entry: Variant in list:
		var d: Dictionary = entry as Dictionary
		return String(d.get("objective", ""))
	return ""


func _str_set(v: Variant) -> Dictionary:
	var out := {}
	if typeof(v) == TYPE_ARRAY:
		for entry: Variant in (v as Array):
			var sid := str(entry)
			if sid != "":
				out[sid] = true
	return out


func _on_chapter(chapter_id: String, _clock: String) -> void:
	if _applying:
		return
	var game := _game()
	var has_progress := not _completed.is_empty() or not _puzzles.is_empty() \
			or not _radio.is_empty()
	if chapter_id == "intro" and game and has_progress \
			and (game.story_flags as Dictionary).is_empty():
		# G1: новое прохождение (start_new_game чистит флаги до эмиссии).
		# Загрузка сохранения не эмитит chapter_changed → состояние сейва цело.
		reset_for_new_playthrough()
		return
	_sync_active(true)


func _on_flag(_flag: String, value: bool) -> void:
	if value:
		_reevaluate()


func _on_puzzle(puzzle_id: String) -> void:
	_puzzles[puzzle_id] = true
	_reevaluate()


func _on_radio(msg_id: String) -> void:
	_radio[msg_id] = true
	_reevaluate()


func _on_item(_item_id: String, _count: int) -> void:
	_reevaluate()


func _on_item_used(_item_id: String) -> void:
	_reevaluate()


func _on_doc(_doc_id: String) -> void:
	_reevaluate()


## G2: enter_decision не эмитит сигнал → дооценка по смене состояния Game.
func _process(_delta: float) -> void:
	var game := _game()
	if game == null:
		return
	var st := int(game.state)
	if st != _prev_state:
		_prev_state = st
		_reevaluate()


func _reevaluate() -> void:
	var game := _game()
	if game == null or _applying:
		return
	var st := int(game.state)
	if st != int(GameScript.State.PLAYING) 			and st != int(GameScript.State.DECISION):
		return
	var q := _quest_by_id(_active_id)
	if q.is_empty():
		return
	if _evaluate(q):
		_complete(q)


func _evaluate(q: Dictionary) -> bool:
	var cv: Variant = q.get("conditions", [])
	if typeof(cv) != TYPE_ARRAY:
		return false
	for c: Variant in (cv as Array):
		if not _condition_met(c as Dictionary):
			return false
	return true


func _condition_met(d: Dictionary) -> bool:
	var ctype := str(d.get("type", ""))
	var cid := str(d.get("id", ""))
	var met := false
	match ctype:
		"flag":
			var game := _game()
			met = game != null and game.has_flag(cid)
		"puzzle":
			met = _puzzles.has(cid)
		"radio_message":
			met = _radio.has(cid)
		"item":
			var inv := _inventory()
			met = inv != null and inv.has_item(cid)
		"documents_key":
			var game2 := _game()
			met = game2 != null and game2.all_key_documents_found()
		"decision":
			var game3 := _game()
			met = game3 != null and int(game3.state) == int(GameScript.State.DECISION)
		_:
			push_warning("QuestSystem: неизвестный тип условия '%s'" % ctype)
			met = false
	return met


func _inventory() -> Node:
	var nodes := get_tree().get_nodes_in_group("inventory_system")
	if nodes.is_empty():
		return null
	return nodes[0]


func _complete(q: Dictionary) -> void:
	var qid := String(q.get("id", ""))
	_completed.append(qid)
	var bus := _bus()
	var game := _game()
	if bus:
		bus.journal_entry_added.emit({
			"category": "задача",
			"id": qid,
			"text": String(q.get("objective", "")),
			"chapter": String(game.chapter) if game else "",
		})
	var next := String(q.get("completes_chapter", ""))
	var transitioned := false
	if next != "" and game:
		var order: Array = game.CHAPTER_ORDER
		if order.find(next) > order.find(game.chapter):
			_applying = true
			game.set_chapter(next)
			_applying = false
			transitioned = true
		else:
			push_warning("QuestSystem: переход назад игнорируется (%s)" % next)
	if bus and not transitioned:
		# G3: переход главы Game сохраняет сам (request_autosave chapter:*).
		bus.request_autosave.emit("quest:%s" % qid)
	_sync_active(true)


func _sync_active(emit: bool) -> void:
	var chapter := _chapter()
	var list: Array = _by_chapter.get(chapter, [])
	var new_id := ""
	for entry: Variant in list:
		var d: Dictionary = entry as Dictionary
		var qid := String(d.get("id", ""))
		if new_id == "" and not _completed.has(qid):
			new_id = qid
	var changed := new_id != _active_id
	_active_id = new_id
	if not emit:
		return
	var text := String(_quest_by_id(_active_id).get("objective", "")) \
			if _active_id != "" else _canon_for(chapter)
	if text == "":
		return
	if changed or _active_id != "":
		var bus := _bus()
		if bus:
			bus.objective_changed.emit(text)
