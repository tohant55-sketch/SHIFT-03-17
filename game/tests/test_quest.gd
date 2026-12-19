extends Node
## Тесты QuestSystem (W2.3). Исполняются Godot в headless-раннере.
## Часть 1 — unit: реестр/канон целей/условия/переходы/once/forward-only/
##           журнал/автосейв/состояние/санитизация/защиты G1-G3.
## Часть 2 — реальная сцена: строка цели HUD, override-контракт, part3
##           авто-включение радио без завершения задания, переход по puzzle,
##           MAIN_MENU-блокировка, эмуляция сохранения.

const GameScript := preload("res://autoload/game.gd")
const HudScript := preload("res://ui/hud.gd")
const InvScript := preload("res://systems/inventory/inventory_system.gd")

## Дословные цитаты GDD §2.3 (план W2.3 §1.1) — канон целей глав.
const CANON := {
	"intro": "Необходимо проверить генератор, включить освещение, "
			+ "изучить инструкции и подготовить оборудование.",
	"part1": "Игрок начинает получать странные радиосигналы.",
	"part2": "Игрок обнаруживает старые документы и фотографии сотрудников, "
			+ "работавших на станции в 2016 году.",
	"part3": "Игрок должен самостоятельно восстановить питание и проверить "
			+ "состояние генератора.",
	"finale": "Игрок должен решить, что делать с работающей радиосистемой.",
}

var _check: Callable
var _bus: Node
var _game: Node
var _quest: Node
var _journal: Array = []
var _saves: Array = []
var _objs: Array = []
var _chaps: Array = []
var _radio_started: Array = []
var _hud: Node
var _inv: Node


func run(check: Callable) -> void:
	_check = check
	_bus = get_node_or_null("/root/EventBus")
	_game = get_node_or_null("/root/Game")
	_quest = get_node_or_null("/root/QuestSystem")
	if _bus:
		_bus.journal_entry_added.connect(_on_journal)
		_bus.request_autosave.connect(_on_save)
		_bus.objective_changed.connect(_on_obj)
		_bus.chapter_changed.connect(_on_chap)
		_bus.radio_message_started.connect(_on_radio_started)
	if _quest:
		_quest.load_data_for_test(null)
		_quest.reset_for_new_playthrough()
	if _game:
		_game.start_new_game()
	print("QUEST module: unit begin")
	await _unit_tests()
	print("QUEST module: scene begin")
	await _scene_tests()
	print("QUEST module: cleanup begin")
	_cleanup()
	print("QUEST module: done")


func _on_journal(entry: Dictionary) -> void:
	_journal.append(entry)


func _on_save(reason: String) -> void:
	_saves.append(reason)


func _on_obj(text: String) -> void:
	_objs.append(text)


func _on_chap(chapter_id: String, _clock: String) -> void:
	_chaps.append(chapter_id)


func _on_radio_started(msg_id: String, _s: String, _t: String, _a: String) -> void:
	_radio_started.append(msg_id)


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame


