extends "res://tests/event_test_base.gd"
## Модуль 2 тестов EventSystem (W3.1): критическая последовательность 03:17
## (EV-I11..I18) и сквозное прохождение на реальной main.tscn двумя маршрутами
## (EV-I19..I21). Матрица — docs/W3-1-PLAN.md §13.
##
## Данные и прогрессия глав — в test_events.gd (общие помощники — в
## event_test_base.gd).


func run(check: Callable) -> void:
	prepare(check)
	await _critical_tests()
	await _e2e_tests()
	_cleanup()


## Вход в part3 для изоляции последовательности 03:17: мир собирается заново,
## глава ставится тем же вызовом, которым её ставит QuestSystem по beat-флагу
## (Game.set_chapter). Полный реальный путь 23:00 → 03:17 проверяют EV-I1..I7
## (модуль 1) и сквозное прохождение EV-I20/EV-I21 (ниже).
func _setup_part3() -> void:
	await _build_world()
	_game.start_new_game()
	await _settle()
	_events = _make_events()
	await _settle()
	_game.set_chapter("part3")
	await _frames(4)


# --- Часть 3: критическая последовательность 03:17 (EV-I11..I18) ---

func _critical_tests() -> void:
	await _setup_part3()
	# [EV-I11a] Вход в part3: приёмник включился сам, каноническая реплика
	# защищена, блекаута ещё нет, часы главы 03:17.
	_ck(_radio.is_on() and _radio.is_guarded(CRITICAL_ID)
			and _game.chapter == "part3" and not _game.has_flag(BLACKOUT)
			and _hud.get_clock_text() == "03:17",
			"scene: EV-I11a part3 entry — auto-on, guarded canon, clock 03:17")
	# [EV-I11b/EV-I15] Реплика началась и видна: субтитр с каноническим текстом.
	var started: bool = await _await_true(Callable(self, "_canon_playing"), 12.0)
	_ck(started and _subs.is_subtitle_visible()
			and String(_subs.get_subtitle_text()).contains(CANON_PART3)
			and not _game.has_flag(BLACKOUT),
			"scene: EV-I11b/EV-I15 canon playing, subtitle visible, no early blackout")
	# [EV-I12] Ручное выключение во время критической передачи отклоняется.
	_ck(not _radio.power_off() and not _radio.toggle() and _radio.is_on()
			and _canon_playing() and not _game.has_flag(BLACKOUT),
			"scene: EV-I12 power_off/toggle rejected while canon is guarded")
	# [EV-I12b] Настройка частоты не блокируется (any_frequency: true).
	var fb: int = _freqs.size()
	_radio.tune_next()
	_ck(_freqs.size() == fb + 1 and _canon_playing(),
			"scene: EV-I12b tune_next not blocked, canon keeps playing")
	# [EV-I16] Повторный сигнал той же главы part3: авто-включение и реплика
	# однократны, перезапуска нет, защита стоит, блекаут не дублируется.
	# (Уход из part3 и возврат — другой сценарий: незавершённая сцена обязана
	# доигрываться, см. EV-I17b/EV-I18.)
	var n0 := _count_id(CRITICAL_ID)
	var ch5: int = _chapters.size()
	_game.set_chapter("part3")
	await _frames(6)
	_ck(_chapters.size() == ch5 + 1 and _count_id(CRITICAL_ID) == n0
			and _radio.is_on() and _radio.is_guarded(CRITICAL_ID)
			and _canon_playing() and not _game.has_flag(BLACKOUT),
			"scene: EV-I16 duplicate part3 signal does not restart or duplicate canon")
	# [EV-I11c] Естественное завершение → однократный blackout, защита снята.
	var flags0 := _flag_count(BLACKOUT)
	var solved0: int = _solved.size()
	var got: bool = await _await_flag(BLACKOUT, 20.0)
	_ck(got and _flag_count(BLACKOUT) == flags0 + 1
			and String(_radio.get_finish_reason()) == RadioScript.FINISH_NATURAL
			and _finished.size() > 0 and String(_finished[-1]) == CRITICAL_ID
			and not _radio.is_guarded() and _solved.size() == solved0,
			"scene: EV-I11c natural finish sets blackout once, guard released")
	# [EV-I11d] Реакция мира: лампы генераторной погашены флагом, а не главой.
	var gr := _station.get_node_or_null("GeneratorRoom")
	_ck(gr != null and not _lights_all_on(gr),
			"scene: EV-I11d generator room lamps off after blackout")
	# [EV-I11e] Решение через реальный UI щита → finale 04:00, лампы включены.
	_inv.add_item("spare_fuse")
	var board := _find("switchboard_panel")
	await _interact("switchboard_panel")
	var ui: Node = null
	if board != null:
		ui = board.get_node_or_null("SwitchboardUI")
	var opened: bool = ui != null and bool(ui.is_open())
	var good := false
	if opened:
		for i in range(4):
			ui.set_lever(i, TARGET[i])
		good = bool(ui.confirm())
	await _settle()
	_ck(opened and good and _game.chapter == "finale" and _solved.size() > 0
			and String(_solved[-1]) == "power"
			and _quest.is_completed("q_part3_power")
			and _hud.get_clock_text() == "04:00" and _lights_all_on(gr)
			and not bool(ui.is_open()),
			"scene: EV-I11e solve via SwitchboardUI — finale 04:00, lamps on")
	# [EV-I11f] Архивная дверь разблокирована в finale и физически открывается.
	var door := _find("d_archive")
	var unlocked: bool = door != null and not bool(door.get("locked")) \
			and String(door.call("get_state_name")) != "locked"
	var opened_door := false
	if door != null:
		opened_door = await _interact("d_archive")
		opened_door = opened_door and bool(door.call("is_open")) \
				and String(door.call("get_state_name")) == "open"
	_ck(unlocked and opened_door,
			"scene: EV-I11f archive door unlocked at 04:00 and physically opened")
	# [EV-I12c] После критической сцены приёмник снова управляем (без вечной
	# блокировки) и канон не повторяется.
	var n1 := _count_id(CRITICAL_ID)
	_ck(_radio.power_off() and not _radio.is_on() and _radio.power_on()
			and _radio.is_on(),
			"scene: EV-I12c receiver controllable again after the critical scene")
	await _frames(6)
	_ck(_count_id(CRITICAL_ID) == n1,
			"scene: EV-I12d powering the receiver back on does not replay the canon")

	# [EV-I13] Прерывание через set_state (эмуляция восстановления) — не
	# естественное завершение: blackout не выставляется.
	_game.start_new_game()
	await _settle()
	_game.set_chapter("part3")
	var st: bool = await _await_true(Callable(self, "_canon_playing"), 12.0)
	var fb2: int = _finished.size()
	_radio.set_state({"is_on": false, "freq_index": 1, "played": [],
			"auto_on_fired": true})
	await _frames(4)
	_ck(st and _finished.size() == fb2 + 1 and not _game.has_flag(BLACKOUT)
			and String(_radio.get_finish_reason()) == RadioScript.FINISH_STATE_RESET
			and not _radio.is_guarded(),
			"scene: EV-I13 state reset interrupts canon — no blackout, state_reset")

	# [EV-I14] InspectPanel открыт в момент входа в part3: старт реплики
	# откладывается (layer 6 перекрывает субтитры layer 3), после закрытия —
	# полный проигрыш и штатное завершение.
	_game.start_new_game()
	await _settle()
	var n2 := _count_id(CRITICAL_ID)
	_inspect.show_inspection("Журнал наблюдений", "Панель перекрывает субтитры")
	_game.set_chapter("part3")
	await _frames(8)
	_ck(_radio.is_on() and not _radio.is_playing()
			and _count_id(CRITICAL_ID) == n2 and not _subs.is_subtitle_visible()
			and _radio.is_guarded(CRITICAL_ID) and not _game.has_flag(BLACKOUT),
			"scene: EV-I14a canon start deferred while InspectPanel is open")
	await _press("interact")
	await _frames(2)
	var started2: bool = await _await_true(Callable(self, "_canon_playing"), 12.0)
	_ck(started2 and not bool(_inspect.is_open()) and _subs.is_subtitle_visible()
			and String(_subs.get_subtitle_text()).contains(CANON_PART3),
			"scene: EV-I14b canon starts after the panel closes — no deadlock")
	var got2: bool = await _await_flag(BLACKOUT, 20.0)
	_ck(got2 and String(_radio.get_finish_reason()) == RadioScript.FINISH_NATURAL,
			"scene: EV-I14c deferred canon still completes naturally to blackout")

	# [EV-I18] played содержит канон, blackout_part3 отсутствует: незавершённая
	# ключевая сцена восстанавливается детерминированно (rearm_message).
	_game.start_new_game()
	await _settle()
	_radio.set_state({"is_on": true, "freq_index": 0, "played": [CRITICAL_ID],
			"auto_on_fired": true})
	_ck(_radio.is_played(CRITICAL_ID) and not _radio.is_guarded()
			and not _game.has_flag(BLACKOUT),
			"scene: EV-I18a precondition — canon marked played, no guard, no blackout")
	_game.set_chapter("part3")
	await _frames(4)
	# rearm_message возвращает id в эфир: защита стоит, блекаута ещё нет.
	# is_played() здесь снова true — _start() вносит id в played (once),
	# поэтому признак восстановления не «не проиграно», а «играется снова».
	_ck(_radio.is_guarded(CRITICAL_ID) and not _game.has_flag(BLACKOUT),
			"scene: EV-I18b unfinished canon re-armed and guarded, not skipped")
	var started3: bool = await _await_true(Callable(self, "_canon_playing"), 12.0)
	var got3: bool = await _await_flag(BLACKOUT, 20.0)
	_ck(started3 and got3
			and String(_radio.get_finish_reason()) == RadioScript.FINISH_NATURAL,
			"scene: EV-I18c rearmed canon plays to natural finish and blackout")

	# [EV-I17a] Пересоздание сцены ПОСЛЕ блекаута: реплика не повторяется,
	# второй блекаут не выставляется.
	var n3 := _count_id(CRITICAL_ID)
	var f3 := _flag_count(BLACKOUT)
	await _rebuild_world()
	await _frames(8)
	_ck(_count_id(CRITICAL_ID) == n3 and _flag_count(BLACKOUT) == f3
			and _game.has_flag(BLACKOUT) and not _radio.is_guarded()
			and not _radio.is_playing(),
			"scene: EV-I17a rebuild after blackout — no replay, no second blackout")
	# [EV-I17b] Пересоздание сцены ДО блекаута: незавершённая реплика
	# доигрывается новым экземпляром EventSystem и завершает сцену.
	_game.start_new_game()
	await _settle()
	_radio.set_state({"is_on": true, "freq_index": 0, "played": [CRITICAL_ID],
			"auto_on_fired": true})
	_game.set_chapter("part3")
	await _frames(2)
	await _rebuild_world()
	await _frames(8)
	var got4: bool = await _await_flag(BLACKOUT, 25.0)
	_ck(got4 and _count_id(CRITICAL_ID) > n3,
			"scene: EV-I17b rebuild before blackout — unfinished canon completes")

