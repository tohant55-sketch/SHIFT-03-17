class_name InteractionController
extends Node
## InteractionController — система взаимодействия от первого лица (W1.4).
## Луч из камеры игрока находит Interactable, проверяет дистанцию и блокировку,
## показывает подсказку через EventBus и выполняет действие по клавише E.
##
## Расширение новыми типами объектов не требует правок этого класса:
## достаточно наследника Interactable. Инвентарь (W1.6) подключается через
## set_item_provider()/set_item_consumer() — без переписывания системы.

signal focus_changed(target: Interactable)
signal interaction_performed(target: Interactable)
signal interaction_rejected(target: Interactable, reason: String)

@export var max_distance: float = 2.5
## Слои: 1 — геометрия (перекрывает луч), 2 — интерактивные объекты.
@export var ray_collision_mask: int = 3
@export var interact_action: String = "interact"

var _player: PlayerController
var _ray: RayCast3D
var _current: Interactable
var _item_provider: Callable
var _item_consumer: Callable
var _input_enabled: bool = true
var _last_prompt: String = ""

func _ready() -> void:
	add_to_group("interaction_controller")

## Подключение к игроку: включает его InteractionRay и настраивает слои.
func setup(player: PlayerController) -> void:
	_player = player
	if _player == null:
		return
	_ray = _player.get_interaction_ray()
	if _ray == null:
		return
	_ray.collision_mask = ray_collision_mask
	_ray.collide_with_areas = true
	_ray.collide_with_bodies = true
	_ray.target_position = Vector3(0, 0, -max_distance)
	_ray.enabled = true

## Дальность можно менять на ходу (настройки доступности, скриптовые сцены).
func set_max_distance(value: float) -> void:
	max_distance = clampf(value, 0.5, 6.0)
	if _ray:
		_ray.target_position = Vector3(0, 0, -max_distance)
	_set_focus(null)

func set_item_provider(provider: Callable) -> void:
	_item_provider = provider

func get_item_provider() -> Callable:
	return _item_provider

func set_item_consumer(consumer: Callable) -> void:
	_item_consumer = consumer

func consume_item(item_id: String) -> void:
	if _item_consumer.is_valid():
		_item_consumer.call(item_id)
		return
	var game := get_node_or_null("/root/Game")
	if game and game.has_method("set_flag"):
		game.set_flag("item:" + item_id, false)

## W1.6: расходование с результатом для атомарности interact(): true — предмет
## потрачен. Consumer инвентаря отвечает сам; без consumer — флаг-путь W1.4.
func consume_item_report(item_id: String) -> bool:
	if _item_consumer.is_valid():
		return bool(_item_consumer.call(item_id))
	var game := get_node_or_null("/root/Game")
	if game and game.has_method("has_flag") and game.has_flag("item:" + item_id):
		game.set_flag("item:" + item_id, false)
		var bus := get_node_or_null("/root/EventBus")
		if bus:
			bus.item_used.emit(item_id)
		return true
	return false

## Пока открыт осмотр предмета, ввод взаимодействия выключается.
func set_input_enabled(value: bool) -> void:
	_input_enabled = value
	if not value:
		_set_focus(null)

func get_current() -> Interactable:
	return _current

func get_ray() -> RayCast3D:
	return _ray

func _physics_process(_delta: float) -> void:
	if not _input_enabled:
		return
	_set_focus(_find_target())

## Луч + проверка дистанции. Стена перекрывает объект: луч бьёт в геометрию
## (слой 1), и интерактивный объект за ней не подсвечивается.
func _find_target() -> Interactable:
	if _ray == null or _player == null or not _ray.enabled:
		return null
	_ray.force_raycast_update()
	if not _ray.is_colliding():
		return null
	var target := resolve_interactable(_ray.get_collider())
	if target == null or not target.enabled:
		return null
	var hit := _ray.get_collision_point()
	var limit := minf(max_distance, target.get_interaction_distance())
	if _player.global_position.distance_to(hit) > limit + 0.05:
		return null
	if target.get_interaction_point().distance_to(_player.global_position) > limit + 1.0:
		return null
	return target

## Луч может попасть в тело объекта (дверное полотно, корпус предмета):
## поднимаемся по родителям до Interactable.
static func resolve_interactable(collider: Object) -> Interactable:
	var node := collider as Node
	while node != null:
		if node is Interactable:
			return node as Interactable
		node = node.get_parent()
	return null

func _set_focus(target: Interactable) -> void:
	if target == _current:
		return
	_current = target
	_last_prompt = ""
	focus_changed.emit(target)
	var bus := get_node_or_null("/root/EventBus")
	if bus == null:
		return
	if target == null:
		_last_prompt = ""
		bus.interactable_unfocused.emit()
	else:
		_emit_prompt(target)

func _emit_prompt(target: Interactable) -> void:
	var bus := get_node_or_null("/root/EventBus")
	if bus == null:
		return
	var prompt := target.get_prompt(_player)
	if prompt == _last_prompt:
		return
	_last_prompt = prompt
	bus.interactable_focused.emit(prompt)

func _unhandled_input(event: InputEvent) -> void:
	if not _input_enabled:
		return
	if event.is_action_pressed(interact_action):
		try_interact()
		get_viewport().set_input_as_handled()

## Публичный вход: используется и вводом, и тестами, и скриптовыми сценами.
func try_interact() -> bool:
	if not _input_enabled:
		return false
	var target := _current
	if target == null or not is_instance_valid(target):
		return false
	var reason := target.block_reason(_player)
	var bus := get_node_or_null("/root/EventBus")
	if reason != "":
		interaction_rejected.emit(target, reason)
		if bus:
			bus.interaction_blocked.emit(target.interactable_id, reason)
		return false
	if not target.interact(_player):
		return false
	_last_prompt = ""
	interaction_performed.emit(target)
	if bus:
		bus.interaction_performed.emit(target.interactable_id, target.action_verb)
	_emit_prompt(target)
	return true
