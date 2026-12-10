extends Node
## Game — машина состояний сюжета SHIFT 03:17.
## Управляет главами (время суток), сюжетными флагами и логикой концовок.
## Канон: docs/GDD_ANALYSIS.md §2. Переходы — по флагам/заданиям, не по реальному таймеру.

enum State { MAIN_MENU, PLAYING, DECISION, ENDING }

# Главы ночной смены (GDD §2.3). Значение — отображаемое время.
const CHAPTER_CLOCK := {
	"intro": "23:00",
	"part1": "00:30",
	"part2": "02:00",
	"part3": "03:17",
	"finale": "04:00",
}
const CHAPTER_ORDER := ["intro", "part1", "part2", "part3", "finale"]

# Концовки (GDD §8).
const ENDING_LEAVE := "leave"     # «Уход»
const ENDING_ANSWER := "answer"   # «Ответ»
const ENDING_SECRET := "0317"     # «03:17» (секретная)
const VALID_ENDINGS := [ENDING_LEAVE, ENDING_ANSWER, ENDING_SECRET]

# Решения игрока в финале.
const DECISION_LEAVE := "leave"     # отключить передатчик и уйти
const DECISION_ANSWER := "answer"   # ответить на сигнал
const DECISION_STAY := "stay"       # остаться / восстановить полную историю (секретный путь)

var state: State = State.MAIN_MENU
var chapter: String = ""
var story_flags: Dictionary = {}
var found_key_documents: Dictionary = {}   # doc_id -> true
var key_documents_total: int = 0
var endings_seen: Dictionary = {}          # ending_id -> true
var last_ending: String = ""

func _ready() -> void:
	# W2.7: NarrativeDB (autoload до Game) задаёт число ключевых документов из
	# данных — без него условие `documents_key` и концовка «03:17» недостижимы
	# (риск RK-15). Без NarrativeDB (unit-тесты) total остаётся 0, как до W2.7.
	var db := get_node_or_null("/root/NarrativeDB")
	if db != null and db.has_method("get_key_documents_total"):
		key_documents_total = int(db.call("get_key_documents_total"))

# --- Доступ к шине (безопасно для unit-тестов без автоloadов) ---
func _bus() -> Node:
	return get_node_or_null("/root/EventBus")

# --- Чистые функции (тестируются headless) ---
static func clock_for_chapter(chapter_id: String) -> String:
	return CHAPTER_CLOCK.get(chapter_id, "")

## Определяет концовку по решению и полноте собранных документов.
## Секретная «03:17» доступна только при всех ключевых документах (GDD §8.3).
static func determine_ending(decision: String, all_key_documents: bool) -> String:
	match decision:
		DECISION_LEAVE:
			return ENDING_LEAVE
		DECISION_ANSWER:
			return ENDING_ANSWER
		DECISION_STAY:
			return ENDING_SECRET if all_key_documents else ""
		_:
			return ""

func all_key_documents_found() -> bool:
	return key_documents_total > 0 and found_key_documents.size() >= key_documents_total

# --- Управление состоянием ---
func start_new_game() -> void:
	state = State.PLAYING
	story_flags.clear()
	found_key_documents.clear()
	last_ending = ""
	set_chapter("intro")

func set_chapter(chapter_id: String) -> void:
	if not CHAPTER_CLOCK.has(chapter_id):
		push_warning("Game: неизвестная глава '%s'" % chapter_id)
		return
	chapter = chapter_id
	state = State.PLAYING
	var bus := _bus()
	if bus:
		bus.chapter_changed.emit(chapter_id, clock_for_chapter(chapter_id))
		bus.request_autosave.emit("chapter:%s" % chapter_id)

func advance_chapter() -> void:
	var idx := CHAPTER_ORDER.find(chapter)
	if idx >= 0 and idx < CHAPTER_ORDER.size() - 1:
		set_chapter(CHAPTER_ORDER[idx + 1])

func set_flag(flag: String, value: bool = true) -> void:
	story_flags[flag] = value
	var bus := _bus()
	if bus:
		bus.story_flag_set.emit(flag, value)

func has_flag(flag: String) -> bool:
	return story_flags.get(flag, false)

func register_key_document(doc_id: String) -> void:
	found_key_documents[doc_id] = true

func enter_decision() -> void:
	state = State.DECISION

## Применяет финальное решение. Возвращает id концовки или "" если путь недоступен.
func resolve_decision(decision: String) -> String:
	var ending := determine_ending(decision, all_key_documents_found())
	if ending == "":
		return ""
	last_ending = ending
	endings_seen[ending] = true
	state = State.ENDING
	var bus := _bus()
	if bus:
		bus.ending_reached.emit(ending)
		bus.request_autosave.emit("ending:%s" % ending)
	return ending

func return_to_menu() -> void:
	state = State.MAIN_MENU
	chapter = ""

# --- Сериализация для SaveSystem (W4.2) ---
func get_state() -> Dictionary:
	return {
		"state": int(state),
		"chapter": chapter,
		"story_flags": story_flags.duplicate(true),
		"found_key_documents": found_key_documents.duplicate(true),
		"key_documents_total": key_documents_total,
		"endings_seen": endings_seen.duplicate(true),
		"last_ending": last_ending,
	}

func set_state(data: Dictionary) -> void:
	state = int(data.get("state", State.MAIN_MENU)) as State
	chapter = data.get("chapter", "")
	story_flags = data.get("story_flags", {})
	found_key_documents = data.get("found_key_documents", {})
	key_documents_total = int(data.get("key_documents_total", 0))
	endings_seen = data.get("endings_seen", {})
	last_ending = data.get("last_ending", "")
