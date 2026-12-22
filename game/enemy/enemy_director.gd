class_name EnemyDirector
extends Node
## EnemyDirector — сцен-локальный директор проявлений «Неизвестного» (W3.2).
## Канон: GDD §6 (противник и система событий), §1.2 (напряжение без сражений),
## §1.3 (один противник, заранее подготовленные сценарии), §7 (появляется только
## в сюжетных моментах), §9.1–9.2 (ограниченное освещение, звуки за стенами).
##
## Что директор ДЕЛАЕТ: ведёт скаляр присутствия (напряжение смены), выбирает
## одно проявление по данным enemy_events.json, показывает его (силуэт / экран /
## штатное закрытие двери) и корректно снимает, фиксирует исход и однократность.
##
## Что директор НЕ ДЕЛАЕТ (границы §1.3, §9.3, §9.4, запрещены пользователем):
## - навигации и погони: NavigationAgent3D не используется, фигура не движется
##   к игроку; «преследование» = эскалация близости (§3.3) + intercept (§7.5);
## - урона, смерти, боевой системы, отталкивания, захвата ввода;
## - физической блокировки: у проявлений нет коллизии, двери/проходы/головоломки
##   не перекрываются (guard проёма §6.4 исключает защемление игрока);
## - нового сюжета и текстов: строки экрана приходят из данных (B-7 «03:17»);
## - управления радио, питанием, лампами, фонарём и главой: никаких вызовов
##   RadioSystem.power_*/toggle/guard_message, PuzzlePower.*, FlashlightSystem.*,
##   Game.set_chapter/advance_chapter (§9.3, §9.4);
## - production-fallback: ошибка данных → INACTIVE, проявлений нет вообще (§4.4).
##
## Порядок восстановления сохранения (§8.3, ARCHITECTURE §7): Game → QuestSystem
## → RadioSystem → PuzzlePower → EventSystem → EnemyDirector.resync_after_restore().

## Локальные сигналы директора (§5.2): started — проявление вошло в ACTIVE
## (ровно один раз), finished — проявление завершилось или было снято с исходом.
## enemy_event(id) уходит в EventBus (контракт W1.2), эти два — для тестов и
## будущей журналировки (W4.2), чтобы подписчики не зависели от autoload.
signal event_started(event_id: String)
signal event_finished(event_id: String, outcome: String)

enum Phase { INACTIVE, DORMANT, ARMED, TRIGGERED, ACTIVE, FADE, COOLDOWN }

const GameScript := preload("res://autoload/game.gd")
const PuzzleScript := preload("res://puzzles/puzzle_power.gd")
const FigureScript := preload("res://enemy/presence_figure.gd")
const ScreenScript := preload("res://enemy/computer_screen.gd")
const ManifestScript := preload("res://enemy/enemy_manifestation.gd")
const PresenceScript := preload("res://enemy/enemy_presence.gd")
const ProbeScript := preload("res://enemy/enemy_probe.gd")
const DataScript := preload("res://enemy/enemy_data.gd")
const ContextScript := preload("res://enemy/enemy_context.gd")

const DATA_PATH := "res://data/enemy_events.json"
const FLAG_PREFIX := "enemy:"
const SEEN_PREFIX := "enemy:seen:"
const SCREEN_GROUP_DEFAULT := "computer_screen"

const PHASE_NAMES := {
	Phase.INACTIVE: "INACTIVE",
	Phase.DORMANT: "DORMANT",
	Phase.ARMED: "ARMED",
	Phase.TRIGGERED: "TRIGGERED",
	Phase.ACTIVE: "ACTIVE",
	Phase.FADE: "FADE",
	Phase.COOLDOWN: "COOLDOWN",
}

## Исходы проявления (§5.2) — часть публичного API.
const OUTCOME_SEEN := "seen"
const OUTCOME_UNSEEN := "unseen"
const OUTCOME_EXPIRED := "expired"
const OUTCOME_SUPPRESSED := "suppressed"
const OUTCOME_BLOCKED := "blocked_door_guard"
const OUTCOME_DATA_ERROR := "data_error"
const OUTCOMES := [
	OUTCOME_SEEN, OUTCOME_UNSEEN, OUTCOME_EXPIRED,
	OUTCOME_SUPPRESSED, OUTCOME_BLOCKED, OUTCOME_DATA_ERROR,
]

