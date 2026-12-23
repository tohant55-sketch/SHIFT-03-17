class_name InteractableFactory
extends RefCounted
## InteractableFactory — сборка интерактивных объектов в зонах (W1.4).
## Убирает дублирование: зоны описывают «что и где», фабрика создаёт узлы
## с коллизией, областью наведения и реальным действием.

## Предмет для осмотра. solid=false — плоская деталь на стене (без коллизии).
static func examinable(
	host: Node3D, pos: Vector3, size: Vector3, color: Color, id: String,
	title: String, text: String, doc_id: String = "", key_doc: bool = false,
	solid: bool = true
) -> Examinable:
	var item := Examinable.new()
	item.name = id
	item.interactable_id = id
	item.display_name = title
	item.inspect_title = title
	item.inspect_text = text
	item.document_id = doc_id
	item.key_document = key_doc
	item.prop_size = size
	item.prop_color = color
	item.solid = solid
	item.position = pos
	host.add_child(item)
	return item

## Переключатель питания с реальным управлением светом.
static func power_switch(
	host: Node3D, pos: Vector3, id: String, label: String,
	lights: Array, flag: String = "", start_on: bool = true
) -> SwitchInteractable:
	var sw := SwitchInteractable.new()
	sw.name = id
	sw.interactable_id = id
	sw.switch_id = id
	sw.display_name = label
	sw.story_flag = flag
	sw.is_on = start_on
	sw.position = pos
	host.add_child(sw)
	sw.set_targets(lights)
	return sw

## Дверь в проёме: полотно на петле, коллизия, состояния, сюжетный замок.
static func door_in_doorway(
	host: Node3D, dw: Doorway, swing: float, unlock_clock: String = ""
) -> Door:
	var door := Door.new()
	door.name = "Door_" + dw.doorway_id
	door.interactable_id = dw.doorway_id
	door.doorway = dw
	door.width = dw.width
	door.height = dw.height
	door.along_x = dw.along_x
	door.hinge_left = dw.hinge_left
	door.swing_sign = swing
	door.locked = dw.locked
	door.unlock_at_clock = unlock_clock
	door.lock_reason = "Заперто. Не раньше 04:00." if unlock_clock != "" else "Заперто"
	door.position = dw.position
	host.add_child(door)
	return door
