extends "res://tests/event_test_base.gd"
## Общая база двух модулей W3.2: test_enemy.gd (данные EN-D1..D15 и состояния
## EN-S1..S15) и test_enemy_scenes.gd (сквозные сцены EN-I1..I19 и прохождения
## EN-P1/P2). Матрица — docs/W3-2-PLAN.md §13.2–§13.4.
##
## База добавляет к event_test_base.gd (W3.1) только то, что нужно проявлениям:
## стенд директора на реальном мире, сборщики enemy_event / event_started /
## event_finished, детерминированную подготовку события (глава, зона, флаги,
## питание, фонарь, присутствие) и статический контроль запрещённых вызовов
## (§9.3, §9.4). Помощники W3.1 (_aim, _interact, _press, _await_flag,
## _await_true, _find) переиспользуются без изменений.
##
## Граница честности (headless): «видимость» проявления — это frustum + raycast +
## дистанция + свет (§7.1), а не пиксели; картинку доказывают кадры capture_enemy
## в CI (§12.3). Звука в проекте нет (W2.8), поэтому audio_cue — только данные.

const EnemyScript := preload("res://enemy/enemy_director.gd")
const DataScript := preload("res://enemy/enemy_data.gd")
const FlashScript := preload("res://systems/flashlight/flashlight_system.gd")
const LayoutScript := preload("res://world/station_layout.gd")

const ENEMY_PATH := "res://data/enemy_events.json"
const RADIO_PATH := "res://data/radio.json"
const PROJECT_PATH := "res://project.godot"
const ENEMY_DIR := "res://enemy/"
## Все модули системы (§11): статический контроль границ идёт по каждому файлу.
const ENEMY_FILES := ["enemy_director.gd", "enemy_data.gd", "enemy_context.gd",
		"enemy_manifestation.gd", "enemy_presence.gd", "enemy_probe.gd",
		"presence_figure.gd", "computer_screen.gd"]
## §9.3/§9.4 + запреты пользователя: этих вызовов в коде проявлений быть не
## должно. Токены подобраны так, что не задевают комментарии и собственные
## методы контракта (set_state/get_state у директора, has_any_collision у фигуры).
const FORBIDDEN_CALLS := ["power_on(", "power_off(", "toggle(", "guard_message(",
		"rearm_message(", "queue_message(", "set_chapter(", "advance_chapter(",
		"enter_decision(", "resolve_decision(", "NavigationAgent", "move_and_slide(",
		"apply_impulse(", "set_input_enabled(", "parse_input_event(", "action_press(",
		"take_damage", "kill(", "die(", "queue_free(", "StaticBody3D", "Input.",
		"AudioStreamPlayer", "OmniLight3D", "SpotLight3D", "DirectionalLight3D"]

## Точки стояния игрока: spawn-точки StationLayout и доказанные W3.1 AIM_SEEDS.
const POS_LIVING := Vector3(-7.00, 0.15, 4.50)
const POS_CORRIDOR := Vector3(0.00, 0.15, 0.00)
const POS_RADIO := Vector3(-7.40, 0.15, -4.50)
const POS_GENERATOR := Vector3(4.20, 0.15, -3.00)
const POS_VESTIBULE := Vector3(0.50, 0.15, 6.00)
const POS_YARD := Vector3(0.50, 0.15, 13.00)
## Точки проявлений (§6): считаются из данных, здесь — ожидаемые значения.
const FIG_WINDOW := Vector3(-13.00, 0.00, 4.50)
const FIG_STEPS := Vector3(-10.60, 0.00, 0.00)
const FIG_WITNESS := Vector3(10.60, 0.00, -2.60)
const FIG_WHISPER := Vector3(-7.00, 0.00, 1.40)
const GOAL_ARCHIVE := Vector3(-1.00, 0.00, -1.40)
const DOOR_EXIT := Vector3(0.50, 0.00, 7.80)
## Рост точки взгляда фигуры (PresenceFigure.VIEW_HEIGHT / VIEW_HEIGHT_WINDOW).
const EYE_STAND := 1.5
const EYE_WINDOW := 1.40
## Точки взгляда: LOOK_WINDOW — ровно на точку проявления за окном (notice §7.1
## проходит), LOOK_AWAY_* — в сторону от неё (frustum не находит фигуру, поэтому
## проявление завершается исходом unseen, §7.3 «потеря цели»).
const LOOK_WINDOW := Vector3(-13.00, 1.40, 4.50)
const LOOK_AWAY_LIVING := Vector3(-7.00, 0.15, 7.20)
const LOOK_AWAY_CORRIDOR := Vector3(9.00, 0.15, 0.00)
## Стояние в жилой зоне на 4.2 м от проёма d_living (min_spawn_distance 4.0 м):
## точка ev_corridor_whisper_wall — в самом проёме, ближе подходить нельзя (§7.2).
const POS_LIVING_CLOSE := Vector3(-7.00, 0.15, 5.60)

