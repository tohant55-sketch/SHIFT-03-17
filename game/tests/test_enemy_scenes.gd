extends "res://tests/enemy_test_base.gd"
## Модуль 2 тестов W3.2: сквозные сцены на реальной main.tscn (EN-I1..I19) и два
## сквозных прохождения с включённым директором (EN-P1/P2, EN-I13, EN-I16).
## Матрица — docs/W3-2-PLAN.md §13.4.
##
## Всё проверяется на настоящем мире: станция, игрок, InteractionController,
## InspectPanel, SubtitleLabel, HUD, EventSystem, RadioSystem и фонарь — узлы
## main.tscn, а не сборка теста. Взаимодействия — реальной клавишей E и реальным
## лучом (помощники W3.1 _interact/_aim/_press), поэтому «дверь закрылась»,
## «щит решается», «проход не заблокирован» означают то же, что в игре.
##
## Граница честности (headless): «виден» = frustum + raycast + дистанция + свет
## (§7.1), пиксели доказывают кадры capture_enemy в CI (§12.3).

## Восточный конец коридора: 10.1 м до двери архива (>= min_player_goal_distance
## 7.2 м) и прямая линия к цели проходит ровно через точку intercept (§7.5).
const POS_CORRIDOR_E := Vector3(9.00, 0.15, 0.00)
const LOOK_ARCHIVE := Vector3(-1.00, 1.50, -1.40)
## Стояние у двери архива: 2.0 м до цели — меньше min_player_goal_distance 7.2 м,
## поэтому intercept откладывается (§7.5), а зона остаётся corridor.
const POS_NEAR_ARCHIVE := Vector3(-1.00, 0.15, 0.60)
## Экран монитора в радиорубке (radio_room.gd, группа computer_screen — D-4/F18).
const SCREEN_POS := Vector3(-7.20, 1.04, -6.87)
const PROJECT_AUTOLIMIT := ["EventBus=", "InputDefaults=", "NarrativeDB=", "Game=",
		"QuestSystem=", "RadioSystem="]

## Базовое число соединений шины до создания сцены (EN-I16: утечки подписок).
var _conns0: int = -1


func run(check: Callable) -> void:
	_enemy_prepare(check)
	await _scene_tests()
	await _playthrough_tests()
	await _teardown_tests()
	_enemy_cleanup()


## Луч от точки к точке проявления маской 1 (геометрия мира) с исключением игрока —
## независимая от кода проявлений проверка того же факта (§7.1 п.2).
func _ray_free(from: Vector3, to: Vector3) -> bool:
	var space := _player.get_world_3d()
	if space == null:
		return false
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	query.exclude = [_player.get_rid()]
	return space.direct_space_state.intersect_ray(query).is_empty()


func _screen_shown() -> bool:
	return bool(_dbg().get("screen_visible", false))


