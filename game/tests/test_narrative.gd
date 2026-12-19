extends Node
## Тесты W2.7 — NarrativeDB и нарративные данные. Исполняются в headless-раннере.
## Часть 1 — unit: состав/схема данных (documents/photos/recordings), read-only API,
##           изоляция load_data_for_test, NarrativeItem, интеграция с Game
##           (key_documents_total, all_key_documents_found, концовка «03:17»),
##           сериализация состояния находок (GDD §10.3).
## Часть 2 — реальная сцена: дословная консистентность документов мира и данных,
##           однократность находки/записи журнала (регресс W1.4), сбор ключевых
##           документов, регресс W2.3 (переходы глав), запертый архив,
##           регресс W2.4 (puzzle power → finale).
##
## Граница честности: значения головоломок W2.5 (цифры/таблица/код шкафа) и
## W2.6 (порядок записей) канон GDD не задаёт (GDD_ANALYSIS Q-3, docs/W2-5-BLOCKER.md),
## поэтому их отсутствие в данных проверяется явно, а не маскируется заглушкой.
##
## Ограничение B-6 (не решён пользователем): GDD §8.3 не задаёт полный перечень
## «важных документов», поэтому W2.7 НЕ применяет ключевые записи данных к
## `Game.key_documents_total`. Тесты фиксируют: total не изменён этапом, условие
## `documents_key` (W2.3) и концовка «03:17» остаются недостижимы (RK-15 открыт),
## а факт данных (3 записи `key_document`) доступен только read-only.

const StationScene := preload("res://world/station.tscn")
const PlayerScene := preload("res://player/player_controller.tscn")
const GameScript := preload("res://autoload/game.gd")
const ItemScript := preload("res://narrative/narrative_item.gd")
const InvScript := preload("res://systems/inventory/inventory_system.gd")
const PuzzleScript := preload("res://puzzles/puzzle_power.gd")
const DbScript := preload("res://autoload/narrative_db.gd")

const ROOMS := ["exterior", "corridor", "radio", "generator", "living", "archive"]
const KEY_IDS := ["doc_locker_note", "doc_photo", "doc_logbook"]
const TARGET := [false, true, true, false]

var _check: Callable
var _bus: Node
var _game: Node
var _db: DbScript
var _quest: Node
var _station: Node
var _player: Node
var _inv: Node
var _puzzle: Node
var _saved_state: Dictionary = {}
var _docs_found: Array = []
var _journal: Array = []
var _insp: Array = []
var _solved: Array = []


func run(check: Callable) -> void:
	_check = check
	_bus = get_node_or_null("/root/EventBus")
	_game = get_node_or_null("/root/Game")
	_db = get_node_or_null("/root/NarrativeDB") as DbScript
	_quest = get_node_or_null("/root/QuestSystem")
	if _bus:
		_bus.document_found.connect(_on_doc)
		_bus.journal_entry_added.connect(_on_journal)
		_bus.inspection_requested.connect(_on_insp)
		_bus.puzzle_solved.connect(_on_solved)
	if _game:
		_saved_state = _game.get_state()
	_unit_tests()
	await _scene_tests()
	_cleanup()


func _on_doc(doc_id: String) -> void:
	_docs_found.append(doc_id)


func _on_journal(entry: Dictionary) -> void:
	_journal.append(entry)


func _on_insp(title: String, body: String) -> void:
	_insp.append([title, body])


func _on_solved(puzzle_id: String) -> void:
	_solved.append(puzzle_id)


