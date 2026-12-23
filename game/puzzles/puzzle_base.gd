class_name Puzzle
extends Node
## Puzzle — базовый класс головоломок (ARCHITECTURE §6, W2.4).
## Наследник задаёт puzzle_id, переопределяет get_state/set_state/try_solve.
## Успех объявляется через _announce_solved(): puzzle_solved + request_autosave.

var puzzle_id: String = ""


func get_state() -> Dictionary:
	return {}


func set_state(_data: Dictionary) -> void:
	pass


## true — головоломка решена входом input; наследник вызывает _announce_solved().
func try_solve(_input: Dictionary) -> bool:
	return false


func _announce_solved() -> void:
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.puzzle_solved.emit(puzzle_id)
		bus.request_autosave.emit("puzzle:%s" % puzzle_id)