# --- Данные (§4): загрузка, валидация и геометрия — в EnemyData ---
var _data_path: String = DATA_PATH
var _data: DataScript = DataScript.new()
var _ctx: ContextScript = ContextScript.new()
var _pres: PresenceScript = PresenceScript.new()

# --- Рабочее состояние (§3.3, §5.1) ---
var _enabled: bool = true
var _phase: Phase = Phase.INACTIVE
var _suppressed: bool = false
var _suppress_reasons: Array[String] = []
var _clock: float = 0.0
var _per_chapter: Dictionary = {}
var _cooldown_until: Dictionary = {}
var _outcome_history: Dictionary = {}
var _outcome_log: Array = []
var _active_event: String = ""
var _active_data: Dictionary = {}
var _active_point: Vector3 = Vector3.ZERO
var _armed_since: float = 0.0
var _completed_outcome: bool = false
## Снятие проявления извне (сброс/загрузка/ошибка данных): исходы не пишутся.
var _silent: bool = false
## kind door: наблюдение открытия двери (§6.4) — id события → время наблюдения.
var _door_observed: Dictionary = {}
## Вооружённый, но ещё не начатый кандидат (§5.1 ARMED).
var _armed_event: String = ""
var _armed_point: Vector3 = Vector3.ZERO
var _cooldown_id: String = ""
var _cooldown_end: float = 0.0

# --- Узлы и ссылки ---
var _figure: Node3D
var _screen: Node3D
var _manifestation: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_ctx.tree = get_tree()
	_load_data()
	_apply_data_result()
	_build_nodes()
	var bus := _ctx.autoload("EventBus")
	if bus:
		bus.chapter_changed.connect(_on_chapter)
		bus.door_state_changed.connect(_on_door_state)
		bus.power_state_changed.connect(_on_power_state)
		bus.story_flag_set.connect(_on_story_flag)
		bus.radio_message_started.connect(_on_radio_started)
		bus.radio_message_finished.connect(_on_radio_finished)
		bus.subtitle_requested.connect(_on_subtitle)
	_apply_floor()


## Явная передача игрока (паттерн InteractionController.setup / FlashlightSystem
## .setup из main.gd). Без неё директор находит PlayerController обходом дерева.
func setup(player: Node3D) -> void:
	_ctx.set_player(player)


func _build_nodes() -> void:
	# §5.1: узлы создаются один раз и переиспользуются — аллокаций в игровом
	# цикле нет (GDD §11.3, RK-10), дубли экземпляров невозможны (§9.3).
	if _figure == null:
		_figure = FigureScript.new()
		_figure.name = "PresenceFigure"
		add_child(_figure)
	if _screen == null:
		_screen = ScreenScript.new()
		_screen.name = "ComputerScreen"
		add_child(_screen)
	if _manifestation == null:
		_manifestation = ManifestScript.new()
		_manifestation.name = "Manifestation"
		add_child(_manifestation)
		_manifestation.call("bind", _ctx, _figure, _screen)
		_manifestation.call("set_conditions_callable", Callable(self, "_active_conditions_ok"))
		_manifestation.active_started.connect(_on_manifest_active)
		_manifestation.finished.connect(_on_manifest_finished)
		_manifestation.completed.connect(_on_manifest_completed)


func _process(delta: float) -> void:
	_clock += maxf(delta, 0.0)
	if not _enabled or _data.data_error or _data.events.is_empty():
		return
	_update_suppression()
	if _ctx.subtitle_left > 0.0:
		_ctx.subtitle_left = maxf(0.0, _ctx.subtitle_left - delta)
	_update_presence(delta)
	if _suppressed:
		# §5.1: поперечное состояние — фаза запоминается, таймеры не идут.
		_on_suppressed_tick()
		return
	if _active_event != "":
		_advance_active(delta)
		return
	_evaluate()


## Чтение файла данных (§4.3, §4.4): без fallback, ошибка → INACTIVE.
func _load_data() -> void:
	_data.path = _data_path
	_data.load_file(_data_path)
	_pres.configure(_data.presence_cfg)


## Данные валидны → DORMANT (§5.1); ошибка → INACTIVE и проявлений нет вообще.
func _apply_data_result() -> void:
	_pres.configure(_data.presence_cfg)
	if _data.data_error or not _data.valid:
		_phase = Phase.INACTIVE
		_active_event = ""
		_hide_all()
		return
	if _phase == Phase.INACTIVE:
		_phase = Phase.DORMANT
	_apply_floor()