var _flashlight: Node
var _enemy_ids: Array = []
var _en_started: Array = []
var _en_finished: Array = []
## Журнал door_state_changed (контракт W1.4): EN-I8/I9/I10 проверяют, что дверь
## закрывается штатным close() самой двери, а не подменой состояния.
var _door_log: Array = []


# --- Привязка шины и сборщики проявлений ---

func _enemy_prepare(check: Callable) -> void:
	prepare(check)
	if _bus and not _bus.enemy_event.is_connected(_on_enemy_event):
		_bus.enemy_event.connect(_on_enemy_event)
	if _bus and not _bus.door_state_changed.is_connected(_on_door_state):
		_bus.door_state_changed.connect(_on_door_state)


func _on_door_state(door_id: String, state: String) -> void:
	_door_log.append([door_id, state])


func _door_state_count(door_id: String, state: String) -> int:
	var n := 0
	for entry: Variant in _door_log:
		var pair: Array = entry as Array
		if String(pair[0]) == door_id and String(pair[1]) == state:
			n += 1
	return n


func _on_enemy_event(event_id: String) -> void:
	_enemy_ids.append(event_id)


func _on_enemy_started(event_id: String) -> void:
	_en_started.append(event_id)


func _on_enemy_finished(event_id: String, outcome: String) -> void:
	_en_finished.append([event_id, outcome])


func _enemy_cleanup() -> void:
	if _bus and _bus.enemy_event.is_connected(_on_enemy_event):
		_bus.enemy_event.disconnect(_on_enemy_event)
	if _bus and _bus.door_state_changed.is_connected(_on_door_state):
		_bus.door_state_changed.disconnect(_on_door_state)
	_cleanup()

# --- Стенды ---

## Стенд без main.tscn: реальная станция, игрок, UI и фонарь собираются вручную
## (паттерн event_test_base._build_world() из W3.1), директор создаётся тестом.
## Нужен там, где проверяются состояния и данные, а не сюжет (§13.3).
func _enemy_world() -> void:
	_game.start_new_game()
	await _build_world()
	_flashlight = FlashScript.new()
	_flashlight.name = "Flashlight"
	add_child(_flashlight)
	_flashlight.setup(_player)
	_enemy = EnemyScript.new()
	_enemy.name = "EnemyDirector"
	add_child(_enemy)
	_enemy.setup(_player)
	_enemy_bind_signals()
	await _settle()


func _enemy_free() -> void:
	if _enemy != null and is_instance_valid(_enemy):
		if _enemy.event_started.is_connected(_on_enemy_started):
			_enemy.event_started.disconnect(_on_enemy_started)
		if _enemy.event_finished.is_connected(_on_enemy_finished):
			_enemy.event_finished.disconnect(_on_enemy_finished)
		# free() освобождает и дочерние узлы: PresenceFigure, ComputerScreen,
		# Manifestation — отдельных экземпляров проявлений не остаётся (§9.3).
		_enemy.free()
	_enemy = null
	if _flashlight != null and is_instance_valid(_flashlight):
		_flashlight.free()
	_flashlight = null
	_free_world()


