class_name EventSystem
extends Node
## EventSystem — сцен-локальная система сюжетных вех (W3.1, GDD §2.3).
##
## Назначение: превратить реальные действия игрока в beat-флаги, которые
## QuestSystem (W2.3) уже умеет превращать в переходы глав. До W3.1 флаги
## beat_part1/2/3 в живой игре не выставлял никто, поэтому part1…finale были
## недостижимы (дефект F1).
##
## Границы (docs/W3-1-PLAN.md §3):
## - НЕ autoload: порядок autoload в project.godot не меняется. Узел создаёт
##   main.gd после игровых систем и до UI.
## - НЕ вызывает Game.set_chapter()/advance_chapter(): единственный путь
##   продвижения сюжета — Game.set_flag(beat_id) → QuestSystem → Game.
## - НЕ второй QuestSystem: условия только facts (AND постоянных фактов) и
##   confirm.any_of (OR реальных действий в активной главе бита). Нет журнала,
##   очередей, get_state/set_state, собственного сериализуемого хранилища и
##   _fired (однократность даёт Game.has_flag(beat_id)).
## - Данные: res://data/story.json, строгая валидация БЕЗ production-fallback:
##   ошибка → push_error + _data_error + _beats = [] (сюжет не продвигается).
## - Критическая последовательность 03:17 (§6): блекаут ставится только после
##   ЕСТЕСТВЕННОГО завершения канонической реплики RadioSystem.

const GameScript := preload("res://autoload/game.gd")
const RadioScript := preload("res://autoload/radio_system.gd")
const PuzzleScript := preload("res://puzzles/puzzle_power.gd")

const DATA_PATH := "res://data/story.json"
const DOCUMENTS_PATH := "res://data/documents.json"
const QUESTS_PATH := "res://data/quests.json"
const RADIO_PATH := "res://data/radio.json"
const SCHEMA_VERSION := 1
const REQUIRED_BEATS := ["beat_part1", "beat_part2", "beat_part3"]
const CONDITION_TYPES := ["flag", "interact", "radio_tuned"]
const EXAMINE_PREFIX := "examined:"
const CRITICAL_CHAPTER := "part3"
## Предел проходов оценки (§9): три бита плюс запас. Каскад переходов исключён
## структурно — подтверждение засчитывается только в главе своего бита.
const MAX_PASS_DEPTH := 4

var _data_path: String = DATA_PATH
var _beats: Array = []
var _sequence: Dictionary = {}
var _schema_version: int = 0
var _data_error: bool = false
var _data_errors: Array[String] = []
## Обязательные биты, которых нет в проверяемых данных. Ведётся отдельно от
## `_beats`: при любой ошибке данных реестр битов очищается целиком (политика
## «без fallback»), и тогда «чего именно не хватает» было бы не отличить от
## «не загружено ничего». Зонд (§12.3) и EV-D5/EV-D7 требуют точного id.
var _missing_required: Array[String] = []
## "file" — production-загрузка; "test" — подмена тестом; "none" — файл не прочитан.
var _source: String = "none"
## Подтверждения текущей главы: beat_id -> true. Рабочий кэш (§3.3), не
## состояние прохождения: новая игра и смена главы его очищают.
var _confirm_seen: Dictionary = {}
var _processing: bool = false
var _resync_pending: bool = false
var _pass_depth: int = 0


func _ready() -> void:
	_load_data()
	var bus := _bus()
	if bus:
		bus.chapter_changed.connect(_on_chapter)
		bus.interaction_performed.connect(_on_interaction)
		bus.radio_frequency_changed.connect(_on_frequency)
		bus.radio_message_started.connect(_on_radio_started)
		bus.radio_message_finished.connect(_on_radio_finished)
	_sync_initial()


# --- Read-only API (§3.4) ---

func get_beat_ids() -> Array:
	var out: Array = []
	for entry: Variant in _beats:
		out.append(String((entry as Dictionary).get("id", "")))
	return out


## Бит состоялся. Источник истины — Game.story_flags, не собственный реестр.
func is_fired(beat_id: String) -> bool:
	var game := _game()
	return game != null and game.has_flag(String(beat_id))