## Test-only (§5.4): подмена источника данных. Production-путь не меняется.
func load_data_for_test(payload: Variant) -> void:
	_data.load_variant(payload)
	_apply_data_result()


func set_data_path_for_test(path: String) -> void:
	_data_path = path
	_load_data()
	_apply_data_result()


## Изоляция существующих сквозных тестов (§9.2): директор остаётся в дереве, но
## не оценивает триггеры и не ведёт присутствие. Существующие проверки при этом
## не меняются и не ослабляются.
func set_enabled_for_test(value: bool) -> void:
	_enabled = value
	if not value:
		_hide_all()


# --- Контекст мира и подавление (§7.1, §9.1) ---
# Доступ к дереву, autoload-слою и свету — в EnemyContext (только чтение мира).

## §9.1: полный список причин подавления. Пересчитывается по требованию, чтобы
## is_suppressed() оставался достоверным и на паузе (когда _process не идёт).
func _suppress_reasons_now() -> Array[String]:
	var out: Array[String] = []
	if _ctx.paused():
		out.append("tree_paused")
	if _ctx.autoload("Game") == null:
		out.append("no_game")
		return out
	var state := _ctx.state()
	if state != GameScript.State.PLAYING:
		out.append("state_%s" % _state_name(state))
	if _state_suppressed(state):
		out.append("suppress_state_%s" % _state_name(state))
	if bool(_data.policy.get("suppress_during_guarded_radio", false)) and _ctx.radio_guarded():
		out.append("guarded_radio")
	if bool(_data.policy.get("suppress_during_inspection", false)) and _ctx.inspect_open():
		out.append("inspection_open")
	if bool(_data.policy.get("suppress_during_subtitle", false)) and _ctx.subtitle_left > 0.0:
		out.append("subtitle_visible")
	return out


func _state_name(state: int) -> String:
	match state:
		GameScript.State.MAIN_MENU:
			return "MAIN_MENU"
		GameScript.State.PLAYING:
			return "PLAYING"
		GameScript.State.DECISION:
			return "DECISION"
		GameScript.State.ENDING:
			return "ENDING"
	return "UNKNOWN"


func _state_suppressed(state: int) -> bool:
	var states: Variant = _data.policy.get("suppress_states", [])
	if typeof(states) != TYPE_ARRAY:
		return false
	for entry: Variant in (states as Array):
		if String(entry) == _state_name(state):
			return true
	return false


func _update_suppression() -> void:
	_suppress_reasons = _suppress_reasons_now()
	_suppressed = not _suppress_reasons.is_empty()


func is_suppressed() -> bool:
	return not _suppress_reasons_now().is_empty()


## §5.1: SUPPRESSED — поперечное состояние. Таймеры не идут (фаза сохраняется и
## продолжается после снятия подавления, §8.1), а вооружённый, но ещё не
## начатый кандидат снимается с исходом suppressed (§7.3).
func _on_suppressed_tick() -> void:
	if _phase == Phase.ARMED and _armed_event != "":
		_disarm(OUTCOME_SUPPRESSED)
		return
	if _phase == Phase.DORMANT:
		return


# --- Присутствие (§3.3): модель в EnemyPresence, здесь только её входы ---

func _apply_floor() -> void:
	_pres.apply_floor(_ctx.chapter())


func get_presence() -> float:
	return _pres.value


## Test-only (§5.4): детерминированная установка напряжения смены. В игре
## присутствие меняется только по §3.3 (глава, поведение игрока, замеченность).
func set_presence_for_test(value: float) -> void:
	_pres.set_for_test(value)


func _update_presence(delta: float) -> void:
	_apply_floor()
	var unseen := _active_event != "" and not bool(_manifestation.call("was_seen")) \
			and String(_manifestation.call("get_stage")) != "fade_out"
	_pres.update(delta, _ctx.move_state(), unseen)
	_apply_floor()


# --- Сигналы мира (§6.4, §6.5, §9.1) ---

func _on_chapter(chapter_id: String, _clock_str: String) -> void:
	# §7.4: смена главы сбрасывает счётчики на главу, но не presence ниже floor.
	_per_chapter.clear()
	_door_observed.clear()
	if _active_event != "":
		var ev := _data.event_by_id(_active_event)
		var chapters: Array = (ev.get("trigger", {}) as Dictionary).get("chapters", [])
		if not chapters.has(chapter_id):
			_manifestation.call("abort", OUTCOME_EXPIRED)
	_apply_floor()