## Сквозной стенд: реальная main.tscn (EN-I, EN-P). _bind_main() изолирует
## директора (§9.2, барьер 2), поэтому включение — явное и осознанное.
func _main_world(enable_enemy: bool) -> void:
	_main = MainScene.instantiate()
	add_child(_main)
	_bind_main()
	_enemy_bind_signals()
	if enable_enemy and _enemy != null:
		_enemy.set_enabled_for_test(true)
	await _settle()


## Локальные сигналы директора (§5.2) подключаются в ОБА стенда. _bind_main()
## только подменяет ссылку _enemy на узел из main.tscn, поэтому в сквозных тестах
## _en_started/_en_finished оставались пустыми: _await_finished() всегда уходил в
## таймаут (10–20 с на проверку, ~150 с бюджета шага CI), _started_count() был
## недостижим, а исход читался лишь через fallback get_outcome_history().
## Наблюдение исходов — часть стенда, а не ожидание теста: ничего не ослабляется.
func _enemy_bind_signals() -> void:
	if _enemy == null or not is_instance_valid(_enemy):
		return
	if not _enemy.event_started.is_connected(_on_enemy_started):
		_enemy.event_started.connect(_on_enemy_started)
	if not _enemy.event_finished.is_connected(_on_enemy_finished):
		_enemy.event_finished.connect(_on_enemy_finished)


func _enemy_unbind_signals() -> void:
	if _enemy == null or not is_instance_valid(_enemy):
		return
	if _enemy.event_started.is_connected(_on_enemy_started):
		_enemy.event_started.disconnect(_on_enemy_started)
	if _enemy.event_finished.is_connected(_on_enemy_finished):
		_enemy.event_finished.disconnect(_on_enemy_finished)


func _main_free() -> void:
	_enemy_unbind_signals()
	_unbind_main()
	if _main != null and is_instance_valid(_main):
		_main.free()
	_main = null
	await _frames(4)


## Фонарь ищется по группе: в main.tscn он живёт на креплении камеры игрока,
## в стенде — среди детей теста (group flashlight_system, W1.5).
func _flash() -> Node:
	if _flashlight != null and is_instance_valid(_flashlight):
		return _flashlight
	var nodes := get_tree().get_nodes_in_group("flashlight_system")
	if nodes.is_empty():
		return null
	return nodes[0]

# --- Доступ к данным и состоянию директора ---

func _make_data(file_path: String) -> RefCounted:
	var data: RefCounted = DataScript.new()
	data.load_file(file_path)
	return data


## Production-данные как словарь: мутации для EN-D14 делаются из настоящего файла,
## а не из придуманного образца — иначе валидатор проверялся бы на своих же допущениях.
func _data_dict() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ENEMY_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return _intify(parsed as Dictionary)


## JSON.parse_string приводит все числа к float, а валидатор (§4.2) требует int для
## schema_version, priority, max_per_chapter и window.index. Копия production-данных
## для test-only подмены возвращается с целыми типами: иначе мутация проверяла бы
## артефакт разбора JSON, а не схему данных.
func _intify(payload: Dictionary) -> Dictionary:
	if payload.has("schema_version"):
		payload["schema_version"] = int(payload["schema_version"])
	for entry: Variant in (payload.get("events", []) as Array):
		var ev := entry as Dictionary
		if ev.has("priority"):
			ev["priority"] = int(ev["priority"])
		if ev.has("max_per_chapter"):
			ev["max_per_chapter"] = int(ev["max_per_chapter"])
		var m := ev.get("manifest", {}) as Dictionary
		if m.has("window") and (m["window"] as Dictionary).has("index"):
			var w := m["window"] as Dictionary
			w["index"] = int(w["index"])
	return payload


## Индекс события в копии данных: мутации EN-D14/EN-S2 делаются по id, а не по
## позиции в файле — порядок событий в данных может меняться.
func _index_of(payload: Dictionary, event_id: String) -> int:
	var list: Array = payload.get("events", []) as Array
	for i: int in range(list.size()):
		if String((list[i] as Dictionary).get("id", "")) == event_id:
			return i
	return -1