## Узлы с такими именами остались в дереве (EN-I16: дублей и утечек быть не должно).
func _named_left(names: Array) -> int:
	var left := 0
	var stack: Array = [get_tree().root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if names.has(String(node.name)):
			left += 1
		for child: Node in node.get_children():
			stack.append(child)
	return left


func _conn_total() -> int:
	var total := 0
	for signal_name: String in ["chapter_changed", "door_state_changed",
			"power_state_changed", "story_flag_set", "radio_message_started",
			"radio_message_finished", "subtitle_requested", "enemy_event"]:
		total += int((_bus.get(signal_name) as Signal).get_connections().size())
	return total


func _same_report(a: Dictionary, b: Dictionary) -> bool:
	var keys := ["schema", "enemy_json", "enemy_json_found", "fallback_used", "data_error",
			"events", "events_valid", "missing_required", "required_events", "kinds",
			"gdd_coverage", "layout_ok", "windows_valid", "doors_valid", "zones_valid",
			"geometry_valid", "presence", "policy_ok", "figure_height",
			"audio_system_present", "audio_pending", "ok"]
	for key: String in keys:
		if not a.has(key) or not b.has(key):
			return false
		if str(a[key]) != str(b[key]):
			return false
	return true


# --- Часть 1: сквозные сцены на main.tscn (EN-I1..I19) ---

func _scene_tests() -> void:
	_conns0 = _conn_total()
	await _main_world(true)
	# [EN-I1] Директор — узел реальной main.tscn, сцен-локальный (D-1): в /root
	# такого узла нет, project.godot не изменён (порядок и состав autoload прежний).
	var project := FileAccess.get_file_as_string(PROJECT_PATH)
	var autoloads_ok := true
	for entry: String in PROJECT_AUTOLIMIT:
		if not project.contains(entry):
			autoloads_ok = false
	_ck(_enemy != null and String(_enemy.name) == "EnemyDirector"
			and _main.get_node_or_null("EnemyDirector") == _enemy
			and _enemy.get_parent() == _main
			and get_node_or_null("/root/EnemyDirector") == null
			and autoloads_ok and not project.to_lower().contains("enemy")
			and int(_enemy.process_mode) == int(Node.PROCESS_MODE_PAUSABLE),
			"enemy: EN-I1 director is a scene-local PAUSABLE node of main.tscn, no autoload")
	# [EN-I2] ev_window_living (§6.2.1): игрок в жилой зоне, фигура за западным
	# окном — в кадре, луч свободен (простенок между кроватями), дистанция 6.0 м,
	# условие света выполнено фонарём, исход seen.
	await _reset_play()
	var armed2 := await _arm("ev_window_living", "part2", POS_LIVING,
			{"presence": 0.45, "look": LOOK_WINDOW, "flashlight": true})
	# Геометрия снимается после старта: в ARMED фигура ещё не размещена в точке
	# (позицию задаёт Manifestation.begin, §5.1), а координаты не меняются до
	# снятия проявления, поэтому raycast и frustum измеряются по факту.
	var started2 := await _await_event("ev_window_living", 10.0)
	var figure: Node3D = _enemy.get_figure()
	var view_point: Vector3 = figure.call("get_view_point")
	var cam: Camera3D = _player.get_camera()
	var in_frustum := cam.is_position_in_frustum(view_point)
	var ray_ok := _ray_free(cam.global_position, view_point)
	var dist := float(cam.global_position.distance_to(view_point))
	var done2 := await _await_finished("ev_window_living", 15.0)
	_ck(armed2 and started2 and in_frustum and ray_ok and dist > 4.0 and dist <= 12.0
			and figure.global_position.distance_to(FIG_WINDOW) < 0.001
			and String(figure.call("get_stance")) == "window"
			and done2 and _outcome_of("ev_window_living") == "seen"
			and _game.has_flag("enemy:seen:ev_window_living")
			and not bool(_dbg()["figure_visible"]),
			"enemy: EN-I2 figure seen through the west window (frustum+ray+light), outcome seen")
	# [EN-I3] То же событие в темноте: блекаут active, фонарь выключен — notice не
	# проходит по условию света, исход unseen, факт «видел» не записывается (§7.1).
	await _reset_play()
	# part3: смена главы сама включает приёмник и играет каноническую реплику
	# r_part3_maxim (radio.json, once, 6 с) — на это время директор подавлен
	# (§9.1: subtitle_visible / guarded_radio), и вооружённый кандидат снимается с
	# исходом suppressed (§7.3). Подавление снимается до подготовки проявления:
	# в бюджете 15 с иначе не хватает ~6 с реплики + 3.85 с цикла фаз. Реальное
	# поведение мира не меняется — учитывается в сетапе, как в EN-S12.
	_game.set_chapter("part3")
	await _await_true(Callable(self, "_not_suppressed"), 15.0)
	_game.set_flag(BLACKOUT, true)
	_bus.power_state_changed.emit(false)
	var armed3 := await _arm("ev_window_living", "part3", POS_LIVING,
			{"presence": 0.45, "look": LOOK_WINDOW, "flashlight": false,
				"flags": [BLACKOUT], "power_off": true})
	var done3 := await _await_finished("ev_window_living", 15.0)
	_ck(armed3 and done3 and _outcome_of("ev_window_living") == "unseen"
			and not _game.has_flag("enemy:seen:ev_window_living")
			and not bool(_dbg()["figure_visible"]) and not bool(_dbg()["flashlight_on"]),
			"enemy: EN-I3 in blackout without flashlight the figure stays unseen")
	# [EN-I4] Замеченное проявление даёт прирост присутствия (§3.3 gain_seen):
	# при одинаковом старте seen выше unseen, узел скрывается после fade_out.
	await _reset_play()
	# Фонарь обязателен: notice.needs_light = true у ev_window_living (§7.1) — без
	# света проявление не замечается, и сравнение seen/unseen было бы мнимым
	# (оба прогона дали бы unseen и прирост gain_seen не проверялся).
	await _arm("ev_window_living", "part2", POS_LIVING,
			{"presence": 0.45, "look": LOOK_WINDOW, "flashlight": true})
	await _await_finished("ev_window_living", 15.0)
	var seen_after := float(_enemy.get_presence())
	await _reset_play()
	await _arm("ev_window_living", "part2", POS_LIVING,
			{"presence": 0.45, "look": LOOK_AWAY_LIVING})
	await _await_finished("ev_window_living", 15.0)
	var unseen_after := float(_enemy.get_presence())
	_ck(_outcome_of("ev_window_living") == "unseen" and seen_after > unseen_after + 0.05
			and not bool(_dbg()["figure_visible"]),
			"enemy: EN-I4 seen raises presence above unseen, figure hidden after fade_out")
	# [EN-I5] Потеря цели (§7.3): игрок уходит из жилой зоны в коридор — проявление
	# снимается немедленно с исходом expired, силуэт скрыт, слот освобождён.
	await _reset_play()
	await _arm("ev_window_living", "part2", POS_LIVING,
			{"presence": 0.45, "look": LOOK_AWAY_LIVING})
	await _await_phase("ACTIVE", 8.0)
	await _place(POS_CORRIDOR, Vector3.ZERO)
	var gone := await _await_finished("ev_window_living", 10.0)
	_ck(gone and _outcome_of("ev_window_living") == "expired"
			and not bool(_dbg()["figure_visible"]) and _enemy.get_active_event() == ""
			and _started_count("ev_window_living") == 1,
			"enemy: EN-I5 leaving the zone removes the manifestation (expired)")
	# [EN-I6] ev_corridor_steps (§6.2.2): фигура в точке дальнего конца коридора
	# (VIEWPOINTS corridor), луч взаимодействия не перекрыт — duty_board наводится и
	# открывается реальной клавишей E с той же позиции, что и до W3.2.
	await _reset_play()
	_game.set_chapter("part1")
	await _place(POS_CORRIDOR, LOOK_AWAY_CORRIDOR)
	_set_presence(0.40)
	var started6 := await _await_event("ev_corridor_steps", 10.0)
	var figure6: Node3D = _enemy.get_figure()
	var at_steps := figure6.global_position.distance_to(FIG_STEPS) < 0.001
	# Фигура не может попасть в луч взаимодействия: она не в группе interactables и
	# не имеет коллизии (InteractionController работает маской 2, §9.3).
	var not_interactable := not figure6.is_in_group("interactables") \
			and not bool(figure6.call("has_any_collision"))
	# Наведение и клавиша E работают как до W3.2: доска находится и осматривается.
	# Фигура при этом снимается по потере цели (дистанция больше 12 м, §7.3).
	var board := await _interact("duty_board")
	_ck(started6 and at_steps and not_interactable and board
			and _find("duty_board") != null and _emit_count("ev_corridor_steps") == 1
			and _outcome_of("ev_corridor_steps") != "",
			"enemy: EN-I6 corridor steps at the far end, interaction ray and E unaffected")
	# [EN-I7] ev_corridor_whisper_wall (§9.2, D-7): поза doorway в проёме d_living,
	# коллизии нет — игрок подходит вплотную и проходит точку фигуры собственным
	# ходом (реальный ввод move_forward), не будучи вытолкнутым или остановленным.
	# Стояние — в жилой зоне в 0.40 м от проёма: в самой точке проёма zone_at()
	# возвращает "" (§6.3), и триггер player_zone=living снял бы проявление.
	# Флаг enemy:ev_window_living обязателен: у фонового проявления priority 2
	# (0 — высший, §5.3), у производного — 5, иначе в жилой зоне стартует оно.
	await _reset_play()
	_game.set_flag("enemy:ev_window_living", true)
	# Запас присутствия: ожидание покадровое (без time_scale — hold 1.2 с), а спад в
	# покое 0.045/с (§3.3) за 220 кадров (~3.7 с) плюс подход и проход (~0.7 с)
	# уводит 0.60 ниже порога close 0.55, и проявление снимается по потере цели
	# (§7.3) раньше, чем игрок доходит до проёма. 0.85 даёт ~6.7 с запаса; выше
	# порога climax 0.62 конкурентов в part2 нет (window_living закрыт флагом,
	# door_slam требует наблюдения двери, computer — зона radio, steps — corridor).
	# Проверяем проходимость фигуры при открытой створке.
	var living := _find("d_living")
	living.call("set_open_immediate", true)
	var armed7 := await _arm("ev_corridor_whisper_wall", "part2", POS_LIVING_CLOSE,
			{"presence": 0.85, "look": LOOK_AWAY_LIVING, "flags": [BLACKOUT],
				"power_off": true})
	# Ожидание покадровое, без ускорения времени: hold производного проявления
	# короткий (1.2 с), и за время ускоренного ожидания оно успело бы завершиться.
	var started7 := false
	for i in range(220):
		await _frames(1)
		if _got_event("ev_corridor_whisper_wall"):
			started7 = true
			break
	var figure7: Node3D = _enemy.get_figure()
	var at_door := figure7.global_position.distance_to(FIG_WHISPER) < 0.001
	var stance7 := String(figure7.call("get_stance"))
	var no_col := not bool(figure7.call("has_any_collision"))
	var holding := String(_dbg()["active_stage"]) == "hold"
	await _aim(FIG_WHISPER + Vector3(0.0, 0.15, 0.40), Vector3(-7.00, 0.15, -0.40))
	var near7 := _player.global_position.distance_to(figure7.global_position) < 0.7
	var min7 := 99.0
	Input.action_press("move_forward")
	for i in range(40):
		await get_tree().physics_frame
		min7 = minf(min7, _player.global_position.distance_to(figure7.global_position))
	Input.action_release("move_forward")
	var passed7 := _player.global_position.z < 1.35 and min7 < 0.5
	_ck(armed7 and started7 and at_door and stance7 == "doorway" and no_col and holding
			and near7 and passed7 and bool(_player.active)
			and int(_game.state) == int(GameScript.State.PLAYING),
			"enemy: EN-I7 whisper figure in the d_living doorway: walk-through, no collision")
	# [EN-I8] ev_door_slam (§6.2.3): игрок открывает входную дверь реальной клавишей
	# E, через manifest.delay она закрывается штатным Door.close() — состояние двери
	# и сигнал door_state_changed приходят от самой двери (контракт W1.4), а не от
	# подмены в директоре; enemy_event эмитирован один раз.
	await _reset_play()
	_game.set_chapter("part1")
	await _place(POS_VESTIBULE, DOOR_EXIT + Vector3(0.0, 1.2, 0.0))
	var door := _find("d_main_exit")
	var opened := await _interact("d_main_exit")
	# Вариант А: присутствие задаётся ПОСЛЕ открытия двери, с запасом на
	# manifest.delay 1.6 с (§6.4) при спаде 0.045/с (§3.3) и ниже порога close
	# 0.55 (§7.2), чтобы не открывать другие пулы.
	_set_presence(0.45)
	# Отходим из проёма: guard 1.10 м (§6.4) иначе откладывает закрытие.
	await _place(POS_VESTIBULE, Vector3.ZERO)
	var slammed := await _await_finished("ev_door_slam", 20.0)
	_ck(opened and slammed and door != null and not bool(door.call("is_open"))
			and String(door.call("get_state_name")) == "closed"
			and _emit_count("ev_door_slam") == 1
			and _door_state_count("d_main_exit", "open") == 1
			and _door_state_count("d_main_exit", "closed") == 1
			and _game.has_flag("enemy:ev_door_slam")
			and _outcome_of("ev_door_slam") != "",
			"enemy: EN-I8 opened d_main_exit slams shut via the existing Door.close()")
	# [EN-I9] Guard проёма (§6.4, GDD §15 п.10): игрок стоит в проёме — закрытие
	# отложено, после door_guard_timeout исход blocked_door_guard, дверь остаётся
	# открытой, игрок не застрял и выходит наружу собственным ходом.
	await _reset_play()
	_game.set_chapter("part1")
	await _place(POS_VESTIBULE, DOOR_EXIT + Vector3(0.0, 1.2, 0.0))
	var opened9 := await _interact("d_main_exit")
	# Вариант А: запас на всё окно guard'а 3.0 с (§6.4) — иначе кандидат
	# снимается тихо (§7.3) раньше door_guard_timeout и blocked_door_guard
	# не фиксируется. Правила guard'а не меняются.
	_set_presence(0.52)
	await _place(Vector3(0.50, 0.15, 6.80), Vector3.ZERO)
	var armed9 := await _await_phase("ARMED", 10.0)
	var blocked9 := await _await_finished("ev_door_slam", 12.0)
	var door9 := _find("d_main_exit")
	var still_open := door9 != null and bool(door9.call("is_open"))
	await _place(Vector3(0.50, 0.15, 6.80), Vector3(0.50, 0.15, 12.00))
	Input.action_press("move_forward")
	await _frames(90)
	Input.action_release("move_forward")
	var walked_out := _player.global_position.z > 7.90
	_ck(opened9 and armed9 and blocked9 and still_open and walked_out
			and _outcome_of("ev_door_slam") == "blocked_door_guard"
			and _started_count("ev_door_slam") == 0 and bool(_player.active)
			and _door_state_count("d_main_exit", "closed") == 0,
			"enemy: EN-I9 door guard defers the slam, door stays open, player not stuck")
	# [EN-I10] После самозакрытия дверь снова открывается реальной клавишей E —
	# прогресс не заблокирован; второй раз проявление не срабатывает (once, D-2);
	# d_service_exit проявление не затрагивает.
	await _reset_play()
	_game.set_chapter("part1")
	await _place(POS_VESTIBULE, DOOR_EXIT + Vector3(0.0, 1.2, 0.0))
	# После EN-I9 вход остался открыт. Восстанавливаем исходное положение.
	_find("d_main_exit").call("set_open_immediate", false)
	_door_log.clear()
	var opened10 := await _interact("d_main_exit")
	# Вариант А: запас на manifest.delay 1.6 с (§6.4), как в EN-I8.
	_set_presence(0.45)
	await _place(POS_VESTIBULE, Vector3.ZERO)
	var slammed10 := await _await_finished("ev_door_slam", 20.0)
	var door10 := _find("d_main_exit")
	var closed10 := door10 != null and not bool(door10.call("is_open"))
	var reopen := await _interact("d_main_exit")
	await _frames(30)
	var service := _find("d_service_exit")
	_ck(opened10 and slammed10 and closed10 and reopen
			and bool(door10.call("is_open")) and _emit_count("ev_door_slam") == 1
			and service != null and not bool(service.call("is_open"))
			and _door_state_count("d_service_exit", "open") == 0,
			"enemy: EN-I10 slammed door reopens by E, once held, service exit untouched")
	# [EN-I11] ev_computer_message (§6.2.4, B-7): Label3D на существующем экране
	# радиорубки (группа computer_screen — D-4/F18) показывает только «03:17», после
	# hold гаснет. Нового документа, находки, записи журнала или examinable нет:
	# Game.key_documents_total по-прежнему 0 (RK-15 не закрыт, B-6 не подменён).
	await _reset_play()
	var narrative := get_node_or_null("/root/NarrativeDB")
	var docs0 := (_game.found_key_documents as Dictionary).size()
	var journal0 := _journal.size()
	var doc_events0 := _docs.size()
	var total0 := int(_game.key_documents_total)
	var narrative0 := int(narrative.call("get_key_documents_total"))
	var interactables0 := get_tree().get_nodes_in_group("interactables").size()
	var armed11 := await _arm("ev_computer_message", "part2", POS_RADIO,
			{"presence": 0.60, "look": SCREEN_POS})
	var screen: Node3D = _enemy.get_screen()
	var hosts := get_tree().get_nodes_in_group("computer_screen")
	var shown := await _await_true(Callable(self, "_screen_shown"), 10.0)
	var text := _screen_text()
	var attached: bool = bool(screen.call("is_attached")) and screen.call("get_host") == hosts[0]
	# Лицевая поверхность монитора находится на локальной оси −Z.
	var label := screen.get_node("ScreenText") as Label3D
	var to_eye := _player.get_camera().global_position - label.global_position
	var front := label.global_basis.z.dot(to_eye) > 0.0 \
			and (label.global_position - screen.get_parent_node_3d().global_position).dot(to_eye) > 0.0
	var done11 := await _await_finished("ev_computer_message", 20.0)
	var hidden := not bool(_dbg()["screen_visible"])
	_ck(armed11 and shown and text == "03:17" and hosts.size() == 1 and attached and front
			and done11 and hidden and _outcome_of("ev_computer_message") == "seen"
			and _emit_count("ev_computer_message") == 1
			and (_game.found_key_documents as Dictionary).size() == docs0
			and _journal.size() == journal0 and _docs.size() == doc_events0
			and int(_game.key_documents_total) == total0 and total0 == 0
			and int(narrative.call("get_key_documents_total")) == narrative0
			and narrative0 == 3
			and get_tree().get_nodes_in_group("interactables").size() == interactables0,
			"enemy: EN-I11 screen shows only 03:17 on the world mesh, nothing collectable added")
	# [EN-I12] ev_radio_self_on (§6.2.5, kind observe): директор только наблюдает
	# каноническое radio_message_started — приёмник не включается, частота и
	# состояние RadioSystem не меняются, флаг однократности ставится.
	await _reset_play()
	# Вне своих глав (part3/finale) observe не срабатывает: в intro сигнала нет.
	var no_fire_intro := _emit_count("ev_radio_self_on") == 0
	_game.set_chapter("part3")
	# Подменная эмиссия radio_message_started не нужна: в part3 RadioSystem сама
	# включает приёмник и начинает каноническую реплику r_part3_maxim (radio.json:
	# trigger.chapter = part3, once, audio "" — тишина до W2.8). Директор обязан
	# только наблюдать её (§6.2.5), поэтому проверяется регистрация РЕАЛЬНОГО
	# канонического сигнала, а снимки состояния приёмника берутся после
	# авто-включения — дальше сравнивается, что observe ничего не меняет.
	var fired := await _await_event("ev_radio_self_on", 15.0)
	var on_canon := bool(_radio.is_on())
	var freq_canon := int(_radio.get_frequency())
	var flag: bool = _game.has_flag("enemy:ev_radio_self_on")
	_set_presence(0.40)
	await _await_true(Callable(self, "_not_suppressed"), 15.0)
	await _frames(30)
	var untouched: bool = bool(_radio.is_on()) == on_canon \
			and int(_radio.get_frequency()) == freq_canon \
			and not _radio.is_guarded()
	_ck(no_fire_intro and fired and flag and untouched
			and not bool(_dbg()["figure_visible"]) and not bool(_dbg()["screen_visible"])
			and _enemy.get_active_event() == "",
			"enemy: EN-I12 observe registers the canon without touching RadioSystem")
	# [EN-I13] Сквозное прохождение: одинаковый набор реальных действий (осмотр
	# duty_board, crew_photo, locker_note реальной клавишей E, смена главы) даёт
	# одинаковые факты партии с выключенным и включённым директором — проявления не
	# подменяют историю, квесты и журнал (R-W32-1: EV-I20/I21 не задеты).
	await _reset_play()
	_enemy.set_enabled_for_test(false)
	var off_run := await _story_script()
	await _reset_play()
	_enemy.set_enabled_for_test(true)
	var on_run := await _story_script()
	_ck(str(off_run) == str(on_run) and bool(on_run["board"]) and bool(on_run["photo"])
			and bool(on_run["note"]) and int(on_run["journal"]) > 0
			and int(_game.state) == int(GameScript.State.PLAYING),
			"enemy: EN-I13 same story facts with the director off and on")
	# [EN-I14] intercept (§7.5) как чистая функция и в живой партии: план строится от
	# двери архива, при dist < min_player_goal_distance 7.2 м проявление отложено,
	# после ухода игрока в дальний конец коридора — запускается.
	var plan_far: Dictionary = _enemy.get_intercept_plan("ev_finale_figure", POS_CORRIDOR_E)
	var plan_near: Dictionary = _enemy.get_intercept_plan("ev_finale_figure", POS_NEAR_ARCHIVE)
	var plan_fixed: Dictionary = _enemy.get_intercept_plan("ev_window_living", POS_CORRIDOR_E)
	var plan_unknown: Dictionary = _enemy.get_intercept_plan("ev_not_in_data", POS_CORRIDOR_E)
	await _reset_play()
	# Глава finale обязательна: ev_finale_figure входит в trigger.chapters только
	# финала (§6.2.6). Без неё событие вообще не кандидат, и «отсрочка при близком
	# игроке» была бы мнимой (проверялась бы пустота, а не §7.5).
	_game.set_chapter("finale")
	await _place(POS_NEAR_ARCHIVE, GOAL_ARCHIVE + Vector3(0.0, 1.2, 0.0))
	_set_presence(0.70)
	await _frames(40)
	var deferred := _emit_count("ev_finale_figure") == 0 and not _is_armed("ev_finale_figure")
	await _place(POS_CORRIDOR_E, LOOK_ARCHIVE)
	# После отсрочки кандидат получает policy.retry_delay 8 с (§5.3), а спад в покое
	# 0.045/с (§3.3) за это время уводит присутствие ниже порога climax 0.62
	# (floor[finale] = 0.50): уровень удерживается тест-хуком (§5.4) на время
	# ожидания, бюджет 20 с покрывает retry_delay + fade_in 1.0 с.
	var started14 := await _await_event_holding("ev_finale_figure", 20.0, 0.70)
	_ck(bool(plan_far.get("ok", false)) and not bool(plan_near.get("ok", true))
			and String(plan_near.get("reason", "")) == "player_too_close"
			and String(plan_fixed.get("reason", "")) == "not_intercept"
			and String(plan_unknown.get("reason", "")) == "unknown_event"
			and (plan_far["point"] as Vector3).distance_to(GOAL_ARCHIVE) > 3.19
			and (plan_far["point"] as Vector3).distance_to(GOAL_ARCHIVE) < 3.21
			and deferred and started14 and _enemy.get_active_event() == "ev_finale_figure",
			"enemy: EN-I14 intercept plan is pure, deferred when close, fires from afar")
	# [EN-I15] Финальная фигура стоит на отрезке «игрок → дверь архива» в 3.2 м от
	# цели (B-8 corridor_end, D-3 escalation_plus_flee): точка совпадает с планом,
	# коллинеарна направлению на игрока и ближе к игроку, чем к цели.
	var figure15: Node3D = _enemy.get_figure()
	var flat15 := Vector3(_player.global_position.x - GOAL_ARCHIVE.x, 0.0,
			_player.global_position.z - GOAL_ARCHIVE.z)
	var expected15: Vector3 = GOAL_ARCHIVE + flat15.normalized() * 3.2
	var to_player := flat15.normalized()
	var to_figure := (figure15.global_position - GOAL_ARCHIVE).normalized()
	var on_segment := to_figure.dot(to_player) > 0.999
	_ck(figure15.global_position.distance_to(expected15) < 0.02 and on_segment
			and figure15.global_position.distance_to(GOAL_ARCHIVE) < 3.3
			and figure15.global_position.distance_to(_player.global_position)
			< flat15.length() and String(LayoutScript.zone_at(figure15.global_position))
			== LayoutScript.ZONE_CORRIDOR and String(figure15.call("get_stance")) == "stand",
			"enemy: EN-I15 finale figure stands between the player and the archive door")
	# [EN-I18] Проход сквозь фигуру и открытие двери архива (§7.2: у фигуры нет
	# коллизии, она не блокирует прогресс). d_archive заперта до 04:00 и открывается
	# в главе finale штатной механикой двери (station_structure.gd:178).
	var at_figure := figure15.global_position + Vector3(0.0, 0.15, 0.0)
	await _place(at_figure, GOAL_ARCHIVE + Vector3(0.0, 1.2, 0.0))
	await _frames(10)
	var not_pushed := _player.global_position.distance_to(at_figure) < 0.35
	var door_archive := _find("d_archive")
	var unlocked := door_archive != null and String(door_archive.call("get_state_name")) \
			!= "locked"
	Input.action_press("run")
	Input.action_press("move_forward")
	# Замеряем достижение двери до того, как игрок её пробежит.
	for i in range(120):
		await get_tree().physics_frame
		if _player.global_position.distance_to(GOAL_ARCHIVE) < 1.5:
			break
	Input.action_release("move_forward")
	Input.action_release("run")
	var walked := _player.global_position.distance_to(GOAL_ARCHIVE) < 1.9
	var opened_archive := await _interact("d_archive")
	await _frames(24)
	var archive_open := door_archive != null and bool(door_archive.call("is_open"))
	_ck(not_pushed and unlocked and walked and opened_archive and archive_open
			and _door_state_count("d_archive", "open") == 1
			and int(_game.state) == int(GameScript.State.PLAYING),
			"enemy: EN-I18 player walks through the figure and opens d_archive")
	# [EN-I19] Проявление не наносит урона, не убивает, не перемещает игрока и не
	# захватывает ввод (§7.6, GDD §7: противник не атакует). Состояние партии и
	# захват мыши такие же, как до W3.2.
	var pos19 := _player.global_position
	var state19 := int(_game.state)
	var mouse19 := Input.mouse_mode
	await _frames(24)
	var idle19 := pos19.distance_to(_player.global_position) < 0.3
	Input.action_press("crouch")
	await _frames(6)
	var crouch19 := bool(_player.crouching)
	Input.action_release("crouch")
	await _frames(6)
	var move19 := int(_player.get_move_state()) == int(PlayerController.MoveState.IDLE)
	_ck(idle19 and int(_game.state) == state19 and state19 == int(GameScript.State.PLAYING)
			and Input.mouse_mode == mouse19 and bool(_player.active)
			and not get_tree().paused and crouch19 and move19
			and not _player.has_method("take_damage") and _player.get("health") == null
			and not _player.has_method("die"),
			"enemy: EN-I19 no damage, no death, no teleport, no input capture")


# --- Часть 2: сквозные прохождения (EN-P1/P2, EN-I13, EN-I16) ---

## Одинаковый набор реальных действий для EN-I13. Возвращает факты партии, которые
## не должны зависеть от того, работает директор проявлений или выключен.
func _story_script() -> Dictionary:
	await _reset_play()
	_game.set_chapter("part1")
	var board := await _interact("duty_board")
	_game.set_chapter("part2")
	var photo := await _interact("crew_photo")
	var note := await _interact("locker_note")
	return _story_snapshot(board, photo, note)


## Снимок фактов партии без следов проявлений (флаги enemy:* исключены: они и есть
## разница между прогонами, всё остальное обязано совпасть).
func _story_snapshot(board: bool, photo: bool, note: bool) -> Dictionary:
	var flags: Array = []
	for key: Variant in (_game.story_flags as Dictionary).keys():
		if not String(key).begins_with("enemy:"):
			flags.append(String(key))
	flags.sort()
	return {
		"board": board,
		"photo": photo,
		"note": note,
		"state": int(_game.state),
		"chapter": String(_game.chapter),
		"flags": flags,
		"journal": _journal.size(),
		"docs": _docs.size(),
		"quest": str(_quest.get_state()),
		"interactables": get_tree().get_nodes_in_group("interactables").size(),
	}


func _playthrough_tests() -> void:
	# [EN-P1] Две партии подряд в одной и той же реальной сцене: reset_for_new_-
	# playthrough() (§8.2) снимает однократные флаги, обнуляет счётчики на главу и
	# присутствие, возвращает DORMANT — и то же once-событие снова проходит весь
	# цикл фаз, а в журнале новой партии оно одно.
	await _reset_play()
	var armed_a := await _arm("ev_window_living", "part2", POS_LIVING,
			{"presence": 0.45, "look": LOOK_WINDOW, "flashlight": true})
	var done_a := await _await_finished("ev_window_living", 15.0)
	var fired_a: bool = _enemy.is_event_fired("ev_window_living")
	var hist_a := (_enemy.get_outcome_history() as Dictionary).size()
	var per_a := int((_dbg()["per_chapter"] as Dictionary).get("ev_window_living", -1))
	# Явный сброс партии (без _reset_play: проверяется сам API директора).
	_game.start_new_game()
	_enemy.reset_for_new_playthrough()
	_enemy_ids.clear()
	_en_started.clear()
	_en_finished.clear()
	_door_log.clear()
	await _frames(6)
	var cleared: bool = not _game.has_flag("enemy:ev_window_living") \
			and not _game.has_flag("enemy:seen:ev_window_living") \
			and not _enemy.is_event_fired("ev_window_living")
	var debug_b := _dbg()
	var dormant: bool = String(debug_b["phase"]) == "DORMANT" \
			and String(_enemy.get_active_event()) == "" \
			and (_enemy.get_outcome_history() as Dictionary).is_empty() \
			and int((debug_b["per_chapter"] as Dictionary).get("ev_window_living", -1)) == 0 \
			and is_equal_approx(float(debug_b["presence"]), 0.0) \
			and not bool(debug_b["figure_visible"]) and not bool(debug_b["screen_visible"])
	var armed_b := await _arm("ev_window_living", "part2", POS_LIVING,
			{"presence": 0.45, "look": LOOK_WINDOW, "flashlight": true})
	var done_b := await _await_finished("ev_window_living", 15.0)
	_ck(armed_a and done_a and fired_a and hist_a == 1 and per_a == 1
			and cleared and dormant and armed_b and done_b
			and _enemy.is_event_fired("ev_window_living")
			and _emit_count("ev_window_living") == 1
			and _outcome_of("ev_window_living") == "seen"
			and (_enemy.get_outcome_history() as Dictionary).size() == 1
			and int((_dbg()["per_chapter"] as Dictionary).get("ev_window_living", -1)) == 1
			and int(_game.state) == int(GameScript.State.PLAYING),
			"enemy: EN-P1 second playthrough in the same scene replays the once event")
	# [EN-P2] Контракт сохранения (§8.3, SaveSystem появится в W4.2): get_state/
	# set_state переносят только рабочие счётчики — прерванное проявление не
	# доигрывается, сцена начинается в DORMANT, присутствие не ниже floor главы, а
	# resync_after_restore пересчитывает счётчики по флагам enemy:<id>.
	await _reset_play()
	await _arm("ev_window_living", "part2", POS_LIVING,
			{"presence": 0.45, "look": LOOK_AWAY_LIVING, "flashlight": true})
	var active := await _await_phase("ACTIVE", 10.0)
	var saved: Dictionary = _enemy.get_state()
	var visible_before := bool(_dbg()["figure_visible"])
	_enemy.set_state(saved)
	# Сверяем сохранённое значение до первого тика естественного спада.
	var after := _dbg()
	var restored := String(after["phase"]) == "DORMANT" \
			and String(_enemy.get_active_event()) == "" \
			and not bool(after["figure_visible"]) \
			and is_equal_approx(float(after["presence"]), float(saved["presence"])) \
			and int((after["per_chapter"] as Dictionary).get("ev_window_living", -1)) \
			== int((saved["per_chapter"] as Dictionary).get("ev_window_living", 0))
	# Восстановление партии, в которой once-событие уже было: счётчик ставится из
	# флага, и проявление не повторяется.
	_game.set_flag("enemy:ev_window_living", true)
	_enemy.resync_after_restore()
	_enemy_ids.clear()
	await _frames(4)
	var per_resync := int((_dbg()["per_chapter"] as Dictionary).get("ev_window_living", -1))
	await _place(POS_LIVING, LOOK_WINDOW)
	_set_presence(0.60)
	await _frames(60)
	var no_refire: bool = _emit_count("ev_window_living") == 0 \
			and not _is_armed("ev_window_living") \
			and _enemy.get_active_event() == ""
	_ck(active and String(saved["phase"]) == "ACTIVE" and visible_before
			and restored and per_resync == 1 and no_refire
			and int(_game.state) == int(GameScript.State.PLAYING)
			and bool(_player.active),
			"enemy: EN-P2 state round-trip and resync keep the restored party consistent")


func _teardown_tests() -> void:
	# [EN-I17] Пробный запуск (§12.2) отделён от партии: без аргумента --enemy-probe
	# узел EnemyDirectorProbe не создаётся, директор в сцене ровно один, quit() не
	# вызывается, а отчёт в живой сцене такой же, как в headless-шаге CI.
	var report: Dictionary = _enemy.get_probe_report()
	var ids: Array = report.get("event_ids", []) as Array
	_ck(_named_left(["EnemyDirectorProbe"]) == 0 and _named_left(["EnemyDirector"]) == 1
			and bool(report.get("ok", false)) and int(report.get("events", -1)) == 8
			and ids.size() == 8 and int(report.get("audio_pending", -1)) == 8
			and not bool(report.get("fallback_used", true))
			and not bool(report.get("data_error", true))
			and bool(report.get("layout_ok", false))
			and bool(report.get("geometry_valid", false))
			and bool(report.get("policy_ok", false))
			and String(report.get("phase", "")) != ""
			and int(_game.state) == int(GameScript.State.PLAYING),
			"enemy: EN-I17 probe stays out of the party, live report is ok with 8 events")
	# [EN-I16] Освобождение сцены не оставляет узлов и подписок (R-W32-9): экран и
	# фигура — дети мира и директора, после free() их нет, а соединения шины
	# возвращаются к исходному числу.
	var before := _named_left(["Station", "Player", "EnemyDirector", "PresenceFigure",
			"ComputerScreen", "Manifestation"])
	await _main_free()
	var left := _named_left(["Station", "Player", "EnemyDirector", "PresenceFigure",
			"ComputerScreen", "Manifestation", "EnemyDirectorProbe"])
	_ck(before >= 4 and left == 0 and _enemy == null and _main == null
			and _conn_total() == _conns0,
			"enemy: EN-I16 freeing main.tscn leaves no enemy nodes and no bus leaks")