## Наблюдение открытия двери: вооружает kind door (§6.4) и даёт разовый прирост
## присутствия за открытую входную дверь (§3.3, канон part1 «не открывать»).
func _on_door_state(door_id: String, state: String) -> void:
	if state != "open":
		return
	if door_id == _ctx.exit_door_id():
		# §3.3: разовость прироста обеспечивает сама модель (exit_gain_used).
		_pres.add_exit_gain()
	for entry: Variant in _data.events_of_kind("door"):
		var ev := entry as Dictionary
		if String((ev.get("manifest", {}) as Dictionary).get("door_id", "")) == door_id:
			_door_observed[String(ev.get("id", ""))] = _clock


func _on_power_state(is_on: bool) -> void:
	_ctx.power_on = is_on


func _on_story_flag(flag: String, value: bool) -> void:
	if not value or flag != PuzzleScript.BLACKOUT_FLAG:
		return
	_pres.add_blackout_gain()


## kind observe (§6.5): поведение реализовано RadioSystem в W3.1, директор только
## фиксирует каноническое событие в едином реестре проявлений. Никаких вызовов
## power_on/toggle/guard_message (§1.3, §9.3).
func _on_radio_started(msg_id: String, _speaker: String, _text: String, _audio: String) -> void:
	_ctx.radio_window_id = msg_id
	for entry: Variant in _data.events_of_kind("observe"):
		var ev := entry as Dictionary
		var m := ev.get("manifest", {}) as Dictionary
		if String(m.get("observed_id", "")) != msg_id:
			continue
		if String(m.get("observed_signal", "")) != "radio_message_started":
			continue
		_fire_observe(ev)


func _on_radio_finished(_msg_id: String) -> void:
	_ctx.radio_window_id = ""
	_ctx.subtitle_left = 0.0


## Зеркало SubtitleLabel (§9.1): та же строка и та же длительность, поэтому
## подавление совпадает с реальной видимостью субтитра без обхода дерева.
func _on_subtitle(_speaker: String, _text: String, duration: float) -> void:
	_ctx.subtitle_left = maxf(duration, 0.0)


func _fire_observe(ev: Dictionary) -> void:
	var eid := String(ev.get("id", ""))
	if eid == "" or is_event_fired(eid):
		return
	var chapters: Array = (ev.get("trigger", {}) as Dictionary).get("chapters", [])
	if not chapters.has(_ctx.chapter()):
		return
	# D-2: однократность живёт в Game.story_flags, собственного реестра нет (§3.4).
	_ctx.set_flag(String(ev.get("story_flag", "")), true)
	_record_outcome(eid, OUTCOME_SEEN)
	_emit_event(eid)
	event_started.emit(eid)
	event_finished.emit(eid, OUTCOME_SEEN)


# --- Выбор события (§5.3) ---

func _evaluate() -> void:
	if _phase == Phase.COOLDOWN:
		if _clock >= _cooldown_end:
			_phase = Phase.DORMANT
			_cooldown_id = ""
		return
	if _phase == Phase.ARMED:
		_progress_armed()
		return
	_phase = Phase.DORMANT
	var list := _candidates()
	if list.is_empty():
		return
	_arm(list[0] as Dictionary)


## Рантайм-факты для сверки триггеров: передаются словарём, чтобы проверка
## оставалась в слое данных и не тянула состояние директора по ссылкам.
func _runtime_facts() -> Dictionary:
	return {
		"clock": _clock,
		"per_chapter": _per_chapter,
		"cooldown_until": _cooldown_until,
		"door_observed": _door_observed,
	}


## Кандидаты в детерминированном порядке: priority (0 — высший), затем позиция в
## данных (§5.3 п.5). sort_custom не гарантирует устойчивость, поэтому индекс
## входит в ключ сравнения — результат воспроизводим от кадра к кадру.
func _candidates() -> Array:
	var pairs: Array = []
	var idx := 0
	for entry: Variant in _data.events:
		var ev := entry as Dictionary
		if String(ev.get("kind", "")) == "observe":
			# observe не занимает слот проявления: его ведёт сигнал (§6.5).
			idx += 1
			continue
		if _data.trigger_ok(ev, _ctx, _runtime_facts(), _pres):
			pairs.append([int(ev.get("priority", 99)), idx, ev])
		idx += 1
	pairs.sort_custom(func(a: Array, b: Array) -> bool:
		if int(a[0]) != int(b[0]):
			return int(a[0]) < int(b[0])
		return int(a[1]) < int(b[1]))
	var out: Array = []
	for pair: Variant in pairs:
		out.append((pair as Array)[2])
	return out