# --- Часть 4: сквозное прохождение на реальной main.tscn (EV-I19..I21) ---

func _panel_open() -> bool:
	var panel := _find("workshop_panel")
	if panel == null or not panel.has_method("is_open"):
		return false
	return bool(panel.call("is_open"))


func _e2e_tests() -> void:
	_free_world()
	await _frames(2)
	_conns_base = _bus.chapter_changed.get_connections().size()
	# [EV-I20] Маршрут A: предохранитель в инвентаре, все документы part2
	# найдены рано (в part2 подтверждает повторный осмотр).
	await _playthrough("A")
	# [EV-I21] Маршрут B: предохранитель потрачен на workshop_panel ДО part3 —
	# тупика нет, головоломка решается; последний документ part2 впервые
	# осматривается в part2 (EV-I4: одного действия достаточно).
	await _playthrough("B")
	# [EV-I20b] Ни одно взаимодействие не выполнено в обход луча и клавиши E.
	_ck(_aim_fallbacks.is_empty(),
			"e2e: EV-I20b all interactions via real ray + E, no synthetic fallback")
	# [EV-I19c] Подписки не текут: после двух освобождённых сцен число
	# соединений шины равно базовому.
	await _frames(2)
	_ck(_bus.chapter_changed.get_connections().size() == _conns_base,
			"e2e: EV-I19c no EventBus subscription leaks after two playthroughs")


