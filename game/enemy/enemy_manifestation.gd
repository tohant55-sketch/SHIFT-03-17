class_name EnemyManifestation
extends Node
## EnemyManifestation — одно текущее проявление: TRIGGERED → ACTIVE → FADE (§5.1).
## Вынесено из EnemyDirector ради лимита строк (§9.3) и единственной
## ответственности: директор выбирает ЧТО показать, manifestation показывает и
## снимает, сообщая исход сигналами. Узлов-дублей не создаёт: силуэт и экран
## принадлежат директору и передаются через bind() — они живут в дереве постоянно
## и только скрываются/показываются (§5.1, §9.3).
##
## Границы (§1.3, §9.3, §9.4): никаких вызовов RadioSystem/PuzzlePower/
## FlashlightSystem/Game.set_chapter, никакого урона и захвата ввода; дверь
## закрывается её же штатным close() (контракт W1.4), экран — существующий меш
## мира, найденный по группе (D-4).

signal active_started(event_id: String)
signal finished(event_id: String, outcome: String)
## Проявление полностью снято (fade_out завершён либо досрочный abort).
signal completed(event_id: String)

const ContextScript := preload("res://enemy/enemy_context.gd")

const STAGE_FADE_IN := "fade_in"
const STAGE_HOLD := "hold"
const STAGE_FADE_OUT := "fade_out"

const OUTCOME_SEEN := "seen"
const OUTCOME_UNSEEN := "unseen"
const OUTCOME_EXPIRED := "expired"
const OUTCOME_BLOCKED := "blocked_door_guard"
const OUTCOME_DATA_ERROR := "data_error"

var _ctx: EnemyContext
var _figure: Node3D
var _screen: Node3D
var _event: Dictionary = {}
var _point: Vector3 = Vector3.ZERO
var _view_distance: float = 12.0
var _stage: String = ""
var _stage_t: float = 0.0
var _seen: bool = false
var _emitted: bool = false
var _running: bool = false
## Проверка «не отпало ли условие проявления» (§7.3) — остаётся в директоре.
var _conditions: Callable
## Действие двери уже выполнено директором до входа в ACTIVE (guard проёма §6.4).
var _door_done: bool = false


func bind(ctx: EnemyContext, figure: Node3D, screen: Node3D) -> void:
	_ctx = ctx
	_figure = figure
	_screen = screen


func set_conditions_callable(cb: Callable) -> void:
	_conditions = cb


func is_running() -> bool:
	return _running


func get_stage() -> String:
	return _stage


func get_stage_time() -> float:
	return _stage_t


func get_point() -> Vector3:
	return _point


func get_event_id() -> String:
	return String(_event.get("id", ""))


func was_seen() -> bool:
	return _seen


## Запуск проявления (§5.1 TRIGGERED). point — уже проверенная директором точка.
func begin(event: Dictionary, point: Vector3, view_distance: float) -> void:
	_event = event
	_point = point
	_view_distance = view_distance
	_stage_t = 0.0
	_seen = false
	_emitted = false
	_door_done = false
	_running = true
	var kind := String(event.get("kind", ""))
	if kind == "door":
		# Полотно поворачивается штатным close()/open() (контракт W1.4): fade у
		# двери отсутствует, поэтому сразу ACTIVE — hold наблюдает за хлопоком.
		_door_done = _perform_door()
		if not _door_done:
			_fail_now(OUTCOME_EXPIRED)
			return
		_enter_active()
		return
	if kind == "computer":
		var host := _ctx.screen_host(String(_manifest().get("screen_group", "")))
		if host == null or not _screen.call("attach", host):
			_fail_now(OUTCOME_EXPIRED)
			return
		_screen.call("show_message", _manifest().get("lines", []) as Array)
	else:
		_figure.call("show_at", point, String(_manifest().get("stance", "stand")))
		var cam := _ctx.camera()
		if cam != null:
			_figure.call("face_toward", cam.global_position)
	_stage = STAGE_FADE_IN
	_apply_alpha(0.0)


func _manifest() -> Dictionary:
	return _event.get("manifest", {}) as Dictionary


func _notice_cfg() -> Dictionary:
	return _event.get("notice", {}) as Dictionary


## Движение фаз. Возвращает true, пока проявление идёт (исходы — сигналами).
func advance(delta: float) -> void:
	if not _running:
		return
	_stage_t += maxf(delta, 0.0)
	match _stage:
		STAGE_FADE_IN:
			var dur := float(_manifest().get("fade_in", 0.0))
			_apply_alpha(1.0 if dur <= 0.0 else clampf(_stage_t / dur, 0.0, 1.0))
			if _stage_t >= dur:
				_enter_active()
		STAGE_HOLD:
			_tick_hold()
		STAGE_FADE_OUT:
			var out := float(_manifest().get("fade_out", 0.0))
			var remain := 0.0 if out <= 0.0 else clampf(1.0 - _stage_t / out, 0.0, 1.0)
			_apply_alpha(remain)
			if _stage_t >= out:
				_complete()


func _enter_active() -> void:
	_stage = STAGE_HOLD
	_stage_t = 0.0
	_apply_alpha(1.0)
	if not _emitted:
		# §5.1: enemy_event(id) эмитируется ровно один раз за проявление —
		# эмитирует директор по сигналу active_started.
		_emitted = true
		active_started.emit(get_event_id())