## Контракт для SaveSystem W4.2 (§10): восстановление состояния не эмитит
## chapter_changed, поэтому владелец сейва после Game/QuestSystem/RadioSystem/
## PuzzlePower set_state() вызывает этот метод. Beat-флаги не выставляются:
## подтверждением является только реальное действие игрока.
func resync_after_restore() -> void:
	_confirm_seen.clear()
	_sync_initial()


# --- Данные (§4, §4.1, §4.2) ---

func _load_data() -> void:
	_reset_data()
	if not FileAccess.file_exists(_data_path):
		_fail("файл данных не найден: '%s'" % _data_path)
		return
	var f := FileAccess.open(_data_path, FileAccess.READ)
	if f == null:
		_fail("файл данных не открывается: '%s'" % _data_path)
		return
	var text := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		_fail("данные '%s' не являются словарём JSON" % _data_path)
		return
	_source = "file"
	_validate(parsed as Dictionary)


func _reset_data() -> void:
	_beats = []
	_sequence = {}
	_schema_version = 0
	_data_error = false
	_data_errors.clear()
	_source = "none"
	_missing_required.clear()
	for required: String in REQUIRED_BEATS:
		_missing_required.append(required)


## Test-only (§13 EV-D*): подмена источника данных без изменения production.
## null — перечитать файл; String — разобрать как содержимое файла JSON;
## Dictionary — валидировать как разобранные данные.
func load_data_for_test(data: Variant) -> void:
	_confirm_seen.clear()
	if data == null:
		_load_data()
	elif typeof(data) == TYPE_STRING:
		_reset_data()
		_source = "test"
		var parsed: Variant = JSON.parse_string(data as String)
		if typeof(parsed) != TYPE_DICTIONARY:
			_fail("тестовые данные не являются словарём JSON")
		else:
			_validate(parsed as Dictionary)
	elif typeof(data) == TYPE_DICTIONARY:
		_reset_data()
		_source = "test"
		_validate(data as Dictionary)
	else:
		_reset_data()
		_source = "test"
		_fail("тестовые данные недопустимого типа %d" % typeof(data))
	if _data_error:
		_beats = []
		_sequence = {}
	_sync_initial()


## Test-only (§13 EV-D2): проверка ветвей «файл отсутствует» и «файл не
## открывается», которые load_data_for_test обходит (он не читает файл).
## Пустая строка возвращает production-путь.
func set_data_path_for_test(path: String) -> void:
	_confirm_seen.clear()
	_data_path = DATA_PATH if String(path) == "" else String(path)
	_load_data()
	_sync_initial()


func _fail(reason: String) -> void:
	_data_error = true
	_data_errors.append(reason)
	push_error("EventSystem: %s" % reason)


func _validate(data: Dictionary) -> void:
	var sv: Variant = data.get("schema_version", null)
	if typeof(sv) != TYPE_INT and typeof(sv) != TYPE_FLOAT:
		_fail("schema_version отсутствует или не число")
	else:
		_schema_version = int(sv)
		if _schema_version != SCHEMA_VERSION:
			_fail("schema_version %d не поддерживается (ожидается %d)"
					% [_schema_version, SCHEMA_VERSION])
	var bv: Variant = data.get("beats", null)
	if typeof(bv) != TYPE_ARRAY:
		_fail("beats отсутствует или не массив")
		return
	var docs := _document_ids()
	var seen: Dictionary = {}
	var parsed: Array = []
	for entry: Variant in (bv as Array):
		if typeof(entry) != TYPE_DICTIONARY:
			_fail("beat не является словарём")
			continue
		var beat := _validate_beat(entry as Dictionary, docs)
		if beat.is_empty():
			continue
		var bid := String(beat.get("id", ""))
		if seen.has(bid):
			_fail("дублирующийся beat id '%s'" % bid)
			continue
		seen[bid] = true
		parsed.append(beat)
	_check_required(seen)
	_validate_sequence(data)
	_validate_quests(parsed)
	if not _data_error:
		_beats = parsed