func _playthrough(route: String) -> void:
	_main = MainScene.instantiate()
	add_child(_main)
	_bind_main()
	await _settle()
	var canon0 := _count_id(CRITICAL_ID)
	var ch0: int = _chapters.size()
	# [0] Загрузка main.tscn: intro 23:00, EventSystem на месте, приёмник сброшен.
	_ck(_game.chapter == "intro" and _hud.get_clock_text() == "23:00"
			and _events != null and (_game.story_flags as Dictionary).is_empty()
			and not _radio.is_on() and not _radio.is_played(CRITICAL_ID)
			and _quest.get_active_id() == "q_intro_prep"
			and int(_game.state) == int(GameScript.State.PLAYING),
			"e2e " + route + ": main.tscn boots intro 23:00 with EventSystem, radio reset")
	# [1] Двери зон открываются реальным взаимодействием (незаперты все, кроме
	# архива): документы исследуются без прохода сквозь закрытые полотна.
	for door_id: String in ["d_radio", "d_living", "d_generator"]:
		var opened_now: bool = await _interact(door_id)
		var door_node := _find(door_id)
		_ck(opened_now and door_node != null and bool(door_node.call("is_open"))
				and String(door_node.call("get_state_name")) == "open",
				"e2e " + route + ": door " + door_id + " opened by real interaction")
	# [2] Раннее исследование документов part2 не двигает intro (softlock нет).
	await _interact("crew_photo")
	await _interact("locker_note")
	if route == "A":
		await _interact("logbook")
	await _frames(3)
	_ck(_game.chapter == "intro" and _chapters.size() == ch0
			and not _events.is_fired("beat_part1"),
			"e2e " + route + ": early research of part2 docs keeps intro")
	# [3] Предохранитель: A — в инвентаре, B — потрачен на workshop_panel.
	await _interact("pickup_spare_fuse")
	var picked: bool = bool(_inv.has_item("spare_fuse"))
	if route == "B":
		await _interact("workshop_panel")
	var panel := _panel_open()
	_ck(picked and ((route == "A" and not panel) or (route == "B" and panel
					and not bool(_inv.has_item("spare_fuse")))),
			"e2e " + route + ": fuse route prepared (inventory or workshop_panel)")
	# [4] intro → part1: два обязательных осмотра, последний завершает этап.
	await _interact("genset_plate")
	await _frames(3)
	_ck(_game.chapter == "intro" and _game.has_flag("examined:doc_genset"),
			"e2e " + route + ": genset nameplate reachable and examined")
	await _interact("duty_board")
	await _frames(4)
	_ck(_game.chapter == "part1" and _hud.get_clock_text() == "00:30"
			and _events.is_fired("beat_part1")
			and _quest.is_completed("q_intro_prep")
			and String(_hud.get_objective_text()) != "",
			"e2e " + route + ": intro to part1 by real examines (23:00 to 00:30)")
	# [5] part1 → part2: реальное включение приёмника (R) и настройка (T).
	var tuned: bool = await _tune_at_receiver(true)
	await _frames(4)
	_ck(tuned and _game.chapter == "part2" and _hud.get_clock_text() == "02:00"
			and _events.is_fired("beat_part2")
			and _quest.is_completed("q_part1_signals"),
			"e2e " + route + ": part1 to part2 by real R/T tuning (00:30 to 02:00)")
	# [6] part2 → part3: документы смены 2016 года.
	if route == "A":
		await _interact("crew_photo")
	else:
		await _interact("logbook")
	await _frames(4)
	_ck(_game.chapter == "part3" and _hud.get_clock_text() == "03:17"
			and _events.is_fired("beat_part3")
			and _quest.is_completed("q_part2_docs"),
			"e2e " + route + ": part2 to part3 by real examine (02:00 to 03:17)")
	# [7] 03:17: авто-включение, защита, полный проигрыш реплики, блекаут.
	_ck(_radio.is_on() and _radio.is_guarded(CRITICAL_ID)
			and not _game.has_flag(BLACKOUT),
			"e2e " + route + ": at 03:17 receiver auto-on, canon guarded, no blackout yet")
	var played: bool = await _await_true(Callable(self, "_canon_playing"), 12.0)
	var visible: bool = played and bool(_subs.is_subtitle_visible()) \
			and String(_subs.get_subtitle_text()).contains(CANON_PART3)
	var rejected: bool = not bool(_radio.power_off())
	var dark: bool = await _await_flag(BLACKOUT, 25.0)
	var gr := _station.get_node_or_null("GeneratorRoom")
	_ck(played and visible and rejected and dark
			and _count_id(CRITICAL_ID) == canon0 + 1
			and String(_radio.get_finish_reason()) == RadioScript.FINISH_NATURAL
			and not _lights_all_on(gr) and not _radio.is_guarded(),
			"e2e " + route + ": canon played fully and visibly, then blackout once")
	# [8] Восстановление питания через щит → finale 04:00.
	await _interact("switchboard_panel")
	var board := _find("switchboard_panel")
	var ui: Node = null
	if board != null:
		ui = board.get_node_or_null("SwitchboardUI")
	var opened: bool = ui != null and bool(ui.is_open())
	var good := false
	if opened:
		for i in range(4):
			ui.set_lever(i, TARGET[i])
		good = bool(ui.confirm())
	await _settle()
	_ck(opened and good and _game.chapter == "finale"
			and _hud.get_clock_text() == "04:00" and _lights_all_on(gr)
			and _quest.is_completed("q_part3_power")
			and _solved.size() > 0 and String(_solved[-1]) == "power"
			and not bool(_inv.has_item("spare_fuse")),
			"e2e " + route + ": power restored via switchboard UI, finale 04:00")
	# [9] Архивная дверь разблокирована и физически открывается.
	var door := _find("d_archive")
	var open_door := false
	if door != null:
		open_door = await _interact("d_archive")
		open_door = open_door and bool(door.call("is_open"))
	_ck(door != null and not bool(door.get("locked")) and open_door
			and String(door.call("get_state_name")) == "open",
			"e2e " + route + ": archive door unlocked and physically opened at 04:00")
	# [10] F16: второе прохождение в том же процессе (канон обязан повториться).
	_unbind_main()
	_main.free()
	_main = null
	await _frames(4)
	_ck(_count_id(CRITICAL_ID) == canon0 + 1,
			"e2e " + route + ": playthrough finished, canon played exactly once here")
