class_name Interactable
extends Area3D
## Interactable — базовый класс интерактивных объектов (W1.4).
## Определяется лучом из камеры игрока, проверяет дистанцию и блокировки,
## выполняет реальное действие в `_perform()`.
##
## Новый тип добавляется наследником: достаточно переопределить `_perform()`
## и при необходимости `get_prompt()`/`can_interact()`. Основную систему
## (InteractionController) менять не нужно.

signal interacted(actor: Node3D)
signal state_changed(state: String)

## Слово-действие в подсказке: «Открыть», «Осмотреть», «Включить».
@export var display_name: String = "Объект"
@export var action_verb: String = "Осмотреть"
## Индивидуальная дальность; итоговая = min(её, дальности контроллера).
@export var interaction_distance: float = 2.5
@export var locked: bool = false
@export var lock_reason: String = "Заперто"
## Предмет из будущего инвентаря (W1.6). Пусто — предмет не требуется.
@export var required_item_id: String = ""
@export var required_item_hint: String = "Нужен ключ"
@export var enabled: bool = true
## Идентификатор для событий и сохранений; по умолчанию имя узла.
@export var interactable_id: String = ""

func _ready() -> void:
	add_to_group("interactables")
	collision_layer = 2
	collision_mask = 0
	monitoring = true
	monitorable = true
	if interactable_id == "":
		interactable_id = String(name)

## Итоговая дальность взаимодействия с этим объектом.
func get_interaction_distance() -> float:
	return maxf(interaction_distance, 0.2)

## Точка, до которой меряется дистанция (центр объекта по умолчанию).
func get_interaction_point() -> Vector3:
	return global_position

func is_locked() -> bool:
	return locked

## Причина отказа: замок или отсутствие предмета. Пусто — можно взаимодействовать.
func block_reason(actor: Node3D) -> String:
	if not enabled:
		return "Не отзывается"
	if required_item_id != "" and not _actor_has_item(actor, required_item_id):
		return required_item_hint
	if locked:
		return lock_reason
	return ""

func can_interact(actor: Node3D) -> bool:
	return block_reason(actor) == ""

## Текст подсказки. Ненавязчивый: действие + объект, либо причина отказа.
func get_prompt(actor: Node3D) -> String:
	var reason := block_reason(actor)
	if reason != "":
		return reason
	return "%s: %s" % [action_verb, display_name]

## Возвращает true, если действие действительно выполнено.
## Атомарность (W1.6): требуемый предмет расходуется только ПОСЛЕ успешного
## действия; если действие или расходование не удались — взаимодействия нет.
func interact(actor: Node3D) -> bool:
	if not can_interact(actor):
		return false
	if not _perform(actor):
		return false
	if required_item_id != "" and not _try_consume_item(actor, required_item_id):
		return false
	interacted.emit(actor)
	return true

## Реальное действие. Переопределяется наследником; true — действие выполнено.
func _perform(_actor: Node3D) -> bool:
	push_warning("Interactable '%s': действие не задано" % interactable_id)
	return true

# --- Мост к будущему инвентарю (W1.6) ---

## Провайдер предметов задаёт InventorySystem через InteractionController.
## До W1.6 предметы живут в сюжетных флагах Game ("item:<id>") — это реальное
## состояние, а не заглушка: флаг ставится находкой и читается здесь.
func _item_provider(actor: Node3D) -> Callable:
	if actor and actor.has_method("get_item_provider"):
		return actor.get_item_provider()
	var controller := get_tree().get_first_node_in_group("interaction_controller")
	if controller and controller.has_method("get_item_provider"):
		return controller.get_item_provider()
	return Callable()

func _actor_has_item(actor: Node3D, item_id: String) -> bool:
	var provider := _item_provider(actor)
	if provider.is_valid():
		return bool(provider.call(item_id))
	var game := get_node_or_null("/root/Game")
	if game and game.has_method("has_flag"):
		return game.has_flag("item:" + item_id)
	return false

## W1.6: расходование с результатом. False — предмет НЕ потрачен.
## Путь инвентаря: consumer контроллера (InventorySystem.consume_item).
## Без контроллера — прежний флаг-путь W1.4 ("item:<id>"), поведение сохранено.
func _try_consume_item(_actor: Node3D, item_id: String) -> bool:
	var controller := get_tree().get_first_node_in_group("interaction_controller")
	if controller and controller.has_method("consume_item_report"):
		return bool(controller.consume_item_report(item_id))
	var game := get_node_or_null("/root/Game")
	if game and game.has_method("has_flag") and game.has_flag("item:" + item_id):
		game.set_flag("item:" + item_id, false)
		var bus := get_node_or_null("/root/EventBus")
		if bus:
			bus.item_used.emit(item_id)
		return true
	return false