func _check_required(seen: Dictionary) -> void:
	_missing_required.clear()
	for required: String in REQUIRED_BEATS:
		if not seen.has(required):
			_missing_required.append(required)
			_fail("обязательный beat '%s' отсутствует" % required)
	for got: Variant in seen.keys():
		if not REQUIRED_BEATS.has(String(got)):
			_fail("неизвестный beat id '%s'" % String(got))


func _validate_beat(d: Dictionary, docs: Dictionary) -> Dictionary:
	var before := _data_errors.size()
	var bid := str(d.get("id", ""))
	if bid == "":
		_fail("beat без id")
		return {}
	var order: Array = GameScript.CHAPTER_ORDER
	if not order.has(str(d.get("chapter", ""))):
		_fail("beat '%s': неизвестная глава '%s'" % [bid, str(d.get("chapter", ""))])
		return {}
	if str(d.get("canon", "")) == "":
		_fail("beat '%s': пустое поле canon" % bid)
		return {}
	var facts := _validate_facts(d, bid, docs)
	var confirm := _validate_confirm(d, bid, docs)
	if _data_errors.size() != before:
		return {}
	return {
		"id": bid,
		"chapter": str(d.get("chapter", "")),
		"canon": str(d.get("canon", "")),
		"facts": facts,
		"confirm": confirm,
	}


func _validate_facts(d: Dictionary, bid: String, docs: Dictionary) -> Array:
	var fv: Variant = d.get("facts", null)
	if typeof(fv) != TYPE_ARRAY:
		_fail("beat '%s': facts отсутствует или не массив" % bid)
		return []
	var facts: Array = []
	for entry: Variant in (fv as Array):
		var fact := str(entry)
		if not fact.begins_with(EXAMINE_PREFIX):
			_fail("beat '%s': факт '%s' вне набора examined:*" % [bid, fact])
			return []
		if not docs.has(fact.trim_prefix(EXAMINE_PREFIX)):
			_fail("beat '%s': факт '%s' ссылается на отсутствующий документ"
					% [bid, fact])
			return []
		if facts.has(fact):
			_fail("beat '%s': дублирующийся факт '%s'" % [bid, fact])
			return []
		facts.append(fact)
	return facts


func _validate_confirm(d: Dictionary, bid: String, docs: Dictionary) -> Array:
	var cv: Variant = d.get("confirm", null)
	if typeof(cv) != TYPE_DICTIONARY:
		_fail("beat '%s': confirm отсутствует или не словарь" % bid)
		return []
	var av: Variant = (cv as Dictionary).get("any_of", null)
	if typeof(av) != TYPE_ARRAY:
		_fail("beat '%s': confirm.any_of отсутствует или не массив" % bid)
		return []
	var before := _data_errors.size()
	var out: Array = []
	for entry: Variant in (av as Array):
		out.append(_validate_condition(entry, bid, docs))
	if _data_errors.size() != before:
		return []
	if out.is_empty():
		_fail("beat '%s': confirm.any_of пуст" % bid)
		return []
	return out


func _validate_condition(entry: Variant, bid: String, docs: Dictionary) -> Dictionary:
	if typeof(entry) != TYPE_DICTIONARY:
		_fail("beat '%s': условие confirm не является словарём" % bid)
		return {}
	var c: Dictionary = entry as Dictionary
	var ctype := str(c.get("type", ""))
	if not CONDITION_TYPES.has(ctype):
		_fail("beat '%s': неизвестный тип условия '%s'" % [bid, ctype])
		return {}
	match ctype:
		"flag":
			return _validate_flag_condition(c, bid, docs)
		"interact":
			return _validate_interact_condition(c, bid)
		_:
			return {"type": ctype}


## flag-условие допустимо только как examined:<doc_id> известного документа.
func _validate_flag_condition(c: Dictionary, bid: String,
		docs: Dictionary) -> Dictionary:
	var fid := str(c.get("id", ""))
	if not fid.begins_with(EXAMINE_PREFIX) \
			or not docs.has(fid.trim_prefix(EXAMINE_PREFIX)):
		_fail("beat '%s': flag-условие '%s' вне набора examined:*" % [bid, fid])
		return {}
	return {"type": "flag", "id": fid}