## Диагностика провала (§5.4). Ожидания и исходы проверок не меняются: при провале
## дополнительно печатается фактический снимок — фаза, подавление и его причины,
## присутствие и floor, глава и зона, активное/вооружённое событие и стадия,
## счётчики, cooldown, исходы, геометрия фигуры и луч камеры, текст экрана. Без
## этого в CI видно только имя проверки (run 50542194660: 18 имён без фактов).
func _ck(cond: bool, test_name: String) -> void:
	if not cond:
		print("FAIL_CTX: " + test_name + " :: " + str(_fail_context()))
	super._ck(cond, test_name)


func _fail_context() -> Dictionary:
	var d := _dbg()
	var out: Dictionary = {
		"phase": d.get("phase", ""),
		"suppressed": d.get("suppressed", null),
		"reasons": d.get("suppress_reasons", []),
		"presence": d.get("presence", -1.0),
		"floor": d.get("floor", -1.0),
		"chapter": d.get("chapter", ""),
		"zone": d.get("player_zone", ""),
		"active": d.get("active_event", ""),
		"stage": d.get("active_stage", ""),
		"armed": d.get("armed_event", ""),
		"clock": d.get("clock", -1.0),
		"outcomes": d.get("outcome_history", {}),
		"per_chapter": d.get("per_chapter", {}),
		"cooldown": d.get("cooldown_remaining", {}),
		"fig_vis": d.get("figure_visible", null),
		"scr_vis": d.get("screen_visible", null),
		"scr_text": _screen_text(),
		"emitted": _enemy_ids.duplicate(),
		"finished": _en_finished.duplicate(),
		"data_error": d.get("data_error", null),
		"events": d.get("event_count", -1),
	}
	# Все обращения к стенд-специфичным методам — динамические и под has_method:
	# _ray_free() определён только в test_enemy_scenes.gd, и его статический вызов
	# из базы ронял компиляцию всей цепочки (run 51046846085: "Parse Error:
	# Function \"_ray_free()\" not found in base self" -> test_runner.gd не загружен,
	# 0 выполненных проверок).
	var view_point := Vector3.ZERO
	if _enemy != null:
		var fig_node: Node = _enemy.call("get_figure")
		if fig_node != null and is_instance_valid(fig_node) and fig_node is Node3D:
			var fig := fig_node as Node3D
			out["fig_pos"] = fig.global_position
			for method: Variant in ["get_view_point", "get_stance",
					"has_any_collision", "get_alpha"]:
				if fig.has_method(String(method)):
					out["fig_" + String(method)] = fig.call(String(method))
			if fig.has_method("get_view_point"):
				view_point = fig.call("get_view_point") as Vector3
	if _player != null and is_instance_valid(_player):
		out["player"] = _player.global_position
		if _player.has_method("get_move_state"):
			out["move_state"] = int(_player.call("get_move_state"))
		var cam_node: Node = _player.call("get_camera") \
				if _player.has_method("get_camera") else null
		if cam_node is Camera3D and is_instance_valid(cam_node) \
				and view_point != Vector3.ZERO:
			var cam := cam_node as Camera3D
			out["cam"] = cam.global_position
			out["dist_cam_fig"] = cam.global_position.distance_to(view_point)
			out["in_frustum"] = cam.is_position_in_frustum(view_point)
			if has_method("_ray_free"):
				out["ray_free"] = Callable(self, "_ray_free").call(
						cam.global_position, view_point)
	return out


## Подавление снято (§9.1): используется в сетапе там, где смена главы сама
## запускает каноническую реплику радио (part3, radio.json) и директор на это
## время подавлен — subtitle_visible / guarded_radio.
func _not_suppressed() -> bool:
	return _enemy != null and not bool(_enemy.call("is_suppressed"))


func _dbg() -> Dictionary:
	if _enemy == null:
		return {}
	return _enemy.get_debug() as Dictionary


func _phase() -> String:
	return String(_dbg().get("phase", ""))


