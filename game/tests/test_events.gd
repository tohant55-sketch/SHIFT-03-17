extends "res://tests/event_test_base.gd"
## Модуль 1 тестов EventSystem (W3.1): строгая валидация data/story.json без
## fallback (EV-D1..D14) и прогрессия глав реальными действиями игрока
## (EV-I1..I10, EV-I22). Матрица — docs/W3-1-PLAN.md §13.
##
## Последовательность 03:17 и сквозное прохождение — в test_events_critical.gd
## (общие помощники — в event_test_base.gd).


func run(check: Callable) -> void:
	prepare(check)
	await _data_tests()
	await _progression_tests()
	_cleanup()


# --- Часть 1: данные (EV-D1..D14) ---

func _beat(d: Dictionary, idx: int) -> Dictionary:
	var beats: Array = d["beats"] as Array
	return beats[idx] as Dictionary


func _any_of(d: Dictionary, idx: int) -> Array:
	var conf: Dictionary = _beat(d, idx)["confirm"] as Dictionary
	return conf["any_of"] as Array


func _err_count() -> int:
	return (_events.get_probe_report()["errors"] as Array).size()


func _data_tests() -> void:
	# [EV-D1] Production story.json: загрузка ИЗ ФАЙЛА (не fallback), три бита,
	# схема 1, зонд ok, связи с radio.json/quests.json/PuzzlePower сходятся.
	_events = _make_events()
	var rep: Dictionary = _events.get_probe_report()
	_ck(not bool(rep["data_error"]) and not bool(rep["fallback_used"])
			and bool(rep["story_json_found"]) and int(rep["schema"]) == 1
			and int(rep["beats"]) == 3 and bool(rep["beats_valid"])
			and (rep["missing_required"] as Array).is_empty()
			and _arr_eq(_events.get_beat_ids(), BEATS) and bool(rep["ok"]),
			"data: EV-D1 story.json loaded from file, 3 beats, probe ok")
	_ck(String(rep["sequence"]["radio_id"]) == CRITICAL_ID
			and String(rep["sequence"]["blackout_flag"]) == BLACKOUT
			and bool(rep["radio_json"]["required_message_loaded"])
			and bool(rep["radio_json"]["required_message_in_file"])
			and bool(rep["quests_json"]["beats_compatible"])
			and int(rep["quests_json"]["quest_system_count"])
					== int(rep["quests_json"]["file_quest_count"]),
			"data: EV-D1 sequence matches radio.json, quests.json, PuzzlePower")
	# [EV-D2] Файл отсутствует: диагностика, ошибка, fallback-реестра нет.
	_events.set_data_path_for_test("res://data/story_absent.json")
	rep = _events.get_probe_report()
	_ck(bool(rep["data_error"]) and bool(rep["fallback_used"])
			and int(rep["beats"]) == 0 and not bool(rep["beats_valid"])
			and not bool(rep["ok"]) and _err_count() > 0
			and _events.get_beat_ids().is_empty(),
			"data: EV-D2 missing story.json — diagnostics, no fallback, no beats")
	_events.set_data_path_for_test("")
	_ck(not bool(_events.get_probe_report()["data_error"])
			and _arr_eq(_events.get_beat_ids(), BEATS),
			"data: EV-D2 production path restored after test override")
	# [EV-D3] Битый JSON.
	_events.load_data_for_test("{\"schema_version\": 1, \"beats\": [")
	_ck(bool(_events.get_probe_report()["data_error"])
			and int(_events.get_probe_report()["beats"]) == 0
			and not bool(_events.get_probe_report()["ok"]),
			"data: EV-D3 broken JSON rejected with diagnostics")
	# [EV-D4] Неверная версия схемы.
	var d := _valid_story()
	d["schema_version"] = 2
	_events.load_data_for_test(d)
	rep = _events.get_probe_report()
	_ck(bool(rep["data_error"]) and int(rep["schema"]) == 2
			and int(rep["beats"]) == 0,
			"data: EV-D4 unsupported schema_version rejected")
	# [EV-D5] Дублирующийся beat id.
	d = _valid_story()
	_beat(d, 1)["id"] = "beat_part1"
	_events.load_data_for_test(d)
	rep = _events.get_probe_report()
	_ck(bool(rep["data_error"]) and int(rep["beats"]) == 0
			and (rep["missing_required"] as Array).has("beat_part2"),
			"data: EV-D5 duplicate beat id rejected, missing beat reported")
	# [EV-D6] Неизвестная глава.
	d = _valid_story()
	_beat(d, 0)["chapter"] = "part9"
	_events.load_data_for_test(d)
	_ck(bool(_events.get_probe_report()["data_error"])
			and _err_count() > 0,
			"data: EV-D6 unknown chapter rejected")
	# [EV-D7] Отсутствует обязательный бит.
	d = _valid_story()
	(d["beats"] as Array).remove_at(2)
	_events.load_data_for_test(d)
	rep = _events.get_probe_report()
	_ck(bool(rep["data_error"])
			and _arr_eq(rep["missing_required"] as Array, ["beat_part3"]),
			"data: EV-D7 missing required beat reported by id")
	# [EV-D8] Неизвестный тип условия (в том числе «таймер/watchdog»).
	d = _valid_story()
	_any_of(d, 0)[0] = {"type": "timer", "watchdog_frames": 1200}
	_events.load_data_for_test(d)
	_ck(bool(_events.get_probe_report()["data_error"])
			and _err_count() > 0,
			"data: EV-D8 unknown condition type (timer/watchdog) rejected")
	# [EV-D9] Произвольный флаг вместо examined:* — в confirm и в facts.
	d = _valid_story()
	_any_of(d, 0)[0] = {"type": "flag", "id": "power_restored"}
	_events.load_data_for_test(d)
	var flag_err: bool = bool(_events.get_probe_report()["data_error"])
	d = _valid_story()
	var facts: Array = _beat(d, 0)["facts"] as Array
	facts.append("power_restored")
	_events.load_data_for_test(d)
	_ck(flag_err and bool(_events.get_probe_report()["data_error"]),
			"data: EV-D9 arbitrary flags rejected in confirm and facts")
	# [EV-D10] Пустой и отсутствующий confirm.any_of.
	d = _valid_story()
	var conf: Dictionary = _beat(d, 0)["confirm"] as Dictionary
	conf["any_of"] = []
	_events.load_data_for_test(d)
	var empty_err: bool = bool(_events.get_probe_report()["data_error"])
	d = _valid_story()
	_beat(d, 2).erase("confirm")
	_events.load_data_for_test(d)
	_ck(empty_err and bool(_events.get_probe_report()["data_error"]),
			"data: EV-D10 empty and absent confirm rejected")
	# [EV-D11] Корректный пустой facts допустим (beat_part2 — настройка радио).
	d = _valid_story()
	_beat(d, 0)["facts"] = []
	_events.load_data_for_test(d)
	rep = _events.get_probe_report()
	_ck(not bool(rep["data_error"]) and int(rep["beats"]) == 3
			and _arr_eq(_events.get_beat_ids(), BEATS),
			"data: EV-D11 empty facts array is valid")
	# [EV-D12] Неизвестное сообщение и чужой флаг блекаута.
	d = _valid_story()
	var seq: Dictionary = d["part3_sequence"] as Dictionary
	seq["radio_message_id"] = "r_absent_message"
	_events.load_data_for_test(d)
	var msg_err: bool = bool(_events.get_probe_report()["data_error"])
	d = _valid_story()
	seq = d["part3_sequence"] as Dictionary
	seq["blackout_flag"] = "blackout_invented"
	_events.load_data_for_test(d)
	_ck(msg_err and bool(_events.get_probe_report()["data_error"]),
			"data: EV-D12 unknown radio message and foreign blackout flag rejected")
	# [EV-D13] Несовместимость с data/quests.json (бит не связан с заданием).
	d = _valid_story()
	_beat(d, 0)["chapter"] = "part1"
	_events.load_data_for_test(d)
	rep = _events.get_probe_report()
	var quests_mismatch := false
	for entry: Variant in (rep["errors"] as Array):
		if String(entry).contains("quests.json"):
			quests_mismatch = true
	_ck(bool(rep["data_error"]) and quests_mismatch,
			"data: EV-D13 beat not matching quests.json rejected")
	# [EV-D14] Битые данные: сюжет не продвигается (нет автопродвижения).
	_events.load_data_for_test(null)
	_game.start_new_game()
	await _settle()
	d = _valid_story()
	d.erase("part3_sequence")
	_events.load_data_for_test(d)
	_game.set_flag("examined:doc_genset", true)
	_game.set_flag("examined:doc_duty_board", true)
	_bus.interaction_performed.emit("genset_plate", "Осмотреть")
	_bus.radio_frequency_changed.emit(121.3)
	await _frames(4)
	_ck(bool(_events.get_probe_report()["data_error"])
			and not _game.has_flag("beat_part1") and _game.chapter == "intro",
			"data: EV-D14 invalid data — no beat flags, no auto progression")
	_events.load_data_for_test(null)
	_ck(not bool(_events.get_probe_report()["data_error"])
			and _arr_eq(_events.get_beat_ids(), BEATS),
			"data: EV-D14 production data restored for next sections")