## interact-условие обязано нести target_id объекта сцены.
func _validate_interact_condition(c: Dictionary, bid: String) -> Dictionary:
	var tid := str(c.get("target_id", ""))
	if tid == "":
		_fail("beat '%s': interact-условие без target_id" % bid)
		return {}
	return {"type": "interact", "target_id": tid}


func _validate_sequence(data: Dictionary) -> void:
	var sv: Variant = data.get("part3_sequence", null)
	if typeof(sv) != TYPE_DICTIONARY:
		_fail("part3_sequence отсутствует или не словарь")
		return
	var seq: Dictionary = sv as Dictionary
	var msg_id := str(seq.get("radio_message_id", ""))
	var flag := str(seq.get("blackout_flag", ""))
	if msg_id == "":
		_fail("part3_sequence.radio_message_id пуст")
	elif not _radio_message_ids().has(msg_id):
		_fail("part3_sequence.radio_message_id '%s' отсутствует в data/radio.json"
				% msg_id)
	if flag == "":
		_fail("part3_sequence.blackout_flag пуст")
	elif flag != PuzzleScript.BLACKOUT_FLAG:
		_fail("blackout_flag '%s' не совпадает с PuzzlePower.BLACKOUT_FLAG '%s'"
				% [flag, PuzzleScript.BLACKOUT_FLAG])
	if msg_id != "" and flag != "":
		_sequence = {"radio_message_id": msg_id, "blackout_flag": flag}


## Совместимость с data/quests.json (§4.1 п.14): для каждого бита есть задание
## его главы с условием flag=beat_id и completes_chapter = следующая глава.
func _validate_quests(beats: Array) -> void:
	if beats.is_empty():
		return
	var quests := _file_quests()
	if quests.is_empty() and _data_error:
		return
	var order: Array = GameScript.CHAPTER_ORDER
	for entry: Variant in beats:
		var beat: Dictionary = entry as Dictionary
		var bid := String(beat.get("id", ""))
		var chapter := String(beat.get("chapter", ""))
		if not _quest_matches(quests, chapter, _next_chapter(order, chapter), bid):
			_fail("beat '%s' не согласован с quests.json (глава '%s')" % [bid, chapter])


func _quest_matches(quests: Array, chapter: String, next: String, bid: String) -> bool:
	for qentry: Variant in quests:
		if typeof(qentry) != TYPE_DICTIONARY:
			continue
		var q: Dictionary = qentry as Dictionary
		if String(q.get("chapter", "")) != chapter:
			continue
		if String(q.get("completes_chapter", "")) != next:
			continue
		if _quest_needs_flag(q, bid):
			return true
	return false


func _quest_needs_flag(q: Dictionary, bid: String) -> bool:
	var cv: Variant = q.get("conditions", [])
	if typeof(cv) != TYPE_ARRAY:
		return false
	for entry: Variant in (cv as Array):
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var c: Dictionary = entry as Dictionary
		if String(c.get("type", "")) == "flag" and String(c.get("id", "")) == bid:
			return true
	return false


static func _next_chapter(order: Array, chapter: String) -> String:
	var idx := order.find(chapter)
	if idx < 0 or idx >= order.size() - 1:
		return ""
	return String(order[idx + 1])


# --- Чтение связанных данных (§4.1 пп.8, 12, 14) ---

func _read_json_array(path: String, key: String) -> Array:
	if not FileAccess.file_exists(path):
		_fail("файл данных не найден: '%s'" % path)
		return []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		_fail("'%s' не является словарём JSON" % path)
		return []
	var lv: Variant = (parsed as Dictionary).get(key, [])
	if typeof(lv) != TYPE_ARRAY:
		_fail("'%s': поле '%s' не массив" % [path, key])
		return []
	return lv as Array


func _file_quests() -> Array:
	return _read_json_array(QUESTS_PATH, "quests")


func _document_ids() -> Dictionary:
	var out := {}
	for entry: Variant in _read_json_array(DOCUMENTS_PATH, "documents"):
		if typeof(entry) == TYPE_DICTIONARY:
			var doc_id := str((entry as Dictionary).get("id", ""))
			if doc_id != "":
				out[doc_id] = true
	return out


