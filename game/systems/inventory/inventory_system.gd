class_name InventorySystem
extends Node
## InventorySystem — единый источник состояния предметов (W1.6).
## Подключение к W1.4 без правок ядра: InteractionController получает
## set_item_provider(has_item) и set_item_consumer(consume_item);
## Interactable.required_item_id gating работает через provider.
## События: EventBus.item_added / item_used (контракты W1.1).
## Батареи (W1.5) и документы (W1.4) здесь не хранятся.
## Глобальный Game.get_state() не изменяется: состояние инвентаря отдаётся
## собственным get_state() и восстанавливается set_state() с санитизацией.

var _defs: Dictionary = {}    # id -> InventoryItem
var _items: Dictionary = {}   # id -> count

func _ready() -> void:
	add_to_group("inventory_system")
	for key: String in InventoryConfig.DEFINITIONS:
		_defs[key] = InventoryItem.from_dict(key, InventoryConfig.DEFINITIONS[key])

## Регистрация определения (тесты, будущие предметы GDD).
## False — пустой/повторный id или невалидные поля.
func register_definition(data: Dictionary) -> bool:
	var id_value: Variant = data.get("id", "")
	if typeof(id_value) != TYPE_STRING or id_value == "":
		return false
	var id := id_value as String
	if _defs.has(id):
		return false
	var item := InventoryItem.from_dict(id, data)
	if not item.is_valid():
		return false
	_defs[id] = item
	return true

func get_definition(item_id: String) -> InventoryItem:
	return _defs.get(item_id) as InventoryItem

func has_item(item_id: String) -> bool:
	return get_count(item_id) > 0

func get_count(item_id: String) -> int:
	return int(_items.get(item_id, 0))

## Можно ли принять предмет: определение, уникальность, стек, предел типов.
func can_add(item_id: String, count: int = 1) -> bool:
	var def := get_definition(item_id)
	if def == null or count < 1:
		return false
	if get_count(item_id) + count > def.max_stack:
		return false
	if not _items.has(item_id) and _items.size() >= InventoryConfig.MAX_DISTINCT_ITEMS:
		return false
	return true

## Добавление атомарное: либо все count штук, либо ничего.
## Успех эмитит item_added(id, итоговое количество) один раз.
func add_item(item_id: String, count: int = 1) -> bool:
	if not can_add(item_id, count):
		return false
	_items[item_id] = get_count(item_id) + count
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.item_added.emit(item_id, get_count(item_id))
	return true

## Удаление без семантики использования (сервисное).
func remove_item(item_id: String, count: int = 1) -> bool:
	if count < 1 or get_count(item_id) < count:
		return false
	var left := get_count(item_id) - count
	if left <= 0:
		_items.erase(item_id)
	else:
		_items[item_id] = left
	return true

## Consumer-хук W1.4: расходует один предмет и сообщает результат.
## Эмитит item_used только при фактическом расходе.
func consume_item(item_id: String) -> bool:
	if not remove_item(item_id, 1):
		return false
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.item_used.emit(item_id)
	return true

func can_use(item_id: String) -> bool:
	return has_item(item_id)

## Атомарное использование: действие action(item_id) -> bool исполняется
## ПЕРЕД расходом; при неудаче действия предмет остаётся в инвентаре.
## нерасходуемые предметы после использования сохраняются.
func use_item(item_id: String, action: Callable) -> bool:
	if not can_use(item_id):
		return false
	if action.is_valid() and not bool(action.call(item_id)):
		return false
	var def := get_definition(item_id)
	if def != null and def.consumable:
		return consume_item(item_id)
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.item_used.emit(item_id)
	return true

## Список для будущего HUD (W1.7): сам инвентарь интерфейса не создаёт.
func get_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key: String in _items:
		var def := get_definition(key)
		out.append({
			"id": key,
			"display_name": def.display_name if def != null else key,
			"count": get_count(key),
			"unique": def.unique if def != null else false,
			"consumable": def.consumable if def != null else false,
		})
	return out

func get_state() -> Dictionary:
	return {"items": _items.duplicate(true)}

## Восстановление с санитизацией: не-Dictionary, неизвестные id, не-числа,
## отрицательные количества игнорируются; стек клампится до max_stack.
## Некорректные данные не роняют игру и не портят прежнее состояние частично.
func set_state(data: Variant) -> void:
	if typeof(data) != TYPE_DICTIONARY:
		return
	var raw: Variant = data.get("items", {})
	if typeof(raw) != TYPE_DICTIONARY:
		return
	var clean: Dictionary = {}
	for key: Variant in raw:
		if typeof(key) != TYPE_STRING:
			continue
		var def := get_definition(key as String)
		if def == null:
			continue
		var value: Variant = raw[key]
		if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
			continue
		var count := clampi(int(value), 0, def.max_stack)
		if count <= 0:
			continue
		clean[key as String] = count
	_items = clean