# --- Часть 2: прогрессия (EV-I1..I10, EV-I22) ---

func _progression_tests() -> void:
	if _events != null and is_instance_valid(_events):
		_events.free()
		_events = null
	await _build_world()
	_game.start_new_game()
	await _settle()
	# [EV-I22] Ссылки confirm.any_of из данных существуют в собранной сцене.
	var missing := _missing_story_targets()
	var known := true
	for tid: String in CONFIRM_TARGETS:
		if _find(tid) == null:
			known = false
	_ck(missing.is_empty() and known,
			"scene: EV-I22 every confirm target_id exists in the built scene")
	# EventSystem создаётся ПОСЛЕ start_new_game (как в main.gd): начальная
	# синхронизация обязательна, иначе сцен-локальный узел не знает главу.
	_events = _make_events()
	await _settle()
	_chapters.clear()
	_ck(_game.chapter == "intro" and _events != null
			and not _events.is_fired("beat_part1") and _chapters.is_empty(),
			"scene: EV-I0 EventSystem joins after new game without a chapter signal")
	# [EV-I1] Раннее исследование документов part2 до завершения intro:
	# факты накапливаются, перехода нет, softlock отсутствует.
	await _interact("crew_photo")
	await _interact("locker_note")
	await _interact("logbook")
	await _frames(3)
	_ck(_game.chapter == "intro" and not _events.is_fired("beat_part1")
			and not _events.is_fired("beat_part3")
			and _game.has_flag("examined:doc_photo")
			and _game.has_flag("examined:doc_locker_note")
			and _game.has_flag("examined:doc_logbook")
			and (_game.found_key_documents as Dictionary).size() == 3,
			"scene: EV-I1 early research of part2 docs keeps intro, facts kept")
	# [EV-I5] Настройка радио в intro не подтверждает part1.
	var tuned_intro: bool = await _tune_at_receiver(true)
	await _frames(3)
	_ck(tuned_intro and _freqs.size() > 0 and _game.chapter == "intro"
			and not _events.is_fired("beat_part1"),
			"scene: EV-I5 real tuning in intro does not confirm part1")
	# [EV-I2a] Один из двух обязательных осмотров intro — недостаточно.
	await _interact("genset_plate")
	await _frames(3)
	_ck(_game.chapter == "intro" and not _events.is_fired("beat_part1")
			and _game.has_flag("examined:doc_genset"),
			"scene: EV-I2a one of two intro documents is not enough")
	# [EV-I2b] Последнее необходимое взаимодействие завершает этап: ровно один
	# переход, задание закрыто QuestSystem, часы HUD 00:30.
	var ch0: int = _chapters.size()
	await _interact("duty_board")
	await _frames(4)
	_ck(_game.chapter == "part1" and _events.is_fired("beat_part1")
			and _game.has_flag("beat_part1")
			and _quest.is_completed("q_intro_prep")
			and _chapters.size() == ch0 + 1 and String(_chapters[-1]) == "part1"
			and _hud.get_clock_text() == "00:30",
			"scene: EV-I2b last required interaction moves intro to part1 once")
	# [EV-I9] Бездействие 600 кадров в part1: автопрокрутки нет.
	var ch1: int = _chapters.size()
	await _frames(600)
	_ck(_game.chapter == "part1" and _chapters.size() == ch1
			and not _events.is_fired("beat_part2"),
			"scene: EV-I9 600 idle frames in part1 — no auto progression")
	# [EV-I6] Осмотр приёмника не является заменой настройки частоты.
	var ch2: int = _chapters.size()
	await _interact("radio_receiver")
	await _frames(3)
	_ck(_game.chapter == "part1" and _chapters.size() == ch2
			and _game.has_flag("examined:doc_radio_scale")
			and not _events.is_fired("beat_part2"),
			"scene: EV-I6 examining the receiver is not a substitute for tuning")
	# [EV-I8] Программный set_state с другой частотой действием не считается.
	var f1: int = _freqs.size()
	_radio.set_state({"is_on": true, "freq_index": 2, "played": [],
			"auto_on_fired": false})
	await _frames(4)
	_ck(_freqs.size() == f1 and _game.chapter == "part1"
			and not _events.is_fired("beat_part2")
			and not is_equal_approx(float(_radio.get_frequency()), 148.5),
			"scene: EV-I8 RadioSystem.set_state frequency is not a player action")
	# [EV-I10a] Вне игрового режима (MAIN_MENU) реальная настройка не считается.
	var f2: int = _freqs.size()
	_game.state = GameScript.State.MAIN_MENU
	await _frames(2)
	var tuned_menu: bool = await _tune_at_receiver(false)
	await _frames(3)
	_ck(tuned_menu and _freqs.size() > f2 and _game.chapter == "part1"
			and not _events.is_fired("beat_part2"),
			"scene: EV-I10a tuning in MAIN_MENU is not counted")
	# [EV-I10b] То же в режиме решения.
	_game.state = GameScript.State.PLAYING
	_game.enter_decision()
	await _frames(2)
	f2 = _freqs.size()
	var tuned_dec: bool = await _tune_at_receiver(false)
	await _frames(3)
	_ck(tuned_dec and _freqs.size() > f2 and _game.chapter == "part1"
			and not _events.is_fired("beat_part2"),
			"scene: EV-I10b tuning in DECISION is not counted")
	# [EV-I10c] Подтверждения вне игры не переносятся в игровой режим.
	_game.set_chapter("part1")
	await _frames(4)
	_ck(_game.chapter == "part1" and not _events.is_fired("beat_part2")
			and int(_game.state) == int(GameScript.State.PLAYING),
			"scene: EV-I10c out-of-game confirmations do not carry into PLAYING")
	# [EV-I7] Реальная настройка частоты в part1 ведёт в part2.
	var ch3: int = _chapters.size()
	var f3: int = _freqs.size()
	var tuned: bool = await _tune_at_receiver(true)
	await _frames(4)
	_ck(tuned and _freqs.size() > f3 and _game.chapter == "part2"
			and _events.is_fired("beat_part2")
			and _quest.is_completed("q_part1_signals")
			and _chapters.size() == ch3 + 1 and _hud.get_clock_text() == "02:00",
			"scene: EV-I7 real frequency change moves part1 to part2")
	# [EV-I3] Повторный осмотр уже найденного документа в part2 подтверждает
	# этап; document_found и запись журнала не дублируются.
	var d0: int = _docs.size()
	var j0: int = _journal_count("doc_photo")
	var ch4: int = _chapters.size()
	var again: bool = await _interact("crew_photo")
	await _frames(4)
	_ck(again and _game.chapter == "part3" and _events.is_fired("beat_part3")
			and _quest.is_completed("q_part2_docs")
			and _docs.size() == d0 and _journal_count("doc_photo") == j0
			and _chapters.size() == ch4 + 1 and _hud.get_clock_text() == "03:17",
			"scene: EV-I3 repeat examine in part2 advances, no duplicate find/journal")
	# [EV-I3b] Повторный осмотр не требует повторного подбора предметов и не
	# сбрасывает накопленные факты осмотра.
	_ck(_game.has_flag("examined:doc_photo")
			and _game.has_flag("examined:doc_locker_note")
			and _game.has_flag("examined:doc_logbook")
			and (_game.found_key_documents as Dictionary).size() == 3,
			"scene: EV-I3b examined facts are never reset by re-examination")


## Реальные клавиши приёмника: R (питание) и T (настройка) в радиусе
## radio_receiver (radio_receiver.gd:76-90). Успех — фактическая эмиссия
## radio_frequency_changed, а не намерение теста.