func _radio_message_ids() -> Dictionary:
	var out := {}
	for entry: Variant in _read_json_array(RADIO_PATH, "messages"):
		if typeof(entry) == TYPE_DICTIONARY:
			var msg_id := str((entry as Dictionary).get("id", ""))
			if msg_id != "":
				out[msg_id] = true
	return out


# --- Подписки (ровно 5, §3.4) ---

func _on_chapter(_chapter_id: String, _clock: String) -> void:
	## Смена главы не является подтверждением бита: кэш текущей главы чистится
	## (§8: действие подтверждает только свою фазу и не переносится).
	_confirm_seen.clear()
	_sync_initial()


func _on_interaction(target_id: String, _action: String) -> void:
	_mark_confirmation("interact", String(target_id))


func _on_frequency(_freq: float) -> void:
	## Реальное действие игрока: единственный эмиттер radio_frequency_changed —
	## RadioSystem.tune_next(); программный set_state() сигнал не эмитит, поэтому
	## загрузка сохранения и стартовая частота подтверждением не являются (§5).
	_mark_confirmation("radio_tuned", "")


func _on_radio_started(message_id: String, _speaker: String, _text: String,
		_audio: String) -> void:
	## Страховка окна старта: если каноническая реплика началась до того, как
	## EventSystem успел поставить защиту (пересоздание сцены, восстановление),
	## защита ставится по факту старта. Блекаут здесь НЕ выставляется (§6).
	if String(message_id) != String(_sequence.get("radio_message_id", "")):
		return
	var game := _game()
	if game == null or String(game.chapter) != CRITICAL_CHAPTER:
		return
	if game.has_flag(String(_sequence.get("blackout_flag", ""))):
		return
	var radio := _radio()
	if radio != null:
		radio.guard_message(String(message_id))


func _on_radio_finished(message_id: String) -> void:
	## Единственный вход критической последовательности (§6): блекаут ставится
	## только по ЕСТЕСТВЕННОМУ завершению канонической реплики. Причина читается
	## через read-only RadioSystem.get_finish_reason() — сигнал синхронен.
	var radio := _radio()
	if radio == null or _data_error:
		return
	if String(message_id) != String(_sequence.get("radio_message_id", "")):
		return
	if String(radio.get_finish_reason()) != RadioScript.FINISH_NATURAL:
		return
	_apply_blackout()


# --- Оценка (§9) ---

## Подтверждение засчитывается только в активной главе бита и только в игровом
## режиме (§7, §8): вне PLAYING (меню, решение, концовка) действия не считаются.
func _mark_confirmation(kind: String, target_id: String) -> void:
	var game := _game()
	if game == null or _data_error:
		return
	if int(game.state) != int(GameScript.State.PLAYING):
		return
	var chapter := String(game.chapter)
	for entry: Variant in _beats:
		var beat: Dictionary = entry as Dictionary
		if String(beat.get("chapter", "")) != chapter:
			continue
		var bid := String(beat.get("id", ""))
		if game.has_flag(bid) or _confirm_seen.has(bid):
			continue
		if _confirm_matched(beat, kind, target_id, game):
			_confirm_seen[bid] = true
	_evaluate()


func _confirm_matched(beat: Dictionary, kind: String, target_id: String,
		game: Node) -> bool:
	for entry: Variant in (beat.get("confirm", []) as Array):
		if _condition_matches(entry as Dictionary, kind, target_id, game):
			return true
	return false


func _condition_matches(c: Dictionary, kind: String, target_id: String,
		game: Node) -> bool:
	match String(c.get("type", "")):
		"interact":
			return kind == "interact" \
					and String(c.get("target_id", "")) == target_id
		"radio_tuned":
			return kind == "radio_tuned"
		"flag":
			## examined:<doc_id> ставится Examinable до эмиссии
			## interaction_performed, поэтому условие фиксируется тем же
			## действием осмотра объекта-владельца документа.
			if kind != "interact":
				return false
			var fid := String(c.get("id", ""))
			if not game.has_flag(fid):
				return false
			var owner_id := _examine_target(fid.trim_prefix(EXAMINE_PREFIX))
			return owner_id != "" and owner_id == target_id
	return false