func _figure_visible() -> bool:
	return bool(_dbg().get("figure_visible", false))


func _screen_text() -> String:
	if _enemy == null or _enemy.get_screen() == null:
		return ""
	return String(_enemy.get_screen().call("get_text"))


func _radio_ids() -> Dictionary:
	var out: Dictionary = {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(RADIO_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return out
	for entry: Variant in ((parsed as Dictionary).get("messages", []) as Array):
		if typeof(entry) == TYPE_DICTIONARY:
			out[String((entry as Dictionary).get("id", ""))] = true
	return out


func _windows_of(wall: String) -> Array:
	match wall:
		"north":
			return LayoutScript.WINDOWS_NORTH
		"south":
			return LayoutScript.WINDOWS_SOUTH
		"west":
			return LayoutScript.WINDOWS_WEST
		"east":
			return LayoutScript.WINDOWS_EAST
	return []


## Статический контроль границ: возвращает список "файл:строка:токен" для вызовов,
## запрещённых §9.3/§9.4 и пользователем. Комментарии не учитываются.
func _scan_forbidden() -> Array:
	var found: Array = []
	for entry: String in ENEMY_FILES:
		var path := ENEMY_DIR + entry
		if not FileAccess.file_exists(path):
			found.append(path + ":0:missing")
			continue
		var lines := FileAccess.get_file_as_string(path).split("\n")
		for i: int in range(lines.size()):
			var line := lines[i].strip_edges()
			if line.begins_with("#"):
				continue
			for token: String in FORBIDDEN_CALLS:
				if line.contains(token):
					found.append("%s:%d:%s" % [entry, i + 1, token])
	return found

# --- Детерминированная подготовка проявления (§13) ---

## Позиционирование игрока. Если указана точка взгляда — используется доказанный
## помощник W3.1 _aim() (доводка pitch камеры), иначе только телепорт позиции.
func _place(pos: Vector3, look: Vector3) -> void:
	if look == Vector3.ZERO:
		_player.velocity = Vector3.ZERO
		_player.global_position = pos
		await _frames(6)
		return
	await _aim(pos, look)


## Подготовка события: глава, позиция/зона игрока, флаги, питание, фонарь и
## присутствие задаются явно, затем директору дают кадры на оценку (§5.3).
## Возвращает true, если событие вооружено (ARMED) или уже активно (ACTIVE).
func _arm(event_id: String, chapter: String, pos: Vector3,
		opts: Dictionary = {}) -> bool:
	_game.set_chapter(chapter)
	for entry: Variant in (opts.get("flags", []) as Array):
		_game.set_flag(String(entry), true)
	if bool(opts.get("power_off", false)):
		_bus.power_state_changed.emit(false)
	if opts.has("flashlight"):
		var fl := _flash()
		if fl != null:
			if bool(opts["flashlight"]):
				fl.call("try_turn_on")
			else:
				fl.call("turn_off")
	await _place(pos, opts.get("look", Vector3.ZERO) as Vector3)
	if opts.has("presence"):
		_enemy.set_presence_for_test(float(opts["presence"]))
	await _frames(4)
	return _is_armed(event_id)


func _is_armed(event_id: String) -> bool:
	var d := _dbg()
	return String(d.get("armed_event", "")) == event_id \
			or String(d.get("active_event", "")) == event_id


## Сброс партии без пересоздания сцены: флаги и глава — Game.start_new_game(),
## рабочие счётчики — reset_for_new_playthrough() (§8.2). Визуальное состояние
## ламп при этом не восстанавливается (start_new_game чистит флаги без сигнала),
## но для триггеров важен сам флаг, а не свет: blackout_active() читает Game.
func _reset_play() -> void:
	_game.start_new_game()
	_journal.clear()
	_docs.clear()
	_enemy_ids.clear()
	_en_started.clear()
	_en_finished.clear()
	_door_log.clear()
	if _radio != null:
		_radio.reset_for_new_playthrough()
	_bus.power_state_changed.emit(true)
	var fl := _flash()
	if fl != null:
		fl.call("turn_off")
	if _enemy != null:
		_enemy.set_enabled_for_test(true)
		_enemy.reset_for_new_playthrough()
	await _frames(4)


func _set_presence(value: float) -> void:
	if _enemy != null:
		_enemy.set_presence_for_test(value)


func _got_event(event_id: String) -> bool:
	return _enemy_ids.has(event_id)


func _finished_of(event_id: String) -> bool:
	# event_finished фиксирует исход в начале fade_out. Ждём и освобождения слота.
	for entry: Variant in _en_finished:
		if String((entry as Array)[0]) == event_id:
			return not _active_is(event_id)
	return false


func _phase_is(phase: String) -> bool:
	return _phase() == phase


func _await_event(event_id: String, budget: float) -> bool:
	return await _await_true(Callable(self, "_got_event").bind(event_id), budget)


func _await_finished(event_id: String, budget: float) -> bool:
	return await _await_true(Callable(self, "_finished_of").bind(event_id), budget)


func _await_phase(phase: String, budget: float) -> bool:
	return await _await_true(Callable(self, "_phase_is").bind(phase), budget)


## Ожидание enemy_event (§5.2) с удержанием присутствия (test-only хук §5.4):
## нужно там, где ожидание длиннее запаса над порогом пула — policy.retry_delay
## 8 с после отсрочки (§5.3) или защищённая реплика радио 6 с (§9.1), во время
## которой директор подавлен, а спад в покое 0.045/с (§3.3) продолжает идти.
## Модель спада проверяется отдельно (EN-S5/EN-S6), ожидания не ослабляются.
## Ожидание N завершений проявления с удержанием присутствия (test-only хук §5.4).
## Повторяемые проявления идут через cooldown >= 20 с (§4.2), а спад в покое
## 0.045/с (§3.3) за это время уводит напряжение ниже порога пула: в партии его
## поддерживает поведение игрока, в проверке ЛИМИТА ПОВТОРОВ уровень задаётся
## явно, чтобы проверялся лимит, а не модель спада (её проверяют EN-S5/EN-S6).
## Длительность ожиданий и ожидаемые исходы не меняются.
func _await_event_holding(event_id: String, budget: float, presence: float) -> bool:
	Engine.time_scale = 4.0
	var waited := 0.0
	while waited < budget and not _got_event(event_id):
		_set_presence(presence)
		await _wait(0.5)
		waited += 0.5
	Engine.time_scale = 1.0
	return _got_event(event_id)


func _await_finished_holding(event_id: String, count: int, budget: float,
		presence: float) -> bool:
	Engine.time_scale = 4.0
	var waited := 0.0
	while waited < budget and _finished_count(event_id) < count:
		_set_presence(presence)
		await _wait(0.5)
		waited += 0.5
	Engine.time_scale = 1.0
	return _finished_count(event_id) >= count


## Последний исход события: сначала журнал локальных сигналов (точнее), затем
## get_outcome_history() директора (§5.4).
func _outcome_of(event_id: String) -> String:
	for i: int in range(_en_finished.size() - 1, -1, -1):
		var pair: Array = _en_finished[i] as Array
		if String(pair[0]) == event_id:
			return String(pair[1])
	if _enemy == null:
		return ""
	var hist: Dictionary = _enemy.get_outcome_history()
	return String(hist.get(event_id, ""))


func _emit_count(event_id: String) -> int:
	var n := 0
	for entry: Variant in _enemy_ids:
		if String(entry) == event_id:
			n += 1
	return n


func _finished_count(event_id: String) -> int:
	var n := 0
	for entry: Variant in _en_finished:
		if String((entry as Array)[0]) == event_id:
			n += 1
	return n


func _active_is(event_id: String) -> bool:
	if _enemy == null:
		return false
	return String(_enemy.get_active_event()) == event_id


func _started_count(event_id: String) -> int:
	var n := 0
	for entry: Variant in _en_started:
		if String(entry) == event_id:
			n += 1
	return n