func _arm(ev: Dictionary) -> void:
	var eid := String(ev.get("id", ""))
	_armed_event = eid
	_armed_point = Vector3.ZERO
	_armed_since = _clock
	_phase = Phase.ARMED
	if String(ev.get("kind", "")) in ["door", "computer"]:
		_progress_armed()
		return
	var resolved := _resolve_event_point(ev)
	if not bool(resolved.get("ok", false)):
		_disarm(OUTCOME_EXPIRED)
		return
	_armed_point = resolved.get("point", Vector3.ZERO) as Vector3
	_progress_armed()


## Условия проявления (§5.1 ARMED): дистанция, видимость точки, guard проёма.
func _progress_armed() -> void:
	if _armed_event == "":
		_phase = Phase.DORMANT
		return
	var ev := _data.event_by_id(_armed_event)
	if ev.is_empty():
		_disarm(OUTCOME_DATA_ERROR)
		return
	if not _data.trigger_ok(ev, _ctx, _runtime_facts(), _pres):
		# Условие отпало до начала проявления (§7.3): тихо снимаем кандидата.
		_disarm("")
		return
	match String(ev.get("kind", "")):
		"door":
			_progress_armed_door(ev)
		"computer":
			_progress_armed_computer(ev)
		_:
			_progress_armed_figure(ev)


func _progress_armed_door(ev: Dictionary) -> void:
	var m := ev.get("manifest", {}) as Dictionary
	var center := _data.doorway_center_by_id(String(m.get("door_id", "")))
	_armed_point = center
	var p := _ctx.player()
	var guard := float(_data.policy.get("door_guard_distance", 1.1))
	if p != null and p.global_position.distance_to(center) < guard:
		# §6.4: игрок в проёме — закрытие откладывается (полотно StaticBody3D,
		# защемление недопустимо, GDD §15 п.10).
		var timeout := float(_data.policy.get("door_guard_timeout", 3.0))
		if _clock - _armed_since >= timeout:
			_disarm(OUTCOME_BLOCKED)
		return
	_start(ev)


func _progress_armed_computer(ev: Dictionary) -> void:
	var group := String((ev.get("manifest", {}) as Dictionary)
			.get("screen_group", SCREEN_GROUP_DEFAULT))
	var host := _ctx.screen_host(group)
	if host != null:
		_armed_point = host.global_position
	if host == null:
		# Экрана в мире нет (F18/D-4): проявление откладывается, текст «в воздухе»
		# не рисуется — production-fallback отсутствует (§4.4).
		_disarm(OUTCOME_EXPIRED)
		return
	_start(ev)


func _progress_armed_figure(ev: Dictionary) -> void:
	var p := _ctx.player()
	if p == null:
		return
	var resolved := _resolve_event_point(ev)
	if not bool(resolved.get("ok", false)):
		_disarm(OUTCOME_EXPIRED)
		return
	_armed_point = resolved.get("point", Vector3.ZERO) as Vector3
	var dist := p.global_position.distance_to(_armed_point)
	var min_spawn := float(_data.policy.get("min_spawn_distance", 4.0))
	var view := _view_distance(ev)
	if dist < min_spawn or dist > view:
		# Не состоялось: исход не пишется, повтор — после policy.retry_delay.
		_disarm("")
		return
	_start(ev)


## §7.5: intercept — чистая функция (данные + позиция игрока), без навигации.
## Публична для EN-S15: детерминизм, коллинеарность, зона коридора.
func get_intercept_plan(event_id: String, player_pos: Vector3) -> Dictionary:
	var ev := _data.event_by_id(event_id)
	if ev.is_empty():
		return {"ok": false, "reason": "unknown_event"}
	var m := ev.get("manifest", {}) as Dictionary
	var ic := m.get("intercept", {}) as Dictionary
	if ic.is_empty():
		return {"ok": false, "reason": "not_intercept"}
	return _data.intercept_plan(String(ic.get("goal_door", "")),
			float(ic.get("standoff", 0.0)),
			float(ic.get("min_player_goal_distance", 0.0)), player_pos)