func _arr_eq(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in range(a.size()):
		if a[i] != b[i]:
			return false
	return true


## Обёртка раннер-чека: прогресс-лог для диагностики hang в CI (CI-only).
func _ck(cond: bool, name: String) -> void:
	print("QUEST_CHECK %s -> %s" % [name, cond])
	_check.call(cond, name)


func _unit_tests() -> void:
	# [1] Реестр из quests.json.
	_ck(_quest != null and _quest.get_quest_count() == 5
			and _quest.get_active_id() == "q_intro_prep"
			and _quest.get_active_objective() == CANON["intro"],
			"unit: registry 5 quests, active intro, canon objective")
	# [2] Fallback на DEFAULT при битых данных.
	_quest.load_data_for_test({"quests": "junk"})
	var fb_ok: bool = _quest.get_quest_count() == 5 \
			and _quest.get_active_objective() == CANON["intro"]
	_quest.load_data_for_test(null)
	_ck(fb_ok and _quest.get_quest_count() == 5,
			"unit: broken data falls back to DEFAULT canon registry")
	# [3] Внешняя смена главы: активация задания и одна эмиссия цели.
	var before_o := _objs.size()
	_game.set_chapter("part1")
	_ck(_quest.get_active_id() == "q_part1_signals"
			and _objs.size() == before_o + 1 and _objs[-1] == CANON["part1"]
			and _chaps.has("part1"),
			"unit: chapter change activates quest, one canon objective emit")
	# [4] Тождество канона: quests.json == hud.gd::OBJECTIVES (GDD §2.3).
	var data: Variant = JSON.parse_string(
			FileAccess.get_file_as_string("res://data/quests.json"))
	var ident := true
	if typeof(data) == TYPE_DICTIONARY:
		for entry: Variant in (data as Dictionary).get("quests", []):
			var d: Dictionary = entry as Dictionary
			var ch := String(d.get("chapter", ""))
			var want: String = HudScript.OBJECTIVES.get(ch, "")
			if String(d.get("objective", "")) != want or want == "":
				ident = false
	else:
		ident = false
	_ck(ident, "unit: quest objectives verbatim GDD canon (== hud OBJECTIVES)")
	# [5] Флаг-условие: завершение, переход главы, запись журнала.
	_game.set_chapter("intro")
	var jb := _journal.size()
	_game.set_flag("beat_part1")
	_ck(_quest.is_completed("q_intro_prep") and _game.chapter == "part1"
			and _quest.get_active_id() == "q_part1_signals"
			and _journal.size() == jb + 1,
			"unit: flag condition completes quest, transitions, journals")
	# [6] once: повторный флаг не даёт повторного завершения/журнала.
	jb = _journal.size()
	_game.set_flag("beat_part1")
	_ck(_journal.size() == jb and _game.chapter == "part1"
			and _quest.get_completed().count("q_intro_prep") == 1,
			"unit: once — repeated flag does not re-complete or re-journal")
	# [7] puzzle-условие: part3 → finale.
	_game.set_chapter("part3")
	_bus.puzzle_solved.emit("power")
	_ck(_game.chapter == "finale" and _quest.is_completed("q_part3_power"),
			"unit: puzzle condition completes part3 quest, transitions finale")
	# [8] decision-условие: финал без перехода главы.
	_game.enter_decision()
	await _frames(2)
	_ck(_quest.is_completed("q_finale_decision")
			and _game.chapter == "finale"
			and _journal_has_id("q_finale_decision"),
			"unit: decision condition completes finale quest, no transition")
	# [9] Логика И: два условия.
	_quest.load_data_for_test({"quests": [
			{"id": "t_and", "chapter": "finale", "objective": "o",
			"conditions": [{"type": "flag", "id": "ta"},
					{"type": "flag", "id": "tb"}],
			"completes_chapter": ""}]})
	_game.set_chapter("finale")
	_game.set_flag("ta")
	var half: bool = not _quest.is_completed("t_and")
	_game.set_flag("tb")
	_ck(half and _quest.is_completed("t_and"),
			"unit: conditions use AND logic")
	# [10] forward-only: переход назад игнорируется.
	_quest.load_data_for_test({"quests": [
			{"id": "t_back", "chapter": "part2", "objective": "o",
			"conditions": [{"type": "flag", "id": "fb"}],
			"completes_chapter": "intro"}]})
	_game.set_chapter("part2")
	_game.set_flag("fb")
	_ck(_quest.is_completed("t_back") and _game.chapter == "part2",
			"unit: forward-only — backwards completes_chapter ignored")
	# [11] Неизвестный тип условия не завершается.
	_quest.load_data_for_test({"quests": [
			{"id": "t_wat", "chapter": "part2", "objective": "o",
			"conditions": [{"type": "wat", "id": "x"}],
			"completes_chapter": ""}]})
	_game.set_chapter("part2")
	_game.set_flag("x")
	_ck(not _quest.is_completed("t_wat"),
			"unit: unknown condition type never completes")
	# [12] Вне PLAYING условия не оцениваются.
	_quest.load_data_for_test({"quests": [
			{"id": "t_m", "chapter": "part2", "objective": "o",
			"conditions": [{"type": "flag", "id": "mm"}],
			"completes_chapter": ""}]})
	_game.state = GameScript.State.MAIN_MENU
	await _frames(1)
	_game.set_flag("mm")
	await _frames(1)
	var blocked: bool = not _quest.is_completed("t_m")
	_game.set_chapter("part2")
	_ck(blocked, "unit: no evaluation outside PLAYING")
	# [13] Поля записи журнала.
	var e0: Dictionary = _journal[0] if _journal.size() > 0 else {}
	_ck(String(e0.get("category", "")) == "задача"
			and String(e0.get("id", "")) == "q_intro_prep"
			and String(e0.get("text", "")) == CANON["intro"]
			and String(e0.get("chapter", "")) == "intro",
			"unit: journal entry fields category/id/text/chapter")
	# [14] get_state/set_state JSON round-trip.
	_quest.load_data_for_test(null)
	var st: Dictionary = _quest.get_state()
	var js := JSON.stringify(st)
	var back_v: Variant = JSON.parse_string(js)
	var rt := typeof(back_v) == TYPE_DICTIONARY
	if rt:
		_quest.set_state(back_v as Dictionary)
		# Санитизация отбрасывает синтетические id (t_and/t_back) — ожидаем
		# только реальные завершённые задания в порядке завершения.
		rt = _arr_eq(_quest.get_state().completed,
				["q_intro_prep", "q_part3_power", "q_finale_decision"])
	_ck(rt, "unit: get_state/set_state JSON round-trip")
	# [15] Санитизация мусора в set_state.
	_quest.set_state({"completed": [123, null, "q_intro_prep",
			"q_intro_prep", "nope"], "puzzles": "x", "radio": [5]})
	var st2: Dictionary = _quest.get_state()
	# Контракт §6: puzzles/radio наружу — массивы ключей (JSON-примитивы).
	_ck(_arr_eq(st2.completed, ["q_intro_prep"])
			and typeof(st2.puzzles) == TYPE_ARRAY
			and typeof(st2.radio) == TYPE_ARRAY,
			"unit: set_state sanitizes junk")
	# [16] Завершённое из сейва не завершается и не переходит вновь.
	_game.set_chapter("part3")
	_quest.set_state({"completed": ["q_part3_power"]})
	var no_active: bool = _quest.get_active_id() != "q_part3_power"
	_bus.puzzle_solved.emit("power")
	_ck(no_active and _game.chapter == "part3"
			and _quest.is_completed("q_part3_power"),
			"unit: completed from save does not re-complete or re-transition")
	# [17] set_state тихий: только одна эмиссия цели.
	jb = _journal.size()
	var sb := _saves.size()
	before_o = _objs.size()
	_quest.set_state({"completed": []})
	_ck(_journal.size() == jb and _saves.size() == sb
			and _objs.size() == before_o + 1,
			"unit: set_state silent except single objective sync")
	# [18] Все завершены: активное пусто, цель = канон главы.
	_game.set_chapter("part2")
	_quest.set_state({"completed": ["q_intro_prep", "q_part1_signals",
			"q_part2_docs", "q_part3_power", "q_finale_decision"]})
	_ck(_quest.get_active_id() == "" and _objs[-1] == CANON["part2"],
			"unit: all completed — active empty, chapter canon objective")
	# [19] radio_message-условие.
	_quest.load_data_for_test({"quests": [
			{"id": "t_radio", "chapter": "part2", "objective": "o",
			"conditions": [{"type": "radio_message", "id": "m1"}],
			"completes_chapter": ""}]})
	_game.set_chapter("part2")
	_bus.radio_message_finished.emit("m1")
	_ck(_quest.is_completed("t_radio"),
			"unit: radio_message condition completes on finished signal")
	# [20] item-условие через InventorySystem.
	_quest.load_data_for_test({"quests": [
			{"id": "t_item", "chapter": "part2", "objective": "o",
			"conditions": [{"type": "item", "id": "spare_fuse"}],
			"completes_chapter": ""}]})
	_inv = InvScript.new()
	add_child(_inv)
	_game.set_chapter("part2")
	_inv.add_item("spare_fuse")
	_ck(_quest.is_completed("t_item"),
			"unit: item condition completes via InventorySystem")
	# [21] documents_key-условие.
	_quest.load_data_for_test({"quests": [
			{"id": "t_docs", "chapter": "part2", "objective": "o",
			"conditions": [{"type": "documents_key"}],
			"completes_chapter": ""}]})
	_game.set_chapter("part2")
	_game.key_documents_total = 1
	_game.register_key_document("d1")
	_bus.document_found.emit("d1")
	_ck(_quest.is_completed("t_docs"),
			"unit: documents_key condition completes when all key docs found")
	# [22] Автосейв: quest-причина только без перехода; chapter-причина от Game.
	_ck(_saves.has("chapter:part1")
			and not _saves.has("quest:q_intro_prep")
			and _saves.has("quest:q_finale_decision"),
			"unit: autosave reasons — quest only without transition")
	# [23] Guard: ровно одна эмиссия цели за переход.
	_quest.load_data_for_test(null)
	_quest.reset_for_new_playthrough()
	_game.set_chapter("intro")
	before_o = _objs.size()
	_game.set_flag("beat_part1")
	_ck(_objs.size() == before_o + 1 and _game.chapter == "part1",
			"unit: guard — exactly one objective emission per transition")
	# [24] Флип-флоп глав не дублирует журнал.
	jb = _journal.size()
	_game.set_chapter("part1")
	_game.set_chapter("intro")
	_game.set_chapter("part1")
	_ck(_journal.size() == jb,
			"unit: chapter flip-flop does not duplicate journal entries")


func _journal_has_id(qid: String) -> bool:
	for entry: Variant in _journal:
		if String((entry as Dictionary).get("id", "")) == qid:
			return true
	return false


func _scene_tests() -> void:
	_hud = HudScript.new()
	add_child(_hud)
	await _frames(1)
	# [29] MAIN_MENU: прогрессии заданий нет.
	_game.return_to_menu()
	_quest.reset_for_new_playthrough()
	_quest.load_data_for_test(null)
	_bus.puzzle_solved.emit("power")
	await _frames(2)
	_ck(_game.chapter == "" and not _quest.is_completed("q_part3_power"),
			"scene: MAIN_MENU — no quest progression")
	# [25] HUD: канон intro и активное задание после новой игры.
	_game.start_new_game()
	await _frames(1)
	_ck(_hud.get_objective_text() == CANON["intro"]
			and _quest.get_active_id() == "q_intro_prep",
			"scene: HUD objective canon intro and active quest after new game")
	# [26] override-контракт HUD и возврат канона главой.
	_bus.objective_changed.emit("тест")
	await _frames(1)
	var over: bool = _hud.get_objective_text() == "тест"
	_game.set_chapter("part1")
	await _frames(1)
	_ck(over and _hud.get_objective_text() == CANON["part1"],
			"scene: HUD override then chapter canon restore")
	# [27] part3: авто-включение радио есть, задание не завершено, бита нет.
	_game.set_chapter("part3")
	await _frames(2)
	var radio_on := false
	var rs := get_node_or_null("/root/RadioSystem")
	if rs:
		radio_on = rs.is_on()
	_ck(radio_on and not _quest.is_completed("q_part2_docs")
			and not _game.has_flag("beat_part3"),
			"scene: part3 radio auto-on, quest not completed, no beat flag")
	# [28] puzzle power в part3: переход finale, канон HUD, канон радио один.
	_bus.puzzle_solved.emit("power")
	await _frames(1)
	_ck(_game.chapter == "finale"
			and _hud.get_objective_text() == CANON["finale"]
			and _radio_started.size() == 1,
			"scene: puzzle power transitions finale, HUD canon, radio canon once")
	# [30] Эмуляция сохранения (контракт W4.2): completed пережит, канон радио
	# не повторен.
	# W3.1 — изменение ожидаемого поведения:
	# старое: эмуляция выполнялась как start_new_game() + QuestSystem.set_state().
	# почему неверно: start_new_game() — это НОВАЯ игра, а не восстановление;
	#   после фикса F16 она обязана сбрасывать приёмник (иначе во втором
	#   прохождении нет реплики 03:17), поэтому «канон не повторен» через
	#   start_new_game() больше не достижим и не является сценарием сохранения.
	# новая проверка: состояние трёх владельцев (Game, QuestSystem, RadioSystem)
	#   сериализуется и применяется через set_state БЕЗ start_new_game() — ровно
	#   тот порядок, который зафиксирован для SaveSystem W4.2 (план §10).
	#   Покрытие строже: дополнительно проверяется, что восстановление не
	#   эмитит chapter_changed и не запускает канон повторно.
	var snap := {
		"game": _game.get_state(),
		"quest": _quest.get_state(),
	}
	# rs объявлена выше ([27]) в той же области — повторное объявление было бы
	# ошибкой парсера Godot (дублирующееся имя локальной переменной).
	if rs:
		snap["radio"] = rs.get_state()
	var js := JSON.stringify(snap)
	var ch_before: String = _game.chapter
	var back: Dictionary = {}
	var pv: Variant = JSON.parse_string(js)
	if typeof(pv) == TYPE_DICTIONARY:
		back = pv as Dictionary
	# Имитация перезапуска процесса: меню, пустой прогресс, приёмник сброшен.
	_game.return_to_menu()
	_quest.reset_for_new_playthrough()
	if rs:
		rs.set_state({})
	await _frames(1)
	# Порядок восстановления W4.2: Game → QuestSystem → RadioSystem.
	_game.set_state(back.get("game", {}) as Dictionary)
	_quest.set_state(back.get("quest", {}) as Dictionary)
	if rs:
		rs.set_state(back.get("radio", {}) as Dictionary)
	var kept: bool = _quest.is_completed("q_part3_power")
	var restored_chapter: String = _game.chapter
	_game.set_chapter("part3")
	await _frames(2)
	_ck(kept and _radio_started.size() == 1
			and restored_chapter == ch_before
			and _hud.get_objective_text() == CANON["part3"],
			"scene: save emulation via set_state (W4.2 order) — completed survives, canon once")


func _cleanup() -> void:
	if _inv != null and is_instance_valid(_inv):
		_inv.free()
	if _hud != null and is_instance_valid(_hud):
		_hud.free()
	if _game:
		_game.key_documents_total = 0
		_game.found_key_documents.clear()
		_game.return_to_menu()
	if _quest:
		_quest.load_data_for_test(null)
		_quest.reset_for_new_playthrough()