## interactable_id объекта, несущего document_id (проверка ссылок на сцену —
## в scene-тесте EV-I22; при загрузке данных сцена ещё не существует).
func _examine_target(doc_id: String) -> String:
	for node: Node in get_tree().get_nodes_in_group("interactables"):
		if String(node.get("document_id")) == String(doc_id):
			return String(node.get("interactable_id"))
	return ""


func _evaluate() -> void:
	if _data_error:
		return
	if _processing:
		_resync_pending = true
		return
	_pass_depth += 1
	if _pass_depth > MAX_PASS_DEPTH:
		_pass_depth -= 1
		push_error("EventSystem: предел проходов оценки превышен (%d)"
				% MAX_PASS_DEPTH)
		return
	_processing = true
	_fire_one_beat()
	_processing = false
	_pass_depth -= 1
	if _resync_pending:
		_resync_pending = false
		_evaluate()


## Не более одного бита за проход: следующий бит возможен только в новой главе,
## а подтверждений для неё ещё нет (§9).
func _fire_one_beat() -> void:
	var game := _game()
	if game == null:
		return
	if int(game.state) != int(GameScript.State.PLAYING):
		return
	var beat := _active_beat(String(game.chapter))
	if beat.is_empty():
		return
	var bid := String(beat.get("id", ""))
	if not _confirm_seen.has(bid):
		return
	for entry: Variant in (beat.get("facts", []) as Array):
		if not game.has_flag(String(entry)):
			return
	game.set_flag(bid, true)


func _active_beat(chapter: String) -> Dictionary:
	for entry: Variant in _beats:
		var beat: Dictionary = entry as Dictionary
		if String(beat.get("chapter", "")) != chapter:
			continue
		if is_fired(String(beat.get("id", ""))):
			continue
		return beat
	return {}


# --- Начальная синхронизация (§9) и последовательность 03:17 (§6, §10) ---

## EventSystem создаётся после Game.start_new_game(), поэтому chapter_changed
## ("intro") он не получает: состояние приводится к фактическому один раз
## (паттерн door.gd:217-221, hud.gd:65-76). Beat-флаги не выставляются.
func _sync_initial() -> void:
	if _data_error:
		return
	var game := _game()
	if game == null:
		return
	if String(game.chapter) == "intro" \
			and (game.story_flags as Dictionary).is_empty():
		## Новая игра: подтверждения предыдущего прохождения не переносятся.
		_confirm_seen.clear()
	_sync_critical_sequence(String(game.chapter))


func _sync_critical_sequence(chapter: String) -> void:
	if chapter != CRITICAL_CHAPTER or _data_error:
		return
	var game := _game()
	var radio := _radio()
	if game == null or radio == null:
		return
	var msg_id := String(_sequence.get("radio_message_id", ""))
	var flag := String(_sequence.get("blackout_flag", ""))
	if msg_id == "" or flag == "":
		return
	if game.has_flag(flag):
		## Блекаут уже произошёл: реплика и защита не нужны, повтор исключён.
		return
	if radio.is_played(msg_id):
		## §10: played без blackout_part3 — незавершённая ключевая сцена.
		## Сообщение выводится из played и получает защиту → доигрывается.
		radio.rearm_message(msg_id)
		return
	radio.guard_message(msg_id)


## Естественное завершение канонической реплики → однократный блекаут.
## Флаг ставится через Game.set_flag, поэтому QuestSystem и PuzzlePower видят
## его как обычный story_flag (дублирующего хранилища состояния нет).
func _apply_blackout() -> void:
	var game := _game()
	if game == null or _data_error:
		return
	if int(game.state) != int(GameScript.State.PLAYING):
		return
	if String(game.chapter) != CRITICAL_CHAPTER:
		return
	var flag := String(_sequence.get("blackout_flag", ""))
	if flag == "" or game.has_flag(flag):
		return
	game.set_flag(flag, true)
	var radio := _radio()
	if radio != null:
		## Защита снимается явно: после блекаута приёмник снова управляем
		## (требование «без вечной блокировки», §6/§9 задания).
		radio.guard_message("")


# --- Story Probe (§12.3): экспортная проверка данных в собранном PCK ---