## Точка проявления в рантайме: intercept (§7.5) либо фиксированная (§4.3).
func _resolve_event_point(ev: Dictionary) -> Dictionary:
	var m := ev.get("manifest", {}) as Dictionary
	if String(m.get("placement", "fixed")) == "intercept":
		var p := _ctx.player()
		if p == null:
			return {"ok": false, "reason": "no_player"}
		return get_intercept_plan(String(ev.get("id", "")), p.global_position)
	return _data.resolve_static_point(m)


func _view_distance(ev: Dictionary) -> float:
	var m := ev.get("manifest", {}) as Dictionary
	if m.has("view_distance"):
		return float(m["view_distance"])
	return float(_data.policy.get("max_view_distance", 12.0))


# --- Фазы проявления (§5.1) ---

func _start(ev: Dictionary) -> void:
	var eid := String(ev.get("id", ""))
	_active_event = eid
	_active_data = ev
	_active_point = _armed_point
	_completed_outcome = false
	_phase = Phase.TRIGGERED
	_armed_event = ""
	_manifestation.call("begin", ev, _armed_point, _view_distance(ev))


func _advance_active(delta: float) -> void:
	# Переходы фаз идут сигналами проявления: active_started → ACTIVE,
	# finished → FADE, completed → COOLDOWN/DORMANT. Рекурсии нет (§3.4).
	_manifestation.call("advance", delta)


func _on_manifest_active(event_id: String) -> void:
	_phase = Phase.ACTIVE
	_emit_event(event_id)
	event_started.emit(event_id)
	var ev := _data.event_by_id(event_id)
	if bool(ev.get("once", false)):
		# D-2: однократность — в Game.story_flags; собственного реестра нет (§3.4).
		_ctx.set_flag(String(ev.get("story_flag", "")), true)


## §7.3: условия проявления проверяются и во время ACTIVE — потеря цели снимает
## проявление немедленно. Проверка отдаётся проявлению как Callable.
func _active_conditions_ok() -> bool:
	if _active_event == "":
		return false
	var ev := _data.event_by_id(_active_event)
	if ev.is_empty():
		return false
	var t := ev.get("trigger", {}) as Dictionary
	if not (t.get("chapters", []) as Array).has(_ctx.chapter()):
		return false
	var zone := _ctx.player_zone()
	if t.has("player_zone") and zone != String(t["player_zone"]):
		return false
	if t.has("player_zone_not") and zone == String(t["player_zone_not"]):
		return false
	if not _data.requires_ok(t, _ctx):
		return false
	if String(_manifestation.call("get_stage")) == "fade_out":
		# Снятие проявления не прерывается: иначе силуэт «щелчком» исчезнет (§10.2).
		return true
	if String(ev.get("kind", "")) == "figure":
		var p := _ctx.player()
		if p == null:
			return false
		var point: Vector3 = _manifestation.call("get_point")
		if p.global_position.distance_to(point) > _view_distance(ev):
			return false
	return true


func _on_manifest_finished(event_id: String, outcome: String) -> void:
	if _silent:
		return
	_phase = Phase.FADE
	_completed_outcome = outcome == OUTCOME_SEEN or outcome == OUTCOME_UNSEEN
	_record_outcome(event_id, outcome)
	if _completed_outcome:
		# §7.3: счётчик на главу растёт только у состоявшегося проявления.
		_per_chapter[event_id] = int(_per_chapter.get(event_id, 0)) + 1
	_door_observed.erase(event_id)
	event_finished.emit(event_id, outcome)


func _on_manifest_completed(event_id: String) -> void:
	if _silent:
		return
	_active_event = ""
	_active_data = {}
	var cd := _retry_delay()
	if _completed_outcome:
		cd = float(_data.event_by_id(event_id).get("cooldown", 0.0))
	_cooldown_until[event_id] = _clock + cd
	_cooldown_id = event_id
	_cooldown_end = _clock + cd
	_phase = Phase.COOLDOWN if cd > 0.0 else Phase.DORMANT


func _retry_delay() -> float:
	return float(_data.policy.get("retry_delay", 8.0))


## Снятие вооружённого, но не начатого кандидата (§5.1 ARMED → DORMANT).
## outcome == "" — тихая отсрочка (условия не выполнены, проявления не было).
func _disarm(outcome: String) -> void:
	var eid := _armed_event
	_armed_event = ""
	_armed_point = Vector3.ZERO
	_phase = Phase.DORMANT
	if eid == "":
		return
	if outcome != "":
		_record_outcome(eid, outcome)
		event_finished.emit(eid, outcome)
	_cooldown_until[eid] = _clock + _retry_delay()


