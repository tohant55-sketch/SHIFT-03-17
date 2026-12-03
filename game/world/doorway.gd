class_name Doorway
extends Node3D
## Doorway — маркер дверного проёма (W1.3).
## Геометрия проёма уже вырезана в стене; здесь хранятся данные для будущей
## интерактивной двери (W1.4+): петли, сторона открывания, замок, связь зон.
## Узел входит в группу "doorways" — система дверей найдёт их без жёстких путей.

@export var doorway_id: String = ""
@export var from_zone: String = ""
@export var to_zone: String = ""
@export var width: float = 1.2
@export var height: float = 2.15
@export var along_x: bool = true
@export var hinge_left: bool = true
@export var locked: bool = false

var leaf: StaticBody3D

func _ready() -> void:
	add_to_group("doorways")

## Локальная позиция петли для будущей двери (у края проёма).
func get_hinge_position() -> Vector3:
	var side := -1.0 if hinge_left else 1.0
	var off := width * 0.5 * side
	return Vector3(off, 0.0, 0.0) if along_x else Vector3(0.0, 0.0, off)

## Нормаль прохода (из from_zone в to_zone) — пригодится для анимации и звука.
func get_pass_normal() -> Vector3:
	return Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0)

## Закрытая створка-заглушка: непроходимая, пока дверь не реализована (замок).
func close_with_placeholder(mats: StationMaterials) -> void:
	if leaf != null:
		return
	leaf = StaticBody3D.new()
	leaf.name = "ClosedLeaf"
	var size := Vector3(width, height, 0.08) if along_x else Vector3(0.08, height, width)
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(0, height * 0.5, 0)
	leaf.add_child(cs)
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mats.get_mat("metal_painted")
	mi.position = Vector3(0, height * 0.5, 0)
	leaf.add_child(mi)
	add_child(leaf)
