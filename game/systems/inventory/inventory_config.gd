class_name InventoryConfig
extends RefCounted
## InventoryConfig — каталог предметов и ограничения инвентаря (W1.6).
## Единственное место определений: новые предметы добавляются сюда (или через
## InventorySystem.register_definition в тестах), ядро не переписывается.
##
## Сюжетный предмет этапа — запасной предохранитель (GDD §5.1, головоломка
## питания). Батареи фонаря (W1.5) и документы (W1.4 Examinable) в инвентаре
## НЕ хранятся — по решению пользователя. Ключей-предметов в GDD нет.

## Предел различных типов предметов: реалистичный хоррор, не RPG-склад.
const MAX_DISTINCT_ITEMS: int = 8

## Определения: display_name, unique, consumable, max_stack.
const DEFINITIONS: Dictionary = {
	"spare_fuse": {
		"display_name": "Запасной предохранитель",
		"unique": true,
		"consumable": true,
		"max_stack": 1,
	},
}

static func definition_for(item_id: String) -> Dictionary:
	var data: Variant = DEFINITIONS.get(item_id, {})
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	return data