func _hide_all() -> void:
	_teardown_silent()


## Снятие узлов БЕЗ записи исходов, счётчиков и cooldown: используется там, где
## проявление не «закончилось», а отменено извне — ошибка данных, новая игра,
## восстановление сохранения (§8.2, §8.3: загрузка не «доигрывает» проявление).
func _teardown_silent() -> void:
	_silent = true
	if _manifestation != null and bool(_manifestation.call("is_running")):
		_manifestation.call("abort", OUTCOME_EXPIRED)
	_silent = false
	_active_event = ""
	_active_data = {}
	_armed_event = ""
	_armed_point = Vector3.ZERO
	# is_instance_valid: экран при показе становится дочерним узлом меша мира
	# (ComputerScreen.attach), поэтому мир может освободить его раньше директора.
	if _figure != null and is_instance_valid(_figure):
		_figure.call("hide_now")
	if _screen != null and is_instance_valid(_screen):
		_screen.call("hide_now")


func _record_outcome(event_id: String, outcome: String) -> void:
	if event_id == "" or _silent:
		return
	_outcome_history[event_id] = outcome
	_outcome_log.append({
		"id": event_id,
		"outcome": outcome,
		"chapter": _ctx.chapter(),
		"clock": _clock,
		"presence": _pres.value,
	})
	if outcome == OUTCOME_SEEN:
		# §7.1: «он знает, что ты его видел» — факт для нарратива и W4.2.
		_ctx.set_flag(SEEN_PREFIX + event_id, true)
		_pres.add_seen_gain(event_id)


func _emit_event(event_id: String) -> void:
	var bus := _ctx.autoload("EventBus")
	if bus != null:
		bus.call("emit_signal", "enemy_event", event_id)


# --- Read-only API и тест-хуки (§5.4) ---

func get_state_name() -> String:
	# SUPPRESSED — поперечное состояние (§5.1): наблюдатель видит его вместо фазы,
	# сама фаза при этом запоминается и продолжается после снятия подавления (§8.1).
	return "SUPPRESSED" if is_suppressed() else _phase_name()


func _phase_name() -> String:
	return String(PHASE_NAMES.get(_phase, "INACTIVE"))


func get_active_event() -> String:
	return _active_event


func get_event_ids() -> Array:
	var out: Array = []
	for entry: Variant in _data.events:
		out.append(String((entry as Dictionary).get("id", "")))
	return out


## Однократность — по Game.story_flags (D-2), не по собственному реестру (§3.4).
func is_event_fired(event_id: String) -> bool:
	return _ctx.has_flag(FLAG_PREFIX + event_id)


## id → последний исход (§5.2, §5.4).
func get_outcome_history() -> Dictionary:
	return _outcome_history.duplicate()


func get_figure() -> Node3D:
	return _figure


func get_screen() -> Node3D:
	return _screen


## Отладочный снимок: всё, что нужно тестам (§13) и инструменту съёмки
## (tools/capture_enemy.gd), одним словарём — вместо десятка отдельных геттеров.
func get_debug() -> Dictionary:
	var per_chapter: Dictionary = {}
	var cooldowns: Dictionary = {}
	for entry: Variant in _data.events:
		var eid := String((entry as Dictionary).get("id", ""))
		per_chapter[eid] = int(_per_chapter.get(eid, 0))
		cooldowns[eid] = maxf(0.0, float(_cooldown_until.get(eid, 0.0)) - _clock)
	# Причины подавления — актуальным пересчётом, а не кешем последнего кадра:
	# узел PAUSABLE (EN-I1, §3.4) на паузе дерева не обрабатывается, поэтому кеш
	# не содержит "tree_paused", тогда как is_suppressed() его возвращает. Снимок
	# обязан отражать реальность (§5.4/§13), таймеры при этом заморожены (§8.1).
	var reasons_now := _suppress_reasons_now()
	return {
		"enabled": _enabled,
		"phase": _phase_name(),
		"state_name": get_state_name(),
		"suppressed": not reasons_now.is_empty(),
		"suppress_reasons": reasons_now,
		"presence": _pres.value,
		"floor": _pres.floor_for(_ctx.chapter()),
		"chapter": _ctx.chapter(),
		"player_zone": _ctx.player_zone(),
		"clock": _clock,
		"active_event": _active_event,
		"active_stage": String(_manifestation.call("get_stage")) if _manifestation else "",
		"active_point": _active_point,
		"active_seen": bool(_manifestation.call("was_seen")) if _manifestation else false,
		"armed_event": _armed_event,
		"per_chapter": per_chapter,
		"cooldown_remaining": cooldowns,
		"outcome_history": _outcome_history.duplicate(),
		"outcome_log": _outcome_log.duplicate(true),
		"data_source": _data.source,
		"data_error": _data.data_error,
		"data_errors": _data.errors.duplicate(),
		"missing_required": _data.missing_required.duplicate(),
		"schema": _data.schema_version,
		"event_count": _data.events.size(),
		"door_observed": _door_observed.duplicate(),
		"power_on": _ctx.power_on,
		"blackout_active": _ctx.blackout_active(),
		"flashlight_on": _ctx.flashlight_on(),
		"figure_visible": bool(_figure.call("is_figure_visible")) if _figure else false,
		"screen_visible": bool(_screen.call("is_text_visible")) if _screen else false,
	}