func _tick_hold() -> void:
	var kind := String(_event.get("kind", ""))
	if kind == "figure" and _notice_now():
		_seen = true
		if not bool(_manifest().get("hold_while_seen", false)):
			# §6.2/§7.1: фигура исчезает, как только игрок её увидел.
			finished.emit(get_event_id(), OUTCOME_SEEN)
			_begin_fade_out()
			return
	elif kind == "computer" and _notice_now():
		_seen = true
	elif kind == "door" and _notice_now():
		_seen = true
	if _conditions.is_valid() and not bool(_conditions.call()):
		# §7.3: потеря цели — проявление снимается немедленно.
		_fail_now(OUTCOME_EXPIRED)
		return
	if _stage_t >= float(_manifest().get("hold", 0.0)):
		finished.emit(get_event_id(), OUTCOME_SEEN if _seen else OUTCOME_UNSEEN)
		_begin_fade_out()


func _begin_fade_out() -> void:
	_stage = STAGE_FADE_OUT
	_stage_t = 0.0


func _complete() -> void:
	_running = false
	_stage = ""
	_teardown()
	completed.emit(get_event_id())


## Досрочное снятие: исход уже сообщён (или сообщается здесь), узлы скрыты.
func _fail_now(outcome: String) -> void:
	_running = false
	_stage = ""
	_teardown()
	finished.emit(get_event_id(), outcome)
	completed.emit(get_event_id())


func abort(outcome: String) -> void:
	if not _running:
		return
	_fail_now(outcome)


func _teardown() -> void:
	# §7.4: возврат к исходному поведению — силуэт скрыт (alpha 0), экран погашен.
	# Закрытая дверь остаётся закрытой: это наблюдаемый факт мира, а не проявления.
	# is_instance_valid обязателен: экран при показе становится дочерним узлом меша
	# мира (ComputerScreen.attach), поэтому станция может освободить его раньше
	# директора — обращение к освобождённому узлу обрушило бы сцену (R-W32-9).
	if _figure != null and is_instance_valid(_figure):
		_figure.call("hide_now")
	if _screen != null and is_instance_valid(_screen):
		_screen.call("hide_now")


func _apply_alpha(value: float) -> void:
	var kind := String(_event.get("kind", ""))
	if kind == "computer":
		if _screen != null and is_instance_valid(_screen):
			_screen.call("set_alpha", value)
	elif kind == "figure":
		if _figure != null and is_instance_valid(_figure):
			_figure.call("set_alpha", value)


## §7.1: фигура замечена, если она в кадре, луч свободен, дистанция в пределе
## и условие света выполнено. Для экрана/двери свет не требуется: экран
## самоизлучающий (материал screen), хлопок двери виден и в темноте.
## Узел-исполнитель жив: экран живёт в мире (attach), фигура — у директора.
func _alive(node: Node3D) -> bool:
	return node != null and is_instance_valid(node)


func _notice_now() -> bool:
	var cam := _ctx.camera()
	if cam == null:
		return false
	var kind := String(_event.get("kind", ""))
	if kind == "figure" and not _alive(_figure):
		return false
	if kind == "computer" and not _alive(_screen):
		return false
	var target := _notice_point()
	if cam.global_position.distance_to(target) > _view_distance:
		return false
	var notice := _notice_cfg()
	if bool(notice.get("frustum", true)) and not cam.is_position_in_frustum(target):
		return false
	if bool(notice.get("raycast", true)) and not _ray_free(cam.global_position, target):
		return false
	if bool(notice.get("needs_light", false)) and not (_ctx.flashlight_on() or _ctx.lights_on()):
		return false
	return true


func _notice_point() -> Vector3:
	var kind := String(_event.get("kind", ""))
	if kind == "figure" and _alive(_figure):
		return _figure.call("get_view_point") as Vector3
	if kind == "computer" and _alive(_screen):
		return _screen.global_position
	# Дверь: центр проёма на высоте рукояти — точка, куда смотрит игрок.
	return _point + Vector3(0.0, 1.2, 0.0)


## Луч видимости: маска 1 (геометрия мира), тело игрока исключено — камера
## находится внутри его капсулы. У проявлений коллизии нет (§9.3), стекло окна —
## Kit.decor без StaticBody3D, поэтому «взгляд сквозь окно» физически корректен.
func _ray_free(from: Vector3, to: Vector3) -> bool:
	var cam := _ctx.camera()
	if cam == null:
		return false
	var space := cam.get_world_3d()
	if space == null:
		return false
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var p := _ctx.player()
	if p is CollisionObject3D:
		query.exclude = [(p as CollisionObject3D).get_rid()]
	return space.direct_space_state.intersect_ray(query).is_empty()


## Штатное действие двери (§6.4): идемпотентный close()/open() существующего
## Door, который сам эмитит door_state_changed (контракт W1.4).
func _perform_door() -> bool:
	var m := _manifest()
	var node := _ctx.door_node(String(m.get("door_id", "")))
	if node == null:
		push_warning("EnemyManifestation: дверь '%s' не найдена" % String(m.get("door_id", "")))
		return false
	var action := String(m.get("action", "close"))
	if not node.has_method(action):
		return false
	node.call(action)
	return _door_state_matches(node, action)


func _door_state_matches(node: Node3D, action: String) -> bool:
	if not node.has_method("get_state_name"):
		return false
	return String(node.call("get_state_name")) == ("closed" if action == "close" else "open")
