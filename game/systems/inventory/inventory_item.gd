class_name InventoryItem
extends RefCounted
## InventoryItem — определение предмета (W1.6): неизменяемое описание полей
## каталога и их валидация. Экземпляр хранится в InventorySystem._defs.

var id: String = ""
var display_name: String = "Предмет"
## Уникальный предмет нельзя получить повторно (предохранитель-сюжетник).
var unique: bool = false
## Расходуемый предмет исчезает после успешного использования.
var consumable: bool = true
var max_stack: int = 1

static func from_dict(item_id: String, data: Dictionary) -> InventoryItem:
	var item := InventoryItem.new()
	item.id = item_id
	var name_value: Variant = data.get("display_name", "")
	if typeof(name_value) == TYPE_STRING and name_value != "":
		item.display_name = name_value
	item.unique = bool(data.get("unique", false))
	item.consumable = bool(data.get("consumable", true))
	var stack: int = clampi(int(data.get("max_stack", 1)), 1, 99)
	item.max_stack = 1 if item.unique else stack
	return item

func is_valid() -> bool:
	return id != "" and max_stack >= 1