func get_probe_report() -> Dictionary:
	var report: Dictionary = ProbeScript.build(_data, _ctx)
	report["phase"] = _phase_name()
	report["presence_value"] = _pres.value
	return report


# --- Перезапуск и сохранения (§8.2, §8.3) ---

## Новая игра (§8.2, образец RadioSystem::reset_for_new_playthrough). Флаги
## enemy:* сбрасывает сам Game.start_new_game(), поэтому вторая партия
## воспроизводит однократные проявления заново (симптом F16 закрыт превентивно).
func reset_for_new_playthrough() -> void:
	_hide_all()
	_pres.reset()
	_clock = 0.0
	_per_chapter.clear()
	_cooldown_until.clear()
	_cooldown_id = ""
	_cooldown_end = 0.0
	_outcome_history.clear()
	_outcome_log.clear()
	_door_observed.clear()
	_active_event = ""
	_active_data = {}
	_armed_event = ""
	_ctx.power_on = true
	_ctx.subtitle_left = 0.0
	_ctx.radio_window_id = ""
	_phase = Phase.INACTIVE if _data.data_error else Phase.DORMANT
	_apply_floor()


## Контракт SaveSystem W4.2 (§8.3): только рабочие счётчики, без запуска
## проявлений и без эмиссии enemy_event.
func get_state() -> Dictionary:
	return {
		"presence": _pres.value,
		"per_chapter": _per_chapter.duplicate(true),
		"phase": _phase_name(),
		"active_event": _active_event,
	}


func set_state(payload: Dictionary) -> void:
	if typeof(payload) != TYPE_DICTIONARY:
		return
	_hide_all()
	_pres.set_for_test(float(payload.get("presence", 0.0)))
	_per_chapter.clear()
	var saved: Variant = payload.get("per_chapter", {})
	if typeof(saved) == TYPE_DICTIONARY:
		for key: Variant in (saved as Dictionary).keys():
			_per_chapter[String(key)] = int((saved as Dictionary)[key])
	_active_event = ""
	_active_data = {}
	_armed_event = ""
	_door_observed.clear()
	# §8.3: сцена после загрузки начинается в DORMANT; прерванное проявление
	# не «доигрывается». INACTIVE сохраняется только при ошибке данных.
	_phase = Phase.INACTIVE if _data.data_error else Phase.DORMANT
	_apply_floor()


## Последний шаг порядка восстановления (ARCHITECTURE §7): Game → QuestSystem →
## RadioSystem → PuzzlePower → EventSystem → EnemyDirector.
func resync_after_restore() -> void:
	_hide_all()
	_door_observed.clear()
	_cooldown_until.clear()
	_cooldown_id = ""
	_cooldown_end = 0.0
	# §8.3: счётчики на главу пересчитываются по уже установленным флагам
	# enemy:<id>, чтобы восстановленная партия не повторила сюжетные проявления.
	_per_chapter.clear()
	for entry: Variant in _data.events:
		var ev := entry as Dictionary
		var eid := String(ev.get("id", ""))
		if bool(ev.get("once", false)) and is_event_fired(eid):
			_per_chapter[eid] = int(ev.get("max_per_chapter", 1))
	_phase = Phase.INACTIVE if _data.data_error else Phase.DORMANT
	_apply_floor()