## Возвращает словарь для `--story-probe`. В обычном игровом режиме не
## вызывается. Поля повторяют требования CI: источник данных (file/fallback),
## схема, биты, ошибки, последовательность 03:17, наличие связанных файлов и
## обязательной передачи в самом RadioSystem (не только в файле).
func get_probe_report() -> Dictionary:
	var ids := get_beat_ids()
	var missing: Array = _missing_required.duplicate()
	var radio_id := String(_sequence.get("radio_message_id", ""))
	var blackout_flag := String(_sequence.get("blackout_flag", ""))
	var quests := _probe_quests()
	var radio := _radio()
	var radio_loaded := false
	if radio != null and radio.has_method("has_message"):
		radio_loaded = bool(radio.call("has_message", radio_id))
	var quests_node := _quest_system()
	var quest_count := -1
	if quests_node != null and quests_node.has_method("get_quest_count"):
		quest_count = int(quests_node.call("get_quest_count"))
	var story_found := FileAccess.file_exists(_data_path)
	var report := {
		"story_json": _data_path,
		"story_json_found": story_found,
		"schema": _schema_version,
		"beats": _beats.size(),
		"beat_ids": ids,
		"beats_valid": not _data_error and _beats.size() == REQUIRED_BEATS.size() \
				and missing.is_empty(),
		"missing_required": missing,
		"fallback_used": _source != "file",
		"data_error": _data_error,
		"errors": _data_errors.duplicate(),
		"sequence": {"radio_id": radio_id, "blackout_flag": blackout_flag},
		"quests_json": quests,
		"radio_json": _probe_radio(radio_id, radio_loaded),
	}
	report["ok"] = bool(report["beats_valid"]) and story_found \
			and not _data_error and _source == "file" \
			and blackout_flag == PuzzleScript.BLACKOUT_FLAG \
			and bool(quests["found"]) and bool(quests["beats_compatible"]) \
			and int(quests["quest_system_count"]) == int(quests["file_quest_count"]) \
			and bool(report["radio_json"]["found"]) \
			and bool(report["radio_json"]["required_message_loaded"])
	return report


func _probe_quests() -> Dictionary:
	var found := FileAccess.file_exists(QUESTS_PATH)
	var quests: Array = []
	if found:
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(QUESTS_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			var qv: Variant = (parsed as Dictionary).get("quests", [])
			if typeof(qv) == TYPE_ARRAY:
				quests = qv as Array
	var quests_node := _quest_system()
	var system_count := -1
	if quests_node != null and quests_node.has_method("get_quest_count"):
		system_count = int(quests_node.call("get_quest_count"))
	return {
		"path": QUESTS_PATH,
		"found": found,
		"source": "file" if found else "unavailable",
		"file_quest_count": quests.size(),
		"quest_system_count": system_count,
		"beats_compatible": _probe_compatible(quests),
	}


func _probe_radio(radio_id: String, radio_loaded: bool) -> Dictionary:
	var found := FileAccess.file_exists(RADIO_PATH)
	return {
		"path": RADIO_PATH,
		"found": found,
		"source": "file" if found else "unavailable",
		"required_message_id": radio_id,
		"required_message_in_file": _radio_message_ids().has(radio_id),
		"required_message_loaded": radio_loaded,
	}


## Та же проверка, что и _validate_quests, но без side-эффектов (_fail):
## зонд не должен менять состояние системы.
func _probe_compatible(quests: Array) -> bool:
	if _beats.is_empty() or quests.is_empty():
		return false
	var order: Array = GameScript.CHAPTER_ORDER
	for entry: Variant in _beats:
		var beat: Dictionary = entry as Dictionary
		var chapter := String(beat.get("chapter", ""))
		if not _quest_matches(quests, chapter, _next_chapter(order, chapter),
				String(beat.get("id", ""))):
			return false
	return true


# --- Доступы (паттерн autoload-слоя: quest_system.gd:153-158) ---

func _bus() -> Node:
	return get_node_or_null("/root/EventBus")


func _game() -> Node:
	return get_node_or_null("/root/Game")


func _radio() -> Node:
	return get_node_or_null("/root/RadioSystem")


func _quest_system() -> Node:
	return get_node_or_null("/root/QuestSystem")