func _arr_eq(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in range(a.size()):
		if a[i] != b[i]:
			return false
	return true


func _sorted_ids(items: Array) -> Array:
	var out: Array = []
	for entry: Variant in items:
		out.append(String((entry as NarrativeItem).id))
	out.sort()
	return out


func _unit_tests() -> void:
	if _db == null or _game == null:
		_check.call(false, "unit: NarrativeDB and Game autoloads available")
		return
	var counts: Dictionary = _db.get_counts()
	# [1] Данные загружены: 7 документов, 1 фото, 1 запись.
	_check.call(_db.is_loaded() and int(counts.get("documents", 0)) == 7
			and int(counts.get("photos", 0)) == 1
			and int(counts.get("recordings", 0)) == 1,
			"unit: narrative data loaded (7 documents, 1 photo, 1 recording)")
	# [2] Обязательные поля и допустимый тип каждой записи документов.
	var docs: Array = _db.get_documents()
	var fields_ok := true
	for entry: Variant in docs:
		var it: NarrativeItem = entry
		if it.id == "" or it.node_id == "" or it.title == "" or it.text == "":
			fields_ok = false
		if it.kind != ItemScript.KIND_DOCUMENT and it.kind != ItemScript.KIND_PHOTO:
			fields_ok = false
		if it.canon == "":
			fields_ok = false
	_check.call(fields_ok and docs.size() == 7,
			"unit: every document has id/node_id/title/text/canon and valid kind")
	# [3] Комнаты — только существующие зоны станции (station_layout).
	var rooms_ok := true
	for entry: Variant in docs:
		if not ROOMS.has((entry as NarrativeItem).room):
			rooms_ok = false
	_check.call(rooms_ok, "unit: document rooms are real station zones")
	# [4] Ключевые документы: total = 3 и состав = записка/фото/журнал.
	var keys: Array = _db.get_key_document_ids()
	var keys_sorted: Array = keys.duplicate()
	keys_sorted.sort()
	var expect: Array = KEY_IDS.duplicate()
	expect.sort()
	_check.call(_db.get_key_documents_total() == 3 and _arr_eq(keys_sorted, expect),
			"unit: key documents total 3 with canon set (note, photo, logbook)")
	# [5] Разбивка по комнатам; архив пуст (контент W2.5/W2.6 не утверждён).
	_check.call(_db.get_documents_by_room("radio").size() == 3
			and _db.get_documents_by_room("living").size() == 2
			and _db.get_documents_by_room("corridor").size() == 1
			and _db.get_documents_by_room("generator").size() == 1
			and _db.get_documents_by_room("archive").is_empty(),
			"unit: documents per room; archive empty until canon data arrives")
	# [6] Фото связано с документом и описание дословно совпадает.
	var photo: NarrativeItem = _db.get_photo("photo_crew_shift")
	var photo_doc: NarrativeItem = _db.get_document("doc_photo")
	_check.call(photo != null and photo_doc != null
			and photo.document_id == "doc_photo" and photo.node_id == "crew_photo"
			and photo.room == "living" and photo.text == photo_doc.text,
			"unit: photo linked to doc_photo, description identical")
	# [7] Запись архива: комната/глава, дословная цитата GDD §2.3, audio пусто (W2.8),
	#     порядок НЕ задан (W2.6, Q-3).
	var rec: NarrativeItem = _db.get_recording("rec_archive_last_call")
	_check.call(rec != null and rec.room == "archive" and rec.chapter == "finale"
			and rec.text.find("Если он снова выйдет на связь, не отвечайте") >= 0
			and rec.audio == "" and rec.get_field("order", null) == null,
			"unit: archive recording canon quote, audio W2.8, no order (W2.6)")
	# [8] Таблицы соответствия сигналов в данных нет — блокер W2.5 не замаскирован.
	var no_table := _db.get_document("doc_signal_table") == null
	for entry: Variant in docs:
		var it: NarrativeItem = entry
		if it.title.to_lower().find("таблиц") >= 0 or it.text.to_lower().find("таблиц") >= 0:
			no_table = false
	_check.call(no_table, "unit: no signal table document invented (W2.5 blocked)")
	# [9] payload — структурная заготовка без ложных игровых значений.
	var payload_empty := true
	for entry: Variant in docs:
		if not (entry as NarrativeItem).payload.is_empty():
			payload_empty = false
	_check.call(payload_empty and _db.get_payload("doc_logbook", "code", null) == null,
			"unit: payloads empty, no fake puzzle values in data")
	# [10] Изоляция тестов: подмена данных и восстановление с диска.
	_db.load_data_for_test({"documents": [
				{"id": "t_doc", "node_id": "t", "type": "document", "title": "T",
				"text": "t", "room": "corridor", "key_document": true}],
			"photos": [], "recordings": []})
	var swapped := _db.get_counts()
	var swapped_total: int = _db.get_key_documents_total()
	_db.load_data_for_test(null)
	var restored: Dictionary = _db.get_counts()
	_check.call(int(swapped.get("documents", 0)) == 1 and swapped_total == 1
			and int(restored.get("documents", 0)) == 7
			and _db.get_key_documents_total() == 3,
			"unit: load_data_for_test isolates and reloads real data")
	# [11] NarrativeItem: мусорные записи невалидны, корректная — валидна.
	var junk: NarrativeItem = ItemScript.from_data(null, "document")
	var junk2: NarrativeItem = ItemScript.from_data({"title": "без id"}, "document")
	var good: NarrativeItem = ItemScript.from_data(
			{"id": "x", "node_id": "n", "title": "З", "text": "т", "room": "radio",
			"key_document": true, "payload": {"k": 1}}, "document")
	_check.call(not junk.is_valid() and not junk2.is_valid() and good.is_valid()
			and good.room == "radio" and good.key_document
			and int(good.get_payload("k", 0)) == 1,
			"unit: NarrativeItem rejects junk entries, maps fields and payload")
	# [12] Санитизация key_document из JSON-примитивов.
	var b1: NarrativeItem = ItemScript.from_data({"id": "a", "key_document": "1"})
	var b2: NarrativeItem = ItemScript.from_data({"id": "b", "key_document": "вкл"})
	var b3: NarrativeItem = ItemScript.from_data({"id": "c", "key_document": 0})
	var b4: NarrativeItem = ItemScript.from_data({"id": "d", "key_document": null})
	_check.call(b1.key_document and b2.key_document and not b3.key_document
			and not b4.key_document,
			"unit: key_document sanitized from bool/int/string/null")
	# [13] Форма записи журнала совпадает с контрактом Examinable (W1.4/W2.2).
	var je: Dictionary = good.to_journal_entry()
	_check.call(je.size() == 4 and String(je.get("id", "")) == "x"
			and String(je.get("title", "")) == "З" and String(je.get("text", "")) == "т"
			and bool(je.get("key", false)),
			"unit: journal entry shape {id,title,text,key}")
	# [14] request_view эмитит inspection_requested; без шины — false.
	var before_view: int = _insp.size()
	var viewed: bool = good.request_view(_bus)
	var rejected: bool = good.request_view(null)
	_check.call(viewed and not rejected and _insp.size() == before_view + 1
			and String(_insp[-1][0]) == "З" and String(_insp[-1][1]) == "т",
			"unit: request_view opens InspectPanel via existing signal")
	# [15] B-6 не решён: W2.7 НЕ задаёт общий total ключевых документов.
	var saved_total: int = int(_saved_state.get("key_documents_total", 0))
	var probe: Node = GameScript.new()
	probe.name = "GameProbeNarrative"
	add_child(probe)
	var probe_total: int = int(probe.get("key_documents_total"))
	probe.free()
	_check.call(probe_total == 0 and int(_game.get("key_documents_total")) == saved_total
			and _db.get_key_documents_total() == 3,
			"unit: B-6 open — Game total untouched, data reports 3 key records read-only")
	# [16] Без B-6: находки регистрируются, но documents_key/концовка недостижимы.
	_game.found_key_documents.clear()
	for doc_id: String in KEY_IDS:
		_game.register_key_document(doc_id)
	var registered: int = (_game.get("found_key_documents") as Dictionary).size()
	var claims_all: bool = _game.all_key_documents_found()
	var ending_now: String = GameScript.determine_ending("stay", claims_all)
	_check.call(registered == 3 and not claims_all and ending_now == ""
			and GameScript.determine_ending("stay", true) == "0317"
			and GameScript.determine_ending("stay", false) == "",
			"unit: finds registered, secret ending NOT claimed reachable (B-6 open)")
	# [17] Состояние находок сериализуется (GDD §10.3 «Найденные документы»).
	var st: Dictionary = _game.get_state()
	var parsed: Variant = JSON.parse_string(JSON.stringify(st))
	var save_probe: Node = GameScript.new()
	save_probe.name = "GameSaveProbeNarrative"
	add_child(save_probe)
	save_probe.call("set_state", parsed)
	var survived_total: int = int(save_probe.get("key_documents_total"))
	var survived_docs: Dictionary = save_probe.get("found_key_documents")
	var survived_claim: bool = bool(save_probe.call("all_key_documents_found"))
	save_probe.free()
	_check.call(survived_docs.size() == 3 and survived_total == saved_total
			and not survived_claim,
			"unit: found documents survive JSON round-trip; total unchanged (B-6)")


func _settle() -> void:
	for i in range(6):
		await get_tree().process_frame


func _scene_tests() -> void:
	_station = StationScene.instantiate()
	add_child(_station)
	_player = PlayerScene.instantiate()
	add_child(_player)
	_player.set_active(true)
	_inv = InvScript.new()
	add_child(_inv)
	_puzzle = PuzzleScript.new()
	add_child(_puzzle)
	await _settle()
	if _quest and _quest.has_method("reset_for_new_playthrough"):
		_quest.call("reset_for_new_playthrough")
	_game.start_new_game()
	await _settle()
	# [18] Документы мира и данных совпадают дословно (защита канона от расхождения).
	var world: Dictionary = {}
	for node: Node in get_tree().get_nodes_in_group("interactables"):
		var dv: Variant = node.get("document_id")
		if dv == null or str(dv) == "":
			continue
		world[str(dv)] = node
	var world_ids: Array = world.keys()
	world_ids.sort()
	var data_ids: Array = _sorted_ids(_db.get_documents())
	var verbatim := _arr_eq(world_ids, data_ids)
	for doc_id: String in data_ids:
		var item: NarrativeItem = _db.get_document(doc_id)
		var node: Node = world.get(doc_id, null)
		if node == null:
			verbatim = false
			continue
		if str(node.get("inspect_title")) != item.title:
			verbatim = false
		if str(node.get("inspect_text")) != item.text:
			verbatim = false
		if bool(node.get("key_document")) != item.key_document:
			verbatim = false
	_check.call(verbatim and world_ids.size() == 7,
			"scene: world documents match data verbatim (title/text/key)")
	# [19] Ключевых документов в мире столько же, сколько в данных (3).
	var world_keys: Array = []
	for doc_id: String in world_ids:
		if bool((world[doc_id] as Node).get("key_document")):
			world_keys.append(doc_id)
	world_keys.sort()
	var data_keys: Array = _db.get_key_document_ids()
	data_keys.sort()
	_check.call(world_keys.size() == 3 and _arr_eq(world_keys, data_keys)
			and int(_game.get("key_documents_total")) == 0,
			"scene: world key docs = data key records (3); Game total left 0 (B-6)")
	# [20] Осмотр журнала наблюдений: находка, запись журнала, ключевой документ.
	var logbook: Node = world.get("doc_logbook", null)
	var lb_item: NarrativeItem = _db.get_document("doc_logbook")
	var d0: int = _docs_found.size()
	var j0: int = _journal.size()
	var i0: int = _insp.size()
	var opened: bool = bool(logbook.call("interact", _player))
	var je: Dictionary = _journal[-1] if _journal.size() > j0 else {}
	var found_docs: Dictionary = _game.get("found_key_documents")
	_check.call(opened and _insp.size() == i0 + 1 and _docs_found.size() == d0 + 1
			and str(_docs_found[-1]) == "doc_logbook" and _journal.size() == j0 + 1
			and str(je.get("id", "")) == "doc_logbook"
			and str(je.get("title", "")) == lb_item.title
			and str(je.get("text", "")) == lb_item.text and bool(je.get("key", false))
			and _game.has_flag("examined:doc_logbook") and found_docs.has("doc_logbook"),
			"scene: examine logbook → find, journal entry, key document registered")
	# [21] Повторный осмотр: панель открывается, находка/журнал не дублируются.
	var d1: int = _docs_found.size()
	var j1: int = _journal.size()
	var i1: int = _insp.size()
	logbook.call("interact", _player)
	_check.call(_insp.size() == i1 + 1 and _docs_found.size() == d1
			and _journal.size() == j1,
			"scene: repeat examine reopens panel, no duplicate find/journal (W1.4)")
	# [22] Все ключевые документы собраны; документы НЕ двигают главы (регресс W2.3).
	for doc_id: String in ["doc_locker_note", "doc_photo"]:
		(world[doc_id] as Node).call("interact", _player)
	var found_three: int = (_game.get("found_key_documents") as Dictionary).size()
	var claims_all_scene: bool = _game.all_key_documents_found()
	var chapter_after_docs: String = _game.chapter
	_game.set_flag("beat_part1")
	await _settle()
	_check.call(found_three == 3 and not claims_all_scene
			and chapter_after_docs == "intro" and _game.chapter == "part1",
			"scene: 3 key docs found in world, all_found false (B-6); chapters by flags (W2.3)")
	# [23] Архив заперт до финала, контент архива не выдуман, запись не проиграна.
	var archive_door: Node = null
	for node: Node in get_tree().get_nodes_in_group("interactables"):
		if str(node.get("interactable_id")) == "d_archive":
			archive_door = node
	var rec: NarrativeItem = _db.get_recording("rec_archive_last_call")
	_check.call(archive_door != null and bool(archive_door.get("locked"))
			and _db.get_documents_by_room("archive").is_empty()
			and not rec.is_found(_game),
			"scene: archive locked, no archive content invented (W2.5/W2.6 pending)")
	# [24] Регресс W2.4: питание → puzzle_solved("power") → переход в finale.
	if _game.chapter != "part3":
		_game.set_flag("beat_part2")
		await _settle()
		_game.set_flag("beat_part3")
		await _settle()
	var part3: String = _game.chapter
	# W3.1: решение доступно только после сюжетного отключения (флаг ставит
	# EventSystem по естественному завершении реплики 03:17; событийный слой
	# проверяет test_events.gd, здесь — только регресс цепочки W2.4).
	_game.set_flag(PuzzleScript.BLACKOUT_FLAG, true)
	_inv.add_item("spare_fuse")
	var s0: int = _solved.size()
	var solved: bool = _puzzle.try_solve({"switches": TARGET})
	await _settle()
	_check.call(part3 == "part3" and solved and _solved.size() == s0 + 1
			and str(_solved[-1]) == "power" and _game.chapter == "finale"
			and not _inv.has_item("spare_fuse"),
			"scene: W2.4 power puzzle → finale intact with NarrativeDB autoload")


func _cleanup() -> void:
	Engine.time_scale = 1.0
	if _db != null:
		_db.load_all()
	if _game != null and not _saved_state.is_empty():
		_game.call("set_state", _saved_state)
	if _bus != null:
		if _bus.document_found.is_connected(_on_doc):
			_bus.document_found.disconnect(_on_doc)
		if _bus.journal_entry_added.is_connected(_on_journal):
			_bus.journal_entry_added.disconnect(_on_journal)
		if _bus.inspection_requested.is_connected(_on_insp):
			_bus.inspection_requested.disconnect(_on_insp)
		if _bus.puzzle_solved.is_connected(_on_solved):
			_bus.puzzle_solved.disconnect(_on_solved)
	for node: Node in [_puzzle, _inv, _player, _station]:
		if node != null and is_instance_valid(node):
			node.free()
